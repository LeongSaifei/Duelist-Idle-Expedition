extends RefCounted

## PvE 关卡情报预览的纯数据模型（P1）。
## 只做静态数据处理：不读取场景树、时钟、随机数，也不运行 battle_sim/pve_sim。
## 调用方必须传入合法 level；模型内部先做 normalize 副本，保证不修改入参。
## 接口与语义见 docs/PVE_PREVIEW_CONTRACT.md（固定接口不可私改）。
## 时间量化与模拟层一致：STEP=1/60，tick=ceil(seconds/STEP-1e-6)。

const BATTLE_CONFIG := preload("res://tools/battle_lab/pve/compat_config.gd")

const STEP := 1.0 / 60.0
## 与 pve_level/_spawn_last_tick 相同的容差。
const TICK_EPSILON := 1e-6
## tick 量化饱和值；只用于挡住畸形超大秒数，合法关卡远小于它。
const MAX_QUANTIZED_TICKS := 1 << 40
## 亮度窗口：max(0, 1 - |t - event_time| / 0.10)，多事件取最大。
const BRIGHTNESS_WINDOW := 0.10
const MAX_SAFE_INT := 9007199254740991
## 显示时间的安全上界（约 3 万年），避免畸形秒数在 x1000 后转 int 溢出。
const MAX_FORMAT_SECONDS := 1.0e12

const SCHEMA_VERSION := 1
const LEGACY_WAVE_ID := ""
const LEGACY_WAVE_NAME := "整关时间表"

const DEFAULT_MAX_UNITS := 4
const DEFAULT_TIMEOUT := 120.0
const DEFAULT_REVIVES := 2
const DEFAULT_REVIVE_DELAY := 5.0
const DEFAULT_SEED := 0


# --------------------------------------------------------------------------
# 构建
# --------------------------------------------------------------------------

## 返回 {level, wave_mode, waves, catalog}；level 是补全默认值的内部副本。
## waves 存在时每波时间都从 0 开始，spawns[].wave 决定归属；缺省 waves 时整关单时间轴，
## spawns[].wave 只是旧注释，完全忽略。
static func build(level: Dictionary) -> Dictionary:
	var normalized := _normalize(level)
	var wave_mode: bool = normalized.has("waves")
	var waves: Array = []
	if wave_mode:
		var wave_sources: Array = normalized["waves"]
		var index_by_id := {}
		for index in wave_sources.size():
			index_by_id[String(wave_sources[index]["id"])] = index
		var spawns_by_wave: Array = []
		spawns_by_wave.resize(wave_sources.size())
		for index in wave_sources.size():
			spawns_by_wave[index] = []
		var spawns: Array = normalized["spawns"]
		for spawn in spawns:
			var wave_id := String(spawn.get("wave", ""))
			if not index_by_id.has(wave_id):
				continue
			var bucket: Array = spawns_by_wave[int(index_by_id[wave_id])]
			bucket.append(spawn)
		for index in wave_sources.size():
			var wave_source: Dictionary = wave_sources[index]
			waves.append(_build_wave(
				String(wave_source["id"]),
				String(wave_source.get("name", "")),
				float(wave_source.get("wait_after_clear", 0.0)),
				index < wave_sources.size() - 1,
				spawns_by_wave[index]
			))
	else:
		var legacy_spawns: Array = []
		for spawn in normalized["spawns"]:
			legacy_spawns.append(spawn)
		waves.append(_build_wave(
			LEGACY_WAVE_ID,
			LEGACY_WAVE_NAME,
			0.0,
			false,
			legacy_spawns
		))
	var catalog := _build_catalog(normalized, waves)
	return {
		"level": normalized,
		"wave_mode": wave_mode,
		"waves": waves,
		"catalog": catalog
	}


