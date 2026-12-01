extends RefCounted
## Presents the persistent status surfaces shared by the management pages.

const FloatingReminders = preload("res://scripts/contracts/floating_reminders.gd")
const GameText = preload("res://scripts/contracts/game_text.gd")


static func bind_dock_signals(view: Control) -> void:
	if view.camp_dock.has_signal("storehouse_focus_requested"):
		view.camp_dock.storehouse_focus_requested.connect(open_storehouse_focus_from_dock.bind(view))
	if view.camp_dock.has_signal("festival_ritual_jump_requested"):
		view.camp_dock.festival_ritual_jump_requested.connect(open_festival_ritual_from_dock.bind(view))
	if view.camp_dock.has_signal("mute_toggle_requested"):
		view.camp_dock.mute_toggle_requested.connect(view._toggle_master_mute)


static func reminder_snapshot(view: Control) -> Dictionary:
	var snapshot: Dictionary = view.presentation
	if view._project_domains.is_valid() and not view._domain_rev.is_empty():
		var extra: Array = FloatingReminders.SNAPSHOT_DOMAINS.filter(func(domain): return domain not in view.SHELL_DOMAINS)
		if not extra.is_empty():
			var projection: Dictionary = view._project_domains.call(extra)
			snapshot = view.presentation.merged(projection.snapshot, true)
	return snapshot


static func open_storehouse_focus_from_dock(mat_id: String, view: Control) -> void:
	if view.modal.visible:
		return
	var entering_camp: bool = not view.management_window.visible or view.active_page != "camp"
	view._navigate("camp")
	if view.pages.has("camp") and view.pages.camp.has_method("open_store_focus"):
		view.pages.camp.open_store_focus(mat_id, entering_camp)
	elif view.pages.has("camp") and view.pages.camp.has_method("open_drawer"):
		view.pages.camp.open_drawer("store", entering_camp)


static func open_festival_ritual_from_dock(view: Control) -> void:
	if view.modal.visible:
		return
	var entering_camp: bool = not view.management_window.visible or view.active_page != "camp"
	view._navigate("camp")
	if view.pages.has("camp") and view.pages.camp.has_method("open_drawer"):
		view.pages.camp.open_drawer("", entering_camp)


static func refresh_status(view: Control) -> void:
	if view.presentation.has("game_seconds"):
		view.camp_dock.set_game_clock(float(view.presentation.get("game_seconds", 400.0)), view.presentation.get("camp_calendar", {}))
	view.camp_dock.queue_redraw()
	view.camp_dock.present_resources(view.presentation)
	view._sync_dock_progress()
	view._update_floating()
	var snapshot: Dictionary = reminder_snapshot(view)
	var defeated_teams := 0
	if is_instance_valid(view.camp_dock):
		for failed_flag in view.camp_dock._expedition_team_failed:
			if bool(failed_flag):
				defeated_teams += 1
	var hints := FloatingReminders.dock_signals(snapshot, defeated_teams)
	if is_instance_valid(view.camp_dock):
		if view.camp_dock.has_method("set_dock_status_hints"):
			view.camp_dock.set_dock_status_hints(hints)
		elif view.camp_dock.has_method("set_facility_attentions"):
			view.camp_dock.set_facility_attentions(bool(hints.upgrade_ready), bool(hints.neighbor_ready), bool(hints.achievement_ready))
		if view.camp_dock.has_method("set_facility_whispers"):
			view.camp_dock.set_facility_whispers(_facility_whispers(snapshot, hints, view.camp_dock))
	view._refresh_floating_reminders()
	view._sync_camp_page_environment()
	view.camp_dock.set_headquarters_level(int(view.presentation.camp.level))
	var camp_lv := int(view.presentation.camp.level)
	var unlocked_ach := int(snapshot.get("achievements", {}).get("unlocked", 0))
	if view.camp_dock.has_method("set_growth_progress"):
		view.camp_dock.set_growth_progress(camp_lv, unlocked_ach)
	if view.pages.has("camp") and is_instance_valid(view.pages.camp) and view.pages.camp.has_method("set_growth_progress"):
		view.pages.camp.set_growth_progress(camp_lv, unlocked_ach)


static func _facility_whispers(snapshot: Dictionary, hints: Dictionary, dock: Control) -> Dictionary:
	var roster_count := int(snapshot.get("roster_count", 0))
	var roster_limit := maxi(1, int(snapshot.get("roster_limit", 4)))
	var enhance_ready := 0
	var members_dict: Dictionary = snapshot.get("members", {})
	for mid in members_dict:
		var mrow: Dictionary = members_dict[mid]
		if bool(mrow.get("owned", false)) and bool((mrow.get("commands", {}) as Dictionary).get("forge", {}).get("ok", false)):
			enhance_ready += 1
	var camp_data: Dictionary = snapshot.get("camp", {})
	var camp_lv := int(camp_data.get("level", 1))
	var camp_whisper := ""
	if bool(hints.get("upgrade_ready", false)):
		camp_whisper = GameText.camp_ui("camp_dock.whisper.camp_upgrade") % (camp_lv + 1)
	else:
		var period := maxf(1.0, float(camp_data.get("period", 60.0)))
		var gold_hr := int(round(float(camp_data.get("gold_per_tick", 0)) * 3600.0 / period))
		camp_whisper = GameText.camp_ui("camp_dock.whisper.camp_yield") % dock.compact_amount(gold_hr)
	var ach: Dictionary = snapshot.get("achievements", {})
	var pending_ach := int(ach.get("pending_count", 0))
	var ach_whisper := (
		GameText.camp_ui("camp_dock.whisper.achievements_claim") % pending_ach
		if pending_ach > 0
		else GameText.camp_ui("camp_dock.whisper.achievements_count") % [int(ach.get("unlocked", 0)), int(ach.get("total", 0))]
	)
	var wins := int(snapshot.get("pvp_wins", 0))
	return {
		"roster": GameText.camp_ui("camp_dock.whisper.roster") % [roster_count, roster_limit],
		"forge": (GameText.camp_ui("camp_dock.whisper.forge_enhance") % enhance_ready) if enhance_ready > 0 else GameText.camp_ui("camp_dock.whisper.forge_idle"),
		"camp": camp_whisper,
		"achievements": ach_whisper,
		"pvp": (GameText.camp_ui("camp_dock.whisper.pvp_wins") % wins) if wins > 0 else GameText.camp_ui("camp_dock.whisper.pvp_idle"),
	}
