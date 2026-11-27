extends RefCounted
## Procedural pixel-art & material textures for the skeuomorphic Almanac (历书).
## All pixel illustrations render at integer scale with TEXTURE_FILTER_NEAREST so they
## harmonize with the camp veranda courtyard and avoid crude flat vector clip-art.

const Calendar = preload("res://scripts/views/camp_calendar.gd")
const Typography = preload("res://scripts/views/typography.gd")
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


## 3. Artisan carved cinnabar stamp texture (112 x 88) for Today's cell on ruled washi paper.
## Leaves generous 5px breathing kozo paper margins around the perimeter, a soft translucent warm
## vermilion watercolor wash inside, and a weathered stone-carved rounded seal rim (never a harsh
## flat red block or rigid double-box wireframe) so Today feels hand-stamped into handmade paper.
static func hanko_today_texture() -> ImageTexture:
	if _cache.has("hanko_today_v4"):
		return _cache["hanko_today_v4"]
	var W := 112
	var H := 88
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pad := 5
	var x0 := pad
	var y0 := pad
	var x1 := W - 1 - pad
	var y1 := H - 1 - pad
	var cinnabar_hi := Color("b44734")
	var cinnabar_deep := Color("8f3224")
	var gold_accent := Color("c49746")
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := mini(x - x0, x1 - x)
			var dy := mini(y - y0, y1 - y)
			if dx + dy < 4:
				continue
			var n1 := _hash2(x, y, 307)
			var n2 := _hash2(x / 3, y / 2, 521)
			var fiber := _hash2(x / 6, y, 733)
			var base := cinnabar_hi.lerp(cinnabar_deep, float(y - y0) / float(maxi(1, y1 - y0)) * 0.36 + (n2 - 0.5) * 0.12)
			# Softened organic hand-carved cinnabar stone edge (1.5px weathered brush-seal rim, rounded corners)
			var is_corner_arc := dx + dy == 4
			if dx == 0 or dy == 0 or is_corner_arc:
				if n1 > 0.16:
					var col := base
					col.a = 0.52 + n1 * 0.20
					_px(img, x, y, col)
			elif dx == 1 or dy == 1:
				if n2 > 0.38:
					var col := base
					col.a = 0.22 + n1 * 0.14
					_px(img, x, y, col)
			else:
				# Whisper-soft mineral vermilion wash letting handmade kozo paper shine right through
				var edge_warmth := 1.0 - clampf(float(mini(dx, dy)) / 16.0, 0.0, 1.0)
				var wash := cinnabar_hi.lerp(Color("d6825c"), 0.28)
				wash.a = 0.075 + edge_warmth * 0.042 - (0.018 if fiber > 0.82 else 0.0)
				_px(img, x, y, wash)
	# Discreet warm gold-leaf corner flourish tucked cleanly inside top-right & bottom-left inner curve
	for pt in [
		Vector2i(x1 - 3, y0 + 2), Vector2i(x1 - 2, y0 + 2), Vector2i(x1 - 2, y0 + 3),
		Vector2i(x0 + 2, y1 - 3), Vector2i(x0 + 2, y1 - 2), Vector2i(x0 + 3, y1 - 2),
	]:
		_px(img, pt.x, pt.y, Color(gold_accent.r, gold_accent.g, gold_accent.b, 0.58))
	var tex := ImageTexture.create_from_image(img)
	_cache["hanko_today_v4"] = tex
	return tex


