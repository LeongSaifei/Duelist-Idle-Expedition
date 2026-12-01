extends RefCounted
## Codex 9.0「书斋博物志」2× 像素书斋案台与精装书本体烘焙器（560×350 像素网格，NEAREST 放大至 1120×700）。
## 采用 C++ 级 tile blit_rect + fill_rect 组合绘制，整张 560×350 书案在 <15ms 内烘焙完毕并常驻缓存。

const Specs = preload("res://scripts/views/codex/codex_page_specs.gd")

const TEX_W := 560
const TEX_H := 350
const LOGICAL_W := 1120.0
const LOGICAL_H := 700.0

## 逻辑坐标（1120×700）下书案可交互小物的精确热区，与 560×350 像素烘焙位置 1:1 对齐。
const LANTERN_RECT := Rect2(4.0, 26.0, 44.0, 92.0)
const LOUPE_RECT := Rect2(4.0, 566.0, 46.0, 114.0)
const SEAL_BOX_RECT := Rect2(1042.0, 594.0, 68.0, 86.0)
const SEASON_TOKEN_RECT := Rect2(1042.0, 514.0, 66.0, 62.0)

static var _cached_base_tex: ImageTexture = null
static var _cached_loupe_tex: ImageTexture = null
static var _season_token_cache: Dictionary = {}


static func get_base_texture() -> ImageTexture:
	if _cached_base_tex != null:
		return _cached_base_tex
	var img := Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
	_paint_walnut_desk(img)
	_paint_book_body(img)
	_paint_desk_lantern_frame(img)
	_paint_loupe_resting_mat(img)
	_paint_seal_box_and_brush(img)
	_cached_base_tex = ImageTexture.create_from_image(img)
	return _cached_base_tex


static func get_resting_loupe_texture() -> ImageTexture:
	if _cached_loupe_tex != null:
		return _cached_loupe_tex
	var w := 23
	var h := 56
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 11.0
	var cy := 13.0
	var r_outer := 9.2
	var r_inner := 6.6
	for y in range(h):
		for x in range(w):
			var d_sh := Vector2(float(x) - (cx + 1.4), float(y) - (cy + 1.8)).length()
			if d_sh <= r_outer + 1.2:
				_blend_px(img, x, y, Color(0.04, 0.02, 0.01, 0.36))
	_fill_rect_blend(img, 10, 23, 5, 29, Color(0.04, 0.02, 0.01, 0.34))
	img.fill_rect(Rect2i(9, 22, 5, 4), Color("8a6a38"))
	img.fill_rect(Rect2i(10, 22, 2, 4), Color("c9a45c"))
	img.fill_rect(Rect2i(9, 26, 5, 23), Color("4b271a"))
	img.fill_rect(Rect2i(10, 26, 2, 23), Color("6c3b27"))
	img.fill_rect(Rect2i(13, 26, 1, 23), Color("2e160d"))
	img.fill_rect(Rect2i(9, 32, 5, 1), Color("2b140c"))
	img.fill_rect(Rect2i(9, 44, 5, 1), Color("2b140c"))
	img.fill_rect(Rect2i(9, 49, 5, 3), Color("9a773f"))
	img.fill_rect(Rect2i(10, 49, 2, 2), Color("d8b56c"))
	for y in range(2, 24):
		for x in range(1, 22):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var d := sqrt(dx * dx + dy * dy)
			if d <= r_outer and d >= r_inner:
				var hi := clampf((-dx - dy) / r_outer, -1.0, 1.0)
				var col := Color("9a783d").lerp(Color("e6c87d"), maxf(0.0, hi) * 0.72)
				if hi < -0.2:
					col = col.darkened(clampf(-hi * 0.45, 0.0, 0.42))
				img.set_pixel(x, y, col)
			elif d < r_inner:
				var glass := Color(0.74, 0.83, 0.85, 0.34)
				if dx < -1.0 and dy < -1.0 and d > 2.2 and d < 5.6:
					glass = Color(0.96, 0.98, 1.0, 0.56)
				elif dx > 2.0 and dy > 2.0 and d < 5.4:
					glass = Color(0.92, 0.86, 0.68, 0.24)
				_blend_px(img, x, y, glass)
	_cached_loupe_tex = ImageTexture.create_from_image(img)
	return _cached_loupe_tex


