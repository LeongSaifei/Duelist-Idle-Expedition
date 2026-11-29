extends SceneTree

## Independent black-box suite for the local map editor.
##
## Run from the repository root; prefer Start-BattleLab.ps1 -Test:
##   godot --headless --path . --script tools/battle_lab/tests/test_map_editor.gd -- --out=e2_map_editor_report.json
##
## Only the public editor contract is touched:
##   data / open_document / get_document / paint_cell / resize_map
##   validate_document / save_document / load_document
##   apply_requested / back_requested
## Shared topology/document helpers are exercised through their public statics.
## No private UI state, frozen core file, or helper implementation is inspected.

const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Legality = preload("res://tools/battle_lab/scripts/map_legality.gd")
const Documents = preload("res://tools/battle_lab/scripts/map_documents.gd")

const EDITOR_PATH := "res://tools/battle_lab/ui/map_editor.gd"
const DEFAULT_OUT := "user://map_editor_report.json"
const DEADLINE_MS := 30000

const REQUIRED_METHODS := [
	"open_document",
	"get_document",
	"paint_cell",
	"resize_map",
	"validate_document",
	"save_document",
	"load_document",
]

var _editor: Node = null
var _checks: Array = []
var _start_ms: int = 0
var _deadline_ms: int = 0
var _out_path: String = DEFAULT_OUT
var _load_error: String = ""
var _temp_paths: Array[String] = []
var _file_seq: int = 0
var _apply_count: int = 0
var _last_applied: Dictionary = {}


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
	var ready_ok := await _setup_editor()
	if ready_ok:
		_check_fixture_contract()
		_check_smoke_api()
		_check_deep_copy()
		_check_paint_terrain()
		_check_paint_occupants()
		_check_invalid_transient()
		_check_invalid_save_preserves_file()
		_check_invalid_load_preserves_draft()
		_check_json_roundtrip()
		_check_resize()
		_check_legality_diagonals()
		_check_legality_shapes()
		_check_legality_malformed()
		await _check_apply_signal()
	else:
		_check("smoke_api", false, _load_error)
	_remove_temp_files()
	await _cleanup_editor()
	_finish()


func _setup_editor() -> bool:
	var script_resource = load(EDITOR_PATH)
	if script_resource == null:
		_load_error = "无法加载 %s（UI 尚未交付）" % EDITOR_PATH
		return false
	if not (script_resource is Script):
		_load_error = "%s 不是 Script" % EDITOR_PATH
		return false
	var instance = script_resource.new()
	if instance == null:
		_load_error = "无法实例化 %s" % EDITOR_PATH
		return false
	if not (instance is Control):
		_load_error = "map_editor 根节点必须继承 Control"
		if instance is Node:
			instance.free()
		return false
	_editor = instance
	root.add_child(_editor)
	await process_frame
	await process_frame
	if _editor.has_signal("apply_requested"):
		var callback := Callable(self, "_on_apply_requested")
		if not _editor.is_connected("apply_requested", callback):
			_editor.connect("apply_requested", callback)
	return true


func _on_apply_requested(document: Dictionary) -> void:
	_apply_count += 1
	_last_applied = document.duplicate(true)


# ---------------------------------------------------------------------------
# Fixture
# ---------------------------------------------------------------------------

func _raw_fixture() -> Dictionary:
	return {
		"format": Config.FORMAT,
		"map": {
			"id": "e2_editor_map",
			"name": "编辑器测试地图",
			"width": 6,
			"height": 5,
			"deployment": ["111002", "111002", "111002", "111002", "111002"],
			"terrain": ["......", "......", "......", "......", "......"],
		},
		"classes": Config.classes(),
		"placements": [
			{"id": "e2_red", "team": "red", "class_id": "mage", "position": Vector2(1.5, 1.5)},
			{"id": "e2_blue", "team": "blue", "class_id": "warrior", "position": Vector2(5.5, 4.5)},
		],
		"options": Config.default_options(),
	}


