# 龙裔与仙灵动画交付（2026-10-26历史记录）

> 2026-10-27续作已补回下列16项并发布二倍精度正式资源，最新状态见[续作交付](generated_dragon_spirits_resume_20261027.md)。以下保留首次交付当日的额度失败记录。

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次赤焰幼龙已完成，另3只灵宠部分交付并登记。生图工具返回429 usage_limit_reached；工具报告额度于2026-10-26 23:07:55（Asia/Singapore）恢复。未切换CLI/API、未重试失败请求。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG、100×100画布，默认根部(50,64)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|赤焰幼龙 FlameDrake|26px|13|2|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Dragonkin/FlameDrake/animated_sprite.tscn)|
|冰霜雏龙 FrostWyrmling|26px|2|0|1|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Dragonkin/FrostWyrmling/animated_sprite.tscn)|
|青翠仙蝶 JadeMoth|20px|12|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Spirits/JadeMoth/animated_sprite.tscn)|
|古灯神怪 LanternDjinn|26px|9|0|3|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Spirits/LanternDjinn/animated_sprite.tscn)|

共6个AnimatedSprite2D场景、16个动画、38张输出帧（包含复用姿势）。

## 实际交付与待补

- 赤焰幼龙：完整5个核心动作，另附DragonBreath/火息和RoarWave/咆哮波；15张输出帧。
- 冰霜雏龙：仅Flying_Idle，2张复用浮空帧。待补Attack/000、Frost_Shield/000、Walk/000、Walk/001、Hit/000、Breath/000、Shield/000。
- 青翠仙蝶：Float_Idle、Attack、Healing_Flap、Hit已交付；Death仅前段下垂姿势。待补Death/001、Pollen/000、Heal/000；现有12张输出帧。
- 古灯神怪：Float_Idle、Attack、Wish_Buff已交付；9张输出帧。待补Hit/000、Death/000、Death/001、Orb/000、Orb/001、Wish/000。

每个concepts目录的pending_generation_20261026.json记录完整动作计划、待补提示词、失败原因和已有素材路径。续作直接复用原图，不重生成已交付姿势。共16个计划姿势/效果因429未返回图片。

现有6个Godot场景、38张输出帧已通过透明度、画布尺寸和加载验证。尺寸正确不代表运动连续性或玩法逻辑已验证。减疗、冻结、选队友、持续治疗和6秒随机增攻仍由战斗逻辑控制。

## 原图保留说明

青翠仙蝶首张参考图包含人物，冰霜雏龙首张参考图出现双头；这两张只保留为原图，不进入游戏导出。原计划的Idle/001单体姿势作为后续动作参考与导出身体标尺，未追加质量重生成。两者待机复用该姿势并显式偏移1px。

## 可复现来源

各角色concepts目录保存raw_single_pose_20261026/原始PNG、prompts_single_pose_20261026.md、标尺与源锚点manifest、generation_job_20261026.json。sprite list.xlsx已登记。