static func _hash(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) ^ 1274126177
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0x7FFFFFFF) / 2147483647.0


static func _blend_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var a := col.a
	if a <= 0.001:
		return
	var dst := img.get_pixel(x, y)
	if dst.a <= 0.001:
		img.set_pixel(x, y, col)
		return
	img.set_pixel(x, y, Color(
		dst.r * (1.0 - a) + col.r * a,
		dst.g * (1.0 - a) + col.g * a,
		dst.b * (1.0 - a) + col.b * a,
		clampf(dst.a + a * (1.0 - dst.a), 0.0, 1.0)
	))


static func _fill_rect_blend(img: Image, rx: int, ry: int, rw: int, rh: int, col: Color) -> void:
	var x0 := maxi(0, rx)
	var y0 := maxi(0, ry)
	var x1 := mini(img.get_width(), rx + rw)
	var y1 := mini(img.get_height(), ry + rh)
	if x1 <= x0 or y1 <= y0:
		return
	if col.a >= 0.999:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), col)
		return
	var patch := Image.create(x1 - x0, y1 - y0, false, Image.FORMAT_RGBA8)
	patch.fill(col)
	img.blend_rect(patch, Rect2i(0, 0, x1 - x0, y1 - y0), Vector2i(x0, y0))


static func _blit_tiled(dst: Image, tile: Image, rect: Rect2i) -> void:
	var tw := tile.get_width()
	var th := tile.get_height()
	var y := rect.position.y
	while y < rect.end.y:
		var ch := mini(th, rect.end.y - y)
		var x := rect.position.x
		while x < rect.end.x:
			var cw := mini(tw, rect.end.x - x)
			dst.blit_rect(tile, Rect2i(0, 0, cw, ch), Vector2i(x, y))
			x += tw
		y += th


static func _paint_walnut_desk(img: Image) -> void:
	# Generate a seamless 64×64 walnut woodgrain tile (4,096 px) and tile across 560×350 in C++.
	var tw := 64
	var th := 64
	var tile := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	var dark := Color(0.148, 0.100, 0.068, 1.0)
	var base := Color(0.205, 0.142, 0.098, 1.0)
	var warm := Color(0.258, 0.180, 0.122, 1.0)
	for y in range(th):
		for x in range(tw):
			var wave := sin(float(x) * TAU / float(tw) + sin(float(y) * TAU / float(th) * 2.0) * 1.1)
			var fine := sin(float(y) * TAU / float(th) * 6.0 + wave * 1.4)
			var n := (_hash(x, y) - 0.5) * 0.04
			var g := clampf(0.5 + wave * 0.24 + fine * 0.16 + n, 0.0, 1.0)
			var col := dark.lerp(base, g).lerp(warm, clampf((g - 0.62) * 1.4, 0.0, 0.52))
			tile.set_pixel(x, y, col)
	_blit_tiled(img, tile, Rect2i(0, 0, TEX_W, TEX_H))
	# Horizontal plank seams & subtle top shoji rim reflection.
	for py in [88, 178, 266]:
		img.fill_rect(Rect2i(0, py, TEX_W, 1), Color(0.08, 0.05, 0.03, 1.0))
		_fill_rect_blend(img, 0, py + 1, TEX_W, 1, Color(0.68, 0.52, 0.36, 0.14))
	_fill_rect_blend(img, 0, 0, TEX_W, 1, Color(0.86, 0.78, 0.64, 0.22))


