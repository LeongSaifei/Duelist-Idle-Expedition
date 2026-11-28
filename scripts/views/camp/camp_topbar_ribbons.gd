class_name CampTopbarRibbons
extends Node
## Coordinator for CampDock's mutually-exclusive 2nd-row hover-unfurl sky ribbons
## (MaterialsRibbon + SystemRibbon), diagonal hover-bridge grace timer, and sky canopy animation.

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Ribbon = preload("res://scripts/views/shared/sky_hover_ribbon.gd")

signal canopy_changed(value: float)
signal storehouse_requested
signal utility_visibility_changed(active: bool)
signal chrome_dirty

var host: Control
var materials_ribbon: SkyHoverRibbon
var system_ribbon: SkyHoverRibbon
var system_menu_btn: Button
var system_settings_btn: Button
var system_save_row: Button
var materials_rows: Dictionary = {}
var canopy_expand := 0.0

var _close_timer: Timer
var _ribbon_tween: Tween
var _canopy_tween: Tween
var _ribbon_y := 28.0
var _ribbon_h := 26.0
var _utility_margin_r := 8.0
var _resource_rect_fn: Callable = Callable()
var _utility_rect_fn: Callable = Callable()
var _is_res_point_fn: Callable = Callable()
var _active_page_fn: Callable = Callable()
var _nav_refs: Dictionary = {}
var _dock_refs: Dictionary = {}


func setup(
	p_host: Control,
	p_resources: Array[Dictionary],
	p_base_keys: Dictionary,
	p_nav: Dictionary,
	p_refs: Dictionary,
	p_ribbon_y: float,
	p_ribbon_h: float,
	p_utility_margin_r: float,
	p_resource_rect_fn: Callable,
	p_utility_rect_fn: Callable,
	p_is_res_point_fn: Callable,
	p_active_page_fn: Callable
) -> void:
	host = p_host
	_nav_refs = p_nav
	_dock_refs = p_refs
	_ribbon_y = p_ribbon_y
	_ribbon_h = p_ribbon_h
	_utility_margin_r = p_utility_margin_r
	_resource_rect_fn = p_resource_rect_fn
	_utility_rect_fn = p_utility_rect_fn
	_is_res_point_fn = p_is_res_point_fn
	_active_page_fn = p_active_page_fn
	_ensure_close_timer()
	_build_materials_ribbon(p_resources, p_base_keys)
	_build_system_ribbon()


func _ensure_close_timer() -> void:
	if is_instance_valid(_close_timer):
		return
	_close_timer = Timer.new()
	_close_timer.one_shot = true
	_close_timer.wait_time = 0.18
	_close_timer.timeout.connect(_check_hover_close)
	add_child(_close_timer)


func _create_ribbon(ribbon_name: String, min_w: float, separation: int) -> SkyHoverRibbon:
	var r := Ribbon.new()
	r.configure(ribbon_name, _ribbon_y, _ribbon_h, min_w, separation)
	r.mouse_entered.connect(cancel_close_check)
	r.mouse_exited.connect(schedule_close_check)
	host.add_child(r)
	return r


func _build_materials_ribbon(resources: Array[Dictionary], base_keys: Dictionary) -> void:
	if is_instance_valid(materials_ribbon):
		return
	materials_ribbon = _create_ribbon("MaterialsRibbon", 180.0, 4)
	var hov := UI.sky_slip(Color(0.07, 0.065, 0.06, 0.36), Color(1.0, 0.96, 0.88, 0.20), 4)
	var prs := UI.sky_slip(Color(0.05, 0.045, 0.04, 0.50), Color(1.0, 0.96, 0.88, 0.24), 4)

	for entry in resources:
		var key := String(entry.key)
		if base_keys.has(key):
			continue
		var item_btn := Button.new()
		item_btn.name = key.capitalize() + "Item"
		item_btn.flat = true
		item_btn.focus_mode = Control.FOCUS_NONE
		item_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		item_btn.custom_minimum_size = Vector2(0, 24)
		item_btn.tooltip_text = String(entry.tip)
		item_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		item_btn.add_theme_stylebox_override("hover", hov)
		item_btn.add_theme_stylebox_override("pressed", prs)
		item_btn.mouse_entered.connect(cancel_close_check)
		item_btn.mouse_exited.connect(schedule_close_check)
		item_btn.pressed.connect(func():
			close_all()
			storehouse_requested.emit())
		var wrap := MarginContainer.new()
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_theme_constant_override("margin_left", 4)
		wrap.add_theme_constant_override("margin_right", 4)
		var inner := HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 3)
		wrap.add_child(inner)
		var ico := UI.icon_rect(String(entry.icon), 15, &"dark_color", true)
		inner.add_child(ico)
		var amt_l := Label.new()
		amt_l.text = "0"
		amt_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		amt_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		amt_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.apply_sky_ink(amt_l, UI.SKY_INK, 12, 0.42, 0.78)
		inner.add_child(amt_l)
		item_btn.add_child(wrap)
		wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		materials_ribbon.row.add_child(item_btn)
		materials_rows[key] = {"button": item_btn, "icon": ico, "amount": amt_l, "wrap": wrap, "color": String(entry.color)}


