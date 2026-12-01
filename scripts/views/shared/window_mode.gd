extends RefCounted
## Independent native windows, each following its monitor's work area and DPI.
const Layout = preload("res://scripts/views/shared/window_layout.gd")
const SCALE_OPTIONS := [0.0, 0.85, 0.7, 0.5]
signal layout_changed
signal preferences_changed
## 托盘图标被点时发这个：真正的"恢复"动作在 game_view 手里（它知道要切回哪个模式）。
signal restore_requested
signal menu_action_requested(action: String)
var pinned := false
var dock_pinned := true
var compact := false
var concealed := false
## 真隐藏时用的托盘图标；null 表示还没建 / 这个平台建不出来。
var indicator: StatusIndicator
var _tray_hidden := false
var _concealed_borderless := false
var dock_anchored := true
var dock_positions := {}
var ui_scale := 0.0 # 0 is the full-width camp; other values uniformly reduce it.
var dock: Window
var management: Window
var dialog: Window
var showcase: Window
var dialog_canvas := Layout.DIALOG_SIZE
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

func configure(dock_window: Window, management_window: Window, dialog_window: Window, showcase_window: Window = null) -> void:
	dock = dock_window
	management = management_window
	dialog = dialog_window
	showcase = showcase_window
	dock.gui_embed_subwindows = false
	dock.title = GameText.interface("window_mode.configure.dock_title")
	management.title = GameText.interface("window_mode.configure.management_title")
	dialog.title = GameText.interface("window_mode.configure.dialog_title")
	dock.unresizable = true
	dock.always_on_top = dock_pinned
	dock.transparent = true
	dock.transparent_bg = true
	# The boot window starts tiny and unfocusable; restore input with the real UI.
	dock.unfocusable = false
	var managed_windows: Array[Window] = [dock, management, dialog]
	if showcase != null:
		showcase.title = GameText.interface("window_mode.configure.showcase_title")
		showcase.gui_embed_subwindows = true
		showcase.transparent = true
		showcase.transparent_bg = true
		showcase.unresizable = true
		showcase.always_on_top = true
		showcase.unfocusable = true
		managed_windows.append(showcase)
	for window in managed_windows:
		window.borderless = true
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		window.size_changed.connect(_sync_canvas.bind(window))
	management.gui_embed_subwindows = true
	management.transparent = true
	management.transparent_bg = true
	management.unresizable = true
	dialog.gui_embed_subwindows = true
	dialog.transparent = true
	dialog.transparent_bg = true
	dialog.unresizable = true
	dialog.always_on_top = true
	management_screen = _screen(dock)
	refresh(true)
	if _persistent_indicator():
		_ensure_indicator.call_deferred()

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
	var resident_canvas: Vector2i = dock_plan.dock_canvas if full_camp else (dock_plan.floating_canvas if (compact and not concealed) else Vector2i.ZERO)
	_update_window(dock, resident_rect, _usable(dock_screen), dock_plan.dock_scale if full_camp else dock_plan.scale, reset, dock_screen, resident_canvas)
	if not compact and not concealed:
		# Keep the bottom anchor until the player moves the camp.
		var origin: Vector2i = _dock_anchor(_usable(dock_screen)) if dock_anchored else dock.position
		dock.position = Layout.clamp_position(origin, dock.size, _usable(dock_screen))
	_update_window(management, manager_plan.management, manager_plan.management_bounds, manager_plan.management_scale, reset, management_screen, manager_plan.management_canvas)
	var dialog_screen := management_screen if management.visible else dock_screen
	var dialog_plan := _plan(dialog_screen, false)
	var dialog_rect: Rect2i = dialog_plan.dialog
	var compact_size := Vector2i(dialog_canvas * dialog_plan.scale).min(dialog_rect.size)
	dialog_rect.position += (dialog_rect.size - compact_size) / 2
	dialog_rect.size = compact_size
	_update_window(dialog, dialog_rect, _usable(dialog_screen), dialog_plan.scale, reset, dialog_screen)
	sync_showcase(dock_screen)


func sync_showcase(dock_screen := -1) -> void:
	if showcase == null or dock == null or management == null:
		return
	var resolved_dock := dock_screen if dock_screen >= 0 else _screen(dock)
	var showcase_screen := management_screen if management.visible else resolved_dock
	var showcase_plan := _plan(showcase_screen, showcase_screen == resolved_dock and dock_anchored and not compact and not concealed)
	_update_window(showcase, showcase_plan.showcase, showcase_plan.management_bounds, showcase_plan.showcase_scale, true, showcase_screen, showcase_plan.showcase_canvas)

