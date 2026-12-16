extends "res://scripts/battle_core/point_circle/sim.gd"

const PriestBoss := preload("res://scripts/battle_core/pve_v2/priest_boss.gd")
const TankBoss := preload("res://scripts/battle_core/pve_v2/tank_boss.gd")
const Priest := preload("res://scripts/battle_core/pve_v2/priest.gd")
const MageBoss := preload("res://scripts/battle_core/pve_v2/mage_boss.gd")
const WarriorBoss := preload("res://scripts/battle_core/pve_v2/warrior_boss.gd")
const CORE_CONFIG := preload("res://scripts/battle_core/point_circle/config.gd")
const Artillery := preload("res://scripts/battle_core/pve_v2/artillery_boss.gd")
const DEFAULT_RETARGET_INTERVAL := 0.2
## 静态辅助函数里不要依赖继承来的 STEP（静态上下文可移植性更稳），单独存一份同值常量。
const V2_STEP := 1.0 / 60.0


## 静态结构校验：只读 setup，不建地形、不改任何状态。
## v2_run.begin() 用它一次性校验整关每一波（避免跑到中途才发现下一波结构非法）。
static func validate_wave(setup: Dictionary, wave_index: int, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if not (setup is Dictionary) or setup.is_empty():
		errors.append("setup 为空：需要 v2_level.engine_setup() 的成功返回值")
		return errors
	var map_value = setup.get("map", null)
	if not (map_value is Dictionary):
		errors.append("setup.map 必须是字典")
		return errors
	errors.append_array(_validate_map(map_value as Dictionary))
	var classes_value = setup.get("classes", null)
	var classes: Dictionary = classes_value if classes_value is Dictionary else {}
	if classes.is_empty():
		errors.append("setup.classes 必须是非空字典")
	var templates_value = setup.get("templates", null)
	var templates: Dictionary = templates_value if templates_value is Dictionary else {}
	var placements_value = setup.get("placements", null)
	if not (placements_value is Array):
		errors.append("setup.placements 必须是数组")
	var waves_value = setup.get("waves", null)
	if not (waves_value is Array):
		errors.append("setup.waves 必须是数组")
	if not errors.is_empty():
		return errors
	var waves: Array = waves_value as Array
	if waves.is_empty():
		errors.append("setup.waves 不能为空")
		return errors
	if typeof(wave_index) != TYPE_INT:
		errors.append("wave_index 必须是整数")
		return errors
	if wave_index < 0 or wave_index >= waves.size():
		errors.append("wave_index %d 越界（共 %d 波，下标 0 基）" % [wave_index, waves.size()])
		return errors
	if options.has("budget_ticks"):
		var budget_raw = options["budget_ticks"]
		if typeof(budget_raw) != TYPE_INT or int(budget_raw) <= 0:
			errors.append("options.budget_ticks 必须是正整数")
	if options.has("random_seed") and typeof(options["random_seed"]) != TYPE_INT:
		errors.append("options.random_seed 必须是整数")
	if options.has("target_epsilon"):
		var epsilon_raw = options["target_epsilon"]
		if typeof(epsilon_raw) != TYPE_INT and typeof(epsilon_raw) != TYPE_FLOAT:
			errors.append("options.target_epsilon 必须是正有限数")
		elif not is_finite(float(epsilon_raw)) or float(epsilon_raw) <= 0.0:
			errors.append("options.target_epsilon 必须是正有限数")
	if not errors.is_empty():
		return errors

	var map_dict: Dictionary = map_value as Dictionary
	var width := int(map_dict.get("width", 0))
	var height := int(map_dict.get("height", 0))
	var seen_ids: Dictionary = {}
	var placements: Array = placements_value as Array
	if placements.is_empty():
		errors.append("setup.placements 至少需要一个玩家单位")
	for index in placements.size():
		var label := "第 %d 个玩家" % (index + 1)
		var raw_placement = placements[index]
		if not (raw_placement is Dictionary):
			errors.append("%s 必须是字典" % label)
			continue
		var placement: Dictionary = raw_placement as Dictionary
		var unit_id := ""
		if typeof(placement.get("id", null)) != TYPE_STRING or String(placement["id"]).is_empty():
			errors.append("%s 的 id 必须是非空字符串" % label)
		else:
			unit_id = String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append("单位 id 重复：%s" % unit_id)
			seen_ids[unit_id] = true
		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING:
			errors.append("%s 的 class_id 必须是字符串" % label)
		else:
			class_id = String(placement["class_id"])
			if not classes.has(class_id):
				errors.append("%s 的职业 %s 不在 setup.classes 中" % [label, class_id])
		if typeof(placement.get("fixed", false)) != TYPE_BOOL:
			errors.append("%s 的 fixed 必须是布尔值" % label)
		elif placement.get("fixed", false) and class_id not in ["mage", "archer"]:
			errors.append("%s 只有法师或射手可以固定" % label)
		var raw_position = placement.get("position", null)
		if not (raw_position is Vector2):
			errors.append("%s 的 position 必须是 Vector2" % label)
		else:
			var position: Vector2 = raw_position as Vector2
			if not is_finite(position.x) or not is_finite(position.y):
				errors.append("%s 的 position 必须是有限坐标" % label)
			elif (
				position.x < -1e-6
				or position.y < -1e-6
				or position.x > float(width) + 1e-6
				or position.y > float(height) + 1e-6
			):
				errors.append("%s 的中心 (%.3f, %.3f) 超出地图范围" % [label, position.x, position.y])
		if classes.has(class_id):
			if setup.get("expedition", false) and not placement.get("stats") is Dictionary:
				errors.append("%s requires expedition stats" % label)
				continue
			var stats := _runtime_stats(setup, placement.get("stats", {}), class_id, classes, true)
			errors.append_array(_validate_unit_stats(class_id, stats, classes, label))

	var wave = waves[wave_index]
	if not (wave is Dictionary):
		errors.append("第 %d 波必须是字典" % (wave_index + 1))
		return errors
	var wave_dict: Dictionary = wave as Dictionary
	var enemies_value = wave_dict.get("enemies", null)
	if not (enemies_value is Array):
		errors.append("第 %d 波的 enemies 必须是数组" % (wave_index + 1))
		return errors
	var enemies: Array = enemies_value as Array
	if enemies.is_empty():
		errors.append("第 %d 波没有敌人" % (wave_index + 1))
	var seen_cells: Dictionary = {}
	for index in enemies.size():
		var label := "第 %d 波第 %d 个敌人" % [wave_index + 1, index + 1]
		var raw_enemy = enemies[index]
		if not (raw_enemy is Dictionary):
			errors.append("%s 必须是字典" % label)
			continue
		var enemy: Dictionary = raw_enemy as Dictionary
		var unit_id := _enemy_unit_id(enemy)
		if unit_id.is_empty():
			errors.append("%s 的 unit_id 必须是非空字符串" % label)
		elif seen_ids.has(unit_id):
			errors.append("单位 id 重复：%s" % unit_id)
		else:
			seen_ids[unit_id] = true
		var template_id := ""
		if typeof(enemy.get("template_id", null)) != TYPE_STRING or String(enemy["template_id"]).is_empty():
			errors.append("%s 的 template_id 必须是非空字符串" % label)
		else:
			template_id = String(enemy["template_id"])
			if not templates.has(template_id):
				errors.append("%s 的模板 %s 不在 setup.templates 中" % [label, template_id])
		var template: Dictionary = _template_entry(template_id, templates)
		var class_id := _enemy_class_id(enemy, template)
		if not CORE_CONFIG.class_ids().has(class_id):
			errors.append("%s 的职业 %s 非法（只能是 tank/warrior/mage/archer）" % [label, class_id])
		elif classes.has(class_id):
			errors.append_array(_validate_unit_stats(class_id, _runtime_stats(setup, _unit_stats(enemy, template), class_id, classes), classes, label))
		if typeof(enemy.get("fixed", false)) != TYPE_BOOL:
			errors.append("%s 的 fixed 必须是布尔值" % label)
		var cell := _enemy_cell(enemy)
		var cell_key := "%d,%d" % [cell.x, cell.y]
		if seen_cells.has(cell_key):
			errors.append("%s 的格子 (%d, %d) 与同波其它敌人重复" % [label, cell.x + 1, cell.y + 1])
		else:
			seen_cells[cell_key] = true
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			errors.append(
				"%s 的格子超出地图范围（从1开始：(%d, %d)）" % [label, cell.x + 1, cell.y + 1]
			)
		var raw_position = enemy.get("position", null)
		if raw_position is Vector2:
			var position: Vector2 = raw_position as Vector2
			if not is_finite(position.x) or not is_finite(position.y):
				errors.append("%s 的 position 必须是有限坐标" % label)
			elif Vector2i(int(floor(position.x)), int(floor(position.y))) != cell:
				errors.append(
					"%s 的 position 与 cell (%d, %d) 不一致" % [label, cell.x + 1, cell.y + 1]
				)
		elif not (enemy.get("cell", null) is Vector2i) and not _is_cell_pair(enemy.get("cell", null)):
			errors.append("%s 缺少可解析的 position 或 cell" % label)
	return errors


static func _runtime_stats(setup: Dictionary, raw: Variant, class_id: String, classes: Dictionary, player := false) -> Dictionary:
	if not setup.get("expedition", false):
		return {} if player else raw
	var stats: Dictionary = raw.duplicate()
	var base: Dictionary = classes[class_id]
	var interval := float(stats.get("attack_interval", base.attack_interval))
	if interval > 0.0:
		stats["attack_interval"] = maxf(interval, float(base.windup) + float(base.backswing))
	return stats


static func _merged_stats(class_id: String, stats: Dictionary, classes: Dictionary) -> Dictionary:
	var merged: Dictionary = {}
	var class_value = classes.get(class_id, null)
	if class_value is Dictionary:
		merged = (class_value as Dictionary).duplicate(true)
	for key in stats.keys():
		merged[key] = stats[key]
	if stats.get("hurt_shape") == "rect" and not stats.has("hurt_radius"):
		merged.erase("hurt_radius")
	return merged


## 敌人模板既接受 {class_id, stats:{...}} 形态，也接受"直接 point 数值"形态。
static func _template_entry(template_id: String, templates: Dictionary) -> Dictionary:
	var raw = templates.get(template_id, null)
	if raw is Dictionary:
		return raw as Dictionary
	return {}


static func _unit_stats(enemy: Dictionary, template: Dictionary) -> Dictionary:
	var raw_stats = enemy.get("stats", null)
	if raw_stats is Dictionary:
		return raw_stats as Dictionary
	var template_stats = template.get("stats", null)
	if template_stats is Dictionary:
		return template_stats as Dictionary
	var direct := template.duplicate(true)
	direct.erase("class_id")
	direct.erase("name")
	direct.erase("description")
	return direct


static func _enemy_class_id(enemy: Dictionary, template: Dictionary) -> String:
	if typeof(enemy.get("class_id", null)) == TYPE_STRING:
		return String(enemy["class_id"])
	if typeof(template.get("class_id", null)) == TYPE_STRING:
		return String(template["class_id"])
	return ""


static func _enemy_unit_id(enemy: Dictionary) -> String:
	if typeof(enemy.get("unit_id", null)) == TYPE_STRING and not String(enemy["unit_id"]).is_empty():
		return String(enemy["unit_id"])
	if typeof(enemy.get("id", null)) == TYPE_STRING and not String(enemy["id"]).is_empty():
		return String(enemy["id"])
	return ""


static func _enemy_cell(enemy: Dictionary) -> Vector2i:
	var raw_cell = enemy.get("cell", null)
	if raw_cell is Vector2i:
		return raw_cell as Vector2i
	if _is_cell_pair(raw_cell):
		var pair: Array = raw_cell as Array
		return Vector2i(int(pair[0]), int(pair[1]))
	var raw_position = enemy.get("position", null)
	if raw_position is Vector2:
		var position: Vector2 = raw_position as Vector2
		return Vector2i(int(floor(position.x)), int(floor(position.y)))
	return Vector2i(-1, -1)


static func _enemy_position(enemy: Dictionary) -> Vector2:
	var raw_position = enemy.get("position", null)
	if raw_position is Vector2:
		return raw_position as Vector2
	var cell := _enemy_cell(enemy)
	return Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)


