extends SceneTree

## PvE v2 数据层回归：schema 2 校验、事务性读写、阵容编解码、engine_setup 形状。
## 运行：
##   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\battle_lab\pve_v2\tests\run_v2_tests.ps1 -Case test_v2_data
## 报告：--out=<path> 写 {checks, failures, passed, ...}；失败 quit(1)。

const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const SAMPLE_LEVEL := "res://tools/battle_lab/pve_v2/data/levels/sample_v2_01.json"
const SAMPLE_ROSTER := "res://tools/battle_lab/pve_v2/data/rosters/roster_sample_v2_01.json"
const LEGACY_LEVEL := "res://tools/battle_lab/pve/data/levels/level_04_wave_chain.json"
const PYTHON := "C:/ProgramData/Miniconda3/python.exe"
const CONVERTER := "res://tools/battle_lab/pve_v2/convert_legacy.py"
const STEP := 1.0 / 60.0

const USER_LEVEL := "user://v2_data_level.json"
const USER_INVALID := "user://v2_data_invalid.json"
const USER_ROSTER := "user://v2_data_roster.json"
const USER_CONVERTED := "user://v2_data_converted.json"

var _checks: Array = []
var _out_path := "user://test_v2_data_report.json"
var _start_ms := 0


func _initialize() -> void:
	_start_ms = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		var text := String(arg)
		if text.begins_with("--out="):
			var candidate := text.substr(6).strip_edges()
			if not candidate.is_empty():
				_out_path = candidate
	_run_all()
	_finish()


func _run_all() -> void:
	_check_default_and_normalize()
	_check_schema1_rejection()
	_check_legacy_field_rejection()
	_check_unknown_field_rejection()
	_check_wave_cell_rules()
	_check_deployment_exclusion()
	_check_terrain_rules()
	_check_sample_and_disjoint()
	_check_wave_helpers()
	_check_load_transactional()
	_check_save_load_roundtrip()
	_check_roster_validation()
	_check_roster_roundtrip()
	_check_roster_cap_and_empty()
	_check_engine_setup_shape()
	_check_engine_setup_failure()
	_check_templates()
	_check_no_mutation()
	_check_converter_integration()
	_cleanup_user_files()


# --------------------------------------------------------------------------
# 基础 / schema 拒绝
# --------------------------------------------------------------------------

func _check_default_and_normalize() -> void:
	var level := _valid_level()
	var errors := Level.validate(level)
	_check("default_level_valid", errors.is_empty(), _join(errors))
	var normalized := Level.normalize(level)
	_check(
		"normalize_defaults",
		int(normalized.get("schema_version", 0)) == 2
			and typeof(normalized.get("description")) == TYPE_STRING
			and typeof(normalized.get("name")) == TYPE_STRING
			and normalized.has("rules")
			and normalized.has("waves"),
		""
	)
	var rules: Dictionary = normalized.get("rules", {})
	_check("normalize_rules_keys", _keys_are(rules, ["default_seed", "max_units", "timeout"]), str(rules.keys()))
	var wave: Dictionary = normalized.get("waves", [])[0]
	_check("normalize_wave_defaults", _keys_are(wave, ["enemies", "id", "name"]), str(wave.keys()))


func _check_schema1_rejection() -> void:
	var level := _valid_level()
	level["schema_version"] = 1
	level["spawns"] = []
	var errors := Level.validate(level)
	_check(
		"schema1_rejected",
		_contains_all(errors, ["schema_version", "旧格式", "convert_legacy.py"]),
		_join(errors)
	)
	_check("schema1_spawns_legacy_rejected", _contains_all(errors, ["新格式不接受旧字段", "spawns"]), _join(errors))


