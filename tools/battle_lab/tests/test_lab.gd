extends SceneTree

## Black-box suite for the standalone local battle lab.
##
## Run from the repository root; prefer Start-BattleLab.ps1 -Test:
##   godot --headless --path . --script tools/battle_lab/tests/test_lab.gd -- --out=w3_lab_report.json
##
## The suite only touches the public controller contract:
##   data / snapshot / phase / player
##   load_fixture / begin_battle / reset_battle / pause_battle / single_step
##   place_unit / move_unit / remove_unit / save_fixture
## UI internals and frozen core scripts are never inspected or modified.

const Config = preload("res://scripts/battle_core/point_circle/config.gd")

const NORMAL_PATH := "res://tools/battle_lab/fixtures/normal_7x10_6v10.json"
const STRESS_PATH := "res://tools/battle_lab/fixtures/stress_7x10_6v10.json"
const MISSING_PATH := "res://tools/battle_lab/fixtures/__w3_missing_fixture__.json"
const DEFAULT_OUT := "user://battle_lab_report.json"
const DEADLINE_MS := 30000

const LAB_METHODS := [
	"load_fixture",
	"begin_battle",
	"reset_battle",
	"pause_battle",
	"single_step",
	"place_unit",
	"move_unit",
	"remove_unit",
	"save_fixture",
]

var _lab: Node = null
var _checks: Array = []
var _start_ms: int = 0
var _deadline_ms: int = 0
var _out_path: String = DEFAULT_OUT
var _load_error: String = ""


func _initialize() -> void:
	_start_ms = Time.get_ticks_msec()
	_deadline_ms = _start_ms + DEADLINE_MS
	for arg in OS.get_cmdline_user_args():
		var text := String(arg)
		if text.begins_with("--out="):
			var candidate := text.substr(6).strip_edges()
			if not candidate.is_empty():
				_out_path = candidate
	call_deferred("_run")


func _run() -> void:
	var ready_ok = await _setup_lab()
	if ready_ok:
		await _run_checks()
	else:
		_check("smoke_api", false, _load_error)
	await _cleanup_lab()
	_finish()


func _setup_lab() -> bool:
	var lab_script = load("res://tools/battle_lab/ui/lab.gd")
	if lab_script == null:
		_load_error = "无法加载 res://tools/battle_lab/ui/lab.gd（UI 尚未交付）"
		return false
	if not (lab_script is Script):
		_load_error = "res://tools/battle_lab/ui/lab.gd 不是 Script"
		return false
	var instance = lab_script.new()
	if instance == null:
		_load_error = "无法实例化 res://tools/battle_lab/ui/lab.gd"
		return false
	if not (instance is Control):
		_load_error = "lab 根节点必须继承 Control"
		instance.free()
		return false
	_lab = instance
	root.add_child(_lab)
	await process_frame
	await process_frame
	return true


func _run_checks() -> void:
	_check_smoke_api()
	_check_default_state()
	_check_config_contract()
	_check_invalid_load()
	await _check_roundtrip()
	await _check_legal_edits()
	_check_illegal_edits()
	var formation = await _edit_formation_for_reset()
	await _check_battle_flow(formation)
	await _check_loading_immediate_reset()
	await _check_consecutive_loads()


# ---------------------------------------------------------------------------
# Checks
# ---------------------------------------------------------------------------

func _check_smoke_api() -> void:
	var missing: Array[String] = []
	for method in LAB_METHODS:
		if not _lab.has_method(String(method)):
			missing.append(String(method))
	var data_ok := typeof(_lab.get("data")) == TYPE_DICTIONARY
	var snapshot_ok := typeof(_lab.get("snapshot")) == TYPE_DICTIONARY
	var phase_ok := typeof(_lab.get("phase")) == TYPE_STRING
	var player := _player()
	var player_ok := player != null and player.has_method("get_status")
	_check(
		"smoke_api",
		missing.is_empty() and data_ok and snapshot_ok and phase_ok and player_ok,
		"missing=%s data=%s snapshot=%s phase=%s player=%s" % [
			_str_list(missing), data_ok, snapshot_ok, phase_ok, player_ok
		]
	)


