@tool
extends RefCounted
## High-craft 560x350 Japanese Tea House ("招贤茶寮") interior compositor.
## Composites offline-crafted pixel art (teahouse_interior.png) over a live seasonal &
## daylight courtyard garden vista (misty hills, dappled seasonal tree, tiled wall,
## stone lantern), rendered at exact 2x TEXTURE_FILTER_NEAREST on 1120x700.

const InteriorStage = preload("res://scripts/views/shared/rendering/interior_stage_base.gd")
const DUSK_TINT := Vector4(1.06, 0.90, 0.78, 0.40)
const NIGHT_TINT := Vector4(0.52, 0.58, 0.76, 0.64)
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const W := 560
const H := 350
const WALL_Y := 178

const BASE_TEX: Texture2D = preload("res://assets/camp/teahouse/teahouse_interior.png")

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
static var _base_img: Image = null


static func get_texture(tier: int, day_bucket: int, season: int) -> ImageTexture:
	var t := clampi(tier, 0, 4)
	var db := clampi(day_bucket, 0, 2)
	var s := clampi(season, 0, 3)
	var key := "v2_%d_%d_%d" % [t, db, s]
	if _cache.has(key):
		return _cache[key]
	var img := _compose(t, db, s)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _load_base() -> Image:
	if _base_img != null:
		return _base_img
	var img: Image = BASE_TEX.get_image()
	if img != null and img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	_base_img = img
	return _base_img


static func _sky_gradient(img: Image, x: int, y: int, w: int, h: int, db: int) -> void:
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
		for st in [
			Vector2i(18, 10), Vector2i(44, 18), Vector2i(78, 9), Vector2i(110, 20),
			Vector2i(32, 28), Vector2i(92, 14), Vector2i(62, 24),
		]:
			if st.x < w - 4 and st.y < h - 4:
				PixelPainter.pixel(img, x + st.x, y + st.y, Color("f7f1d7"))
		if w > 54 and h > 36:
			var mx := x + w - 26
			var my := y + 17
			var halo_c := top_c.lerp(Color("9db5dc"), 0.28)
			for dy in range(-9, 10):
				for dx in range(-9, 10):
					var d2 := dx * dx + dy * dy
					if d2 <= 81 and d2 > 42:
						PixelPainter.pixel(img, mx + dx, my + dy, halo_c)
					elif d2 <= 42:
						var cut := (dx - 3) * (dx - 3) + (dy + 2) * (dy + 2)
						if cut > 26:
							PixelPainter.pixel(img, mx + dx, my + dy, Color("f7ecc3") if dx < 0 else Color("fff8dc"))


