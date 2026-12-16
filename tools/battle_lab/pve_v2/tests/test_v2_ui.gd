extends SceneTree
## PvE v2 测试器 / 场景入口测试（worker E）。
##
## 运行：
##   godot --headless --path . --script res://tools/battle_lab/pve_v2/tests/test_v2_ui.gd
##
## 覆盖：main.tscn 实例化 -> tester 公开 API；set_level/布阵上限/每格 1 人；
## 开战/暂停/单步/重置/重试；日志展开即暂停、收起仍暂停、手动继续；
## 旧格式拒绝且事务性；阵容存取往返；空阵容预览；关闭幂等与线程清理；
## 编辑器往返草稿；editor.tscn 缺脚本时可见错误而不崩溃。

const LEVEL_PATH := "res://tools/battle_lab/pve_v2/v2_level.gd"
const TESTER_PATH := "res://tools/battle_lab/pve_v2/pve_v2_tester.gd"
const MAIN_SCENE := "res://tools/battle_lab/pve_v2/main.tscn"
const EDITOR_SCENE := "res://tools/battle_lab/pve_v2/editor.tscn"
const EDITOR_SCRIPT := "res://tools/battle_lab/pve_v2/pve_v2_editor.gd"
const PREVIEW_PATH := "res://tools/battle_lab/pve_v2/pve_v2_preview.gd"
const DEFAULT_OUT := "user://pve_v2_ui_report.json"
const DEADLINE_MS := 45000

var _level: Script = null
var _checks: Array = []
var _start_ms := 0
var _out_path := DEFAULT_OUT


func _initialize() -> void:
	_start_ms = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		var text := String(arg)
		if text.begins_with("--out="):
			var candidate := text.substr(6).strip_edges()
			if not candidate.is_empty():
				_out_path = candidate
	create_timer(60.0).timeout.connect(_on_watchdog)
	call_deferred("_run")


func _on_watchdog() -> void:
	push_error("PvE v2 UI 测试超过 60 秒未结束")
	quit(1)


func _run() -> void:
	_level = _load_script(LEVEL_PATH)
	if _level == null:
		_check("level:loaded", false, "缺少 " + LEVEL_PATH)
		_finish()
		return
	await _check_main_scene_host()
	await _check_tester()
	await _check_fixed_deployment()
	await _check_preview_empty_roster()
	await _check_draft_roundtrip()
	await _check_editor_scene_host()
	_finish()


# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------

func _load_script(path: String) -> Script:
	if not ResourceLoader.exists(path):
		return null
	var value = load(path)
	if value is Script:
		return value
	return null


func _check(name: String, ok: bool, detail: String = "") -> void:
	_checks.append({"name": name, "ok": ok, "detail": detail})
	var suffix := "" if ok or detail.is_empty() else " :: " + detail
	print("%s %s%s" % ["PASS" if ok else "FAIL", name, suffix])


func _join(values: Array) -> String:
	var text := ""
	for value in values:
		if not text.is_empty():
			text += " | "
		text += str(value)
	return text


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


func _count_lines(text: String) -> int:
	if text.is_empty():
		return 0
	return text.split("\n").size()


func _free_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await process_frame
	await process_frame


func _find_tester(parent: Node) -> Node:
	for child in parent.get_children():
		if child.has_method("set_level") and child.has_method("current_placements"):
			return child
		var nested := _find_tester(child)
		if nested != null:
			return nested
	return null


# ---------------------------------------------------------------------------
# 夹具
# ---------------------------------------------------------------------------

func _enemy_stats(overrides: Dictionary = {}) -> Dictionary:
	var defaults: Dictionary = (_level.default_definitions() as Dictionary).get("warrior", {})
	var stats := defaults.duplicate(true)
	stats.merge(overrides, true)
	return stats