func _check_legacy_field_rejection() -> void:
	var level := _valid_level()
	level["rules"]["revives"] = 2
	level["rules"]["revive_delay"] = 5
	var errors := Level.validate(level)
	_check(
		"legacy_rules_fields_rejected",
		_contains_all(errors, ["新格式不接受旧字段 rules.revives", "新格式不接受旧字段 rules.revive_delay"]),
		_join(errors)
	)
	level = _valid_level()
	level["waves"][0]["enemies"][0]["count"] = 1
	errors = Level.validate(level)
	_check("legacy_enemy_count_rejected", _contains_all(errors, ["新格式不接受旧字段", "count"]), _join(errors))
	level = _valid_level()
	level["waves"][0]["wait_after_clear"] = 1.0
	errors = Level.validate(level)
	_check("legacy_wave_wait_rejected", _contains_all(errors, ["wait_after_clear"]), _join(errors))


func _check_unknown_field_rejection() -> void:
	var level := _valid_level()
	level["bogus"] = 1
	var errors := Level.validate(level)
	_check("unknown_top_field_rejected", _contains_all(errors, ["未知字段 bogus"]), _join(errors))


# --------------------------------------------------------------------------
# 波 / 部署 / 地形
# --------------------------------------------------------------------------

func _check_wave_cell_rules() -> void:
	var level := _valid_level()
	level["waves"][0]["enemies"].append({"id": "e2", "template_id": "grunt", "cell": [6, 3]})
	var errors := Level.validate(level)
	_check(
		"wave_duplicate_cell_rejected",
		_contains_all(errors, ["第1波", "(7,4)", "坐标从1开始", "同一格"]),
		_join(errors)
	)

	level = _valid_level()
	level["waves"].append({
		"id": "w2",
		"name": "第二波",
		"enemies": [{"id": "e2", "template_id": "grunt", "cell": [6, 3]}]
	})
	errors = Level.validate(level)
	_check("cross_wave_cell_reuse_allowed", errors.is_empty(), _join(errors))

	level = _valid_level()
	level["waves"].append({
		"id": "w2",
		"name": "第二波",
		"enemies": [{"id": "e1", "template_id": "grunt", "cell": [6, 4]}]
	})
	errors = Level.validate(level)
	_check("enemy_id_duplicate_across_waves", _contains_all(errors, ["唯一", "e1"]), _join(errors))


func _check_deployment_exclusion() -> void:
	# (1,4) 是部署格，即使没放任何玩家也必须拒绝第 1 波敌人。
	var level := _valid_level()
	level["waves"][0]["enemies"][0]["cell"] = [1, 4]
	var errors := Level.validate(level)
	_check(
		"enemy_on_any_deployment_cell_rejected",
		_contains_all(errors, ["第1波", "(2,5)", "坐标从1开始", "部署区"]),
		_join(errors)
	)

	level = _valid_level()
	level["waves"].append({
		"id": "w2",
		"name": "第二波",
		"enemies": [{"id": "e2", "template_id": "grunt", "cell": [1, 4]}]
	})
	errors = Level.validate(level)
	_check(
		"deployment_error_has_wave2_and_cell",
		_contains_all(errors, ["第2波", "(2,5)", "坐标从1开始"]),
		_join(errors)
	)


func _check_terrain_rules() -> void:
	var level := _valid_level()
	_terrain_with(level, Vector2i(6, 3), "#")
	var errors := Level.validate(level)
	_check("enemy_on_wall_rejected", _contains_all(errors, ["障碍格", "(7,4)"]), _join(errors))

	level = _valid_level()
	_terrain_with(level, Vector2i(6, 3), "F")
	errors = Level.validate(level)
	_check(
		"fixed_point_illegal_class_rejected",
		_contains_all(errors, ["固定远程位 F", "mage", "archer", "(7,4)", "第1波"]),
		_join(errors)
	)

	level = _valid_level()
	_terrain_with(level, Vector2i(6, 3), "F")
	level["enemy_templates"]["archer_tpl"] = {
		"class_id": "archer",
		"stats": Level.default_definitions()["archer"]
	}
	level["waves"][0]["enemies"][0]["template_id"] = "archer_tpl"
	errors = Level.validate(level)
	_check("fixed_point_ranged_allowed", errors.is_empty(), _join(errors))

	level = _valid_level()
	level["map"] = {
		"width": 2,
		"height": 2,
		"deployment": ["10", "00"],
		"terrain": ["#.", ".#"]
	}
	level["waves"] = [{
		"id": "w1",
		"name": "第一波",
		"enemies": [{"id": "e1", "template_id": "grunt", "cell": [1, 1]}]
	}]
	errors = Level.validate(level)
	_check("diagonal_seam_rejected", _contains_all(errors, ["对角缝"]), _join(errors))


