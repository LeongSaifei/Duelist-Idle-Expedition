# 亡灵、虚空与沼泽扩展角色动画交付

> 历史批次记录。当前素材路径、精度与处理规范见 [美术资料索引](../../../docs/ANIMATION/README.md)。

本次8个角色现已完整导出并登记，菌丝巨人的3张待补素材已补齐。日式妖怪/武士像素风，角色帧为真实透明RGBA PNG；虚空幼虫使用100×100画布、根部(50,64)，其余使用162×162、根部(81,101)。使用内置image_gen逐张生成姿势，最近邻按单一参考身体标尺与显式源锚点导出。

菌丝巨人补齐完成：Death/001、SporeCloud/000、SporeCloud/001均通过内置生图工具生成，未切换CLI/API。已有姿势直接复用，非死亡旧帧校验保持一致。原429记录留存在同角色concepts目录的 `pending_generation_20261025.json`，状态已更新为complete。

Godot已验证全部场景可加载，帧资源尺寸与数量正确。验证不包含姿势一致性、运动流畅度或玩法技能；每个姿势只生成一次，无审美检查或重生成。身体尺度和源锚点为人工近似标注；保留生成图的原始Alpha边缘与光效。

|角色|参考净高|角色帧|独立投射物/效果帧|动作总数|Godot场景|
|---|---:|---:|---:|---:|---|
|天灾巫妖 Lich|62px|13|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Undead/Lich/animated_sprite.tscn)|
|白骨收割 BoneReaper|52px|14|0|5|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Undead/BoneReaper/animated_sprite.tscn)|
|掘墓人 GraveDigger|44px|13|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Undead/GraveDigger/animated_sprite.tscn)|
|星界织机 CosmicWeaver|60px|13|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Void/CosmicWeaver/animated_sprite.tscn)|
|虚空幼虫 VoidLarva|20px|12|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Void/VoidLarva/animated_sprite.tscn)|
|裂隙巨神 RiftColossus|64px|13|3|7|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Void/RiftColossus/animated_sprite.tscn)|
|毒沼九头 Hydra|50px|12|1|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Swamp/Hydra/animated_sprite.tscn)|
|菌丝巨人 FungalGiant|54px|13|2|6|[打开](../../../../Users/wangyanlin/Desktop/Learning/2026Fall/软件工程/Duelist-Idle-Expedition/assets/animations/characters/Monsters/Swamp/FungalGiant/animated_sprite.tscn)|

共17个AnimatedSprite2D场景、51个动画、120张输出帧（包含复用姿势与计划的透明末帧）。

## 独立素材与动作约定

- 天灾巫妖：FrostStorm/，独立冰雪风暴循环。
- 掘墓人：Tombstone/，独立墓碑障碍；Skeleton/，小骷髅召唤物。
- 星界织机：StarSeed/，星核投射物；GravityNet/，引力网展开。
- 虚空幼虫：VoidAcid/，自爆酸液与残留酸池；本体Death以透明帧结束。
- 裂隙巨神：GroundRift/，地裂开启。
- 毒沼九头：PoisonSpray/，三重毒喷；Death保留存活头，Revive单独播放。
- 菌丝巨人：本体Spore_Aura动作与完整Death；SporeCloud/为独立两帧催眠孢子云循环。

部分待机采用明确1px浮动。静态物件使用保持帧。召唤、碰撞阻挡、吸血、减速、聚怪、击飞、复活次数、催眠与伤害数值仍由游戏逻辑驱动；本次不修改战斗脚本。

## 可复现来源

各角色concepts目录保存原始单姿势PNG、prompts_single_pose_20261025.md、animation_single_pose_20261025*.json、generation_job_20261025.json。导出报告位于对应animations目录。素材清单sprite list.xlsx已登记。
