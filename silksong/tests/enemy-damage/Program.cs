using System;
using ModLab.Silksong;

var cases = new (int Damage, bool Enemy, bool Boss, bool Self, int Expected)[] {
    (2, true, false, false, 1), (3, true, false, false, 1),
    (1, true, false, false, 1), (0, true, false, false, 0),
    (2, true, true, false, 2), (3, true, true, false, 3),
    (2, false, false, false, 2), (2, true, false, true, 2)
};
foreach (var item in cases)
    if (DamagePolicy.Apply(item.Damage, item.Enemy, item.Boss, item.Self) != item.Expected)
        throw new Exception($"Damage policy regression: {item}");
foreach (var item in new (int Damage, bool Boss, bool Self, int Expected)[] {
    (2, false, false, 1), (3, false, false, 1), (0, false, false, 0),
    (2, true, false, 2), (2, false, true, 2)
})
    if (DamagePolicy.Apply(item.Damage, false, item.Boss, item.Self, environmentDamage: true) != item.Expected)
        throw new Exception($"Environmental damage regression: {item}");
if (!BossRoster.Contains("Bone_05_boss", "Bone Beast") ||
    !BossRoster.Contains("bone_05_boss", "Bone Beast(Clone)") ||
    BossRoster.Contains("Bellway_01_boss", "Bone Beast NPC") ||
    BossRoster.Contains("Bone_01", "Bone Beast"))
    throw new Exception("Bell Beast damage exception regression.");
Console.WriteLine("PASS: 13 damage cases and 4 boss identity cases, including ordinary/boss/environment/self damage.");
