@tool
extends RefCounted
## Unified pure-code pixel-art architecture generator for the entire Camp Headquarters:
## - Main Headquarters Hall (Lv.1..39 across 5 architectural tiers + per-level visual growth)
## - Kura Storehouse (土藏库房) with openable vault doors & supply lean-to
## - Recruitment Tea Pavilion (招贤茶寮) with wooden signboard, veranda & warm eaves
## Shared by BOTH the full-screen CampPage courtyard AND the bottom desktop CampDock strip.

const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const HQ_W := 160
const HQ_H := 140
const STORE_W := 96
const STORE_H := 86
const RECRUIT_W := 104
const RECRUIT_H := 86

# Unified warm-mineral Japanese settlement palette + material-matched colored outlines.
const INK := Color("2b211a")
const OUTLINE_WOOD := Color("3d2b1e")
const OUTLINE_PLASTER := Color("827662")
const OUTLINE_TILE := Color("272d35")
const OUTLINE_STONE := Color("3e3a34")
const OUTLINE_THATCH := Color("433220")
const OUTLINE_COPPER := Color("243b37")
const OUTLINE_VERMILION := Color("59251c")

const THATCH_DARK := Color("634b31")
const THATCH_MID := Color("856846")
const THATCH_HI := Color("a88960")
const TILE_DARK := Color("323942")
const TILE_MID := Color("4a535f")
const TILE_HI := Color("6b7582")
const PLASTER_LO := Color("c4b89e")
const PLASTER_MID := Color("ded5c0")
const PLASTER_HI := Color("eee6d3")
const WOOD_DEEP := Color("443022")
const WOOD_DARK := Color("5c422e")
const WOOD_MID := Color("7d5b3f")
const WOOD_HI := Color("a37d59")
const STONE_DARK := Color("57524a")
const STONE_MID := Color("746e63")
const STONE_HI := Color("958e80")
const SHOJI_WARM := Color("e8d8b7")
const SHOJI_LIT := Color("f6ce7a")
const SHOJI_FRAME := Color("664b34")
const VERMILION := Color("9c4030")
const VERMILION_HI := Color("bd5642")
const INDIGO := Color("36495c")
const INDIGO_HI := Color("4f667c")
const GOLD := Color("cca04d")
const GOLD_HI := Color("e8c87a")
const DOOR_DARK := Color("2b292e")
const DOOR_MID := Color("403f47")
const IRON_MID := Color("7c8890")
const IRON_HI := Color("acb7bf")
const LOG_END := Color("c9a46f")
const EMBER_DARK := Color("a63920")
const EMBER_MID := Color("de6a2c")
const EMBER_HI := Color("f7c259")
const WATER_MID := Color("537d8f")
const WATER_HI := Color("83aebf")
# Harmonized facility roof families (all anchored near sumi-slate / warm cedar so buildings belong to one village).
const INDIGO_ROOF_DARK := Color("2d3a48")
const INDIGO_ROOF_MID := Color("415366")
const INDIGO_ROOF_HI := Color("62778c")
const CEDAR_WARM := Color("8c623d")
const CEDAR_HI := Color("b38457")
const IRON_ROOF_DARK := Color("353233")
const IRON_ROOF_MID := Color("4d4847")
const IRON_ROOF_HI := Color("6e6764")
const BRICK_DARK := Color("6d382c")
const BRICK_MID := Color("8f4d3d")
const BRICK_HI := Color("b06a56")
const COPPER_DARK := Color("2e4d48")
const COPPER_MID := Color("456e67")
const COPPER_HI := Color("6a948b")
const ARENA_ROOF_DARK := Color("44342b")
const ARENA_ROOF_MID := Color("614a3d")
const ARENA_ROOF_HI := Color("856856")
const SAND_LO := Color("b89c72")
const SAND_MID := Color("d4ba8e")
const SAND_HI := Color("e9d5ae")

static var _hq_cache := {}
static var _store_cache := {}
static var _recruit_cache := {}
static var _lamp_cache := {}

# Active procedural mask recording context during single-threaded sprite generation.
static var _layer_active := false
static var _layer_w := 0
static var _layer_h := 0
static var _roof_grid := PackedByteArray()
static var _light_img: Image = null
static var _has_roof := false
static var _has_light := false


static func _begin_layers(w: int, h: int) -> void:
	_layer_active = true
	_layer_w = w
	_layer_h = h
	_roof_grid = PackedByteArray()
	_roof_grid.resize(w * h)
	_roof_grid.fill(0)
	_light_img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_light_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	_has_roof = false
	_has_light = false


static func _mark_roof_rect(x: int, y: int, w: int, h: int) -> void:
	if not _layer_active:
		return
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(_layer_w, x + w)
	var y1 := mini(_layer_h, y + h)
	if x0 >= x1 or y0 >= y1:
		return
	_has_roof = true
	for py in range(y0, y1):
		var row_off := py * _layer_w
		for px in range(x0, x1):
			_roof_grid[row_off + px] = 1


static func _clear_roof_rect(x: int, y: int, w: int, h: int) -> void:
	if not _layer_active:
		return
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(_layer_w, x + w)
	var y1 := mini(_layer_h, y + h)
	if x0 >= x1 or y0 >= y1:
		return
	for py in range(y0, y1):
		var row_off := py * _layer_w
		for px in range(x0, x1):
			_roof_grid[row_off + px] = 0


static func _mark_light_rect(x: int, y: int, w: int, h: int, col: Color) -> void:
	if not _layer_active or _light_img == null:
		return
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(_layer_w, x + w)
	var y1 := mini(_layer_h, y + h)
	if x0 >= x1 or y0 >= y1:
		return
	_has_light = true
	for py in range(y0, y1):
		for px in range(x0, x1):
			var prev := _light_img.get_pixel(px, py)
			_light_img.set_pixel(px, py, Color(
				maxf(prev.r, col.r),
				maxf(prev.g, col.g),
				maxf(prev.b, col.b),
				maxf(prev.a, col.a)
			))


static func _set_light_rect(x: int, y: int, w: int, h: int, col: Color) -> void:
	if not _layer_active or _light_img == null:
		return
	_light_img.fill_rect(Rect2i(x, y, w, h), col)


static func _finalize_roof_image() -> Image:
	var out := Image.create(_layer_w, _layer_h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.0, 1.0, 0.0, 1.0))
	if not _has_roof:
		return out
	var pixels := out.get_data()
	for x in _layer_w:
		var y := 0
		while y < _layer_h:
			if _roof_grid[y * _layer_w + x] == 0:
				y += 1
				continue
			var start_y := y
			while y < _layer_h and _roof_grid[y * _layer_w + x] == 1:
				y += 1
			var eave_y := y - 1
			for roof_y in range(start_y, y):
				var offset := (roof_y * _layer_w + x) * 4
				pixels[offset] = 255
				pixels[offset + 1] = maxi(0, 128 + roof_y - eave_y)
			# Only the nearest eave above a non-roof pixel contributes runoff.
			while y < _layer_h and y - eave_y <= 15 and _roof_grid[y * _layer_w + x] == 0:
				var offset := (y * _layer_w + x) * 4
				var distance := y - eave_y
				pixels[offset + 1] = 128 + distance
				if distance <= 4:
					pixels[offset + 2] = 255
				y += 1
	return Image.create_from_data(_layer_w, _layer_h, false, Image.FORMAT_RGBA8, pixels)


static func _end_layers() -> Dictionary:
	var roof_img := _finalize_roof_image()
	var light_img := _light_img
	var has_r := _has_roof
	var has_l := _has_light
	_layer_active = false
	_light_img = null
	_roof_grid = PackedByteArray()
	return {
		"roof_mask": ImageTexture.create_from_image(roof_img) if has_r else null,
		"light_mask": ImageTexture.create_from_image(light_img) if has_l else null,
		"has_roof": has_r,
		"has_light": has_l,
	}


static func stage_tier(level: int) -> int:
	if level >= 30:
		return 4
	if level >= 21:
		return 3
	if level >= 12:
		return 2
	if level >= 6:
		return 1
	return 0


static func stage_name(level: int) -> String:
	return [GameText.camp_ui("camp_buildings_procedural.stage_name"), GameText.camp_ui("camp_buildings_procedural.stage_name_2"), GameText.camp_ui("camp_buildings_procedural.stage_name_3"), GameText.camp_ui("camp_buildings_procedural.stage_name_4"), GameText.camp_ui("camp_buildings_procedural.stage_name_5")][stage_tier(level)]


static func next_tier_level(level: int) -> int:
	for milestone in [6, 12, 21, 30]:
		if level < milestone:
			return milestone
	return mini(39, level + 1)


static func headquarters_pack(level: int) -> Dictionary:
	var lvl := clampi(level, 1, 39)
	if _hq_cache.has(lvl):
		return _hq_cache[lvl]
	var pack := _build_hq(lvl)
	_hq_cache[lvl] = pack
	return pack


static func headquarters_texture(level: int) -> ImageTexture:
	return headquarters_pack(level).texture


static func storehouse_pack(door_open := false, level := 1) -> Dictionary:
	var lvl := clampi(level, 1, 39)
	var tier := stage_tier(lvl)
	var key := "%d_%s" % [tier, "open" if door_open else "closed"]
	if not _store_cache.has(key):
		_store_cache[key] = _build_storehouse_pack(door_open, tier, lvl)
	return _store_cache[key]


static func storehouse_texture(door_open := false, level := 1) -> ImageTexture:
	return storehouse_pack(door_open, level).texture


static func recruit_hall_pack(lit := false, level := 1) -> Dictionary:
	var lvl := clampi(level, 1, 39)
	var tier := stage_tier(lvl)
	var key := "%d_%s" % [tier, "lit" if lit else "day"]
	if not _recruit_cache.has(key):
		_recruit_cache[key] = _build_recruit_hall_pack(lit, tier, lvl)
	return _recruit_cache[key]


static func recruit_hall_texture(lit := false, level := 1) -> ImageTexture:
	return recruit_hall_pack(lit, level).texture


static func streetlamp_pack(level: int) -> Dictionary:
	var tier := stage_tier(level)
	if not _lamp_cache.has(tier):
		_lamp_cache[tier] = _build_streetlamp(tier)
	return _lamp_cache[tier]


