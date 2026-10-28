extends RefCounted

## PvE 数据层：关卡 / 阵容文档的校验、规范化与安全 JSON 读写。
## 契约见 docs/PVE_CONTRACT.md（JSON schema v1 与 static API）。
## 本脚本只做纯数据处理：不依赖场景树、时钟或随机数，validate() 永不修改入参。
## 仅使用 0/1 部署字符：1 = 允许红方玩家部署，0 = 不可部署。
## 敌兵出生不受部署格限制（不进部署校验），但不得在墙内/地图外，近战模板也不得生成在固定远程位 F 上。

const BATTLE_CONFIG := preload("res://tools/battle_lab/pve/compat_config.gd")
## 地形/地图合法性统一复用 battle_lab 的共享规则（含对角缝判定），本文件不另造一套。
const MAP_LEGALITY := preload("res://tools/battle_lab/scripts/map_legality.gd")

const SCHEMA_VERSION := 1
const MAX_MAP_SIZE := 32
const MAX_UNITS_LIMIT := 12
const MAX_REVIVES_LIMIT := 20
const MAX_TIMEOUT := 3600.0
const MAX_REVIVE_DELAY := 3600.0
const MAX_ENEMIES := 512
## 可选清波衔接 waves（见 docs/PVE_WAVES_CONTRACT.md）：最多 64 波，波间等待 0..3600 秒。
const MAX_WAVES := 64
const MAX_WAVE_WAIT := 3600.0
## tick 量化饱和值（约 1.1e12 步）。任何合法 timeout（<=3600s）只用到 216000 步，
## 这里只用于把畸形超大的有限秒数挡在 int() 转换之外，避免浮点转整型溢出。
const MAX_QUANTIZED_TICKS := 1 << 40
## 可移植 seed 上限 2^53-1；用整数常量，避免 (2^53-1) 浮点字面量在边界处被解析成 9007199254740990.0。
const MAX_SAFE_INT := 9007199254740991
## 2^53，可被 double 精确表示；|x| 严格小于它才允许转 int。由整数移位得到，不含浮点字面量。
const MAX_SAFE_INT_EXCLUSIVE := 1 << 53
const CENTER_EPSILON := 1e-4
const BODY_EPSILON := 1e-4
## 与 point_circle/terrain.gd 的 position_clear 一致的数值容差。
const TERRAIN_EPSILON := 1e-6

const DEFAULT_MAX_UNITS := 4
const DEFAULT_TIMEOUT := 120.0
const DEFAULT_REVIVES := 2
const DEFAULT_REVIVE_DELAY := 5.0
const DEFAULT_SEED := 0

const TEAM_RED := "red"

## 地形（见 docs/PVE_TERRAIN_CONTRACT.md）：map.terrain 可选，行数 height、每行 width。
## . = 普通地面（可部署/生成/通行）；# = 静态障碍（不可部署/生成/通行）；
## F = 固定远程位：法师/射手可部署或生成，出生即 fixed，终身不移动，不挡路/视线/弹体。
## 玩家固定点允许 deployment=1；只有"有敌方 spawn 落点"的 F 才不能再是玩家部署格。
## 位置合法性只问最新 point 核心的静态地形；它不做任何导航图预热（只有 prepare_navigation 才构图）。
const TERRAIN_SCRIPT_PATH := "res://scripts/battle_core/point_circle/terrain.gd"
const TERRAIN_GROUND := "."
const TERRAIN_WALL := "#"
const TERRAIN_FIXED := "F"
const TERRAIN_CHARS := [".", "#", "F"]
## F 点只能由这两个远程职业部署或生成。
const FIXED_POINT_CLASSES := ["mage", "archer"]

const LEVEL_KEYS := [
	"schema_version",
	"id",
	"name",
	"description",
	"map",
	"rules",
	"enemy_templates",
	"spawns",
	"waves"
]
const MAP_KEYS := ["width", "height", "deployment", "terrain"]
const RULES_KEYS := ["max_units", "timeout", "revives", "revive_delay", "default_seed"]
const TEMPLATE_KEYS := ["class_id", "stats", "name", "description"]
const SPAWN_KEYS := ["id", "time", "template_id", "cell", "count", "interval", "wave"]
const WAVE_KEYS := ["id", "name", "wait_after_clear"]
const ROSTER_KEYS := ["schema_version", "level_id", "placements"]
const PLACEMENT_JSON_KEYS := ["id", "class_id", "cell"]
const PLACEMENT_RUNTIME_KEYS := ["id", "team", "class_id", "position"]


# --------------------------------------------------------------------------
# 默认关卡
# --------------------------------------------------------------------------

## 全新的 8x6 单敌兵起始关卡（完整合法），调用方修改不会影响内部状态。
static func default_level() -> Dictionary:
	var rows: Array[String] = []
	for _row_index in 6:
		rows.append("11000000")
	var warrior_stats: Dictionary = BATTLE_CONFIG.classes()["warrior"]
	var raw := {
		"schema_version": SCHEMA_VERSION,
		"id": "starter",
		"name": "初始试炼",
		"description": "8x6 单敌兵起始关卡",
		"map": {
			"width": 8,
			"height": 6,
			"deployment": rows
		},
		"rules": {
			"max_units": DEFAULT_MAX_UNITS,
			"timeout": DEFAULT_TIMEOUT,
			"revives": DEFAULT_REVIVES,
			"revive_delay": DEFAULT_REVIVE_DELAY,
			"default_seed": DEFAULT_SEED
		},
		"enemy_templates": {
			"grunt": {
				"class_id": "warrior",
				"stats": warrior_stats
			}
		},
		"spawns": [
			{
				"id": "spawn_1",
				"time": 1.0,
				"template_id": "grunt",
				"cell": [6, 3],
				"count": 1,
				"interval": 0.0,
				"wave": "wave_1"
			}
		]
	}
	return normalize(raw)


# --------------------------------------------------------------------------
# 规范化
# --------------------------------------------------------------------------

