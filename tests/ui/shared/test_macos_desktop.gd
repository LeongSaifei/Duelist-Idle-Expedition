extends SceneTree
## Native macOS integration, isolated saves; run with -- --smoke-test.
class DesktopApp extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		push_error("Use -- --smoke-test to protect player saves.")
		quit(1)
		return
	var app = load("res://scenes/main.tscn").instantiate()
	app.set_script(DesktopApp)
	root.add_child(app)
	await process_frame
	await process_frame
	var ui = app.view
	var ribbons = ui.camp_dock._topbar_ribbons
	var parent = ribbons.get_parent()
	var ribbon_index: int = ribbons.get_index()
	ribbons.system_ribbon.show()
	ribbons.schedule_close_check()
	if DisplayServer.get_name() != "headless":
		check(not ribbons._close_timer.is_stopped(), "hover exit schedules the live ribbon timer")
	parent.remove_child(ribbons)
	ribbons.schedule_close_check()
	check(ribbons._close_timer == null or ribbons._close_timer.is_stopped(), "detached ribbons ignore late hover exit")
	parent.add_child(ribbons)
	parent.move_child(ribbons, ribbon_index)
	ribbons.close_all()
	var menu = app.get_node("MacOSMenu")
	if OS.get_name() == "macOS" and DisplayServer.get_name() != "headless":
		check(ui.window_mode.indicator != null and ui.window_mode.indicator.visible, "menu bar icon exists immediately at launch")
		check(menu._menus.size() == 1, "native game menu is installed")
		var app_menu := NativeMenu.get_system_menu(NativeMenu.APPLICATION_MENU_ID)
		var index := NativeMenu.find_item_index_with_tag(app_menu, "expedition_guild:settings")
		# Godot's native getter uses find_keycode(","), which loses punctuation.
		check(index >= 0 and (NativeMenu.get_item_accelerator(app_menu, index) & KEY_MASK_META) != 0, "application settings shortcut uses the Command modifier")
		NativeMenu.get_item_callback(app_menu, index).call(NativeMenu.get_item_tag(app_menu, index))
		await process_frame
		check(ui.management_window.visible and ui.active_page == "settings", "native menu callback opens settings")
	ui.handle_desktop_action("hide")
	await process_frame
	check(ui.window_mode.concealed, "desktop menu hides the camp")
	if OS.get_name() == "macOS" and DisplayServer.get_name() != "headless":
		var win: Window = ui.get_window()
		check(ui.window_mode.is_hidden_to_tray() and win.borderless and not ui.refs.restore_dock.visible and win.size.x <= 4 and win.size.y <= 4,
			"macOS silent hide keeps borderless transparent tiny window with no native titlebar or eye pill (actual=%s)" % [win.size])
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")), "silent background hide mutes Master audio bus")
	if DisplayServer.get_name() == "headless":
		ui.window_mode._tray_hidden = true
		ui.window_mode._on_indicator_pressed(MOUSE_BUTTON_RIGHT, Vector2i.ZERO)
		check(ui.window_mode.concealed, "tray secondary click preserves the hidden state")
		ui.window_mode._on_indicator_pressed(MOUSE_BUTTON_LEFT, Vector2i.ZERO)
		check(not ui.window_mode.concealed and ui.refs.dock.visible, "one tray click restores the camp")
		ui.handle_desktop_action("hide")
	ui.window_mode._on_tray_menu(0)
	await process_frame
	check(not ui.window_mode.concealed and not ui.window_mode.compact, "status menu restores camp when hidden from full camp")
	if OS.get_name() == "macOS" and DisplayServer.get_name() != "headless":
		check(ui.window_mode.indicator.visible, "menu bar icon stays after restoring")
	# Hide from compact floating window -> waking via tray remembers compact mode, while "show" forces full camp.
	ui.handle_desktop_action("compact")
	await process_frame
	check(ui.window_mode.compact and ui.floating_status.visible, "menu enters compact floating companion")
	ui.handle_desktop_action("hide")
	await process_frame
	check(ui.window_mode.concealed and not ui.floating_status.visible, "hiding from compact floating window conceals silently")
	ui.window_mode._on_tray_menu(0)
	await process_frame
	check(not ui.window_mode.concealed and ui.window_mode.compact and ui.floating_status.visible, "waking from silent hide restores the pre-hide compact floating window")
	ui.handle_desktop_action("show")
	await process_frame
	check(not ui.window_mode.compact and not ui.window_mode.concealed and ui.refs.dock.visible, "explicit show camp restores full camp even after waking into compact")
	ui.window_mode._on_tray_menu(4)
	await process_frame
	check(FileAccess.file_exists(app.controller.saves.path), "status menu explicitly saves progress")
	var saved_level: int = app.controller.saves.read().roster[0].level
	app.controller.model.state.gold += 100
	var upgraded: Dictionary = app.controller.perform("upgrade", "knight")
	check(bool(upgraded.ok) and int(app.controller.saves.read().roster[0].level) == saved_level,
		"gameplay command returns with the previous save still on disk")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(int(app.controller.saves.read().roster[0].level) == saved_level + 1,
		"application focus loss flushes the queued progress to disk")
	ui.handle_desktop_action("compact")
	check(ui.window_mode.compact, "menu switches to floating mode")
	ui.handle_desktop_action("show")
	check(not ui.window_mode.compact and not ui.window_mode.concealed and not ui.management_window.visible, "show camp restores full camp from floating mode")
	var mode = ui.window_mode
	var original: Dictionary = mode.export_dock_preferences()
	mode.restore_dock_preferences({"compact": true, "positions": {"floating": Vector2i(-50000, 50000)}})
	var area: Rect2i = mode._usable(mode._screen(root))
	check(area.encloses(Rect2i(root.position, root.size)), "off-screen floating position is clamped after monitor removal")
	mode.restore_dock_preferences(original)
	for bounds in [Rect2i(-1920, -80, 1920, 1040), Rect2i(1920, 0, 3840, 2100), Rect2i(0, 0, 1280, 680)]:
		for factor in [1.0, 1.25, 1.5, 2.0]:
			var plan: Dictionary = mode.Layout.plan(bounds, factor)
			check(bounds.encloses(plan.dock) and bounds.encloses(plan.dialog)
				and bounds.encloses(plan.floating) and bounds.encloses(plan.management_bounds)
				and plan.management_bounds.encloses(plan.management) and plan.management_bounds.encloses(plan.showcase),
				"desktop windows stay within monitor %s at scale %s" % [bounds, factor])
	ui.handle_desktop_action("about")
	check(ui.has_active_dialog(), "About opens a game dialog")
	ui.handle_desktop_action("hide")
	check(not ui.window_mode.concealed, "desktop commands respect modal dialog guards")
	ui._close_modal()
	# A failed save must keep the process alive and offer the existing confirmation.
	var original_path: String = app.controller.saves.path
	app.controller.saves.path = "user://missing_macos_test_directory/save.json"
	ui.window_mode._on_tray_menu(1)
	await process_frame
	check(ui.has_active_dialog(), "status menu quit uses the save failure confirmation")
	ui._close_modal()
	app.controller.saves.path = original_path
	var exited := [false]
	for connection in app.controller.exit_requested.get_connections():
		app.controller.exit_requested.disconnect(connection.callable)
	app.controller.exit_requested.connect(func(): exited[0] = true)
	app.controller.model.state.gold += 17
	var expected_gold: int = app.controller.model.state.gold
	ui.window_mode._on_tray_menu(1)
	await process_frame
	check(exited[0] and int(app.controller.saves.read().gold) == expected_gold, "status menu quit saves current progress before requesting exit")
	app.queue_free()
	await process_frame
	print("MACOS_DESKTOP_RESULT: %d checks, %d failures" % [checks, failures])
	quit(failures)
