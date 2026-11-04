# 《艾尔登法环》原版地图关键物品标记

当前采用 [Map for Goblins](https://www.nexusmods.com/eldenring/mods/3091) v1.17 的**游戏原生地图**实现。物品图标直接显示在游戏地图中，显示类别在赐福处的“地图标记设置”菜单切换。先前基于 MapForGoblins DLL 的全屏替代地图不符合需求，已停用；`Install-KeyLootMap.ps1`、`Install-GraceMenu.ps1` 和补丁仅作为历史实验保留，不应再次部署。

## 兼容性

下载包的 `regulation.bin` 版本为 `11700000`，本机游戏原版为 `11711000`。直接安装下载包的整份参数会在本机触发“存档损毁／无法保存”提示。此提示在禁用旧参数包后消失，存档可再次正常加载。

2026-10-20 游戏更新后官方参数包变为 `11730034`，仅 `Bullet.param` 有改动、原有 472 行地图参数不变。已以新官方参数包为底移植原 3125 行地图参数（不含其他改动），同步更新模组管理器的开关快照，详见[现场笔记](../../docs/field-notes.md)。

`native-map-param-merge/Build-CompatibleRegulation.ps1` 以当前游戏的 `regulation.bin` 为底，只合入下载包 `WorldMapPointParam` 中所需的标记行。默认 `Full` 配置为 6445 个新标记；当前部署使用 `KeyItems` 配置，保留 2653 个新标记，涵盖护符、铃珠、地图碎片、武器法术、骨灰、锻造石、失色锻造石、铃兰及其他重要物品，省去大量普通消耗品、卢恩和采集材料标记。对应的 C# 工具使用 SoulsFormatsNEXT 重新加密参数包，并解密校验：版本仍为 `11711000`，其余 193 个参数文件逐字节不变，地图参数从 472 行增至 3125 行。不要把下载包的原始 `regulation.bin` 直接复制进游戏。

## 构建与安装

先将用户从 Nexus 下载的官方压缩包解压到本机临时目录。下载包与游戏资源均不提交到 Git。游戏退出后生成兼容参数包：

```powershell
powershell -ExecutionPolicy Bypass -File .\elden-ring\native-map-param-merge\Build-CompatibleRegulation.ps1 `
  -OfficialRegulation 'C:\path\to\Map for Goblins v1.17\regulation.bin' `
  -Output 'C:\path\to\merged-regulation.bin' `
  -Profile KeyItems
```

再安装原版地图图像、赐福脚本、英文原文，以及合并后的中文菜单和物品名称；安装程序要求显式传入刚生成的兼容参数包：

```powershell
powershell -ExecutionPolicy Bypass -File .\elden-ring\key-loot-map\Install-NativeMapForGoblins.ps1 `
  -ModSource 'C:\path\to\Map for Goblins v1.17' `
  -MergedRegulation 'C:\path\to\merged-regulation.bin'
```

脚本会备份现有同名文件，并停用旧 `mods\MapForGoblins.dll`。中文菜单 166 条新文本已翻译。地图标记名称先通过 `native-map-param-merge/Translate-NativeMapNames.ps1` 从游戏中英物品表按 ID 对齐，再处理少量特殊名称；WitchyBND 将改好的 `PlaceName.fmg.xml` 重新打包为 `item_dlc02.msgbnd.dcx`，放到 `Game\mod\msg\zhocn\`。当前部署版已验证所有新增英文标记名称都被翻译。使用 `Game\launchmod_eldenring.bat` 启动，在赐福处手动开启想看的类别；官方模组默认不显示任何类别。精简配置已去掉的类别仍出现在赐福设置菜单中，但不会生成相应标记。

赐福“地图标记设置”中，绿色表示已开启，灰色表示已关闭；类别条目绿色表示其下至少有一项已开启。点击单个项目即可直接切换，不再进入“显示／隐藏”二级菜单。菜单新增“已开启的项目”，按原有类别列出目前开启的项目，点击其中一项即可将其关闭。`Patch-GoblinMenu.py` 在安装时从官方谈话脚本生成这些改动，并为中、英文菜单生成对应的彩色文本；无需提交或分发游戏资源。

汉化需要先用 WitchyBND 解包下载包的英文 `msg\engus\item_dlc02.msgbnd.dcx` 与游戏现有中文 `item_dlc02.msgbnd.dcx`，再解包各自的 `PlaceName.fmg`。在两份 XML 上运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\elden-ring\native-map-param-merge\Translate-NativeMapNames.ps1 `
  -EnglishPlaceName 'C:\path\to\english\PlaceName.fmg.xml' `
  -ChinesePlaceName 'C:\path\to\chinese\PlaceName.fmg.xml' `
  -BilingualRoot 'C:\path\to\extracted-game-msg\msg'
```

脚本只修改传入的中文 XML。随后用 WitchyBND 依次重打包该 XML 和它所在的 `item_dlc02-msgbnd-dcx` 目录，替换 `Game\mod\msg\zhocn\item_dlc02.msgbnd.dcx`。执行前备份原文件并退出游戏；不要将解包出的游戏文本提交到 Git。

## 恢复记录

2026-09-27 首次安装下载包原始 `regulation.bin` 后，游戏在标题画面报“存档损毁／保存失败”。当时存档最后写入时间早于模组安装；停用该文件后用户确认存档恢复。完整存档快照保存在 `D:\EldenRing-Save-Recovery\2026-09-27-before-repair`，恢复后快照在 `D:\EldenRing-Save-Recovery\2026-09-27-recovered-after-regulation-disabled`。当前汉化精简版部署前的有效存档及模组文件保存在 `D:\EldenRing-Save-Recovery\2026-09-27-before-translation-performance`。用户实测地图标记显示、汉化和开图速度正常。
