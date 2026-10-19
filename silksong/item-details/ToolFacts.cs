using System.Collections.Generic;
using BepInEx.Bootstrap;
using GlobalSettings;
using UnityEngine;

namespace ModLab.Silksong
{
    internal static class ToolFacts
    {
        internal static float KitMultiplier => 1 + PlayerData.instance.ToolKitUpgrades * Gameplay.ToolKitDamageIncrease;
        private static string N(float v) => ItemDetails.Number(v);
        private static float D(string key) => NativeNumbers.Damage[key];
        private static float E(string key) => NativeNumbers.Effect[key];
        private static float H(string key) => NativeNumbers.Hero[key];
        private static void Damage(List<string> lines, string reference, string label = "单次基础伤害", bool kit = true)
        {
            float damage = D(reference);
            lines.Add(label + "：" + N(damage) + (kit && KitMultiplier != 1 ? "；工具包后 " + Mathf.RoundToInt(damage * KitMultiplier) : ""));
        }
        private static void NeedleDamage(List<string> lines, float multiplier)
            => lines.Add("单次针刃倍率：×" + N(multiplier) + " → 基础 " + Mathf.RoundToInt(PlayerData.instance.nailDamage * multiplier) + "（战斗增益另计）");
        private static void FixedDamage(List<string> lines, string tool, string label)
        {
            float damage = NativeNumbers.FixedToolDamage[tool];
            lines.Add(label + "：" + N(damage) + (KitMultiplier != 1 ? "；工具包后 " + Mathf.RoundToInt(damage * KitMultiplier) : ""));
        }
        internal static void Add(ToolItem tool, List<string> lines)
        {
            // Names are immutable saved-item keys, independent of display language.
            // Reference values are generated from Damages/Profiles, not serialized stale
            // damageDealt defaults. Conditional effects are described separately.
            switch (tool.name)
            {
                case "Straight Pin": Damage(lines, "Tool Pin"); break;
                case "Tri Pin": Damage(lines, "Tool TriPin", "每根针基础伤害"); lines.Add("多根针分别判定；不保证全部命中同一目标"); break;
                case "Tack": Damage(lines, "Tool Tack", "每个陷阱基础伤害"); break;
                case "Shakra Ring": Damage(lines, "Hero Shakra Ring"); lines.Add("往返命中分别计算，不是整次投掷总伤害"); break;
                case "Harpoon": Damage(lines, "Fisherpin"); break;
                case "Conch Drill": Damage(lines, "Hero Conch Projectile", "每段基础伤害"); lines.Add("钻头判定最多 6 次；每次命中间隔 5 个物理帧"); break;
                case "Cogwork Flier": Damage(lines, "Clockwork Hatchling"); break;
                case "Cogwork Saw": Damage(lines, "Tool Wheel", "每段基础伤害"); lines.Add("判定最多 7 次；同一判定间隔 10 个物理帧"); break;
                case "Curve Claws": Damage(lines, "Curve Claw", "每段基础伤害"); lines.Add("向外飞行阶段 0.8 秒；滞留阶段 3 秒"); break;
                case "Curve Claws Upgraded": Damage(lines, "Curve Claw Upgraded", "每段基础伤害"); lines.Add("向外飞行阶段 0.8 秒；滞留阶段 3 秒"); break;
                case "Sting Shard":
                    Damage(lines, "Tool Barb", "投掷／主体基础伤害"); Damage(lines, "Tool Barb Spine", "每根刺基础伤害"); break;
                case "Pimpilo": Damage(lines, "Tool_pinpilo_explosion DamageEnemies", "爆炸基础伤害"); lines.Add("原生爆炸对角色也有伤害；距离与命中条件另计"); break;
                case "Dustpilo": lines.Add("尘雾每跳基础伤害：" + N(E("Dust Cloud.damageAmount")) + "；附毒 " + N(E("Poison Dust Cloud.damageAmount")));
                    lines.Add("尘雾跳伤间隔：" + N(E("Dust Cloud.delayPerHit")) + " 秒；受工具包加成"); break;
                case "Screw Attack": Damage(lines, "Screw Attack", "钻击每段基础伤害"); lines.Add("每次落地／命中消耗 1 份；同一判定间隔 6 个物理帧"); break;
                case "Silk Snare": Damage(lines, "Hero Silk Snare Loop Damager", "套索近身基础伤害");
                    Damage(lines, "Silk Snare", "套索落地基础伤害"); lines.Add("施放消耗 1 份；维持过程会继续扣丝"); break;
                case "Lightning Rod": Damage(lines, "Tool Lightning Rod Throw Damager", "投掷基础伤害");
                    Damage(lines, "lightning_rod_explode DamageEnemies", "电击每段基础伤害"); lines.Add("每次投掷消耗 1 份；可切换投掷状态"); break;
                case "Rosary Cannon": FixedDamage(lines, tool.name, "每颗念珠弹基础伤害"); lines.Add("每发消耗 1 弹；转身射击消耗 2 弹；每弹补充 1 念珠");
                    lines.Add("常规射击循环间隔 0.1 秒；散射弹分别判定"); break;
                case "WebShot Forge": Damage(lines, "WebShot Bullet F", "每弹基础伤害"); break;
                case "WebShot Architect": Damage(lines, "WebShot Bullet A", "每弹基础伤害"); lines.Add("每次发射 3 弹；单弹分别判定"); break;
                case "WebShot Weaver": Damage(lines, "WebShot Bullet W", "狙击基础伤害"); lines.Add("额外消耗：每次 1 丝"); break;
                case "Extractor": lines.Add("工具不按份数消耗；效果要求目标满足提取条件"); break;
                case "Flintstone": lines.Add("火焰附魔持续：" + N(E("Fire Nail.Duration")) + " 秒；针刃伤害 ×" + N(E("Fire Nail.NailDamageMultiplier"))); break;
                case "Lifeblood Syringe": lines.Add("每次注射消耗 1 份；补充每份消耗 1 单位储液");
                    lines.Add("附毒时转为紫色生命；已满时按原生规则处理"); break;
                case "Flea Brew": lines.Add("每次饮用消耗 1 份；补充每份消耗 1 单位储液");
                    lines.Add("加速基础持续：" + N(H("QUICKENING_DURATION")) + " 秒；跑动速度 " + N(H("QUICKENING_RUN_SPEED")) + "；步行 " + N(H("QUICKENING_WALK_SPEED"))); break;
                case "Silk Spear": NeedleDamage(lines, 3f); lines.Add("招式结束冷却：0.25 秒；穿透命中分别判定"); break;
                case "Silk Charge": NeedleDamage(lines, 2.75f); lines.Add("招式结束冷却：0.4 秒"); break;
                case "Silk Bomb": NeedleDamage(lines, 2.1f); lines.Add("再次连放仍扣当前技能丝量；结束冷却 0.7 秒"); break;
                case "Thread Sphere": NeedleDamage(lines, 0.75f); lines.Add("基础持续阶段 1.2 秒；维持／追加施放另耗丝");
                    lines.Add("同一判定间隔 6 个物理帧；结束冷却 0.4 秒"); break;
                case "Silk Boss Needle": Damage(lines, "Silk Boss Needle", "每根针基础伤害", false); lines.Add("每根针分别判定；结束冷却 0.1 秒"); break;
                case "Parry": lines.Add("消耗在进入反击动作时扣除；后续命中条件按反击结果判断");
                    lines.Add("反击冲刺基础伤害：15；工具包后 " + Mathf.RoundToInt(15 * KitMultiplier));
                    lines.Add("后续针刃判定：×0.75 → 基础 " + Mathf.RoundToInt(PlayerData.instance.nailDamage * 0.75f) + "（战斗增益另计）"); break;
                case "Lava Charm": lines.Add("熔岩防护冷却：" + N(Gameplay.LavaBellCooldownTime) + " 秒"); break;
                case "Sprintmaster": lines.Add("地面疾跑基础速度：20 → 30（提高 50%）"); break;
                case "Multibind": lines.Add("普通连续绑定：每轮回复 2 点；可连续 2 轮");
                    lines.Add("战士／巫师纹章对应回复上限：3 → 4"); break;
                case "Longneedle": lines.Add("针刃判定范围：横向 ×" + N(Gameplay.LongNeedleMultiplier.x) + "；纵向 ×" + N(Gameplay.LongNeedleMultiplier.y)); break;
                case "Magnetite Dice": lines.Add("幸运修正：×1.1；作用于支持幸运判定的效果");
                    lines.Add("原生磁吸启动延迟倍率：×0.7"); break;
                case "Barbed Wire": lines.Add("针刃伤害 ×" + N(Gameplay.BarbedWireDamageDealtMultiplier) + "；原生承伤 ×" + N(Gameplay.BarbedWireDamageTakenMultiplier)); break;
                case "Dazzle Bind": AddDazzle(lines, false); break;
                case "Dazzle Bind Upgraded": AddDazzle(lines, true); break;
                case "Revenge Crystal": Damage(lines, "Revenge Crystal Hornet", "反击附加基础伤害");
                    lines.Add("受伤后反击窗口：" + N(H("REVENGE_WINDOW_TIME")) + " 秒"); break;
                case "Thief Claw": lines.Add("每次成功偷取：念珠 " + N(Gameplay.ThiefPickGeoSteal.Start * 100) + "～" + N(Gameplay.ThiefPickGeoSteal.End * 100) + "%");
                    lines.Add("甲壳偷取范围：" + Gameplay.ThiefPickShardSteal.Start + "～" + Gameplay.ThiefPickShardSteal.End); break;
                case "Bone Necklace": lines.Add("敌人基础甲壳掉落额外 +" + N(Gameplay.BoneNecklaceShellshardIncrease * 100) + "%（额外部分向上取整）"); break;
                case "Brolly Spike": Damage(lines, "Tool_brolly_spike", "伞尖单次基础伤害"); break;
                case "White Ring": lines.Add("自动回丝上限 +" + Gameplay.WhiteRingSilkRegenIncrease + "；回丝间隔 ×" + N(Gameplay.WhiteRingSilkRegenTimeMultiplier)); break;
                case "Wallcling": lines.Add("墙面抓附按原生条件生效；不增加攻击伤害"); break;
                case "Shell Satchel": lines.Add("有限工具容量：基础数量额外 +" + N(Gameplay.ShellSatchelToolIncrease * 100) + "%（不影响禁止扩容的工具）"); break;
                case "Wisp Lantern": Damage(lines, "Hero Wisp Lantern", "每个幽光基础伤害"); lines.Add("附近有可追踪敌人时自动生成幽光"); break;
                case "Poison Pouch": lines.Add("基础毒伤：每跳 " + N(E("Poison.damageAmount")) + "；间隔 " + N(Gameplay.PoisonPouchDamageTag.DelayPerHit) + " 秒");
                    lines.Add("毒伤受工具包加成；次数由具体工具判定决定"); break;
                case "Pinstress Tool": lines.Add("针刃蓄力：" + N(H("NAIL_CHARGE_TIME")) + " → " + N(H("NAIL_CHARGE_TIME_QUICK")) + " 秒"); break;
                case "Quick Sling": lines.Add("可用时自动衔接再次投掷；追加投掷仍正常扣份数"); break;
                case "Musician Charm": lines.Add("需针琴效果范围 ×" + N(Gameplay.MusicianCharmNeedolinRangeMult) + "；耗丝间隔 ×" + N(Gameplay.MusicianCharmSilkDrainTimeMult)); break;
                case "Flea Charm": lines.Add("满血时丝技能消耗：4 → 3 丝；未满血时仍为 4"); break;
                case "Scuttlebrace": lines.Add("原生闪避动作有效期间避开适用伤害；动作条件按原说明"); break;
                case "Reserve Bind": lines.Add("无丝紧急绑定消耗 1 份；该次绑定丝消耗为 0"); break;
                case "Bell Bind": FixedDamage(lines, tool.name, "护盾判定基础伤害"); lines.Add("绑定护盾生效时可挡下适用命中；保护范围按原生条件判断"); break;
                case "Dead Mans Purse": lines.Add("原生死亡保留比例：" + N(Gameplay.DeadPurseHoldPercent * 100) + "%");
                    if (Chainloader.PluginInfos.ContainsKey("modlab.silksong.keeprosaries")) lines.Add("当前另有死亡保留念珠模组；以该模组规则为准"); break;
                case "Maggot Charm": lines.Add("浸水状态变化间隔：" + N(Gameplay.MaggotCharmHealthLossTime) + " 秒；每次入水推进 " + N(Gameplay.MaggotCharmEnterWaterAddTime) + " 秒"); break;
                case "Thief Charm": lines.Add("小／中／大念珠额外：+" + N(Gameplay.ThiefCharmGeoSmallIncrease * 100) + "% / +" + N(Gameplay.ThiefCharmGeoMedIncrease * 100) + "% / +" + N(Gameplay.ThiefCharmGeoLargeIncrease * 100) + "%");
                    lines.Add("受击掉钱另有随机范围；不保证总收益固定"); break;
                case "Mosscreep Tool 1": lines.Add("丝未满时，每累计 2 次适用受击获得 1 丝"); break;
                case "Mosscreep Tool 2": lines.Add("丝未满时，每累计 2 次适用受击获得 2 丝"); break;
                case "Zap Imbuement": lines.Add("丝技能伤害 ×" + N(Gameplay.ZapDamageMult) + "；电伤每跳 " + N(E("Zap.damageAmount")));
                    lines.Add("电伤起始延迟 " + N(Gameplay.ZapDamageTag.StartDelay) + " 秒；间隔 " + N(Gameplay.ZapDamageTag.DelayPerHit) + " 秒"); break;
                case "Fractured Mask": lines.Add("适用致命一击后保留 1 点生命；触发消耗该工具库存"); break;
                case "Rosary Magnet": lines.Add("原生拾取磁吸；当前自动吸取模组另有全场吸取规则"); break;
                case "Quickbind": lines.Add("普通绑定阶段时间 ×0.6：1.2 → 0.72 秒（特殊纹章另计）"); break;
                case "Spool Extender": lines.Add("丝量上限增加：" + Gameplay.SpoolExtenderSilk); break;
                case "Weighted Anklet": lines.Add("受伤无敌时长 ×" + N(Gameplay.WeightedAnkletDmgInvulnMult) + "；击退 ×" + N(Gameplay.WeightedAnkletDmgKnockbackMult)); break;
                case "Compass": lines.Add(Chainloader.PluginInfos.ContainsKey("modlab.silksong.alwayscompass") ? "当前罗盘模组已常驻，无需装备" : "装备后在已拥有的地图显示当前位置"); break;
            }
        }
        private static void AddDazzle(List<string> lines, bool upgraded)
        {
            string suffix = upgraded ? "_upgraded" : "";
            float normal = D("hero_dazzle_flash" + suffix);
            float spell = D("hero_dazzle_flash" + suffix + "_shaman");
            float witch = D(upgraded ? "hero_dazzle_flash_witchy_upgraded" : "hero_dazzle_flash_witchy");
            lines.Add("绑定爆发基础伤害：普通 " + N(normal) + " / 法术纹章 " + N(spell) + " / 巫师 " + N(witch));
        }
    }
}