func _fixture_document() -> Dictionary:
	var normalized: Dictionary = Config.normalize(_raw_fixture())
	var errors: Array = normalized.get("errors", [])
	if not errors.is_empty():
		return {}
	var data = normalized.get("data", {})
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data


func _open_fixture() -> bool:
	if _editor == null or not _editor.has_method("open_document"):
		return false
	var document := _fixture_document()
	if document.is_empty():
		return false
	_editor.call("open_document", document)
	return true


func _check_fixture_contract() -> void:
	var normalized: Dictionary = Config.normalize(_raw_fixture())
	var errors: Array = normalized.get("errors", [])
	var data = normalized.get("data", {})
	var data_ok: bool = typeof(data) == TYPE_DICTIONARY and not data.is_empty()
	var doc_errors: Array = []
	var map: Dictionary = {}
	var placements: Array = []
	if data_ok:
		var document: Dictionary = data
		doc_errors = Documents.validate_document(document)
		map = _map_of(document)
		placements = _placements(document)
	var empty_raw := _raw_fixture()
	empty_raw["placements"] = []
	var empty_normalized: Dictionary = Config.normalize(empty_raw)
	var empty_errors: Array = empty_normalized.get("errors", [])
	_check(
		"fixture_contract",
		errors.is_empty()
		and doc_errors.is_empty()
		and empty_errors.is_empty()
		and int(map.get("width", 0)) == 6
		and int(map.get("height", 0)) == 5
		and placements.size() == 2,
		"errors=%s doc_errors=%s empty_errors=%s map=%dx%d placements=%d" % [
			_join(errors), _join(doc_errors), _join(empty_errors),
			int(map.get("width", 0)), int(map.get("height", 0)), placements.size()
		]
	)


# ---------------------------------------------------------------------------
# Editor checks
# ---------------------------------------------------------------------------

func _check_smoke_api() -> void:
	var missing: Array[String] = []
	for method in REQUIRED_METHODS:
		if _editor == null or not _editor.has_method(String(method)):
			missing.append(String(method))
	var data_ok: bool = _editor != null and typeof(_editor.get("data")) == TYPE_DICTIONARY
	var signals_ok := (
		_editor != null
		and _editor.has_signal("apply_requested")
		and _editor.has_signal("back_requested")
	)
	_check(
		"smoke_api",
		_editor is Control and missing.is_empty() and data_ok and signals_ok,
		"missing=%s data=%s signals=%s" % [_str_list(missing), data_ok, signals_ok]
	)


func _check_deep_copy() -> void:
	var source := _fixture_document()
	var opened := not source.is_empty()
	if opened:
		_editor.call("open_document", source)
	var draft := _doc()
	var draft_ok := (
		_char_at(_terrain(draft), Vector2i(1, 1)) == "."
		and _placements(draft).size() == 2
	)
	var source_map: Dictionary = source.get("map", {})
	var source_terrain: Array = source_map.get("terrain", [])
	if source_terrain.size() > 1:
		source_terrain[1] = "######"
	var after_source_mutation := _doc()
	var source_isolated := (
		_char_at(_terrain(after_source_mutation), Vector2i(1, 1)) == "."
		and _placements(after_source_mutation).size() == 2
	)
	var copy_one := _doc()
	var copy_two := _doc()
	var copies_ok := false
	if not copy_one.is_empty() and not copy_two.is_empty():
		var one_map: Dictionary = copy_one.get("map", {})
		var one_terrain: Array = one_map.get("terrain", [])
		if one_terrain.size() > 1:
			one_terrain[1] = "######"
		var one_placements: Array = copy_one.get("placements", [])
		one_placements.clear()
		copies_ok = (
			_char_at(_terrain(copy_two), Vector2i(1, 1)) == "."
			and _placements(copy_two).size() == 2
		)
	_check(
		"draft_deep_copy_isolation",
		opened and draft_ok and source_isolated and copies_ok,
		"opened=%s draft=%s source_isolated=%s copies=%s" % [
			opened, draft_ok, source_isolated, copies_ok
		]
	)