func _check_default_state() -> void:
	var map := _map()
	var placements := _placements()
	var options := _options()
	var classes := _classes()
	var ids: Dictionary = {}
	var duplicate := false
	for item in placements:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var unit_id := String(item.get("id", ""))
		if ids.has(unit_id):
			duplicate = true
		ids[unit_id] = true
	var centered := true
	for item in placements:
		if typeof(item) != TYPE_DICTIONARY:
			centered = false
			continue
		var position = item.get("position")
		if typeof(position) != TYPE_VECTOR2:
			centered = false
			continue
		var pos: Vector2 = position
		var center := Vector2(floor(pos.x) + 0.5, floor(pos.y) + 0.5)
		if pos.distance_to(center) > 1e-4:
			centered = false
	var deploy_errors: Array = Config.validate_deployment(
		map, placements, int(options.get("max_units", 0)), classes
	)
	var status := _player_status()
	_check(
		"default_fixture_16_units_7x10_preparing",
		_phase() == "preparing"
		and placements.size() == 16
		and int(map.get("width", 0)) == 7
		and int(map.get("height", 0)) == 10
		and not duplicate
		and centered
		and deploy_errors.is_empty()
		and (status == "idle" or status == "stopped"),
		"phase=%s units=%d map=%dx%d duplicate=%s centered=%s config_errors=%s player=%s" % [
			_phase(), placements.size(), int(map.get("width", 0)), int(map.get("height", 0)),
			duplicate, centered, _join(deploy_errors), status
		]
	)


func _check_config_contract() -> void:
	var loaded: Dictionary = Config.load_file(NORMAL_PATH)
	var load_errors: Array = loaded.get("errors", [])
	var data: Dictionary = loaded.get("data", {})
	var keys_ok := (
		data.has("format") and data.has("map") and data.has("classes")
		and data.has("placements") and data.has("options")
	)
	var class_ids: Array = Config.class_ids()
	var class_fields: Array = Config.class_fields()
	var red_cell := Vector2i(0, 0)
	var red_allowed := Config.is_deployment_allowed(_map(), red_cell, "red")
	var red_team := Config.allowed_team_at(_map(), red_cell)
	var wall := _find_wall_cell()
	var wall_errors: Array = []
	var wall_detected := false
	if wall.x >= 0:
		var bad_placements := [
			{
				"id": "w3_bad_red",
				"team": "red",
				"class_id": "tank",
				"position": Vector2(wall.x + 0.5, wall.y + 0.5),
			},
			{
				"id": "w3_bad_blue",
				"team": "blue",
				"class_id": "tank",
				"position": Vector2(wall.x + 0.5, wall.y + 0.5),
			},
		]
		wall_errors = Config.validate_deployment(_map(), bad_placements, 16, _classes())
		for message in wall_errors:
			if String(message).contains("障碍格"):
				wall_detected = true
	var current_errors: Array = Config.validate_deployment(
		_map(), _placements(), int(_options().get("max_units", 16)), _classes()
	)
	_check(
		"config_contract",
		load_errors.is_empty()
		and keys_ok
		and class_ids.size() == 4
		and class_fields.size() == 10
		and red_allowed
		and red_team == "red"
		and not wall_errors.is_empty()
		and wall_detected
		and current_errors.is_empty(),
		"load_errors=%s keys=%s classes=%d fields=%d red_cell=%s wall_errors=%s wall_detected=%s current=%s" % [
			_join(load_errors), keys_ok, class_ids.size(), class_fields.size(),
			red_team, _join(wall_errors), wall_detected, _join(current_errors)
		]
	)


func _check_invalid_load() -> void:
	var before := _fingerprint(_placements())
	var errors := _call_errors("load_fixture", [MISSING_PATH])
	var after := _fingerprint(_placements())
	_check(
		"invalid_load_preserves_state",
		not errors.is_empty() and before == after and _phase() == "preparing",
		"errors=%s unchanged=%s phase=%s" % [_join(errors), before == after, _phase()]
	)


