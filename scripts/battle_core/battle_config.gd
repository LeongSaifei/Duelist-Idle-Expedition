extends RefCounted

## 战斗核心配置：四职业初值、地图预设与参数校验。
## 所有 getter 每次返回全新副本，调用方修改不会影响内部常量。
## 本脚本不依赖场景树、时钟或随机数。

const TEAM_RED := "red"
const TEAM_BLUE := "blue"

const CLASS_KEYS := ["tank", "warrior", "mage", "archer"]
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


## 四职业 ID，按 UI 展示顺序。
static func class_ids() -> Array[String]:
	var ids: Array[String] = []
	for class_id in CLASS_KEYS:
		ids.append(String(class_id))
	return ids


## 职业定义必须提供的字段名，供 UI 参数面板复用。
static func class_fields() -> Array[String]:
	var fields: Array[String] = []
	for field in CLASS_FIELDS:
		fields.append(String(field))
	return fields


## 模拟选项默认值。
static func default_options() -> Dictionary:
	return {
		"max_units": 4,
		"timeout": 120.0,
		"retarget_interval": 0.2
	}


## 四职业初始参数（可调，不是平衡承诺）。每次返回全新字典。
static func classes() -> Dictionary:
	return {
		"tank": {
			"hp": 300.0,
			"damage": 12.0,
			"attack_interval": 1.2,
			"range": 0.15,
			"windup": 0.0,
			"backswing": 0.15,
			"move_speed": 1.5,
			"radius": 0.3,
			"projectile_speed": 0.0,
			"aoe_radius": 0.0
		},
		"warrior": {
			"hp": 180.0,
			"damage": 30.0,
			"attack_interval": 1.2,
			"range": 0.15,
			"windup": 0.0,
			"backswing": 0.15,
			"move_speed": 1.5,
			"radius": 0.3,
			"projectile_speed": 0.0,
			"aoe_radius": 0.0
		},
		"mage": {
			"hp": 100.0,
			"damage": 35.0,
			"attack_interval": 1.8,
			"range": 2.5,
			"windup": 0.3,
			"backswing": 0.2,
			"move_speed": 1.5,
			"radius": 0.3,
			"projectile_speed": 5.0,
			"aoe_radius": 0.8
		},
		"archer": {
			"hp": 100.0,
			"damage": 28.0,
			"attack_interval": 1.2,
			"range": 3.5,
			"windup": 0.2,
			"backswing": 0.15,
			"move_speed": 1.5,
			"radius": 0.3,
			"projectile_speed": 7.0,
			"aoe_radius": 0.0
		}
	}


## 地图预设列表，每次返回全新副本。
static func maps() -> Array:
	return [_normal_map(), _interleaved_map()]


## 按 id 取地图副本；未知 id 返回空字典。
static func map_by_id(map_id: String) -> Dictionary:
	for map_data in maps():
		if String(map_data["id"]) == map_id:
			return map_data
	return {}


## 地图 id -> 部署字符（"0"/"1"/"2"）；越界或非法地图返回 ""。
static func deployment_code_at(map: Dictionary, cell: Vector2i) -> String:
	var width := int(map.get("width", 0))
	var height := int(map.get("height", 0))
	if width <= 0 or height <= 0:
		return ""
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return ""
	var deployment = map.get("deployment", null)
	if typeof(deployment) != TYPE_ARRAY:
		return ""
	var rows: Array = deployment
	if cell.y >= rows.size():
		return ""
	if typeof(rows[cell.y]) != TYPE_STRING:
		return ""
	var line := String(rows[cell.y])
	if cell.x >= line.length():
		return ""
	return line[cell.x]


## 该格允许的阵营："red"/"blue"/""（双方均不可部署）。
static func allowed_team_at(map: Dictionary, cell: Vector2i) -> String:
	var code := deployment_code_at(map, cell)
	if code == "1":
		return TEAM_RED
	if code == "2":
		return TEAM_BLUE
	return ""


## 该格是否允许指定阵营部署。
static func is_deployment_allowed(map: Dictionary, cell: Vector2i, team: String) -> bool:
	return allowed_team_at(map, cell) == team


