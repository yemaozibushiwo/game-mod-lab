using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Reflection.Emit;
using BepInEx;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Keep Rosaries", "0.1.1")]
    public sealed class DeathKeepRosaries : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.keeprosaries";
        private Harmony harmony;

        private void Awake()
        {
            if (!Config.Bind("General", "Enabled", true,
                "Keep wallet rosaries on death. Restart the game after changing.").Value)
            {
                Logger.LogInfo("Keep Rosaries disabled.");
                return;
            }
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(DeathKeepRosaries).Assembly);
                Logger.LogInfo("Keep Rosaries loaded: death leaves wallet unchanged; new cocoon receives zero rosaries.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Keep Rosaries could not patch this game version: " + error);
            }
        }

        private void OnDestroy() => harmony?.UnpatchSelf();
    }

    [HarmonyPatch]
    internal static class KeepWalletOnDeath
    {
        private static MethodBase TargetMethod()
        {
            // Die is an iterator: patch the executed body, not the iterator factory.
            var iterator = typeof(HeroController).GetNestedTypes(BindingFlags.NonPublic)
                .Single(type => type.Name.StartsWith("<Die>d__", StringComparison.Ordinal));
            return iterator.GetMethod("MoveNext", BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic);
        }

        private static int DeathTransferAmount(PlayerData data) => 0;
        private static void PreserveWallet(PlayerData data, int discardedDeathBalance) { }
        private static int DeathTransferAmountPatched(PlayerData data, string key) => 0;
        private static void PreserveWalletPatched(PlayerData data, string key, int discardedDeathBalance) { }

        private static IEnumerable<CodeInstruction> Transpiler(IEnumerable<CodeInstruction> instructions)
        {
            var body = instructions.ToList();
            var geo = typeof(PlayerData).GetField("geo");
            var getInt = typeof(PlayerData).GetMethod("GetInt", new[] { typeof(string) });
            var setInt = typeof(PlayerData).GetMethod("SetInt", new[] { typeof(string), typeof(int) });
            var patchedReads = new HashSet<CodeInstruction>();
            var patchedWrites = new HashSet<CodeInstruction>();
            for (int i = 0; i < body.Count; i++)
            {
                if (i >= 1 && (body[i].opcode == OpCodes.Callvirt || body[i].opcode == OpCodes.Call) && Equals(body[i].operand, getInt) && body[i - 1].opcode == OpCodes.Ldstr && Equals(body[i - 1].operand, "geo"))
                    patchedReads.Add(body[i]);
                if (i >= 2 && (body[i].opcode == OpCodes.Callvirt || body[i].opcode == OpCodes.Call) && Equals(body[i].operand, setInt) && body[i - 2].opcode == OpCodes.Ldstr && Equals(body[i - 2].operand, "geo")
                    && (body[i - 1].opcode == OpCodes.Ldloc || body[i - 1].opcode == OpCodes.Ldloc_S ||
                        body[i - 1].opcode == OpCodes.Ldloc_0 || body[i - 1].opcode == OpCodes.Ldloc_1 ||
                        body[i - 1].opcode == OpCodes.Ldloc_2 || body[i - 1].opcode == OpCodes.Ldloc_3))
                    patchedWrites.Add(body[i]);
            }
            int reads = body.Count(code => code.opcode == OpCodes.Ldfld && Equals(code.operand, geo)) + patchedReads.Count;
            int writes = body.Count(code => code.opcode == OpCodes.Stfld && Equals(code.operand, geo)) + patchedWrites.Count;
            if (geo == null || reads != 1 || writes != 2)
                throw new InvalidOperationException("Death wallet IL changed: expected one geo read and two writes.");

            foreach (var code in body)
            {
                // Keep instruction labels and exception blocks intact. Both helpers
                // consume the same stack arguments as their original field access.
                if (patchedReads.Contains(code))
                {
                    code.opcode = OpCodes.Call;
                    code.operand = typeof(KeepWalletOnDeath).GetMethod(nameof(DeathTransferAmountPatched), BindingFlags.Static | BindingFlags.NonPublic);
                }
                else if (patchedWrites.Contains(code))
                {
                    code.opcode = OpCodes.Call;
                    code.operand = typeof(KeepWalletOnDeath).GetMethod(nameof(PreserveWalletPatched), BindingFlags.Static | BindingFlags.NonPublic);
                }
                else if (code.opcode == OpCodes.Ldfld && Equals(code.operand, geo))
                {
                    code.opcode = OpCodes.Call;
                    code.operand = typeof(KeepWalletOnDeath).GetMethod(nameof(DeathTransferAmount), BindingFlags.Static | BindingFlags.NonPublic);
                }
                else if (code.opcode == OpCodes.Stfld && Equals(code.operand, geo))
                {
                    code.opcode = OpCodes.Call;
                    code.operand = typeof(KeepWalletOnDeath).GetMethod(nameof(PreserveWallet), BindingFlags.Static | BindingFlags.NonPublic);
                }
            }
            return body;
        }
    }
}
