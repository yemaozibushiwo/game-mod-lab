using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Reflection.Emit;
using BepInEx;
using HarmonyLib;
using TeamCherry.Localization;
using UnityEngine;
using UnityEngine.UI;
using Yorai.CompletionistMap;
using Yorai.CompletionistMap.MapIcon;
using Yorai.CompletionistMap.Menu;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Completionist Map 简体中文", "0.1.1")]
    [BepInDependency("yorai.completionistmap", BepInDependency.DependencyFlags.HardDependency)]
    public sealed class CompletionistMapZh : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.completionistmapzh";
        private Harmony harmony;
        private static Font chineseFont;
        private static UnityEngine.Object chineseTmp;
        private static readonly FieldInfo JournalInstance = AccessTools.Field(typeof(EnemyJournalManager), "_instance");
        private static readonly FieldInfo JournalRecords = AccessTools.Field(typeof(EnemyJournalManager), "recordList");
        internal static Font ChineseFont => chineseFont ? chineseFont :
            (chineseFont = Font.CreateDynamicFontFromOSFont(new[] { "Microsoft YaHei", "SimHei" }, 24));

        private void Awake()
        {
            harmony = new Harmony(Id);
            try
            {
                // Keep category hover translation independent of optional pin/font patches.
                harmony.CreateClassProcessor(typeof(CategoryHoverLabels)).Patch();
                harmony.CreateClassProcessor(typeof(ChineseUiFont)).Patch();
                foreach (var type in new[] { typeof(CategoryLabels), typeof(PinLabels), typeof(LoadingText),
                    typeof(ChinesePinFont), typeof(VanillaPinLabels), typeof(SettingsText) })
                {
                    try { harmony.CreateClassProcessor(type).Patch(); }
                    catch (Exception error) { Logger.LogWarning("可选汉化部分未加载：" + type.Name + "：" + error.Message); }
                }
                Logger.LogInfo("Completionist Map 汉化已加载：36 类标记、物品名称、提示文字及中文字体。");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("汉化加载失败，已恢复原版显示：" + error);
            }
        }

        private void OnDestroy() => harmony?.UnpatchSelf();

        internal static void ApplyTmpFont(object text)
        {
            // BepInEx's compatibility patcher can rename TMPro to TMProOld at load time.
            // Inspect the actual runtime font property instead of assuming either namespace.
            if (text == null) return;
            try
            {
                var property = text.GetType().GetProperty("font");
                if (property == null) return;
                if (!chineseTmp && ChineseFont)
                {
                    var factory = property.PropertyType.GetMethods(BindingFlags.Public | BindingFlags.Static)
                        .FirstOrDefault(m => m.Name == "CreateFontAsset" && m.GetParameters().Length > 0 &&
                            m.GetParameters()[0].ParameterType == typeof(Font) &&
                            m.GetParameters().Skip(1).All(p => p.HasDefaultValue));
                    if (factory == null) return;
                    var args = factory.GetParameters().Select(p => p.DefaultValue).ToArray();
                    args[0] = ChineseFont;
                    chineseTmp = factory.Invoke(null, args) as UnityEngine.Object;
                    if (chineseTmp)
                    {
                        chineseTmp.name = "ModLab Completionist Map Chinese";
                        property.PropertyType.GetProperty("isMultiAtlasTexturesEnabled")?.SetValue(chineseTmp, true);
                        UnityEngine.Object.DontDestroyOnLoad(chineseTmp);
                    }
                }
                if (chineseTmp && property.PropertyType.IsInstanceOfType(chineseTmp)) property.SetValue(text, chineseTmp);
            }
            catch { /* Optional pin font must not disable category translations. */ }
        }

        internal static bool HasChinese(string text) => !string.IsNullOrEmpty(text) && text.Any(c => c >= 0x3400 && c <= 0x9fff);

        internal static string NativeName(string id)
        {
            if (string.IsNullOrEmpty(id) || !NativeNames.Keys.TryGetValue(id, out var entry)) return null;
            try
            {
                var value = Language.Get(entry[1], entry[0]);
                return HasChinese(value) ? value : null;
            }
            catch { return null; }
        }

        internal static string PinName(IMapIcon icon, string original)
        {
            if (HasChinese(original)) return original;
            if (icon is JournalEntryIcon)
            {
                // The original icon can have been created before journal records finished loading.
                try
                {
                    var manager = JournalInstance?.GetValue(null) as EnemyJournalManager;
                    var records = manager ? JournalRecords?.GetValue(manager) as IEnumerable<EnemyJournalRecord> : null;
                    var record = records?.FirstOrDefault(entry => entry && entry.name == icon.Id);
                    if (record)
                    {
                        string name = Language.Get(record.DisplayName.Key, record.DisplayName.Sheet);
                        if (HasChinese(name)) return name;
                    }
                }
                catch { /* Fall back to a readable category until records are ready. */ }
            }
            var pickup = icon as PersistentBoolItemMapIcon;
            if (pickup != null)
            {
                // Avoid GetPopupName: the original map mod deliberately suppresses its base implementation.
                string name = null;
                try
                {
                    if (pickup.Item is ToolItem tool) name = tool.DisplayName;
                    else if (pickup.Item is CollectableItem collectable) name = collectable.GetDisplayName(CollectableItem.ReadSource.Inventory);
                    else if (pickup.Item is CollectableRelic relic) name = relic.DisplayName;
                }
                catch { /* A data-only pin can refer to an unloaded item. */ }
                if (HasChinese(name)) return name;
                name = NativeName(pickup.AssignedItemName);
                if (name != null) return name;
            }
            var translated = NativeName(icon.Id) ?? NativeName(icon.Details);
            if (translated != null) return translated;
            // Shop/action entries contain an item ID before a separator.
            string detail = icon.Details ?? "";
            string first = detail.Split('|')[0].Trim();
            if (first.StartsWith("Shop ", StringComparison.Ordinal)) first = first.Substring(5);
            translated = NativeName(first) ?? Labels.Text(original) ?? Labels.Text(icon.Id) ?? Labels.Text(detail);
            if (translated != null) return translated;
            // Keep the original identifiers in Shift's advanced view; use a readable type for unnamed objects.
            return icon.Filter == null ? original : Labels.Category(icon.Filter.NameKey);
        }
    }

    [HarmonyPatch]
    internal static class CategoryLabels
    {
        private static IEnumerable<MethodBase> TargetMethods()
        {
            yield return AccessTools.PropertyGetter(typeof(SimpleMapFilter), "DisplayNameSingle");
        }
        private static void Postfix(SimpleMapFilter __instance, ref string __result)
        {
            __result = Labels.Category(__instance.NameKey) ?? __result;
        }
    }

    // DisplayNameCategory is also an internal dictionary key ("Chests") in the original loader.
    // Translate only where the UI renders it; changing that getter would break map initialization.
    [HarmonyPatch(typeof(MapOptionsUI), "RequestDisplay")]
    internal static class CategoryHoverLabels
    {
        private static void Prefix(UnityEngine.Object requestMaker, ref string text)
        {
            if (requestMaker is FilterToggleButton button && button.MapFilter != null)
                text = Labels.Category(button.MapFilter.NameKey) ?? text;
        }
    }

    [HarmonyPatch]
    internal static class PinLabels
    {
        private static IEnumerable<MethodBase> TargetMethods() => typeof(IMapIcon).Assembly.GetTypes()
            .Where(t => !t.IsAbstract && !t.IsInterface && typeof(IMapIcon).IsAssignableFrom(t))
            .Select(t => AccessTools.PropertyGetter(t, "Localized")).Where(m => m != null).Distinct();

        private static void Postfix(IMapIcon __instance, ref string __result)
        {
            try { __result = CompletionistMapZh.PinName(__instance, __result) ?? __result; }
            catch { /* Translation must never block the map. */ }
        }
    }

    [HarmonyPatch(typeof(MapOptionsUI), "Build")]
    internal static class LoadingText
    {
        private static IEnumerable<CodeInstruction> Transpiler(IEnumerable<CodeInstruction> instructions)
        {
            foreach (var instruction in instructions)
            {
                if (instruction.opcode == OpCodes.Ldstr && (string)instruction.operand == "Loading Completionist Map...")
                    instruction.operand = "正在加载收集地图...";
                yield return instruction;
            }
        }
    }

    [HarmonyPatch]
    internal static class ChineseUiFont
    {
        private static IEnumerable<MethodBase> TargetMethods()
        {
            yield return AccessTools.Method(typeof(MapOptionsUI), "CreateTextPanel");
            yield return AccessTools.Method(typeof(MapOptionsUI), "CreateHoverText");
        }
        private static void Prefix(ref Font desiredFont)
        {
            if (CompletionistMapZh.ChineseFont) desiredFont = CompletionistMapZh.ChineseFont;
        }
    }

    [HarmonyPatch(typeof(Utils), "CreateText")]
    internal static class ChinesePinFont
    {
        private static void Postfix(object __result) => CompletionistMapZh.ApplyTmpFont(__result);
    }

    [HarmonyPatch]
    internal static class VanillaPinLabels
    {
        private static IEnumerable<MethodBase> TargetMethods() => AccessTools.GetDeclaredMethods(typeof(MapMarkerHoverFeature))
            .Where(m => m.Name == "UpdateTextFor");
        private static void Prefix(ref string text)
        {
            if (string.IsNullOrEmpty(text) || text.Contains("\n") || CompletionistMapZh.HasChinese(text)) return;
            string label = Labels.Text(text);
            if (label != null) { text = label; return; }
            if (text.StartsWith("Bench", StringComparison.OrdinalIgnoreCase)) text = "长椅";
            else if (text.StartsWith("Shop", StringComparison.OrdinalIgnoreCase)) text = "商店";
            else if (text.StartsWith("Stag", StringComparison.OrdinalIgnoreCase) || text.StartsWith("Bellway", StringComparison.OrdinalIgnoreCase)) text = "钟道";
        }
    }
}
