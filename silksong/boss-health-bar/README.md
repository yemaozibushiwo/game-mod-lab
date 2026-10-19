# 丝之歌：Boss 血条

独立 BepInEx 插件，屏幕下方居中显示暗红色、金色边框的 Boss 血条，附当前血量、最大血量与剩余百分比。血条受伤后平滑缩短，数值直接读取游戏当前生命值。最多同时显示四条；共用生命池的部位合并显示。插件只读取战斗数据，不修改伤害或生命值。

## 识别和显示

优先使用 `BossSceneController` 的登记和 `DisplayBossTitle` 登场标题。钟道兽在 `Bone_05_boss` 场景中的 `Bone Beast` 生命对象有明确识别映射。带 `Boss` 的游戏对象名称、对象自身或最近两层父级的标题 FSM 也纳入识别；配置中可补充精确对象名。没有统一 Boss 标记的特殊遭遇可能需要补充名称，不把所有高血量普通敌人当成 Boss。

Boss 登场标题出现或首次被攻击后显示；插件在战斗中途加载时也可通过原生已受伤标记显示。标题由独立场地控制器或同级动画对象发出时，向上检查最近两层父对象，在最先找到生命对象的范围内选择生命值最高的共享生命池。普通扫描每 0.5 秒执行一次，包含附加场景里的活跃敌人，实时更新已识别 Boss 血量。初始上限使用 `initHp` 和实际观察到的最高生命值；遇到原生阶段更换、回血或重新设置生命值时上限可更新，独立生命池按当前阶段显示。

暂停和非游玩界面隐藏；玩家死亡、Boss 死亡或停用、场景切换时清理显示。标题文字使用游戏对象名，可能为英文内部名称。

## 构建与安装

与 [自动吸取](../auto-loot/README.md) 使用相同游戏路径和 BepInEx 构建引用。需要先安装 BepInEx。

```powershell
dotnet build silksong/boss-health-bar/BossHealthBar.csproj -c Release
./silksong/boss-health-bar/Install.ps1
```

安装后正常重启游戏。默认要求更新前退出游戏；`Install.ps1 -StageForRestart` 可将旧 DLL 改名保留并放入新版，当前进程继续运行旧版，下次启动加载新版。配置文件为游戏目录 `BepInEx/config/modlab.silksong.bosshealthbar.cfg`：

- `Enabled = true`：启用；改为 `false` 并重启停用。
- `ShowNumbers = true`：显示血量数值和百分比。
- `Width = 640`、`BottomMargin = 76`：1920×1080 下的血条宽度和底部距离，随屏幕缩放。
- `AdditionalBossNames`：可补充精确对象名，以分号分隔。

完全移除时，在游戏关闭后移走 `BepInEx/plugins/ModLabBossHealthBar/SilksongBossHealthBar.dll`。

## 验证范围

2026-10-05：本机游戏程序集核对完成；Release 编译零警告、零错误；安装前核验生命字段、伤害钩子、共享生命池、Boss 标题和登记接口，部署后比较 DLL 哈希。尚未完成游戏内视觉核验和各 Boss 实测。重启后应在 `BepInEx/LogOutput.log` 看到 `Boss Health Bar loaded`，再验证实际战斗、暂停、玩家死亡和阶段切换。

0.1.1 钟道兽修复：用户确认 0.1.0 战斗中未显示；加载日志确认插件已启动。直接读取本机 `bone_05_boss.bundle`，生命组件位于 `Bone Beast -> Boss Scene`，标题位于 `Beast -> Thick Silk Vines Beast -> Boss Scene`，旧版未关联同级对象。补上明确场景映射、同级标题查找和附加场景扫描，新增 `Boss tracked`、`Boss bar drawn` 日志区分识别和绘制。8 项身份回归检查覆盖实际生命对象、Clone 命名、交通 NPC、攻击部件和其他场景，全部通过；仍待重启后游戏内验证。

```powershell
dotnet run --project silksong/tests/boss-identity/BossIdentityRegression.csproj -c Release
```
