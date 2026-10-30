extends SceneTree

## PvE v2 编辑器黑盒测试（worker F）。
##
## 只通过公开 API 驱动 pve_v2_editor.gd：载入/保存/JSON 往返、画笔与波次编辑、
## 模板数值、规则、事务性载入、脏草稿确认与 can_preview_intel 门禁。
## 空阵容预览（编辑器文档没有我方阵容）必须可用且不报错。
##
## 运行：
##   powershell -NoProfile -ExecutionPolicy Bypass -File tools/battle_lab/pve_v2/tests/run_v2_tests.ps1 -Case test_v2_editor

const V2Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const EDITOR_PATH := "res://tools/battle_lab/pve_v2/pve_v2_editor.gd"
const ROUNDTRIP_PATH := "user://test_v2_editor_roundtrip.json"
const DEFAULT_OUT := "user://test_v2_editor.json"

var _editor = null
var _checks := 0
var _failures: Array[String] = []
var _back_count := 0
var _out_path := DEFAULT_OUT


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var text := String(arg)
		if text.begins_with("--out="):
			var candidate := text.substr(6).strip_edges()
			if not candidate.is_empty():
				_out_path = candidate
	call_deferred("_run")


func _run() -> void:
	await _setup()
	if _editor == null:
		_finish()
		return
	_check_api()
	_check_default_document()
	_check_get_document_isolated()
	_check_deployment_rules()
	_check_duplicate_and_cross_wave()
	_check_seam_rules()
	_check_fixed_cell_rules()
	_check_rule_editing()
	_check_template_editing()
	_check_wave_operations()
	_check_invalid_load_transactional()
	_check_save_and_open_roundtrip()
	_check_preview_gate()
	await _check_dirty_discard()
	_cleanup()
	_finish()


# --------------------------------------------------------------------------
# 框架
# --------------------------------------------------------------------------

func _check(name: String, ok: bool, detail: String = "") -> void:
	_checks += 1
	if ok:
		return
	var text := name
	if not detail.is_empty():
		text += " :: " + detail
	_failures.append(text)
	print("FAIL " + text)


