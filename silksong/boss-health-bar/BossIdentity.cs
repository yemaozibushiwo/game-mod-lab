using System;

namespace ModLab.Silksong
{
    internal static class BossIdentity
    {
        internal static string CleanName(string name) => (name ?? "").Replace("(Clone)", "").Trim();

        internal static bool IsBellBeast(string scene, string name)
        {
            // Verified against the installed bone_05_boss scene: the health
            // object is Bone Beast; the title belongs to its sibling Beast.
            return string.Equals(scene, "Bone_05_boss", StringComparison.OrdinalIgnoreCase) &&
                string.Equals(CleanName(name), "Bone Beast", StringComparison.Ordinal);
        }
    }
}