static func _draw_courtyard_vista(img: Image, db: int, season: int) -> void:
	# Veranda window cutout + flanking shoji lattice slits: full opening x=168..388, y=68..152
	var full_x := 168
	var full_w := 220
	var ox := 204
	var oy := 68
	var ow := 144
	var oh := 84
	_sky_gradient(img, full_x, oy, full_w, oh, db)

	# Layered soft pixel clouds (day / dusk)
	if db < 2:
		var cl_hi := Color("f7f8f5") if db == 0 else Color("f7d4a8")
		var cl_lo := Color("d7e5e2") if db == 0 else Color("d49880")
		for cl in [Vector3i(ox + 16, oy + 18, 28), Vector3i(ox + 84, oy + 13, 32)]:
			PixelPainter.rect(img, cl.x, cl.y, cl.z, 4, cl_lo)
			PixelPainter.rect(img, cl.x + 4, cl.y - 3, cl.z - 8, 4, cl_hi)
			PixelPainter.rect(img, cl.x + 8, cl.y - 5, cl.z - 16, 2, cl_hi)

	InteriorStage.mark_window(img, Rect2i(full_x, oy, full_w, oh), true)
	# 3-layer misty mountain silhouettes across full veranda + side slits
	var far_hill := Color("9bb0ab") if db == 0 else (Color("8c6c7c") if db == 1 else Color("243452"))
	var mid_hill := Color("769186") if db == 0 else (Color("735262") if db == 1 else Color("1c2942"))
	var near_hill := Color("557363") if db == 0 else (Color("5c424f") if db == 1 else Color("162136"))
	for hx in range(full_w):
		var fh := roundi(34.0 + sin(float(hx) * 0.042) * 8.0 + cos(float(hx) * 0.088) * 3.0)
		PixelPainter.rect(img, full_x + hx, oy + oh - fh, 1, fh, far_hill)
		var mh := roundi(24.0 + sin(float(hx) * 0.058 + 1.5) * 6.0 + cos(float(hx) * 0.12) * 2.0)
		PixelPainter.rect(img, full_x + hx, oy + oh - mh, 1, mh, mid_hill)
		var nh := roundi(15.0 + sin(float(hx) * 0.082 + 2.7) * 4.0)
		PixelPainter.rect(img, full_x + hx, oy + oh - nh, 1, nh, near_hill)

	# White-plaster tiled garden compound wall (瓦塀) across full width
	var wall_y := oy + oh - 16
	PixelPainter.rect(img, full_x, wall_y, full_w, 16, InteriorStage.shade_environment(PLASTER_LO, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, full_x, wall_y - 4, full_w, 4, InteriorStage.shade_environment(Color("353c45"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, full_x, wall_y - 4, full_w, 1, InteriorStage.shade_environment(Color("66717e"), db, DUSK_TINT, NIGHT_TINT))
	if season == 3:
		PixelPainter.rect(img, full_x, wall_y - 5, full_w, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
	for px in range(full_x + 16, full_x + full_w, 32):
		PixelPainter.rect(img, px, wall_y, 2, 16, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))

	# Asymmetrical seasonal courtyard garden: gnarled overhanging tree on right + slender bamboo stalks on left!
	var leaf_d := InteriorStage.shade_environment(PINE_DARK if season == 1 else (SAKURA_DARK if season == 0 else (MAPLE_DARK if season == 2 else PINE_DARK)), db, DUSK_TINT, NIGHT_TINT)
	var leaf_m := InteriorStage.shade_environment(PINE_MID if season == 1 else (SAKURA_MID if season == 0 else (MAPLE_MID if season == 2 else PINE_MID)), db, DUSK_TINT, NIGHT_TINT)
	var leaf_h := InteriorStage.shade_environment(PINE_HI if season == 1 else (SAKURA_HI if season == 0 else (MAPLE_HI if season == 2 else SNOW_HI)), db, DUSK_TINT, NIGHT_TINT)
	var trunk_d := InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT)
	var trunk_m := InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT)

	# Curved gnarled right tree trunk & diagonal overhanging bough
	var tx_r := ox + ow - 18
	for ty_i in range(wall_y - (oy + 22)):
		var tx_c := tx_r - roundi(sin(float(ty_i) * 0.08) * 3.0)
		var tw_c := 6 if ty_i < 16 else (5 if ty_i < 30 else 4)
		PixelPainter.rect(img, tx_c, wall_y - 1 - ty_i, tw_c, 1, trunk_d)
		PixelPainter.rect(img, tx_c + 1, wall_y - 1 - ty_i, maxi(1, tw_c - 3), 1, trunk_m)
	for bx_i in range(28):
		var by_c := oy + 26 - roundi(float(bx_i) * 0.24 - sin(float(bx_i) * 0.22) * 1.5)
		PixelPainter.rect(img, tx_r - bx_i, by_c, 2, 2, trunk_d)

	for blob in [
		Vector3i(tx_r - 16, oy + 22, 13),
		Vector3i(tx_r + 2, oy + 14, 15),
		Vector3i(tx_r - 28, oy + 26, 10),
		Vector3i(tx_r - 4, oy + 28, 11),
		Vector3i(tx_r - 12, oy + 12, 10),
	]:
		var bx: int = int(blob.x)
		var by: int = int(blob.y)
		var br: int = int(blob.z)
		for dy in range(-br, br + 1):
			for dx in range(-br, br + 1):
				var d2 := dx * dx + dy * dy
				if d2 <= br * br:
					var px := bx + dx
					var py := by + dy
					if px < ox or px >= ox + ow or py < oy or py >= wall_y - 2:
						continue
					var edge_n := ((px * 19 + py * 37) ^ (px * 7)) & 7
					if d2 > (br - 3) * (br - 3) and edge_n < 4:
						continue
					var col := leaf_d
					if dy < -br / 3 or (dy < 2 and edge_n >= 5):
						col = leaf_h
					elif dy < br / 2:
						col = leaf_m
					PixelPainter.pixel(img, px, py, col)

	# Left slender Japanese bamboo stalks with delicate angled leaf tufts (breaks symmetry cleanly!)
	var bam_d := InteriorStage.shade_environment(Color("344f32"), db, DUSK_TINT, NIGHT_TINT)
	var bam_m := InteriorStage.shade_environment(Color("547a4b"), db, DUSK_TINT, NIGHT_TINT)
	var bam_h := InteriorStage.shade_environment(Color("82ad70"), db, DUSK_TINT, NIGHT_TINT)
	for stalk in [Vector3i(14, 54, 1), Vector3i(23, 62, 0), Vector3i(31, 44, -1)]:
		var bx_s: int = ox + int(stalk.x)
		var sh: int = int(stalk.y)
		var lean: float = float(stalk.z)
		for sy_i in range(sh):
			var drift: int = roundi(float(sy_i) * lean * 0.08)
			var py_s: int = wall_y - 1 - sy_i
			if py_s < oy:
				break
			PixelPainter.rect(img, bx_s + drift, py_s, 2, 1, bam_m)
			if sy_i % 10 == 0:
				PixelPainter.rect(img, bx_s + drift, py_s, 2, 1, bam_d)
				if sy_i > 16:
					for lf in range(8):
						var lx_b: int = bx_s + drift - lf - 1
						var ly_b: int = py_s - 2 + (lf / 2)
						if lx_b >= ox and lx_b < ox + ow and ly_b >= oy:
							PixelPainter.pixel(img, lx_b, ly_b, bam_h if lf < 3 else bam_m)
						var rx_b: int = bx_s + drift + 2 + lf
						if rx_b >= ox and rx_b < ox + ow and ly_b >= oy:
							PixelPainter.pixel(img, rx_b, ly_b, bam_h if lf < 3 else bam_d)

	# Carved stone Yukimi snow-viewing lantern (雪見灯笼) at center-left
	var lx := ox + 66
	var ly := wall_y - 16
	var st_d := InteriorStage.shade_environment(Color("59564f"), db, DUSK_TINT, NIGHT_TINT)
	var st_m := InteriorStage.shade_environment(Color("7d786f"), db, DUSK_TINT, NIGHT_TINT)
	var st_h := InteriorStage.shade_environment(Color("a39d92"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, lx - 4, ly + 10, 8, 8, st_d)
	PixelPainter.rect(img, lx - 3, ly + 10, 5, 8, st_m)
	PixelPainter.rect(img, lx - 6, ly + 8, 12, 2, st_h)
	PixelPainter.rect(img, lx - 4, ly + 2, 8, 6, st_d)
	PixelPainter.rect(img, lx - 3, ly + 3, 6, 4, Color("ffe082") if db >= 1 else Color("ebe1cb"))
	PixelPainter.rect(img, lx - 8, ly, 16, 2, st_d)
	PixelPainter.rect(img, lx - 6, ly - 2, 12, 2, st_m)
	PixelPainter.rect(img, lx - 3, ly - 3, 6, 1, st_h)
	PixelPainter.rect(img, lx - 1, ly - 4, 2, 1, st_h)
	InteriorStage.mark_window(img, Rect2i(full_x, oy, full_w, oh))


static func _apply_daylight_tint(img: Image, db: int, overlay_mask: Image) -> void:
	if db == 0:
		return
	var tint := Color(1.04, 0.90, 0.78) if db == 1 else Color(0.56, 0.62, 0.78)
	var strength := 0.36 if db == 1 else 0.56
	for y in range(H):
		for x in range(W):
			if overlay_mask.get_pixel(x, y).a < 0.5:
				continue
			var c := img.get_pixel(x, y)
			# Preserve glowing tea brazier embers & warm lantern cores at dusk/night!
			var is_ember := c.r > 0.78 and c.g > 0.25 and c.b < 0.42
			var is_lantern := c.r > 0.92 and c.g > 0.80 and c.b > 0.48 and y >= 48 and y <= 76 and ((x >= 126 and x <= 146) or (x >= 398 and x <= 418))
			if is_ember or is_lantern:
				continue
			img.set_pixel(x, y, c.lerp(c * tint, strength))


static func _compose(tier: int, db: int, season: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_draw_courtyard_vista(img, db, season)

	var base := _load_base()
	if base != null:
		img.blend_rect(base, Rect2i(0, 0, W, H), Vector2i.ZERO)
		_apply_daylight_tint(img, db, base)

	# Forged brass nail-cover studs (釘隠金具) along main tie-beam on higher tiers
	if tier >= 2:
		for kx in range(28, W - 20, 84):
			PixelPainter.rect(img, kx, 35, 4, 4, InteriorStage.shade_environment(GOLD_DARK, db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, kx + 1, 36, 2, 2, InteriorStage.shade_environment(GOLD_HI, db, DUSK_TINT, NIGHT_TINT))

	return img


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
	_base_img = null
