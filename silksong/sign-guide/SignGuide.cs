using System;
using System.Collections.Generic;
using System.IO;
using BepInEx;
using UnityEngine;

namespace ModLab.Silksong
{
    [BepInPlugin(Id, "Silksong Sign Guide", "0.1.0")]
    public sealed class SignGuide : BaseUnityPlugin
    {
        public const string Id = "modlab.silksong.signguide";
        private const int PerPage = 3;
        private bool enabledGuide, open, reported;
        private int page;
        private Font font;
        private Texture2D background;
        private readonly Dictionary<string, Texture2D> images = new Dictionary<string, Texture2D>();
        private GUIStyle titleStyle, bodyStyle, hintStyle, buttonStyle, cardStyle;
        private bool Paused => PlayerData.instance != null && GameManager.instance && GameManager.instance.isPaused;
        private int PageCount => (SignCatalog.Entries.Length + PerPage - 1) / PerPage;
        private void Awake()
        {
            enabledGuide = Config.Bind("General", "Enabled", true, "Sign glossary on the right of the pause screen. F7 or controller Y toggles it.").Value;
            if (enabledGuide) Logger.LogInfo("Sign Guide loaded: 20 illustrated signs; F7/controller Y while paused; LB/RB or PageUp/PageDown to browse.");
        }
        private void Update()
        {
            if (!enabledGuide || !Paused) { open = false; return; }
            if (Input.GetKeyDown(KeyCode.F7) || Input.GetKeyDown(KeyCode.JoystickButton3)) open = !open;
            if (!open) return;
            if (Input.GetKeyDown(KeyCode.PageUp) || Input.GetKeyDown(KeyCode.JoystickButton4)) page = (page + PageCount - 1) % PageCount;
            if (Input.GetKeyDown(KeyCode.PageDown) || Input.GetKeyDown(KeyCode.JoystickButton5)) page = (page + 1) % PageCount;
        }
        private void EnsureStyles()
        {
            if (bodyStyle != null) return;
            font = Font.CreateDynamicFontFromOSFont(new[] { "Microsoft YaHei", "SimHei", "Arial" }, 22);
            background = new Texture2D(1, 1, TextureFormat.RGBA32, false);
            background.SetPixel(0, 0, new Color(0.025f, 0.035f, 0.045f, 0.97f));
            background.Apply();
            bodyStyle = new GUIStyle(GUI.skin.label) { font = font, fontSize = 22, wordWrap = true, richText = false };
            bodyStyle.normal.textColor = Color.white;
            titleStyle = new GUIStyle(bodyStyle) { fontSize = 27, fontStyle = FontStyle.Bold };
            hintStyle = new GUIStyle(bodyStyle) { fontSize = 18 };
            hintStyle.normal.textColor = new Color(0.75f, 0.8f, 0.85f);
            buttonStyle = new GUIStyle(GUI.skin.button) { font = font, fontSize = 20 };
            cardStyle = new GUIStyle(GUI.skin.box);
            cardStyle.normal.background = background;
            foreach (var entry in SignCatalog.Entries)
            {
                using (var stream = typeof(SignGuide).Assembly.GetManifestResourceStream("ModLab.Signs." + entry.Id + ".png"))
                {
                    if (stream == null) continue;
                    using (var data = new MemoryStream())
                    {
                        stream.CopyTo(data);
                        var texture = new Texture2D(2, 2, TextureFormat.RGBA32, false);
                        if (ImageConversion.LoadImage(texture, data.ToArray(), true)) images[entry.Id] = texture;
                        else Destroy(texture);
                    }
                }
            }
        }
        private void OnGUI()
        {
            if (!enabledGuide || !Paused) return;
            Matrix4x4 previous = GUI.matrix;
            int previousDepth = GUI.depth;
            try
            {
                EnsureStyles();
                float scale = Mathf.Min(Screen.width / 1920f, Screen.height / 1080f);
                if (scale <= 0) return;
                GUI.matrix = Matrix4x4.Scale(new Vector3(scale, scale, 1));
                GUI.depth = -10000;
                float x = Screen.width / scale - 620;
                if (!open)
                {
                    if (GUI.Button(new Rect(x + 170, 90, 420, 45), "路牌说明  F7 / 手柄 Y", buttonStyle)) open = true;
                    return;
                }
                GUI.Box(new Rect(x, 135, 600, 800), GUIContent.none, cardStyle);
                GUI.Label(new Rect(x + 22, 155, 450, 45), "路牌说明", titleStyle);
                if (GUI.Button(new Rect(x + 470, 155, 105, 40), "关闭", buttonStyle)) open = false;
                GUI.Label(new Rect(x + 22, 202, 555, 50), "按图查含义；具体服务与解锁条件以现场提示为准。", hintStyle);
                for (int row = 0; row < PerPage; row++)
                {
                    int index = page * PerPage + row;
                    if (index >= SignCatalog.Entries.Length) break;
                    var entry = SignCatalog.Entries[index];
                    float y = 263 + row * 184;
                    if (images.TryGetValue(entry.Id, out var texture))
                        GUI.DrawTexture(new Rect(x + 22, y + 10, 108, 138), texture, ScaleMode.ScaleToFit, true);
                    GUI.Label(new Rect(x + 148, y, 430, 38), entry.Title, titleStyle);
                    GUI.Label(new Rect(x + 148, y + 42, 425, 137), entry.Description, bodyStyle);
                }
                if (GUI.Button(new Rect(x + 22, 840, 145, 42), "上一页", buttonStyle)) page = (page + PageCount - 1) % PageCount;
                GUI.Label(new Rect(x + 210, 847, 200, 35), (page + 1) + " / " + PageCount, bodyStyle);
                if (GUI.Button(new Rect(x + 430, 840, 145, 42), "下一页", buttonStyle)) page = (page + 1) % PageCount;
                GUI.Label(new Rect(x + 22, 890, 555, 30), "F7 / Y 收起   LB / RB 或 PageUp / PageDown 翻页", hintStyle);
            }
            catch (Exception error)
            {
                open = false;
                if (!reported) { reported = true; Logger.LogWarning("Sign guide unavailable: " + error); }
            }
            finally { GUI.matrix = previous; GUI.depth = previousDepth; }
        }
        private void OnDestroy()
        {
            foreach (var image in images.Values) if (image) Destroy(image);
            if (background) Destroy(background);
            if (font) Destroy(font);
        }
    }
}
