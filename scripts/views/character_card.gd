extends Button
const UI = preload("res://scripts/views/ui_theme.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
var preview := PixelActor.new()
var caption := Label.new()
var status := Label.new()

func _init() -> void:
	custom_minimum_size = Vector2(64, 94)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toggle_mode = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(preview)
	for label in [caption, status]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size", 11 if label == caption else 10)
		add_child(label)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status.add_theme_color_override("font_outline_color", Color("f9f5e7"))
	status.add_theme_constant_override("outline_size", 3)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := UI.pixel_box("d6e4c7" if state in ["pressed", "hover_pressed"] else "e6dfc9", "547758" if state in ["pressed", "hover_pressed"] else "968779", 4)
		if state == "focus":
			style = UI.pixel_box("fff0c9", "b48a42", 4)
			style.draw_center = false
		add_theme_stylebox_override(state, style)
	resized.connect(_arrange)

func _arrange() -> void:
	preview.position = Vector2(3, 3)
	preview.size = Vector2(size.x - 6, size.y - 24)
	# Fit the sprite after this parent callback has assigned the thumbnail size.
	preview.arrange()
	caption.position = Vector2(3, size.y - 20)
	caption.size = Vector2(size.x - 6, 17)
	status.position = Vector2(5, 3)
	status.size = Vector2(size.x - 10, 15)
