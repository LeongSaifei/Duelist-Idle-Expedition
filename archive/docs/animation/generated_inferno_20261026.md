# 炼狱族动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次2个炼狱魔物已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG。地狱恶犬使用100×100画布、根部(50,64)，深渊狱主使用162×162画布、根部(81,101)。独立效果采用自己的标尺。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|地狱恶犬 Hellhound|28px|13|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Inferno/Hellhound/animated_sprite.tscn)|
|深渊狱主 PitLord|64px|13|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Inferno/PitLord/animated_sprite.tscn)|

共6个AnimatedSprite2D场景、14个动画、32张输出帧（包含复用姿势）。

## 动作与独立素材

- 地狱恶犬：双头撕咬、火息施放；FlameBreath/独立火息；DeathBlast/两阶段环形自爆。
- 深渊狱主：燃火巨刃斩击、举爪施法；Meteor/陨石飞行；MeteorImpact/两阶段落地冲击。

每个计划姿势只生成一次，不检查帧间重叠，不自动质量重生成。待机复用姿势并使用显式1px起伏。真实灼伤、死亡爆炸伤害、陨石选点与眩晕由战斗逻辑控制，本次交付视觉动画资源。

## 可复现来源

各角色concepts目录保存raw_single_pose_20261026/原始单姿势PNG、prompts_single_pose_20261026.md、标尺与源锚点manifest、generation_job_20261026.json；sprite list.xlsx已登记。
