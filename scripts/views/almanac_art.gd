extends RefCounted
## Procedural pixel-art & material textures for the skeuomorphic Almanac (历书).
## All pixel illustrations render at integer scale with TEXTURE_FILTER_NEAREST so they
## harmonize with the camp veranda courtyard and avoid crude flat vector clip-art.

const Calendar = preload("res://scripts/views/camp_calendar.gd")
const SEASON_VIGNETTE_CACHE := {}
static var _cache: Dictionary = {}


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a <= 0.0:
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, col)
		return
	var dst := img.get_pixel(x, y)
	var out_a := col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.0001:
		return
	var rgb := (Color(col.r, col.g, col.b) * col.a + Color(dst.r, dst.g, dst.b) * dst.a * (1.0 - col.a)) / out_a
	img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, out_a))


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			_px(img, x, y, col)


static func _disc(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0 := floori(cx - r)
	var x1 := ceili(cx + r)
	var y0 := floori(cy - r)
	var y1 := ceili(cy + r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
			if d <= r:
				_px(img, x, y, col)


static func _hash2(x: int, y: int, seed_val: int) -> float:
	var h := posmod(hash(Vector3i(x, y, seed_val)), 10000)
	return float(h) / 10000.0


## 1. Layered pixel ukiyo-e veranda panorama (280 x 56 logical pixels -> 4x crisp on 1120px).
## Quantizes dark/dusk/mist so cache stays compact while adapting smoothly to seasons & time of day.
static func hero_panorama_texture(season: int, dark: float, dusk: float, mist: float) -> ImageTexture:
	var s := clampi(season, 0, 3)
	var dq := clampi(roundi(dark * 8.0), 0, 8)
	var tq := clampi(roundi(dusk * 6.0), 0, 6)
	var mq := clampi(roundi(mist * 4.0), 0, 4)
	var key := "hero_%d_%d_%d_%d" % [s, dq, tq, mq]
	if _cache.has(key):
		return _cache[key]

	var W := 280
	var H := 56
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var dk := float(dq) / 8.0
	var ds := float(tq) / 6.0
	var ms := float(mq) / 4.0

	# Season-tuned atmospheric mountain palettes (transparent top blends over live camp_sky shader).
	var far_base: Color = [Color("6b8584"), Color("5a7d79"), Color("827160"), Color("687f91")][s]
	var mid_base: Color = [Color("4f6965"), Color("3e6059"), Color("665446"), Color("485c6c")][s]
	var near_base: Color = [Color("314039"), Color("283c34"), Color("45362c"), Color("2c3742")][s]

	var far_col := far_base.lerp(Color("1c2635"), dk * 0.72).lerp(Color("875c50"), ds * 0.50)
	var mid_col := mid_base.lerp(Color("151d2a"), dk * 0.76).lerp(Color("68453d"), ds * 0.44)
	var near_col := near_base.lerp(Color("0f151f"), dk * 0.80).lerp(Color("452d29"), ds * 0.36)
	far_col.a = lerpf(0.66, 0.34, ms)
	mid_col.a = lerpf(0.84, 0.56, ms)
	near_col.a = 0.96

	# Layer 1: Iconic Mt. Fuji silhouette with Hokusai western sunlit / eastern shaded face (centered near x = 214).
	var fuji_cx := 214.0
	var fuji_top := 11.0
	for x in range(158, 272):
		var dx := absf(float(x) - fuji_cx)
		var u := clampf(dx / 56.0, 0.0, 1.0)
		var slope_y := fuji_top + pow(u, 1.48) * 35.0
		if dx < 4.5:
			slope_y = fuji_top + 0.5
		var iy0 := clampi(floori(slope_y), 0, H - 1)
		var fuji_col := far_col.lerp(Color("6d8299").lerp(Color("1e2839"), dk * 0.75), 0.42)
		if float(x) > fuji_cx + 2.0:
			fuji_col = fuji_col.darkened(0.11) # Subtle eastern slope shadow
		elif float(x) < fuji_cx - 2.0:
			fuji_col = fuji_col.lightened(0.05)
		fuji_col.a = lerpf(0.78, 0.42, ms)
		var snow_base: float = [25.0, 17.5, 22.0, 30.0][s]
		var snow_limit := snow_base + sin(float(x) * 0.72) * 1.9
		for y in range(iy0, H):
			var c := fuji_col
			if float(y) < snow_limit:
				var snow_col := Color("f7f3e8").lerp(Color("9aa8bc"), dk * 0.65).lerp(Color("f5d2b3"), ds * 0.48)
				if float(x) > fuji_cx + 3.0:
					snow_col = snow_col.darkened(0.08)
				snow_col.a = lerpf(0.90, 0.48, ms)
				if float(y) > snow_limit - 2.4 and ((x + y) % 2 == 0):
					c = fuji_col.lerp(snow_col, 0.45)
				else:
					c = snow_col
			elif y > H - 13:
				c.a *= lerpf(1.0, 0.40, float(y - (H - 13)) / 13.0)
			_px(img, x, y, c)

	# Delicate layered horizontal ukiyo-e cloud/mist ribbons drifting across Fuji's flank & left sky.
	var cloud_col := Color("f4eee0").lerp(Color("45536a"), dk * 0.78).lerp(Color("ebb894"), ds * 0.52)
	cloud_col.a = lerpf(0.28, 0.44, ms) * (1.0 - dk * 0.45)
	for ribbon in [[186, 26, 38], [226, 31, 30], [18, 22, 28], [52, 26, 22]]:
		var rx0: int = int(ribbon[0])
		var ry0: int = int(ribbon[1])
		var rw: int = int(ribbon[2])
		for dx_c in range(rw):
			var fade := sin(PI * float(dx_c) / float(maxi(1, rw - 1)))
			var rc := cloud_col
			rc.a *= fade
			_px(img, rx0 + dx_c, ry0, rc)
			if fade > 0.45:
				_px(img, rx0 + dx_c, ry0 + 1, Color(rc.r, rc.g, rc.b, rc.a * 0.65))

	# Layer 2: Distant misty mountain ranges (left & far right).
	for x in W:
		var h_far := 30.0 \
			- sin(float(x) * 0.036 + 0.6) * 7.5 \
			- sin(float(x) * 0.082 + 2.1) * 3.2 \
			- cos(float(x) * 0.019) * 4.0
		# Dip gently in center to frame the hanging lacquer plaque cleanly.
		var center_dip := exp(-pow((float(x) - 140.0) / 52.0, 2.0)) * 9.0
		var y_top := clampi(roundi(h_far + center_dip), 16, H - 4)
		for y in range(y_top, H):
			var c := far_col
			if y == y_top:
				c = c.lightened(0.08)
			elif y > H - 10:
				# Soft valley mist band at base of distant hills.
				c = c.lerp(Color(0.88, 0.87, 0.84, c.a * 0.55), (1.0 - dk * 0.7) * 0.32)
			_px(img, x, y, c)

	# Layer 3: Midground wooded hills with pixel pine ridge crowns.
	for x in W:
		var h_mid := 38.0 \
			- sin(float(x) * 0.048 + 1.8) * 5.2 \
			- cos(float(x) * 0.11) * 2.2
		var center_dip := exp(-pow((float(x) - 140.0) / 68.0, 2.0)) * 7.5
		var y_top := clampi(roundi(h_mid + center_dip), 24, H - 3)
		for y in range(y_top, H):
			var c := mid_col
			if y <= y_top + 1 and _hash2(x, y, 17) > 0.55:
				c = mid_col.darkened(0.10)
			_px(img, x, y, c)
		# Tiny organic pine silhouettes crowning ridges outside the plaque zone.
		if (x < 84 or x > 196) and x % 5 == 0 and _hash2(x, 3, 41) > 0.35:
			var tree_h := 3 + int(_hash2(x, 7, 41) * 3.5)
			for ty in range(tree_h):
				var half_w := maxi(0, (ty + 1) / 2)
				for tx in range(x - half_w, x + half_w + 1):
					_px(img, tx, y_top - tree_h + ty, mid_col.darkened(0.08))

	# Layer 4: Foreground veranda hillside & seasonal accents.
	var ridge_y: PackedInt32Array = PackedInt32Array()
	ridge_y.resize(W)
	for x in W:
		var h_near := 46.0 \
			- sin(float(x) * 0.032 + 0.4) * 3.8 \
			- cos(float(x) * 0.095) * 1.4
		var dip := exp(-pow((float(x) - 140.0) / 74.0, 2.0)) * 5.2
		var yt := clampi(roundi(h_near + dip), 34, H - 2)
		ridge_y[x] = yt
		for y in range(yt, H):
			var c := near_col
			if y == yt:
				c = near_col.lightened(0.06)
			elif y > yt + 4 and _hash2(x, y, 88) > 0.78:
				c = near_col.darkened(0.12)
			_px(img, x, y, c)

	# Pixel Vermilion Torii Gate on left hill (x = 34) + tiny glowing stone lantern!
	var torii_x := 36
	var torii_y := ridge_y[torii_x]
	var torii_col := Color("8d392b").lerp(Color("2c1718"), dk * 0.68).lerp(Color("9e4b36"), ds * 0.32)
	var torii_hi := Color("b6533e").lerp(Color("452422"), dk * 0.68)
	# Twin pillars
	_fill_rect(img, torii_x - 5, torii_y - 10, 2, 11, torii_col)
	_fill_rect(img, torii_x + 4, torii_y - 10, 2, 11, torii_col)
	# Lower tie-beam (nuki) + center tablet (gakuzuka)
	_fill_rect(img, torii_x - 7, torii_y - 8, 15, 1, torii_col)
	_fill_rect(img, torii_x, torii_y - 10, 1, 2, Color("261d18"))
	# Curved top lintel (kasagi) with dark cap
	_fill_rect(img, torii_x - 8, torii_y - 11, 17, 2, torii_hi)
	_px(img, torii_x - 9, torii_y - 12, Color("28211d"))
	_px(img, torii_x + 9, torii_y - 12, Color("28211d"))
	_fill_rect(img, torii_x - 8, torii_y - 12, 17, 1, Color("28211d"))
	# Small stone lantern next to torii with warm glowing pixel flame at dusk/night!
	var ltx := torii_x + 12
	var lty := ridge_y[ltx]
	_fill_rect(img, ltx, lty - 4, 2, 5, near_col.lightened(0.08))
	_fill_rect(img, ltx - 1, lty - 5, 4, 1, near_col.lightened(0.14))
	if dk > 0.25 or ds > 0.25:
		var glow := maxf(dk, ds)
		_px(img, ltx, lty - 3, Color(1.0, 0.85, 0.45, 0.95 * glow))
		_px(img, ltx + 1, lty - 3, Color(1.0, 0.72, 0.30, 0.85 * glow))
		_disc(img, float(ltx) + 0.5, float(lty) - 3.0, 3.0, Color(1.0, 0.72, 0.30, 0.16 * glow))

	# Pixel Thatched Mountain Tea Pavilion on right hill (x = 242) with warm evening window!
	var pav_x := 242
	var pav_y := ridge_y[pav_x]
	var roof_col := Color("43372c").lerp(Color("19171b"), dk * 0.72)
	var wall_col := Color("625646").lerp(Color("1e212a"), dk * 0.74)
	_fill_rect(img, pav_x - 6, pav_y - 5, 13, 6, wall_col)
	# Layered gable thatch roof
	_fill_rect(img, pav_x - 9, pav_y - 7, 19, 2, roof_col)
	_fill_rect(img, pav_x - 7, pav_y - 9, 15, 2, roof_col.lightened(0.06))
	_fill_rect(img, pav_x - 4, pav_y - 10, 9, 1, roof_col.lightened(0.12))
	if s == 3:
		# Crisp winter snow crest on pavilion roof!
		_fill_rect(img, pav_x - 7, pav_y - 9, 15, 1, Color("ece9e0").lerp(Color("8f9db3"), dk * 0.6))
		_fill_rect(img, pav_x - 4, pav_y - 10, 9, 1, Color("f6f4ee").lerp(Color("9aa9c0"), dk * 0.6))
	if dk > 0.22 or ds > 0.22:
		var glow := clampf(maxf(dk, ds) * 1.1, 0.0, 1.0)
		_fill_rect(img, pav_x - 2, pav_y - 3, 5, 2, Color(1.0, 0.80, 0.38, 0.92 * glow))
		_disc(img, float(pav_x), float(pav_y) - 2.0, 4.5, Color(1.0, 0.72, 0.30, 0.14 * glow))

	# Organic hand-placed seasonal trees (slender trunk + stippled sakura / crimson maple / winter pine) along outer hills.
	if s == 0:
		var bark := Color("3b2c25").lerp(Color("161318"), dk * 0.72)
		var bl_lo := Color("c47d8d").lerp(Color("3f2e3b"), dk * 0.68)
		var bl_hi := Color("ebd0d6").lerp(Color("665063"), dk * 0.68)
		for sx in [16, 62, 262]:
			var sy := ridge_y[sx]
			_fill_rect(img, sx, sy - 5, 1, 6, bark)
			_px(img, sx - 1, sy - 4, bark)
			_px(img, sx + 1, sy - 5, bark)
			for p in [Vector2i(-3, -6), Vector2i(-2, -7), Vector2i(-1, -7), Vector2i(0, -8), Vector2i(1, -7), Vector2i(2, -7), Vector2i(3, -6), Vector2i(-2, -5), Vector2i(0, -6), Vector2i(2, -5)]:
				_px(img, sx + p.x, sy + p.y, bl_hi if (p.y <= -7 or (p.x + p.y) % 2 == 0) else bl_lo)
	elif s == 2:
		var bark := Color("3a2920").lerp(Color("161214"), dk * 0.72)
		var mp_lo := Color("9a3d24").lerp(Color("341916"), dk * 0.68)
		var mp_hi := Color("d16e34").lerp(Color("52281c"), dk * 0.68)
		for sx in [17, 60, 261]:
			var sy := ridge_y[sx]
			_fill_rect(img, sx, sy - 5, 1, 6, bark)
			for p in [Vector2i(-3, -6), Vector2i(-2, -7), Vector2i(-1, -8), Vector2i(0, -7), Vector2i(1, -8), Vector2i(2, -7), Vector2i(3, -6), Vector2i(-1, -5), Vector2i(1, -5)]:
				_px(img, sx + p.x, sy + p.y, mp_hi if p.y <= -7 else mp_lo)

	# Framed dark cedar veranda window (top eave beam + left/right outer posts + bottom windowsill ledge).
	var eave_dark := Color("241b14").lerp(Color("100e12"), dk * 0.55)
	var eave_mid := Color("3a2c20").lerp(Color("1b181e"), dk * 0.55)
	_fill_rect(img, 0, 0, W, 3, eave_dark)
	_fill_rect(img, 0, 3, W, 1, eave_mid)
	_fill_rect(img, 0, 4, W, 1, Color(0.06, 0.04, 0.03, 0.30))
	_fill_rect(img, 0, 5, W, 1, Color(0.06, 0.04, 0.03, 0.14))
	# Outer veranda cedar window jambs
	_fill_rect(img, 0, 0, 2, H, eave_dark)
	_fill_rect(img, 2, 4, 1, H - 5, Color(0.08, 0.06, 0.04, 0.32))
	_fill_rect(img, W - 2, 0, 2, H, eave_dark)
	_fill_rect(img, W - 3, 4, 1, H - 5, Color(0.08, 0.06, 0.04, 0.32))
	# Bottom wooden veranda sill separating the sky window from the walnut study desk
	_fill_rect(img, 0, H - 2, W, 2, eave_dark)
	_fill_rect(img, 2, H - 2, W - 4, 1, eave_mid)

	var tex := ImageTexture.create_from_image(img)
	if _cache.size() > 64:
		_cache.clear()
	_cache[key] = tex
	return tex


## 2. Weathered antique brass book corner-cap texture (24 x 24) with floral bevel & brass rivets.
static func brass_corner_texture() -> ImageTexture:
	if _cache.has("brass_corner"):
		return _cache["brass_corner"]
	var S := 24
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in S:
		for x in S:
			var diag := x + y
			if diag > 21:
				continue
			# Classic curved notched L-bracket shape (角金物)
			if x > 7 and y > 7 and diag > 17:
				continue
			var edge_dist := mini(mini(x, y), 21 - diag)
			var grad := clampf(1.0 - float(diag) / 24.0, 0.0, 1.0)
			var base := Color("947034").lerp(Color("d9b870"), grad * 0.72)
			if x == 0 or y == 0:
				base = Color("f0d89a")
			elif diag == 21 or (x > 7 and y > 7 and diag == 17):
				base = Color("58401b")
			elif edge_dist == 1:
				base = base.lightened(0.12)
			# Subtle engraved floral inner groove
			if (x == 3 and y >= 3 and y <= 14) or (y == 3 and x >= 3 and x <= 14):
				base = base.darkened(0.18)
			_px(img, x, y, base)
	# Embossed brass rivets with specular catchlight
	for rv in [Vector2i(5, 5), Vector2i(14, 5), Vector2i(5, 14)]:
		_disc(img, float(rv.x) + 0.5, float(rv.y) + 0.5, 1.6, Color("563e19"))
		_disc(img, float(rv.x), float(rv.y), 1.2, Color("e6c880"))
		_px(img, rv.x, rv.y, Color("fff0c4"))
	var tex := ImageTexture.create_from_image(img)
	_cache["brass_corner"] = tex
	return tex


## 3. Museum-grade carved cinnabar stone ink-stamp texture (112 x 84) for Today's cell on ruled washi paper.
static func hanko_today_texture() -> ImageTexture:
	if _cache.has("hanko_today"):
		return _cache["hanko_today"]
	var W := 112
	var H := 84
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in H:
		for x in W:
			var dx := minf(float(x), float(W - 1 - x))
			var dy := minf(float(y), float(H - 1 - y))
			if dx + dy < 4.2:
				continue
			var n1 := _hash2(x, y, 307)
			var n2 := _hash2(x / 3, y / 2, 521)
			var fiber := _hash2(x / 6, y, 733)
			var outer_edge := dx < 1.5 or dy < 1.5
			# Authentic weathered carved inner seal groove (朱印内刻纹) broken naturally by ink bleed.
			var inner_groove := ((x == 4 or x == W - 5) and (y >= 4 and y <= H - 5)) or ((y == 4 or y == H - 5) and (x >= 4 and x <= W - 5))
			var ink_alpha := 0.94
			if outer_edge:
				ink_alpha = 0.72 + n1 * 0.22
			elif inner_groove:
				ink_alpha = 0.24 if n2 > 0.22 else 0.70 # Carved white relief groove with organic ink bridges
			else:
				# Gentle kozo paper fiber absorption (no polka dots!)
				ink_alpha = 0.92 - (0.08 if fiber > 0.88 and n1 > 0.60 else 0.0)
			# Rich mineral vermilion with subtle pooling near stamp perimeter
			var edge_pool := 1.0 - clampf(minf(dx, dy) / 14.0, 0.0, 1.0)
			var base := Color("a53d2d").lerp(Color("862c20"), float(y) / float(H) * 0.36 + edge_pool * 0.22 + (n2 - 0.5) * 0.08)
			if y == 1 and dx > 4.0:
				base = base.lightened(0.06)
			base.a = ink_alpha
			_px(img, x, y, base)
	var tex := ImageTexture.create_from_image(img)
	_cache["hanko_today"] = tex
	return tex


## 4. Carved square cinnabar season seal texture (20 x 20) for the Hero lacquer plaque.
static func plaque_seal_texture() -> ImageTexture:
	if _cache.has("plaque_seal"):
		return _cache["plaque_seal"]
	var S := 20
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in S:
		for x in S:
			if (x == 0 or x == S - 1) and (y == 0 or y == S - 1):
				continue
			var n := _hash2(x, y, 613)
			var edge := x == 0 or y == 0 or x == S - 1 or y == S - 1
			var inner_frame := (x == 2 or x == S - 3) and (y >= 2 and y <= S - 3) or (y == 2 or y == S - 3) and (x >= 2 and x <= S - 3)
			var col := Color("a83e2d").lerp(Color("8b2f22"), float(y) / float(S) * 0.4 + n * 0.14)
			if edge:
				col = col.darkened(0.15)
				col.a = 0.85 if n > 0.25 else 0.58
			elif inner_frame:
				col = Color("ebd5b3")
				col.a = 0.28
			elif n > 0.93:
				col.a = 0.72
			_px(img, x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache["plaque_seal"] = tex
	return tex


## 5. Delicate Edo pixel woodblock seasonal vignette (96 x 54, rendered at 2x = 192 x 108) for quiet empty DaySheet pages.
## Includes subtle sumi-ink brushwork, seasonal mineral pigments, and a tiny 4x4 cinnabar rakkan artist stamp (落款).
static func season_vignette_texture(season: int) -> ImageTexture:
	var s := clampi(season, 0, 3)
	var key := "vignette_%d" % s
	if _cache.has(key):
		return _cache[key]
	var W := 96
	var H := 54
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var ink := Color("524436")
	ink.a = 0.54
	var ink_soft := Color("766756")
	ink_soft.a = 0.30
	var wash := Color("8b7d68")
	wash.a = 0.12

	if s == 0:
		# Spring: Graceful weeping sakura branch (枝垂桜) with blush double-blossom clusters & drifting petals.
		var blossom_a := Color("cf7888")
		blossom_a.a = 0.72
		var blossom_b := Color("f0d4d8")
		blossom_b.a = 0.80
		var stamen := Color("a23e50")
		stamen.a = 0.68
		var bud := Color("627d58")
		bud.a = 0.48
		# Soft distant spring mist hill wash
		for x in range(14, 82):
			var my := roundi(42.0 - sin(float(x - 14) / 68.0 * PI) * 8.0)
			for y in range(my, 45):
				_px(img, x, y, wash)
		# Tapered curved bough
		for x in range(10, 78):
			var u := float(x - 10) / 68.0
			var y := roundi(14.0 + sin(u * PI * 0.88) * 11.0 + u * 6.0)
			_px(img, x, y, ink)
			if x < 44:
				_px(img, x, y + 1, ink_soft)
			if x < 24:
				_px(img, x, y - 1, ink_soft)
		# Delicate side twigs
		for i in range(16):
			_px(img, 28 + i, 23 - i / 2, ink_soft)
			_px(img, 50 + i / 2, 26 + i / 2, ink_soft)
		# Layered 5-petal sakura clusters
		for bp in [Vector2i(22, 18), Vector2i(34, 16), Vector2i(42, 13), Vector2i(46, 25), Vector2i(58, 28), Vector2i(68, 23), Vector2i(36, 24)]:
			_px(img, bp.x, bp.y - 2, blossom_b)
			_px(img, bp.x, bp.y - 1, blossom_a)
			_px(img, bp.x, bp.y + 1, blossom_a)
			_px(img, bp.x - 1, bp.y, blossom_b)
			_px(img, bp.x + 1, bp.y, blossom_b)
			_px(img, bp.x - 1, bp.y - 1, blossom_a)
			_px(img, bp.x + 1, bp.y + 1, blossom_b)
			_px(img, bp.x, bp.y, stamen)
		_px(img, 26, 21, bud)
		_px(img, 52, 24, bud)
		for pt in [Vector2i(26, 36), Vector2i(48, 40), Vector2i(66, 37), Vector2i(74, 30), Vector2i(38, 33)]:
			_px(img, pt.x, pt.y, blossom_a)
			_px(img, pt.x + 1, pt.y + 1, blossom_b)
	elif s == 1:
		# Summer: Hanging Edo glass wind-chime (風鈴) with bamboo leaves & fluttering tanzaku paper strip.
		var glass := Color("4f8494")
		glass.a = 0.56
		var glass_rim := Color("3b6a79")
		glass_rim.a = 0.62
		var glass_hi := Color("e4f6f7")
		glass_hi.a = 0.76
		var tanzaku := Color("b44e3c")
		tanzaku.a = 0.58
		var leaf := Color("47704f")
		leaf.a = 0.62
		# Eave twig & hanging twine
		_fill_rect(img, 20, 8, 56, 1, ink_soft)
		_fill_rect(img, 48, 8, 1, 6, ink)
		# Glass bell dome + translucent lip
		_disc(img, 48.5, 19.0, 6.2, glass)
		_fill_rect(img, 43, 23, 11, 2, glass_rim)
		_fill_rect(img, 45, 16, 2, 2, glass_hi)
		_px(img, 44, 18, glass_hi)
		# Clapper & waving tanzaku paper strip with whisper brush strokes
		_fill_rect(img, 48, 25, 1, 4, ink)
		for y in range(29, 46):
			var sway := roundi(sin(float(y - 29) * 0.30) * 2.2)
			_fill_rect(img, 46 + sway, y, 5, 1, tanzaku)
			if y in [32, 35, 38, 41]:
				_px(img, 48 + sway, y, Color(0.98, 0.94, 0.86, 0.55))
		# Bamboo leaf spray on left
		for i in range(12):
			_px(img, 32 - i, 10 + i / 2, leaf)
			_px(img, 33 - i, 11 + i / 2, leaf)
			_px(img, 29 - i / 2, 12 + i, leaf)
	elif s == 2:
		# Autumn: Golden crescent moon & drifting Japanese crimson/ochre maple leaves (紅葉).
		var moon := Color("c9a152")
		moon.a = 0.62
		var maple_a := Color("b2472b")
		maple_a.a = 0.70
		var maple_b := Color("d48538")
		maple_b.a = 0.68
		for y in range(6, 26):
			for x in range(60, 82):
				var d1 := Vector2(float(x) - 70.0, float(y) - 15.0).length()
				var d2 := Vector2(float(x) - 66.5, float(y) - 13.5).length()
				if d1 <= 7.8 and d2 >= 6.4:
					_px(img, x, y, moon)
		for x in range(12, 56):
			var y := roundi(32.0 - float(x - 12) * 0.34 + sin(float(x) * 0.14) * 1.8)
			_px(img, x, y, ink)
			if x < 34:
				_px(img, x, y + 1, ink_soft)
		for mp in [[22, 27, maple_a], [36, 21, maple_b], [49, 28, maple_a], [63, 37, maple_b], [40, 38, maple_a]]:
			var mx := int(mp[0])
			var my := int(mp[1])
			var mc: Color = mp[2]
			_px(img, mx, my - 2, mc)
			_px(img, mx - 2, my - 1, mc)
			_px(img, mx + 2, my - 1, mc)
			_fill_rect(img, mx - 1, my - 1, 3, 2, mc)
			_px(img, mx - 1, my + 1, mc)
			_px(img, mx + 1, my + 1, mc)
			_px(img, mx, my + 2, ink_soft)
	else:
		# Winter: Misty sumi mountain wash behind gnarled snow-laden pine (雪松) & crystalline flakes.
		var pine := Color("385652")
		pine.a = 0.68
		var snow := Color("8aa2b6")
		snow.a = 0.54
		var snow_hi := Color("fbfcfd")
		snow_hi.a = 0.86
		# Soft distant winter peak wash
		for x in range(20, 78):
			var d := absf(float(x) - 52.0) / 28.0
			var my := roundi(20.0 + d * d * 22.0)
			for y in range(my, 44):
				_px(img, x, y, wash)
		# Gnarled pine limb
		for x in range(14, 76):
			var y := roundi(31.0 - sin(float(x - 14) * 0.068) * 6.5)
			_px(img, x, y, ink)
			if x < 42:
				_px(img, x, y + 1, ink_soft)
		# Lush pine needle clusters + resting snow pillows
		for cx in [26, 46, 65]:
			var cy := roundi(30.0 - sin(float(cx - 14) * 0.068) * 6.5)
			for i in range(-7, 8):
				_px(img, cx + i, cy - 2 + absi(i) / 3, pine)
				_px(img, cx + i, cy - 1 + absi(i) / 4, pine)
				if absi(i) <= 5:
					_px(img, cx + i, cy, pine)
			_fill_rect(img, cx - 5, cy - 3, 11, 1, snow)
			_fill_rect(img, cx - 4, cy - 4, 9, 1, snow_hi)
		# Drifting winter snow crystals
		for fp in [Vector2i(18, 12), Vector2i(38, 10), Vector2i(72, 13), Vector2i(58, 41), Vector2i(28, 40)]:
			_px(img, fp.x, fp.y, snow_hi)
			_px(img, fp.x - 1, fp.y, snow)
			_px(img, fp.x + 1, fp.y, snow)
			_px(img, fp.x, fp.y - 1, snow)
			_px(img, fp.x, fp.y + 1, snow)

	# Discreet 4x4 cinnabar artist signature seal (落款) tucked into lower-right corner
	var rakkan := Color("a83c2b")
	rakkan.a = 0.62
	_fill_rect(img, W - 9, H - 9, 4, 4, rakkan)
	_px(img, W - 8, H - 8, Color(0.98, 0.94, 0.86, 0.65))
	_px(img, W - 7, H - 7, Color(0.98, 0.94, 0.86, 0.65))

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

## 6. Crisp pixel-art lunar phase glyph (10..16 px, TEXTURE_FILTER_NEAREST) using exact 3D spherical terminator.
static func moon_phase_icon_texture(phase: float, size_px := 14, on_dark := false) -> ImageTexture:
	var s := clampi(size_px, 8, 24)
	var pq := posmod(roundi(fposmod(phase, 1.0) * 30.0), 30)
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
					_px(img, x, y, lit_hi if on_dark else lit_edge)
				else:
					_px(img, x, y, lit_hi if lit > 0.52 else lit_mid)
			else:
				_px(img, x, y, dark_rim if is_rim else dark_fill)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 7. Miniature 12x12 carved cinnabar hanko seal glyph for the Almanac footer chronicle toggle.
static func mini_seal_icon_texture() -> ImageTexture:
	var key := "mini_seal_12"
	if _cache.has(key):
		return _cache[key]
	var s := 12
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cinnabar := Color("a33b2a")
	var cinnabar_hi := Color("c45440")
	var paper := Color("f8f1e2")
	for y in range(1, s - 1):
		for x in range(1, s - 1):
			if (x == 1 or x == s - 2) and (y == 1 or y == s - 2):
				continue
			var n := _hash2(x, y, 711)
			if n < 0.08:
				continue
			_px(img, x, y, cinnabar_hi if (y == 1 or x == 1) else cinnabar)
	# Minimal carved white-in-red seal strokes ( stylized 印 / 象 )
	for pt in [
		Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(7, 3), Vector2i(8, 3),
		Vector2i(3, 4), Vector2i(5, 4), Vector2i(7, 4),
		Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(7, 5), Vector2i(8, 5),
		Vector2i(3, 6), Vector2i(7, 6), Vector2i(8, 6),
		Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7), Vector2i(8, 7),
		Vector2i(3, 8), Vector2i(5, 8), Vector2i(7, 8), Vector2i(8, 8),
	]:
		_px(img, pt.x, pt.y, paper)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 8. Hand-crafted 24x24 pixel woodblock / Goshuin (御朱印) phenomenon stamps for 天象风物志!
## - collected = true: weathered cinnabar/mineral woodblock seal impression on textured washi
## - collected = false: quiet blind-debossed sunken silhouette impression (recessed ink shadow + subtle paper catch-light)
static func phenomenon_stamp_texture(phenom_id: String, collected: bool) -> ImageTexture:
	var key := "stamp_%s_%d" % [phenom_id, 1 if collected else 0]
	if _cache.has(key):
		return _cache[key]

	var W := 24
	var H := 24
	var mask := Image.create(W, H, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 0))

	# Distinct mineral/woodblock pigment accents for each of the 12 celestial wonders
	var c_ink := Color("3b2f26")
	var c_seal := Color("a23c2c")
	var c_gold := Color("c99236")
	var c_gold_hi := Color("f2d784")
	var c_teal := Color("3b6d7c")
	var c_pine := Color("3f654a")
	var c_ice := Color("639bb2")
	var c_ice_hi := Color("d6edf5")
	var c_plum := Color("8b4252")
	var c_paper := Color("f8f1e1")

	# 1. Carved octagonal woodblock stamp border (organic hand-cut notches)
	var border_col := c_seal if phenom_id in ["rainbow", "blood_moon", "sunshower", "full_moon"] else (c_teal if phenom_id in ["hoarfrost", "first_snow", "sleet", "meteors"] else c_pine)
	for i in range(2, W - 2):
		if _hash2(i, 1, 301) > 0.14:
			_px(mask, i, 1, border_col)
		if _hash2(i, H - 2, 302) > 0.14:
			_px(mask, i, H - 2, border_col)
		if _hash2(1, i, 303) > 0.14:
			_px(mask, 1, i, border_col)
		if _hash2(W - 2, i, 304) > 0.14:
			_px(mask, W - 2, i, border_col)
	_px(mask, 2, 2, border_col)
	_px(mask, W - 3, 2, border_col)
	_px(mask, 2, H - 3, border_col)
	_px(mask, W - 3, H - 3, border_col)

	# 2. Iconic 24x24 pixel woodblock motif inside the seal frame
	match phenom_id:
		"rainbow":
			# 5-band stepped rainbow arching gracefully over twin cedar peaks
			var rb_cols := [Color("c84a3c"), Color("d98a3a"), Color("d6b848"), Color("4b8b5b"), Color("4578a0")]
			for bi in rb_cols.size():
				var rad := 8.5 - float(bi) * 1.15
				for y in range(4, 17):
					for x in range(3, 21):
						var dx := float(x) - 11.5
						var dy := float(y) - 16.5
						var d := sqrt(dx * dx + dy * dy)
						if absf(d - rad) <= 0.65 and dy <= 0.0:
							_px(mask, x, y, rb_cols[bi])
			for x in range(3, 21):
				var h_m := int(round(3.5 + sin(float(x - 3) * 0.42) * 2.2))
				for y in range(20 - h_m, 21):
					_px(mask, x, y, c_pine if y > 17 else Color("587c60"))
		"fireflies":
			# Deep night reeds & 5 glowing chartreuse-gold pixel fireflies (skip dark bg when uncollected so blind-deboss reveals reeds & fireflies!)
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("263447"))
			for rx: int in [5, 7, 15, 17, 19]:
				var rh: int = 7 + (rx % 4)
				for y in range(21 - rh, 21):
					_px(mask, rx, y, Color("1a262c"))
			for pt in [Vector2i(7, 8), Vector2i(13, 6), Vector2i(16, 11), Vector2i(10, 14), Vector2i(6, 15)]:
				_px(mask, pt.x - 1, pt.y, Color(0.76, 0.90, 0.42, 0.45))
				_px(mask, pt.x + 1, pt.y, Color(0.76, 0.90, 0.42, 0.45))
				_px(mask, pt.x, pt.y - 1, Color(0.76, 0.90, 0.42, 0.45))
				_px(mask, pt.x, pt.y + 1, Color(0.76, 0.90, 0.42, 0.45))
				_px(mask, pt.x, pt.y, Color("f6fc9c"))
		"meteors":
			# Starry night sky + thin New Moon rim + crisp diagonal shooting star
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("233044"))
			for y in range(5, 11):
				for x in range(13, 19):
					var d := Vector2(float(x) - 15.5, float(y) - 7.5).length()
					if d >= 2.0 and d <= 2.9:
						_px(mask, x, y, Color("7f94ad"))
			for step in range(9):
				var mx := 15 - step
				var my := 16 - int(round(float(step) * 0.72))
				var fa := 1.0 - float(step) / 9.5
				_px(mask, mx, my, Color(0.95, 0.98, 1.0, fa))
			_px(mask, 15, 16, c_gold_hi)
			_px(mask, 14, 16, c_paper)
			_px(mask, 16, 16, c_paper)
			_px(mask, 15, 15, c_paper)
			_px(mask, 15, 17, c_paper)
			for st in [Vector2i(5, 6), Vector2i(9, 5), Vector2i(6, 17), Vector2i(18, 13)]:
				_px(mask, st.x, st.y, c_paper)
		"blood_moon":
			# Copper-crimson eclipsed moon rising behind dark torii silhouette
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("2a222b"))
			_disc(mask, 11.5, 9.5, 5.2, Color("b83826"))
			_disc(mask, 10.5, 8.5, 3.6, Color("d85438"))
			_disc(mask, 12.8, 10.6, 1.6, Color("7c221a"))
			_disc(mask, 9.5, 8.2, 1.2, Color("8a281d"))
			# Torii gate silhouette in lower foreground
			_fill_rect(mask, 5, 15, 14, 1, Color("1b1416"))
			_fill_rect(mask, 6, 17, 12, 1, Color("1b1416"))
			_fill_rect(mask, 8, 15, 1, 6, Color("1b1416"))
			_fill_rect(mask, 15, 15, 1, 6, Color("1b1416"))
		"full_moon":
			# Luminous ivory-gold full moon crossed by delicate ink cloud ribbon
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("28384c"))
			_disc(mask, 11.5, 10.5, 5.6, c_gold)
			_disc(mask, 11.0, 10.0, 4.4, c_gold_hi)
			_disc(mask, 13.0, 11.5, 1.4, Color("b58a3e"))
			_fill_rect(mask, 4, 14, 12, 2, Color("667b90"))
			_fill_rect(mask, 6, 13, 8, 1, Color("8ba0b4"))
			_fill_rect(mask, 10, 16, 10, 2, Color("566b80"))
		"first_snow":
			# Crisp 6-point winter snow crystal over snow-capped eave
			_fill_rect(mask, 11, 4, 2, 11, c_teal)
			_fill_rect(mask, 6, 9, 12, 2, c_teal)
			for d in range(-4, 5):
				_px(mask, 11 + d, 9 + d, c_ice)
				_px(mask, 12 - d, 9 + d, c_ice)
			_fill_rect(mask, 11, 8, 2, 3, c_ice_hi)
			# Curved tile roof edge with fresh snow dusting
			_fill_rect(mask, 4, 18, 16, 3, c_ink)
			_fill_rect(mask, 5, 17, 14, 2, c_ice_hi)
		"thunderstorm":
			# Dramatic slate thundercloud + bright golden jagged bolt + rain
			_fill_rect(mask, 5, 4, 14, 5, Color("465866"))
			_fill_rect(mask, 7, 3, 10, 2, Color("627684"))
			for pt in [Vector2i(12, 9), Vector2i(11, 10), Vector2i(10, 11), Vector2i(11, 12), Vector2i(12, 12), Vector2i(13, 12), Vector2i(12, 13), Vector2i(11, 14), Vector2i(10, 15), Vector2i(9, 16), Vector2i(9, 17)]:
				_px(mask, pt.x, pt.y, c_gold_hi)
				_px(mask, pt.x + 1, pt.y, c_gold)
			for rpt in [Vector2i(6, 12), Vector2i(5, 15), Vector2i(16, 12), Vector2i(15, 15), Vector2i(17, 17)]:
				_px(mask, rpt.x, rpt.y, c_teal)
				_px(mask, rpt.x, rpt.y + 1, c_ice)
		"morning_mist":
			# Tiered misty pine mountain rising through three horizontal pale-mist ribbons
			for x in range(4, 20):
				var peak := int(round(9.0 - absf(float(x) - 11.5) * 0.72))
				if peak > 0:
					for y in range(15 - peak, 16):
						_px(mask, x, y, c_pine)
			_fill_rect(mask, 3, 12, 13, 2, Color("a9beb7"))
			_fill_rect(mask, 7, 15, 14, 2, Color("bfd0ca"))
			_fill_rect(mask, 4, 18, 16, 2, Color("8fa9a2"))
		"dense_fog":
			# Overlapping thick mountain fog banks with tiny pagoda roof silhouette peeking above
			_fill_rect(mask, 9, 6, 6, 1, c_ink)
			_fill_rect(mask, 10, 5, 4, 1, c_ink)
			_fill_rect(mask, 11, 4, 2, 1, c_seal)
			_fill_rect(mask, 10, 7, 4, 2, Color("5e6664"))
			for row in [[3, 9, 18], [4, 12, 17], [3, 15, 18], [4, 18, 16]]:
				_fill_rect(mask, row[0], row[1], row[2], 2, Color("9ab0ae"))
				_fill_rect(mask, row[0] + 1, row[1], row[2] - 2, 1, Color("d3e0dc"))
		"hoarfrost":
			# Crystalline 6-point azure hoarfrost star + diamond ice flecks
			_fill_rect(mask, 11, 4, 2, 16, c_teal)
			_fill_rect(mask, 4, 11, 16, 2, c_teal)
			for d in range(-5, 6):
				_px(mask, 11 + d, 11 + d, c_ice)
				_px(mask, 12 - d, 11 + d, c_ice)
			_fill_rect(mask, 9, 9, 6, 6, c_ice)
			_fill_rect(mask, 10, 10, 4, 4, c_ice_hi)
			_fill_rect(mask, 11, 11, 2, 2, c_paper)
			for sp in [Vector2i(5, 6), Vector2i(18, 6), Vector2i(6, 18), Vector2i(17, 17)]:
				_px(mask, sp.x, sp.y, c_ice_hi)
		"sunshower":
			# Bright golden sun rays peeking above cloud + sunlit golden diagonal raindrops
			_disc(mask, 8.5, 7.5, 3.2, c_gold)
			_disc(mask, 8.0, 7.0, 2.0, c_gold_hi)
			_fill_rect(mask, 8, 9, 11, 4, Color("8da3a3"))
			_fill_rect(mask, 10, 8, 7, 2, Color("c4d4d0"))
			for dr in [Vector2i(6, 15), Vector2i(10, 16), Vector2i(14, 15), Vector2i(17, 17), Vector2i(8, 18)]:
				_px(mask, dr.x, dr.y, c_gold_hi)
				_px(mask, dr.x - 1, dr.y + 1, c_gold)
		"sleet":
			# Slate winter cloud dropping alternating rain streaks & snowflakes
			_fill_rect(mask, 5, 4, 14, 5, Color("5a6f7c"))
			_fill_rect(mask, 7, 3, 10, 2, Color("859aa6"))
			# Left rain drops
			for rpt in [Vector2i(7, 11), Vector2i(6, 15), Vector2i(10, 17)]:
				_px(mask, rpt.x, rpt.y, c_teal)
				_px(mask, rpt.x, rpt.y + 1, c_ice)
			# Right snow crystals
			for spt in [Vector2i(14, 12), Vector2i(16, 16), Vector2i(12, 14)]:
				_px(mask, spt.x, spt.y, c_ice_hi)
				_px(mask, spt.x - 1, spt.y, c_ice)
				_px(mask, spt.x + 1, spt.y, c_ice)
				_px(mask, spt.x, spt.y - 1, c_ice)
				_px(mask, spt.x, spt.y + 1, c_ice)

	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	if collected:
		# Subtle woodblock paper-tooth distress (authentic hand-stamped ink grain!)
		for y in H:
			for x in W:
				var c := mask.get_pixel(x, y)
				if c.a <= 0.01:
					continue
				var tooth := _hash2(x, y, 919 + phenom_id.hash())
				if tooth < 0.09:
					c.a *= 0.62
				elif tooth > 0.92:
					c = c.darkened(0.08)
				out.set_pixel(x, y, c)
	else:
		# Quiet blind-debossed paper hollow (宣纸盲压暗纹凹印 — zero loud grey/black!)
		var recess := Color(0.38, 0.31, 0.22, 0.24)
		var rim_hi := Color(1.0, 0.98, 0.92, 0.42)
		for y in H:
			for x in W:
				var c := mask.get_pixel(x, y)
				if c.a <= 0.05:
					continue
				_px(out, x, y, Color(recess.r, recess.g, recess.b, recess.a * c.a))
				if x + 1 < W and y + 1 < H and mask.get_pixel(x + 1, y + 1).a <= 0.05:
					_px(out, x + 1, y + 1, rim_hi)

	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex


## 9. Hand-crafted 24x24 pixel woodblock / Goshuin (御朱印) stamps for all 8 Festivals + 4 Special Events!
static func occasion_stamp_texture(occ_id: String, collected: bool) -> ImageTexture:
	var key := "occ_stamp_%s_%d" % [occ_id, 1 if collected else 0]
	if _cache.has(key):
		return _cache[key]

	var W := 24
	var H := 24
	var mask := Image.create(W, H, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 0))

	var c_ink := Color("3b2f26")
	var c_seal := Color("a8392a")
	var c_gold := Color("c99236")
	var c_gold_hi := Color("f4dc86")
	var c_pine := Color("386346")
	var c_pine_hi := Color("598f65")
	var c_sakura := Color("d97a92")
	var c_sakura_hi := Color("f7cfd9")
	var c_teal := Color("3e6c87")
	var c_amber := Color("d97224")
	var c_plum := Color("69428a")
	var c_paper := Color("faf3e3")

	var border_col := c_seal if occ_id in ["new_year", "summer_matsuri", "christmas", "new_years_eve", "bonfire_feast"] else (c_sakura if occ_id == "hanami" else (c_amber if occ_id in ["halloween", "mid_autumn", "lantern_night", "caravan_market"] else c_teal))
	for i in range(2, W - 2):
		if _hash2(i, 1, 501) > 0.14:
			_px(mask, i, 1, border_col)
		if _hash2(i, H - 2, 502) > 0.14:
			_px(mask, i, H - 2, border_col)
		if _hash2(1, i, 503) > 0.14:
			_px(mask, 1, i, border_col)
		if _hash2(W - 2, i, 504) > 0.14:
			_px(mask, W - 2, i, border_col)
	_px(mask, 2, 2, border_col)
	_px(mask, W - 3, 2, border_col)
	_px(mask, 2, H - 3, border_col)
	_px(mask, W - 3, H - 3, border_col)

	match occ_id:
		"christmas":
			# Layered pixel pine tree + golden star topper + twinkling red/gold bulbs + wrapped gift
			_fill_rect(mask, 11, 17, 2, 3, Color("66442b"))
			_fill_rect(mask, 6, 14, 12, 3, c_pine)
			_fill_rect(mask, 7, 11, 10, 3, c_pine)
			_fill_rect(mask, 9, 8, 6, 3, c_pine_hi)
			_fill_rect(mask, 11, 6, 2, 2, c_pine_hi)
			_px(mask, 11, 4, c_gold_hi)
			_px(mask, 12, 4, c_gold_hi)
			_px(mask, 11, 5, c_gold)
			_px(mask, 12, 5, c_gold)
			_px(mask, 10, 5, c_gold_hi)
			_px(mask, 13, 5, c_gold_hi)
			for bpt in [Vector2i(9, 15), Vector2i(14, 15), Vector2i(11, 12), Vector2i(14, 12), Vector2i(11, 9)]:
				_px(mask, bpt.x, bpt.y, c_seal if (bpt.x + bpt.y) % 2 == 0 else c_gold_hi)
			_fill_rect(mask, 15, 17, 4, 3, c_seal)
			_fill_rect(mask, 16, 17, 1, 3, c_gold_hi)
		"new_year":
			# Kadomatsu triple bamboo stalks + pine fan + golden straw wrap + crimson sunrise disc
			_disc(mask, 11.5, 8.5, 4.2, Color("d44935"))
			_fill_rect(mask, 8, 15, 8, 5, c_gold)
			_fill_rect(mask, 8, 17, 8, 1, c_seal)
			_fill_rect(mask, 6, 12, 12, 3, c_pine)
			_fill_rect(mask, 9, 7, 2, 7, c_pine_hi)
			_fill_rect(mask, 11, 5, 2, 9, Color("86ba70"))
			_fill_rect(mask, 13, 8, 2, 6, c_pine_hi)
		"hanami":
			# Iconic 5-petal sakura blossom & hanging pink lantern
			for pt in [Vector2i(11, 7), Vector2i(12, 7), Vector2i(7, 10), Vector2i(8, 10), Vector2i(15, 10), Vector2i(16, 10), Vector2i(9, 15), Vector2i(14, 15)]:
				_disc(mask, float(pt.x), float(pt.y), 2.2, c_sakura)
				_px(mask, pt.x, pt.y, c_sakura_hi)
			_disc(mask, 11.5, 11.5, 2.0, c_gold_hi)
			_px(mask, 11, 11, c_seal)
			_px(mask, 12, 12, c_seal)
			for fp in [Vector2i(5, 17), Vector2i(18, 6), Vector2i(18, 17)]:
				_px(mask, fp.x, fp.y, c_sakura)
		"tanabata":
			# Emerald bamboo bough with 3 fluttering wish slips (短册) & shining star
			for i in range(14):
				_px(mask, 5 + i / 2, 19 - i, c_pine)
				_px(mask, 6 + i / 2, 19 - i, c_pine_hi)
			_fill_rect(mask, 10, 9, 2, 5, c_seal)
			_fill_rect(mask, 13, 11, 2, 5, c_gold_hi)
			_fill_rect(mask, 16, 8, 2, 5, c_teal)
			for st in [Vector2i(16, 5), Vector2i(6, 6), Vector2i(18, 16)]:
				_px(mask, st.x, st.y, c_gold_hi)
				_px(mask, st.x - 1, st.y, c_gold)
				_px(mask, st.x + 1, st.y, c_gold)
		"summer_matsuri":
			# Radiant firework bloom above a crimson festival lantern!
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("243045"))
			var f_cols: Array[Color] = [Color("ff6352"), c_gold_hi, Color("6bcaff"), c_sakura_hi]
			for ray in 8:
				var ang := TAU * float(ray) / 8.0
				var rc: Color = f_cols[ray % f_cols.size()]
				for dist in [2.5, 4.8]:
					_px(mask, roundi(11.5 + cos(ang) * dist), roundi(9.5 + sin(ang) * dist), rc)
			_px(mask, 11, 9, c_paper)
			_px(mask, 12, 9, c_paper)
			_fill_rect(mask, 9, 15, 6, 5, c_seal)
			_fill_rect(mask, 10, 16, 4, 3, c_gold_hi)
			_fill_rect(mask, 10, 14, 4, 1, c_ink)
		"mid_autumn":
			# Golden harvest moon + stacked white mochi pyramid + golden pampas plumes
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("29384e"))
			_disc(mask, 15.0, 8.0, 3.8, c_gold)
			_disc(mask, 14.5, 7.5, 2.8, c_gold_hi)
			_fill_rect(mask, 5, 17, 10, 3, Color("7d5533"))
			_fill_rect(mask, 7, 15, 6, 2, c_paper)
			_fill_rect(mask, 8, 13, 4, 2, c_paper)
			_fill_rect(mask, 9, 12, 2, 1, c_paper)
			for gy in range(11, 18):
				_px(mask, 17 + (gy % 2), gy, c_gold)
		"halloween":
			# Glowing carved jack-o'-lantern + witch hat brim!
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("292136"))
			_fill_rect(mask, 6, 11, 12, 8, c_amber)
			_fill_rect(mask, 8, 10, 8, 9, Color("eb8328"))
			_fill_rect(mask, 11, 8, 2, 2, c_pine)
			# Pointy witch hat perched slightly above
			_fill_rect(mask, 7, 7, 10, 2, c_plum)
			_fill_rect(mask, 9, 5, 6, 2, c_plum)
			_fill_rect(mask, 11, 4, 2, 1, c_plum)
			# Glowing eyes & jagged smile
			_fill_rect(mask, 8, 13, 2, 2, c_gold_hi)
			_fill_rect(mask, 14, 13, 2, 2, c_gold_hi)
			_fill_rect(mask, 9, 16, 6, 1, c_gold_hi)
			_px(mask, 10, 17, c_gold_hi)
			_px(mask, 13, 17, c_gold_hi)
		"new_years_eve":
			# Temple bronze bell (梵钟) & warm golden ember sparks
			_fill_rect(mask, 10, 5, 4, 2, c_gold)
			_fill_rect(mask, 8, 7, 8, 9, Color("4b5254"))
			_fill_rect(mask, 7, 14, 10, 3, Color("3c4244"))
			_fill_rect(mask, 9, 10, 6, 1, c_gold)
			_fill_rect(mask, 9, 13, 6, 1, c_gold)
			for sp in [Vector2i(5, 8), Vector2i(18, 9), Vector2i(6, 18), Vector2i(17, 18), Vector2i(12, 19)]:
				_px(mask, sp.x, sp.y, c_gold_hi)
		"caravan_market":
			# Striped merchant stall canopy & golden coin emblem
			for sx in range(5, 19, 2):
				var sc_c := c_teal if ((sx - 5) / 2) % 2 == 0 else c_paper
				_fill_rect(mask, sx, 6, 2, 5, sc_c)
			_fill_rect(mask, 6, 11, 1, 8, c_ink)
			_fill_rect(mask, 17, 11, 1, 8, c_ink)
			_fill_rect(mask, 6, 16, 12, 3, Color("8a5d36"))
			_disc(mask, 11.5, 13.5, 2.2, c_gold_hi)
			_px(mask, 11, 13, c_ink)
		"lantern_night":
			# Three glowing warm-amber sky lanterns rising into night air
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("222e44"))
			for lp in [[10, 5, 4, 5], [5, 12, 3, 4], [15, 11, 4, 5]]:
				_fill_rect(mask, lp[0], lp[1], lp[2], lp[3], c_amber)
				_fill_rect(mask, lp[0] + 1, lp[1] + 1, maxi(1, lp[2] - 2), maxi(1, lp[3] - 2), c_gold_hi)
		"bonfire_feast":
			# Hanging iron cauldron over crackling warm pixel bonfire!
			_fill_rect(mask, 5, 6, 14, 1, c_ink)
			_fill_rect(mask, 11, 6, 2, 3, c_ink)
			_fill_rect(mask, 8, 9, 8, 5, Color("3c3a3e"))
			_fill_rect(mask, 9, 10, 6, 1, c_paper)
			# Flame tongues underneath
			_fill_rect(mask, 8, 15, 8, 4, c_amber)
			_fill_rect(mask, 10, 14, 4, 4, c_gold_hi)
			_fill_rect(mask, 6, 18, 12, 2, Color("664228"))
		"starlight_watch":
			# Golden brass armillary rings surrounded by shimmering night stars
			if collected:
				_fill_rect(mask, 3, 3, 18, 18, Color("1f2c42"))
			for y in range(6, 18):
				for x in range(6, 18):
					var d := Vector2(float(x) - 11.5, float(y) - 11.5).length()
					if absf(d - 4.8) <= 0.65:
						_px(mask, x, y, c_gold)
			_fill_rect(mask, 7, 11, 10, 1, c_gold_hi)
			_fill_rect(mask, 11, 7, 1, 10, c_gold_hi)
			_fill_rect(mask, 9, 17, 6, 2, c_gold)
			for st in [Vector2i(5, 5), Vector2i(18, 6), Vector2i(5, 18), Vector2i(18, 17)]:
				_px(mask, st.x, st.y, c_paper)

	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	if collected:
		for y in H:
			for x in W:
				var c := mask.get_pixel(x, y)
				if c.a <= 0.01:
					continue
				var tooth := _hash2(x, y, 733 + occ_id.hash())
				if tooth < 0.09:
					c.a *= 0.64
				elif tooth > 0.92:
					c = c.darkened(0.08)
				out.set_pixel(x, y, c)
	else:
		var recess := Color(0.38, 0.31, 0.22, 0.24)
		var rim_hi := Color(1.0, 0.98, 0.92, 0.42)
		for y in H:
			for x in W:
				var c := mask.get_pixel(x, y)
				if c.a <= 0.05:
					continue
				_px(out, x, y, Color(recess.r, recess.g, recess.b, recess.a * c.a))
				if x + 1 < W and y + 1 < H and mask.get_pixel(x + 1, y + 1).a <= 0.05:
					_px(out, x + 1, y + 1, rim_hi)

	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex
