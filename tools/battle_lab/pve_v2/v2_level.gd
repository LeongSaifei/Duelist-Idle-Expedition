extends RefCounted

const PriestBoss := preload("res://tools/battle_lab/pve_v2/priest_boss.gd")
const TankBoss := preload("res://tools/battle_lab/pve_v2/tank_boss.gd")
const Priest := preload("res://tools/battle_lab/pve_v2/priest.gd")
const MageBoss := preload("res://tools/battle_lab/pve_v2/mage_boss.gd")
const WarriorBoss := preload("res://tools/battle_lab/pve_v2/warrior_boss.gd")

## PvE v2 数据层：关卡 / 阵容 schema 2 的校验、规范化、安全 JSON 读写，
## 以及关卡 + 阵容 -> 引擎 setup 的唯一适配入口。
##
## 契约见 .local/tasks/pve_v2_20261028/API.md 第 1 节。
## 本脚本只做纯数据处理：不依赖场景树、时钟或随机数；validate() 永不修改入参。
##
## schema 2 与 schema 1 的关键差异：
##   * 没有 spawns / revives / revive_delay / wait_after_clear；
##     敌人直接写在 waves[].enemies 的固定格上，开波即全部存在。
##   * rules 只有 max_units / timeout / default_seed。
##   * 所有 deployment=="1" 的格子与任一波的敌人格不得相交（同一格可跨波复用）。
##   * stats 沿用 10 个标量字段（radius 只是受击/绘制尺寸，不参与寻路）。

const SCHEMA_VERSION := 2
const MAX_MAP_SIZE := 32
const MAX_UNITS_LIMIT := 12
const MAX_TIMEOUT := 600.0
const MAX_ENEMIES := 512
const MAX_WAVES := 64

const DEFAULT_MAX_UNITS := 4
const DEFAULT_TIMEOUT := MAX_TIMEOUT
const DEFAULT_SEED := 0

## 固定步长：total_ticks = max(1, round(timeout / STEP))。
const STEP := 1.0 / 60.0
const NUMERIC_EPSILON := 1e-9
const CENTER_EPSILON := 1e-4
const NORMAL_HURT_RADIUS := 0.3 # 允许核心 Vector2(float32) 往返的表示误差，禁止其他半径。

const MAX_SAFE_INT := 9007199254740991
const MAX_SAFE_INT_EXCLUSIVE := 1 << 53

const TEAM_RED := "red"
const FIXED_POINT_CLASSES := ["mage", "archer"]
const TERRAIN_WALL := "#"
const TERRAIN_FIXED := "F"
const TERRAIN_CHARS := [".", "#", "F"]

const BATTLE_CONFIG := preload("res://tools/battle_lab/pve_v2/compat_config.gd")
const MAP_LEGALITY := preload("res://tools/battle_lab/scripts/map_legality.gd")
const Artillery := preload("res://tools/battle_lab/pve_v2/artillery_boss.gd")

const LEVEL_KEYS := [
	"schema_version",
	"id",
	"name",
	"description",
	"map",
	"rules",
	"enemy_templates",
	"waves"
]
const MAP_KEYS := ["width", "height", "deployment", "terrain"]
const RULES_KEYS := ["max_units", "timeout", "default_seed"]
const TEMPLATE_KEYS := ["class_id", "stats", "name", "description", "boss", MageBoss.DEATH_DAMAGE_FIELD, MageBoss.SECONDARY_BLAST_FIELD, MageBoss.PRIMARY_HEAL_FIELD, MageBoss.DEATH_HEAL_SATURATION_FIELD]
const WAVE_KEYS := ["id", "name", "enemies"]
const ENEMY_KEYS := ["id", "template_id", "cell", "fixed"]
const ROSTER_KEYS := ["schema_version", "level_id", "placements"]
const PLACEMENT_CELL_KEYS := ["id", "class_id", "cell", "fixed"]
const PLACEMENT_RUNTIME_KEYS := ["id", "team", "class_id", "position", "fixed"]
const PLACEMENT_ANY_KEYS := ["id", "team", "class_id", "cell", "position", "fixed"]

## schema 1 字段：出现在 schema 2 文档里一律报错（拒绝而不是忽略）。
const LEGACY_ONLY_KEYS := [
	"spawns",
	"revives",
	"revive_delay",
	"wait_after_clear",
	"spawn_time",
	"spawn_interval",
	"time",
	"count",
	"interval",
	"wave"
]


# --------------------------------------------------------------------------
# 默认关卡
# --------------------------------------------------------------------------

## 全新的 8x6、单波单敌兵示例关卡（完整合法）；每次返回独立副本。
static func default_level() -> Dictionary:
	var deployment: Array[String] = []
	for _row_index in 6:
		deployment.append("11000000")
	var warrior_stats: Dictionary = BATTLE_CONFIG.classes()["warrior"]
	var raw := {
		"schema_version": SCHEMA_VERSION,
		"id": "v2_starter",
		"name": "v2 起始试炼",
		"description": "8x6 单波单敌兵的 schema 2 起始关卡",
		"map": {
			"width": 8,
			"height": 6,
			"deployment": deployment
		},
		"rules": {
			"max_units": DEFAULT_MAX_UNITS,
			"timeout": DEFAULT_TIMEOUT,
			"default_seed": DEFAULT_SEED
		},
		"enemy_templates": {
			"grunt": {
				"class_id": "warrior",
				"name": "步兵",
				"stats": warrior_stats
			}
		},
		"waves": [
			{
				"id": "w1",
				"name": "第一波",
				"enemies": [
					{"id": "e1", "template_id": "grunt", "cell": [6, 3]}
				]
			}
		]
	}
	return normalize(raw)


# --------------------------------------------------------------------------
# 规范化
# --------------------------------------------------------------------------

## 返回补全文档化缺省值并做类型规范化的全新副本；不修改入参。
## 只应在 validate() 成功后调用（防御性读取，非法结构不会崩溃）。
static func normalize(level: Dictionary) -> Dictionary:
	var source: Dictionary = level
	var map_source := _as_dict(source.get("map", {}))
	var deployment: Array[String] = []
	for raw_row in _as_array(map_source.get("deployment", [])):
		if typeof(raw_row) == TYPE_STRING:
			deployment.append(String(raw_row))
	var map_output := {
		"width": _int_value(map_source.get("width", null), 0),
		"height": _int_value(map_source.get("height", null), 0),
		"deployment": deployment
	}
	# 地形是可选的：旧式省略表示全地面，normalize 不凭空注入行。
	if map_source.has("terrain"):
		var terrain: Array[String] = []
		for raw_row in _as_array(map_source.get("terrain", [])):
			if typeof(raw_row) == TYPE_STRING:
				terrain.append(String(raw_row).replace(TERRAIN_FIXED, "."))
		map_output["terrain"] = terrain

	var rules_source := _as_dict(source.get("rules", {}))
	var rules_output := {
		"max_units": _int_value(rules_source.get("max_units", null), DEFAULT_MAX_UNITS),
		"timeout": _float_value(rules_source.get("timeout", null), DEFAULT_TIMEOUT),
		"default_seed": _int_value(rules_source.get("default_seed", null), DEFAULT_SEED)
	}

	var template_defaults: Dictionary = BATTLE_CONFIG.classes()
	var field_names := BATTLE_CONFIG.class_fields()
	var templates_output := {}
	var templates_source := _as_dict(source.get("enemy_templates", {}))
	for raw_key in templates_source.keys():
		var template_id := String(raw_key)
		var template_source := _as_dict(templates_source[raw_key])
		var class_id := String(template_source.get("class_id", ""))
		var stats_source := _as_dict(template_source.get("stats", {}))
		var class_defaults := _as_dict(template_defaults.get(class_id, template_defaults.get("warrior", {})))
		var stats_output := {}
		for raw_field in field_names:
			var field_name := String(raw_field)
			stats_output[field_name] = _float_value(
				stats_source.get(field_name, null),
				float(class_defaults.get(field_name, 0.0))
			)
		var template_output := {
			"class_id": class_id,
			"stats": stats_output
		}
		if template_source.has("name"):
			template_output["name"] = String(template_source.get("name", ""))
		if template_source.has("description"):
			template_output["description"] = String(template_source.get("description", ""))
		if template_source.has("boss"):
			template_output["boss"] = template_source["boss"]
		for field in [MageBoss.DEATH_DAMAGE_FIELD, MageBoss.PRIMARY_HEAL_FIELD]:
			if template_source.has(field):
				template_output[field] = _int_value(template_source[field], 0)
		for field in [MageBoss.SECONDARY_BLAST_FIELD, MageBoss.DEATH_HEAL_SATURATION_FIELD]:
			if template_source.has(field):
				template_output[field] = template_source[field]
		templates_output[template_id] = template_output

	var old_terrain := _as_array(map_source.get("terrain", []))
	var waves_output: Array = []
	for raw_wave in _as_array(source.get("waves", [])):
		var wave_source := _as_dict(raw_wave)
		var enemies_output: Array = []
		for raw_enemy in _as_array(wave_source.get("enemies", [])):
			var enemy_source := _as_dict(raw_enemy)
			var cell_output: Array = []
			var cell_values := _as_array(enemy_source.get("cell", []))
			if cell_values.size() == 2:
				cell_output = [
					_int_value(cell_values[0], 0),
					_int_value(cell_values[1], 0)
				]
			var enemy := {
				"id": String(enemy_source.get("id", "")),
				"template_id": String(enemy_source.get("template_id", "")),
				"cell": cell_output
			}
			var cell := _cell_from_normalized(cell_output)
			var was_fixed := false
			if cell.x >= 0 and cell.y >= 0 and cell.y < old_terrain.size():
				was_fixed = String(old_terrain[cell.y]).substr(cell.x, 1) == TERRAIN_FIXED
			if bool(enemy_source.get("fixed", was_fixed)):
				enemy["fixed"] = true
			enemies_output.append(enemy)
		waves_output.append({
			"id": String(wave_source.get("id", "")),
			"name": String(wave_source.get("name", "")),
			"enemies": enemies_output
		})

	return {
		"schema_version": SCHEMA_VERSION,
		"id": String(source.get("id", "")),
		"name": String(source.get("name", "")),
		"description": String(source.get("description", "")),
		"map": map_output,
		"rules": rules_output,
		"enemy_templates": templates_output,
		"waves": waves_output
	}


