using System.Collections.Generic;

namespace ModLab.Silksong
{
    internal static class Labels
    {
        internal static readonly Dictionary<string, string> Categories = new Dictionary<string, string>
        {
            { "Geo", "念珠" }, { "MossBerry", "苔莓" }, { "PickupItem", "物品" },
            { "PickupItemToolMetal", "工艺金属" }, { "PickupItemRelic", "古物" },
            { "PickupItemCollectable", "收集品" }, { "PickupItemLockets", "忆念吊坠" },
            { "PickupItemToolkitUpgrades", "工具袋升级" }, { "PickupItemTool", "工具" },
            { "PickupItemMemento", "纪念品" }, { "PickupItemMaterium", "材料" },
            { "Secret", "隐藏地点" }, { "HeartPiece", "面具碎片" }, { "BreakableWall", "可破坏墙壁" },
            { "Lock", "锁与门" }, { "Battle", "战斗事件" }, { "ExplodeWall", "可炸毁墙壁" },
            { "Collapser", "坍塌地形" }, { "Misc", "其他互动" }, { "SpoolPiece", "丝轴碎片" },
            { "Lever", "拉杆" }, { "PollipHeart", "波利普之心" }, { "ShellShard", "甲壳碎片" },
            { "RingLineSwitch", "拉环机关" }, { "Chest", "宝箱" }, { "Propeller", "风扇机关" },
            { "OneWayUp", "上升通道" }, { "PillarDrop", "可破坏柱子" }, { "JournalEntries", "猎人日志" },
            { "TransitionPoint", "区域出入口" }, { "CoreAbility", "能力" }, { "Crest", "纹章" },
            { "SilkHeart", "丝心" }, { "Quests", "任务" }, { "SilkEaters", "噬丝虫" }, { "VoidMasses", "虚空团块" }
        };
        internal static string Category(string key) => key != null && Categories.TryGetValue(key, out var text) ? text : null;
        private static readonly Dictionary<string, string> Texts = new Dictionary<string, string>
        {
            { "Rosary Cache", "念珠藏处" }, { "Geo Rock", "念珠矿脉" },
            { "Breakable Int", "可破坏物" }, { "Breakable Misc", "可破坏物" },
            { "Breakable Wall", "可破坏墙壁" }, { "Custom Entry", "特殊收集点" },
            { "Heart Piece", "面具碎片" }, { "Silk Spool", "丝轴碎片" }, { "Silk Grub", "噬丝虫" },
            { "Silk Heart", "丝心" }, { "Tool Pouch Pickup", "工具袋升级" },
            { "Simple Key", "简易钥匙" }, { "Ward Key", "牢房钥匙" }, { "Moss Berry", "苔莓" },
            { "Bench", "长椅" }, { "Quest_Board", "心愿板" }, { "Flea", "跳蚤" }
        };
        internal static string Text(string key) => key != null && Texts.TryGetValue(key, out var text) ? text : null;
    }
}
