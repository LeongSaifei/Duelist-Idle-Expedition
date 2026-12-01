extends Control
## Shared battle progress marker for the camp ribbon and floating window.

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")

var ink := UI.INK
var fraction := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(9, 9)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(snapshot: Dictionary, show_progress: bool) -> void:
	visible = show_progress
	var next := clampf(float(snapshot.get("progress", 1.0 if snapshot.has("settlement") else 0.0)), 0.0, 1.0)
	if not is_equal_approx(fraction, next):
		fraction = next
		queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := maxf(1.0, minf(size.x, size.y) * 0.5 - 0.5)
	draw_circle(center, radius, Color(ink, 0.26), true, -1.0, true)
	if fraction >= 1.0:
		draw_circle(center, radius, ink, true, -1.0, true)
	elif fraction > 0.0:
		var start := -PI * 0.5
		var points := PackedVector2Array([center])
		var steps := maxi(2, ceili(fraction * 20.0))
		for i in range(steps + 1):
			points.append(center + Vector2.from_angle(start + TAU * fraction * float(i) / steps) * radius)
		draw_colored_polygon(points, ink)
