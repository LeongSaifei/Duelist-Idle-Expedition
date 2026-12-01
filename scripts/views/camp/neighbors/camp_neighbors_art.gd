@tool
extends RefCounted
## High-craft 560x350 procedural Japanese Teahouse Veranda ("町街茶亭暖廊") backdrop compositor.
## Rendered at exact 2x TEXTURE_FILTER_NEAREST on 1120x700 with seasonal garden vista,
## cedar veranda floorboards, shoji doors, hearth tea mat, stone lantern, and tier evolution.

const InteriorStage = preload("res://scripts/views/shared/rendering/interior_stage_base.gd")
const DUSK_TINT := Vector4(1.08, 0.88, 0.76, 0.42)
const NIGHT_TINT := Vector4(0.50, 0.56, 0.74, 0.62)
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const W := 560
const H := 350

const INK := Color("201610")
const BEAM_DEEP := Color("2a1b12")
const BEAM_DARK := Color("432c1d")
const BEAM_MID := Color("63432c")
const BEAM_HI := Color("876040")
const FLOOR_DARK := Color("5c3f29")
const FLOOR_MID := Color("795539")
const FLOOR_HI := Color("966e4c")
const PLASTER_HI := Color("ede4cf")
const PLASTER_LO := Color("d5c7ab")
const SHOJI_DAY := Color("f5eedc")
const SHOJI_WARM := Color("f4cc7c")
const TATAMI_BASE := Color("b8ae7a")
const TATAMI_HI := Color("ccc38e")
const TATAMI_TRIM := Color("3e5746")
const VERMILION := Color("a83e2e")
const VERMILION_HI := Color("cc5742")
const INDIGO := Color("2f455c")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")
const GRAVEL_LO := Color("bfb49d")
const GRAVEL_MID := Color("d1c6b0")
const GRAVEL_HI := Color("e2d8c5")
const STONE_DARK := Color("55524b")
const STONE_MID := Color("7b766c")
const STONE_HI := Color("a6a094")
const MOSS := Color("567346")
const PINE_DARK := Color("233b27")
const PINE_MID := Color("3a5e3f")
const PINE_HI := Color("618a5f")
const SAKURA_DARK := Color("9c5263")
const SAKURA_MID := Color("db8ea0")
const SAKURA_HI := Color("f7ccd6")
const MAPLE_DARK := Color("7d2b1d")
const MAPLE_MID := Color("c45435")
const MAPLE_HI := Color("eb8852")
const SNOW_HI := Color("eef4f8")
const SNOW_LO := Color("cdd8e2")

static var _cache := {}


static func get_texture(tier: int, day_bucket: int, season: int, wing := 0) -> ImageTexture:
	var t := clampi(tier, 0, 4)
	var db := clampi(day_bucket, 0, 2)
	var s := clampi(season, 0, 3)
	var w := clampi(wing, 0, 2)
	var key := "v5_%d_%d_%d_w%d" % [t, db, s, w]
	if _cache.has(key):
		return _cache[key]
	var img := _compose(t, db, s, w)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _blend_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(W, x + w)
	var y1 := mini(H, y + h)
	for py in range(y0, y1):
		for px in range(x0, x1):
			var dst := img.get_pixel(px, py)
			img.set_pixel(px, py, dst.lerp(Color(col.r, col.g, col.b, 1.0), col.a))


static func _compose(tier: int, db: int, season: int, wing := 0) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color("2b1e16"))

	# 1. Sky & distant misty hills visible through the open veranda courtyard
	_draw_sky_and_hills(img, db, season)

	# 2. Wing-distinct garden / pond / town vista backdrop!
	if wing == 1:
		_draw_wing_garden_pond(img, tier, db, season)
	elif wing == 2:
		_draw_wing_town_eaves(img, tier, db, season)
	else:
		_draw_garden_backdrop(img, tier, db, season)

	InteriorStage.mark_window(img, Rect2i(0, 0, W, 230))
	# 3. Open veranda timber structure: left & right shoji sliding doors (passable sides carry bronze 引手 pull handles!)
	_draw_veranda_architecture(img, tier, db, season, wing)

	# 4. Veranda floor planks & wing-distinct furnishings
	_draw_veranda_deck_and_furnishings(img, tier, db, season, wing)

	# 5. Foreground raked gravel garden, stepping stones, moss tufts & clay fish bowl
	_draw_foreground_courtyard(img, tier, db, season)

	return img


