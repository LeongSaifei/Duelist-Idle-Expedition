@tool
extends RefCounted
## High-craft 560x350 Residence Hall interior compositor ("居所室内").
## Composites offline-crafted pixel-art interiors (room_floor1/2/3.png + stair/tansu overlays)
## over live seasonal & daylight exterior vistas (courtyard garden, Mt. Fuji Marumado, attic sky),
## rendered at exact 2x TEXTURE_FILTER_NEAREST on 1120x700.

const InteriorStage = preload("res://scripts/views/shared/rendering/interior_stage_base.gd")
const DUSK_TINT := Vector4(1.06, 0.90, 0.78, 0.42)
const NIGHT_TINT := Vector4(0.52, 0.58, 0.76, 0.65)
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const W := 560
const H := 350
const Calendar := preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")

const ROOM_F1_TEX: Texture2D = preload("res://assets/residence/interior/room_floor1.png")
const ROOM_F2_TEX: Texture2D = preload("res://assets/residence/interior/room_floor2.png")
const ROOM_F3_TEX: Texture2D = preload("res://assets/residence/interior/room_floor3.png")
const STAIR_UP_TEX: Texture2D = preload("res://assets/residence/interior/room_stair_up.png")
const TOP_RIGHT_TEX: Texture2D = preload("res://assets/residence/interior/room_top_right.png")

const BEAM_DEEP := Color("261911")
const BEAM_DARK := Color("422c1d")
const PLASTER_LO := Color("d1c3a5")
const GOLD_DARK := Color("946d29")
const GOLD_HI := Color("f5dc8e")
const PINE_DARK := Color("243a28")
const PINE_MID := Color("3c5e40")
const PINE_HI := Color("638c60")
const SAKURA_DARK := Color("964e5e")
const SAKURA_MID := Color("d98c9c")
const SAKURA_HI := Color("f7c8d1")
const MAPLE_DARK := Color("78281a")
const MAPLE_MID := Color("c25236")
const MAPLE_HI := Color("eb834f")
const SNOW_HI := Color("eef4f8")

static var _cache := {}
static var _base_imgs := {}


static func get_room_texture(floor_idx: int, tier: int, day_bucket: int, season: int, has_up_stairs: bool, moon_phase := 0.5) -> ImageTexture:
	var f := clampi(floor_idx, 0, 2)
	var t := clampi(tier, 0, 4)
	var db := clampi(day_bucket, 0, 2) # 0 = day, 1 = dusk/dawn, 2 = night
	var s := clampi(season, 0, 3)
	var mp := fposmod(moon_phase, 1.0)
	var mp_q := (roundi(mp * 16.0) % 16) if db == 2 else 0
	var key := "%d_%d_%d_%d_%d_%d" % [f, t, db, s, 1 if has_up_stairs else 0, mp_q]
	if _cache.has(key):
		return _cache[key]
	var img := _compose_room(f, t, db, s, has_up_stairs, mp)
	var tex := ImageTexture.create_from_image(img)
	if _cache.size() > 96:
		_cache.clear()
	_cache[key] = tex
	return tex


static func _base_image(key: String, tex: Texture2D) -> Image:
	if _base_imgs.has(key):
		return _base_imgs[key]
	var img: Image = tex.get_image()
	if img != null and img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	_base_imgs[key] = img
	return img


