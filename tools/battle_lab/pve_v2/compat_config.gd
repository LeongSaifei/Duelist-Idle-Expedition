extends RefCounted

## PvE 旧 UI / 旧 JSON 的只读兼容层（A_DATA 所有权）。
##
## 旧 PvE 数据层与旧 HUD 认识的是 10 个标量职业字段（CLASS_FIELDS，含 radius），
## 而最新战斗核心是 point_circle/config.gd（body_size 显示尺寸 + hurt_radius 受击半径）。
## 本文件只做转换与旧式校验，绝不独立硬编码职业数值：每个默认值都由 CORE.classes() 现算。
##
## 语义（与本轮合同一致）：
##   - JSON stats.radius 只是圆形受击半径与绘制尺寸（直径 = 2*radius），不再是寻路碰撞半径。
##   - JSON stats.range 是攻击者中心到目标"受击边缘"的距离，转换时原样保留，不自动加减半径。
##   - 移动单位在 point 核心里是数学点：body_size 只用于绘制/矩形受击，不参与移动间隙。

const CORE := preload("res://scripts/battle_core/point_circle/config.gd")
const MAP_LEGALITY := preload("res://tools/battle_lab/scripts/map_legality.gd")

const TEAM_RED := "red"
const TEAM_BLUE := "blue"

const CLASS_KEYS := ["tank", "warrior", "mage", "archer"]
## 旧 UI / 旧 JSON 的 10 个标量统计字段（顺序即 UI 参数面板顺序）。
const CLASS_FIELDS := [
	"hp",
	"damage",
	"attack_interval",
	"range",
	"windup",
	"backswing",
	"move_speed",
	"radius",
	"projectile_speed",
	"aoe_radius"
]

const NUMERIC_EPSILON := 1e-9
const CENTER_EPSILON := 1e-4
const MAX_RADIUS := 0.5
const MAX_MAP_SIZE := 32
const TERRAIN_CHARS := [".", "#", "F"]

## 转换后 point 职业定义里的非标量字段（不含 10 个标量）。
const POINT_SCALAR_FIELDS := [
	"hp",
	"damage",
	"attack_interval",
	"range",
	"windup",
	"backswing",
	"move_speed",
	"projectile_speed",
	"aoe_radius"
]


## 四职业 ID，按 UI 展示顺序。
static func class_ids() -> Array[String]:
	var ids: Array[String] = []
	for class_id in CLASS_KEYS:
		ids.append(String(class_id))
	return ids


## 旧 UI 参数面板使用的字段名（10 个标量，含 radius）。
static func class_fields() -> Array[String]:
	var fields: Array[String] = []
	for field in CLASS_FIELDS:
		fields.append(String(field))
	return fields


## 旧模拟选项默认值（旧 UI 契约字段名）。
static func default_options() -> Dictionary:
	return {
		"max_units": 4,
		"timeout": 120.0,
		"retarget_interval": 0.2
	}


## 四职业旧式默认值（每次全新副本）：由最新核心默认值换算，radius = min(body_size)/2。
static func classes() -> Dictionary:
	var source: Dictionary = CORE.classes()
	var result: Dictionary = {}
	for class_id in CLASS_KEYS:
		var key := String(class_id)
		if not source.has(key):
			continue
		var point = source[key]
		if typeof(point) != TYPE_DICTIONARY:
			continue
		result[key] = point_to_legacy(point)
	return result


## 最新核心职业定义（point 格式）的全新副本；缺职业时跳过。
static func point_classes_default() -> Dictionary:
	var source: Dictionary = CORE.classes()
	var result: Dictionary = {}
	for class_id in CLASS_KEYS:
		var key := String(class_id)
		if not source.has(key):
			continue
		var point = source[key]
		if typeof(point) == TYPE_DICTIONARY:
			result[key] = point.duplicate(true)
	return result


## 默认 PvE 地图（无 id/name：PvE 关卡 map 只允许 width/height/deployment/terrain）。
## 只放红方部署格 1，敌兵出生不受部署限制。
static func default_map() -> Dictionary:
	var rows: Array[String] = []
	for _row_index in 8:
		rows.append("1100000000")
	return {"width": 10, "height": 8, "deployment": rows}


