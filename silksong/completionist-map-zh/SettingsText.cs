using System.Collections.Generic;
using System.Reflection.Emit;
using HarmonyLib;
using Yorai.CompletionistMap;

namespace ModLab.Silksong
{
    // Translate descriptions only. Section names, setting keys and enum values are save identifiers.
    [HarmonyPatch(typeof(ModOptions), "Load")]
    internal static class SettingsText
    {
        private static string CategoryDescription(string category)
        {
            foreach (var filter in MapFilters.All)
                if (filter.DisplayNameCategory == category) return Labels.Category(filter.NameKey) ?? category;
            return category;
        }
        private static readonly Dictionary<string, string> Descriptions = new Dictionary<string, string>
        {
            { "Where to show icons?", "标记显示范围。All：所有区域；CurrentArea：当前区域。" },
            { "When to show icons?", "标记显示条件。Sketched：已探索区域；Mapped：已获得地图；Always：始终显示。" },
            { "Should scene map markers spawn when opening the quickmap?", "打开快速地图时，是否在游戏画面显示收集方向提示。" },
            { "Should scene map markers spawn when entering a new scene?", "进入房间时是否显示收集方向提示。" },
            { "Should player pins be positioned with the mouse cursor?", "是否用鼠标控制地图标记放置位置。使用现有长椅传送时建议关闭。" },
            { "How long should scene map markers last?\n(0 = infinite)", "画面方向提示持续秒数，0 表示持续显示。" },
            { "Allow scene map markers to animate towards their item?", "是否让画面方向提示朝物品位置移动。" },
            { "Control the size of map pins on the detailed map", "完整地图上的收集标记大小倍率。" },
            { "Should flea pins be visible early?", "是否提前显示跳蚤位置。" },
            { "Should compass pin alaways show?", "是否无需装备罗盘就显示玩家位置。已有常驻罗盘插件时可关闭。" },
            { "Should compass pin animate? (bobbing and scaling)", "玩家位置图标是否浮动和缩放。" },
            { "Should map be visible in abyss early?", "是否提前允许在深渊查看地图。" },
            { "Should show save completion percentile early?", "是否提前在存档选择界面显示完成度。" },
            { "What kind of Journal entries to show?", "猎人日志显示方式。None：隐藏；Undiscovered：未发现；Incomplete：未完成研究。" },
            { "How to count journal entries?", "猎人日志统计范围。Everything：全部；OnlyAchievementJournalEntries：仅成就所需。" },
            { "Allow teleporting to pins by right click?\nAlso allows a menu to show up by pressing F2\nYou may get stuck in walls! Just teleport to another place!\nYou can also unstack with Numpad5", "启用模组自带的右键调试传送及 F2 传送菜单。建议保持关闭，继续使用现有长椅传送。" },
            { "Should ignore all reasons except completion?", "调试选项：忽略除已完成之外的标记隐藏条件。正常游玩建议关闭。" },
            { "Should map zone names always show?", "调试选项：始终显示区域内部名称。正常游玩建议关闭。" },
            { "Show ", "显示分类：" }, { "?", "？" }
        };
        private static IEnumerable<CodeInstruction> Transpiler(IEnumerable<CodeInstruction> instructions)
        {
            foreach (var instruction in instructions)
            {
                if (instruction.opcode == OpCodes.Ldstr && Descriptions.TryGetValue((string)instruction.operand, out var text))
                    instruction.operand = text;
                yield return instruction;
                if ((instruction.opcode == OpCodes.Callvirt || instruction.opcode == OpCodes.Call) &&
                    instruction.operand is System.Reflection.MethodInfo method &&
                    method.Name == "get_DisplayNameCategory" && method.DeclaringType == typeof(IMapFilter))
                    yield return new CodeInstruction(OpCodes.Call, AccessTools.Method(typeof(SettingsText), nameof(CategoryDescription)));
            }
        }
    }
}
