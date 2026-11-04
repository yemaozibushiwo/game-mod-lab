# FromSoftware Mod Lab

本仓库保存我们为《只狼》和《艾尔登法环》制作及适配的模组：源码、构建脚本、配置样例、可发布的编译产物，以及实际排错得到的结论。它是私人模组实验库，不包含游戏文件、存档或日志。KeyLootMap 目前采用 Map for Goblins 的游戏原生地图资源与本仓库的兼容参数、汉化脚本；旧 DLL 方案仅保留源码补丁作为实验记录。

| 游戏 | 模组 | 效果 | 文件 |
| --- | --- | --- | --- |
| 丝之歌（本机程序集核验） | 自动吸取掉落物 | 无需装备胸针，当前场景内已掉落的念珠、甲壳碎片自动吸向角色；需重启后实测 | `silksong/auto-loot/README.md` |
| 丝之歌（本机程序集核验） | 死亡保留念珠 | 死亡不扣钱包念珠，新丝茧不重复发钱；需重启后实测 | `silksong/death-keep-rosaries/README.md` |
| 丝之歌（本机程序集核验） | Boss 血条 | 下方显示实时生命值、百分比及平滑血条；共享生命池合并，需重启后实测 | `silksong/boss-health-bar/README.md` |
| 丝之歌（本机程序集核验） | 罗盘常驻 | 无需装备罗盘，地图常驻显示角色位置；需重启后实测 | `silksong/always-compass/README.md` |
| 丝之歌（本机程序集核验） | 普通敌人和环境最多 1 血 | 普通敌人、环境多血伤害限制为 1，已识别 Boss 保留原伤害；需实际受击验证 | `silksong/normal-enemy-one-mask/README.md` |
| 丝之歌（用户确认目前正常） | 地图长椅传送 | 已替换为 Nexus Bonfire Teleport 1.0.5，连续传送及菜单操作已检查 | `silksong/nexus-map-mods/README.md` |
| 丝之歌（原版插件已加载） | 羽毛笔实时更新 | 已替换为 Nexus Better Map 1.0.2，开地图前刷新，不自动解锁区域地图；待实际验证 | `silksong/nexus-map-mods/README.md` |
| 丝之歌（原版插件已加载） | Boss 门口复活 | Nexus RebirthAnywhere 1.0.7，死亡回场景入口，F8 可指定门口位置；待实际死亡验证 | `silksong/boss-door-respawn/README.md` |
| 丝之歌（本机接口已核验） | 商店一折 | 念珠／甲壳商品价格为原价 10%，向上取整，显示与扣款同步 | `silksong/shop-discount/README.md` |
| 丝之歌（本机接口已核验） | 骰子必胜 | 朝圣者骰子游戏每次结算玩家获胜，保留原生动画与奖励；已安装，未启动游戏 | `silksong/dice-always-win/README.md` |
| 丝之歌（本机接口已核验） | 路牌说明 | 暂停时 F7 / 手柄 Y 打开 20 个原生图案的中文图鉴，LB / RB 翻页；已安装，未启动游戏 | `silksong/sign-guide/README.md` |
| 丝之歌（本机接口已核验） | 随处换装备 | 无需坐长椅即可在原生背包更换工具、丝技能和纹章；已安装，未启动游戏 | `silksong/equip-anywhere/README.md` |
| 丝之歌（本机接口已核验） | 物品详细说明 | 全部 66 种工具／丝技能的伤害、消耗与条件；增加纹章、收藏品、材料图鉴及商店参数；0.2.0 已离线核验，未启动游戏 | `silksong/item-details/README.md` |
| 丝之歌（本机程序集核验） | 甲壳携带无上限 | 解除甲壳袋容量，保留原生拾取与消费；需重启实测 | `silksong/unlimited-shell-shards/README.md` |
| 只狼 1.06 | GourdHealth | 坐佛或符合条件的回生时，把实际可用葫芦治疗量转为最大和当前生命值 | `sekiro/GourdHealth.cpp` |
| 只狼 1.06 | GourdHealthHUD | 缩短转换后的玩家血条外观，保留真实血量与受伤比例 | `sekiro/GourdHealthHUD.cpp` |
| 只狼 1.06 | InfiniteGoods | 指定消耗品持有至少 1 个时使用不减数量 | `sekiro/InfiniteGoods.cpp` |
| 只狼 1.06 | InfiniteBuffs | 指定限时消耗品增益改为无限持续 | `sekiro/InfiniteBuffs.cpp` |
| 艾尔登法环（指定 EXE 版本） | CrimsonPool 0.1.4 | 按红瓶的实际治疗量转换生命值，并维护血条显示 | `elden-ring/CrimsonPool.cpp` |
| 艾尔登法环（指定 EXE 版本） | InfiniteFP | 施法时不减少 FP | `elden-ring/InfiniteFP.cpp` |
| 艾尔登法环 1.17.1 / 2.7.2.0 | 泪滴幼体无限使用 | 至少持有一个时，蕾娜菈重新诞生不扣数量；兼容原版与 DLC 幼体，独立 DLL | `elden-ring/infinite-larval-tears/README.md` |
| 艾尔登法环 1.17.1 / 2.7.2.0 | KeyLootMap | 在地图标记尚未拾取的关键道具，支持总开关和分类开关 | `elden-ring/key-loot-map/README.md` |
| 艾尔登法环 1.17.1 / 2.7.2.0 | GreatRuneAlways / RuneWallQol | 自动激活装备的大卢恩；未打开的隐藏墙增加发光提示 | `elden-ring/rune-wall-qol/README.md` |
| 艾尔登法环 1.17.1 / 2.7.2.0 | 未竟篇章：下一步 | 34 条已发现的任务线显示后续地点、行动和条件，保留历史记录 | `elden-ring/quest-next/README.md` |
| 艾尔登法环 1.17.1 / 2.7.2.0 | 人物无限多段跳 | 0.2.0 按原跳跃键在空中重复起跳，人物步行与手柄实测通过 | `elden-ring/player-air-jump/README.md` |
| 艾尔登法环 1.17.1 / 2.7.2.0 | 强化自动补购锻造石 | 0.2.0 缺少石头时显示补购与强化费用，额外确认后按缺口付费；原生强化实测通过 | `elden-ring/auto-smith-stones/README.md` |

