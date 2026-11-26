extends Control
## Continuous atmospheric ridges, with slower travel than the walking surface.
var view: Control

func _draw() -> void:
	if view.size.x < 2.0 or view.size.y < 2.0:
		return
	var px := 2.0
	var cols := range(-8, ceili(view.size.x) + 12, int(px))
	if cols.is_empty():
		return
	var washi := Color("ebe2cc")
	for layer in range(3):
		var parallax := .10 + layer * .12
		var bottom_y := view.size.y + 8.0
		for idx in cols.size():
			var x := float(cols[idx])
			var world_x: float = x + view.scroll_offset * parallax
			var biome: Vector3 = view.biomes.weights(x + view.scroll_offset)
			var rolling := sin(world_x * .007 + layer * 1.7) * .65 + sin(world_x * .015 + layer) * .25 + sin(world_x * .028) * .10
			var crag := absf(sin(world_x * .011 + layer)) * .45 + sin(world_x * .022 + layer) * .18
			var relief := lerpf(rolling, crag, biome.y * .72)
			var y := floorf((view.size.y * (.44 + layer * .07) - relief * (13 + layer * 4)) / px) * px
			var color: Color = view.biomes.color_at(x + view.scroll_offset, "palette", 0)
			var haze: Color = view.biomes.color_at(x + view.scroll_offset, "sky", 1).lerp(washi, 0.35)
			var fill_col := color.lerp(haze, .66 - layer * .14)
			if bottom_y > y:
				draw_rect(Rect2(x, y, px, bottom_y - y), fill_col)
			draw_rect(Rect2(x, y, px, 1.0), fill_col.lightened(.08))
