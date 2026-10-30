> 批次历史记录。当前资源以 [角色总表](../../sprite_list.xlsx) 和正式图录为准。

批次清单：[batch.json](batch.json)；交付预览：[preview.png](preview.png)；当次验证：[validation_2026-10-28.json](validation_2026-10-28.json)。清单中的 `sheet_row` 为整理前行号，当前按序号或完整角色 ID 查找。

# 角色 98–113：已完成交付

|序号|角色|状态|正式PNG|已返回母图|Godot场景|
|---:|---|---|---:|---:|---|
|98|Kensei 破军|已完成|23|13|[打开](../../../../../assets/animations/characters/Humans/Samurai/Kensei/animated_sprite.tscn)|
|99|Guardian 禁卫|已完成|24|13|[打开](../../../../../assets/animations/characters/Humans/Knight/Guardian/animated_sprite.tscn)|
|100|Crusader 十字军|已完成|23|13|[打开](../../../../../assets/animations/characters/Humans/Knight/Crusader/animated_sprite.tscn)|
|101|Banneret 执旗官|已完成|22|13|[打开](../../../../../assets/animations/characters/Humans/Knight/Banneret/animated_sprite.tscn)|
|102|Pyromancer 火炎术士|已完成|23|15|[打开](../../../../../assets/animations/characters/Humans/Warlock/Pyromancer/animated_sprite.tscn)|
|103|Electromancer 雷鸣术士|已完成|19|11|[打开](../../../../../assets/animations/characters/Humans/Warlock/Electromancer/animated_sprite.tscn)|
|104|Archon 执政官|已完成|21|13|[打开](../../../../../assets/animations/characters/Humans/Warlock/Archon/animated_sprite.tscn)|
|105|Sharpshooter 狙击手|已完成|23|15|[打开](../../../../../assets/animations/characters/Humans/Ranger/Sharpshooter/animated_sprite.tscn)|
|106|Nightstalker 夜行猎手|已完成|24|13|[打开](../../../../../assets/animations/characters/Humans/Assassin/Nightstalker/animated_sprite.tscn)|
|107|Shinobi 影忍|已完成|25|15|[打开](../../../../../assets/animations/characters/Humans/Assassin/Shinobi/animated_sprite.tscn)|
|108|DrunkenFist 醉拳宗师|已完成|27|15|[打开](../../../../../assets/animations/characters/Humans/Monk/DrunkenFist/animated_sprite.tscn)|
|109|ZenMaster 禅心尊者|已完成|22|13|[打开](../../../../../assets/animations/characters/Humans/Monk/ZenMaster/animated_sprite.tscn)|
|110|TigerClaw 虎拳煞|已完成|24|13|[打开](../../../../../assets/animations/characters/Humans/Monk/TigerClaw/animated_sprite.tscn)|
|111|Toxicologist 萃毒师|已完成|28|17|[打开](../../../../../assets/animations/characters/Humans/Alchemist/Toxicologist/animated_sprite.tscn)|
|112|Bapper 投弹工匠|已完成|21|13|[打开](../../../../../assets/animations/characters/Humans/Alchemist/Bapper/animated_sprite.tscn)|
|113|PlagueDoctor 鸟嘴医者|已完成|23|13|[打开](../../../../../assets/animations/characters/Humans/Alchemist/PlagueDoctor/animated_sprite.tscn)|

本批次已全部完成；各角色 delivery.json 记录实际交付。旧 pending / quota 文件属于制作历史，不能据此判断当前缺帧。

## 验证结果

16个角色全部完成，372张透明PNG，95个角色动作与22套独立特效。Godot导入、372帧资源检查、870项项目回归、1289项图鉴检查和321项无窗口键盘冒烟检查通过。归档9212个文件保持原始字节。

实际窗口冒烟测试仍有6项既有营地建筑入口点击区域失败（504项检查）；本批次未改营地布局。详细结果见validation_2026-10-28.json。

虎拳煞使用用户确认的完整内衫成年武者造型，旧版6张母图与原拒绝记录保留在../../concepts/TigerClaw/original_20261028/。
