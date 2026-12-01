extends SceneTree
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")

func _initialize() -> void:
	call_deferred("_render")

func _label(host: Node, text: String, font: Font, font_size: int, point: Vector2, tint: Color = UI.INK) -> void:
	var label := Label.new()
	label.text = text
	label.position = point
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	host.add_child(label)

func _render() -> void:
	root.content_scale_size = Vector2i(1300, 1110)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1300, 1110)
	var canvas := Control.new()
	canvas.theme = UI.create()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = UI.BG
	background.size = Vector2(1300, 1110)
	canvas.add_child(background)
	_label(canvas, "RONIN UI · 武士风数字与英文字体", Typography.DISPLAY, 24, Vector2(28, 18))
	_label(canvas, "原创字形 / 等宽数字 / 区分 0 O 与 1 I l / 六个原生字号 / 中文沿用方正像素", Typography.BODY, 14, Vector2(28, 62), UI.MUTED)
	_label(canvas, "原有数字与英文", Typography.SECTION, 16, Vector2(28, 106), UI.ORANGE)
	_label(canvas, "新绘制 Ronin UI", Typography.SECTION, 16, Vector2(672, 106), UI.ORANGE)
	var index := 0
	for role in Typography.ROLES:
		var size: int = Typography.ROLES[role].size
		var fresh: Font = Typography.ROLES[role].font
		var old: Font = load("res://assets/fonts/runtime/fz_pixel_%d.res" % size)
		var y := 148 + index * 122
		_label(canvas, "%s / %dpx" % [str(role).to_upper(), size], Typography.CAPTION, 12, Vector2(28, y), UI.MUTED)
		for column in 2:
			var font: Font = old if column == 0 else fresh
			var x := 28 + column * 644
			_label(canvas, "0123456789  Lv.12  1,240  00:05  +25%", font, size, Vector2(x, y + 20))
			_label(canvas, "ABCDEFGHIJKLMNOPQRSTUVWXYZ", font, size, Vector2(x, y + 50))
			_label(canvas, "abcdefghijklmnopqrstuvwxyz", font, size, Vector2(x, y + 80))
		index += 1
	_label(canvas, "实用混排", Typography.SECTION, 16, Vector2(28, 902), UI.ORANGE)
	_label(canvas, "营地 Lv.12    金币 1,240    出阵 3/4    下一轮 00:05", Typography.SECTION, 16, Vector2(28, 940))
	_label(canvas, "CAMP   BATTLE   HP 2,100 / 3,600   0O  1Il   50%   2×", Typography.HEADING, 18, Vector2(28, 980))
	_label(canvas, "12–24 px optical masters · original TrueType outlines · proportional letters / tabular digits", Typography.BODY, 14, Vector2(28, 1044), UI.MUTED)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png("res://docs/UI/ronin-latin-specimen.png")
	print("Ronin specimen saved: ", result)
	quit(result)