func _check_paint_terrain() -> void:
	_open_fixture()
	var cell := Vector2i(1, 1)
	_paint(cell, "wall")
	var doc := _doc()
	var wall_ok := (
		_char_at(_terrain(doc), cell) == "#"
		and _char_at(_deployment(doc), cell) == "0"
		and _placement_at(doc, cell).is_empty()
	)
	_paint(cell, "ground")
	doc = _doc()
	var ground_ok := (
		_char_at(_terrain(doc), cell) == "."
		and _char_at(_deployment(doc), cell) == "0"
		and _placement_at(doc, cell).is_empty()
	)
	_paint(Vector2i(2, 2), "fixed")
	doc = _doc()
	var fixed_ok := _char_at(_terrain(doc), Vector2i(2, 2)) == "F"
	_paint(Vector2i(2, 2), "ground")
	_paint(Vector2i(3, 2), "ground")
	doc = _doc()
	var fixed_ground_ok := _char_at(_terrain(doc), Vector2i(2, 2)) == "."
	var no_auto_deploy := _char_at(_deployment(doc), Vector2i(3, 2)) == "0"
	_check(
		"paint_terrain_wall_ground_fixed",
		wall_ok and ground_ok and fixed_ok and fixed_ground_ok and no_auto_deploy,
		"wall=%s ground=%s fixed=%s fixed_ground=%s no_auto_deploy=%s" % [
			wall_ok, ground_ok, fixed_ok, fixed_ground_ok, no_auto_deploy
		]
	)


func _check_paint_occupants() -> void:
	_open_fixture()
	_paint(Vector2i(1, 1), "fixed")
	var mage := _placement_at(_doc(), Vector2i(1, 1))
	var mage_kept := String(mage.get("class_id", "")) == "mage"
	_paint(Vector2i(5, 4), "fixed")
	var warrior_gone := _placement_at(_doc(), Vector2i(5, 4)).is_empty()
	_open_fixture()
	_paint(Vector2i(1, 1), "red")
	var compatible_kept := not _placement_at(_doc(), Vector2i(1, 1)).is_empty()
	_paint(Vector2i(1, 1), "blue")
	var doc := _doc()
	var blue_ok := (
		_char_at(_deployment(doc), Vector2i(1, 1)) == "2"
		and _placement_at(doc, Vector2i(1, 1)).is_empty()
	)
	_paint(Vector2i(1, 1), "red")
	var red_ok := _char_at(_deployment(_doc()), Vector2i(1, 1)) == "1"
	_paint(Vector2i(1, 1), "neutral")
	var neutral_ok := _char_at(_deployment(_doc()), Vector2i(1, 1)) == "0"
	_check(
		"paint_occupants_and_deployment",
		mage_kept and warrior_gone and compatible_kept and blue_ok and red_ok and neutral_ok,
		"mage_kept=%s warrior_gone=%s compatible_kept=%s blue=%s red=%s neutral=%s" % [
			mage_kept, warrior_gone, compatible_kept, blue_ok, red_ok, neutral_ok
		]
	)


func _check_invalid_transient() -> void:
	_open_fixture()
	_paint(Vector2i(2, 2), "wall")
	_paint(Vector2i(3, 3), "wall")
	var errors := _validate()
	var text := _join(errors)
	var invalid_ok := (
		not errors.is_empty()
		and text.contains("对角缝")
		and text.contains("(3,3)")
		and text.contains("(4,4)")
	)
	_paint(Vector2i(3, 3), "ground")
	var repaired := _validate()
	var repaired_ok := (
		repaired.is_empty()
		and _char_at(_terrain(_doc()), Vector2i(3, 3)) == "."
	)
	_check(
		"invalid_transient_diagonal_stays_editable",
		invalid_ok and repaired_ok,
		"errors=%s invalid=%s repaired=%s repaired_errors=%s" % [
			text, invalid_ok, repaired_ok, _join(repaired)
		]
	)


