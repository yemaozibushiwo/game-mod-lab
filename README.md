# Game Mod Lab

游戏模组实验室：保存自制模组、适配脚本、构建产物和排错记录。目前覆盖《影之刃零》《空洞骑士：丝之歌》《艾尔登法环》和《只狼：影逝二度》。每项功能的安装条件、游戏版本和验证范围以对应说明为准。

| 游戏 | 内容入口 |
| --- | --- |
| 影之刃零 | [模组与加载器记录](pbz/README.md)：武器强化转移、生命池、自动拾取、传送及崩溃排查 |
| 丝之歌 | [插件与地图功能](silksong/README.md)：自动拾取、地图、Boss 血条、商店和界面辅助 |
| 艾尔登法环 | [模组与工具](elden-ring/README.md)：生命池、地图标记、任务、强化材料与多段跳 |
| 只狼 | [模组与构建](sekiro/README.md)：葫芦生命池、血条和消耗品 |

## 项目目录

- [预览与配置](预览与配置.cmd)：Windows 独立配置窗口，当前管理法环与只狼功能；构建与使用见 [mod-manager](mod-manager/README.md)。
- [现场笔记](docs/field-notes.md)：只狼、法环的设计、排错与验证边界。
- `third_party/`、`vendor/`：依赖源码、参考源码与各自许可证。
- `dist/`：编译产物和部分本机打包结果；分发前核对各功能的许可证与资源来源。
- `build/`：可重新生成的本机中间文件；`backups/`、`logs/`：本机备份和诊断资料。这些目录不纳入 Git，备份可能包含存档和游戏文件。

本机可通过 `D:/Code/game-mod-lab` 打开项目。该路径目前是指向原目录的兼容链接；实际文件仍位于 `D:/Code/fromsoftware-mod-lab`，请保留原目录。详见[本机路径说明](docs/local-layout.md)。

## 构建与验证

只狼、法环的 C++ 插件使用 Visual Studio C++ x64 工具链：

```bat
sekiro\build.cmd
elden-ring\build.cmd
```

脚本将中间文件写入 `build/`，产物写入 `dist/`。其他游戏和单独模组的构建、依赖及测试命令见各自说明；源码和二进制只对已核验的游戏版本有效，更新后应重新核对接口及签名。

配置器构建和回归检查：

```powershell
.\mod-manager\Build.ps1
$report = Join-Path (Get-Location) 'build\mod-manager\tests.txt'
$process = Start-Process .\dist\mod-manager\ModManager.exe -ArgumentList '--self-test', $report -Wait -PassThru -WindowStyle Hidden
Get-Content $report
```

## 安装与恢复

安装、更换或停用模组前正常退出对应游戏，并保留当前存档备份。每项功能的目录包含安装、停用或恢复说明；部分法环资源包使用本机游戏资源，仅供本地备份，不能直接公开分发。`dist/SHA256SUMS.txt` 记录纳入发布清单的构建产物哈希。

游戏内验证、静态核验与待验证内容分别记录，不应仅凭编译或加载成功推断实际效果。