func _check_sample_and_disjoint() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var errors := Level.validate(level)
	_check("sample_valid", errors.is_empty(), _join(errors))
	_check("sample_two_waves", int(level["waves"].size()) == 2, "waves=%d" % level["waves"].size())
	var deployment := Level.deployment_cells(level)
	var disjoint := true
	var detail := ""
	for wave_index in level["waves"].size():
		for cell in Level.wave_cells(level, wave_index):
			if deployment.has(cell):
				disjoint = false
				detail += "第%d波 (%d,%d)；" % [wave_index + 1, cell.x + 1, cell.y + 1]
	var wave0 := Level.wave_cells(level, 0)
	var wave1 := Level.wave_cells(level, 1)
	var differ := true
	for cell in wave0:
		if wave1.has(cell):
			differ = false
	_check("sample_waves_disjoint_from_deployment", disjoint, detail)
	_check("sample_waves_use_different_cells", differ and wave0.size() >= 2 and wave1.size() >= 2, "")

	var roster_result := Level.load_roster(SAMPLE_ROSTER, level)
	_check(
		"sample_roster_valid",
		roster_result["errors"].is_empty() and roster_result["placements"].size() == 3,
		_join(roster_result["errors"])
	)


func _check_wave_helpers() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var cells0 := Level.wave_cells(level, 0)
	var cells1 := Level.wave_cells(level, 1)
	_check(
		"wave_cells_shape",
		cells0.size() == 2 and cells1.size() == 2 and cells0[0] is Vector2i and cells1[1] is Vector2i,
		""
	)
	var enemies := Level.wave_enemies(level, 1)
	var ids_ok := enemies.size() == 2
	if ids_ok:
		ids_ok = String(enemies[0]["unit_id"]) == "e3" and String(enemies[1]["unit_id"]) == "e4"
	var stats: Dictionary = {}
	if not enemies.is_empty():
		stats = enemies[0]["stats"]
	_check(
		"wave_enemies_shape",
		ids_ok
			and typeof(enemies[0]["cell"]) == TYPE_VECTOR2I
			and typeof(enemies[0]["position"]) == TYPE_VECTOR2
			and String(enemies[0]["class_id"]) == "tank"
			and stats.has("body_size")
			and stats.has("hurt_radius"),
		""
	)
	_check("wave_enemies_out_of_range", Level.wave_enemies(level, 99).is_empty(), "")


# --------------------------------------------------------------------------
# 事务性读写
# --------------------------------------------------------------------------

func _check_load_transactional() -> void:
	var sample := Level.load_level(SAMPLE_LEVEL)
	_check("load_sample_level", sample["errors"].is_empty(), _join(sample["errors"]))
	var prior_json := JSON.stringify(sample["level"], "", true, true)

	var bad_level := _valid_level()
	bad_level["schema_version"] = 1
	bad_level["spawns"] = []
	var write_errors := _write_text(USER_INVALID, JSON.stringify(bad_level, "\t", true))
	_check("write_invalid_fixture", write_errors.is_empty(), _join(write_errors))

	var bad := Level.load_level(USER_INVALID)
	_check(
		"load_failure_returns_empty_state",
		bad["level"].is_empty() and not bad["errors"].is_empty() and bad["notices"].is_empty(),
		_join(bad["errors"])
	)
	_check(
		"load_failure_preserves_previous_state",
		JSON.stringify(sample["level"], "", true, true) == prior_json,
		"调用方旧状态必须保持不变"
	)

	var missing := Level.load_level("user://v2_data_missing_file.json")
	_check("load_missing_file_errors", missing["level"].is_empty() and not missing["errors"].is_empty(), _join(missing["errors"]))