## 3b. Live Ukiyo-e Seasonal Window (170 x 104 logical pixels rendered at crisp 2x NEAREST).
## Combines a cached procedural pixel woodblock landscape (mountains, Fuji, vermilion torii,
## seasonal hero tree, stone lantern, mirror pond reflecting sun/moon/lantern, cedar eaves corner,
## and all 8 Festivals / 4 Special Events / 24 Solar Term micro-decor) with lightweight live
## foreground weather particles, fireflies, meteors, twinkling fairy lights, and recessed washi bevel.
class AlmanacVistaWindow extends Control:
	const LW := 170
	const LH := 104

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

	var season := 0
	var weather := 0
	var daylight := Vector3.ZERO
	var mist := 0.0
	var wind := 0.0
	var rain_rate := 0.0
	var snow_rate := 0.0
	var hail_rate := 0.0
	var frost_level := 0.0
	var day_num := 1
	var minute := 720.0
	var moon_phase := 0.5
	var celestial := {}
	var phenomena := {}
	var festival_id := ""
	var event_id := ""
	var term_decor := ""
	var motion_enabled := true

	var _backdrop_tex: ImageTexture
	var _backdrop_sig := ""
	var _anim_t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true
		set_process(true)

	func set_motion(enabled: bool) -> void:
		motion_enabled = enabled
		set_process(enabled)
		queue_redraw()

	func set_state(p_season: int, p_weather: int, p_daylight: Vector3, p_mist: float, p_wind: float,
			p_rain: float, p_snow: float, p_hail: float, p_frost: float, p_day: int, p_minute: float,
			p_celestial: Dictionary, p_phenomena: Dictionary, p_festival: String, p_event: String, p_decor: String) -> void:
		season = clampi(p_season, 0, 3)
		weather = p_weather
		daylight = p_daylight
		mist = clampf(p_mist, 0.0, 2.0)
		wind = clampf(p_wind, -1.0, 1.0)
		rain_rate = maxf(0.0, p_rain)
		snow_rate = maxf(0.0, p_snow)
		hail_rate = maxf(0.0, p_hail)
		frost_level = clampf(p_frost, 0.0, 1.0)
		day_num = maxi(1, p_day)
		minute = p_minute
		celestial = p_celestial
		phenomena = p_phenomena
		moon_phase = float(p_celestial.get("moon_phase", Calendar.moon_phase_at(day_num).phase))
		festival_id = p_festival
		event_id = p_event
		term_decor = p_decor

		var dark_q := clampi(roundi(daylight.x * 10.0), 0, 10)
		var dusk_q := clampi(roundi(daylight.y * 8.0), 0, 8)
		var mist_q := clampi(roundi(mist * 4.0), 0, 8)
		var sun_xq := roundi(float(celestial.get("sun_x", 0.5)) * 24.0)
		var sun_aq := roundi(float(celestial.get("sun_alt", 0.5)) * 16.0)
		var moon_xq := roundi(float(celestial.get("moon_x", 0.5)) * 24.0)
		var moon_aq := roundi(float(celestial.get("moon_alt", 0.3)) * 16.0)
		var moon_pq := posmod(roundi(fposmod(moon_phase, 1.0) * 30.0), 30)
		var rb_q := clampi(roundi(float(phenomena.get("rainbow", 0.0)) * 4.0), 0, 4)
		var bm_q := clampi(roundi(float(phenomena.get("blood_moon", 0.0)) * 4.0), 0, 4)
		var fr_q := clampi(roundi(frost_level * 3.0), 0, 3)
		var sn_q := 1 if (season == 3 or snow_rate > 0.2) else 0
		var cl_q := clampi(roundi(float(Calendar.WEATHERS[clampi(weather, 0, Calendar.WEATHERS.size() - 1)].sky.x) * 4.0), 0, 4)
		var sig := "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s" % [
			season, dark_q, dusk_q, mist_q, cl_q, sun_xq, sun_aq, moon_xq, moon_aq, moon_pq, rb_q, bm_q, fr_q, sn_q, festival_id, event_id, term_decor
		]
		if sig != _backdrop_sig or _backdrop_tex == null:
			_backdrop_sig = sig
			_backdrop_tex = _render_backdrop()
			queue_redraw()

	func _process(delta: float) -> void:
		if not motion_enabled or not is_visible_in_tree():
			return
		_anim_t += delta
		queue_redraw()

	func _render_backdrop() -> ImageTexture:
		var img := Image.create(LW, LH, false, Image.FORMAT_RGBA8)
		var dk := clampf(daylight.x, 0.0, 1.0)
		var ds := clampf(daylight.y, 0.0, 1.0)
		var cloud := clampf(float(Calendar.WEATHERS[clampi(weather, 0, Calendar.WEATHERS.size() - 1)].sky.x), 0.0, 1.0)
		var storm := clampf(float(Calendar.WEATHERS[clampi(weather, 0, Calendar.WEATHERS.size() - 1)].storm.x), 0.0, 1.0)
		var ms := clampf(mist * 0.55, 0.0, 1.0)
		var has_snow := season == 3 or snow_rate > 0.25
		var has_frost := frost_level > 0.35 or weather == 14
		var rainbow := float(phenomena.get("rainbow", 0.0))
		var blood_moon := float(phenomena.get("blood_moon", 0.0))
		var horizon_y := 64

		# 1. Ukiyo-e Bokashi Sky Gradient (crisp mineral blues, persimmon twilight, aizome indigo night)
		var day_top: Color = [Color("5f92b4"), Color("4683b2"), Color("5885a8"), Color("6c8aa6")][season]
		var day_mid: Color = [Color("a8c9d6"), Color("92c2d6"), Color("b4c7cf"), Color("b2c4d1")][season]
		var day_hor: Color = [Color("f2e7d0"), Color("e8ece0"), Color("f1dfc2"), Color("e5e8eb")][season]
		var dusk_top := Color("2e3c5e")
		var dusk_mid := Color("a5615c")
		var dusk_hor := Color("f0b476")
		var night_top := Color("11192b")
		var night_mid := Color("1c2942")
		var night_hor := Color("2c3d59")

		var sky_top := day_top.lerp(dusk_top, ds * 0.82).lerp(night_top, dk * 0.92)
		var sky_mid := day_mid.lerp(dusk_mid, ds * 0.80).lerp(night_mid, dk * 0.90)
		var sky_hor := day_hor.lerp(dusk_hor, ds * 0.84).lerp(night_hor, dk * 0.86)

		# Overcast & storm cloud softening (never harsh pure grey)
		var overcast_tint := Color("9aa6ad").lerp(Color("26303d"), dk * 0.85)
		sky_top = sky_top.lerp(overcast_tint.darkened(storm * 0.32), cloud * 0.55)
		sky_mid = sky_mid.lerp(overcast_tint.darkened(storm * 0.24), cloud * 0.50)
		sky_hor = sky_hor.lerp(overcast_tint.lightened(0.08 * (1.0 - dk)), cloud * 0.42 + ms * 0.35)

		for y in range(horizon_y + 2):
			var v := float(y) / float(horizon_y)
			var c := sky_top.lerp(sky_mid, smoothstep(0.0, 0.58, v))
			c = c.lerp(sky_hor, smoothstep(0.42, 1.0, v))
			for x in LW:
				# Gentle woodblock horizontal paper-grain band dithering
				var dither := ((x + y) % 2) * 0.012 - 0.006
				img.set_pixel(x, y, Color(clampf(c.r + dither, 0.0, 1.0), clampf(c.g + dither, 0.0, 1.0), clampf(c.b + dither, 0.0, 1.0), 1.0))

		# 2. Night Starfield (clear / lightly clouded sky)
		var star_vis := clampf(smoothstep(0.38, 0.78, dk) * (1.0 - cloud * 0.78) * (1.0 - ms * 0.65), 0.0, 1.0)
		if event_id == "starlight_watch":
			star_vis = maxf(star_vis, smoothstep(0.25, 0.60, dk) * 0.95)
		if star_vis > 0.05:
			for i in 38:
				var sx := int(_hash2(i, 11, 901) * float(LW - 8)) + 4
				var sy := int(_hash2(i, 23, 901) * float(horizon_y - 18)) + 3
				var bright := _hash2(i, 37, 901)
				var sc := Color("fff4d6") if bright > 0.65 else Color("c9dcf2")
				sc.a = star_vis * (0.35 + bright * 0.60)
				_px(img, sx, sy, sc)
				if bright > 0.86 and star_vis > 0.45:
					var cross_c := Color(sc.r, sc.g, sc.b, sc.a * 0.36)
					_px(img, sx - 1, sy, cross_c)
					_px(img, sx + 1, sy, cross_c)
					_px(img, sx, sy - 1, cross_c)
					_px(img, sx, sy + 1, cross_c)

		# 3. Celestial Bodies: Exact Astronomical Sun & 3D Spherical Moon
		var sun_x_norm := clampf(float(celestial.get("sun_x", 0.5)), 0.08, 0.92)
		var sun_alt := float(celestial.get("sun_alt", 0.5))
		var sun_px := lerpf(16.0, float(LW) - 24.0, sun_x_norm)
		var sun_py := lerpf(float(horizon_y) - 4.0, 12.0, clampf(sun_alt, 0.0, 1.0))
		var sun_vis := clampf(smoothstep(-0.02, 0.10, sun_alt) * (1.0 - cloud * 0.72) * (1.0 - ms * 0.60), 0.0, 1.0)
		if weather == 15:
			sun_vis = maxf(sun_vis, smoothstep(-0.02, 0.12, sun_alt) * 0.82) # Sunshower golden sun
		if sun_vis > 0.06:
			var sun_col := Color("fff5d1").lerp(Color("f59852"), ds * 0.85 + (1.0 - clampf(sun_alt * 2.2, 0.0, 1.0)) * 0.45)
			_disc(img, sun_px, sun_py, 11.5, Color(sun_col.r, sun_col.g, sun_col.b, 0.14 * sun_vis))
			_disc(img, sun_px, sun_py, 7.2, Color(sun_col.r, sun_col.g, sun_col.b, 0.28 * sun_vis))
			_disc(img, sun_px, sun_py, 4.3, Color(sun_col.r, sun_col.g, sun_col.b, 0.96 * sun_vis))
			_disc(img, sun_px - 0.5, sun_py - 0.5, 2.3, Color(1.0, 0.99, 0.93, 0.92 * sun_vis))

		var moon_x_norm := clampf(float(celestial.get("moon_x", 0.65)), 0.08, 0.92)
		var moon_alt := float(celestial.get("moon_alt", 0.3))
		var moon_day_vis := float(celestial.get("moon_day_vis", 0.0))
		var moon_px := lerpf(24.0, float(LW) - 22.0, moon_x_norm)
		var moon_py := lerpf(float(horizon_y) - 6.0, 13.0, clampf(moon_alt, 0.0, 1.0))
		# Keep moon clearly visible in clear night or crisp daytime quarter moon; gently nudge out of the top-right temperature corner if needed
		if moon_px > float(LW) - 52.0 and moon_py < 24.0:
			moon_px -= 26.0
		var moon_vis := clampf(maxf(smoothstep(0.22, 0.60, dk) * smoothstep(-0.02, 0.12, moon_alt), moon_day_vis * 0.48 * (1.0 - dk)) * (1.0 - cloud * 0.68) * (1.0 - ms * 0.55), 0.0, 1.0)
		var moon_glow_col := Color("f7e4b2").lerp(Color("d64c34"), blood_moon * 0.88)
		if moon_vis > 0.05:
			var lum := float(celestial.get("moon_illumination", 0.5))
			if dk > 0.25:
				_disc(img, moon_px, moon_py, 11.0, Color(moon_glow_col.r, moon_glow_col.g, moon_glow_col.b, 0.10 * moon_vis * (0.35 + 0.65 * lum)))
				_disc(img, moon_px, moon_py, 7.6, Color(moon_glow_col.r, moon_glow_col.g, moon_glow_col.b, 0.18 * moon_vis * (0.35 + 0.65 * lum)))
			var mr := 5.2
			var mx0 := floori(moon_px - mr - 1.0)
			var mx1 := ceili(moon_px + mr + 1.0)
			var my0 := floori(moon_py - mr - 1.0)
			var my1 := ceili(moon_py + mr + 1.0)
			var lit_hi := Color("fff8de").lerp(Color("eb6a46"), blood_moon * 0.85)
			var lit_mid := Color("e6d098").lerp(Color("b33926"), blood_moon * 0.88)
			var earthshine := Color(0.18, 0.24, 0.34, 0.42 * dk * moon_vis)
			for y in range(my0, my1 + 1):
				for x in range(mx0, mx1 + 1):
					var u := (float(x) - moon_px) / mr
					var v := (float(y) - moon_py) / mr
					var r2 := u * u + v * v
					if r2 > 1.0:
						continue
					var lit := Calendar.moon_lit_at(clampf(u, -0.99, 0.99), clampf(v, -0.99, 0.99), moon_phase)
					if lit > 0.04:
						var mc := lit_hi if lit > 0.55 else lit_mid
						# Tiny subtle lunar maria stippling
						if _hash2(x, y, 409) > 0.78 and r2 < 0.7:
							mc = mc.darkened(0.08)
						mc.a = moon_vis * (0.96 if dk > 0.25 else 0.70)
						_px(img, x, y, mc)
					elif dk > 0.35:
						_px(img, x, y, earthshine)

		# 4. Delicate Ukiyo-e Post-Shower Rainbow Arc (if active)
		if rainbow > 0.12:
			var rb_cols := [Color("e26658"), Color("e8a654"), Color("e8d66b"), Color("6fb57d"), Color("6297c7")]
			var rcx := 98.0
			var rcy := 68.0
			for band in rb_cols.size():
				var rad := 48.0 - float(band) * 1.4
				var rc: Color = rb_cols[band]
				rc.a = clampf(rainbow * 0.42, 0.0, 0.44)
				for a_i in range(18, 162):
					var ang := deg_to_rad(float(a_i))
					var rx := roundi(rcx - cos(ang) * rad)
					var ry := roundi(rcy - sin(ang) * rad * 0.88)
					if ry >= 4 and ry < horizon_y:
						_px(img, rx, ry, rc)

		# 5. Soft Layered Ukiyo-e Cloud Ribbons
		var cloud_col := Color("f7f1e3").lerp(Color("e8b08a"), ds * 0.65).lerp(Color("32425c"), dk * 0.82)
		cloud_col = cloud_col.lerp(Color("687480").lerp(Color("1f2733"), dk * 0.85), storm * 0.6)
		cloud_col.a = clampf(0.24 + cloud * 0.34 + ms * 0.18, 0.18, 0.68) * (1.0 - dk * 0.32)
		for rib in [[14, 18, 34, 2], [62, 24, 42, 2], [116, 29, 36, 2], [40, 36, 30, 1]]:
			var rx0: int = int(rib[0])
			var ry0: int = int(rib[1])
			var rw: int = int(rib[2])
			var rh: int = int(rib[3])
			for dx_c in rw:
				var fade := sin(PI * float(dx_c) / float(maxi(1, rw - 1)))
				var c := Color(cloud_col.r, cloud_col.g, cloud_col.b, cloud_col.a * fade)
				for dy_c in rh:
					_px(img, rx0 + dx_c, ry0 + dy_c, c)

		# 6. Far Mountains + Iconic Snow-Capped Mt. Fuji (centered right-of-center x = 114)
		var far_base: Color = [Color("7a919c"), Color("5a847e"), Color("8d7363"), Color("6c8299")][season]
		var mid_base: Color = [Color("516e69"), Color("396054"), Color("784d3a"), Color("495e70")][season]
		var near_base: Color = [Color("395145"), Color("284738"), Color("583829"), Color("344350")][season]
		var far_col := far_base.lerp(Color("1d293b"), dk * 0.76).lerp(Color("8f5c4e"), ds * 0.45)
		var mid_col := mid_base.lerp(Color("15202f"), dk * 0.78).lerp(Color("704338"), ds * 0.38)
		var near_col := near_base.lerp(Color("101722"), dk * 0.80).lerp(Color("4c2e28"), ds * 0.30)

		# Left misty range behind the shrine peninsula
		for x in range(0, 128):
			var h_far := 50.0 - sin(float(x) * 0.048 + 0.5) * 9.5 - cos(float(x) * 0.105) * 3.2
			var y_top := clampi(roundi(h_far), 34, horizon_y)
			for y in range(y_top, horizon_y + 1):
				var c := far_col
				if y == y_top:
					c = c.lightened(0.06 * (1.0 - dk))
				if y > horizon_y - 9:
					c = c.lerp(sky_hor, clampf(float(y - (horizon_y - 9)) / 11.0 * (0.45 + ms * 0.42), 0.0, 0.82))
				else:
					c = c.lerp(sky_hor, ms * 0.46)
				_px(img, x, y, c)

		# Iconic Mt. Fuji silhouette with sunlit west & shaded east flanks + seasonal snowline
		var fuji_cx := 116.0
		var fuji_top := 24.0
		var snow_base: float = [40.0, 31.5, 36.5, 48.0][season]
		var fuji_base := far_col.lerp(Color("5d7694").lerp(Color("192438"), dk * 0.76), 0.48)
		var snow_hi := Color("f9f5eb").lerp(Color("9aaac2"), dk * 0.66).lerp(Color("f7d0ae"), ds * 0.52)
		for x in range(62, LW):
			var dx := absf(float(x) - fuji_cx)
			var u := clampf(dx / 56.0, 0.0, 1.0)
			var slope_y := fuji_top + pow(u, 1.46) * 41.0
			if dx < 3.6:
				slope_y = fuji_top + 0.4
			var iy0 := clampi(floori(slope_y), 0, horizon_y)
			var fcol := fuji_base.lightened(0.06) if float(x) < fuji_cx - 2.0 else (fuji_base.darkened(0.11) if float(x) > fuji_cx + 2.0 else fuji_base)
			var snow_lim := snow_base + sin(float(x) * 0.62) * 2.2
			for y in range(iy0, horizon_y + 1):
				var c := fcol
				if float(y) < snow_lim:
					var sc := snow_hi.darkened(0.09) if float(x) > fuji_cx + 2.5 else snow_hi
					if float(y) > snow_lim - 2.2 and ((x + y) % 2 == 0):
						c = fcol.lerp(sc, 0.45)
					else:
						c = sc
				if y > horizon_y - 10:
					c = c.lerp(sky_hor, clampf(float(y - (horizon_y - 10)) / 12.0 * (0.48 + ms * 0.40), 0.0, 0.85))
				else:
					c = c.lerp(sky_hor, ms * 0.42)
				_px(img, x, y, c)

		# Midground wooded ridge along far lake shore (y = 53..65)
		for x in LW:
			var dip := exp(-pow((float(x) - 116.0) / 36.0, 2.0)) * 5.0
			var y_top := clampi(roundi(56.0 - sin(float(x) * 0.062 + 1.2) * 3.8 + dip), 48, horizon_y)
			for y in range(y_top, horizon_y + 1):
				var c := mid_col.lerp(sky_hor, ms * 0.30)
				if season == 2 and _hash2(x, y, 61) > 0.62:
					c = Color("b5522c").lerp(Color("341914"), dk * 0.74)
				elif season == 0 and _hash2(x, y, 62) > 0.72:
					c = Color("cf98a4").lerp(Color("3d2d3b"), dk * 0.72)
				elif has_snow and y <= y_top + 1:
					c = snow_hi.darkened(0.08)
				_px(img, x, y, c)

		# 7. Mirror Water Pond (y = 65..96) reflecting sky, Fuji, real moon/sun column & ripples!
		for y in range(horizon_y + 1, LH):
			var depth := float(y - horizon_y) / float(LH - horizon_y)
			var src_y := clampi(horizon_y - roundi(float(y - horizon_y) * 1.15), 2, horizon_y - 1)
			for x in LW:
				var ripple := roundi(sin(float(y) * 0.85 + float(x) * 0.08) * (0.6 + depth * 1.4))
				var sx := clampi(x + ripple, 0, LW - 1)
				var ref_col := img.get_pixel(sx, src_y)
				var water_tint := Color("4c7282").lerp(Color("152236"), dk * 0.82).lerp(Color("785046"), ds * 0.38)
				var c := ref_col.lerp(water_tint, 0.36 + depth * 0.28)
				# Horizontal ukiyo-e ripple highlights
				if y % 3 == 0 and _hash2(x / 4, y, 211) > 0.68:
					c = c.lightened(0.07 * (1.0 - dk * 0.4))
				# Shimmering sun or moon reflection column on the pond!
				if sun_vis > 0.15 and absf(float(x) - sun_px) < (5.0 + depth * 10.0):
					var sw := 1.0 - absf(float(x) - sun_px) / (5.0 + depth * 10.0)
					if _hash2(x / 2, y, 313) > 0.35:
						c = c.lerp(Color("ffe8a6").lerp(Color("f09a52"), ds * 0.7), sw * 0.42 * sun_vis)
				if moon_vis > 0.12 and dk > 0.25 and absf(float(x) - moon_px) < (4.5 + depth * 8.5):
					var mw := 1.0 - absf(float(x) - moon_px) / (4.5 + depth * 8.5)
					if _hash2(x / 2, y, 317) > 0.30:
						c = c.lerp(moon_glow_col, mw * 0.56 * moon_vis)
				img.set_pixel(x, y, c)

		# 8. Left Shrine Peninsula (x = 0..76, y = 63..104) with Vermilion Torii, Hero Tree & Glowing Stone Lantern!
		var land_top := PackedInt32Array()
		land_top.resize(LW)
		for x in LW:
			land_top[x] = LH
		for x in range(0, 78):
			var edge_drop := smoothstep(48.0, 77.0, float(x)) * 18.0
			var yt := clampi(roundi(66.0 + edge_drop - sin(float(x) * 0.08) * 2.2), 62, 86)
			land_top[x] = yt
			for y in range(yt, LH):
				var c := near_col
				if y <= yt + 2:
					if has_snow:
						c = snow_hi if y == yt else snow_hi.darkened(0.10)
					elif has_frost:
						c = near_col.lerp(Color("dce6f0"), 0.55 if y == yt else 0.28)
					else:
						c = near_col.lightened(0.10 if y == yt else 0.04)
				elif y > yt + 7 and _hash2(x, y, 81) > 0.76:
					c = near_col.darkened(0.14)
				_px(img, x, y, c)
		# Soft water shoreline reflection & stone bank along peninsula edge
		for x in range(44, 78):
			var sy := land_top[x]
			if sy < LH - 2:
				_px(img, x, sy + 2, Color(0.10, 0.12, 0.14, 0.35))

		# Vermilion Torii Gate on the peninsula (x = 46)
		var tx := 46
		var ty := land_top[tx] + 2
		var t_red := Color("a83d2c").lerp(Color("3b1a18"), dk * 0.66).lerp(Color("ba5038"), ds * 0.30)
		var t_hi := Color("d05842").lerp(Color("582924"), dk * 0.66)
		var t_cap := Color("241d19").lerp(Color("0e0c10"), dk * 0.5)
		_fill_rect(img, tx - 7, ty - 16, 2, 16, t_red)
		_fill_rect(img, tx + 6, ty - 16, 2, 16, t_red)
		_fill_rect(img, tx - 10, ty - 13, 21, 2, t_red)
		_fill_rect(img, tx - 1, ty - 16, 3, 3, t_cap) # Central tablet (gakuzuka)
		_fill_rect(img, tx - 12, ty - 18, 25, 2, t_hi)
		_fill_rect(img, tx - 13, ty - 19, 27, 1, t_cap)
		_px(img, tx - 14, ty - 20, t_cap)
		_px(img, tx + 14, ty - 20, t_cap)
		if has_snow:
			_fill_rect(img, tx - 11, ty - 20, 23, 1, snow_hi)
		# Subtle vermilion reflection of Torii in the pond water below
		for ry in range(1, 10):
			var rf := Color(t_red.r, t_red.g, t_red.b, 0.24 * (1.0 - float(ry) / 11.0))
			var shift := (ry % 2) - 1
			_fill_rect(img, tx - 7 + shift, ty + 10 + ry, 2, 1, rf)
			_fill_rect(img, tx + 6 - shift, ty + 10 + ry, 2, 1, rf)

		# Hero Seasonal Tree beside the Torii (x = 22)
		var tr_x := 22
		var tr_y := land_top[tr_x] + 1
		var bark := Color("3b2c23").lerp(Color("141115"), dk * 0.72)
		_fill_rect(img, tr_x - 1, tr_y - 14, 3, 15, bark)
		_fill_rect(img, tr_x + 1, tr_y - 12, 4, 2, bark)
		_fill_rect(img, tr_x - 5, tr_y - 11, 5, 2, bark)
		if season == 0:
			# Lush weeping sakura canopy
			var sk_lo := Color("c97b8c").lerp(Color("452c3d"), dk * 0.70)
			var sk_hi := Color("f4d3da").lerp(Color("78556e"), dk * 0.70)
			for cl in [[tr_x - 6, tr_y - 14, 6.2], [tr_x + 2, tr_y - 18, 7.2], [tr_x + 9, tr_y - 13, 5.4], [tr_x - 1, tr_y - 12, 5.5]]:
				_disc(img, cl[0], cl[1], cl[2], sk_lo)
				_disc(img, cl[0] - 1.0, cl[1] - 1.5, cl[2] * 0.68, sk_hi)
		elif season == 1:
			# Deep emerald Japanese black pine canopy
			var pn_lo := Color("244a38").lerp(Color("0e1e1c"), dk * 0.74)
			var pn_hi := Color("437855").lerp(Color("1c332d"), dk * 0.74)
			for cl in [[tr_x - 6, tr_y - 14, 6.2], [tr_x + 2, tr_y - 18, 7.2], [tr_x + 9, tr_y - 13, 5.2]]:
				_disc(img, cl[0], cl[1], cl[2], pn_lo)
				_disc(img, cl[0] - 0.8, cl[1] - 1.5, cl[2] * 0.65, pn_hi)
		elif season == 2:
			# Crimson & golden amber momiji maple
			var mp_lo := Color("9e3422").lerp(Color("341413"), dk * 0.72)
			var mp_hi := Color("de7630").lerp(Color("5c2a1a"), dk * 0.72)
			for cl in [[tr_x - 6, tr_y - 14, 6.0], [tr_x + 2, tr_y - 18, 7.2], [tr_x + 9, tr_y - 13, 5.4]]:
				_disc(img, cl[0], cl[1], cl[2], mp_lo)
				_disc(img, cl[0] - 1.0, cl[1] - 1.5, cl[2] * 0.65, mp_hi)
		else:
			# Snow-pillowed winter pine
			var wp_lo := Color("284042").lerp(Color("101b22"), dk * 0.74)
			for cl in [[tr_x - 6, tr_y - 14, 6.0], [tr_x + 2, tr_y - 18, 7.0], [tr_x + 9, tr_y - 13, 5.0]]:
				_disc(img, cl[0], cl[1], cl[2], wp_lo)
				_fill_rect(img, roundi(cl[0] - cl[2] * 0.7), roundi(cl[1] - cl[2] * 0.75), roundi(cl[2] * 1.4), 2, snow_hi)

		# Stone Lantern (Toro) on peninsula point (x = 64) with warm amber flame & pond glow at dusk/night!
		var lx := 64
		var ly := land_top[lx] + 1
		var stone := Color("7d7569").lerp(Color("282a34"), dk * 0.72)
		var stone_hi := stone.lightened(0.14)
		_fill_rect(img, lx - 1, ly - 8, 3, 9, stone)
		_fill_rect(img, lx - 2, ly - 10, 5, 2, stone_hi)
		_fill_rect(img, lx - 3, ly - 11, 7, 1, stone)
		_px(img, lx, ly - 12, stone_hi)
		if has_snow:
			_fill_rect(img, lx - 2, ly - 12, 5, 1, snow_hi)
		var lamp_on := clampf(maxf(dk * 1.15, ds * 0.9), 0.0, 1.0)
		if lamp_on > 0.18:
			_disc(img, float(lx), float(ly) - 8.0, 7.5, Color(1.0, 0.74, 0.30, 0.14 * lamp_on))
			_disc(img, float(lx), float(ly) - 8.0, 3.8, Color(1.0, 0.84, 0.44, 0.30 * lamp_on))
			_fill_rect(img, lx - 1, ly - 9, 2, 2, Color(1.0, 0.92, 0.56, 0.96 * lamp_on))
			# Warm golden lantern reflection shimmering down into the pond
			for ry in range(2, 13):
				var rw := 2 if ry < 6 else 1
				var rx_off := (ry % 2)
				_fill_rect(img, lx - 1 + rx_off, ly + ry, rw + 1, 1, Color(1.0, 0.76, 0.34, (0.42 - float(ry) * 0.028) * lamp_on))

		# 9. Right Foreground Shore Bank (x = 122..170, y = 84..104)
		for x in range(122, LW):
			var rise := smoothstep(122.0, 152.0, float(x)) * 10.0
			var yt := clampi(roundi(95.0 - rise - sin(float(x) * 0.12) * 1.4), 81, 98)
			land_top[x] = yt
			for y in range(yt, LH):
				var c := near_col
				if y <= yt + 1:
					c = snow_hi if has_snow else (near_col.lerp(Color("dce6f0"), 0.55) if has_frost else near_col.lightened(0.08))
				_px(img, x, y, c)

		# 10. Foreground Cedar Veranda Eave Corner (top-left x = 0..54, framing the view organically)
		var eave_dark := Color("241b15").lerp(Color("0f0e13"), dk * 0.55)
		var eave_mid := Color("3d2d21").lerp(Color("1c1920"), dk * 0.55)
		for x in range(0, 58):
			var eh := clampi(roundi(13.0 - float(x) * 0.16), 3, 14)
			_fill_rect(img, x, 0, 1, eh, eave_dark)
			if eh >= 4:
				_px(img, x, eh - 1, eave_mid)
				_px(img, x, eh, Color(0.05, 0.04, 0.03, 0.28))
			if has_snow and x < 48 and eh >= 5:
				_px(img, x, 0, snow_hi.darkened(0.06))
				_px(img, x, 1, snow_hi)

		# 11. Festival / Special Event / Solar Term Micro-Decor (All 8 Festivals + 4 Events + Terms!)
		_paint_occasion_decor(img, land_top, dk, ds, has_snow, snow_hi)

		return ImageTexture.create_from_image(img)

	func _paint_occasion_decor(img: Image, land_top: PackedInt32Array, dk: float, ds: float, has_snow: bool, snow_hi: Color) -> void:
		var occ := festival_id if not festival_id.is_empty() else event_id
		var glow_on := clampf(maxf(dk * 1.1, ds * 0.8) + 0.35, 0.35, 1.0)
		var bx := 146
		var by := land_top[bx] if bx < land_top.size() else 86
		match occ:
			"christmas":
				# Snow-dusted festive evergreen pine on right bank with glowing star & colorful fairy lights!
				var p_col := Color("224c38").lerp(Color("10221c"), dk * 0.55)
				_fill_rect(img, bx - 1, by - 4, 3, 5, Color("4a3220"))
				for row_i in range(14):
					var hw := 1 + (row_i * 7) / 14
					_fill_rect(img, bx - hw, by - 18 + row_i, hw * 2 + 1, 1, p_col)
					if has_snow and row_i % 4 == 2:
						_fill_rect(img, bx - hw + 1, by - 18 + row_i, maxi(1, hw * 2 - 1), 1, snow_hi)
				# Golden star topper + warm glow
				_disc(img, float(bx), float(by - 20), 4.0, Color(1.0, 0.88, 0.44, 0.25 * glow_on))
				_px(img, bx, by - 20, Color("fff3b0"))
				_px(img, bx - 1, by - 19, Color("f0c654"))
				_px(img, bx + 1, by - 19, Color("f0c654"))
				_px(img, bx, by - 19, Color("fff8d4"))
				# Gift boxes at tree base
				_fill_rect(img, bx - 8, by - 3, 4, 4, Color("b83a2c"))
				_fill_rect(img, bx - 7, by - 3, 1, 4, Color("f2cf6c"))
				_fill_rect(img, bx + 4, by - 3, 4, 3, Color("3c6e8c"))
				_fill_rect(img, bx + 5, by - 3, 1, 3, Color("f5e9c8"))
				# Warm fairy-light garland draped under the cedar eave
				for gx in range(4, 52, 7):
					var gy := clampi(roundi(13.0 - float(gx) * 0.16) + 1, 4, 15)
					var lcol: Color = [Color("ffdd72"), Color("eb5644"), Color("7cd4a6")][(gx / 7) % 3]
					_disc(img, float(gx), float(gy), 2.2, Color(lcol.r, lcol.g, lcol.b, 0.24 * glow_on))
					_px(img, gx, gy, lcol)
			"new_year":
				# Kadomatsu bamboo & pine gatepair on right bank + Shimenawa rope with white shide under eave
				var bam := Color("598249").lerp(Color("223622"), dk * 0.65)
				for dx_k in [-4, 4]:
					_fill_rect(img, bx + dx_k - 2, by - 4, 5, 5, Color("8a6d43"))
					_fill_rect(img, bx + dx_k - 1, by - 11, 2, 7, bam)
					_fill_rect(img, bx + dx_k + 1, by - 9, 1, 5, bam.lightened(0.12))
				for sx in range(6, 48):
					var sy := clampi(roundi(13.0 - float(sx) * 0.16) + 1, 4, 15)
					_px(img, sx, sy, Color("c9a45c"))
					if sx in [14, 26, 38]:
						_fill_rect(img, sx, sy + 1, 2, 3, Color("f7f3e8"))
			"hanami":
				# Hanging blush-pink paper chochin sakura lanterns under the eave!
				for lx in [12, 26, 40]:
					var ly := clampi(roundi(13.0 - float(lx) * 0.16) + 2, 5, 16)
					_px(img, lx, ly - 1, Color("2e241d"))
					_disc(img, float(lx), float(ly + 2), 4.2, Color(0.98, 0.68, 0.76, 0.22 * glow_on))
					_fill_rect(img, lx - 1, ly, 3, 4, Color("f29db0"))
					_px(img, lx, ly + 1, Color("ffeaf0"))
			"tanabata":
				# Graceful green bamboo spray with 5-color tanzaku paper wish strips!
				var bm := Color("467a4e").lerp(Color("1a3322"), dk * 0.65)
				for i in 18:
					_px(img, bx + 4 - i / 3, by - i, bm)
				var strips := [Color("d95448"), Color("e8c454"), Color("5aa878"), Color("5c8ec9"), Color("c276b8")]
				for i in strips.size():
					var sx := bx + 2 - i * 2
					var sy := by - 15 + (i % 3) * 3
					_fill_rect(img, sx, sy, 2, 4, strips[i])
			"summer_matsuri":
				# Red & white festival chochin lanterns hanging from eave
				for i in 4:
					var lx := 10 + i * 11
					var ly := clampi(roundi(13.0 - float(lx) * 0.16) + 2, 5, 16)
					_disc(img, float(lx), float(ly + 2), 4.2, Color(1.0, 0.66, 0.34, 0.26 * glow_on))
					_fill_rect(img, lx - 1, ly, 3, 2, Color("cf4534"))
					_fill_rect(img, lx - 1, ly + 2, 3, 2, Color("f7ecd4"))
			"mid_autumn":
				# Tsukimi white dango pyramid & waving golden susuki pampas grass on right bank
				_fill_rect(img, bx - 4, by - 2, 9, 2, Color("7a5838"))
				_fill_rect(img, bx - 3, by - 4, 7, 2, Color("f7f1e1"))
				_fill_rect(img, bx - 2, by - 6, 5, 2, Color("fffaf0"))
				_px(img, bx, by - 7, Color("fffaf0"))
				for rx in [bx + 7, bx + 10, bx + 13]:
					for h in 9:
						_px(img, rx + (h / 4), by - h, Color("9a8652"))
					_fill_rect(img, rx + 2, by - 11, 2, 3, Color("ebe1c2"))
			"halloween":
				# Glowing carved jack-o'-lanterns along right bank & violet/amber eave lights
				for px in [bx - 6, bx + 2]:
					_disc(img, float(px), float(by - 2), 5.0, Color(1.0, 0.62, 0.18, 0.24 * glow_on))
					_fill_rect(img, px - 2, by - 4, 5, 4, Color("de7222"))
					_px(img, px, by - 5, Color("3c6838"))
					_px(img, px - 1, by - 3, Color("fff09e"))
					_px(img, px + 1, by - 3, Color("fff09e"))
				for lx in [14, 30, 44]:
					var ly := clampi(roundi(13.0 - float(lx) * 0.16) + 2, 5, 16)
					_fill_rect(img, lx - 1, ly, 3, 3, Color("e67e28") if lx != 30 else Color("8b5aa6"))
			"new_years_eve", "bonfire_feast":
				# Warm lakeside hearth bonfire with crackling embers & pond shimmer
				_disc(img, float(bx - 2), float(by - 3), 8.0, Color(1.0, 0.56, 0.22, 0.26 * glow_on))
				_fill_rect(img, bx - 5, by - 1, 7, 2, Color("5a3b24"))
				_fill_rect(img, bx - 4, by - 4, 5, 3, Color("e86426"))
				_fill_rect(img, bx - 3, by - 6, 3, 4, Color("ffd766"))
				_px(img, bx - 2, by - 7, Color("fff8c4"))
			"caravan_market":
				# Striped teal & ivory merchant pennant bunting under the eave
				for i in 5:
					var lx := 8 + i * 9
					var ly := clampi(roundi(13.0 - float(lx) * 0.16) + 1, 4, 15)
					_fill_rect(img, lx, ly, 5, 3, Color("3c7c78") if i % 2 == 0 else Color("e8cf94"))
			"lantern_night":
				# Floating golden sky lanterns reflected gently over the far mountains
				for lp in [[82, 22], [102, 16], [134, 28], [68, 32]]:
					_disc(img, float(lp[0]), float(lp[1]), 3.2, Color(1.0, 0.72, 0.28, 0.22 * glow_on))
					_fill_rect(img, lp[0] - 1, lp[1] - 1, 2, 3, Color("f7ad42"))
					_px(img, lp[0], lp[1], Color("fff3bd"))
			"starlight_watch":
				# Brass armillary silhouette on the right shore bank
				var br := Color("c9a252")
				_fill_rect(img, bx - 1, by - 7, 2, 7, br)
				_fill_rect(img, bx - 4, by - 11, 8, 1, br)
				_fill_rect(img, bx - 3, by - 13, 6, 1, br)
				_fill_rect(img, bx - 3, by - 9, 6, 1, br)
			_:
				# Solar-term subtle micro-decor when no major festival/event is active
				if term_decor == "wind_chime":
					# Hanging Edo glass furin wind-chime under eave
					var fx := 24
					var fy := 12
					_px(img, fx, fy - 1, Color("3c2d21"))
					_fill_rect(img, fx - 1, fy, 3, 3, Color("84c6d4"))
					_px(img, fx, fy, Color("e8fbff"))
					_fill_rect(img, fx, fy + 3, 2, 5, Color("c45440"))
				elif term_decor == "persimmon":
					# Strings of hanging autumn dried orange persimmons under eave
					for px in [16, 26, 36]:
						var py := clampi(roundi(13.0 - float(px) * 0.16) + 1, 5, 14)
						_fill_rect(img, px, py, 1, 6, Color("4d3b2c"))
						_fill_rect(img, px - 1, py + 1, 3, 2, Color("df7426"))
						_fill_rect(img, px - 1, py + 4, 3, 2, Color("cf621c"))
				elif term_decor == "plum":
					# Early spring red plum blossoms tucked near the right shore
					_fill_rect(img, bx - 2, by - 8, 2, 9, Color("47332a"))
					for pp in [Vector2i(bx - 3, by - 9), Vector2i(bx, by - 10), Vector2i(bx + 2, by - 7), Vector2i(bx - 4, by - 6)]:
						_px(img, pp.x, pp.y, Color("de6a7d"))
						_px(img, pp.x + 1, pp.y, Color("f7cfd6"))
				elif term_decor == "brazier" or term_decor == "yuzu_hearth":
					# Warm glowing winter charcoal brazier on the right bank
					_fill_rect(img, bx - 3, by - 3, 6, 4, Color("3f3c3e"))
					_disc(img, float(bx), float(by - 4), 4.0, Color(1.0, 0.52, 0.18, 0.22 * glow_on))
					_fill_rect(img, bx - 2, by - 4, 4, 1, Color("f06824"))
					_px(img, bx, by - 5, Color("ffcf5c"))

	func _draw() -> void:
		var s := size
		if s.x < 16.0 or s.y < 16.0:
			return
		if _backdrop_tex != null:
			draw_texture_rect(_backdrop_tex, Rect2(Vector2.ZERO, s), false)

		var px_sx := s.x / float(LW)
		var px_sy := s.y / float(LH)
		var t := _anim_t if motion_enabled else 0.0

		# Live clipped foreground micro-animations at exact 2x logical pixel grid
		# 1. Rain streaks
		if rain_rate > 0.05:
			var count := clampi(roundi(rain_rate * 26.0), 10, 54)
			var slant := wind * 7.0
			var rcol := Color(0.84, 0.90, 0.96, 0.42 if daylight.x < 0.5 else 0.34)
			for i in count:
				var seed_x := _hash2(i, 3, 1201) * float(LW + 16) - 8.0
				var speed := 46.0 + _hash2(i, 5, 1201) * 28.0
				var py := fposmod(_hash2(i, 7, 1201) * float(LH) + t * speed, float(LH + 10)) - 5.0
				var px := fposmod(seed_x + py * (slant / 38.0), float(LW))
				var p0 := Vector2(px * px_sx, py * px_sy)
				var p1 := Vector2((px + slant * 0.22) * px_sx, (py + 5.5) * px_sy)
				draw_line(p0, p1, rcol, maxf(1.0, px_sx * 0.55))

		# 2. Snowflakes
		if snow_rate > 0.05:
			var count := clampi(roundi(snow_rate * 28.0), 12, 56)
			for i in count:
				var seed_x := _hash2(i, 13, 1307) * float(LW)
				var speed := 11.0 + _hash2(i, 17, 1307) * 9.0
				var py := fposmod(_hash2(i, 19, 1307) * float(LH) + t * speed, float(LH))
				var drift := sin(t * 1.4 + float(i) * 1.7) * 3.0 + wind * py * 0.24
				var px := fposmod(seed_x + drift, float(LW))
				var sz_px := 2.0 if i % 4 == 0 else 1.0
				var scol := Color(0.98, 0.99, 1.0, 0.88 if daylight.x < 0.5 else 0.78)
				draw_rect(Rect2(floorf(px) * px_sx, floorf(py) * px_sy, sz_px * px_sx, sz_px * px_sy), scol)

		# 3. Hail pellets
		if hail_rate > 0.05:
			for i in 18:
				var px := fposmod(_hash2(i, 29, 1409) * float(LW) + t * wind * 24.0, float(LW))
				var py := fposmod(_hash2(i, 31, 1409) * float(LH) + t * 82.0, float(LH))
				draw_rect(Rect2(floorf(px) * px_sx, floorf(py) * px_sy, 1.5 * px_sx, 1.5 * px_sy), Color(0.88, 0.95, 1.0, 0.85))

		# 4. Summer night fireflies pulsing over the pond & shrine reeds
		var ff := float(phenomena.get("fireflies", 0.0))
		if ff > 0.15:
			for i in 10:
				var bx := 38.0 + _hash2(i, 41, 1511) * 114.0
				var by := 62.0 + _hash2(i, 43, 1511) * 32.0
				var px := bx + sin(t * 0.9 + float(i) * 2.1) * 5.0
				var py := by + cos(t * 1.1 + float(i) * 1.5) * 3.0
				var pulse := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.8 + float(i) * 1.9))
				draw_circle(Vector2(px * px_sx, py * px_sy), 3.6, Color(0.96, 0.94, 0.42, 0.22 * ff * pulse))
				draw_rect(Rect2(floorf(px) * px_sx, floorf(py) * px_sy, px_sx, px_sy), Color(1.0, 0.98, 0.66, 0.92 * ff * pulse))

		# 5. New-moon meteor streak (occasional crisp shooting star across upper sky)
		var mt := float(phenomena.get("meteors", 0.0))
		if mt > 0.18:
			var cycle := fposmod(t * 0.35, 3.2)
			if cycle < 0.75:
				var u := cycle / 0.75
				var sx := lerpf(132.0, 82.0, u)
				var sy := lerpf(12.0, 34.0, u)
				var alpha := sin(PI * u) * mt * 0.88
				draw_line(Vector2(sx * px_sx, sy * px_sy), Vector2((sx + 10.0) * px_sx, (sy - 4.4) * px_sy), Color(1.0, 0.97, 0.86, alpha), 1.4)

		# 6. Gentle drifting spring sakura petals or autumn maple leaves (clear/light wind days)
		if rain_rate < 0.1 and snow_rate < 0.1 and (season == 0 or season == 2):
			var pcol := Color("f5c6d0") if season == 0 else Color("d6692d")
			pcol.a = 0.72 if daylight.x < 0.5 else 0.42
			for i in 7:
				var px := fposmod(_hash2(i, 53, 1601) * float(LW) + t * (6.0 + wind * 14.0), float(LW))
				var py := fposmod(_hash2(i, 59, 1601) * float(LH) + t * 7.5 + sin(t * 2.0 + float(i)) * 2.0, float(LH))
				draw_rect(Rect2(floorf(px) * px_sx, floorf(py) * px_sy, px_sx, px_sy), pcol)

		# 7. Festival Christmas twinkling tree bulbs / Summer Matsuri distant fireworks
		if festival_id == "christmas":
			var bx := 146.0
			var by := 86.0
			var bulbs := [
				Vector2(bx - 2.0, by - 14.0), Vector2(bx + 2.0, by - 12.0),
				Vector2(bx - 4.0, by - 9.0), Vector2(bx + 1.0, by - 8.0),
				Vector2(bx + 4.0, by - 6.0), Vector2(bx - 3.0, by - 5.0),
			]
			var bcols := [Color("ffdf6b"), Color("f05646"), Color("7ce0a8"), Color("80c8ff")]
			for i in bulbs.size():
				var tw := 0.55 + 0.45 * sin(t * 3.2 + float(i) * 1.4)
				var bc: Color = bcols[i % bcols.size()]
				var p: Vector2 = bulbs[i]
				draw_circle(Vector2((p.x + 0.5) * px_sx, (p.y + 0.5) * px_sy), 2.8, Color(bc.r, bc.g, bc.b, 0.25 * tw))
				draw_rect(Rect2(p.x * px_sx, p.y * px_sy, px_sx, px_sy), Color(bc.r, bc.g, bc.b, 0.96 * tw))
		elif festival_id == "summer_matsuri" and daylight.x > 0.30:
			var fw_u := fposmod(t * 0.55, 1.0)
			var fw_a := sin(PI * fw_u) * 0.85
			var fcx := 86.0 * px_sx
			var fcy := 22.0 * px_sy
			var fr := (3.0 + fw_u * 9.0) * px_sx
			for k in 8:
				var ang := float(k) * TAU / 8.0
				var fp := Vector2(fcx + cos(ang) * fr, fcy + sin(ang) * fr)
				draw_rect(Rect2(fp.x, fp.y, px_sx, px_sy), Color(1.0, 0.82, 0.44, fw_a))

		# 8. Recessed Washi Passe-Partout Shadow Bevel (zero hard wireframe border!)
		draw_rect(Rect2(0.0, 0.0, s.x, 5.0), Color(0.14, 0.09, 0.05, 0.22))
		draw_rect(Rect2(0.0, 0.0, s.x, 2.0), Color(0.10, 0.06, 0.03, 0.28))
		draw_rect(Rect2(0.0, 0.0, 3.0, s.y), Color(0.14, 0.09, 0.05, 0.16))
		draw_rect(Rect2(s.x - 2.0, 0.0, 2.0, s.y), Color(0.14, 0.09, 0.05, 0.10))
		draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(1.0, 0.97, 0.90, 0.30))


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


