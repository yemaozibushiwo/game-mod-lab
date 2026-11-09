# 艾尔登法环

源码、配置和工具按功能分目录。已核对的 EXE 版本为 1.17.1 和 2.7.2.0；各功能的游戏内验证程度不同，以对应说明为准。

## 功能

- [红瓶生命池](CrimsonPool.cpp)、[无限 FP](InfiniteFP.cpp)、[大卢恩装备生效](GreatRuneAlways.cpp)
- [泪滴幼体无限使用](infinite-larval-tears/README.md)、[强化时自动补购锻造石](auto-smith-stones/README.md)
- [关键物品地图](key-loot-map/README.md)、[任务下一步](quest-next/README.md)、[人物无限多段跳](player-air-jump/README.md)
- [大卢恩与隐藏墙提示](rune-wall-qol/README.md)、[武器流派／能力需求排序](weapon-build-sort/README.md)

## 工具与构建

在 Visual Studio C++ x64 环境中运行 `elden-ring/build.cmd`。常用 DLL、配置样例与版本地址集中在本目录及 `GameBuild.hpp`；独立功能另有构建脚本。

[独立安装包](packaging/README.md)记录了打包、验证和恢复方法。部分地图、事件和脚本包需要本机游戏资源，仅用于本地备份；参数兼容工具在 `native-map-param-merge/`。DLL 通过已有 Elden Mod Loader 加载，资源类补丁使用 Mod Engine 2，具体安装位置见各功能说明。

`CrimsonPoolState.ini` 按角色记录转换额，迁移相关存档时需要一并迁移；现有 AutoRecovery 的 HP 自动恢复应保持关闭，避免冲突。停用生命池后如果红瓶背包条目暂时消失，坐赐福可由游戏正常补瓶。详细现场记录见 [field-notes](../docs/field-notes.md)。