func _check_invalid_save_preserves_file() -> void:
	_open_fixture()
	_paint(Vector2i(2, 2), "wall")
	_paint(Vector2i(3, 3), "wall")
	var invalid_errors := _validate()
	var guard_path := _new_temp_path("save_guard")
	var sentinel := "TEST ORIGINAL FILE -- MUST NOT CHANGE\n"
	var seeded := _write_text(guard_path, sentinel)
	var before := _fingerprint(_doc())
	var save_errors := _save(guard_path)
	var after := _fingerprint(_doc())
	var preserved := _read_text(guard_path) == sentinel
	var absent_path := _new_temp_path("save_absent")
	var absent_errors := _save(absent_path)
	var absent_ok := not FileAccess.file_exists(absent_path)
	_check(
		"invalid_save_preserves_existing_file",
		not invalid_errors.is_empty()
		and seeded
		and not save_errors.is_empty()
		and preserved
		and before == after
		and not absent_errors.is_empty()
		and absent_ok,
		"invalid_errors=%s seeded=%s save_errors=%s preserved=%s draft_unchanged=%s absent_ok=%s" % [
			_join(invalid_errors), seeded, _join(save_errors), preserved, before == after, absent_ok
		]
	)


func _check_invalid_load_preserves_draft() -> void:
	_open_fixture()
	var before := _fingerprint(_doc())
	var bad_path := _new_temp_path("bad_load")
	var raw := _raw_fixture()
	raw["map"] = {
		"id": "e2_bad_diagonal",
		"name": "非法对角缝",
		"width": 2,
		"height": 2,
		"deployment": ["00", "00"],
		"terrain": ["#.", "F#"],
	}
	raw["placements"] = []
	var written := _write_text(
		bad_path,
		JSON.stringify(Documents.to_plain(raw), "  ", false)
	)
	var load_errors := _load(bad_path)
	var after := _fingerprint(_doc())
	var text := _join(load_errors)
	var errors_ok := not load_errors.is_empty() and text.contains("对角缝")
	var unchanged := before == after
	var still_valid := _validate().is_empty()
	_check(
		"invalid_load_preserves_draft",
		written and errors_ok and unchanged and still_valid,
		"written=%s errors=%s errors_ok=%s unchanged=%s still_valid=%s" % [
			written, text, errors_ok, unchanged, still_valid
		]
	)


func _check_json_roundtrip() -> void:
	_open_fixture()
	_paint(Vector2i(2, 2), "fixed")
	var before_doc := _doc()
	var before_fp := _fingerprint(before_doc)
	var path := _new_temp_path("roundtrip")
	var save_errors := _save(path)
	var exists := FileAccess.file_exists(path)
	var file_ok := false
	if exists:
		var parser := JSON.new()
		if parser.parse(_read_text(path)) == OK and typeof(parser.data) == TYPE_DICTIONARY:
			var parsed: Dictionary = parser.data
			file_ok = String(parsed.get("format", "")) == Config.FORMAT
	var load_errors := _load(path)
	var after_doc := _doc()
	var after_fp := _fingerprint(after_doc)
	var fixed_kept := _char_at(_terrain(after_doc), Vector2i(2, 2)) == "F"
	var placements_kept := _placements(after_doc).size() == 2
	_check(
		"json_save_load_roundtrip",
		save_errors.is_empty()
		and exists
		and file_ok
		and load_errors.is_empty()
		and before_fp == after_fp
		and fixed_kept
		and placements_kept,
		"save_errors=%s exists=%s file_ok=%s load_errors=%s identical=%s fixed=%s placements=%d" % [
			_join(save_errors), exists, file_ok, _join(load_errors),
			before_fp == after_fp, fixed_kept, _placements(after_doc).size()
		]
	)


