@tool
extends RefCounted

const Calendar = preload("res://scripts/models/camp/camp_calendar_model.gd")
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")

static var _cache := {}


static func _prayer_rect(image: Image, x: int, y: int, width: int, height: int, color: Color) -> void:
	var scale := image.get_width() / 14.0
	var start := Vector2i((Vector2(x, y) * scale).round())
	var end := Vector2i((Vector2(x + width, y + height) * scale).round())
	var extent := (end - start).max(Vector2i.ONE)
	PixelPainter.blend_rect(image, start.x, start.y, extent.x, extent.y, color)


## 6. Crisp pixel-art lunar phase glyph (10..16 px, TEXTURE_FILTER_NEAREST) using exact 3D spherical terminator.
static func moon(phase_index: int, s: int, on_dark: bool) -> ImageTexture:
	var pq := phase_index
	var key := "moon_%d_%d_%d" % [s, pq, 1 if on_dark else 0]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := (float(s) - 1.0) * 0.5
	var radius := float(s) * 0.5 - 0.85
	var eff_phase := float(pq) / 30.0

	var lit_hi := Color("fff5d1") if on_dark else Color("f2d072")
	var lit_mid := Color("ebcf84") if on_dark else Color("c99636")
	var lit_edge := Color("d4b464") if on_dark else Color("8f6823")
	var dark_fill := Color(0.18, 0.22, 0.30, 0.78) if on_dark else Color("585046")
	var dark_rim := Color(0.78, 0.74, 0.62, 0.52) if on_dark else Color("7c7263")
	if not on_dark:
		dark_fill.a = 0.76
		dark_rim.a = 0.88

	for y in s:
		for x in s:
			var u := (float(x) - center) / radius
			var v := (float(y) - center) / radius
			var r2 := u * u + v * v
			if r2 > 1.02:
				continue
			var is_rim := r2 > 0.64
			var lit := Calendar.moon_lit_at(clampf(u, -0.99, 0.99), clampf(v, -0.99, 0.99), eff_phase)
			if lit > 0.03:
				if is_rim:
					PixelPainter.blend_pixel(img, x, y, lit_hi if on_dark else lit_edge)
				else:
					PixelPainter.blend_pixel(img, x, y, lit_hi if lit > 0.52 else lit_mid)
			else:
				PixelPainter.blend_pixel(img, x, y, dark_rim if is_rim else dark_fill)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 9c. Crisp 14x14 pixel Teru Teru Bozu (晴天娃娃) glyph for Almanac Forecast prayer button & tomorrow row.
static func prayer(mode: String, size: int) -> ImageTexture:
	var m := mode if mode in ["sunny", "rainy"] else "none"
	var key := "teru_bozu_%d_%s" % [size, m]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_ink := Color("3b3127")
	var c_paper := Color("fbf6ea")
	var c_shade := Color("dfd5c0")
	var c_red := Color("c44234")
	var c_blue := Color("436b99")
	var c_hook := Color("a88446")

	if m == "none":
		# Quiet translucent paper-doll outline on a tiny brass eave hook
		_prayer_rect(img, 6, 1, 2, 2, c_hook)
		var faint := Color(0.46, 0.39, 0.30, 0.58)
		_prayer_rect(img, 5, 3, 4, 1, faint)
		_prayer_rect(img, 4, 4, 1, 3, faint)
		_prayer_rect(img, 9, 4, 1, 3, faint)
		_prayer_rect(img, 5, 7, 4, 1, faint)
		_prayer_rect(img, 4, 8, 1, 4, faint)
		_prayer_rect(img, 9, 8, 1, 4, faint)
		_prayer_rect(img, 5, 11, 4, 1, faint)
	elif m == "sunny":
		# Upright smiling Teru Teru Bozu with vermilion neck ribbon
		_prayer_rect(img, 6, 0, 2, 2, c_hook)
		_prayer_rect(img, 5, 2, 4, 1, c_ink)
		_prayer_rect(img, 4, 3, 6, 4, c_paper)
		_prayer_rect(img, 4, 3, 1, 1, c_ink)
		_prayer_rect(img, 9, 3, 1, 1, c_ink)
		_prayer_rect(img, 5, 4, 1, 1, c_ink)
		_prayer_rect(img, 8, 4, 1, 1, c_ink)
		_prayer_rect(img, 5, 7, 4, 1, c_red)
		_prayer_rect(img, 9, 8, 1, 1, c_red)
		_prayer_rect(img, 4, 8, 6, 4, c_paper)
		_prayer_rect(img, 3, 10, 8, 2, c_paper)
		_prayer_rect(img, 3, 12, 2, 1, c_shade)
		_prayer_rect(img, 6, 12, 2, 1, c_shade)
		_prayer_rect(img, 9, 12, 2, 1, c_shade)
	else:
		# Inverted rain-praying Teru Teru Bozu with indigo ribbon
		_prayer_rect(img, 6, 0, 2, 2, c_hook)
		_prayer_rect(img, 3, 2, 8, 2, c_paper)
		_prayer_rect(img, 4, 4, 6, 3, c_paper)
		_prayer_rect(img, 3, 2, 2, 1, c_shade)
		_prayer_rect(img, 9, 2, 2, 1, c_shade)
		_prayer_rect(img, 5, 7, 4, 1, c_blue)
		_prayer_rect(img, 4, 6, 1, 1, c_blue)
		_prayer_rect(img, 4, 8, 6, 4, c_paper)
		_prayer_rect(img, 5, 10, 1, 1, c_ink)
		_prayer_rect(img, 8, 10, 1, 1, c_ink)
		_prayer_rect(img, 5, 12, 4, 1, c_ink)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
