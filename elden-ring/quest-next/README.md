# 未竟篇章：下一步

在现有 Quest Log 的每个已发现 NPC 子菜单第一行新增「下一步：地点与条件」。点击后，游戏的 ESD 解释器读取当前任务标记、物品和计数，选择对应中文指引；原来的所有历史记录保留。覆盖原模组 34 条任务（28 条本篇、6 条 DLC，其中安帕赫/弗蕾亚、托莉娜/修里耶合并）。

当前构建 `1.0.0-next.3` 包含 281 个指引分支。每个分支在居中窗口一页显示完整文字，确认返回 NPC 目录；不再分页。按 60 个显示宽度单位换行（汉字占两单位，最多 30 个汉字），加标题后最多十一行。检查原版 `01_010_messagebox.gfx` 可见 Text_0 至 Text_10 的多行布局，文本区域宽 870 像素、字高 24 像素；当前换行宽度留有余量。生成测试保证全文字符保留、最长指引不超十一行；实际游戏布局仍需玩家确认。

分支、死亡、完成阶段不会简单指向下一条历史记录：例如米莉森的两种结局分别处理，古兰格交齐九个死根即显示收尾，塞尔维斯三种药水去向汇合到回报阶段。纠正菈妮未设置标记引起的提前跳步，忽略原作者在 D、格威死亡记录里误复用的菈雅标记；这些修正只用于指引，原历史内容保留。另恢复上游意外启用测试条件的罗德莉卡任务可见条件。

原模组未细分的阶段仍无法精确区分。例如海妲早期给葡萄、角人首次迁移、帕奇任务收尾，会给出「若已完成 A 则去 B」的地点和条件，不保证 NPC 一定已经在那里。先读完整对话、在赐福休息或重载区域通常才会触发迁移。任务截止点和分支提示以 `guidance.json` 中的实际文字为准。没有增加地图标记，也没有自动推进任务或修改任务存档标记。

## 构建

运行 `Build.ps1`，依赖 MSVC、CMake、Python 和四个固定版本的 MIT 上游依赖。`generate.py` 以本地固定 Quest Log 源码和中文数据生成 ESD 状态，输出到 `build/quest-next/patched`；DLL 和文本输出到 `dist/elden-ring/quest-next`。仅支持本机 ER 可执行文件时间戳 `6A96B418`、映像大小 `05E0DA00`；版本不匹配不安装钩子。

运行 `python test_guidance.py` 验证 34 个菜单覆盖、历史条件保留、分支优先级、九死根计数、菈妮未推进误报、文本解析等。编译成功不代表实际游戏菜单已验证，仍需要在赐福打开菜单检查。

安装替换 `Game/mods/erquestlog.dll`，新增 `Game/mods/questlog_lang/questlog_next.lang`。现有 ini、其他 DLL 和原语言文件保留。新增指引文本当前是简体中文。运行中的 DLL 要先正常退出游戏再替换。

## 来源与授权

- Quest Log：<https://github.com/EldenRingQuestGiver/EldenRingQuestLog>，提交 `154b74f59b6a7f853532a193997ea0735050a8a4`；MIT，原授权见 `vendor/questlog-next/LICENSE.txt`。
- QuestPath 中文地点/步骤数据：<https://github.com/imCioco/ER_QuestPath-Lang>，提交 `ce009d336c4c8ad051dccdcd67a290b90e5db58c`；MIT，授权见 `data/QUESTPATH-LICENSE.txt`。仅复用其公开的中文数据，没有安装 QuestPath 的覆盖层。
- 本仓库的 `guidance.json` 对历史阶段与后续步骤建立映射，并补充条件和分支说明。
