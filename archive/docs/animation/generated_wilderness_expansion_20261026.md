# 山野灵宠动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次6个新灵宠已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG。六只灵宠使用100×100画布、根部(50,64)；独立效果采用自己的标尺。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|炽熔火蜥 LavaLizard|26px|9|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/LavaLizard/animated_sprite.tscn)|
|雷光灵狐 ThunderFox|24px|9|3|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/ThunderFox/animated_sprite.tscn)|
|极光雪鸮 SnowOwl|26px|9|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/SnowOwl/animated_sprite.tscn)|
|铁甲穿山 ArmoredPangolin|24px|11|0|4|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/ArmoredPangolin/animated_sprite.tscn)|
|灵猴武僧 StaffMonkey|28px|14|0|4|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/StaffMonkey/animated_sprite.tscn)|
|幽影灵蝠 ShadowBat|22px|11|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Wilderness/ShadowBat/animated_sprite.tscn)|

共12个AnimatedSprite2D场景、32个动画、73张输出帧（包含复用姿势）。

## 动作约定

- 火蜥：独立Fireball_Move、Fireball_Explode、Ground_Fire。雷狐：独立Lightning_VFX闪电链段。
- 雪鸮：Idle为栖木、Fly为浮空；独立冰羽与冰晶效果。首次概念图含人形持有者，保留在原始素材中，不导入游戏；雷狐同理，改用独立站姿为导出标尺。
- 穿山甲：蜷缩滚撞以关键球姿保持，节点位移由游戏控制。灵猴：五连击复用正反挥棍关键姿势，跳砸有显式离地偏移。
- 幽蝠：Hanging为倒吊睡眠；Sonic_Wave含本体施法与独立声波圈。
- 坐姿与睡卧为静态保持姿势；部分待机使用显式1px浮动。
- 技能数值、护盾、光环、治疗、缠绕、目标选择和碰撞由游戏逻辑驱动，本批交付视觉动画资源。

## 可复现来源

各角色concepts目录保存原始PNG、提示词、标尺与锚点manifest、generation_job_20261026.json。导出报告位于对应animations目录。sprite list.xlsx已登记。