## 返回补全可选默认值并做整数规范化的全新副本；只应在 validate() 成功后调用。
static func normalize(level: Dictionary) -> Dictionary:
	var source: Dictionary = level
	var map_source := _dictionary_value(source.get("map", null))
	var rules_source := _dictionary_value(source.get("rules", null))

	var deployment: Array[String] = []
	var raw_rows = map_source.get("deployment", null)
	if typeof(raw_rows) == TYPE_ARRAY:
		for raw_row in raw_rows:
			if typeof(raw_row) == TYPE_STRING:
				deployment.append(String(raw_row))

	var rules := {
		"max_units": _int_value(rules_source.get("max_units", null), DEFAULT_MAX_UNITS),
		"timeout": _float_value(rules_source.get("timeout", null), DEFAULT_TIMEOUT),
		"revives": _int_value(rules_source.get("revives", null), DEFAULT_REVIVES),
		"revive_delay": _float_value(rules_source.get("revive_delay", null), DEFAULT_REVIVE_DELAY),
		"default_seed": _int_value(rules_source.get("default_seed", null), DEFAULT_SEED)
	}

	var templates_output := {}
	var raw_templates = source.get("enemy_templates", null)
	if typeof(raw_templates) == TYPE_DICTIONARY:
		var templates_source: Dictionary = raw_templates
		for key in templates_source.keys():
			var template_id := String(key)
			var template_source := _dictionary_value(templates_source[key])
			if template_source.is_empty():
				continue
			var stats_output := {}
			var raw_stats = template_source.get("stats", null)
			if typeof(raw_stats) == TYPE_DICTIONARY:
				var stats_source: Dictionary = raw_stats
				for field in BATTLE_CONFIG.class_fields():
					var field_name := String(field)
					stats_output[field_name] = _float_value(stats_source.get(field_name, null), 0.0)
			var template_output := {
				"class_id": String(template_source.get("class_id", "")),
				"stats": stats_output
			}
			# 可选展示字段：只保留调用方实际提供的，绝不凭空注入，旧文件往返不变。
			if template_source.has("name"):
				template_output["name"] = String(template_source.get("name", ""))
			if template_source.has("description"):
				template_output["description"] = String(template_source.get("description", ""))
			templates_output[template_id] = template_output

	var spawns_output: Array = []
	var raw_spawns = source.get("spawns", null)
	if typeof(raw_spawns) == TYPE_ARRAY:
		var spawns_source: Array = raw_spawns
		for raw_spawn in spawns_source:
			var spawn_source := _dictionary_value(raw_spawn)
			if spawn_source.is_empty():
				continue
			var cell_output: Array = []
			var cell_values := _array_value(spawn_source.get("cell", null))
			if cell_values.size() == 2:
				cell_output = [
					_int_value(cell_values[0], 0),
					_int_value(cell_values[1], 0)
				]
			var spawn_output := {
				"id": String(spawn_source.get("id", "")),
				"time": _float_value(spawn_source.get("time", null), 0.0),
				"template_id": String(spawn_source.get("template_id", "")),
				"cell": cell_output,
				"count": _int_value(spawn_source.get("count", null), 1),
				"interval": _float_value(spawn_source.get("interval", null), 0.0)
			}
			if spawn_source.has("wave"):
				spawn_output["wave"] = String(spawn_source["wave"])
			spawns_output.append(spawn_output)

	var map_output := {
		"width": _int_value(map_source.get("width", null), 0),
		"height": _int_value(map_source.get("height", null), 0),
		"deployment": deployment
	}
	# 地形是可选的：旧文件（无 terrain）绝不凭空注入全地面行；有新地形时原样保留每一行。
	if map_source.has("terrain"):
		var terrain_output: Array[String] = []
		var raw_terrain = map_source.get("terrain", null)
		if typeof(raw_terrain) == TYPE_ARRAY:
			for raw_row in raw_terrain:
				if typeof(raw_row) == TYPE_STRING:
					terrain_output.append(String(raw_row))
		map_output["terrain"] = terrain_output

	var normalized := {
		"schema_version": SCHEMA_VERSION,
		"id": String(source.get("id", "")),
		"name": String(source.get("name", "")),
		"map": map_output,
		"rules": rules,
		"enemy_templates": templates_output,
		"spawns": spawns_output
	}
	if source.has("description"):
		normalized["description"] = String(source.get("description", ""))
	if source.has("waves"):
		# 顺序原样保留：不排序、不重建、不凭空补波；只补全 wait_after_clear（默认 0）并按类型取值。
		var raw_waves = source.get("waves", null)
		if typeof(raw_waves) == TYPE_ARRAY:
			var waves_output: Array = []
			for raw_wave in raw_waves:
				var wave_source := _dictionary_value(raw_wave)
				if wave_source.is_empty():
					continue
				var wave_output := {
					"id": String(wave_source.get("id", "")),
					"wait_after_clear": _float_value(wave_source.get("wait_after_clear", null), 0.0)
				}
				if wave_source.has("name"):
					wave_output["name"] = String(wave_source.get("name", ""))
				waves_output.append(wave_output)
			normalized["waves"] = waves_output
	return normalized


# --------------------------------------------------------------------------
# 校验
# --------------------------------------------------------------------------

## 校验一份关卡文档，返回可读错误（空数组表示合法）。对畸形类型安全，永不修改入参。
static func validate(level: Variant) -> Array[String]:
	var errors: Array[String] = []
	if typeof(level) != TYPE_DICTIONARY:
		errors.append("level 必须是字典，实际为 %s" % _type_name(level))
		return errors
	var data: Dictionary = level
	_check_unknown_keys(errors, data, LEVEL_KEYS, "")

	_validate_header(errors, data)

	_validate_map(errors, data)
	# 另行解析合法尺寸用于单元格边界检查（helper 不能按引用回传）。
	var width := 0
	var height := 0
	var map_width_ok := false
	var map_height_ok := false
	if data.has("map") and typeof(data["map"]) == TYPE_DICTIONARY:
		var parsed_map: Dictionary = data["map"]
		var width_value = _int_or_null(parsed_map.get("width", null))
		if width_value != null and int(width_value) >= 1 and int(width_value) <= MAX_MAP_SIZE:
			width = int(width_value)
			map_width_ok = true
		var height_value = _int_or_null(parsed_map.get("height", null))
		if height_value != null and int(height_value) >= 1 and int(height_value) <= MAX_MAP_SIZE:
			height = int(height_value)
			map_height_ok = true

	var parsed_rules := _validate_rules(errors, data)
	var timeout: float = float(parsed_rules["timeout"])
	var timeout_ok: bool = bool(parsed_rules["timeout_ok"])

	var template_ids := _validate_templates(errors, data)
	var map_data := _dictionary_value(data.get("map", null))

	_validate_spawns(errors, data, template_ids, _template_summaries(data), map_data, width, height, map_width_ok and map_height_ok, timeout, timeout_ok)
	# 波次校验要引用 spawns 的 time/count/interval 与 wave 标签，所以只在前述结构全部合法后做，
	# 避免畸形嵌套类型在跨字段计算里二次报错。缺省 waves 时这里完全不参与，旧关卡行为不变。
	if data.has("waves") and errors.is_empty():
		_validate_waves(errors, data, timeout)
	# 固定点 F 的同波唯一性依赖波次归属（无 waves 时整关视作一波），只在前述校验全通过后判定。
	if errors.is_empty() and map_width_ok and map_height_ok:
		_validate_fixed_points(errors, data, width, height)
	return errors


static func _validate_header(errors: Array[String], data: Dictionary) -> void:
	if not data.has("schema_version"):
		errors.append("缺少必填字段 schema_version（必须为 %d）" % SCHEMA_VERSION)
	else:
		var version = _int_or_null(data["schema_version"])
		if version == null:
			errors.append("schema_version 必须是整数 %d，实际为 %s" % [SCHEMA_VERSION, _value_name(data["schema_version"])])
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


static func _validate_map(errors: Array[String], data: Dictionary) -> void:
	if not data.has("map"):
		errors.append("缺少必填字段 map")
		return
	if typeof(data["map"]) != TYPE_DICTIONARY:
		errors.append("map 必须是字典，实际为 %s" % _type_name(data["map"]))
		return
	var map_data: Dictionary = data["map"]
	_check_unknown_keys(errors, map_data, MAP_KEYS, "map")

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

	# 地形是部署之外独立的一层：先校验自身形状，最后再和 deployment 做交叉许可检查。
	var terrain_ok := _validate_terrain(errors, map_data, width, height, width_ok, height_ok)

	if not map_data.has("deployment"):
		errors.append("缺少必填字段 map.deployment")
		return
	if typeof(map_data["deployment"]) != TYPE_ARRAY:
		errors.append("map.deployment 必须是字符串数组，实际为 %s" % _type_name(map_data["deployment"]))
		return
	var rows: Array = map_data["deployment"]
	var deployment_ok := true
	var player_cells := 0
	if rows.is_empty():
		errors.append("map.deployment 至少需要一行")
		deployment_ok = false
	if height_ok and rows.size() != height:
		errors.append("map.deployment 行数 %d 必须等于 map.height %d" % [rows.size(), height])
		deployment_ok = false
	for row_index in rows.size():
		var row_path := "map.deployment[%d]" % row_index
		if typeof(rows[row_index]) != TYPE_STRING:
			errors.append("%s 必须是字符串，实际为 %s" % [row_path, _type_name(rows[row_index])])
			deployment_ok = false
			continue
		var line := String(rows[row_index])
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
	# 只有障碍格不能同时是玩家部署格；固定点 F 允许玩家部署（职业限制在 validate_roster 检查），
	# 只有当敌方 spawn 落在该 F 上时才与玩家部署冲突（见 _validate_spawn_terrain）。
	if terrain_ok:
		_validate_wall_deployment(errors, map_data, width, height)


## 可选地形结构校验；返回 true 表示地形形状（行数/行长/字符）可用于后续交叉校验。
static func _validate_terrain(
	errors: Array[String],
	map_data: Dictionary,
	width: int,
	height: int,
	width_ok: bool,
	height_ok: bool
) -> bool:
	if not map_data.has("terrain"):
		return false
	if typeof(map_data["terrain"]) != TYPE_ARRAY:
		errors.append("map.terrain 必须是字符串数组，实际为 %s" % _type_name(map_data["terrain"]))
		return false
	var rows: Array = map_data["terrain"]
	var terrain_ok := true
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
				errors.append("%s[%d] 只能是字符 .（地面）/ #（障碍）/ F（固定远程位），实际为 \"%s\"" % [base, column_index, code])
				terrain_ok = false
				break
	var shape_ok := terrain_ok and width_ok and height_ok
	# 拓扑合法性（含对角缝）复用 battle_lab/scripts/map_legality.gd：对角缝地图不得保存/加载/启动。
	if shape_ok:
		for message in MAP_LEGALITY.validate_map(map_data):
			errors.append("map.terrain 不合法：%s" % message)
	return shape_ok


