class_name BeginnerGuideCard
extends CanvasLayer
## Contextual first expedition walkthrough. Only real map and board actions advance the guide.
## The handout and its starter gift remain available from the map after the walkthrough.

const BeginnerGuide = preload("res://scripts/contracts/guide/beginner_guide.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const ResourceText = preload("res://scripts/views/shared/widgets/resource_text.gd")
const THEME = preload("res://assets/ui/game_theme.tres")

var _controller: RefCounted
var _host: Control
var _page: Control
var _services: AppServices
var _collapsed := true
var _pending_open := false
var _queued := false
var _located := false
var _summary: Dictionary = {}
var _spot := Rect2()
var _anchors: Array[Control] = []
var _shade := Control.new()
var _pill_btn := Button.new()
var _card := PanelContainer.new()
var _title_lbl := Label.new()
var _progress_lbl := Label.new()
var _hint_lbl := Label.new()
var _reward_lbl := ResourceText.new()
var _primary_btn := Button.new()
var _dismiss_btn := Button.new()


func setup(controller: RefCounted, view: Control, app_services: AppServices = null) -> void:
	_controller = controller
	_host = view
	_page = view.expedition
	_services = app_services if app_services != null else AppServices.of(view)
	layer = 7
	_build_ui()
	_services.bus.action_executed.connect(_on_action_executed)
	_services.bus.page_navigated.connect(_on_page_navigated)
	_controller.session_reset.connect(_reset)
	_host.management_window.visibility_changed.connect(_schedule)
	_host.modal.visibility_changed.connect(_schedule)
	_page.map_view.route_layout_changed.connect(_schedule)
	_page.map_view.locked_preview_requested.connect(_schedule.unbind(1))
	_page.stage_location_requested.connect(_schedule.unbind(1))
	_page.settlement_state_changed.connect(_on_battle_changed)
	_page.battle_layer.battle_view.pinned_unit_changed.connect(_on_pinned)
	_page.battle_layer.deploy_bench_row.child_order_changed.connect(_schedule)
	for control: Control in [_page.map_view, _page.chapter_popup, _page.dual_roster,
			_page.formation, _page.supply_slip, _page.oil_slip]:
		control.visibility_changed.connect(_schedule)
	refresh()


func _reset() -> void:
	_pending_open = false
	_collapsed = true
	_located = false
	refresh()


## Called after account resolution and modal cleanup, never from a login form submission.
func open_after_login() -> void:
	var summary := BeginnerGuide.evaluate_state(_controller.model.state)
	if not summary.visible or summary.current_index != 0 or not _page.team_snaps.is_empty():
		return
	_pending_open = true
	_schedule()


func _schedule() -> void:
	if not _queued and is_inside_tree():
		_queued = true
		_present.call_deferred()


func _on_battle_changed(_waiting: bool) -> void:
	if not _page.battle_layer.is_deploying():
		_located = false
	refresh()


func _on_pinned(unit_id: String) -> void:
	if _page.battle_layer.is_deploying() and not unit_id.is_empty():
		_located = true
		_schedule()


func _build_ui() -> void:
	_shade.name = "GuideSpotlight"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.draw.connect(_draw_spotlight)

	_pill_btn.name = "BeginnerGuidePill"
	_pill_btn.theme = THEME
	UI.style_tablet_button(_pill_btn, 12.0, 5.0)
	_pill_btn.pressed.connect(_set_collapsed.bind(false))
	add_child(_pill_btn)

	_card.name = "BeginnerGuideCard"
	_card.theme = THEME
	_card.custom_minimum_size.x = 304
	_card.size.x = 304
	UI.set_panel_style(_card, UI.floating_slip(14, 14, 10))
	add_child(_card)
	var body := VBoxContainer.new()
	UI.set_spacing(body, 7)
	_card.add_child(body)
	var header := HBoxContainer.new()
	UI.set_spacing(header, 6)
	body.add_child(header)
	_title_lbl.theme_type_variation = &"InkSectionTitle"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_lbl)
	_progress_lbl.theme_type_variation = &"CaptionLabel"
	UI.set_ink(_progress_lbl, UI.SEAL)
	header.add_child(_progress_lbl)

	var collapse := Button.new()
	collapse.name = "CollapseButton"
	collapse.theme_type_variation = &"CaptionButton"
	UI.set_copy(collapse, GameText.interface("beginner_guide.collapse"))
	UI.style_tablet_button(collapse, 8.0, 2.0)
	collapse.pressed.connect(_set_collapsed.bind(true))
	header.add_child(collapse)

	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.custom_minimum_size.x = 270
	UI.set_ink(_hint_lbl, UI.INK)
	body.add_child(_hint_lbl)
	_reward_lbl.role = &"caption"
	body.add_child(_reward_lbl)

	var actions := HBoxContainer.new()
	UI.set_spacing(actions, 8)
	body.add_child(actions)
	_primary_btn.name = "PrimaryActionButton"
	_primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.style_seal_button(_primary_btn, 12.0, 5.0, false)
	_primary_btn.pressed.connect(_on_primary_pressed)
	actions.add_child(_primary_btn)
	_dismiss_btn.name = "DismissButton"
	_dismiss_btn.theme_type_variation = &"CaptionButton"
	UI.set_copy(_dismiss_btn, GameText.interface("beginner_guide.dismiss"))
	UI.style_tablet_button(_dismiss_btn, 8.0, 2.0)
	_dismiss_btn.pressed.connect(_controller.request_action.bind("beginner_guide_dismiss", ""))
	actions.add_child(_dismiss_btn)
	for button: Button in [_pill_btn, collapse, _primary_btn, _dismiss_btn]:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_card.resized.connect(_place)
	_card.minimum_size_changed.connect(_card.reset_size)
	hide()


