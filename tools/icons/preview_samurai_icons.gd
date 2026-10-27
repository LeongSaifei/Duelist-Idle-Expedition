extends SceneTree
## Run with Godot --path . --script tools/icons/preview_samurai_icons.gd.
const UI = preload("res://scripts/views/ui_theme.gd")

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	root.content_scale_size = Vector2i(1100, 910)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1100, 910)
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("141619")
	background.size = Vector2(1100, 910)
	canvas.add_child(background)
	var title := Label.new()
	title.text = "武士旅团 · 图标集"
	title.position = Vector2(36, 20)
	title.add_theme_font_override("font", UI.DEFAULT_FONT)
	title.add_theme_font_size_override("font_size", 28)
	canvas.add_child(title)
	var caption := Label.new()
	caption.text = "45 icons  /  24 px native  /  ink · antique gold · vermilion"
	caption.position = Vector2(36, 65)
	caption.modulate = UI.MUTED
	canvas.add_child(caption)
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/icons/source/manifest.json"))
	var index := 0
	for key in names:
		var cell := PanelContainer.new()
		cell.position = Vector2(36 + (index % 9) * 115, 112 + (index / 9) * 126)
		cell.size = Vector2(104, 114)
		cell.add_theme_stylebox_override("panel", UI.box("25272a", "51493e", 2, 8))
		canvas.add_child(cell)
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(column)
		var image := TextureRect.new()
		image.texture = UI.icon(key)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(48, 48)
		column.add_child(image)
		var label := Label.new()
		label.text = names[key]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UI.DEFAULT_FONT)
		column.add_child(label)
		var code := Label.new()
		code.text = key
		code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code.add_theme_font_size_override("font_size", 11)
		code.modulate = UI.MUTED
		column.add_child(code)
		index += 1
	for row in 2:
		var strip := HBoxContainer.new()
		strip.position = Vector2(36, 760 + row * 62)
		strip.theme = UI.create()
		strip.add_theme_constant_override("separation", 12)
		canvas.add_child(strip)
		for entry in [["start", "出发"], ["recruit", "招募武者"], ["forge", "强化兵装"], ["book", "角色图鉴"], ["save", "保存"], ["settings", "设置"]]:
			var button := Button.new()
			button.text = entry[1]
			UI.button_icon(button, entry[0])
			button.custom_minimum_size = Vector2(157, 40)
			if row == 1:
				button.add_theme_stylebox_override("normal", UI.pixel_box("e9d7ae", "95856a", 8))
				button.add_theme_color_override("font_color", Color("302b2b"))
			strip.add_child(button)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://docs/UI/samurai-icons-preview.png")
	print("Icon sheet saved: ", result)
	quit(result)
