# 影之刃零 DLSS 5（本机复用）

2026-11-01 从本机《明末》复用完整组件和 ReShade.ini：ReShade 6.8.0.2155、RenoDX DLSS5 Generic v8.5.0-rc10、NVIDIA DLSSNR 310.9.16.0（Authenticode 有效）。原组件的运行日志有 ENGAGED 记录；这不代替影之刃零实测。

安装位置：`D:/SteamLibrary/steamapps/common/PBZ/platform/steam`。未替换原生 DLSS、游戏 EXE、pak 或 UE4SS 的 dwmapi.dll。

备份和组件 SHA256：[`backups/PBZ-dlss5-20261101-231850`](../../backups/PBZ-dlss5-20261101-231850)，包含安装前 Config、SaveGames 和 manifest.json。

Home 打开 ReShade，F6 切换神经渲染，F5 截图（沿用现有配置）。游戏应使用 DLSS；动态分辨率当前已关闭。神经渲染额外消耗 GPU 性能。

退出游戏后执行 `Disable.ps1` 可通过重命名本次安装的 dxgi.dll 停用。恢复时将 dxgi.dll.dlss5-disabled 改回 dxgi.dll，注意不要覆盖后来安装的其他代理。

实际状态以游戏目录 ReShade.log 的 NR-VERDICT、evals 和 NR-WARN 为准。

本机启动验证：游戏正常到达主菜单；23:19:17 日志 state=ENGAGED，feature 18 evaluation succeeded，随后 count=60。UE4SS 同时加载。尚未验证实际战斗及长时间稳定性。

后续核验：23:19:58～23:20:03 的 F6 按键在日志中记录 OFF → ON → OFF → ON；23:20:36 仍为 ENGAGED，evals=4442，NR-WARN active=0。F6 切换已确认，无需仅凭视觉差异判断。