func _check_save_load_roundtrip() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var errors := Level.save_level(USER_LEVEL, level)
	_check("save_level", errors.is_empty(), _join(errors))
	var loaded := Level.load_level(USER_LEVEL)
	_check("reload_level", loaded["errors"].is_empty(), _join(loaded["errors"]))
	var equal := JSON.stringify(Level.normalize(level), "", true, true) == JSON.stringify(loaded["level"], "", true, true)
	_check("save_load_roundtrip", equal, "")

	var bad := Level.normalize(level)
	bad["schema_version"] = 1
	var bad_errors := Level.save_level(USER_LEVEL, bad)
	_check("save_invalid_rejected", not bad_errors.is_empty(), _join(bad_errors))
	var after := Level.load_level(USER_LEVEL)
	_check(
		"save_invalid_keeps_existing_file",
		after["errors"].is_empty() and JSON.stringify(after["level"], "", true, true) == JSON.stringify(loaded["level"], "", true, true),
		_join(after["errors"])
	)


# --------------------------------------------------------------------------
# 阵容
# --------------------------------------------------------------------------

func _check_roster_validation() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var empty_errors := Level.validate_roster(level, [])
	_check(
		"validate_roster_empty_rejected",
		not empty_errors.is_empty() and _contains_all(empty_errors, ["至少需要一名"]),
		_join(empty_errors)
	)

	var runtime: Array = [{
		"id": "p1",
		"team": "red",
		"class_id": "tank",
		"position": Vector2(0.5, 2.5)
	}]
	_check("roster_runtime_form_valid", Level.validate_roster(level, runtime).is_empty(), _join(Level.validate_roster(level, runtime)))

	var off_center: Array = [{
		"id": "p1",
		"team": "red",
		"class_id": "tank",
		"position": Vector2(0.6, 2.5)
	}]
	var center_errors := Level.validate_roster(level, off_center)
	_check("roster_off_center_rejected", _contains_all(center_errors, ["格心"]), _join(center_errors))

	var non_deploy: Array = [{"id": "p1", "class_id": "tank", "cell": [5, 5]}]
	var deploy_errors := Level.validate_roster(level, non_deploy)
	_check("roster_non_deployment_cell_rejected", _contains_all(deploy_errors, ["不是玩家部署格"]), _join(deploy_errors))

	var fixed_wrong: Array = [{"id": "p1", "class_id": "tank", "cell": [6, 4]}]
	var fixed_errors := Level.validate_roster(level, fixed_wrong)
	_check("roster_fixed_point_class_rejected", _contains_all(fixed_errors, ["固定远程位 F", "mage", "archer"]), _join(fixed_errors))


