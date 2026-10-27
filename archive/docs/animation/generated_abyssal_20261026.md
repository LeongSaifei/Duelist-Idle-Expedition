# 深海族动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次4个深海族已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG。四个角色使用162×162画布、根部(81,101)。独立效果采用自己的标尺。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|巨螯潮蟹 CrabBrute|52px|13|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Abyssal/CrabBrute/animated_sprite.tscn)|
|深海塞壬 Siren|60px|13|4|8|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Abyssal/Siren/animated_sprite.tscn)|
|溺亡船长 DrownedCaptain|50px|14|2|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Abyssal/DrownedCaptain/animated_sprite.tscn)|
|鮟鱇密使 AnglerCultist|42px|13|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Abyssal/AnglerCultist/animated_sprite.tscn)|

共8个AnimatedSprite2D场景、26个动画、61张输出帧（包含复用姿势）。

## 动作与独立素材

- 巨螯潮蟹：巨大左螯的抬螯、落击和闭螯防御姿势。
- 深海塞壬：双相位蛇尾浮游；WaterOrb/水波弹和水花；CharmSong/歌声魅惑波。
- 溺亡船长：弯刀近战，Ghost_Anchor含飞锚蓄力与脱手姿势；GhostAnchor/含独立飞锚与落锚冲击。
- 鮟鱇密使：珊瑚杖近战与额灯施法，BlindFlash/独立致盲闪光。

按用户要求，每个关键姿势只生成一次，不检查帧间重叠，不自动质量重生成。部分待机复用姿势并使用显式1px浮动。防御减伤与反伤、魅惑选敌和3秒混乱、飞锚链条延伸与拖拽、闪光作用范围及命中率数值由战斗逻辑控制，本次交付视觉动画资源。

## 可复现来源

各角色concepts目录保存raw_single_pose_20261026/原始单姿势PNG、prompts_single_pose_20261026.md、标尺与源锚点manifest、generation_job_20261026.json；sprite list.xlsx已登记。
