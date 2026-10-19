using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using BepInEx;
using BepInEx.Configuration;
using GlobalEnums;
using HarmonyLib;
using HutongGames.PlayMaker.Actions;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Boss Health Bar", "0.1.1")]
    public sealed class BossHealthBar : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.bosshealthbar";
        internal static BossHealthBar Instance;
        private Harmony harmony;
        private ConfigEntry<bool> featureEnabled, showNumbers;
        private ConfigEntry<float> width, bottom;
        private ConfigEntry<string> extraNames;
        private readonly Dictionary<HealthManager, Entry> entries = new Dictionary<HealthManager, Entry>();
        private readonly List<Entry> visible = new List<Entry>();
        private static readonly FieldInfo InitialHP = AccessTools.Field(typeof(HealthManager), "initHp");
        private int sceneHandle = -1;
        private float nextScan;
        private GUIStyle text;
        private bool patchesReady;

        private sealed class Entry
        {
            internal HealthManager Health;
            internal int Maximum;
            internal bool Engaged;
            internal float DisplayRatio = 1f;
            internal bool LoggedVisible;
        }

        private void Awake()
        {
            Instance = this;
            featureEnabled = Config.Bind("General", "Enabled", true, "Display boss health bars. Restart after changing.");
            showNumbers = Config.Bind("Display", "ShowNumbers", true, "Show current / maximum HP and percentage.");
            width = Config.Bind("Display", "Width", 640f, "Bar width at 1920x1080; scales to screen resolution.");
            bottom = Config.Bind("Display", "BottomMargin", 76f, "Distance from bottom at 1920x1080.");
            extraNames = Config.Bind("Detection", "AdditionalBossNames", "", "Optional exact object names, separated by semicolons.");
            if (!featureEnabled.Value) return;
            harmony = new Harmony(Id);
            try
            {
                if (InitialHP == null) throw new MissingFieldException("HealthManager.initHp");
                harmony.PatchAll(typeof(BossHealthBar).Assembly);
                patchesReady = true;
                Logger.LogInfo("Boss Health Bar loaded: bottom HUD, live HP, native boss registration/title detection.");
            }
            catch (Exception error)
            {
                harmony.UnpatchSelf();
                patchesReady = false;
                Logger.LogError("Boss Health Bar could not patch this game version: " + error);
            }
        }

        private static HealthManager ResolveHealth(HealthManager health)
        {
            // Several bosses route limb damage into one shared health pool.
            var visited = new HashSet<HealthManager>();
            while (health && health.SendDamageTo && visited.Add(health)) health = health.SendDamageTo;
            return health;
        }

        private void EnsureScene()
        {
            int handle = SceneManager.GetActiveScene().handle;
            if (handle == sceneHandle) return;
            sceneHandle = handle;
            entries.Clear();
            visible.Clear();
            nextScan = 0f;
        }

        private static bool HasBossTitle(HealthManager health)
        {
            // Only the health object's own FSMs and nearest two ancestors.
            // Do not scan a whole scene root and classify unrelated enemies.
            Transform node = health.transform;
            for (int depth = 0; node && depth < 3; depth++, node = node.parent)
            {
                foreach (var fsm in node.GetComponents<PlayMakerFSM>())
                {
                    if (fsm.FsmStates == null) continue;
                    foreach (var state in fsm.FsmStates)
                        if (state.Actions != null && state.Actions.Any(action => action is DisplayBossTitle)) return true;
                }
            }
            return false;
        }

        private bool IsBoss(HealthManager health)
        {
            if (BossIdentity.IsBellBeast(health.gameObject.scene.name, health.name)) return true;
            var controller = BossSceneController.Instance;
            if (controller)
            {
                if (controller.BossHealthLookup != null && controller.BossHealthLookup.ContainsKey(health)) return true;
                if (controller.bosses != null && controller.bosses.Any(boss => ResolveHealth(boss) == health)) return true;
            }
            string name = BossIdentity.CleanName(health.name);
            return name.IndexOf("Boss", StringComparison.OrdinalIgnoreCase) >= 0 ||
                extraNames.Value.Split(';').Any(extra => extra.Trim().Length > 0 && extra.Trim() == name) ||
                HasBossTitle(health);
        }

        private Entry Track(HealthManager health, bool force)
        {
            health = ResolveHealth(health);
            if (!health) return null;
            if (!entries.TryGetValue(health, out var entry))
            {
                if (!force && !IsBoss(health)) return null;
                entry = new Entry { Health = health };
                entries.Add(health, entry);
                Logger.LogInfo($"Boss tracked: {health.name}; scene={health.gameObject.scene.name}; hp={health.hp}; via={(force ? "title" : "identity/registry/FSM")}");
            }
            int initial = (int)InitialHP.GetValue(health);
            entry.Maximum = Math.Max(entry.Maximum, Math.Max(initial, health.hp));
            return entry;
        }

        internal void BeforeDamage(HealthManager health)
        {
            if (!featureEnabled.Value || !patchesReady) return;
            EnsureScene();
            var entry = Track(health, false);
            if (entry != null) entry.Engaged = true;
        }

        internal void BossTitleShown(DisplayBossTitle action)
        {
            if (!featureEnabled.Value || !patchesReady || action.bossTitle == null || string.IsNullOrEmpty(action.bossTitle.Value)) return;
            EnsureScene();
            var owner = action.Owner;
            if (!owner) return;
            var direct = owner.GetComponentInParent<HealthManager>();
            if (direct)
            {
                var entry = Track(direct, true);
                if (entry != null) entry.Engaged = true;
                return;
            }
            // An arena controller can own the title. Prefer its largest shared
            // health pool rather than treating spawned adds as bosses.
            HealthManager target = null;
            Transform scope = owner.transform;
            // Some titles live on a sibling under the encounter root, e.g.
            // Beast -> Thick Silk Vines Beast -> Boss Scene for Bell Beast.
            for (int depth = 0; scope && depth < 3 && !target; depth++, scope = scope.parent)
            {
                target = scope.GetComponentsInChildren<HealthManager>(true)
                    .Select(ResolveHealth).Where(health => health && health.hp > 0 && !health.isDead)
                    .Distinct().OrderByDescending(health => health.hp).FirstOrDefault();
            }
            if (target)
            {
                var entry = Track(target, true);
                if (entry != null) entry.Engaged = true;
            }
        }

        private void Update()
        {
            if (!featureEnabled.Value || !patchesReady) return;
            EnsureScene();
            var hero = HeroController.instance;
            if (!hero || hero.cState.dead)
            {
                visible.Clear();
                foreach (var entry in entries.Values) entry.Engaged = false;
                return;
            }
            if (Time.unscaledTime >= nextScan)
            {
                nextScan = Time.unscaledTime + 0.5f;
                foreach (var health in HealthManager.EnumerateActiveEnemies())
                {
                    // Bosses can live in additive encounter scenes; their scene
                    // need not be Unity's active scene.
                    if (!health) continue;
                    var entry = Track(health, false);
                    if (entry != null && health.HasTakenDamage()) entry.Engaged = true;
                }
                foreach (var dead in entries.Keys.Where(health => !health).ToArray()) entries.Remove(dead);
            }
            visible.Clear();
            foreach (var entry in entries.Values)
            {
                var health = entry.Health;
                if (!health || !entry.Engaged || !health.isActiveAndEnabled || health.isDead || health.hp <= 0) continue;
                entry.Maximum = Math.Max(entry.Maximum, health.hp);
                float ratio = Mathf.Clamp01((float)health.hp / Math.Max(1, entry.Maximum));
                // Immediately reflect healing/new phase HP; smooth only damage.
                entry.DisplayRatio = ratio >= entry.DisplayRatio ? ratio : Mathf.MoveTowards(entry.DisplayRatio, ratio, Time.unscaledDeltaTime * 1.8f);
                visible.Add(entry);
            }
            visible.Sort((left, right) => left.Health.GetInstanceID().CompareTo(right.Health.GetInstanceID()));
        }

        private void OnGUI()
        {
            if (!featureEnabled.Value || !patchesReady || visible.Count == 0 || Event.current.type != EventType.Repaint) return;
            var gm = GameManager.instance;
            if (!gm || gm.isPaused || gm.GameState != GameState.PLAYING) return;
            float scale = Mathf.Min(Screen.width / 1920f, Screen.height / 1080f);
            float barWidth = Mathf.Clamp(width.Value, 240f, 1400f) * scale;
            float margin = Mathf.Clamp(bottom.Value, 24f, 350f) * scale;
            if (text == null) text = new GUIStyle(GUI.skin.label) { alignment = TextAnchor.MiddleCenter, fontStyle = FontStyle.Bold };
            text.fontSize = Math.Max(12, Mathf.RoundToInt(18f * scale));
            text.normal.textColor = new Color(0.94f, 0.90f, 0.80f);
            Color savedColor = GUI.color;
            int savedDepth = GUI.depth;
            try
            {
                GUI.depth = -100;
                for (int index = 0; index < visible.Count && index < 4; index++)
                {
                    var entry = visible[index];
                    if (!entry.LoggedVisible)
                    {
                        entry.LoggedVisible = true;
                        Logger.LogInfo($"Boss bar drawn: {entry.Health.name}; hp={entry.Health.hp}/{entry.Maximum}");
                    }
                    float x = (Screen.width - barWidth) * 0.5f;
                    float y = Screen.height - margin - index * 60f * scale;
                    var frame = new Rect(x, y, barWidth, 18f * scale);
                    Draw(new Rect(x - 2f * scale, y - 2f * scale, barWidth + 4f * scale, 22f * scale), new Color(0.65f, 0.54f, 0.36f, 0.95f));
                    Draw(frame, new Color(0.06f, 0.04f, 0.05f, 0.95f));
                    Draw(new Rect(x + 2f * scale, y + 2f * scale, (barWidth - 4f * scale) * entry.DisplayRatio, 14f * scale), new Color(0.70f, 0.17f, 0.22f, 0.98f));
                    Draw(new Rect(x + 2f * scale, y + 2f * scale, (barWidth - 4f * scale) * entry.DisplayRatio, 3f * scale), new Color(0.96f, 0.47f, 0.42f, 0.8f));
                    string name = BossIdentity.IsBellBeast(entry.Health.gameObject.scene.name, entry.Health.name)
                        ? "Bell Beast" : BossIdentity.CleanName(entry.Health.name);
                    string value = showNumbers.Value ? $"   {Math.Max(0, entry.Health.hp)} / {entry.Maximum}   {Mathf.RoundToInt(100f * Mathf.Clamp01((float)entry.Health.hp / Math.Max(1, entry.Maximum)))}%" : "";
                    GUI.Label(new Rect(x, y - 28f * scale, barWidth, 26f * scale), name + value, text);
                }
            }
            finally { GUI.color = savedColor; GUI.depth = savedDepth; }
        }

        private static void Draw(Rect rect, Color color)
        {
            GUI.color = color;
            GUI.DrawTexture(rect, Texture2D.whiteTexture);
            GUI.color = Color.white;
        }

        private void OnDestroy()
        {
            harmony?.UnpatchSelf();
            entries.Clear();
            if (Instance == this) Instance = null;
        }
    }

    [HarmonyPatch(typeof(HealthManager), "TakeDamage")]
    internal static class TrackBossDamage
    {
        private static void Prefix(HealthManager __instance) => BossHealthBar.Instance?.BeforeDamage(__instance);
    }

    [HarmonyPatch(typeof(DisplayBossTitle), "OnEnter")]
    internal static class TrackBossTitle
    {
        private static void Postfix(DisplayBossTitle __instance) => BossHealthBar.Instance?.BossTitleShown(__instance);
    }
}
