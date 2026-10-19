using System;
using BepInEx;
using HarmonyLib;
using HutongGames.PlayMaker.Actions;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Dice Always Win", "0.1.0")]
    public sealed class DiceAlwaysWin : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.dicealwayswin";
        private Harmony harmony;
        internal static DiceAlwaysWin Instance;
        private bool reported;
        private void Awake()
        {
            Instance = this;
            if (!Config.Bind("General", "Enabled", true, "Always win the Dice Pilgrim game. Restart after changing.").Value) return;
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(DiceAlwaysWin).Assembly);
                Logger.LogInfo("Dice Always Win loaded: native Always Win check in Play Control / Who Won?.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Dice Always Win patch failed: " + error);
            }
        }
        internal static void Report(Exception error)
        {
            if (Instance == null || Instance.reported) return;
            Instance.reported = true;
            Instance.Logger.LogWarning("Dice game check unavailable; retaining native behavior: " + error);
        }
        private void OnDestroy() => harmony?.UnpatchSelf();
    }

    [HarmonyPatch(typeof(BoolTest), nameof(BoolTest.OnEnter))]
    internal static class EnableNativeWin
    {
        private static void Prefix(BoolTest __instance)
        {
            try
            {
                // Native true event is HORNET. Let BoolTest run normally so the
                // existing animation, currency award, bank and dialogue execute.
                if (__instance.boolVariable == null || __instance.boolVariable.Name != "Always Win"
                    || __instance.State == null || __instance.State.Name != "Who Won?"
                    || __instance.Fsm == null || __instance.Fsm.Name != "Play Control"
                    || __instance.isTrue == null || __instance.isTrue.Name != "HORNET") return;
                var variables = __instance.Fsm.Variables;
                if (variables.FindFsmInt("Wager Amount") == null
                    || variables.FindFsmBool("Hornet Turn") == null
                    || variables.FindFsmGameObject("Dice Pilgrim") == null) return;
                __instance.boolVariable.Value = true;
            }
            catch (Exception error) { DiceAlwaysWin.Report(error); }
        }
    }
}
