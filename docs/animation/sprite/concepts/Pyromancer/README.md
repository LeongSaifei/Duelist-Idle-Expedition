# Pyromancer 火炎术士

素材表序号102。招牌技能：烈焰风暴·流星陨落。

烈焰法袍与法杖，召唤巨大流星砸向敌人最密集区域，留下一片持续灼烧火海。

本交付为视觉素材，不修改战斗逻辑或数值。

逻辑画布162×162，根(81,101)，标准待机净高约61px；角色正式资源324×324、pixel_density=2，场景scale=(0.5,0.5)、offset=(-162,-202)。特效使用各自manifest中的独立画布。透明PNG，无地面投影。

正式图片：assets/sprites/Humans/Warlock/Pyromancer/。
角色场景：assets/animations/characters/Humans/Warlock/Pyromancer/animated_sprite.tscn。

|资源|动作|帧数|FPS|循环|
|---|---|---:|---:|---|
|本体|attack|4|14.0|否|
|本体|death|3|7.0|否|
|本体|hit|2|12.0|否|
|本体|idle|3|6.0|是|
|本体|walk|4|7.0|是|
|/BurningGround|burningground|2|12.0|是|
|/MeteorExplode|meteorexplode|3|12.0|否|
|/MeteorMove|meteormove|2|12.0|是|

共23张正式PNG；5个角色动作、3套独立效果。死亡停留末帧，单次爆裂效果使用显式透明终帧。

母图、各次提示词与来源位于raw/；动作计划、手工锚点和标尺分别见pose_plan.json、calibration.json、animation.json。逐姿势生成一次，不做条带切割或自动重生。

复现发布：python3 tools/sprite_cleanup/publish_single_unit.py --unit Humans/Warlock/Pyromancer --manifest docs/animation/sprite/concepts/Pyromancer/animation.json。脚本拒绝覆盖已有资源；重做前须先保存历史版本。

## 颜色更新（2026-10-30）

正式 PNG 已恢复滤镜前 HD 原色，不再叠加统一后期滤镜；画布、Alpha、锚点及动画时序保持不变。旧 tone 报告属于历史记录。母图已有的颜色与光效保留。
