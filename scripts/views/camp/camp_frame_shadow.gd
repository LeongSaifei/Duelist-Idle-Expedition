@tool
extends Control
## Subtle recessed shadow-box vignette along the inner picture-frame edge of the camp dock.

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 12.0 or h < 12.0:
		return
	# Full-bleed panoramic scroll: keep sky completely unobstructed, only a whisper-soft lower verge crease.
	var clear := Color(0.10, 0.07, 0.04, 0.0)
	var bottom_edge := Color(0.10, 0.07, 0.04, 0.14)
	draw_polygon(
		PackedVector2Array([Vector2(0, h - 3), Vector2(w, h - 3), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([clear, clear, bottom_edge, bottom_edge]))