func _check_roundtrip() -> void:
	var path := "user://w3_roundtrip_%d.json" % Time.get_ticks_msec()
	var before_data := _data().duplicate(true)
	var save_errors := _call_errors("save_fixture", [path])
	var exists := FileAccess.file_exists(path)
	var load_errors := _call_errors("load_fixture", [path])
	await process_frame
	var diff := _diff_lab_data(before_data, _data())
	var phase_ok := _phase() == "preparing"
	if exists:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(
		"save_load_roundtrip_user_path",
		save_errors.is_empty() and exists and load_errors.is_empty() and diff.is_empty() and phase_ok,
		"path=%s saved=%s exists=%s load_errors=%s diff=%s phase=%s" % [
			path, _join(save_errors), exists, _join(load_errors), diff, _phase()
		]
	)


func _check_legal_edits() -> void:
	var before_count := _placements().size()
	var before_ids := _placement_id_set()
	var place_cell := _find_team_cell("red", true)
	var place_errors := _call_errors("place_unit", [place_cell, "red", "warrior"])
	var after_ids := _placement_id_set()
	var new_id := ""
	for raw_id in after_ids.keys():
		if not before_ids.has(raw_id):
			new_id = String(raw_id)
	var placed_unit := _placement_by_id(new_id)
	var placed := (
		place_cell.x >= 0
		and not new_id.is_empty()
		and not placed_unit.is_empty()
		and _cell_of(placed_unit.get("position")) == place_cell
	)
	_check(
		"legal_place_unit",
		place_errors.is_empty() and placed and _placements().size() == before_count + 1,
		"cell=%s errors=%s new_id=%s count=%d" % [
			place_cell, _join(place_errors), new_id, _placements().size()
		]
	)

	var move_cell := _find_team_cell("red", true)
	var move_errors: Array = ["放置失败，无法测试移动"]
	var moved := false
	if placed:
		move_errors = _call_errors("move_unit", [new_id, move_cell])
		var moved_unit := _placement_by_id(new_id)
		moved = (
			not moved_unit.is_empty()
			and move_cell.x >= 0
			and _cell_of(moved_unit.get("position")) == move_cell
		)
	_check(
		"legal_move_unit",
		placed and move_errors.is_empty() and moved,
		"id=%s cell=%s errors=%s moved=%s" % [new_id, move_cell, _join(move_errors), moved]
	)

	var remove_cell := move_cell
	var remove_ok := false
	if placed and moved:
		_call_void("remove_unit", [remove_cell])
		await process_frame
		remove_ok = (
			_placement_by_id(new_id).is_empty()
			and _placements().size() == before_count
			and _placement_at_cell(remove_cell).is_empty()
		)
	_check(
		"legal_remove_unit",
		placed and moved and remove_ok,
		"cell=%s removed=%s count=%d" % [remove_cell, remove_ok, _placements().size()]
	)


func _check_illegal_edits() -> void:
	var before := _fingerprint(_placements())
	var wall := _find_wall_cell()
	var wall_errors := _call_errors("place_unit", [wall, "red", "tank"])
	var wall_preserved := _fingerprint(_placements()) == before and _phase() == "preparing"
	_check(
		"illegal_wall_place_preserved",
		wall.x >= 0 and not wall_errors.is_empty() and wall_preserved,
		"cell=%s errors=%s preserved=%s" % [wall, _join(wall_errors), wall_preserved]
	)

	var foreign := _find_team_cell("blue", true)
	var foreign_errors := _call_errors("place_unit", [foreign, "red", "tank"])
	var foreign_preserved := _fingerprint(_placements()) == before and _phase() == "preparing"
	_check(
		"illegal_foreign_cell_place_preserved",
		foreign.x >= 0 and not foreign_errors.is_empty() and foreign_preserved,
		"cell=%s allowed=%s errors=%s preserved=%s" % [
			foreign, Config.allowed_team_at(_map(), foreign), _join(foreign_errors), foreign_preserved
		]
	)

	var occupied_cell := Vector2i(-1, -1)
	var occupied_team := "red"
	var placements := _placements()
	if not placements.is_empty() and typeof(placements[0]) == TYPE_DICTIONARY:
		var first: Dictionary = placements[0]
		occupied_cell = _cell_of(first.get("position"))
		occupied_team = String(first.get("team", "red"))
	var occupied_errors := _call_errors("place_unit", [occupied_cell, occupied_team, "warrior"])
	var occupied_preserved := _fingerprint(_placements()) == before and _phase() == "preparing"
	_check(
		"illegal_occupied_place_preserved",
		occupied_cell.x >= 0 and not occupied_errors.is_empty() and occupied_preserved,
		"cell=%s errors=%s preserved=%s" % [occupied_cell, _join(occupied_errors), occupied_preserved]
	)


