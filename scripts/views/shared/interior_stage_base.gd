@tool
extends Control
## Common pixel layers for interior stages. Each room owns its layout, input, and art.
const CAMP_UPGRADES := [6, 12, 21, 30]
const FORGE_UPGRADES := [3, 5, 8]
const SHOP_UPGRADES := [5, 8]


func configure_stage() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func make_backdrop(layer_name: String, shader: Shader) -> TextureRect:
	var layer := TextureRect.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_SCALE
	var material := ShaderMaterial.new()
	material.shader = shader
	layer.material = material
	return layer


func make_overlay(layer_name: String, draw_layer: Callable, reset_offsets := false) -> Control:
	var layer := Control.new()
	layer.name = layer_name
	if reset_offsets:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.draw.connect(draw_layer)
	return layer


static func day_bucket(daylight: Vector3, night_at: float, dusk_at: float, dark_dusk_at := INF) -> int:
	if daylight.x >= night_at:
		return 2
	return 1 if daylight.y >= dusk_at or daylight.x >= dark_dusk_at else 0


static func level_tier(level: int, upgrades: Array) -> int:
	return upgrades.bsearch(level, false)


static func shade_environment(color: Color, bucket: int, dusk: Vector4, night: Vector4) -> Color:
	if bucket != 1 and bucket != 2:
		return color
	var tint := dusk if bucket == 1 else night
	return color.lerp(color * Color(tint.x, tint.y, tint.z), tint.w)