## 9. Crisp 14x14 pixel mini-emblems for all 8 Major Festivals rendered at 1:1 NEAREST on calendar & forecast cells.
static func festival_mini_icon_texture(fest_id: String) -> ImageTexture:
	var key := "fest_mini_%s" % fest_id
	if _cache.has(key):
		return _cache[key]
	var S := 14
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_ink := Color("2e241c")
	var c_red := Color("b83a2c")
	var c_pink := Color("e07e94")
	var c_pink_hi := Color("fae0e6")
	var c_gold := Color("d4a23e")
	var c_gold_hi := Color("fff1b8")
	var c_pine := Color("2e6644")
	var c_bam := Color("5a8c4e")
	var c_amber := Color("df7524")
	var c_blue := Color("4b74ab")
	var c_ivory := Color("fbf6e8")

	match fest_id:
		"new_year":
			# Mini Kadomatsu (门松: emerald bamboo shoots + golden rope pot)
			_fill_rect(img, 3, 8, 8, 5, Color("8a6a40"))
			_fill_rect(img, 3, 9, 8, 1, c_gold)
			_fill_rect(img, 4, 3, 2, 5, c_bam)
			_fill_rect(img, 6, 1, 2, 7, c_bam.lightened(0.10))
			_fill_rect(img, 8, 4, 2, 4, c_bam)
			_px(img, 6, 1, c_ivory)
			_px(img, 4, 3, c_ivory)
			_fill_rect(img, 2, 7, 10, 1, c_pine)
		"hanami":
			# Cohesive 5-petal sakura blossom in rich mineral rose-pink for crisp legibility on washi
			var sk_edge := Color("c95472")
			var sk_body := Color("e68da4")
			var sk_hi := Color("f8cfd9")
			for p: Vector2i in [
				Vector2i(6, 1), Vector2i(7, 1), Vector2i(5, 2), Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2), Vector2i(5, 3), Vector2i(8, 3),
				Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(9, 4), Vector2i(10, 4), Vector2i(11, 4),
				Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(12, 5),
				Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(9, 6), Vector2i(10, 6), Vector2i(11, 6),
				Vector2i(3, 7), Vector2i(4, 7), Vector2i(9, 7), Vector2i(10, 7),
				Vector2i(2, 8), Vector2i(3, 8), Vector2i(4, 8), Vector2i(5, 8), Vector2i(8, 8), Vector2i(9, 8), Vector2i(10, 8), Vector2i(11, 8),
				Vector2i(2, 9), Vector2i(3, 9), Vector2i(4, 9), Vector2i(5, 9), Vector2i(8, 9), Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 9),
				Vector2i(3, 10), Vector2i(4, 10), Vector2i(5, 10), Vector2i(8, 10), Vector2i(9, 10), Vector2i(10, 10),
				Vector2i(4, 11), Vector2i(9, 11),
			]:
				var is_outer: bool = p.y == 1 or p.y == 11 or p.x <= 2 or p.x >= 11
				_px(img, p.x, p.y, sk_edge if is_outer else (sk_hi if (p.y in [2, 5] and p.x in [6, 7, 3, 10]) else sk_body))
			_fill_rect(img, 5, 4, 4, 5, sk_body)
			_fill_rect(img, 6, 5, 2, 2, c_gold_hi)
			_px(img, 6, 7, sk_edge)
			_px(img, 7, 7, sk_edge)
		"tanabata":
			# Bamboo branch with colorful tanzaku paper strips & gold star
			for i in 11:
				_px(img, 10 - i / 2, 12 - i, c_pine)
				_px(img, 11 - i / 2, 12 - i, c_bam)
			_fill_rect(img, 2, 4, 2, 4, c_red)
			_fill_rect(img, 5, 6, 2, 4, c_blue)
			_fill_rect(img, 8, 8, 2, 4, c_gold)
			_px(img, 4, 2, c_gold_hi)
			_px(img, 3, 2, c_gold)
			_px(img, 5, 2, c_gold)
			_px(img, 4, 1, c_gold)
			_px(img, 4, 3, c_gold)
		"summer_matsuri":
			# Festive blooming firework starburst in crimson & warm gold
			_fill_rect(img, 6, 6, 2, 2, c_gold_hi)
			for d in [
				Vector2i(0, -4), Vector2i(0, 4), Vector2i(-4, 0), Vector2i(4, 0),
				Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3),
			]:
				_px(img, 6 + d.x, 6 + d.y, c_red)
				_px(img, 6 + d.x / 2, 6 + d.y / 2, c_gold)
			for s in [Vector2i(6, 1), Vector2i(11, 4), Vector2i(1, 9), Vector2i(9, 11), Vector2i(3, 2)]:
				_px(img, s.x, s.y, c_gold_hi)
		"mid_autumn":
			# Golden full moon behind stacked ivory tsukimi dango & wooden tray
			_disc(img, 9.0, 4.5, 3.2, c_gold)
			_disc(img, 8.6, 4.0, 2.0, c_gold_hi)
			_fill_rect(img, 2, 10, 9, 2, Color("7d5936"))
			_fill_rect(img, 3, 8, 7, 2, c_ivory)
			_fill_rect(img, 4, 6, 5, 2, Color("fffcf2"))
			_px(img, 6, 5, Color("fffcf2"))
		"halloween":
			# Glowing carved orange jack-o'-lantern with green stem
			_fill_rect(img, 6, 2, 2, 2, c_pine)
			_fill_rect(img, 3, 4, 8, 8, c_amber)
			_fill_rect(img, 2, 5, 10, 6, c_amber)
			_fill_rect(img, 5, 4, 4, 8, Color("eb892a"))
			_fill_rect(img, 4, 6, 2, 2, c_gold_hi)
			_fill_rect(img, 8, 6, 2, 2, c_gold_hi)
			_fill_rect(img, 4, 9, 6, 1, c_gold_hi)
			_px(img, 5, 10, c_gold_hi)
			_px(img, 8, 10, c_gold_hi)
		"christmas":
			# Evergreen Christmas pine with gold star topper & twinkling bulbs
			_fill_rect(img, 6, 11, 2, 2, Color("664428"))
			_fill_rect(img, 2, 9, 10, 2, c_pine)
			_fill_rect(img, 3, 7, 8, 2, c_pine)
			_fill_rect(img, 4, 5, 6, 2, c_pine.lightened(0.06))
			_fill_rect(img, 5, 3, 4, 2, c_pine.lightened(0.10))
			_fill_rect(img, 6, 1, 2, 2, c_gold_hi)
			_px(img, 5, 2, c_gold)
			_px(img, 8, 2, c_gold)
			_px(img, 5, 5, c_red)
			_px(img, 8, 6, c_gold_hi)
			_px(img, 4, 8, Color("6ec6e8"))
			_px(img, 7, 9, c_red)
			_px(img, 9, 9, c_gold_hi)
		"new_years_eve":
			# Temple bronze bell (梵钟) with warm amber sparks
			_fill_rect(img, 5, 2, 4, 1, c_gold)
			_fill_rect(img, 4, 3, 6, 7, Color("485054"))
			_fill_rect(img, 3, 9, 8, 3, Color("383f42"))
			_fill_rect(img, 5, 5, 4, 1, c_gold)
			_fill_rect(img, 5, 8, 4, 1, c_gold)
			_px(img, 2, 4, c_gold_hi)
			_px(img, 11, 5, c_gold_hi)
			_px(img, 11, 11, c_amber)
		_:
			_disc(img, 6.5, 6.5, 3.0, c_red)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 9b. Crisp 24x24 seasonal woodblock seal stamp for Major Solar Term literary slips (立春/春分/立夏/夏至/立秋/秋分/立冬/冬至).
