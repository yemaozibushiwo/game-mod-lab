# 人物无限多段跳（1.17.1，修正版 0.2.0 手柄实测通过）

2.7.2.0（2026-10-20 更新）中原版 `c0000.hks` 哈希不变，安装脚本已放行该版本；该版本下的跳跃效果尚未实测。

在空中再次按原跳跃键，可以重复起跳；普通下落中也可以起跳。没有额外快捷键和次数上限。每次起跳沿用原生动作、方向、高度与精力条件。骑乘、AI、梯子下落、击飞和死亡不触发新逻辑。

0.1.0 版已经由用户用手柄实测，空中再次按键无效。此前的 Lua 模拟检查没有覆盖游戏中的输入过滤，因此不能视为功能通过。

0.2.0 已于 2026-10-02 安装并按原模组配置重启，用户确认空中松开后连续三次按手柄跳跃键，每次都能重新腾起。安装备份：`D:\EldenRing-Save-Recovery\2026-10-02-224042-before-player-air-jump`。键盘及特殊战斗状态未做专项实测。

0.2.0 在主 `Update` 中读取 `ActionDuration(1108,6)`，检测松开后重新按下，而不依赖空中可能被过滤的 `ActionRequest(1106,6)`。空中保持至少 0.1 秒后才接受新按键，并只在正常人物跳跃和普通下落处理函数中执行。原生 `ExecJump` 保留给地面跳跃；空中版本从当前原生函数自动生成，仅去掉动作请求判断，保留精力、方向、负重和动作设置。没有修改 Havok 行为图或物理内存。

补丁基于本机 DLC 容器中原版 `action/script/c0000.hks`，SHA-256 为 `BB8E5E9DF8E73182C029C507FB0A01C2F9AC8F31AB9E5C26675AB5084927CDCA`。用 [DSLuaDecompiler](https://github.com/katalash/DSLuaDecompiler) 反编译当前脚本；所有其他原代码保持不变，特别是全部骑乘逻辑。参考 API 名称来自 [EldenRingHKS](https://github.com/soulsmods/EldenRingHKS)，时长检测思路参考 MojoW 公布的 [人物多段跳合并说明](https://www.nexusmods.com/eldenring/articles/626)。新代码独立编写，跳跃动作代码来自本机当前游戏。

完整游戏脚本只在本机构建和安装，不提交或分发到源码仓库。仓库保存补丁生成器、逻辑检查和安装恢复脚本。

## 构建与检查

先用 DSLuaDecompiler 反编译本机上述版本的 `c0000.hks` 和 `common_define.hks`，写入 `build/player-air-jump/c0000-current.lua`、`common_define.lua`。用 Python 执行：

```text
python elden-ring/player-air-jump/build_patch.py --raw <原版c0000.hks> --decompiled build/player-air-jump/c0000-current.lua --output dist/elden-ring/player-air-jump/action/script/c0000.hks
python -m pip install --target build/player-air-jump/python-deps lupa
python elden-ring/player-air-jump/test_patch.py
```

构建器校验原版哈希，验证撤销所有插入块后与反编译输入逐字一致。完整脚本通过 Lua 5.1 编译、初始化和 22 项检查，包括动作请求为零时的新按键、100 次重复起跳、长按不重复、地面按住进入空中不额外跳、骑乘/召唤/AI/落地/死亡/精力耗尽、击飞和受伤优先级。测试不模拟游戏物理或 Havok 动作图，因此空中实际腾起、键盘和手柄操作仍需游戏内检验。

## 安装与恢复

游戏关闭后运行 `Install.ps1`，安装到已有 Mod Engine 2 目录的 `mod/action/script/c0000.hks`。允许更新哈希精确匹配的 0.1.0 版，遇到其他同名模组则停止。先备份当前存档和已有同名脚本，校验游戏 EXE 版本及构建报告，不改动参数包、其他 DLL 或存档。使用原来的 `launchmod_eldenring.bat` 启动。

若游戏的 Lua IO 可用，修正版会向本机 `Game/PlayerAirJump.log` 写入加载、空中输入和动作派发信息。日志只证明脚本执行和派发请求，不能代替实际腾起验证。

停用时在游戏关闭后执行 `Restore.ps1 -Backup <本次备份目录>`。恢复器只处理本补丁安装的目标；若它已被其他模组修改则停止恢复。
