# 泪滴幼体无限使用 0.1.0

独立 Windows x64 DLL。至少持有 1 个原版或 DLC 泪滴幼体时，在蕾娜菈处「重新诞生」不会减少数量。保留游戏原有解锁条件、洗点界面、确认、取消、属性更新和保存流程；柏克任务交付仍正常消耗。

## 安装与分享

将 `dist/elden-ring/InfiniteLarvalTears.dll` 复制到游戏的 `Game/mods/`，通过已有的 Elden Mod Loader 加载，重启游戏生效。本机路径是 `D:\SteamLibrary\steamapps\common\ELDEN RING\Game\mods`。不依赖本仓库其他模组、Mod Engine 2 的资源覆盖或参数包；DLL 已静态链接 C++ 运行库与 MinHook。

可分享 `dist/elden-ring/InfiniteLarvalTears-0.1.0.zip`。接收者需已有 Elden Mod Loader（只创建 mods 文件夹不会让原版游戏加载 DLL），并用离线模组启动方式运行。压缩包附有说明和 MinHook 许可证，不含游戏资源或存档。已有加载器时，只复制 DLL 即可。

支持核验过的艾尔登法环 x64 EXE：1.17.1（PE 时间戳 `6A96B418`、镜像大小 `05E0DA00`）和 2026-10-20 更新后的 2.7.2.0（`6AABF7E7`、`05DFD600`），地址见 [`GameBuild.hpp`](../GameBuild.hpp)。版本或关键机器码不匹配会停止拦截，并写入 `mods/InfiniteLarvalTears.log`。

默认开启，不需要 INI。可选把 `.ini.example` 改名为 `InfiniteLarvalTears.ini` 放在 DLL 旁，设置 `[InfiniteLarvalTears] Enabled=0` 停用；独立配置窗口也提供开关。完全卸载时退出游戏，再移除 DLL。

## 实现和验证

拦截 ESD 的原生参数构造函数 RVA `0208AD90`。只匹配 Goods（3）、物品 8185 或 2008033、数量 -1 的常量指令，并核验当前状态组同时包含蕾娜菈菜单文本 22000000 和 ReallocateAttributes（1:113）。用临时指令副本把数量参数替换为 0，仍调用原生求值和事件分发；不写 ESD、参数、库存或存档文件，不增加泪滴幼体。

ESD 结构与命令语义交叉参考仓库固定的 MIT Quest Log 源码和本机 ESDLang 文档，并与当前已解包代码核对。使用独立于 Quest Log 状态入口的钩子，避免竞争同一钩子位置。

运行 `build.cmd` 构建 DLL，或运行 `Build.ps1` 同时生成分享包。边界检查覆盖两种物品、停用、拾取、其他材料、其他命令、柏克交付、异常表达式和连续复用；原生 detour 测试直接调用实际拦截函数，验证原生返回值、参数副本生命周期和坏指针回退。当前游戏脚本的两条扣除指令、菜单及状态组也已回读核对。

构建与静态验证不替代游戏内验证：需实际洗点确认两种物品数量保持、取消无变化、重启后属性正常。