func _check_resize() -> void:
	_open_fixture()
	_paint(Vector2i(2, 2), "fixed")
	var grow_errors := _resize(8, 7)
	var grown := _doc()
	var grow_map := _map_of(grown)
	var grow_ok := (
		int(grow_map.get("width", 0)) == 8
		and int(grow_map.get("height", 0)) == 7
		and _rows_ok(grown, "terrain", 7, 8)
		and _rows_ok(grown, "deployment", 7, 8)
		and _char_at(_terrain(grown), Vector2i(2, 2)) == "F"
		and _char_at(_terrain(grown), Vector2i(7, 6)) == "."
		and _char_at(_deployment(grown), Vector2i(7, 6)) == "0"
		and _placements(grown).size() == 2
		and not _placement_at(grown, Vector2i(5, 4)).is_empty()
	)
	var shrink_errors := _resize(3, 3)
	var shrunk := _doc()
	var shrink_map := _map_of(shrunk)
	var shrink_ok := (
		int(shrink_map.get("width", 0)) == 3
		and int(shrink_map.get("height", 0)) == 3
		and _rows_ok(shrunk, "terrain", 3, 3)
		and _rows_ok(shrunk, "deployment", 3, 3)
		and _char_at(_terrain(shrunk), Vector2i(2, 2)) == "F"
		and _placements(shrunk).size() == 1
		and not _placement_at(shrunk, Vector2i(1, 1)).is_empty()
		and _placements_in_bounds(shrunk, 3, 3)
	)
	var before_offboard := _fingerprint(shrunk)
	_paint(Vector2i(3, 3), "wall")
	_paint(Vector2i(-1, 0), "wall")
	_paint(Vector2i(0, 3), "fixed")
	var offboard_ok := _fingerprint(_doc()) == before_offboard
	_check(
		"resize_grow_shrink_and_offboard_paint",
		grow_ok and shrink_ok and offboard_ok,
		"grow=%s grow_errors=%s shrink=%s shrink_errors=%s offboard=%s" % [
			grow_ok, _join(grow_errors), shrink_ok, _join(shrink_errors), offboard_ok
		]
	)


func _check_apply_signal() -> void:
	if _editor == null or not _editor.has_signal("apply_requested"):
		_check("apply_signal_gate", false, "缺少 apply_requested 信号")
		return
	var button := _find_button(_editor, ["应用", "Apply"])
	_open_fixture()
	_paint(Vector2i(2, 2), "wall")
	_paint(Vector2i(3, 3), "wall")
	var invalid_errors := _validate()
	if button == null:
		_check(
			"apply_signal_gate",
			not invalid_errors.is_empty(),
			"未找到应用按钮（跳过点击）；apply_requested 存在，非法草稿返回 %d 条错误" % invalid_errors.size()
		)
		return
	await process_frame
	_apply_count = 0
	_last_applied = {}
	if not button.disabled:
		button.emit_signal("pressed")
		await process_frame
	await process_frame
	var invalid_gate := _apply_count == 0
	_open_fixture()
	await process_frame
	await process_frame
	_apply_count = 0
	_last_applied = {}
	var valid_pressed := false
	if not button.disabled:
		button.emit_signal("pressed")
		valid_pressed = true
		await process_frame
	await process_frame
	var valid_gate := _apply_count == 1
	var payload_ok := (
		not _last_applied.is_empty()
		and int(_map_of(_last_applied).get("width", 0)) == 6
	)
	_check(
		"apply_signal_gate",
		not invalid_errors.is_empty() and invalid_gate and valid_pressed and valid_gate and payload_ok,
		"invalid_errors=%s invalid_gate=%s valid_pressed=%s valid_count=%d payload=%s" % [
			invalid_errors.size(), invalid_gate, valid_pressed, _apply_count, payload_ok
		]
	)


# ---------------------------------------------------------------------------
# Shared helper checks
# ---------------------------------------------------------------------------

