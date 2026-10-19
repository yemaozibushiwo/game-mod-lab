# 去除甲壳碎片携带上限

仅甲壳碎片的 Gameplay.GetCurrencyCap 返回 int.MaxValue，解除袋容量和升级容量限制。沿用原生拾取、入账、消费、计数及保存；念珠容量不变。HUD 隐去甲壳上限文字。

游戏使用 32 位有符号整数保存数量，因此实际存储极限为 2,147,483,647。AddShards 前对增量检查，避免极限附近加法溢出变为负数，不绕过原生入账方法。与自动吸取和 SilksongPrepatcher 共存。

构建：`dotnet build silksong/unlimited-shell-shards/UnlimitedShellShards.csproj -c Release`。
安装：`pwsh -File silksong/unlimited-shell-shards/Install.ps1 -StageForRestart`。重启后生效。
配置：`BepInEx/config/modlab.silksong.unlimitedshellshards.cfg` 中 Enabled；改动后重启。

本机程序集接口核验、编译和数值边界检查通过，尚未游戏内实测超过原容量的拾取、消费及存档重载。
