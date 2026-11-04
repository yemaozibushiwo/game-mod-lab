# 大鲁恩装备生效与隐藏墙提示

适用于本机《艾尔登法环》1.17.1，参数包版本必须为 `11711000`。2026-10-21 核对 2.7.2.0（参数包 `11730034`）中相关事件与 16 个模型的原版未变，现有安装继续有效；`Program.cs` 重建时仍只接受 `11711000`，需要重建时先核对新参数包再放宽。补丁以当前 `Game/mod/regulation.bin` 为底，保留现有地图标记与其他参数修改；原版游戏资源只在本机解包、构建和安装，不提交或分发。

- 大卢恩由 `elden-ring/GreatRuneAlways.cpp` / `GreatRuneAlways.dll` 处理：检测本机当前玩家装备的六枚大卢恩（行 `191–196`），自动设置游戏原生卢恩弯弧激活状态 `PlayerGameData+0xFF`。仍需取得、修复并在赐福装备对应大卢恩；不消耗弯弧、不叠加全部大卢恩。引擎在角色刷新时安装对应效果；本机已验证设置状态后传送和重新读档生效，尚未验证每种切换/死亡场景是否立即刷新。
- **更正初版实现：** `EquipParamGoods.refId_default/refId_1` 是物品调用引用，不是装备时自动触发的被动槽位。只改这里无法满足需求。用户游戏测试已确认初版无效；新版构建将这六行恢复为原来的 `-1`，实际安装已从精确匹配的备份恢复参数包，隐藏墙事件和模型保留。
- 尚未打开的隐藏墙两面添加游戏原生的循环金色拾取光效 `803300`；受到攻击、开始消失时移除提示。用原有存档标记判断已经打开的墙，不自动打开，不修改隐藏墙的开门标记。
- 扫描当前游戏的共用事件 `90005525` 和火山官邸的独立事件 `16002620`，覆盖 56 个有效墙面调用、16 种模型，包含 DLC 两处调用。另有两个调用的对象不在当前地图资源中（`m21_00_00_00/21001572`、`m31_11_00_00/31111602`），记录为未解析，不宣称覆盖。独立机制、未接入上述事件的隐藏入口也不宣称已覆盖。

构建会为涉及的模型增加专用特效挂点 `950/951`，置于模型包围盒两侧的中心。原有材质、网格、动画、碰撞和已有挂点均保留；普通场景实例没有创建提示光效的事件，所以不会自行发光。实际可见度、遮挡与消失时机尚需游戏内确认。

## 构建和安装

需要 .NET 10、SoulsFormatsNEXT 源码、带 `--cli-unpack` 支持的本机 Nuxe，以及匹配游戏的 `EquipParamGoods.xml` 参数定义。项目默认沿用本仓库已有的 SoulsFormatsNEXT 路径，也可用 MSBuild 属性 `SoulsFormatsProject` 指定路径。Oodle DLL 从本机游戏读取，不随源码分发。

```powershell
.\elden-ring\rune-wall-qol\Build.ps1 -Output 'D:\Temp\rune-wall-qol-new'
.\elden-ring\rune-wall-qol\Install.ps1 -BuiltMod 'D:\Temp\rune-wall-qol-new'
```

`Build.ps1` 要求新的输出目录；提取当前游戏文件，合入已有事件/模型覆盖文件，生成补丁并回读校验。检测到已改过的事件形状、挂点冲突、不同参数版本或大鲁恩引用冲突时停止。重打包后验证其余 193 个参数文件逐字节不变、无关物品字段不变、去掉两个新增挂点后的模型序列化数据不变，以及无关事件和全部参数绑定不变。`verification.json` 记录覆盖对象和验证范围。

`Install.ps1` 要求退出游戏，并确认当前参数包仍与构建来源一致。安装前备份受影响的模组文件、存档以及 `CrimsonPoolState.ini`，逐文件复制后核对 SHA-256。继续使用已有 `Game/launchmod_eldenring.bat` 启动。停用整个补丁：退出游戏，使用安装时输出的备份路径运行：

```powershell
.\elden-ring\rune-wall-qol\Restore.ps1 -Backup 'D:\EldenRing-Save-Recovery\实际备份目录'
```

恢复脚本只还原模组文件；备份中的存档快照保留供手动恢复。首次安装后的新文件如果又被改动，恢复脚本会停止，避免删除后续修改。

## 验证范围

2026-10-02：墙面资源构建和回读校验完成；实际可见度待游戏确认。初版大卢恩参数方案经用户测试无效，已替换为 DLL。用户确认设置原生激活状态后传送生效；读取当前玩家确认激活状态为 1、拉卡德大卢恩的原生效果 `630–637` 已存在。安装 DLL 后正常重启并读档，这组效果仍存在。玩家随后确认大卢恩切换可直接生效；卸下、死亡以及与 CrimsonPool 配合的全部场景尚未专项验证。

`elden-ring/build.cmd` 构建 DLL。初版已安装用户的升级与回滚使用 `elden-ring/quest-next/Install.ps1` / `Restore.ps1`，同时安装未竟篇章的下一步功能。升级前备份在 `D:\EldenRing-Save-Recovery\2026-10-02-135623-before-quest-next-rune-fix`。内存布局参考公开的 [eldenring-rs](https://github.com/vswarte/eldenring-rs) / `eldenring` crate 0.10.0。`Probe-Rune.py` 默认只读取支持版本的当前角色，用 `--activate` 可在有效装备与身份核验后做一次单字节激活试验；它不提供永久自动功能。

事件指令语义参考 [DarkScript3 的 ER EMEDF](https://github.com/AinTunez/DarkScript3/blob/master/DarkScript3/Resources/er-common.emedf.json)，实际补丁对象和资源来自当前本机游戏。没有使用或修改 Nexus 上的第三方模组资源。
