# 丝之歌：自动吸取掉落物

念珠和甲壳碎片常驻启用原生磁吸，无需磁石胸针、不占工具槽。默认移除距离检测，让当前场景中已生成的这两类掉落物自动飞向角色。保留游戏原本的起吸延迟、拾取动画、声音、数量计算和死亡处理。

只处理 `GeoControl` 与 `ShellShard`，不自动领取任务物品或打开念珠容器。掉落物尚未生成、已被场景卸载或已被危险区域销毁时不会补发。

## 构建与安装

需要 .NET SDK、本机游戏 Managed 程序集，以及 [BepInEx 5.4.23.3 Windows x64 官方发行包](https://github.com/BepInEx/BepInEx/releases/tag/v5.4.23.3)。将发行包解压到 `build/silksong/loader/`。

```powershell
dotnet build silksong/auto-loot/AutoLoot.csproj -c Release
./silksong/auto-loot/Install.ps1
```

默认游戏路径为 `D:\SteamLibrary\steamapps\common\Hollow Knight Silksong`。其他路径通过构建参数 `-p:GamePath="..."` 和安装参数 `-GamePath "..."` 指定；加载器通过构建参数 `-p:LoaderPath="...\BepInEx\core"` 和安装参数 `-LoaderPath "..."` 指定。

安装脚本先核验私有方法、字段、货币类继承与原生吸取协程的结构。新安装可以在游戏运行时写入，下次启动生效；更新已安装插件前需正常退出游戏。脚本拒绝覆盖未知加载器。

## 配置和停用

配置位于游戏目录 `BepInEx/config/modlab.silksong.autoloot.cfg`，修改后重启游戏：

- `Enabled = true`：启用；改成 `false` 停用。
- `SceneWide = true`：当前场景吸取；改成 `false` 保留原生磁吸距离。

完全移除本插件时，正常退出游戏后移走 `BepInEx/plugins/ModLabAutoLoot/SilksongAutoLoot.dll`。保留加载器供其他插件使用。

## 验证范围

2026-10-05：针对本机安装的游戏程序集完成代码核对，Release 编译为零警告、零错误，安装时核验目标方法与字段结构，并比较部署 DLL 哈希。游戏运行中的进程不会热加载新增加载器；尚待重启后核对 `BepInEx/LogOutput.log` 中的 `Auto Loot loaded`，以及游戏内念珠、碎片实际吸取效果。
