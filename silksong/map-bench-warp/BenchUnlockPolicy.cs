namespace ModLab.Silksong
{
    internal static class BenchUnlockPolicy
    {
        internal static bool IsEligible(bool visible, bool locked, bool pluginVisited, bool nativeRoomVisited, bool encountered, bool currentRespawn)
            => visible && !locked && (pluginVisited || nativeRoomVisited || encountered || currentRespawn);
    }
}
