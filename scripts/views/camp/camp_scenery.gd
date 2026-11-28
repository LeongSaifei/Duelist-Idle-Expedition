@tool
extends Control
## Scenery is authored as native child nodes, never regenerated or repositioned.
const TextureMotion = preload("res://scripts/views/camp/camp_texture_motion.gd")

func set_motion_enabled(enabled: bool) -> void:
	TextureMotion.apply(self, enabled)
	for child_name in ["PixelVista", "PixelTrees"]:
		if has_node(child_name):
			get_node(child_name).set_motion_enabled(enabled)

func set_environment(daylight: Vector3, season: int, overcast: float, snow_depth: float, wind: float) -> void:
	for child_name in ["PixelVista", "PixelTrees"]:
		if has_node(child_name):
			get_node(child_name).set_environment(daylight, season, overcast, snow_depth, wind)