static func _px_box(img: Image, x: int, y: int, w: int, h: int, fill: Color, outline := INK) -> void:
	# Soften interior structural lines automatically when caller passes generic INK over lighter materials.
	var edge := outline
	if outline == INK:
		if fill == PLASTER_MID or fill == PLASTER_HI or fill == PLASTER_LO:
			edge = OUTLINE_PLASTER
		elif fill == WOOD_MID or fill == WOOD_HI or fill == WOOD_DARK or fill == CEDAR_WARM or fill == CEDAR_HI:
			edge = OUTLINE_WOOD
		elif fill == STONE_MID or fill == STONE_HI or fill == STONE_DARK:
			edge = OUTLINE_STONE
		elif fill == VERMILION or fill == VERMILION_HI:
			edge = OUTLINE_VERMILION
		elif fill == TILE_MID or fill == TILE_DARK or fill == TILE_HI:
			edge = OUTLINE_TILE
		elif fill == GOLD or fill == GOLD_HI:
			edge = Color("6b4f24")
	PixelPainter.rect(img, x, y, w, h, edge)
	if w > 2 and h > 2:
		PixelPainter.rect(img, x + 1, y + 1, w - 2, h - 2, fill)


static func _px_shoji(img: Image, x: int, y: int, w: int, h: int, lit := false) -> void:
	# Unbaked daytime paper albedo so daytime buildings stay crisp and late-night windows go dark cleanly.
	var paper := SHOJI_LIT if (lit and not _layer_active) else SHOJI_WARM
	_px_box(img, x, y, w, h, paper, OUTLINE_WOOD)
	if _layer_active and w > 2 and h > 2:
		_mark_light_rect(x + 1, y + 1, w - 2, h - 2, Color(1.0, 0.0, 0.0, 1.0))
	var gx := x + 3
	while gx < x + w - 2:
		PixelPainter.rect(img, gx, y + 1, 1, h - 2, SHOJI_FRAME)
		if _layer_active:
			_set_light_rect(gx, y + 1, 1, h - 2, Color(0.24, 0.0, 0.0, 1.0))
		gx += 4
	var gy := y + 3
	while gy < y + h - 2:
		PixelPainter.rect(img, x + 1, gy, w - 2, 1, SHOJI_FRAME)
		if _layer_active:
			_set_light_rect(x + 1, gy, w - 2, 1, Color(0.24, 0.0, 0.0, 1.0))
		gy += 4


static func _px_doorway_plaque(img: Image, cx: int, top_y: int, w := 14, h := 6, lacquer := Color("3b271a"), glyph := GOLD_HI) -> void:
	# Traditional Japanese wooden doorway signboard (门匾) with tiny warm eave entry lamp above/flanking it.
	var px := cx - w / 2
	_clear_roof_rect(px, top_y - 1, w, h + 1)
	_set_light_rect(px, top_y, w, h, Color(0.0, 0.0, 0.0, 0.0))
	_px_box(img, px, top_y, w, h, lacquer, OUTLINE_WOOD)
	if w > 4 and h > 3:
		# Subtle upper bevel + crisp golden calligraphic glyph strokes
		PixelPainter.rect(img, px + 1, top_y + 1, w - 2, 1, WOOD_HI)
		var gx := px + 3
		while gx < px + w - 3:
			PixelPainter.rect(img, gx, top_y + 2, 2, maxi(1, h - 4), glyph)
			gx += 3
	# Mark plaque face in G channel (softly lit through evening & late night!)
	if _layer_active:
		_mark_light_rect(px + 1, top_y + 1, maxi(1, w - 2), maxi(1, h - 2), Color(0.0, 0.68, 0.0, 1.0))
		# Small warm eave entry lamp right at the top-center of the plaque
		PixelPainter.rect(img, cx - 1, top_y - 1, 2, 2, SHOJI_WARM)
		_mark_light_rect(cx - 1, top_y - 1, 2, 2, Color(0.0, 1.0, 0.0, 1.0))


static func _px_roof(img: Image, cx: int, top_y: int, top_w: int, bot_w: int, h: int, thatched: bool, gilded := false) -> void:
	var edge := OUTLINE_THATCH if thatched else OUTLINE_TILE
	for row in range(h):
		var frac := float(row) / float(maxi(1, h - 1))
		# Gentle upward curve on tiled roofs (反り) vs straight slope on thatch
		var curve := frac * frac if not thatched else frac
		var rw := roundi(lerpf(float(top_w), float(bot_w), lerpf(frac, curve, 0.35)))
		if rw % 2 != 0:
			rw += 1
		var rx := cx - rw / 2
		var ry := top_y + row
		PixelPainter.rect(img, rx - 1, ry, rw + 2, 1, edge)
		_mark_roof_rect(rx, ry, rw, 1)
		if thatched:
			var col := THATCH_HI if (row % 4 == 1) else (THATCH_DARK if (row % 4 == 3) else THATCH_MID)
			PixelPainter.rect(img, rx, ry, rw, 1, col)
			for tx in range(rx + (row % 3), rx + rw - 1, 3):
				img.set_pixel(tx, ry, THATCH_DARK if (tx + row) % 2 == 0 else THATCH_HI)
		else:
			var col := TILE_HI if (row % 4 == 0) else (TILE_DARK if (row % 4 == 3) else TILE_MID)
			PixelPainter.rect(img, rx, ry, rw, 1, col)
			for tx in range(rx + 2, rx + rw - 1, 4):
				img.set_pixel(tx, ry, TILE_DARK)
				if row % 4 == 1 and tx + 1 < rx + rw:
					img.set_pixel(tx + 1, ry, TILE_HI)
	# Eave underside beam
	var eave_x := cx - bot_w / 2 - 2
	_px_box(img, eave_x, top_y + h - 1, bot_w + 4, 3, WOOD_DARK if thatched else TILE_DARK, edge)
	PixelPainter.rect(img, eave_x + 1, top_y + h, bot_w + 2, 1, THATCH_HI if thatched else TILE_HI)
	_mark_roof_rect(eave_x + 1, top_y + h - 1, bot_w + 2, 2)
	# Ridge beam (大棟) & finials (鬼瓦 / 鯱瓦)
	var ridge_x := cx - top_w / 2
	_px_box(img, ridge_x, top_y - 3, top_w, 4, THATCH_DARK if thatched else TILE_MID, edge)
	PixelPainter.rect(img, ridge_x + 1, top_y - 2, top_w - 2, 1, THATCH_HI if thatched else (GOLD if gilded else TILE_HI))
	_mark_roof_rect(ridge_x, top_y - 2, top_w, 3)
	if thatched:
		# Traditional wooden ridge weights (鰹木)
		var count := maxi(3, top_w / 10)
		for i in count:
			var kx := ridge_x + 3 + roundi(float(i) * float(top_w - 9) / float(maxi(1, count - 1)))
			_px_box(img, kx, top_y - 5, 4, 5, WOOD_MID, OUTLINE_WOOD)
			PixelPainter.rect(img, kx + 1, top_y - 4, 2, 1, WOOD_HI)
	else:
		var fin_col := GOLD if gilded else TILE_HI
		var fin_hi := GOLD_HI if gilded else PLASTER_HI
		var fin_edge := Color("6b4f24") if gilded else edge
		_px_box(img, ridge_x - 3, top_y - 6, 5, 6, fin_col, fin_edge)
		PixelPainter.rect(img, ridge_x - 2, top_y - 5, 2, 2, fin_hi)
		_px_box(img, ridge_x + top_w - 2, top_y - 6, 5, 6, fin_col, fin_edge)
		PixelPainter.rect(img, ridge_x + top_w - 1, top_y - 5, 2, 2, fin_hi)
		if gilded:
			# Soaring shachihoko curved tail tips
			_px_box(img, ridge_x - 4, top_y - 9, 4, 4, GOLD_HI, fin_edge)
			_px_box(img, ridge_x + top_w, top_y - 9, 4, 4, GOLD_HI, fin_edge)


static func _px_colored_roof(img: Image, cx: int, top_y: int, top_w: int, bot_w: int, h: int, c_dark: Color, c_mid: Color, c_hi: Color, gilded := false, flat_iron := false) -> void:
	var edge := c_dark.darkened(0.32)
	for row in range(h):
		var frac := float(row) / float(maxi(1, h - 1))
		var curve := frac if flat_iron else frac * frac
		var rw := roundi(lerpf(float(top_w), float(bot_w), lerpf(frac, curve, 0.35)))
		if rw % 2 != 0:
			rw += 1
		var rx := cx - rw / 2
		var ry := top_y + row
		PixelPainter.rect(img, rx - 1, ry, rw + 2, 1, edge)
		_mark_roof_rect(rx, ry, rw, 1)
		var col := c_hi if (row % 4 == 0) else (c_dark if (row % 4 == 3) else c_mid)
		PixelPainter.rect(img, rx, ry, rw, 1, col)
		var step := 6 if flat_iron else 4
		for tx in range(rx + 2, rx + rw - 1, step):
			img.set_pixel(tx, ry, c_dark)
			if row % 4 == 1 and tx + 1 < rx + rw:
				img.set_pixel(tx + 1, ry, c_hi)
	var eave_x := cx - bot_w / 2 - 2
	_px_box(img, eave_x, top_y + h - 1, bot_w + 4, 3, c_dark, edge)
	PixelPainter.rect(img, eave_x + 1, top_y + h, bot_w + 2, 1, GOLD if gilded else c_hi)
	_mark_roof_rect(eave_x + 1, top_y + h - 1, bot_w + 2, 2)
	var ridge_x := cx - top_w / 2
	_px_box(img, ridge_x, top_y - 3, top_w, 4, c_mid, edge)
	PixelPainter.rect(img, ridge_x + 1, top_y - 2, top_w - 2, 1, GOLD_HI if gilded else c_hi)
	_mark_roof_rect(ridge_x, top_y - 2, top_w, 3)
	var fin_col := GOLD if gilded else c_hi
	var fin_hi := GOLD_HI if gilded else PLASTER_HI
	var fin_edge := Color("6b4f24") if gilded else edge
	_px_box(img, ridge_x - 3, top_y - 6, 5, 6, fin_col, fin_edge)
	PixelPainter.rect(img, ridge_x - 2, top_y - 5, 2, 2, fin_hi)
	_px_box(img, ridge_x + top_w - 2, top_y - 6, 5, 6, fin_col, fin_edge)
	PixelPainter.rect(img, ridge_x + top_w - 1, top_y - 5, 2, 2, fin_hi)
	if gilded:
		_px_box(img, ridge_x - 4, top_y - 9, 4, 4, GOLD_HI, fin_edge)
		_px_box(img, ridge_x + top_w, top_y - 9, 4, 4, GOLD_HI, fin_edge)


