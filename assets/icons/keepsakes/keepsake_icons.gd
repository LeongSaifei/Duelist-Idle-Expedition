extends RefCounted
## 32×32 和风像素挚友信物图标生成器（TEXTURE_FILTER_NEAREST，按需缓存）。
## 覆盖全部 36 位满级邻里专属信物（14 种和风器物轮廓 × 角色专属矿彩/锦缎色板）。

const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const Keepsakes = preload("res://scripts/models/neighbors/camp_npc_keepsakes.gd")

const INK := Color("241811")
const WOOD_DK := Color("472f1e")
const WOOD_MD := Color("785235")
const WOOD_HI := Color("a87a51")
const WASHI := Color("f4ead4")
const WASHI_HI := Color("fffaf0")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")

static var _cache := {}
static var _small_cache := {}
const SMALL_SHAPES := ["abacus", "cat_bell", "fan", "hairpin", "key"]


static func has_icon(icon_id: String) -> bool:
	return Keepsakes.is_known(icon_id)


static func icon_texture(key: String, surface: StringName, _variant: StringName) -> Texture2D:
	var base := texture(key)
	if surface in [&"", &"light"]:
		return base
	return preload("res://scripts/views/shared/icons/icon_surface.gd").get_icon("item::" + key, base, &"dark_color" if surface == &"dark" else surface)

static func texture(icon_id: String) -> ImageTexture:
	if _cache.has(icon_id):
		return _cache[icon_id]
	var ks := Keepsakes.keepsake_of_id(icon_id)
	if ks.is_empty():
		return null
	var img := _render_icon(
		String(ks.get("shape", "stamp")),
		Color(String(ks.get("pal_main", "b03f2c"))),
		Color(String(ks.get("pal_trim", "f7dc8e")))
	)
	var tex := ImageTexture.create_from_image(img)
	_cache[icon_id] = tex
	return tex


static func small_texture(icon_id: String, size: int, surface: StringName) -> Texture2D:
	if size > 22:
		return null
	var key := "%s:%d" % [icon_id, size]
	if not _small_cache.has(key):
		var entry := Keepsakes.keepsake_of_id(icon_id)
		var shape := String(entry.get("shape", ""))
		if shape not in SMALL_SHAPES:
			_small_cache[key] = null
			return null
		var art := _render_small(shape, size, Color(String(entry.pal_main)), Color(String(entry.pal_trim)))
		_small_cache[key] = ImageTexture.create_from_image(art)
	var base: Texture2D = _small_cache[key]
	if base == null or surface in [&"", &"light"]:
		return base
	return preload("res://scripts/views/shared/icons/icon_surface.gd").get_icon("item::" + icon_id, base, &"dark_color" if surface == &"dark" else surface)


static func _render_small(shape: String, size: int, main: Color, trim: Color) -> Image:
	var art := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var mid := size / 2
	var radius := mid - 3
	PixelPainter.ellipse(art, mid, size - 3, radius, 1, Color(0.06, 0.04, 0.02, 0.30))
	match shape:
		"abacus":
			var left := mid - radius
			art.fill_rect(Rect2i(left, mid - 4, radius * 2, 9), INK)
			art.fill_rect(Rect2i(left + 1, mid - 3, radius * 2 - 2, 7), WOOD_DK)
			for column in range(4):
				var x := left + 2 + roundi(column * (radius * 2 - 5) / 3.0)
				art.fill_rect(Rect2i(x, mid - 3, 1, 7), WOOD_HI)
				art.set_pixel(x, mid - 2, main.lightened(0.22))
				art.set_pixel(x, mid + 1 + column % 2, trim)
				art.set_pixel(x, mid + 3, main.lightened(0.22))
			art.fill_rect(Rect2i(left + 1, mid - 1, radius * 2 - 2, 1), INK)
		"cat_bell":
			art.fill_rect(Rect2i(mid - 4, mid - 5, 9, 2), main)
			PixelPainter.ellipse(art, mid, mid + 1, radius - 1, 5, INK)
			PixelPainter.ellipse(art, mid, mid + 1, radius - 2, 4, trim)
			art.fill_rect(Rect2i(mid - 3, mid - 1, 2, 1), WASHI_HI)
			art.fill_rect(Rect2i(mid - 3, mid + 2, 7, 1), INK)
			art.set_pixel(mid, mid + 3, INK)
		"fan":
			for row in range(6):
				var width := radius * 2 - 2 * absi(row - 2)
				var left := mid - width / 2
				var y := mid - 6 + row
				art.fill_rect(Rect2i(left, y, width, 1), INK)
				if row > 0 and row < 5:
					art.fill_rect(Rect2i(left + 1, y, width - 2, 1), trim if row == 1 else main)
					art.set_pixel(mid, y, trim)
			art.fill_rect(Rect2i(mid - 1, mid - 1, 3, 5), INK)
			art.fill_rect(Rect2i(mid, mid - 1, 1, 4), WOOD_HI)
		"hairpin":
			for step in range(radius + 2):
				art.fill_rect(Rect2i(mid - radius + step, mid + radius - step - 1, 2, 2), INK)
				art.set_pixel(mid - radius + step, mid + radius - step - 1, WOOD_HI)
			PixelPainter.ellipse(art, mid + 3, mid - 3, 4, 4, INK)
			PixelPainter.ellipse(art, mid + 3, mid - 3, 3, 3, main)
			art.fill_rect(Rect2i(mid + 2, mid - 4, 2, 2), trim)
			art.fill_rect(Rect2i(mid + 5, mid, 1, 4), trim)
		"key":
			PixelPainter.ellipse(art, mid - 3, mid - 1, 4, 4, INK)
			PixelPainter.ellipse(art, mid - 3, mid - 1, 3, 3, main)
			art.fill_rect(Rect2i(mid - 4, mid - 2, 2, 2), Color.TRANSPARENT)
			art.fill_rect(Rect2i(mid, mid - 2, radius, 3), INK)
			art.fill_rect(Rect2i(mid, mid - 1, radius - 1, 1), trim)
			art.fill_rect(Rect2i(mid + radius - 1, mid + 1, 1, 3), INK)
			art.fill_rect(Rect2i(mid + radius - 3, mid + 1, 1, 2), INK)
	return art