func _edit_formation_for_reset() -> Dictionary:
	var source_id := ""
	for item in _placements():
		if typeof(item) == TYPE_DICTIONARY and String(item.get("team", "")) == "red":
			source_id = String(item.get("id", ""))
			break
	var target := _find_team_cell("red", true)
	var edits_ok := false
	var errors: Array = ["找不到红方单位或空闲红方格"]
	if not source_id.is_empty() and target.x >= 0:
		errors = _call_errors("move_unit", [source_id, target])
		await process_frame
		var unit := _placement_by_id(source_id)
		edits_ok = not unit.is_empty() and _cell_of(unit.get("position")) == target
	var formation := {
		"ok": edits_ok,
		"seed": int(_options().get("random_seed", 0)),
		"placements": _fingerprint(_placements()),
	}
	_check(
		"edit_formation_for_reset",
		edits_ok,
		"id=%s cell=%s errors=%s seed=%d" % [
			source_id, target, _join(errors), int(formation["seed"])
		]
	)
	return formation


func _check_battle_flow(formation: Dictionary) -> void:
	var begin_errors := _call_errors("begin_battle", [])
	_check("begin_battle_accepts", begin_errors.is_empty(), "errors=%s" % _join(begin_errors))

	var playing = await _wait_until(
		func(): return _phase() == "playing" and _displayed_tick() >= 1, 8000
	)
	var tick_before := _displayed_tick()
	var advanced = await _wait_until(
		func(): return _displayed_tick() > tick_before, 2000
	)
	_check(
		"battle_reaches_playing_and_ticks",
		playing and advanced,
		"phase=%s tick=%d advanced=%s status=%s" % [
			_phase(), _displayed_tick(), advanced, _player_status()
		]
	)

	_call_void("pause_battle", [true])
	var paused = await _wait_until(
		func(): return _player_status() == "paused" or _phase() == "paused", 1500
	)
	await _pump(3)
	var freeze_before := _displayed_tick()
	await _pump(20)
	var freeze_after := _displayed_tick()
	_check(
		"pause_freezes_tick",
		paused and freeze_after == freeze_before,
		"paused=%s phase=%s status=%s before=%d after=%d" % [
			paused, _phase(), _player_status(), freeze_before, freeze_after
		]
	)

	var step_before := _displayed_tick()
	_call_void("single_step", [])
	var stepped = await _wait_until(
		func(): return _displayed_tick() != step_before, 1200
	)
	var step_after := _displayed_tick()
	_check(
		"single_step_exactly_one",
		paused and stepped and step_after == step_before + 1,
		"before=%d after=%d delta=%d phase=%s" % [
			step_before, step_after, step_after - step_before, _phase()
		]
	)

	_call_void("reset_battle", [])
	var reset_preparing = await _wait_until(
		func(): return _phase() == "preparing", 2000
	)
	await _pump(2)
	var status := _player_status()
	var expected_fp := String(formation.get("placements", ""))
	var expected_seed := int(formation.get("seed", -2))
	var formation_kept := (
		not expected_fp.is_empty() and _fingerprint(_placements()) == expected_fp
	)
	var seed_kept := int(_options().get("random_seed", -1)) == expected_seed
	_check(
		"reset_preserves_edited_formation_and_seed",
		reset_preparing
		and (status == "idle" or status == "stopped")
		and formation_kept
		and seed_kept,
		"phase=%s status=%s formation=%s seed=%s expected_seed=%d" % [
			_phase(), status, formation_kept, seed_kept, expected_seed
		]
	)

	var free_cell := _find_team_cell("red", true)
	var edit_errors := _call_errors("place_unit", [free_cell, "red", "warrior"])
	var editable := free_cell.x >= 0 and edit_errors.is_empty()
	if editable:
		_call_void("remove_unit", [free_cell])
		await process_frame
	_check(
		"reset_reallows_editing",
		editable,
		"cell=%s errors=%s phase=%s" % [free_cell, _join(edit_errors), _phase()]
	)