func _check_legality_diagonals() -> void:
	var map_a := _legality_map(["#.", "F#"])
	var terrain_a: Array = map_a["terrain"]
	var deploy_a: Array = map_a["deployment"]
	var gaps_a: Array = Legality.find_diagonal_gaps(map_a)
	var gap_a := {}
	if gaps_a.size() == 1 and typeof(gaps_a[0]) == TYPE_DICTIONARY:
		gap_a = gaps_a[0]
	var walls_a := _wall_keys(gap_a)
	var errors_a: Array = Legality.validate_map(map_a)
	var text_a := _join(errors_a)
	var ok_a: bool = (
		gaps_a.size() == 1
		and gap_a.get("top_left", Vector2i(-1, -1)) == Vector2i(0, 0)
		and gap_a.get("corner", Vector2i(-1, -1)) == Vector2i(1, 1)
		and walls_a.size() == 2
		and walls_a.has("0,0")
		and walls_a.has("1,1")
		and _char_at(terrain_a, Vector2i(1, 0)) == "."
		and _char_at(terrain_a, Vector2i(0, 1)) == "F"
		and _char_at(deploy_a, Vector2i(1, 0)) == "0"
		and _char_at(deploy_a, Vector2i(0, 1)) == "0"
		and text_a.contains("对角缝")
		and text_a.contains("(1,1)")
		and text_a.contains("(2,2)")
	)

	var map_b := _legality_map([".#", "#F"])
	var terrain_b: Array = map_b["terrain"]
	var deploy_b: Array = map_b["deployment"]
	var gaps_b: Array = Legality.find_diagonal_gaps(map_b)
	var gap_b := {}
	if gaps_b.size() == 1 and typeof(gaps_b[0]) == TYPE_DICTIONARY:
		gap_b = gaps_b[0]
	var walls_b := _wall_keys(gap_b)
	var errors_b: Array = Legality.validate_map(map_b)
	var text_b := _join(errors_b)
	var ok_b: bool = (
		gaps_b.size() == 1
		and gap_b.get("top_left", Vector2i(-1, -1)) == Vector2i(0, 0)
		and gap_b.get("corner", Vector2i(-1, -1)) == Vector2i(1, 1)
		and walls_b.size() == 2
		and walls_b.has("1,0")
		and walls_b.has("0,1")
		and _char_at(terrain_b, Vector2i(0, 0)) == "."
		and _char_at(terrain_b, Vector2i(1, 1)) == "F"
		and _char_at(deploy_b, Vector2i(0, 0)) == "0"
		and _char_at(deploy_b, Vector2i(1, 1)) == "0"
		and text_b.contains("对角缝")
		and text_b.contains("(2,1)")
		and text_b.contains("(1,2)")
	)
	_check(
		"legality_diagonal_both_orientations",
		ok_a and ok_b,
		"a=%s walls=%s errors=%s b=%s walls=%s errors=%s" % [
			ok_a, walls_a, text_a, ok_b, walls_b, text_b
		]
	)


func _check_legality_shapes() -> void:
	var cases: Array = [
		["no_terrain", {"width": 3, "height": 2, "deployment": ["000", "000"]}],
		["one_column", _legality_map(["#", ".", "F", "#"])],
		["one_row", _legality_map(["#.F#"])],
		["adjacent_horizontal", _legality_map(["##", ".."])],
		["adjacent_vertical", _legality_map(["#.", "#."])],
		["three_walls_l", _legality_map(["##", "#."])],
		["four_walls", _legality_map(["##", "##"])],
		["f_corridor", _legality_map(["#F.", "###"])],
	]
	var failures: Array[String] = []
	for entry in cases:
		var label := String(entry[0])
		var map_data: Dictionary = entry[1]
		var gaps: Array = Legality.find_diagonal_gaps(map_data)
		var errors: Array = Legality.validate_map(map_data)
		if not gaps.is_empty() or not errors.is_empty():
			failures.append("%s(gaps=%d errors=%s)" % [label, gaps.size(), _join(errors)])
	_check(
		"legality_no_false_positives",
		failures.is_empty(),
		"cases=%d failures=%s" % [cases.size(), _join(failures)]
	)


