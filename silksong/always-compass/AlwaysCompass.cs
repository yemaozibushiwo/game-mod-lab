using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection.Emit;
using BepInEx;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Always Compass", "0.1.0")]
    public sealed class AlwaysCompass : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.alwayscompass";
        private Harmony harmony;

        private void Awake()
        {
            if (!Config.Bind("General", "Enabled", true,
                "Show the map compass without equipping it. Restart after changing.").Value)
            {
                Logger.LogInfo("Always Compass disabled.");
                return;
            }
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(AlwaysCompass).Assembly);
                Logger.LogInfo("Always Compass loaded: map location marker does not require equipping the compass.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Always Compass could not patch this game version: " + error);
            }
        }

        private void OnDestroy() => harmony?.UnpatchSelf();
    }

    [HarmonyPatch(typeof(GameMap), nameof(GameMap.PositionCompassAndCorpse))]
    internal static class CompassEquipmentCheck
    {
        private static bool CompassAvailable(ToolBase compass) => true;

        private static IEnumerable<CodeInstruction> Transpiler(IEnumerable<CodeInstruction> instructions)
        {
            var body = instructions.ToList();
            var equipmentGetter = AccessTools.PropertyGetter(typeof(ToolBase), nameof(ToolBase.IsEquipped));
            var checks = body.Where(code => code.Calls(equipmentGetter)).ToArray();
            if (equipmentGetter == null || checks.Length != 1)
                throw new InvalidOperationException("Map compass IL changed: expected exactly one ToolBase.IsEquipped check.");
            // Change only this map method's check. Labels, exception blocks and
            // stack shape stay intact, and all other tools keep their own rules.
            checks[0].opcode = OpCodes.Call;
            checks[0].operand = AccessTools.Method(typeof(CompassEquipmentCheck), nameof(CompassAvailable));
            return body;
        }
    }
}
