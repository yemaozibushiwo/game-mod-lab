# 法环独立安装包

运行 `python elden-ring/packaging/build_packages.py`，从已有编译产物和本机核验资源生成 10 个独立 ZIP 到 `dist/elden-ring/packages-local/`。可用 `--game` 指定本机 Game 文件夹，`--output` 指定输出目录。脚本只读取游戏目录，不安装、不修改存档；不自动重新编译 DLL。

每包包含 `Game/` 文件树、中文说明、许可证、`package.json` 哈希清单、`安装.cmd` 和通用 `Manage-Package.ps1`。安装器要求显式指定 Game 目录，支持 `-VerifyOnly` 只读检查，以及 `-RestoreBackup` 按安装时输出的备份目录还原。已有 INI 会保留，资源同名冲突会拒绝覆盖。安装失败会回滚本次写入文件；恢复拒绝覆盖安装之后被其他工具更改的文件。

6 个独立 DLL 包及 QuestNext 配套语言包使用 Elden Mod Loader。CrimsonPool / InfiniteFP 的配置仍在 Game 根目录。QuestNext 包同时收齐基础英文、简体中文历史与新增指引文本，不依赖预装 Quest Log。

PlayerAirJump、WallHints、KeyLootMap 使用现有 Mod Engine 2 的 `mod` 目录，不能直接放入 `mods`。这三个包包含游戏资源，只用于本机离线备份，不提交 Git 或公开分发。地图包包含原生地图、菜单、中文文本和已适配的参数包；与其他参数模组需要另行合并。地图包严格绑定当前原版参数哈希和 EXE 2.7.2.0；墙和多段跳沿用已核对资源基础不变的两版 EXE。

打包从 `.modlab` 核验快照读取地图参数和墙资源，复核快照哈希；地图其他 6 个文件和 Quest Log 基础语言读取本机已安装文件。ZIP CRC 及每个归档载荷的 SHA-256 会在生成后复核。此流程只证明文件打包与安装行为，游戏内效果仍以各功能原有验证记录为准。

执行 `python elden-ring/packaging/test_packages.py` 验证全部包的解压、文件哈希、临时游戏目录安装/恢复、配置保留、重复安装、冲突与损坏拦截。不会启动游戏或写入真实游戏目录。
