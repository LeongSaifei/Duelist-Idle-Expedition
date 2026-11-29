@tool
extends Control
## Crisp 16x16 pixel-art seasonal emblems (Sakura / Sun / Maple / Snow) matching the unified pixel icon set.

var season := 0:
	set(value):
		if season != value:
			season = value
			queue_redraw()

func _draw() -> void:
	var side := minf(size.x, size.y)
	var u := maxf(1.0, floorf(side / 16.0))
	if side < 16.0:
		u = side / 16.0
	var o := ((size - Vector2.ONE * (16.0 * u)) * 0.5).floor()
	texture_filter = TEXTURE_FILTER_NEAREST
	draw_texture_rect(UIIcons.texture("almanac/season_%d" % season), Rect2(o, Vector2.ONE * 16 * u), false)
