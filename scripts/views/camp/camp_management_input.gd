extends RefCounted
## Input, shortcut, stage-click, veranda-tally, and nested-Escape router for CampPage.
## Stateless helper keeping camp_management.gd well under the 2045L engineering ratchet cap.

const CampContract = preload("res://scripts/contracts/camp_contract.gd")
const InputActions = preload("res://scripts/services/input_actions.gd")


static func on_stage_gui_input(host: Control, event: InputEvent) -> void:
	if host.active_drawer.is_empty():
		if host.art == null:
			return
		if event is InputEventMouseMotion:
			var mm0 := event as InputEventMouseMotion
			var over_hero: bool = host.courtyard_heroes != null and host.courtyard_heroes.visible and bool(host.courtyard_heroes.handle_motion(mm0.position))
			var prop0: String = "" if over_hero else host.art.hit_courtyard_prop(mm0.position)
			host.art.set_hovered_prop(prop0)
			host.stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (over_hero or not prop0.is_empty()) else Control.CURSOR_ARROW
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var mb0 := event as InputEventMouseButton
			if host.courtyard_heroes != null and host.courtyard_heroes.visible and host.courtyard_heroes.handle_click(mb0.position, mb0.double_click):
				return
			if host.courtyard_heroes != null:
				host.courtyard_heroes.dismiss_bubble()
			var prop_hit: String = host.art.hit_courtyard_prop(mb0.position)
			if prop_hit == "festival_ritual":
				var hub_d: Dictionary = host._full_snapshot.get("camp_hub", {})
				var oc_id := String(hub_d.get("ritual_id", ""))
				host.art.trigger_ritual_celebration(oc_id)
				if host.courtyard_neighbors != null and host.courtyard_neighbors.visible:
					host.courtyard_neighbors.celebrate_festival(String(hub_d.get("occasion_name", "")))
				if not oc_id.is_empty() and not bool(hub_d.get("ritual_claimed", false)):
					host.festival_ritual_requested.emit(oc_id)
				elif not oc_id.is_empty():
					host.sound_requested.emit("focus_tick")
					host.show_notice(GameText.camp_ui("camp_management.on_stage_gui_input") % String(hub_d.get("ritual_title", GameText.camp_ui("camp_management.on_stage_gui_input_2"))))
				return
			if not prop_hit.is_empty():
				host.art.trigger_courtyard_prop(prop_hit)
				host.sound_requested.emit("water" if prop_hit == "tsukubai" else "stone_lantern")
		return
	if host.active_drawer != "expansion":
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not host.active_drawer.is_empty():
			host.open_drawer("")
		return
	var has_next: bool = host._has_next_hall_tier()
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var rack_open: bool = host.main_hall_stage != null and host.main_hall_stage.has_method("is_decree_rack_open") and bool(host.main_hall_stage.is_decree_rack_open())
		var over_prop: bool = host.main_hall_stage != null and host.main_hall_stage.has_method("handle_hover") and bool(host.main_hall_stage.handle_hover(mm.position))
		var over_hall: bool = not rack_open and not over_prop and host._main_hall_interactive_rect().has_point(mm.position)
		host.stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ((over_hall and has_next) or over_prop) else Control.CURSOR_ARROW
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mb := event as InputEventMouseButton
		if host.main_hall_stage != null and host.main_hall_stage.has_method("handle_click") and bool(host.main_hall_stage.handle_click(mb.position)):
			return
		if host._main_hall_interactive_rect().has_point(mb.position):
			if has_next:
				host._set_hall_preview(not bool(host.art.blueprint_active))
			return
		host.open_drawer("")


static func handle_shortcut(host: Control, event: InputEventKey, viewport: Viewport) -> bool:
	var focus_owner := viewport.gui_get_focus_owner()
	var kc := event.keycode
	if not host.is_visible_in_tree() or not host.get_window().visible or host.transition_active:
		return false
	if host.welcome_ceremony != null and host.welcome_ceremony.is_active:
		return true
	if host.active_drawer == "neighbors" and host.neighbors_panel != null:
		var np: Control = host.neighbors_panel
		var date_open: bool = np.date_tray != null and bool(np.date_tray.is_open)
		var wed_active: bool = np.wedding_ceremony != null and bool(np.wedding_ceremony.is_active)
		if date_open or wed_active:
			return true
	var confirm := kc in [KEY_ENTER, KEY_KP_ENTER] or (kc == KEY_SPACE and not focus_owner is BaseButton)
	if host.active_drawer.is_empty() and kc in [KEY_UP, KEY_W, KEY_ENTER, KEY_KP_ENTER]:
		host.sound_requested.emit("wood")
		host.open_drawer("expansion")
		return true
	var step := InputActions.tab_step(event)
	if step != 0:
		var target := ("store" if step < 0 else "visitors") if host.active_drawer.is_empty() else CampContract.step_room(host.active_drawer, step)
		host.sound_requested.emit("wood")
		host.open_drawer(target)
		return true
	if host.active_drawer == "store" and kc in [KEY_TAB, KEY_L]:
		host.set_ledger_open(not host.ledger_open)
		return true
	if host.active_drawer == "expansion":
		if confirm and is_instance_valid(host.growth_build_button) and host.growth_build_button.is_visible_in_tree():
			host.growth_build_button.pressed.emit()
			return true
		if kc == KEY_TAB and host._has_next_hall_tier():
			host._set_hall_preview(not bool(host.art.blueprint_active))
			return true
		var upgrade_btn := host.expansion.get_node_or_null("CampUpgrade") as Button
		if confirm and upgrade_btn != null and upgrade_btn.visible and not upgrade_btn.disabled:
			upgrade_btn.pressed.emit()
			return true
	if host.active_drawer == "visitors":
		if kc == KEY_R and is_instance_valid(host.growth_market_button) and host.growth_market_button.is_visible_in_tree():
			host.growth_market_button.pressed.emit()
			return true
		if kc == KEY_R and host.swap != null and host.swap.visible and not host.swap.disabled:
			host.swap.pressed.emit()
			return true
		if confirm and host.recruit_drawer_open and host.recruit_dossier != null and not host.recruit_dossier._recruit_btn.disabled and not host.recruit_dossier.is_full_redirect():
			host.recruit_dossier._recruit_btn.pressed.emit()
			return true
	if host.active_drawer == "shop" and host.shop_panel != null and host.shop_panel.handle_shortcut(event, viewport):
		return true
	if kc not in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		return false
	var delta := -1 if kc in [KEY_LEFT, KEY_A] else 1
	if host.active_drawer == "visitors" and step_teahouse_candidate(host, delta):
		return true
	if host.active_drawer == "neighbors" and host.neighbors_panel != null:
		var stepped: bool = host.neighbors_panel.step_neighbor(delta) if host.neighbors_panel.dossier_open else host.neighbors_panel.step_wing(delta)
		if stepped:
			return true
	if host.active_drawer == "shop" and host.shop_panel != null:
		return host.shop_panel.step_station(delta)
	if host.active_drawer.is_empty():
		host.sound_requested.emit("wood")
		host.open_drawer("store" if delta < 0 else "visitors")
		return true
	var order: Array = CampContract.VALID_ROOMS
	var idx := order.find(host.active_drawer)
	if idx >= 0 and idx + delta >= 0 and idx + delta < order.size():
		host.sound_requested.emit("paper")
		host.open_drawer(String(order[idx + delta]))
		return true
	return false