static func _px_gable_roof(img: Image, cx: int, apex_y: int, w: int, h: int, wall_col: Color, c_dark: Color, c_mid: Color, c_hi: Color, gilded := false) -> void:
	# Pointed Japanese Machiya / Irimoya front triangular gable (妻入山墙)
	var edge := c_dark.darkened(0.32)
	for row in range(h):
		var frac := float(row) / float(maxi(1, h - 1))
		var rw := maxi(4, roundi(lerpf(4.0, float(w), frac)))
		if rw % 2 != 0:
			rw += 1
		var rx := cx - rw / 2
		var ry := apex_y + row
		# Outer dark eave rafters (破风板)
		PixelPainter.rect(img, rx - 3, ry, 4, 1, edge)
		PixelPainter.rect(img, rx - 2, ry, 2, 1, c_hi if row % 2 == 0 else c_mid)
		PixelPainter.rect(img, rx + rw - 1, ry, 4, 1, edge)
		PixelPainter.rect(img, rx + rw, ry, 2, 1, c_hi if row % 2 == 0 else c_mid)
		_mark_roof_rect(rx - 2, ry, 3, 1)
		_mark_roof_rect(rx + rw - 1, ry, 3, 1)
		# Inner gable plaster/timber triangle
		if rw > 4:
			PixelPainter.rect(img, rx + 1, ry, rw - 2, 1, wall_col)
			if row % 4 == 0:
				PixelPainter.rect(img, rx + 2, ry, rw - 4, 1, WOOD_MID)
	# Ridge finial at apex
	_px_box(img, cx - 3, apex_y - 4, 6, 5, GOLD if gilded else c_mid, Color("6b4f24") if gilded else edge)
	PixelPainter.rect(img, cx - 2, apex_y - 3, 4, 1, GOLD_HI if gilded else c_hi)
	_mark_roof_rect(cx - 2, apex_y - 3, 4, 4)
	# Bottom bargeboard trim
	_px_box(img, cx - w / 2 - 4, apex_y + h - 1, w + 8, 3, c_dark, edge)
	PixelPainter.rect(img, cx - w / 2 - 3, apex_y + h, w + 6, 1, GOLD if gilded else c_hi)
	_mark_roof_rect(cx - w / 2 - 3, apex_y + h - 1, w + 6, 2)


static func _px_torii(img: Image, cx: int, ground_y: int, w: int, h: int, gilded := false) -> void:
	# Iconic vermilion Japanese shrine Torii gate (朱红鸟居)
	var half := w / 2
	var post_x_l := cx - half + 5
	var post_x_r := cx + half - 9
	# Stone pillar pedestals (龟腹)
	_px_box(img, post_x_l - 1, ground_y - 4, 6, 4, STONE_DARK, OUTLINE_STONE)
	_px_box(img, post_x_r - 1, ground_y - 4, 6, 4, STONE_DARK, OUTLINE_STONE)
	# Vermilion pillars
	_px_box(img, post_x_l, ground_y - h + 4, 4, h - 7, VERMILION, OUTLINE_VERMILION)
	PixelPainter.rect(img, post_x_l + 1, ground_y - h + 5, 1, h - 9, VERMILION_HI)
	_px_box(img, post_x_r, ground_y - h + 4, 4, h - 7, VERMILION, OUTLINE_VERMILION)
	PixelPainter.rect(img, post_x_r + 1, ground_y - h + 5, 1, h - 9, VERMILION_HI)
	# Lower tie beam (贯)
	_px_box(img, cx - half + 1, ground_y - h + 10, w - 2, 4, VERMILION, OUTLINE_VERMILION)
	PixelPainter.rect(img, cx - half + 2, ground_y - h + 11, w - 4, 1, VERMILION_HI)
	# Upper sweeping lintel (笠木) with dark cap & curved tips
	_px_box(img, cx - half - 2, ground_y - h + 3, w + 4, 4, VERMILION, OUTLINE_VERMILION)
	_px_box(img, cx - half - 3, ground_y - h + 1, w + 6, 3, TILE_DARK, OUTLINE_TILE)
	PixelPainter.rect(img, cx - half - 4, ground_y - h, 4, 2, TILE_DARK)
	PixelPainter.rect(img, cx + half, ground_y - h, 4, 2, TILE_DARK)
	_mark_roof_rect(cx - half - 3, ground_y - h, w + 6, 4)
	# Central gilded shrine plaque (额束)
	_px_box(img, cx - 3, ground_y - h + 5, 6, 7, DOOR_DARK, OUTLINE_WOOD)
	PixelPainter.rect(img, cx - 2, ground_y - h + 6, 4, 5, GOLD_HI if gilded else GOLD)
	if _layer_active:
		_mark_light_rect(cx - 2, ground_y - h + 6, 4, 5, Color(0.0, 0.72, 0.0, 1.0))


static func _px_taiko(img: Image, cx: int, ground_y: int, r: int) -> void:
	# Traditional mounted Taiko war drum on wooden stand
	_px_box(img, cx - r - 2, ground_y - 5, (r + 2) * 2, 5, WOOD_DARK, OUTLINE_WOOD)
	_px_box(img, cx - r, ground_y - r * 2 - 2, r * 2, r * 2, VERMILION, OUTLINE_VERMILION)
	_px_box(img, cx - r + 2, ground_y - r * 2, r * 2 - 4, r * 2 - 4, PLASTER_HI, OUTLINE_PLASTER)
	# Mitsudomoe / crimson swirl emblem in drum center
	PixelPainter.rect(img, cx - 2, ground_y - r - 2, 4, 4, VERMILION)
	PixelPainter.rect(img, cx - 1, ground_y - r - 1, 2, 2, GOLD_HI)


static func _px_stone_base(img: Image, cx: int, y: int, w: int, h: int, sloped := false) -> void:
	for row in range(h):
		var expand := roundi(float(row) * 0.45) if sloped else 0
		var rw := w + expand * 2
		var rx := cx - rw / 2
		PixelPainter.rect(img, rx - 1, y + row, rw + 2, 1, OUTLINE_STONE)
		var col := STONE_HI if row == 1 else (STONE_DARK if row == h - 1 else STONE_MID)
		PixelPainter.rect(img, rx, y + row, rw, 1, col)
		if row % 4 == 0 and row > 0:
			PixelPainter.rect(img, rx, y + row, rw, 1, OUTLINE_STONE)
		var block_step := 10
		var shift := 5 if (row / 4) % 2 == 1 else 0
		for sx in range(rx + shift + 4, rx + rw - 3, block_step):
			img.set_pixel(sx, y + row, OUTLINE_STONE)
			if sx + 1 < rx + rw - 1 and row % 4 == 1:
				img.set_pixel(sx + 1, y + row, STONE_HI)


static func _px_lantern(img: Image, cx: int, top_y: int, warm := true) -> void:
	var baked := warm and not _layer_active
	PixelPainter.rect(img, cx, top_y - 1, 1, 2, OUTLINE_WOOD)
	_px_box(img, cx - 2, top_y + 1, 5, 6, SHOJI_LIT if baked else SHOJI_WARM, OUTLINE_WOOD)
	PixelPainter.rect(img, cx - 1, top_y + 2, 3, 2, EMBER_HI if baked else PLASTER_HI)
	PixelPainter.rect(img, cx - 1, top_y + 5, 3, 1, VERMILION)
	if _layer_active:
		_mark_light_rect(cx - 1, top_y + 2, 3, 4, Color(0.0, 1.0, 0.0, 1.0))


static func _px_banner(img: Image, x: int, ground_y: int, h: int, fill: Color, accent: Color, right_facing := true) -> void:
	PixelPainter.rect(img, x, ground_y - h, 2, h, OUTLINE_WOOD)
	PixelPainter.rect(img, x, ground_y - h + 1, 1, h - 2, WOOD_HI)
	PixelPainter.rect(img, x - 1, ground_y - h - 2, 4, 2, GOLD)
	var bx := x + 2 if right_facing else x - 9
	_px_box(img, bx, ground_y - h + 2, 9, mini(18, h - 8), fill, fill.darkened(0.42))
	PixelPainter.rect(img, bx + 2, ground_y - h + 5, 5, 3, accent)
	PixelPainter.rect(img, bx + 3, ground_y - h + 10, 3, 2, GOLD_HI)


static func _px_noren(img: Image, x: int, y: int, w: int, h: int, fill: Color, hi: Color) -> void:
	# Clear any underlying shoji light mask so dark cloth noren stays crisp over glowing doorways!
	_set_light_rect(x, y, w, h, Color(0.0, 0.0, 0.0, 0.0))
	var edge := fill.darkened(0.40)
	var panels := maxi(2, w / 8)
	var pw := w / panels
	for i in range(panels):
		var px := x + i * pw
		var cw := (x + w - px) if i == panels - 1 else pw
		_px_box(img, px, y, cw, h, fill, edge)
		if cw > 3:
			PixelPainter.rect(img, px + 1, y + 1, cw - 2, 1, hi)
			PixelPainter.rect(img, px + cw / 2 - 1, y + h / 2, 2, 2, PLASTER_HI)


static func _px_hearth(img: Image, x: int, y: int, w: int, h: int, bright := true) -> void:
	# Arched stone smelter mouth with dark iron frame, layered coal bed & organic flame tongues (B channel)
	_px_box(img, x - 2, y - 2, w + 4, h + 2, STONE_MID, OUTLINE_STONE)
	PixelPainter.rect(img, x - 1, y - 1, w + 2, 2, STONE_HI)
	# Recessed smoky interior with slight arched stone shoulder pixels
	_px_box(img, x, y + 1, w, h - 1, Color("241916"), OUTLINE_STONE)
	PixelPainter.rect(img, x + 1, y + 2, 2, 2, STONE_DARK)
	PixelPainter.rect(img, x + w - 3, y + 2, 2, 2, STONE_DARK)
	if w > 6 and h > 6:
		# Deep smoky upper cavity + dark glowing coal bed at base (no flat yellow box!)
		var baked := bright and not _layer_active
		var coal_y := y + h - 6
		PixelPainter.rect(img, x + 2, coal_y - 2, w - 4, 4, EMBER_DARK if baked else Color("3a1c16"))
		PixelPainter.rect(img, x + 3, coal_y, w - 6, 4, EMBER_MID if baked else Color("542519"))
		if baked:
			PixelPainter.rect(img, x + 5, y + h - 4, w - 10, 2, EMBER_HI)
		if _layer_active:
			# Layered vertical hearth glow: soft warm chimney reflection above, irregular flame tongues in middle, hot coals at base.
			_mark_light_rect(x + 2, y + 4, w - 4, maxi(2, h - 10), Color(0.0, 0.0, 0.34, 1.0))
			_mark_light_rect(x + 3, coal_y - 3, w - 6, 4, Color(0.0, 0.0, 0.68, 1.0))
			# Organic flame peaks
			var fx := x + 4
			var f_idx := 0
			while fx < x + w - 5:
				var fh := 3 + ((f_idx * 5) % 4)
				_mark_light_rect(fx, coal_y - fh, 3, fh, Color(0.0, 0.0, 0.82, 1.0))
				fx += 5
				f_idx += 1
			if bright:
				_mark_light_rect(x + 3, y + h - 5, w - 6, 3, Color(0.0, 0.0, 1.0, 1.0))
				_mark_light_rect(x + w / 2 - 4, coal_y - 2, 8, 4, Color(0.0, 0.0, 0.90, 1.0))
		# Dark forged iron grate posts & stone hearth sill
		for gx in range(x + 5, x + w - 4, 6):
			PixelPainter.rect(img, gx, y + 2, 1, h - 4, Color("2e1e18"))
			if _layer_active:
				_set_light_rect(gx, y + 2, 1, h - 4, Color(0.0, 0.0, 0.18, 1.0))
		_px_box(img, x - 1, y + h - 2, w + 2, 3, STONE_DARK, OUTLINE_STONE)
		# Tiny iron anvil silhouette in front-right of furnace when wide enough
		if w >= 26:
			var ax := x + w - 11
			_px_box(img, ax + 1, y + h - 4, 6, 4, WOOD_DEEP, OUTLINE_WOOD)
			_px_box(img, ax - 1, y + h - 8, 10, 4, IRON_MID, OUTLINE_TILE)
			PixelPainter.rect(img, ax, y + h - 7, 8, 1, IRON_HI)
			if _layer_active:
				_set_light_rect(ax - 1, y + h - 8, 10, 8, Color(0.0, 0.0, 0.0, 0.0))


