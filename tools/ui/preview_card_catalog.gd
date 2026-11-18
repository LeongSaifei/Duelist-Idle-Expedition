extends SceneTree
## Render the real card component, grouped by canonical lineage. No save is loaded.
## Godot --path . --script tools/ui/preview_card_catalog.gd -- --smoke-test
const Card = preload("res://scripts/views/character_card.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
var window: Window
var board: Panel
func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		quit(1)
		return
	_capture.call_deferred()
func _capture() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/cards/humans/manifest.json"))
	window = Window.new()
	window.size = Vector2i(1440,390)
	window.content_scale_size = window.size
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.title = "角色卡面 · 图录校验"
	root.add_child(window)
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/card-catalog-20261109/native")
	var checked := 0
	for group in ["Alchemist","Assassin","Knight","Monk","Ranger","Samurai","Warlock"]:
		if is_instance_valid(board):
			board.queue_free()
			await process_frame
		board = Panel.new()
		board.theme = UI.create()
		board.add_theme_stylebox_override("panel",UI.box("e5ddc9","e5ddc9",0,0))
		window.add_child(board)
		board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var heading := Label.new()
		heading.position = Vector2(25,12)
		heading.text = group
		board.add_child(heading)
		var index := 0
		for visual in manifest.covers:
			var entry: Dictionary = manifest.covers[visual]
			if entry.group != group: continue
			var card := Card.new()
			card.position = Vector2(18+index*177,48)
			card.size = Vector2(165,258)
			card.caption.text = entry.title
			card.set_motion_enabled(false)
			card.set_cover(visual)
			board.add_child(card)
			if card.cover.texture == null:
				push_error("Missing catalog cover: "+visual)
				quit(2)
				return
			var label := Label.new()
			label.text = visual.get_file()
			label.position = Vector2(22+index*177,320)
			label.add_theme_font_size_override("font_size",13)
			board.add_child(label)
			index += 1
			checked += 1
		window.show()
		for frame in 6: await process_frame
		await RenderingServer.frame_post_draw
		window.get_texture().get_image().save_png("res://.local/artifacts/card-catalog-20261109/native/"+group+".png")
	if checked != 50:
		push_error("Expected 50 unique runtime covers, got "+str(checked))
		quit(3)
		return
	print("CARD_CATALOG_PREVIEW_PASSED: 50 runtime covers, 7 lineage sheets, no player save loaded")
	quit()