static func solar_term_stamp_texture(season: int) -> ImageTexture:
	var s := clampi(season, 0, 3)
	var key := "solar_term_stamp_24_%d" % s
	if _cache.has(key):
		return _cache[key]
	var W := 24
	var H := 24
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg_cols: Array[Color] = [Color("f2dfe2"), Color("dfece4"), Color("f2e4d2"), Color("dfe9f0")]
	var ink_cols: Array[Color] = [Color("b34d64"), Color("3e6e4e"), Color("b85b2c"), Color("3b6480")]
	var hi_cols: Array[Color] = [Color("fad4dc"), Color("86ba78"), Color("e8b24a"), Color("a6d2ec")]
	var bg: Color = bg_cols[s]
	var ink: Color = ink_cols[s]
	var hi: Color = hi_cols[s]
	_fill_rect(img, 3, 2, 18, 20, bg)
	_fill_rect(img, 2, 3, 20, 18, bg)
	_fill_rect(img, 3, 2, 18, 1, ink)
	_fill_rect(img, 3, 21, 18, 1, ink)
	_fill_rect(img, 2, 3, 1, 18, ink)
	_fill_rect(img, 21, 3, 1, 18, ink)
	match s:
		0:
			for pt: Vector2i in [Vector2i(12, 7), Vector2i(7, 11), Vector2i(17, 11), Vector2i(9, 16), Vector2i(15, 16)]:
				_disc(img, float(pt.x), float(pt.y), 2.5, ink)
				_disc(img, float(pt.x), float(pt.y), 1.3, hi)
			_disc(img, 12.0, 12.0, 2.0, Color("e6b84c"))
		1:
			_disc(img, 12.0, 10.5, 5.2, ink)
			_disc(img, 12.0, 10.5, 3.6, hi)
			_fill_rect(img, 11, 15, 2, 5, Color("6e4d2e"))
			_fill_rect(img, 9, 10, 6, 1, Color("faf4e4"))
		2:
			_disc(img, 12.0, 10.0, 5.0, ink)
			_fill_rect(img, 8, 9, 8, 4, hi)
			_fill_rect(img, 11, 14, 2, 5, ink)
			_px(img, 12, 6, bg)
			_px(img, 12, 7, bg)
		_:
			_fill_rect(img, 11, 5, 2, 14, ink)
			_fill_rect(img, 5, 11, 14, 2, ink)
			for k in range(-4, 5):
				_px(img, 12 + k, 12 + k, hi)
				_px(img, 12 + k, 12 - k, hi)
			_fill_rect(img, 11, 11, 2, 2, Color("fafcff"))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 9c. Crisp 14x14 pixel Teru Teru Bozu (晴天娃娃) glyph for Almanac Forecast prayer button & tomorrow row.
static func teru_bozu_icon_texture(mode: String) -> ImageTexture:
	var m := mode if mode in ["sunny", "rainy"] else "none"
	var key := "teru_bozu_14_%s" % m
	if _cache.has(key):
		return _cache[key]
	var S := 14
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_ink := Color("3b3127")
	var c_paper := Color("fbf6ea")
	var c_shade := Color("dfd5c0")
	var c_red := Color("c44234")
	var c_blue := Color("436b99")
	var c_hook := Color("a88446")

	if m == "none":
		# Quiet translucent paper-doll outline on a tiny brass eave hook
		_fill_rect(img, 6, 1, 2, 2, c_hook)
		var faint := Color(0.46, 0.39, 0.30, 0.58)
		_fill_rect(img, 5, 3, 4, 1, faint)
		_fill_rect(img, 4, 4, 1, 3, faint)
		_fill_rect(img, 9, 4, 1, 3, faint)
		_fill_rect(img, 5, 7, 4, 1, faint)
		_fill_rect(img, 4, 8, 1, 4, faint)
		_fill_rect(img, 9, 8, 1, 4, faint)
		_fill_rect(img, 5, 11, 4, 1, faint)
	elif m == "sunny":
		# Upright smiling Teru Teru Bozu with vermilion neck ribbon
		_fill_rect(img, 6, 0, 2, 2, c_hook)
		_fill_rect(img, 5, 2, 4, 1, c_ink)
		_fill_rect(img, 4, 3, 6, 4, c_paper)
		_px(img, 4, 3, c_ink)
		_px(img, 9, 3, c_ink)
		_px(img, 5, 4, c_ink)
		_px(img, 8, 4, c_ink)
		_fill_rect(img, 5, 7, 4, 1, c_red)
		_px(img, 9, 8, c_red)
		_fill_rect(img, 4, 8, 6, 4, c_paper)
		_fill_rect(img, 3, 10, 8, 2, c_paper)
		_fill_rect(img, 3, 12, 2, 1, c_shade)
		_fill_rect(img, 6, 12, 2, 1, c_shade)
		_fill_rect(img, 9, 12, 2, 1, c_shade)
	else:
		# Inverted rain-praying Teru Teru Bozu with indigo ribbon
		_fill_rect(img, 6, 0, 2, 2, c_hook)
		_fill_rect(img, 3, 2, 8, 2, c_paper)
		_fill_rect(img, 4, 4, 6, 3, c_paper)
		_fill_rect(img, 3, 2, 2, 1, c_shade)
		_fill_rect(img, 9, 2, 2, 1, c_shade)
		_fill_rect(img, 5, 7, 4, 1, c_blue)
		_px(img, 4, 6, c_blue)
		_fill_rect(img, 4, 8, 6, 4, c_paper)
		_px(img, 5, 10, c_ink)
		_px(img, 8, 10, c_ink)
		_fill_rect(img, 5, 12, 4, 1, c_ink)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 9d. Crisp 24x24 hand-carved woodblock seal stamp for the 5 Multi-Day Synoptic Weather Spells.