## 地形与部署许可独立：只有静态障碍 # 不能同时允许玩家部署（F 允许，职业限制在阵容校验）。
static func _validate_wall_deployment(
	errors: Array[String],
	map_data: Dictionary,
	width: int,
	height: int
) -> void:
	var rows := _terrain_rows(map_data)
	for row_index in mini(rows.size(), height):
		var line := String(rows[row_index])
		for column_index in mini(line.length(), width):
			if line[column_index] != TERRAIN_WALL:
				continue
			if _deployment_code_at(map_data, column_index, row_index) != "1":
				continue
			errors.append("map.terrain[%d][%d] 是障碍格 #，但 map.deployment 在该格为 \"1\"：障碍格不能部署玩家" % [row_index, column_index])


static func _validate_rules(errors: Array[String], data: Dictionary) -> Dictionary:
	var max_units := DEFAULT_MAX_UNITS
	var timeout := DEFAULT_TIMEOUT
	var timeout_ok := true
	var revives := DEFAULT_REVIVES
	var revive_delay := DEFAULT_REVIVE_DELAY
	var default_seed := DEFAULT_SEED
	if data.has("rules"):
		if typeof(data["rules"]) != TYPE_DICTIONARY:
			errors.append("rules 必须是字典，实际为 %s" % _type_name(data["rules"]))
			timeout_ok = false
		else:
			var rules: Dictionary = data["rules"]
			_check_unknown_keys(errors, rules, RULES_KEYS, "rules")
			if rules.has("max_units"):
				var max_units_value = _int_or_null(rules["max_units"])
				if max_units_value == null:
					errors.append("rules.max_units 必须是整数 1..%d，实际为 %s" % [MAX_UNITS_LIMIT, _value_name(rules["max_units"])])
				elif int(max_units_value) < 1 or int(max_units_value) > MAX_UNITS_LIMIT:
					errors.append("rules.max_units 必须在 1..%d 之间，实际为 %d" % [MAX_UNITS_LIMIT, int(max_units_value)])
				else:
					max_units = int(max_units_value)
			if rules.has("timeout"):
				var timeout_value = _number_or_null(rules["timeout"])
				if timeout_value == null:
					errors.append("rules.timeout 必须是有限数值，实际为 %s" % _value_name(rules["timeout"]))
					timeout_ok = false
				elif float(timeout_value) <= 0.0 or float(timeout_value) > MAX_TIMEOUT:
					errors.append("rules.timeout 必须大于 0 且不超过 3600，实际为 %s" % _format_number(float(timeout_value)))
					timeout_ok = false
				else:
					timeout = float(timeout_value)
			if rules.has("revives"):
				var revives_value = _int_or_null(rules["revives"])
				if revives_value == null:
					errors.append("rules.revives 必须是整数 0..%d，实际为 %s" % [MAX_REVIVES_LIMIT, _value_name(rules["revives"])])
				elif int(revives_value) < 0 or int(revives_value) > MAX_REVIVES_LIMIT:
					errors.append("rules.revives 必须在 0..%d 之间，实际为 %d" % [MAX_REVIVES_LIMIT, int(revives_value)])
				else:
					revives = int(revives_value)
			if rules.has("revive_delay"):
				var revive_delay_value = _number_or_null(rules["revive_delay"])
				if revive_delay_value == null:
					errors.append("rules.revive_delay 必须是有限数值，实际为 %s" % _value_name(rules["revive_delay"]))
				elif float(revive_delay_value) < 0.0 or float(revive_delay_value) > MAX_REVIVE_DELAY:
					errors.append("rules.revive_delay 必须不小于 0 且不超过 3600，实际为 %s" % _format_number(float(revive_delay_value)))
				else:
					revive_delay = float(revive_delay_value)
			if rules.has("default_seed"):
				var seed_value = _int_or_null(rules["default_seed"])
				if seed_value == null:
					errors.append("rules.default_seed 必须是整数且绝对值不超过 9007199254740991，实际为 %s" % _value_name(rules["default_seed"]))
				else:
					default_seed = int(seed_value)
	return {
		"max_units": max_units,
		"timeout": timeout,
		"timeout_ok": timeout_ok,
		"revives": revives,
		"revive_delay": revive_delay,
		"default_seed": default_seed
	}


static func _validate_templates(errors: Array[String], data: Dictionary) -> Dictionary:
	var template_ids := {}
	if not data.has("enemy_templates"):
		errors.append("缺少必填字段 enemy_templates")
		return template_ids
	if typeof(data["enemy_templates"]) != TYPE_DICTIONARY:
		errors.append("enemy_templates 必须是字典，实际为 %s" % _type_name(data["enemy_templates"]))
		return template_ids
	var templates: Dictionary = data["enemy_templates"]
	if templates.is_empty():
		errors.append("enemy_templates 至少需要一个模板")
		return template_ids
	var class_ids := BATTLE_CONFIG.class_ids()
	var class_fields := BATTLE_CONFIG.class_fields()
	var known_fields := {}
	for field in class_fields:
		known_fields[String(field)] = true
	for key in templates.keys():
		var template_id := String(key)
		if template_id.strip_edges().is_empty():
			errors.append("enemy_templates 的 template_id 必须是非空字符串")
			continue
		template_ids[template_id] = true
		var base := "enemy_templates[\"%s\"]" % template_id
		var raw_template = templates[key]
		if typeof(raw_template) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(raw_template)])
			continue
		var template: Dictionary = raw_template
		_check_unknown_keys(errors, template, TEMPLATE_KEYS, base)
		# name / description 是可选的展示字符串：缺省或空串都合法（UI 回退到 template_id），
		# 但类型必须严格是字符串，绝不接受数字 / 布尔 / 对象。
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
			errors.append("%s 缺少必填字段 stats" % base)
		elif typeof(template["stats"]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [stats_path, _type_name(template["stats"])])
		else:
			var raw_stats: Dictionary = template["stats"]
			stats_ok = true
			for field in class_fields:
				var field_name := String(field)
				if not raw_stats.has(field_name):
					errors.append("%s.%s 是必填统计字段" % [stats_path, field_name])
					stats_ok = false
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
			# 契约要求：把该职业替换进一份完整的默认字典，再交给 BattleConfig 校验。
			var definitions: Dictionary = BATTLE_CONFIG.classes()
			definitions[class_id] = stats
			for message in BATTLE_CONFIG.validate_classes(definitions):
				errors.append("%s 不合法：%s" % [stats_path, message])
	return template_ids


## 每个模板的 class_id / 出生半径摘要，供固定点 F 与出生圆体校验使用（不重复报告模板自身错误）。
static func _template_summaries(data: Dictionary) -> Dictionary:
	var summaries := {}
	var raw_templates = data.get("enemy_templates", null)
	if typeof(raw_templates) != TYPE_DICTIONARY:
		return summaries
	var templates: Dictionary = raw_templates
	for key in templates.keys():
		var template_id := String(key)
		var raw_template = templates[key]
		if typeof(raw_template) != TYPE_DICTIONARY:
			continue
		var template: Dictionary = raw_template
		var class_id := ""
		if typeof(template.get("class_id", null)) == TYPE_STRING:
			class_id = String(template["class_id"])
		var radius := 0.0
		var raw_stats = template.get("stats", null)
		if typeof(raw_stats) == TYPE_DICTIONARY:
			var stats: Dictionary = raw_stats
			var radius_value = _number_or_null(stats.get("radius", null))
			if radius_value != null and float(radius_value) > 0.0:
				radius = float(radius_value)
		summaries[template_id] = {"class_id": class_id, "radius": radius}
	return summaries


