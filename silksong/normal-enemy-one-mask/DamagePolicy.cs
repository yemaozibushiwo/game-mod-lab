namespace ModLab.Silksong
{
    internal static class DamagePolicy
    {
        internal static int Apply(int damage, bool enemyAttack, bool bossAttack, bool selfDamage, bool environmentDamage = false)
            => (enemyAttack || environmentDamage) && !bossAttack && !selfDamage && damage > 1 ? 1 : damage;
    }
}
