class_name GameModalController
extends RefCounted
## Modal dialog presentation, focus trapping/restoration, archive meta summary, and import/export prompts.
## Stateless collaborator operating on GameView (zero RefCounted back-references).

const UI = preload("res://scripts/views/ui_theme.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")


static func show_modal(view: Control, title: String, body: String, accept := "知道了", callback := Callable(), cancel := false, receipt := false) -> void:
	var refs: Dictionary = view.refs
	refs.offline_receipt.visible = receipt
	refs.modal_body.visible = not receipt
	UI.Typography.apply(refs.modal_title, &"heading" if receipt else &"display")
	if receipt:
		if is_instance_valid(view.camp_dock) and refs.offline_receipt.has_method("set_camp_context"):
			var c_lv := int(view.presentation.get("camp", {}).get("level", maxi(1, view.camp_dock.headquarters_level)))
			refs.offline_receipt.set_camp_context(
				view.camp_dock.daylight,
				int(view.camp_dock.conditions.get("season", 0)),
				c_lv,
				float(view.camp_dock.weather.snow_depth.y),
				int(view.camp_dock.conditions.get("weather", 0))
			)
		if refs.offline_receipt.has_method("set_party_context") and view.character_library != null:
			var party_visuals: Array[String] = []
			var members_dict: Dictionary = view.presentation.get("members", {})
			for pid in view.presentation.get("party", []):
				var m_entry: Dictionary = members_dict.get(str(pid), {})
				var vid := str(m_entry.get("hero", {}).get("visual_id", ""))
				if not vid.is_empty() and view.character_library.entries.has(vid) and not party_visuals.has(vid):
					party_visuals.append(vid)
				if party_visuals.size() >= 3:
					break
			if party_visuals.size() < 2:
				for m_entry in members_dict.values():
					if m_entry is Dictionary and bool(m_entry.get("owned", false)):
						var vid := str(m_entry.get("hero", {}).get("visual_id", ""))
						if not vid.is_empty() and view.character_library.entries.has(vid) and not party_visuals.has(vid):
							party_visuals.append(vid)
						if party_visuals.size() >= 3:
							break
			refs.offline_receipt.set_party_context(view.character_library, party_visuals, maxi(1, int(view.presentation.get("journey_day", 1))))
		refs.offline_receipt.present(view.offline_reward)
	if not view.modal.visible:
		var source_window: Window = view.management_window if view.management_window.visible else view.get_window()
		var focused := source_window.gui_get_focus_owner()
		view.modal_previous_focus = weakref(focused) if focused != null else null
	refs.modal_scroll.scroll_vertical = 0
	refs.modal_title.text = title
	refs.modal_body.set_description(body)
	refs.modal_ok.text = accept
	refs.modal_cancel.text = "取消"
	refs.modal_cancel.visible = cancel
	if view.modal.has_method("configure_presentation"):
		view.modal.configure_presentation(title, body, receipt, cancel)
	view.modal_action = callback
	view.modal.visible = true
	view.dialog_window.title = title
	refs.dock_blocker.show()
	refs.management_blocker.show()
	view.window_mode.open_dialog(
		view.get_window(),
		view.management_window,
		view.dialog_window,
		refs.offline_receipt.preferred_canvas_size() if receipt else view.window_mode.Layout.DIALOG_SIZE
	)
	if receipt:
		refs.offline_receipt.play_intro.call_deferred()
	if view.motion_feedback != null:
		view.motion_feedback.reveal(view.modal.get_node("MarginContainer"), 0.14)
	for control in view.find_children("*", "Control", true, false):
		if not view.modal.is_ancestor_of(control) and control.focus_mode != Control.FOCUS_NONE and not control.has_meta("previous_focus_mode"):
			control.set_meta("previous_focus_mode", control.focus_mode)
			control.focus_mode = Control.FOCUS_NONE
	if cancel:
		refs.modal_cancel.grab_focus()
	else:
		refs.modal_ok.grab_focus()


static func close_modal(view: Control) -> void:
	var refs: Dictionary = view.refs
	refs.offline_receipt.finish_animation()
	view.modal.visible = false
	view.dialog_window.hide()
	refs.dock_blocker.hide()
	refs.management_blocker.hide()
	view.modal_action = Callable()
	for control in view.find_children("*", "Control", true, false):
		if control.has_meta("previous_focus_mode"):
			control.focus_mode = control.get_meta("previous_focus_mode")
			control.remove_meta("previous_focus_mode")
	if view.management_window.visible:
		view.management_window.call_deferred("grab_focus")
		refs.management_surface.grab_focus()
	else:
		view.get_window().call_deferred("grab_focus")
		GameWindowShell.focus_dock(view)
	var previous: Control = view.modal_previous_focus.get_ref() if view.modal_previous_focus != null else null
	view.modal_previous_focus = null
	if is_instance_valid(previous) and previous.is_visible_in_tree() and previous.focus_mode != Control.FOCUS_NONE:
		if not previous is BaseButton or not previous.disabled:
			previous.grab_focus()