static func _validate_spawns(
	errors: Array[String],
	data: Dictionary,
	template_ids: Dictionary,
	template_summaries: Dictionary,
	map_data: Dictionary,
	width: int,
	height: int,
	board_ok: bool,
	timeout: float,
	timeout_ok: bool
) -> void:
	if not data.has("spawns"):
		errors.append("缺少必填字段 spawns")
		return
	if typeof(data["spawns"]) != TYPE_ARRAY:
		errors.append("spawns 必须是数组，实际为 %s" % _type_name(data["spawns"]))
		return
	var spawns: Array = data["spawns"]
	if spawns.is_empty():
		errors.append("spawns 至少需要一条已排程敌兵")
		return
	# 本次校验只建一次地形实例（configure 不构图），供所有出生点复用。
	var terrain: Variant = _terrain_instance(map_data) if _terrain_shape_ok(map_data) else null
	var seen_ids := {}
	var total_enemies := 0
	var enemies_counted := true
	var latest_spawn := -1.0
	var latest_ok := true
	for index in spawns.size():
		var base := "spawns[%d]" % index
		var raw_spawn = spawns[index]
		if typeof(raw_spawn) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(raw_spawn)])
			latest_ok = false
			continue
		var spawn: Dictionary = raw_spawn
		_check_unknown_keys(errors, spawn, SPAWN_KEYS, base)

		if not spawn.has("id"):
			errors.append("%s.id 是必填字段" % base)
		elif typeof(spawn["id"]) != TYPE_STRING:
			errors.append("%s.id 必须是字符串，实际为 %s" % [base, _type_name(spawn["id"])])
		elif String(spawn["id"]).strip_edges().is_empty():
			errors.append("%s.id 必须是非空字符串" % base)
		else:
			var spawn_id := String(spawn["id"])
			if seen_ids.has(spawn_id):
				errors.append("%s.id 重复：%s" % [base, spawn_id])
			else:
				seen_ids[spawn_id] = true

		var time_value := 0.0
		var time_ok := false
		if not spawn.has("time"):
			errors.append("%s.time 是必填字段" % base)
		else:
			var parsed_time = _number_or_null(spawn["time"])
			if parsed_time == null:
				errors.append("%s.time 必须是有限数值，实际为 %s" % [base, _value_name(spawn["time"])])
			elif float(parsed_time) < 0.0:
				errors.append("%s.time 必须不小于 0，实际为 %s" % [base, _format_number(float(parsed_time))])
			else:
				time_value = float(parsed_time)
				time_ok = true

		if not spawn.has("template_id"):
			errors.append("%s.template_id 是必填字段" % base)
		elif typeof(spawn["template_id"]) != TYPE_STRING:
			errors.append("%s.template_id 必须是字符串，实际为 %s" % [base, _type_name(spawn["template_id"])])
		elif String(spawn["template_id"]).strip_edges().is_empty():
			errors.append("%s.template_id 必须是非空字符串" % base)
		elif not template_ids.has(String(spawn["template_id"])):
			errors.append("%s.template_id 引用了不存在的模板 \"%s\"" % [base, String(spawn["template_id"])])

		var count_value := 1
		var count_ok := true
		if spawn.has("count"):
			var parsed_count = _int_or_null(spawn["count"])
			if parsed_count == null:
				errors.append("%s.count 必须是整数 1..%d，实际为 %s" % [base, MAX_ENEMIES, _value_name(spawn["count"])])
				count_ok = false
			elif int(parsed_count) < 1 or int(parsed_count) > MAX_ENEMIES:
				errors.append("%s.count 必须在 1..%d 之间，实际为 %d" % [base, MAX_ENEMIES, int(parsed_count)])
				count_ok = false
			else:
				count_value = int(parsed_count)
		if count_ok:
			total_enemies += count_value
		else:
			enemies_counted = false

		var interval_value := 0.0
		var interval_ok := true
		if spawn.has("interval"):
			var parsed_interval = _number_or_null(spawn["interval"])
			if parsed_interval == null:
				errors.append("%s.interval 必须是有限数值，实际为 %s" % [base, _value_name(spawn["interval"])])
				interval_ok = false
			elif float(parsed_interval) < 0.0:
				errors.append("%s.interval 必须不小于 0，实际为 %s" % [base, _format_number(float(parsed_interval))])
				interval_ok = false
			else:
				interval_value = float(parsed_interval)

		if spawn.has("wave") and typeof(spawn["wave"]) != TYPE_STRING:
			errors.append("%s.wave 必须是字符串，实际为 %s" % [base, _type_name(spawn["wave"])])

		var cell = _validate_spawn_cell(errors, spawn, base, width, height, board_ok)
		if cell != null:
			var template_info := _dictionary_value(template_summaries.get(String(spawn.get("template_id", "")), null))
			_validate_spawn_terrain(errors, base, map_data, cell, template_info, width, height, count_value, count_ok, terrain)

		if time_ok and count_ok and interval_ok:
			var end_time := time_value + float(count_value - 1) * interval_value
			if not is_finite(end_time):
				errors.append("%s 的最后一个生成时间溢出为非有限数" % base)
				latest_ok = false
			elif end_time > latest_spawn:
				latest_spawn = end_time
		else:
			latest_ok = false

	if enemies_counted and total_enemies > MAX_ENEMIES:
		errors.append("敌兵总数 %d 超过上限 %d" % [total_enemies, MAX_ENEMIES])
	# 无 waves 时 spawn.time 是开战绝对秒，沿用旧的"最后生成严格早于 timeout"判定；
	# 有 waves 时 time 相对本波开始，只能和波间等待一起累计后与全局截止步比较（见 _validate_waves）。
	if not data.has("waves") and latest_ok and timeout_ok and latest_spawn >= 0.0:
		if latest_spawn >= timeout:
			errors.append("最后生成的敌兵时间 %s 必须严格早于 rules.timeout %s" % [_format_number(latest_spawn), _format_number(timeout)])
		else:
			var spawn_tick := _quantize_tick(latest_spawn)
			var deadline_tick := maxi(1, _quantize_tick(timeout))
			if spawn_tick >= deadline_tick:
				errors.append("最后生成时间换算为模拟步后已到截止时刻，无法生成：请至少提前一个模拟步（1/60秒），或增加 rules.timeout")