func _set_collapsed(value: bool) -> void:
	_collapsed = value
	refresh()


func refresh() -> void:
	_summary = BeginnerGuide.evaluate_state(_controller.model.state)
	_schedule()


func _present() -> void:
	_queued = false
	for anchor in _anchors:
		if is_instance_valid(anchor):
			anchor.item_rect_changed.disconnect(_follow_target)
	_anchors.clear()
	hide()
	if not is_inside_tree() or _host.modal.visible or _controller.awaiting_account or not _summary.visible:
		return
	if _pending_open:
		_pending_open = false
		_collapsed = false
		_host._navigate("expedition", "map")
	if not _host.management_window.visible or not _page.is_visible_in_tree() or _page.training_panel != null:
		return
	for popup: Control in [_page.chapter_popup, _page.dual_roster, _page.formation, _page.supply_slip, _page.oil_slip]:
		if popup.is_visible_in_tree():
			return
	var deploying: bool = _page.battle_layer.is_deploying()
	if _page.battle_running and (not deploying or _collapsed or _summary.current_index != 0):
		return
	_card.visible = not _collapsed
	_pill_btn.visible = _collapsed
	_spot = Rect2()
	var progress := [_summary.completed, _summary.total]
	if _collapsed:
		var key := "beginner_guide.pill_ready" if _summary.all_done else "beginner_guide.pill_progress"
		UI.set_copy(_pill_btn, GameText.interface(key) % progress)
		_pill_btn.reset_size()
		var surface: Rect2 = _host.refs.management_surface.get_global_rect()
		_pill_btn.position = Vector2(surface.get_center().x - _pill_btn.size.x * 0.5, surface.position.y + 14)
	elif _summary.current_index == 0:
		if not _guide_first_battle(deploying):
			return
	else:
		_show_milestone(progress)
	_shade.visible = _spot.has_area()
	show()
	_place()


func _guide_first_battle(deploying: bool) -> bool:
	if deploying:
		var layer_view: Control = _page.battle_layer
		var member: Button
		for slot: Button in layer_view.deploy_bench_row.get_children():
			if slot.is_queued_for_deletion() or slot.disabled:
				continue
			if not slot.is_deployed:
				return _point(slot, GameText.interface("beginner_guide.deploy"), 3)
			if member == null:
				member = slot
		if not _located and member != null:
			return _point(member, GameText.interface("beginner_guide.locate"), 3)
		return _point(layer_view.deploy_action_button, GameText.interface("beginner_guide.fight"), 4)

	var route: Control = _page.map_view
	if not route.is_visible_in_tree() or route.locations.is_empty():
		return false
	var first := str(route.locations[0].id)
	if route.selected_id == first and not _page.start_button.disabled:
		if _page._start_button_mode == "occupied":
			var snapshot: Dictionary = _page.team_snaps.get(_page._resume_team, {})
			return snapshot.get("phase") == "deploy" and _point(_page.start_button, GameText.interface("beginner_guide.resume"), 2)
		var hint := GameText.interface("beginner_guide.party") if _page.party_entries.is_empty() else GameText.interface("beginner_guide.depart")
		return _point(_page.start_button, hint, 2)
	var marker: Button = route.marker_for(first)
	if marker == null or not route.get_global_rect().has_point(marker.get_global_rect().get_center()):
		return _point(_page.frontier_button, GameText.interface("beginner_guide.frontier"), 1)
	return _point(marker, _step_hint("expedition"), 1)


func _point(target: Button, hint: String, number: int) -> bool:
	if not is_instance_valid(target) or target.disabled or not target.is_visible_in_tree():
		return false
	# Containers lay out the bench and reparent the fight button after the board changes phase.
	var anchor: Control = target
	while anchor != null:
		_anchors.append(anchor)
		anchor.item_rect_changed.connect(_follow_target)
		anchor = anchor.get_parent_control()
	_follow_target()
	UI.set_copy(_title_lbl, _step_title("expedition"))
	UI.set_copy(_progress_lbl, GameText.interface("beginner_guide.progress") % [number, 4])
	UI.set_copy(_hint_lbl, hint)
	_primary_btn.hide()
	_reward_lbl.hide()
	_dismiss_btn.show()
	return true