## 目录

- [`预览与配置.cmd`](预览与配置.cmd)：模组总览的独立入口；查看两款游戏的功能和实际安装状态，在游戏关闭时统一配置开关。构建、桌面入口和资源登记见 [`mod-manager/README.md`](mod-manager/README.md)。

- [`docs/field-notes.md`](docs/field-notes.md)：需求、计算方式、关键错误与验证边界。
- [`sekiro/`](sekiro/) 与 [`elden-ring/`](elden-ring/)：源码、构建脚本、配置样例。
- [`third_party/MinHook/`](third_party/MinHook/)：所用的 MinHook 源码与原许可证。
- [`dist/`](dist/)：本仓库可发布的 Windows x64 二进制文件；`dist/SHA256SUMS.txt` 列出校验值。KeyLootMap 所需游戏资源不随仓库分发。

## 构建

在装有 Visual Studio C++ x64 工具链的 Windows 上执行：

```bat
sekiro\build.cmd
elden-ring\build.cmd
```

脚本使用现有 `cl`，或通过 `vswhere` 找到 Visual Studio；中间文件写入忽略的 `build/`，产物写入 `dist/`。只狼构建先运行 11 项纯算术检查。源码和二进制只对代码中校验过的游戏版本有效；游戏更新后应先重新核对结构、偏移及函数签名。法环 DLL 的地址集中在 [`elden-ring/GameBuild.hpp`](elden-ring/GameBuild.hpp)，目前支持 1.17.1 和 2026-10-20 更新后的 EXE 2.7.2.0；表中的实测结论来自 1.17.1，2.7.2.0 仅完成静态核对，迁移方法见[现场笔记](docs/field-notes.md)。

## 安装与停用

法环 10 项功能现可用 `python elden-ring/packaging/build_packages.py` 分别生成独立安装包，输出至 `dist/elden-ring/packages-local/`。7 个 DLL 类包使用 Elden Mod Loader；多段跳、隐藏墙和地图标记为 Mod Engine 2 资源包，包含本机游戏资源，仅供本机备份、不公开分发。每包附中文说明、版本与哈希检查、安装备份及恢复入口，详见[打包说明](elden-ring/packaging/README.md)。

安装前正常退出游戏并备份对应存档。只狼需要已有的 ASI Loader：把 `dist/sekiro/*.asi` 和相应的 `.ini.example`（去掉 `.example`）放到游戏根目录。各模组可在 INI 中设 `Enabled=0` 停用；完全卸载时退出游戏，再移走相应 ASI。GourdHealth 的已兑换葫芦会在下一次坐佛时由游戏补满。InfiniteGoods 和 InfiniteBuffs 的作用对象及例外见[现场笔记](docs/field-notes.md)。

法环的本机环境使用 Mod Engine 2 的 `launchmod_eldenring.bat`，同时由已有的 EldenModLoader 加载 `Game/mods/` 中的 DLL。CrimsonPool 把 `dist/elden-ring/CrimsonPool.dll` 放入该 `mods` 目录，`CrimsonPool.ini.example` 去掉 `.example` 后放入 `Game/`。KeyLootMap 的专用安装脚本、地图数据要求及开关见[说明](elden-ring/key-loot-map/README.md)。`CrimsonPoolState.ini` 是运行时按角色记录转换额的本机状态文件，不应加入 Git；若迁移存档，需要一并迁移这个状态文件。现有本机安装另有 AutoRecovery，已将其中的 HP 自动恢复关闭，以免与转换效果冲突。

`Enabled=0` 会在游戏运行时撤销扩容。若游戏已移除数量为零的红瓶背包条目，插件无法当场补出该条目；之后坐赐福由游戏正常补瓶。更换 DLL 前先退出游戏；不要在载入存档期间强制结束进程。

## 已验证范围

只狼葫芦转换的算术检查及一次实际坐佛、受伤、重复坐佛与读档已有记录。只狼消耗品两个插件通过编译、参数表与目标行检查；仓库不把未完成的逐项游戏内验证写成已通过。法环 0.1.4 版已在本机通过指定启动脚本加载；红瓶条目消失后，实时读取到当前 HP、最大 HP 和 UI 使用的第二最大 HP 均为 `11724`。这些是特定存档与特定游戏版本的结果，详见[现场笔记](docs/field-notes.md)。

仓库中的 `dist/` 是迁入仓库后重新编译的产物；与此前游戏目录中的部署文件哈希不同，尚未逐个在游戏里重新安装验证。
