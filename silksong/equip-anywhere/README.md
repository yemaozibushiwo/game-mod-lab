# 随处换装备 0.1.0

无需坐长椅，打开原生背包即可更换已解锁的工具、丝技能和纹章，操作方式与坐在长椅时相同。

仅把 `InventoryItemToolManager.CanChangeEquips()` 无参数重载的地点许可改为通过。不修改玩家的 `atBench` 状态，不触发休息、保存或补满资源。装备解锁、插槽类型、特殊诅咒和补充资源规则继续由原生流程处理。

适配本机丝之歌 1.0.30000 / BepInEx 5。编译、地点检查、装备与纹章调用路径核验通过，未启动游戏、未做游戏内操作验证。

```powershell
dotnet build silksong/equip-anywhere/EquipAnywhere.csproj -c Release
& silksong/equip-anywhere/Install.ps1
```

安装到 `BepInEx/plugins/ModLabEquipAnywhere/SilksongEquipAnywhere.dll`，下次启动生效。可将 `BepInEx/config/modlab.silksong.equipanywhere.cfg` 的 `Enabled` 改为 `false` 后重启停用。
