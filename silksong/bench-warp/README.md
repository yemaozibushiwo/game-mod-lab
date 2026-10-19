# 长椅传送



采用 homothety 的 [Benchwarp 1.2.0](https://github.com/homothetyhk/Silksong.Benchwarp)，原项目 LGPL；二进制从官方 Thunderstore 包下载，完整固定版本、下载地址及 SHA256 见 packages.lock.json，第三方 DLL 不随本仓库分发。



正常重启游戏后，在暂停菜单选择长椅，再点 Warp。白色为已访问长椅，黄色为当前复活点；配置 StandardBenchwarp 只允许访问过的长椅。既有存档中没有记录过的旧长椅可能需要重新坐一次。关闭随地部署长椅，快捷键默认关闭。



安装：`pwsh -File silksong/bench-warp/Install.ps1`。游戏运行时可用 -StageForRestart 尝试准备下一次启动；若加载器文件被锁定，安装器会回滚，必须先正常退出游戏再重试。不要强制结束游戏进程。



安装器核验所有包和文件哈希，升级 BepInEx 至 5.4.23.4，保留现有配置并启用 HideManagerGameObject，安装官方传递依赖。覆盖文件会先改名为同目录 .时间戳.bak；安装记录位于 BepInEx/modlab-backups/benchwarp-时间戳。存档副本写入本仓库忽略的 build/silksong/save-backups。



SilksongPrepatcher 会把游戏中 PlayerData 字段访问改为 Get/Set 方法。死亡保留念珠插件 0.1.1 同时支持两种访问形式；Verify-Compatibility.ps1 使用上游真正的 PlayerDataPatcher 在内存中改写死亡、罗盘、受伤方法，核验三处补丁的目标形态，不改写原始游戏程序集。死亡补丁另有 7 项行为回归检查，运行 `dotnet run --project silksong/tests/death-wallet/DeathWallet.csproj -c Release`。



安装后需重启并实测暂停菜单、已访问长椅传送及存档读写。静态接口与兼容检查不代表游戏内测试已通过。


## 地图入口适配

本机已切换为 map-bench-warp 地图入口，暂停面板由该插件隐藏。原先安装的 DataManager 1.1.0、UnityHelper 1.0.1 导致游戏内缺少接口，现按实际 Benchwarp 二进制要求升级依赖，锁定文件见 packages.lock.json。Verify-Dependencies.ps1 解析跨包类型和方法，防止只有插件 GUID 存在、实际接口却缺失的情况。安装器会把旧版本包中的 DLL 改名备份，避免同时加载多个版本。
