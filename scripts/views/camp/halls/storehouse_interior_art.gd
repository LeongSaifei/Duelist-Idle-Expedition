@tool
extends RefCounted
## High-craft 560x350 Japanese Kura Storehouse ("土藏库房") interior compositor.
## Composites offline-crafted pixel art (storehouse_interior.png) over live seasonal &
## daylight exterior vistas (open vault archway courtyard & 3 barred ventilation windows),
## rendered at exact 2x TEXTURE_FILTER_NEAREST on 1120x700.

const InteriorStage = preload("res://scripts/views/shared/rendering/interior_stage_base.gd")
const DUSK_TINT := Vector4(1.06, 0.90, 0.78, 0.38)
const NIGHT_TINT := Vector4(0.56, 0.62, 0.78, 0.60)
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const W := 560
const H := 350
const FLOOR_Y := 274

const BASE_TEX: Texture2D = preload("res://assets/camp/storehouse/storehouse_interior.png")

const BEAM_DEEP := Color("261911")
const BEAM_DARK := Color("422c1d")
const PLASTER_MID := Color("dbd1ba")
const GOLD_DARK := Color("946d29")
const GOLD := Color("d9ad52")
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

const BAY_COL_X := [100, 212, 324, 436]
const BAY_COL_W := 106
const BAY_ROW_TOP_Y := [78, 172]
const BAY_SHELF_H := 56
const BAY_FASCIA_H := 36

static var _cache := {}
static var _base_img: Image = null


static func get_texture(tier: int, day_bucket: int, season: int) -> ImageTexture:
	var t := clampi(tier, 0, 4)
	var db := clampi(day_bucket, 0, 2)
	var s := clampi(season, 0, 3)
	var key := "%d_%d_%d" % [t, db, s]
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


static func _sky_rect(img: Image, x: int, y: int, w: int, h: int, db: int) -> void:
	var top_c := Color("6fa4bd") if db == 0 else (Color("52436b") if db == 1 else Color("111b33"))
	var mid_c := Color("b0d2d9") if db == 0 else (Color("b8736c") if db == 1 else Color("1c2c4d"))
	var bot_c := Color("e6f0e6") if db == 0 else (Color("f0ad70") if db == 1 else Color("2b3e63"))
	var bands := 10
	for b in range(bands):
		var y0 := y + int((b * h) / float(bands))
		var y1 := y + int(((b + 1) * h) / float(bands))
		var frac := float(b) / float(bands - 1)
		var c := top_c.lerp(mid_c, frac * 2.0) if frac < 0.5 else mid_c.lerp(bot_c, (frac - 0.5) * 2.0)
		PixelPainter.rect(img, x, y0, w, maxi(1, y1 - y0), c)
	if db < 2 and h >= 18:
		var cl_hi := Color("f7f8f5") if db == 0 else Color("f7d4a8")
		var cl_lo := Color("d7e5e2") if db == 0 else Color("d49880")
		PixelPainter.rect(img, x + 10, y + h / 3 + 2, mini(24, w - 14), 3, cl_lo)
		PixelPainter.rect(img, x + 13, y + h / 3, mini(18, w - 20), 3, cl_hi)
	elif db == 2:
		for st in [Vector2i(9, 5), Vector2i(24, 9), Vector2i(42, 4), Vector2i(54, 11), Vector2i(16, 15)]:
			if st.x < w - 2 and st.y < h - 2:
				PixelPainter.pixel(img, x + st.x, y + st.y, Color("f7f1d7"))
	InteriorStage.mark_window(img, Rect2i(x, y, w, h), true)


