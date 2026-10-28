extends SceneTree

## F_TESTS 独立规则测试：PvE 迁移后的公开 Level / PveSim 契约。
##
## 运行（root 统一执行，headless）：
##   godot --headless --path . --script tools/battle_lab/pve/tests/test_pve_rules.gd -- --out=user://pve_rules_report.json
##
## 只使用公开 API：Level.validate/normalize/default_level、PveSim.start_level/step/
## snapshot/drain_events/get_status/get_result。夹具全是 3x3/4x3/5x5 小地图，
## 数值显式覆盖，不以旧职业平衡数值作为 golden（仅保留未提交调整基线
## tank7 / warrior24 hp160 / mage12 / archer15）。

const LEVEL_PATH := "res://tools/battle_lab/pve/pve_level.gd"
const SIM_PATH := "res://tools/battle_lab/pve/pve_sim.gd"
const COMPAT_PATH := "res://tools/battle_lab/pve/compat_config.gd"
const MAP_LEGALITY_PATH := "res://tools/battle_lab/scripts/map_legality.gd"
const DEFAULT_OUT := "user://pve_rules_report.json"
const DEADLINE_MS := 30000
const STEP := 1.0 / 60.0

var _level: Script = null
var _sim_script: Script = null
var _compat: Script = null
var _checks: Array = []
var _start_ms := 0
var _deadline_ms := 0
var _out_path := DEFAULT_OUT
var _load_error := ""


func _initialize() -> void:
	_start_ms = Time.get_ticks_msec()
	_deadline_ms = _start_ms + DEADLINE_MS
	for arg in OS.get_cmdline_user_args():
		var text: String = String(arg)
		if text.begins_with("--out="):
			var candidate: String = text.substr(6).strip_edges()
			if not candidate.is_empty():
				_out_path = candidate
	create_timer(35.0).timeout.connect(_on_watchdog)
	call_deferred("_run")


func _on_watchdog() -> void:
	push_error("PvE 规则测试超过 35 秒未结束")
	quit(1)


func _run() -> void:
	if not _setup():
		_check("smoke_api", false, _load_error)
		_finish()
		return
	_check_defaults()
	_check_io_precision()
	_check_spawn_schedule()
	_check_waves()
	_check_revive()
	_check_mutual_annihilation()
	_check_cutoff()
	_check_posthumous_projectile()
	_check_victory_tail()
	_check_determinism_and_failed_start()
	_check_wall_navigation()
	_check_diagonal_seam()
	_finish()


# ---------------------------------------------------------------------------
# 加载与基础工具
# ---------------------------------------------------------------------------

func _load_script(path: String) -> Script:
	if not ResourceLoader.exists(path):
		return null
	var value = load(path)
	if value is Script:
		return value
	return null


func _setup() -> bool:
	_compat = _load_script(COMPAT_PATH)
	if _compat == null:
		_load_error = "无法加载 " + COMPAT_PATH + "（compat 数据层尚未交付）"
		return false
	_level = _load_script(LEVEL_PATH)
	if _level == null:
		_load_error = "无法加载 " + LEVEL_PATH
		return false
	_sim_script = _load_script(SIM_PATH)
	if _sim_script == null:
		_load_error = "无法加载 " + SIM_PATH
		return false
	return true


func _check(name: String, ok: bool, detail: String = "") -> void:
	_checks.append({"name": name, "ok": ok, "detail": detail})
	print("%s %s :: %s" % ["PASS" if ok else "FAIL", name, detail])


func _join(values: Array) -> String:
	var text := ""
	for value in values:
		if not text.is_empty():
			text += " | "
		text += String(value)
	return text


func _num_close(a: float, b: float, tolerance: float = 1e-6) -> bool:
	return is_finite(a) and is_finite(b) and absf(a - b) <= tolerance


func _fingerprint(value: Variant) -> String:
	return JSON.stringify(_canonical(value), "", true, true)