# --------------------------------------------------------------------------
# 校验
# --------------------------------------------------------------------------

## 校验一份 schema 2 关卡文档。返回可读中文错误（空数组表示合法）。
## 对畸形类型安全，永不修改入参；结构、语义、全波次部署互斥与对角缝都在这里。
static func validate(level: Variant) -> Array[String]:
	var errors: Array[String] = []
	if typeof(level) != TYPE_DICTIONARY:
		errors.append("level 必须是字典，实际为 %s" % _type_name(level))
		return errors
	var data: Dictionary = level

	_check_keys(errors, data, LEVEL_KEYS, "")
	_validate_header(errors, data)

	var map_info := _validate_map(errors, data)
	_validate_rules(errors, data)
	var templates := _validate_templates(errors, data)
	_validate_waves(errors, data, templates, map_info)
	return errors


static func _validate_header(errors: Array[String], data: Dictionary) -> void:
	if not data.has("schema_version"):
		errors.append("缺少必填字段 schema_version（必须为 %d）" % SCHEMA_VERSION)
	else:
		var version = _int_or_null(data["schema_version"])
		if version == null:
			errors.append("schema_version 必须是整数 %d，实际为 %s" % [SCHEMA_VERSION, _value_name(data["schema_version"])])
		elif int(version) == 1:
			errors.append("schema_version 为旧格式 1：新格式只支持 2，旧关卡请用 tools/battle_lab/pve_v2/convert_legacy.py 显式转换（新格式不接受 schema 1 文件）")
		elif int(version) != SCHEMA_VERSION:
			errors.append("schema_version 只支持 %d，实际为 %d" % [SCHEMA_VERSION, int(version)])
	if not data.has("id"):
		errors.append("缺少必填字段 id")
	elif typeof(data["id"]) != TYPE_STRING:
		errors.append("id 必须是字符串，实际为 %s" % _type_name(data["id"]))
	elif String(data["id"]).strip_edges().is_empty():
		errors.append("id 必须是非空字符串")
	if not data.has("name"):
		errors.append("缺少必填字段 name")
	elif typeof(data["name"]) != TYPE_STRING:
		errors.append("name 必须是字符串，实际为 %s" % _type_name(data["name"]))
	if data.has("description") and typeof(data["description"]) != TYPE_STRING:
		errors.append("description 必须是字符串，实际为 %s" % _type_name(data["description"]))


static func _validate_map(errors: Array[String], data: Dictionary) -> Dictionary:
	var info := {
		"width": 0,
		"height": 0,
		"width_ok": false,
		"height_ok": false,
		"deployment_ok": false,
		"terrain_ok": false,
		"deployment": [],
		"terrain": [],
		"has_terrain": false
	}
	if not data.has("map"):
		errors.append("缺少必填字段 map")
		return info
	if typeof(data["map"]) != TYPE_DICTIONARY:
		errors.append("map 必须是字典，实际为 %s" % _type_name(data["map"]))
		return info
	var map_data: Dictionary = data["map"]
	_check_keys(errors, map_data, MAP_KEYS, "map")

	var width := 0
	var height := 0
	var width_ok := false
	var height_ok := false
	if not map_data.has("width"):
		errors.append("缺少必填字段 map.width")
	else:
		var width_value = _int_or_null(map_data["width"])
		if width_value == null:
			errors.append("map.width 必须是整数 1..%d，实际为 %s" % [MAX_MAP_SIZE, _value_name(map_data["width"])])
		elif int(width_value) < 1 or int(width_value) > MAX_MAP_SIZE:
			errors.append("map.width 必须在 1..%d 之间，实际为 %d" % [MAX_MAP_SIZE, int(width_value)])
		else:
			width = int(width_value)
			width_ok = true
	if not map_data.has("height"):
		errors.append("缺少必填字段 map.height")
	else:
		var height_value = _int_or_null(map_data["height"])
		if height_value == null:
			errors.append("map.height 必须是整数 1..%d，实际为 %s" % [MAX_MAP_SIZE, _value_name(map_data["height"])])
		elif int(height_value) < 1 or int(height_value) > MAX_MAP_SIZE:
			errors.append("map.height 必须在 1..%d 之间，实际为 %d" % [MAX_MAP_SIZE, int(height_value)])
		else:
			height = int(height_value)
			height_ok = true
	info["width"] = width
	info["height"] = height
	info["width_ok"] = width_ok
	info["height_ok"] = height_ok

	var deployment_ok := false
	if not map_data.has("deployment"):
		errors.append("缺少必填字段 map.deployment")
	elif typeof(map_data["deployment"]) != TYPE_ARRAY:
		errors.append("map.deployment 必须是字符串数组，实际为 %s" % _type_name(map_data["deployment"]))
	else:
		var deployment: Array = map_data["deployment"]
		deployment_ok = true
		if deployment.is_empty():
			errors.append("map.deployment 至少需要一行")
			deployment_ok = false
		if height_ok and deployment.size() != height:
			errors.append("map.deployment 行数 %d 必须等于 map.height %d" % [deployment.size(), height])
			deployment_ok = false
		var player_cells := 0
		for row_index in deployment.size():
			var row_path := "map.deployment[%d]" % row_index
			if typeof(deployment[row_index]) != TYPE_STRING:
				errors.append("%s 必须是字符串，实际为 %s" % [row_path, _type_name(deployment[row_index])])
				deployment_ok = false
				continue
			var line := String(deployment[row_index])
			if line.is_empty():
				errors.append("%s 不能为空" % row_path)
				deployment_ok = false
				continue
			if width_ok and line.length() != width:
				errors.append("%s 长度 %d 必须等于 map.width %d" % [row_path, line.length(), width])
				deployment_ok = false
			for column_index in line.length():
				var code := line[column_index]
				if code == "1":
					player_cells += 1
				elif code != "0":
					errors.append("%s[%d] 只能是字符 0 或 1，实际为 \"%s\"" % [row_path, column_index, code])
					deployment_ok = false
					break
		if deployment_ok and player_cells == 0:
			errors.append("map.deployment 至少需要一个合法玩家格（字符 1）")
			deployment_ok = false
		info["deployment"] = deployment
	info["deployment_ok"] = deployment_ok

	var terrain_ok := false
	var terrain_rows: Array = []
	if not map_data.has("terrain"):
		# 省略地形 = 全地面；不注入字段、不做对角缝检查。
		terrain_ok = true
	else:
		info["has_terrain"] = true
		if typeof(map_data["terrain"]) != TYPE_ARRAY:
			errors.append("map.terrain 必须是字符串数组，实际为 %s" % _type_name(map_data["terrain"]))
		else:
			var rows: Array = map_data["terrain"]
			terrain_ok = true
			if rows.is_empty():
				errors.append("map.terrain 至少需要一行")
				terrain_ok = false
			if height_ok and rows.size() != height:
				errors.append("map.terrain 行数 %d 必须等于 map.height %d" % [rows.size(), height])
				terrain_ok = false
			for row_index in rows.size():
				var base := "map.terrain[%d]" % row_index
				if typeof(rows[row_index]) != TYPE_STRING:
					errors.append("%s 必须是字符串，实际为 %s" % [base, _type_name(rows[row_index])])
					terrain_ok = false
					continue
				var line := String(rows[row_index])
				if line.is_empty():
					errors.append("%s 不能为空" % base)
					terrain_ok = false
					continue
				if width_ok and line.length() != width:
					errors.append("%s 长度 %d 必须等于 map.width %d" % [base, line.length(), width])
					terrain_ok = false
					continue
				for column_index in line.length():
					var code := line[column_index]
					if not TERRAIN_CHARS.has(code):
						errors.append("%s[%d] 只能是字符 .（地面）/ #（障碍）/ F（旧地图兼容），实际为 \"%s\"" % [base, column_index, code])
						terrain_ok = false
						break
			if terrain_ok:
				terrain_rows = rows.duplicate()
	info["terrain_ok"] = terrain_ok
	info["terrain"] = terrain_rows

	# 障碍格不能同时是玩家部署格；F 允许玩家部署（职业限制在阵容校验）。
	if deployment_ok and terrain_ok and bool(info["has_terrain"]):
		for row_index in mini(terrain_rows.size(), height):
			var line := String(terrain_rows[row_index])
			for column_index in mini(line.length(), width):
				if line[column_index] != TERRAIN_WALL:
					continue
				if _deployment_code(info, Vector2i(column_index, row_index)) != "1":
					continue
				errors.append("map.terrain[%d][%d] 是障碍格 #，但 map.deployment 在该格为 \"1\"：障碍格不能部署玩家" % [row_index, column_index])

	# 地形拓扑（含对角缝）复用共享规则。只在地形形状合法时调用，避免重复噪声。
	if terrain_ok and bool(info["has_terrain"]) and width_ok and height_ok:
		var legal_map: Dictionary = map_data.duplicate(true)
		for message in MAP_LEGALITY.validate_map(legal_map):
			errors.append("map.terrain 不合法：%s" % message)

	return info


