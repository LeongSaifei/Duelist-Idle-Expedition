extends SceneTree

## F_TESTS 独立 UI / 缓冲测试：PveTester、PveEditor、PvePreview、BufferedPlayback。
##
## 运行（root 统一执行，headless）：
##   godot --headless --path . --script tools/battle_lab/pve/tests/test_pve_ui.gd -- --out=user://pve_ui_report.json
##
## UI 断言优先走公开 API 与契约节点名；日志 300 条夹具用 _append_log 注入，
## 只读取 LogLabel 的可见文本，不检查私有缓冲结构。缓冲测试与同步 PveSim 对比，
## 覆盖 reset/close 后线程可再次启动，以及同种子确定性。

const LEVEL_PATH := "res://tools/battle_lab/pve/pve_level.gd"
const SIM_PATH := "res://tools/battle_lab/pve/pve_sim.gd"
const COMPAT_PATH := "res://tools/battle_lab/pve/compat_config.gd"
const TESTER_PATH := "res://tools/battle_lab/pve/pve_tester.gd"
const EDITOR_PATH := "res://tools/battle_lab/pve/pve_editor.gd"
const PREVIEW_PATH := "res://tools/battle_lab/pve/pve_preview.gd"
const PLAYBACK_PATH := "res://tools/battle_lab/pve/buffered_playback.gd"
const DEFAULT_OUT := "user://pve_ui_report.json"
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
	push_error("PvE UI 测试超过 35 秒未结束")
	quit(1)


func _run() -> void:
	if not _setup():
		_check("smoke_api", false, _load_error)
		_finish()
		return
	await _check_tester()
	await _check_editor()
	await _check_preview()
	await _check_buffer()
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


func _find_preview_node(parent: Node) -> Node:
	for child in parent.get_children():
		if child.has_signal("back_requested"):
			return child
		var nested := _find_preview_node(child)
		if nested != null:
			return nested
	return null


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


func _rules(timeout: float, seed_value: int = 7) -> Dictionary:
	return {
		"max_units": 4,
		"timeout": timeout,
		"revives": 0,
		"revive_delay": 0.0,
		"default_seed": seed_value,
	}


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
		"id": "f_ui",
		"name": "F UI 夹具",
		"map": map_data,
		"rules": rules,
		"enemy_templates": templates,
		"spawns": spawns,
	}
	if not waves.is_empty():
		level["waves"] = waves
	return level


func _tester_level() -> Dictionary:
	var enemy_over := {
		"hp": 1000.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	return _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(60.0, 7),
		{"grunt": {"class_id": "warrior", "stats": _stats("warrior", enemy_over)}},
		[_spawn("s1", 30.0, "grunt", Vector2i(3, 1))]
	)


func _preview_level(times: Array, waves: Array = []) -> Dictionary:
	var enemy_over := {
		"hp": 1.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var spawns: Array = []
	for index in range(times.size()):
		var wave_id := ""
		if not waves.is_empty():
			var wave: Dictionary = waves[index]
			wave_id = String(wave.get("id", ""))
		spawns.append(_spawn("s%d" % index, float(times[index]), "grunt", Vector2i(3, 1), 1, 0.0, wave_id))
	return _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(60.0, 7),
		{"grunt": {"class_id": "warrior", "stats": _stats("warrior", enemy_over)}},
		spawns, waves
	)


# ---------------------------------------------------------------------------
# Tester
# ---------------------------------------------------------------------------