func _check_legality_malformed() -> void:
	var empty_errors: Array = Legality.validate_map({})
	var empty_gaps: Array = Legality.find_diagonal_gaps({})
	var missing_rows := {
		"width": 2, "height": 2, "deployment": ["00", "00"], "terrain": ["##"]
	}
	var missing_errors: Array = Legality.validate_map(missing_rows)
	var missing_gaps: Array = Legality.find_diagonal_gaps(missing_rows)
	var non_string := {
		"width": 2, "height": 2, "deployment": ["00", "00"], "terrain": [1, 2]
	}
	var non_string_errors: Array = Legality.validate_map(non_string)
	var non_string_gaps: Array = Legality.find_diagonal_gaps(non_string)
	var short_rows := {
		"width": 2, "height": 2, "deployment": ["00", "00"], "terrain": ["#", "#"]
	}
	var short_errors: Array = Legality.validate_map(short_rows)
	var short_gaps: Array = Legality.find_diagonal_gaps(short_rows)
	var zero_size := {"width": 0, "height": 2, "deployment": [], "terrain": []}
	var zero_errors: Array = Legality.validate_map(zero_size)
	var gaps_safe := (
		empty_gaps.is_empty()
		and missing_gaps.is_empty()
		and non_string_gaps.is_empty()
		and short_gaps.is_empty()
	)
	var ok := (
		not empty_errors.is_empty()
		and not missing_errors.is_empty()
		and not non_string_errors.is_empty()
		and not short_errors.is_empty()
		and not zero_errors.is_empty()
		and gaps_safe
		and _join(missing_errors).contains("行数")
		and _join(non_string_errors).contains("字符串")
		and _join(short_errors).contains("字符串行")
	)
	_check(
		"legality_malformed_inputs_safe",
		ok,
		"empty=%s missing=%s non_string=%s short=%s zero=%s gaps_safe=%s" % [
			_join(empty_errors), _join(missing_errors), _join(non_string_errors),
			_join(short_errors), _join(zero_errors), gaps_safe
		]
	)


# ---------------------------------------------------------------------------
# Editor access helpers (public contract only)
# ---------------------------------------------------------------------------

func _doc() -> Dictionary:
	if _editor == null or not _editor.has_method("get_document"):
		return {}
	var value = _editor.call("get_document")
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _map_of(doc: Dictionary) -> Dictionary:
	var value = doc.get("map", {})
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _rows_of(doc: Dictionary, key: String) -> Array:
	var map := _map_of(doc)
	var value = map.get(key, [])
	if typeof(value) == TYPE_ARRAY:
		return value
	return []


func _terrain(doc: Dictionary) -> Array:
	return _rows_of(doc, "terrain")


func _deployment(doc: Dictionary) -> Array:
	return _rows_of(doc, "deployment")


func _placements(doc: Dictionary) -> Array:
	var value = doc.get("placements", [])
	if typeof(value) == TYPE_ARRAY:
		return value
	return []