static func _validate_rules(errors: Array[String], data: Dictionary) -> Dictionary:
	var info := {
		"ok": true,
		"max_units": DEFAULT_MAX_UNITS,
		"timeout": DEFAULT_TIMEOUT,
		"default_seed": DEFAULT_SEED
	}
	if not data.has("rules"):
		return info
	if typeof(data["rules"]) != TYPE_DICTIONARY:
		errors.append("rules 必须是字典，实际为 %s" % _type_name(data["rules"]))
		info["ok"] = false
		return info
	var rules: Dictionary = data["rules"]
	_check_keys(errors, rules, RULES_KEYS, "rules")
	var error_start := errors.size()
	if rules.has("max_units"):
		var max_units_value = _int_or_null(rules["max_units"])
		if max_units_value == null:
			errors.append("rules.max_units 必须是整数 1..%d，实际为 %s" % [MAX_UNITS_LIMIT, _value_name(rules["max_units"])])
		elif int(max_units_value) < 1 or int(max_units_value) > MAX_UNITS_LIMIT:
			errors.append("rules.max_units 必须在 1..%d 之间，实际为 %d" % [MAX_UNITS_LIMIT, int(max_units_value)])
		else:
			info["max_units"] = int(max_units_value)
	if rules.has("timeout"):
		var timeout_value = _number_or_null(rules["timeout"])
		if timeout_value == null:
			errors.append("rules.timeout 必须是有限数值，实际为 %s" % _value_name(rules["timeout"]))
		elif float(timeout_value) <= 0.0 or float(timeout_value) > MAX_TIMEOUT:
			errors.append("rules.timeout 必须大于 0 且不超过 %s，实际为 %s" % [_format_number(MAX_TIMEOUT), _format_number(float(timeout_value))])
		else:
			info["timeout"] = float(timeout_value)
	if rules.has("default_seed"):
		var seed_value = _int_or_null(rules["default_seed"])
		if seed_value == null:
			errors.append("rules.default_seed 必须是整数且绝对值不超过 9007199254740991，实际为 %s" % _value_name(rules["default_seed"]))
		else:
			info["default_seed"] = int(seed_value)
	info["ok"] = errors.size() == error_start
	return info


static func _validate_templates(errors: Array[String], data: Dictionary) -> Dictionary:
	var result := {"ok": false, "ids": {}, "classes": {}, "count": 0}
	if not data.has("enemy_templates"):
		errors.append("缺少必填字段 enemy_templates")
		return result
	if typeof(data["enemy_templates"]) != TYPE_DICTIONARY:
		errors.append("enemy_templates 必须是字典，实际为 %s" % _type_name(data["enemy_templates"]))
		return result
	var templates: Dictionary = data["enemy_templates"]
	if templates.is_empty():
		errors.append("enemy_templates 至少需要一个模板")
		return result
	var class_ids := BATTLE_CONFIG.class_ids()
	var field_names := BATTLE_CONFIG.class_fields()
	var defaults: Dictionary = BATTLE_CONFIG.classes()
	var known_fields := {}
	for raw_field in field_names:
		known_fields[String(raw_field)] = true
	var ids := {}
	var classes := {}
	for raw_key in templates.keys():
		var template_id := String(raw_key)
		if template_id.strip_edges().is_empty():
			errors.append("enemy_templates 的 template_id 必须是非空字符串")
			continue
		ids[template_id] = true
		var base := "enemy_templates[\"%s\"]" % template_id
		if typeof(templates[raw_key]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(templates[raw_key])])
			continue
		var template: Dictionary = templates[raw_key]
		_check_keys(errors, template, TEMPLATE_KEYS, base)
		if template.has("boss") and template["boss"] not in [Artillery.PROFILE, MageBoss.PROFILE, WarriorBoss.PROFILE, TankBoss.PROFILE, PriestBoss.PROFILE]:
			errors.append("%s.boss 必须是 artillery、mage_boss、warrior_boss、tank_boss 或 priest_boss" % base)
		for field in [MageBoss.SECONDARY_BLAST_FIELD, MageBoss.DEATH_HEAL_SATURATION_FIELD]:
			if template.has(field) and (template.get("boss") != MageBoss.PROFILE or typeof(template[field]) != TYPE_BOOL):
				errors.append("%s.%s 仅适用于 mage_boss，且必须是布尔值" % [base, field])
		for field in [MageBoss.DEATH_DAMAGE_FIELD, MageBoss.PRIMARY_HEAL_FIELD]:
			if template.has(field):
				var amount = _int_or_null(template[field])
				if template.get("boss") != MageBoss.PROFILE or amount == null or amount < 0:
					errors.append("%s.%s 仅适用于 mage_boss，且必须是非负整数" % [base, field])
		if template.has("name") and typeof(template["name"]) != TYPE_STRING:
			errors.append("%s.name 必须是字符串，实际为 %s" % [base, _type_name(template["name"])])
		if template.has("description") and typeof(template["description"]) != TYPE_STRING:
			errors.append("%s.description 必须是字符串，实际为 %s" % [base, _type_name(template["description"])])

		var class_id := ""
		if not template.has("class_id"):
			errors.append("%s 缺少必填字段 class_id" % base)
		elif typeof(template["class_id"]) != TYPE_STRING:
			errors.append("%s.class_id 必须是字符串，实际为 %s" % [base, _type_name(template["class_id"])])
		else:
			class_id = String(template["class_id"])
			if not class_ids.has(class_id):
				errors.append("%s.class_id 必须是 %s 之一，实际为 \"%s\"" % [base, ", ".join(class_ids), class_id])
				class_id = ""

		var stats_path := "%s.stats" % base
		var stats := {}
		var stats_ok := false
		if not template.has("stats"):
			errors.append("%s 缺少必填字段 stats" % stats_path)
		elif typeof(template["stats"]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [stats_path, _type_name(template["stats"])])
		else:
			stats_ok = true
			var raw_stats: Dictionary = template["stats"]
			for raw_field in field_names:
				var field_name := String(raw_field)
				if not raw_stats.has(field_name):
					continue
				var number = _number_or_null(raw_stats[field_name])
				if number == null:
					errors.append("%s.%s 必须是有限数值，实际为 %s" % [stats_path, field_name, _value_name(raw_stats[field_name])])
					stats_ok = false
					continue
				stats[field_name] = float(number)
			for stat_key in raw_stats.keys():
				var stat_key_name := String(stat_key)
				if not known_fields.has(stat_key_name):
					errors.append("%s.%s 是未知统计字段" % [stats_path, stat_key_name])
					stats_ok = false
			if stats_ok and not class_id.is_empty():
				var class_defaults := _as_dict(defaults.get(class_id, {}))
				var merged := {}
				for raw_field in field_names:
					var field_name := String(raw_field)
					merged[field_name] = float(stats.get(field_name, class_defaults.get(field_name, 0.0)))
				var stats_errors := _stats_errors(merged)
				for message in stats_errors:
					errors.append("%s 不合法：%s" % [stats_path, message])
				stats_ok = stats_errors.is_empty()
		if not class_id.is_empty():
			classes[template_id] = class_id
	result["ids"] = ids
	result["classes"] = classes
	result["count"] = ids.size()
	result["ok"] = not ids.is_empty()
	return result


