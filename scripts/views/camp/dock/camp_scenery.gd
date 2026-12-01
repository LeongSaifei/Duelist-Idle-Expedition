@tool
extends Control
## Scenery is authored as native child nodes, never regenerated or repositioned.
const TextureMotion = preload("res://scripts/views/camp/atmosphere/camp_texture_motion.gd")

const DecorationArt = preload("res://scripts/views/camp/dock/camp_decoration_art.gd")

func _ready() -> void:
	var animations := {}
	for child in get_children():
		if child is TextureRect and child.has_meta("decoration"):
			var kind: String = child.get_meta("decoration")
			if not animations.has(kind):
				animations[kind] = DecorationArt.animation(kind)
			child.texture = animations[kind]
			child.visibility_changed.connect(_sync_decoration_motion.bind(child))

func _sync_decoration_motion(node: TextureRect) -> void:
	if node.is_inside_tree():
		TextureMotion.configure_texture(node, node.get_meta("camp_motion_enabled", true))


func set_motion_enabled(enabled: bool) -> void:
	TextureMotion.apply(self, enabled)
	for child_name in ["PixelVista", "PixelTrees"]:
		if has_node(child_name):
			get_node(child_name).set_motion_enabled(enabled)

func set_environment(
	daylight: Vector3,
	season: int,
	overcast: float,
	snow_depth: float,
	wind: float,
	season_progress := 0.5,
	wetness := 0.0,
	frost := 0.0,
	rime := 0.0,
	rain_rate := 0.0,
	blood_moon := 0.0,
	afterglow := 0.0,
	lightning := 0.0,
	dust_haze := 0.0
) -> void:
	if has_node("PixelVista"):
		get_node("PixelVista").set_environment(daylight, season, overcast, snow_depth, wind, afterglow, dust_haze, rime)
	if has_node("PixelTrees"):
		get_node("PixelTrees").set_environment(daylight, season, overcast, snow_depth, wind, season_progress, wetness, frost, rime, rain_rate, blood_moon, afterglow, lightning)
