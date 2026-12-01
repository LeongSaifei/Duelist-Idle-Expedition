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


## Reserve near-opaque alpha values for the window shader in cached RGBA8 art.
## The subsequent architecture pass paints frames and lattice over both masks.
static func mark_window(img: Image, bounds: Rect2i, sky := false) -> void:
	var region := img.get_region(bounds)
	var pixels := region.get_data()
	for i in range(3, pixels.size(), 4):
		if pixels[i] == 255:
			pixels[i] = 235 if sky else 245
	region.set_data(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8, pixels)
	img.blit_rect(region, Rect2i(Vector2i.ZERO, bounds.size), bounds.position)
