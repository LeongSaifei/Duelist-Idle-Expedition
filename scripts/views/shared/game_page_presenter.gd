extends RefCounted
## Presents the persistent status surfaces shared by the management pages.


static func refresh_status(view: Control) -> void:
	if view.presentation.has("game_seconds"):
		view.camp_dock.set_game_clock(float(view.presentation.get("game_seconds", 400.0)), view.presentation.get("camp_calendar", {}))
	view.camp_dock.queue_redraw()
	view.camp_dock.present_resources(view.presentation)
	view._sync_dock_progress()
	view._update_floating()
	if is_instance_valid(view.camp_dock):
		var upg_ready := bool(view.presentation.camp.action.get("available", false))
		var wish_ready := not Array(view.presentation.get("camp_npcs", {}).get("wish_ids", [])).is_empty()
		var ach_ready := int(view.presentation.get("achievements", {}).get("pending_count", 0)) > 0
		if view.camp_dock.has_method("set_facility_attentions"):
			view.camp_dock.set_facility_attentions(upg_ready, wish_ready, ach_ready)
		elif view.camp_dock.has_method("set_camp_upgrade_ready"):
			view.camp_dock.set_camp_upgrade_ready(upg_ready)
	view._sync_camp_page_environment()
	view.camp_dock.set_headquarters_level(int(view.presentation.camp.level))
	view._refresh_achievement_badge()