## 校验一份职业定义，返回可读错误（空表示合法）。
## 攻击形态按 class_id 判定：tank/warrior 为近战（windup 必须为 0），
## archer/mage 为远程（projectile_speed 必须为正），不按数值字段反推形态。
static func validate_class_definition(class_id: String, definition: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var values := {}
	for field in CLASS_FIELDS:
		var field_name := String(field)
		if not definition.has(field_name):
			errors.append(GameText.battle_ui("battle_config.validate_class_definition") % [class_id, field_name])
			continue
		var raw = definition[field_name]
		var raw_type := typeof(raw)
		if raw_type != TYPE_INT and raw_type != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_config.validate_class_definition_2") % [class_id, field_name])
			continue
		var number := float(raw)
		if not is_finite(number):
			errors.append(GameText.battle_ui("battle_config.validate_class_definition_3") % [class_id, field_name])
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
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_4") % class_id)
	if radius <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_5") % class_id)
	elif radius > MAX_RADIUS + NUMERIC_EPSILON:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_6") % class_id)
	if move_speed <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_7") % class_id)
	if damage < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_8") % class_id)
	if attack_range < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_9") % class_id)
	if windup < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_10") % class_id)
	if backswing < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_11") % class_id)
	if aoe_radius < 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_12") % class_id)
	if is_ranged and projectile_speed <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_13") % class_id)
	if not is_ranged and not is_melee and projectile_speed < 0.0:
		# 契约外职业不做形态假设，仍按非负数校验，避免负弹速进入模拟。
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_14") % class_id)
	if attack_interval <= 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_15") % class_id)
	elif attack_interval + NUMERIC_EPSILON < windup + backswing:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_16") % class_id)
	if is_melee and windup > 0.0:
		errors.append(GameText.battle_ui("battle_config.validate_class_definition_17") % class_id)
	return errors


## 校验整套四职业定义（必须齐全、键名已知、逐项合法）。
static func validate_classes(definitions: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if definitions.is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_classes"))
		return errors
	var known := class_ids()
	for class_id in known:
		if not definitions.has(class_id):
			errors.append(GameText.battle_ui("battle_config.validate_classes_2") % class_id)
			continue
		var definition = definitions[class_id]
		if typeof(definition) != TYPE_DICTIONARY:
			errors.append(GameText.battle_ui("battle_config.validate_classes_3") % class_id)
			continue
		errors.append_array(validate_class_definition(class_id, definition))
	for key in definitions.keys():
		if not known.has(String(key)):
			errors.append(GameText.battle_ui("battle_config.validate_classes_4") % String(key))
	return errors


## 校验地图字典：id/name/width/height/deployment 尺寸与字符。
static func validate_map(map: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if map.is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_map"))
		return errors
	if typeof(map.get("id", null)) != TYPE_STRING or String(map["id"]).strip_edges().is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_map_2"))
	if typeof(map.get("name", null)) != TYPE_STRING:
		errors.append(GameText.battle_ui("battle_config.validate_map_3"))
	var width_raw = map.get("width", null)
	var height_raw = map.get("height", null)
	if typeof(width_raw) != TYPE_INT or typeof(height_raw) != TYPE_INT:
		errors.append(GameText.battle_ui("battle_config.validate_map_4"))
		return errors
	var width := int(width_raw)
	var height := int(height_raw)
	if width <= 0 or height <= 0:
		errors.append(GameText.battle_ui("battle_config.validate_map_5"))
		return errors
	var deployment_raw = map.get("deployment", null)
	if typeof(deployment_raw) != TYPE_ARRAY:
		errors.append(GameText.battle_ui("battle_config.validate_map_6"))
		return errors
	var rows: Array = deployment_raw
	if rows.size() != height:
		errors.append(GameText.battle_ui("battle_config.validate_map_7"))
		return errors
	for row_index in rows.size():
		if typeof(rows[row_index]) != TYPE_STRING:
			errors.append(GameText.battle_ui("battle_config.validate_map_8") % (row_index + 1))
			continue
		var line := String(rows[row_index])
		if line.length() != width:
			errors.append(GameText.battle_ui("battle_config.validate_map_9") % (row_index + 1))
			continue
		for column_index in line.length():
			var code := line[column_index]
			if code != "0" and code != "1" and code != "2":
				errors.append(GameText.battle_ui("battle_config.validate_map_10") % [row_index + 1, column_index + 1])
				break
	return errors


## 校验部署（格心吸附、阵营权限、一格一人、人数上限、双方非空）。
static func validate_deployment(map: Dictionary, placements: Array, max_units: int = 4) -> Array[String]:
	var errors: Array[String] = []
	if max_units <= 0:
		errors.append(GameText.battle_ui("battle_config.validate_deployment"))
		return errors
	if placements.is_empty():
		errors.append(GameText.battle_ui("battle_config.validate_deployment_2"))
		return errors
	var width := int(map.get("width", 0))
	var height := int(map.get("height", 0))
	var seen_ids := {}
	var occupied := {}
	var red_count := 0
	var blue_count := 0
	for index in placements.size():
		var label := GameText.battle_ui("battle_config.validate_deployment.label") % (index + 1)
		var raw = placements[index]
		if typeof(raw) != TYPE_DICTIONARY:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_3") % label)
			continue
		var placement: Dictionary = raw
		if typeof(placement.get("id", null)) != TYPE_STRING or String(placement["id"]).is_empty():
			errors.append(GameText.battle_ui("battle_config.validate_deployment_4") % label)
		else:
			var unit_id := String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append(GameText.battle_ui("battle_config.validate_deployment_5") % unit_id)
			else:
				seen_ids[unit_id] = true
		var team := ""
		if typeof(placement.get("team", null)) != TYPE_STRING:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_6") % label)
		else:
			team = String(placement["team"])
			if team != TEAM_RED and team != TEAM_BLUE:
				errors.append(GameText.battle_ui("battle_config.validate_deployment_7") % [label, team])
				team = ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING or String(placement["class_id"]).is_empty():
			errors.append(GameText.battle_ui("battle_config.validate_deployment_8") % label)
		var position_raw = placement.get("position", null)
		if typeof(position_raw) != TYPE_VECTOR2:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_9") % label)
			continue
		var position: Vector2 = position_raw
		if not is_finite(position.x) or not is_finite(position.y):
			errors.append(GameText.battle_ui("battle_config.validate_deployment_10") % label)
			continue
		var cell := Vector2i(int(floor(position.x)), int(floor(position.y)))
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_11") % label)
			continue
		var center := Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
		if position.distance_to(center) > CENTER_EPSILON:
			errors.append(GameText.battle_ui("battle_config.validate_deployment_12") % label)
		var cell_key := "%d,%d" % [cell.x, cell.y]
		if occupied.has(cell_key):
			errors.append(GameText.battle_ui("battle_config.validate_deployment_13") % [cell.x, cell.y])
		else:
			occupied[cell_key] = true
		if team != "":
			if allowed_team_at(map, cell) != team:
				errors.append(GameText.battle_ui("battle_config.validate_deployment_14") % [label, cell.x, cell.y, team])
			if team == TEAM_RED:
				red_count += 1
			else:
				blue_count += 1
	if red_count == 0:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_15"))
	if blue_count == 0:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_16"))
	if red_count > max_units:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_17") % max_units)
	if blue_count > max_units:
		errors.append(GameText.battle_ui("battle_config.validate_deployment_18") % max_units)
	return errors


static func _normal_map() -> Dictionary:
	var rows: Array[String] = []
	for _index in 8:
		rows.append("1110000222")
	return {
		"id": "normal",
		"name": GameText.battle_ui("battle_config.normal_map.name"),
		"width": 10,
		"height": 8,
		"deployment": rows
	}


static func _interleaved_map() -> Dictionary:
	var rows: Array[String] = []
	rows.append("11022")
	rows.append("11022")
	rows.append("22011")
	rows.append("11022")
	rows.append("11022")
	return {
		"id": "interleaved",
		"name": GameText.battle_ui("battle_config.interleaved_map.name"),
		"width": 5,
		"height": 5,
		"deployment": rows
	}