## 可选的有序波次（清波衔接）。缺省时旧绝对时间表完全不变：spawns[].wave 仍只是注释标签。
## 这里只做静态下界：不保证玩家实际来得及清场，只拒绝"最早可能的最后生成步"已到全局截止步的时间表。
## 固定 STEP=1/60：tick(s) = ceil(s/STEP - 1e-6)；第 1 波起点 tick 0；
## 后波最早起点 = 前波最后生成 tick + 1 + 前波 wait_after_clear 的 tick 数（不按字母排序、不允许重叠）。
static func _validate_waves(errors: Array[String], data: Dictionary, timeout: float) -> void:
	var raw_waves = data.get("waves", null)
	if typeof(raw_waves) != TYPE_ARRAY:
		errors.append("waves 必须是波次数组，实际为 %s" % _type_name(raw_waves))
		return
	var waves: Array = raw_waves
	if waves.is_empty():
		errors.append("waves 至少需要一波；不需要清波衔接时请省略 waves 字段（旧绝对时间表）")
		return
	if waves.size() > MAX_WAVES:
		errors.append("waves 最多 %d 波，实际为 %d 波" % [MAX_WAVES, waves.size()])
		return

	# 第一步：波次结构。等待时长与 id 索引都按数组位置对齐（-1 表示该位置尚未定稿）。
	var structure_errors := errors.size()
	var wave_ids: Dictionary = {}
	var wait_ticks: Array = []
	wait_ticks.resize(waves.size())
	wait_ticks.fill(-1)
	for index in range(waves.size()):
		var base := "waves[%d]" % index
		if typeof(waves[index]) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(waves[index])])
			continue
		var wave: Dictionary = waves[index]
		_check_unknown_keys(errors, wave, WAVE_KEYS, base)
		if not wave.has("id"):
			errors.append("%s.id 是必填字段" % base)
		elif typeof(wave["id"]) != TYPE_STRING:
			errors.append("%s.id 必须是字符串，实际为 %s" % [base, _type_name(wave["id"])])
		elif String(wave["id"]).strip_edges().is_empty():
			errors.append("%s.id 必须是非空字符串" % base)
		elif wave_ids.has(String(wave["id"])):
			errors.append("%s.id 重复：%s" % [base, String(wave["id"])])
		else:
			wave_ids[String(wave["id"])] = index
		if wave.has("name") and typeof(wave["name"]) != TYPE_STRING:
			errors.append("%s.name 必须是字符串，实际为 %s" % [base, _type_name(wave["name"])])
		var wait_value = _number_or_null(wave.get("wait_after_clear", 0.0))
		if wait_value == null:
			errors.append("%s.wait_after_clear 必须是有限数值，实际为 %s" % [base, _value_name(wave.get("wait_after_clear", null))])
		elif float(wait_value) < 0.0 or float(wait_value) > MAX_WAVE_WAIT:
			errors.append("%s.wait_after_clear 必须在 0..3600 秒之间，实际为 %s" % [base, _format_number(float(wait_value))])
		else:
			wait_ticks[index] = _quantize_tick(float(wait_value))
	# 结构不合法就先停：后面的跨字段校验需要可信的 id 与等待 tick，否则只会制造级联噪声。
	if errors.size() > structure_errors:
		return

	# 第二步：每条 spawn 必须归属一个存在的波次，并记录该波内最后生成的相对 tick。
	var spawns = data.get("spawns", null)
	if typeof(spawns) != TYPE_ARRAY:
		return
	var last_ticks: Array = []
	last_ticks.resize(waves.size())
	last_ticks.fill(-1)
	for index in range(spawns.size()):
		var spawn = spawns[index]
		if typeof(spawn) != TYPE_DICTIONARY:
			continue  # spawns 自身的结构错误由 _validate_spawns 报告
		var record: Dictionary = spawn
		var path := "spawns[%d].wave" % index
		if not record.has("wave"):
			errors.append("%s 是必填字段：声明 waves 后每条 spawn 都必须归属一个波次" % path)
			continue
		if typeof(record["wave"]) != TYPE_STRING:
			errors.append("%s 必须是波次 id 字符串，实际为 %s" % [path, _type_name(record["wave"])])
			continue
		var wave_id := String(record["wave"])
		if not wave_ids.has(wave_id):
			errors.append("%s 引用了不存在的波次 \"%s\"" % [path, wave_id])
			continue
		var wave_index := int(wave_ids[wave_id])
		last_ticks[wave_index] = maxi(int(last_ticks[wave_index]), _spawn_last_tick(record))
	if errors.size() > structure_errors:
		return

	# 第三步：每波至少一条 spawn。
	for index in range(waves.size()):
		if int(last_ticks[index]) < 0:
			errors.append("waves[%d] 没有出怪记录：每一波至少需要一条 spawn" % index)
	if errors.size() > structure_errors:
		return

	# 第四步：静态下界。按顺序累计最早起点，任一波的最后生成步 >= 截止步即整份时间表不可能完成。
	var deadline_tick := maxi(1, _quantize_tick(timeout))
	var earliest_start_tick := 0
	for index in range(waves.size()):
		var latest_global_tick := earliest_start_tick + int(last_ticks[index])
		if latest_global_tick >= deadline_tick:
			errors.append(
				"waves[%d] 的最早最后生成步 %d 已不早于 rules.timeout 的截止步 %d：前面各波的「最后生成步 + 1 + 波间等待」与波内时间累计后已无法在时限内出怪；请缩短相对出怪/波间等待，或延长 rules.timeout" % [index, latest_global_tick, deadline_tick]
			)
			return
		earliest_start_tick = latest_global_tick + 1 + int(wait_ticks[index])


## 一条 spawn 相对其波起点的最后生成 tick；-1 表示 time/count/interval 不合法（另由 _validate_spawns 报告）。
static func _spawn_last_tick(spawn: Dictionary) -> int:
	var start_value = _number_or_null(spawn.get("time", null))
	var count_value = _int_or_null(spawn.get("count", 1))
	var interval_value = _number_or_null(spawn.get("interval", 0.0))
	if start_value == null or count_value == null or interval_value == null:
		return -1
	if float(start_value) < 0.0 or int(count_value) < 1 or float(interval_value) < 0.0:
		return -1
	return _quantize_tick(float(start_value) + float(int(count_value) - 1) * float(interval_value))


## 秒 -> 模拟步：与模拟层 STEP=1/60 的 ticks=ceil(seconds/STEP-1e-6) 完全一致（相对容差吸收浮点噪声）。
## 非有限或超大输入饱和到 MAX_QUANTIZED_TICKS，保证畸形数据不会在 int() 转换处溢出。
static func _quantize_tick(seconds: float) -> int:
	if not is_finite(seconds):
		return MAX_QUANTIZED_TICKS
	if seconds <= 0.0:
		return 0
	if seconds >= float(MAX_QUANTIZED_TICKS) / 60.0:
		return MAX_QUANTIZED_TICKS
	return int(ceil(seconds / (1.0 / 60.0) - 1e-6))


static func _validate_spawn_cell(
	errors: Array[String],
	spawn: Dictionary,
	base: String,
	width: int,
	height: int,
	board_ok: bool
) -> Variant:
	var cell_path := "%s.cell" % base
	if not spawn.has("cell"):
		errors.append("%s 是必填字段" % cell_path)
		return null
	if typeof(spawn["cell"]) != TYPE_ARRAY:
		errors.append("%s 必须是 [x, y] 整数数组，实际为 %s" % [cell_path, _type_name(spawn["cell"])])
		return null
	var cell: Array = spawn["cell"]
	if cell.size() != 2:
		errors.append("%s 必须是长度 2 的整数数组，实际长度为 %d" % [cell_path, cell.size()])
		return null
	var coordinates := [0, 0]
	var cell_ok := true
	for axis in 2:
		var axis_path := "%s[%d]" % [cell_path, axis]
		var coordinate = _int_or_null(cell[axis])
		if coordinate == null:
			errors.append("%s 必须是整数，实际为 %s" % [axis_path, _value_name(cell[axis])])
			cell_ok = false
			continue
		coordinates[axis] = int(coordinate)
	if not cell_ok:
		return null
	var cell_x := int(coordinates[0])
	var cell_y := int(coordinates[1])
	if board_ok and (cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height):
		errors.append("%s 必须在棋盘内（x 0..%d, y 0..%d），实际为 [%d, %d]" % [cell_path, width - 1, height - 1, cell_x, cell_y])
	return Vector2i(cell_x, cell_y)


## 生成点的地形许可：障碍不可生成；固定点 F 只允许法师/射手且 count 必须为 1，
## 且敌方落点的 F 不能同时是玩家部署格；出生位置必须通过当前 point 核心的 position_clear。
## terrain 由 _validate_spawns 一次性建好传入（不要按 spawn 重复实例化/构图）。
static func _validate_spawn_terrain(
	errors: Array[String],
	base: String,
	map_data: Dictionary,
	cell: Vector2i,
	template: Dictionary,
	width: int,
	height: int,
	count_value: int,
	count_ok: bool,
	terrain: Variant
) -> void:
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return  # 越界已由 _validate_spawn_cell 报告，避免重复噪声。
	var kind := _terrain_kind_at(map_data, cell.x, cell.y)
	if kind == TERRAIN_WALL:
		errors.append("%s.cell [%d, %d] 是障碍格 #：障碍格不能生成敌兵" % [base, cell.x, cell.y])
		return
	if kind == TERRAIN_FIXED:
		var class_id := String(template.get("class_id", ""))
		if not class_id.is_empty() and not FIXED_POINT_CLASSES.has(class_id):
			errors.append("%s.cell [%d, %d] 是固定点 F：只能生成法师 mage 或射手 archer，实际模板职业为 \"%s\"" % [base, cell.x, cell.y, class_id])
		if count_ok and count_value != 1:
			errors.append("%s.count 在固定点 F 上必须为 1（同波同 F 只能有一名固定敌人），实际为 %d" % [base, count_value])
		# 玩家自己的 F 允许 deployment=1；只有敌方 spawn 落点与该玩家部署格重合才冲突。
		if _deployment_code_at(map_data, cell.x, cell.y) == "1":
			errors.append("%s.cell [%d, %d] 是固定点 F 且该格有敌方敌兵生成，但 map.deployment 在该格为 \"1\"：敌方固定点不能同时是玩家部署格" % [base, cell.x, cell.y])
	# JSON stats.radius 只是受击半径，不再参与出生间隙；这里只校验中心点的位置合法性。
	var position := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	if not _point_position_clear(terrain, map_data, position):
		errors.append("%s.cell [%d, %d] 的出生位置不在合法地面（在障碍格内部或地图外）：出生位置不合法" % [base, cell.x, cell.y])


