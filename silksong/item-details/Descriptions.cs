using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using BepInEx.Bootstrap;
using GlobalSettings;
using GlobalEnums;
using HarmonyLib;
using UnityEngine;

namespace ModLab.Silksong
{
    internal static class Descriptions
    {
        private static string N(float value) => ItemDetails.Number(value);
        private static T Read<T>(object obj, string field, T fallback = default(T))
        {
            if (obj == null) return fallback;
            var info = AccessTools.Field(obj.GetType(), field);
            return info != null && info.GetValue(obj) is T value ? value : fallback;
        }
        private static float Hero(string field)
        {
            var hero = HeroController.instance;
            if (hero) return Read<float>(hero, field);
            return ItemDetails.CatalogMatches && NativeNumbers.Hero.TryGetValue(field, out var value) ? value : 0;
        }
        internal static List<string> Needle()
        {
            var pd = PlayerData.instance;
            var lines = new List<string> { "强化等级：" + pd.nailUpgrades + "；针刃基础伤害：" + pd.nailDamage };
            float charge = Hero("NAIL_CHARGE_TIME"), quick = Hero("NAIL_CHARGE_TIME_QUICK");
            if (charge > 0) lines.Add("蓄力时间：" + N(charge) + " 秒；装备速蓄工具：" + N(quick) + " 秒");
            lines.Add("招式倍率、纹章、暴击、附魔与敌人减伤另计");
            return lines;
        }
        internal static List<string> Tool(ToolItem tool, bool preview = false)
        {
            var lines = new List<string>();
            if (!tool) return lines;
            var pd = PlayerData.instance;
            var usage = tool.Usage;
            if (tool.Type == ToolItemType.Skill)
                lines.Add("每次施放消耗：" + pd.SilkSkillCost + " 丝；满血跳蚤护符可减至 3");
            else if (tool.BaseStorageAmount > 0)
            {
                int capacity = ToolItemManager.GetToolStorageAmount(tool);
                lines.Add(preview ? "当前配置容量：" + capacity : "余量 / 容量：" + tool.SavedData.AmountLeft + " / " + capacity);
                if (tool.Type == ToolItemType.Red && !tool.IsCustomUsage)
                    lines.Add("每次消耗：1 份" + (usage.SilkRequired > 0 ? "；使用需至少 " + usage.SilkRequired + " 丝" : ""));
                AddRefill(tool, lines);
            }
            else if (tool.Type != ToolItemType.Red) lines.Add("装备工具；通常不消耗份数，效果按条件触发");
            if (tool is ToolItemStatesLiquid liquid)
            {
                lines.Add(liquid.HasInfiniteRefills ? "储液：无限补充" : "储液余量：" + liquid.LiquidSavedData.RefillsLeft + " / " + liquid.RefillsMax);
                int bottle = Read<int>(liquid, "bottleCost");
                if (bottle > 0) lines.Add("空瓶额外使用会碎瓶；修复另加 " + bottle + (tool.ReplenishResource == ToolItem.ReplenishResources.Shard ? " 甲壳" : " 念珠"));
            }
            if (tool.Type == ToolItemType.Red && usage.ThrowPrefab && usage.ThrowCooldown > 0)
                lines.Add("投掷冷却：" + N(usage.ThrowCooldown) + " 秒（动作时间另计）");
            if (usage.MaxActive > 0)
                lines.Add("同时存在上限：" + usage.MaxActive + (usage.MaxActiveAlt > 0 && usage.MaxActiveAlt != usage.MaxActive ? "；速投：" + usage.MaxActiveAlt : ""));
            if (ItemDetails.CatalogMatches) ToolFacts.Add(tool, lines);
            else AddLivePrefab(tool, lines);
            // These tick counts are the tool's own poison/zap configuration, not a sum
            // of its sub-projectiles. Activation is conditional on the matching imbuement.
            if (tool.Type == ToolItemType.Red && !(tool is ToolItemStatesLiquid) && tool.PoisonDamageTicks > 0)
                lines.Add("附毒命中：" + tool.PoisonDamageTicks + " 次毒伤（需毒囊；不同判定另计）");
            if (tool.Type == ToolItemType.Skill && tool.ZapDamageTicks > 0)
                lines.Add("附电命中：" + tool.ZapDamageTicks + " 次电伤（需附电工具）");
            return lines;
        }
        private static void AddRefill(ToolItem tool, List<string> lines)
        {
            if (tool.ReplenishResource == ToolItem.ReplenishResources.None)
            {
                lines.Add("补充不扣念珠或甲壳；特殊库存规则另计");
                return;
            }
            if (tool.ReplenishUsage == ToolItem.ReplenishUsages.Custom) return;
            float unit = (tool.ReplenishUsage == ToolItem.ReplenishUsages.OneForOne ? 1f
                : (float)Gameplay.ToolReplenishCost / tool.BaseStorageAmount) * tool.ReplenishUsageMultiplier;
            string currency = tool.ReplenishResource == ToolItem.ReplenishResources.Shard ? "甲壳" : "念珠";
            lines.Add("补充单价：" + N(unit) + " " + currency + " / 份（合计取整）");
        }
        private static void AddLivePrefab(ToolItem tool, List<string> lines)
        {
            if (!tool.Usage.ThrowPrefab) return;
            var values = new SortedSet<int>();
            foreach (var hit in tool.Usage.ThrowPrefab.GetComponentsInChildren<DamageEnemies>(true))
            {
                if (hit.useNailDamage || hit.useHeroDamageAffectors) continue;
                var reference = Read<DamageReference>(hit, "damageAsset");
                int damage = reference ? reference.Value : hit.damageDealt;
                if (damage > 0) values.Add(damage);
            }
            if (values.Count > 0) lines.Add("单次命中基础伤害：" + string.Join(" / ", values));
        }
        internal static List<string> Collectable(CollectableItem item, bool preview = false)
        {
            var lines = new List<string>();
            if (!item) return lines;
            if (!preview) lines.Add("持有：" + item.CollectedAmount);
            var responses = AccessTools.Method(item.GetType(), "GetUseResponses").Invoke(item, null) as IEnumerable<CollectableItem.UseResponse>;
            if (responses != null)
                foreach (var response in responses)
                {
                    // The native inventory getter already appends every nonempty
                    // response description. Keep shop previews, but do not repeat
                    // the same reward beneath the native inventory paragraph.
                    if (!preview && !response.Description.IsEmpty) continue;
                    string amount = response.Amount != 0 ? response.Amount.ToString() : response.AmountRange.Start + "～" + response.AmountRange.End;
                    switch (response.UseType)
                    {
                        case CollectableItem.UseTypes.Rosaries: lines.Add("使用获得：" + amount + " 念珠"); break;
                        case CollectableItem.UseTypes.Shards: lines.Add("使用获得：" + amount + " 甲壳"); break;
                        case CollectableItem.UseTypes.GetSilk: lines.Add("使用恢复：" + amount + " 丝"); break;
                        case CollectableItem.UseTypes.ReturnCocoon: lines.Add("使用效果：召回死亡丝茧；每次消耗 1 个"); break;
                    }
                }
            if (item is CollectableItemRelicType relic && relic.RewardAmount > 0)
                lines.Add("每件出售价值：" + relic.RewardAmount + " 念珠");
            int cap = Read<int>(item, "customMaxAmount");
            if (cap > 0) AddCapacity(lines, cap, preview);
            else if (AccessTools.Method(item.GetType(), "IsAtMax").DeclaringType == typeof(CollectableItem)
                && Read<object>(item, "useQuestForCap") == null && Gameplay.ConsumableItemCap > 0)
                AddCapacity(lines, Gameplay.ConsumableItemCap, preview);
            if (item.name == "Tool Pouch&Kit Inv")
            {
                lines.Add("工具袋强化：" + PlayerData.instance.ToolPouchUpgrades + "；每级基础容量 +" + N(Gameplay.ToolPouchUpgradeIncrease * 100) + "%");
                lines.Add("工具包强化：" + PlayerData.instance.ToolKitUpgrades + "；工具伤害倍率 ×" + N(ToolFacts.KitMultiplier));
            }
            return lines;
        }
        private static void AddCapacity(List<string> lines, int cap, bool preview)
        {
            if (!preview && lines.Count > 0)
                lines[0] += " / " + cap;
            else lines.Add("携带上限：" + cap);
        }
        internal static List<string> Crest(ToolCrest crest)
        {
            var lines = new List<string>();
            if (!crest) return lines;
            var slots = crest.Slots ?? new ToolCrest.SlotInfo[0];
            lines.Add("完整插槽：红 " + slots.Count(s => s.Type == ToolItemType.Red) + " / 蓝 " + slots.Count(s => s.Type == ToolItemType.Blue)
                + " / 黄 " + slots.Count(s => s.Type == ToolItemType.Yellow) + " / 丝 " + slots.Count(s => s.Type == ToolItemType.Skill));
            if (crest.HeroConfig)
            {
                var config = crest.HeroConfig;
                // Read this crest's baseline, not the virtual Warrior getter that
                // depends on the currently equipped crest's rage state.
                lines.Add("普通攻击持续：" + N(Read<float>(config, "attackDuration")) + " 秒；冷却：" + N(Read<float>(config, "attackCooldownTime")) + " 秒");
                lines.Add("攻击恢复：" + N(Read<float>(config, "attackRecoveryTime")) + " 秒；快速攻击冷却：" + N(Read<float>(config, "quickAttackCooldownTime")) + " 秒");
            }
            else if (ItemDetails.CatalogMatches && crest.name.StartsWith("Hunter", StringComparison.Ordinal))
            {
                var config = NativeNumbers.DefaultCrest;
                lines.Add("普通攻击持续：" + N(config["attackDuration"]) + " 秒；冷却：" + N(config["attackCooldownTime"]) + " 秒");
                lines.Add("攻击恢复：" + N(config["attackRecoveryTime"]) + " 秒；快速攻击冷却：" + N(config["quickAttackCooldownTime"]) + " 秒");
            }
            switch (crest.name)
            {
                case "Hunter_v2":
                    lines.Add("连击触发：" + Gameplay.HunterComboHits + " 次；伤害 ×" + N(Gameplay.HunterComboDamageMult)); break;
                case "Hunter_v3":
                    lines.Add("连击触发：" + Gameplay.HunterCombo2Hits + " 次；伤害 ×" + N(Gameplay.HunterCombo2DamageMult));
                    lines.Add("再命中 " + Gameplay.HunterCombo2ExtraHits + " 次：伤害 ×" + N(Gameplay.HunterCombo2ExtraDamageMult)); break;
                case "Warrior":
                    lines.Add("狂怒基础持续：" + N(Gameplay.WarriorRageDuration) + " 秒；针刃伤害 ×" + N(Gameplay.WarriorDamageMultiplier)); break;
                case "Wanderer":
                    lines.Add("基础暴击率：" + N(Gameplay.WandererCritChance * 100) + "%；暴击伤害 ×" + N(Gameplay.WandererCritMultiplier)); break;
                case "Reaper":
                    lines.Add("收割状态基础持续：" + N(Gameplay.ReaperModeDuration) + " 秒"); break;
                case "Spell":
                    lines.Add("符文激活伤害倍率：×" + N(Gameplay.SpellCrestRuneDamageMult)); break;
            }
            return lines;
        }
        internal static List<string> Material(MateriumItem item)
        {
            if (!item) return new List<string>();
            return new List<string> { item.IsRequiredForCompletion ? "此条目计入当前模式的材料收集完成度" : "此条目不计入当前模式的材料收集完成度" };
        }
        internal static List<string> Ability(InventoryItemBasic item)
        {
            var lines = new List<string>();
            var desc = Read<object>(item, "description");
            var key = desc == null ? "" : Read<string>(desc, "Key");
            // LocalisedString exposes Key as a property on this build.
            if (desc != null) key = AccessTools.Property(desc.GetType(), "Key")?.GetValue(desc) as string ?? key;
            var pd = PlayerData.instance;
            switch (key)
            {
                case "INV_DESC_THREAD":
                    lines.Add("当前丝量：" + pd.silk + " / " + pd.CurrentSilkMax);
                    lines.Add("自动回丝上限：" + pd.CurrentSilkRegenMax + "；技能消耗：" + pd.SilkSkillCost + " 丝"); break;
                case "INV_DESC_COIN": lines.Add("当前念珠：" + pd.geo); break;
                case "INV_DESC_SHARD": lines.Add("当前甲壳：" + CurrencyManager.GetCurrencyAmount(CurrencyType.Shard)); break;
                case "INV_DESC_SKILL_EVAHEAL":
                    lines.Add(pd.IsAnyCursed ? "诅咒状态限制普通绑定" : "普通绑定消耗：" + N(SilkSpool.BindCost) + " 丝；回复 3 点生命");
                    if (ItemDetails.CatalogMatches) lines.Add("普通绑定阶段：1.2 秒；速绑：0.72 秒（动作另计）"); break;
                case "INV_DESC_SKILL_SPRINT":
                    if (ItemDetails.CatalogMatches) lines.Add("基础地面疾跑速度：20；疾跑工具：30");
                    lines.Add("冲刺冷却：" + N(Hero("DASH_COOLDOWN")) + " 秒；疾跑持续消耗丝"); break;
                case "INV_DESC_SKILL_NEEDOLIN":
                    if (ItemDetails.CatalogMatches) lines.Add("基础演奏耗丝：每 6 秒 1 丝；长演奏另有加速规则"); break;
                case "INV_DESC_SKILL_ASCENT":
                    if (ItemDetails.CatalogMatches) lines.Add("攻击基础伤害：20；战斗增益另计"); break;
            }
            return lines;
        }
    }
}
