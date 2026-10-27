# 符文武士、审判骑士与专精角色动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次6个角色已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG、162×162画布，默认根部(81,101)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|符文魔剑 Spellblade|50px|17|1|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Samurai/Spellblade/animated_sprite.tscn)|
|异端审判 Inquisitor|52px|13|1|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Knight/Inquisitor/animated_sprite.tscn)|
|时灵法师 Chronomancer|58px|13|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Warlock/Chronomancer/animated_sprite.tscn)|
|火炮重手 Cannoneer|48px|10|3|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Ranger/Cannoneer/animated_sprite.tscn)|
|训鹰猎侠 Falconer|42px|12|6|8|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Ranger/Falconer/animated_sprite.tscn)|
|怪盗幻影 PhantomThief|38px|13|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Assassin/PhantomThief/animated_sprite.tscn)|

共14个AnimatedSprite2D场景、39个动画、93张输出帧（包含复用姿势与计划透明末帧）。

## 独立素材与播放约定

- 符文魔剑：ElementBurst/，冰火元素爆发；Attack1与Attack2分别为冰刃和火斩。
- 异端审判：SilenceSeal/，独立沉默封印。
- 时灵法师：TimeField/，时间回溯场。
- 火炮重手：Shell/ 为炮弹移动；ShellExplosion/ 为爆炸动画。
- 训鹰猎侠：Falcon/，猎鹰飞行与俯冲啄击；Arrow/，弓箭投射物；本体Attack为放鹰，Attack_Bow为射箭。
- 怪盗幻影：VanishPuff/，瞬移烟雾；本体Vanish以透明帧结束。

部分待机采用显式1px浮动。静态投射物通过节点位移飞行，抛物线、碰撞、目标选择和鹰的盘旋路径由战斗逻辑驱动。伤害、冰冻减速、灼烧、法力燃烧、沉默、生命回溯与偷取怒气等技能数值不包含在视觉资源中。

## 可复现来源

各角色concepts目录保存原始单姿势PNG、prompts_single_pose_20261026.md、animation_single_pose_20261026*.json、generation_job_20261026.json。导出报告位于对应animations目录。sprite list.xlsx已登记。
