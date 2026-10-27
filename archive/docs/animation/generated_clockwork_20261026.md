# 机巧族动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次4个机巧族已生成并登记。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG。蒸汽巨像、发条狙手使用162×162画布、根部(81,101)；锯刃发条、磁暴球核使用100×100、根部(50,64)。独立效果采用自己的标尺。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|蒸汽巨像 SteamGoliath|64px|13|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Clockwork/SteamGoliath/animated_sprite.tscn)|
|锯刃发条 SawbladeScamp|28px|13|1|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Clockwork/SawbladeScamp/animated_sprite.tscn)|
|发条狙手 ClockworkSniper|50px|11|2|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Clockwork/ClockworkSniper/animated_sprite.tscn)|
|磁暴球核 TeslaCore|26px|10|5|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Clockwork/TeslaCore/animated_sprite.tscn)|

共10个AnimatedSprite2D场景、25个动画、57张输出帧（包含复用姿势）。

## 动作与独立素材

- 蒸汽巨像：Steam_Burst本体过载排汽；SteamCloud/独立白汽扩散效果。
- 锯刃发条：Charge冲刺、双锯拉扯；Death本体崩解，GearExplosion/独立齿轮自爆。
- 发条狙手：Laser_Aim本体蓄力保持2秒；Bolt/独立穿甲弩矢；Laser/独立瞄准红线。
- 磁暴球核：Attack本体放电、Overload_Pulse过载；Arc/独立电弧折跳段，Pulse/独立电磁脉冲。

按用户要求，每个关键姿势只生成一次，不检查帧间重叠，不自动质量重生成。待机可复用姿势并使用显式1px浮动。链电目标、2秒蓄力触发、瞄准线伸缩、冲刺位移、碰撞、自爆伤害、低于40%生命的行为及护盾由战斗逻辑控制；本次仅交付视觉动画资源。

## 可复现来源

各角色concepts目录保存raw_single_pose_20261026/原始单姿势PNG、prompts_single_pose_20261026.md、标尺与源锚点manifest、generation_job_20261026.json；sprite list.xlsx已登记。