static func step_teahouse_candidate(host: Control, dir: int) -> bool:
	if host.active_drawer != "visitors" or host.teahouse_stage == null or host.teahouse_stage.candidate_count() <= 0:
		return false
	var list: Array = host.teahouse_stage.filtered_candidates() if host.teahouse_stage.has_method("filtered_candidates") else host.teahouse_stage.candidates
	if list.is_empty():
		list = host.teahouse_stage.candidates
	var cur := -1
	for i in list.size():
		if String(list[i].id) == host.selected_candidate_id:
			cur = i
			break
	var next_i := (0 if dir > 0 else list.size() - 1) if cur < 0 else posmod(cur + dir, list.size())
	host.sound_requested.emit("wood")
	host.select_candidate(String(list[next_i].id), true)
	return true


static func dismiss_room_overlays(host: Control, in_room: bool, in_store: bool, in_tea: bool) -> void:
	if host.welcome_ceremony != null and host.welcome_ceremony.is_active and in_room:
		host.welcome_ceremony.dismiss_ceremony(true)
	if in_room and host.courtyard_neighbors != null:
		while host.courtyard_neighbors.handle_escape():
			pass
	if not in_store and host.storehouse_neighbors != null:
		while host.storehouse_neighbors.handle_escape():
			pass
	if not in_tea and host.teahouse_neighbors != null:
		while host.teahouse_neighbors.handle_escape():
			pass


static func handle_escape(host: Control) -> bool:
	if host.transition_active:
		if host._transition_tween != null:
			host._transition_tween.kill()
			host._transition_tween = null
		host.transition_active = false
		host._pending_room = ""
		if host.transition_veil != null:
			host.transition_veil.visible = false
		host.stage.scale = Vector2.ONE
		host.stage.pivot_offset = Vector2.ZERO
		host._apply_room_state("", host.active_drawer, false)
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer.is_empty() and host.welcome_ceremony != null and host.welcome_ceremony.visible and host.welcome_ceremony.handle_escape():
		return true
	if host.active_drawer.is_empty() and host.courtyard_neighbors != null and host.courtyard_neighbors.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer.is_empty() and host.courtyard_heroes != null and host.courtyard_heroes.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "store" and host.storehouse_neighbors != null and host.storehouse_neighbors.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "visitors" and host.teahouse_neighbors != null and host.teahouse_neighbors.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "expansion" and host.main_hall_stage != null and host.main_hall_stage.has_method("handle_escape") and host.main_hall_stage.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "store" and host.ledger_open:
		host.set_ledger_open(false)
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "store" and host.store_bay_slip != null and host.store_bay_slip.visible:
		host._hide_store_bay_slip()
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "visitors" and host.recruit_drawer_open:
		host.set_recruit_drawer_open(false, true)
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "neighbors" and host.neighbors_panel != null and host.neighbors_panel.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if host.active_drawer == "shop" and host.shop_panel != null and host.shop_panel.has_method("handle_escape") and host.shop_panel.handle_escape():
		host.sound_requested.emit("paper")
		return true
	if not host.active_drawer.is_empty():
		host.open_drawer("")
		host.sound_requested.emit("paper")
		return true
	return false


static func on_veranda_dock_input(host: Control, event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed or not host.active_drawer.is_empty():
		return
	var w: float = host.veranda_dock.size.x
	if w < 720.0:
		return
	var tally_rect := Rect2(floorf((w - 360.0) * 0.5), 14.0, 360.0, 34.0)
	if not tally_rect.has_point(mb.position):
		return
	var hub: Dictionary = host._full_snapshot.get("camp_hub", {}) if host._full_snapshot.get("camp_hub") is Dictionary else {}
	if bool(hub.get("caravan_active", false)):
		host.sound_requested.emit("wood")
		host.open_shop_station("caravan")
	else:
		host.sound_requested.emit("paper")
		host.almanac_requested.emit()
