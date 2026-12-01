extends SceneTree
## Shader-only native card material demo; no player progress is loaded.
## Godot --path . --script tools/ui/previews/preview_floating_cards.gd -- --smoke-test
const Card = preload("res://scripts/views/shared/characters/character_card.gd")
const Library = preload("res://scripts/views/shared/characters/character_library.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
var previous_mouse := Vector2i.ZERO
func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		quit(1)
		return
	call_deferred("_capture")
func _point(window: Window, point: Vector2) -> void:
	window.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.position = point
	event.window_id = window.get_window_id()
	window.push_input(event,true)
func _capture() -> void:
	previous_mouse = DisplayServer.mouse_get_position()
	var window := Window.new()
	window.size = Vector2i(700,350)
	window.content_scale_size = window.size
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.title = "角色卡 · 纸面与悬浮光影"
	root.add_child(window)
	var board := Panel.new()
	board.theme = UI.create()
	board.add_theme_stylebox_override("panel",UI.box("dfd7c4","dfd7c4",0,0))
	window.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var library := Library.new(true)
	var cards: Array = []
	for index in 3:
		var label := Label.new()
		label.theme_type_variation = "CaptionLabel"
		label.text = ["未选中","已选中","鼠标悬停"][index]
		label.position = Vector2(28+index*224,12)
		board.add_child(label)
		var card := Card.new()
		card.position = Vector2(26+index*224,40)
		card.size = Vector2(192,280)
		card.status.text = "Lv.28 · 阵"
		card.caption.text = "夜雀 · 刺客"
		card.preview.set_visual(library,"Humans/Assassin/Assassin")
		board.add_child(card)
		card.set_pressed_no_signal(index == 1)
		cards.append(card)
	window.show()
	window.grab_focus()
	_point(window,Vector2(690,340))
	Engine.max_fps = 30
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/floating-cards/frames")
	for frame in 120:
		if frame > 15 and frame < 90:
			var local := Vector2(28+sin((frame-15)*0.04)*48+70,70+cos(frame*0.035)*45)
			_point(window,cards[2].position+local)
		elif frame == 90:
			_point(window,Vector2(690,340))
		await process_frame
		await RenderingServer.frame_post_draw
		if frame % 3 == 0:
			window.get_texture().get_image().save_png("res://.local/artifacts/floating-cards/frames/frame-%03d.png" % (frame/3))
		if frame == 65:
			var picture := window.get_texture().get_image()
			picture.save_png("res://.local/artifacts/floating-cards/comparison.png")
			picture.get_region(Rect2i(238,32,216,304)).save_png("res://.local/artifacts/floating-cards/selected.png")
	DisplayServer.warp_mouse(previous_mouse)
	print("FLOATING_CARD_PREVIEW_COMPLETE")
	quit()
