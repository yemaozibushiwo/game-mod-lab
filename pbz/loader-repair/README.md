# PBZ UE4SS 启动崩溃处理（2026-11-07）

现场游戏 EXE 仍是 CL-302256_JKS-17280，SHA256 为 `4415933CE33476F14C837ABB61A1B60AF8B78CD81783896501913A7AAC69E423`。

21:23:54 和 21:24:14 两次转储均为 `0xC0000005`，指令位于 UE4SS 1195 的扫描代码（RVA `0x17fa27` / `0x17fa81`）。日志停在 PatternSleuth Phase 2；当时 Lua 游戏模组尚未启动。崩溃处机器码与发行 DLL 一致，磁盘 DLL 也与此前留存的官方包一致。原配置再次启动成功，故故障具有间歇性，目前未证明具体根因。

另两份历史转储（11-05 08:04、11-07 11:28）的异常位置在小黑盒桌面的 `UE4SSLocationLite.dll+0x2ea809`，属于不同崩溃位置，不能据此认定它导致本次扫描崩溃。用户明确要求后，已删除小黑盒 extension-artifacts 包 `4373e79179ec832bedd50ee84c744fc861d8ae0a193dc544857b9af5e3e3fb8e/native/win32-x64/UE4SSLocationLite.dll`；备份名 `Heybox-UE4SSLocationLite.dll`。仅删除这个已确认的组件，没有卸载整个小黑盒或更改其其他设置。

## 变更

将游戏 `platform/steam/ue4ss/UE4SS.dll` 从官方 1195 / `1ceefac8` 更新到官方 1217 / `4fb9b615`。保留游戏专用 `MemberVariableLayout.ini`、签名脚本、UE4SS 设置和全部已安装模组。

仅升级 DLL 的三次复查中，前两次通过，第三次（21:32:27）再次在扫描阶段崩溃。因此升级本身没有解决问题。

随后将 `platform/steam/dwmapi.dll` 替换为本目录源码构建的延迟加载代理：系统 DWM 接口立即转发到 System32，独立线程等待 10 秒后再加载同目录的 `ue4ss/UE4SS.dll`，避开游戏早期初始化阶段。仅在同目录的 `PBZ.exe` 中加载 UE4SS；支持 `--disable-ue4ss`，发现 UE4SS 已加载时不会重复加载。自定义路径参数不在这个 PBZ 专用代理的支持范围内。

只做延迟加载仍于第二次复查（21:36:51）复现扫描崩溃。最终代理 0.1.1 在加载 UE4SS 前，另设**仅当前 PBZ 进程有效**的 `RAYON_NUM_THREADS=1`，限制 PatternSleuth 的 Rayon 并行扫描；UE4SS 配置中的 `SigScannerNumThreads` 也改为 1，覆盖另一套签名扫描器。没有写入用户/系统环境变量，没有限制游戏自身的渲染线程。

Rayon 线程数环境变量依据：[官方 Rayon 文档](https://docs.rs/rayon/latest/rayon/struct.ThreadPoolBuilder.html#method.num_threads)。PatternSleuth scanner 的 `scan_pattern` 使用 Rayon `par_iter()`，两套扫描线程配置需要区分。

最终代理 SHA256：`99F8BD82F5A4B730525CF4784ECDDE6BC80017D62FBA2B124EC44BF8932B247C`。已核验本机 System32 的全部 118 个名称/序号导出与代理完全一致，每个跳转地址均指向原系统函数，`DwmIsCompositionEnabled` 实际调用通过。运行记录在 `platform/steam/PBZDelayedUE4SS.log`。

下载来源：[UE4SS 官方 experimental-latest](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/experimental-latest)。包名 `UE4SS_v3.0.1-1217-g4fb9b615.zip`；SHA256 `FBDACD0FAE434E23D53B1181F6B085219D7CBF7E2CC8A13A00303F842C38194F` 与 GitHub Release asset digest 一致。新 DLL SHA256 `AAB30033E336DF1FEAE7EE5F175A7DBDBDC0630C9C3D70F3086D212F25009F8B`。

这是对启动扫描时序和并行度的规避处理。原故障已复现，但尚未从符号化调用栈证明扫描器非法访问的更深层原因；不能把有限次成功启动等同于绝不复发。

2026-11-09 20:18：上述规避配置下再次发生启动崩溃。日志停在 PatternSleuth Phase 2，Lua 模组尚未启动；转储为 `0xC0000005`，异常指令在 UE4SS 1217 的 RVA `0x17f9b3`，与此前扫描阶段故障的现象一致，但不能证明完全相同的底层原因。20:19 再次启动时扫描通过并加载模组，这次复发说明现有规避方案不能保证启动稳定。转储及日志保存于 [`backups/PBZ-startup-crash-20261109-201816`](../../backups/PBZ-startup-crash-20261109-201816)。

## 备份与恢复

旧 DLL、代理、设置、日志、转储及存档备份：[`backups/PBZ-loader-crash-20261107-212751`](../../backups/PBZ-loader-crash-20261107-212751)。`SaveGames-before-update` 为用户退出此次正常游戏后再次备份的最新进度。

运行 `Restore.ps1` 可在游戏关闭时恢复旧 UE4SS DLL 和原代理；不恢复存档、不移除游戏模组。

## 最终验证

2026-11-07 21:39、21:40、21:41，0.1.1 代理（延迟 + Rayon 单线程）连续三次成功进入主菜单，未生成新的崩溃转储。第三次已载入当前存档，生命池日志显示转换成功，自动拾取与武器强化转移均加载且换装回调注册正常；Mods Menu / Travel Anywhere 报告 2 loaded, 0 failed。此次未改动武器等级或材料进行功能测试。

构建：运行本目录 build.cmd，需要 VS x64 工具链及 Python pefile（本机位于 build/pbz-research/debug-python）。验证代理导出：python pbz/loader-repair/test_proxy.py。构建产物另保存在 dist/pbz/loader-repair/dwmapi.dll。
