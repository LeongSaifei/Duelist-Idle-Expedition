extends RefCounted
## Hand-crafted 560x350 integer-pixel Japanese study desk & open bound washi ledger
## (rendered at 2x to fill the 1120x700 Settings management window).
## Uses a direct PackedByteArray buffer for fast (<100ms) deterministic generation.

const W := 560
const H := 350

const BOOK_L := 16
const BOOK_R := 544
const BOOK_T := 18
const BOOK_B := 334
const SPINE_X := 182 # 364px at 2x (left folio ~312px, right folio ~700px)

static var _cached_texture: ImageTexture


static func get_texture() -> ImageTexture:
	if _cached_texture != null:
		return _cached_texture
	var buf := PackedByteArray()
	buf.resize(W * H * 4)
	_paint_walnut_desk(buf)
	_paint_desk_props(buf)
	_paint_book_shadow(buf)
	_paint_hardcover_and_brass(buf)
	_paint_page_block(buf)
	_paint_washi_folios(buf)
	_paint_spine_binding_and_ribbon(buf)
	_paint_right_folio_ruling_and_seal(buf)
	var img := Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, buf)
	_cached_texture = ImageTexture.create_from_image(img)
	return _cached_texture


static func _hash(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) ^ (x * 1274126177)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


static func _set_rgb(buf: PackedByteArray, x: int, y: int, r: float, g: float, b: float) -> void:
	if x < 0 or x >= W or y < 0 or y >= H:
		return
	var idx := (y * W + x) * 4
	buf[idx] = clampi(int(r * 255.0 + 0.5), 0, 255)
	buf[idx + 1] = clampi(int(g * 255.0 + 0.5), 0, 255)
	buf[idx + 2] = clampi(int(b * 255.0 + 0.5), 0, 255)
	buf[idx + 3] = 255


static func _blend(buf: PackedByteArray, x: int, y: int, c: Color) -> void:
	if x < 0 or x >= W or y < 0 or y >= H or c.a <= 0.001:
		return
	var idx := (y * W + x) * 4
	if c.a >= 0.999:
		buf[idx] = clampi(int(c.r * 255.0 + 0.5), 0, 255)
		buf[idx + 1] = clampi(int(c.g * 255.0 + 0.5), 0, 255)
		buf[idx + 2] = clampi(int(c.b * 255.0 + 0.5), 0, 255)
		buf[idx + 3] = 255
		return
	var a := c.a
	var inv := 1.0 - a
	buf[idx] = clampi(int(float(buf[idx]) * inv + c.r * 255.0 * a + 0.5), 0, 255)
	buf[idx + 1] = clampi(int(float(buf[idx + 1]) * inv + c.g * 255.0 * a + 0.5), 0, 255)
	buf[idx + 2] = clampi(int(float(buf[idx + 2]) * inv + c.b * 255.0 * a + 0.5), 0, 255)
	buf[idx + 3] = 255