static func _build_hq(level: int) -> Dictionary:
	_begin_layers(HQ_W, HQ_H)
	var img := Image.create(HQ_W, HQ_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cx := HQ_W / 2 # 80
	var ground_y := 130 # Matches 416/448 = 0.9285 baseline of old 512x448 canvas!
	var tier := stage_tier(level)
	var sub: int = level - int([1, 6, 12, 21, 30][tier]) # Incremental detail steps within each tier

	var door_rect := Rect2i(cx - 12, ground_y - 26, 24, 20)
	var lanterns: Array[Vector2i] = []
	var flags: Array[Vector2i] = []
	var smoke_anchor := Vector2i(cx + 12, 46)
	var plaque_pos := Vector2i(cx, ground_y - 30)

	if tier == 0:
		# ── TIER 0 (Lv.1–5): 草创营舍 — Warm thatched samurai camp hall ──
		var hall_w := 74 + mini(sub, 4) * 3
		var wall_h := 32
		var base_h := 6
		var base_y := ground_y - base_h
		var wall_y := base_y - wall_h
		_px_stone_base(img, cx, base_y, hall_w + 4, base_h, false)
		# Timber veranda & posts
		_px_box(img, cx - hall_w / 2, wall_y, hall_w, wall_h, WOOD_MID, INK)
		for px in range(cx - hall_w / 2 + 4, cx + hall_w / 2 - 2, 5):
			PixelPainter.rect(img, px, wall_y + 1, 1, wall_h - 2, WOOD_DARK)
		# Upper plastered gable trim on Lv.3+
		if sub >= 2:
			PixelPainter.rect(img, cx - hall_w / 2 + 2, wall_y + 1, hall_w - 4, 7, PLASTER_MID)
			PixelPainter.rect(img, cx - hall_w / 2 + 2, wall_y + 8, hall_w - 4, 1, INK)
		# Corner columns
		_px_box(img, cx - hall_w / 2, wall_y, 5, wall_h, WOOD_DARK, INK)
		PixelPainter.rect(img, cx - hall_w / 2 + 1, wall_y + 1, 1, wall_h - 2, WOOD_HI)
		_px_box(img, cx + hall_w / 2 - 5, wall_y, 5, wall_h, WOOD_DARK, INK)
		PixelPainter.rect(img, cx + hall_w / 2 - 4, wall_y + 1, 1, wall_h - 2, WOOD_HI)
		# Veranda floor beam & wooden steps
		_px_box(img, cx - hall_w / 2 - 3, base_y - 3, hall_w + 6, 4, WOOD_HI, INK)
		_px_box(img, cx - 12, base_y, 24, 6, WOOD_MID, INK)
		PixelPainter.rect(img, cx - 11, base_y + 2, 22, 1, INK)
		PixelPainter.rect(img, cx - 11, base_y + 4, 22, 1, INK)
		# Flanking lattice windows
		var win_w := 14
		_px_shoji(img, cx - hall_w / 2 + 8, wall_y + 10, win_w, 12, false)
		_px_shoji(img, cx + hall_w / 2 - 8 - win_w, wall_y + 10, win_w, 12, false)
		# Central shoji entrance (also animated dynamically on top!)
		door_rect = Rect2i(cx - 12, base_y - 23, 24, 20)
		_px_shoji(img, door_rect.position.x, door_rect.position.y, door_rect.size.x, door_rect.size.y, false)
		# Heavy thatched roof
		var roof_h := 24 + mini(sub, 3)
		_px_roof(img, cx, wall_y - roof_h + 4, hall_w - 18, hall_w + 14, roof_h, true, false)
		# Wooden doorway plaque under the eave above entrance
		plaque_pos = Vector2i(cx, door_rect.position.y - 4)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 6, WOOD_DEEP, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 - 3, wall_y + 6))
		if sub >= 1:
			lanterns.append(Vector2i(cx + hall_w / 2 + 3, wall_y + 6))
		if sub >= 4:
			flags.append(Vector2i(cx - hall_w / 2 - 12, ground_y - 2))
		smoke_anchor = Vector2i(cx + 12, wall_y - roof_h - 2)

	elif tier == 1:
		# ── TIER 1 (Lv.6–11): 瓦舍本阵 — Clay-tiled samurai hall with white shikkui walls ──
		var hall_w := 92 + mini(sub, 5) * 3
		var wall_h := 36
		var base_h := 8
		var base_y := ground_y - base_h
		var wall_y := base_y - wall_h
		_px_stone_base(img, cx, base_y, hall_w + 6, base_h, false)
		# White plastered main body + cedar wainscot (腰板)
		_px_box(img, cx - hall_w / 2, wall_y, hall_w, wall_h, PLASTER_MID, INK)
		PixelPainter.rect(img, cx - hall_w / 2 + 1, wall_y + 1, hall_w - 2, 4, PLASTER_LO)
		_px_box(img, cx - hall_w / 2, base_y - 12, hall_w, 12, WOOD_MID, INK)
		for px in range(cx - hall_w / 2 + 4, cx + hall_w / 2 - 2, 4):
			PixelPainter.rect(img, px, base_y - 11, 1, 10, WOOD_DARK)
		# Structural pillars
		for px in [cx - hall_w / 2, cx - 18, cx + 14, cx + hall_w / 2 - 5]:
			_px_box(img, px, wall_y, 5, wall_h, WOOD_DARK, INK)
			PixelPainter.rect(img, px + 1, wall_y + 1, 1, wall_h - 2, WOOD_HI)
		# Veranda deck + wide stairs
		_px_box(img, cx - hall_w / 2 - 4, base_y - 3, hall_w + 8, 4, WOOD_HI, INK)
		_px_box(img, cx - 14, base_y, 28, 8, WOOD_MID, INK)
		for sy in [base_y + 2, base_y + 5]:
			PixelPainter.rect(img, cx - 13, sy, 26, 1, INK)
		# Shoji windows + grand central shoji entrance
		_px_shoji(img, cx - hall_w / 2 + 8, wall_y + 9, 16, 14, false)
		_px_shoji(img, cx + hall_w / 2 - 24, wall_y + 9, 16, 14, false)
		door_rect = Rect2i(cx - 13, base_y - 25, 26, 22)
		_px_shoji(img, door_rect.position.x, door_rect.position.y, door_rect.size.x, door_rect.size.y, false)
		# Dark clay-tiled gable roof + optional entrance dormer canopy on Lv.9+
		_px_roof(img, cx, wall_y - 24, hall_w - 24, hall_w + 18, 28, false, sub >= 4)
		if sub >= 3:
			_px_roof(img, cx, door_rect.position.y - 9, 20, 34, 8, false, false)
			plaque_pos = Vector2i(cx, door_rect.position.y - 1)
		else:
			plaque_pos = Vector2i(cx, door_rect.position.y - 4)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 - 2, wall_y + 7))
		lanterns.append(Vector2i(cx + hall_w / 2 + 2, wall_y + 7))
		if sub >= 1:
			flags.append(Vector2i(cx - hall_w / 2 - 12, ground_y - 2))
		if sub >= 3:
			flags.append(Vector2i(cx + hall_w / 2 + 12, ground_y - 2))
		smoke_anchor = Vector2i(cx + 16, wall_y - 28)

	elif tier == 2:
		# ── TIER 2 (Lv.12–20): 旅团居馆 — Estate mansion with flanking wings & upper clerestory ──
		var wing_w := 124 + mini(sub, 6) * 2
		var core_w := 76
		var base_h := 10
		var base_y := ground_y - base_h
		var wall_y := base_y - 36
		_px_stone_base(img, cx, base_y, wing_w + 6, base_h, false)
		# Flanking side wings (左右偏厢)
		_px_box(img, cx - wing_w / 2, wall_y + 6, wing_w, 30, PLASTER_MID, INK)
		_px_box(img, cx - wing_w / 2, base_y - 11, wing_w, 11, WOOD_MID, INK)
		_px_shoji(img, cx - wing_w / 2 + 6, wall_y + 12, 16, 12, false)
		_px_shoji(img, cx + wing_w / 2 - 22, wall_y + 12, 16, 12, false)
		_px_roof(img, cx, wall_y - 8, core_w + 12, wing_w + 14, 17, false, false)
		# Central main hall core + upper story pavilion
		_px_box(img, cx - core_w / 2, wall_y, core_w, 36, PLASTER_HI, INK)
		_px_box(img, cx - core_w / 2, base_y - 12, core_w, 12, WOOD_DARK, INK)
		for px in [cx - core_w / 2, cx - 18, cx + 14, cx + core_w / 2 - 4]:
			_px_box(img, px, wall_y, 4, 36, WOOD_DARK, INK)
		_px_box(img, cx - core_w / 2 - 4, base_y - 3, core_w + 8, 4, WOOD_HI, INK)
		_px_box(img, cx - 15, base_y, 30, 10, WOOD_MID, INK)
		for sy in [base_y + 3, base_y + 6]:
			PixelPainter.rect(img, cx - 14, sy, 28, 1, INK)
		door_rect = Rect2i(cx - 14, base_y - 26, 28, 23)
		_px_shoji(img, door_rect.position.x, door_rect.position.y, door_rect.size.x, door_rect.size.y, false)
		# Upper second tier (上层楼阁)
		var up_w := 56 + mini(sub, 5) * 2
		var up_y := wall_y - 24
		_px_box(img, cx - up_w / 2, up_y, up_w, 18, PLASTER_MID, INK)
		_px_shoji(img, cx - 14, up_y + 4, 28, 10, false)
		_px_box(img, cx - up_w / 2 - 2, up_y + 15, up_w + 4, 3, VERMILION, INK)
		_px_roof(img, cx, up_y - 20, up_w - 18, up_w + 22, 22, false, sub >= 4)
		# Entrance Karahafu porch canopy
		_px_roof(img, cx, door_rect.position.y - 9, 20, 36, 8, false, sub >= 5)
		plaque_pos = Vector2i(cx, door_rect.position.y - 1)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(cx - core_w / 2 + 2, wall_y + 7))
		lanterns.append(Vector2i(cx + core_w / 2 - 2, wall_y + 7))
		lanterns.append(Vector2i(cx - wing_w / 2 + 3, wall_y + 12))
		lanterns.append(Vector2i(cx + wing_w / 2 - 3, wall_y + 12))
		flags.append(Vector2i(cx - wing_w / 2 - 7, ground_y - 2))
		flags.append(Vector2i(cx + wing_w / 2 + 7, ground_y - 2))
		smoke_anchor = Vector2i(cx + 16, up_y - 24)

	elif tier == 3:
		# ── TIER 3 (Lv.21–29): 山城本阵 — Fortified 2-story mountain castle on sloped stone Ishigaki ──
		var base_h := 18
		var base_y := ground_y - base_h
		var floor1_w := 112 + mini(sub, 6) * 2
		var floor1_y := base_y - 34
		_px_stone_base(img, cx, base_y, floor1_w - 2, base_h, true)
		# Stone staircase carved into the ishigaki
		_px_box(img, cx - 14, base_y, 28, base_h, STONE_MID, INK)
		for sy in range(base_y + 3, ground_y, 3):
			PixelPainter.rect(img, cx - 13, sy, 26, 1, INK)
			PixelPainter.rect(img, cx - 13, sy - 1, 26, 1, STONE_HI)
		# First fortified level
		_px_box(img, cx - floor1_w / 2, floor1_y, floor1_w, 34, PLASTER_MID, INK)
		_px_box(img, cx - floor1_w / 2, base_y - 12, floor1_w, 12, WOOD_DEEP, INK)
		for px in range(cx - floor1_w / 2 + 6, cx + floor1_w / 2 - 4, 8):
			PixelPainter.rect(img, px, base_y - 11, 2, 10, WOOD_MID)
		_px_shoji(img, cx - floor1_w / 2 + 10, floor1_y + 8, 18, 12, false)
		_px_shoji(img, cx + floor1_w / 2 - 28, floor1_y + 8, 18, 12, false)
		door_rect = Rect2i(cx - 14, base_y - 26, 28, 24)
		_px_shoji(img, door_rect.position.x, door_rect.position.y, door_rect.size.x, door_rect.size.y, false)
		_px_roof(img, cx, floor1_y - 15, floor1_w - 22, floor1_w + 18, 18, false, false)
		# Second castle tower story
		var floor2_w := 74 + mini(sub, 5) * 2
		var floor2_y := floor1_y - 36
		_px_box(img, cx - floor2_w / 2, floor2_y, floor2_w, 24, PLASTER_HI, INK)
		_px_box(img, cx - floor2_w / 2 - 3, floor2_y + 20, floor2_w + 6, 4, VERMILION, INK)
		_px_shoji(img, cx - 22, floor2_y + 6, 16, 11, false)
		_px_shoji(img, cx + 6, floor2_y + 6, 16, 11, false)
		_px_roof(img, cx, floor2_y - 22, floor2_w - 24, floor2_w + 22, 24, false, true)
		plaque_pos = Vector2i(cx, door_rect.position.y - 4)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(cx - 22, floor1_y + 8))
		lanterns.append(Vector2i(cx + 22, floor1_y + 8))
		lanterns.append(Vector2i(cx - floor2_w / 2 + 2, floor2_y + 8))
		lanterns.append(Vector2i(cx + floor2_w / 2 - 2, floor2_y + 8))
		flags.append(Vector2i(cx - floor1_w / 2 - 6, ground_y - 2))
		flags.append(Vector2i(cx + floor1_w / 2 + 6, ground_y - 2))
		smoke_anchor = Vector2i(cx + 18, floor2_y - 26)

	else:
		# ── TIER 4 (Lv.30–39): 天守本阵 — Grand 3-Tier Tenshukaku Keep with golden shachihoko ──
		var base_h := 22
		var base_y := ground_y - base_h
		var f1_w := 122
		var f1_y := base_y - 30
		_px_stone_base(img, cx, base_y, f1_w - 6, base_h, true)
		_px_box(img, cx - 15, base_y, 30, base_h, STONE_MID, INK)
		for sy in range(base_y + 3, ground_y, 3):
			PixelPainter.rect(img, cx - 14, sy, 28, 1, INK)
			PixelPainter.rect(img, cx - 14, sy - 1, 28, 1, STONE_HI)
		# Tier 1 Keep Wall
		_px_box(img, cx - f1_w / 2, f1_y, f1_w, 30, PLASTER_MID, INK)
		_px_box(img, cx - f1_w / 2, base_y - 10, f1_w, 10, WOOD_DEEP, INK)
		_px_shoji(img, cx - f1_w / 2 + 10, f1_y + 7, 18, 11, false)
		_px_shoji(img, cx + f1_w / 2 - 28, f1_y + 7, 18, 11, false)
		door_rect = Rect2i(cx - 14, base_y - 24, 28, 22)
		_px_shoji(img, door_rect.position.x, door_rect.position.y, door_rect.size.x, door_rect.size.y, false)
		_px_roof(img, cx, f1_y - 12, f1_w - 22, f1_w + 18, 15, false, false)
		# Tier 2 Keep Story
		var f2_w := 86
		var f2_y := f1_y - 30
		_px_box(img, cx - f2_w / 2, f2_y, f2_w, 20, PLASTER_HI, INK)
		_px_box(img, cx - f2_w / 2 - 2, f2_y + 17, f2_w + 4, 3, VERMILION, INK)
		_px_shoji(img, cx - 26, f2_y + 5, 16, 10, false)
		_px_shoji(img, cx + 10, f2_y + 5, 16, 10, false)
		_px_roof(img, cx, f2_y - 13, f2_w - 22, f2_w + 20, 15, false, true)
		# Tier 3 Soaring Tenshukaku Crown
		var f3_w := 56 + mini(sub, 6)
		var f3_y := f2_y - 28
		_px_box(img, cx - f3_w / 2, f3_y, f3_w, 18, PLASTER_HI, INK)
		_px_box(img, cx - f3_w / 2 - 3, f3_y + 14, f3_w + 6, 4, VERMILION, INK)
		PixelPainter.rect(img, cx - f3_w / 2 - 2, f3_y + 15, f3_w + 4, 1, GOLD)
		_px_shoji(img, cx - 14, f3_y + 4, 28, 9, false)
		_px_roof(img, cx, f3_y - 19, f3_w - 20, f3_w + 22, 21, false, true)
		plaque_pos = Vector2i(cx, door_rect.position.y - 4)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(cx - 22, f1_y + 7))
		lanterns.append(Vector2i(cx + 22, f1_y + 7))
		lanterns.append(Vector2i(cx - f2_w / 2 + 2, f2_y + 7))
		lanterns.append(Vector2i(cx + f2_w / 2 - 2, f2_y + 7))
		lanterns.append(Vector2i(cx - f3_w / 2 + 1, f3_y + 6))
		lanterns.append(Vector2i(cx + f3_w / 2 - 1, f3_y + 6))
		flags.append(Vector2i(cx - f1_w / 2 - 6, ground_y - 2))
		flags.append(Vector2i(cx + f1_w / 2 + 6, ground_y - 2))
		smoke_anchor = Vector2i(cx + 18, f3_y - 22)

	var masks := _end_layers()
	return {
		"level": level,
		"tier": tier,
		"stage_name": stage_name(level),
		"texture": ImageTexture.create_from_image(img),
		"roof_mask": masks.roof_mask,
		"light_mask": masks.light_mask,
		"has_roof": masks.has_roof,
		"has_light": masks.has_light,
		"canvas_size": Vector2i(HQ_W, HQ_H),
		"ground_y": ground_y,
		"door_rect": door_rect,
		"plaque_pos": plaque_pos,
		"lanterns": lanterns,
		"flags": flags,
		"smoke_anchor": smoke_anchor,
	}


static func _px_barred_vent(img: Image, x: int, y: int, w: int, h: int, bar_col := WOOD_HI) -> void:
	# Warm interior-backed barred Kura ventilation slit (R channel glows at dusk/evening, dims off at late night).
	_px_box(img, x, y, w, h, SHOJI_WARM.darkened(0.18), INK)
	if _layer_active and w > 2 and h > 2:
		_mark_light_rect(x + 1, y + 1, w - 2, h - 2, Color(0.95, 0.0, 0.0, 1.0))
	var gx := x + 3
	while gx < x + w - 2:
		PixelPainter.rect(img, gx, y + 1, 1, h - 2, bar_col)
		if _layer_active:
			_set_light_rect(gx, y + 1, 1, h - 2, Color(0.20, 0.0, 0.0, 1.0))
		gx += 3