func _canonical(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var source: Dictionary = value
			var normalized: Dictionary = {}
			for key in source.keys():
				normalized[String(key)] = _canonical(source[key])
			return normalized
		TYPE_ARRAY:
			var source_array: Array = value
			var normalized_array: Array = []
			for item in source_array:
				normalized_array.append(_canonical(item))
			return normalized_array
		TYPE_VECTOR2:
			var vector: Vector2 = value
			return [vector.x, vector.y]
		TYPE_VECTOR2I:
			var cell: Vector2i = value
			return [cell.x, cell.y]
		_:
			return value


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# ---------------------------------------------------------------------------
# 夹具
# ---------------------------------------------------------------------------

func _stats(class_id: String, overrides: Dictionary) -> Dictionary:
	var all_value = _compat.classes()
	var stats: Dictionary = {}
	if typeof(all_value) == TYPE_DICTIONARY:
		var all_classes: Dictionary = all_value
		if all_classes.has(class_id) and typeof(all_classes[class_id]) == TYPE_DICTIONARY:
			var raw: Dictionary = all_classes[class_id]
			stats = raw.duplicate(true)
	stats.merge(overrides, true)
	return stats


func _defs(class_id: String, overrides: Dictionary) -> Dictionary:
	var all_value = _compat.classes()
	var defs: Dictionary = {}
	if typeof(all_value) == TYPE_DICTIONARY:
		var all_classes: Dictionary = all_value
		defs = all_classes.duplicate(true)
	defs[class_id] = _stats(class_id, overrides)
	return defs


func _template(class_id: String, overrides: Dictionary) -> Dictionary:
	return {"class_id": class_id, "stats": _stats(class_id, overrides)}


func _rules(timeout: float, revives: int = 0, revive_delay: float = 0.0, seed_value: int = 0) -> Dictionary:
	return {
		"max_units": 4,
		"timeout": timeout,
		"revives": revives,
		"revive_delay": revive_delay,
		"default_seed": seed_value,
	}


func _make_level(
	width: int,
	height: int,
	deployment: Array,
	terrain: Array,
	rules: Dictionary,
	templates: Dictionary,
	spawns: Array,
	waves: Array = []
) -> Dictionary:
	var map_data: Dictionary = {
		"width": width,
		"height": height,
		"deployment": deployment,
	}
	if not terrain.is_empty():
		map_data["terrain"] = terrain
	var level: Dictionary = {
		"schema_version": 1,
		"id": "f_rules",
		"name": "F 规则夹具",
		"map": map_data,
		"rules": rules,
		"enemy_templates": templates,
		"spawns": spawns,
	}
	if not waves.is_empty():
		level["waves"] = waves
	return level


func _roster(class_id: String, cell: Vector2i) -> Array:
	return [{
		"id": "p1",
		"team": "red",
		"class_id": class_id,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
	}]


func _spawn(spawn_id: String, time_value: float, template_id: String, cell: Vector2i, count: int = 1, interval: float = 0.0, wave_id: String = "") -> Dictionary:
	var record: Dictionary = {
		"id": spawn_id,
		"time": time_value,
		"template_id": template_id,
		"cell": [cell.x, cell.y],
		"count": count,
		"interval": interval,
	}
	if not wave_id.is_empty():
		record["wave"] = wave_id
	return record


func _start(label: String, level: Dictionary, roster: Array, definitions: Dictionary) -> Variant:
	var sim = _sim_script.new()
	var errors: Array = sim.start_level(level, roster, definitions)
	_check("start:" + label, errors.is_empty(), _join(errors))
	return sim


func _player_of(snapshot: Dictionary, unit_id: String) -> Dictionary:
	var players: Array = snapshot.get("players", [])
	for raw in players:
		if raw is Dictionary:
			var player: Dictionary = raw
			if String(player.get("id", "")) == unit_id:
				return player
	return {}


func _count_events(events: Array, event_type: String) -> int:
	var count := 0
	for raw in events:
		if raw is Dictionary:
			var event: Dictionary = raw
			if String(event.get("type", "")) == event_type:
				count += 1
	return count


# ---------------------------------------------------------------------------
# 最新默认数值（未提交职业调整基线）
# ---------------------------------------------------------------------------

func _check_defaults() -> void:
	var classes_value = _compat.classes()
	if typeof(classes_value) != TYPE_DICTIONARY:
		_check("compat:classes", false, "classes() 未返回字典")
		return
	var classes: Dictionary = classes_value
	var tank: Dictionary = classes.get("tank", {})
	var warrior: Dictionary = classes.get("warrior", {})
	var mage: Dictionary = classes.get("mage", {})
	var archer: Dictionary = classes.get("archer", {})
	_check("compat:baseline_tank_damage", _num_close(float(tank.get("damage", 0.0)), 7.0), str(tank.get("damage", null)))
	_check("compat:baseline_warrior_damage", _num_close(float(warrior.get("damage", 0.0)), 24.0), str(warrior.get("damage", null)))
	_check("compat:baseline_warrior_hp", _num_close(float(warrior.get("hp", 0.0)), 160.0), str(warrior.get("hp", null)))
	_check("compat:baseline_mage_damage", _num_close(float(mage.get("damage", 0.0)), 12.0), str(mage.get("damage", null)))
	_check("compat:baseline_archer_damage", _num_close(float(archer.get("damage", 0.0)), 15.0), str(archer.get("damage", null)))

	var ids_value = _compat.class_ids()
	var ids: Array = ids_value if ids_value is Array else []
	var expected_ids: Array = ["tank", "warrior", "mage", "archer"]
	var ids_ok := ids.size() == expected_ids.size()
	if ids_ok:
		for index in range(expected_ids.size()):
			if String(ids[index]) != String(expected_ids[index]):
				ids_ok = false
	_check("compat:class_ids", ids_ok, _join(ids))

	var fields_value = _compat.class_fields()
	var fields: Array = fields_value if fields_value is Array else []
	_check("compat:ten_scalar_fields", fields.size() == 10 and fields.has("radius") and not fields.has("body_size"), _join(fields))

	var point_value = _compat.to_point_classes(classes)
	if typeof(point_value) != TYPE_DICTIONARY:
		_check("compat:to_point_classes", false, "to_point_classes() 未返回字典")
		return
	var point_classes: Dictionary = point_value
	var point_warrior: Dictionary = point_classes.get("warrior", {})
	var body_value = point_warrior.get("body_size", null)
	var body_ok := false
	if typeof(body_value) == TYPE_VECTOR2:
		var body: Vector2 = body_value
		body_ok = _num_close(body.x, 0.6) and _num_close(body.y, 0.6)
	_check(
		"compat:warrior_point_geometry",
		body_ok and _num_close(float(point_warrior.get("hurt_radius", 0.0)), 0.3) and _num_close(float(point_warrior.get("range", 0.0)), 0.3),
		"body=%s hurt=%s range=%s" % [str(body_value), str(point_warrior.get("hurt_radius", null)), str(point_warrior.get("range", null))]
	)

	var default_value = _level.default_level()
	if typeof(default_value) != TYPE_DICTIONARY:
		_check("default:level", false, "default_level() 未返回字典")
		return
	var default_level: Dictionary = default_value
	_check("default:valid", _level.validate(default_level).is_empty(), _join(_level.validate(default_level)))
	var templates: Dictionary = default_level.get("enemy_templates", {})
	var grunt: Dictionary = templates.get("grunt", {})
	var grunt_stats: Dictionary = grunt.get("stats", {})
	_check(
		"default:latest_warrior_template",
		_num_close(float(grunt_stats.get("hp", 0.0)), 160.0) and _num_close(float(grunt_stats.get("damage", 0.0)), 24.0) and _num_close(float(grunt_stats.get("radius", 0.0)), 0.3),
		"hp=%s damage=%s radius=%s" % [str(grunt_stats.get("hp", null)), str(grunt_stats.get("damage", null)), str(grunt_stats.get("radius", null))]
	)


# ---------------------------------------------------------------------------
# 逐波 / 全计划生成
# ---------------------------------------------------------------------------

func _check_io_precision() -> void:
	var stats := _stats("warrior", {"hp": 12.345})
	var level := _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(20.0),
		{"foe": {"class_id": "warrior", "stats": stats}},
		[_spawn("only", 0.0, "foe", Vector2i(3, 1))]
	)
	var path := "user://pve_f_tests_precision.json"
	_remove_file(path)
	var save_errors: Array = _level.save_level(path, level)
	_check("io:precision_save", save_errors.is_empty(), _join(save_errors))
	var loaded_result: Dictionary = _level.load_level(path)
	var load_errors: Array = loaded_result.get("errors", [])
	_check("io:precision_load", load_errors.is_empty(), _join(load_errors))
	var loaded_value = loaded_result.get("level", {})
	if typeof(loaded_value) != TYPE_DICTIONARY:
		_check("io:roundtrip_exact_float", false, "load_level 未返回关卡")
		return
	var loaded: Dictionary = loaded_value
	var loaded_templates: Dictionary = loaded.get("enemy_templates", {})
	var loaded_foe: Dictionary = loaded_templates.get("foe", {})
	var loaded_stats: Dictionary = loaded_foe.get("stats", {})
	var hp_ok := float(loaded_stats.get("hp", 0.0)) == float(stats.get("hp", 0.0))
	var radius_ok := float(loaded_stats.get("radius", 0.0)) == float(stats.get("radius", 0.0))
	_check(
		"io:roundtrip_exact_float",
		hp_ok and radius_ok,
		"hp %s -> %s, radius %s -> %s（JSON 保存需保留完整精度）" % [
			str(stats.get("hp", null)), str(loaded_stats.get("hp", null)),
			str(stats.get("radius", null)), str(loaded_stats.get("radius", null)),
		]
	)