static func _draw_sky_and_hills(img: Image, db: int, season: int) -> void:
	var top_c := Color("6fa4bd") if db == 0 else (Color("4e3e66") if db == 1 else Color("121b30"))
	var mid_c := Color("b6d5dc") if db == 0 else (Color("be746b") if db == 1 else Color("1c2b48"))
	var bot_c := Color("ebe9d8") if db == 0 else (Color("f0ad6e") if db == 1 else Color("2a3c5c"))
	if season == 3 and db == 0:
		top_c = Color("8ea9bd")
		mid_c = Color("c5d3dc")
		bot_c = Color("e8edf0")
	var sky_h := 166
	var bands := 14
	for b in range(bands):
		var t := float(b) / float(bands - 1)
		var col := top_c.lerp(mid_c, minf(1.0, t * 1.8)) if t < 0.55 else mid_c.lerp(bot_c, (t - 0.55) / 0.45)
		var y0 := int(floor(float(b) * float(sky_h) / float(bands)))
		var y1 := int(ceil(float(b + 1) * float(sky_h) / float(bands)))
		PixelPainter.rect(img, 0, y0, W, y1 - y0, col)

	# Night stars
	if db == 2:
		for st in [
			Vector2i(118, 66), Vector2i(164, 58), Vector2i(215, 74), Vector2i(268, 62),
			Vector2i(322, 68), Vector2i(376, 56), Vector2i(418, 72), Vector2i(452, 61),
		]:
			PixelPainter.pixel(img, st.x, st.y, Color("f6eed4"))

	InteriorStage.mark_window(img, Rect2i(0, 0, W, sky_h), true)
	# Distant misty ridge
	var far_c := InteriorStage.shade_environment(Color("8ea5a6") if season != 3 else Color("a8b6c2"), db, DUSK_TINT, NIGHT_TINT)
	var near_c := InteriorStage.shade_environment(Color("66806c") if season != 2 else Color("856b58"), db, DUSK_TINT, NIGHT_TINT)
	if season == 3:
		near_c = InteriorStage.shade_environment(Color("9aaab5"), db, DUSK_TINT, NIGHT_TINT)
	for x in range(0, W):
		var fx := float(x)
		var h1 := 134 - int(round(sin(fx * 0.012 + 0.6) * 14.0 + cos(fx * 0.025) * 6.0))
		PixelPainter.rect(img, x, h1, 1, 168 - h1, far_c)
		var h2 := 148 - int(round(sin(fx * 0.017 + 2.1) * 10.0 + sin(fx * 0.041) * 4.0))
		PixelPainter.rect(img, x, h2, 1, 168 - h2, near_c)

	# Subtle distant shrine torii silhouette on the right hill
	var tx := 406
	var ty := 133
	var tc := InteriorStage.shade_environment(Color("9e564a"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, tx - 10, ty, 20, 2, tc)
	PixelPainter.rect(img, tx - 8, ty + 4, 16, 1, tc)
	PixelPainter.rect(img, tx - 6, ty + 2, 2, 12, tc)
	PixelPainter.rect(img, tx + 4, ty + 2, 2, 12, tc)


static func _draw_garden_backdrop(img: Image, tier: int, db: int, season: int) -> void:
	# Courtyard garden soil/moss band behind veranda (y = 160..210)
	var lawn_lo := InteriorStage.shade_environment(Color("5c754d") if season != 3 else Color("d6dfe6"), db, DUSK_TINT, NIGHT_TINT)
	var lawn_hi := InteriorStage.shade_environment(Color("728c5c") if season != 3 else Color("ebf2f7"), db, DUSK_TINT, NIGHT_TINT)
	if season == 2:
		lawn_lo = InteriorStage.shade_environment(Color("7f6d4c"), db, DUSK_TINT, NIGHT_TINT)
		lawn_hi = InteriorStage.shade_environment(Color("99835b"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 0, 164, W, 48, lawn_lo)
	for x in range(44, W - 44, 6):
		var offset := (x * 7) % 13
		PixelPainter.rect(img, x, 174 + offset, 4, 2, lawn_hi)

	# Low plaster & cedar garden wall (y = 150..174)
	var wall_c := InteriorStage.shade_environment(PLASTER_LO, db, DUSK_TINT, NIGHT_TINT)
	var wall_hi := InteriorStage.shade_environment(PLASTER_HI, db, DUSK_TINT, NIGHT_TINT)
	var tile_c := InteriorStage.shade_environment(Color("454a52"), db, DUSK_TINT, NIGHT_TINT)
	var tile_hi := InteriorStage.shade_environment(Color("666e78"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 62, 152, W - 124, 20, wall_c)
	PixelPainter.rect(img, 62, 152, W - 124, 3, wall_hi)
	PixelPainter.rect(img, 60, 148, W - 120, 4, tile_c)
	PixelPainter.rect(img, 60, 147, W - 120, 1, tile_hi)
	if season == 3:
		PixelPainter.rect(img, 61, 146, W - 122, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
	for px in range(110, W - 100, 68):
		PixelPainter.rect(img, px, 152, 4, 20, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
	# Delicate vertical bamboo garden fence slats (建仁寺垣) tucked above left/center wall
	var bam_dk := InteriorStage.shade_environment(Color("7b6c46"), db, DUSK_TINT, NIGHT_TINT)
	var bam_hi := InteriorStage.shade_environment(Color("9d8d60"), db, DUSK_TINT, NIGHT_TINT)
	for bx in range(74, 224, 5):
		PixelPainter.rect(img, bx, 154, 2, 17, bam_dk)
		PixelPainter.rect(img, bx + 2, 154, 1, 17, bam_hi)
	PixelPainter.rect(img, 74, 159, 150, 2, InteriorStage.shade_environment(Color("453827"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 74, 167, 150, 2, InteriorStage.shade_environment(Color("453827"), db, DUSK_TINT, NIGHT_TINT))

	# Lush seasonal courtyard trees (left & right framing the garden vista) with multi-cluster dithered foliage
	var c_dk := PINE_DARK
	var c_md := PINE_MID
	var c_hi := PINE_HI
	if season == 0:
		c_dk = SAKURA_DARK
		c_md = SAKURA_MID
		c_hi = SAKURA_HI
	elif season == 2:
		c_dk = MAPLE_DARK
		c_md = MAPLE_MID
		c_hi = MAPLE_HI
	c_dk = InteriorStage.shade_environment(c_dk, db, DUSK_TINT, NIGHT_TINT)
	c_md = InteriorStage.shade_environment(c_md, db, DUSK_TINT, NIGHT_TINT)
	c_hi = InteriorStage.shade_environment(c_hi, db, DUSK_TINT, NIGHT_TINT)
	var trunk_dk := InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT)
	var trunk_md := InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT)

	# Left tree gnarled trunk, angled boughs & multi-puff canopy
	PixelPainter.rect(img, 108, 102, 7, 68, trunk_dk)
	PixelPainter.rect(img, 110, 102, 2, 68, trunk_md)
	for b_i in range(18):
		PixelPainter.rect(img, 114 + b_i, 126 - int(b_i * 0.65), 3, 3, trunk_dk)
		PixelPainter.rect(img, 108 - int(b_i * 0.7), 120 - int(b_i * 0.55), 3, 2, trunk_dk)
	_draw_canopy_cluster(img, 96, 98, 26, 15, c_dk, c_md, c_hi, season == 3, db)
	_draw_canopy_cluster(img, 122, 88, 30, 17, c_dk, c_md, c_hi, season == 3, db)
	_draw_canopy_cluster(img, 154, 104, 26, 14, c_dk, c_md, c_hi, season == 3, db)
	_draw_canopy_cluster(img, 134, 102, 20, 12, c_dk, c_md, c_hi, season == 3, db)

	# Right courtyard pine / sakura / maple with layered boughs
	PixelPainter.rect(img, 434, 96, 8, 74, trunk_dk)
	PixelPainter.rect(img, 436, 96, 2, 74, trunk_md)
	for b_i in range(20):
		PixelPainter.rect(img, 434 - b_i, 124 - int(b_i * 0.60), 3, 3, trunk_dk)
		PixelPainter.rect(img, 441 + int(b_i * 0.65), 118 - int(b_i * 0.50), 3, 2, trunk_dk)
	_draw_canopy_cluster(img, 448, 94, 28, 16, c_dk, c_md, c_hi, season == 3, db)
	_draw_canopy_cluster(img, 424, 84, 32, 18, c_dk, c_md, c_hi, season == 3, db)
	_draw_canopy_cluster(img, 392, 102, 26, 14, c_dk, c_md, c_hi, season == 3, db)
	_draw_canopy_cluster(img, 412, 100, 22, 12, c_dk, c_md, c_hi, season == 3, db)

	# Scattered fallen petals / autumn leaves resting naturally on the mossy garden lawn
	if season in [0, 2]:
		var leaf_a := InteriorStage.shade_environment(SAKURA_HI if season == 0 else MAPLE_HI, db, DUSK_TINT, NIGHT_TINT)
		var leaf_b := InteriorStage.shade_environment(SAKURA_MID if season == 0 else MAPLE_MID, db, DUSK_TINT, NIGHT_TINT)
		for pt in [
			Vector2i(92, 182), Vector2i(118, 192), Vector2i(144, 186), Vector2i(162, 196),
			Vector2i(248, 184), Vector2i(276, 194), Vector2i(336, 186), Vector2i(398, 182),
			Vector2i(422, 194), Vector2i(456, 188),
		]:
			PixelPainter.rect(img, pt.x, pt.y, 3, 2, leaf_a if (pt.x % 4 == 0) else leaf_b)

	# Carved bamboo Tsukubai water basin (蹲踞 + 鹿威し) on left garden lawn (x=186, y=190)
	_draw_tsukubai_basin(img, 186, 194, db, season)

	# Carved stone lantern (石灯笼) in mid-right garden (interactive prop anchor at x=366, y=184)
	_draw_stone_lantern_pixel(img, 366, 188, db)

	# Tier >= 2 (Lv.12+): zen garden raked stone near right stone lantern for 玄海
	if tier >= 2:
		PixelPainter.rect(img, 378, 178, 36, 14, InteriorStage.shade_environment(GRAVEL_MID, db, DUSK_TINT, NIGHT_TINT))
		for ry in [181, 185, 189]:
			PixelPainter.rect(img, 380, ry, 32, 1, InteriorStage.shade_environment(GRAVEL_HI, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 390, 172, 12, 10, InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 392, 173, 8, 6, InteriorStage.shade_environment(STONE_MID, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 393, 173, 4, 2, InteriorStage.shade_environment(STONE_HI, db, DUSK_TINT, NIGHT_TINT))


static func _draw_canopy_cluster(img: Image, cx: int, cy: int, rx: int, ry: int, c_dk: Color, c_md: Color, c_hi: Color, snowy: bool, db: int) -> void:
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var dx := float(x - cx) / float(maxi(1, rx))
			var dy := float(y - cy) / float(maxi(1, ry))
			var lump := sin(float(x) * 0.27 + float(y) * 0.19) * 0.16 + cos(float(x) * 0.43 - float(y) * 0.31) * 0.08
			var dist := dx * dx + dy * dy + lump
			if dist <= 1.0:
				var checker := ((x + y) & 1) == 0
				var shade := dy + dx * 0.22 + lump * 0.65
				var col := c_md
				if shade > 0.34 or (shade > 0.18 and checker):
					col = c_dk
				elif shade < -0.26 or (shade < -0.10 and not checker):
					col = c_hi
				if snowy and (shade < -0.34 or (shade < -0.22 and checker)):
					col = InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT)
				PixelPainter.pixel(img, x, y, col)


static func _draw_tsukubai_basin(img: Image, cx: int, by: int, db: int, season: int) -> void:
	var dk := InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT)
	var md := InteriorStage.shade_environment(STONE_MID, db, DUSK_TINT, NIGHT_TINT)
	var hi := InteriorStage.shade_environment(STONE_HI, db, DUSK_TINT, NIGHT_TINT)
	var wat := InteriorStage.shade_environment(Color("5d8991") if season != 3 else Color("a8c6d4"), db, DUSK_TINT, NIGHT_TINT)
	var wat_hi := InteriorStage.shade_environment(Color("9fd0d6") if season != 3 else SNOW_HI, db, DUSK_TINT, NIGHT_TINT)
	var bam := InteriorStage.shade_environment(Color("5d7a47"), db, DUSK_TINT, NIGHT_TINT)
	var bam_hi := InteriorStage.shade_environment(Color("82a362"), db, DUSK_TINT, NIGHT_TINT)
	# Mossy base pebbles
	PixelPainter.rect(img, cx - 12, by - 2, 24, 5, dk)
	PixelPainter.rect(img, cx - 10, by - 3, 20, 4, InteriorStage.shade_environment(MOSS, db, DUSK_TINT, NIGHT_TINT))
	# Carved round stone water basin
	PixelPainter.rect(img, cx - 8, by - 10, 16, 8, dk)
	PixelPainter.rect(img, cx - 7, by - 11, 14, 8, md)
	PixelPainter.rect(img, cx - 6, by - 11, 12, 2, hi)
	PixelPainter.rect(img, cx - 5, by - 10, 10, 4, wat)
	PixelPainter.rect(img, cx - 3, by - 9, 5, 1, wat_hi)
	# Vertical bamboo post & tilted bamboo spout (鹿威し)
	PixelPainter.rect(img, cx + 8, by - 22, 3, 21, bam)
	PixelPainter.rect(img, cx + 9, by - 22, 1, 20, bam_hi)
	for i in range(9):
		PixelPainter.rect(img, cx + 8 - i, by - 19 + int(i * 0.35), 2, 2, bam_hi if i % 3 == 0 else bam)
	# Falling water thread into basin
	PixelPainter.rect(img, cx, by - 15, 1, 5, wat_hi)


static func _draw_stone_lantern_pixel(img: Image, cx: int, by: int, db: int) -> void:
	var dk := InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT)
	var md := InteriorStage.shade_environment(STONE_MID, db, DUSK_TINT, NIGHT_TINT)
	var hi := InteriorStage.shade_environment(STONE_HI, db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, cx - 7, by - 3, 14, 4, dk)
	PixelPainter.rect(img, cx - 6, by - 2, 12, 2, md)
	PixelPainter.rect(img, cx - 3, by - 14, 6, 11, dk)
	PixelPainter.rect(img, cx - 2, by - 14, 4, 11, md)
	PixelPainter.rect(img, cx - 2, by - 13, 1, 9, hi)
	PixelPainter.rect(img, cx - 6, by - 22, 12, 8, dk)
	var fire_c := Color("ffd976") if db >= 1 else Color("dfd4bc")
	PixelPainter.rect(img, cx - 3, by - 20, 6, 4, fire_c)
	PixelPainter.rect(img, cx - 9, by - 26, 18, 4, dk)
	PixelPainter.rect(img, cx - 8, by - 25, 16, 2, md)
	PixelPainter.rect(img, cx - 4, by - 28, 8, 2, hi)
	PixelPainter.rect(img, cx - 1, by - 30, 2, 2, hi)


static func _draw_wing_garden_pond(img: Image, _tier: int, db: int, season: int) -> void:
	# Wing 1 ("花庭别苑"): Lush koi lotus pond, arched hinoki bridge & hanging seasonal wisteria trellis!
	var lawn_lo := InteriorStage.shade_environment(Color("526e48") if season != 3 else Color("d6dfe6"), db, DUSK_TINT, NIGHT_TINT)
	var lawn_hi := InteriorStage.shade_environment(Color("688757") if season != 3 else Color("ebf2f7"), db, DUSK_TINT, NIGHT_TINT)
	if season == 2:
		lawn_lo = InteriorStage.shade_environment(Color("7a6646"), db, DUSK_TINT, NIGHT_TINT)
		lawn_hi = InteriorStage.shade_environment(Color("947d56"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 0, 162, W, 50, lawn_lo)
	for x in range(48, W - 48, 8):
		PixelPainter.rect(img, x, 170 + ((x * 5) % 12), 4, 2, lawn_hi)

	# Low cedar-topped garden fence across back
	var bam_dk := InteriorStage.shade_environment(Color("6e5e3d"), db, DUSK_TINT, NIGHT_TINT)
	var bam_hi := InteriorStage.shade_environment(Color("917f55"), db, DUSK_TINT, NIGHT_TINT)
	for bx in range(74, W - 74, 5):
		PixelPainter.rect(img, bx, 152, 2, 16, bam_dk)
		PixelPainter.rect(img, bx + 2, 152, 1, 16, bam_hi)
	PixelPainter.rect(img, 72, 151, W - 144, 2, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 72, 163, W - 144, 2, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))

	# Jade Koi Lotus Pond (y=165..187) with mossy stone pond-side walkway (y=188..208) so garden guests stand on dry stone!
	var wat_dk := InteriorStage.shade_environment(Color("345a63") if season != 3 else Color("8aa6b8"), db, DUSK_TINT, NIGHT_TINT)
	var wat_md := InteriorStage.shade_environment(Color("48767d") if season != 3 else Color("a8c3d4"), db, DUSK_TINT, NIGHT_TINT)
	var wat_hi := InteriorStage.shade_environment(Color("7db0b5") if season != 3 else SNOW_HI, db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 102, 165, 356, 23, InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 106, 167, 348, 19, wat_dk)
	PixelPainter.rect(img, 112, 169, 336, 15, wat_md)
	for rx: int in [142, 214, 292, 356, 408]:
		PixelPainter.rect(img, rx, 172 + (rx % 7), 18, 1, wat_hi)
	if season != 3:
		# Lily pads & lotus blooms
		for lp: Vector2i in [Vector2i(132, 174), Vector2i(286, 176), Vector2i(332, 171), Vector2i(394, 175)]:
			PixelPainter.rect(img, lp.x, lp.y, 12, 5, InteriorStage.shade_environment(Color("3d6e46"), db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, lp.x + 2, lp.y + 1, 8, 3, InteriorStage.shade_environment(Color("5d9462"), db, DUSK_TINT, NIGHT_TINT))
			if lp.x % 2 == 0:
				PixelPainter.rect(img, lp.x + 4, lp.y - 2, 4, 3, InteriorStage.shade_environment(Color("f2b6c4"), db, DUSK_TINT, NIGHT_TINT))
		# Two bright koi gliding through pond
		PixelPainter.rect(img, 262, 174, 7, 3, InteriorStage.shade_environment(Color("e86b3a"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 266, 174, 2, 2, InteriorStage.shade_environment(Color("faf4e6"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 368, 179, 6, 3, InteriorStage.shade_environment(Color("f2a83b"), db, DUSK_TINT, NIGHT_TINT))

	# Serene flat garden stone bank & dry stepping path along the front pond edge (y=188..206)
	var bk_dk := InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT)
	var bk_md := InteriorStage.shade_environment(STONE_MID, db, DUSK_TINT, NIGHT_TINT)
	var bk_hi := InteriorStage.shade_environment(STONE_HI, db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 96, 188, 368, 16, InteriorStage.shade_environment(Color("5b734b") if season != 3 else SNOW_LO, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 102, 188, 356, 3, bk_dk)
	PixelPainter.rect(img, 104, 189, 352, 2, bk_md)
	for sx: int in [148, 260, 362]:
		PixelPainter.rect(img, sx - 16, 192, 32, 9, bk_dk)
		PixelPainter.rect(img, sx - 14, 193, 28, 7, bk_md)
		PixelPainter.rect(img, sx - 12, 193, 24, 2, bk_hi)

	# Arched Hinoki Wood Garden Bridge (x=186..256) spanning the pond behind the dry stone bank!
	var br_dk := InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT)
	var br_md := InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT)
	var br_hi := InteriorStage.shade_environment(BEAM_HI, db, DUSK_TINT, NIGHT_TINT)
	for bi in range(68):
		var arc := int(round(sin(float(bi) / 67.0 * PI) * 9.0))
		PixelPainter.rect(img, 188 + bi, 178 - arc, 1, 7, br_md)
		PixelPainter.rect(img, 188 + bi, 178 - arc, 1, 2, br_hi)
		PixelPainter.rect(img, 188 + bi, 185 - arc, 1, 2, br_dk)
	for px: int in [190, 221, 252]:
		var arc: int = int(round(sin(float(px - 188) / 67.0 * PI) * 9.0))
		PixelPainter.rect(img, px, 169 - arc, 3, 10, br_dk)
		PixelPainter.rect(img, px, 167 - arc, 3, 2, InteriorStage.shade_environment(GOLD, db, DUSK_TINT, NIGHT_TINT))

	# Hanging Wisteria / Seasonal Vine Clusters draping softly from upper veranda beam!
	var v_dk := InteriorStage.shade_environment(Color("664e8a") if season <= 1 else (MAPLE_DARK if season == 2 else SNOW_LO), db, DUSK_TINT, NIGHT_TINT)
	var v_md := InteriorStage.shade_environment(Color("9a7ec2") if season <= 1 else (MAPLE_MID if season == 2 else SNOW_HI), db, DUSK_TINT, NIGHT_TINT)
	var v_hi := InteriorStage.shade_environment(Color("cbb6eb") if season <= 1 else (MAPLE_HI if season == 2 else Color("ffffff")), db, DUSK_TINT, NIGHT_TINT)
	for vx: int in [96, 126, 158, 192, 258, 294, 376, 412, 444]:
		var vlen: int = 18 + ((vx * 7) % 24)
		for vy in range(48, 48 + vlen, 3):
			var spread: int = 5 if vy < 58 else (3 if vy < 68 else 2)
			PixelPainter.rect(img, vx - spread, vy, spread * 2, 3, v_md if ((vy + vx) % 2 == 0) else v_dk)
			if vy % 6 == 0:
				PixelPainter.rect(img, vx - spread + 1, vy, maxi(1, spread), 2, v_hi)

	# Stone lantern perched on right pond edge
	_draw_stone_lantern_pixel(img, 424, 182, db)


static func _draw_wing_town_eaves(img: Image, _tier: int, db: int, season: int) -> void:
	# Wing 2 ("坊肆檐廊"): Tiered Edo machiya tiled town rooftops, glowing town windows & alley lanterns!
	var lane_lo := InteriorStage.shade_environment(Color("6c6358") if season != 3 else Color("cdd6de"), db, DUSK_TINT, NIGHT_TINT)
	var lane_hi := InteriorStage.shade_environment(Color("877d6f") if season != 3 else Color("e6edf2"), db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 0, 166, W, 46, lane_lo)
	for sx in range(74, W - 74, 16):
		PixelPainter.rect(img, sx, 174 + ((sx * 3) % 10), 10, 4, lane_hi)

	# Tiered Edo Machiya dark-tiled town roofs across background (x=76..484)
	var roof_dk := InteriorStage.shade_environment(Color("2e3540"), db, DUSK_TINT, NIGHT_TINT)
	var roof_md := InteriorStage.shade_environment(Color("454e5c"), db, DUSK_TINT, NIGHT_TINT)
	var roof_hi := InteriorStage.shade_environment(Color("677282"), db, DUSK_TINT, NIGHT_TINT)
	var wall_c := InteriorStage.shade_environment(PLASTER_LO, db, DUSK_TINT, NIGHT_TINT)
	var win_lit := Color("f7cf78") if db >= 1 else Color("e8dec8")
	var houses := [
		{"x": 82, "w": 84, "y": 116},
		{"x": 162, "w": 96, "y": 106},
		{"x": 254, "w": 88, "y": 120},
		{"x": 338, "w": 92, "y": 108},
		{"x": 426, "w": 62, "y": 118},
	]
	for h in houses:
		var hx := int(h.x)
		var hw := int(h.w)
		var hy := int(h.y)
		# Pitched kawara tile roof
		for ri in range(14):
			var inset := (14 - ri)
			PixelPainter.rect(img, hx + inset, hy + ri, hw - inset * 2, 1, roof_md if ri % 3 != 0 else roof_dk)
		PixelPainter.rect(img, hx + 14, hy, hw - 28, 2, roof_hi)
		if season == 3:
			PixelPainter.rect(img, hx + 12, hy - 1, hw - 24, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
		# Plaster upper wall & warm glowing latticed windows
		PixelPainter.rect(img, hx + 6, hy + 14, hw - 12, 170 - (hy + 14), wall_c)
		PixelPainter.rect(img, hx + 6, hy + 14, hw - 12, 3, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
		var wx := hx + 18
		while wx < hx + hw - 24:
			PixelPainter.rect(img, wx, hy + 24, 14, 12, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, wx + 2, hy + 26, 10, 8, win_lit)
			PixelPainter.rect(img, wx + 6, hy + 26, 2, 8, InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT))
			wx += 24

	# Foreground low alley plaster wall + hanging indigo town flags
	PixelPainter.rect(img, 68, 162, W - 136, 16, InteriorStage.shade_environment(PLASTER_HI, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 66, 158, W - 132, 4, roof_dk)
	if season == 3:
		PixelPainter.rect(img, 68, 157, W - 136, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))
	for flx: int in [124, 232, 356, 434]:
		PixelPainter.rect(img, flx, 144, 12, 18, InteriorStage.shade_environment(INDIGO if flx % 8 == 4 else VERMILION, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, flx + 4, 150, 4, 4, InteriorStage.shade_environment(GOLD_HI, db, DUSK_TINT, NIGHT_TINT))
	# Warm glowing alley lanterns along the wall
	for lx: int in [178, 304, 404]:
		PixelPainter.rect(img, lx, 152, 6, 8, Color("f8d684") if db >= 1 else Color("f2e4c2"))
		PixelPainter.rect(img, lx + 2, 154, 2, 4, Color("fff3cf") if db >= 1 else VERMILION)


static func _draw_veranda_architecture(img: Image, tier: int, db: int, season: int, wing := 0) -> void:
	var deep := InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT)
	var dark := InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT)
	var mid := InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT)
	var hi := InteriorStage.shade_environment(BEAM_HI, db, DUSK_TINT, NIGHT_TINT)

	# Heavy timber roof eaves & ceiling rafters across top (y = 0..56)
	PixelPainter.rect(img, 0, 0, W, 38, deep)
	for rx in range(10, W, 24):
		PixelPainter.rect(img, rx, 0, 6, 38, dark)
		PixelPainter.rect(img, rx + 1, 0, 2, 36, mid)
	PixelPainter.rect(img, 0, 36, W, 10, dark)
	PixelPainter.rect(img, 0, 36, W, 2, hi)
	PixelPainter.rect(img, 0, 46, W, 3, INK)

	# Left & right shoji sliding-door wing walls framing the open garden veranda
	var shoji_col := SHOJI_WARM if db == 2 else (SHOJI_DAY.lerp(SHOJI_WARM, 0.45) if db == 1 else SHOJI_DAY)
	var left_passable := wing > 0
	var right_passable := wing < 2
	for side_idx in range(2):
		var side_x := 0 if side_idx == 0 else W - 72
		var passable := left_passable if side_idx == 0 else right_passable
		PixelPainter.rect(img, side_x, 48, 72, 162, dark)
		# Closed outer walls have calmer muted shoji paper; passable doors carry subtle bronze 引手 pull-handles!
		var sc := shoji_col if passable else shoji_col.darkened(0.10)
		PixelPainter.rect(img, side_x + 6, 56, 60, 120, sc)
		# Shoji kumiko lattice
		for lx in range(side_x + 18, side_x + 66, 14):
			PixelPainter.rect(img, lx, 56, 2, 120, mid)
		for ly in range(74, 176, 18):
			PixelPainter.rect(img, side_x + 6, ly, 60, 2, mid)
		# Lower cedar kickboard
		PixelPainter.rect(img, side_x + 6, 176, 60, 34, mid)
		PixelPainter.rect(img, side_x + 6, 176, 60, 2, hi)
		if passable:
			# Recessed oval bronze Hikite pull handle (引手) + hairline warm doorway crack!
			var hx := (side_x + 56) if side_idx == 0 else (side_x + 11)
			PixelPainter.rect(img, hx, 128, 5, 11, deep)
			PixelPainter.rect(img, hx + 1, 129, 3, 9, InteriorStage.shade_environment(Color("8a6a42"), db, DUSK_TINT, NIGHT_TINT))
			PixelPainter.rect(img, hx + 2, 130, 1, 7, deep)
			var seam_x := (side_x + 66) if side_idx == 0 else (side_x + 4)
			PixelPainter.rect(img, seam_x, 54, 1, 154, Color("f7dc8e", 0.36))

	# Main structural cedar pillars
	for px in [68, 224, 340, 484]:
		PixelPainter.rect(img, px, 46, 10, 168, dark)
		PixelPainter.rect(img, px + 2, 46, 4, 168, mid)
		PixelPainter.rect(img, px + 2, 46, 1, 166, hi)
		PixelPainter.rect(img, px - 1, 210, 12, 4, InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT))

	# Hanging indigo / crimson tea noren curtain between pillars 68..224 (clear of left wind chime)
	var noren_c := InteriorStage.shade_environment(INDIGO if tier < 1 else VERMILION, db, DUSK_TINT, NIGHT_TINT)
	var noren_hi := InteriorStage.shade_environment(Color("456280") if tier < 1 else VERMILION_HI, db, DUSK_TINT, NIGHT_TINT)
	var noren_x := 112
	for i in range(4):
		var fx := noren_x + i * 26
		PixelPainter.rect(img, fx, 48, 23, 24, noren_c)
		PixelPainter.rect(img, fx, 48, 23, 2, noren_hi)
		PixelPainter.rect(img, fx + 8, 57, 7, 6, InteriorStage.shade_environment(GOLD_HI, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, fx + 10, 59, 3, 2, noren_c)

	# Tier >= 1 (Lv.6+): soft sakura/gold floral noren on right veranda bay for 萤
	if tier >= 1:
		var fn_c := InteriorStage.shade_environment(SAKURA_DARK, db, DUSK_TINT, NIGHT_TINT)
		var fn_hi := InteriorStage.shade_environment(SAKURA_MID, db, DUSK_TINT, NIGHT_TINT)
		for i in range(3):
			var fx := 364 + i * 32
			PixelPainter.rect(img, fx, 48, 28, 20, fn_c)
			PixelPainter.rect(img, fx, 48, 28, 2, fn_hi)
			PixelPainter.rect(img, fx + 12, 56, 4, 4, InteriorStage.shade_environment(GOLD_HI, db, DUSK_TINT, NIGHT_TINT))

	# Hanging warm paper Chochin lantern (和纸提灯) tucked beside the middle-right cedar pillar
	var lx := 331
	var ly := 52
	PixelPainter.rect(img, lx + 4, 46, 2, 7, deep)
	PixelPainter.rect(img, lx + 1, ly, 8, 2, deep)
	var lan_body := Color("f8d684") if db >= 1 else Color("f3e5c3")
	var lan_rib := Color("cc8f3c") if db >= 1 else Color("b59b70")
	PixelPainter.rect(img, lx, ly + 2, 10, 14, lan_body)
	PixelPainter.rect(img, lx + 1, ly + 1, 8, 16, lan_body)
	for ry in [ly + 5, ly + 9, ly + 13]:
		PixelPainter.rect(img, lx, ry, 10, 1, lan_rib)
	PixelPainter.rect(img, lx + 3, ly + 6, 4, 6, Color("fff3cf") if db >= 1 else Color("b0422f"))
	PixelPainter.rect(img, lx + 1, ly + 16, 8, 2, deep)
	PixelPainter.rect(img, lx + 4, ly + 18, 2, 4, InteriorStage.shade_environment(VERMILION, db, DUSK_TINT, NIGHT_TINT))

	# Snow dusting along top outer eaves in Winter
	if season == 3:
		PixelPainter.rect(img, 76, 46, W - 152, 2, InteriorStage.shade_environment(SNOW_HI, db, DUSK_TINT, NIGHT_TINT))


static func _draw_veranda_deck_and_furnishings(img: Image, tier: int, db: int, _season: int, wing := 0) -> void:
	var f_dk := InteriorStage.shade_environment(FLOOR_DARK, db, DUSK_TINT, NIGHT_TINT)
	var f_md := InteriorStage.shade_environment(FLOOR_MID, db, DUSK_TINT, NIGHT_TINT)
	var f_hi := InteriorStage.shade_environment(FLOOR_HI, db, DUSK_TINT, NIGHT_TINT)

	# Continuous cedar veranda floorboards (y = 202..262) with staggered plank seams & subtle grain
	PixelPainter.rect(img, 0, 202, W, 60, f_md)
	var row_idx := 0
	for py in range(204, 260, 8):
		PixelPainter.rect(img, 0, py, W, 1, f_dk)
		PixelPainter.rect(img, 0, py + 1, W, 1, f_hi)
		var seam_off := (row_idx * 47) % 110
		for sx in range(28 + seam_off, W - 20, 118):
			PixelPainter.rect(img, sx, py + 1, 1, 7, f_dk)
		for gx in range(16 + (row_idx * 23) % 40, W - 12, 48):
			PixelPainter.rect(img, gx, py + 4, 8, 1, f_hi.lerp(f_md, 0.55))
		row_idx += 1
	# Veranda front cedar lip & under-deck shadow
	PixelPainter.rect(img, 0, 260, W, 6, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 0, 260, W, 2, f_hi)
	PixelPainter.rect(img, 0, 266, W, 7, Color(0.08, 0.05, 0.03, 1.0))
	for post_x in [46, 168, 290, 412, 514]:
		PixelPainter.rect(img, post_x, 266, 8, 12, InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT))

	if wing == 1:
		# Wing 1 ("花庭别苑"): Cool woven bamboo summer mat + low pale-cedar tea tray & miniature pine bonsai!
		var mat_t := InteriorStage.shade_environment(Color("455e50"), db, DUSK_TINT, NIGHT_TINT)
		var mat_b := InteriorStage.shade_environment(Color("a3b089"), db, DUSK_TINT, NIGHT_TINT)
		var mat_h := InteriorStage.shade_environment(Color("bac79f"), db, DUSK_TINT, NIGHT_TINT)
		PixelPainter.rect(img, 118, 216, 168, 34, mat_t)
		PixelPainter.rect(img, 121, 219, 162, 28, mat_b)
		for mx in range(125, 280, 6):
			PixelPainter.rect(img, mx, 219, 1, 28, mat_h)
		# Low pale-cedar tray + celadon teapot + bonsai pot
		PixelPainter.rect(img, 180, 226, 44, 12, InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 182, 227, 40, 8, InteriorStage.shade_environment(BEAM_HI, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 196, 224, 8, 6, InteriorStage.shade_environment(Color("78a69a"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 186, 228, 4, 4, InteriorStage.shade_environment(Color("dce6dd"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 212, 228, 4, 4, InteriorStage.shade_environment(Color("dce6dd"), db, DUSK_TINT, NIGHT_TINT))
		# Bonsai pot on right veranda side
		PixelPainter.rect(img, 340, 226, 56, 14, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 342, 227, 52, 10, InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 360, 221, 14, 7, InteriorStage.shade_environment(Color("4b6473"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 365, 214, 4, 7, InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 358, 209, 18, 7, InteriorStage.shade_environment(PINE_MID, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 361, 207, 12, 4, InteriorStage.shade_environment(PINE_HI, db, DUSK_TINT, NIGHT_TINT))
		_draw_cushion(img, 146, 234, Color("567085"), db)
		_draw_cushion(img, 254, 234, Color("7d6385"), db)
		return

	if wing == 2:
		# Wing 2 ("坊肆檐廊"): Dark-walnut curio & tea-caddy display chest + indigo town bench!
		PixelPainter.rect(img, 114, 208, 66, 36, InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 116, 210, 62, 32, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 116, 210, 62, 2, InteriorStage.shade_environment(BEAM_HI, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 118, 224, 58, 2, InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT))
		# Glazed ceramic tea caddies & blossom vase sitting on shelves
		PixelPainter.rect(img, 124, 214, 7, 9, InteriorStage.shade_environment(Color("7d9e8c"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 136, 215, 7, 8, InteriorStage.shade_environment(Color("9e5642"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 154, 212, 8, 11, InteriorStage.shade_environment(Color("526b82"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 156, 206, 4, 6, InteriorStage.shade_environment(SAKURA_MID, db, DUSK_TINT, NIGHT_TINT))
		# Indigo town tea bench on right veranda
		PixelPainter.rect(img, 310, 226, 84, 14, InteriorStage.shade_environment(INDIGO, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 310, 226, 84, 3, InteriorStage.shade_environment(Color("4c6887"), db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 314, 240, 5, 10, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
		PixelPainter.rect(img, 384, 240, 5, 10, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
		_draw_cushion(img, 234, 234, Color("8a6a42"), db)
		_draw_cushion(img, 352, 232, Color("5a493c"), db)
		return

	# Wing 0 ("前廊茶席"): Classic Tatami Tea Mat, Irori Hearth Table & Red Tea Bench!
	var tat_b := InteriorStage.shade_environment(TATAMI_BASE, db, DUSK_TINT, NIGHT_TINT)
	var tat_h := InteriorStage.shade_environment(TATAMI_HI, db, DUSK_TINT, NIGHT_TINT)
	var tat_t := InteriorStage.shade_environment(TATAMI_TRIM, db, DUSK_TINT, NIGHT_TINT)
	PixelPainter.rect(img, 108, 214, 152, 38, tat_t)
	PixelPainter.rect(img, 111, 217, 146, 32, tat_b)
	for ty in range(219, 248, 4):
		PixelPainter.rect(img, 112, ty, 144, 1, tat_h)

	# Low cedar tea table + charcoal brazier + iron kettle (prop anchor at x=184, y=224)
	PixelPainter.rect(img, 158, 224, 52, 16, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 160, 225, 48, 12, InteriorStage.shade_environment(BEAM_MID, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 160, 225, 48, 2, InteriorStage.shade_environment(BEAM_HI, db, DUSK_TINT, NIGHT_TINT))
	# Red glowing charcoal brazier well
	PixelPainter.rect(img, 177, 228, 14, 6, INK)
	PixelPainter.rect(img, 179, 229, 10, 4, Color("c44727"))
	PixelPainter.rect(img, 181, 230, 6, 2, Color("ff9e42"))
	# Cast-iron teapot sitting on brazier
	PixelPainter.rect(img, 180, 221, 8, 7, Color("2e2c2e"))
	PixelPainter.rect(img, 181, 220, 6, 2, Color("5a5659"))
	PixelPainter.rect(img, 188, 223, 3, 2, Color("2e2c2e"))
	# Two ceramic tea cups + miniature lacquer dish of 3-color Hanami Dango (三色团子)
	PixelPainter.rect(img, 165, 228, 4, 4, InteriorStage.shade_environment(Color("d9e4dc"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 166, 229, 2, 1, InteriorStage.shade_environment(Color("6f8c5c"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 198, 228, 4, 4, InteriorStage.shade_environment(Color("d9e4dc"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 199, 229, 2, 1, InteriorStage.shade_environment(Color("6f8c5c"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 163, 234, 9, 4, InteriorStage.shade_environment(BEAM_DEEP, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 164, 234, 2, 2, InteriorStage.shade_environment(Color("f0b4c0"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 166, 234, 2, 2, InteriorStage.shade_environment(Color("f7f2e4"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 168, 234, 2, 2, InteriorStage.shade_environment(Color("82a86b"), db, DUSK_TINT, NIGHT_TINT))

	# Red-cloth Japanese tea bench on right veranda (x=312..394, y=226..242)
	PixelPainter.rect(img, 310, 226, 84, 14, InteriorStage.shade_environment(VERMILION, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 310, 226, 84, 3, InteriorStage.shade_environment(VERMILION_HI, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 314, 240, 5, 10, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 384, 240, 5, 10, InteriorStage.shade_environment(BEAM_DARK, db, DUSK_TINT, NIGHT_TINT))

	# Woven zabuton cushions for seats (also serve as quiet empty cushions before Lv.6/Lv.12 unlock!)
	_draw_cushion(img, 134, 234, Color("3c5956"), db)
	_draw_cushion(img, 234, 234, Color("7d543c"), db)
	_draw_cushion(img, 372, 232, Color("a65265") if tier >= 1 else Color("786c5c"), db) # 萤 seat (right bench end)
	_draw_cushion(img, 384, 194, Color("526b55") if tier >= 2 else Color("706658"), db) # 玄海 seat (garden zen mat)

	# Ceramic umbrella jar (伞立て) with folded crimson Wagasa parasol tucked neatly on far-left veranda corner
	PixelPainter.rect(img, 18, 215, 12, 17, InteriorStage.shade_environment(Color("344752"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 19, 214, 10, 3, InteriorStage.shade_environment(Color("627d8c"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 20, 217, 3, 13, InteriorStage.shade_environment(Color("4e6878"), db, DUSK_TINT, NIGHT_TINT))
	for wi in range(19):
		var wx := 23 + int(wi * 0.14)
		var wy := 197 + wi
		PixelPainter.rect(img, wx, wy, 3, 2, InteriorStage.shade_environment(VERMILION if wi < 13 else BEAM_HI, db, DUSK_TINT, NIGHT_TINT))
		if wi < 12 and wi % 4 == 0:
			PixelPainter.pixel(img, wx + 1, wy, InteriorStage.shade_environment(VERMILION_HI, db, DUSK_TINT, NIGHT_TINT))


static func _draw_cushion(img: Image, cx: int, cy: int, col: Color, db: int) -> void:
	var c := InteriorStage.shade_environment(col, db, DUSK_TINT, NIGHT_TINT)
	var hi := c.lightened(0.18)
	var dk := c.darkened(0.28)
	PixelPainter.rect(img, cx - 10, cy - 3, 20, 7, dk)
	PixelPainter.rect(img, cx - 9, cy - 2, 18, 5, c)
	PixelPainter.rect(img, cx - 7, cy - 2, 14, 1, hi)


static func _draw_foreground_courtyard(img: Image, _tier: int, db: int, season: int) -> void:
	var g_lo := InteriorStage.shade_environment(GRAVEL_LO if season != 3 else SNOW_LO, db, DUSK_TINT, NIGHT_TINT)
	var g_md := InteriorStage.shade_environment(GRAVEL_MID if season != 3 else Color("dfe8ee"), db, DUSK_TINT, NIGHT_TINT)
	var g_hi := InteriorStage.shade_environment(GRAVEL_HI if season != 3 else SNOW_HI, db, DUSK_TINT, NIGHT_TINT)

	# Raked courtyard gravel (y = 273..350)
	PixelPainter.rect(img, 0, 273, W, H - 273, g_md)
	for gy in range(280, H, 7):
		PixelPainter.rect(img, 0, gy, W, 1, g_lo)
		PixelPainter.rect(img, 0, gy + 1, W, 1, g_hi)
	# Soft veranda ground shadow
	_blend_rect(img, 0, 273, W, 10, Color(0.08, 0.05, 0.03, 0.28))

	# Stepping stones (飛び石) leading from veranda step into garden
	var st_dk := InteriorStage.shade_environment(STONE_DARK, db, DUSK_TINT, NIGHT_TINT)
	var st_md := InteriorStage.shade_environment(STONE_MID, db, DUSK_TINT, NIGHT_TINT)
	var st_hi := InteriorStage.shade_environment(STONE_HI, db, DUSK_TINT, NIGHT_TINT)
	# Wide veranda shoe-stone (沓脱石)
	PixelPainter.rect(img, 246, 268, 54, 14, st_dk)
	PixelPainter.rect(img, 248, 269, 50, 10, st_md)
	PixelPainter.rect(img, 250, 269, 46, 2, st_hi)
	for stone in [
		Rect2i(146, 298, 28, 12),
		Rect2i(204, 308, 30, 13),
		Rect2i(264, 294, 32, 13),
		Rect2i(328, 306, 28, 12),
		Rect2i(392, 296, 30, 12),
	]:
		# Delicate raked Zen sand ripple halo around each stepping stone
		PixelPainter.rect(img, stone.position.x - 3, stone.position.y - 2, stone.size.x + 6, 1, g_hi)
		PixelPainter.rect(img, stone.position.x - 3, stone.position.y + stone.size.y + 1, stone.size.x + 6, 1, g_lo)
		PixelPainter.rect(img, stone.position.x, stone.position.y, stone.size.x, stone.size.y, st_dk)
		PixelPainter.rect(img, stone.position.x + 2, stone.position.y + 1, stone.size.x - 4, stone.size.y - 3, st_md)
		PixelPainter.rect(img, stone.position.x + 4, stone.position.y + 1, stone.size.x - 8, 2, st_hi)

	# Foreground moss tufts
	if season != 3:
		var moss_c := InteriorStage.shade_environment(MOSS, db, DUSK_TINT, NIGHT_TINT)
		for pt in [Vector2i(42, 316), Vector2i(112, 286), Vector2i(448, 318), Vector2i(506, 292)]:
			PixelPainter.rect(img, pt.x, pt.y, 12, 4, moss_c)
			PixelPainter.rect(img, pt.x + 2, pt.y - 2, 7, 2, moss_c.lightened(0.15))

	# Ceramic little fish bowl on the left veranda edge near 蜜柑 (prop anchor at x=98, y=254)
	PixelPainter.rect(img, 92, 252, 12, 6, InteriorStage.shade_environment(Color("4c6b78"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 93, 251, 10, 3, InteriorStage.shade_environment(Color("87aab8"), db, DUSK_TINT, NIGHT_TINT))
	PixelPainter.rect(img, 95, 250, 6, 2, InteriorStage.shade_environment(Color("d98c45"), db, DUSK_TINT, NIGHT_TINT))


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
