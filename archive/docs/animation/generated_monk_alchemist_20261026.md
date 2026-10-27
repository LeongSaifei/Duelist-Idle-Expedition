# 武僧与炼金角色动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次4个角色已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG、162×162画布，默认根部(81,101)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|铁拳武僧 IronFist|50px|19|1|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Monk/IronFist/animated_sprite.tscn)|
|灵风行者 WindDancer|40px|13|1|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Monk/WindDancer/animated_sprite.tscn)|
|狂人药剂 MadChemist|42px|12|6|9|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Alchemist/MadChemist/animated_sprite.tscn)|
|纵火先锋 Pyromaniac|48px|13|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Alchemist/Pyromaniac/animated_sprite.tscn)|

共11个AnimatedSprite2D场景、29个动画、68张输出帧（包含复用姿势）。

## 动作与独立素材

- 铁拳武僧：Attack1冲拳、Attack2正反连拳、Parry交叉招架；FistTrail/独立拳劲。
- 灵风行者：旋风腿和带显式离地偏移的Step_Dash；WindGust/独立气劲。
- 狂人药剂：投掷与饮药；Bottle/独立飞瓶与破瓶；AcidPuddle/两阶段泥潭；Enraged/增大狂暴形态待机。饮药后由游戏切换狂暴场景。
- 纵火先锋：铜制双筒皮管喷火枪本体开火；FlameWave/独立锥形火焰循环；GroundFire/独立余火。

按用户要求，每个关键姿势只生成一次，不检查帧间重叠，不自动质量重生成。百裂拳使用左右拳姿编排高速连打。狂暴形态使用独立身体标尺；主角色画布和原点固定。概率招架、反击触发、闪避加攻速、强酸减抗、残血变身、碰撞与120度锥形伤害判定由战斗逻辑控制；本次交付视觉资源。

## 可复现来源

各角色concepts目录保存raw_single_pose_20261026/原始PNG、prompts_single_pose_20261026.md、标尺与源锚点manifest、generation_job_20261026.json。sprite list.xlsx已登记。