func _build_system_ribbon() -> void:
	if is_instance_valid(system_menu_btn):
		return
	system_menu_btn = Button.new()
	system_menu_btn.name = "SystemMenuButton"
	system_menu_btn.tooltip_text = GameText.tooltips("camp_topbar_ribbons.build_system_ribbon.system_menu_btn")
	system_menu_btn.accessibility_name = GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.system_menu_btn_accessibility_name")
	system_menu_btn.focus_mode = Control.FOCUS_NONE
	system_menu_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	system_menu_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	system_menu_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.button_icon(system_menu_btn, "settings", 16, &"dark_color")
	system_menu_btn.mouse_entered.connect(open_system)
	system_menu_btn.mouse_exited.connect(schedule_close_check)
	system_menu_btn.pressed.connect(toggle_system)
	host.add_child(system_menu_btn)

	system_ribbon = _create_ribbon("SystemRibbon", 144.0, 3)

	system_settings_btn = Ribbon.make_action_button(GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.system_settings_btn"), GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.system_settings_btn_2"), false, func():
		close_all()
		if _nav_refs.has("settings") and is_instance_valid(_nav_refs.settings):
			_nav_refs.settings.pressed.emit(),
		cancel_close_check, schedule_close_check)
	system_ribbon.row.add_child(system_settings_btn)
	system_ribbon.row.add_child(Ribbon.make_hairline())

	system_save_row = Ribbon.make_action_button(GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.system_save_row"), GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.system_save_row_2"), false, func():
		close_all()
		if _dock_refs.has("save") and is_instance_valid(_dock_refs.save):
			_dock_refs.save.pressed.emit(),
		cancel_close_check, schedule_close_check)
	system_ribbon.row.add_child(system_save_row)
	system_ribbon.row.add_child(Ribbon.make_hairline())

	var hide_btn := Ribbon.make_action_button(GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.hide_btn"), GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.hide_btn_2"), false, func():
		close_all()
		if _dock_refs.has("hide_dock") and is_instance_valid(_dock_refs.hide_dock):
			_dock_refs.hide_dock.pressed.emit(),
		cancel_close_check, schedule_close_check)
	system_ribbon.row.add_child(hide_btn)
	system_ribbon.row.add_child(Ribbon.make_hairline())

	var quit_btn := Ribbon.make_action_button(GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.quit_btn"), GameText.camp_ui("camp_topbar_ribbons.build_system_ribbon.quit_btn_2"), true, func():
		close_all()
		if _dock_refs.has("quit") and is_instance_valid(_dock_refs.quit):
			_dock_refs.quit.pressed.emit(),
		cancel_close_check, schedule_close_check)
	system_ribbon.row.add_child(quit_btn)


func is_materials_open() -> bool:
	return is_instance_valid(materials_ribbon) and materials_ribbon.visible


func is_system_open() -> bool:
	return is_instance_valid(system_ribbon) and system_ribbon.visible


func is_any_open() -> bool:
	return is_materials_open() or is_system_open()


func cancel_close_check() -> void:
	if is_instance_valid(_close_timer):
		_close_timer.stop()


func schedule_close_check() -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	if not is_any_open():
		return
	_ensure_close_timer()
	_close_timer.start()


func point_in_active_zone(p: Vector2) -> bool:
	if is_materials_open():
		var res_rect: Rect2 = _resource_rect_fn.call() if _resource_rect_fn.is_valid() else Rect2()
		if materials_ribbon.contains_hover_bridge(p, res_rect):
			return true
	if is_system_open() and is_instance_valid(system_menu_btn):
		var sys_rect := Rect2(system_menu_btn.position, system_menu_btn.size)
		if system_ribbon.contains_hover_bridge(p, sys_rect):
			return true
	return false


func _check_hover_close() -> void:
	if not is_instance_valid(host):
		return
	var det := host.get_global_transform_with_canvas().determinant()
	if not is_zero_approx(det):
		var p := host.get_local_mouse_position()
		if Rect2(Vector2.ZERO, host.size).has_point(p) and point_in_active_zone(p):
			return
	close_all()


func _set_canopy_expand(value: float) -> void:
	canopy_expand = clampf(value, 0.0, 1.0)
	canopy_changed.emit(canopy_expand)


func _animate_canopy(expanded: bool) -> void:
	var target := 1.0 if expanded else 0.0
	if _canopy_tween != null:
		_canopy_tween.kill()
		_canopy_tween = null
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless" or not is_instance_valid(host) or not host.is_inside_tree():
		_set_canopy_expand(target)
		return
	_canopy_tween = TweenSlots.restart_tween(self, &"canopy_tween")
	_canopy_tween.tween_method(_set_canopy_expand, canopy_expand, target, 0.13 if expanded else 0.16).set_trans(Tween.TRANS_SINE)


