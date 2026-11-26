@tool
extends Control
## Subtle recessed shadow-box vignette along the inner picture-frame edge of the camp dock.

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 12.0 or h < 12.0:
		return
	var clear := Color(0.12, 0.09, 0.06, 0.0)
	var top_edge := Color(0.12, 0.09, 0.06, 0.22)
	var side_edge := Color(0.12, 0.09, 0.06, 0.14)
	var bottom_edge := Color(0.12, 0.09, 0.06, 0.11)
	# Top inner lip shadow (recessed beneath the parchment header bar).
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, 5), Vector2(0, 5)]),
		PackedColorArray([top_edge, top_edge, clear, clear]))
	# Left inner lip shadow.
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, h), Vector2(0, h)]),
		PackedColorArray([side_edge, clear, clear, side_edge]))
	# Right inner lip shadow.
	draw_polygon(
		PackedVector2Array([Vector2(w - 4, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - 4, h)]),
		PackedColorArray([clear, side_edge, side_edge, clear]))
	# Bottom edge crease.
	draw_polygon(
		PackedVector2Array([Vector2(0, h - 2), Vector2(w, h - 2), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([clear, clear, bottom_edge, bottom_edge]))
