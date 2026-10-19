# 丝之歌：死亡保留念珠

死亡时钱包里的念珠保持原数，不转入新产生的丝茧。普通购物、付款仍正常扣钱；死亡和复活流程、丝线损失、丝茧及死亡模式规则保持原生逻辑。安装前已有丝茧中的念珠仍按原生方式回收，不自动补回过去损失的念珠。

独立 BepInEx 插件，可与自动吸取一起使用。启用死亡荷包工具时同样保留全部钱包念珠，新丝茧的念珠池为零，避免打破丝茧重复领钱。

## 构建与安装

与 [自动吸取](../auto-loot/README.md) 共用本机游戏路径和 BepInEx 构建引用。

```powershell
dotnet build silksong/death-keep-rosaries/DeathKeepRosaries.csproj -c Release
./silksong/death-keep-rosaries/Install.ps1
```

修改游戏路径时，构建传入 `-p:GamePath="..."`，安装传入 `-GamePath "..."`。新安装下次启动生效；更新已有 DLL 前需正常退出游戏。

配置文件为游戏目录 `BepInEx/config/modlab.silksong.keeprosaries.cfg`。默认 `Enabled = true`，改为 `false` 并重启游戏即可停用。完全移除时，在游戏关闭后移走 `BepInEx/plugins/ModLabKeepRosaries/SilksongKeepRosaries.dll`。

## 实现与验证

只改 `HeroController.Die` 协程真正执行的 `MoveNext`：念珠转出额读取改为零，死亡时两条钱包赋值改为不写入。保留 IL 标签和异常块、原有堆栈签名，让原生丝茧金额计算自然得到零。加载时要求恰好一条钱包读取和两条钱包赋值，否则撤销插件补丁并写入错误日志。

2026-10-05：本机程序集 SHA256 为 `70713BB2B1F1B0C4C6B7007FA6A8446CF79818CB5E308C48C094C4D1DE7114BB`。Release 编译零警告、零错误；安装前核验死亡协程、钱包读取与赋值、丝茧金额赋值，部署后比较 DLL 哈希。尚待重启后核对日志中的 `Keep Rosaries loaded` 并完成实际死亡与丝茧回收验证。

## Benchwarp 兼容（0.1.1）

同时识别原版 geo 字段读写，以及 SilksongPrepatcher 转换后的 GetInt("geo") / SetInt("geo", value)，仍只修改死亡迭代器的一次读取与两次写入。其他资金变化和非 geo 数据访问保持原样；目标数量不匹配时停止补丁。7 项回归检查通过，并使用真实 Prepatcher 核验过改写后接口。
