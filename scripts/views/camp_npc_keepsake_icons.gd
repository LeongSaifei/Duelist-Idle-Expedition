extends RefCounted
## 32×32 和风像素挚友信物图标生成器（TEXTURE_FILTER_NEAREST，按需缓存）。
## 覆盖全部 36 位满级邻里专属信物（14 种和风器物轮廓 × 角色专属矿彩/锦缎色板）。

const Keepsakes = preload("res://scripts/models/camp_npc_keepsakes.gd")

const INK := Color("241811")
const WOOD_DK := Color("472f1e")
const WOOD_MD := Color("785235")
const WOOD_HI := Color("a87a51")
const WASHI := Color("f4ead4")
const WASHI_HI := Color("fffaf0")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")

static var _cache := {}


static func has_icon(icon_id: String) -> bool:
	return Keepsakes.is_known(icon_id)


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


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < 32 and y >= 0 and y < 32:
		img.set_pixel(x, y, c)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(32, x + w)
	var y1 := mini(32, y + h)
	if x1 > x0 and y1 > y0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), c)


static func _ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, c: Color) -> void:
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var dx := float(x - cx) / float(maxi(1, rx))
			var dy := float(y - cy) / float(maxi(1, ry))
			if dx * dx + dy * dy <= 1.0:
				_px(img, x, y, c)


