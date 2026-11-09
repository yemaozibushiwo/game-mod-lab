# 只狼：影逝二度

当前源码针对游戏 1.06，使用已有 ASI Loader。功能、配置和验证边界记录在 [field-notes](../docs/field-notes.md)。

| 功能 | 源码 | 配置样例 |
| --- | --- | --- |
| 葫芦治疗量并入生命池 | [GourdHealth.cpp](GourdHealth.cpp) | [GourdHealth.ini.example](GourdHealth.ini.example) |
| 紧凑血条 | [GourdHealthHUD.cpp](GourdHealthHUD.cpp) | [GourdHealthHUD.ini.example](GourdHealthHUD.ini.example) |
| 指定消耗品不减 | [InfiniteGoods.cpp](InfiniteGoods.cpp) | [InfiniteGoods.ini.example](InfiniteGoods.ini.example) |
| 指定增益无限持续 | [InfiniteBuffs.cpp](InfiniteBuffs.cpp) | [InfiniteBuffs.ini.example](InfiniteBuffs.ini.example) |

执行 `sekiro/build.cmd` 构建；脚本先运行纯算术检查，产物写入 `dist/sekiro/`。退出游戏后将需要的 ASI 和相应 INI 放入游戏根目录。各功能可设置 `Enabled=0` 停用；葫芦转换停用后坐佛会正常补充。
