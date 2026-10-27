extends RefCounted
## Independent native windows, each following its monitor's work area and DPI.
const Layout = preload("res://scripts/views/window_layout.gd")
const SCALE_OPTIONS := [0.0, 0.85, 0.7, 0.5]
signal layout_changed
signal preferences_changed
var pinned := false
var compact := false
var concealed := false
var dock_anchored := true
var dock_positions := {}
var ui_scale := 0.0 # 0 is the full-width camp; other values uniformly reduce it.
var dock: Window
var management: Window
var dialog: Window
var management_screen := 0
var management_layout := "panel"
var management_layouts := {}
var scales := {}
var canvas_sizes := {}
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
	# The boot window starts tiny and unfocusable; restore input with the real UI.
	dock.unfocusable = false
	for window in [dock, management, dialog]:
		window.borderless = true
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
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
	if screen_metrics.is_valid():
		return screen_metrics.call(screen).scale
	if DisplayServer.get_name() == "headless":
		return 1.0
	# Windows reports 96 DPI at 100%; older builds do not expose screen_get_scale.
	if OS.get_name() == "Windows":
		return maxf(1.0, DisplayServer.screen_get_dpi(screen) / 96.0)
	return maxf(1.0, DisplayServer.screen_get_scale(screen))

func _plan(screen: int, reserve_dock := true) -> Dictionary:
	return Layout.plan(_usable(screen), _scale(screen), reserve_dock, ui_scale if ui_scale > 0 else 1.0)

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
	var dock_plan := _plan(dock_screen)
	var manager_plan := _plan(management_screen, management_screen == dock_screen and dock_anchored and not compact and not concealed)
	var resident_rect: Rect2i = dock_plan.concealed if concealed else (dock_plan.floating if compact else dock_plan.dock)
	var full_camp := not compact and not concealed
	_update_window(dock, resident_rect, _usable(dock_screen), dock_plan.dock_scale if full_camp else dock_plan.scale, reset, dock_screen, dock_plan.dock_canvas if full_camp else Vector2i.ZERO)
	if not compact and not concealed:
		# Keep the bottom anchor until the player moves the camp.
		var origin: Vector2i = _dock_anchor(_usable(dock_screen)) if dock_anchored else dock.position
		dock.position = Layout.clamp_position(origin, dock.size, _usable(dock_screen))
	_update_window(management, manager_plan.map if management_layout == "map" else manager_plan.management, manager_plan.management_bounds, manager_plan.scale, reset, management_screen)
	var dialog_screen := management_screen if management.visible else dock_screen
	var dialog_plan := _plan(dialog_screen, false)
	_update_window(dialog, dialog_plan.dialog, _usable(dialog_screen), dialog_plan.scale, reset, dialog_screen)

func _update_window(window: Window, desired: Rect2i, bounds: Rect2i, scale: float, reset: bool, screen: int, canvas_size := Vector2i.ZERO) -> void:
	var signature := [bounds, scale, screen, desired.size, canvas_size]
	if not reset and signatures.get(window, []) == signature:
		return
	var first := not signatures.has(window)
	signatures[window] = signature
	applying = true
	scales[window] = scale
	canvas_sizes[window] = canvas_size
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
	var logical: Vector2i = canvas_sizes.get(window, Vector2i.ZERO)
	if logical == Vector2i.ZERO:
		logical = Vector2i(roundi(window.size.x / scales[window]), roundi(window.size.y / scales[window]))
	if window.content_scale_size != logical:
		window.content_scale_size = logical
	if window == dock and dock_anchored and not compact and not concealed and not Engine.is_embedded_in_editor():
		# Retina may round a requested odd physical height down by one pixel.
		# Anchor the acknowledged window size rather than the planned size.
		dock.position = _dock_anchor(_usable(_screen(dock)))
	layout_changed.emit()

func _dock_anchor(usable: Rect2i) -> Vector2i:
	return usable.position + Vector2i((usable.size.x - dock.size.x) / 2, usable.size.y - dock.size.y)

func set_scale(value: float) -> void:
	ui_scale = value if value in SCALE_OPTIONS else 0.0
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

func start_at_bottom() -> void:
	# A new launch always opens the camp at the current monitor's bottom.
	# Dragged positions and collapsed modes remain local to one running session.
	compact = false
	concealed = false
	dock_anchored = true
	dock_positions.clear()
	dock.title = "远征旅团 · 营地"
	signatures.erase(dock)
	refresh(false, -1, _screen(dock))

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
		origin = _dock_anchor(_usable(screen))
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