## 固定点 F 的同波唯一性：同波同 F 只能有一名敌人（不同时间也不能重复），不同有序波可复用；
## 无 waves 的旧格式把整关视作一波。只在前述静态校验全通过后调用，避免级联噪声。
static func _validate_fixed_points(errors: Array[String], data: Dictionary, width: int, height: int) -> void:
	var map_data := _dictionary_value(data.get("map", null))
	if _terrain_rows(map_data).is_empty():
		return
	var raw_spawns = data.get("spawns", null)
	if typeof(raw_spawns) != TYPE_ARRAY:
		return
	var spawns: Array = raw_spawns
	var wave_mode := data.has("waves")
	var occupied := {}
	for index in spawns.size():
		var raw_spawn = spawns[index]
		if typeof(raw_spawn) != TYPE_DICTIONARY:
			continue
		var spawn: Dictionary = raw_spawn
		var cell_values := _array_value(spawn.get("cell", null))
		if cell_values.size() != 2:
			continue
		var cell_x_value = _int_or_null(cell_values[0])
		var cell_y_value = _int_or_null(cell_values[1])
		if cell_x_value == null or cell_y_value == null:
			continue
		var cell_x := int(cell_x_value)
		var cell_y := int(cell_y_value)
		if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
			continue
		if _terrain_kind_at(map_data, cell_x, cell_y) != TERRAIN_FIXED:
			continue
		var scope := "legacy"
		if wave_mode:
			if typeof(spawn.get("wave", null)) != TYPE_STRING:
				continue
			scope = "wave:%s" % String(spawn["wave"])
		var key := "%s|%d,%d" % [scope, cell_x, cell_y]
		if occupied.has(key):
			errors.append(
				"spawns[%d] 与 spawns[%d] 在同一波次的固定点 F [%d, %d] 生成了敌人：同波同 F 只能有一名固定敌人（不同时间也不能重复），不同有序波可以复用" % [index, int(occupied[key]), cell_x, cell_y]
			)
		else:
			occupied[key] = index


# --------------------------------------------------------------------------
# 地形适配（当前 point_circle/terrain.gd 的点位置合法性）
# --------------------------------------------------------------------------
## point_circle_v1：移动单位是数学点。半径（JSON stats.radius）只是受击半径与绘制尺寸，
## 不参与出生/移动间隙；出生只要求中心点落在闭合地图矩形内且不在墙体内。
## 因此这里删除旧 G1 圆形 position_clear 预热，只问当前核心的 point position_clear；
## 校验路径绝不调用 prepare_navigation（那才会构图）。

## 出生点合法性：优先调用当前 point 核心的 Terrain.position_clear（点语义）。
static func _point_position_clear(terrain: Variant, map_data: Dictionary, position: Vector2) -> bool:
	if terrain != null:
		return bool(terrain.position_clear(position))
	return _fallback_point_clear(map_data, position)


## 加载当前 point 地形脚本并 configure(地图副本)；依赖缺失时返回 null，只回退到本地点判定。
## 一次 validate() 只应调用一次（调用方持有实例），不要按 spawn 重复实例化。
static func _terrain_instance(map_data: Dictionary) -> Variant:
	if not ResourceLoader.exists(TERRAIN_SCRIPT_PATH):
		return null
	var script = load(TERRAIN_SCRIPT_PATH)
	if script == null or not script.can_instantiate():
		return null
	var terrain = script.new()
	if terrain == null or not terrain.has_method("configure") or not terrain.has_method("position_clear"):
		return null
	terrain.configure(map_data.duplicate(true))
	return terrain


## 地形形状是否已可用于几何判定（行数/行长/字符都合法），避免把畸形数组交给核心。
static func _terrain_shape_ok(map_data: Dictionary) -> bool:
	var raw_terrain = map_data.get("terrain", null)
	if typeof(raw_terrain) != TYPE_ARRAY:
		return false
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	if width <= 0 or height <= 0:
		return false
	var rows: Array = raw_terrain
	if rows.size() != height:
		return false
	for raw_row in rows:
		if typeof(raw_row) != TYPE_STRING:
			return false
		var line := String(raw_row)
		if line.length() != width:
			return false
		for column_index in line.length():
			if not TERRAIN_CHARS.has(line[column_index]):
				return false
	return true


## 核心脚本不可用时的等价点判定：闭合地图矩形内（贴边合法）+ 不在墙体内部（贴墙面/角合法）。
static func _fallback_point_clear(map_data: Dictionary, position: Vector2) -> bool:
	if not is_finite(position.x) or not is_finite(position.y):
		return false
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	if width <= 0 or height <= 0:
		return false
	if position.x < -TERRAIN_EPSILON or position.y < -TERRAIN_EPSILON:
		return false
	if position.x > float(width) + TERRAIN_EPSILON or position.y > float(height) + TERRAIN_EPSILON:
		return false
	var cell_x := int(floor(position.x))
	var cell_y := int(floor(position.y))
	var local_x := position.x - float(cell_x)
	var local_y := position.y - float(cell_y)
	# 只有严格落在某个单位方格内部才可能"在墙体内"；正好贴在格边界上不算。
	if (
		local_x > TERRAIN_EPSILON
		and local_x < 1.0 - TERRAIN_EPSILON
		and local_y > TERRAIN_EPSILON
		and local_y < 1.0 - TERRAIN_EPSILON
	):
		return _terrain_kind_at(map_data, cell_x, cell_y) != TERRAIN_WALL
	return true


## 该格地形字符；省略/畸形地形按全地面处理，越界按障碍（#）处理（与 G1 kind_at 合同一致）。
static func _terrain_kind_at(map_data: Dictionary, cell_x: int, cell_y: int) -> String:
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
		return TERRAIN_WALL
	var rows := _terrain_rows(map_data)
	if cell_y >= rows.size():
		return TERRAIN_GROUND
	var line := String(rows[cell_y])
	if cell_x >= line.length():
		return TERRAIN_GROUND
	return line[cell_x]


## map.terrain 的字符串行；省略或非字符串数组时返回空数组（= 全地面）。
static func _terrain_rows(map_data: Dictionary) -> Array:
	var rows: Array = []
	var raw_terrain = map_data.get("terrain", null)
	if typeof(raw_terrain) != TYPE_ARRAY:
		return rows
	for raw_row in raw_terrain:
		if typeof(raw_row) != TYPE_STRING:
			return []
		rows.append(String(raw_row))
	return rows


# --------------------------------------------------------------------------
# 地图适配
# --------------------------------------------------------------------------

## 转换为旧 BoardView 可用的地图字典（红方"1"、其余"0"）。
static func map_for(level: Dictionary) -> Dictionary:
	var output := {
		"id": "",
		"name": "",
		"width": 0,
		"height": 0,
		"deployment": []
	}
	if typeof(level) != TYPE_DICTIONARY:
		return output
	var raw_map = level.get("map", null)
	if typeof(raw_map) != TYPE_DICTIONARY:
		return output
	var map_data: Dictionary = raw_map
	# 只把红方"1"交给核心：point 核心的部署码映射只有 1=red / 2=blue，
	# 而 PvE 敌兵出生不受部署限制，因此 2（若旧文件出现）一律降为 0，避免把敌兵锁进蓝格。
	var deployment: Array[String] = []
	var raw_rows = map_data.get("deployment", null)
	if typeof(raw_rows) == TYPE_ARRAY:
		var rows: Array = raw_rows
		for raw_row in rows:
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
	# point 核心的 validate_map 要求非空 map.id 与字符串 name：草稿关卡补稳定回退值。
	var level_id := String(level.get("id", "")).strip_edges()
	var level_name := String(level.get("name", ""))
	output["id"] = level_id if not level_id.is_empty() else "pve_level"
	output["name"] = level_name
	output["width"] = _int_value(map_data.get("width", null), 0)
	output["height"] = _int_value(map_data.get("height", null), 0)
	output["deployment"] = deployment
	# 地形必须原样交给 BoardView/预览（缺省则不注入，旧 map 字典结构不变）。
	if map_data.has("terrain"):
		var terrain_output: Array[String] = []
		var raw_terrain = map_data.get("terrain", null)
		if typeof(raw_terrain) == TYPE_ARRAY:
			for raw_row in raw_terrain:
				if typeof(raw_row) == TYPE_STRING:
					terrain_output.append(String(raw_row))
		output["terrain"] = terrain_output
	return output