## 单波：按格子聚合点（y,x 升序编号 A..Z,AA..），同 tick+点+template 的数量合并。
## 点事件与波事件共享同一字典引用；events 已按 tick,point_id,template_id 排序。
static func _build_wave(
	wave_id: String,
	wave_name: String,
	wait_after_clear: float,
	has_next: bool,
	spawns: Array
) -> Dictionary:
	var counts_by_cell := {}
	var cells: Array = []
	for spawn in spawns:
		var cell := _spawn_cell(spawn)
		if not counts_by_cell.has(cell):
			counts_by_cell[cell] = 0
			cells.append(cell)
		counts_by_cell[cell] = int(counts_by_cell[cell]) + int(spawn.get("count", 1))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)

	var point_ids := {}
	var points: Array = []
	for index in cells.size():
		var cell: Vector2i = cells[index]
		var point_id := _point_label(index)
		point_ids[cell] = point_id
		points.append({
			"id": point_id,
			"cell": cell,
			"total": int(counts_by_cell[cell]),
			"events": []
		})

	# tick -> point_id -> template_id -> 数量（仅波内聚合，波与波之间互不影响）。
	var merged := {}
	for spawn in spawns:
		var cell := _spawn_cell(spawn)
		var point_id := String(point_ids[cell])
		var template_id := String(spawn.get("template_id", ""))
		var start_time := float(spawn.get("time", 0.0))
		var interval := float(spawn.get("interval", 0.0))
		var count := int(spawn.get("count", 1))
		for instance_index in count:
			var tick := _quantize_tick(start_time + float(instance_index) * interval)
			if not merged.has(tick):
				merged[tick] = {}
			var by_point: Dictionary = merged[tick]
			if not by_point.has(point_id):
				by_point[point_id] = {}
			var by_template: Dictionary = by_point[point_id]
			by_template[template_id] = int(by_template.get(template_id, 0)) + 1

	var point_by_id := {}
	for point in points:
		point_by_id[String(point["id"])] = point

	var events: Array = []
	var end_tick := 0
	var ticks: Array = merged.keys()
	ticks.sort()
	for tick_value in ticks:
		var tick := int(tick_value)
		var by_point: Dictionary = merged[tick]
		var point_keys: Array = by_point.keys()
		point_keys.sort()
		for point_key in point_keys:
			var point_id := String(point_key)
			var by_template: Dictionary = by_point[point_id]
			var template_keys: Array = by_template.keys()
			template_keys.sort()
			for template_key in template_keys:
				var template_id := String(template_key)
				var event := {
					"tick": tick,
					"time": float(tick) * STEP,
					"point_id": point_id,
					"template_id": template_id,
					"count": int(by_template[template_id])
				}
				events.append(event)
				var point_record: Dictionary = point_by_id[point_id]
				var point_events: Array = point_record["events"]
				point_events.append(event)
		end_tick = tick
	return {
		"id": wave_id,
		"name": wave_name,
		"wait_after_clear": wait_after_clear,
		"has_next": has_next,
		"end_tick": end_tick,
		"points": points,
		"events": events
	}


## 图鉴只列全关实际引用到的模板，按 id 升序；每项含完整 10 项 stats 与各波次数。
static func _build_catalog(normalized: Dictionary, waves: Array) -> Array:
	var templates: Dictionary = normalized["enemy_templates"]
	var counts := {}
	var totals := {}
	var spawns: Array = normalized["spawns"]
	if normalized.has("waves"):
		var wave_sources: Array = normalized["waves"]
		var index_by_id := {}
		for index in wave_sources.size():
			index_by_id[String(wave_sources[index]["id"])] = index
		for spawn in spawns:
			var template_id := String(spawn.get("template_id", ""))
			var wave_id := String(spawn.get("wave", ""))
			if not templates.has(template_id) or not index_by_id.has(wave_id):
				continue
			_add_catalog_count(
				counts,
				totals,
				template_id,
				int(index_by_id[wave_id]),
				waves.size(),
				int(spawn.get("count", 1))
			)
	else:
		for spawn in spawns:
			var template_id := String(spawn.get("template_id", ""))
			if not templates.has(template_id):
				continue
			_add_catalog_count(counts, totals, template_id, 0, waves.size(), int(spawn.get("count", 1)))

	var catalog_ids: Array = counts.keys()
	catalog_ids.sort()
	var catalog: Array = []
	for key in catalog_ids:
		var template_id := String(key)
		var template: Dictionary = templates[template_id]
		var display_name := String(template.get("name", ""))
		if display_name.strip_edges().is_empty():
			display_name = template_id
		var stats := {}
		var raw_stats = template.get("stats", null)
		if typeof(raw_stats) == TYPE_DICTIONARY:
			var stats_source: Dictionary = raw_stats
			for field in BATTLE_CONFIG.class_fields():
				var field_name := String(field)
				stats[field_name] = _float_value(stats_source.get(field_name, null), 0.0)
		var wave_counts: Array = counts[template_id]
		catalog.append({
			"id": template_id,
			"name": display_name,
			"description": String(template.get("description", "")),
			"class_id": String(template.get("class_id", "")),
			"stats": stats,
			"total": int(totals[template_id]),
			"wave_counts": wave_counts.duplicate()
		})
	return catalog


