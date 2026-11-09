# Game Mod Lab 预览与配置

独立 Windows 窗口，双击仓库根目录的 `预览与配置.cmd` 或 `dist/mod-manager/ModManager.exe`，无需启动游戏。可选运行 `Install-Shortcut.ps1` 创建桌面入口。使用 Windows 自带的 .NET Framework 4.x，无需浏览器或额外安装运行时。

展示法环 9 项、只狼 4 项功能的说明、验证范围、实际安装状态与开关。支持搜索、按状态筛选、选择游戏目录。勾选只暂存，点击「应用更改」后保存，下次启动生效。运行中的游戏可查看；应用前和写入过程中检查游戏进程。两个游戏分别应用。

INI 插件只更新对应 `Enabled`，保留其他设置。无 INI 的 DLL 通过 `.modlab-disabled` 后缀关闭加载；重新开启恢复原文件。任务日志与下一步功能共用一个 DLL，总开关同时控制两者。

资源补丁需先运行 `Prepare-LocalProfiles.ps1`，它核对已安装补丁的构建哈希及安装备份，登记开启与关闭快照到游戏目录的 `.modlab/`；不会改游戏文件。路径参数可显式指定。法环地图关闭版本先验证只有 `WorldMapPointParam` 与原版不同，保留其他 193 个参数文件；如有其他参数修改则拒绝登记。隐藏墙从原安装备份取关闭版本；无原覆盖文件时关闭为移除该覆盖，让游戏使用原版。跳跃从首次安装备份取关闭版本。后续其他工具改过资源或快照时，总览拒绝覆盖，需检查后重新准备对应配置。

地图类别选择存储在角色存档中，需在游戏赐福的「地图标记设置」调整；本窗口提供地图标记的总开关，保留分类存档选择。不会读取或修改角色存档。插件的「已开启」表示已配置加载，不代表当前游戏内效果已验证。

每次应用在 `.modlab/backups/<时间与唯一编号>/` 保存修改前文件和 `transaction.json`。写入失败自动回滚。此目录含本机游戏资源，不应提交或分发。本机首次登记的资源快照约占 6 MB；可以通过界面打开备份目录。游戏路径选择保存在 `%LOCALAPPDATA%/GameModLab/settings.json`。首次读取时若新位置没有有效配置，会兼容读取旧的 `%LOCALAPPDATA%/FromSoftwareModLab/settings.json`；下次手动更改游戏目录时写入新位置，旧文件保留。

构建和后端回归：

```powershell
.\mod-manager\Build.ps1
$process = Start-Process .\dist\mod-manager\ModManager.exe -ArgumentList '--self-test', 'D:\Temp\mod-manager-tests.txt' -Wait -PassThru -WindowStyle Hidden
Get-Content D:\Temp\mod-manager-tests.txt
```

检查覆盖旧设置兼容、INI 其他字段保留、DLL 和资源开关往返、运行中阻止写入、写入失败回滚、路径越界和外部文件修改保护。`--preview <绝对PNG路径>` 可绘制真实 WinForms 窗口布局用于检查。
