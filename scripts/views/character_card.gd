extends Button
const Typography = preload("res://scripts/views/typography.gd")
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
		Typography.apply(label, &"caption")
		add_child(label)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status.minimum_size_changed.connect(_arrange)
	apply_codex_skin()
	resized.connect(_arrange)

func _arrange() -> void:
	var top := 20.0 if not status.text.is_empty() else 3.0
	preview.position = Vector2(3, top)
	preview.size = Vector2(size.x - 6, size.y - top - 21).max(Vector2.ONE)
	# Fit the sprite after this parent callback has assigned the thumbnail size.
	preview.arrange()
	caption.position = Vector2(3, size.y - 20)
	caption.size = Vector2(size.x - 6, 17)
	status.position = Vector2(5, 3)
	status.size = Vector2(size.x - 10, 15)


func apply_codex_skin() -> void:
	status.add_theme_constant_override("outline_size", 0)
	caption.add_theme_color_override("font_color", Color("493b2d"))
	status.add_theme_color_override("font_color", Color("934e3c"))
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var selected: bool = state in ["pressed", "hover_pressed"]
		var style := UI.ornament("e8d6b9" if selected else ("faf4e5" if state == "hover" else "f0ebdc"), "a8553e" if selected else "c8bfaa", 4, "card")
		style.selected = selected
		if state == "focus":
			style.kind = "focus"
			style.bg_color = Color.TRANSPARENT
		add_theme_stylebox_override(state, style)
