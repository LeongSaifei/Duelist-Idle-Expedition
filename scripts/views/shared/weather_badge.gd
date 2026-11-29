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
	var id := "almanac/weather_%d" % weather
	var extent := UIIcons.fitting_size(id, minf(size.x, size.y))
	if extent == 0:
		return
	var destination := Vector2.ONE * extent
	var origin := ((size - destination) * 0.5).floor()
	texture_filter = TEXTURE_FILTER_NEAREST
	var icon := UIIcons.texture_at(id, extent, &"dark" if bright else &"light", &"night" if night else &"default")
	draw_texture_rect(icon, Rect2(origin, destination), false)