## 数值合法性：普通单位受击半径固定为 0.3，其余做运动/战斗必需的有限与正负约束，不强制近战 windup=0 等核心职业形态，
## 因为 schema 2 的模板允许显式给出任意一组 10 标量（缺省字段由职业默认值补齐）。
static func _stats_errors(stats: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var hp := float(stats.get("hp", 0.0))
	var damage := float(stats.get("damage", 0.0))
	var attack_interval := float(stats.get("attack_interval", 0.0))
	var attack_range := float(stats.get("range", 0.0))
	var windup := float(stats.get("windup", 0.0))
	var backswing := float(stats.get("backswing", 0.0))
	var move_speed := float(stats.get("move_speed", 0.0))
	var radius := float(stats.get("radius", 0.0))
	var projectile_speed := float(stats.get("projectile_speed", 0.0))
	var aoe_radius := float(stats.get("aoe_radius", 0.0))
	for field_name in ["hp", "damage", "attack_interval", "range", "windup", "backswing", "move_speed", "radius", "projectile_speed", "aoe_radius"]:
		var value := float(stats.get(field_name, 0.0))
		if not is_finite(value):
			errors.append("%s 必须是有限数值" % field_name)
	if not errors.is_empty():
		return errors
	if hp <= 0.0:
		errors.append("hp 必须为正有限数")
	if damage < 0.0:
		errors.append("damage 必须为非负数")
	if attack_interval <= 0.0:
		errors.append("attack_interval 必须为正数")
	elif attack_interval + NUMERIC_EPSILON < windup + backswing:
		errors.append("attack_interval 必须不小于 windup+backswing")
	if attack_range < 0.0:
		errors.append("range 必须为非负数")
	if windup < 0.0:
		errors.append("windup 必须为非负数")
	if backswing < 0.0:
		errors.append("backswing 必须为非负数")
	if move_speed <= 0.0:
		errors.append("move_speed 必须为正数")
	if radius <= 0.0:
		errors.append("radius 必须为正有限数")
	elif absf(radius - NORMAL_HURT_RADIUS) > 1.0e-7:
		errors.append("普通单位受击半径 radius 必须为 0.3 格")
	if projectile_speed < 0.0:
		errors.append("projectile_speed 必须为非负数")
	if aoe_radius < 0.0:
		errors.append("aoe_radius 必须为非负数")
	return errors


static func _validate_waves(
	errors: Array[String],
	data: Dictionary,
	templates: Dictionary,
	map_info: Dictionary
) -> Dictionary:
	var result := {"ok": false, "count": 0, "enemy_count": 0}
	if not data.has("waves"):
		errors.append("缺少必填字段 waves")
		return result
	if typeof(data["waves"]) != TYPE_ARRAY:
		errors.append("waves 必须是数组，实际为 %s" % _type_name(data["waves"]))
		return result
	var waves: Array = data["waves"]
	if waves.is_empty():
		errors.append("waves 至少需要一波")
		return result
	if waves.size() > MAX_WAVES:
		errors.append("waves 最多 %d 波，实际为 %d 波" % [MAX_WAVES, waves.size()])
		return result

	var template_ids := _as_dict(templates.get("ids", {}))
	var template_classes := _as_dict(templates.get("classes", {}))
	var raw_templates := _as_dict(data.get("enemy_templates", {}))
	var width := int(map_info.get("width", 0))
	var height := int(map_info.get("height", 0))
	var board_ok := bool(map_info.get("width_ok", false)) and bool(map_info.get("height_ok", false))
	var deployment_ok := bool(map_info.get("deployment_ok", false))
	var terrain_ok := bool(map_info.get("terrain_ok", false))

	var structure_ok := true
	var seen_wave_ids := {}
	var seen_enemy_ids := {}
	var total_enemies := 0
	for wave_index in waves.size():
		var base := "waves[%d]" % wave_index
		var wave_label := "第%d波" % (wave_index + 1)
		if typeof(waves[wave_index]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(waves[wave_index])])
			structure_ok = false
			continue
		var wave: Dictionary = waves[wave_index]
		_check_keys(errors, wave, WAVE_KEYS, base)
		if not wave.has("id"):
			errors.append("%s.id 是必填字段" % base)
			structure_ok = false
		elif typeof(wave["id"]) != TYPE_STRING:
			errors.append("%s.id 必须是字符串，实际为 %s" % [base, _type_name(wave["id"])])
			structure_ok = false
		elif String(wave["id"]).strip_edges().is_empty():
			errors.append("%s.id 必须是非空字符串" % base)
			structure_ok = false
		else:
			var wave_id := String(wave["id"])
			if seen_wave_ids.has(wave_id):
				errors.append("%s.id 重复：%s（波次 id 必须全关卡唯一）" % [base, wave_id])
				structure_ok = false
			else:
				seen_wave_ids[wave_id] = true
		if wave.has("name") and typeof(wave["name"]) != TYPE_STRING:
			errors.append("%s.name 必须是字符串，实际为 %s" % [base, _type_name(wave["name"])])
			structure_ok = false

		if not wave.has("enemies"):
			errors.append("%s 缺少必填字段 enemies" % base)
			structure_ok = false
			continue
		if typeof(wave["enemies"]) != TYPE_ARRAY:
			errors.append("%s.enemies 必须是数组，实际为 %s" % [base, _type_name(wave["enemies"])])
			structure_ok = false
			continue
		var enemies: Array = wave["enemies"]
		if enemies.is_empty():
			errors.append("%s 至少要有一名敌人" % wave_label)
			structure_ok = false
		var seen_cells := {}
		for enemy_index in enemies.size():
			var enemy_base := "%s.enemies[%d]" % [base, enemy_index]
			if typeof(enemies[enemy_index]) != TYPE_DICTIONARY:
				errors.append("%s 必须是字典，实际为 %s" % [enemy_base, _type_name(enemies[enemy_index])])
				structure_ok = false
				continue
			var enemy: Dictionary = enemies[enemy_index]
			_check_keys(errors, enemy, ENEMY_KEYS, enemy_base)
			if enemy.has("fixed") and typeof(enemy["fixed"]) != TYPE_BOOL:
				errors.append("%s.fixed 必须是布尔值" % enemy_base)
				structure_ok = false

			var enemy_id := ""
			if not enemy.has("id"):
				errors.append("%s.id 是必填字段" % enemy_base)
				structure_ok = false
			elif typeof(enemy["id"]) != TYPE_STRING:
				errors.append("%s.id 必须是字符串，实际为 %s" % [enemy_base, _type_name(enemy["id"])])
				structure_ok = false
			elif not _is_prefixed_numeric_id(String(enemy["id"]), "e"):
				errors.append("%s.id 必须是 e<正整数> 形式（全关卡唯一、不复用），实际为 \"%s\"" % [enemy_base, String(enemy["id"])])
				structure_ok = false
			else:
				enemy_id = String(enemy["id"])
				if seen_enemy_ids.has(enemy_id):
					errors.append("%s 的敌人 id \"%s\" 与之前波次重复：敌人 id 必须全关卡唯一且不复用" % [wave_label, enemy_id])
					structure_ok = false
				else:
					seen_enemy_ids[enemy_id] = true

			var template_id := ""
			if not enemy.has("template_id"):
				errors.append("%s.template_id 是必填字段" % enemy_base)
				structure_ok = false
			elif typeof(enemy["template_id"]) != TYPE_STRING:
				errors.append("%s.template_id 必须是字符串，实际为 %s" % [enemy_base, _type_name(enemy["template_id"])])
				structure_ok = false
			else:
				template_id = String(enemy["template_id"])
				if not template_ids.has(template_id):
					errors.append("%s.template_id 引用了不存在的模板 \"%s\"" % [enemy_base, template_id])
					structure_ok = false
					template_id = ""

			if not enemy.has("cell"):
				errors.append("%s.cell 是必填字段" % enemy_base)
				structure_ok = false
				continue
			var cell_value = _cell_or_null(enemy["cell"])
			if cell_value == null:
				errors.append("%s.cell 必须是 [x, y] 整数数组，实际为 %s" % [enemy_base, _value_name(enemy["cell"])])
				structure_ok = false
				continue
			var cell: Vector2i = cell_value
			var boss_profile = _as_dict(raw_templates.get(template_id, {})).get("boss")
			if boss_profile == WarriorBoss.PROFILE and board_ok and terrain_ok and deployment_ok:
				var totem_cells := WarriorBoss.totem_cells(width, height)
				if width < 4 or height < 4:
					errors.append("%s 的战士首领需要至少 4×4 地图" % enemy_base)
				else:
					for totem_cell in totem_cells + WarriorBoss.clone_cells(cell):
						if totem_cell.x < 0 or totem_cell.y < 0 or totem_cell.x >= width or totem_cell.y >= height:
							errors.append("%s 的图腾或分身超出地图" % enemy_base)
							continue
						if _terrain_kind(map_info, totem_cell) != "." or _deployment_code(map_info, totem_cell) != "0" or totem_cell == cell:
							errors.append("%s 的图腾或分身格须为空地，且不能是部署位或首领位置" % enemy_base)
							continue
						var occupied := "%d,%d" % [totem_cell.x, totem_cell.y]
						if seen_cells.has(occupied):
							errors.append("%s 的图腾或分身格与其他敌人格重叠" % enemy_base)
						seen_cells[occupied] = true
			if boss_profile in [MageBoss.PROFILE, TankBoss.PROFILE] and board_ok and terrain_ok and deployment_ok:
				var has_spawn_cell := false
				var ring := TankBoss.spawn_ring(cell) if boss_profile == TankBoss.PROFILE else MageBoss.spawn_ring(cell)
				for spawn_cell in ring:
					if spawn_cell.x >= 0 and spawn_cell.y >= 0 and spawn_cell.x < width and spawn_cell.y < height and _terrain_kind(map_info, spawn_cell) == ".":
						has_spawn_cell = true
						break
				if not has_spawn_cell:
					errors.append("%s 的首领至少需要一个可通行的外围召唤格" % enemy_base)
			if boss_profile in [MageBoss.PROFILE, TankBoss.PROFILE, PriestBoss.PROFILE] and board_ok and terrain_ok and deployment_ok:
				for footprint in MageBoss.footprint(cell):
					if footprint == cell:
						continue
					if footprint.x >= width or footprint.y >= height or footprint.x < 0 or footprint.y < 0:
						errors.append("%s 的 3×3 首领体型超出地图" % enemy_base)
						break
					if _terrain_kind(map_info, footprint) != "." or _deployment_code(map_info, footprint) != "0":
						errors.append("%s 的 3×3 首领体型与障碍或部署格冲突" % enemy_base)
					var occupied := "%d,%d" % [footprint.x, footprint.y]
					if seen_cells.has(occupied):
						errors.append("%s 的 3×3 首领体型与其他敌人冲突" % enemy_base)
					seen_cells[occupied] = true
			total_enemies += 1
			if total_enemies == MAX_ENEMIES + 1:
				errors.append("敌人总数超过上限 %d" % MAX_ENEMIES)

			if board_ok and (cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height):
				errors.append("%s 的敌人 \"%s\" 位于格 (%d,%d)（坐标从1开始），超出棋盘范围（x 0..%d，y 0..%d）" % [
					wave_label, enemy_id, cell.x + 1, cell.y + 1, width - 1, height - 1
				])
				continue

			var cell_key := "%d,%d" % [cell.x, cell.y]
			if seen_cells.has(cell_key):
				errors.append("%s 内有两个敌人使用同一格 (%d,%d)（坐标从1开始）：波内每格只能有一名敌人，同一格可以跨波复用" % [
					wave_label, cell.x + 1, cell.y + 1
				])
				structure_ok = false
			else:
				seen_cells[cell_key] = true

			if terrain_ok and bool(map_info.get("has_terrain", false)):
				var kind := _terrain_kind(map_info, cell)
				if kind == TERRAIN_WALL:
					errors.append("%s 的敌人 \"%s\" 位于障碍格 # (%d,%d)（坐标从1开始）：障碍格不能生成敌兵" % [
						wave_label, enemy_id, cell.x + 1, cell.y + 1
					])
					structure_ok = false
				elif kind == TERRAIN_FIXED:
					var class_id := String(template_classes.get(template_id, ""))
					if not class_id.is_empty() and not FIXED_POINT_CLASSES.has(class_id):
						errors.append("%s 的敌人 \"%s\"（模板 \"%s\"，职业 \"%s\"）位于固定远程位 F 的格 (%d,%d)（坐标从1开始）：F 格只能生成法师 mage 或射手 archer" % [
							wave_label, enemy_id, template_id, class_id, cell.x + 1, cell.y + 1
						])
						structure_ok = false

			if deployment_ok and _deployment_code(map_info, cell) == "1":
				errors.append("%s 的敌人 \"%s\" 位于格 (%d,%d)（坐标从1开始），该格在玩家部署区内（deployment=\"1\"）：整片部署区（不只是已放置玩家）必须与所有波次的敌人格互斥" % [
					wave_label, enemy_id, cell.x + 1, cell.y + 1
				])
				structure_ok = false

	result["ok"] = structure_ok
	result["count"] = waves.size()
	result["enemy_count"] = total_enemies
	return result


