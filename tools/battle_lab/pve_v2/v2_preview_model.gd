extends RefCounted

## PvE v2 静态预览数据模型（worker D）。
##
## 只做纯数据处理：不读场景树、时钟、随机数，不运行模拟、不模拟未来。
## 输入必须是 schema 2 关卡 + 当前准备阵容；输出供 v2_preview_board /
## pve_v2_preview 渲染。契约见 .local/tasks/pve_v2_20261028/API.md §4。
##
## build() 先把 schema 2 的校验（含部署互斥、对角缝、阵容合法性）交给
## v2_level，只有全部通过才构建；任何失败都返回 ok=false 与可读 errors，
## 且绝不修改入参。

const V2Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")

const STEP := 1.0 / 60.0

const STAT_FIELDS := [
	"hp",
	"damage",
	"attack_interval",
	"range",
	"windup",
	"backswing",
	"move_speed",
	"radius",
	"projectile_speed",
	"aoe_radius",
]
const STAT_LABELS := {
	"hp": "生命",
	"damage": "伤害",
	"attack_interval": "攻击间隔",
	"range": "射程",
	"windup": "前摇",
	"backswing": "后摇",
	"move_speed": "移速",
	"radius": "受击半径",
	"projectile_speed": "弹速",
	"aoe_radius": "范围伤害",
}
const STAT_UNITS := {
	"attack_interval": "s",
	"windup": "s",
	"backswing": "s",
	"move_speed": "格/s",
	"projectile_speed": "格/s",
	"aoe_radius": "格",
	"radius": "格",
}
const CLASS_ORDER := ["tank", "warrior", "mage", "archer"]
const CLASS_NAMES := {
	"tank": "坦克",
	"warrior": "战士",
	"mage": "法师",
	"archer": "射手",
}


# --------------------------------------------------------------------------
# 构建
# --------------------------------------------------------------------------

## 构建静态预览：{ok, errors, waves, catalog, class_catalog, rules, map,
## deployment_cells, placements, level}。失败时所有数据为空集合，errors 可读。
static func build(level: Dictionary, placements: Array) -> Dictionary:
	var errors: Array[String] = V2Level.validate(level)
	if not errors.is_empty():
		return _failure(errors)
	if typeof(placements) != TYPE_ARRAY:
		errors.append("阵容必须是数组，实际为 %s" % type_string(typeof(placements)))
		return _failure(errors)
	# 空阵容是合法的"零玩家预览"（编辑器可先看完整敌阵与图鉴）：
	# 跳过 roster 校验，按零图元构建；非空阵容仍走完整校验。
	if not placements.is_empty():
		var roster_errors: Array[String] = V2Level.validate_roster(level, placements)
		if not roster_errors.is_empty():
			errors.append_array(roster_errors)
			return _failure(errors)

	var normalized: Dictionary = V2Level.normalize(level)
	var waves: Array = _build_waves(normalized)
	var catalog: Array = _build_catalog(normalized, waves)
	var class_catalog: Array = _build_class_catalog()
	var rules := _rules(normalized, waves.size())
	var placements_out: Array = _placement_markers(normalized, placements)
	return {
		"ok": true,
		"errors": [],
		"waves": waves,
		"catalog": catalog,
		"class_catalog": class_catalog,
		"rules": rules,
		"map": V2Level.map_for(normalized),
		"deployment_cells": V2Level.deployment_cells(normalized),
		"placements": placements_out,
		"level": normalized,
		"wave_count": waves.size(),
	}


static func _failure(errors: Array[String]) -> Dictionary:
	return {
		"ok": false,
		"errors": errors,
		"waves": [],
		"catalog": [],
		"class_catalog": [],
		"rules": {},
		"map": {},
		"deployment_cells": [],
		"placements": [],
		"level": {},
		"wave_count": 0,
	}


static func _rules(normalized: Dictionary, wave_count: int) -> Dictionary:
	var source: Dictionary = normalized.get("rules", {})
	var timeout := float(source.get("timeout", 120.0))
	return {
		"max_units": int(source.get("max_units", 4)),
		"timeout": timeout,
		"default_seed": int(source.get("default_seed", 0)),
		"total_ticks": maxi(1, int(round(timeout / STEP))),
		"wave_count": wave_count,
	}


## 每波完整敌阵：敌人开波即全部存在，无生成时刻/数量/间隔。
static func _build_waves(normalized: Dictionary) -> Array:
	var waves_out: Array = []
	var raw_waves: Array = normalized.get("waves", [])
	var templates: Dictionary = normalized.get("enemy_templates", {})
	for wave_index in raw_waves.size():
		var wave: Dictionary = raw_waves[wave_index]
		var enemies_out: Array = []
		for enemy in V2Level.wave_enemies(normalized, wave_index):
			var template_id := String(enemy.get("template_id", ""))
			var template: Dictionary = templates.get(template_id, {})
			var display_name := String(template.get("name", ""))
			if display_name.strip_edges().is_empty():
				display_name = template_id
			var class_id := String(enemy.get("class_id", template.get("class_id", "")))
			var stats: Dictionary = V2Level.template_stats(normalized, template_id)
			var cell: Vector2i = enemy.get("cell", Vector2i.ZERO)
			enemies_out.append({
				"unit_id": String(enemy.get("unit_id", "")),
				"template_id": template_id,
				"name": display_name,
				"class_id": class_id,
				"class_name": class_name_of(class_id),
				"cell": cell,
				"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
				"stats": stats,
				"stats_text": stats_text(stats),
				"team": "blue",
			})
		var wave_name := String(wave.get("name", ""))
		if wave_name.strip_edges().is_empty():
			wave_name = String(wave.get("id", ""))
		waves_out.append({
			"index": wave_index,
			"id": String(wave.get("id", "")),
			"name": wave_name,
			"enemies": enemies_out,
			"enemy_count": enemies_out.size(),
		})
	return waves_out


