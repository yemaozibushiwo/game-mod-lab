using System;
namespace ModLab.Silksong
{
    internal static class ShardPolicy
    {
        internal static int LimitAddition(int current, int amount) => amount <= 0 ? amount :
            (int)Math.Min((long)amount, Math.Max(0L, (long)int.MaxValue - current));
    }
}