func _finish() -> void:
	var report := {"checks": _checks, "failures": _failures, "passed": _failures.is_empty()}
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "  ", true))
		file.close()
	print("TEST_V2_EDITOR checks=%d failures=%d" % [_checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _setup() -> void:
	var script = load(EDITOR_PATH)
	if not (script is Script):
		_check("editor_script_loads", false, "load() 未返回 Script: %s" % EDITOR_PATH)
		return
	var instance = (script as Script).new()
	if not (instance is Control):
		_check("editor_is_control", false, "实例不是 Control")
		if instance is Node:
			(instance as Node).free()
		return
	_editor = instance
	root.add_child(_editor)
	await process_frame
	await process_frame
	_check("editor_is_control", true)


func _cleanup() -> void:
	if _editor != null:
		_editor.free()
		_editor = null
	await process_frame


func _on_back_requested() -> void:
	_back_count += 1


func _contains(messages: Array, needle: String) -> bool:
	for message in messages:
		if String(message).find(needle) >= 0:
			return true
	return false


func _signature() -> String:
	return JSON.stringify(_editor.get_document())


func _reload_default() -> void:
	var errors: Array = _editor.load_document(V2Level.default_level())
	_check("reload_default", errors.is_empty(), str(errors))


func _cell_from_array(value: Variant) -> Vector2i:
	if value is Array:
		var values: Array = value
		if values.size() == 2:
			return Vector2i(int(values[0]), int(values[1]))
	return Vector2i.ZERO


func _doc_rule(key: String) -> Variant:
	var doc: Dictionary = _editor.get_document()
	var rules: Dictionary = doc.get("rules", {})
	return rules.get(key, null)


func _enemy_ids(doc: Dictionary) -> Array:
	var ids: Array = []
	for wave in (doc.get("waves", []) as Array):
		for enemy in (((wave as Dictionary).get("enemies", [])) as Array):
			ids.append(String((enemy as Dictionary).get("id", "")))
	return ids


func _unique(values: Array) -> Array:
	var seen: Array = []
	for value in values:
		if not seen.has(value):
			seen.append(value)
	return seen


func _find_discard_dialog() -> ConfirmationDialog:
	for node in _editor.find_children("*", "ConfirmationDialog", true, false):
		return node as ConfirmationDialog
	return null


# --------------------------------------------------------------------------
# 用例
# --------------------------------------------------------------------------

func _check_api() -> void:
	var required := [
		"get_document", "load_document", "try_save", "open_path", "request_back",
		"is_dirty", "can_preview_intel", "open_intel_preview",
	]
	var missing: Array[String] = []
	for method in required:
		if not _editor.has_method(String(method)):
			missing.append(String(method))
	_check("public_api_complete", missing.is_empty(), ", ".join(missing))
	_check("back_requested_signal", _editor.has_signal("back_requested"))


func _check_default_document() -> void:
	var doc: Dictionary = _editor.get_document()
	_check("default_document_nonempty", not doc.is_empty())
	var errors := V2Level.validate(doc)
	_check("default_document_valid", errors.is_empty(), str(errors))
	var waves: Array = doc.get("waves", [])
	_check("default_document_waves", waves.size() == 1, str(waves.size()))
	var map_data: Dictionary = doc.get("map", {})
	var terrain: Array = map_data.get("terrain", [])
	_check("default_document_terrain_materialized", terrain.size() == int(map_data.get("height", 0)), str(terrain.size()))
	_check("default_document_clean", not _editor.is_dirty())
	_check("default_document_not_previewable", not _editor.can_preview_intel())


func _check_get_document_isolated() -> void:
	var copy: Dictionary = _editor.get_document()
	copy["name"] = "外部篡改"
	var fresh: Dictionary = _editor.get_document()
	_check("get_document_returns_copy", String(fresh.get("name", "")) != "外部篡改")


func _check_deployment_rules() -> void:
	_reload_default()
	var before := _signature()
	var errors: Array = _editor.place_enemy(0, Vector2i(0, 0), "grunt")
	_check("enemy_on_deployment_rejected", not errors.is_empty() and _contains(errors, "部署区"), str(errors))
	_check("enemy_on_deployment_doc_unchanged", _signature() == before)
	var wall_errors: Array = _editor.paint_terrain(Vector2i(0, 0), "#")
	_check("wall_on_deployment_rejected", not wall_errors.is_empty(), str(wall_errors))
	_check("wall_on_deployment_doc_unchanged", _signature() == before)
	var shrink: Array = _editor.paint_deployment(Vector2i(0, 0), "0")
	_check("deployment_shrink_ok", shrink.is_empty(), str(shrink))
	var place: Array = _editor.place_enemy(0, Vector2i(0, 0), "grunt")
	_check("enemy_on_former_deployment_ok", place.is_empty(), str(place))
	var sig := _signature()
	var expand: Array = _editor.paint_deployment(Vector2i(6, 3), "1")
	_check("deployment_onto_enemy_rejected", not expand.is_empty() and _contains(expand, "部署"), str(expand))
	_check("deployment_onto_enemy_doc_unchanged", _signature() == sig)


func _check_duplicate_and_cross_wave() -> void:
	_reload_default()
	var before := _signature()
	var duplicate: Array = _editor.place_enemy(0, Vector2i(6, 3), "grunt")
	_check("duplicate_cell_rejected", not duplicate.is_empty() and _contains(duplicate, "已有敌人"), str(duplicate))
	_check("duplicate_cell_doc_unchanged", _signature() == before)
	var added: Array = _editor.add_wave()
	_check("add_wave_ok", added.is_empty(), str(added))
	_check("add_wave_count", _editor.get_wave_count() == 2, str(_editor.get_wave_count()))
	_check("add_wave_selects_new", _editor.get_wave_index() == 1, str(_editor.get_wave_index()))
	var doc: Dictionary = _editor.get_document()
	var waves: Array = doc.get("waves", [])
	_check("add_wave_default_enemy", ((waves[1] as Dictionary).get("enemies", []) as Array).size() == 1)
	var ids := _enemy_ids(doc)
	_check("add_wave_ids_unique", ids.size() == _unique(ids).size(), str(ids))
	var cross: Array = _editor.place_enemy(1, Vector2i(6, 3), "grunt")
	_check("cross_wave_reuse_ok", cross.is_empty(), str(cross))
	var cross_doc: Dictionary = _editor.get_document()
	var cross_waves: Array = cross_doc.get("waves", [])
	var cells: Array = []
	for enemy in (((cross_waves[1] as Dictionary).get("enemies", [])) as Array):
		cells.append(_cell_from_array((enemy as Dictionary).get("cell", [])))
	_check("cross_wave_cell_present", cells.has(Vector2i(6, 3)), str(cells))


func _check_seam_rules() -> void:
	_reload_default()
	var first: Array = _editor.paint_terrain(Vector2i(4, 0), "#")
	_check("single_wall_ok", first.is_empty(), str(first))
	var before := _signature()
	var seam: Array = _editor.paint_terrain(Vector2i(5, 1), "#")
	_check("diagonal_seam_rejected", not seam.is_empty() and _contains(seam, "对角缝"), str(seam))
	_check("diagonal_seam_doc_unchanged", _signature() == before)
	var doc: Dictionary = _editor.get_document()
	var map_data: Dictionary = doc.get("map", {})
	var terrain: Array = map_data.get("terrain", [])
	_check("diagonal_seam_cell_still_floor", String(terrain[1]).substr(5, 1) == ".", String(terrain[1]))


func _check_fixed_cell_rules() -> void:
	_reload_default()
	var painted: Array = _editor.paint_terrain(Vector2i(6, 0), "F")
	_check("paint_fixed_cell_ok", painted.is_empty(), str(painted))
	var before := _signature()
	var bad: Array = _editor.place_enemy(0, Vector2i(6, 0), "grunt")
	_check("non_ranged_on_fixed_cell_rejected", not bad.is_empty() and _contains(bad, "固定远程位"), str(bad))
	_check("non_ranged_on_fixed_cell_doc_unchanged", _signature() == before)


func _check_rule_editing() -> void:
	_reload_default()
	var ok: Array = _editor.set_rule("max_units", 3)
	_check("rule_max_units_ok", ok.is_empty() and int(_doc_rule("max_units")) == 3, str(ok))
	var before := _signature()
	var bad: Array = _editor.set_rule("max_units", 0)
	_check("rule_max_units_rejected", not bad.is_empty(), str(bad))
	_check("rule_max_units_doc_unchanged", _signature() == before)
	var timeout_ok: Array = _editor.set_rule("timeout", 90.0)
	_check("rule_timeout_ok", timeout_ok.is_empty() and is_equal_approx(float(_doc_rule("timeout")), 90.0), str(timeout_ok))
	var timeout_bad: Array = _editor.set_rule("timeout", 0.0)
	_check("rule_timeout_rejected", not timeout_bad.is_empty(), str(timeout_bad))
	_check("rule_timeout_kept", is_equal_approx(float(_doc_rule("timeout")), 90.0))
	var seed_ok: Array = _editor.set_rule("default_seed", 11)
	_check("rule_seed_ok", seed_ok.is_empty() and int(_doc_rule("default_seed")) == 11, str(seed_ok))
	var id_before := String((_editor.get_document() as Dictionary).get("id", ""))
	var bad_id: Array = _editor.set_header("id", "")
	_check("empty_level_id_rejected", not bad_id.is_empty(), str(bad_id))
	_check("empty_level_id_kept", String((_editor.get_document() as Dictionary).get("id", "")) == id_before)
	var name_ok: Array = _editor.set_header("name", "改名关卡")
	_check("level_name_ok", name_ok.is_empty() and String((_editor.get_document() as Dictionary).get("name", "")) == "改名关卡", str(name_ok))
	var desc_ok: Array = _editor.set_header("description", "说明文本")
	_check("level_description_ok", desc_ok.is_empty(), str(desc_ok))


func _check_template_editing() -> void:
	_reload_default()
	var hp_before := float(V2Level.template_stats(_editor.get_document(), "grunt").get("hp", 0.0))
	var ok: Array = _editor.set_template_stat("grunt", "hp", 77.0)
	var hp_after := float(V2Level.template_stats(_editor.get_document(), "grunt").get("hp", 0.0))
	_check("template_stat_ok", ok.is_empty() and is_equal_approx(hp_after, 77.0), str(ok) + " hp_before=%s" % str(hp_before))
	var before := _signature()
	var zero: Array = _editor.set_template_stat("grunt", "hp", 0.0)
	_check("template_hp_zero_rejected", not zero.is_empty() and _signature() == before, str(zero))
	var unknown_field: Array = _editor.set_template_stat("grunt", "not_a_field", 1.0)
	_check("template_unknown_field_rejected", not unknown_field.is_empty(), str(unknown_field))
	var unknown_template: Array = _editor.set_template_stat("nope", "hp", 1.0)
	_check("template_unknown_id_rejected", not unknown_template.is_empty(), str(unknown_template))
	var class_ok: Array = _editor.set_template_class("grunt", "archer")
	var templates: Dictionary = (_editor.get_document() as Dictionary).get("enemy_templates", {})
	var grunt: Dictionary = templates.get("grunt", {})
	_check("template_class_ok", class_ok.is_empty() and String(grunt.get("class_id", "")) == "archer", str(class_ok))
	var class_bad: Array = _editor.set_template_class("grunt", "not_a_class")
	_check("template_class_invalid_rejected", not class_bad.is_empty(), str(class_bad))
	var text: String = _editor.get_template_stats_text("grunt")
	_check("template_preview_numbers", text.find("hp") >= 0 and text.find("每秒伤害") >= 0 and text.find("受击半径") >= 0, text.substr(0, 120))


func _check_wave_operations() -> void:
	_reload_default()
	var added: Array = _editor.add_wave()
	_check("wave_add_ok", added.is_empty() and _editor.get_wave_count() == 2, str(added))
	var rename: Array = _editor.set_wave_name(1, "第二波改名")
	var renamed_doc: Dictionary = _editor.get_document()
	var renamed_waves: Array = renamed_doc.get("waves", [])
	_check("wave_rename_ok", rename.is_empty() and String((renamed_waves[1] as Dictionary).get("name", "")) == "第二波改名", str(rename))
	var up: Array = _editor.move_wave(1, -1)
	var up_waves: Array = (_editor.get_document() as Dictionary).get("waves", [])
	_check("wave_move_up_ok", up.is_empty() and String((up_waves[0] as Dictionary).get("name", "")) == "第二波改名" and _editor.get_wave_index() == 0, str(up))
	var down: Array = _editor.move_wave(0, 1)
	_check("wave_move_down_ok", down.is_empty() and _editor.get_wave_index() == 1, str(down))
	var removed: Array = _editor.remove_wave(1)
	_check("wave_remove_ok", removed.is_empty() and _editor.get_wave_count() == 1, str(removed))
	var last: Array = _editor.remove_wave(0)
	_check("wave_remove_last_rejected", not last.is_empty() and _editor.get_wave_count() == 1, str(last))
	var bad_name: Array = _editor.set_wave_name(5, "x")
	_check("wave_bad_index_rejected", not bad_name.is_empty(), str(bad_name))
	var bad_move: Array = _editor.move_wave(0, -1)
	_check("wave_bad_move_rejected", not bad_move.is_empty(), str(bad_move))


func _check_invalid_load_transactional() -> void:
	_reload_default()
	var before := _signature()
	var duplicated := V2Level.default_level()
	var dup_waves: Array = duplicated["waves"]
	var dup_wave: Dictionary = dup_waves[0]
	var dup_enemies: Array = dup_wave["enemies"]
	dup_enemies.append({"id": "e2", "template_id": "grunt", "cell": [6, 3]})
	dup_wave["enemies"] = dup_enemies
	dup_waves[0] = dup_wave
	duplicated["waves"] = dup_waves
	var errors: Array = _editor.load_document(duplicated)
	_check("invalid_load_rejected", not errors.is_empty() and _contains(errors, "同一格"), str(errors))
	_check("invalid_load_doc_unchanged", _signature() == before)
	var legacy := V2Level.default_level()
	legacy["schema_version"] = 1
	var legacy_errors: Array = _editor.load_document(legacy)
	_check("legacy_load_rejected", not legacy_errors.is_empty() and _contains(legacy_errors, "旧格式"), str(legacy_errors))
	_check("legacy_load_doc_unchanged", _signature() == before)


func _check_save_and_open_roundtrip() -> void:
	_reload_default()
	var save_errors: Array = _editor.try_save(ROUNDTRIP_PATH)
	_check("try_save_ok", save_errors.is_empty(), str(save_errors))
	_check("try_save_marks_clean", not _editor.is_dirty())
	_check("try_save_enables_preview", _editor.can_preview_intel())
	_check("try_save_creates_file", FileAccess.file_exists(ROUNDTRIP_PATH))
	var saved := _signature()
	var edit: Array = _editor.set_wave_name(0, "往返前改名")
	_check("roundtrip_edit_ok", edit.is_empty(), str(edit))
	_check("roundtrip_edit_dirty", _editor.is_dirty() and not _editor.can_preview_intel())
	var open_errors: Array = _editor.open_path(ROUNDTRIP_PATH)
	_check("open_path_ok", open_errors.is_empty(), str(open_errors))
	_check("open_path_restores_document", _signature() == saved)
	_check("open_path_marks_clean", not _editor.is_dirty() and _editor.can_preview_intel())
	var missing_errors: Array = _editor.open_path("user://__missing_v2_level__.json")
	_check("open_missing_rejected", not missing_errors.is_empty(), str(missing_errors))
	_check("open_missing_doc_unchanged", _signature() == saved)
	var empty_save: Array = _editor.try_save("")
	_check("save_empty_path_rejected", not empty_save.is_empty(), str(empty_save))
	_check("save_empty_path_keeps_preview", _editor.can_preview_intel())


func _check_preview_gate() -> void:
	_check("preview_available_after_save", _editor.can_preview_intel(), "需要 saved+clean")
	var preview_errors: Array = _editor.open_intel_preview()
	_check("empty_roster_preview_ok", preview_errors.is_empty(), str(preview_errors))
	_check("preview_overlay_open", _editor.is_preview_open())
	_editor.close_intel_preview()
	_check("preview_overlay_closed", not _editor.is_preview_open())
	var edit: Array = _editor.set_wave_name(0, "预览后改名")
	_check("preview_edit_ok", edit.is_empty(), str(edit))
	_check("preview_blocked_when_dirty", not _editor.can_preview_intel())
	var blocked: Array = _editor.open_intel_preview()
	_check("preview_blocked_returns_error", not blocked.is_empty() and _contains(blocked, "已保存"), str(blocked))
	_check("preview_blocked_not_open", not _editor.is_preview_open())
	_reload_default()
	_check("preview_blocked_after_memory_load", not _editor.can_preview_intel())


func _check_dirty_discard() -> void:
	_reload_default()
	_back_count = 0
	if not _editor.back_requested.is_connected(_on_back_requested):
		_editor.back_requested.connect(_on_back_requested)
	_editor.request_back()
	_check("back_clean_emits", _back_count == 1, str(_back_count))
	_check("back_clean_no_dialog", not _editor.has_pending_discard_confirmation())
	var edit: Array = _editor.set_wave_name(0, "脏草稿")
	_check("dirty_edit_ok", edit.is_empty(), str(edit))
	_check("dirty_flag_set", _editor.is_dirty())
	_editor.request_back()
	await process_frame
	_check("dirty_back_no_emit", _back_count == 1, str(_back_count))
	_check("dirty_back_shows_dialog", _editor.has_pending_discard_confirmation())
	var dialog := _find_discard_dialog()
	_check("discard_dialog_is_confirmation", dialog != null)
	if dialog != null:
		dialog.canceled.emit()
	await process_frame
	_check("discard_cancel_keeps_dirty", _editor.is_dirty())
	_check("discard_cancel_no_emit", _back_count == 1, str(_back_count))
	_check("discard_cancel_hides_dialog", not _editor.has_pending_discard_confirmation())
	_editor.request_back()
	await process_frame
	_check("dirty_back_shows_dialog_again", _editor.has_pending_discard_confirmation())
	var dialog_again := _find_discard_dialog()
	if dialog_again != null:
		dialog_again.confirmed.emit()
	await process_frame
	_check("discard_confirm_emits", _back_count == 2, str(_back_count))
	_check("discard_confirm_clears_dirty", not _editor.is_dirty())
	_check("discard_confirm_hides_dialog", not _editor.has_pending_discard_confirmation())
	_editor.request_back()
	_check("back_clean_after_discard", _back_count == 3, str(_back_count))