## 玩家职业的 point 核心定义：radius -> body_size=2*radius + hurt_radius=radius，range 原样保留。
## 缺省 definitions 时取 compat_config.classes()（= 最新核心默认值换算）。
static func point_classes(definitions: Dictionary = {}) -> Dictionary:
	return BATTLE_CONFIG.to_point_classes(_definitions_or_default(definitions))


## 敌兵模板的 point 核心定义（template_id -> point 职业定义）；与玩家职业同一转换。
static func point_enemy_classes(level: Dictionary) -> Dictionary:
	return BATTLE_CONFIG.to_point_templates(_dictionary_value(level.get("enemy_templates", null)))


# --------------------------------------------------------------------------
# 阵容校验与编解码
# --------------------------------------------------------------------------

## 校验运行时玩家阵容（红方、唯一 id、格心吸附、玩家部署格、一格一名玩家、中心点位置合法、人数上限）。
## point 语义：半径只是受击/绘制尺寸，不参与出生间隙；definitions 仍保留用于兼容旧调用。
static func validate_roster(level: Dictionary, placements: Array, definitions: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	var level_errors := validate(level)
	if not level_errors.is_empty():
		for message in level_errors:
			errors.append("level 不合法：%s" % message)
		return errors
	var map_data: Dictionary = level["map"]
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	var rules := _dictionary_value(level.get("rules", null))
	var max_units := _int_value(rules.get("max_units", null), DEFAULT_MAX_UNITS)
	var class_ids := BATTLE_CONFIG.class_ids()
	# 本次校验只建一次地形实例（configure 不构图），供所有部署点复用。
	var terrain: Variant = _terrain_instance(map_data) if _terrain_shape_ok(map_data) else null

	if typeof(placements) != TYPE_ARRAY:
		errors.append("placements 必须是数组，实际为 %s" % _type_name(placements))
		return errors
	if placements.is_empty():
		errors.append("至少需要一名红方玩家单位")
		return errors
	if placements.size() > max_units:
		errors.append("红方单位数 %d 超过上限 %d" % [placements.size(), max_units])

	var seen_ids := {}
	var seen_cells := {}
	for index in placements.size():
		var base := "placements[%d]" % index
		var raw_placement = placements[index]
		if typeof(raw_placement) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(raw_placement)])
			continue
		var placement: Dictionary = raw_placement
		_check_unknown_keys(errors, placement, PLACEMENT_RUNTIME_KEYS, base)

		var unit_id := ""
		if typeof(placement.get("id", null)) != TYPE_STRING:
			errors.append("%s.id 必须是非空字符串" % base)
		elif String(placement.get("id", "")).strip_edges().is_empty():
			errors.append("%s.id 必须是非空字符串" % base)
		else:
			unit_id = String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append("%s.id 重复：%s" % [base, unit_id])
			else:
				seen_ids[unit_id] = true

		if typeof(placement.get("team", null)) != TYPE_STRING:
			errors.append("%s.team 必须是字符串 \"red\"" % base)
		elif String(placement["team"]) != TEAM_RED:
			errors.append("%s.team 只允许红方玩家，实际为 \"%s\"" % [base, String(placement["team"])])

		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING:
			errors.append("%s.class_id 必须是非空字符串" % base)
		elif String(placement.get("class_id", "")).strip_edges().is_empty():
			errors.append("%s.class_id 必须是非空字符串" % base)
		else:
			class_id = String(placement["class_id"])
			if not class_ids.has(class_id):
				errors.append("%s.class_id 必须是 %s 之一，实际为 \"%s\"" % [base, ", ".join(class_ids), class_id])
				class_id = ""

		var raw_position = placement.get("position", null)
		if typeof(raw_position) != TYPE_VECTOR2:
			errors.append("%s.position 必须是 Vector2，实际为 %s" % [base, _type_name(raw_position)])
			continue
		var position: Vector2 = raw_position
		if not is_finite(position.x) or not is_finite(position.y):
			errors.append("%s.position 必须是有限坐标" % base)
			continue

		var cell := Vector2i(int(floor(position.x)), int(floor(position.y)))
		var center := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
		if position.distance_to(center) > CENTER_EPSILON:
			errors.append(
				"%s.position 未吸附到格心（id \"%s\"），应为 (%.3f, %.3f)，实际为 (%.3f, %.3f)" % [base, unit_id, center.x, center.y, position.x, position.y]
			)
		var cell_key := "%d,%d" % [cell.x, cell.y]
		if seen_cells.has(cell_key):
			errors.append("%s.position 与其他单位落在同一格（一格一名玩家）" % base)
		else:
			seen_cells[cell_key] = true
		# point_circle_v1：只有中心点参与碰撞，身体/受击尺寸可以越界压墙。
		# 地形许可：障碍格不能部署；固定点 F 只限法师/射手；中心点必须通过核心 position_clear。
		if cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height:
			var kind := _terrain_kind_at(map_data, cell.x, cell.y)
			if kind == TERRAIN_WALL:
				errors.append("%s.position 所在格 (%d, %d) 是障碍格 #：障碍格不能部署玩家单位" % [base, cell.x, cell.y])
			elif kind == TERRAIN_FIXED and not FIXED_POINT_CLASSES.has(class_id):
				errors.append("%s.position 所在格 (%d, %d) 是固定点 F：只能部署法师 mage 或射手 archer，实际职业为 \"%s\"" % [base, cell.x, cell.y, class_id])
			if not _point_position_clear(terrain, map_data, position):
				errors.append("%s.position (%.3f, %.3f) 不在合法地面（障碍格内部或地图外）：出生位置不合法" % [base, position.x, position.y])
		var deployment_code := _deployment_code_at(map_data, cell.x, cell.y)
		if deployment_code != "1":
			var actual_code := ""
			if deployment_code.is_empty():
				actual_code = "格子在棋盘外或部署行无效"
			else:
				actual_code = "\"%s\"" % deployment_code
			errors.append(
				"%s.position 所在格 (%d, %d)（id \"%s\"）不允许玩家部署，部署字符必须为 \"1\"，实际为 %s" % [base, cell.x, cell.y, unit_id, actual_code]
			)
	return errors


## 把合法运行时阵容编码为 roster JSON 文档；非法、不在格心或同格重复时返回空字典（不静默重定位）。
static func encode_roster(level: Dictionary, placements: Array) -> Dictionary:
	if not validate_roster(level, placements).is_empty():
		return {}
	var rows: Array = []
	var seen_cells := {}
	for index in placements.size():
		var placement: Dictionary = placements[index]
		var position: Vector2 = placement["position"]
		var cell_x := int(floor(position.x))
		var cell_y := int(floor(position.y))
		var center := Vector2(float(cell_x) + 0.5, float(cell_y) + 0.5)
		if position.distance_to(center) > CENTER_EPSILON:
			return {}
		var cell_key := "%d,%d" % [cell_x, cell_y]
		if seen_cells.has(cell_key):
			return {}
		seen_cells[cell_key] = true
		rows.append({
			"id": String(placement["id"]),
			"class_id": String(placement["class_id"]),
			"cell": [cell_x, cell_y]
		})
	return {
		"schema_version": SCHEMA_VERSION,
		"level_id": String(level.get("id", "")),
		"placements": rows
	}