# --------------------------------------------------------------------------
# 阵容校验与编解码
# --------------------------------------------------------------------------

## 校验阵容（编辑/存档的 cell 形态与运行期 position 形态都接受）。
## 约束：p<正整数> 唯一 id、红方、职业合法、部署区、一格一人、F 职业限制、
## 人数不超过 min(rules.max_units, 部署格数)、格心吸附。
static func validate_roster(level: Dictionary, placements: Array) -> Array[String]:
	var errors: Array[String] = []
	var level_errors := validate(level)
	if not level_errors.is_empty():
		for message in level_errors:
			errors.append("level 不合法：%s" % message)
		return errors
	var map_data := _as_dict(level.get("map", {}))
	var map_info := _runtime_map_info(map_data)
	var width := int(map_info.get("width", 0))
	var height := int(map_info.get("height", 0))
	var rules := _as_dict(level.get("rules", {}))
	var max_units := _int_value(rules.get("max_units", null), DEFAULT_MAX_UNITS)
	var deployment_count := deployment_cells(level).size()
	var cap := mini(max_units, deployment_count)

	if typeof(placements) != TYPE_ARRAY:
		errors.append("placements 必须是数组，实际为 %s" % _type_name(placements))
		return errors
	if placements.is_empty():
		errors.append("至少需要一名红方玩家单位")
		return errors
	if placements.size() > cap:
		errors.append("红方单位数 %d 超过上限 %d（rules.max_units=%d 与部署格数 %d 取小）" % [
			placements.size(), cap, max_units, deployment_count
		])

	var seen_ids := {}
	var seen_cells := {}
	for index in placements.size():
		var base := "placements[%d]" % index
		if typeof(placements[index]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(placements[index])])
			continue
		var placement: Dictionary = placements[index]
		_check_keys(errors, placement, PLACEMENT_ANY_KEYS, base)
		var has_position := placement.has("position")
		var has_cell := placement.has("cell")
		if has_position == has_cell:
			errors.append("%s 必须且只能提供 position（运行期形态）或 cell（编辑/存档形态）之一" % base)
			continue

		var unit_id := ""
		if typeof(placement.get("id", null)) != TYPE_STRING:
			errors.append("%s.id 必须是非空字符串" % base)
		elif not _is_prefixed_numeric_id(String(placement["id"]), "p"):
			errors.append("%s.id 必须是 p<正整数> 形式（全关卡唯一、不复用），实际为 \"%s\"" % [base, String(placement["id"])])
		else:
			unit_id = String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append("%s.id 重复：%s" % [base, unit_id])
			else:
				seen_ids[unit_id] = true

		if placement.has("team"):
			if typeof(placement["team"]) != TYPE_STRING:
				errors.append("%s.team 必须是字符串 \"red\"" % base)
			elif String(placement["team"]) != TEAM_RED:
				errors.append("%s.team 只允许红方玩家，实际为 \"%s\"" % [base, String(placement["team"])])

		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING:
			errors.append("%s.class_id 必须是非空字符串" % base)
		else:
			class_id = String(placement["class_id"])
			var player_classes := BATTLE_CONFIG.class_ids()
			player_classes.append(Priest.ID)
			if not player_classes.has(class_id):
				errors.append("%s.class_id 必须是 %s 之一，实际为 \"%s\"" % [base, ", ".join(player_classes), class_id])
				class_id = ""

		if placement.has("fixed") and typeof(placement["fixed"]) != TYPE_BOOL:
			errors.append("%s.fixed 必须是布尔值" % base)
		elif placement.get("fixed", false) and not FIXED_POINT_CLASSES.has(class_id):
			errors.append("%s.fixed 只允许法师 mage 或射手 archer" % base)

		var cell := Vector2i(-1, -1)
		if has_position:
			var raw_position = placement["position"]
			if typeof(raw_position) != TYPE_VECTOR2:
				errors.append("%s.position 必须是 Vector2，实际为 %s" % [base, _type_name(raw_position)])
				continue
			var position: Vector2 = raw_position
			if not is_finite(position.x) or not is_finite(position.y):
				errors.append("%s.position 必须是有限坐标" % base)
				continue
			cell = Vector2i(int(floor(position.x)), int(floor(position.y)))
			var center := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
			if position.distance_to(center) > CENTER_EPSILON:
				errors.append("%s.position 未吸附到格心（id \"%s\"），应为 (%.3f, %.3f)，实际为 (%.3f, %.3f)" % [
					base, unit_id, center.x, center.y, position.x, position.y
				])
				continue
		else:
			var cell_value = _cell_or_null(placement.get("cell", null))
			if cell_value == null:
				errors.append("%s.cell 必须是 [x, y] 整数数组，实际为 %s" % [base, _value_name(placement.get("cell", null))])
				continue
			cell = cell_value

		var cell_key := "%d,%d" % [cell.x, cell.y]
		if seen_cells.has(cell_key):
			errors.append("%s 与已有单位重复部署在同一格 (%d,%d)（坐标从1开始）：一格只能有一名玩家" % [base, cell.x + 1, cell.y + 1])
		else:
			seen_cells[cell_key] = true

		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			errors.append("%s 的格 (%d,%d)（坐标从1开始）超出棋盘范围" % [base, cell.x + 1, cell.y + 1])
			continue
		if _deployment_code(map_info, cell) != "1":
			errors.append("%s 的格 (%d,%d)（坐标从1开始）不是玩家部署格：deployment 必须为 \"1\"" % [base, cell.x + 1, cell.y + 1])
		if bool(map_info.get("has_terrain", false)) and bool(map_info.get("terrain_ok", false)):
			var kind := _terrain_kind(map_info, cell)
			if kind == TERRAIN_WALL:
				errors.append("%s 的格 (%d,%d)（坐标从1开始）是障碍格 #：障碍格不能部署玩家" % [base, cell.x + 1, cell.y + 1])
	return errors


## 把合法阵容编码为 roster schema 2 文档；非法时返回空字典（不静默重定位）。
static func encode_roster(level: Dictionary, placements: Array) -> Dictionary:
	if not validate_roster(level, placements).is_empty():
		return {}
	var rows: Array = []
	for index in placements.size():
		var placement: Dictionary = placements[index]
		var cell := _placement_cell(placement)
		var row := {
			"id": String(placement.get("id", "")),
			"class_id": String(placement.get("class_id", "")),
			"cell": [cell.x, cell.y]
		}
		if placement.get("fixed", false):
			row["fixed"] = true
		rows.append(row)
	return {
		"schema_version": SCHEMA_VERSION,
		"level_id": String(level.get("id", "")),
		"placements": rows
	}


