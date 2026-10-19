using BepInEx;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Auto Loot", "0.1.0")]
    public sealed class AutoLoot : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.autoloot";
        private Harmony harmony;
        internal static bool Enabled;
        internal static bool SceneWide;

        private void Awake()
        {
            Enabled = Config.Bind("General", "Enabled", true,
                "Automatically attract dropped rosaries and shell shards. Restart the game after changing this setting.").Value;
            SceneWide = Config.Bind("General", "SceneWide", true,
                "Remove the native magnet range limit for spawned currency in the current scene. Restart after changing.").Value;
            if (!Enabled)
            {
                Logger.LogInfo("Auto Loot disabled.");
                return;
            }
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(AutoLoot).Assembly);
                Logger.LogInfo("Auto Loot loaded: rosaries + shell shards; scene-wide=" + SceneWide);
            }
            catch (System.Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Auto Loot could not patch this game version: " + error);
            }
        }

        private void OnDestroy()
        {
            harmony?.UnpatchSelf();
        }

        internal static bool IsTarget(CurrencyObjectBase currency)
        {
            return currency is GeoControl || currency is ShellShard;
        }
    }

    [HarmonyPatch(typeof(CurrencyObjectBase), "MagnetToolIsEquipped")]
    internal static class AlwaysMagnet
    {
        private static void Postfix(CurrencyObjectBase __instance, ref bool __result)
        {
            if (AutoLoot.Enabled && AutoLoot.IsTarget(__instance))
                __result = true;
        }
    }

    [HarmonyPatch(typeof(CurrencyObjectBase), "Awake")]
    internal static class SceneWideMagnet
    {
        private static void Postfix(CurrencyObjectBase __instance, ref AlertRange ___magnetToolRange)
        {
            // Native Getter() skips its range wait when this optional reference is null.
            // Apply before OnEnable starts Getter, including pooled currency objects.
            if (AutoLoot.Enabled && AutoLoot.SceneWide && AutoLoot.IsTarget(__instance))
                ___magnetToolRange = null;
        }
    }
}
