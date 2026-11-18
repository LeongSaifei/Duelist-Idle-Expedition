extends SceneTree
## Godot --path . --script tools/backgrounds/preview_shrine_board.gd -- --smoke-test
## Godot --headless --path . --script tools/backgrounds/preview_shrine_board.gd -- --check

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load("res://scenes/dev/previews/shrine_board.tscn") as PackedScene
	assert(packed != null, "Scene must load after import")
	var board := packed.instantiate() as Node2D
	assert(board != null)
	assert(board.get_meta("tile_size") == Vector2i(64, 64))
	assert(board.get_meta("board_origin") == Vector2i(192, 288))
	assert(board.get_meta("safe_deployment_rect") == Rect2i(1, 1, 14, 7))
	var water := board.get_node("Water") as AnimatedSprite2D
	assert(water.sprite_frames.get_frame_count(&"flow") == 4)
	assert(water.sprite_frames.get_animation_loop(&"flow"))
	for frame in range(4):
		var image := water.sprite_frames.get_frame_texture(&"flow", frame).get_image()
		assert(image.get_size() == Vector2i(1408, 1152))
	for name in ["Terrain", "Shoreline", "Bridges", "Accents", "Environment", "Waterfall"]:
		var sprite := board.get_node(name) as Sprite2D
		assert(sprite.texture.get_size() == Vector2(1408, 1152))
	print("PASS: shrine scene, six static layers, four water frames, square grid and deployment metadata")
	if OS.get_cmdline_user_args().has("--check"):
		board.free()
		quit()
		return
	root.title = "Shrine battlefield · actual assembled assets"
	root.size = Vector2i(1100, 900)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1408, 1152)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(board)
	var display := TextureRect.new()
	display.texture = viewport.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.get_cmdline_user_args().has("--smoke-test"):
		water.stop()
		water.frame = 0
		await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		assert(not image.is_empty())
		DirAccess.make_dir_recursive_absolute("res://.local/artifacts")
		var result := image.save_png("res://.local/artifacts/shrine-board-v3-native.png")
		assert(result == OK)
		print("PASS: native 1408x1152 scene rendered to .local/artifacts/shrine-board-v3-native.png")
		quit()
