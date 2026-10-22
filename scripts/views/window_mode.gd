extends RefCounted
## Independent native windows, each following its monitor's work area and DPI.
const Layout = preload("res://scripts/views/window_layout.gd")
signal layout_changed
signal preferences_changed
var pinned := false
var compact := false
var concealed := false
var dock_anchored := true
var dock_positions := {}
var ui_scale := 0.0 # 0 follows the OS; other values are explicit magnifications.
var dock: Window
var management: Window
var dialog: Window
var management_screen := 0
var management_layout := "panel"
var management_layouts := {}
var scales := {}
var signatures := {}
var poll_clock := 0.0
var applying := false
var screen_metrics: Callable # Optional provider for simulated display tests.
var drag_handler: Callable # Optional native drag adapter for input-routing tests.

func configure(dock_window: Window, management_window: Window, dialog_window: Window) -> void:
	dock = dock_window
	management = management_window
	dialog = dialog_window
	dock.gui_embed_subwindows = false
	dock.title = "远征旅团 · 营地"
	dock.unresizable = true
	dock.always_on_top = true
	dock.transparent = true
	dock.transparent_bg = true
	for window in [dock, management, dialog]:
		window.borderless = true
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		window.size_changed.connect(_sync_canvas.bind(window))
	management.gui_embed_subwindows = true
	management.transparent = true
	management.transparent_bg = true
	management.unresizable = false
	dialog.gui_embed_subwindows = true
	dialog.unresizable = true
	dialog.always_on_top = true
	management_screen = _screen(dock)
	refresh(true)

func _screen(window: Window) -> int:
	if DisplayServer.get_name() == "headless":
		return 0
	return clampi(window.current_screen, 0, DisplayServer.get_screen_count() - 1)

func _usable(screen: int) -> Rect2i:
	if screen_metrics.is_valid():
		return screen_metrics.call(screen).usable
	if DisplayServer.get_name() == "headless":
		return Rect2i(0, 0, 1920, 1040)
	return DisplayServer.screen_get_usable_rect(screen)

func _scale(screen: int) -> float:
	if ui_scale > 0.0:
		return ui_scale
	if screen_metrics.is_valid():
		return screen_metrics.call(screen).scale
	if DisplayServer.get_name() == "headless":
		return 1.0
	# Windows reports 96 DPI at 100%; older builds do not expose screen_get_scale.
	if OS.get_name() == "Windows":
		return maxf(1.0, DisplayServer.screen_get_dpi(screen) / 96.0)
	return maxf(1.0, DisplayServer.screen_get_scale(screen))

func tick(delta: float) -> void:
	poll_clock += delta
	if poll_clock >= 0.5:
		poll_clock = 0.0
		refresh()
		var key := _mode_key()
		if dock_positions.get(key) != dock.position:
			dock_positions[key] = dock.position
			preferences_changed.emit()

func refresh(reset := false, target_screen := -1, resident_screen := -1) -> void:
	var dock_screen := resident_screen if resident_screen >= 0 else _screen(dock)
	if target_screen >= 0:
		management_screen = target_screen
	elif management.visible:
		management_screen = _screen(management)
	elif DisplayServer.get_name() != "headless" and management_screen >= DisplayServer.get_screen_count():
		management_screen = dock_screen
	var dock_plan := Layout.plan(_usable(dock_screen), _scale(dock_screen))
	var manager_plan := Layout.plan(_usable(management_screen), _scale(management_screen), management_screen == dock_screen and dock_anchored and not compact and not concealed)
	var resident_rect: Rect2i = dock_plan.concealed if concealed else (dock_plan.floating if compact else dock_plan.dock)
	_update_window(dock, resident_rect, _usable(dock_screen), dock_plan.scale, reset, dock_screen)
	if not compact and not concealed:
		# Fill the current monitor after a drag, preserving its chosen vertical position.
		var origin: Vector2i = resident_rect.position if dock_anchored else dock.position
		dock.position = Layout.clamp_position(origin, dock.size, _usable(dock_screen))
	_update_window(management, manager_plan.map if management_layout == "map" else manager_plan.management, manager_plan.management_bounds, manager_plan.scale, reset, management_screen)
	var dialog_screen := management_screen if management.visible else dock_screen
	var dialog_plan := Layout.plan(_usable(dialog_screen), _scale(dialog_screen), false)
	_update_window(dialog, dialog_plan.dialog, _usable(dialog_screen), dialog_plan.scale, reset, dialog_screen)

func _update_window(window: Window, desired: Rect2i, bounds: Rect2i, scale: float, reset: bool, screen: int) -> void:
	var signature := [bounds, scale, screen, desired.size]
	if not reset and signatures.get(window, []) == signature:
		return
	var first := not signatures.has(window)
	signatures[window] = signature
	applying = true
	scales[window] = scale
	# The previous monitor's minimum must not prevent fitting a smaller monitor.
	window.min_size = Vector2i.ZERO
	window.max_size = Vector2i.ZERO
	var target_size := desired.size
	if window == management:
		var minimum := Vector2i(Layout.MIN_MANAGEMENT * scale).min(bounds.size)
		if not first and not reset:
			target_size = Vector2i(window.content_scale_size * scale).clamp(minimum, bounds.size)
		window.min_size = minimum
		window.max_size = bounds.size
	window.size = target_size
	var origin := desired.position if first or reset or (window == dock and dock_anchored and not compact and not concealed) else window.position
	window.position = Layout.clamp_position(origin, window.size, bounds)
	applying = false
	_sync_canvas(window)

