# 龙裔与仙灵续作交付

2026-10-27 使用内置 image_gen 补回上次额度失败的16张单姿势/特效母图；已生成素材直接复用。没有追加质量重生成，没有切片或检查重叠。

遵循当前sprite-forge：100×100逻辑画布、根锚点(50,64)；正式PNG为200×200、根锚点(100,128)、pixel_density=2；独立场景scale=(0.5,0.5)，保持原游戏体型。角色待机净高仍为冰霜雏龙26px、青翠仙蝶20px、古灯神怪26px。母图按原标尺与显式源根定位，BOX缩小、整套色板、固定Core Image调色与锐化。

|角色|本次生成母图|当前输出帧|核心动作|特效|
|---|---:|---:|---|---|
|冰霜雏龙 FrostWyrmling|7|15|Flying_Idle, Attack, Frost_Shield, Walk, Hit|FrostBreath, IceShield|
|青翠仙蝶 JadeMoth|3|15|Float_Idle, Attack, Healing_Flap, Hit, Death|Pollen, HealingDust|
|古灯神怪 LanternDjinn|6|16|Float_Idle, Attack, Wish_Buff, Hit, Death|LightOrb（飞行、命中）, WishSigil|

本次3只灵宠合计46张正式输出帧、9个AnimatedSprite2D场景；上一批赤焰幼龙15帧保持不变，4只合计61帧。输出帧包含按动作计划复用的姿势。

## 使用限制

**HealingDust母图带有仙蝶本体**，适合作为完整治疗演出，不能直接当作无角色的治疗粉尘覆盖在另一只仙蝶上；原图与限制已保留在manifest。其余核心动作和特效均已保存。动画素材不等于已实装冻结、治疗、选敌或增益计时逻辑。

## 正式场景

- [FrostWyrmling](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Dragonkin/FrostWyrmling/animated_sprite.tscn)
- [JadeMoth](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Spirits/JadeMoth/animated_sprite.tscn)
- [LanternDjinn](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Familiars/Spirits/LanternDjinn/animated_sprite.tscn)

## 追溯与检查

各角色concepts目录保存raw_single_pose_20261027、prompts_resume_20261027.md、animation_resume_20261027*.json和generation_job_20261027.json。旧pending_generation_20261026.json已清空待补，并保留原失败历史及本次补回路径。

正式资源通过Alpha、画布、精度、源锚点、播放时间与引用校验；Core Image固定滤镜链完成。旧38套图集、9224个历史归档文件保持原样。图鉴中文名、动作译名与本传已同步；素材表按正式目录重新登记。
