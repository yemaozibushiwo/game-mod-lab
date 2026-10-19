# 丝之歌：罗盘常驻

地图上的角色位置标记常驻显示，无需装备罗盘，不占工具槽，也无需先拥有罗盘。独立 BepInEx 插件，可与自动吸取、死亡保留念珠、Boss 血条一起使用。

只替换 `GameMap.PositionCompassAndCorpse` 中针对罗盘的装备检查。不修改罗盘库存、装备槽或其他工具状态。仍需要游戏原本可显示的地图和场景信息；特殊区域 `IsLostInAbyssPreMap` 的隐藏规则、角色位置计算与死亡标记保留原生逻辑。

## 构建与安装

与 [自动吸取](../auto-loot/README.md) 共用游戏路径和 BepInEx 构建引用。

```powershell
dotnet build silksong/always-compass/AlwaysCompass.csproj -c Release
./silksong/always-compass/Install.ps1
```

正常退出并重启游戏后生效。默认更新前需退出游戏；`-StageForRestart` 可保留正在使用的旧 DLL 并安装下次启动使用的新 DLL。

配置为游戏目录 `BepInEx/config/modlab.silksong.alwayscompass.cfg`，默认 `Enabled = true`。改为 `false` 后重启停用。完全移除时，在游戏关闭后移走 `BepInEx/plugins/ModLabAlwaysCompass/SilksongAlwaysCompass.dll`。

## 验证范围

2026-10-05：已核对本机实际 IL，装备判断调用为 `ToolBase.get_IsEquipped`，不是 `ToolItem` 自身声明的 getter。补丁要求恰好一个调用，保留指令标签、异常块和堆栈形状；版本不符时撤销补丁并记录错误。Release 编译与安装结构检查、部署哈希校验通过。尚待重启后核对日志 `Always Compass loaded`，并在未装备罗盘时打开地图确认角色位置标记。