static func _add_catalog_count(
	counts: Dictionary,
	totals: Dictionary,
	template_id: String,
	wave_index: int,
	wave_count: int,
	amount: int
) -> void:
	if not counts.has(template_id):
		var wave_counts: Array = []
		wave_counts.resize(wave_count)
		wave_counts.fill(0)
		counts[template_id] = wave_counts
		totals[template_id] = 0
	if wave_index >= 0 and wave_index < wave_count:
		var wave_counts: Array = counts[template_id]
		wave_counts[wave_index] = int(wave_counts[wave_index]) + amount
	totals[template_id] = int(totals[template_id]) + amount


# --------------------------------------------------------------------------
# 游标与显示
# --------------------------------------------------------------------------

## generated 按当前 tick（含）统计已生成实例；brightness 只看连续 time，不含累计状态。
## 同一函数正拖、倒拖、暂停都返回相同结果。
static func point_state(point: Dictionary, time: float) -> Dictionary:
	var total := int(point.get("total", 0))
	var cursor := time
	if not is_finite(cursor):
		cursor = 0.0
	var current_tick := MAX_QUANTIZED_TICKS
	if cursor < 0.0:
		current_tick = -1
	elif cursor < float(MAX_QUANTIZED_TICKS) * STEP:
		current_tick = int(floor(cursor / STEP + TICK_EPSILON))
	var generated := 0
	var brightness := 0.0
	var events: Array = _array_value(point.get("events", null))
	for event in events:
		var event_data: Dictionary = _dictionary_value(event)
		if int(event_data.get("tick", 0)) <= current_tick:
			generated += int(event_data.get("count", 0))
		var strength := 1.0 - absf(cursor - _event_time(event_data)) / BRIGHTNESS_WINDOW
		if strength > brightness:
			brightness = strength
	if brightness < 0.0:
		brightness = 0.0
	elif brightness > 1.0:
		brightness = 1.0
	if generated > total:
		generated = total
	return {
		"generated": generated,
		"total": total,
		"complete": generated >= total,
		"brightness": brightness
	}


## "00:03.017"：分钟至少两位、可超过 59；毫秒四舍五入，避免 tick*STEP 截断显示。
static func format_time(time: float) -> String:
	var seconds := 0.0
	if is_finite(time):
		seconds = minf(absf(time), MAX_FORMAT_SECONDS)
	var total_ms := int(roundf(seconds * 1000.0))
	var minutes := int(total_ms / 60000.0)
	var seconds_part := int((total_ms % 60000) / 1000.0)
	var millis := total_ms % 1000
	var prefix := "-" if time < 0.0 and total_ms > 0 else ""
	return prefix + "%02d:%02d.%03d" % [minutes, seconds_part, millis]


static func _event_time(event: Dictionary) -> float:
	var value = event.get("time", null)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		var number := float(value)
		if is_finite(number):
			return number
	return float(int(event.get("tick", 0))) * STEP


# --------------------------------------------------------------------------
# 规范化（独立副本；与 pve_level.normalize 的公开形状一致，不依赖其结果）
# --------------------------------------------------------------------------

