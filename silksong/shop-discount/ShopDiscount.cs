using System;
using System.Collections.Generic;
using System.Reflection;
using BepInEx;
using HarmonyLib;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Shop Discount", "0.1.0")]
    public sealed class ShopDiscount : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.shopdiscount";
        private Harmony harmony;
        private void Awake()
        {
            if (!Config.Bind("General", "Enabled", true, "Shop currency prices at ten percent. Restart after changing.").Value) return;
            harmony = new Harmony(Id);
            try
            {
                harmony.PatchAll(typeof(ShopDiscount).Assembly);
                Logger.LogInfo("Shop Discount loaded: shop currency costs at 10%, rounded up; display, affordability and payment use the same price.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                Logger.LogError("Shop Discount could not patch this game version: " + error);
            }
        }
        private void OnDestroy() => harmony?.UnpatchSelf();
    }

    [HarmonyPatch]
    internal static class DiscountPurchasePrice
    {
        private static IEnumerable<MethodBase> TargetMethods()
        {
            yield return AccessTools.PropertyGetter(typeof(ShopItem), nameof(ShopItem.Cost));
            // Patch the actual interface implementations, never the display wrapper:
            // both the simple shop menu and its payment read these methods.
            var unique = new HashSet<MethodInfo>();
            foreach (var type in typeof(ShopItem).Assembly.GetTypes())
            {
                if (type.IsInterface || type.IsAbstract || !typeof(ISimpleShopItem).IsAssignableFrom(type)) continue;
                var map = type.GetInterfaceMap(typeof(ISimpleShopItem));
                for (int i = 0; i < map.InterfaceMethods.Length; i++)
                    if (map.InterfaceMethods[i].Name == "GetCost" && unique.Add(map.TargetMethods[i]))
                        yield return map.TargetMethods[i];
            }
        }
        private static void Postfix(ref int __result)
        {
            // Read-only result adjustment: repeated UI reads cannot compound the discount.
            if (__result > 0) __result = (int)(((long)__result + 9L) / 10L);
        }
    }
}