## 兼容旧 UI 的预设地图列表（只提供一份默认 PvE 地图）。
static func maps() -> Array:
	return [default_map()]


# --------------------------------------------------------------------------
# 部署 / 地形辅助（PvE 字符集：0/1 + ./#/F）
# --------------------------------------------------------------------------

## 该格部署字符（"0"/"1"）；越界或行畸形返回 ""。
static func deployment_code_at(map_data: Dictionary, cell: Vector2i) -> String:
	return deployment_code(map_data, cell.x, cell.y)


static func deployment_code(map_data: Dictionary, cell_x: int, cell_y: int) -> String:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if width <= 0 or height <= 0:
		return ""
	if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
		return ""
	var rows = map_data.get("deployment", null)
	if typeof(rows) != TYPE_ARRAY:
		return ""
	var deployment: Array = rows
	if cell_y >= deployment.size() or typeof(deployment[cell_y]) != TYPE_STRING:
		return ""
	var line := String(deployment[cell_y])
	if cell_x >= line.length():
		return ""
	return line[cell_x]


## 地形字符：'.' 地面 / '#' 障碍 / 'F' 固定远程位；越界按 '#'（与核心 kind_at 一致）。
static func terrain_kind_at(map_data: Dictionary, cell: Vector2i) -> String:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return "#"
	var rows = map_data.get("terrain", null)
	if typeof(rows) != TYPE_ARRAY:
		return "."
	var terrain: Array = rows
	if cell.y >= terrain.size() or typeof(terrain[cell.y]) != TYPE_STRING:
		return "."
	var line := String(terrain[cell.y])
	if cell.x >= line.length():
		return "."
	return line[cell.x]


static func allowed_team_at(map_data: Dictionary, cell: Vector2i) -> String:
	if deployment_code_at(map_data, cell) == "1":
		return TEAM_RED
	return ""


static func is_deployment_allowed(map_data: Dictionary, cell: Vector2i, team: String) -> bool:
	return allowed_team_at(map_data, cell) == team


## 该格是否是玩家（红方）部署格。
static func player_cell_allowed(map_data: Dictionary, cell: Vector2i) -> bool:
	return deployment_code_at(map_data, cell) == "1"