static func _build_storehouse_pack(door_open: bool, tier: int, level: int) -> Dictionary:
	_begin_layers(STORE_W, STORE_H)
	var img := Image.create(STORE_W, STORE_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var ground_y := 81
	var body_cx := 36
	var lanterns: Array[Vector2i] = []
	var plaque_pos := Vector2i(body_cx, 44)
	var door_rect := Rect2i(24, 48, 24, 27)

	# 1. Foundation plinth (evolves from timber-earth base -> stone footing -> sloped Ishigaki!)
	var base_h := 5 if tier == 0 else (7 if tier == 1 else (9 if tier == 2 else (12 if tier == 3 else 14)))
	var base_y := ground_y - base_h
	var body_w := 46 if tier == 0 else (50 if tier == 1 else (54 if tier == 2 else (56 if tier == 3 else 58)))
	var body_x := body_cx - body_w / 2
	_px_stone_base(img, body_cx, base_y, body_w + 4, base_h, tier >= 3)
	if tier >= 3:
		# Stone entrance steps cut into Ishigaki
		_px_box(img, body_cx - 10, base_y, 20, base_h, STONE_MID, INK)
		for sy in range(base_y + 3, ground_y, 3):
			PixelPainter.rect(img, body_cx - 9, sy, 18, 1, INK)
			PixelPainter.rect(img, body_cx - 9, sy - 1, 18, 1, STONE_HI)

	# 2. Main Kura body (Tier 0 rough timber hut -> Tier 1-2 plastered Kura -> Tier 3-4 grand 2-tier treasury!)
	var wall_h := 34 if tier == 0 else (37 if tier <= 2 else 30)
	var wall_y := base_y - wall_h
	if tier == 0:
		# Rough timber cabin walls with dark plank joints
		_px_box(img, body_x, wall_y, body_w, wall_h, WOOD_MID, INK)
		for px in range(body_x + 4, body_x + body_w - 2, 4):
			PixelPainter.rect(img, px, wall_y + 1, 1, wall_h - 2, WOOD_DARK)
		_px_box(img, body_x, wall_y, 4, wall_h, WOOD_DARK, INK)
		PixelPainter.rect(img, body_x + 1, wall_y + 1, 1, wall_h - 2, WOOD_HI)
		_px_box(img, body_x + body_w - 4, wall_y, 4, wall_h, WOOD_DARK, INK)
		PixelPainter.rect(img, body_x + body_w - 3, wall_y + 1, 1, wall_h - 2, WOOD_HI)
	else:
		# Thick lime-plaster shikkui walls + cedar wainscot (腰板)
		var wall_fill := PLASTER_HI if tier >= 3 else PLASTER_MID
		_px_box(img, body_x, wall_y, body_w, wall_h, wall_fill, INK)
		PixelPainter.rect(img, body_x + 1, wall_y + 1, body_w - 2, 3, PLASTER_LO)
		var wainscot_h := 12 if tier <= 2 else 9
		var wainscot_col := WOOD_DEEP if tier >= 3 else WOOD_MID
		_px_box(img, body_x, base_y - wainscot_h, body_w, wainscot_h, wainscot_col, INK)
		for px in range(body_x + 4, body_x + body_w - 3, 4):
			PixelPainter.rect(img, px, base_y - wainscot_h + 1, 1, wainscot_h - 2, WOOD_DARK)
			if tier <= 2:
				PixelPainter.rect(img, px + 1, base_y - wainscot_h + 1, 1, wainscot_h - 2, WOOD_HI)
		# Heavy corner pillars (with iron/gold reinforcement on T2+)
		for px in [body_x, body_x + body_w - 5]:
			_px_box(img, px, wall_y, 5, wall_h, WOOD_DEEP if tier >= 2 else WOOD_DARK, INK)
			PixelPainter.rect(img, px + 1, wall_y + 1, 1, wall_h - 2, GOLD if tier >= 4 else WOOD_HI)

	# 3. Vault / Storehouse entrance doors (closed vs warm glowing open!)
	var door_w := 20 if tier == 0 else (22 if tier == 1 else 24)
	var door_h := 22 if tier == 0 else (25 if tier <= 2 else 22)
	var door_x := body_cx - door_w / 2
	var door_y := base_y - door_h
	door_rect = Rect2i(door_x, door_y, door_w, door_h)
	_px_box(img, door_x - 2, door_y - 3, door_w + 4, 4, WOOD_DEEP if tier >= 2 else WOOD_DARK, INK)
	PixelPainter.rect(img, door_x - 1, door_y - 2, door_w + 2, 1, GOLD if tier >= 4 else WOOD_HI)
	if door_open:
		_px_box(img, door_x, door_y, door_w, door_h, Color("3c2818"), INK)
		PixelPainter.rect(img, door_x + 1, door_y + 1, door_w - 2, door_h - 2, Color("8a5728"))
		PixelPainter.rect(img, door_x + 3, door_y + 4, door_w - 6, door_h - 8, Color("cf8d3a"))
		_mark_light_rect(door_x + 1, door_y + 1, door_w - 2, door_h - 2, Color(0.95, 0.0, 0.0, 1.0))
		# Glowing gold treasure crates inside
		_px_box(img, door_x + 3, base_y - 10, 9, 9, WOOD_MID, INK)
		PixelPainter.rect(img, door_x + 4, base_y - 9, 7, 2, GOLD_HI)
		_px_box(img, door_x + 10, base_y - 8, 8, 7, WOOD_DARK, INK)
		PixelPainter.rect(img, door_x + 11, base_y - 7, 6, 2, GOLD)
		# Swung-out vault doors
		var leaf_col := WOOD_MID if tier == 0 else DOOR_MID
		_px_box(img, door_x - 6, door_y, 6, door_h, leaf_col, INK)
		_px_box(img, door_x + door_w, door_y, 6, door_h, leaf_col, INK)
		for by in [door_y + 6, door_y + 14]:
			PixelPainter.rect(img, door_x - 5, by, 4, 1, GOLD if tier >= 4 else TILE_HI)
			PixelPainter.rect(img, door_x + door_w + 1, by, 4, 1, GOLD if tier >= 4 else TILE_HI)
	else:
		var d_outer := WOOD_DARK if tier == 0 else DOOR_MID
		var d_inner := WOOD_MID if tier == 0 else DOOR_DARK
		_px_box(img, door_x, door_y, door_w, door_h, d_outer, INK)
		PixelPainter.rect(img, body_cx - 1, door_y + 1, 2, door_h - 2, INK)
		PixelPainter.rect(img, door_x + 2, door_y + 3, door_w / 2 - 3, door_h - 6, d_inner)
		PixelPainter.rect(img, body_cx + 1, door_y + 3, door_w / 2 - 3, door_h - 6, d_inner)
		var band_col := WOOD_HI if tier == 0 else (GOLD if tier >= 4 else TILE_HI)
		for by in [door_y + 5, door_y + 12, door_y + door_h - 5]:
			PixelPainter.rect(img, door_x + 1, by, door_w - 2, 2, INK)
			PixelPainter.rect(img, door_x + 2, by, door_w - 4, 1, band_col)
		var lock_col := GOLD_HI if tier >= 3 else GOLD
		PixelPainter.rect(img, body_cx - 3, door_y + 9, 2, 3, lock_col)
		PixelPainter.rect(img, body_cx + 1, door_y + 9, 2, 3, lock_col)

	# 4. Illuminated barred Kura windows / upper clerestory story & roofs (R channel + Roof mask)
	if tier == 0:
		# Single warm slatted timber window above doorway + thatched roof
		_px_barred_vent(img, body_cx - 7, wall_y + 3, 14, 6, WOOD_HI)
		_px_roof(img, body_cx, wall_y - 17, 30, body_w + 14, 19, true, false)
		plaque_pos = Vector2i(body_cx, door_y - 6)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 14, 5, WOOD_DEEP, GOLD_HI)
		lanterns.append(Vector2i(body_x - 1, wall_y + 6))
	elif tier == 1:
		# Classic plastered grey-tile Kura with barred vent window + flanking lantern
		_px_barred_vent(img, body_cx - 8, wall_y + 3, 16, 6, WOOD_HI)
		_px_roof(img, body_cx, wall_y - 16, 36, body_w + 14, 18, false, false)
		plaque_pos = Vector2i(body_cx, door_y - 5)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 14, 5, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(body_x - 1, wall_y + 6))
		lanterns.append(Vector2i(body_x + body_w + 1, wall_y + 6))
	elif tier == 2:
		# Reinforced double-bay Kura with twin barred upper windows & sturdy clay-tile roof
		_px_barred_vent(img, body_x + 8, wall_y + 4, 13, 7, IRON_HI)
		_px_barred_vent(img, body_x + body_w - 21, wall_y + 4, 13, 7, IRON_HI)
		_px_roof(img, body_cx, wall_y - 17, 40, body_w + 16, 19, false, false)
		plaque_pos = Vector2i(body_cx, door_y - 5)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 6, INDIGO, GOLD_HI)
		lanterns.append(Vector2i(body_x - 1, wall_y + 7))
		lanterns.append(Vector2i(body_x + body_w + 1, wall_y + 7))
	elif tier == 3:
		# Grand 2-tier double-eave Kura with upper treasure gallery & vermilion trim
		_px_barred_vent(img, body_x + 7, wall_y + 4, 10, 7, IRON_HI)
		_px_barred_vent(img, body_x + body_w - 17, wall_y + 4, 10, 7, IRON_HI)
		# Lower sweeping eave
		_px_roof(img, body_cx, wall_y - 10, body_w - 10, body_w + 16, 12, false, false)
		# Upper clerestory vault gallery
		var up_w := 40
		var up_y := wall_y - 22
		_px_box(img, body_cx - up_w / 2, up_y, up_w, 15, PLASTER_HI, INK)
		_px_box(img, body_cx - up_w / 2 - 2, up_y + 12, up_w + 4, 3, VERMILION, INK)
		_px_barred_vent(img, body_cx - 14, up_y + 3, 12, 7, WOOD_HI)
		_px_barred_vent(img, body_cx + 2, up_y + 3, 12, 7, WOOD_HI)
		# Upper grand clay-tile roof
		_px_roof(img, body_cx, up_y - 14, 24, up_w + 18, 16, false, true)
		plaque_pos = Vector2i(body_cx, door_y - 5)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(body_x, wall_y + 6))
		lanterns.append(Vector2i(body_x + body_w, wall_y + 6))
	else:
		# Tier 4 (Lv.30+): Gold-crested citadel treasury wing with soaring golden shachihoko!
		_px_barred_vent(img, body_x + 7, wall_y + 4, 10, 7, GOLD)
		_px_barred_vent(img, body_x + body_w - 17, wall_y + 4, 10, 7, GOLD)
		_px_roof(img, body_cx, wall_y - 9, body_w - 8, body_w + 16, 11, false, true)
		# Upper gilded treasury tower
		var up_w := 42
		var up_y := wall_y - 22
		_px_box(img, body_cx - up_w / 2, up_y, up_w, 15, PLASTER_HI, INK)
		_px_box(img, body_cx - up_w / 2 - 2, up_y + 12, up_w + 4, 3, VERMILION, INK)
		PixelPainter.rect(img, body_cx - up_w / 2 - 1, up_y + 13, up_w + 2, 1, GOLD_HI)
		_px_shoji(img, body_cx - 15, up_y + 3, 12, 8, false)
		_px_shoji(img, body_cx + 3, up_y + 3, 12, 8, false)
		_px_roof(img, body_cx, up_y - 14, 26, up_w + 18, 16, false, true)
		plaque_pos = Vector2i(body_cx, door_y - 5)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(body_x, wall_y + 6))
		lanterns.append(Vector2i(body_x + body_w, wall_y + 6))
		lanterns.append(Vector2i(body_cx - up_w / 2 - 1, up_y + 4))
		lanterns.append(Vector2i(body_cx + up_w / 2 + 1, up_y + 4))

	# 5. Right-side timber supply lean-to (scales up with tier: logs -> crates & iron -> gold treasure coffers!)
	var wing_x := body_x + body_w - 1
	var wing_w := 26 if tier <= 1 else 28
	var post_x := mini(STORE_W - 7, wing_x + wing_w - 4)
	_px_box(img, post_x, ground_y - 28, 4, 28, WOOD_DEEP if tier >= 3 else WOOD_MID, INK)
	PixelPainter.rect(img, post_x + 1, ground_y - 27, 1, 26, GOLD if tier >= 4 else WOOD_HI)
	for r in 6:
		var ry := ground_y - 33 + r
		var rw := mini(STORE_W - wing_x - 2, wing_w - 2 + r)
		PixelPainter.rect(img, wing_x, ry, rw + 1, 1, INK)
		var r_col: Color
		if tier == 0:
			r_col = THATCH_HI if r == 1 else THATCH_MID
		else:
			r_col = GOLD if (tier >= 4 and r == 5) else (TILE_HI if r == 1 else TILE_MID)
		PixelPainter.rect(img, wing_x + 1, ry, maxi(1, rw - 1), 1, r_col)
		_mark_roof_rect(wing_x + 1, ry, maxi(1, rw - 1), 1)
	PixelPainter.rect(img, wing_x, ground_y - 27, mini(STORE_W - wing_x - 1, wing_w + 4), 2, INK)

	# Goods stacked beneath the lean-to
	_px_box(img, wing_x + 2, ground_y - 16, 14, 16, WOOD_MID, INK)
	PixelPainter.rect(img, wing_x + 3, ground_y - 15, 12, 1, WOOD_HI)
	PixelPainter.rect(img, wing_x + 3, ground_y - 10, 12, 1, INK)
	PixelPainter.rect(img, wing_x + 8, ground_y - 12, 3, 3, GOLD_HI if tier >= 3 else GOLD)
	if tier >= 1:
		for ix in [wing_x + 2, wing_x + 8]:
			_px_box(img, ix, ground_y - 20, 7, 4, IRON_MID, INK)
			PixelPainter.rect(img, ix + 1, ground_y - 19, 5, 1, IRON_HI)
	if tier >= 2:
		_px_box(img, wing_x + 5, ground_y - 23, 7, 4, GOLD if tier >= 4 else IRON_MID, INK)
		PixelPainter.rect(img, wing_x + 6, ground_y - 22, 5, 1, GOLD_HI if tier >= 4 else IRON_HI)
	for pos in [Vector2i(wing_x + 16, ground_y - 6), Vector2i(wing_x + 21, ground_y - 6), Vector2i(wing_x + 18, ground_y - 11)]:
		if pos.x + 6 < STORE_W:
			_px_box(img, pos.x, pos.y, 6, 6, WOOD_MID, INK)
			PixelPainter.rect(img, pos.x + 1, pos.y + 1, 4, 4, LOG_END)

	var masks := _end_layers()
	return {
		"level": level,
		"tier": tier,
		"texture": ImageTexture.create_from_image(img),
		"roof_mask": masks.roof_mask,
		"light_mask": masks.light_mask,
		"has_roof": masks.has_roof,
		"has_light": masks.has_light,
		"canvas_size": Vector2i(STORE_W, STORE_H),
		"ground_y": ground_y,
		"lanterns": lanterns,
		"plaque_pos": plaque_pos,
		"door_rect": door_rect,
	}