static func _render_icon(shape: String, main_c: Color, trim_c: Color) -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := main_c.lightened(0.24)
	var dk := main_c.darkened(0.28)
	# Subtle grounded contact shadow
	_ellipse(img, 16, 27, 10, 3, Color(0.06, 0.04, 0.02, 0.30))

	match shape:
		"abacus":
			_rect(img, 4, 8, 24, 16, INK)
			_rect(img, 5, 9, 22, 14, WOOD_DK)
			_rect(img, 6, 10, 20, 12, Color("2e2017"))
			_rect(img, 6, 13, 20, 2, WOOD_HI)
			for bx: int in [8, 13, 18, 23]:
				_rect(img, bx, 10, 1, 12, Color("8a765c"))
				_rect(img, bx - 1, 11, 3, 2, main_c)
				_rect(img, bx - 1, 16 + (bx % 3), 3, 2, trim_c)
				_rect(img, bx - 1, 19, 3, 2, main_c)
		"stamp":
			_rect(img, 13, 4, 6, 9, INK)
			_rect(img, 14, 5, 4, 7, main_c)
			_rect(img, 14, 5, 2, 7, hi)
			_rect(img, 8, 12, 16, 13, INK)
			_rect(img, 9, 13, 14, 11, main_c)
			_rect(img, 9, 13, 14, 2, hi)
			_rect(img, 11, 16, 10, 6, dk)
			_rect(img, 12, 17, 8, 4, trim_c)
			_rect(img, 14, 18, 4, 2, main_c)
		"fan":
			for y in range(7, 23):
				for x in range(4, 28):
					var dx := float(x - 16)
					var dy := float(24 - y)
					var dist := sqrt(dx * dx + dy * dy)
					if dist >= 6.0 and dist <= 16.0 and absf(atan2(dx, dy)) <= 0.92:
						if dist > 14.8 or dist < 7.0:
							_px(img, x, y, INK)
						elif dist > 13.0:
							_px(img, x, y, trim_c)
						else:
							_px(img, x, y, hi if ((x + y) % 3 == 0) else main_c)
			_rect(img, 14, 21, 4, 5, INK)
			_rect(img, 15, 22, 2, 3, GOLD_HI)
		"bell":
			_rect(img, 14, 4, 4, 5, INK)
			_rect(img, 15, 5, 2, 4, trim_c)
			_ellipse(img, 16, 14, 8, 7, INK)
			_ellipse(img, 16, 14, 7, 6, trim_c)
			_ellipse(img, 14, 12, 3, 2, WASHI_HI)
			_rect(img, 8, 18, 16, 4, INK)
			_rect(img, 9, 19, 14, 2, main_c)
			_rect(img, 14, 22, 4, 4, INK)
			_rect(img, 15, 22, 2, 3, trim_c)
		"pinwheel":
			_rect(img, 15, 14, 3, 14, INK)
			_rect(img, 16, 14, 1, 13, WOOD_HI)
			_rect(img, 7, 6, 9, 8, INK)
			_rect(img, 8, 7, 7, 6, main_c)
			_rect(img, 16, 6, 9, 8, INK)
			_rect(img, 17, 7, 7, 6, trim_c)
			_rect(img, 7, 14, 9, 7, INK)
			_rect(img, 8, 15, 7, 5, trim_c)
			_rect(img, 16, 14, 9, 7, INK)
			_rect(img, 17, 15, 7, 5, hi)
			_ellipse(img, 16, 14, 3, 3, INK)
			_ellipse(img, 16, 14, 2, 2, GOLD_HI)
		"lantern":
			_rect(img, 14, 3, 4, 4, INK)
			_rect(img, 10, 6, 12, 3, INK)
			_rect(img, 11, 7, 10, 1, main_c)
			_rect(img, 8, 9, 16, 14, INK)
			_rect(img, 9, 10, 14, 12, main_c)
			_rect(img, 11, 11, 10, 10, trim_c)
			_rect(img, 14, 13, 4, 6, WASHI_HI)
			_rect(img, 10, 23, 12, 3, INK)
			_rect(img, 11, 24, 10, 1, hi)
		"cat_bell":
			_rect(img, 9, 6, 14, 4, INK)
			_rect(img, 10, 7, 12, 2, main_c)
			_ellipse(img, 16, 17, 8, 8, INK)
			_ellipse(img, 16, 17, 7, 7, trim_c)
			_ellipse(img, 14, 14, 3, 2, WASHI_HI)
			_rect(img, 10, 19, 12, 2, INK)
			_ellipse(img, 16, 20, 2, 2, INK)
		"collar":
			_ellipse(img, 16, 15, 11, 8, INK)
			_ellipse(img, 16, 15, 9, 6, main_c)
			_ellipse(img, 16, 15, 6, 3, Color(0, 0, 0, 0))
			_rect(img, 13, 19, 6, 6, INK)
			_rect(img, 14, 20, 4, 4, trim_c)
			_rect(img, 15, 21, 2, 2, GOLD_HI)
		"hairpin":
			for i in range(20):
				_rect(img, 6 + i, 24 - i, 2, 2, INK)
				_px(img, 6 + i, 24 - i, WOOD_HI)
			_ellipse(img, 22, 10, 6, 6, INK)
			_ellipse(img, 22, 10, 5, 5, main_c)
			_ellipse(img, 20, 8, 2, 2, hi)
			_ellipse(img, 22, 10, 2, 2, trim_c)
			_rect(img, 24, 15, 2, 8, trim_c)
		"beads":
			for i in range(10):
				var ang := float(i) * (TAU / 10.0)
				var bx := 16 + int(round(cos(ang) * 8.0))
				var by := 15 + int(round(sin(ang) * 8.0))
				_ellipse(img, bx, by, 3, 3, INK)
				_ellipse(img, bx, by, 2, 2, trim_c if i == 0 else main_c)
				_px(img, bx - 1, by - 1, hi)
			_rect(img, 15, 23, 3, 5, trim_c)
		"sachet":
			_rect(img, 13, 5, 6, 5, INK)
			_rect(img, 14, 6, 4, 3, trim_c)
			_ellipse(img, 16, 17, 8, 9, INK)
			_ellipse(img, 16, 17, 7, 8, main_c)
			_ellipse(img, 14, 15, 3, 4, hi)
			_rect(img, 10, 12, 12, 2, trim_c)
			_rect(img, 15, 24, 2, 4, trim_c)
		"drum":
			_ellipse(img, 16, 15, 10, 9, INK)
			_ellipse(img, 16, 15, 9, 8, main_c)
			_ellipse(img, 16, 15, 6, 6, trim_c)
			_ellipse(img, 14, 13, 2, 2, WASHI_HI)
			_rect(img, 10, 23, 3, 4, WOOD_DK)
			_rect(img, 19, 23, 3, 4, WOOD_DK)
		"inkpot":
			_rect(img, 5, 13, 22, 10, INK)
			_rect(img, 6, 14, 20, 8, main_c)
			_rect(img, 6, 14, 20, 2, hi)
			_ellipse(img, 20, 16, 4, 4, INK)
			_ellipse(img, 20, 16, 3, 3, trim_c)
			_rect(img, 8, 16, 7, 4, INK)
		"crane":
			_rect(img, 7, 13, 18, 9, INK)
			_rect(img, 8, 14, 16, 7, main_c)
			_rect(img, 11, 8, 10, 7, INK)
			_rect(img, 12, 9, 8, 5, hi)
			_rect(img, 22, 9, 5, 4, INK)
			_rect(img, 23, 10, 3, 2, trim_c)
			_rect(img, 6, 10, 5, 5, trim_c)
		"key":
			_ellipse(img, 10, 14, 6, 6, INK)
			_ellipse(img, 10, 14, 5, 5, main_c)
			_ellipse(img, 10, 14, 2, 2, Color(0, 0, 0, 0))
			_rect(img, 15, 12, 13, 4, INK)
			_rect(img, 15, 13, 12, 2, trim_c)
			_rect(img, 22, 16, 2, 5, INK)
			_rect(img, 25, 16, 2, 4, INK)
		"teacup":
			_rect(img, 7, 10, 18, 14, INK)
			_rect(img, 8, 11, 16, 12, main_c)
			_rect(img, 8, 11, 4, 12, hi)
			_rect(img, 10, 11, 12, 3, trim_c)
			_rect(img, 10, 23, 12, 3, INK)
			_rect(img, 11, 24, 10, 1, dk)
		"ore":
			_rect(img, 8, 10, 16, 14, INK)
			_rect(img, 10, 8, 12, 16, INK)
			_rect(img, 9, 11, 14, 12, main_c)
			_rect(img, 11, 9, 10, 6, hi)
			_rect(img, 12, 13, 4, 3, trim_c)
			_rect(img, 17, 17, 4, 3, trim_c)
		"banner":
			_rect(img, 8, 5, 2, 22, INK)
			_rect(img, 8, 5, 16, 2, INK)
			_rect(img, 10, 7, 14, 17, INK)
			_rect(img, 11, 8, 12, 15, main_c)
			_rect(img, 11, 8, 12, 2, hi)
			_ellipse(img, 17, 14, 3, 3, trim_c)
			_rect(img, 11, 21, 12, 2, trim_c)
		_:
			# "charm" — carved cedar talisman / miniature sword amulet
			_rect(img, 11, 5, 10, 21, INK)
			_rect(img, 12, 6, 8, 19, main_c)
			_rect(img, 12, 6, 3, 19, hi)
			_rect(img, 14, 10, 4, 10, trim_c)
			_rect(img, 15, 7, 2, 2, GOLD_HI)
	return img