## 解析 roster schema 2 文档，返回 {placements, errors}；失败时 placements 为空数组。
static func decode_roster(level: Dictionary, data: Variant) -> Dictionary:
	var placements: Array = []
	var errors: Array[String] = []
	var level_errors := validate(level)
	if not level_errors.is_empty():
		for message in level_errors:
			errors.append("level 不合法：%s" % message)
		return {"placements": placements, "errors": errors}
	if typeof(data) != TYPE_DICTIONARY:
		errors.append("roster 数据必须是字典，实际为 %s" % _type_name(data))
		return {"placements": placements, "errors": errors}
	var document: Dictionary = data
	_check_keys(errors, document, ROSTER_KEYS, "")
	if not document.has("schema_version"):
		errors.append("缺少必填字段 schema_version（必须为 %d）" % SCHEMA_VERSION)
	else:
		var version = _int_or_null(document["schema_version"])
		if version == null:
			errors.append("schema_version 必须是整数 %d，实际为 %s" % [SCHEMA_VERSION, _value_name(document["schema_version"])])
		elif int(version) == 1:
			errors.append("roster 的 schema_version 为旧格式 1：新格式只支持 2")
		elif int(version) != SCHEMA_VERSION:
			errors.append("schema_version 只支持 %d，实际为 %d" % [SCHEMA_VERSION, int(version)])

	var level_id := String(level.get("id", ""))
	if not document.has("level_id"):
		errors.append("缺少必填字段 level_id")
	elif typeof(document["level_id"]) != TYPE_STRING:
		errors.append("level_id 必须是字符串，实际为 %s" % _type_name(document["level_id"]))
	elif String(document["level_id"]) != level_id:
		errors.append("roster 的 level_id \"%s\" 与关卡 id \"%s\" 不匹配" % [String(document["level_id"]), level_id])

	if not document.has("placements"):
		errors.append("缺少必填字段 placements")
		return {"placements": placements, "errors": errors}
	if typeof(document["placements"]) != TYPE_ARRAY:
		errors.append("placements 必须是数组，实际为 %s" % _type_name(document["placements"]))
		return {"placements": placements, "errors": errors}
	var raw_placements: Array = document["placements"]
	if raw_placements.is_empty():
		errors.append("placements 至少需要一名红方玩家单位")
		return {"placements": placements, "errors": errors}

	var built: Array = []
	for index in raw_placements.size():
		var base := "placements[%d]" % index
		if typeof(raw_placements[index]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(raw_placements[index])])
			continue
		var placement: Dictionary = raw_placements[index]
		_check_keys(errors, placement, PLACEMENT_CELL_KEYS, base)
		var unit_id := ""
		if typeof(placement.get("id", null)) != TYPE_STRING or String(placement.get("id", "")).strip_edges().is_empty():
			errors.append("%s.id 必须是非空字符串" % base)
		else:
			unit_id = String(placement["id"])
		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING or String(placement.get("class_id", "")).strip_edges().is_empty():
			errors.append("%s.class_id 必须是非空字符串" % base)
		else:
			class_id = String(placement["class_id"])
		var cell_value = _cell_or_null(placement.get("cell", null))
		if cell_value == null:
			errors.append("%s.cell 必须是 [x, y] 整数数组，实际为 %s" % [base, _value_name(placement.get("cell", null))])
			continue
		if unit_id.is_empty() or class_id.is_empty():
			continue
		var cell: Vector2i = cell_value
		var row := {
			"id": unit_id,
			"team": TEAM_RED,
			"class_id": class_id,
			"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
		}
		if placement.has("fixed") and (typeof(placement["fixed"]) != TYPE_BOOL or placement["fixed"]):
			row["fixed"] = placement["fixed"]
		built.append(row)

	if not errors.is_empty():
		return {"placements": [], "errors": errors}
	var roster_errors := validate_roster(level, built)
	if not roster_errors.is_empty():
		for message in roster_errors:
			errors.append(message)
		return {"placements": [], "errors": errors}
	return {"placements": built, "errors": errors}


# --------------------------------------------------------------------------
# 引擎适配
# --------------------------------------------------------------------------

## 地图字典（供 BoardView/预览/引擎使用）：{width, height, deployment, terrain}。
## 省略地形时补全地面行，保证下游总能拿到 height 行 width 列的 terrain。
static func map_for(level: Dictionary) -> Dictionary:
	var output := {"width": 0, "height": 0, "deployment": [], "terrain": []}
	if typeof(level) != TYPE_DICTIONARY:
		return output
	var map_data := _as_dict(level.get("map", {}))
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	output["width"] = width
	output["height"] = height
	var deployment: Array[String] = []
	for raw_row in _as_array(map_data.get("deployment", [])):
		if typeof(raw_row) != TYPE_STRING:
			continue
		var line := String(raw_row)
		var red_only := ""
		for column_index in line.length():
			if line[column_index] == "1":
				red_only += "1"
			else:
				red_only += "0"
		deployment.append(red_only)
	output["deployment"] = deployment
	var terrain: Array[String] = []
	if map_data.has("terrain"):
		for raw_row in _as_array(map_data.get("terrain", [])):
			if typeof(raw_row) == TYPE_STRING:
				terrain.append(String(raw_row).replace(TERRAIN_FIXED, "."))
	else:
		for _row_index in maxi(height, 0):
			terrain.append(".".repeat(maxi(width, 0)))
	output["terrain"] = terrain
	return output


## 玩家职业 point 定义：radius -> body_size=2*radius + hurt_radius=radius。
## 缺省 definitions 时使用 compat_config.classes()（最新核心默认值）。
static func point_classes(definitions: Dictionary = {}) -> Dictionary:
	if definitions.is_empty():
		definitions = default_definitions()
	var point := BATTLE_CONFIG.to_point_classes(definitions)
	var priest_stats = definitions.get(Priest.ID)
	if priest_stats is Dictionary:
		point[Priest.ID] = BATTLE_CONFIG.to_point_class("mage", priest_stats)
	return point


## 敌兵模板 point 定义（template_id -> point 职业定义）。
static func point_templates(level: Dictionary) -> Dictionary:
	var templates := _as_dict(level.get("enemy_templates", {}))
	var result := {}
	for template_id in templates:
		var definition := _point_template(_as_dict(templates[template_id]))
		if not definition.is_empty():
			result[String(template_id)] = definition
	return result


static func _point_template(template: Dictionary) -> Dictionary:
	var definition := BATTLE_CONFIG.to_point_template(template)
	if not definition.is_empty() and template.get("boss") == Artillery.PROFILE:
		Artillery.apply_definition(definition)
	elif not definition.is_empty() and template.get("boss") == MageBoss.PROFILE:
		MageBoss.apply_definition(definition)
		for field in [MageBoss.DEATH_DAMAGE_FIELD, MageBoss.SECONDARY_BLAST_FIELD, MageBoss.PRIMARY_HEAL_FIELD, MageBoss.DEATH_HEAL_SATURATION_FIELD]:
			if template.has(field):
				definition[field] = template[field]
	elif not definition.is_empty() and template.get("boss") == WarriorBoss.PROFILE:
		WarriorBoss.apply_definition(definition)
	elif not definition.is_empty() and template.get("boss") == TankBoss.PROFILE:
		TankBoss.apply_definition(definition)
	elif not definition.is_empty() and template.get("boss") == PriestBoss.PROFILE:
		PriestBoss.apply_definition(definition)
	return definition


## 最新核心的四职业默认值（10 个标量，radius 为受击半径）。
static func default_definitions() -> Dictionary:
	var classes := BATTLE_CONFIG.classes()
	classes[Priest.ID] = Priest.definition()
	return classes


## 某个模板补全职业默认值后的 10 个标量统计（供图鉴/编辑器展示）；未知模板返回 {}。
static func template_stats(level: Dictionary, template_id: String) -> Dictionary:
	var templates := _as_dict(level.get("enemy_templates", {}))
	if not templates.has(template_id):
		return {}
	var template := _as_dict(templates[template_id])
	var class_id := String(template.get("class_id", ""))
	var defaults: Dictionary = BATTLE_CONFIG.classes()
	if not defaults.has(class_id):
		return {}
	var base: Dictionary = defaults[class_id]
	var stats_source := _as_dict(template.get("stats", {}))
	var output := {}
	for raw_field in BATTLE_CONFIG.class_fields():
		var field_name := String(raw_field)
		output[field_name] = _float_value(stats_source.get(field_name, null), float(base.get(field_name, 0.0)))
	return output


## 全部 deployment=="1" 的格子（行优先顺序）。
static func deployment_cells(level: Dictionary) -> Array:
	var cells: Array = []
	if typeof(level) != TYPE_DICTIONARY:
		return cells
	var map_data := _as_dict(level.get("map", {}))
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	var rows := _as_array(map_data.get("deployment", []))
	for y in mini(rows.size(), maxi(height, 0)):
		if typeof(rows[y]) != TYPE_STRING:
			continue
		var line := String(rows[y])
		for x in mini(line.length(), maxi(width, 0)):
			if line[x] == "1":
				cells.append(Vector2i(x, y))
	return cells