func _check_tester() -> void:
	var script := _load_script(TESTER_PATH)
	if script == null:
		_check("tester:loaded", false, "缺少 " + TESTER_PATH)
		return
	var instance = script.new()
	if not instance is Control:
		_check("tester:control", false, "pve_tester.gd 未返回 Control")
		return
	var tester: Control = instance
	root.add_child(tester)
	await process_frame
	await process_frame
	tester.set_process(false)

	var required: Array = [
		"set_level", "get_level", "load_level_path", "load_roster_path", "save_roster_path",
		"current_phase", "current_placements", "current_snapshot", "current_seed", "place_unit",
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
	_check("tester:level_valid", _level.validate(level).is_empty(), _join(_level.validate(level)))
	var set_errors: Array = tester.set_level(level)
	_check("tester:set_level", set_errors.is_empty(), _join(set_errors))
	_check("tester:phase_prep", tester.current_phase() == "prep", tester.current_phase())
	_check("tester:empty_roster", tester.current_placements().is_empty(), str(tester.current_placements()))
	_check("tester:seed_default", tester.current_seed() == 7, str(tester.current_seed()))

	var place_errors: Array = tester.place_unit("warrior", Vector2i(0, 1))
	_check("tester:place_legal", place_errors.is_empty() and tester.current_placements().size() == 1, _join(place_errors))
	var illegal_errors: Array = tester.place_unit("warrior", Vector2i(3, 0))
	_check("tester:place_illegal_rejected", not illegal_errors.is_empty() and tester.current_placements().size() == 1, _join(illegal_errors))

	_check_tester_roster(tester)
	_check_tester_log(tester)
	await _check_tester_preview_and_battle(tester)
	_check_tester_no_speed(tester)
	await _free_node(tester)


func _check_tester_roster(tester: Control) -> void:
	var path := "user://pve_f_tests_roster.json"
	_remove_file(path)
	var level_before := _fingerprint(tester.get_level())
	var placements_before := _fingerprint(tester.current_placements())
	var save_errors: Array = tester.save_roster_path(path)
	_check("roster:save", save_errors.is_empty() and FileAccess.file_exists(path), _join(save_errors))
	_check("roster:level_untouched", _fingerprint(tester.get_level()) == level_before, "保存阵容改动了关卡")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var doc_ok := false
	if typeof(parsed) == TYPE_DICTIONARY:
		var doc: Dictionary = parsed
		var placements: Array = doc.get("placements", [])
		doc_ok = int(doc.get("schema_version", -1)) == 1 and String(doc.get("level_id", "")) == "f_ui" and placements.size() == 1
	_check("roster:json_shape", doc_ok, "阵容 JSON 字段不符合契约")
	_check("roster:still_one_placement", tester.current_placements().size() == 1, str(tester.current_placements().size()))

	var second_errors: Array = tester.place_unit("warrior", Vector2i(1, 1))
	_check("roster:place_second", second_errors.is_empty() and tester.current_placements().size() == 2, _join(second_errors))
	var load_errors: Array = tester.load_roster_path(path)
	var loaded: Array = tester.current_placements()
	var loaded_cell := Vector2i(-1, -1)
	if loaded.size() == 1 and typeof(loaded[0]) == TYPE_DICTIONARY:
		var unit: Dictionary = loaded[0]
		var position_value = unit.get("position", null)
		if typeof(position_value) == TYPE_VECTOR2:
			var position: Vector2 = position_value
			loaded_cell = Vector2i(int(floor(position.x)), int(floor(position.y)))
	_check("roster:load", load_errors.is_empty() and loaded.size() == 1 and loaded_cell == Vector2i(0, 1), _join(load_errors))
	_check("roster:restored_placements", _fingerprint(tester.current_placements()) == placements_before, "加载后阵容与保存前不同")

	var invalid_path := "user://pve_f_tests_roster_bad.json"
	_remove_file(invalid_path)
	var bad_file: FileAccess = FileAccess.open(invalid_path, FileAccess.WRITE)
	if bad_file == null:
		_check("roster:bad_fixture", false, "无法写入非法阵容夹具")
		return
	bad_file.store_string(JSON.stringify({"schema_version": 1, "level_id": "wrong_level", "placements": []}))
	bad_file.close()
	var after_before := _fingerprint(tester.current_placements())
	var bad_errors: Array = tester.load_roster_path(invalid_path)
	_check("roster:bad_load_rejected", not bad_errors.is_empty(), _join(bad_errors))
	_check("roster:bad_load_preserves", _fingerprint(tester.current_placements()) == after_before, "失败加载改变了当前阵容")


func _check_tester_log(tester: Control) -> void:
	var toggle = tester.find_child("LogToggleButton", true, false)
	var log_label = tester.find_child("LogLabel", true, false)
	var start_button = tester.find_child("StartButton", true, false)
	var pause_button = tester.find_child("PauseButton", true, false)
	_check("log:nodes", toggle is Button and log_label is RichTextLabel and start_button is Button and pause_button is Button, "缺少日志/开始/暂停节点")
	if not (toggle is Button and log_label is RichTextLabel and start_button is Button and pause_button is Button):
		return
	var compact_default := _count_lines(String(log_label.text))
	_check("log:default_at_most_10", compact_default <= 10, "默认可见行=%d" % compact_default)
	toggle.pressed.emit()
	_check("log:expand_blocks_start", tester.current_phase() == "prep" and start_button.disabled, "展开日志未锁开始")
	if not (tester.has_method("_clear_log") and tester.has_method("_append_log")):
		_check("log:fixture_api", false, "缺少 _clear_log/_append_log 测试夹具入口")
		return
	tester.call("_clear_log")
	for index in range(305):
		tester.call("_append_log", "记录-%03d" % index)
	var expanded_text := String(log_label.text)
	var expanded_lines := _count_lines(expanded_text)
	_check("log:expanded_cap_300", expanded_lines == 300 and expanded_text.begins_with("记录-005") and expanded_text.ends_with("记录-304"), "展开行=%d first=%s last=%s" % [expanded_lines, expanded_text.substr(0, 8), expanded_text.substr(expanded_text.length() - 8, 8)])
	toggle.pressed.emit()
	var compact_text := String(log_label.text)
	var compact_lines := _count_lines(compact_text)
	_check("log:compact_latest_10", compact_lines == 10 and compact_text.begins_with("记录-295") and compact_text.ends_with("记录-304"), "收起行=%d" % compact_lines)
	_check("log:collapse_leaves_prep", tester.current_phase() == "prep" and not start_button.disabled, "收起日志后准备阶段/开始按钮异常")


func _check_tester_preview_and_battle(tester: Control) -> void:
	var seed_before: int = tester.current_seed()
	var placements_before: String = _fingerprint(tester.current_placements())
	var level_before: String = _fingerprint(tester.get_level())
	if not tester.has_method("open_intel_preview"):
		_check("preview:tester_api", false, "Tester 缺少 open_intel_preview()")
		return
	var open_errors: Array = tester.open_intel_preview()
	_check("preview:only_in_prep", open_errors.is_empty() and tester.current_phase() == "prep", _join(open_errors))
	_check("preview:preserves_state", tester.current_seed() == seed_before and _fingerprint(tester.current_placements()) == placements_before and _fingerprint(tester.get_level()) == level_before, "打开预览改变了种子/阵容/关卡")
	var preview_node := _find_preview_node(tester)
	_check("preview:tester_node", preview_node != null, "Tester 下没有带 back_requested 的预览节点")
	if preview_node != null:
		preview_node.emit_signal("back_requested")
		await process_frame
		await process_frame
		_check("preview:return_preserves_state", tester.current_phase() == "prep" and tester.current_seed() == seed_before and _fingerprint(tester.current_placements()) == placements_before, "返回后种子/阵容/阶段改变")

	var start_button = tester.find_child("StartButton", true, false)
	var toggle = tester.find_child("LogToggleButton", true, false)
	var pause_button = tester.find_child("PauseButton", true, false)
	var reset_button = tester.find_child("ResetButton", true, false)
	if not (start_button is Button and toggle is Button and pause_button is Button and reset_button is Button):
		_check("battle:nodes", false, "缺少开始/日志/暂停/重置节点")
		return
	start_button.pressed.emit()
	var wait_start := Time.get_ticks_msec()
	while tester.current_phase() != "running" and Time.get_ticks_msec() - wait_start < 3000:
		await process_frame
	_check("battle:starts_running", tester.current_phase() == "running", tester.current_phase())
	if tester.current_phase() != "running":
		_check("battle:preview_locked", false, "战斗未进入 running，无法验证预览锁")
		reset_button.pressed.emit()
		return
	var locked_errors: Array = tester.open_intel_preview()
	_check("battle:preview_locked", not locked_errors.is_empty() and tester.current_phase() == "running", _join(locked_errors))

	toggle.pressed.emit()
	_check("log:expand_auto_pauses", tester.current_phase() == "paused", tester.current_phase())
	toggle.pressed.emit()
	_check("log:collapse_stays_paused", tester.current_phase() == "paused", tester.current_phase())
	pause_button.pressed.emit()
	_check("log:manual_resume", tester.current_phase() == "running", tester.current_phase())
	reset_button.pressed.emit()
	_check("battle:reset_returns_prep", tester.current_phase() == "prep", tester.current_phase())
	_check("battle:reset_keeps_seed_and_roster", tester.current_seed() == seed_before and _fingerprint(tester.current_placements()) == placements_before, "重置后种子或阵容改变")
	_check("battle:preview_available_after_reset", tester.can_preview_intel() if tester.has_method("can_preview_intel") else true, "重置回准备阶段后预览仍不可用")


func _check_tester_no_speed(tester: Control) -> void:
	var speed_nodes: Array = []
	_scan_speed_controls(tester, speed_nodes)
	var has_set_speed := tester.has_method("set_speed")
	_check("speed:no_combat_speed", speed_nodes.is_empty() and not has_set_speed, "发现倍速控件/接口：" + _join(speed_nodes))


func _scan_speed_controls(node: Node, found: Array) -> void:
	if node is Button:
		var button: Button = node
		var text := String(button.text).to_lower()
		if text.contains("0.5x") or text.contains("2x") or text.contains("4x") or text.contains("倍速") or text.contains("倍率"):
			found.append("%s:%s" % [node.name, button.text])
	if node is OptionButton:
		var option: OptionButton = node
		if String(option.name) == "SpeedOption":
			found.append("SpeedOption")
		for index in range(option.item_count):
			var item_text := String(option.get_item_text(index)).to_lower()
			if item_text.contains("0.5x") or item_text.contains("2x") or item_text.contains("4x"):
				found.append("%s[]=%s" % [node.name, option.get_item_text(index)])
	for child in node.get_children():
		_scan_speed_controls(child, found)


# ---------------------------------------------------------------------------
# Editor
# ---------------------------------------------------------------------------

func _check_editor() -> void:
	var script := _load_script(EDITOR_PATH)
	if script == null:
		_check("editor:loaded", false, "缺少 " + EDITOR_PATH)
		return
	var instance = script.new()
	if not instance is Control:
		_check("editor:control", false, "pve_editor.gd 未返回 Control")
		return
	var editor: Control = instance
	root.add_child(editor)
	await process_frame
	await process_frame
	await process_frame
	editor.set_process(false)
	var required: Array = ["load_document", "get_document", "try_save", "open_path", "can_preview_intel", "open_intel_preview"]
	var missing: Array[String] = []
	for method in required:
		if not editor.has_method(String(method)):
			missing.append(String(method))
	_check("editor:public_api", missing.is_empty(), _join(missing))
	if not missing.is_empty():
		await _free_node(editor)
		return

	var level := _tester_level()
	var load_errors: Array = editor.load_document(level)
	_check("editor:load_valid", load_errors.is_empty(), _join(load_errors))
	var doc: Dictionary = editor.get_document()
	_check("editor:doc_roundtrip", String(doc.get("id", "")) == "f_ui", str(doc.get("id", null)))
	_check("editor:preview_blocked_unsaved", not editor.can_preview_intel(), "未保存文档竟可预览")

	var path := "user://pve_f_tests_level.json"
	_remove_file(path)
	var save_errors: Array = editor.try_save(path)
	_check("editor:save_valid", save_errors.is_empty() and FileAccess.file_exists(path), _join(save_errors))
	_check("editor:preview_after_save", editor.can_preview_intel(), "保存后仍未开放预览")

	var other := _tester_level()
	other["id"] = "f_ui_other"
	var other_errors: Array = editor.load_document(other)
	_check("editor:load_other", other_errors.is_empty(), _join(other_errors))
	_check("editor:preview_blocked_after_new_draft", not editor.can_preview_intel(), "新内存草稿无路径却可预览")

	var seam_terrain: Array = ["....", ".#..", "..#.", "...."]
	var seam := _make_level(
		4, 4, ["1000", "1000", "1000", "1000"], seam_terrain, _rules(60.0, 7),
		{"grunt": {"class_id": "warrior", "stats": _stats("warrior", {"hp": 1.0, "damage": 0.0})}},
		[_spawn("s1", 0.0, "grunt", Vector2i(3, 3))]
	)
	var doc_before_seam := _fingerprint(editor.get_document())
	var seam_errors: Array = editor.load_document(seam)
	_check("editor:diagonal_seam_rejected", not seam_errors.is_empty(), _join(seam_errors))
	_check("editor:seam_preserves_draft", _fingerprint(editor.get_document()) == doc_before_seam, "拒绝对角缝时草稿被替换")

	var open_errors: Array = editor.open_path(path)
	_check("editor:open_saved", open_errors.is_empty() and editor.can_preview_intel(), _join(open_errors))
	var before_preview := _fingerprint(editor.get_document())
	var preview_errors: Array = editor.open_intel_preview()
	_check("editor:open_preview", preview_errors.is_empty(), _join(preview_errors))
	var preview_node := _find_preview_node(editor)
	_check("editor:preview_node", preview_node != null, "编辑器下没有带 back_requested 的预览节点")
	if preview_node != null:
		preview_node.emit_signal("back_requested")
		await process_frame
		await process_frame
		_check("editor:preview_return_keeps_doc", _fingerprint(editor.get_document()) == before_preview and editor.can_preview_intel(), "预览返回后文档/可预览状态改变")
	await _free_node(editor)


# ---------------------------------------------------------------------------
# Preview
# ---------------------------------------------------------------------------

func _check_preview() -> void:
	var script := _load_script(PREVIEW_PATH)
	if script == null:
		_check("preview:loaded", false, "缺少 " + PREVIEW_PATH)
		return
	var instance = script.new()
	if not instance is Control:
		_check("preview:control", false, "pve_preview.gd 未返回 Control")
		return
	var preview: Control = instance
	root.add_child(preview)
	await process_frame
	await process_frame
	preview.set_process(false)
	var required: Array = ["set_level", "get_state", "set_cursor", "set_wave", "current_time"]
	var missing: Array[String] = []
	for method in required:
		if not preview.has_method(String(method)):
			missing.append(String(method))
	_check("preview:public_api", missing.is_empty(), _join(missing))
	if not missing.is_empty():
		await _free_node(preview)
		return

	var zero_level := _preview_level([0.0])
	var zero_errors := _set_preview_level(preview, zero_level)
	_check("preview:set_zero_event", zero_errors.is_empty(), _join(zero_errors))
	var zero_state: Dictionary = preview.get_state()
	_check("preview:start_padding", _num_close(float(zero_state.get("preview_start", 0.0)), -0.2), str(zero_state.get("preview_start", null)))
	_check("preview:zero_duration", _num_close(float(zero_state.get("duration", -1.0)), 0.0), str(zero_state.get("duration", null)))
	_check("preview:end_padding_zero_event", _num_close(float(zero_state.get("preview_end", 0.0)), 0.2), str(zero_state.get("preview_end", null)))
	preview.set_cursor(0.1)
	_check("preview:zero_event_draggable", _num_close(preview.current_time(), 0.1), str(preview.current_time()))
	preview.set_cursor(0.5)
	_check("preview:cursor_clamp_end", _num_close(preview.current_time(), 0.2), str(preview.current_time()))
	preview.set_cursor(-0.5)
	_check("preview:cursor_clamp_start", _num_close(preview.current_time(), -0.2), str(preview.current_time()))

	var multi_level := _preview_level([0.0, 1.0])
	var multi_errors := _set_preview_level(preview, multi_level)
	_check("preview:set_multi_event", multi_errors.is_empty(), _join(multi_errors))
	var multi_state: Dictionary = preview.get_state()
	_check("preview:multi_duration", _num_close(float(multi_state.get("duration", -1.0)), 1.0), str(multi_state.get("duration", null)))
	_check("preview:multi_end_padding", _num_close(float(multi_state.get("preview_end", 0.0)), 1.2), str(multi_state.get("preview_end", null)))
	preview.set_cursor(9.0)
	_check("preview:multi_clamp", _num_close(preview.current_time(), 1.2), str(preview.current_time()))

	var waves: Array = [
		{"id": "a", "name": "A", "wait_after_clear": 0.2},
		{"id": "b", "name": "B", "wait_after_clear": 0.0},
	]
	var wave_level := _preview_level([0.0, 0.5], waves)
	var wave_errors := _set_preview_level(preview, wave_level)
	_check("preview:set_wave_level", wave_errors.is_empty(), _join(wave_errors))
	preview.set_wave(1)
	var wave_state: Dictionary = preview.get_state()
	_check("preview:wave_index", int(wave_state.get("wave_index", -1)) == 1, str(wave_state.get("wave_index", null)))
	_check("preview:wave_start_padding", _num_close(float(wave_state.get("preview_start", 0.0)), -0.2) and _num_close(preview.current_time(), -0.2), "wave_start=%s time=%s" % [str(wave_state.get("preview_start", null)), str(preview.current_time())])
	_check("preview:wave_duration_and_end", _num_close(float(wave_state.get("duration", -1.0)), 0.5) and _num_close(float(wave_state.get("preview_end", 0.0)), 0.7), "duration=%s end=%s" % [str(wave_state.get("duration", null)), str(wave_state.get("preview_end", null))])
	var bad_errors := _set_preview_level(preview, {"bad": true})
	var after_state: Dictionary = preview.get_state()
	var after_level_value = after_state.get("level", {})
	var after_id := ""
	if typeof(after_level_value) == TYPE_DICTIONARY:
		var after_level: Dictionary = after_level_value
		after_id = String(after_level.get("id", ""))
	_check("preview:invalid_preserves", not bad_errors.is_empty() and after_id == "f_ui", _join(bad_errors))
	await _free_node(preview)


func _set_preview_level(preview: Control, level: Dictionary) -> Array:
	var method := "set_context" if preview.has_method("set_context") else "set_level"
	var raw = preview.call(method, level, [])
	var errors: Array = []
	if raw is Array:
		errors = raw
	return errors


func _num_close(a: float, b: float, tolerance: float = 1e-6) -> bool:
	return is_finite(a) and is_finite(b) and absf(a - b) <= tolerance


# ---------------------------------------------------------------------------
# BufferedPlayback
# ---------------------------------------------------------------------------

func _check_buffer() -> void:
	var script := _load_script(PLAYBACK_PATH)
	if script == null:
		_check("buffer:loaded", false, "缺少 " + PLAYBACK_PATH)
		return
	var instance = script.new()
	if instance == null:
		_check("buffer:instance", false, "无法实例化 buffered_playback.gd")
		return
	var playback = instance
	var required: Array = ["begin_level", "advance", "pause", "resume", "single_step", "reset", "close", "status", "snapshot", "drain_events", "get_result", "get_errors", "diagnostics"]
	var missing: Array[String] = []
	for method in required:
		if not playback.has_method(String(method)):
			missing.append(String(method))
	_check("buffer:public_api", missing.is_empty(), _join(missing))
	if not missing.is_empty():
		return

	var enemy_over := {
		"hp": 1.0, "damage": 0.0, "range": 0.45, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var player_over := {
		"hp": 100.0, "damage": 1000.0, "range": 20.0, "attack_interval": 1.2,
		"windup": 0.0, "backswing": 0.0, "move_speed": 1.5,
	}
	var level := _make_level(
		4, 3, ["1100", "1100", "1100"], [], _rules(10.0, 424242),
		{"foe": {"class_id": "warrior", "stats": _stats("warrior", enemy_over)}},
		[_spawn("only", 0.1, "foe", Vector2i(3, 1))]
	)
	var roster: Array = [{
		"id": "p1", "team": "red", "class_id": "warrior",
		"position": Vector2(0.5, 1.5),
	}]
	var definitions := _defs("warrior", player_over)
	var options := {"random_seed": 424242}
	var errors: Array = playback.begin_level(level, roster, definitions, options)
	_check("buffer:begin", errors.is_empty(), _join(errors))
	if not errors.is_empty():
		return
	_check("buffer:no_result_before_finish", String(playback.get_result()) == "", "未结束就暴露结果")
	var installed := await _pump_buffer_initial(playback)
	_check("buffer:tick0_installed_without_packet", installed and int(_pb_snapshot(playback).get("tick", -1)) == 0, "首帧未只安装 tick0")
	var first_run := await _pump_buffer(playback)
	var first_status := String(first_run.get("status", ""))
	var packets: Array = first_run.get("packets", [])
	_check("buffer:finishes", first_status == "finished", first_status)
	_check("buffer:returns_result_after_finish", String(playback.get_result()) == "victory", String(playback.get_result()))
	var ticks: Array = []
	for raw in packets:
		if raw is Dictionary:
			var packet: Dictionary = raw
			ticks.append(int(packet.get("tick", -1)))
	var contiguous := ticks.size() > 0 and int(ticks[0]) == 1
	for index in range(1, ticks.size()):
		if int(ticks[index]) != int(ticks[index - 1]) + 1:
			contiguous = false
	_check("buffer:contiguous_packets_no_tick0", contiguous and not ticks.has(0), "ticks=%s" % _join(ticks))

	var sync_sim = _sim_script.new()
	var sync_errors: Array = sync_sim.start_level(level, roster, definitions, options)
	_check("buffer:sync_start", sync_errors.is_empty(), _join(sync_errors))
	var final_tick := int(_pb_snapshot(playback).get("tick", 0))
	for _index in range(final_tick):
		sync_sim.step()
	var snapshot_match := _fingerprint(_pb_snapshot(playback)) == _fingerprint(sync_sim.snapshot())
	_check("buffer:matches_sync_snapshot", snapshot_match, "缓冲快照与同步模拟不同")
	var buffered_events: Array = playback.drain_events()
	var sync_events: Array = sync_sim.drain_events()
	_check("buffer:matches_sync_events", _fingerprint(buffered_events) == _fingerprint(sync_events), "缓冲事件与同步模拟不同")
	_check("buffer:no_errors", playback.get_errors().is_empty(), _join(playback.get_errors()))

	var first_fingerprint := _fingerprint(_pb_snapshot(playback))
	playback.reset()
	_check("buffer:reset_stops", _pb_status_is(playback, "stopped") and _pb_snapshot(playback).is_empty(), _pb_status(playback))
	var second_errors: Array = playback.begin_level(level, roster, definitions, options)
	_check("buffer:begin_after_reset", second_errors.is_empty(), _join(second_errors))
	var second_installed := await _pump_buffer_initial(playback)
	var second_run := await _pump_buffer(playback)
	_check("buffer:same_seed_deterministic", second_installed and String(second_run.get("status", "")) == "finished" and _fingerprint(_pb_snapshot(playback)) == first_fingerprint, "同种子第二次重放不同")
	playback.close()
	_check("buffer:close_stops", _pb_status_is(playback, "stopped") and _pb_snapshot(playback).is_empty(), _pb_status(playback))
	playback.close()
	_check("buffer:close_idempotent", _pb_status_is(playback, "stopped"), _pb_status(playback))
	var third_errors: Array = playback.begin_level(level, roster, definitions, options)
	_check("buffer:begin_after_close", third_errors.is_empty(), _join(third_errors))
	var third_installed := await _pump_buffer_initial(playback)
	_check("buffer:thread_reusable", third_installed, "close 后不能再次安装 tick0")
	playback.close()
	_check("buffer:final_close", _pb_status_is(playback, "stopped"), _pb_status(playback))


func _pump_buffer_initial(playback) -> bool:
	var guard := 0
	while guard < 400:
		var packets: Array = playback.advance(0.0)
		if not packets.is_empty():
			_check("buffer:no_packet_before_tick0", false, "tick0 前收到包")
			return false
		var status := _pb_status(playback)
		if status == "error" or status == "finished" or status == "stopped":
			return false
		if int(_pb_snapshot(playback).get("tick", -1)) == 0 and (status == "playing" or status == "paused"):
			return true
		await process_frame
		guard += 1
	return false


func _pump_buffer(playback) -> Dictionary:
	var packets: Array = []
	var guard := 0
	while guard < 800:
		var status := _pb_status(playback)
		if status == "finished" or status == "error" or status == "stopped":
			break
		var batch: Array = playback.advance(0.25)
		if not batch.is_empty():
			packets.append_array(batch)
		else:
			await process_frame
		guard += 1
	return {"packets": packets, "status": _pb_status(playback)}


func _pb_snapshot(playback) -> Dictionary:
	var raw = playback.snapshot()
	if raw is Dictionary:
		var snapshot: Dictionary = raw
		return snapshot
	return {}


func _pb_status(playback) -> String:
	if playback.has_method("status"):
		return String(playback.call("status"))
	if playback.has_method("get_status"):
		return String(playback.call("get_status"))
	return ""


func _pb_status_is(playback, expected: String) -> bool:
	return _pb_status(playback) == expected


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
		"suite": "pve_ui",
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
		push_error("无法写入 PvE UI 报告 %s（error=%s）" % [_out_path, FileAccess.get_open_error()])
	else:
		file.store_string(JSON.stringify(report, "  ", true))
		file.close()
	print("PvE UI: %d/%d checks passed in %d ms" % [passed, total, duration])
	print("PvE UI report: %s" % _out_path)
	if not failed_names.is_empty():
		print("PvE UI failed: %s" % _join(failed_names))
	quit(0 if bool(report["ok"]) else 1)
