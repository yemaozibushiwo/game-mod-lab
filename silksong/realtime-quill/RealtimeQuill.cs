using System;
using BepInEx;
using BepInEx.Configuration;
using GlobalEnums;
using UnityEngine;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Realtime Quill", "0.1.1")]
    public sealed class RealtimeQuill : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.realtimequill";
        private ConfigEntry<bool> featureEnabled;
        private ConfigEntry<float> interval;
        private float nextCheck;
        private PlayerData lastData;
        private GameMap lastMap;
        private int visited = -1, maps = -1, profile = -1;
        private void Awake()
        {
            featureEnabled = Config.Bind("General", "Enabled", true, "Update explored map without resting; requires quill and area map.");
            interval = Config.Bind("General", "IntervalSeconds", 0.5f, "Map update check interval (0.1 to 5 seconds).");
            Logger.LogInfo("Realtime Quill loaded: native map update after exploration, with quill and owned maps.");
        }
        private void Update()
        {
            if (!featureEnabled.Value || Time.unscaledTime < nextCheck) return;
            nextCheck = Time.unscaledTime + Mathf.Clamp(interval.Value, 0.1f, 5f);
            var gm = GameManager.instance;
            if (gm == null || gm.gameMap == null || gm.IsInSceneTransition ||
                gm.GameState != GameState.PLAYING || gm.isPaused) return;
            var data = gm.playerData;
            if (data == null || data.isInventoryOpen || !data.CanUpdateMap || CollectableItemManager.IsInHiddenMode()) return;
            if (!gm.gameMap.HasMapForScene(gm.sceneName, out bool hasSprite) || !hasSprite) return;
            if (ReferenceEquals(lastData, data) && lastMap == gm.gameMap && profile == gm.profileID &&
                visited == data.scenesVisited.Count && maps == data.MapCount && !data.mapUpdateQueued) return;
            try
            {
                // The same update and map/pin refresh used when resting at a bench.
                bool changed = gm.UpdateGameMap();
                lastData = data; lastMap = gm.gameMap; profile = gm.profileID;
                visited = data.scenesVisited.Count; maps = data.MapCount;
                if (changed) Logger.LogDebug("Realtime Quill updated explored map.");
            }
            catch (Exception error)
            {
                nextCheck = Time.unscaledTime + 5f;
                Logger.LogError("Realtime Quill update deferred: " + error);
            }
        }
    }
}
