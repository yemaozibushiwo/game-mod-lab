using System;
using BepInEx;
using GlobalSettings;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Unlimited Shell Shards", "0.1.0")]
    public sealed class UnlimitedShellShards : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.unlimitedshellshards";
        private Harmony harmony;
        private void Awake()
        {
            if (!Config.Bind("General", "Enabled", true, "Remove shell shard pouch limit. Restart after changing.").Value) return;
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(UnlimitedShellShards).Assembly);
                Logger.LogInfo("Unlimited Shell Shards loaded: pouch cap removed; native pickup and spending retained.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Unlimited Shell Shards could not patch this game version: " + error);
            }
        }
        private void OnDestroy() => harmony?.UnpatchSelf();
    }

    [HarmonyPatch(typeof(Gameplay), nameof(Gameplay.GetCurrencyCap))]
    internal static class RemoveShardCap
    {
        private static void Postfix(CurrencyType type, ref int __result)
        {
            if (type == CurrencyType.Shard) __result = int.MaxValue;
        }
    }

    [HarmonyPatch(typeof(PlayerData), nameof(PlayerData.AddShards))]
    internal static class PreventShardOverflow
    {
        private static void Prefix(PlayerData __instance, ref int amount)
        {
            // Use the accessor also used by SilksongPrepatcher, then run native AddShards.
            amount = ShardPolicy.LimitAddition(__instance.GetInt(nameof(PlayerData.ShellShards)), amount);
        }
    }

    [HarmonyPatch(typeof(CurrencyCounter), "OnEnable")]
    internal static class HideShardLimitText
    {
        private static void Postfix(CurrencyType ___currencyType, TextBridge ___limitTextMesh)
        {
            if (___currencyType == CurrencyType.Shard && ___limitTextMesh != null)
                ___limitTextMesh.Text = "";
        }
    }
}
