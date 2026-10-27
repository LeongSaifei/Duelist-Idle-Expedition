# 魔物动画重制交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次7个角色已按要求覆盖旧版。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG、162×162画布，默认根部(81,101)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|憎恶巨怪 Abomination|52px|15|1|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Undead/Abomination/animated_sprite.tscn)|
|天灾死骑 DreadKnight|50px|16|0|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Undead/DreadKnight/animated_sprite.tscn)|
|裂隙刃魔 RiftStalker|42px|16|0|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Void/RiftStalker/animated_sprite.tscn)|
|深渊触手 AbyssTentacle|64px|12|0|4|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Void/AbyssTentacle/animated_sprite.tscn)|
|星界噬者 AstralDevourer|50px|10|5|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Void/AstralDevourer/animated_sprite.tscn)|
|石化巨蜥 Basilisk|46px|13|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Swamp/Basilisk/animated_sprite.tscn)|
|沼泽巫妪 BogHag|56px|16|5|8|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Swamp/BogHag/animated_sprite.tscn)|

共10个AnimatedSprite2D场景、42个动画、109张输出帧（包含复用姿势和透明末帧）。

## 独立素材

- 憎恶：Hook/，96×64，Hook_Move。
- 星界噬者：Fireball/，96×96，Fireball_Move / Fireball_Explode。
- 沼泽巫妪：Bottle/，96×96，Bottle_Move / Bottle_Explode。

上述子目录同时存在于对应角色的sprites目录和animations目录。播放速度、循环与每帧停留时间已写入SpriteFrames。场景为视觉资源，拉拽、眩晕、吸血、减疗、石化、定身、魔免、反弹与减防仍由游戏逻辑驱动。

## 可复现来源

每个角色的concepts目录保存原始单姿势PNG、prompts_single_pose_20261024.md、animation_single_pose_20261024*.json与generation_job_20261024.json。导出报告在对应animations目录的export_report.json。素材清单sprite list.xlsx已更新已有行。