func _check_roster_roundtrip() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var roster_result := Level.load_roster(SAMPLE_ROSTER, level)
	if not roster_result["errors"].is_empty():
		_check("roster_load", false, _join(roster_result["errors"]))
		return
	var placements: Array = roster_result["placements"]
	var encoded := Level.encode_roster(level, placements)
	_check(
		"encode_roster",
		not encoded.is_empty()
			and int(encoded.get("schema_version", 0)) == 2
			and String(encoded.get("level_id", "")) == String(level.get("id", ""))
			and encoded.get("placements", []).size() == 3,
		""
	)
	var decoded := Level.decode_roster(level, encoded)
	_check("decode_roster", decoded["errors"].is_empty() and decoded["placements"].size() == 3, _join(decoded["errors"]))
	if decoded["placements"].size() == 3:
		var cell0 := _cell_of(decoded["placements"][0]["position"])
		_check("decode_roster_positions", cell0 == Vector2i(0, 2), str(cell0))

	var saved := Level.save_roster(USER_ROSTER, level, placements)
	_check("save_roster", saved.is_empty(), _join(saved))
	var reloaded := Level.load_roster(USER_ROSTER, level)
	_check("load_roster", reloaded["errors"].is_empty() and reloaded["placements"].size() == 3, _join(reloaded["errors"]))

	var mismatch: Dictionary = encoded.duplicate(true)
	mismatch["level_id"] = "other_level"
	var mismatch_errors: Array = Level.decode_roster(level, mismatch)["errors"]
	_check("decode_roster_level_id_mismatch", _contains_all(mismatch_errors, ["不匹配"]), _join(mismatch_errors))

	var duplicate: Dictionary = encoded.duplicate(true)
	duplicate["placements"][1]["cell"] = duplicate["placements"][0]["cell"].duplicate()
	var duplicate_errors: Array = Level.decode_roster(level, duplicate)["errors"]
	_check(
		"decode_roster_duplicate_cell",
		_contains_all(duplicate_errors, ["重复部署"]),
		_join(duplicate_errors)
	)

	var outside: Dictionary = encoded.duplicate(true)
	outside["placements"][0]["cell"] = [5, 5]
	var outside_errors: Array = Level.decode_roster(level, outside)["errors"]
	_check("decode_roster_outside_deployment", _contains_all(outside_errors, ["部署"]), _join(outside_errors))

	var wrong_version: Dictionary = encoded.duplicate(true)
	wrong_version["schema_version"] = 1
	var version_errors: Array = Level.decode_roster(level, wrong_version)["errors"]
	_check(
		"decode_roster_schema1_rejected",
		not version_errors.is_empty() and Level.decode_roster(level, wrong_version)["placements"].is_empty(),
		_join(version_errors)
	)


func _check_roster_cap_and_empty() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var over_cap: Array = [
		{"id": "p1", "class_id": "tank", "cell": [0, 0]},
		{"id": "p2", "class_id": "warrior", "cell": [1, 0]},
		{"id": "p3", "class_id": "mage", "cell": [0, 1]},
		{"id": "p4", "class_id": "archer", "cell": [1, 1]},
		{"id": "p5", "class_id": "tank", "cell": [0, 2]}
	]
	var errors := Level.validate_roster(level, over_cap)
	_check("roster_over_max_units_rejected", _contains_all(errors, ["超过上限"]), _join(errors))
	_check("validate_roster_empty_no_crash", not Level.validate_roster(level, []).is_empty(), "")


# --------------------------------------------------------------------------
# engine_setup
# --------------------------------------------------------------------------

