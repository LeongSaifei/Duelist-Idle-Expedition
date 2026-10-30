# Toxicologist 萃毒师

素材表序号111。招牌技能：瘟疫毒气·神经麻痹。

防毒面具与铜制喷雾，投掷生化毒气瓶，使毒雾内敌人持续衰减移速并每秒流失法力。

本交付为视觉素材，不修改战斗逻辑或数值。

逻辑画布162×162，根(81,101)，标准待机净高约42px；角色正式资源324×324、pixel_density=2，场景scale=(0.5,0.5)、offset=(-162,-202)。特效使用各自manifest中的独立画布。透明PNG，无地面投影。

正式图片：assets/sprites/Humans/Alchemist/Toxicologist/。
角色场景：assets/animations/characters/Humans/Alchemist/Toxicologist/animated_sprite.tscn。

|资源|动作|帧数|FPS|循环|
|---|---|---:|---:|---|
|本体|attack|4|14.0|否|
|本体|death|3|7.0|否|
|本体|hit|2|12.0|否|
|本体|idle|3|6.0|是|
|本体|run|4|10.0|是|
|本体|toss|4|12.0|否|
|/GasCloud|gascloud|2|4.0|是|
|/PoisonBottleImpact|poisonbottleimpact|4|12.0|否|
|/PoisonBottleMove|poisonbottlemove|2|12.0|是|

共28张正式PNG；6个角色动作、3套独立效果。死亡停留末帧，单次爆裂效果使用显式透明终帧。

母图、各次提示词与来源位于raw/；动作计划、手工锚点和标尺分别见pose_plan.json、calibration.json、animation.json。逐姿势生成一次，不做条带切割或自动重生。

复现发布：python3 tools/sprite_cleanup/publish_single_unit.py --unit Humans/Alchemist/Toxicologist --manifest docs/animation/sprite/concepts/Toxicologist/animation.json。脚本拒绝覆盖已有资源；重做前须先保存历史版本。

母图编排说明：PoisonBottleMove/001 is a broken-bottle state. Runtime flight deliberately reuses the intact 000 state; 001 instead introduces PoisonBottleImpact. No regeneration or image slicing.

## 颜色更新（2026-10-30）

正式 PNG 已恢复滤镜前 HD 原色，不再叠加统一后期滤镜；画布、Alpha、锚点及动画时序保持不变。旧 tone 报告属于历史记录。母图已有的颜色与光效保留。