## 阵容（cell 或运行期形态）-> 运行期形态 [{id,team:"red",class_id,position}]。
## 不做校验；非法线条会在 validate_roster 报错。
static func runtime_placements(level: Dictionary, roster_placements: Array) -> Array:
	var output: Array = []
	for raw_placement in roster_placements:
		var placement := _as_dict(raw_placement)
		output.append({
			"id": String(placement.get("id", "")),
			"team": TEAM_RED,
			"class_id": String(placement.get("class_id", "")),
			"position": _placement_cell_position(placement),
			"fixed": placement.get("fixed", false)
		})
	return output


## 某一波所有敌人格（Array[Vector2i]，保持 enemies 源顺序）。
static func wave_cells(level: Dictionary, wave_index: int) -> Array:
	var cells: Array = []
	for enemy in wave_enemies(level, wave_index):
		cells.append(enemy["cell"])
	return cells


## 某一波的敌人（0 基索引）；unit_id 按全关卡敌人顺序稳定生成 e1..eN。
## 返回 [{id, unit_id, template_id, cell:Vector2i, class_id, position:Vector2, stats:Dictionary}]，
## stats 是 point 定义（含 body_size/hurt_radius），供 v2_sim 直接交给 _make_unit。
static func wave_enemies(level: Dictionary, wave_index: int) -> Array:
	var output: Array = []
	var normalized := normalize(level)
	var waves := _as_array(normalized.get("waves", []))
	if wave_index < 0 or wave_index >= waves.size():
		return output
	var ordinal := 0
	for index in wave_index:
		ordinal += _as_array(_as_dict(waves[index]).get("enemies", [])).size()
	var wave := _as_dict(waves[wave_index])
	var enemies := _as_array(wave.get("enemies", []))
	var templates := _as_dict(normalized.get("enemy_templates", {}))
	for enemy_index in enemies.size():
		var enemy := _as_dict(enemies[enemy_index])
		var template_id := String(enemy.get("template_id", ""))
		var template := _as_dict(templates.get(template_id, {}))
		var class_id := String(template.get("class_id", ""))
		var stats := _point_template(template)
		if stats.is_empty() and BATTLE_CONFIG.class_ids().has(class_id):
			stats = point_classes().get(class_id, {})
		var cell := _cell_from_normalized(enemy.get("cell", []))
		var unit := {
			"id": String(enemy.get("id", "")),
			"unit_id": "e%d" % (ordinal + enemy_index + 1),
			"template_id": template_id,
			"cell": cell,
			"class_id": class_id,
			"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
			"stats": stats,
			"fixed": bool(enemy.get("fixed", false))
		}
		if template.has("boss"):
			unit["boss"] = template["boss"]
		output.append(unit)
	return output


## 唯一适配入口：关卡 + 运行期阵容 -> 引擎可直接消费的 setup。
## 成功结构见 API.md §1；失败时所有集合为空，errors 非空。
## options 可传 {"allow_empty_placement": true} 供编辑器/预览使用：空阵容时跳过
## "至少一名玩家/人数上限"这类开场约束；关卡校验、部署互斥、波次校验与逐单位合法性仍执行。
## 默认（不传 options）行为完全不变：实战开场仍拒绝空阵容；validate_roster 语义也不变。
static func engine_setup(level: Dictionary, runtime_placements: Array, options: Dictionary = {}) -> Dictionary:
	var failure := {
		"errors": [],
		"map": {},
		"classes": {},
		"templates": {},
		"placements": [],
		"waves": [],
		"rules": {},
		"wave_count": 0
	}
	var level_errors := validate(level)
	if not level_errors.is_empty():
		failure["errors"] = level_errors
		return failure
	var normalized := normalize(level)
	var allow_empty_placement := bool(options.get("allow_empty_placement", false))
	var roster_errors: Array[String] = []
	if not (allow_empty_placement and runtime_placements.is_empty()):
		roster_errors = validate_roster(normalized, runtime_placements)
	if not roster_errors.is_empty():
		failure["errors"] = roster_errors
		return failure

	var classes := point_classes()
	var templates := point_templates(normalized)
	var placements_out: Array = []
	for raw_placement in runtime_placements:
		var placement := _as_dict(raw_placement)
		placements_out.append({
			"id": String(placement.get("id", "")),
			"team": TEAM_RED,
			"class_id": String(placement.get("class_id", "")),
			"position": _placement_cell_position(placement),
			"fixed": bool(placement.get("fixed", false))
		})

	var waves_source := _as_array(normalized.get("waves", []))
	var waves_out: Array = []
	for wave_index in waves_source.size():
		var wave := _as_dict(waves_source[wave_index])
		var enemies_out: Array = []
		for enemy in wave_enemies(normalized, wave_index):
			var enemy_stats := _as_dict(enemy["stats"])
			var unit := {
				"unit_id": String(enemy["unit_id"]),
				"template_id": String(enemy["template_id"]),
				"class_id": String(enemy["class_id"]),
				"cell": enemy["cell"],
				"position": enemy["position"],
				"stats": enemy_stats.duplicate(true),
				"fixed": enemy["fixed"]
			}
			if enemy.has("boss"):
				unit["boss"] = enemy["boss"]
			enemies_out.append(unit)
		waves_out.append({
			"index": wave_index,
			"id": String(wave.get("id", "")),
			"name": String(wave.get("name", "")),
			"enemies": enemies_out
		})

	var rules := _as_dict(normalized.get("rules", {}))
	var timeout := float(rules.get("timeout", DEFAULT_TIMEOUT))
	return {
		"errors": [],
		"map": map_for(normalized),
		"classes": classes,
		"templates": templates,
		"placements": placements_out,
		"waves": waves_out,
		"rules": {
			"max_units": int(rules.get("max_units", DEFAULT_MAX_UNITS)),
			"timeout": timeout,
			"default_seed": int(rules.get("default_seed", DEFAULT_SEED)),
			"total_ticks": maxi(1, int(round(timeout / STEP)))
		},
		"wave_count": waves_out.size()
	}


# --------------------------------------------------------------------------
# JSON 读写
# --------------------------------------------------------------------------

## 读取、校验并规范化关卡文件；失败返回 {level:{}, errors:[...], notices:[]}（事务性）。
static func load_level(path: String) -> Dictionary:
	var errors: Array[String] = []
	var read_result := _read_text(path)
	var read_errors: Array = read_result["errors"]
	errors.append_array(read_errors)
	if not errors.is_empty():
		return {"level": {}, "errors": errors, "notices": []}
	var json := JSON.new()
	if json.parse(String(read_result["text"])) != OK:
		errors.append("%s JSON 解析失败（第 %d 行）：%s" % [path, json.get_error_line(), json.get_error_message()])
		return {"level": {}, "errors": errors, "notices": []}
	var parsed = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("%s 顶层必须是 JSON 对象" % path)
		return {"level": {}, "errors": errors, "notices": []}
	var level_errors := validate(parsed)
	if not level_errors.is_empty():
		for message in level_errors:
			errors.append("%s 校验失败：%s" % [path, message])
		return {"level": {}, "errors": errors, "notices": []}
	return {"level": normalize(parsed), "errors": errors, "notices": []}


