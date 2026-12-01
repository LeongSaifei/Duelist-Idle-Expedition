extends SceneTree
## Capture native UI feedback using isolated smoke-test storage.
## Godot --path . --script tools/ui/capture/record_ui_motion.gd -- --smoke-test
class DemoShell extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		push_error("Recording requires -- --smoke-test")
		quit(1)
		return
	call_deferred("_record")

func _record() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.set_script(DemoShell)
	root.add_child(app)
	app.set_process(false)
	var ui = app.view
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/ui-motion-frames")
	var index := 0
	for frame in 360:
		match frame:
			0: ui._navigate("roster")
			45: ui.refs.portrait_replay.grab_focus()
			72:
				ui.refs.portrait_replay.button_down.emit()
				ui.refs.portrait_replay.pressed.emit()
			108: ui._navigate("camp")
			153: ui._navigate("settings")
			177: ui.refs.reset_windows.grab_focus()
			198: ui.refs.reset_windows.button_down.emit()
			225: ui._confirm_reset()
			282: ui._close_modal()
			303: ui._navigate("roster")
			324: ui.refs.roster_browser.next_entry.pressed.emit()
		await process_frame
		await RenderingServer.frame_post_draw
		if frame % 3 != 0:
			continue
		var viewport: Viewport = ui.dialog_window if ui.dialog_window.visible else ui.management_window
		var source := viewport.get_texture().get_image()
		var fit := minf(960.0 / source.get_width(), 540.0 / source.get_height())
		source.resize(maxi(1, roundi(source.get_width() * fit)), maxi(1, roundi(source.get_height() * fit)), Image.INTERPOLATE_LANCZOS)
		var image := Image.create(960, 540, false, Image.FORMAT_RGBA8)
		image.fill(Color("ded0af"))
		image.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), (Vector2i(960, 540) - source.get_size()) / 2)
		var error := image.save_png("res://.local/artifacts/ui-motion-frames/frame-%03d.png" % index)
		if error != OK:
			quit(error)
			return
		index += 1
	print("MOTION_RECORDING_COMPLETE frames=", index)
	quit()