static func _build_recruit_hall_pack(lit: bool, tier: int, level: int) -> Dictionary:
	_begin_layers(RECRUIT_W, RECRUIT_H)
	var img := Image.create(RECRUIT_W, RECRUIT_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cx := RECRUIT_W / 2 # 52
	var ground_y := 81
	var lanterns: Array[Vector2i] = []
	var plaque_pos := Vector2i(cx, 38)
	var noren_rect := Rect2i(cx - 12, 46, 24, 7)

	# 1. Foundation plinth & elevated wooden veranda (evolves from timber deck -> stone footing -> sloped Ishigaki)
	var base_h := 5 if tier == 0 else (7 if tier == 1 else (8 if tier == 2 else (11 if tier == 3 else 13)))
	var base_y := ground_y - base_h
	var hall_w := 68 if tier == 0 else (74 if tier == 1 else (80 if tier == 2 else (82 if tier == 3 else 84)))
	_px_stone_base(img, cx, base_y, hall_w + 4, base_h, tier >= 3)
	_px_box(img, cx - hall_w / 2 - 3, base_y - 3, hall_w + 6, 4, WOOD_HI, INK)
	# Entrance steps
	var step_col := STONE_MID if tier >= 3 else WOOD_MID
	_px_box(img, cx - 12, base_y, 24, base_h, step_col, INK)
	for sy in range(base_y + 2, ground_y, 3):
		PixelPainter.rect(img, cx - 11, sy, 22, 1, INK)

	# 2. Lower tea hall walls & shoji windows (R channel) + subtle tea brazier window glow (B channel)
	var wall_h := 30 if tier == 0 else (33 if tier <= 2 else 28)
	var wall_y := base_y - wall_h
	if tier == 0:
		# Rustic thatched timber tea shelter
		_px_box(img, cx - hall_w / 2, wall_y, hall_w, wall_h, WOOD_MID, INK)
		for px in range(cx - hall_w / 2 + 4, cx + hall_w / 2 - 3, 5):
			PixelPainter.rect(img, px, wall_y + 1, 1, wall_h - 2, WOOD_DARK)
	else:
		var wall_fill := PLASTER_HI if tier >= 3 else PLASTER_MID
		_px_box(img, cx - hall_w / 2, wall_y, hall_w, wall_h, wall_fill, INK)
		var wainscot_h := 10 if tier <= 2 else 8
		_px_box(img, cx - hall_w / 2, base_y - wainscot_h, hall_w, wainscot_h, WOOD_DEEP if tier >= 3 else WOOD_MID, INK)
	# Structural cedar columns
	for px in [cx - hall_w / 2, cx - 17, cx + 13, cx + hall_w / 2 - 4]:
		_px_box(img, px, wall_y, 4, wall_h, WOOD_DEEP if tier >= 2 else WOOD_DARK, INK)
		PixelPainter.rect(img, px + 1, wall_y + 1, 1, wall_h - 2, GOLD if tier >= 4 else WOOD_HI)

	# Glowing central shoji entrance + flanking tea parlor lattice windows (R channel)
	var door_w := 24 if tier == 0 else 26
	var door_h := 20 if tier == 0 else (22 if tier <= 2 else 20)
	var door_y := base_y - door_h - 2
	_px_shoji(img, cx - door_w / 2, door_y, door_w, door_h, lit)
	var side_w := 12 if tier <= 1 else 14
	var side_h := 12 if tier == 0 else 14
	_px_shoji(img, cx - hall_w / 2 + 6, wall_y + 8, side_w, side_h, lit)
	_px_shoji(img, cx + hall_w / 2 - 6 - side_w, wall_y + 8, side_w, side_h, lit)
	# Warm simmering tea-brazier glow in lower right tea alcove (B channel subtle flicker!)
	PixelPainter.rect(img, cx + hall_w / 2 - 6 - side_w + 3, wall_y + 8 + side_h - 5, side_w - 6, 3, Color("6e321a"))
	if _layer_active:
		_mark_light_rect(cx + hall_w / 2 - 6 - side_w + 2, wall_y + 8 + side_h - 6, side_w - 4, 4, Color(0.0, 0.0, 0.85, 1.0))

	# Tea house entrance noren curtain
	noren_rect = Rect2i(cx - door_w / 2, door_y + 1, door_w, 7)
	var noren_fill := VERMILION if tier >= 3 else INDIGO
	var noren_hi := VERMILION_HI if tier >= 3 else INDIGO_HI
	_px_noren(img, noren_rect.position.x, noren_rect.position.y, noren_rect.size.x, noren_rect.size.y, noren_fill, noren_hi)

	# 3. Left vertical wooden signboard ("招贤", stays warmly lit in G channel through late night!)
	var sign_x := cx - hall_w / 2 - 7
	var sign_y := base_y - 24
	_px_box(img, sign_x, sign_y, 7, 20, WOOD_DEEP if tier >= 3 else WOOD_MID, INK)
	PixelPainter.rect(img, sign_x + 1, sign_y + 1, 5, 18, PLASTER_HI)
	PixelPainter.rect(img, sign_x + 2, sign_y + 4, 3, 2, VERMILION)
	PixelPainter.rect(img, sign_x + 2, sign_y + 8, 3, 4, INK)
	PixelPainter.rect(img, sign_x + 2, sign_y + 14, 3, 3, INK)
	if _layer_active:
		_mark_light_rect(sign_x + 1, sign_y + 1, 5, 18, Color(0.0, 0.72, 0.0, 1.0))

	# 4. Roofs & upper stories across all 5 tiers
	if tier == 0:
		# Tier 0: Rustic thatched tea shelter roof
		_px_roof(img, cx, wall_y - 18, 38, hall_w + 14, 20, true, false)
		plaque_pos = Vector2i(cx, wall_y + 1)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 20, 6, WOOD_DEEP, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 + 1, wall_y + 6))
	elif tier == 1:
		# Tier 1: Plastered grey-tile tea lodge
		_px_roof(img, cx, wall_y - 18, 44, hall_w + 16, 20, false, false)
		plaque_pos = Vector2i(cx, wall_y + 1)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 22, 6, INDIGO, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 + 1, wall_y + 6))
		lanterns.append(Vector2i(cx + hall_w / 2 - 1, wall_y + 6))
	elif tier == 2:
		# Tier 2: Reinforced double-bay tea house with entrance porch dormer & dual lanterns
		_px_roof(img, cx, wall_y - 19, 48, hall_w + 16, 21, false, false)
		_px_roof(img, cx, door_y - 8, 18, 32, 7, false, false)
		plaque_pos = Vector2i(cx, door_y - 2)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 22, 6, INDIGO, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 + 1, wall_y + 7))
		lanterns.append(Vector2i(cx + hall_w / 2 - 1, wall_y + 7))
	elif tier == 3:
		# Tier 3: Grand double-eave 2-story tea pavilion with vermilion upper balcony
		_px_roof(img, cx, wall_y - 10, hall_w - 14, hall_w + 16, 12, false, false)
		var up_w := 56
		var up_y := wall_y - 23
		_px_box(img, cx - up_w / 2, up_y, up_w, 16, PLASTER_HI, INK)
		_px_box(img, cx - up_w / 2 - 2, up_y + 13, up_w + 4, 3, VERMILION, INK)
		_px_shoji(img, cx - 20, up_y + 3, 16, 9, lit)
		_px_shoji(img, cx + 4, up_y + 3, 16, 9, lit)
		_px_roof(img, cx, up_y - 14, 32, up_w + 20, 16, false, true)
		plaque_pos = Vector2i(cx, wall_y + 1)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 24, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 + 1, wall_y + 6))
		lanterns.append(Vector2i(cx + hall_w / 2 - 1, wall_y + 6))
		lanterns.append(Vector2i(cx - up_w / 2, up_y + 5))
		lanterns.append(Vector2i(cx + up_w / 2, up_y + 5))
	else:
		# Tier 4 (Lv.30+): Gold-crested citadel tea pavilion with golden shachihoko finials!
		_px_roof(img, cx, wall_y - 9, hall_w - 12, hall_w + 16, 11, false, true)
		var up_w := 58
		var up_y := wall_y - 23
		_px_box(img, cx - up_w / 2, up_y, up_w, 16, PLASTER_HI, INK)
		_px_box(img, cx - up_w / 2 - 3, up_y + 12, up_w + 6, 4, VERMILION, INK)
		PixelPainter.rect(img, cx - up_w / 2 - 2, up_y + 13, up_w + 4, 1, GOLD_HI)
		_px_shoji(img, cx - 22, up_y + 3, 16, 8, lit)
		_px_shoji(img, cx + 6, up_y + 3, 16, 8, lit)
		_px_roof(img, cx, up_y - 14, 34, up_w + 22, 16, false, true)
		plaque_pos = Vector2i(cx, wall_y + 1)
		_px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 24, 6, DOOR_DARK, GOLD_HI)
		lanterns.append(Vector2i(cx - hall_w / 2 + 1, wall_y + 6))
		lanterns.append(Vector2i(cx + hall_w / 2 - 1, wall_y + 6))
		lanterns.append(Vector2i(cx - up_w / 2, up_y + 5))
		lanterns.append(Vector2i(cx + up_w / 2, up_y + 5))

	var masks := _end_layers()
	return {
		"level": level,
		"tier": tier,
		"texture": ImageTexture.create_from_image(img),
		"roof_mask": masks.roof_mask,
		"light_mask": masks.light_mask,
		"has_roof": masks.has_roof,
		"has_light": masks.has_light,
		"canvas_size": Vector2i(RECRUIT_W, RECRUIT_H),
		"ground_y": ground_y,
		"lanterns": lanterns,
		"plaque_pos": plaque_pos,
		"noren_rect": noren_rect,
	}