static func _normalize(level: Dictionary) -> Dictionary:
	var map_source := _dictionary_value(level.get("map", null))
	var rules_source := _dictionary_value(level.get("rules", null))

	var deployment: Array = []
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

	var templates := {}
	var raw_templates = level.get("enemy_templates", null)
	if typeof(raw_templates) == TYPE_DICTIONARY:
		var templates_source: Dictionary = raw_templates
		for key in templates_source.keys():
			var template_id := String(key)
			var template_source := _dictionary_value(templates_source[key])
			if template_source.is_empty():
				continue
			var stats := {}
			var raw_stats = template_source.get("stats", null)
			if typeof(raw_stats) == TYPE_DICTIONARY:
				var stats_source: Dictionary = raw_stats
				for field in BATTLE_CONFIG.class_fields():
					var field_name := String(field)
					stats[field_name] = _float_value(stats_source.get(field_name, null), 0.0)
			var template_output := {
				"class_id": String(template_source.get("class_id", "")),
				"stats": stats
			}
			# 可选的新字段：只保留调用方实际提供的，不凭空注入，旧文件往返不变。
			if template_source.has("name"):
				template_output["name"] = String(template_source.get("name", ""))
			if template_source.has("description"):
				template_output["description"] = String(template_source.get("description", ""))
			templates[template_id] = template_output

	var spawns: Array = []
	var raw_spawns = level.get("spawns", null)
	if typeof(raw_spawns) == TYPE_ARRAY:
		for raw_spawn in raw_spawns:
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
				spawn_output["wave"] = String(spawn_source.get("wave", ""))
			spawns.append(spawn_output)

	var map_output := {
		"width": _int_value(map_source.get("width", null), 0),
		"height": _int_value(map_source.get("height", null), 0),
		"deployment": deployment
	}
	# 地形可选：旧关卡没有 terrain 时绝不注入全地面图，保证 map 副本与旧文件一致。
	var terrain_output: Array[String] = []
	var has_terrain := map_source.has("terrain")
	if has_terrain:
		var raw_terrain = map_source.get("terrain", null)
		if typeof(raw_terrain) == TYPE_ARRAY:
			for raw_row in raw_terrain:
				if typeof(raw_row) == TYPE_STRING:
					terrain_output.append(String(raw_row))
		map_output["terrain"] = terrain_output

	var normalized := {
		"schema_version": SCHEMA_VERSION,
		"id": String(level.get("id", "")),
		"name": String(level.get("name", "")),
		"map": map_output,
		"rules": rules,
		"enemy_templates": templates,
		"spawns": spawns
	}
	if level.has("description"):
		normalized["description"] = String(level.get("description", ""))
	if level.has("waves"):
		var raw_waves = level.get("waves", null)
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
# 工具
# --------------------------------------------------------------------------

## 秒 -> tick；与 pve_level/_spawn_last_tick 一致。
static func _quantize_tick(seconds: float) -> int:
	if not is_finite(seconds):
		return MAX_QUANTIZED_TICKS
	if seconds <= 0.0:
		return 0
	if seconds >= float(MAX_QUANTIZED_TICKS) / 60.0:
		return MAX_QUANTIZED_TICKS
	return int(ceil(seconds / STEP - TICK_EPSILON))


static func _point_label(index: int) -> String:
	var label := ""
	var value := index
	while value >= 0:
		label = String.chr(65 + value % 26) + label
		value = value / 26 - 1
	return label


static func _spawn_cell(spawn: Dictionary) -> Vector2i:
	var cell_values := _array_value(spawn.get("cell", null))
	if cell_values.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(cell_values[0]), int(cell_values[1]))


static func _int_value(value: Variant, fallback: int) -> int:
	var value_type := typeof(value)
	if value_type == TYPE_INT:
		var int_value := int(value)
		if int_value > MAX_SAFE_INT or int_value < -MAX_SAFE_INT:
			return fallback
		return int_value
	if value_type != TYPE_FLOAT:
		return fallback
	var number := float(value)
	if not is_finite(number):
		return fallback
	if number != floor(number):
		return fallback
	if absf(number) >= float(MAX_SAFE_INT + 1):
		return fallback
	return int(number)


static func _float_value(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type != TYPE_INT and value_type != TYPE_FLOAT:
		return fallback
	var number := float(value)
	if not is_finite(number):
		return fallback
	return number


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
