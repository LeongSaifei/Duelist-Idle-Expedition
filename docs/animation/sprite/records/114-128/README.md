> 批次历史记录。当前资源以 [角色总表](../../sprite_list.xlsx) 和正式图录为准。

| 批次文件 | 含义 |
| --- | --- |
| [batch.json](batch.json) | 本批次角色、计划与最终交付记录；`sheet_row` 为整理前行号 |
| [preview.png](preview.png) | 本批次交付预览 |
| [validation_2026-10-28.json](validation_2026-10-28.json) | 早期未完成阶段的检查快照，已由续作完成 |
| [validation_2026-10-30.json](validation_2026-10-30.json) | 最终交付验证，保留视觉偏差与既有界面失败记录 |

# 角色 114–128：已完成交付

|序号|角色|状态|正式PNG|已返回母图|Godot场景|
|---:|---|---|---:|---:|---|
|114|MireFiend 泥沼魔怪|已完成|18|11|[打开](../../../../../assets/animations/characters/Monsters/Swamp/MireFiend/animated_sprite.tscn)|
|115|Wraith 幽魂恶鬼|已完成|23|13|[打开](../../../../../assets/animations/characters/Monsters/Undead/Wraith/animated_sprite.tscn)|
|116|VoidBehemoth 虚空巨怪|已完成|22|13|[打开](../../../../../assets/animations/characters/Monsters/Void/VoidBehemoth/animated_sprite.tscn)|
|117|GearProwler 齿轮潜伏|已完成|22|13|[打开](../../../../../assets/animations/characters/Monsters/Clockwork/GearProwler/animated_sprite.tscn)|
|118|ClockworkKing 机巧工皇|已完成|23|13|[打开](../../../../../assets/animations/characters/Monsters/Clockwork/ClockworkKing/animated_sprite.tscn)|
|119|FlameAutomaton 炽炉傀儡|已完成|22|13|[打开](../../../../../assets/animations/characters/Monsters/Clockwork/FlameAutomaton/animated_sprite.tscn)|
|120|ShieldDrone 护盾工蜂|已完成|25|15|[打开](../../../../../assets/animations/characters/Monsters/Clockwork/ShieldDrone/animated_sprite.tscn)|
|121|TideCaller 潮汐先知|已完成|23|13|[打开](../../../../../assets/animations/characters/Monsters/Abyssal/TideCaller/animated_sprite.tscn)|
|122|Krakenspawn 海妖幼体|已完成|23|13|[打开](../../../../../assets/animations/characters/Monsters/Abyssal/Krakenspawn/animated_sprite.tscn)|
|123|DeepseaHunter 深渊猎手|已完成|27|15|[打开](../../../../../assets/animations/characters/Monsters/Abyssal/DeepseaHunter/animated_sprite.tscn)|
|124|BarnacleGolem 藤壶魔像|已完成|18|11|[打开](../../../../../assets/animations/characters/Monsters/Abyssal/BarnacleGolem/animated_sprite.tscn)|
|125|FireImp 烈焰炎鬼|已完成|25|15|[打开](../../../../../assets/animations/characters/Monsters/Inferno/FireImp/animated_sprite.tscn)|
|126|MagmaColossus 熔岩巨神|已完成|23|13|[打开](../../../../../assets/animations/characters/Monsters/Inferno/MagmaColossus/animated_sprite.tscn)|
|127|BrimstoneDemon 硫磺魔将|已完成|22|13|[打开](../../../../../assets/animations/characters/Monsters/Inferno/BrimstoneDemon/animated_sprite.tscn)|
|128|FlameDancer 烈焰魅魔|已完成|23|13|[打开](../../../../../assets/animations/characters/Monsters/Inferno/FlameDancer/animated_sprite.tscn)|

本批次已完成。各角色的 delivery.json 记录实际交付；旧 pending / quota 文件属于失败历史，不能据此判断当前缺帧。

角色净高与画布不是同一概念；本批次标尺及锚点记录在各角色 calibration.json 与 animation.json 中。

## 最终交付（2026-10-30）

15个角色已导出，339张真实Alpha透明PNG，89个角色动作与17套独立效果。全部197张计划母图已保存，没有待补生图请求。Godot场景链接见上表，预览见preview.png。素材表已按实际文件登记。

339帧的画布、根锚点、精度、透明通道和时序检查通过；1094项项目回归、1455项图鉴检查通过。原归档9212个文件保持字节一致。实际窗口冒烟540项检查有12项界面失败，详情见validation_2026-10-30.json；本批次不修改相关界面。

### 保留的视觉偏差

GearProwler（齿轮潜伏）母图带有多余柔光边缘，尚未完全满足无柔光要求；按既有约定保留源图并标注，未追加外观重生成。此说明同步到该角色README及素材表。

本轮生图会话始于2026-10-29，续作与资源导出于2026-10-30完成。raw中的date字段记录会话日期，旧额度失败另存quota_failure_20261028.json。