static func _render_icon(shape: String, main_c: Color, trim_c: Color) -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := main_c.lightened(0.24)
	var dk := main_c.darkened(0.28)
	# Subtle grounded contact shadow
	PixelPainter.ellipse(img, 16, 27, 10, 3, Color(0.06, 0.04, 0.02, 0.30))

	match shape:
		"abacus":
			PixelPainter.rect(img, 4, 8, 24, 16, INK)
			PixelPainter.rect(img, 5, 9, 22, 14, WOOD_DK)
			PixelPainter.rect(img, 6, 10, 20, 12, Color("2e2017"))
			PixelPainter.rect(img, 6, 13, 20, 2, WOOD_HI)
			for bx: int in [8, 13, 18, 23]:
				PixelPainter.rect(img, bx, 10, 1, 12, Color("8a765c"))
				PixelPainter.rect(img, bx - 1, 11, 3, 2, main_c)
				PixelPainter.rect(img, bx - 1, 16 + (bx % 3), 3, 2, trim_c)
				PixelPainter.rect(img, bx - 1, 19, 3, 2, main_c)
		"stamp":
			PixelPainter.rect(img, 13, 4, 6, 9, INK)
			PixelPainter.rect(img, 14, 5, 4, 7, main_c)
			PixelPainter.rect(img, 14, 5, 2, 7, hi)
			PixelPainter.rect(img, 8, 12, 16, 13, INK)
			PixelPainter.rect(img, 9, 13, 14, 11, main_c)
			PixelPainter.rect(img, 9, 13, 14, 2, hi)
			PixelPainter.rect(img, 11, 16, 10, 6, dk)
			PixelPainter.rect(img, 12, 17, 8, 4, trim_c)
			PixelPainter.rect(img, 14, 18, 4, 2, main_c)
		"fan":
			for y in range(7, 23):
				for x in range(4, 28):
					var dx := float(x - 16)
					var dy := float(24 - y)
					var dist := sqrt(dx * dx + dy * dy)
					if dist >= 6.0 and dist <= 16.0 and absf(atan2(dx, dy)) <= 0.92:
						if dist > 14.8 or dist < 7.0:
							PixelPainter.pixel(img, x, y, INK)
						elif dist > 13.0:
							PixelPainter.pixel(img, x, y, trim_c)
						else:
							PixelPainter.pixel(img, x, y, hi if ((x + y) % 3 == 0) else main_c)
			PixelPainter.rect(img, 14, 21, 4, 5, INK)
			PixelPainter.rect(img, 15, 22, 2, 3, GOLD_HI)
		"bell":
			PixelPainter.rect(img, 14, 4, 4, 5, INK)
			PixelPainter.rect(img, 15, 5, 2, 4, trim_c)
			PixelPainter.ellipse(img, 16, 14, 8, 7, INK)
			PixelPainter.ellipse(img, 16, 14, 7, 6, trim_c)
			PixelPainter.ellipse(img, 14, 12, 3, 2, WASHI_HI)
			PixelPainter.rect(img, 8, 18, 16, 4, INK)
			PixelPainter.rect(img, 9, 19, 14, 2, main_c)
			PixelPainter.rect(img, 14, 22, 4, 4, INK)
			PixelPainter.rect(img, 15, 22, 2, 3, trim_c)
		"pinwheel":
			PixelPainter.rect(img, 15, 14, 3, 14, INK)
			PixelPainter.rect(img, 16, 14, 1, 13, WOOD_HI)
			PixelPainter.rect(img, 7, 6, 9, 8, INK)
			PixelPainter.rect(img, 8, 7, 7, 6, main_c)
			PixelPainter.rect(img, 16, 6, 9, 8, INK)
			PixelPainter.rect(img, 17, 7, 7, 6, trim_c)
			PixelPainter.rect(img, 7, 14, 9, 7, INK)
			PixelPainter.rect(img, 8, 15, 7, 5, trim_c)
			PixelPainter.rect(img, 16, 14, 9, 7, INK)
			PixelPainter.rect(img, 17, 15, 7, 5, hi)
			PixelPainter.ellipse(img, 16, 14, 3, 3, INK)
			PixelPainter.ellipse(img, 16, 14, 2, 2, GOLD_HI)
		"lantern":
			PixelPainter.rect(img, 14, 3, 4, 4, INK)
			PixelPainter.rect(img, 10, 6, 12, 3, INK)
			PixelPainter.rect(img, 11, 7, 10, 1, main_c)
			PixelPainter.rect(img, 8, 9, 16, 14, INK)
			PixelPainter.rect(img, 9, 10, 14, 12, main_c)
			PixelPainter.rect(img, 11, 11, 10, 10, trim_c)
			PixelPainter.rect(img, 14, 13, 4, 6, WASHI_HI)
			PixelPainter.rect(img, 10, 23, 12, 3, INK)
			PixelPainter.rect(img, 11, 24, 10, 1, hi)
		"cat_bell":
			PixelPainter.rect(img, 9, 6, 14, 4, INK)
			PixelPainter.rect(img, 10, 7, 12, 2, main_c)
			PixelPainter.ellipse(img, 16, 17, 8, 8, INK)
			PixelPainter.ellipse(img, 16, 17, 7, 7, trim_c)
			PixelPainter.ellipse(img, 14, 14, 3, 2, WASHI_HI)
			PixelPainter.rect(img, 10, 19, 12, 2, INK)
			PixelPainter.ellipse(img, 16, 20, 2, 2, INK)
		"collar":
			PixelPainter.ellipse(img, 16, 15, 11, 8, INK)
			PixelPainter.ellipse(img, 16, 15, 9, 6, main_c)
			PixelPainter.ellipse(img, 16, 15, 6, 3, Color(0, 0, 0, 0))
			PixelPainter.rect(img, 13, 19, 6, 6, INK)
			PixelPainter.rect(img, 14, 20, 4, 4, trim_c)
			PixelPainter.rect(img, 15, 21, 2, 2, GOLD_HI)
		"hairpin":
			for i in range(20):
				PixelPainter.rect(img, 6 + i, 24 - i, 2, 2, INK)
				PixelPainter.pixel(img, 6 + i, 24 - i, WOOD_HI)
			PixelPainter.ellipse(img, 22, 10, 6, 6, INK)
			PixelPainter.ellipse(img, 22, 10, 5, 5, main_c)
			PixelPainter.ellipse(img, 20, 8, 2, 2, hi)
			PixelPainter.ellipse(img, 22, 10, 2, 2, trim_c)
			PixelPainter.rect(img, 24, 15, 2, 8, trim_c)
		"beads":
			for i in range(10):
				var ang := float(i) * (TAU / 10.0)
				var bx := 16 + int(round(cos(ang) * 8.0))
				var by := 15 + int(round(sin(ang) * 8.0))
				PixelPainter.ellipse(img, bx, by, 3, 3, INK)
				PixelPainter.ellipse(img, bx, by, 2, 2, trim_c if i == 0 else main_c)
				PixelPainter.pixel(img, bx - 1, by - 1, hi)
			PixelPainter.rect(img, 15, 23, 3, 5, trim_c)
		"sachet":
			PixelPainter.rect(img, 13, 5, 6, 5, INK)
			PixelPainter.rect(img, 14, 6, 4, 3, trim_c)
			PixelPainter.ellipse(img, 16, 17, 8, 9, INK)
			PixelPainter.ellipse(img, 16, 17, 7, 8, main_c)
			PixelPainter.ellipse(img, 14, 15, 3, 4, hi)
			PixelPainter.rect(img, 10, 12, 12, 2, trim_c)
			PixelPainter.rect(img, 15, 24, 2, 4, trim_c)
		"drum":
			PixelPainter.ellipse(img, 16, 15, 10, 9, INK)
			PixelPainter.ellipse(img, 16, 15, 9, 8, main_c)
			PixelPainter.ellipse(img, 16, 15, 6, 6, trim_c)
			PixelPainter.ellipse(img, 14, 13, 2, 2, WASHI_HI)
			PixelPainter.rect(img, 10, 23, 3, 4, WOOD_DK)
			PixelPainter.rect(img, 19, 23, 3, 4, WOOD_DK)
		"inkpot":
			PixelPainter.rect(img, 5, 13, 22, 10, INK)
			PixelPainter.rect(img, 6, 14, 20, 8, main_c)
			PixelPainter.rect(img, 6, 14, 20, 2, hi)
			PixelPainter.ellipse(img, 20, 16, 4, 4, INK)
			PixelPainter.ellipse(img, 20, 16, 3, 3, trim_c)
			PixelPainter.rect(img, 8, 16, 7, 4, INK)
		"crane":
			PixelPainter.rect(img, 7, 13, 18, 9, INK)
			PixelPainter.rect(img, 8, 14, 16, 7, main_c)
			PixelPainter.rect(img, 11, 8, 10, 7, INK)
			PixelPainter.rect(img, 12, 9, 8, 5, hi)
			PixelPainter.rect(img, 22, 9, 5, 4, INK)
			PixelPainter.rect(img, 23, 10, 3, 2, trim_c)
			PixelPainter.rect(img, 6, 10, 5, 5, trim_c)
		"key":
			PixelPainter.ellipse(img, 10, 14, 6, 6, INK)
			PixelPainter.ellipse(img, 10, 14, 5, 5, main_c)
			PixelPainter.ellipse(img, 10, 14, 2, 2, Color(0, 0, 0, 0))
			PixelPainter.rect(img, 15, 12, 13, 4, INK)
			PixelPainter.rect(img, 15, 13, 12, 2, trim_c)
			PixelPainter.rect(img, 22, 16, 2, 5, INK)
			PixelPainter.rect(img, 25, 16, 2, 4, INK)
		"teacup":
			PixelPainter.rect(img, 7, 10, 18, 14, INK)
			PixelPainter.rect(img, 8, 11, 16, 12, main_c)
			PixelPainter.rect(img, 8, 11, 4, 12, hi)
			PixelPainter.rect(img, 10, 11, 12, 3, trim_c)
			PixelPainter.rect(img, 10, 23, 12, 3, INK)
			PixelPainter.rect(img, 11, 24, 10, 1, dk)
		"ore":
			PixelPainter.rect(img, 8, 10, 16, 14, INK)
			PixelPainter.rect(img, 10, 8, 12, 16, INK)
			PixelPainter.rect(img, 9, 11, 14, 12, main_c)
			PixelPainter.rect(img, 11, 9, 10, 6, hi)
			PixelPainter.rect(img, 12, 13, 4, 3, trim_c)
			PixelPainter.rect(img, 17, 17, 4, 3, trim_c)
		"banner":
			PixelPainter.rect(img, 8, 5, 2, 22, INK)
			PixelPainter.rect(img, 8, 5, 16, 2, INK)
			PixelPainter.rect(img, 10, 7, 14, 17, INK)
			PixelPainter.rect(img, 11, 8, 12, 15, main_c)
			PixelPainter.rect(img, 11, 8, 12, 2, hi)
			PixelPainter.ellipse(img, 17, 14, 3, 3, trim_c)
			PixelPainter.rect(img, 11, 21, 12, 2, trim_c)
		_:
			# "charm" — carved cedar talisman / miniature sword amulet
			PixelPainter.rect(img, 11, 5, 10, 21, INK)
			PixelPainter.rect(img, 12, 6, 8, 19, main_c)
			PixelPainter.rect(img, 12, 6, 3, 19, hi)
			PixelPainter.rect(img, 14, 10, 4, 10, trim_c)
			PixelPainter.rect(img, 15, 7, 2, 2, GOLD_HI)
	return img


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_small_cache.clear()
	_cache.clear()