func _check_spawn_schedule() -> void:
	var enemy_over := {
		"hp": 1.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var player_over := {
		"hp": 100.0, "damage": 1000.0, "range": 20.0, "attack_interval": STEP,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var level := _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(10.0),
		{"foe": _template("warrior", enemy_over)},
		[
			_spawn("first", 0.0, "foe", Vector2i(3, 1)),
			_spawn("second", 1.0, "foe", Vector2i(3, 1)),
		]
	)
	_check("spawn:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("spawn_schedule", level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", player_over))
	var early_victory := false
	var last_spawned := 0
	var snapshot: Dictionary = {}
	for _index in range(300):
		if String(sim.get_status()) != "running":
			break
		sim.step()
		snapshot = sim.snapshot()
		var spawned := int(snapshot.get("spawned_enemies", 0))
		last_spawned = spawned
		if spawned < 2 and String(snapshot.get("status", "")) != "running":
			early_victory = true
	_check("schedule:two_planned", int(snapshot.get("total_enemies", 0)) == 2, str(snapshot.get("total_enemies", null)))
	_check("schedule:no_victory_before_all_spawned", not early_victory and last_spawned == 2, "early=%s last_spawned=%d" % [early_victory, last_spawned])
	_check("schedule:all_killed", int(snapshot.get("killed_enemies", 0)) == 2 and String(snapshot.get("result", "")) == "victory", "killed=%s result=%s" % [str(snapshot.get("killed_enemies", null)), str(snapshot.get("result", null))])


