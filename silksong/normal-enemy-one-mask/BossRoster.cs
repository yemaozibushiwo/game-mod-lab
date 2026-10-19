using System;
using System.Collections.Generic;

namespace ModLab.Silksong
{
    // Scene/health names derived from local native boss title encounter data.
    internal static class BossRoster
    {
        private static readonly HashSet<string> Identities = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "ant_19|Bone Flyer Giant",
            "belltown_shrine|Spinner Boss",
            "bellway_centipede_arena|Giant Centipede Coil",
            "bellway_centipede_arena|Giant Centipede Coil (1)",
            "bellway_centipede_arena|Giant Centipede Coil (2)",
            "bellway_centipede_arena|Giant Centipede Coil (3)",
            "bellway_centipede_arena|Giant Centipede Coil (4)",
            "bonetown_boss|Pierce Dmg Receiver",
            "bone_05_boss|Bone Beast",
            "bone_15|Pierce Dmg Receiver",
            "bone_east_08_boss_beastfly|Bone Flyer Giant",
            "bone_east_08_boss_golem|SG_head",
            "bone_east_12|Lace Boss1",
            "bone_east_18b|Bone Hunter Trapper",
            "bone_steel_servant|Abyss Mass",
            "clover_10|Dancer A",
            "clover_10|Dancer B",
            "clover_19|Cloverstag White Boss",
            "cog_dancers_boss|Dancer A",
            "cog_dancers_boss|Dancer B",
            "coral_11|Driller A",
            "coral_27|Coral Conch Driller Giant Solo",
            "coral_29|Zap Core Enemy",
            "coral_33|Garmond Black Threaded Fighter",
            "coral_39|Coral Warrior Grey",
            "coral_judge_arena|Last Judge",
            "crawl_10|Blue Assistant",
            "dock_09|Dock Guard Slasher",
            "dock_09|Dock Guard Thrower",
            "dust_chef|Roachkeeper Chef (1)",
            "greymoor_05_boss|Vampire Gnat",
            "greymoor_08_boss|Vampire Gnat",
            "hang_07|Song Knight",
            "hang_17b|Song Knight",
            "library_13|Tormented Trobbio",
            "library_13|Trobbio",
            "memory_ant_queen|Hunter Queen Boss",
            "memory_coral_tower|Coral King",
            "organ_01|Phantom",
            "peak_07|Pinstress Boss",
            "room_crowcourt_02|Crawfather",
            "shadow_18|Swamp Shaman",
            "shellwood_11b_memory|Flower Queen Boss",
            "shellwood_18|Splinter Queen",
            "shellwood_22|Seth",
            "slab_10b|First Weaver",
            "slab_16b|Slab Fly Broodmother",
            "song_02|Song Knight BattleEncounter",
            "song_04|Song Knight BattleEncounter",
            "song_25|Song Knight BattleEncounter",
            "song_27|Song Knight BattleEncounter",
            "song_tower_01|Lace Boss2 New",
            "tut_03|Mossbone Mother",
            "ward_02_boss|Conductor Boss",
            "weave_03|Mossbone Mother A",
            "weave_03|Mossbone Mother B",
        };
        internal static bool Contains(string scene, string name) => Identities.Contains((scene ?? "") + "|" + (name ?? "").Replace("(Clone)", "").Trim());
    }
}
