# Nexus 地图功能替代方案（已安装并加载）

用户要求优先研究现有 Nexus 模组，恢复地图长椅传送和羽毛笔实时更新。此前自行实现的地图传送连续发生卡死，目前保持停用；停用仅是临时处理，功能恢复仍未完成。

## 原作者发布

- [Bonfire Teleport](https://www.nexusmods.com/hollowknightsilksong/mods/156?tab=files)：kassent，v1.0.5，文件 ID 2320。地图进入标记放置模式，对准已解锁长椅并按放置键即可传送，符合用户选择的交互。v1.0.3 修复背包未完全关闭的问题，v1.0.4 改进传送流程及第三幕目标位置，v1.0.5 修复钢魂罪途长椅。
- [Better Map](https://www.nexusmods.com/hollowknightsilksong/mods/433?tab=files)：同作者，v1.0.2，文件 ID 1892。支持进入场景后实时更新地图；功能可单独配置。安装时只选择用户要求的实时更新，关闭自动解锁区域地图及额外全地图功能，具体配置键需取得 DLL 后核实。

## 兼容性与当前状态

本机游戏 1.0.30000，BepInEx 5.4.23.4。作者安装说明使用 BepInEx 5.4.23.3。版本说明与评论不等于本机兼容性已验证。

[传送评论区](https://www.nexusmods.com/hollowknightsilksong/mods/156?tab=posts)存在 2026 年游戏更新后无法正确传送的报告，也有可用报告。必须取得原始发布包后检查调用接口和当前预补丁兼容性，并进行实际传送、重新开关菜单、无地图区域菜单验证，不能直接宣称稳定。

2026-10-06 用户完成 Nexus 登录后，从原作者 Files 页面下载并安装两个原始 DLL，未修改原版文件。压缩包 SHA256 与 Nexus 公示的 VirusTotal 文件链接哈希一致：Bonfire Teleport `10659ff25b9f1b672a055f913e340b78d02a886ae7aa2c89ba90c62aabfb2559`，Better Map `bc908d23a721cf927d07b9d00a52ee3afc107e74c8424dd4632d5bbe3f3dcd86`。

本地检查确认 Bonfire Teleport 在两次 UI CANCEL 后发送背包 BACK，等待 inventoryFSM 状态为 Closed，再设置 tempRespawnScene/tempRespawnMarker/tempRespawnType，调用 ReadyForRespawn(false)。完成进入场景后补发代理 FSM 事件。它不使用之前自制插件的 LoadGame/RunContinueGame 流程。该差异解释了替换的理由，但不是旧卡死根因已经完全证实。

Better Map 挂钩 OnOpeningInventory 与 TryOpenQuickMap，在打开地图前调用 UpdateGameMap。配置仅启用 AutoUpdateSceneMaps，关闭 AutoUnlockAreaMaps、DisplayVisitedScenesOnly、UnlockFullMapFeatures、PersistentCompassEffect；已有独立常驻罗盘继续工作。

Verify-Interfaces.ps1 核验 155 个外部方法/字段引用通过。Install.ps1 备份存档，按旧包清单及文件哈希移出 Benchwarp 依赖、SilksongPrepatcher 与 MonoDetour，保留 BepInEx 5.4.23.4 与其他六个 ModLab 插件。备份及停用位置记录：build/silksong/nexus/install-backup/20261006000954。

启动游戏后日志确认 BetterMap 1.0.2、BonfireTeleport 1.0.5 及其他六个插件正常加载，Chainloader startup complete，无 Harmony 加载异常。启动时仍有 BepInEx Unable to start Unity log writer 提示，Player.log 正常生成。此结果仅确认启动加载；实际传送、目标落点、菜单恢复及无地图区域还待用户游戏内验证。

同一次运行中，用户操作产生 Bonetown -> Bellway_03 -> Bone_East_15 两次传送日志；两次均通过背包关闭等待并发起原生换场景。第二次来自 Bellway_03 的标记放置调用，证明首次传送后地图入口仍可操作。Player.log 未发现 Exception、NullReference、IndexOutOfRange。尚不能据此确认第二次落点、所有菜单及无地图区域完全正常，仍等待用户反馈。

用户随后确认“目前正常”，对应本轮请求的长椅传送及传送后背包／暂停菜单操作检查通过。实时地图插件已加载并采用指定配置；无地图区域及特殊剧情长椅未完成逐项验证。

原作者禁止第三方上传，因此原始包和 DLL 仅保存在忽略的 build 目录及本机游戏目录，不加入 dist 或 Git。已有其他功能不因该替换计划而停用。旧传送、Benchwarp、ModMenu 与自制实时羽毛笔在部署替代方案时保持关闭，避免重复挂钩。