static func _draw_exterior_vistas(img: Image, db: int, season: int) -> void:
	# 1. Sky behind the 3 high barred Kura ventilation windows
	for wx in [122, 266, 412]:
		_sky_rect(img, wx, 44, 66, 22, db)

	# 2. Live seasonal courtyard vista behind the open left vault archway (x=24..82, y=78..269)
	var ox := 22
	var oy := 78
	var ow := 60
	var oh := FLOOR_Y - oy - 4
	_sky_rect(img, ox, oy, ow, oh - 46, db)

	# Soft misty ridge in the distance
	var hill_c := Color("769186") if db == 0 else (Color("6f5062") if db == 1 else Color("1c2942"))
	var out_ground_y := FLOOR_Y - 32
	for hx in range(ow):
		var hh := roundi(34.0 + sin(float(hx) * 0.08 + 0.5) * 7.0)
		PixelPainter.rect(img, ox + hx, out_ground_y - 24 - hh, 1, hh, hill_c)

	# Organic curved courtyard tree canopy overhanging behind the wall with airy edge dither
	var leaf_d := InteriorStage.shade_environment(PINE_DARK if season == 1 else (SAKURA_DARK if season == 0 else (MAPLE_DARK if season == 2 else PINE_DARK)), db, DUSK_TINT, NIGHT_TINT)
	var leaf_m := InteriorStage.shade_environment(PINE_MID if season == 1 else (SAKURA_MID if season == 0 else (MAPLE_MID if season == 2 else PINE_MID)), db, DUSK_TINT, NIGHT_TINT)
	var leaf_h := InteriorStage.shade_environment(PINE_HI if season == 1 else (SAKURA_HI if season == 0 else (MAPLE_HI if season == 2 else SNOW_HI)), db, DUSK_TINT, NIGHT_TINT)
	var tx := ox + 14
	for ty_i in range(36):
		var tx_c := tx + roundi(sin(float(ty_i) * 0.11) * 3.0)
		var tw_c := 5 if ty_i < 16 else 4
		PixelPainter.rect(img, tx_c, out_ground_y - 23 - ty_i, tw_c, 1, InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, tx_c + 1, out_ground_y - 23 - ty_i, maxi(1, tw_c - 2), 1, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
	for bx_i in range(22):
		var by_c := out_ground_y - 52 + roundi(float(bx_i) * 0.25)
		PixelPainter.rect(img, tx + 3 + bx_i, by_c, 2, 2, InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT))
	for blob in [
		Vector3i(tx + 4, out_ground_y - 58, 13),
		Vector3i(tx + 18, out_ground_y - 49, 11),
		Vector3i(tx + 32, out_ground_y - 43, 10),
		Vector3i(tx + 12, out_ground_y - 63, 9),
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
					if px < ox or px >= ox + ow or py < oy or py >= out_ground_y - 22:
						continue
					var edge_n := ((px * 23 + py * 41) ^ (px * 11)) & 7
					if d2 > (br - 3) * (br - 3) and edge_n < 4:
						continue
					var col := leaf_d
					if dy < -br / 3 or (dy < 2 and edge_n >= 5):
						col = leaf_h
					elif dy < br / 2:
						col = leaf_m
					PixelPainter.pixel(img, px, py, col)

	# Compound plaster wall & dark tiled roof coping
	PixelPainter.rect(img, ox, out_ground_y - 24, ow, 24, InteriorStage.shade_environment(PLASTER_MID, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, ox, out_ground_y - 28, ow, 4, InteriorStage.shade_environment(Color("353c45"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, ox, out_ground_y - 28, ow, 1, InteriorStage.shade_environment(Color("66717e"), db, DUSK_TINT, NIGHT_TINT))
	if season == 3:
		PixelPainter.rect(img, ox, out_ground_y - 29, ow, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, ox + 28, out_ground_y - 24, 2, 24, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))

	# Warm raked gravel courtyard path outside the vault door
	PixelPainter.rect(img, ox, out_ground_y, ow, 32, InteriorStage.shade_environment(Color("9e8e72"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, ox, out_ground_y, ow, 3, InteriorStage.shade_environment(Color("73654f"), db, DUSK_TINT, NIGHT_TINT))
	for gy in range(out_ground_y + 5, FLOOR_Y - 4, 4):
		PixelPainter.rect(img, ox, gy, ow, 1, InteriorStage.shade_environment(Color("8a7b61"), db, DUSK_TINT, NIGHT_TINT))
	InteriorStage.mark_window(img, Rect2i(ox, oy, ow, oh))


static func _apply_daylight_tint(img: Image, db: int, overlay_mask: Image) -> void:
	if db == 0:
		return
	var tint := Color(1.04, 0.90, 0.78) if db == 1 else Color(0.56, 0.62, 0.78)
	var strength := 0.34 if db == 1 else 0.54
	for y in range(H):
		for x in range(W):
			if overlay_mask.get_pixel(x, y).a < 0.5:
				continue
			var c := img.get_pixel(x, y)
			# Preserve glowing Kura paper lantern cores at dusk & night
			var is_lantern := y >= 45 and y <= 62 and c.r > 0.88 and c.g > 0.72 and c.b > 0.38
			if is_lantern:
				continue
			img.set_pixel(x, y, c.lerp(c * tint, strength))


static func _compose(tier: int, db: int, season: int) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_draw_exterior_vistas(img, db, season)

	var base := _load_base()
	if base != null:
		img.blend_rect(base, Rect2i(0, 0, W, H), Vector2i.ZERO)
		_apply_daylight_tint(img, db, base)

	# Forged brass studs & pillar hardware on higher camp tiers
	if tier >= 2:
		for kx in range(28, W - 20, 76):
			PixelPainter.rect(img, kx, 30, 4, 4, InteriorStage.shade_environment(GOLD_DARK, db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, kx + 1, 31, 2, 2, InteriorStage.shade_environment(GOLD_HI, db, DUSK_TINT, NIGHT_TINT))
		for px in [94, 206, 318, 430, 542]:
			PixelPainter.rect(img, px + 1, 74, 4, 2, InteriorStage.shade_environment(GOLD_DARK, db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, px + 1, 168, 4, 2, InteriorStage.shade_environment(GOLD_DARK, db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, px + 1, 265, 4, 2, InteriorStage.shade_environment(GOLD_DARK, db, DUSK_TINT, NIGHT_TINT))
	if tier >= 3:
		for row_i in range(2):
			var shelf_bot: int = BAY_ROW_TOP_Y[row_i] + BAY_SHELF_H
			for col_i in range(4):
				var bx: int = BAY_COL_X[col_i]
				PixelPainter.pixel(img, bx + 3, shelf_bot + 2, InteriorStage.shade_environment(GOLD, db, DUSK_TINT, NIGHT_TINT))
				PixelPainter.pixel(img, bx + BAY_COL_W - 4, shelf_bot + 2, InteriorStage.shade_environment(GOLD, db, DUSK_TINT, NIGHT_TINT))

	return img


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
	_base_img = null
