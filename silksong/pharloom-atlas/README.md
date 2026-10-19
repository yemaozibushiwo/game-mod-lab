# Pharloom Atlas 安装记录

2026-10-09 安装原作者 Dakusan 的 Pharloom Atlas 1.1.0 与附带 Silk Developer Helpers 2.0.0。来源：https://silksong.dakusan.com/Downloads/PharloomAtlas_1.1.0.zip 。ZIP SHA256 为 `fa52c4613fca4c086ea0776065462c92c9cc121e8e0b2fd78d5a56c1da2a7f1a`，与 Nexus mod 755、file 3082 的 VirusTotal 链接哈希一致。原始包存于忽略的 build 目录，没有重新发布作者文件。

安装位置：`D:\SteamLibrary\steamapps\common\Hollow Knight Silksong\BepInEx\plugins\dakusan`。中文翻译及原始地图数据库一并安装，未修改 DLL。配置为中文，地图侧栏默认打开。侧栏或搜索窗口打开时显示鼠标，可直接点击。F8 或手柄左侧菜单键（View）切换侧栏；十字键移动选项，右侧菜单键（Menu）确认；标记模式下 Y 选中光标下的图标。NPC 分类始终显示，数据库含 145 个 NPC 地点条目（同一人物可能有多个剧情地点），收集品、物品、装备和任务物品等 29 个分类显示全部，已取得且具备追踪数据的项目按作者逻辑变色。其他分类可在侧栏调整。

关闭重复的自动绘图、额外罗盘、人物图标动画、99 标记、标记位置重置修改、图片下载和错误日志上传。SilkDev 不自动进入存档、不跳过开场、不拦截全部游戏输入。原有 BetterMap、BonfireTeleport、AlwaysCompass 等文件未改动。

1446 个外部方法/字段引用、32 个具名 Harmony 目标通过本机静态核验。多维数组运行时生成的 Get/构造器不作为可解析元数据成员检查。Atlas 的 PlaceMarker 后置钩子只维护标记标签字典，99 标记功能关闭；BonfireTeleport 的传送前置钩子保留。仍存在共享地图及输入钩子，因此静态检查不等于运行时兼容性已验证。

备份与核验报告：`build/silksong/nexus/atlas-install.json`。安装时备份存档、配置，并核对全部 63 个原有插件目录文件的哈希。按用户要求未启动游戏，没有进行实际地图、无地图区域菜单、长椅传送验证。作者说明 NPC 剧情状态追踪及收集进度数据仍不完整；地点标记不是 NPC 的实时定位。