func _update_window(window: Window, desired: Rect2i, bounds: Rect2i, scale: float, reset: bool, screen: int, canvas_size := Vector2i.ZERO) -> void:
	var signature := [bounds, scale, screen, desired.size, canvas_size]
	if not reset and signatures.get(window, []) == signature:
		return
	var first := not signatures.has(window)
	signatures[window] = signature
	applying = true
	scales[window] = scale
	canvas_sizes[window] = canvas_size
	window.min_size = Vector2i.ZERO
	window.max_size = Vector2i.ZERO
	window.size = desired.size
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
	management_layouts[management_layout] = {"position": management.position}
	management_layout = value
	signatures.erase(management)
	refresh()
	if management_layouts.has(value):
		var saved: Dictionary = management_layouts[value]
		var bounds: Rect2i = signatures[management][0]
		management.position = Layout.clamp_position(saved.position, management.size, bounds)
		_sync_canvas(management)

func reset_layout() -> void:
	dock_positions.clear()
	management_layouts.clear()
	dock_anchored = true
	refresh(true, _screen(dock))
	preferences_changed.emit()

func snap_dock_to_bottom() -> void:
	if compact or concealed:
		return
	dock_positions.erase("camp")
	dock_anchored = true
	signatures.erase(dock)
	refresh(true, _screen(dock))
	preferences_changed.emit()

func start_at_bottom() -> void:
	# A new launch always opens the camp at the current monitor's bottom.
	# Dragged positions and collapsed modes remain local to one running session.
	compact = false
	concealed = false
	dock_anchored = true
	dock_positions.clear()
	dock.title = GameText.interface("window_mode.configure.dock_title")
	signatures.erase(dock)
	refresh(false, -1, _screen(dock))

func set_compact(enabled: bool) -> void:
	if concealed:
		set_concealed(false)
	if compact == enabled:
		return
	dock_positions["floating" if compact else "camp"] = dock.position
	compact = enabled
	dock.title = GameText.interface("window_mode.set_compact.dock_title") if compact else GameText.interface("window_mode.configure.dock_title")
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
	if not concealed:
		_apply_conceal(false)
	var key := _mode_key()
	var screen := _screen_at_position(dock_positions[key]) if dock_positions.has(key) else _screen(dock)
	signatures.erase(dock)
	refresh(false, -1, screen)
	_restore_resident_position(screen, old_bottom_left - Vector2i(0, dock.size.y))
	dock.title = GameText.interface("window_mode.set_concealed.dock_title") if concealed else (GameText.interface("window_mode.set_compact.dock_title") if compact else GameText.interface("window_mode.configure.dock_title"))
	if concealed:
		_apply_conceal(true)
	preferences_changed.emit()


## 隐藏 = **窗口真的消失**，不是缩成 40×40 挂在屏幕边上。
##
## 旧做法（缩成一只 40 像素的小眼睛停在原地）的毛病是"藏了但没藏干净"：
## 屏幕上永远留着一个小方块，而且它就在营地下沿，视觉上还是一坨界面。
##
## 现在改成：**最小化**窗口 + 系统托盘图标（StatusIndicator）。
## 菜单提供恢复和退出；macOS 菜单栏图标在营地显示时也常驻。
##
## 为什么是"最小化"而不是 `hide()`：营地就是主窗口（root viewport），
## Godot 对主窗口直接报 "Can't change visibility of main window." —— `hide()` 是空操作。
## 最小化才是主窗口唯一能"真的从桌面上消失"的手段，任务栏图标还在，
## 加上托盘图标就有了两条回来的路。
## 托盘建不出来的环境（headless、个别 Linux 桌面）**不最小化**，
## 继续用 refresh() 里那个 40×40 的常驻条——宁可小，也不能出现"叫不回来"。
func is_hidden_to_tray() -> bool:
	return concealed and _tray_hidden

func _apply_conceal(enabled: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if enabled:
		if showcase != null:
			showcase.visible = false
		if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR) or _ensure_indicator() == null:
			return
		indicator.visible = true
		if OS.get_name() == "macOS" and not _tray_hidden:
			# macOS ignores minimization of a borderless window. Restore its native
			# frame while minimized, then put the camp frame back when revealing it.
			_concealed_borderless = dock.borderless
			dock.borderless = false
		_tray_hidden = true
		if OS.get_name() == "macOS":
			_finish_minimize.call_deferred()
		else:
			dock.mode = Window.MODE_MINIMIZED
	else:
		if _tray_hidden:
			_tray_hidden = false
			# 先回普通模式再刷新几何：最小化状态下的 size 是(0,0)，
			# 直接 refresh 会把营地的尺寸算成 0。
			dock.mode = Window.MODE_WINDOWED
			if OS.get_name() == "macOS":
				dock.borderless = _concealed_borderless
			dock.grab_focus()
		if indicator != null:
			indicator.visible = _persistent_indicator()


