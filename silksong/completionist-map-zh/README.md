# Completionist Map 简体中文补丁 0.1.1

适配原版 Completionist Map 1.0.3。独立汉化插件，原模组 DLL 与地图数据不作修改。

0.1.1 修复：实际加载器会把原模组引用的 TMPro 重命名为 TMProOld；0.1.0 的地图字体补丁因此类型不匹配并撤销了全部汉化。现在字体适配按运行时类型处理，左侧分类悬停汉化独立加载，不再被可选标记字体功能的失败连带撤销。

汉化内容：36 个分类名称；加载提示；配置项说明；244 条从本地游戏资源提取的物品名称索引（运行时读取游戏现有中文，不打包游戏译文）；复用游戏已加载的工具、消耗品、古物、任务、敌人中文名称。未命名的机关等使用中文类型名称，Shift 高级视图保留内部标识用于排错。只索引已核实的名称，不把未知 NPC 或物品猜译成特定名字。

为模组的分类提示使用微软雅黑或黑体，为地图悬停文字创建动态中文 TMP 字体。仅作用于模组创建的文字，不替换游戏全局字体。

安装不覆盖现有分类勾选、传送或其他设置。配置文件中的键、区段和枚举值保持原样以兼容原存档；下次加载时生成中文说明。完整地图左侧左键开关分类，悬停查看中文分类名，悬停地图标记查看名称。

构建：`python silksong/completionist-map-zh/Generate-NativeNames.py`，然后 `dotnet build silksong/completionist-map-zh/CompletionistMapZh.csproj -c Release`。生成名称索引需要本地已提取的游戏资源。退出游戏后运行 `silksong/completionist-map-zh/Install.ps1`。安装器备份原模组和配置，检查文件哈希并验证其他插件未变。

只完成编译、静态接口和覆盖范围检查；按用户要求未启动游戏，中文字体与提示布局尚未实机验证。

撤回：退出游戏，把 `BepInEx/plugins/ModLabCompletionistMapZh` 整个移出 plugins 即可，不需要恢复原模组或存档。
