extends RefCounted
## Shoji-screen spatial room transitions and side-drawer slide choreography for CampPage.

const CampContract = preload("res://scripts/contracts/camp_contract.gd")
const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")


static func open_room(host: Control, tab: String, instant := false) -> void:
	if not host.is_node_ready():
		host.active_drawer = tab
		return
	var prev: String = host.active_drawer
	var next: String = tab if CampContract.is_valid_room(tab) else ""
	if next == "shop" and not is_instance_valid(host.shop_panel):
		if host.shop_factory.is_valid():
			host.shop_factory.call()
		else:
			host._build_shop_interior()
	if host.transition_active and next == host._pending_room:
		return
	if prev == next and not host.transition_active:
		host._sync_window_chrome()
		return

	var cancelled_mid_transition := false
	if host._transition_tween != null:
		host._transition_tween.kill()
		host._transition_tween = null
		host.transition_active = false
		host._pending_room = ""
		cancelled_mid_transition = true
		if host.transition_veil != null:
			host.transition_veil.visible = false
		host.stage.scale = Vector2.ONE
		host.stage.pivot_offset = Vector2.ZERO
	if cancelled_mid_transition and prev == next:
		host.last_transition_kind = "instant"
		host._apply_room_state(next, prev, false)
		return

	var kind := "instant"
	var full_rooms := ["store", "expansion", "visitors", "neighbors", "shop"] if host.has_method("has_main_hall_interior") and host.has_main_hall_interior() else ["store", "visitors", "neighbors", "shop"]
	if prev.is_empty() and next in full_rooms:
		kind = "courtyard_to_interior"
	elif prev in full_rooms and next.is_empty():
		kind = "interior_to_courtyard"
	elif prev != "" and next != "":
		kind = "room_slide_right" if CampContract.room_index(next) > CampContract.room_index(prev) else "room_slide_left"
	elif prev == "expansion" or next == "expansion":
		kind = "main_hall_drawer"
	host.last_transition_kind = kind

	host.set_ledger_open(false)
	if next != "visitors":
		host.selected_candidate_id = ""
		host.recruit_drawer_open = false
		host._recruit_drawer_t = 0.0
		if host.recruit_drawer_slot != null:
			host.recruit_drawer_slot.visible = false
		if host.teahouse_stage != null:
			host.teahouse_stage.set_selected_candidate("", false)
			host.teahouse_stage.set_drawer_transition(0.0, 0.0, false)

	var audible_transition := prev != next and host.is_visible_in_tree()
	if audible_transition:
		host.sound_requested.emit("shoji_slide")
	var can_animate: bool = not instant and bool(host.motion_enabled) and host.is_visible_in_tree() and host.size.x > 80.0 and host.size.y > 80.0
	if not can_animate or kind == "main_hall_drawer" or kind == "instant":
		host._apply_room_state(next, prev, can_animate)
		if audible_transition:
			host.sound_requested.emit("shoji_settle")
		return

	host.transition_active = true
	host._pending_room = next
	host._shoji_mode = kind
	host._shoji_direction = 1 if (kind == "room_slide_right" or (kind == "courtyard_to_interior" and next == "visitors")) else -1
	host.transition_veil.visible = true
	host._shoji_progress = 0.0
	host.transition_veil.queue_redraw()

	host._transition_tween = TweenSlots.restart_tween(host, &"transition_tween")
	if kind == "courtyard_to_interior":
		var target_r: Rect2 = host.art.depot_rect() if next == "store" else (
			host.art.house_rect() if next == "expansion" else (
			host.art.neighbors_rect() if next == "neighbors" else (
			host.art.shop_stall_rect() if next == "shop" else host.art.recruit_rect())))
		host.stage.pivot_offset = target_r.get_center()
		host._transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		host._transition_tween.tween_property(host.stage, "scale", Vector2(1.09, 1.09), 0.10)
		host._transition_tween.parallel().tween_method(host._set_shoji_progress, 0.0, 0.5, 0.10)
		host._transition_tween.tween_callback(func():
			host.stage.scale = Vector2.ONE
			host.stage.pivot_offset = Vector2.ZERO
			host._apply_room_state(next, prev, false))
		host._transition_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		host._transition_tween.tween_method(host._set_shoji_progress, 0.5, 1.0, 0.15)
		host._transition_tween.tween_callback(host._finish_room_transition)
	elif kind == "interior_to_courtyard":
		host._transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		host._transition_tween.tween_method(host._set_shoji_progress, 0.0, 0.5, 0.08)
		host._transition_tween.tween_callback(func():
			host._apply_room_state("", prev, false)
			host.stage.pivot_offset = host.size * 0.5
			host.stage.scale = Vector2(1.04, 1.04))
		host._transition_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		host._transition_tween.tween_method(host._set_shoji_progress, 0.5, 1.0, 0.14)
		host._transition_tween.parallel().tween_property(host.stage, "scale", Vector2.ONE, 0.14)
		host._transition_tween.tween_callback(host._finish_room_transition)
	else:
		host._transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		host._transition_tween.tween_method(host._set_shoji_progress, 0.0, 0.5, 0.08)
		host._transition_tween.tween_callback(func(): host._apply_room_state(next, prev, false))
		host._transition_tween.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		host._transition_tween.tween_method(host._set_shoji_progress, 0.5, 1.0, 0.13)
		host._transition_tween.tween_callback(host._finish_room_transition)


static func set_recruit_drawer_open(host: Control, open: bool, animate := true) -> void:
	var next_open: bool = open and String(host.active_drawer) == "visitors" and not String(host.selected_candidate_id).is_empty()
	host.recruit_drawer_open = next_open
	if not next_open:
		host.selected_candidate_id = ""
		if host.teahouse_stage != null:
			host.teahouse_stage.set_selected_candidate("", false)
	if host._recruit_drawer_tween != null:
		host._recruit_drawer_tween.kill()
		host._recruit_drawer_tween = null
	var target_t := 1.0 if next_open else 0.0
	if animate and host.motion_enabled and host.is_visible_in_tree():
		if next_open and host.recruit_drawer_slot != null:
			host.recruit_drawer_slot.visible = true
		host._recruit_drawer_tween = TweenSlots.restart_tween(host, &"recruit_drawer_tween").set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		host._recruit_drawer_tween.tween_method(host._apply_recruit_drawer_progress, host._recruit_drawer_t, target_t, 0.17)
		if not next_open:
			host._recruit_drawer_tween.finished.connect(func():
				if not host.recruit_drawer_open and host.recruit_drawer_slot != null:
					host.recruit_drawer_slot.visible = false)
	else:
		host._apply_recruit_drawer_progress(target_t)
		if host.recruit_drawer_slot != null:
			host.recruit_drawer_slot.visible = next_open
