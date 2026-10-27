# 山野灵宠动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次6个角色已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG。五种动物使用100×100画布、根部(50,64)；树精守卫使用162×162、根部(81,101)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|战熊 WarBear|30px|12|0|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/WarBear/animated_sprite.tscn)|
|银狼 SilverWolf|24px|11|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/SilverWolf/animated_sprite.tscn)|
|铁鬃野猪 IronBoar|26px|11|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/IronBoar/animated_sprite.tscn)|
|灵鹿 SpiritStag|32px|10|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/SpiritStag/animated_sprite.tscn)|
|雷鹰 StormHawk|25px|10|0|4|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/StormHawk/animated_sprite.tscn)|
|树精守卫 Treant|50px|10|0|4|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/Treant/animated_sprite.tscn)|

共6个AnimatedSprite2D场景、29个动画、64张输出帧（包含复用姿势）。

## 动作约定

- 铁鬃野猪：Charge与Run共用冲锋关键姿势，播放速度分别设置。
- 雷鹰：Fly为浮空循环，俯冲和死亡保留虚拟根部；身体标尺不含展开翼展。
- 坐姿与睡卧为静态保持姿势；部分待机使用显式1px浮动。
- 技能数值、护盾、光环、治疗、缠绕、目标选择和碰撞由游戏逻辑驱动，本批交付视觉动画资源。

## 可复现来源

各角色concepts目录保存原始PNG、提示词、标尺与锚点manifest、generation_job_20261025.json。导出报告位于对应animations目录。sprite list.xlsx已登记。
