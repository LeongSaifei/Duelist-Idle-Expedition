extends RefCounted
## Standalone tools share the project but need a normal, focusable window.

static func configure(control: Control, logical_size := Vector2i(1280, 820), minimum := Vector2i(1000, 720)) -> void:
	if control.get_parent() != control.get_tree().root:
		return
	var window := control.get_window()
	window.content_scale_size = logical_size
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.transparent_bg = false
	window.unfocusable = false
	window.size = logical_size
	if DisplayServer.get_name() == "headless":
		return
	window.mode = Window.MODE_WINDOWED
	window.borderless = false
	window.always_on_top = false
	window.transparent = false
	window.unresizable = false
	var area := DisplayServer.screen_get_usable_rect(window.current_screen)
	var available := (area.size - Vector2i(32, 48)).max(Vector2i(1, 1))
	window.min_size = minimum.min(available)
	window.size = logical_size.min(available)
	window.position = area.position + (area.size - window.size) / 2