func _follow_target() -> void:
	if _anchors.is_empty() or not is_instance_valid(_anchors[0]):
		return
	_spot = _anchors[0].get_global_rect().grow(6).intersection(_host.refs.management_surface.get_global_rect())
	_shade.visible = _spot.has_area()
	_place()


func _show_milestone(progress: Array) -> void:
	var step_id := str(_summary.current_step.get("id", ""))
	UI.set_copy(_progress_lbl, GameText.interface("beginner_guide.progress") % progress)
	UI.set_copy(_title_lbl, GameText.interface("beginner_guide.title") if _summary.all_done else _step_title(step_id))
	UI.set_copy(_hint_lbl, GameText.interface("beginner_guide.all_done_hint") if _summary.all_done else _step_hint(step_id))
	UI.set_copy(_primary_btn, GameText.interface("beginner_guide.claim" if _summary.all_done else "beginner_guide.go"))
	_primary_btn.show()
	_dismiss_btn.visible = not _summary.all_done
	_reward_lbl.visible = _summary.all_done
	if _summary.all_done:
		UI.set_copy(_reward_lbl, GameText.interface("beginner_guide.reward_preview") % [_summary.reward_gold, _summary.reward_wood])


func _place() -> void:
	if not visible or not _card.visible:
		return
	var bounds: Rect2 = _host.refs.management_surface.get_global_rect().grow(-16)
	var pos := Vector2(bounds.get_center().x - _card.size.x * 0.5, bounds.position.y + 52)
	if _spot.has_area():
		pos.x = _spot.get_center().x - _card.size.x * 0.5
		pos.y = _spot.position.y - _card.size.y - 24 if _spot.get_center().y > bounds.get_center().y else _spot.end.y + 24
	_card.position = pos.clamp(bounds.position, bounds.end - _card.size).round()
	_shade.queue_redraw()


func _draw_spotlight() -> void:
	if not _spot.has_area():
		return
	var bounds: Rect2 = _host.refs.management_surface.get_global_rect()
	var tint := Color(0.08, 0.06, 0.04, 0.32)
	_shade.draw_rect(Rect2(bounds.position, Vector2(bounds.size.x, _spot.position.y - bounds.position.y)), tint)
	_shade.draw_rect(Rect2(bounds.position.x, _spot.end.y, bounds.size.x, bounds.end.y - _spot.end.y), tint)
	_shade.draw_rect(Rect2(bounds.position.x, _spot.position.y, _spot.position.x - bounds.position.x, _spot.size.y), tint)
	_shade.draw_rect(Rect2(_spot.end.x, _spot.position.y, bounds.end.x - _spot.end.x, _spot.size.y), tint)
	var above := _card.position.y < _spot.position.y
	var base := Vector2(_spot.get_center().x, _card.position.y + _card.size.y if above else _card.position.y)
	var tip := base + Vector2(0, 14 if above else -14)
	_shade.draw_colored_polygon(PackedVector2Array([base - Vector2(11, 0), tip, base + Vector2(11, 0)]), UI.PAPER_BASE)


func _on_primary_pressed() -> void:
	if _summary.all_done:
		_controller.request_action("beginner_guide_claim", "")
	elif not _summary.current_step.is_empty():
		_host._navigate(str(_summary.current_step.page))


func _on_action_executed(_action: String, _id: String, _domain: StringName, _result: Dictionary) -> void:
	refresh()


func _on_page_navigated(_from_page: String, to_page: String) -> void:
	if to_page == "pvp" and _summary.get("visible", false):
		_controller.request_action("beginner_guide_visit", "")
	refresh()


static func _step_title(step_id: String) -> String:
	match step_id:
		"expedition":
			return GameText.interface("beginner_guide.step.expedition.title")
		"roster":
			return GameText.interface("beginner_guide.step.roster.title")
		"camp":
			return GameText.interface("beginner_guide.step.camp.title")
		"workshop":
			return GameText.interface("beginner_guide.step.workshop.title")
		_:
			return GameText.interface("beginner_guide.step.social.title")


static func _step_hint(step_id: String) -> String:
	match step_id:
		"expedition":
			return GameText.interface("beginner_guide.step.expedition.hint")
		"roster":
			return GameText.interface("beginner_guide.step.roster.hint")
		"camp":
			return GameText.interface("beginner_guide.step.camp.hint")
		"workshop":
			return GameText.interface("beginner_guide.step.workshop.hint")
		_:
			return GameText.interface("beginner_guide.step.social.hint")