func _sync_canvas(window: Window) -> void:
	if applying or not scales.has(window):
		return
	var logical := Vector2i(roundi(window.size.x / scales[window]), roundi(window.size.y / scales[window]))
	if window.content_scale_size != logical:
		window.content_scale_size = logical
	layout_changed.emit()

func set_scale(value: float) -> void:
	ui_scale = value if value in [0.0, 1.0, 1.25, 1.5, 2.0] else 0.0
	refresh()

func set_management_layout(value: String) -> void:
	if management_layout == value:
		return
	management_layouts[management_layout] = {"size": management.content_scale_size, "position": management.position}
	management_layout = value
	signatures.erase(management)
	refresh()
	if management_layouts.has(value):
		var saved: Dictionary = management_layouts[value]
		management.size = Vector2i(saved.size * scales[management]).clamp(management.min_size, management.max_size)
		var bounds: Rect2i = signatures[management][0]
		management.position = Layout.clamp_position(saved.position, management.size, bounds)
		_sync_canvas(management)

func reset_layout() -> void:
	dock_positions.clear()
	management_layouts.clear()
	dock_anchored = true
	refresh(true, _screen(dock))
	preferences_changed.emit()

func set_compact(enabled: bool) -> void:
	if concealed:
		set_concealed(false)
	if compact == enabled:
		return
	dock_positions["floating" if compact else "camp"] = dock.position
	compact = enabled
	dock.title = "远征旅团 · 悬浮窗" if compact else "远征旅团 · 营地"
	var key := "floating" if compact else "camp"
	var screen := _screen_at_position(dock_positions[key]) if dock_positions.has(key) else _screen(dock)
	signatures.erase(dock)
	refresh(false, -1, screen)
	_restore_resident_position(screen, dock.position)
	preferences_changed.emit()

func _mode_key() -> String:
	return "concealed" if concealed else ("floating" if compact else "camp")

func set_concealed(enabled: bool) -> void:
	if concealed == enabled:
		return
	dock_positions[_mode_key()] = dock.position
	var old_bottom_left := dock.position + Vector2i(0, dock.size.y)
	concealed = enabled
	var key := _mode_key()
	var screen := _screen_at_position(dock_positions[key]) if dock_positions.has(key) else _screen(dock)
	signatures.erase(dock)
	refresh(false, -1, screen)
	_restore_resident_position(screen, old_bottom_left - Vector2i(0, dock.size.y))
	dock.title = "远征旅团" if concealed else ("远征旅团 · 悬浮窗" if compact else "远征旅团 · 营地")
	preferences_changed.emit()

func export_dock_preferences() -> Dictionary:
	var positions := dock_positions.duplicate()
	positions[_mode_key()] = dock.position
	return {"compact": compact, "concealed": concealed, "anchored": dock_anchored, "positions": positions}

func restore_dock_preferences(data: Dictionary) -> void:
	compact = data.get("compact", false) == true
	concealed = data.get("concealed", false) == true
	dock_anchored = data.get("anchored", true) == true
	dock_positions.clear()
	var positions: Variant = data.get("positions", {})
	if positions is Dictionary:
		for key in ["camp", "floating", "concealed"]:
			if positions.get(key) is Vector2i:
				dock_positions[key] = positions[key]
	var key := _mode_key()
	var screen := _screen_at_position(dock_positions[key]) if dock_positions.has(key) else _screen(dock)
	signatures.erase(dock)
	refresh(false, -1, screen)
	_restore_resident_position(screen, dock.position)
	dock.title = "远征旅团" if concealed else ("远征旅团 · 悬浮窗" if compact else "远征旅团 · 营地")

func _restore_resident_position(screen: int, fallback: Vector2i) -> void:
	var key := _mode_key()
	var origin: Vector2i = dock_positions.get(key, fallback)
	if key == "camp" and dock_anchored:
		# Saved coordinates may belong to a smaller screen or the old fixed-width bar.
		origin = Layout.plan(_usable(screen), _scale(screen)).dock.position
	dock.position = Layout.clamp_position(origin, dock.size, _usable(screen))
	dock_positions[key] = dock.position

func _screen_at_position(position: Vector2i) -> int:
	if DisplayServer.get_name() != "headless":
		for screen in range(DisplayServer.get_screen_count()):
			if _usable(screen).has_point(position):
				return screen
	return _screen(dock)

func open_management(_dock: Window, _management: Window) -> void:
	refresh()
	management.show()
	management.call_deferred("grab_focus")

func open_dialog(_dock: Window, _management: Window, _dialog: Window) -> void:
	refresh()
	var usable := _usable(management_screen if management.visible else _screen(dock))
	var origin := management.position + (management.size - dialog.size) / 2 if management.visible else usable.position + (usable.size - dialog.size) / 2
	dialog.position = Layout.clamp_position(origin, dialog.size, usable)
	dialog.show()
	dialog.call_deferred("grab_focus")

func set_pinned(window: Window, enabled: bool) -> void:
	pinned = enabled
	if window.always_on_top == enabled:
		return
	# Godot 4.7.2 on Windows drops native visibility when restyling a visible
	# borderless subwindow. Apply the flag while hidden, then restore input/focus.
	var reopen := DisplayServer.get_name() == "Windows" and window.visible and not window.is_embedded()
	var focus := window.gui_get_focus_owner() if reopen else null
	if reopen:
		window.hide()
	window.always_on_top = enabled
	if reopen:
		window.show()
		window.call_deferred("grab_focus")
		if is_instance_valid(focus):
			focus.call_deferred("grab_focus")

func drag(window: Window) -> void:
	if window == dock and not compact:
		dock_anchored = false
	if drag_handler.is_valid():
		drag_handler.call(window)
		return
	if DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_WINDOW_DRAG):
		DisplayServer.window_start_drag(window.get_window_id())
