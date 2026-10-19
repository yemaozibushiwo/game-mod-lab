using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using BepInEx;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Item Details", "0.2.2")]
    public sealed class ItemDetails : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.itemdetails";
        private Harmony harmony;
        internal static ItemDetails Instance;
        internal static bool CatalogMatches;
        private int fontPercent;
        private bool reported;
        private void Awake()
        {
            Instance = this;
            if (!Config.Bind("General", "Enabled", true, "Additional native inventory/shop descriptions. Restart after changing.").Value) return;
            fontPercent = Math.Max(60, Math.Min(100, Config.Bind("Display", "FontPercent", 75, "Additional statistics font size, 60-100 percent.").Value));
            try
            {
                using (var hash = SHA256.Create())
                using (var stream = File.OpenRead(typeof(PlayerData).Assembly.Location))
                    CatalogMatches = BitConverter.ToString(hash.ComputeHash(stream)).Replace("-", "").ToLowerInvariant() == NativeNumbers.AssemblyHash;
            }
            catch (Exception error) { Logger.LogWarning("Catalog fingerprint unavailable: " + error.Message); }
            if (!CatalogMatches) Logger.LogWarning("Numeric catalog does not match this game build; using live read-only values only.");
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(ItemDetails).Assembly);
                Logger.LogInfo("Item Details 0.2.2 loaded: inventory, crests, consumables, material records and shops; catalog match=" + CatalogMatches);
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Item Details patch failed: " + error);
            }
        }
        internal static void Report(Exception error)
        {
            if (Instance == null || Instance.reported) return;
            Instance.reported = true;
            Instance.Logger.LogWarning("Item statistics unavailable; keeping original description: " + error);
        }
        private void OnDestroy() => harmony?.UnpatchSelf();
        internal static string Number(float value) => value.ToString("0.##", CultureInfo.InvariantCulture);
        internal static string Append(string original, List<string> lines)
        {
            if (lines.Count == 0 || string.IsNullOrEmpty(original) || original.Contains("详细数值") || original.Contains("\n<size=")) return original;
            int size = Instance == null ? 75 : Instance.fontPercent;
            return original.TrimEnd() + "\n<size=" + size + "%>" + string.Join("\n", lines) + "</size>";
        }
    }

    [HarmonyPatch(typeof(InventoryItemNail), "get_Description")]
    internal static class NeedleDetails
    {
        private static void Postfix(ref string __result)
        {
            if (PlayerData.instance == null || string.IsNullOrEmpty(__result)) return;
            try { __result = ItemDetails.Append(__result, Descriptions.Needle()); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryItemTool), "get_Description")]
    internal static class ToolDetails
    {
        private static void Postfix(InventoryItemTool __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || string.IsNullOrEmpty(__result)) return;
            try { __result = ItemDetails.Append(__result, Descriptions.Tool(__instance.ItemData)); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryItemCollectable), "get_Description")]
    internal static class CollectableDetails
    {
        private static void Postfix(InventoryItemCollectable __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || string.IsNullOrEmpty(__result)) return;
            try { __result = ItemDetails.Append(__result, Descriptions.Collectable(__instance.Item)); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryToolCrest), "get_Description")]
    internal static class CrestDetails
    {
        private static void Postfix(InventoryToolCrest __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || string.IsNullOrEmpty(__result)) return;
            try { __result = ItemDetails.Append(__result, Descriptions.Crest(__instance.CrestData)); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryItemBasic), "get_Description")]
    internal static class AbilityDetails
    {
        private static void Postfix(InventoryItemBasic __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || string.IsNullOrEmpty(__result)) return;
            try { __result = ItemDetails.Append(__result, Descriptions.Ability(__instance)); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryItemHeartPieces), "get_Description")]
    internal static class HeartDetails
    {
        private static void Postfix(ref string __result)
        {
            if (PlayerData.instance == null) return;
            try { __result = ItemDetails.Append(__result, new List<string> { "面具碎片：" + PlayerData.instance.heartPieces + " / 4", "当前生命上限：" + PlayerData.instance.CurrentMaxHealth }); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryItemSpoolPieces), "get_Description")]
    internal static class SpoolDetails
    {
        private static void Postfix(ref string __result)
        {
            if (PlayerData.instance == null) return;
            try { __result = ItemDetails.Append(__result, new List<string> { "丝轴碎片：" + PlayerData.instance.silkSpoolParts + " / 2", "当前丝量上限：" + PlayerData.instance.CurrentSilkMax }); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(InventoryItemMaterium), "get_Description")]
    internal static class MaterialDetails
    {
        private static void Postfix(InventoryItemMaterium __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || string.IsNullOrEmpty(__result)) return;
            try { __result = ItemDetails.Append(__result, Descriptions.Material(__instance.ItemData)); }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(CollectableRelicBoardItem), "get_Description")]
    internal static class RelicDetails
    {
        private static void Postfix(CollectableRelicBoardItem __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || !__instance.Relic || string.IsNullOrEmpty(__result)) return;
            try
            {
                var relic = __instance.Relic.RelicType;
                if (relic && relic.RewardAmount > 0)
                    __result = ItemDetails.Append(__result, new List<string> { "对应古物类型出售单价：" + relic.RewardAmount + " 念珠" });
            }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
    [HarmonyPatch(typeof(ShopItem), "get_Description")]
    internal static class ShopDetails
    {
        private static void Postfix(ShopItem __instance, ref string __result)
        {
            if (PlayerData.instance == null || !__instance || string.IsNullOrEmpty(__result)) return;
            try
            {
                var item = __instance.Item;
                var lines = item is ToolItem tool ? Descriptions.Tool(tool, true)
                    : item is CollectableItem collectable ? Descriptions.Collectable(collectable, true)
                    : item is ToolCrest crest ? Descriptions.Crest(crest) : new List<string>();
                if (__instance.RequiredItem && __instance.RequiredItemAmount > 0)
                    lines.Add("另需材料：" + __instance.RequiredItem.GetDisplayName(CollectableItem.ReadSource.Shop) + " ×" + __instance.RequiredItemAmount);
                __result = ItemDetails.Append(__result, lines);
            }
            catch (Exception error) { ItemDetails.Report(error); }
        }
    }
}