static func _is_cell_pair(raw: Variant) -> bool:
	if not (raw is Array):
		return false
	var pair: Array = raw as Array
	if pair.size() != 2:
		return false
	return (
		(typeof(pair[0]) == TYPE_INT or typeof(pair[0]) == TYPE_FLOAT)
		and (typeof(pair[1]) == TYPE_INT or typeof(pair[1]) == TYPE_FLOAT)
	)


static func _default_budget(setup: Dictionary) -> int:
	var rules_value = setup.get("rules", null)
	if not (rules_value is Dictionary):
		return 7200
	var rules: Dictionary = rules_value as Dictionary
	if rules.has("total_ticks"):
		var raw = rules["total_ticks"]
		if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
			return maxi(1, int(raw))
	if rules.has("timeout"):
		var timeout_raw = rules["timeout"]
		if typeof(timeout_raw) == TYPE_INT or typeof(timeout_raw) == TYPE_FLOAT:
			return maxi(1, int(round(float(timeout_raw) / V2_STEP)))
	return 7200


static func _validate_map(map_data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var width_raw = map_data.get("width", null)
	var height_raw = map_data.get("height", null)
	if typeof(width_raw) != TYPE_INT or typeof(height_raw) != TYPE_INT:
		errors.append("setup.map 的 width/height 必须是整数")
		return errors
	var width := int(width_raw)
	var height := int(height_raw)
	if width <= 0 or height <= 0:
		errors.append("setup.map 的 width/height 必须为正整数")
		return errors
	var deployment_value = map_data.get("deployment", null)
	if not (deployment_value is Array):
		errors.append("setup.map.deployment 必须是字符串数组")
	else:
		var rows: Array = deployment_value as Array
		if rows.size() != height:
			errors.append("setup.map.deployment 行数与 height 不一致")
		for row_index in rows.size():
			if typeof(rows[row_index]) != TYPE_STRING:
				errors.append("setup.map.deployment 第 %d 行必须是字符串" % (row_index + 1))
				continue
			if String(rows[row_index]).length() != width:
				errors.append("setup.map.deployment 第 %d 行长度与 width 不一致" % (row_index + 1))
	if map_data.has("terrain"):
		var terrain_value = map_data["terrain"]
		if not (terrain_value is Array):
			errors.append("setup.map.terrain 必须是字符串数组")
		else:
			var terrain_rows: Array = terrain_value as Array
			if terrain_rows.size() != height:
				errors.append("setup.map.terrain 行数与 height 不一致")
			for row_index in terrain_rows.size():
				if typeof(terrain_rows[row_index]) != TYPE_STRING:
					errors.append("setup.map.terrain 第 %d 行必须是字符串" % (row_index + 1))
					continue
				if String(terrain_rows[row_index]).length() != width:
					errors.append("setup.map.terrain 第 %d 行长度与 width 不一致" % (row_index + 1))
	return errors


## 复用最新核心的职业校验（含 body_size 与近战/远程形态规则），只加标签。
static func _validate_unit_stats(
	class_id: String, stats: Dictionary, classes: Dictionary, label: String
) -> Array[String]:
	var errors: Array[String] = []
	var merged := _merged_stats(class_id, stats, classes)
	var body_value = merged.get("body_size", null)
	if not (body_value is Vector2):
		errors.append("%s 的属性缺少 body_size（Vector2）" % label)
		return errors
	var body: Vector2 = body_value as Vector2
	if not is_finite(body.x) or not is_finite(body.y) or body.x <= 0.0 or body.y <= 0.0:
		errors.append("%s 的 body_size 必须是正有限向量" % label)
		return errors
	var core_errors: Array[String] = CORE_CONFIG.validate_class_definition(class_id, merged)
	for raw_error in core_errors:
		errors.append("%s：%s" % [label, String(raw_error)])
	return errors


static func _empty_probe(unit_id: String) -> Dictionary:
	return {
		"unit_id": unit_id,
		"team": "",
		"target_id": "",
		"attackable": false,
		"in_range": false,
		"edge_distance": INF,
		"route": {"reachable": false, "distance": INF, "path": []},
		"reason": "no_target",
		"range": 0.0,
		"hurt_radius": 0.0,
		"position": Vector2.ZERO,
		"target_position": Vector2.ZERO,
		"path": [],
	}



# ---------------------------------------------------------------------------
# 稳定自然键（"先数字后字符串"）：p2 在 p10 前；任何遍历/平局都不依赖字典顺序。
# ---------------------------------------------------------------------------

static func _natural_less(a: String, b: String) -> bool:
	if a == b:
		return false
	var parts_a := _natural_parts(a)
	var parts_b := _natural_parts(b)
	if int(parts_a[0]) != int(parts_b[0]):
		return int(parts_a[0]) < int(parts_b[0])
	if String(parts_a[1]) != String(parts_b[1]):
		return String(parts_a[1]) < String(parts_b[1])
	if String(parts_a[2]) != String(parts_b[2]):
		return String(parts_a[2]) < String(parts_b[2])
	return a < b


## [number:int, prefix:String, rest:String]；无数字段时 number = -1。
static func _natural_parts(unit_id: String) -> Array:
	var start := -1
	var length := unit_id.length()
	for index in length:
		var code := unit_id.unicode_at(index)
		if code >= 48 and code <= 57:
			start = index
			break
	if start < 0:
		return [-1, unit_id, ""]
	var end := start
	while end < length:
		var code := unit_id.unicode_at(end)
		if code < 48 or code > 57:
			break
		end += 1
	return [
		int(unit_id.substr(start, end - start)),
		unit_id.substr(0, start),
		unit_id.substr(end),
	]


## 逐元素比较复合键（数值按数值、字符串按字符串）；完全相等才看下一个元素。
static func _key_less(a: Array, b: Array) -> bool:
	for index in mini(a.size(), b.size()):
		var left = a[index]
		var right = b[index]
		if typeof(left) == TYPE_INT and typeof(right) == TYPE_INT:
			if int(left) != int(right):
				return int(left) < int(right)
		elif _is_number(left) and _is_number(right):
			if float(left) != float(right):
				return float(left) < float(right)
		else:
			var left_text := String(left)
			var right_text := String(right)
			if left_text != right_text:
				return left_text < right_text
	return a.size() < b.size()


static func _is_number(raw: Variant) -> bool:
	return typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT
