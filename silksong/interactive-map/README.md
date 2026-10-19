# Interactive Map 替换记录

2026-10-11 按用户指定，将 Pharloom Atlas 替换为 Pilout 的 [Interactive Map](https://www.nexusmods.com/hollowknightsilksong/mods/420)，下载发布版本 1.1.6、文件 ID 2045。ZIP SHA256 `95253b37fb47a7cec5b9110f7789bf2fdbc6f9b2295e0e24db39d374e0c40d64` 与 Nexus 文件的 VirusTotal 链接一致。作者 DLL 内插件元数据仍写 1.0.0，安装保留原始文件，没有修改 DLL。

安装目录：`D:\SteamLibrary\steamapps\common\Hollow Knight Silksong\BepInEx\plugins\NexusInteractiveMap\SilkSongMapInteractive.dll`。地图、图标、地图数据库等为嵌入资源，安装包只有一个 DLL。插件无硬性 BepInDependency；网站列出的 BepInEx Configuration Manager 用于调整配置，主要地图操作不需要它。保留作者默认小地图：`BepInEx/config/com.silksong.InteractiveMap.cfg`，`General/EnableMinimap=true`。原版界面文字主要为英文，未宣称中文支持。

使用方法：F12 或快速地图键＋跳跃键打开独立地图；Esc／菜单键关闭。手柄左摇杆移动光标，右摇杆平移地图；RB／LB 切换类别模式；跳跃键选择位置、长按显示路径。原有原生地图长椅传送仍使用原生地图的放置键，不在这个独立地图中进行。

旧的 `plugins/dakusan`（PharloomAtlas、SilkDev 及旧模组数据）与两个专用配置文件已归档至 `build/silksong/interactive-map/backups` 对应目录。没有其他 Dakusan DLL 依赖 SilkDev。存档与原配置已备份；现有 BetterMap、BonfireTeleport、RebirthAnywhere 和 ModLab 功能保留。原始下载包保存在忽略的 build 目录，不重新分发。

静态核验：605 个外部方法／字段引用和 13 个具名 Harmony 目标通过；旧插件移出、安装 DLL 哈希及其余插件文件哈希核验完成。报告见 `build/silksong/interactive-map/install-report.json`。新模组独立 UI 通过原生 TogglePauseGame 打开／关闭暂停并设置时间缩放；它不挂钩原生地图 PlaceMarker 方法。此审阅不等于运行时兼容性验证。

按用户要求没有启动游戏。实际打开、关闭地图、暂停恢复、小地图和长椅传送等运行效果仍待游戏内验证。