func _check_engine_setup_shape() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var roster_result := Level.load_roster(SAMPLE_ROSTER, level)
	if not roster_result["errors"].is_empty():
		_check("engine_setup_roster_load", false, _join(roster_result["errors"]))
		return
	var runtime := Level.runtime_placements(level, roster_result["placements"])
	_check(
		"runtime_placements",
		runtime.size() == 3
			and typeof(runtime[0]["position"]) == TYPE_VECTOR2
			and String(runtime[0]["team"]) == "red",
		""
	)

	var setup := Level.engine_setup(level, runtime)
	_check("engine_setup_success", setup["errors"].is_empty(), _join(setup["errors"]))
	_check(
		"engine_setup_top_keys",
		_keys_are(setup, ["classes", "errors", "map", "placements", "rules", "templates", "wave_count", "waves"]),
		str(setup.keys())
	)
	var map_data: Dictionary = setup["map"]
	_check(
		"engine_setup_map_keys",
		_keys_are(map_data, ["deployment", "height", "terrain", "width"])
			and int(map_data["width"]) == 10
			and int(map_data["height"]) == 8
			and map_data["terrain"].size() == 8,
		str(map_data.keys())
	)

	var classes: Dictionary = setup["classes"]
	_check("engine_setup_classes", _keys_are(classes, ["archer", "mage", "tank", "warrior"]), str(classes.keys()))
	if classes.has("warrior"):
		var warrior: Dictionary = classes["warrior"]
		_check(
			"engine_setup_class_point_fields",
			warrior.has("body_size")
				and typeof(warrior["body_size"]) == TYPE_VECTOR2
				and float(warrior.get("hurt_radius", 0.0)) > 0.0
				and warrior.has("range")
				and warrior.has("hp"),
			str(warrior.keys())
		)

	var templates: Dictionary = setup["templates"]
	_check(
		"engine_setup_templates",
		templates.has("grunt") and templates.has("brute") and templates.has("acolyte")
			and templates["grunt"].has("body_size"),
		str(templates.keys())
	)

	var placements: Array = setup["placements"]
	var placements_ok := placements.size() == 3
	if placements_ok:
		for placement in placements:
			if not _keys_are(placement, ["class_id", "id", "position", "team"]):
				placements_ok = false
			if String(placement.get("team", "")) != "red":
				placements_ok = false
			if typeof(placement.get("position")) != TYPE_VECTOR2:
				placements_ok = false
	_check("engine_setup_placements", placements_ok, "")

	var waves: Array = setup["waves"]
	_check("engine_setup_wave_count", waves.size() == 2 and int(setup["wave_count"]) == 2, "waves=%d" % waves.size())
	var waves_ok := waves.size() == 2
	var unit_ids: Array = []
	for wave in waves:
		if not _keys_are(wave, ["enemies", "id", "index", "name"]):
			waves_ok = false
		for enemy in wave["enemies"]:
			if not _keys_are(enemy, ["cell", "class_id", "position", "stats", "template_id", "unit_id"]):
				waves_ok = false
			if typeof(enemy["cell"]) != TYPE_VECTOR2I or typeof(enemy["position"]) != TYPE_VECTOR2:
				waves_ok = false
			if not enemy["stats"].has("body_size"):
				waves_ok = false
			unit_ids.append(String(enemy["unit_id"]))
	_check(
		"engine_setup_waves_enemies",
		waves_ok and unit_ids == ["e1", "e2", "e3", "e4"],
		str(unit_ids)
	)

	var setup_rules: Dictionary = setup["rules"]
	var expected_ticks := maxi(1, int(round(120.0 / STEP)))
	_check(
		"engine_setup_rules",
		_keys_are(setup_rules, ["default_seed", "max_units", "timeout", "total_ticks"])
			and int(setup_rules["total_ticks"]) == expected_ticks,
		"total_ticks=%s expected=%d" % [str(setup_rules.get("total_ticks")), expected_ticks]
	)

	var preview := Level.engine_setup(level, [], {"allow_empty_placement": true})
	_check(
		"engine_setup_allow_empty_placement",
		preview["errors"].is_empty()
			and preview["placements"].is_empty()
			and int(preview["wave_count"]) == 2
			and preview["waves"].size() == 2
			and not preview["map"].is_empty(),
		_join(preview["errors"])
	)


func _check_engine_setup_failure() -> void:
	var invalid := _valid_level()
	invalid["schema_version"] = 1
	var failure := Level.engine_setup(invalid, [])
	_check(
		"engine_setup_failure_shape",
		not failure["errors"].is_empty()
			and failure["map"].is_empty()
			and failure["classes"].is_empty()
			and failure["templates"].is_empty()
			and failure["placements"].is_empty()
			and failure["waves"].is_empty()
			and failure["rules"].is_empty()
			and int(failure["wave_count"]) == 0
			and _keys_are(failure, ["classes", "errors", "map", "placements", "rules", "templates", "wave_count", "waves"]),
		_join(failure["errors"])
	)

	var level := _load_sample_level()
	if not level.is_empty():
		var empty_roster := Level.engine_setup(level, [])
		_check(
			"engine_setup_empty_roster_failure",
			not empty_roster["errors"].is_empty()
				and empty_roster["waves"].is_empty()
				and String(empty_roster["errors"][0]).contains("至少需要一名"),
			_join(empty_roster["errors"])
		)


