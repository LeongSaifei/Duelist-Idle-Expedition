# A_DATA
先读同目录CONTRACT.md，按需读参考文件。

所有权：tools/battle_lab/pve/compat_config.gd、pve_level.gd、data/目录。实现统一接口/最新数值shim，严格验证地形对角缝、模板、布阵/波次。种子旧level源码含旧圆形半径的position_clear预热，删除/替换为当前point位置合法性检查；不要每次校验都构建完整导航图。JSON radius为受击半径。敌方出生可不在蓝部署格，玩家限红部署格。提供至少一个合法清波衔接示例和可布阵roster（不要求原教学关必通，不宣称已重新平衡）。模板新默认来自最新Config；不要修改历史其他目录样例。附JSON格式简述到本卡。

## 交接
状态：完成（未跑 Godot）。
新增 pve/compat_config.gd：旧 UI shim（classes/class_ids/class_fields/validate_classes/default_map/maps/部署与地形辅助/validate_map/to_point_*）。数值由 point_circle/config.gd 现算（radius=body_size/2，float32 原值 0.300000011920929）。
pve_level.gd：删旧 battle_terrain 圆预热，改 point_circle/terrain.gd 点 position_clear（每校验 1 实例，不构图）；贴墙面合法；map_for 只给红方 1（2→0）并补空 id/name；新增 point_classes()/point_enemy_classes()；地形加 map_legality 对角缝判定；_write_json 改 (data,"\t",false,true)。
data：hard_7x10_6v10 重排为 15 障碍无缝隙（其余未动）；schema/注释写明 radius、range、点单位可压墙、敌兵出生不看部署格但不得在墙内/越界/近战 F。
T13：save_level 写 normalize；load_level 返 normalize(parsed)；full_precision 保证 float 逐位往返，int 归整，可选字段同源，数组顺序不变（未实跑）。
给别人：B 用 Level.point_classes()/point_enemy_classes()，template.stats 不可直喂核心；C/D 仍读 10 标量含 radius；root：fixtures 旧对角缝地形未动；T13 若仍失败请给日志。

## JSON 简述
level：schema_version,id,name,map,rules?,enemy_templates,spawns,waves?；map=width/height/deployment(0/1)/terrain?(./#/F)；模板=class_id+10 标量(含 radius/range)；spawn=id,time,template_id,cell,count?,interval?,wave?；waves 有序、每波≥1 spawn、wave 必引用；roster=schema_version,level_id,placements[{id,class_id,cell}]。
