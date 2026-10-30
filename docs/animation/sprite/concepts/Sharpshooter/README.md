# Sharpshooter 狙击手

素材表序号105。招牌技能：鹰眼锁定·绝命重矢。

迷彩吉利斗篷与加长复合重弓，蓄力射击全场最远目标，距离越远伤害越高且必定命中。

本交付为视觉素材，不修改战斗逻辑或数值。

逻辑画布162×162，根(81,101)，标准待机净高约40px；角色正式资源324×324、pixel_density=2，场景scale=(0.5,0.5)、offset=(-162,-202)。特效使用各自manifest中的独立画布。透明PNG，无地面投影。

正式图片：assets/sprites/Humans/Ranger/Sharpshooter/。
角色场景：assets/animations/characters/Humans/Ranger/Sharpshooter/animated_sprite.tscn。

|资源|动作|帧数|FPS|循环|
|---|---|---:|---:|---|
|本体|attack|4|14.0|否|
|本体|death|3|7.0|否|
|本体|hit|2|12.0|否|
|本体|idle|3|6.0|是|
|本体|run|4|10.0|是|
|/AimVFX|aimvfx|2|4.0|是|
|/ArrowImpact|arrowimpact|3|12.0|否|
|/SniperArrow|sniperarrow|2|12.0|是|

共23张正式PNG；5个角色动作、3套独立效果。死亡停留末帧，单次爆裂效果使用显式透明终帧。

母图、各次提示词与来源位于raw/；动作计划、手工锚点和标尺分别见pose_plan.json、calibration.json、animation.json。逐姿势生成一次，不做条带切割或自动重生。

复现发布：python3 tools/sprite_cleanup/publish_single_unit.py --unit Humans/Ranger/Sharpshooter --manifest docs/animation/sprite/concepts/Sharpshooter/animation.json。脚本拒绝覆盖已有资源；重做前须先保存历史版本。

## 颜色更新（2026-10-30）

正式 PNG 已恢复滤镜前 HD 原色，不再叠加统一后期滤镜；画布、Alpha、锚点及动画时序保持不变。旧 tone 报告属于历史记录。母图已有的颜色与光效保留。