func _finish_minimize() -> void:
	# Cocoa applies style changes asynchronously. Minimize after the native frame
	# update, without letting a rapid tray restore minimize the window again.
	await dock.get_tree().process_frame
	if is_instance_valid(dock) and concealed and _tray_hidden:
		dock.mode = Window.MODE_MINIMIZED


## macOS 常驻菜单栏；其他平台仅在营地隐藏时显示托盘。
func _persistent_indicator() -> bool:
	return OS.get_name() == "macOS" and DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR)


func _ensure_indicator() -> StatusIndicator:
	if indicator != null:
		return indicator
	indicator = StatusIndicator.new()
	indicator.name = "TrayIndicator"
	indicator.icon = UIIcons.texture("application/menu_bar" if OS.get_name() == "macOS" else "application/expedition-guild")
	dock.add_child(indicator)
	var menu := PopupMenu.new()
	menu.name = "TrayMenu"
	menu.add_item(GameText.interface("macos_menu.ready_3"), 0)
	if OS.get_name() == "macOS":
		menu.add_item(GameText.interface("macos_menu.ready_4"), 2)
		menu.add_item(GameText.interface("macos_menu.ready_5"), 3)
		menu.add_separator()
		menu.add_item(GameText.interface("macos_menu.ready_8"), 4)
		menu.add_item(GameText.interface("macos_menu.ready"), 5)
		menu.add_item(GameText.interface("macos_menu.ready_9"), 6)
		menu.add_item(GameText.interface("macos_menu.ready_10"), 7)
		menu.add_separator()
	menu.add_item(GameText.interface("window_mode.ensure_indicator"), 1)
	menu.id_pressed.connect(_on_tray_menu)
	indicator.add_child(menu)
	# StatusIndicator.menu 是 **NodePath**（相对指示器自己），不是节点引用。
	indicator.menu = NodePath(menu.name)
	indicator.pressed.connect(func(): restore_requested.emit())
	return indicator


func _on_tray_menu(id: int) -> void:
	if id == 0:
		restore_requested.emit()
		return
	var actions := {1: "quit", 2: "roster", 3: "expedition", 4: "save", 5: "settings", 6: "compact", 7: "hide"}
	if actions.has(id):
		menu_action_requested.emit.call_deferred(actions[id])

func export_dock_preferences() -> Dictionary:
	var positions := dock_positions.duplicate()
	positions[_mode_key()] = dock.position
	return {"compact": compact, "concealed": concealed, "anchored": dock_anchored, "positions": positions}

func restore_dock_preferences(data: Dictionary) -> void:
	compact = data.get("compact", false) == true
	concealed = data.get("concealed", false) == true
	if not concealed:
		_apply_conceal(false)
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
	dock.title = GameText.interface("window_mode.set_concealed.dock_title") if concealed else (GameText.interface("window_mode.set_compact.dock_title") if compact else GameText.interface("window_mode.configure.dock_title"))
	# 上次退出时是"藏起来"的状态：这次也得照样藏起来，并且必须把托盘图标挂上，
	# 否则启动就是一个看不见、也没有入口的进程。
	if concealed:
		_apply_conceal(true)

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

func open_dialog(_dock: Window, _management: Window, _dialog: Window, logical_size := Layout.DIALOG_SIZE) -> void:
	dialog_canvas = logical_size
	refresh()
	var usable := _usable(management_screen if management.visible else _screen(dock))
	var origin := management.position + (management.size - dialog.size) / 2 if management.visible else usable.position + (usable.size - dialog.size) / 2
	dialog.position = Layout.clamp_position(origin, dialog.size, usable)
	dialog.show()
	dialog.call_deferred("grab_focus")

func set_dock_pinned(enabled: bool) -> void:
	dock_pinned = enabled
	if dock == null or dock.always_on_top == enabled:
		return
	var reopen := DisplayServer.get_name() == "Windows" and dock.visible and not dock.is_embedded()
	if reopen:
		dock.hide()
	dock.always_on_top = enabled
	if reopen:
		dock.show()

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
