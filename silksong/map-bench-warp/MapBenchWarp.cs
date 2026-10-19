using System;
using System.Collections;
using System.Collections.Generic;
using System.Runtime.CompilerServices;
using Benchwarp;
using Benchwarp.Benches;
using Benchwarp.Components;
using BepInEx;
using HarmonyLib;
using UnityEngine;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Map Bench Warp", "0.1.3")]
    [BepInDependency("io.github.homothetyhk.benchwarp", "1.2.0")]
    public sealed class MapBenchWarp : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.mapbenchwarp";
        internal static MapBenchWarp Instance;
        private Harmony harmony;
        private Dictionary<string, BenchData> bindings;
        private GameMap cachedMap;
        private sealed class PinTarget { internal MapPin Pin; internal SpriteRenderer Sprite; internal BenchData Bench; internal GameMapScene Room; }
        private readonly List<PinTarget> pins = new List<PinTarget>();
        private bool busy;
        private sealed class LabelState { internal string NativeText; }
        private readonly ConditionalWeakTable<MapMarkerMenu, LabelState> labels = new ConditionalWeakTable<MapMarkerMenu, LabelState>();
        private void Awake()
        {
            if (!Config.Bind("General", "Enabled", true, "Warp from map marker cursor at known bench pins. Restart after changing.").Value) return;
            Instance = this;
            try
            {
                bindings = MapBenchBindings.Create();
                harmony = new Harmony(Id);
                harmony.PatchAll(typeof(MapBenchWarp).Assembly);
                Logger.LogInfo("Map Bench Warp loaded: " + bindings.Count + " map pin bindings; confirm at bench to warp.");
            }
            catch (Exception error)
            {
                harmony?.UnpatchSelf(); Instance = null;
                Logger.LogError("Map Bench Warp failed: " + error);
            }
        }
        private void OnDestroy() { harmony?.UnpatchSelf(); if (Instance == this) Instance = null; }
        private static string PinPath(Transform pin, Transform root)
        {
            var names = new List<string>();
            for (var t = pin; t != null && t != root; t = t.parent) names.Add(t.name);
            names.Reverse(); return string.Join("/", names);
        }
        private PinTarget FindTarget(MapMarkerMenu menu)
        {
            var gm = GameManager.instance;
            if (gm == null || gm.gameMap == null || gm.IsInSceneTransition || menu.placementBox == null || menu.placementCursor == null || !menu.placementCursor.activeInHierarchy) return null;
            // Select from visible destination pins. The hero's current room may
            // have no map even while the player is viewing an owned area map.
            PinTarget nearest = null; float nearestDistance = float.MaxValue;
            Vector2 cursor = menu.placementBox.transform.position;
            if (cachedMap != gm.gameMap)
            {
                cachedMap = gm.gameMap; pins.Clear();
                foreach (var pin in cachedMap.GetComponentsInChildren<MapPin>(true))
                    if (bindings.TryGetValue(PinPath(pin.transform, cachedMap.transform), out var bench))
                        pins.Add(new PinTarget { Pin = pin, Sprite = pin.GetComponentInChildren<SpriteRenderer>(true), Bench = bench, Room = pin.GetComponentInParent<GameMapScene>() });
            }
            foreach (var entry in pins)
            {
                var pin = entry.Pin;
                if (pin == null || !pin.IsActive || !pin.gameObject.activeInHierarchy) continue;
                var sprite = entry.Sprite;
                if (sprite == null || !sprite.enabled) continue;
                Vector2 centre = sprite.bounds.center;
                float radius = Mathf.Max(sprite.bounds.extents.x, sprite.bounds.extents.y) * 1.8f;
                float distance = Vector2.Distance(cursor, centre);
                if (radius <= 0f || distance > radius || distance >= nearestDistance) continue;
                nearest = entry; nearestDistance = distance;
            }
            return nearest;
        }
        private bool CanWarp(PinTarget target)
        {
            var bench = target.Bench;
            var settings = BenchwarpPlugin.SaveSettings;
            var info = bench.RespawnInfo.GetRespawnInfo();
            var pd = PlayerData.instance;
            bool nativeRoomVisited = (target.Room != null && target.Room.IsVisited) ||
                (pd.scenesVisited != null && pd.scenesVisited.Contains(info.SceneName));
            bool encountered = pd.scenesEncounteredBench != null && pd.scenesEncounteredBench.Contains(info.SceneName);
            bool eligible = BenchUnlockPolicy.IsEligible(target.Pin != null && target.Pin.IsActive && target.Pin.gameObject.activeInHierarchy,
                settings.IsLocked(bench.Key), settings.IsVisited(bench.Key), nativeRoomVisited, encountered, info.IsCurrentRespawn());
            if (!eligible) return false;
            if (!settings.IsVisited(bench.Key))
            {
                settings.SetVisited(bench.Key, true);
                Logger.LogInfo("Imported native map bench access: " + bench.MenuArea + "/" + bench.BenchName);
            }
            return settings.IsVisited(bench.Key);
        }
        internal void RefreshLabel(MapMarkerMenu menu)
        {
            if (menu.actionText == null) return;
            var state = labels.GetValue(menu, _ => new LabelState());
            string text = menu.actionText.text;
            if (text != "传送" && text != "长椅未解锁" && text != "传送中…") state.NativeText = text;
            var target = FindTarget(menu);
            if (target != null) menu.actionText.text = busy ? "传送中…" : CanWarp(target) ? "传送" : "长椅未解锁";
            else if (state.NativeText != null) menu.actionText.text = state.NativeText;
        }
        internal bool HandleConfirm(MapMarkerMenu menu)
        {
            if (busy) return false;
            var target = FindTarget(menu);
            if (target == null) return true; // Normal markers remain available away from benches.
            if (CanWarp(target)) { busy = true; StartCoroutine(Warp(menu, target.Bench)); }
            else Logger.LogInfo("Map warp denied: unrecorded/locked bench " + target.Bench.BenchName);
            return false; // No marker or marker charge is consumed at a bench.
        }
        private IEnumerator Warp(MapMarkerMenu menu, BenchData target)
        {
            var gm = GameManager.instance;
            menu.Close();
            gm.inventoryFSM.SendEvent("INVENTORY CANCEL");
            float timeout = Time.unscaledTime + 3f;
            while (PlayerData.instance.isInventoryOpen && Time.unscaledTime < timeout) yield return null;
            if (PlayerData.instance.isInventoryOpen || gm.IsInSceneTransition)
            {
                busy = false; Logger.LogWarning("Map warp cancelled: inventory did not close or scene transition started."); yield break;
            }
            if (gm.IsGamePaused()) yield return gm.PauseGameToggle(false);
            SaveAndReload(gm, target);
        }
        private void SaveAndReload(GameManager gm, BenchData target)
        {
            var oldRespawn = RespawnInfo.FromPlayerData();
            var pd = PlayerData.instance; bool oldAtBench = pd.GetBool("atBench");
            try
            {
                if (!target.MenuSetBench()) { busy = false; return; }
                pd.SetBool("atBench", false);
                int profile = gm.profileID;
                Logger.LogInfo("Map warp requested: " + target.MenuArea + "/" + target.BenchName);
                gm.SaveGame(ok =>
                {
                    try
                    {
                        if (ok)
                        {
                            // In-game reload must not call UIManager.ContinueGame: that path
                            // stops menu input and accesses destroyed title-menu objects.
                            gm.LoadGame(profile, loaded =>
                            {
                                try
                                {
                                    if (loaded) gm.StartCoroutine(gm.RunContinueGame(false));
                                    else { oldRespawn.SetRespawn(); pd.SetBool("atBench", oldAtBench); Logger.LogError("Map warp cancelled: reload failed."); }
                                }
                                catch (Exception error) { Logger.LogError("Map warp resume failed: " + error); }
                                finally { busy = false; }
                            });
                        }
                        else { oldRespawn.SetRespawn(); pd.SetBool("atBench", oldAtBench); Logger.LogError("Map warp cancelled: save failed; original respawn restored."); }
                    }
                    catch (Exception error) { busy = false; Logger.LogError("Map warp load failed: " + error); }
                    finally { if (!ok) busy = false; }
                });
            }
            catch (Exception error)
            {
                oldRespawn.SetRespawn(); pd.SetBool("atBench", oldAtBench); busy = false;
                Logger.LogError("Map warp cancelled: " + error);
            }
        }
    }
    [HarmonyPatch(typeof(MapMarkerMenu), "PlaceMarker")]
    internal static class ConfirmMapWarp { private static bool Prefix(MapMarkerMenu __instance) => MapBenchWarp.Instance == null || MapBenchWarp.Instance.HandleConfirm(__instance); }
    [HarmonyPatch(typeof(MapMarkerMenu), "RemoveMarker")]
    internal static class ConfirmMapWarpOverMarker { private static bool Prefix(MapMarkerMenu __instance) => MapBenchWarp.Instance == null || MapBenchWarp.Instance.HandleConfirm(__instance); }
    [HarmonyPatch(typeof(MapMarkerMenu), "Update")]
    internal static class ShowMapWarpAction { private static void Postfix(MapMarkerMenu __instance) => MapBenchWarp.Instance?.RefreshLabel(__instance); }
    [HarmonyPatch(typeof(GUIController), "Update")]
    internal static class HidePauseWarpPanel
    {
        // Leave the backend's initially-hidden GUI idle, instead of repeatedly
        // activating/deactivating its menu canvas while the native menu runs.
        private static bool Prefix() => MapBenchWarp.Instance == null;
    }
}