## 只校验 PvE 地图结构（width/height/deployment，可选 terrain）与地形对角缝。
static func validate_map(map_data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if map_data.is_empty():
		errors.append("地图配置为空")
		return errors
	var width_raw = map_data.get("width", null)
	var height_raw = map_data.get("height", null)
	if typeof(width_raw) != TYPE_INT or typeof(height_raw) != TYPE_INT:
		errors.append("地图 width/height 必须是整数")
		return errors
	var width := int(width_raw)
	var height := int(height_raw)
	if width < 1 or width > MAX_MAP_SIZE or height < 1 or height > MAX_MAP_SIZE:
		errors.append("地图 width/height 必须在 1..%d 之间" % MAX_MAP_SIZE)
		return errors
	var deployment_raw = map_data.get("deployment", null)
	if typeof(deployment_raw) != TYPE_ARRAY:
		errors.append("地图 deployment 必须是字符串数组")
		return errors
	var rows: Array = deployment_raw
	if rows.size() != height:
		errors.append("地图 deployment 行数与 height 不一致")
		return errors
	for row_index in rows.size():
		if typeof(rows[row_index]) != TYPE_STRING:
			errors.append("地图第 %d 行必须是字符串" % (row_index + 1))
			continue
		var line := String(rows[row_index])
		if line.length() != width:
			errors.append("地图第 %d 行长度与 width 不一致" % (row_index + 1))
			continue
		for column_index in line.length():
			var code := line[column_index]
			if code != "0" and code != "1":
				errors.append("地图第 %d 行第 %d 列字符只能是 0/1" % [row_index + 1, column_index + 1])
				break
	errors.append_array(MAP_LEGALITY.validate_map(map_data))
	return errors


# --------------------------------------------------------------------------
# 旧式职业校验（10 标量，radius 为受击半径）
# --------------------------------------------------------------------------

## 攻击形态按 class_id 判定：tank/warrior 近战（windup 必须为 0），mage/archer 远程
## （projectile_speed 必须为正），不按数值反推形态。
static func validate_class_definition(class_id: String, definition: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var values: Dictionary = {}
	for field in CLASS_FIELDS:
		var field_name := String(field)
		if not definition.has(field_name):
			errors.append("%s 缺少字段 %s" % [class_id, field_name])
			continue
		var raw = definition[field_name]
		var raw_type := typeof(raw)
		if raw_type != TYPE_INT and raw_type != TYPE_FLOAT:
			errors.append("%s.%s 必须是数值" % [class_id, field_name])
			continue
		var number := float(raw)
		if not is_finite(number):
			errors.append("%s.%s 必须是有限数值" % [class_id, field_name])
			continue
		values[field_name] = number
	if not errors.is_empty():
		return errors

	var hp := float(values["hp"])
	var damage := float(values["damage"])
	var attack_interval := float(values["attack_interval"])
	var attack_range := float(values["range"])
	var windup := float(values["windup"])
	var backswing := float(values["backswing"])
	var move_speed := float(values["move_speed"])
	var radius := float(values["radius"])
	var projectile_speed := float(values["projectile_speed"])
	var aoe_radius := float(values["aoe_radius"])

	var is_melee := class_id == "tank" or class_id == "warrior"
	var is_ranged := class_id == "archer" or class_id == "mage"

	if hp <= 0.0:
		errors.append("%s.hp 必须为正有限数" % class_id)
	if radius <= 0.0:
		errors.append("%s.radius 必须为正有限数" % class_id)
	elif radius > MAX_RADIUS + NUMERIC_EPSILON:
		errors.append("%s.radius 不得大于 %s" % [class_id, str(MAX_RADIUS)])
	if move_speed <= 0.0:
		errors.append("%s.move_speed 必须为正有限数" % class_id)
	if damage < 0.0:
		errors.append("%s.damage 必须为非负数" % class_id)
	if attack_range < 0.0:
		errors.append("%s.range 必须为非负数" % class_id)
	if windup < 0.0:
		errors.append("%s.windup 必须为非负数" % class_id)
	if backswing < 0.0:
		errors.append("%s.backswing 必须为非负数" % class_id)
	if aoe_radius < 0.0:
		errors.append("%s.aoe_radius 必须为非负数" % class_id)
	if is_ranged and projectile_speed <= 0.0:
		errors.append("远程职业 %s 的 projectile_speed 必须为正数" % class_id)
	if not is_ranged and not is_melee and projectile_speed < 0.0:
		errors.append("%s.projectile_speed 必须为非负数" % class_id)
	if attack_interval <= 0.0:
		errors.append("%s.attack_interval 必须为正数" % class_id)
	elif attack_interval + NUMERIC_EPSILON < windup + backswing:
		errors.append("%s.attack_interval 必须不小于 windup+backswing" % class_id)
	if is_melee and windup > 0.0:
		errors.append("近战职业 %s 的 windup 必须为 0" % class_id)
	return errors


## 校验整套四职业旧式定义（必须齐全、键名已知、逐项合法）。
static func validate_classes(definitions: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if definitions.is_empty():
		errors.append("职业配置为空")
		return errors
	var known := class_ids()
	for class_id in known:
		if not definitions.has(class_id):
			errors.append("缺少职业配置 %s" % class_id)
			continue
		var definition = definitions[class_id]
		if typeof(definition) != TYPE_DICTIONARY:
			errors.append("职业 %s 的配置必须是字典" % class_id)
			continue
		errors.append_array(validate_class_definition(class_id, definition))
	for raw_key in definitions.keys():
		var key := String(raw_key)
		if not known.has(key):
			errors.append("未知职业 %s" % key)
	return errors


# --------------------------------------------------------------------------
# 旧式 -> point 核心格式转换（range 原样保留）
# --------------------------------------------------------------------------

## 旧式职业字典（radius）-> point 核心职业字典（body_size + hurt_shape/hurt_radius）。
## 缺字段时用最新核心默认值补齐，绝不硬编码旧数值。
static func to_point_classes(definitions: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	for class_id in CLASS_KEYS:
		var key := String(class_id)
		var definition: Dictionary = {}
		if definitions.has(key) and typeof(definitions[key]) == TYPE_DICTIONARY:
			definition = definitions[key]
		result[key] = to_point_class(key, definition)
	return result


## 单个职业：radius -> body_size=2*radius、hurt_radius=radius；其余标量（含 range）原样保留。
static func to_point_class(class_id: String, definition: Dictionary) -> Dictionary:
	var point := _point_base(class_id)
	if point.is_empty():
		return point
	for field in POINT_SCALAR_FIELDS:
		var field_name := String(field)
		if not definition.has(field_name):
			continue
		var raw = definition[field_name]
		if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
			var number := float(raw)
			if is_finite(number):
				point[field_name] = number
	var radius := 0.0
	if definition.has("radius"):
		var raw_radius = definition["radius"]
		if typeof(raw_radius) == TYPE_INT or typeof(raw_radius) == TYPE_FLOAT:
			radius = float(raw_radius)
	elif definition.has("body_size"):
		var raw_body = definition["body_size"]
		if typeof(raw_body) == TYPE_VECTOR2:
			var body: Vector2 = raw_body
			radius = minf(body.x, body.y) * 0.5
	if not is_finite(radius) or radius <= 0.0:
		var body_default: Vector2 = CORE.DEFAULT_BODY_SIZE
		radius = minf(body_default.x, body_default.y) * 0.5
	point["body_size"] = Vector2(radius * 2.0, radius * 2.0)
	point["hurt_shape"] = "circle"
	point["hurt_radius"] = radius
	return point


## 敌人模板（模板字典，含 class_id/stats）-> point 职业字典。模板 stats 与玩家职业同一转换。
static func to_point_template(template: Dictionary) -> Dictionary:
	var class_id := String(template.get("class_id", ""))
	var stats: Dictionary = {}
	var raw_stats = template.get("stats", null)
	if typeof(raw_stats) == TYPE_DICTIONARY:
		stats = raw_stats
	return to_point_class(class_id, stats)


## enemy_templates 字典（template_id -> 模板）-> template_id -> point 职业字典。
static func to_point_templates(templates: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for raw_key in templates.keys():
		var template_id := String(raw_key)
		var raw_template = templates[raw_key]
		if typeof(raw_template) != TYPE_DICTIONARY:
			continue
		var template: Dictionary = raw_template
		var class_id := String(template.get("class_id", ""))
		if not CLASS_KEYS.has(class_id):
			continue
		result[template_id] = to_point_template(template)
	return result


## point 职业字典 -> 旧式 10 标量（radius = min(body_size)/2）。
static func point_to_legacy(point: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for field in POINT_SCALAR_FIELDS:
		var field_name := String(field)
		result[field_name] = float(point.get(field_name, 0.0))
	var radius := 0.0
	var raw_radius = point.get("hurt_radius", null)
	if typeof(raw_radius) == TYPE_INT or typeof(raw_radius) == TYPE_FLOAT:
		radius = float(raw_radius)
	else:
		var body: Vector2 = point.get("body_size", CORE.DEFAULT_BODY_SIZE)
		radius = minf(body.x, body.y) * 0.5
	if radius <= 0.0:
		var body_default: Vector2 = CORE.DEFAULT_BODY_SIZE
		radius = minf(body_default.x, body_default.y) * 0.5
	result["radius"] = radius
	return result


static func _point_base(class_id: String) -> Dictionary:
	var source: Dictionary = CORE.classes()
	if not source.has(class_id):
		return {}
	var point = source[class_id]
	if typeof(point) != TYPE_DICTIONARY:
		return {}
	var result: Dictionary = point.duplicate(true)
	return result
