extends RefCounted
## Presents the persistent status surfaces shared by the management pages.

static func refresh_status(view: Control) -> void:
	if view.presentation.has("game_seconds"):
		view.camp_dock.set_game_clock(float(view.presentation.get("game_seconds", 400.0)), view.presentation.get("camp_calendar", {}))
	view.camp_dock.queue_redraw()
	view.camp_dock.present_resources(view.presentation)
	view._sync_dock_progress()
	view._update_floating()
	var snapshot: Dictionary = view.presentation
	var upgrade_ready := bool(snapshot.camp.action.get("available", false))
	var neighbors: Dictionary = snapshot.get("camp_npcs", {})
	var pending_rewards := int(snapshot.get("achievements", {}).get("pending_count", 0))
	if is_instance_valid(view.camp_dock):
		var wish_ready := not Array(neighbors.get("wish_ids", [])).is_empty()
		if view.camp_dock.has_method("set_facility_attentions"):
			view.camp_dock.set_facility_attentions(upgrade_ready, wish_ready, pending_rewards > 0)
		elif view.camp_dock.has_method("set_camp_upgrade_ready"):
			view.camp_dock.set_camp_upgrade_ready(upgrade_ready)
	view._refresh_floating_reminders()
	view._sync_camp_page_environment()
	view.camp_dock.set_headquarters_level(int(view.presentation.camp.level))
	var camp_lv := int(view.presentation.camp.level)
	var unlocked_ach := int(snapshot.get("achievements", {}).get("unlocked", 0))
	if view.camp_dock.has_method("set_growth_progress"):
		view.camp_dock.set_growth_progress(camp_lv, unlocked_ach)
	if view.pages.has("camp") and is_instance_valid(view.pages.camp) and view.pages.camp.has_method("set_growth_progress"):
		view.pages.camp.set_growth_progress(camp_lv, unlocked_ach)