func _check_loading_immediate_reset() -> void:
	var before := _fingerprint(_placements())
	var begin_errors := _call_errors("begin_battle", [])
	var reset_called := _call_void("reset_battle", [])
	var prepared = await _wait_until(
		func(): return _phase() == "preparing", 2000
	)
	await _pump(12)
	var status := _player_status()
	var stable := (
		_phase() == "preparing"
		and (status == "idle" or status == "stopped")
		and _fingerprint(_placements()) == before
	)
	_check(
		"loading_immediate_reset",
		begin_errors.is_empty() and reset_called and prepared and stable,
		"begin_errors=%s reset=%s prepared=%s stable=%s phase=%s status=%s" % [
			_join(begin_errors), reset_called, prepared, stable, _phase(), status
		]
	)

	_call_void("reset_battle", [])
	await _pump(2)
	var status_after := _player_status()
	_check(
		"reset_idempotent",
		_phase() == "preparing" and (status_after == "idle" or status_after == "stopped"),
		"phase=%s status=%s" % [_phase(), status_after]
	)


func _check_consecutive_loads() -> void:
	var normal_expected := _expected_placements(NORMAL_PATH)
	var stress_expected := _expected_placements(STRESS_PATH)

	var normal_errors := _call_errors("load_fixture", [NORMAL_PATH])
	await _pump(2)
	var ok_normal := (
		normal_errors.is_empty()
		and normal_expected > 0
		and _placements().size() == normal_expected
		and _map_size_ok(7, 10)
		and _phase() == "preparing"
	)

	var stress_errors := _call_errors("load_fixture", [STRESS_PATH])
	await _pump(2)
	var stress_status := _player_status()
	var ok_stress := (
		stress_errors.is_empty()
		and stress_expected > 0
		and _placements().size() == stress_expected
		and _phase() == "preparing"
		and (stress_status == "idle" or stress_status == "stopped")
	)

	var reload_errors := _call_errors("load_fixture", [NORMAL_PATH])
	await _pump(2)
	var reload_status := _player_status()
	var ok_reload := (
		reload_errors.is_empty()
		and _placements().size() == normal_expected
		and _map_size_ok(7, 10)
		and _phase() == "preparing"
		and (reload_status == "idle" or reload_status == "stopped")
	)

	_check(
		"consecutive_fixture_loads",
		ok_normal and ok_stress and ok_reload,
		"normal=%s/%d stress=%s/%d reload=%s/%d errors=%s" % [
			ok_normal, normal_expected, ok_stress, stress_expected, ok_reload,
			_placements().size(), _join(normal_errors + stress_errors + reload_errors)
		]
	)


# ---------------------------------------------------------------------------
# Controller access helpers (black box: dynamic calls only)
# ---------------------------------------------------------------------------

func _phase() -> String:
	if _lab == null:
		return ""
	var value = _lab.get("phase")
	if typeof(value) == TYPE_STRING:
		return String(value)
	return ""


func _data() -> Dictionary:
	if _lab == null:
		return {}
	var value = _lab.get("data")
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _map() -> Dictionary:
	var value = _data().get("map", {})
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _options() -> Dictionary:
	var value = _data().get("options", {})
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _classes() -> Dictionary:
	var value = _data().get("classes", {})
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _placements() -> Array:
	var value = _data().get("placements", [])
	if typeof(value) == TYPE_ARRAY:
		return value
	return []


func _player() -> Object:
	if _lab == null:
		return null
	var value = _lab.get("player")
	if value is Object:
		return value
	return null


func _player_status() -> String:
	var player := _player()
	if player == null or not player.has_method("get_status"):
		return ""
	return String(player.call("get_status"))


func _displayed_tick() -> int:
	var player := _player()
	if player == null or not player.has_method("get_stats"):
		return -1
	var stats = player.call("get_stats")
	if typeof(stats) != TYPE_DICTIONARY:
		return -1
	return int(stats.get("displayed_tick", -1))


func _call_errors(method: String, args: Array) -> Array:
	if _lab == null or not _lab.has_method(method):
		return ["缺少方法 %s" % method]
	var result = _lab.callv(method, args)
	if typeof(result) == TYPE_ARRAY:
		return result
	return ["%s 未返回错误数组" % method]


func _call_void(method: String, args: Array) -> bool:
	if _lab == null or not _lab.has_method(method):
		return false
	_lab.callv(method, args)
	return true


# ---------------------------------------------------------------------------
# Deployment/data helpers
# ---------------------------------------------------------------------------

func _placement_id_set() -> Dictionary:
	var ids: Dictionary = {}
	for item in _placements():
		if typeof(item) == TYPE_DICTIONARY:
			ids[String(item.get("id", ""))] = true
	return ids


func _placement_by_id(unit_id: String) -> Dictionary:
	if unit_id.is_empty():
		return {}
	for item in _placements():
		if typeof(item) == TYPE_DICTIONARY and String(item.get("id", "")) == unit_id:
			return item
	return {}


func _placement_at_cell(cell: Vector2i) -> Dictionary:
	for item in _placements():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if _cell_of(item.get("position")) == cell:
			return item
	return {}


func _cell_of(value: Variant) -> Vector2i:
	if typeof(value) != TYPE_VECTOR2:
		return Vector2i(-1, -1)
	var position: Vector2 = value
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


func _occupied_cells() -> Dictionary:
	var occupied: Dictionary = {}
	for item in _placements():
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cell := _cell_of(item.get("position"))
		if cell.x >= 0 and cell.y >= 0:
			occupied["%d,%d" % [cell.x, cell.y]] = true
	return occupied


func _find_team_cell(team: String, require_free: bool) -> Vector2i:
	var map := _map()
	var width := int(map.get("width", 0))
	var height := int(map.get("height", 0))
	var occupied := _occupied_cells()
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			if Config.allowed_team_at(map, cell) != team:
				continue
			if Config.terrain_kind_at(map, cell) == "#":
				continue
			if require_free and occupied.has("%d,%d" % [x, y]):
				continue
			return cell
	return Vector2i(-1, -1)


func _find_wall_cell() -> Vector2i:
	var map := _map()
	var width := int(map.get("width", 0))
	var height := int(map.get("height", 0))
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			if Config.terrain_kind_at(map, cell) == "#":
				return cell
	return Vector2i(-1, -1)


func _map_size_ok(width: int, height: int) -> bool:
	var map := _map()
	return int(map.get("width", 0)) == width and int(map.get("height", 0)) == height


func _expected_placements(path: String) -> int:
	var loaded: Dictionary = Config.load_file(path)
	var errors: Array = loaded.get("errors", [])
	if not errors.is_empty():
		return -1
	var data: Dictionary = loaded.get("data", {})
	var placements = data.get("placements", [])
	if typeof(placements) != TYPE_ARRAY:
		return -1
	return placements.size()


# ---------------------------------------------------------------------------
# Comparison / timing / cleanup
# ---------------------------------------------------------------------------

func _diff_lab_data(before: Dictionary, after: Dictionary) -> String:
	for key in ["format", "map", "classes", "placements", "options"]:
		if not before.has(key) or not after.has(key):
			return "缺少字段 %s" % key
		var diff := _value_diff(String(key), before[key], after[key])
		if not diff.is_empty():
			return diff
	return ""