func _tester_level(max_units: int = 2, timeout: float = 30.0, seed_value: int = 7) -> Dictionary:
	var deployment: Array[String] = []
	for _row in 4:
		deployment.append("110000")
	var terrain: Array[String] = []
	for _row in 4:
		terrain.append("......")
	return {
		"schema_version": 2,
		"id": "e_ui",
		"name": "E UI 夹具",
		"description": "测试器用最小关卡",
		"map": {"width": 6, "height": 4, "deployment": deployment, "terrain": terrain},
		"rules": {"max_units": max_units, "timeout": timeout, "default_seed": seed_value},
		"enemy_templates": {
			"grunt": {
				"class_id": "warrior",
				"name": "木桩",
				"stats": _enemy_stats({"hp": 20.0, "damage": 0.0, "move_speed": 0.8, "range": 0.6}),
			},
		},
		"waves": [
			{"id": "w1", "name": "第一波", "enemies": [{"id": "e1", "template_id": "grunt", "cell": [5, 1]}]},
			{"id": "w2", "name": "第二波", "enemies": [{"id": "e2", "template_id": "grunt", "cell": [5, 2]}]},
		],
	}


func _legacy_level() -> Dictionary:
	return {
		"id": "legacy",
		"name": "旧格式",
		"map": {"width": 4, "height": 3, "deployment": ["1000", "1000", "1000"]},
		"rules": {"max_units": 2, "timeout": 30.0, "revives": 0, "revive_delay": 0.0, "default_seed": 0},
		"spawns": [{"id": "s1", "time": 0.0, "template_id": "grunt", "cell": [3, 1], "count": 1, "interval": 0.0}],
		"waves": [],
	}


# ---------------------------------------------------------------------------
# main.tscn / scene_host
# ---------------------------------------------------------------------------

