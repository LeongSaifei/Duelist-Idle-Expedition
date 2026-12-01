extends RefCounted
## 32×32 和风像素闲趣小物、节日限定物品与定情信物图标提供器（TEXTURE_FILTER_NEAREST，按需缓存）。
## 覆盖全部 42 件邻里闲趣小物、12 件节日专属物品与「同心红线结」（共 55 枚），经 assets/icons/items/provider.json 统一登记。

const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")

const INK := Color("241811")
const WOOD_DK := Color("472f1e")
const WOOD_HI := Color("a87a51")
const WASHI := Color("f4ead4")
const WASHI_HI := Color("fffaf0")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")

static var _cache := {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()


static func has_icon(item_id: String) -> bool:
	var raw := item_id.trim_prefix("items/")
	if raw == "red_string_knot" or raw.begins_with("trinket_"):
		return not BagShop.item_def(raw).is_empty()
	return false


static func icon_texture(key: String, surface: StringName, _variant: StringName) -> Texture2D:
	var base := texture(key)
	if base == null or surface in [&"", &"light"]:
		return base
	return preload("res://scripts/views/shared/icons/icon_surface.gd").get_icon("item::" + key, base, &"dark_color" if surface == &"dark" else surface)


static func texture(item_id: String) -> ImageTexture:
	var raw := item_id.trim_prefix("items/")
	if _cache.has(raw):
		return _cache[raw]
	var def := BagShop.item_def(raw)
	if def.is_empty():
		return null
	var shape := String(def.get("shape", "pebble"))
	var main := Color(String(def.get("pal_main", "b03f2c")))
	var trim := Color(String(def.get("pal_trim", "f7dc8e")))
	var img := _render(shape, main, trim)
	var tex := ImageTexture.create_from_image(img)
	_cache[raw] = tex
	return tex


static func _render(shape: String, main: Color, trim: Color) -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var hi := main.lightened(0.24)
	var dk := main.darkened(0.28)
	# Subtle grounded contact shadow
	PixelPainter.ellipse(img, 16, 27, 9, 2, Color(0.06, 0.04, 0.02, 0.28))

	match shape:
		"red_knot":
			# Twin-loop crimson Mizuhiki / red-string knot with golden tassels
			PixelPainter.ellipse(img, 12, 13, 6, 5, INK)
			PixelPainter.ellipse(img, 20, 13, 6, 5, INK)
			PixelPainter.ellipse(img, 12, 13, 5, 4, main)
			PixelPainter.ellipse(img, 20, 13, 5, 4, main)
			PixelPainter.ellipse(img, 12, 13, 2, 2, Color(0, 0, 0, 0))
			PixelPainter.ellipse(img, 20, 13, 2, 2, Color(0, 0, 0, 0))
			img.fill_rect(Rect2i(13, 10, 6, 6), INK)
			img.fill_rect(Rect2i(14, 11, 4, 4), trim)
			img.fill_rect(Rect2i(15, 12, 2, 2), hi)
			# Hanging silk cords & gold tassel tips
			img.fill_rect(Rect2i(11, 17, 3, 8), INK)
			img.fill_rect(Rect2i(18, 17, 3, 8), INK)
			img.fill_rect(Rect2i(12, 17, 1, 7), main)
			img.fill_rect(Rect2i(19, 17, 1, 7), main)
			img.fill_rect(Rect2i(11, 24, 3, 3), trim)
			img.fill_rect(Rect2i(18, 24, 3, 3), trim)
		"bowl", "cup":
			PixelPainter.ellipse(img, 16, 17, 10, 8, INK)
			PixelPainter.ellipse(img, 16, 17, 9, 7, main)
			img.fill_rect(Rect2i(6, 9, 20, 6), Color(0, 0, 0, 0))
			PixelPainter.ellipse(img, 16, 14, 10, 3, INK)
			PixelPainter.ellipse(img, 16, 14, 9, 2, WASHI)
			img.fill_rect(Rect2i(11, 24, 10, 3), INK)
			img.fill_rect(Rect2i(12, 24, 8, 2), dk)
			# Cute chip / cat rim accent
			img.fill_rect(Rect2i(13, 18, 6, 3), trim)
			img.fill_rect(Rect2i(21, 13, 2, 2), Color(0, 0, 0, 0))
		"pony", "koicarp", "doll":
			# Quirky little figurine silhouette
			PixelPainter.ellipse(img, 16, 17, 8, 5, INK)
			PixelPainter.ellipse(img, 16, 17, 7, 4, main)
			PixelPainter.ellipse(img, 22, 11, 4, 4, INK)
			PixelPainter.ellipse(img, 22, 11, 3, 3, hi)
			img.set_pixel(23, 10, trim)
			img.fill_rect(Rect2i(9, 20, 3, 6), INK)
			img.fill_rect(Rect2i(10, 20, 1, 5), dk)
			img.fill_rect(Rect2i(19, 20, 3, 7), INK)
			img.fill_rect(Rect2i(20, 20, 1, 6), dk)
			img.fill_rect(Rect2i(13, 15, 5, 2), trim)
		"bottle_cap", "bead", "marble", "moonorb":
			PixelPainter.ellipse(img, 16, 16, 9, 9, INK)
			PixelPainter.ellipse(img, 16, 16, 8, 8, main)
			PixelPainter.ellipse(img, 15, 15, 6, 6, hi)
			PixelPainter.ellipse(img, 13, 12, 3, 2, trim)
			img.fill_rect(Rect2i(12, 11, 2, 2), WASHI_HI)
		"pinwheel", "kaleido":
			img.fill_rect(Rect2i(15, 16, 2, 11), WOOD_DK)
			for off: Vector2i in [Vector2i(-5, -4), Vector2i(5, -4), Vector2i(-5, 4), Vector2i(5, 4)]:
				PixelPainter.ellipse(img, 16 + off.x, 13 + off.y, 5, 4, INK)
				PixelPainter.ellipse(img, 16 + off.x, 13 + off.y, 4, 3, main if (off.x * off.y > 0) else trim)
			PixelPainter.ellipse(img, 16, 13, 3, 3, INK)
			PixelPainter.ellipse(img, 16, 13, 2, 2, GOLD_HI)
		"bookmark", "tag", "card", "incense", "cloth":
			img.fill_rect(Rect2i(9, 6, 14, 19), INK)
			img.fill_rect(Rect2i(10, 7, 12, 17), main)
			img.fill_rect(Rect2i(11, 8, 10, 15), hi)
			img.fill_rect(Rect2i(13, 12, 6, 6), trim)
			img.fill_rect(Rect2i(15, 3, 2, 4), INK)
			img.fill_rect(Rect2i(15, 4, 2, 2), trim)
		"crane", "leaf", "mask":
			# Origami crane / maple leaf / festival mask emblem
			PixelPainter.ellipse(img, 16, 16, 9, 7, INK)
			PixelPainter.ellipse(img, 16, 16, 8, 6, main)
			img.fill_rect(Rect2i(7, 10, 6, 4), INK)
			img.fill_rect(Rect2i(8, 11, 4, 2), hi)
			img.fill_rect(Rect2i(19, 10, 6, 4), INK)
			img.fill_rect(Rect2i(20, 11, 4, 2), hi)
			img.fill_rect(Rect2i(13, 14, 6, 4), trim)
			img.set_pixel(13, 15, INK)
			img.set_pixel(18, 15, INK)
		"windbell", "tassel", "sachet":
			img.fill_rect(Rect2i(15, 4, 2, 5), INK)
			PixelPainter.ellipse(img, 16, 14, 7, 7, INK)
			PixelPainter.ellipse(img, 16, 14, 6, 6, main)
			PixelPainter.ellipse(img, 14, 12, 2, 2, hi)
			img.fill_rect(Rect2i(10, 17, 12, 2), trim)
			img.fill_rect(Rect2i(14, 20, 4, 7), INK)
			img.fill_rect(Rect2i(15, 21, 2, 5), WASHI)
			img.fill_rect(Rect2i(15, 22, 2, 2), trim)
		"candy_jar", "starjar", "tea_cake":
			img.fill_rect(Rect2i(11, 6, 10, 4), INK)
			img.fill_rect(Rect2i(12, 7, 8, 2), WOOD_HI)
			PixelPainter.ellipse(img, 16, 18, 9, 8, INK)
			PixelPainter.ellipse(img, 16, 18, 8, 7, main)
			PixelPainter.ellipse(img, 16, 17, 6, 5, hi)
			img.fill_rect(Rect2i(12, 15, 2, 2), trim)
			img.fill_rect(Rect2i(17, 18, 2, 2), WASHI_HI)
			img.fill_rect(Rect2i(14, 20, 2, 2), trim)
		"miniforge", "plane", "weight", "seal", "clapper":
			img.fill_rect(Rect2i(7, 11, 18, 13), INK)
			img.fill_rect(Rect2i(8, 12, 16, 11), main)
			img.fill_rect(Rect2i(9, 13, 14, 3), hi)
			img.fill_rect(Rect2i(12, 17, 8, 4), trim)
			img.fill_rect(Rect2i(13, 7, 6, 5), INK)
			img.fill_rect(Rect2i(14, 8, 4, 3), dk)
		"twig", "scoop", "drumstick", "whistle", "peg":
			# Diagonal crafted wooden piece
			for i in range(16):
				var x := 8 + i
				var y := 23 - i
				img.fill_rect(Rect2i(x - 1, y - 1, 4, 4), INK)
			for i in range(16):
				var x := 8 + i
				var y := 23 - i
				img.fill_rect(Rect2i(x, y, 2, 2), main if i % 3 != 0 else hi)
			PixelPainter.ellipse(img, 23, 8, 3, 3, trim)
		"shears", "top", "wrap", "cord":
			PixelPainter.ellipse(img, 16, 16, 8, 8, INK)
			PixelPainter.ellipse(img, 16, 16, 7, 7, main)
			img.fill_rect(Rect2i(9, 15, 14, 3), trim)
			img.fill_rect(Rect2i(15, 9, 3, 14), trim)
			PixelPainter.ellipse(img, 16, 16, 3, 3, hi)
		"fest_kadomatsu":
			# Mini New Year bamboo & pine kadomatsu with red-gold rope
			img.fill_rect(Rect2i(9, 18, 14, 9), INK)
			img.fill_rect(Rect2i(10, 19, 12, 7), Color("c49a62"))
			img.fill_rect(Rect2i(10, 21, 12, 2), Color("b83428"))
			img.fill_rect(Rect2i(10, 23, 12, 1), trim)
			for bx: Array in [[11, 9, 10], [15, 6, 13], [19, 10, 9]]:
				img.fill_rect(Rect2i(bx[0] - 1, bx[1], 4, bx[2]), INK)
				img.fill_rect(Rect2i(bx[0], bx[1] + 1, 2, bx[2] - 1), main)
				img.set_pixel(bx[0], bx[1] + 1, hi)
			PixelPainter.ellipse(img, 16, 17, 7, 3, dk)
			img.fill_rect(Rect2i(14, 16, 4, 2), trim)
		"fest_dango":
			# Hanami tri-color dango skewer (pink / ivory / matcha)
			img.fill_rect(Rect2i(15, 5, 2, 22), INK)
			img.fill_rect(Rect2i(15, 22, 2, 5), WOOD_HI)
			for row_d: Array in [[9, Color("eba0b4")], [15, WASHI_HI], [21, Color("86b86c")]]:
				PixelPainter.ellipse(img, 16, row_d[0], 5, 4, INK)
				PixelPainter.ellipse(img, 16, row_d[0], 4, 3, row_d[1])
				img.set_pixel(14, row_d[0] - 1, WASHI_HI)
		"fest_tanzaku":
			# Tanabata colorful wish strips hanging from bamboo twig
			img.fill_rect(Rect2i(6, 7, 20, 2), Color("3c6e46"))
			for st: Array in [[8, 9, Color("e05e6a")], [14, 11, main], [20, 9, trim]]:
				img.fill_rect(Rect2i(st[0] - 1, st[1], 6, 14), INK)
				img.fill_rect(Rect2i(st[0], st[1] + 1, 4, 12), st[2])
				img.fill_rect(Rect2i(st[0] + 1, st[1] + 3, 2, 7), WASHI_HI)
		"fest_firework":
			# Summer Matsuri firework sparkler burst
			img.fill_rect(Rect2i(13, 17, 6, 10), INK)
			img.fill_rect(Rect2i(14, 18, 4, 8), main)
			img.fill_rect(Rect2i(14, 21, 4, 2), trim)
			PixelPainter.ellipse(img, 16, 11, 7, 6, Color(trim.r, trim.g, trim.b, 0.35))
			for sp: Vector2i in [Vector2i(0, -6), Vector2i(-6, -3), Vector2i(6, -3), Vector2i(-5, 3), Vector2i(5, 3), Vector2i(0, 0)]:
				img.fill_rect(Rect2i(15 + sp.x, 10 + sp.y, 2, 2), trim if sp != Vector2i.ZERO else WASHI_HI)
		"fest_moonrabbit":
			# Mid-Autumn glowing moon rabbit paper lantern
			PixelPainter.ellipse(img, 16, 17, 9, 8, INK)
			PixelPainter.ellipse(img, 16, 17, 8, 7, main)
			PixelPainter.ellipse(img, 16, 17, 6, 5, trim)
			# Rabbit ears silhouette
			img.fill_rect(Rect2i(12, 6, 3, 7), INK)
			img.fill_rect(Rect2i(17, 6, 3, 7), INK)
			img.fill_rect(Rect2i(13, 7, 1, 5), trim)
			img.fill_rect(Rect2i(18, 7, 1, 5), trim)
			img.set_pixel(14, 16, Color("c43c2e"))
			img.set_pixel(18, 16, Color("c43c2e"))
		"fest_pumpkin":
			# Halloween jack-o'-lantern candy jar
			img.fill_rect(Rect2i(14, 6, 4, 4), Color("3c6e3c"))
			PixelPainter.ellipse(img, 16, 18, 10, 8, INK)
			PixelPainter.ellipse(img, 16, 18, 9, 7, main)
			PixelPainter.ellipse(img, 16, 18, 5, 7, hi)
			img.fill_rect(Rect2i(11, 15, 3, 2), INK)
			img.fill_rect(Rect2i(18, 15, 3, 2), INK)
			img.fill_rect(Rect2i(12, 20, 8, 2), INK)
			img.fill_rect(Rect2i(13, 20, 2, 1), Color("ffe875"))
			img.fill_rect(Rect2i(17, 20, 2, 1), Color("ffe875"))
		"fest_stocking":
			# Christmas crimson velvet stocking with snowy cuff & gold bell
			img.fill_rect(Rect2i(11, 6, 11, 6), INK)
			img.fill_rect(Rect2i(12, 7, 9, 4), trim)
			img.fill_rect(Rect2i(12, 11, 9, 10), INK)
			img.fill_rect(Rect2i(13, 12, 7, 9), main)
			PixelPainter.ellipse(img, 14, 22, 7, 4, INK)
			PixelPainter.ellipse(img, 14, 22, 6, 3, main)
			PixelPainter.ellipse(img, 10, 22, 3, 2, hi)
			PixelPainter.ellipse(img, 21, 12, 2, 2, GOLD_HI)
		"fest_evebell":
			# New Year's Eve bronze temple bell with gold boss studs
			img.fill_rect(Rect2i(14, 5, 4, 4), INK)
			img.fill_rect(Rect2i(15, 6, 2, 2), trim)
			img.fill_rect(Rect2i(9, 9, 14, 15), INK)
			img.fill_rect(Rect2i(10, 10, 12, 13), main)
			img.fill_rect(Rect2i(10, 10, 3, 13), hi)
			img.fill_rect(Rect2i(8, 22, 16, 3), INK)
			img.fill_rect(Rect2i(9, 23, 14, 1), trim)
			for gx in [12, 16, 19]:
				img.set_pixel(gx, 13, trim)
				img.set_pixel(gx, 17, trim)
		"fest_spicebox":
			# Caravan market inlaid triple spice box
			img.fill_rect(Rect2i(6, 10, 20, 14), INK)
			img.fill_rect(Rect2i(7, 11, 18, 12), main)
			img.fill_rect(Rect2i(7, 11, 18, 3), hi)
			img.fill_rect(Rect2i(9, 15, 4, 6), Color("c44a32"))
			img.fill_rect(Rect2i(14, 15, 4, 6), Color("e6ae44"))
			img.fill_rect(Rect2i(19, 15, 4, 6), Color("5b8c58"))
			img.fill_rect(Rect2i(14, 11, 4, 2), trim)
		"fest_skylantern":
			# Lantern night warm glowing floating sky lantern
			PixelPainter.ellipse(img, 16, 14, 9, 10, INK)
			PixelPainter.ellipse(img, 16, 14, 8, 9, main)
			PixelPainter.ellipse(img, 16, 15, 5, 6, hi)
			PixelPainter.ellipse(img, 16, 18, 3, 3, trim)
			img.fill_rect(Rect2i(12, 23, 8, 2), INK)
			img.fill_rect(Rect2i(15, 22, 2, 2), WASHI_HI)
		"fest_skewer":
			# Bonfire feast glazed meat & scallion skewer
			for i in range(18):
				img.set_pixel(7 + i, 24 - i, WOOD_HI)
			for idx_m in range(3):
				var mx := 11 + idx_m * 5
				var my := 20 - idx_m * 5
				PixelPainter.ellipse(img, mx, my, 4, 3, INK)
				PixelPainter.ellipse(img, mx, my, 3, 2, main if idx_m != 1 else Color("6a9e52"))
				img.set_pixel(mx - 1, my - 1, trim)
		"fest_astrolabe":
			# Starlight watch brass astrolabe dial
			PixelPainter.ellipse(img, 16, 16, 10, 10, INK)
			PixelPainter.ellipse(img, 16, 16, 9, 9, trim)
			PixelPainter.ellipse(img, 16, 16, 7, 7, main)
			img.fill_rect(Rect2i(15, 8, 2, 16), trim)
			img.fill_rect(Rect2i(8, 15, 16, 2), trim)
			PixelPainter.ellipse(img, 16, 16, 3, 3, hi)
			img.set_pixel(12, 12, WASHI_HI)
			img.set_pixel(20, 19, WASHI_HI)
			img.set_pixel(20, 12, trim)
		_:
			# Smooth pebble / ore / shell organic crystal
			PixelPainter.ellipse(img, 16, 17, 9, 7, INK)
			PixelPainter.ellipse(img, 16, 17, 8, 6, main)
			PixelPainter.ellipse(img, 14, 15, 5, 3, hi)
			img.fill_rect(Rect2i(12, 14, 3, 2), trim)
			img.set_pixel(19, 19, trim)
	return img