func _value_diff(path: String, a: Variant, b: Variant) -> String:
	if _is_number(a) and _is_number(b):
		if _num_close(float(a), float(b)):
			return ""
		return "%s 数值不一致：%s vs %s" % [path, a, b]
	if typeof(a) != typeof(b):
		return "%s 类型不一致：%s vs %s" % [path, typeof(a), typeof(b)]
	match typeof(a):
		TYPE_DICTIONARY:
			var ad: Dictionary = a
			var bd: Dictionary = b
			for key in ad.keys():
				if not bd.has(key):
					return "%s 缺少键 %s" % [path, key]
				var found := _value_diff("%s.%s" % [path, key], ad[key], bd[key])
				if not found.is_empty():
					return found
			for key in bd.keys():
				if not ad.has(key):
					return "%s 多出键 %s" % [path, key]
			return ""
		TYPE_ARRAY:
			var aa: Array = a
			var ba: Array = b
			if aa.size() != ba.size():
				return "%s 长度不一致：%d vs %d" % [path, aa.size(), ba.size()]
			for index in aa.size():
				var item_diff := _value_diff("%s[%d]" % [path, index], aa[index], ba[index])
				if not item_diff.is_empty():
					return item_diff
			return ""
		TYPE_VECTOR2:
			var av: Vector2 = a
			var bv: Vector2 = b
			if _num_close(av.x, bv.x) and _num_close(av.y, bv.y):
				return ""
			return "%s 向量不一致：%s vs %s" % [path, av, bv]
		TYPE_STRING:
			if String(a) == String(b):
				return ""
			return "%s 字符串不一致：%s vs %s" % [path, a, b]
		TYPE_BOOL:
			if bool(a) == bool(b):
				return ""
			return "%s 布尔值不一致" % path
		_:
			if a == b:
				return ""
			return "%s 值不一致：%s vs %s" % [path, a, b]


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _num_close(a: float, b: float) -> bool:
	if not is_finite(a) or not is_finite(b):
		return false
	var scale := maxf(1.0, maxf(absf(a), absf(b)))
	return absf(a - b) <= 1e-6 * scale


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


func _fingerprint(value: Variant) -> String:
	return JSON.stringify(_canonical(value), "", true, true)


func _wait_until(predicate: Callable, timeout_ms: int) -> bool:
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < timeout_ms:
		if predicate.call():
			return true
		if _expired():
			break
		await process_frame
	return bool(predicate.call())


func _pump(frame_count: int) -> void:
	for _index in frame_count:
		if _expired():
			return
		await process_frame


func _expired() -> bool:
	return Time.get_ticks_msec() > _deadline_ms


func _check(name: String, ok: bool, detail: String = "") -> void:
	_checks.append({"name": name, "ok": ok, "detail": detail})
	print("%s %s :: %s" % ["PASS" if ok else "FAIL", name, detail])


func _str_list(values: Array[String]) -> String:
	var text := ""
	for value in values:
		if not text.is_empty():
			text += ","
		text += String(value)
	return text


func _join(values: Array) -> String:
	var text := ""
	for value in values:
		if not text.is_empty():
			text += " | "
		text += String(value)
	return text


func _cleanup_lab() -> void:
	if _lab == null:
		return
	var player := _player()
	if player != null and player.has_method("close"):
		player.call("close")
	if is_instance_valid(_lab):
		_lab.queue_free()
	await process_frame
	_lab = null


func _finish() -> void:
	var duration := Time.get_ticks_msec() - _start_ms
	_check("global_deadline_30s", duration <= DEADLINE_MS, "duration_ms=%d" % duration)

	var passed := 0
	var failed_names: Array[String] = []
	for check in _checks:
		if bool(check.get("ok", false)):
			passed += 1
		else:
			failed_names.append(String(check.get("name", "")))
	var total := _checks.size()
	var report := {
		"suite": "battle_lab",
		"fixture": NORMAL_PATH,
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
		push_error("无法写入 战斗测试报告 %s（error=%s）" % [_out_path, FileAccess.get_open_error()])
	else:
		file.store_string(JSON.stringify(report, "  ", true))
		file.close()
	print("Battle lab: %d/%d checks passed in %d ms" % [passed, total, duration])
	print("Battle lab report: %s" % _out_path)
	if not failed_names.is_empty():
		print("Battle lab failed: %s" % _str_list(failed_names))
	quit(0 if bool(report["ok"]) else 1)