static func _build_streetlamp(tier: int) -> Dictionary:
	# Nearest-neighbor pixel-art Japanese stone/timber roadside streetlamp (街灯 / 石灯笼)
	# Subtly evolves with HQ tier: wooden post (T0) -> carved stone Toro (T1-T2) -> grand bronze-capped estate Toro (T3-T4)
	const W := 20
	const H := 44
	const GY := 41
	_begin_layers(W, H)
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cx := W / 2 # 10

	if tier == 0:
		# Rustic wooden camp post lantern (木柱街灯)
		_px_box(img, cx - 4, GY - 4, 8, 4, STONE_MID, INK)
		PixelPainter.rect(img, cx - 3, GY - 3, 6, 1, STONE_HI)
		_px_box(img, cx - 2, GY - 25, 4, 22, WOOD_MID, INK)
		PixelPainter.rect(img, cx - 1, GY - 24, 1, 20, WOOD_HI)
		# Lantern fire-box (火袋)
		_px_box(img, cx - 4, GY - 33, 8, 9, WOOD_DARK, INK)
		PixelPainter.rect(img, cx - 3, GY - 32, 6, 7, SHOJI_WARM)
		PixelPainter.rect(img, cx, GY - 32, 1, 7, SHOJI_FRAME)
		_mark_light_rect(cx - 3, GY - 32, 6, 7, Color(0.0, 1.0, 0.0, 1.0))
		# Small wooden pitched cap
		_px_box(img, cx - 6, GY - 36, 12, 3, WOOD_DARK, INK)
		PixelPainter.rect(img, cx - 5, GY - 35, 10, 1, WOOD_HI)
		_px_box(img, cx - 4, GY - 38, 8, 3, THATCH_MID, INK)
		PixelPainter.rect(img, cx - 2, GY - 39, 4, 1, THATCH_HI)
		_mark_roof_rect(cx - 5, GY - 39, 10, 5)
	elif tier <= 2:
		# Classic carved Japanese stone Toro lantern (春日石灯笼)
		_px_box(img, cx - 5, GY - 5, 10, 5, STONE_MID, INK)
		PixelPainter.rect(img, cx - 4, GY - 4, 8, 1, STONE_HI)
		_px_box(img, cx - 3, GY - 8, 6, 4, STONE_DARK, INK)
		_px_box(img, cx - 2, GY - 24, 4, 17, STONE_MID, INK)
		PixelPainter.rect(img, cx - 1, GY - 23, 1, 15, STONE_HI)
		# Middle stone platform (中台)
		_px_box(img, cx - 5, GY - 26, 10, 3, STONE_MID, INK)
		PixelPainter.rect(img, cx - 4, GY - 25, 8, 1, STONE_HI)
		# Warm washi fire chamber (火袋)
		_px_box(img, cx - 4, GY - 34, 8, 9, STONE_DARK, INK)
		PixelPainter.rect(img, cx - 3, GY - 33, 6, 7, SHOJI_WARM)
		PixelPainter.rect(img, cx - 1, GY - 33, 1, 7, SHOJI_FRAME)
		PixelPainter.rect(img, cx + 1, GY - 33, 1, 7, SHOJI_FRAME)
		_mark_light_rect(cx - 3, GY - 33, 6, 7, Color(0.0, 1.0, 0.0, 1.0))
		# Curved stone umbrella cap (笠) & lotus jewel finial (宝珠)
		_px_box(img, cx - 7, GY - 37, 14, 3, STONE_MID, INK)
		PixelPainter.rect(img, cx - 6, GY - 36, 12, 1, STONE_HI)
		_px_box(img, cx - 5, GY - 39, 10, 3, STONE_MID, INK)
		PixelPainter.rect(img, cx - 4, GY - 38, 8, 1, STONE_HI)
		_px_box(img, cx - 2, GY - 42, 4, 3, STONE_HI, INK)
		_mark_roof_rect(cx - 6, GY - 41, 12, 6)
	else:
		# Grand samurai estate Toro with bronze-tiled cap, vermilion collar & golden finial
		_px_box(img, cx - 6, GY - 5, 12, 5, STONE_MID, INK)
		PixelPainter.rect(img, cx - 5, GY - 4, 10, 1, STONE_HI)
		_px_box(img, cx - 4, GY - 9, 8, 5, STONE_DARK, INK)
		_px_box(img, cx - 2, GY - 24, 4, 16, WOOD_DEEP, INK)
		PixelPainter.rect(img, cx - 1, GY - 23, 1, 14, VERMILION_HI)
		_px_box(img, cx - 5, GY - 26, 10, 3, VERMILION, INK)
		PixelPainter.rect(img, cx - 4, GY - 25, 8, 1, GOLD)
		# Tall glowing fire chamber
		_px_box(img, cx - 4, GY - 35, 8, 10, WOOD_DEEP, INK)
		PixelPainter.rect(img, cx - 3, GY - 34, 6, 8, SHOJI_WARM)
		PixelPainter.rect(img, cx, GY - 34, 1, 8, SHOJI_FRAME)
		_mark_light_rect(cx - 3, GY - 34, 6, 8, Color(0.0, 1.0, 0.0, 1.0))
		# Sweeping bronze-tiled umbrella roof + golden hoju finial
		_px_box(img, cx - 8, GY - 38, 16, 3, TILE_DARK, INK)
		PixelPainter.rect(img, cx - 7, GY - 37, 14, 1, GOLD)
		_px_box(img, cx - 5, GY - 40, 10, 3, TILE_MID, INK)
		PixelPainter.rect(img, cx - 4, GY - 39, 8, 1, TILE_HI)
		_px_box(img, cx - 2, GY - 43, 4, 4, GOLD, INK)
		PixelPainter.rect(img, cx - 1, GY - 42, 2, 1, GOLD_HI)
		_mark_roof_rect(cx - 7, GY - 41, 14, 5)

	var masks := _end_layers()
	return {
		"tier": tier,
		"texture": ImageTexture.create_from_image(img),
		"roof_mask": masks.roof_mask,
		"light_mask": masks.light_mask,
		"has_roof": masks.has_roof,
		"has_light": masks.has_light,
		"canvas_size": Vector2i(W, H),
		"ground_y": GY,
	}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_hq_cache.clear()
	_store_cache.clear()
	_recruit_cache.clear()
	_lamp_cache.clear()