static func accept_modal(view: Control) -> void:
	var callback: Callable = view.modal_action
	close_modal(view)
	if callback.is_valid():
		callback.call()


static func show_menu(view: Control) -> void:
	var open_settings := func():
		view._navigate("settings")
	show_modal(view, "旅团菜单", CopyCatalog.HELP["settings_hint"], "前往设置", open_settings, true)
	view.refs.modal_cancel.text = "继续游戏"


static func show_help(view: Control) -> void:
	show_modal(view, CopyCatalog.HELP["guide_title"], CopyCatalog.HELP["guide_body"])


static func show_offline(view: Control) -> void:
	show_modal(view, "离线收益", "", "继续旅程", Callable(), false, true)


static func confirm_reset(view: Control) -> void:
	show_modal(
		view,
		"确定重置吗？",
		CopyCatalog.HELP["reset_confirm"],
		"确定重置",
		func(): view.new_game_requested.emit(),
		true
	)


static func format_backup_hint(view: Control) -> String:
	if not view.restore_available:
		return CopyCatalog.HELP["no_backup_short"]
	var ts := int(view.backup_info.get("unix", 0))
	if ts > 0:
		var tz_bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var dt := Time.get_datetime_dict_from_unix_time(ts + tz_bias)
		return "最近留存：%04d-%02d-%02d %02d:%02d · 可随时恢复" % [
			int(dt.year), int(dt.month), int(dt.day), int(dt.hour), int(dt.minute)]
	return "已有上次旅团备份，可随时恢复"


static func refresh_archive_meta(view: Control) -> void:
	if not view.pages.has("settings") or not view.pages.settings.has_method("show_archive_meta") or view.presentation.is_empty():
		return
	var day_num := maxi(1, int(view.presentation.get("journey_day", 1)))
	var camp_lv := int(view.presentation.get("camp", {}).get("level", 1))
	var members_dict: Dictionary = view.presentation.get("members", {})
	var owned := 0
	for entry in members_dict.values():
		if entry is Dictionary and bool(entry.get("owned", false)):
			owned += 1
	var region_idx := int(view.presentation.get("region", 0)) + 1
	var stage_num := int(view.presentation.get("stage", 1))
	view.pages.settings.show_archive_meta("建营第 %d 日 · 营火 Lv.%d · 旅团 %d 人 · 第 %d-%d 关" % [
		day_num, camp_lv, maxi(1, owned), region_idx, stage_num])


static func prompt_export_save(view: Control) -> void:
	if bool(view.presentation.get("economy", {}).get("test_mode", false)):
		view.show_message(CopyCatalog.HELP["export_blocked_test"])
		return
	if DisplayServer.get_name() == "headless":
		return
	var dt := Time.get_datetime_dict_from_system()
	var default_name := "expedition_backup_%04d%02d%02d_%02d%02d.json" % [
		int(dt.year), int(dt.month), int(dt.day), int(dt.hour), int(dt.minute)]
	DisplayServer.file_dialog_show(
		"导出旅团存档",
		ProjectSettings.globalize_path("user://"),
		default_name,
		false,
		DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
		PackedStringArray(["*.json ; 旅团存档 (JSON)"]),
		func(status: bool, selected_paths: PackedStringArray, _filter_index: int):
			if status and not selected_paths.is_empty():
				var dest := String(selected_paths[0])
				if not dest.to_lower().ends_with(".json"):
					dest += ".json"
				view.export_save_requested.emit(dest))


static func prompt_import_save(view: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.file_dialog_show(
		"选择要导入的旅团存档",
		ProjectSettings.globalize_path("user://"),
		"",
		false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.json ; 旅团存档 (JSON)"]),
		func(status: bool, selected_paths: PackedStringArray, _filter_index: int):
			if status and not selected_paths.is_empty():
				var src := String(selected_paths[0])
				show_modal(
					view,
					"导入外部存档？",
					CopyCatalog.HELP["import_confirm_fmt"] % src.get_file(),
					"确认导入",
					func(): view.import_save_requested.emit(src),
					true))


static func confirm_restore(view: Control) -> void:
	if not view.restore_available:
		show_modal(view, "没有可恢复的备份", CopyCatalog.HELP["no_backup_modal"])
		return
	show_modal(
		view,
		"恢复重置前的进度？",
		CopyCatalog.HELP["restore_confirm"],
		"确定恢复",
		func(): view.restore_requested.emit(),
		true
	)
