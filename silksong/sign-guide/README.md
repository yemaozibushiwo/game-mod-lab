# 路牌说明 0.1.0

暂停时在画面右侧查看原生路牌图案与中文解释，收录 20 个条目。图案从本机游戏 SpriteAtlas 提取，文字按原生资源名称和实际功能整理；不能确认具体费用或任务效果的地方，以现场提示为准。

## 操作

- 暂停后按 **F7** 或 **手柄 Y**，打开 / 收起说明。
- **LB / RB** 或 **PageUp / PageDown** 翻页。
- 也可点击右上角“路牌说明”按钮及面板内的翻页按钮。
- 恢复游戏后自动隐藏，下次打开仍可查看。

第一条就是用户截图的“三圆筒与针”工坊标记，资源名 `song_city_break_sign_pins_workshop`，确认出现在 `under_05` 场景。其余包含长椅、钟道车站、地图、针匠、古物商、念珠银行、信使、饮食、跳蚤旅团、升降通道、钟祠、圣堡、聚居地、营地、图书、浴場、文字牌和箭头。

采用独立说明面板，读取暂停状态，不修改暂停状态、原生菜单导航、存档或资源。每页 3 条，共 7 页；使用本机微软雅黑字体，以屏幕比例缩放。原版门牌有外框、破损及地区变体，按核心图案识别；此版本是常见路牌图鉴，并未自动识别玩家面前的路牌或翻译所有装饰符文。

```powershell
dotnet build silksong/sign-guide/SignGuide.csproj -c Release
& silksong/sign-guide/Verify.ps1
& silksong/sign-guide/Install.ps1
```

适配本机丝之歌 1.0.30000 / BepInEx 5。安装到 `BepInEx/plugins/ModLabSignGuide/SilksongSignGuide.dll`，下次启动生效。可在 `BepInEx/config/modlab.silksong.signguide.cfg` 中设 `Enabled = false` 后重启停用。

编译无警告、无错误；42 个游戏 / Unity 接口核验通过；20 张内嵌图片及中文文字尺寸检查通过。按用户要求未启动游戏，未做游戏内布局和手柄输入实测。