func _check_templates() -> void:
	var level := _valid_level()
	level["enemy_templates"]["grunt"]["stats"] = {"hp": 42.0}
	var errors := Level.validate(level)
	_check("template_partial_stats_defaulted", errors.is_empty(), _join(errors))
	var stats := Level.template_stats(level, "grunt")
	var default_warrior: Dictionary = Level.default_definitions()["warrior"]
	_check(
		"template_stats_filled",
		stats.size() == 10
			and float(stats.get("hp", 0.0)) == 42.0
			and float(stats.get("move_speed", -1.0)) == float(default_warrior.get("move_speed", -2.0)),
		str(stats)
	)

	level = _valid_level()
	level["enemy_templates"]["grunt"]["stats"]["hp"] = 0.0
	errors = Level.validate(level)
	_check("template_invalid_hp_rejected", _contains_all(errors, ["hp 必须为正"]), _join(errors))
	_check("template_stats_unknown", Level.template_stats(level, "nope").is_empty(), "")
	for radius in [0.2, 0.4, 0.5]:
		level = _valid_level()
		level["enemy_templates"]["grunt"]["stats"]["radius"] = radius
		errors = Level.validate(level)
		_check("template_radius_%s_rejected" % str(radius), _contains_all(errors, ["radius 必须为 0.3"]), _join(errors))
		var setup := Level.engine_setup(level, [])
		_check("engine_setup_radius_%s_rejected" % str(radius), not setup.get("errors", []).is_empty(), str(setup))



func _check_no_mutation() -> void:
	var level := _load_sample_level()
	if level.is_empty():
		return
	var roster_result := Level.load_roster(SAMPLE_ROSTER, level)
	var roster: Array = roster_result["placements"]
	var level_json := JSON.stringify(level, "", true, true)
	var roster_json := JSON.stringify(roster, "", true, true)
	var errors := Level.validate(level)
	Level.engine_setup(level, Level.runtime_placements(level, roster))
	_check(
		"validate_and_setup_do_not_mutate",
		errors.is_empty()
			and JSON.stringify(level, "", true, true) == level_json
			and JSON.stringify(roster, "", true, true) == roster_json,
		""
	)


# --------------------------------------------------------------------------
# 转换器端到端（调用本机 Python）
# --------------------------------------------------------------------------

func _check_converter_integration() -> void:
	if not FileAccess.file_exists(PYTHON):
		_check("converter_integration", false, "找不到 %s" % PYTHON)
		return
	_remove_user_file(USER_CONVERTED)
	_remove_user_file(USER_CONVERTED + ".report.json")
	var converter_abs := ProjectSettings.globalize_path(CONVERTER)
	var input_abs := ProjectSettings.globalize_path(LEGACY_LEVEL)
	var output_abs := ProjectSettings.globalize_path(USER_CONVERTED)
	var before := FileAccess.get_file_as_string(input_abs)
	var output: Array = []
	var arguments := PackedStringArray([converter_abs, input_abs, output_abs, "--force"])
	var code := OS.execute(PYTHON, arguments, output, true)
	_check("converter_exit", code == 0, _join(output))
	if code != 0:
		return
	var after := FileAccess.get_file_as_string(input_abs)
	_check("converter_input_unchanged", before == after, "转换器不得改写输入")

	var loaded := Level.load_level(output_abs)
	_check("converter_output_loads", loaded["errors"].is_empty(), _join(loaded["errors"]))
	if not loaded["errors"].is_empty():
		return
	var converted: Dictionary = loaded["level"]
	var cells: Array = []
	for wave_index in converted["waves"].size():
		cells.append(Level.wave_cells(converted, wave_index))
	var expected := [
		[Vector2i(8, 2)],
		[Vector2i(8, 4)],
		[Vector2i(8, 3)]
	]
	_check(
		"converter_output_shape",
		converted["waves"].size() == 3
			and cells.size() == 3
			and cells[0] == expected[0]
			and cells[1] == expected[1]
			and cells[2] == expected[2]
			and Level.validate(converted).is_empty(),
		"waves=%d cells=%s" % [converted["waves"].size(), str(cells)]
	)