static func _paint_book_body(img: Image) -> void:
	var bx := int(roundf(Specs.BOOK_LEFT * 0.5))
	var by := int(roundf(Specs.BOOK_TOP * 0.5))
	var bw := int(roundf((LOGICAL_W - Specs.BOOK_LEFT - Specs.BOOK_RIGHT_MARGIN) * 0.5))
	var bh := int(roundf((LOGICAL_H - Specs.BOOK_TOP - Specs.BOOK_BOTTOM_MARGIN) * 0.5))
	var sx := bx + int(floorf(float(bw) * Specs.SPINE_RATIO))

	var cx := bx - 6
	var cy := by - 4
	var cw := bw + 12
	var ch := bh + 9

	# 1. Soft 5-layer cast AO shadow around book cover (C++ blend_rect).
	for i in range(5):
		var ex := (5 - i) * 2
		var ox := 1
		var oy := 2 + (5 - i)
		_fill_rect_blend(img, cx - ex + ox, cy - (ex / 2) + oy, cw + ex * 2, ch + ex, Color(0.03, 0.015, 0.008, 0.11))

	# 2. Deep indigo-slate woven linen hardcover (32×32 woven tile blitted in C++).
	var cloth_tile := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var weave := 0.015 if ((x + y) & 1) == 0 else -0.012
			cloth_tile.set_pixel(x, y, Color(0.165 + weave, 0.158 + weave, 0.168 + weave, 1.0))
	_blit_tiled(img, cloth_tile, Rect2i(cx, cy, cw, ch))
	_fill_rect_blend(img, cx + 1, cy, cw - 2, 1, Color(0.76, 0.70, 0.60, 0.26))
	_fill_rect_blend(img, cx, cy + ch - 2, cw, 2, Color(0.05, 0.04, 0.03, 0.45))

	# Antique brass corner fittings + 1px warm corner rivets on all 4 cover corners.
	var brass_hi := Color("d6b26a")
	var brass_lo := Color("7d5f2e")
	var brass_rivet := Color("f3dc98")
	for corner: Vector2i in [
		Vector2i(cx + 1, cy + 1),
		Vector2i(cx + cw - 7, cy + 1),
		Vector2i(cx + 1, cy + ch - 7),
		Vector2i(cx + cw - 7, cy + ch - 7),
	]:
		var left_side := corner.x == cx + 1
		var top_side := corner.y == cy + 1
		var hx := corner.x
		var hy := corner.y if top_side else corner.y + 5
		var vx := corner.x if left_side else corner.x + 5
		var vy := corner.y
		img.fill_rect(Rect2i(hx, hy, 6, 1), brass_hi)
		img.fill_rect(Rect2i(vx, vy, 1, 6), brass_hi)
		img.fill_rect(Rect2i(hx, hy + (1 if top_side else -1), 5, 1), brass_lo)
		img.set_pixel(vx, hy, brass_rivet)

	# Woven crimson-and-gold silk spine headbands (花布) peeking at top & bottom of book spine.
	for hb_y in [by - 2, by + bh + 3]:
		img.fill_rect(Rect2i(sx - 5, hb_y, 11, 2), Color("8c3326"))
		for k in range(5):
			img.set_pixel(sx - 4 + k * 2, hb_y, Color("dfc078"))

	# 3. Hand-cut stacked washi page edges (left, right, bottom).
	var stack_w := 4
	var stack_b := 3
	img.fill_rect(Rect2i(bx - stack_w, by + 1, stack_w, bh + stack_b - 1), Color("d8ccb4"))
	for k in range(stack_w):
		_fill_rect_blend(img, bx - stack_w + k, by + 1, 1, bh + stack_b - 2, Color(0.34, 0.26, 0.18, 0.24 - float(k) * 0.05))
	img.fill_rect(Rect2i(bx + bw, by + 1, stack_w, bh + stack_b - 1), Color("dcd0b9"))
	for k in range(stack_w):
		_fill_rect_blend(img, bx + bw + k, by + 1, 1, bh + stack_b - 2, Color(0.34, 0.26, 0.18, 0.20 - float(k) * 0.04))
	img.fill_rect(Rect2i(bx - stack_w + 1, by + bh, bw + stack_w * 2 - 2, stack_b), Color("d1c3a8"))
	for k in range(stack_b):
		_fill_rect_blend(img, bx - 3, by + bh + k, bw + 6, 1, Color(0.30, 0.22, 0.14, 0.18 if (k % 2 == 0) else 0.06))

	# 4. Warm handmade washi open pages (64×64 kozo fiber tile blitted in C++ + crisp edge shading).
	var paper_base := Color("f4eddc")
	var washi_tile := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var n := (_hash(x, y) - 0.5) * 0.018
			var fiber := (_hash(x / 3, y) - 0.5) * 0.012
			var v := n + fiber
			var col := Color(
				clampf(paper_base.r + v, 0.0, 1.0),
				clampf(paper_base.g + v * 0.96, 0.0, 1.0),
				clampf(paper_base.b + v * 0.88, 0.0, 1.0),
				1.0
			)
			if _hash(x * 7 + 3, y * 13 + 5) > 0.9965:
				col = col.darkened(0.055)
			washi_tile.set_pixel(x, y, col)
	_blit_tiled(img, washi_tile, Rect2i(bx, by, bw, bh))
	_fill_rect_blend(img, bx, by, bw, 1, Color(1.0, 0.99, 0.95, 0.72))
	_fill_rect_blend(img, bx, by, 5, bh, Color(0.38, 0.30, 0.20, 0.055))
	_fill_rect_blend(img, bx + bw - 5, by, 5, bh, Color(0.38, 0.30, 0.20, 0.055))
	_fill_rect_blend(img, bx, by + bh - 4, bw, 4, Color(0.38, 0.30, 0.20, 0.045))
	for sd in range(-9, 10):
		var st := 1.0 - float(absi(sd)) / 10.0
		_fill_rect_blend(img, sx + sd, by, 1, bh, Color(0.18, 0.13, 0.08, st * st * 0.11))