## 图鉴：列出该关全部模板（含未被引用的模板，每波数量为 0），按 id 升序。
static func _build_catalog(normalized: Dictionary, waves: Array) -> Array:
	var templates: Dictionary = normalized.get("enemy_templates", {})
	var counts: Dictionary = {}
	var template_ids: Array = templates.keys()
	template_ids.sort()
	for template_id in template_ids:
		var zeros: Array = []
		zeros.resize(waves.size())
		zeros.fill(0)
		counts[String(template_id)] = zeros
	for wave in waves:
		var wave_index := int(wave.get("index", 0))
		for enemy in wave.get("enemies", []):
			var template_id := String(enemy.get("template_id", ""))
			if not counts.has(template_id):
				continue
			var per_wave: Array = counts[template_id]
			if wave_index >= 0 and wave_index < per_wave.size():
				per_wave[wave_index] = int(per_wave[wave_index]) + 1

	var catalog: Array = []
	for template_id in template_ids:
		var id_text := String(template_id)
		var template: Dictionary = templates[id_text]
		var display_name := String(template.get("name", ""))
		if display_name.strip_edges().is_empty():
			display_name = id_text
		var class_id := String(template.get("class_id", ""))
		var stats: Dictionary = V2Level.template_stats(normalized, id_text)
		var per_wave: Array = counts[id_text]
		var total := 0
		for value in per_wave:
			total += int(value)
		catalog.append({
			"template_id": id_text,
			"id": id_text,
			"name": display_name,
			"description": String(template.get("description", "")),
			"class_id": class_id,
			"class_name": class_name_of(class_id),
			"stats": stats,
			"stats_text": stats_text(stats),
			"per_wave": per_wave,
			"total": total,
		})
	return catalog


## 玩家职业默认数值（四职业，固定展示顺序）。
static func _build_class_catalog() -> Array:
	var definitions: Dictionary = V2Level.default_definitions()
	var output: Array = []
	var seen: Dictionary = {}
	for class_id in CLASS_ORDER:
		if not definitions.has(class_id):
			continue
		seen[class_id] = true
		output.append(_class_entry(class_id, definitions[class_id]))
	var extras: Array = []
	for raw_key in definitions.keys():
		var class_id := String(raw_key)
		if not seen.has(class_id):
			extras.append(class_id)
	extras.sort()
	for class_id in extras:
		output.append(_class_entry(class_id, definitions[class_id]))
	return output


static func _class_entry(class_id: String, raw_stats: Dictionary) -> Dictionary:
	var stats: Dictionary = {}
	for field_name in STAT_FIELDS:
		var value = raw_stats.get(field_name, 0.0)
		stats[field_name] = float(value) if (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) else 0.0
	return {
		"class_id": class_id,
		"class_name": class_name_of(class_id),
		"stats": stats,
		"stats_text": stats_text(stats),
	}


## 当前准备阵容 -> 棋盘标记（cell + position + 阵营），不修改入参。
static func _placement_markers(normalized: Dictionary, placements: Array) -> Array:
	var output: Array = []
	for placement in V2Level.runtime_placements(normalized, placements):
		var position: Vector2 = placement.get("position", Vector2.ZERO)
		var cell := Vector2i(int(floor(position.x)), int(floor(position.y)))
		output.append({
			"id": String(placement.get("id", "")),
			"unit_id": String(placement.get("id", "")),
			"team": "red",
			"class_id": String(placement.get("class_id", "")),
			"class_name": class_name_of(String(placement.get("class_id", ""))),
			"cell": cell,
			"position": position,
		})
	return output


# --------------------------------------------------------------------------
# 显示
# --------------------------------------------------------------------------

static func class_name_of(class_id: String) -> String:
	var label := String(CLASS_NAMES.get(class_id, ""))
	if not label.is_empty():
		return label
	if class_id.is_empty():
		return "?"
	return class_id


## 单行完整数值："生命 100 · 伤害 10 · 攻击间隔 1s · …"。
## 图鉴与选中单位共用，保证两边数字完全一致。
static func stats_text(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for field_name in STAT_FIELDS:
		var label := String(STAT_LABELS.get(field_name, field_name))
		var value := float(stats.get(field_name, 0.0))
		var unit := String(STAT_UNITS.get(field_name, ""))
		parts.append("%s %s%s" % [label, number_text(value), unit])
	return " · ".join(parts)


## 最多 3 位小数并去掉多余的 0；避免浮点尾巴和负零。
static func number_text(value: float) -> String:
	if not is_finite(value):
		return "—"
	if is_zero_approx(value):
		return "0"
	return String.num(value, 3)


## 每波数量："2 / 1"；空波次显示 "0"。
static func per_wave_text(per_wave: Array) -> String:
	if per_wave.is_empty():
		return "—"
	var parts: Array[String] = []
	for value in per_wave:
		parts.append(str(int(value)))
	return " / ".join(parts)