static func _fill(buf: PackedByteArray, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var ax := maxi(0, x0)
	var ay := maxi(0, y0)
	var bx := mini(W - 1, x1)
	var by := mini(H - 1, y1)
	if c.a >= 0.999:
		var cr := clampi(int(c.r * 255.0 + 0.5), 0, 255)
		var cg := clampi(int(c.g * 255.0 + 0.5), 0, 255)
		var cb := clampi(int(c.b * 255.0 + 0.5), 0, 255)
		for y in range(ay, by + 1):
			var row := y * W
			for x in range(ax, bx + 1):
				var idx := (row + x) * 4
				buf[idx] = cr
				buf[idx + 1] = cg
				buf[idx + 2] = cb
				buf[idx + 3] = 255
	else:
		var a := c.a
		var inv := 1.0 - a
		var cr := c.r * 255.0 * a
		var cg := c.g * 255.0 * a
		var cb := c.b * 255.0 * a
		for y in range(ay, by + 1):
			var row := y * W
			for x in range(ax, bx + 1):
				var idx := (row + x) * 4
				buf[idx] = clampi(int(float(buf[idx]) * inv + cr + 0.5), 0, 255)
				buf[idx + 1] = clampi(int(float(buf[idx + 1]) * inv + cg + 0.5), 0, 255)
				buf[idx + 2] = clampi(int(float(buf[idx + 2]) * inv + cb + 0.5), 0, 255)


static func _paint_walnut_desk(buf: PackedByteArray) -> void:
	# 7 horizontal bevelled walnut timber planks with organic grain & subtle knots.
	# Skip interior pixels completely hidden under the opaque open book for speed!
	var plank_h := 50
	var base_tones := [
		Color("433021"), Color("3d2b1d"), Color("463222"),
		Color("3f2d1f"), Color("453122"), Color("3c2a1c"), Color("412e20"),
	]
	for y in H:
		var pi := mini(base_tones.size() - 1, y / plank_h)
		var ly := y % plank_h
		var base: Color = base_tones[pi]
		var vy := (float(y) / float(H) - 0.48) * 2.0
		var vy2 := vy * vy
		var seam_mul := 1.0
		if ly == 0 and y > 0:
			seam_mul = 0.64
		elif ly == 1 and y > 0:
			seam_mul = 1.09
		elif ly == plank_h - 1:
			seam_mul = 0.82
		var in_book_y := y > BOOK_T + 2 and y < BOOK_B - 2
		var row := y * W
		for x in W:
			if in_book_y and x > BOOK_L + 2 and x < BOOK_R - 2:
				continue
			var wave := sin(float(x) * 0.022 + float(pi) * 2.1) * 1.4
			var grain := sin((float(y) + wave) * 0.85 + _hash(x >> 2, y) * 1.6) * 0.5 + 0.5
			var speck := (_hash(x, y) - 0.5) * 0.032
			var vx := (float(x) / float(W) - 0.48) * 2.0
			var vig := 1.0 - clampf((vx * vx + vy2) * 0.14, 0.0, 0.24)
			var delta := (grain - 0.5) * 0.08 + speck
			var mul := seam_mul * vig
			var idx := (row + x) * 4
			buf[idx] = clampi(int((base.r + delta) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 1] = clampi(int((base.g + delta) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 2] = clampi(int((base.b + delta) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 3] = 255

	for knot in [Vector2i(8, 92), Vector2i(553, 186), Vector2i(310, 8), Vector2i(74, 342)]:
		for dy in range(-2, 3):
			for dx in range(-4, 5):
				var d := sqrt(float(dx * dx) * 0.28 + float(dy * dy))
				if d < 2.1:
					_blend(buf, knot.x + dx, knot.y + dy, Color(0.06, 0.03, 0.01, (2.1 - d) * 0.18))


static func _paint_desk_props(buf: PackedByteArray) -> void:
	# 1. Off-screen warm golden andon lantern glow washing organically across the top-left desk corner
	# (eliminates any abruptly cropped corner geometry while deepening evening/morning warmth).
	for y in range(0, 56):
		for x in range(0, 108):
			var d := sqrt(float(x * x) * 0.28 + float(y * y))
			if d < 54.0:
				var a := pow(1.0 - d / 54.0, 2.2) * 0.22
				_blend(buf, x, y, Color(1.0, 0.84, 0.50, a))

	# 2. Left top rim: sculpted celadon ceramic twin-peak brush rest (青瓷笔山) cradling a tapered bamboo brush (竹毫毛笔).
	# Grounded soft cast shadow under brush & celadon rest.
	_fill(buf, 54, 11, 152, 14, Color(0.03, 0.02, 0.01, 0.34))
	_fill(buf, 102, 12, 126, 15, Color(0.03, 0.02, 0.01, 0.42))
	# Tapered varnished bamboo brush shaft (54..132) with internode rings & ivory ferrule.
	_fill(buf, 54, 8, 128, 11, Color("6c4d2d")) # lower shadow edge
	_fill(buf, 54, 8, 128, 10, Color("8e6a40")) # warm bamboo body
	_fill(buf, 55, 8, 127, 8, Color("be9b68")) # sunlit cylindrical specular
	_fill(buf, 54, 8, 56, 11, Color("3c2918")) # dark horn end-cap
	_blend(buf, 55, 8, Color("c49b52")) # tiny brass hanging loop glint
	for node_x in [76, 98, 120]:
		_fill(buf, node_x, 8, node_x + 1, 11, Color("573c22"))
		_blend(buf, node_x, 8, Color("d4b37d"))
	# Ivory ferrule (129..133) & softly tapered inked brush tip (笔锋 134..148).
	_fill(buf, 129, 8, 133, 11, Color("d5c7a7"))
	_fill(buf, 129, 8, 133, 8, Color("f0e6ce"))
	_fill(buf, 134, 8, 141, 11, Color("2b2623"))
	_fill(buf, 134, 9, 145, 10, Color("1f1b19"))
	_fill(buf, 146, 9, 149, 9, Color("181412"))
	_blend(buf, 136, 8, Color("4c443f")) # subtle wet-ink highlight
	# Sculpted celadon ceramic twin-peak brush rest (青瓷笔山) cradling the shaft at x=104..124.
	var peaks := [
		"......###...###......",
		".....#####.#####.....",
		"....#############....",
		"...###############...",
		"..#################..",
		".###################.",
	]
	for py in peaks.size():
		var row_s: String = peaks[py]
		for px in row_s.length():
			if row_s[px] == "#":
				var c := Color("6e8c84")
				if py <= 1:
					c = Color("a7c2b8") # glazed celadon highlight rim
				elif py == 2:
					c = Color("86a69d")
				elif py >= 5:
					c = Color("4c635c") # base ceramic shadow
				_blend(buf, 103 + px, 8 + py, c)

	# 3. Right top rim: aged patina brushed brass paperweight bar (包浆黄铜镇纸) with engraved cloud recess.
	_fill(buf, 396, 7, 518, 15, Color(0.03, 0.02, 0.01, 0.42))
	_fill(buf, 394, 5, 515, 12, Color("705224")) # aged bronze base bevel
	_fill(buf, 394, 5, 515, 10, Color("a67e3c")) # antique brass body
	_fill(buf, 395, 5, 514, 6, Color("dfc072")) # top specular edge
	# Subtle recessed central patina panel & hairline filigree.
	_fill(buf, 424, 7, 485, 9, Color("8a662e"))
	_fill(buf, 425, 8, 484, 8, Color("c49d52"))
	# Twin carved lotus-knob brass finials.
	for kx in [412, 497]:
		_fill(buf, kx - 4, 5, kx + 4, 11, Color("66491e"))
		_fill(buf, kx - 3, 4, kx + 3, 10, Color("b88e44"))
		_fill(buf, kx - 2, 4, kx + 2, 8, Color("e3c578"))
		_fill(buf, kx - 1, 4, kx + 1, 5, Color("faeaad"))


static func _paint_book_shadow(buf: PackedByteArray) -> void:
	for band in [[6, 0.09], [4, 0.14], [2, 0.22], [1, 0.32]]:
		var b: int = band[0]
		var a: float = band[1]
		var col := Color(0.03, 0.02, 0.01, a)
		# Paint only the visible shadow rim outside the book rectangle.
		_fill(buf, BOOK_L - b / 2, BOOK_B + 1, BOOK_R + b, BOOK_B + b, col)
		_fill(buf, BOOK_R + 1, BOOK_T + 2, BOOK_R + b, BOOK_B, col)
		if b >= 2:
			_fill(buf, BOOK_L - b / 2, BOOK_T + 2, BOOK_L - 1, BOOK_B, col)


static func _paint_hardcover_and_brass(buf: PackedByteArray) -> void:
	# Hardcover linen/walnut-cloth board with subtle 2x2 woven cloth crosshatch.
	var c_base := Color("36271d")
	for y in range(BOOK_T, BOOK_B + 1):
		var in_y := y > BOOK_T + 5 and y < BOOK_B - 9
		var row := y * W
		for x in range(BOOK_L, BOOK_R + 1):
			if in_y and x > BOOK_L + 11 and x < BOOK_R - 11:
				continue
			if (x == BOOK_L or x == BOOK_R) and (y == BOOK_T or y == BOOK_B):
				continue
			var weave := 0.016 if ((x + y) & 1) == 0 else -0.016
			var mul := 1.18 if y == BOOK_T else (0.72 if y >= BOOK_B - 2 else 1.0)
			var idx := (row + x) * 4
			buf[idx] = clampi(int((c_base.r + weave) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 1] = clampi(int((c_base.g + weave) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 2] = clampi(int((c_base.b + weave) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 3] = 255

	_fill(buf, SPINE_X - 5, BOOK_T, SPINE_X + 5, BOOK_T + 4, Color("251a12"))
	_fill(buf, SPINE_X - 5, BOOK_B - 4, SPINE_X + 5, BOOK_B, Color("1f150e"))

	# Engraved antique brass corner brackets (隅金具) on all 4 outer hardcover corners.
	for c in [
		[BOOK_L, BOOK_T, 1, 1],
		[BOOK_R, BOOK_T, -1, 1],
		[BOOK_L, BOOK_B, 1, -1],
		[BOOK_R, BOOK_B, -1, -1],
	]:
		var cx: int = c[0]
		var cy: int = c[1]
		var dx: int = c[2]
		var dy: int = c[3]
		for i in range(0, 12):
			for j in range(0, 12):
				if i == 0 and j == 0:
					continue
				if i < 4 or j < 4 or (i + j <= 9):
					var px := cx + i * dx
					var py := cy + j * dy
					var is_edge := (i == 0 or j == 0 or i == 11 or j == 11 or (i >= 4 and j >= 4 and i + j == 9))
					var bcol := Color("7d5c28") if is_edge else Color("c99e48")
					if (i == 1 and j < 10) or (j == 1 and i < 10):
						bcol = Color("f2d888") if (dy > 0 or i == 1) else Color("a87e34")
					_blend(buf, px, py, bcol)
		_blend(buf, cx + 3 * dx, cy + 3 * dy, Color("63451b"))
		_blend(buf, cx + 2 * dx, cy + 2 * dy, Color("faeaad"))


static func _paint_page_block(buf: PackedByteArray) -> void:
	var strata := [
		Color("b9a788"), Color("e2d5b8"), Color("c8b797"),
		Color("ebe0c6"), Color("d2c3a4"), Color("f3ead6"),
	]
	for s in strata.size():
		var sy := BOOK_B - 4 - s
		var col: Color = strata[s]
		for x in range(BOOK_L + 6 + s / 2, BOOK_R - 6 - s / 2 + 1):
			var dist_spine := absf(float(x - SPINE_X))
			var lift := int(roundf((1.0 - dist_spine / 14.0) * 2.0)) if dist_spine < 14.0 else 0
			var jitter := (_hash(x >> 1, sy) - 0.5) * 0.03
			var dm := 1.0 - ((1.0 - dist_spine / 10.0) * 0.22 if dist_spine < 10.0 else 0.0)
			_set_rgb(buf, x, sy - lift, (col.r + jitter) * dm, (col.g + jitter) * dm, (col.b + jitter) * dm)

	for s in strata.size():
		var col: Color = strata[s]
		var lx := BOOK_L + 6 + s
		var rx := BOOK_R - 6 - s
		for y in range(BOOK_T + 5, BOOK_B - 8 + 1):
			var j := (_hash(lx, y >> 2) - 0.5) * 0.035
			_set_rgb(buf, lx, y, col.r + j, col.g + j, col.b + j)
			_set_rgb(buf, rx, y, col.r + j, col.g + j, col.b + j)
	_fill(buf, BOOK_L + 11, BOOK_T + 4, BOOK_R - 11, BOOK_T + 4, Color("d8cab0"))
	_fill(buf, BOOK_L + 12, BOOK_T + 5, BOOK_R - 12, BOOK_T + 5, Color("ebe1cb"))


static func _paint_washi_folios(buf: PackedByteArray) -> void:
	var left_l := BOOK_L + 12
	var right_r := BOOK_R - 12
	var top_y := BOOK_T + 6
	var bot_y := BOOK_B - 10
	var inv_h := 1.0 / float(bot_y - top_y)
	# Precompute horizontal shading multiplier per x (spine crease + crest + edge).
	var x_mul := PackedFloat32Array()
	x_mul.resize(W)
	for x in range(left_l, right_r + 1):
		var on_left := x < SPINE_X
		var dist_spine := absf(float(x - SPINE_X))
		var m := 1.0
		if dist_spine < 18.0:
			var g := pow(1.0 - dist_spine / 18.0, 2.2)
			m -= g * (0.28 if on_left else 0.24)
		elif dist_spine < 36.0:
			m += sin((dist_spine - 18.0) / 18.0 * PI) * 0.018
		if x == left_l or x == right_r:
			m *= 0.93
		x_mul[x] = m

	var l0 := Color("f3ead7")
	var l1 := Color("ece1c9")
	var r0 := Color("faf4e6")
	var r1 := Color("f2e9d5")

	for y in range(top_y, bot_y + 1):
		var ty := float(y - top_y) * inv_h * 0.65
		var laid := sin(float(y) * 1.55) * 0.008
		var y_mul := 1.06 if y == top_y else (0.92 if y >= bot_y - 1 else 1.0)
		var lr := lerpf(l0.r, l1.r, ty)
		var lg := lerpf(l0.g, l1.g, ty)
		var lb := lerpf(l0.b, l1.b, ty)
		var rr := lerpf(r0.r, r1.r, ty)
		var rg := lerpf(r0.g, r1.g, ty)
		var rb := lerpf(r0.b, r1.b, ty)
		var row := y * W
		for x in range(left_l, right_r + 1):
			var on_left := x < SPINE_X
			var fine := (_hash(x, y) - 0.5) * 0.022
			var pulp := (_hash(x >> 2, y >> 2) - 0.5) * 0.016
			var delta := laid + fine + pulp
			var mul := x_mul[x] * y_mul
			if _hash(x + 31, y * 7) > 0.992:
				mul *= 0.935
			var idx := (row + x) * 4
			if on_left:
				buf[idx] = clampi(int((lr + delta) * mul * 255.0 + 0.5), 0, 255)
				buf[idx + 1] = clampi(int((lg + delta) * mul * 255.0 + 0.5), 0, 255)
				buf[idx + 2] = clampi(int((lb + delta) * mul * 255.0 + 0.5), 0, 255)
			else:
				buf[idx] = clampi(int((rr + delta) * mul * 255.0 + 0.5), 0, 255)
				buf[idx + 1] = clampi(int((rg + delta) * mul * 255.0 + 0.5), 0, 255)
				buf[idx + 2] = clampi(int((rb + delta) * mul * 255.0 + 0.5), 0, 255)
			buf[idx + 3] = 255


static func _paint_spine_binding_and_ribbon(buf: PackedByteArray) -> void:
	var top_y := BOOK_T + 6
	var bot_y := BOOK_B - 10
	for y in range(top_y, bot_y + 1):
		_blend(buf, SPINE_X - 1, y, Color(0.14, 0.09, 0.05, 0.22))
		_blend(buf, SPINE_X, y, Color(0.10, 0.06, 0.03, 0.42))
		_blend(buf, SPINE_X + 1, y, Color(0.14, 0.09, 0.05, 0.18))

	for sy in [58, 128, 200, 272]:
		for dy in range(-5, 6):
			_blend(buf, SPINE_X, sy + dy, Color("d4bc92"))
			_blend(buf, SPINE_X - 1, sy + dy, Color(0.14, 0.09, 0.05, 0.35))
		_blend(buf, SPINE_X, sy - 6, Color("3c2818"))
		_blend(buf, SPINE_X, sy + 6, Color("3c2818"))

	_fill(buf, SPINE_X - 2, BOOK_T + 2, SPINE_X + 2, BOOK_T + 14, Color("8d3428"))
	_fill(buf, SPINE_X - 1, BOOK_T + 2, SPINE_X + 1, BOOK_T + 13, Color("a84334"))
	_fill(buf, SPINE_X, BOOK_T + 3, SPINE_X, BOOK_T + 12, Color("d4a45a"))
	for dy in range(0, 21):
		var ry := bot_y + 2 + dy
		var drift := int(roundf(sin(float(dy) * 0.22) * 2.2 + float(dy) * 0.18))
		var rx := SPINE_X + drift
		_blend(buf, rx + 3, ry + 1, Color(0.03, 0.02, 0.01, 0.38))
		_blend(buf, rx + 4, ry + 1, Color(0.03, 0.02, 0.01, 0.22))
		for dx in range(-2, 3):
			if dy >= 17 and abs(dx) <= (dy - 17):
				continue
			var rcol := Color("843024") if abs(dx) == 2 else Color("a54031")
			if dx == 0 and dy < 16:
				rcol = Color("cfa054")
			_blend(buf, rx + dx, ry, rcol)


static func _paint_right_folio_ruling_and_seal(buf: PackedByteArray) -> void:
	var ink_rule := Color(0.36, 0.27, 0.18, 0.085)
	var ink_sub := Color(0.36, 0.27, 0.18, 0.04)
	var rl := SPINE_X + 12
	var rr := BOOK_R - 20
	var rt := BOOK_T + 14
	var rb := BOOK_B - 18
	_fill(buf, rl, rt, rr, rt, ink_rule)
	_fill(buf, rl, rb, rr, rb, ink_rule)
	_fill(buf, rl, rt, rl, rb, ink_rule)
	_fill(buf, rr, rt, rr, rb, ink_rule)
	_fill(buf, rl + 2, rt + 2, rr - 2, rt + 2, ink_sub)
	_fill(buf, rl + 2, rb - 2, rr - 2, rb - 2, ink_sub)

	var ll := BOOK_L + 20
	var lr := SPINE_X - 10
	_fill(buf, ll, rt, lr, rt, ink_rule)
	_fill(buf, ll, rb, lr, rb, ink_rule)
	_fill(buf, ll, rt, ll, rb, ink_rule)
	_fill(buf, lr, rt, lr, rb, ink_rule)

	var seal_rows := [
		"################",
		"#..............#",
		"#.####..######.#",
		"#.#..#....#....#",
		"#.#..#..#####..#",
		"#.####..#...#..#",
		"#.#..#..#.###..#",
		"#.#..#..#.#....#",
		"#.##.#..#.####.#",
		"#.#..#..#.#..#.#",
		"#.#..#.##.#..#.#",
		"#.#..#..#.##.#.#",
		"#.##.#..#..###.#",
		"#.#..#.##...##.#",
		"#..............#",
		"################",
	]
	var sx0 := rr - 21
	var sy0 := rb - 21
	for row_i in seal_rows.size():
		var row_str: String = seal_rows[row_i]
		for col_i in row_str.length():
			if row_str[col_i] == "#":
				var ink_var := _hash(sx0 + col_i, sy0 + row_i)
				if ink_var > 0.08:
					var alpha := 0.23 + ink_var * 0.14
					_blend(buf, sx0 + col_i, sy0 + row_i, Color(0.66, 0.22, 0.16, alpha))


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cached_texture = null