static func spell_stamp_texture(spell_id: String, collected: bool) -> ImageTexture:
	var key := "spell_stamp_24_%s_%d" % [spell_id, 1 if collected else 0]
	if _cache.has(key):
		return _cache[key]
	var W := 24
	var H := 24
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg := Color("f5eedc") if collected else Color(0.76, 0.70, 0.58, 0.14)
	var ink := Color("8b7d69")
	var hi := Color("b0a18a")
	if collected:
		match spell_id:
			"sakura_blizzard":
				bg = Color("f6e4e8")
				ink = Color("b65570")
				hi = Color("f7b8c9")
			"plum_rain":
				bg = Color("e2ede8")
				ink = Color("3c6e5c")
				hi = Color("86bfa9")
			"typhoon_transit":
				bg = Color("e1e9f0")
				ink = Color("385978")
				hi = Color("8fb4d6")
			"autumn_chill":
				bg = Color("f2e6d8")
				ink = Color("a6572e")
				hi = Color("e3a85c")
			_:
				bg = Color("e4edf4")
				ink = Color("436888")
				hi = Color("b8d9f0")
	_fill_rect(img, 3, 2, 18, 20, bg)
	_fill_rect(img, 2, 3, 20, 18, bg)
	var rim := ink if collected else Color(ink.r, ink.g, ink.b, 0.45)
	_fill_rect(img, 3, 2, 18, 1, rim)
	_fill_rect(img, 3, 21, 18, 1, rim)
	_fill_rect(img, 2, 3, 1, 18, rim)
	_fill_rect(img, 21, 3, 1, 18, rim)

	var fg := ink if collected else Color(ink.r, ink.g, ink.b, 0.48)
	var acc := hi if collected else Color(hi.r, hi.g, hi.b, 0.35)
	match spell_id:
		"sakura_blizzard":
			for pt: Vector2i in [Vector2i(7, 8), Vector2i(13, 7), Vector2i(16, 12), Vector2i(9, 15), Vector2i(15, 17)]:
				_fill_rect(img, pt.x, pt.y, 3, 2, fg)
				_px(img, pt.x + 1, pt.y, acc)
			for i in range(6):
				_px(img, 6 + i * 2, 18 - i, acc)
		"plum_rain":
			_disc(img, 10.0, 8.5, 3.2, fg)
			_disc(img, 14.5, 9.0, 2.8, fg)
			_fill_rect(img, 8, 9, 9, 2, acc)
			for rx in [7, 11, 15]:
				_px(img, rx, 13, fg)
				_px(img, rx - 1, 15, fg)
				_px(img, rx - 2, 17, acc)
		"typhoon_transit":
			_disc(img, 12.0, 12.0, 5.5, acc)
			_disc(img, 12.0, 12.0, 3.6, fg)
			_disc(img, 12.0, 12.0, 1.5, bg)
			_fill_rect(img, 6, 7, 7, 2, fg)
			_fill_rect(img, 11, 15, 7, 2, fg)
		"autumn_chill":
			_disc(img, 10.0, 12.0, 4.0, fg)
			_fill_rect(img, 8, 10, 4, 3, acc)
			_fill_rect(img, 10, 15, 1, 4, fg)
			_fill_rect(img, 16, 7, 1, 7, acc)
			_fill_rect(img, 13, 10, 7, 1, acc)
			_px(img, 16, 10, fg)
		_:
			for row in range(6):
				_fill_rect(img, 12 - row, 12 + row, row * 2 + 1, 1, fg if row >= 2 else acc)
			for sp: Vector2i in [Vector2i(7, 7), Vector2i(16, 8), Vector2i(11, 6), Vector2i(17, 13)]:
				_fill_rect(img, sp.x, sp.y, 2, 2, acc)
				_px(img, sp.x, sp.y, fg)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 10. Borderless hand-inked 24-hour diurnal temperature & daylight curve drawn directly onto washi,
