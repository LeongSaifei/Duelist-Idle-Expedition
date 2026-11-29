@tool
extends Control
## Crisp 16x16 pixel-art Almanac weather icons matching the unified Japanese pixel icon palette.

var weather := 0:
	set(value):
		if weather != value:
			weather = value
			queue_redraw()

var night := false:
	set(value):
		if night != value:
			night = value
			queue_redraw()

var bright := false:
	set(value):
		if bright != value:
			bright = value
			queue_redraw()

func _draw() -> void:
	var side := minf(size.x, size.y)
	var u := maxf(1.0, floorf(side / 16.0))
	if side < 16.0:
		u = side / 16.0
	var o := ((size - Vector2.ONE * (16.0 * u)) * 0.5).floor()
	texture_filter = TEXTURE_FILTER_NEAREST
	var icon := UIIcons.texture("almanac/weather_%d" % weather, &"dark" if bright else &"light", &"night" if night else &"default")
	draw_texture_rect(icon, Rect2(o, Vector2.ONE * 16 * u), false)
