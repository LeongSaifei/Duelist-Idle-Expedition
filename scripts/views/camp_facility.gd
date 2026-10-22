extends Button
## Replaceable facility silhouettes. Final artwork can be supplied as a texture.
const UI = preload("res://scripts/views/ui_theme.gd")
var kind := "roster"
var caption := "居所"
var artwork: Texture2D

func _ready() -> void:
	toggle_mode = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func _polygon(points: Array, color: String) -> void:
	draw_colored_polygon(PackedVector2Array(points), Color(color))

func _draw() -> void:
	var baseline := size.y - 27.0
	var scale_factor := minf((size.x - 8.0) / 130.0, (baseline - 4.0) / 94.0)
	if artwork != null:
		var factor := minf((size.x - 8) / artwork.get_width(), baseline / artwork.get_height())
		var extent := artwork.get_size() * factor
		draw_texture_rect(artwork, Rect2(Vector2((size.x - extent.x) / 2, baseline - extent.y), extent), false)
	else:
		draw_set_transform(Vector2(size.x / 2.0, baseline), 0, Vector2.ONE * scale_factor)
		_draw_shadow(Rect2(-61, -7, 122, 14), Color("72966c55"))
		match kind:
			"roster":
				draw_rect(Rect2(-43, -55, 86, 55), Color("eee3be"))
				_polygon([Vector2(-56, -54), Vector2(0, -93), Vector2(57, -54)], "568779")
				_polygon([Vector2(0, -93), Vector2(57, -54), Vector2(8, -54)], "3e6e65")
				draw_rect(Rect2(-10, -32, 20, 32), Color("726550"))
				for x in [-31, 22]:
					draw_rect(Rect2(x, -40, 12, 15), Color("c49b63"))
				draw_line(Vector2(-48, -54), Vector2(48, -54), Color("385e52"), 3)
			"forge":
				draw_rect(Rect2(-37, -52, 78, 52), Color("c8ad80"))
				draw_rect(Rect2(22, -83, 16, 42), Color("929989"))
				_polygon([Vector2(-58, -50), Vector2(-37, -78), Vector2(41, -78), Vector2(58, -50)], "a97353")
				draw_rect(Rect2(-44, -49, 7, 49), Color("796448"))
				draw_rect(Rect2(43, -49, 7, 49), Color("796448"))
				draw_rect(Rect2(-11, -33, 28, 33), Color("57665f"))
				_polygon([Vector2(-30, -29), Vector2(7, -29), Vector2(20, -20), Vector2(-17, -20)], "3d5655")
				draw_rect(Rect2(-20, -14, 19, 14), Color("7d654b"))
			"camp":
				_polygon([Vector2(-57, -4), Vector2(-11, -85), Vector2(47, -4)], "ddbb7d")
				_polygon([Vector2(-11, -85), Vector2(47, -4), Vector2(3, -4)], "b79258")
				_polygon([Vector2(-11, -57), Vector2(8, -4), Vector2(-30, -4)], "657660")
				draw_line(Vector2(21, -7), Vector2(58, -7), Color("7d654b"), 5)
				_polygon([Vector2(22, -12), Vector2(31, -37), Vector2(36, -28), Vector2(42, -49), Vector2(56, -12)], "d68b48")
				_polygon([Vector2(32, -12), Vector2(39, -32), Vector2(48, -12)], "ffe1a0")
			"pvp":
				for x in [-44, 44]:
					draw_line(Vector2(x, 0), Vector2(x, -88), Color("7f735a"), 5)
				_polygon([Vector2(-42, -82), Vector2(-7, -74), Vector2(-10, -39), Vector2(-42, -47)], "7095a0")
				_polygon([Vector2(42, -82), Vector2(7, -74), Vector2(10, -39), Vector2(42, -47)], "bb8772")
				draw_line(Vector2(-28, -19), Vector2(23, -65), Color("edf2da"), 6)
				draw_line(Vector2(28, -19), Vector2(-23, -65), Color("edf2da"), 6)
				draw_line(Vector2(-32, -29), Vector2(-16, -13), Color("887456"), 4)
				draw_line(Vector2(32, -29), Vector2(16, -13), Color("887456"), 4)
		draw_set_transform(Vector2.ZERO)
	var sign := Rect2(Vector2((size.x - 80) / 2, size.y - 24), Vector2(80, 23))
	var highlight := is_hovered() or has_focus() or button_pressed
	var points := PackedVector2Array([sign.position + Vector2(5, 0), sign.position + Vector2(75, 0), sign.end, sign.position + Vector2(0, 23)])
	draw_colored_polygon(points, Color("fff0c9" if highlight else "eee3be"))
	points.append(points[0])
	draw_polyline(points, Color("94774d" if highlight else "9c9d7f"), 1.5, true)
	draw_string(get_theme_font("font"), Vector2(sign.position.x, sign.position.y + 16), caption, HORIZONTAL_ALIGNMENT_CENTER, 80, 13, UI.INK)

func _draw_shadow(rect: Rect2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(24):
		var angle := TAU * index / 24.0
		points.append(rect.get_center() + Vector2(cos(angle), sin(angle)) * rect.size / 2)
	draw_colored_polygon(points, color)
