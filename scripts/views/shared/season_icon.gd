@tool
extends Control
## Crisp 16x16 pixel-art seasonal emblems (Sakura / Sun / Maple / Snow) matching the unified pixel icon set.

var season := 0:
	set(value):
		if season != value:
			season = value
			queue_redraw()

func _draw() -> void:
	var id := "almanac/season_%d" % season
	var extent := UIIcons.fitting_size(id, minf(size.x, size.y))
	if extent == 0:
		return
	var destination := Vector2.ONE * extent
	var origin := ((size - destination) * 0.5).floor()
	texture_filter = TEXTURE_FILTER_NEAREST
	var icon := UIIcons.texture_at(id, extent)
	draw_texture_rect(icon, Rect2(origin, destination), false)
