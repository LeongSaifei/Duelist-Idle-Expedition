# 影刃 · 简约像素重绘

37号人类刺客 Humans/Assassin/ShadowBlade 已接入正式游戏。此次修正数字范围筛选遗漏，不改96号同名灵猫，也不改其他角色。

共60张PNG：54张本体姿势、5张独立残影状态与1张保留的全透明结束帧。59张独立母图由内置image_gen逐姿势生成；角色与特效各使用最多18色共享色板，Alpha0/255。逻辑身体38px，逻辑画布162×162、根(81,101)；资源324×324、根(162,202)，场景scale0.5。C方案从母图直接BOX采样，无后期调色或锐化。

| 动作 | 姿势数 | 总时长 | 播放 |
| --- | --- | --- | --- |
| Idle | 8 | 1s | 循环 |
| Attack1 | 8 | 0.3333s | 单次 |
| Attack2 | 8 | 0.4s | 单次 |
| Crouch | 4 | 0.2s | 单次 |
| Slide | 6 | 0.4s | 单次 |
| Hit | 4 | 0.2s | 单次 |
| Death | 8 | 0.6667s | 单次 |
| Run | 8 | 1s | 循环 |

Afterimage为5张可见状态共0.5秒，加原有透明末帧1/6秒；原动作总时长、循环均保留。新增Run循环为1秒。

![Godot原生动作慢放](preview_compact.gif)

预览把每个动作统一慢放一周期方便查看姿势；游戏实际播放使用上表时长。

正式图片：`assets/sprites/Humans/Assassin/ShadowBlade/`。正式动画：`assets/animations/characters/Humans/Assassin/ShadowBlade/`。打开`scenes/dev/previews/sprite_animation_preview.tscn`按F6，或在游戏角色图鉴中选择人类影刃。

旧版完整归档：`archive/character_revisions/shadowblade_simple_20261111/`，包括PNG、导入身份、动画、清单、素材表和制作输入。原2026-10-25母图及清单仍保留原位。

raw/与generation_records/保留母图和逐次生成记录。anchor_annotations.json记录人工标尺与根点，animation.json和effects/记录播放顺序及时间，delivery.json记录发布来源。

素材表仅更新37号本体与所属残影，保留其他行、策划栏、公式、样式及原生表格。目录检查、Godot导入和回归检查记录在本次本地检查目录。

2026-11-11验证：原生素材检查271项、全量逻辑回归1613项、图鉴1490项、战斗表现52项、移动42项、原生界面操作539项，均0失败；制作工具42项测试通过。全量逻辑回归退出时仍有既有资源释放警告。正式4174张PNG哈希与228套资源引用通过检查，原始归档9212个文件保持不变。素材表保留14301个单元格样式与原生表格，无公式错误。
