# Boss 门口／场景入口复活

采用 [Stakes of Marika - Rebirth Anywhere](https://www.nexusmods.com/hollowknightsilksong/mods/46) 原作者 kassent 发布的 RebirthAnywhere 1.0.7，文件 ID 2441。原版 DLL 不修改、不随本仓库分发。

默认死亡后在当前场景入口复活，普通房间也适用。要指定 Boss 门口位置，站在安全位置按 F8；手柄先按住 L3 再按 R3。进入其他房间后，复活点随该房间入口更新。F9 切换整个功能。F10 会主动死亡并清除模组复活设置、返回长椅，不是普通开关。

原版在 HeroController.Die 的前缀设置临时复活场景／标记，记录场景入口并创建原生 RespawnMarker；Respawn 协程补丁负责自定义醒来状态。死亡保留念珠插件修改 Die 迭代器内的 geo 读写，两者不修改同一条逻辑；这一静态检查不能代替实际死亡验证。Bonfire Teleport 的长椅复活标记在上游复活模组中被识别并跳过，不当作新的场景入口。

本机 121 个外部方法／字段引用核验通过。下载 ZIP SHA256 `94288dd32104c293aafb09c15362e5c816cb8036cfc93415b2cf66265245de41`，与 Nexus 文件页的 VirusTotal 文件哈希一致。

安装脚本：正常退出游戏后运行 `silksong/boss-door-respawn/Install.ps1`。脚本先备份存档与已有配置，再复制原始 DLL，设置 EnableModFeature=true，不修改其他插件。

2026-10-06 用户正常退出后完成安装，存档备份：build/silksong/nexus/rebirth-backup/20261006002206。重新启动的日志确认 RebirthAnywhere 1.0.7 已加载并启用，其他八个插件同时正常加载，无 Harmony 加载异常。实际 Boss 死亡复活位置、自定义复活及死亡保留念珠联合运行仍待游戏内验证。
