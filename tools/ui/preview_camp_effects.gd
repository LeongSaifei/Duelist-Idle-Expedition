extends SceneTree
## Native camp capture. No gameplay saves are loaded or written.
## Godot --path . --script tools/ui/preview_camp_effects.gd -- --smoke-test [--record]
var previous_mouse := Vector2i.ZERO
const Dock = preload("res://scenes/camp/camp_dock.tscn")

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		push_error("Camp preview requires -- --smoke-test")
		quit(1)
		return
	call_deferred("_capture")

func _point_at(window: Window, button: Button) -> void:
	var event := InputEventMouseMotion.new()
	event.position = button.get_global_rect().get_center()
	event.window_id = window.get_window_id()
	window.grab_focus()
	window.warp_mouse(event.position)
	window.push_input(event, true)

func _capture() -> void:
	previous_mouse = DisplayServer.mouse_get_position()
	var window := Window.new()
	window.unfocusable = false
	window.title = "营地材质与交互预览"
	window.size = Vector2i(1280, 160)
	window.content_scale_size = window.size
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.add_child(window)
	var dock := Dock.instantiate()
	window.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.present_resources({"gold":568,"wood":3700,"hide":1200,"ash":115,"amber":1200,"metal_cap":3})
	window.show()
	Engine.max_fps = 30
	for index in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/camp-polish")
	if OS.get_cmdline_user_args().has("--lighting-compare"):
		await _compare_lighting(window, dock)
	window.get_texture().get_image().save_png("res://.local/artifacts/camp-polish/idle.png")
	if OS.get_cmdline_user_args().has("--record"):
		DirAccess.make_dir_recursive_absolute("res://.local/artifacts/camp-polish/frames")
		for frame in 180:
			match frame:
				15: _point_at(window, dock.nav.roster)
				50: _point_at(window, dock.nav.forge)
				75: dock.nav.forge.button_down.emit()
				95: _point_at(window, dock.nav.camp)
				130: _point_at(window, dock.nav.achievements)
				160: _point_at(window, dock.refs.home)
			await process_frame
			await RenderingServer.frame_post_draw
			if frame % 3 == 0:
				var picture: Image = window.get_texture().get_image()
				picture.resize(1600, 200, Image.INTERPOLATE_LANCZOS)
				picture.save_png("res://.local/artifacts/camp-polish/frames/frame-%03d.png" % (frame / 3))
			if frame == 65:
				if not dock.nav.forge.is_hovered() or dock.nav.forge.hover_amount < 0.95:
					push_error("Mouse hover did not highlight the forge: hovered=%s light=%s target=%s" % [dock.nav.forge.is_hovered(), dock.nav.forge.hover_amount, window.gui_get_hovered_control()])
					DisplayServer.warp_mouse(previous_mouse)
					quit(1)
					return
				window.get_texture().get_image().save_png("res://.local/artifacts/camp-polish/hover.png")
	DisplayServer.warp_mouse(previous_mouse)
	print("CAMP_PREVIEW_COMPLETE")
	quit()

func _compare_lighting(window: Window, dock: Control) -> void:
	var motion = preload("res://scripts/views/camp_texture_motion.gd")
	motion.apply(dock, false)
	for key in ["roster", "forge", "camp", "achievements", "pvp"]:
		dock.nav[key].set_motion_enabled(false)
	dock.residents.set_motion_enabled(false)
	var surfaces: Array[ShaderMaterial] = []
	for item in dock.find_children("*", "CanvasItem", true, false):
		if item.material is ShaderMaterial and item.material.shader.code.contains("camp_lighting.gdshaderinc"):
			surfaces.append(item.material)
	var folder := "res://.local/artifacts/camp-lighting/"
	DirAccess.make_dir_recursive_absolute(folder)
	for enabled in [false, true]:
		for material in surfaces:
			material.set_shader_parameter("lighting_strength", 0.8 if enabled else 0.0)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var name := "after" if enabled else "before"
		window.get_texture().get_image().save_png(folder + name + ".png")
	motion.apply(dock, true)
	for key in ["roster", "forge", "camp", "achievements", "pvp"]:
		dock.nav[key].set_motion_enabled(true)
	dock.residents.set_motion_enabled(true)
	print("CAMP_LIGHTING_COMPARE_COMPLETE surfaces=%d" % surfaces.size())
