@tool
extends Control
## Scenery is authored as native child nodes, never regenerated or repositioned.
const TextureMotion = preload("res://scripts/views/camp_texture_motion.gd")

func set_motion_enabled(enabled: bool) -> void:
	TextureMotion.apply(self, enabled)


func ground_level() -> float:
	return $ResidentGround.position.y
