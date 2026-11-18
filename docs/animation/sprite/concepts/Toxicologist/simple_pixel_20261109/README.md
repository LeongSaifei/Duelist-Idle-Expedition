# Toxicologist · 简约像素重绘

正式角色：`assets/sprites/Humans/Alchemist/Toxicologist/`。
正式动画：`assets/animations/characters/Humans/Alchemist/Toxicologist/`。

逻辑身体净高 42px；逻辑画布162×162，根(81,101)。
资源画布324×324，根(162,202)，场景scale=0.5；保持原有世界比例。
共59张正式PNG，角色全动作共用18色；Alpha为0/255，无后期滤镜。

## 动作

| 动作 | 姿势数 | fps | 循环 |
| --- | ---: | ---: | --- |
| attack | 8 | 18.6667 | 否 |
| death | 8 | 7 | 否 |
| hit | 4 | 16 | 否 |
| idle | 8 | 8 | 是 |
| run | 8 | 20 | 是 |
| toss | 6 | 12 | 否 |

保留原动作总时长；新增移动使用Run8帧。透明结束帧另保留原有不可见停留时间。
单姿势母图、实际提示词和参考图记录在raw/、generation_records/与prompts.json。
anchor_annotations.json保存手工身体标尺与各倒地姿势接触点，不按Alpha包围盒缩放。
preview.gif来自正式Godot场景的48次实际取样；非循环动作在预览中按采样时段展示。

## 历史

上一正式版本备份：`archive/character_revisions/toxicologist_case_canonical_20261110`。
原始素材归档archive/character_assets_20261026保持不变。
本次不修改角色数值、技能逻辑或前38位角色。

透明结束帧：
- `assets/sprites/Humans/Alchemist/Toxicologist/PoisonBottleImpact/PoisonBottleImpact/005.png`