## 校验后安全落盘（临时文件 + 备份替换）；错误信息带路径。
static func save_level(path: String, level: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if path.strip_edges().is_empty():
		errors.append("保存路径不能为空")
		return errors
	var level_errors := validate(level)
	if not level_errors.is_empty():
		for message in level_errors:
			errors.append("%s 校验失败：%s" % [path, message])
		return errors
	return _write_json(path, normalize(level))


## 读取并解析 roster 文件；结果与 decode_roster 一致（错误带路径）。
static func load_roster(path: String, level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var read_result := _read_text(path)
	var read_errors: Array = read_result["errors"]
	errors.append_array(read_errors)
	if not errors.is_empty():
		return {"placements": [], "errors": errors, "notices": []}
	var json := JSON.new()
	if json.parse(String(read_result["text"])) != OK:
		errors.append("%s JSON 解析失败（第 %d 行）：%s" % [path, json.get_error_line(), json.get_error_message()])
		return {"placements": [], "errors": errors, "notices": []}
	var result := decode_roster(level, json.data)
	var decoded_errors: Array = result["errors"]
	for message in decoded_errors:
		errors.append("%s：%s" % [path, String(message)])
	if not errors.is_empty():
		return {"placements": [], "errors": errors, "notices": []}
	return {"placements": result["placements"], "errors": errors, "notices": []}


## 校验运行期阵容后安全落盘；错误信息带路径。
static func save_roster(path: String, level: Dictionary, placements: Array) -> Array[String]:
	var errors: Array[String] = []
	if path.strip_edges().is_empty():
		errors.append("保存路径不能为空")
		return errors
	var roster_errors := validate_roster(level, placements)
	if not roster_errors.is_empty():
		for message in roster_errors:
			errors.append("%s 校验失败：%s" % [path, message])
		return errors
	var data := encode_roster(level, placements)
	if data.is_empty():
		errors.append("%s 无法编码：单位必须落在格心（cell 中心）才能保存 roster" % path)
		return errors
	return _write_json(path, data)


# --------------------------------------------------------------------------
# 内部工具
# --------------------------------------------------------------------------

static func _read_text(path: String) -> Dictionary:
	var errors: Array[String] = []
	if path.strip_edges().is_empty():
		errors.append("路径不能为空")
		return {"text": "", "errors": errors}
	if not FileAccess.file_exists(path):
		errors.append("文件不存在：%s" % path)
		return {"text": "", "errors": errors}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("无法读取文件 %s（错误码 %d）" % [path, FileAccess.get_open_error()])
		return {"text": "", "errors": errors}
	var text := file.get_as_text()
	file.close()
	return {"text": text, "errors": errors}


## 写临时文件，确认无写错误后用备份替换目标；失败不破坏既有文件。
static func _write_json(path: String, data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var target := _global_path(path)
	var directory := target.get_base_dir()
	if directory.is_empty():
		errors.append("无法解析保存目录：%s" % path)
		return errors
	if not DirAccess.dir_exists_absolute(directory):
		var make_error := DirAccess.make_dir_recursive_absolute(directory)
		if make_error != OK:
			errors.append("无法创建目录 %s（错误码 %d），保存路径 %s" % [directory, make_error, path])
			return errors
	var text := JSON.stringify(data, "\t", false, true)
	if text.is_empty():
		errors.append("JSON 序列化失败，保存路径 %s" % path)
		return errors
	var stamp := Time.get_ticks_usec()
	var temp_path := "%s.%d.tmp" % [target, stamp]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		errors.append("无法写入临时文件 %s（错误码 %d），保存路径 %s" % [temp_path, FileAccess.get_open_error(), path])
		return errors
	file.store_string(text + "\n")
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_path)
		errors.append("写入临时文件失败 %s（错误码 %d），保存路径 %s" % [temp_path, write_error, path])
		return errors
	var backup_path := ""
	if FileAccess.file_exists(target):
		backup_path = "%s.%d.bak" % [target, stamp]
		var backup_error := DirAccess.rename_absolute(target, backup_path)
		if backup_error != OK:
			DirAccess.remove_absolute(temp_path)
			errors.append("无法备份原文件 %s（错误码 %d），保存路径 %s" % [target, backup_error, path])
			return errors
	var replace_error := DirAccess.rename_absolute(temp_path, target)
	if replace_error != OK:
		if not backup_path.is_empty():
			DirAccess.rename_absolute(backup_path, target)
		DirAccess.remove_absolute(temp_path)
		errors.append("无法替换目标文件 %s（错误码 %d），保存路径 %s" % [target, replace_error, path])
		return errors
	if not backup_path.is_empty():
		DirAccess.remove_absolute(backup_path)
	return errors


static func _global_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return path


## 运行期 map 信息（validate 已通过后调用；不产生错误）。
static func _runtime_map_info(map_data: Dictionary) -> Dictionary:
	return {
		"width": _int_value(map_data.get("width", null), 0),
		"height": _int_value(map_data.get("height", null), 0),
		"width_ok": true,
		"height_ok": true,
		"deployment_ok": true,
		"terrain_ok": true,
		"deployment": _as_array(map_data.get("deployment", [])),
		"terrain": _as_array(map_data.get("terrain", [])),
		"has_terrain": map_data.has("terrain")
	}


static func _deployment_code(map_info: Dictionary, cell: Vector2i) -> String:
	var width := int(map_info.get("width", 0))
	var height := int(map_info.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return ""
	var rows: Array = map_info.get("deployment", [])
	if cell.y >= rows.size() or typeof(rows[cell.y]) != TYPE_STRING:
		return ""
	var line := String(rows[cell.y])
	if cell.x >= line.length():
		return ""
	return line[cell.x]


static func _terrain_kind(map_info: Dictionary, cell: Vector2i) -> String:
	var width := int(map_info.get("width", 0))
	var height := int(map_info.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return TERRAIN_WALL
	if not bool(map_info.get("has_terrain", false)):
		return "."
	var rows: Array = map_info.get("terrain", [])
	if cell.y >= rows.size() or typeof(rows[cell.y]) != TYPE_STRING:
		return "."
	var line := String(rows[cell.y])
	if cell.x >= line.length():
		return "."
	return line[cell.x]


static func _placement_cell(placement: Dictionary) -> Vector2i:
	if placement.has("position") and typeof(placement["position"]) == TYPE_VECTOR2:
		var position: Vector2 = placement["position"]
		return Vector2i(int(floor(position.x)), int(floor(position.y)))
	return _cell_from_normalized(placement.get("cell", []))


static func _placement_cell_position(placement: Dictionary) -> Vector2:
	if placement.has("position") and typeof(placement["position"]) == TYPE_VECTOR2:
		return placement["position"]
	var cell := _placement_cell(placement)
	return Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)


static func _cell_from_normalized(value: Variant) -> Vector2i:
	var values := _as_array(value)
	if values.size() != 2:
		return Vector2i.ZERO
	return Vector2i(_int_value(values[0], 0), _int_value(values[1], 0))


## [x, y] 整数数组 -> Vector2i；非法返回 null。
static func _cell_or_null(value: Variant) -> Variant:
	if typeof(value) != TYPE_ARRAY:
		return null
	var values: Array = value
	if values.size() != 2:
		return null
	var x_value = _int_or_null(values[0])
	var y_value = _int_or_null(values[1])
	if x_value == null or y_value == null:
		return null
	return Vector2i(int(x_value), int(y_value))


## p<正整数> / e<正整数> 形式（不带前导零、不溢出），保证玩家与敌人 id 前缀天然不冲突。
static func _is_prefixed_numeric_id(unit_id: String, prefix: String) -> bool:
	if not unit_id.begins_with(prefix):
		return false
	var digits := unit_id.substr(prefix.length())
	if digits.is_empty() or digits.length() > 18:
		return false
	if not digits.is_valid_int():
		return false
	if digits.begins_with("+") or digits.begins_with("-"):
		return false
	if digits.length() > 1 and digits[0] == "0":
		return false
	return int(digits) > 0


static func _check_keys(errors: Array[String], data: Dictionary, allowed: Array, base: String) -> void:
	for key in data.keys():
		var key_name := String(key)
		if allowed.has(key_name):
			continue
		var path := _field_path(base, key_name)
		if LEGACY_ONLY_KEYS.has(key_name):
			errors.append("新格式不接受旧字段 %s：schema 2 已移除生成时间/数量/间隔/复活/清波等待；敌人必须直接写在 waves[].enemies 的固定格上（旧文件请用 convert_legacy.py 显式转换）" % path)
		else:
			errors.append("未知字段 %s（schema 2 严格键集；请检查拼写或旧格式字段）" % path)


static func _field_path(base: String, key: String) -> String:
	if base.is_empty():
		return key
	return "%s.%s" % [base, key]


## 整数读取：接受数学上取整的有限数（JSON 解析可能把整数变成 float），拒绝字符串/布尔/非有限/巨大数。
static func _int_or_null(value: Variant) -> Variant:
	var value_type := typeof(value)
	if value_type == TYPE_INT:
		var int_value := int(value)
		if int_value > MAX_SAFE_INT or int_value < -MAX_SAFE_INT:
			return null
		return int_value
	if value_type != TYPE_FLOAT:
		return null
	var number := float(value)
	if not is_finite(number):
		return null
	if number != floor(number):
		return null
	if absf(number) >= float(MAX_SAFE_INT_EXCLUSIVE):
		return null
	var parsed := int(number)
	if parsed > MAX_SAFE_INT or parsed < -MAX_SAFE_INT:
		return null
	return parsed


static func _number_or_null(value: Variant) -> Variant:
	var value_type := typeof(value)
	if value_type != TYPE_INT and value_type != TYPE_FLOAT:
		return null
	var number := float(value)
	if not is_finite(number):
		return null
	return number


static func _int_value(value: Variant, fallback: int) -> int:
	var parsed = _int_or_null(value)
	if parsed == null:
		return fallback
	return int(parsed)


static func _float_value(value: Variant, fallback: float) -> float:
	var parsed = _number_or_null(value)
	if parsed == null:
		return fallback
	return float(parsed)


static func _as_dict(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = value
	return data


static func _as_array(value: Variant) -> Array:
	if typeof(value) != TYPE_ARRAY:
		return []
	var data: Array = value
	return data


static func _type_name(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "bool"
		TYPE_INT:
			return "整数"
		TYPE_FLOAT:
			return "浮点数"
		TYPE_STRING:
			return "字符串"
		TYPE_ARRAY:
			return "数组"
		TYPE_DICTIONARY:
			return "字典"
		TYPE_VECTOR2:
			return "Vector2"
		_:
			return type_string(typeof(value))


static func _value_name(value: Variant) -> String:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return _format_number(float(value))
	if value_type == TYPE_STRING:
		return "\"%s\"" % String(value)
	return _type_name(value)


static func _format_number(value: float) -> String:
	if is_nan(value) or is_inf(value):
		return str(value)
	if value == floor(value) and absf(value) < 1e15:
		return str(int(value))
	return String.num(value, 6)
