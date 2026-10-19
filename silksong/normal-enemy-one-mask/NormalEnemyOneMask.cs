using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection.Emit;
using BepInEx;
using BepInEx.Configuration;
using GlobalEnums;
using HarmonyLib;
using UnityEngine;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Normal Enemy One Mask", "0.1.1")]
    public sealed class NormalEnemyOneMask : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.normalenemyonemask";
        internal static NormalEnemyOneMask Instance;
        private Harmony harmony;
        private ConfigEntry<string> extraBosses;
        private readonly HashSet<string> loggedSources = new HashSet<string>();

        private void Awake()
        {
            Instance = this;
            extraBosses = Config.Bind("Detection", "AdditionalBossNames", "", "Optional exact boss health object names, separated by semicolons.");
            if (!Config.Bind("General", "Enabled", true, "Limit ordinary enemy and environmental damage to one mask; retain boss and self damage. Restart after changing.").Value) return;
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(NormalEnemyOneMask).Assembly);
                Logger.LogInfo("Normal Enemy One Mask loaded: ordinary enemy and environmental damage capped at 1; boss/self damage retained.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Normal Enemy One Mask could not patch this game version: " + error);
            }
        }

        private bool IsBossObject(GameObject obj)
        {
            for (var node = obj ? obj.transform : null; node; node = node.parent)
                if (BossRoster.Contains(node.gameObject.scene.name, node.name)) return true;
            return false;
        }

        private bool IsBossHealth(HealthManager health)
        {
            if (!health) return false;
            if (IsBossObject(health.gameObject)) return true;
            string name = health.name.Replace("(Clone)", "").Trim();
            if (name.IndexOf("Boss", StringComparison.OrdinalIgnoreCase) >= 0) return true;
            if (extraBosses.Value.Split(';').Any(extra => extra.Trim().Length > 0 && extra.Trim() == name)) return true;
            var controller = BossSceneController.Instance;
            return controller && ((controller.bosses != null && controller.bosses.Contains(health)) ||
                (controller.BossHealthLookup != null && controller.BossHealthLookup.ContainsKey(health)));
        }

        private bool IsBossAttack(GameObject source, bool allowSceneFallback)
        {
            if (!source) return false;
            if (IsBossObject(source)) return true;
            var health = source.GetComponentInParent<HealthManager>();
            if (health)
            {
                var seen = new HashSet<HealthManager>();
                while (health && seen.Add(health))
                {
                    if (IsBossHealth(health)) return true;
                    health = health.SendDamageTo;
                }
                // Identified ordinary enemies remain capped even inside boss arenas.
                return false;
            }
            var damage = source.GetComponent<DamageHero>();
            if (damage && damage.HeroDamagedFSM)
            {
                var owner = damage.HeroDamagedFSM.gameObject;
                if (IsBossObject(owner) || IsBossHealth(owner.GetComponentInParent<HealthManager>())) return true;
            }
            // Detached projectiles may not retain an owner. Preserve their damage
            // in a verified active boss scene, rather than weakening boss attacks.
            if (!allowSceneFallback) return false;
            foreach (var boss in HealthManager.EnumerateActiveEnemies())
                if (boss && !boss.isDead && boss.hp > 0 &&
                    boss.gameObject.scene == source.scene && IsBossHealth(boss)) return true;
            return false;
        }

        internal static int LimitDamage(GameObject source, int amount, HazardType hazard, DamagePropertyFlags flags)
        {
            bool enemy = hazard == HazardType.ENEMY || hazard == HazardType.EXPLOSION;
            bool self = (flags & DamagePropertyFlags.Self) != 0;
            if (!Instance || amount <= 1 || self) return amount;
            // Environmental hazards do not become boss attacks merely because
            // a boss happens to be active in the room. Direct boss ownership still counts.
            bool boss = Instance.IsBossAttack(source, allowSceneFallback: enemy);
            int result = DamagePolicy.Apply(amount, enemy, boss, self, environmentDamage: !enemy);
            string key = (source ? source.scene.name + "/" + source.name : "<unknown>") + "/" + boss;
            if (Instance.loggedSources.Count < 512 && Instance.loggedSources.Add(key))
                Instance.Logger.LogInfo($"Hit classified: {key}; hazard={hazard}; damage={amount}->{result}");
            return result;
        }

        private void OnDestroy()
        {
            harmony?.UnpatchSelf();
            if (Instance == this) Instance = null;
        }
    }

    [HarmonyPatch(typeof(HeroController), "TakeDamage", new Type[] {
        typeof(GameObject), typeof(CollisionSide), typeof(int), typeof(HazardType), typeof(DamagePropertyFlags) })]
    internal static class LimitOrdinaryEnemyDamage
    {
        private static IEnumerable<CodeInstruction> Transpiler(IEnumerable<CodeInstruction> instructions)
        {
            var body = instructions.ToList();
            var anchor = AccessTools.Method(typeof(HeroController), nameof(HeroController.SetAllowNailChargingWhileRelinquished));
            var calls = body.Select((code, index) => new { code, index }).Where(item => item.code.Calls(anchor)).ToArray();
            if (calls.Length != 1 || calls[0].index < 2 || body[calls[0].index - 2].opcode != OpCodes.Ldarg_0 ||
                body[calls[0].index - 1].opcode != OpCodes.Ldc_I4_0)
                throw new InvalidOperationException("Hero damage IL changed: expected one post-modifier nail-charge reset anchor.");
            int index = calls[0].index - 2;
            var patch = new List<CodeInstruction> {
                new CodeInstruction(OpCodes.Ldarg_1),
                new CodeInstruction(OpCodes.Ldarg_3),
                new CodeInstruction(OpCodes.Ldarg_S, (byte)4),
                new CodeInstruction(OpCodes.Ldarg_S, (byte)5),
                new CodeInstruction(OpCodes.Call, AccessTools.Method(typeof(NormalEnemyOneMask), nameof(NormalEnemyOneMask.LimitDamage))),
                new CodeInstruction(OpCodes.Starg_S, (byte)3)
            };
            // Preserve branches and exception boundaries at the insertion point.
            patch[0].MoveLabelsFrom(body[index]);
            patch[0].MoveBlocksFrom(body[index]);
            body.InsertRange(index, patch);
            return body;
        }
    }
}