static func _paint_desk_lantern_frame(img: Image) -> void:
	var lx := 3
	var ly := 15
	_fill_rect_blend(img, lx + 2, ly + 3, 20, 41, Color(0.03, 0.015, 0.008, 0.38))
	img.fill_rect(Rect2i(lx - 1, ly + 38, 21, 5), Color("3c2416"))
	img.fill_rect(Rect2i(lx, ly + 38, 19, 1), Color("6c472d"))
	img.fill_rect(Rect2i(lx + 1, ly + 36, 17, 2), Color("2d1a0f"))
	img.fill_rect(Rect2i(lx + 7, ly - 2, 5, 1), Color("b8944f"))
	img.fill_rect(Rect2i(lx + 6, ly - 1, 1, 2), Color("9a773c"))
	img.fill_rect(Rect2i(lx + 12, ly - 1, 1, 2), Color("9a773c"))
	img.fill_rect(Rect2i(lx, ly + 1, 19, 3), Color("3d2517"))
	img.fill_rect(Rect2i(lx + 1, ly + 1, 17, 1), Color("704b31"))
	for y in range(ly + 4, ly + 36):
		for x in range(lx + 2, lx + 17):
			var cy := float(y - (ly + 20)) / 16.0
			var cx := float(x - (lx + 9)) / 8.0
			var glow := exp(-(cx * cx + cy * cy) * 1.4)
			img.set_pixel(x, y, Color("c6b08a").lerp(Color("efe0bb"), glow * 0.65))
	img.fill_rect(Rect2i(lx + 1, ly + 4, 2, 32), Color("4a2e1d"))
	img.fill_rect(Rect2i(lx + 16, ly + 4, 2, 32), Color("3b2315"))
	img.fill_rect(Rect2i(lx + 1, ly + 4, 1, 32), Color("6e4930"))
	for ry in [ly + 12, ly + 22, ly + 31]:
		img.fill_rect(Rect2i(lx + 2, ry, 15, 1), Color("5a3a24"))
	_fill_rect_blend(img, lx + 9, ly + 4, 1, 32, Color("5a3a24", 0.55))


