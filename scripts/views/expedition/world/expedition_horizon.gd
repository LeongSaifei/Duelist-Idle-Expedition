extends Control
## Continuous atmospheric ridges, with slower travel than the walking surface.
var view: Control

func _draw() -> void:
	if view.size.x < 2.0 or view.size.y < 2.0:
		return
	for layer in range(3):
		var parallax := .10 + layer * .12
		var profile := PackedVector2Array()
		var colors := PackedColorArray()
		for x in range(-8, ceili(view.size.x) + 12, 6):
			var sample_x: float = x + view.scroll_offset
			var world_x: float = x + view.scroll_offset * parallax
			var biome: Vector3 = view.biomes.weights(sample_x)
			var rolling := sin(world_x * .007 + layer * 1.7) * .62 + sin(world_x * .015 + layer) * .26 + sin(world_x * .028) * .12
			var crag := absf(sin(world_x * .011 + layer)) * .45 + sin(world_x * .022 + layer) * .18
			var relief := lerpf(rolling, crag, biome.y * .72)
			var y := view.size.y * (.44 + layer * .07) - relief * (13.0 + layer * 4.0)
			profile.append(Vector2(x, roundf(y)))
			var color: Color = view.biomes.color_at(sample_x, "palette", 0)
			var sky_haze: Color = view.biomes.color_at(sample_x, "sky", 1)
			var r_idx: int = view.biomes.dominant(sample_x)
			var r_data: Dictionary = view.biomes.region(r_idx)
			var night := float(r_data.get("night", 0.0))
			var base_col := color.lerp(sky_haze.darkened(0.28), night * 0.65)
			colors.append(base_col.lerp(sky_haze, .62 - layer * .15))
		profile.append(Vector2(view.size.x + 12, view.size.y + 8))
		profile.append(Vector2(-8, view.size.y + 8))
		colors.append(colors[colors.size() - 1])
		colors.append(colors[0])
		draw_polygon(profile, colors)