func _check_main_scene_host() -> void:
	if not ResourceLoader.exists(MAIN_SCENE):
		_check("scene:main_exists", false, "缺少 " + MAIN_SCENE)
		return
	var packed = load(MAIN_SCENE)
	if not (packed is PackedScene):
		_check("scene:main_loads", false, "main.tscn 不是 PackedScene")
		return
	var scene = (packed as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await process_frame
	var tester := _find_tester(scene)
	_check("scene:main_embeds_tester", tester != null, "main.tscn 下找不到测试器")
	if tester == null:
		await _free_node(scene)
		return
	var set_errors: Array = tester.set_level(_tester_level())
	_check("scene:main_set_level", set_errors.is_empty(), _join(set_errors))
	_check("scene:main_phase_prep", String(tester.current_phase()) == "prep", String(tester.current_phase()))
	var place_errors: Array = tester.place_unit("warrior", Vector2i(0, 0))
	_check("scene:main_place", place_errors.is_empty(), _join(place_errors))
	await _free_node(scene)


# ---------------------------------------------------------------------------
# tester 主体
# ---------------------------------------------------------------------------

func _check_tester() -> void:
	var script := _load_script(TESTER_PATH)
	if script == null:
		_check("tester:loaded", false, "缺少 " + TESTER_PATH)
		return
	var instance = script.new()
	if not (instance is Control):
		_check("tester:control", false, "pve_v2_tester.gd 未返回 Control")
		return
	var tester: Control = instance
	root.add_child(tester)
	await process_frame
	await process_frame
	await process_frame

	var required := [
		"set_level", "get_level", "load_level_path", "load_roster_path", "save_roster_path",
		"current_phase", "current_placements", "current_snapshot", "start_battle",
		"set_draft_mode", "set_back_available", "request_back", "open_intel_preview",
	]
	var missing: Array[String] = []
	for method in required:
		if not tester.has_method(String(method)):
			missing.append(String(method))
	_check("tester:public_api", missing.is_empty(), _join(missing))
	if not missing.is_empty():
		await _free_node(tester)
		return

	var level := _tester_level()
	_check("tester:fixture_valid", (_level.validate(level) as Array).is_empty(), _join(_level.validate(level)))
	var set_errors: Array = tester.set_level(level)
	_check("tester:set_level", set_errors.is_empty(), _join(set_errors))
	_check("tester:phase_prep", String(tester.current_phase()) == "prep", String(tester.current_phase()))
	_check("tester:empty_roster", (tester.current_placements() as Array).is_empty(), str(tester.current_placements()))
	_check("tester:seed_default", int(tester.current_seed()) == 7, str(tester.current_seed()))

	var class_option := tester.find_child("ClassOption", true, false) as OptionButton
	var placement_board: Control = tester.get("_board")
	placement_board.emit_signal("cell_clicked", Vector2i(0, 0), MOUSE_BUTTON_LEFT)
	var first_roster: Array = tester.current_placements()
	_check("placement:default_class_matches_selector",
		class_option != null and class_option.selected == 0 and first_roster.size() == 1
		and first_roster[0].get("class_id") == "tank", str(first_roster))
	placement_board.emit_signal("cell_clicked", Vector2i(0, 0), MOUSE_BUTTON_RIGHT)

	var place_one: Array = tester.place_unit("warrior", Vector2i(0, 0))
	_check("place:legal", place_one.is_empty() and (tester.current_placements() as Array).size() == 1, _join(place_one))
	var duplicate: Array = tester.place_unit("warrior", Vector2i(0, 0))
	_check("place:one_per_cell", not duplicate.is_empty() and (tester.current_placements() as Array).size() == 1, _join(duplicate))
	var illegal: Array = tester.place_unit("warrior", Vector2i(3, 0))
	_check("place:deployment_only", not illegal.is_empty(), _join(illegal))
	var place_two: Array = tester.place_unit("mage", Vector2i(0, 1))
	_check("place:second", place_two.is_empty() and (tester.current_placements() as Array).size() == 2, _join(place_two))
	var over_cap: Array = tester.place_unit("warrior", Vector2i(0, 2))
	_check("place:cap", not over_cap.is_empty() and (tester.current_placements() as Array).size() == 2, _join(over_cap))

	_check_tester_roster(tester)
	_check_old_format_rejection(tester, level)
	await _check_battle_flow(tester)
	# 会话中的淡出进度必须实际连接到棋盘，而不是只在诊断中显示。
	var board: Control = tester.get("_board")
	for fade in [0.0, 0.5, 1.0, 0.5, 0.0]:
		tester.call("_apply_snapshot", {"units": [], "projectiles": [], "fade": fade})
		_check("transition:alpha_%.1f" % fade, is_equal_approx(board.self_modulate.a, 1.0 - fade))
	tester.call("_apply_snapshot", {"units": [], "projectiles": [], "fade": 1.0})
	tester.call("_on_reset_pressed")
	_check("transition:reset_visible", is_equal_approx(board.self_modulate.a, 1.0))
	await _free_node(tester)


func _check_fixed_deployment() -> void:
	var tester: Control = load(TESTER_PATH).new()
	root.add_child(tester)
	await process_frame

	var path := "res://tools/battle_lab/pve_v2/data/levels/intro_v2_07_hold_position.json"
	var roster_path := "user://pve_v2_ui_fixed_roster.json"
	_check("fixed:level_load", tester.load_level_path(path).is_empty())
	_check("fixed:melee_placed", tester.place_unit("warrior", Vector2i(3, 3)).is_empty())
	var option: CheckButton = tester.find_child("FixedOption", true, false)
	_check("fixed:disabled_for_melee", option != null and option.disabled)
	_check("fixed:archer_placed", tester.place_unit("archer", Vector2i(3, 2)).is_empty())
	_check("fixed:enabled_for_archer", option != null and not option.disabled)
	if option != null and tester.current_placements().size() == 2:
		option.button_pressed = true
		var id: String = tester.current_placements()[1].id
		tester._on_unit_dragged(id, Vector2i(1, 2))
		_check("fixed:drag_keeps_state", tester.current_placements()[1].get("fixed", false))
		_check("fixed:save", tester.save_roster_path(roster_path).is_empty())
		_check("fixed:reload", tester.load_roster_path(roster_path).is_empty())
		tester._on_cell_clicked(Vector2i(1, 2), MOUSE_BUTTON_LEFT)
		_check("fixed:checkbox_reload", option.button_pressed and not option.disabled)

		var sim = preload("res://tools/battle_lab/pve_v2/v2_sim.gd").new()
		var setup: Dictionary = _level.engine_setup(tester.get_level(), tester.current_placements())
		_check("fixed:wave_starts", sim.start_wave(setup, 0).is_empty())
		_check("fixed:preview_waits", sim.probe_unit(id).get("reason") == "fixed_wait")
		for i in 100:
			sim.step()
		_check("fixed:battle_position", sim.probe_unit(id).get("position") == Vector2(1.5, 2.5))

		option.button_pressed = false
		setup = _level.engine_setup(tester.get_level(), tester.current_placements())
		_check("fixed:unfixed_wave_starts", sim.start_wave(setup, 0).is_empty())
		_check("fixed:unfixed_preview_chases", sim.probe_unit(id).get("reason") != "fixed_wait")
		for i in 30:
			sim.step()
		_check("fixed:unfixed_battle_moves", sim.probe_unit(id).get("position") != Vector2(1.5, 2.5))
	_remove_file(roster_path)
	await _free_node(tester)


func _check_tester_roster(tester: Control) -> void:
	var path := "user://pve_v2_ui_roster.json"
	_remove_file(path)
	var level_before := _fingerprint(tester.get_level())
	var placements_before := _fingerprint(tester.current_placements())
	var save_errors: Array = tester.save_roster_path(path)
	_check("roster:save", save_errors.is_empty() and FileAccess.file_exists(path), _join(save_errors))
	_check("roster:level_untouched", _fingerprint(tester.get_level()) == level_before, "保存阵容改动了关卡")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var shape_ok := false
	if typeof(parsed) == TYPE_DICTIONARY:
		var doc: Dictionary = parsed
		var rows: Array = doc.get("placements", [])
		shape_ok = int(doc.get("schema_version", -1)) == 2 and String(doc.get("level_id", "")) == "e_ui" and rows.size() == 2
		if shape_ok and rows.size() == 2 and rows[0] is Dictionary:
			var row: Dictionary = rows[0]
			shape_ok = typeof(row.get("cell", null)) == TYPE_ARRAY
	_check("roster:json_shape", shape_ok, "阵容 JSON 不是 schema 2 / cell 形态")
	var load_errors: Array = tester.load_roster_path(path)
	_check("roster:load", load_errors.is_empty() and _fingerprint(tester.current_placements()) == placements_before, _join(load_errors))

	var bad_path := "user://pve_v2_ui_roster_bad.json"
	_remove_file(bad_path)
	var bad_file := FileAccess.open(bad_path, FileAccess.WRITE)
	if bad_file != null:
		bad_file.store_string(JSON.stringify({"schema_version": 1, "level_id": "e_ui", "placements": []}))
		bad_file.close()
	var after_before := _fingerprint(tester.current_placements())
	var bad_errors: Array = tester.load_roster_path(bad_path)
	_check("roster:bad_rejected", not bad_errors.is_empty(), _join(bad_errors))
	_check("roster:bad_preserves", _fingerprint(tester.current_placements()) == after_before, "失败加载改变了阵容")


func _check_old_format_rejection(tester: Control, level: Dictionary) -> void:
	var path := "user://pve_v2_ui_legacy.json"
	_remove_file(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_check("legacy:fixture", false, "无法写入旧格式夹具")
		return
	file.store_string(JSON.stringify(_legacy_level()))
	file.close()
	var level_before := _fingerprint(tester.get_level())
	var placements_before := _fingerprint(tester.current_placements())
	var errors: Array = tester.load_level_path(path)
	var text := _join(errors)
	_check("legacy:rejected", not errors.is_empty() and (text.contains("旧格式") or text.contains("schema")), text)
	_check("legacy:preserves", _fingerprint(tester.get_level()) == level_before and _fingerprint(tester.current_placements()) == placements_before, "旧格式加载改变了当前状态")
	# 重新装回本测试关卡（上面的夹具应被事务性拒绝，但防御性恢复）。
	if _fingerprint(tester.get_level()) != level_before:
		tester.set_level(level)


func _check_battle_flow(tester: Control) -> void:
	var start_button = tester.find_child("StartButton", true, false)
	var pause_button = tester.find_child("PauseButton", true, false)
	var step_button = tester.find_child("StepButton", true, false)
	var reset_button = tester.find_child("ResetButton", true, false)
	var retry_button = tester.find_child("RetryButton", true, false)
	var toggle = tester.find_child("LogToggleButton", true, false)
	_check("battle:nodes", start_button is Button and pause_button is Button and step_button is Button and reset_button is Button and retry_button is Button and toggle is Button, "缺少战斗按钮/日志开关")
	if not (start_button is Button and pause_button is Button and step_button is Button and reset_button is Button and retry_button is Button and toggle is Button):
		return

	var seed_before := int(tester.current_seed())
	var roster_before := _fingerprint(tester.current_placements())
	start_button.pressed.emit()
	await process_frame
	var start_ok := String(tester.current_phase()) == "running"
	_check("battle:starts", start_ok, String(tester.current_phase()) + " | " + _join(tester.current_snapshot().get("errors", [])))
	if not start_ok:
		return

	pause_button.pressed.emit()
	_check("battle:pause", String(tester.current_phase()) == "paused", String(tester.current_phase()))
	step_button.pressed.emit()
	await process_frame
	_check("battle:step_stays_paused", String(tester.current_phase()) == "paused", String(tester.current_phase()))

	toggle.pressed.emit()
	_check("log:expand_pauses", String(tester.current_phase()) == "paused", String(tester.current_phase()))
	toggle.pressed.emit()
	_check("log:collapse_stays_paused", String(tester.current_phase()) == "paused", String(tester.current_phase()))
	pause_button.pressed.emit()
	_check("log:manual_resume", String(tester.current_phase()) == "running", String(tester.current_phase()))

	reset_button.pressed.emit()
	_check("battle:reset_prep", String(tester.current_phase()) == "prep", String(tester.current_phase()))
	_check("battle:reset_roster_seed", int(tester.current_seed()) == seed_before and _fingerprint(tester.current_placements()) == roster_before, "重置后阵容或种子改变")

	retry_button.pressed.emit()
	await process_frame
	_check("battle:retry_runs", String(tester.current_phase()) == "running", String(tester.current_phase()))
	tester.close()
	tester.close()
	_check("battle:close_idempotent", true, "close() 连续两次未崩溃")
	reset_button.pressed.emit()
	_check("battle:reset_after_close", String(tester.current_phase()) == "prep", String(tester.current_phase()))

	# 结果可见性 API：结束前不得伪造结果。
	_check("battle:no_fake_result", not bool(tester.is_result_visible()) or String(tester.current_phase()) == "finished", "结束前暴露结果")


# ---------------------------------------------------------------------------
# 空阵容预览
# ---------------------------------------------------------------------------

func _check_preview_empty_roster() -> void:
	if not ResourceLoader.exists(PREVIEW_PATH):
		_check("preview:available", false, "缺少 " + PREVIEW_PATH)
		return
	var script := _load_script(TESTER_PATH)
	var tester: Control = script.new()
	root.add_child(tester)
	await process_frame
	await process_frame
	tester.set_level(_tester_level())
	_check("preview:prep_empty_roster", (tester.current_placements() as Array).is_empty(), "夹具不是空阵容")
	var errors: Array = tester.open_intel_preview()
	_check("preview:empty_roster_opens", errors.is_empty(), _join(errors))
	if errors.is_empty():
		var layer = tester.find_child("IntelPreviewLayer", true, false)
		_check("preview:layer_visible", layer != null and layer.visible, "预览覆盖层不可见")
		var preview = tester.find_child("IntelPreview", true, false)
		if preview != null and preview.has_method("get_state"):
			var state: Dictionary = preview.get_state()
			_check("preview:empty_state", int(state.get("wave_count", 0)) > 0 and (state.get("roster_ids", []) as Array).is_empty(), str(state.get("roster_ids", [])))
		tester.call("_close_intel_preview")
		await process_frame
		_check("preview:return_prep", String(tester.current_phase()) == "prep", String(tester.current_phase()))
	await _free_node(tester)


# ---------------------------------------------------------------------------
# 编辑器往返草稿
# ---------------------------------------------------------------------------

func _check_draft_roundtrip() -> void:
	var script := _load_script(TESTER_PATH)
	if script == null:
		return
	var first: Control = script.new()
	root.add_child(first)
	await process_frame
	await process_frame
	first.set_level(_tester_level())
	first.place_unit("warrior", Vector2i(0, 3))
	first.stash_draft()
	var expected := _fingerprint(first.current_placements())
	await _free_node(first)

	var second: Control = script.new()
	root.add_child(second)
	await process_frame
	await process_frame
	_check("draft:restored", String(second.get_level().get("id", "")) == "e_ui" and _fingerprint(second.current_placements()) == expected, "编辑器往返未恢复未保存阵容")
	second.call("clear_stashed_draft")
	await _free_node(second)


# ---------------------------------------------------------------------------
# editor.tscn（F 可能尚未落盘）
# ---------------------------------------------------------------------------

func _check_editor_scene_host() -> void:
	if not ResourceLoader.exists(EDITOR_SCENE):
		_check("editor:scene_exists", false, "缺少 " + EDITOR_SCENE)
		return
	var packed = load(EDITOR_SCENE)
	if not (packed is PackedScene):
		_check("editor:scene_loads", false, "editor.tscn 不是 PackedScene")
		return
	var scene = (packed as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await process_frame
	var editor := _find_editor(scene)
	var has_editor_script := ResourceLoader.exists(EDITOR_SCRIPT)
	if has_editor_script:
		_check("editor:script_embed", editor != null or _has_load_error(scene), "editor.tscn 既没嵌入编辑器也没显示错误")
	else:
		var error_label = scene.find_child("LoadErrorLabel", true, false)
		_check("editor:missing_shows_error", error_label is Label and not String(error_label.text).strip_edges().is_empty(), "缺少编辑器脚本时没有可见错误")
	if editor != null and has_editor_script:
		var load_errors: Array = editor.call("load_document", _tester_level())
		_check("editor:load_document", load_errors.is_empty(), _join(load_errors))
		_check("editor:has_back", editor.has_signal("back_requested"), "编辑器缺少 back_requested 信号")
	await _free_node(scene)


func _find_editor(parent: Node) -> Node:
	for child in parent.get_children():
		if child.has_method("get_document") and child.has_method("load_document"):
			return child
		var nested := _find_editor(child)
		if nested != null:
			return nested
	return null


func _has_load_error(parent: Node) -> bool:
	return parent.find_child("LoadErrorLabel", true, false) != null


# ---------------------------------------------------------------------------

func _finish() -> void:
	var failures: Array = []
	for entry in _checks:
		if not bool(entry.get("ok", false)):
			failures.append(entry)
	var result := {
		"checks": _checks.size(),
		"failures": failures,
		"passed": failures.is_empty(),
	}
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "", true))
		file.close()
	print("PvE v2 UI checks: %d, failures: %d" % [_checks.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)
