# 羽毛笔实时更新地图

**此自制插件保持停用：本机功能已由 Nexus Better Map 1.0.2 替代并确认加载。开启地图前刷新，不再持续轮询；当前安装及运行验证状态见 [Nexus 替代方案](../nexus-map-mods/README.md)。未确认此自制插件是之前卡死原因。**



持有羽毛笔和对应区域地图时，探索记录或地图数量改变后自动调用原生 GameManager.UpdateGameMap，默认每 0.5 秒检查一次，无需坐长椅。沿用游戏原本的房间记录、地区地图限制和隐藏地图模式，不揭示未探索区域；标记更新队列也会刷新。由游戏正常存档保存结果。



构建：`dotnet build silksong/realtime-quill/RealtimeQuill.csproj -c Release`。

安装：`pwsh -File silksong/realtime-quill/Install.ps1 -StageForRestart`。

配置：`BepInEx/config/modlab.silksong.realtimequill.cfg`，Enabled 可关闭，IntervalSeconds 调整检查间隔。



本机编译及原生程序集接口检查通过。需正常重启游戏后验证进入新房间、购买地区地图和开地图时的显示；尚未完成游戏内实测。


0.1.1：仅在 GameState.PLAYING、未暂停且背包关闭时刷新；当前场景必须有已拥有的地图和图像。进入无地图区域或菜单时不执行 SetupMap，待条件恢复后再处理原更新队列。
