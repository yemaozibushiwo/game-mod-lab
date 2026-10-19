# 骰子必胜 0.1.0

和骰子朝圣者玩骰子时，每次胜负结算都由玩家获胜，按键时机不再影响输赢。保留原生入场条件、押注、投骰动画、奖池、奖励和对话流程；奖池耗尽仍按原规则结束。

实现只在 `Play Control` 状态机的 `Who Won?` 状态中，开启原生 `Always Win` 布尔变量，由原生 `HORNET` 事件进入 `Gain Rosaries`。另核对 `Wager Amount`、`Hornet Turn`、`Dice Pilgrim` 和胜利事件名称，其他布尔判定不修改。接口或场景不匹配则保留原行为。

适配本机丝之歌 1.0.30000、BepInEx 5.4.23.4。编译及离线接口、场景分支核验通过；未启动游戏，尚未做游戏内实测。

```powershell
dotnet build silksong/dice-always-win/DiceAlwaysWin.csproj -c Release
& silksong/dice-always-win/Install.ps1
```

安装目录：`BepInEx/plugins/ModLabDiceAlwaysWin/SilksongDiceAlwaysWin.dll`。下次启动加载；可将 `BepInEx/config/modlab.silksong.dicealwayswin.cfg` 的 `Enabled` 改为 `false` 后重启停用。