## with tactile hover-scrubbing to inspect any hour's shichen + temperature with zero extra widgets.
class AlmanacThermalCurve extends Control:
	signal scrub_hour_changed(hour: int)
	signal scrub_changed(active: bool, minute: float, is_pinned: bool)
	const SHICHEN_BRANCHES := ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]

	var temp_curve := PackedFloat32Array()
	var sunrise_min := 360.0
	var sunset_min := 1080.0
	var now_min := 720.0
	var now_temp := 12.0
	var sunrise_text := "06:00"
	var sunset_text := "18:00"
	var is_today_curve := true
	var phenomena_windows: Array[Dictionary] = []
	var scrub_active := false
	var scrub_minute := -1.0
	var pinned := false
	var _last_scrub_hour := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_exited.connect(_on_mouse_exited)

	func _on_mouse_exited() -> void:
		if not pinned:
			clear_scrub()

	func set_data(p_curve: PackedFloat32Array, p_sr: float, p_ss: float, p_now_m: float, p_now_t: float, p_sr_txt: String, p_ss_txt: String) -> void:
		temp_curve = p_curve
		sunrise_min = p_sr
		sunset_min = p_ss
		now_min = clampf(p_now_m, 0.0, 1440.0)
		now_temp = p_now_t
		sunrise_text = p_sr_txt
		sunset_text = p_ss_txt
		queue_redraw()

	func set_is_today(value: bool) -> void:
		if is_today_curve != value:
			is_today_curve = value
			queue_redraw()

	func set_phenomena_windows(windows: Array) -> void:
		phenomena_windows.clear()
		for w_raw in windows:
			if w_raw is Dictionary:
				phenomena_windows.append((w_raw as Dictionary).duplicate())
		queue_redraw()

	func active_phenomena_at(minute: float) -> Array[String]:
		var names: Array[String] = []
		var m := clampf(minute, 0.0, 1440.0)
		for win: Dictionary in phenomena_windows:
			var s_m := float(win.get("start_min", -1.0))
			var e_m := float(win.get("end_min", -1.0))
			if m >= s_m and m <= e_m:
				var nm := String(win.get("name", ""))
				if not nm.is_empty() and not names.has(nm):
					names.append(nm)
		return names

	func set_scrub_minute(minute: float) -> void:
		scrub_active = true
		scrub_minute = clampf(minute, 0.0, 1440.0)
		_last_scrub_hour = clampi(int(floorf(scrub_minute / 60.0)), 0, 24)
		scrub_changed.emit(true, scrub_minute, pinned)
		queue_redraw()

	func pin_minute(minute: float) -> void:
		pinned = true
		scrub_active = true
		scrub_minute = clampf(minute, 0.0, 1440.0)
		_last_scrub_hour = clampi(int(floorf(scrub_minute / 60.0)), 0, 24)
		scrub_changed.emit(true, scrub_minute, true)
		queue_redraw()

	func unpin() -> void:
		if not pinned:
			return
		pinned = false
		scrub_active = false
		scrub_minute = -1.0
		_last_scrub_hour = -1
		scrub_changed.emit(false, -1.0, false)
		queue_redraw()

	func clear_scrub() -> void:
		var was_active := scrub_active or pinned or scrub_minute >= 0.0
		_last_scrub_hour = -1
		pinned = false
		scrub_active = false
		scrub_minute = -1.0
		if was_active:
			scrub_changed.emit(false, -1.0, false)
			queue_redraw()

	func sample_temp_at_minute(minute: float) -> float:
		if temp_curve.size() < 25:
			return now_temp
		var hr_f := clampf(minute / 60.0, 0.0, 24.0)
		var i0 := mini(23, int(floor(hr_f)))
		var frac := hr_f - float(i0)
		return lerpf(temp_curve[i0], temp_curve[i0 + 1], frac)

	static func _clock_label(minute: float) -> String:
		var m := posmod(roundi(minute), 1440)
		return "%02d:%02d" % [m / 60, m % 60]

	func _minute_from_x(px: float) -> float:
		var pad_l := 28.0
		var pad_r := 10.0
		var plot_w := maxf(40.0, size.x - pad_l - pad_r)
		var u := clampf((px - pad_l) / plot_w, 0.0, 1.0)
		return clampf(roundf(u * 144.0) * 10.0, 0.0, 1440.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var snapped := _minute_from_x(mb.position.x)
				if pinned and absf(snapped - scrub_minute) <= 20.0:
					unpin()
				else:
					pin_minute(snapped)
				accept_event()
				return
			if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and pinned:
				unpin()
				accept_event()
				return
		if event is InputEventMouseMotion:
			if pinned:
				return
			var mm := event as InputEventMouseMotion
			var snapped := _minute_from_x(mm.position.x)
			if not scrub_active or not is_equal_approx(scrub_minute, snapped):
				scrub_active = true
				scrub_minute = snapped
				var hr := clampi(int(floorf(snapped / 60.0)), 0, 24)
				if hr != _last_scrub_hour:
					_last_scrub_hour = hr
					scrub_hour_changed.emit(hr)
				scrub_changed.emit(true, snapped, false)
				queue_redraw()

	static func _temp_color(t_c: float) -> Color:
		if t_c <= 2.0:
			return Color("3d6485")
		if t_c <= 14.0:
			return Color("3d6485").lerp(Color("457a64"), clampf((t_c - 2.0) / 12.0, 0.0, 1.0))
		if t_c <= 24.0:
			return Color("457a64").lerp(Color("c48332"), clampf((t_c - 14.0) / 10.0, 0.0, 1.0))
		return Color("c48332").lerp(Color("a83b2b"), clampf((t_c - 24.0) / 10.0, 0.0, 1.0))

	func _draw() -> void:
		var s := size
		if s.x < 120.0 or s.y < 60.0 or temp_curve.size() < 25:
			return
		var f: Font = Typography.CAPTION
		var pad_l := 28.0
		var pad_r := 10.0
		var pad_t := 18.0
		var pad_b := 22.0
		var plot_w := maxf(40.0, s.x - pad_l - pad_r)
		var plot_h := maxf(24.0, s.y - pad_t - pad_b)

		var t_min := temp_curve[0]
		var t_max := temp_curve[0]
		for v in temp_curve:
			t_min = minf(t_min, v)
			t_max = maxf(t_max, v)
		var span := maxf(4.0, t_max - t_min)
		var lo_y := t_min - span * 0.14
		var hi_y := t_max + span * 0.16

		# 1. Whisper-light sunlit daytime wash between sunrise & sunset
		var sr_x := pad_l + clampf(sunrise_min / 1440.0, 0.0, 1.0) * plot_w
		var ss_x := pad_l + clampf(sunset_min / 1440.0, 0.0, 1.0) * plot_w
		draw_rect(Rect2(sr_x, pad_t, maxf(1.0, ss_x - sr_x), plot_h), Color(0.86, 0.74, 0.44, 0.10))
		draw_line(Vector2(sr_x, pad_t), Vector2(sr_x, pad_t + plot_h), Color(0.74, 0.56, 0.24, 0.34), 1.0)
		draw_line(Vector2(ss_x, pad_t), Vector2(ss_x, pad_t + plot_h), Color(0.74, 0.56, 0.24, 0.34), 1.0)

		# 2. Delicate horizontal ink baseline & high/low guide lines (zero outer rectangle frame)
		draw_line(Vector2(pad_l, pad_t + plot_h), Vector2(pad_l + plot_w, pad_t + plot_h), Color(0.36, 0.29, 0.20, 0.20), 1.0)
		draw_line(Vector2(pad_l, pad_t), Vector2(pad_l + plot_w, pad_t), Color(0.36, 0.29, 0.20, 0.09), 1.0)
		draw_line(Vector2(pad_l, pad_t + plot_h * 0.5), Vector2(pad_l + plot_w, pad_t + plot_h * 0.5), Color(0.36, 0.29, 0.20, 0.08), 1.0)

		# Left-margin high/low temperature ticks (avoid duplicate top/bottom tick when temperature is pinned constant)
		var ink_muted := Color("6e6251")
		if t_max - t_min < 0.5:
			draw_string(f, Vector2(0.0, pad_t + plot_h * 0.5 + 3.0), "%d°" % roundi(t_max), HORIZONTAL_ALIGNMENT_RIGHT, pad_l - 5.0, 10, ink_muted)
		else:
			draw_string(f, Vector2(0.0, pad_t + 4.0), "%d°" % roundi(t_max), HORIZONTAL_ALIGNMENT_RIGHT, pad_l - 5.0, 10, ink_muted)
			draw_string(f, Vector2(0.0, pad_t + plot_h + 3.0), "%d°" % roundi(t_min), HORIZONTAL_ALIGNMENT_RIGHT, pad_l - 5.0, 10, ink_muted)

		# 3. Soft translucent ink fill under curve + color-graded continuous thermal curve
		var pts := PackedVector2Array()
		pts.resize(25)
		for hr in 25:
			var x := pad_l + (float(hr) / 24.0) * plot_w
			var u := clampf((temp_curve[hr] - lo_y) / maxf(0.1, hi_y - lo_y), 0.0, 1.0)
			var y := pad_t + (1.0 - u) * plot_h
			pts[hr] = Vector2(x, y)

		for hr in 24:
			var p0 := pts[hr]
			var p1 := pts[hr + 1]
			var mid_t := (temp_curve[hr] + temp_curve[hr + 1]) * 0.5
			var col := _temp_color(mid_t)
			var poly := PackedVector2Array([p0, p1, Vector2(p1.x, pad_t + plot_h), Vector2(p0.x, pad_t + plot_h)])
			var fill_top := Color(col.r, col.g, col.b, 0.16)
			var fill_bot := Color(col.r, col.g, col.b, 0.02)
			draw_polygon(poly, PackedColorArray([fill_top, fill_top, fill_bot, fill_bot]))
			draw_line(p0, p1, col, 2.0, true)

		# 3b. Restrained single-track floor hairline marking key daily phenomenon windows (ultra-calm at rest, clarifies on scrub)
		if not phenomena_windows.is_empty():
			var by := pad_t + plot_h - 3.0
			var drawn_ids := {}
			for win: Dictionary in phenomena_windows:
				var pid := String(win.get("id", ""))
				if not drawn_ids.has(pid) and drawn_ids.size() >= 2:
					continue
				drawn_ids[pid] = true
				var s_x := pad_l + clampf(float(win.get("start_min", 0.0)) / 1440.0, 0.0, 1.0) * plot_w
				var e_x := pad_l + clampf(float(win.get("end_min", 0.0)) / 1440.0, 0.0, 1.0) * plot_w
				var p_x := pad_l + clampf(float(win.get("peak_min", 0.0)) / 1440.0, 0.0, 1.0) * plot_w
				var w_col := Color(String(win.get("color_hex", "5e9450")))
				var bw := maxf(3.0, e_x - s_x)
				var is_hit := scrub_active and scrub_minute >= float(win.get("start_min", 0.0)) and scrub_minute <= float(win.get("end_min", 0.0))
				draw_rect(Rect2(s_x, by, bw, 2.0), Color(w_col.r, w_col.g, w_col.b, 0.36 if is_hit else 0.16))
				draw_line(Vector2(s_x, by), Vector2(s_x + bw, by), Color(w_col.r, w_col.g, w_col.b, 0.72 if is_hit else 0.38), 1.0)
				draw_circle(Vector2(p_x, by + 0.8), 1.9 if is_hit else 1.3, Color(w_col.r, w_col.g, w_col.b, 0.90 if is_hit else 0.58), true, -1, true)

		# 4. Live current-time cinnabar marker & subtle vertical pointer (only on Today's curve)
		var cinnabar := Color("9c3e2e")
		if is_today_curve:
			var now_u := clampf(now_min / 1440.0, 0.0, 1.0)
			var now_x := pad_l + now_u * plot_w
			var now_tu := clampf((now_temp - lo_y) / maxf(0.1, hi_y - lo_y), 0.0, 1.0)
			var now_y := pad_t + (1.0 - now_tu) * plot_h
			draw_line(Vector2(now_x, pad_t), Vector2(now_x, pad_t + plot_h), Color(cinnabar.r, cinnabar.g, cinnabar.b, 0.14 if scrub_active else 0.24), 1.0)
			draw_circle(Vector2(now_x, now_y), 5.0, Color(cinnabar.r, cinnabar.g, cinnabar.b, 0.14 if scrub_active else 0.20), true, -1, true)
			draw_circle(Vector2(now_x, now_y), 2.8, Color(cinnabar.r, cinnabar.g, cinnabar.b, 0.65 if scrub_active else 1.0), true, -1, true)
			draw_circle(Vector2(now_x, now_y), 1.1, Color("fbf5e7"), true, -1, true)

		# 4b. Hover / pinned scrub probe (invisible at rest — crisp ink hairline, mineral bead & clock+temp+phenomenon readout)
		if scrub_active and scrub_minute >= 0.0:
			var su := clampf(scrub_minute / 1440.0, 0.0, 1.0)
			var sx := pad_l + su * plot_w
			var st := sample_temp_at_minute(scrub_minute)
			var stu := clampf((st - lo_y) / maxf(0.1, hi_y - lo_y), 0.0, 1.0)
			var sy := pad_t + (1.0 - stu) * plot_h
			var sc := cinnabar if pinned else _temp_color(st)
			draw_line(Vector2(sx, pad_t), Vector2(sx, pad_t + plot_h), Color(cinnabar.r, cinnabar.g, cinnabar.b, 0.44) if pinned else Color(0.24, 0.20, 0.16, 0.34), 1.2 if pinned else 1.0)
			draw_circle(Vector2(sx, sy), 6.2 if pinned else 5.6, Color(sc.r, sc.g, sc.b, 0.26 if pinned else 0.22), true, -1, true)
			draw_circle(Vector2(sx, sy), 3.3 if pinned else 3.1, sc, true, -1, true)
			draw_circle(Vector2(sx, sy), 1.2, Color("fbf5e7"), true, -1, true)
			var ph_hits := active_phenomena_at(scrub_minute)
			var ph_suffix := (" · " + ph_hits[0]) if not ph_hits.is_empty() else ""
			var readout := "%s · %.1f°C%s" % [_clock_label(scrub_minute), st, ph_suffix]
			var rw := f.get_string_size(readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var pin_pad := 10.0 if pinned else 0.0
			var pill_w := rw + 12.0 + pin_pad
			var pill_x := clampf(sx - pill_w * 0.5, pad_l, pad_l + plot_w - pill_w)
			var pill_y := 0.0
			draw_rect(Rect2(pill_x, pill_y + 1.0, pill_w, 15.0), Color(0.18, 0.13, 0.08, 0.12 if pinned else 0.09))
			draw_rect(Rect2(pill_x, pill_y, pill_w, 15.0), Color(0.992, 0.964, 0.906, 0.96) if pinned else Color(0.985, 0.962, 0.910, 0.94))
			draw_line(Vector2(pill_x + 1.0, pill_y + 14.5), Vector2(pill_x + pill_w - 1.0, pill_y + 14.5), Color(sc.r, sc.g, sc.b, 0.62 if pinned else 0.45), 1.4 if pinned else 1.2)
			if pinned:
				draw_circle(Vector2(pill_x + 7.0, pill_y + 7.5), 2.4, cinnabar, true, -1, true)
			draw_string(f, Vector2(pill_x + 6.0 + pin_pad, pill_y + 11.0), readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("2d261f"))

		# 5. Baseline labels: 0时, 日出, 日落, 24时 (clamped cleanly so they never overlap)
		var base_y := pad_t + plot_h + 13.0
		var gold_ink := Color("996f2a")
		var sr_lbl := "日出 " + sunrise_text.substr(0, 5)
		var ss_lbl := "日落 " + sunset_text.substr(0, 5)
		var sr_w := f.get_string_size(sr_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var ss_w := f.get_string_size(ss_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var end_lbl := "24时"
		var ew := f.get_string_size(end_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(f, Vector2(pad_l, base_y), "0时", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("948874"))
		var sr_lx := clampf(sr_x - sr_w * 0.5, pad_l + 24.0, pad_l + plot_w * 0.48 - sr_w)
		var ss_lx := clampf(ss_x - ss_w * 0.5, sr_lx + sr_w + 10.0, pad_l + plot_w - ew - ss_w - 8.0)
		draw_string(f, Vector2(sr_lx, base_y), sr_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gold_ink)
		draw_string(f, Vector2(ss_lx, base_y), ss_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, gold_ink)
		draw_string(f, Vector2(pad_l + plot_w - ew, base_y), end_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("948874"))


## 11. Crisp 16x8 pixel-art Japanese suyari-gasumi cloud ribbon watermark (rendered at 2x = 32x16 NEAREST)
## for distant >+7 calendar cells so unpredicted future dates feel poetic and composed rather than blank.
static func distant_cloud_watermark_texture() -> ImageTexture:
	var key := "distant_cloud_watermark_16x8"
	if _cache.has(key):
		return _cache[key]
	var W := 16
	var H := 8
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink_hi := Color(0.36, 0.30, 0.23, 0.24)
	var ink_mid := Color(0.36, 0.30, 0.23, 0.16)
	var ink_soft := Color(0.36, 0.30, 0.23, 0.10)
	# Classic Edo woodblock horizontal cloud band (霞雲): flat base + dual gentle billows
	_fill_rect(img, 5, 1, 4, 1, ink_hi)
	_fill_rect(img, 4, 2, 7, 1, ink_mid)
	_fill_rect(img, 2, 3, 12, 1, ink_mid)
	_fill_rect(img, 1, 4, 14, 1, ink_hi)
	_fill_rect(img, 3, 5, 10, 1, ink_soft)
	_fill_rect(img, 6, 6, 7, 1, ink_soft)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 12. Skeuomorphic Japanese desk-craft button StyleBox suite for Almanac controls.
## Harmonizes with CampCraftButtons: zero outer wireframe borders, stepped pixel chamfers,
## physical wood/glaze/cinnabar/washi materiality, cast AO shadows, specular top rims,
## hover micro-lift (-1px), and press micro-sink (+2px).
class AlmanacCraftButtonBox extends StyleBox:
	var kind := "wood_step" # "wood_step" | "today_hanko" | "forecast_tag" | "return_tag"
	var state := "normal" # "normal" | "hover" | "pressed" | "disabled"

	static func _stepped_rect(ci: RID, r: Rect2, col: Color, step := 2.0) -> void:
		if r.size.x <= step * 2.0 or r.size.y <= step * 2.0:
			RenderingServer.canvas_item_add_rect(ci, r, col)
			return
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + step, r.position.y, r.size.x - step * 2.0, r.size.y), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, r.position.y + step, r.size.x, r.size.y - step * 2.0), col)

	static func _draw_brass_pin(ci: RID, cx: float, cy: float, dark_mode := false) -> void:
		var px := floorf(cx)
		var py := floorf(cy)
		RenderingServer.canvas_item_add_rect(ci, Rect2(px - 1.0, py, 3.0, 3.0), Color(0.08, 0.05, 0.03, 0.34 if dark_mode else 0.22))
		RenderingServer.canvas_item_add_rect(ci, Rect2(px - 1.0, py - 1.0, 3.0, 3.0), Color("c49a4c"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(px - 1.0, py - 1.0, 1.0, 1.0), Color("f7e4a8"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(px + 1.0, py + 1.0, 1.0, 1.0), Color("7d5c24"))

	static func _draw_carved_corners(ci: RID, r: Rect2, col: Color, inset := 3.5, arm := 4.0) -> void:
		var x0 := r.position.x + inset
		var y0 := r.position.y + inset
		var x1 := r.end.x - inset
		var y1 := r.end.y - inset
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y0, arm, 1.2), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y0, 1.2, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - arm, y0, arm, 1.2), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - 1.2, y0, 1.2, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y1 - 1.2, arm, 1.2), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y1 - arm, 1.2, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - arm, y1 - 1.2, arm, 1.2), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - 1.2, y1 - arm, 1.2, arm), col)

	func _draw(ci: RID, rect: Rect2) -> void:
		var r := Rect2(rect.position.floor(), rect.size.floor())
		if r.size.x < 8.0 or r.size.y < 8.0:
			return
		var dy := 1.5 if state == "pressed" else (-1.0 if state == "hover" else 0.0)
		var body_r := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))

		if state == "disabled":
			var dr := Rect2(r.position + Vector2(0.0, 1.0), r.size - Vector2(0.0, 2.0))
			_stepped_rect(ci, dr, Color(0.86, 0.81, 0.71, 0.28), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(dr.position.x + 2.0, dr.position.y, dr.size.x - 4.0, 1.0), Color(0.32, 0.24, 0.16, 0.10))
			RenderingServer.canvas_item_add_rect(ci, Rect2(dr.position.x + 2.0, dr.end.y - 1.0, dr.size.x - 4.0, 1.0), Color(1.0, 0.98, 0.92, 0.42))
			return

		match kind:
			"forecast_tag":
				# Restrained pale hinoki-washi bookmark plaque (素雅桧木和纸书签牌) with subtle celadon edge & antique brass pin
				if state == "hover":
					_stepped_rect(ci, body_r.grow(1.0), Color(0.24, 0.44, 0.38, 0.08), 3.0)
				if state != "pressed":
					_stepped_rect(ci, Rect2(body_r.position + Vector2(0.0, 1.8), body_r.size), Color(0.20, 0.16, 0.10, 0.14), 2.0)
				var base_c := Color("ece8dc") if state == "normal" else (Color("f5f1e6") if state == "hover" else Color("dfd9ca"))
				_stepped_rect(ci, body_r, base_c, 2.0)
				# Whisper-soft celadon mineral top glaze & woodgrain sheen
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y + 1.5, body_r.size.x - 4.0, body_r.size.y - 3.5), Color(0.22, 0.44, 0.38, 0.07 if state == "normal" else 0.11))
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y, body_r.size.x - 4.0, 1.2), Color(1.0, 0.99, 0.96, 0.80))
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.end.y - 1.8, body_r.size.x - 4.0, 1.8), Color(0.26, 0.42, 0.37, 0.24))
				_draw_brass_pin(ci, body_r.position.x + 7.5, body_r.position.y + body_r.size.y * 0.5, false)
			"return_tag":
				# Restrained warm hinoki & washi return plaque (原木宣纸回签牌) with right brass pin
				if state == "hover":
					_stepped_rect(ci, body_r.grow(1.0), Color(0.76, 0.62, 0.36, 0.10), 3.0)
				if state != "pressed":
					_stepped_rect(ci, Rect2(body_r.position + Vector2(0.0, 1.8), body_r.size), Color(0.20, 0.14, 0.08, 0.13), 2.0)
				var base_c := Color("f0e7d4") if state == "normal" else (Color("f8f0df") if state == "hover" else Color("e2d7be"))
				_stepped_rect(ci, body_r, base_c, 2.0)
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y, body_r.size.x - 4.0, 1.2), Color(1.0, 0.99, 0.95, 0.84))
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.end.y - 1.8, body_r.size.x - 4.0, 1.8), Color(0.56, 0.46, 0.32, 0.24))
				_draw_brass_pin(ci, body_r.end.x - 8.5, body_r.position.y + body_r.size.y * 0.5, false)
			"today_hanko":
				# Restrained blush-cinnabar carved washi seal (浅朱宣纸小印) — zero heavy red block, echoes Today's seal!
				if state == "hover":
					_stepped_rect(ci, body_r.grow(1.0), Color(0.78, 0.32, 0.22, 0.10), 3.0)
				if state != "pressed":
					_stepped_rect(ci, Rect2(body_r.position + Vector2(0.0, 1.8), body_r.size), Color(0.24, 0.12, 0.08, 0.14), 2.0)
				var base_c := Color("f5e9dc") if state == "normal" else (Color("faf0e4") if state == "hover" else Color("ead7c6"))
				_stepped_rect(ci, body_r, base_c, 2.0)
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y + 1.5, body_r.size.x - 4.0, body_r.size.y - 3.5), Color(0.68, 0.26, 0.18, 0.06 if state == "normal" else 0.10))
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y, body_r.size.x - 4.0, 1.2), Color(1.0, 0.98, 0.94, 0.84))
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.end.y - 1.8, body_r.size.x - 4.0, 1.8), Color(0.62, 0.24, 0.18, 0.22))
				_draw_carved_corners(ci, body_r, Color(0.62, 0.24, 0.18, 0.62 if state == "hover" else 0.46), 3.0, 4.0)
			_:
				# Quiet warm hinoki keycap (温润浅桧木小钮) for ‹ / ›
				if state == "hover":
					_stepped_rect(ci, body_r.grow(1.0), Color(0.74, 0.60, 0.36, 0.08), 2.0)
				if state != "pressed":
					_stepped_rect(ci, Rect2(body_r.position + Vector2(0.0, 1.6), body_r.size), Color(0.20, 0.14, 0.08, 0.13), 2.0)
				var base_c := Color("efe6d3") if state == "normal" else (Color("f8f0df") if state == "hover" else Color("e0d4ba"))
				_stepped_rect(ci, body_r, base_c, 2.0)
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y, body_r.size.x - 4.0, 1.2), Color(1.0, 0.99, 0.95, 0.82))
				RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.end.y - 1.8, body_r.size.x - 4.0, 1.8), Color(0.56, 0.46, 0.32, 0.24))