# --------------------------------------------------------------------------
# 工具
# --------------------------------------------------------------------------

func _valid_level() -> Dictionary:
	return Level.default_level()


func _load_sample_level() -> Dictionary:
	var result := Level.load_level(SAMPLE_LEVEL)
	if not result["errors"].is_empty():
		_check("sample_load", false, _join(result["errors"]))
		return {}
	return result["level"]


func _terrain_with(level: Dictionary, cell: Vector2i, marker: String) -> void:
	var map_data: Dictionary = level["map"]
	var width := int(map_data["width"])
	var height := int(map_data["height"])
	var rows: Array = []
	for y in height:
		var line := ""
		for x in width:
			if x == cell.x and y == cell.y:
				line += marker
			else:
				line += "."
		rows.append(line)
	map_data["terrain"] = rows


func _write_text(path: String, text: String) -> Array[String]:
	var errors: Array[String] = []
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		errors.append("无法写入 %s（错误码 %d）" % [path, FileAccess.get_open_error()])
		return errors
	file.store_string(text)
	file.close()
	return errors


func _remove_user_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _cleanup_user_files() -> void:
	for path in [USER_LEVEL, USER_INVALID, USER_ROSTER, USER_CONVERTED, USER_CONVERTED + ".report.json"]:
		_remove_user_file(String(path))


func _cell_of(value: Variant) -> Vector2i:
	if typeof(value) != TYPE_VECTOR2:
		return Vector2i(-1, -1)
	var position: Vector2 = value
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


func _keys_are(data: Dictionary, expected: Array) -> bool:
	var keys: Array = data.keys()
	if keys.size() != expected.size():
		return false
	keys.sort()
	var sorted_expected: Array = expected.duplicate()
	sorted_expected.sort()
	for index in keys.size():
		if String(keys[index]) != String(sorted_expected[index]):
			return false
	return true


func _contains_all(errors: Array, needles: Array) -> bool:
	var text := _join(errors)
	for needle in needles:
		if text.find(String(needle)) < 0:
			return false
	return true


func _join(values: Array) -> String:
	var text := ""
	for value in values:
		if not text.is_empty():
			text += " | "
		text += String(value)
	return text


func _check(name: String, ok: bool, detail: String = "") -> void:
	_checks.append({"name": name, "ok": ok, "detail": detail})
	print("%s %s :: %s" % ["PASS" if ok else "FAIL", name, detail])


func _finish() -> void:
	var duration := Time.get_ticks_msec() - _start_ms
	var failed_checks: Array = []
	var passed := 0
	for item in _checks:
		if bool(item["ok"]):
			passed += 1
		else:
			failed_checks.append("%s :: %s" % [String(item["name"]), String(item["detail"])])
	var total := _checks.size()
	var report := {
		"suite": "v2_data",
		"checks": total,
		"failures": failed_checks,
		"passed": failed_checks.is_empty() and total > 0,
		"total": total,
		"passed_count": passed,
		"duration_ms": duration,
		"godot_version": String(Engine.get_version_info().get("string", "")),
		"details": _checks
	}
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	if file == null:
		print("ERROR: 无法写入测试报告 %s（错误码 %d）" % [_out_path, FileAccess.get_open_error()])
	elif file != null:
		file.store_string(JSON.stringify(report, "  ", true))
		file.close()
	print("PvE v2 data: %d/%d checks passed in %d ms" % [passed, total, duration])
	if not failed_checks.is_empty():
		print("PvE v2 data failures: %s" % _join(failed_checks))
	quit(0 if bool(report["passed"]) else 1)
