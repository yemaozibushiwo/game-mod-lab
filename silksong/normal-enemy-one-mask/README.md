# 丝之歌：普通敌人和环境最多 1 血

普通敌人的单次攻击伤害高于 1 时限制为 1；Boss 原本的伤害保持不变，不把原来打 1 血的 Boss 强制提高成 2 血。独立 BepInEx 插件，与自动吸取、死亡保留念珠、Boss 血条和罗盘常驻一起使用。

0.1.1 同时处理普通敌人、爆炸和环境伤害，包括尖刺、酸液、岩浆、蒸汽等。直接归属已识别 Boss 的攻击和带 `Self` 标记的自伤保持原生规则。原生无敌、格挡、幸运骰免伤等仍生效，伤害为零时不会改成 1。

## Boss 来源识别

`BossRoster.cs` 有从本机原生 Boss 登场标题与生命对象层级核对得到的 56 条场景/对象映射，包括钟道兽 `bone_05_boss/Bone Beast`；名称含 `Boss`、原生挑战 Boss 登记和配置补充名称也作为 Boss。碰撞体子对象与共享生命池沿父对象、`SendDamageTo` 路径识别。

明确属于普通敌人的生命组件，即使在 Boss 场景中也限制为 1。独立弹幕如保留 `HeroDamagedFSM` 来源则继续追踪其 Boss 对象。敌人／爆炸类型中，无生命组件、也无明确来源的独立攻击物，在同一场景有活跃且已识别的 Boss 时保留原伤害：这是为了保留 Boss 弹幕，代价是该场景中无法追溯来源的杂兵弹幕也可能保留原伤害。环境类型不使用这个场景推断，避免岩浆／蒸汽因同房间有 Boss 而漏掉限制。未纳入识别的特殊 Boss 需要通过日志和 `AdditionalBossNames` 补充；不将识别覆盖率写成所有 Boss 已实测。

## 安装和配置

使用与其他丝之歌插件相同的本机游戏路径和 BepInEx 引用。

```powershell
dotnet build silksong/normal-enemy-one-mask/NormalEnemyOneMask.csproj -c Release
dotnet run --project silksong/tests/enemy-damage/EnemyDamageRegression.csproj -c Release
./silksong/normal-enemy-one-mask/Install.ps1
```

配置位于游戏目录 `BepInEx/config/modlab.silksong.normalenemyonemask.cfg`。默认 `Enabled = true`；`AdditionalBossNames` 为可补充的生命对象精确名称，以分号分隔。修改后正常重启游戏。移除插件时，游戏关闭后移走 `BepInEx/plugins/ModLabNormalEnemyOneMask/SilksongNormalEnemyOneMask.dll`。

## 实现和验证

在 `HeroController.TakeDamage` 内，环境伤害和工具增伤、幸运骰免伤计算结束后，伤害效果与扣血执行前插入限制，修改这一击的 `damageAmount` 参数。此后的原生扣血、送货受击和单/双血受击效果共用修改后的值，避免只改最终扣血而让其他系统仍按双血处理。补丁保留原指令标签、异常块，检查插入锚点与方法签名，版本不符时停止补丁并记日志。

2026-10-05：12 项普通敌人/Boss/环境/自伤/身份回归检查通过，Release 编译零警告、零错误。结构检查确认修改位置在工具增伤之后、原生扣血之前，部署 DLL 哈希核对通过。尚待重启后游戏内实测。日志 `Normal Enemy One Mask loaded` 表示补丁加载；每种来源首次多血攻击会记录 `Enemy hit classified`、识别结果及修改前后伤害。

2026-10-07：用户反馈环境仍有 2 点伤害，定位到旧版明确跳过环境类型。0.1.1 扩展为环境最终伤害也最多 1，原生岩浆／蒸汽赋值为 2 后再限制。17 项规则及身份检查、原生插入位置核验通过，已部署。新日志 `Hit classified` 包含 HazardType 及限制前后伤害，便于定位具体漏网来源。实际环境受击还待用户验证。