func _char_at(rows: Array, cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.y >= rows.size():
		return ""
	var raw = rows[cell.y]
	if typeof(raw) != TYPE_STRING:
		return ""
	var line := String(raw)
	if cell.x >= line.length():
		return ""
	return String(line[cell.x])


func _position_cell(value: Variant) -> Vector2i:
	if typeof(value) == TYPE_VECTOR2:
		var position: Vector2 = value
		return Vector2i(int(floor(position.x)), int(floor(position.y)))
	if typeof(value) == TYPE_ARRAY:
		var values: Array = value
		if values.size() == 2:
			return Vector2i(
				int(floor(float(values[0]))),
				int(floor(float(values[1])))
			)
	return Vector2i(-1, -1)


func _placement_at(doc: Dictionary, cell: Vector2i) -> Dictionary:
	for item in _placements(doc):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var placement: Dictionary = item
		if _position_cell(placement.get("position", null)) == cell:
			return placement
	return {}


func _paint(cell: Vector2i, brush: String) -> void:
	if _editor != null and _editor.has_method("paint_cell"):
		_editor.call("paint_cell", cell, brush)


func _validate() -> Array:
	if _editor == null or not _editor.has_method("validate_document"):
		return ["缺少 validate_document"]
	return _as_errors(_editor.call("validate_document"), "validate_document")


func _save(path: String) -> Array:
	if _editor == null or not _editor.has_method("save_document"):
		return ["缺少 save_document"]
	return _as_errors(_editor.call("save_document", path), "save_document")


func _load(path: String) -> Array:
	if _editor == null or not _editor.has_method("load_document"):
		return ["缺少 load_document"]
	return _as_errors(_editor.call("load_document", path), "load_document")


func _resize(width: int, height: int) -> Array:
	if _editor == null or not _editor.has_method("resize_map"):
		return ["缺少 resize_map"]
	return _as_errors(_editor.call("resize_map", width, height), "resize_map")


func _as_errors(value: Variant, method: String) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return value
	return ["%s 未返回错误数组" % method]


func _rows_ok(doc: Dictionary, key: String, height: int, width: int) -> bool:
	var rows := _rows_of(doc, key)
	if rows.size() != height:
		return false
	for raw in rows:
		if typeof(raw) != TYPE_STRING:
			return false
		if String(raw).length() != width:
			return false
	return true


func _placements_in_bounds(doc: Dictionary, width: int, height: int) -> bool:
	for item in _placements(doc):
		if typeof(item) != TYPE_DICTIONARY:
			return false
		var placement: Dictionary = item
		var cell := _position_cell(placement.get("position", null))
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			return false
	return true


# ---------------------------------------------------------------------------
# Topology helper fixtures
# ---------------------------------------------------------------------------

func _legality_map(rows: Array) -> Dictionary:
	var deployment: Array[String] = []
	var width := 0
	for raw in rows:
		var line := String(raw)
		width = line.length()
		var zeros := ""
		for _index in width:
			zeros += "0"
		deployment.append(zeros)
	return {
		"width": width,
		"height": rows.size(),
		"deployment": deployment,
		"terrain": rows.duplicate(),
	}


func _wall_keys(gap: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	var walls = gap.get("walls", [])
	if typeof(walls) != TYPE_ARRAY:
		return keys
	for raw in walls:
		if typeof(raw) != TYPE_VECTOR2I:
			continue
		var cell: Vector2i = raw
		keys.append("%d,%d" % [cell.x, cell.y])
	return keys


# ---------------------------------------------------------------------------
# UI search / temp files / harness
# ---------------------------------------------------------------------------

func _find_button(node: Node, needles: Array) -> Button:
	if node is Button:
		var button: Button = node
		for needle in needles:
			if button.text == String(needle):
				return button
	for child in node.get_children():
		var found := _find_button(child, needles)
		if found != null:
			return found
	return null


func _new_temp_path(prefix: String) -> String:
	_file_seq += 1
	var path := "user://e2_%s_%d_%d.json" % [prefix, Time.get_ticks_msec(), _file_seq]
	_temp_paths.append(path)
	return path


func _write_text(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


func _remove_temp_files() -> void:
	for path in _temp_paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_temp_paths.clear()


func _cleanup_editor() -> void:
	if _editor == null:
		return
	if is_instance_valid(_editor):
		if _editor.has_signal("apply_requested"):
			var callback := Callable(self, "_on_apply_requested")
			if _editor.is_connected("apply_requested", callback):
				_editor.disconnect("apply_requested", callback)
		_editor.queue_free()
		await process_frame
	_editor = null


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


func _str_list(values: Array) -> String:
	var text := ""
	for value in values:
		if not text.is_empty():
			text += ","
		text += String(value)
	return text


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
		"suite": "e2_map_editor",
		"editor": EDITOR_PATH,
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
		push_error("无法写入 编辑器测试报告 %s（error=%s）" % [_out_path, FileAccess.get_open_error()])
	else:
		file.store_string(JSON.stringify(report, "  ", true))
		file.close()
	print("Map editor: %d/%d checks passed in %d ms" % [passed, total, duration])
	print("Map editor report: %s" % _out_path)
	if not failed_names.is_empty():
		print("Map editor failed: %s" % _str_list(failed_names))
	quit(0 if bool(report["ok"]) else 1)