static func _sky_gradient(img: Image, x: int, y: int, w: int, h: int, db: int, moon_phase := 0.5) -> void:
	var top_c := Color("6fa4bd") if db == 0 else (Color("52436b") if db == 1 else Color("111b33"))
	var mid_c := Color("b0d2d9") if db == 0 else (Color("b8736c") if db == 1 else Color("1c2c4d"))
	var bot_c := Color("e6f0e6") if db == 0 else (Color("f0ad70") if db == 1 else Color("2b3e63"))
	var bands := 14
	for b in range(bands):
		var y0 := y + int((b * h) / float(bands))
		var y1 := y + int(((b + 1) * h) / float(bands))
		var frac := float(b) / float(bands - 1)
		var c := top_c.lerp(mid_c, frac * 2.0) if frac < 0.5 else mid_c.lerp(bot_c, (frac - 0.5) * 2.0)
		PixelPainter.rect(img, x, y0, w, maxi(1, y1 - y0), c)
	if db == 2:
		var moon_lum := 0.5 * (1.0 - cos(fposmod(moon_phase, 1.0) * TAU))
		for st in [
			Vector2i(18, 12), Vector2i(44, 22), Vector2i(76, 10), Vector2i(108, 26),
			Vector2i(32, 36), Vector2i(92, 16), Vector2i(62, 30), Vector2i(136, 16), Vector2i(158, 28),
		]:
			if st.x < w - 4 and st.y < h - 4:
				PixelPainter.pixel(img, x + st.x, y + st.y, Color("fff8e0") if moon_lum < 0.35 else Color("f7f1d7"))
				if st.x % 4 == 0:
					PixelPainter.pixel(img, x + st.x - 1, y + st.y, Color("c4d4f0") if moon_lum < 0.35 else Color("a9bde0"))
					PixelPainter.pixel(img, x + st.x + 1, y + st.y, Color("c4d4f0") if moon_lum < 0.35 else Color("a9bde0"))
		if w > 54 and h > 36:
			var mx := x + w - 28
			var my := y + 18
			var halo_c := top_c.lerp(Color("9db5dc"), lerpf(0.06, 0.34, moon_lum))
			var dark_moon_c := top_c.lerp(Color("2c3e5e"), 0.52)
			var moon_r := 7.0
			for dy in range(-10, 11):
				for dx in range(-10, 11):
					var d2 := dx * dx + dy * dy
					if d2 <= 100 and d2 > 49:
						if moon_lum > 0.12:
							PixelPainter.pixel(img, mx + dx, my + dy, halo_c)
					elif d2 <= 49:
						var u := float(dx) / moon_r
						var v := float(dy) / moon_r
						var lit: float = Calendar.moon_lit_at(u, v, moon_phase)
						if lit > 0.02:
							PixelPainter.pixel(img, mx + dx, my + dy, Color("fff8dc") if lit > 0.45 else Color("e8dcb2"))
						else:
							PixelPainter.pixel(img, mx + dx, my + dy, dark_moon_c)


