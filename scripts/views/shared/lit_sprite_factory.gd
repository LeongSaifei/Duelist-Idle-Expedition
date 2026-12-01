class_name LitSpriteFactory
extends RefCounted
## Godot 4.7 native 2D normal-mapped CanvasTexture and PointLight2D factory.
## Reuses generated normal-map atlases (e.g. landmark-normals-*.png) with zero external light textures.

const CacheRegistry = preload("res://scripts/services/cache_registry.gd")

static var _radial_light_tex: GradientTexture2D
static var _cache_registered := false


static func _static_init() -> void:
	if not _cache_registered:
		_cache_registered = true
		CacheRegistry.register(clear_cache)


static func clear_cache() -> void:
	_radial_light_tex = null


static func radial_light_texture() -> GradientTexture2D:
	if _radial_light_tex != null:
		return _radial_light_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.45), Color(1.0, 1.0, 1.0, 0.0)])
	var tex := GradientTexture2D.new()
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad
	_radial_light_tex = tex
	return tex


static func make_normal_mapped_texture(diffuse: Texture2D, normal: Texture2D, specular_shininess: float = 0.25) -> CanvasTexture:
	var ct := CanvasTexture.new()
	ct.diffuse_texture = diffuse
	ct.normal_texture = normal
	ct.specular_shininess = clampf(specular_shininess, 0.0, 1.0)
	ct.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return ct


static func create_lantern_light(color: Color = Color("ffcf7a"), energy: float = 0.85, light_scale: float = 1.0) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = radial_light_texture()
	light.color = color
	light.energy = maxf(0.0, energy)
	light.texture_scale = maxf(0.1, light_scale)
	light.blend_mode = Light2D.BLEND_MODE_ADD
	return light
