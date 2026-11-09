# 影之刃零：随处传送（官方修复版 1.4.0）

本机使用 SLEEP 的 [Travel Anywhere 1.4.0](https://www.nexusmods.com/phantombladezero/mods/61)，由同作者的 [Mods Menu 0.5.1](https://www.nexusmods.com/phantombladezero/mods/149) 加载。适配 Steam 构建 26367565 / CL-302256_JKS-17280。

打开地图，选择已经激活的铃铛并确认即可传送，不消耗传送符。默认保留非战斗、剧情等限制；未激活铃铛和战斗中传送两项实验功能保持默认关闭。游戏设置中的 Mods Menu 或游玩时 F9 可查看设置。

## 2026-11-04 修复

旧版 1.1.0 整份覆盖 Map.js，更新后会造成标题界面损坏及 `{ButtonText}` 占位符。旧版三个 zzz_PBZTravelAnywhere_P 文件已移出 Content/Paks；不要恢复它们。

1.4.0 使用独立 JS 模块，新加载器先启动原生游戏模块，再加载模组。无需替换游戏 EXE 或原版 Map.js。

安装文件：

- `D:/SteamLibrary/steamapps/common/PBZ/platform/steam/version.dll`：Mods Menu 加载器。
- `D:/SteamLibrary/steamapps/common/PBZ/ProjectPBZ/Content/JavaScript/PBZModsMenu/`：加载脚本及 Mods Menu、Travel Anywhere 两个模块。

下载包已与作者发布的 SHA-256 核对：

| 包 | SHA-256 |
| --- | --- |
| Travel Anywhere 1.4.0 | `4194117c833956025fd74ee77d0b2c2489beb7b0b9b3ffcaaffa1d4d548b70a2` |
| Mods Menu 0.5.1 | `835a0f89018735c20f773d237cf8282f3e77c964e0a9a6e7e2e5f755923c6fc3` |

安装前存档、下载包、作者说明及逐文件安装清单保存在 [`backups/PBZ-travel-1.4.0-20261104`](../../backups/PBZ-travel-1.4.0-20261104)。第三方代码及 DLL 不在本仓库重新分发。

## 停用和诊断

关闭游戏后执行本目录 `Disable.ps1`，仅将传送模块移到仓库备份目录。Mods Menu 和生命池保留。重新安装、更新或彻底移除模块后需要重启游戏。

- 原生加载日志：`platform/steam/PBZModsMenu-loader.log`。
- 模块日志：`%LOCALAPPDATA%/ProjectPBZ/Saved/PBZModsMenuLoader-log.txt`。
- 菜单日志：`%LOCALAPPDATA%/ProjectPBZ/Saved/PBZModsMenu-log.txt`。

2026-11-04 验证：两个模块加载成功、零失败；正常进入角色，生命池仍转换为 2468.4；用户确认地图传送成功。完整记录见本目录 `verification.json`。尚未穷举所有区域、剧情限制和长期运行情况。

2026-11-09：针对一次菜单文字颜色的无效内存读取，Mods Menu 0.5.1 已作最小本地修补；原版下载包哈希不变，本机安装脚本与验证边界见 [修补记录](../mods-menu-stability/README.md)。