func _check_waves() -> void:
	var waits: Array = [0.1, 0.3, 0.0]
	var waves: Array = []
	for index in range(3):
		waves.append({"id": "w%d" % index, "name": "第%d波" % (index + 1), "wait_after_clear": float(waits[index])})
	var enemy_over := {
		"hp": 1.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var player_over := {
		"hp": 100.0, "damage": 1000.0, "range": 20.0, "attack_interval": STEP,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var spawns: Array = []
	for index in range(3):
		spawns.append(_spawn("s%d" % index, 0.0, "foe", Vector2i(3, 1), 1, 0.0, "w%d" % index))
	var level := _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(10.0),
		{"foe": _template("warrior", enemy_over)},
		spawns, waves
	)
	_check("waves:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("waves", level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", player_over))
	var by_tick: Dictionary = {}
	var guard := 0
	while sim.get_status() == "running" and guard < 200:
		sim.step()
		var snap: Dictionary = sim.snapshot()
		by_tick[int(snap.get("tick", 0))] = snap
		guard += 1
	var final_snapshot: Dictionary = sim.snapshot()
	var results_value = final_snapshot.get("wave_results", [])
	var results: Array = results_value if results_value is Array else []
	_check("waves:three_results", results.size() == 3, str(results.size()))
	var start1 := 0.0
	var start2 := 0.0
	var clear1 := 0.0
	if results.size() == 3:
		var w0: Dictionary = results[0]
		var w1: Dictionary = results[1]
		var w2: Dictionary = results[2]
		var wait0 := float(w0.get("wait_after_clear", -1.0))
		var wait1 := float(w1.get("wait_after_clear", -1.0))
		start1 = float(w1.get("started_at", -1.0))
		start2 = float(w2.get("started_at", -1.0))
		clear1 = float(w1.get("cleared_at", -1.0))
		var clear0 := float(w0.get("cleared_at", -1.0))
		_check("waves:wait_values", _num_close(wait0, 0.1) and _num_close(wait1, 0.3), "w0=%s w1=%s" % [str(w0.get("wait_after_clear", null)), str(w1.get("wait_after_clear", null))])
		_check("waves:first_starts_immediately", _num_close(float(w0.get("started_at", -1.0)), 0.0), str(w0.get("started_at", null)))
		_check("waves:second_after_first_wait", _num_close(start1 - clear0, wait0), "start1=%s clear0=%s" % [str(start1), str(clear0)])
		_check("waves:third_after_second_wait", _num_close(start2 - clear1, wait1), "start2=%s clear1=%s" % [str(start2), str(clear1)])
	var start1_tick := int(round(start1 / STEP))
	var start2_tick := int(round(start2 / STEP))
	var before1: Dictionary = by_tick.get(start1_tick, {})
	var after1: Dictionary = by_tick.get(start1_tick + 1, {})
	var before2: Dictionary = by_tick.get(start2_tick, {})
	var after2: Dictionary = by_tick.get(start2_tick + 1, {})
	_check(
		"waves:no_early_next_wave",
		int(before1.get("spawned_enemies", -1)) == 1 and int(after1.get("spawned_enemies", -1)) == 2
			and int(before2.get("spawned_enemies", -1)) == 2 and int(after2.get("spawned_enemies", -1)) == 3,
		"ticks %d/%d/%d/%d -> %s/%s/%s/%s" % [start1_tick, start1_tick + 1, start2_tick, start2_tick + 1, str(before1.get("spawned_enemies", null)), str(after1.get("spawned_enemies", null)), str(before2.get("spawned_enemies", null)), str(after2.get("spawned_enemies", null))]
	)
	_check(
		"waves:wave_index_order",
		int(before1.get("wave_index", -1)) == 1 and int(after1.get("wave_index", -1)) == 2
			and int(before2.get("wave_index", -1)) == 2 and int(after2.get("wave_index", -1)) == 3,
		"ticks %d/%d/%d/%d -> %s/%s/%s/%s" % [start1_tick, start1_tick + 1, start2_tick, start2_tick + 1, str(before1.get("wave_index", null)), str(after1.get("wave_index", null)), str(before2.get("wave_index", null)), str(after2.get("wave_index", null))]
	)
	_check("waves:victory_after_last", String(final_snapshot.get("result", "")) == "victory", str(final_snapshot.get("result", null)))