static func _paint_loupe_resting_mat(img: Image) -> void:
	_fill_rect_blend(img, 4, 287, 18, 52, Color(0.08, 0.06, 0.05, 0.32))
	_fill_rect_blend(img, 5, 288, 16, 50, Color("231d19", 0.55))
	_fill_rect_blend(img, 6, 289, 3, 1, Color("a88952", 0.32))
	_fill_rect_blend(img, 17, 289, 3, 1, Color("a88952", 0.32))
	_fill_rect_blend(img, 6, 336, 3, 1, Color("a88952", 0.32))
	_fill_rect_blend(img, 17, 336, 3, 1, Color("a88952", 0.32))


static func _paint_seal_box_and_brush(img: Image) -> void:
	var cx := 539.0
	var cy := 320.0
	var r_outer := 11.5
	var r_inner := 7.8
	for y in range(304, 338):
		for x in range(524, 556):
			var d := Vector2(float(x) - (cx + 1.5), float(y) - (cy + 2.0)).length()
			if d <= r_outer + 1.2:
				_blend_px(img, x, y, Color(0.03, 0.015, 0.008, 0.36))
	for y in range(306, 334):
		for x in range(525, 553):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var d := sqrt(dx * dx + dy * dy)
			if d <= r_outer and d >= r_inner:
				var hi := clampf((-dx - dy) / r_outer, -1.0, 1.0)
				var celadon := Color("7d8d81").lerp(Color("b6c4b7"), maxf(0.0, hi) * 0.65)
				if hi < -0.2:
					celadon = celadon.darkened(clampf(-hi * 0.42, 0.0, 0.38))
				img.set_pixel(x, y, celadon)
			elif d < r_inner:
				var n := (_hash(x, y) - 0.5) * 0.06
				var red := Color(clampf(0.64 + n, 0.0, 1.0), clampf(0.21 + n * 0.5, 0.0, 1.0), clampf(0.16 + n * 0.4, 0.0, 1.0), 1.0)
				if d > r_inner - 1.3:
					red = red.darkened(0.24)
				elif dx < -1.5 and dy < -1.5 and d < 4.5:
					red = red.lightened(0.18)
				img.set_pixel(x, y, red)
	img.set_pixel(532, 312, Color("e6eee4"))
	img.set_pixel(533, 311, Color("d4e2d3"))
	_fill_rect_blend(img, 533, 299, 13, 6, Color(0.03, 0.015, 0.008, 0.34))
	img.fill_rect(Rect2i(532, 297, 13, 5), Color("7b5a36"))
	img.fill_rect(Rect2i(533, 297, 11, 2), Color("b8925e"))
	img.fill_rect(Rect2i(532, 298, 2, 4), Color("9e3d2d"))


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func get_season_token_texture(season_idx: int) -> ImageTexture:
	var s := posmod(season_idx, 4)
	if _season_token_cache.has(s):
		return _season_token_cache[s]
	var img := Image.create(33, 31, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match s:
		0:
			# 春：押樱花笺（浅宣小笺 + 五瓣樱花 + 朱红丝结）
			img.fill_rect(Rect2i(6, 7, 22, 18), Color(0.05, 0.03, 0.02, 0.34))
			img.fill_rect(Rect2i(5, 5, 22, 18), Color("efe4cc"))
			img.fill_rect(Rect2i(5, 5, 22, 1), Color("fbf5e6"))
			img.fill_rect(Rect2i(7, 7, 18, 14), Color("f6eedc"))
			# Pressed 5-petal sakura blossom
			for pt in [Vector2i(16, 10), Vector2i(12, 13), Vector2i(20, 13), Vector2i(13, 17), Vector2i(19, 17)]:
				img.fill_rect(Rect2i(pt.x - 1, pt.y - 1, 3, 3), Color("eaa5b6"))
				img.set_pixel(pt.x, pt.y, Color("f7d4dc"))
			img.fill_rect(Rect2i(15, 13, 3, 3), Color("d96b82"))
			img.set_pixel(16, 14, Color("f6d97a"))
			# Tiny crimson silk tie at corner
			img.fill_rect(Rect2i(6, 19, 5, 1), Color("a83b2c"))
			img.fill_rect(Rect2i(8, 20, 2, 4), Color("a83b2c"))
		1:
			# 夏：竹扇流苏与青竹叶（凉夏书斋小物）
			img.fill_rect(Rect2i(7, 18, 20, 6), Color(0.05, 0.03, 0.02, 0.32))
			# Bamboo leaves
			for k in range(11):
				img.fill_rect(Rect2i(7 + k, 17 - k / 2, 3, 2), Color("4f845e"))
				img.set_pixel(8 + k, 17 - k / 2, Color("7cb082"))
			for k in range(9):
				img.fill_rect(Rect2i(12 + k, 21 - k / 3, 3, 2), Color("3c6a4a"))
			# Indigo silk summer tassel cord
			img.fill_rect(Rect2i(18, 8, 9, 4), Color("446b8c"))
			img.fill_rect(Rect2i(19, 9, 7, 2), Color("7da6c9"))
			img.fill_rect(Rect2i(22, 12, 2, 12), Color("d9b35e"))
			img.fill_rect(Rect2i(21, 17, 4, 7), Color("537ca0"))
		2:
			# 秋：压制红枫与银杏扇叶
			img.fill_rect(Rect2i(7, 10, 20, 16), Color(0.05, 0.03, 0.02, 0.30))
			# Golden ginkgo fan tucked behind
			img.fill_rect(Rect2i(17, 7, 10, 8), Color("d4a442"))
			img.fill_rect(Rect2i(19, 6, 6, 3), Color("ebd07a"))
			img.fill_rect(Rect2i(21, 15, 2, 6), Color("8a6a34"))
			# Crimson autumn maple star-leaf in front
			img.fill_rect(Rect2i(11, 10, 9, 9), Color("b8442a"))
			img.fill_rect(Rect2i(14, 6, 3, 14), Color("cc5634"))
			img.fill_rect(Rect2i(7, 13, 17, 3), Color("cc5634"))
			img.fill_rect(Rect2i(9, 10, 3, 3), Color("e07b42"))
			img.fill_rect(Rect2i(19, 10, 3, 3), Color("e07b42"))
			img.fill_rect(Rect2i(15, 19, 2, 6), Color("6e3422"))
		_:
			# 冬：落雪松枝与朱红南天竹果
			img.fill_rect(Rect2i(6, 15, 22, 9), Color(0.05, 0.03, 0.02, 0.34))
			img.fill_rect(Rect2i(7, 18, 18, 2), Color("5c4230"))
			# Pine needle clusters
			for bx in [9, 14, 19, 23]:
				img.fill_rect(Rect2i(bx - 2, 11, 5, 8), Color("365947"))
				img.fill_rect(Rect2i(bx - 1, 9, 3, 6), Color("4f7860"))
			# Fresh white snow caps on needles
			img.fill_rect(Rect2i(8, 9, 5, 2), Color("eef4f8"))
			img.fill_rect(Rect2i(14, 8, 6, 2), Color("f7fbff"))
			img.fill_rect(Rect2i(21, 10, 5, 2), Color("e3edf4"))
			# Three bright winter red berries
			for bp in [Vector2i(12, 16), Vector2i(15, 18), Vector2i(18, 16)]:
				img.fill_rect(Rect2i(bp.x, bp.y, 3, 3), Color("b8362a"))
				img.set_pixel(bp.x, bp.y, Color("f08e7c"))
	var tex := ImageTexture.create_from_image(img)
	_season_token_cache[s] = tex
	return tex


static func clear_cache() -> void:
	_cached_base_tex = null
	_cached_loupe_tex = null
	_season_token_cache.clear()
