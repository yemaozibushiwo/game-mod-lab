using System;
using ModLab.Silksong;

// Inputs checked against installed scene bundles, not guessed boss names.
var cases = new (string Scene, string Name, bool Expected)[]
{
    ("Bone_05_boss", "Bone Beast", true),
    ("bone_05_boss", "Bone Beast(Clone)", true),
    ("Bone_05_boss", "Bone Beast NPC", false),
    ("Bellway_01_boss", "Bone Beast NPC", false),
    ("Bone_05_boss", "Beast", false),
    ("Bone_05_boss", "BoneBeast AtkBell R", false),
    ("Bone_01", "Bone Beast", false),
    ("Bone_05_boss", "Bone Flyer", false),
};
foreach (var item in cases)
    if (BossIdentity.IsBellBeast(item.Scene, item.Name) != item.Expected)
        throw new Exception($"Incorrect boss identity: {item.Scene}/{item.Name}");
Console.WriteLine($"PASS: {cases.Length} Bell Beast identity regressions, including transport NPC and attack objects.");