static func _draw_floor1_vista(img: Image, db: int, season: int, moon_phase := 0.5) -> void:
	# Doorway vista opening: x=192..324, y=68..162
	var ox := 192
	var oy := 68
	var ow := 132
	var oh := 94
	_sky_gradient(img, ox, oy, ow, oh, db, moon_phase)

	# Soft sunlit clouds (day/dusk)
	if db < 2:
		var cl_hi := Color("f7f8f5") if db == 0 else Color("f7d4a8")
		var cl_lo := Color("d9e6e3") if db == 0 else Color("d69d85")
		for cl in [Vector3i(ox + 18, oy + 20, 26), Vector3i(ox + 72, oy + 14, 30)]:
			PixelPainter.rect(img, cl.x, cl.y, cl.z, 5, cl_lo)
			PixelPainter.rect(img, cl.x + 3, cl.y - 3, cl.z - 6, 5, cl_hi)

	InteriorStage.mark_window(img, Rect2i(ox, oy, ow, oh), true)
	# 3 atmospheric mountain ridge layers
	var far_hill := Color("9bb0ab") if db == 0 else (Color("8c6c7c") if db == 1 else Color("243452"))
	var mid_hill := Color("769186") if db == 0 else (Color("735262") if db == 1 else Color("1c2942"))
	var near_hill := Color("557363") if db == 0 else (Color("5c424f") if db == 1 else Color("162136"))
	for hx in range(ow):
		var fh := roundi(36.0 + sin(float(hx) * 0.045) * 9.0 + cos(float(hx) * 0.09) * 3.0)
		PixelPainter.rect(img, ox + hx, oy + oh - fh, 1, fh, far_hill)
		var mh := roundi(25.0 + sin(float(hx) * 0.062 + 1.4) * 6.0 + cos(float(hx) * 0.13) * 2.0)
		PixelPainter.rect(img, ox + hx, oy + oh - mh, 1, mh, mid_hill)
		var nh := roundi(16.0 + sin(float(hx) * 0.085 + 2.8) * 4.0)
		PixelPainter.rect(img, ox + hx, oy + oh - nh, 1, nh, near_hill)

	# Courtyard white-plaster compound wall with black tile coping (瓦塀)
	var wall_y := 142
	PixelPainter.rect(img, ox, wall_y, ow, 18, InteriorStage.shade_environment(PLASTER_LO, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, ox, wall_y - 4, ow, 4, InteriorStage.shade_environment(Color("353c45"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, ox, wall_y - 4, ow, 1, InteriorStage.shade_environment(Color("66717e"), db, DUSK_TINT, NIGHT_TINT))
	if season == 3:
		PixelPainter.rect(img, ox, wall_y - 5, ow, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
	for px in range(ox + 14, ox + ow, 28):
		PixelPainter.rect(img, px, wall_y, 2, 18, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))

	# Detailed gnarled seasonal garden tree (right side of courtyard vista)
	var leaf_d := InteriorStage.shade_environment(PINE_DARK if season == 1 else (SAKURA_DARK if season == 0 else (MAPLE_DARK if season == 2 else PINE_DARK)), db, DUSK_TINT, NIGHT_TINT)
	var leaf_m := InteriorStage.shade_environment(PINE_MID if season == 1 else (SAKURA_MID if season == 0 else (MAPLE_MID if season == 2 else PINE_MID)), db, DUSK_TINT, NIGHT_TINT)
	var leaf_h := InteriorStage.shade_environment(PINE_HI if season == 1 else (SAKURA_HI if season == 0 else (MAPLE_HI if season == 2 else SNOW_HI)), db, DUSK_TINT, NIGHT_TINT)
	var tx_base := ox + ow - 26
	var trunk_d := InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT)
	var trunk_m := InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, tx_base, oy + 32, 8, wall_y - (oy + 32), trunk_d)
	PixelPainter.rect(img, tx_base + 1, oy + 32, 3, wall_y - (oy + 32), trunk_m)
	PixelPainter.rect(img, tx_base - 16, oy + 28, 18, 4, trunk_d)
	PixelPainter.rect(img, tx_base + 6, oy + 24, 14, 3, trunk_d)
	for blob in [
		Vector3i(tx_base - 14, oy + 26, 17),
		Vector3i(tx_base + 4, oy + 18, 19),
		Vector3i(tx_base + 14, oy + 28, 15),
		Vector3i(tx_base - 24, oy + 34, 13),
		Vector3i(tx_base - 4, oy + 33, 15),
	]:
		var bx: int = int(blob.x)
		var by: int = int(blob.y)
		var br: int = int(blob.z)
		for dy in range(-br, br + 1):
			for dx in range(-br, br + 1):
				var dist2 := dx * dx + dy * dy
				var jag := ((bx + dx) * 13 + (by + dy) * 7) & 3
				if dist2 <= br * br - jag * 8:
					var px := bx + dx
					var py := by + dy
					if px >= ox and px < ox + ow and py >= oy and py < wall_y + 2:
						var c := leaf_h if (dy < -br / 3.0 or (dy < 0 and jag == 0)) else (leaf_d if dy > br / 3.0 else leaf_m)
						PixelPainter.pixel(img, px, py, c)

	# Carved Yukimi-doro Stone Garden Lantern (left side of vista)
	var lx := ox + 26
	var ly := wall_y - 26
	var st_d := InteriorStage.shade_environment(Color("5e5952"), db, DUSK_TINT, NIGHT_TINT)
	var st_m := InteriorStage.shade_environment(Color("8a8479"), db, DUSK_TINT, NIGHT_TINT)
	var st_h := InteriorStage.shade_environment(Color("b5aea0"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, lx - 9, ly + 2, 18, 4, st_m)
	PixelPainter.rect(img, lx - 8, ly + 2, 16, 1, st_h)
	PixelPainter.rect(img, lx - 5, ly, 10, 2, st_h)
	if season == 3:
		PixelPainter.rect(img, lx - 7, ly - 1, 14, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, lx - 5, ly + 6, 10, 8, st_d)
	PixelPainter.rect(img, lx - 3, ly + 7, 6, 6, Color("ffd77a") if db >= 1 else InteriorStage.shade_environment(Color("bdb4a2"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, lx - 7, ly + 14, 14, 3, st_m)
	PixelPainter.rect(img, lx - 3, ly + 17, 6, 9, st_d)
	PixelPainter.rect(img, lx - 1, ly + 17, 2, 9, st_m)
	InteriorStage.mark_window(img, Rect2i(ox, oy, ow, oh))


static func _draw_floor2_vista(img: Image, db: int, season: int, moon_phase := 0.5) -> void:
	# Circular Marumado window vista: cx=262, cy=115, r=44
	var cx := 262
	var cy := 115
	var r := 44
	var top_c := Color("6fa4bd") if db == 0 else (Color("52436b") if db == 1 else Color("111b33"))
	var mid_c := Color("b0d2d9") if db == 0 else (Color("b8736c") if db == 1 else Color("1c2c4d"))
	var bot_c := Color("e6f0e6") if db == 0 else (Color("f0ad70") if db == 1 else Color("2b3e63"))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r:
				continue
			var frac := float(dy + r) / float(r * 2)
			var col := top_c.lerp(mid_c, frac * 2.0) if frac < 0.5 else mid_c.lerp(bot_c, (frac - 0.5) * 2.0)
			col.a = 235.0 / 255.0
			# Sweeping concave Mt. Fuji volcanic silhouette (woodblock aesthetic, NOT a rigid triangle!)
			var nx := absf(float(dx)) / 42.0
			var fuji_h := 34.0 * exp(-nx * nx * 2.4)
			var ridge_y := 34.0 - fuji_h
			if float(dy) >= ridge_y and fuji_h > 3.0:
				var f_base := Color("4f627d") if db < 2 else Color("1b273d")
				var f_mist := Color("8ca3b5") if db == 0 else (Color("9e7985") if db == 1 else Color("263654"))
				var mist_t := clampf((float(dy) - ridge_y) / 30.0, 0.0, 1.0)
				col = f_base.lerp(f_mist, mist_t * 0.65)
				# Jagged woodblock snow cap
				var snow_edge := ridge_y + 8.5 + sin(float(dx) * 0.75) * 2.2
				if float(dy) <= snow_edge and absf(float(dx)) < 14.0:
					col = Color("f4f8fc") if db == 0 else (Color("fce2cf") if db == 1 else Color("98acc9"))
				col.a = 245.0 / 255.0
			# Misty dark pine foothills at bottom of window
			var pine_y := 30.0 - sin(float(dx) * 0.14 + 0.8) * 3.5
			if float(dy) >= pine_y:
				col = InteriorStage.shade_environment(PINE_DARK, db, DUSK_TINT, NIGHT_TINT)
				col.a = 245.0 / 255.0
			PixelPainter.pixel(img, cx + dx, cy + dy, col)
	# Crisp night stars & phase-accurate moon inside upper-right sky of Marumado (db == 2)
	if db == 2:
		var moon_lum := 0.5 * (1.0 - cos(fposmod(moon_phase, 1.0) * TAU))
		for st: Vector2i in [Vector2i(-14, -26), Vector2i(2, -32), Vector2i(-24, -10), Vector2i(28, -8), Vector2i(-6, -18), Vector2i(14, -30)]:
			var sx: int = cx + st.x
			var sy: int = cy + st.y
			if st.x * st.x + st.y * st.y <= (r - 3) * (r - 3):
				PixelPainter.pixel(img, sx, sy, Color("fff8e0", 240.0 / 255.0) if moon_lum < 0.35 else Color("f7f1d7", 240.0 / 255.0))
		var mx := cx + 16
		var my := cy - 18
		var halo_c := top_c.lerp(Color("9db5dc"), lerpf(0.06, 0.34, moon_lum))
		halo_c.a = 238.0 / 255.0
		var dark_moon_c := top_c.lerp(Color("2c3e5e"), 0.52)
		dark_moon_c.a = 240.0 / 255.0
		var moon_r := 6.0
		for mdy in range(-8, 9):
			for mdx in range(-8, 9):
				var px := mx + mdx
				var py := my + mdy
				if (px - cx) * (px - cx) + (py - cy) * (py - cy) > (r - 2) * (r - 2):
					continue
				var d2 := mdx * mdx + mdy * mdy
				if d2 <= 64 and d2 > 36:
					if moon_lum > 0.12:
						PixelPainter.pixel(img, px, py, halo_c)
				elif d2 <= 36:
					var lit: float = Calendar.moon_lit_at(float(mdx) / moon_r, float(mdy) / moon_r, moon_phase)
					if lit > 0.02:
						var mc := Color("fff8dc") if lit > 0.45 else Color("e8dcb2")
						mc.a = 245.0 / 255.0
						PixelPainter.pixel(img, px, py, mc)
					else:
						PixelPainter.pixel(img, px, py, dark_moon_c)
	# Organic overhanging seasonal branch curving across upper-left window edge (strictly inside circular cutout)
	var b_leaf := InteriorStage.shade_environment(SAKURA_HI if season == 0 else (MAPLE_HI if season == 2 else (SNOW_HI if season == 3 else PINE_HI)), db, DUSK_TINT, NIGHT_TINT)
	var b_leaf_m := InteriorStage.shade_environment(SAKURA_MID if season == 0 else (MAPLE_MID if season == 2 else PINE_MID), db, DUSK_TINT, NIGHT_TINT)
	var b_wood := InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT)
	b_leaf.a = 245.0 / 255.0
	b_leaf_m.a = 245.0 / 255.0
	b_wood.a = 245.0 / 255.0
	for step in range(22):
		var bx := cx - 42 + step
		var by := cy - 18 - int(sin(float(step) * 0.16) * 5.0)
		for oy_b in 2:
			for ox_b in 2:
				var px := bx + ox_b
				var py := by + oy_b
				if (px - cx) * (px - cx) + (py - cy) * (py - cy) <= r * r:
					PixelPainter.pixel(img, px, py, b_wood)
	for cl: Vector3i in [Vector3i(cx - 32, cy - 23, 7), Vector3i(cx - 22, cy - 26, 6), Vector3i(cx - 28, cy - 16, 5)]:
		for dy in range(-cl.z, cl.z + 1):
			for dx in range(-cl.z, cl.z + 1):
				if dx * dx + dy * dy <= cl.z * cl.z:
					var px: int = cl.x + dx
					var py: int = cl.y + dy
					if (px - cx) * (px - cx) + (py - cy) * (py - cy) <= r * r:
						PixelPainter.pixel(img, px, py, b_leaf if dy < 0 else b_leaf_m)


static func _draw_floor3_vista(img: Image, db: int, moon_phase := 0.5) -> void:
	# Wide Attic Skylight: x=176..356, y=64..132
	var sx := 176
	var sy := 64
	var sw := 180
	var sh := 68
	_sky_gradient(img, sx, sy, sw, sh, db, moon_phase)
	if db < 2:
		# Sculpted multi-lobed cumulus clouds with sunlit crests & warm/cool undersides
		var cl_hi := Color("fbfcf8") if db == 0 else Color("fce0b6")
		var cl_md := Color("e6eff0") if db == 0 else Color("eba888")
		var cl_lo := Color("c7dae0") if db == 0 else Color("ba7875")
		for cloud in [
			[Vector3i(sx + 34, sy + 24, 11), Vector3i(sx + 46, sy + 20, 13), Vector3i(sx + 58, sy + 24, 9), Vector3i(sx + 24, sy + 26, 8)],
			[Vector3i(sx + 122, sy + 34, 10), Vector3i(sx + 134, sy + 30, 12), Vector3i(sx + 146, sy + 34, 9)],
		]:
			var lobes: Array = cloud
			for lb in lobes:
				var v: Vector3i = lb
				for dy in range(-v.z, v.z + 1):
					for dx in range(-v.z, v.z + 1):
						if dx * dx + int(dy * 1.65) * int(dy * 1.65) <= v.z * v.z:
							var px := v.x + dx
							var py := v.y + dy
							if px < sx or px >= sx + sw or py < sy or py >= sy + sh - 12:
								continue
							var col := cl_hi if dy < -v.z / 3 else (cl_md if dy < v.z / 4 else cl_lo)
							PixelPainter.pixel(img, px, py, col)
	InteriorStage.mark_window(img, Rect2i(sx, sy, sw, sh), true)
	# Distant silhouetted temple roofline & misty horizon band at bottom of skylight
	var hor_c := Color("8aa8ad") if db == 0 else (Color("7d5563") if db == 1 else Color("17233b"))
	for hx in range(sw):
		var hh := roundi(10.0 + sin(float(hx) * 0.04) * 3.5 + cos(float(hx) * 0.09) * 1.5)
		PixelPainter.rect(img, sx + hx, sy + sh - hh, 1, hh, hor_c)
	if db < 2:
		# Tiny distant silhouette geese gliding across the dusk/day sky
		var bird_c := Color("4f646e") if db == 0 else Color("4a3342")
		for bp in [Vector2i(sx + 92, sy + 22), Vector2i(sx + 100, sy + 26), Vector2i(sx + 107, sy + 21)]:
			PixelPainter.pixel(img, bp.x, bp.y, bird_c)
			PixelPainter.pixel(img, bp.x - 1, bp.y - 1, bird_c)
			PixelPainter.pixel(img, bp.x + 1, bp.y - 1, bird_c)
	InteriorStage.mark_window(img, Rect2i(sx, sy, sw, sh))


static func _apply_interior_daylight(img: Image, db: int, floor_idx: int) -> void:
	if db == 0:
		return
	var tint := Color(1.03, 0.90, 0.78) if db == 1 else Color(0.56, 0.62, 0.78)
	var strength := 0.36 if db == 1 else 0.56
	# Skip exterior vista opening so sky/garden retains its own exact daylight palette
	for y in range(H):
		for x in range(W):
			if floor_idx == 0 and x >= 193 and x < 323 and y >= 70 and y < 158:
				continue
			if floor_idx == 1 and (x - 262) * (x - 262) + (y - 115) * (y - 115) <= 42 * 42:
				continue
			if floor_idx >= 2 and x >= 176 and x < 356 and y >= 64 and y < 132:
				continue
			var src := img.get_pixel(x, y)
			# Preserve glowing hibachi embers on 1F night/dusk!
			if floor_idx == 0 and x >= 400 and x <= 428 and y >= 153 and y <= 165 and src.r > 0.65:
				continue
			var shaded := Color(src.r * tint.r, src.g * tint.g, src.b * tint.b, src.a)
			img.set_pixel(x, y, src.lerp(shaded, strength))


static func _compose_room(floor_idx: int, tier: int, db: int, season: int, has_up_stairs: bool, moon_phase := 0.5) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color("261911"))

	# 1. Paint live seasonal + daylight vista behind the transparent window/doorway cutout
	if floor_idx == 0:
		_draw_floor1_vista(img, db, season, moon_phase)
	elif floor_idx == 1:
		_draw_floor2_vista(img, db, season, moon_phase)
	else:
		_draw_floor3_vista(img, db, moon_phase)

	# 2. Composite high-craft offline-rendered room interior PNG on top
	var room_key := "f%d" % floor_idx
	var room_tex: Texture2D = ROOM_F1_TEX if floor_idx == 0 else (ROOM_F2_TEX if floor_idx == 1 else ROOM_F3_TEX)
	var base := _base_image(room_key, room_tex)
	if base != null:
		img.blend_rect(base, Rect2i(0, 0, W, H), Vector2i.ZERO)

	# 3. Composite right Kaidan-dansu staircase (when upstairs exists) or top-floor Tansu furnishings
	var right_key := "stair_up" if has_up_stairs else "top_right"
	var right_tex: Texture2D = STAIR_UP_TEX if has_up_stairs else TOP_RIGHT_TEX
	var right_img := _base_image(right_key, right_tex)
	if right_img != null:
		img.blend_rect(right_img, Rect2i(0, 0, right_img.get_width(), right_img.get_height()), Vector2i(428, 36))

	# 4. Subtle tier ornamental upgrades (gilded tie-beam studs & higher-tier warm accents)
	if tier >= 3:
		for kx in range(28, W - 20, 84):
			PixelPainter.rect(img, kx + 1, 37, 3, 3, GOLD_HI)
			PixelPainter.pixel(img, kx + 3, 39, GOLD_DARK)

	# 5. Harmonize interior tone to daylight / dusk / night without flattening sky/embers
	_apply_interior_daylight(img, db, floor_idx)
	return img


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
	_base_imgs.clear()
