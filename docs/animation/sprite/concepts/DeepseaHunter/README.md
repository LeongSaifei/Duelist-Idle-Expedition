# DeepseaHunter 深渊猎手

素材表序号123。招牌技能：激流突刺·碎甲穿心。

鱼人外骨骼与背刺双叉，在水流波纹中高速冲锋，骨叉破除护甲并造成重伤禁疗。

本次交付为视觉素材，不改变战斗逻辑或数值。

角色逻辑画布[162, 162]，根[81, 101]，标准待机净高约48px；资源画布[324, 324]、pixel_density=2，场景scale=(0.5,0.5)、offset=[-162, -202]。特效使用各自manifest的独立画布。真实透明PNG，无地面阴影。

正式图片：assets/sprites/Monsters/Abyssal/DeepseaHunter/。
角色场景：assets/animations/characters/Monsters/Abyssal/DeepseaHunter/animated_sprite.tscn。

|资源|动作|帧数|FPS|循环|
|---|---|---:|---:|---|
|本体|attack1|4|14.0|否|
|本体|attack2|4|14.0|否|
|本体|death|3|7.0|否|
|本体|hit|2|12.0|否|
|本体|idle|3|6.0|是|
|本体|run|4|10.0|是|
|本体|waterdash|4|16.0|否|
|/WaterDashVFX|waterdashvfx|3|14.0|否|

共27张正式PNG，7个角色动作、1套独立效果。死亡动画停留末帧，单次效果使用显式透明终帧。

母图与实际调用提示词位于raw/；动作计划、手工标尺及源锚点见pose_plan.json、calibration.json、animation.json。每姿势生成一次，不做条带切割、重叠检查或审美重生。

发布命令：python3 tools/sprite_cleanup/publish_single_unit.py --unit Monsters/Abyssal/DeepseaHunter --manifest docs/animation/sprite/concepts/DeepseaHunter/animation.json --stamp batch_114_128_20261028。该脚本拒绝覆盖已有资源，重新制作前必须保留历史。

## 颜色更新（2026-10-30）

正式 PNG 已恢复滤镜前 HD 原色，不再叠加统一后期滤镜；画布、Alpha、锚点及动画时序保持不变。旧 tone 报告属于历史记录。母图已有的颜色与光效保留。
