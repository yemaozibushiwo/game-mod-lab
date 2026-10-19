using System;
using BepInEx;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Equip Anywhere", "0.1.0")]
    public sealed class EquipAnywhere : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.equipanywhere";
        private Harmony harmony;
        private void Awake()
        {
            if (!Config.Bind("General", "Enabled", true, "Change tools, silk skills and crests without sitting at a bench. Restart after changing.").Value) return;
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(EquipAnywhere).Assembly);
                Logger.LogInfo("Equip Anywhere loaded: inventory equipment and crest changes do not require a bench.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Equip Anywhere patch failed: " + error);
            }
        }
        private void OnDestroy() => harmony?.UnpatchSelf();
    }

    // This overload is only the location check. The typed overload retains the
    // native curse restriction, and equip/slot/resource checks still run normally.
    [HarmonyPatch(typeof(InventoryItemToolManager), nameof(InventoryItemToolManager.CanChangeEquips), new Type[] { })]
    internal static class EquipmentLocationCheck
    {
        private static void Postfix(ref bool __result) => __result = true;
    }
}
