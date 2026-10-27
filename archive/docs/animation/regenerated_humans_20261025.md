# 射手与刺客动画重制交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次6个角色已按要求覆盖旧版。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG、162×162画布，默认根部(81,101)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|重弩士 Ballista|48px|11|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Ranger/Ballista/animated_sprite.tscn)|
|荒原陷捕 Trapper|40px|14|4|8|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Ranger/Trapper/animated_sprite.tscn)|
|风行者 Windrunner|40px|16|1|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Ranger/Windrunner/animated_sprite.tscn)|
|影刃 ShadowBlade|38px|20|2|8|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Assassin/ShadowBlade/animated_sprite.tscn)|
|剧毒使 Poisoner|38px|18|4|8|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Assassin/Poisoner/animated_sprite.tscn)|
|决斗家 Duelist|48px|14|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Humans/Assassin/Duelist/animated_sprite.tscn)|

共12个AnimatedSprite2D场景、42个动画、106张输出帧（包含复用姿势和透明末帧）。

## 独立素材

- 重弩士：Arrow/，Arrow_Move / Arrow_Static。
- 荒原陷捕：Trap/，Trap_Open / Trap_Close / Trap_Poison。
- 风行者：Arrow/，Arrow_Move，可复用实例形成多重箭。
- 影刃：Afterimage/，独立残影与消失末帧。
- 剧毒使：Dart/ 与 SmokeCloud/，毒镖与烟幕。

上述子目录同时存在于对应角色的sprites目录和animations目录。播放速度、循环与每帧停留时间已写入SpriteFrames。场景为视觉资源，穿透、击退、陷阱触发、闪避、残影嘲讽、中毒、招架与反击仍由游戏逻辑驱动。

## 可复现来源

每个角色的concepts目录保存原始单姿势PNG、prompts_single_pose_20261025.md、animation_single_pose_20261025*.json与generation_job_20261025.json。导出报告在对应animations目录的export_report.json。素材清单sprite list.xlsx已更新已有行。