## 解析 roster JSON 文档（红方、格心、一格一名玩家），返回 {placements, errors}；失败时 placements 为空数组。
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
	_check_unknown_keys(errors, document, ROSTER_KEYS, "")

	if not document.has("schema_version"):
		errors.append("缺少必填字段 schema_version（必须为 %d）" % SCHEMA_VERSION)
	else:
		var version = _int_or_null(document["schema_version"])
		if version == null:
			errors.append("schema_version 必须是整数 %d，实际为 %s" % [SCHEMA_VERSION, _value_name(document["schema_version"])])
		elif int(version) != SCHEMA_VERSION:
			errors.append("schema_version 只支持 %d，实际为 %d" % [SCHEMA_VERSION, int(version)])

	var level_id := String(level.get("id", ""))
	if not document.has("level_id"):
		errors.append("缺少必填字段 level_id")
	elif typeof(document["level_id"]) != TYPE_STRING:
		errors.append("level_id 必须是字符串，实际为 %s" % _type_name(document["level_id"]))
	elif String(document["level_id"]).strip_edges().is_empty():
		errors.append("level_id 必须是非空字符串")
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

	var map_data: Dictionary = level["map"]
	var class_ids := BATTLE_CONFIG.class_ids()
	var seen_ids := {}
	var seen_cells := {}
	var built: Array = []
	for index in raw_placements.size():
		var base := "placements[%d]" % index
		var raw_placement = raw_placements[index]
		if typeof(raw_placement) != TYPE_DICTIONARY:
			errors.append("%s 必须是字典，实际为 %s" % [base, _type_name(raw_placement)])
			continue
		var placement: Dictionary = raw_placement
		_check_unknown_keys(errors, placement, PLACEMENT_JSON_KEYS, base)

		var unit_id := ""
		if typeof(placement.get("id", null)) != TYPE_STRING:
			errors.append("%s.id 必须是非空字符串" % base)
		elif String(placement.get("id", "")).strip_edges().is_empty():
			errors.append("%s.id 必须是非空字符串" % base)
		else:
			unit_id = String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append("%s.id 重复：%s" % [base, unit_id])
				unit_id = ""
			else:
				seen_ids[unit_id] = true

		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING:
			errors.append("%s.class_id 必须是非空字符串" % base)
		elif String(placement.get("class_id", "")).strip_edges().is_empty():
			errors.append("%s.class_id 必须是非空字符串" % base)
		else:
			class_id = String(placement["class_id"])
			if not class_ids.has(class_id):
				errors.append("%s.class_id 必须是 %s 之一，实际为 \"%s\"" % [base, ", ".join(class_ids), class_id])
				class_id = ""

		var raw_cell = placement.get("cell", null)
		if typeof(raw_cell) != TYPE_ARRAY:
			errors.append("%s.cell 必须是 [x, y] 整数数组，实际为 %s" % [base, _type_name(raw_cell)])
			continue
		var cell: Array = raw_cell
		if cell.size() != 2:
			errors.append("%s.cell 必须是长度 2 的整数数组，实际长度为 %d" % [base, cell.size()])
			continue
		var cell_x := 0
		var cell_y := 0
		var cell_ok := true
		for axis in 2:
			var axis_path := "%s.cell[%d]" % [base, axis]
			var coordinate = _int_or_null(cell[axis])
			if coordinate == null:
				errors.append("%s 必须是整数，实际为 %s" % [axis_path, _value_name(cell[axis])])
				cell_ok = false
				continue
			if axis == 0:
				cell_x = int(coordinate)
			else:
				cell_y = int(coordinate)
		if not cell_ok:
			continue
		if not _player_cell_allowed(map_data, cell_x, cell_y):
			errors.append("%s.cell [%d, %d] 不是棋盘内的合法玩家格" % [base, cell_x, cell_y])
			continue
		var cell_key := "%d,%d" % [cell_x, cell_y]
		if seen_cells.has(cell_key):
			errors.append("%s.cell [%d, %d] 与已有单位重复部署（一格一名玩家）" % [base, cell_x, cell_y])
			continue
		seen_cells[cell_key] = true
		if unit_id.is_empty() or class_id.is_empty():
			continue
		built.append({
			"id": unit_id,
			"team": TEAM_RED,
			"class_id": class_id,
			"position": Vector2(float(cell_x) + 0.5, float(cell_y) + 0.5)
		})

	var roster_errors := validate_roster(level, built)
	errors.append_array(roster_errors)
	if errors.is_empty():
		placements = built
	return {"placements": placements, "errors": errors}


# --------------------------------------------------------------------------
# 关卡 JSON 读写
# --------------------------------------------------------------------------

## 读取、校验并规范化关卡文件；失败返回 {level:{}, errors:[带路径 + 字段路径]}。
static func load_level(path: String) -> Dictionary:
	var errors: Array[String] = []
	var read_result := _read_text(path)
	var read_errors: Array = read_result["errors"]
	errors.append_array(read_errors)
	if not errors.is_empty():
		return {"level": {}, "errors": errors}
	var json := JSON.new()
	if json.parse(String(read_result["text"])) != OK:
		errors.append("%s JSON 解析失败（第 %d 行）：%s" % [path, json.get_error_line(), json.get_error_message()])
		return {"level": {}, "errors": errors}
	var parsed = json.data
	var level_errors := validate(parsed)
	if not level_errors.is_empty():
		for message in level_errors:
			errors.append("%s 校验失败：%s" % [path, message])
		return {"level": {}, "errors": errors}
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("%s 顶层必须是 JSON 对象" % path)
		return {"level": {}, "errors": errors}
	var document: Dictionary = parsed
	return {"level": normalize(document), "errors": errors}


## 校验通过后安全落盘（临时文件 + 备份替换）；错误信息都带路径。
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


# --------------------------------------------------------------------------
# 阵容 JSON 读写
# --------------------------------------------------------------------------

## 读取并解析 roster 文件，结果与 decode_roster 一致（错误带路径）。
static func load_roster(path: String, level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var read_result := _read_text(path)
	var read_errors: Array = read_result["errors"]
	errors.append_array(read_errors)
	if not errors.is_empty():
		return {"placements": [], "errors": errors}
	var json := JSON.new()
	if json.parse(String(read_result["text"])) != OK:
		errors.append("%s JSON 解析失败（第 %d 行）：%s" % [path, json.get_error_line(), json.get_error_message()])
		return {"placements": [], "errors": errors}
	var result := decode_roster(level, json.data)
	var decoded_errors: Array = result["errors"]
	for message in decoded_errors:
		errors.append("%s：%s" % [path, String(message)])
	if not errors.is_empty():
		return {"placements": [], "errors": errors}
	return result


## 校验运行时阵容后安全落盘；错误信息带路径。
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
	# full_precision=true：不四舍五入/不截断浮点，保证 radius 等派生值写盘再读回逐位一致。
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


static func _definitions_or_default(definitions: Dictionary) -> Dictionary:
	if definitions.is_empty():
		return BATTLE_CONFIG.classes()
	return definitions.duplicate(true)


## 该格的部署字符（"0"/"1"）；越界或部署行畸形返回 ""。
static func _deployment_code_at(map_data: Dictionary, cell_x: int, cell_y: int) -> String:
	var width := _int_value(map_data.get("width", null), 0)
	var height := _int_value(map_data.get("height", null), 0)
	if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
		return ""
	var rows = map_data.get("deployment", null)
	if typeof(rows) != TYPE_ARRAY:
		return ""
	var deployment: Array = rows
	if cell_y >= deployment.size():
		return ""
	if typeof(deployment[cell_y]) != TYPE_STRING:
		return ""
	var line := String(deployment[cell_y])
	if cell_x >= line.length():
		return ""
	return line[cell_x]


static func _player_cell_allowed(map_data: Dictionary, cell_x: int, cell_y: int) -> bool:
	return _deployment_code_at(map_data, cell_x, cell_y) == "1"


## 整数读取：接受数学上取整的有限数（JSON 解析会把整数变成 float），拒绝字符串/布尔/非有限数。
## 边界：|x| <= 2^53-1 接受，|x| >= 2^53 拒绝。int 走整数比较；float 先用精确的 2^53 浮点上界过滤，
## 再转 int 复核，保证 ±9007199254740991 通过、±9007199254740992 被拒。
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


## 数值读取：只接受有限 int/float，绝不把字符串或布尔当数字。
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


static func _dictionary_value(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = value
	return data


static func _array_value(value: Variant) -> Array:
	if typeof(value) != TYPE_ARRAY:
		return []
	var data: Array = value
	return data


static func _field_path(base: String, key: String) -> String:
	if base.is_empty():
		return key
	return "%s.%s" % [base, key]


static func _check_unknown_keys(errors: Array[String], data: Dictionary, allowed: Array, base: String) -> void:
	for key in data.keys():
		var key_name := String(key)
		if allowed.has(key_name):
			continue
		errors.append("未知字段 %s，实际为 %s" % [_field_path(base, key_name), _value_name(data[key])])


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
