# 地图长椅标记传送

**当前停用：0.1.3 在实际传送后再次卡死，已回滚本机传送、Benchwarp 与菜单插件。未完成运行验证前不要按下面旧安装步骤重新启用。**

2026-10-06：本机传送功能已由 Nexus 原作者 Bonfire Teleport 1.0.5 替代并确认加载。旧源码仅留作失败记录；当前安装及运行验证状态见 [Nexus 替代方案](../nexus-map-mods/README.md)。

打开地图的标记放置界面，把光标移到可见长椅图标附近，左下角“放置”会变为“传送”，按原确认键（手柄 A）传送到该长椅。长椅附近已有普通标记时，同一个确认键仍优先传送；不消耗地图标记。离开长椅范围时保留普通标记的放置和移除功能。

只识别本机 maps_assets_all.bundle 中核对过的 82 个长椅图标层级，按实际图标边界判定距离，不依据任意地图坐标猜测落点。使用 Benchwarp 1.2.0 的条件复活点、锁定状态及特殊长椅修复；未锁定、已记录的长椅可传送。0.1.1 同时读取原生 GameMapScene.IsVisited（包含分块地图及 mappedParent 继承状态）、目标房间 scenesVisited、scenesEncounteredBench 和当前复活点。已探索房间中的可见匹配长椅会补入插件访问记录，避免旧存档因缺少独立长椅名单被误判为未解锁。显式锁定和不可见图标仍不允许传送。无法匹配的三处特殊图标（Bone_10_act3_bench、Abyss_03_bell_broken、Abyss_03_bell_fixed）及假长椅不触发传送。

暂停菜单的 Benchwarp 面板隐藏，传送入口统一在地图。依赖锁定版本已按实际二进制引用修正，而非沿用上游清单里过旧的最低版本：DataManager 1.2.2、ModMenu 0.7.4、UnityHelper 1.2.0、AssetHelper 1.3.2、FsmUtil 0.3.16、MonoDetour 及桥接包 0.7.13。

关闭地图标记和原生背包界面后，设置目标复活点，调用游戏 SaveGame，成功后 LoadGame + RunContinueGame(false) 从长椅载入；保存失败时恢复原复活点。没有使用死亡扣款路径。羽毛笔、罗盘、掉落自动吸取等插件保留。

构建：`dotnet build silksong/map-bench-warp/MapBenchWarp.csproj -c Release`。
安装：先正常退出游戏，运行 `pwsh -File silksong/bench-warp/Install.ps1` 更新依赖，再运行 `pwsh -File silksong/map-bench-warp/Install.ps1`。
配置：`BepInEx/config/modlab.silksong.mapbenchwarp.cfg` 中 Enabled，修改后重启。

核验：编译无警告错误；原生标记确认、移除、光标、关闭背包、保存与载入接口通过静态检查；依赖中的 636 个跨包类型、方法、字段引用核验通过。安装文件哈希核验并不代表运行成功；仍需正常重启，检查加载日志，并在地图里验证“传送”文字和长椅落点。

0.1.1：修复锻造区 Forge、Bone_12 Shooting Gallery 等可见长椅被误判为未解锁；7 项解锁规则回归检查通过，安装时核对原生地图房间访问接口。需要重启并实测实际传送落点。

## 0.1.2 菜单输入卡死修复

2026-10-05 Player.log 记录传送后的 UIManager.HideSaveProfileMenu / FadeOutCanvasGroup 空引用，调用栈来自本插件 SaveAndReload -> LoadGameFromUI。该标题菜单入口会调用 UIManager.ContinueGame / StopUIInput，游戏内使用时访问不存在的标题菜单对象并干扰输入。已改用原生 LoadGame 回调与 RunContinueGame(false)，编译产物检查禁止引用 LoadGameFromUI。

无对应地区地图或无地图图像的场景不运行地图传送光标增强。隐藏暂停传送面板时跳过其 GUIController.Update，避免不断切换菜单对象。配套羽毛笔 0.1.1 仅在正常游玩且背包关闭时刷新，跳过无地图场景。修复已编译、接口核验并安装，尚未在无地图区域完成游戏内复现验证。卡死进程经用户授权结束，现有存档与日志备份位于忽略的 build/silksong/freeze-recovery/20261005232309，未覆盖原存档。

## 0.1.3 恢复无地图房间中的传送入口

去掉 FindTarget 对玩家当前房间 HasMapForScene 的限制。地图标记界面已打开时，按目标图标的可见、绑定、探索及锁定状态判定传送；即使玩家当前房间没有地图，仍可选择其他已探索地区的长椅。保持 LoadGame + RunContinueGame(false) 修复，不调用标题菜单入口。羽毛笔无地图及菜单期间跳过刷新的保护保持启用。编译产物检查同时禁止标题菜单读档和当前房间地图阻挡调用；游戏内结果待重启验证。

2026-10-05 第二次恢复：0.1.3 日志停于 Map warp requested: Mosslands/Bone Bottom，未出现上一次标题菜单空引用，但游戏仍无法操作。因此上一项修复没有解决全部状态/输入问题；根因仍未完全确定。用户授权结束进程。存档与日志备份 build/silksong/freeze-recovery/20261005235650；停用 DLL 的恢复位置记录于 disabled-plugins.json。羽毛笔实时更新同时暂时停用以隔离地图改动；其他 ModLab 插件保持安装。