# ---------------------------------------------------------------------------
# 有限复活 / 同归于尽 / 截止步
# ---------------------------------------------------------------------------

func _check_revive() -> void:
	var player_over := {
		"hp": 1.0, "damage": 0.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var enemy_over := {
		"hp": 1000.0, "damage": 10.0, "range": 20.0, "attack_interval": STEP,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var level := _make_level(
		3, 3, ["100", "100", "100"], [], _rules(20.0, 2, 0.0),
		{"foe": _template("warrior", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(2, 1))]
	)
	_check("revive:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("revive", level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", player_over))
	var guard := 0
	while sim.get_status() == "running" and guard < 60:
		sim.step()
		guard += 1
	var snapshot: Dictionary = sim.snapshot()
	var player := _player_of(snapshot, "p1")
	var events: Array = sim.drain_events()
	_check("revive:defeat", String(snapshot.get("result", "")) == "defeat" and String(snapshot.get("reason", "")) == "party_wiped", "result=%s reason=%s" % [str(snapshot.get("result", null)), str(snapshot.get("reason", null))])
	_check("revive:exactly_two_revivals", int(player.get("deaths", 0)) == 3 and int(player.get("revives_left", -1)) == 0 and _count_events(events, "revive") == 2, "deaths=%s left=%s revive_events=%d" % [str(player.get("deaths", null)), str(player.get("revives_left", null)), _count_events(events, "revive")])


func _check_mutual_annihilation() -> void:
	var both_over := {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var level := _make_level(
		3, 3, ["100", "100", "100"], [], _rules(10.0, 0),
		{"foe": _template("warrior", both_over)},
		[_spawn("only", 0.0, "foe", Vector2i(2, 1))]
	)
	_check("mutual:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("mutual", level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", both_over))
	sim.step()
	var snapshot: Dictionary = sim.snapshot()
	var player := _player_of(snapshot, "p1")
	_check("mutual:last_wave_wins", String(snapshot.get("result", "")) == "victory" and String(snapshot.get("status", "")) == "finished", "result=%s status=%s" % [str(snapshot.get("result", null)), str(snapshot.get("status", null))])
	_check("mutual:player_died", not bool(player.get("alive", true)) and int(player.get("deaths", 0)) == 1, "alive=%s deaths=%s" % [str(player.get("alive", null)), str(player.get("deaths", null))])
	_check("mutual:clear_time_is_damage_step", _num_close(float(snapshot.get("time", 0.0)), STEP), str(snapshot.get("time", null)))


func _check_cutoff() -> void:
	var win_player_over := {
		"hp": 100.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var lose_player_over := {
		"hp": 100.0, "damage": 0.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var win_enemy := {
		"hp": 1.0, "damage": 0.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var lose_enemy := {
		"hp": 1000.0, "damage": 0.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var base := _make_level(
		3, 3, ["100", "100", "100"], [], _rules(STEP, 0),
		{"foe": _template("warrior", win_enemy)},
		[_spawn("only", 0.0, "foe", Vector2i(2, 1))]
	)
	_check("cutoff:level_valid", _level.validate(base).is_empty(), _join(_level.validate(base)))
	var win_sim = _start("cutoff_win", base, _roster("warrior", Vector2i(0, 1)), _defs("warrior", win_player_over))
	win_sim.step()
	var win_snapshot: Dictionary = win_sim.snapshot()
	_check("cutoff:kill_at_deadline_wins", String(win_snapshot.get("result", "")) == "victory", "result=%s reason=%s" % [str(win_snapshot.get("result", null)), str(win_snapshot.get("reason", null))])

	var lose_level := base.duplicate(true)
	var lose_templates: Dictionary = lose_level["enemy_templates"]
	lose_templates["foe"] = _template("warrior", lose_enemy)
	lose_level["enemy_templates"] = lose_templates
	var lose_sim = _start("cutoff_lose", lose_level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", lose_player_over))
	lose_sim.step()
	var lose_snapshot: Dictionary = lose_sim.snapshot()
	_check("cutoff:unfinished_at_deadline_loses", String(lose_snapshot.get("result", "")) == "defeat" and String(lose_snapshot.get("reason", "")) == "timeout", "result=%s reason=%s" % [str(lose_snapshot.get("result", null)), str(lose_snapshot.get("reason", null))])
	var frozen := _fingerprint(lose_snapshot)
	for _index in range(20):
		lose_sim.step()
	_check("cutoff:timeout_freezes_scene", _fingerprint(lose_sim.snapshot()) == frozen, "step 后快照发生变化")


# ---------------------------------------------------------------------------
# 死亡后己方弹体 / 胜利后敌方余弹
# ---------------------------------------------------------------------------

func _check_posthumous_projectile() -> void:
	var player_over := {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.0,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5, "projectile_speed": 1.0,
	}
	var enemy_over := {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.0,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var level := _make_level(
		3, 3, ["100", "100", "100"], [], _rules(10.0, 0),
		{"foe": _template("warrior", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(2, 1))]
	)
	_check("last_stand:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("last_stand", level, _roster("mage", Vector2i(0, 1)), _defs("mage", player_over))
	sim.step()
	var first: Dictionary = sim.snapshot()
	_check("last_stand:waits_for_friendly_projectile", String(first.get("status", "")) == "running" and String(first.get("phase", "")) == "last_stand", "status=%s phase=%s" % [str(first.get("status", null)), str(first.get("phase", null))])
	var guard := 0
	while sim.get_status() == "running" and guard < 400:
		sim.step()
		guard += 1
	var snapshot: Dictionary = sim.snapshot()
	var player := _player_of(snapshot, "p1")
	_check("last_stand:posthumous_kill_wins", String(snapshot.get("result", "")) == "victory" and not bool(player.get("alive", true)), "result=%s alive=%s" % [str(snapshot.get("result", null)), str(player.get("alive", null))])
	_check("last_stand:clear_after_death", float(snapshot.get("time", 0.0)) > STEP, str(snapshot.get("time", null)))


func _check_victory_tail() -> void:
	var player_over := {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var enemy_over := {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.0,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5, "projectile_speed": 1.0,
	}
	var level := _make_level(
		3, 3, ["100", "100", "100"], [], _rules(10.0, 0),
		{"foe": _template("mage", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(2, 1))]
	)
	_check("tail:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("victory_tail", level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", player_over))
	sim.step()
	var first: Dictionary = sim.snapshot()
	_check("tail:locks_clear_with_enemy_projectile", String(first.get("phase", "")) == "victory_tail" and bool(first.get("time_frozen", false)), "phase=%s frozen=%s" % [str(first.get("phase", null)), str(first.get("time_frozen", null))])
	var clear_time := float(first.get("time", 0.0))
	var guard := 0
	while sim.get_status() == "running" and guard < 400:
		sim.step()
		guard += 1
	var snapshot: Dictionary = sim.snapshot()
	var player := _player_of(snapshot, "p1")
	_check("tail:enemy_projectile_cannot_reverse", String(snapshot.get("result", "")) == "victory" and int(player.get("deaths", 0)) >= 1, "result=%s deaths=%s" % [str(snapshot.get("result", null)), str(player.get("deaths", null))])
	_check("tail:score_time_frozen", _num_close(float(snapshot.get("time", 0.0)), clear_time) and float(snapshot.get("elapsed_time", 0.0)) > clear_time, "time=%s elapsed=%s" % [str(snapshot.get("time", null)), str(snapshot.get("elapsed_time", null))])
	var frozen := _fingerprint(snapshot)
	for _index in range(20):
		sim.step()
	_check("tail:finished_scene_never_resumes", _fingerprint(sim.snapshot()) == frozen, "step 后胜利场景变化")


# ---------------------------------------------------------------------------
# 确定性 / 失败 start 事务性
# ---------------------------------------------------------------------------

func _check_determinism_and_failed_start() -> void:
	var player_over := {
		"hp": 1000.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var enemy_over := {
		"hp": 1000.0, "damage": 0.0, "range": 3.8, "attack_interval": 1.2,
		"windup": 0.2, "backswing": 0.15, "move_speed": 1.5, "projectile_speed": 5.0,
	}
	var level := _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(10.0, 0, 0.0, 424242),
		{"foe": _template("archer", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(3, 1))]
	)
	_check("determinism:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var defs := _defs("warrior", player_over)
	var roster := _roster("warrior", Vector2i(0, 1))
	var options := {"random_seed": 424242}
	var sim_a = _sim_script.new()
	var sim_b = _sim_script.new()
	var errors_a: Array = sim_a.start_level(level, roster, defs, options)
	var errors_b: Array = sim_b.start_level(level, roster, defs, options)
	_check("determinism:both_start", errors_a.is_empty() and errors_b.is_empty(), _join(errors_a) + " / " + _join(errors_b))
	for _index in range(30):
		sim_a.step()
		sim_b.step()
	_check("determinism:same_seed_same_snapshot", _fingerprint(sim_a.snapshot()) == _fingerprint(sim_b.snapshot()), "30 步后快照不同")

	var before := _fingerprint(sim_a.snapshot())
	var bad_level: Dictionary = level.duplicate(true)
	var bad_map: Dictionary = bad_level["map"]
	bad_map["width"] = "bad"
	bad_level["map"] = bad_map
	var bad_level_errors: Array = sim_a.start_level(bad_level, roster, defs, options)
	_check("determinism:bad_level_rejected", not bad_level_errors.is_empty(), _join(bad_level_errors))
	_check("determinism:bad_level_keeps_match", _fingerprint(sim_a.snapshot()) == before, "失败 start 改变了旧战斗")

	var bad_roster: Array = roster.duplicate(true)
	var bad_unit: Dictionary = bad_roster[0]
	bad_unit["position"] = Vector2(3.5, 1.5)
	bad_roster[0] = bad_unit
	var bad_roster_errors: Array = sim_a.start_level(level, bad_roster, defs, options)
	_check("determinism:bad_roster_rejected", not bad_roster_errors.is_empty(), _join(bad_roster_errors))
	_check("determinism:bad_roster_keeps_match", _fingerprint(sim_a.snapshot()) == before, "失败 start 改变了旧战斗")

	var bad_seed_errors: Array = sim_a.start_level(level, roster, defs, {"random_seed": "bad"})
	_check("determinism:bad_seed_rejected", not bad_seed_errors.is_empty(), _join(bad_seed_errors))
	_check("determinism:bad_seed_keeps_match", _fingerprint(sim_a.snapshot()) == before, "非法 random_seed 改变了旧战斗")

	for _index in range(30):
		sim_a.step()
		sim_b.step()
	_check("determinism:failed_start_preserves_future", _fingerprint(sim_a.snapshot()) == _fingerprint(sim_b.snapshot()), "失败 start 后的后续步进不同")
	var events_a: Array = sim_a.drain_events()
	var events_b: Array = sim_b.drain_events()
	_check("determinism:failed_start_preserves_events", _fingerprint(events_a) == _fingerprint(events_b), "事件序列不同")


# ---------------------------------------------------------------------------
# 点寻路 / 对角缝
# ---------------------------------------------------------------------------

func _check_wall_navigation() -> void:
	var terrain: Array = [".F...", ".....", "##.##", ".....", "....."]
	var deployment: Array = ["00000", "00000", "00000", "11000", "00000"]
	var player_over := {
		"hp": 1000.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var enemy_over := {
		"hp": 1000.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.2, "backswing": 0.15, "move_speed": 1.5, "projectile_speed": 5.0,
	}
	var level := _make_level(
		5, 5, deployment, terrain, _rules(20.0, 0),
		{"foe": _template("archer", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(1, 0))]
	)
	_check("nav:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var sim = _start("wall_nav", level, _roster("warrior", Vector2i(1, 3)), _defs("warrior", player_over))
	var wall_hits := 0
	var out_of_bounds := 0
	var crossed := false
	var cross_x := 0.0
	var cross_tick := -1
	var start_position := Vector2.ZERO
	var final_position := Vector2.ZERO
	var initial_player := _unit_of(sim.snapshot(), "p1")
	var initial_value = initial_player.get("position", null)
	if typeof(initial_value) == TYPE_VECTOR2:
		var initial_pos: Vector2 = initial_value
		start_position = initial_pos
	var previous_position: Vector2 = start_position
	for index in range(300):
		sim.step()
		var snapshot: Dictionary = sim.snapshot()
		var player := _unit_of(snapshot, "p1")
		if player.is_empty():
			break
		var position_value = player.get("position", null)
		if typeof(position_value) != TYPE_VECTOR2:
			break
		var position: Vector2 = position_value
		final_position = position
		var cell := Vector2i(int(floor(position.x)), int(floor(position.y)))
		if _terrain_cell(terrain, cell) == "#":
			wall_hits += 1
		if position.x < -1e-6 or position.y < -1e-6 or position.x > 5.0 + 1e-6 or position.y > 5.0 + 1e-6:
			out_of_bounds += 1
		# Sample the middle of the wall row: a tick may turn at its top corner.
		if not crossed and position.y < 2.5:
			crossed = true
			var fraction := (2.5 - previous_position.y) / (position.y - previous_position.y)
			cross_x = lerpf(previous_position.x, position.x, fraction)
			cross_tick = int(snapshot.get("tick", 0))
		previous_position = position
	_check("nav:starts_at_deployment", start_position.distance_to(Vector2(1.5, 3.5)) < 1e-6, str(start_position))
	_check("nav:actually_moved", final_position.distance_to(start_position) > 1.0, "start=%s final=%s" % [str(start_position), str(final_position)])
	_check("nav:crossed_wall_row", crossed, "300 步内未越过墙行")
	_check("nav:crossed_through_gap", crossed and cross_x >= 2.0 - 1e-6 and cross_x <= 3.0 + 1e-6, "cross_x=%s tick=%d" % [str(cross_x), cross_tick])
	_check("nav:never_inside_wall", wall_hits == 0, "贴墙命中次数=%d" % wall_hits)
	_check("nav:never_outside_map", out_of_bounds == 0, "越界次数=%d" % out_of_bounds)


func _terrain_cell(rows: Array, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "#"
	var row := String(rows[cell.y])
	if cell.x < 0 or cell.x >= row.length():
		return "#"
	return row[cell.x]


func _check_diagonal_seam() -> void:
	var deployment: Array = ["1000", "1000", "1000", "1000"]
	var seam_terrain: Array = ["....", ".#..", "..#.", "...."]
	var clean_terrain: Array = ["....", ".##.", ".##.", "...."]
	var enemy_over := {
		"hp": 1.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var seam_level := _make_level(
		4, 4, deployment, seam_terrain, _rules(20.0, 0),
		{"foe": _template("warrior", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(3, 3))]
	)
	var clean_level := _make_level(
		4, 4, deployment, clean_terrain, _rules(20.0, 0),
		{"foe": _template("warrior", enemy_over)},
		[_spawn("only", 0.0, "foe", Vector2i(3, 3))]
	)
	var seam_errors: Array = _level.validate(seam_level)
	_check("seam:level_rejects_diagonal_gap", not seam_errors.is_empty(), _join(seam_errors))
	_check("seam:clean_map_accepted", _level.validate(clean_level).is_empty(), _join(_level.validate(clean_level)))

	var legality = _load_script(MAP_LEGALITY_PATH)
	if legality == null:
		_check("seam:map_legality_loaded", false, "缺少 " + MAP_LEGALITY_PATH)
	else:
		var seam_map: Dictionary = seam_level["map"]
		var clean_map: Dictionary = clean_level["map"]
		var seam_map_errors: Array = legality.validate_map(seam_map)
		var clean_map_errors: Array = legality.validate_map(clean_map)
		_check("seam:shared_legality_rejects", not seam_map_errors.is_empty(), _join(seam_map_errors))
		_check("seam:shared_legality_accepts_connected", clean_map_errors.is_empty(), _join(clean_map_errors))

	var seam_path := "user://pve_f_tests_seam.json"
	var saved_path := "user://pve_f_tests_seam_saved.json"
	_remove_file(seam_path)
	_remove_file(saved_path)
	var file: FileAccess = FileAccess.open(seam_path, FileAccess.WRITE)
	if file == null:
		_check("seam:fixture_written", false, "无法写入 " + seam_path)
	else:
		file.store_string(JSON.stringify(seam_level))
		file.close()
		var load_result: Dictionary = _level.load_level(seam_path)
		var load_errors: Array = load_result.get("errors", [])
		_check("seam:load_rejects", not load_errors.is_empty(), _join(load_errors))
	var save_errors: Array = _level.save_level(saved_path, seam_level)
	_check("seam:save_rejects", not save_errors.is_empty(), _join(save_errors))
	var seam_sim = _sim_script.new()
	var before_start := _fingerprint(seam_sim.snapshot())
	var seam_start_errors: Array = seam_sim.start_level(seam_level, _roster("warrior", Vector2i(0, 1)), _defs("warrior", {"hp": 100.0}))
	_check("seam:start_rejects", not seam_start_errors.is_empty() and _fingerprint(seam_sim.snapshot()) == before_start, _join(seam_start_errors))


# ---------------------------------------------------------------------------
# 报告
# ---------------------------------------------------------------------------

func _finish() -> void:
	var duration := Time.get_ticks_msec() - _start_ms
	_check("global_deadline_30s", duration <= DEADLINE_MS, "duration_ms=%d" % duration)
	var passed := 0
	var failed_names: Array[String] = []
	for raw in _checks:
		if raw is Dictionary:
			var check: Dictionary = raw
			if bool(check.get("ok", false)):
				passed += 1
			else:
				failed_names.append(String(check.get("name", "")))
	var total := _checks.size()
	var report: Dictionary = {
		"suite": "pve_rules",
		"ok": failed_names.is_empty() and total > 0,
		"total": total,
		"passed": passed,
		"failed": total - passed,
		"failed_checks": failed_names,
		"duration_ms": duration,
		"deadline_ms": DEADLINE_MS,
		"godot_version": String(Engine.get_version_info().get("string", "")),
		"checks": _checks,
	}
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	if file == null:
		push_error("无法写入 PvE 规则报告 %s（error=%s）" % [_out_path, FileAccess.get_open_error()])
	else:
		file.store_string(JSON.stringify(report, "  ", true))
		file.close()
	print("PvE rules: %d/%d checks passed in %d ms" % [passed, total, duration])
	print("PvE rules report: %s" % _out_path)
	if not failed_names.is_empty():
		print("PvE rules failed: %s" % _join(failed_names))
	quit(0 if bool(report["ok"]) else 1)


func _unit_of(snapshot: Dictionary, unit_id: String) -> Dictionary:
	for raw in snapshot.get("units", []):
		if raw is Dictionary and String(raw.get("id", "")) == unit_id:
			return raw
	return {}