func _show_ribbon(ribbon: SkyHoverRibbon) -> void:
	if not is_instance_valid(ribbon):
		return
	cancel_close_check()
	arrange()
	var already_visible := ribbon.visible
	ribbon.visible = true
	_animate_canopy(true)
	if already_visible:
		return
	_ribbon_tween = ribbon.reveal(_ribbon_tween)


func arrange() -> void:
	if not is_instance_valid(host):
		return
	var w := host.size.x
	if is_instance_valid(materials_ribbon):
		var res_rect: Rect2 = _resource_rect_fn.call() if _resource_rect_fn.is_valid() else Rect2()
		var anchor_r := res_rect.end.x if res_rect.has_area() else (w - 68.0)
		materials_ribbon.arrange_in(w, anchor_r)
	if is_instance_valid(system_ribbon):
		var util_rect: Rect2 = _utility_rect_fn.call() if _utility_rect_fn.is_valid() else Rect2()
		var anchor_r := util_rect.end.x if util_rect.has_area() else (w - _utility_margin_r)
		system_ribbon.arrange_in(w, anchor_r)


func sync_materials_widths() -> void:
	for key in materials_rows:
		var entry: Dictionary = materials_rows[key]
		var btn: Button = entry.button
		var amt_l: Label = entry.amount
		var font := amt_l.get_theme_font("font")
		var tw := ceilf(font.get_string_size(amt_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) if font != null else 14.0
		btn.custom_minimum_size = Vector2(4.0 + 15.0 + 3.0 + tw + 4.0, 24.0)


func update_material_row(key: String, compact_text: String, amount: int, hint: String) -> void:
	if not materials_rows.has(key):
		return
	var row: Dictionary = materials_rows[key]
	var amt_l: Label = row.amount
	var ico: TextureRect = row.icon
	var btn: Button = row.button
	amt_l.text = compact_text
	var alpha := 1.0 if amount > 0 else 0.42
	var ink_c := Color(UI.SKY_INK.r, UI.SKY_INK.g, UI.SKY_INK.b, alpha)
	amt_l.add_theme_color_override("font_color", ink_c)
	ico.modulate = Color(1.0, 1.0, 1.0, alpha)
	btn.tooltip_text = hint


func open_materials() -> void:
	if not is_instance_valid(materials_ribbon):
		return
	if is_system_open():
		system_ribbon.visible = false
	sync_materials_widths()
	_show_ribbon(materials_ribbon)
	chrome_dirty.emit()


func toggle_materials() -> void:
	if not is_instance_valid(materials_ribbon):
		return
	if materials_ribbon.visible:
		close_all()
		return
	open_materials()


func open_system() -> void:
	if not is_instance_valid(system_ribbon) or not is_instance_valid(system_menu_btn):
		return
	if is_materials_open():
		materials_ribbon.visible = false
	var cur_page: String = String(_active_page_fn.call()) if _active_page_fn.is_valid() else ""
	if is_instance_valid(system_settings_btn):
		system_settings_btn.add_theme_color_override("font_color", Color("ffe7b5") if cur_page == "settings" else UI.SKY_INK)
	if is_instance_valid(system_save_row) and _dock_refs.has("save") and is_instance_valid(_dock_refs.save) and not _dock_refs.save.tooltip_text.is_empty():
		system_save_row.tooltip_text = _dock_refs.save.tooltip_text
	_show_ribbon(system_ribbon)
	utility_visibility_changed.emit(true)
	chrome_dirty.emit()


func toggle_system() -> void:
	if not is_instance_valid(system_ribbon) or not is_instance_valid(system_menu_btn):
		return
	if system_ribbon.visible:
		close_all()
		return
	open_system()


func close_all() -> bool:
	cancel_close_check()
	var changed := false
	if is_materials_open():
		materials_ribbon.visible = false
		changed = true
	if is_system_open():
		system_ribbon.visible = false
		changed = true
	if changed or canopy_expand > 0.001:
		_animate_canopy(false)
		utility_visibility_changed.emit(false)
		chrome_dirty.emit()
	return changed


func dismiss_on_outside_click(event: InputEvent) -> void:
	if not is_any_open():
		return
	if event is InputEventMouseButton and event.pressed and is_instance_valid(host):
		var det := host.get_global_transform_with_canvas().determinant()
		if not is_zero_approx(det):
			var p := host.get_local_mouse_position()
			var in_mat := is_materials_open() and (Rect2(materials_ribbon.position, materials_ribbon.size).has_point(p) or (_is_res_point_fn.is_valid() and bool(_is_res_point_fn.call(p))))
			var sys_rect := Rect2(system_menu_btn.position, system_menu_btn.size) if is_instance_valid(system_menu_btn) else Rect2()
			var in_sys := is_system_open() and system_ribbon.contains_direct_hit(p, sys_rect)
			if not in_mat and not in_sys:
				close_all()
