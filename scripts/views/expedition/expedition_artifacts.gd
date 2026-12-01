extends RefCounted
## Museum-grade 1x native-resolution sculpted Japanese war-table & battlefield craft artifacts.
## Uses tinted lacquer/umber outlines (zero harsh pure-black borders), soft directional rim lighting,
## multi-step ceramic/wood/brass shading ramps, and a unified optical ground plane (y = 52 on 62px
## map artifacts) so all tabletop instruments align seamlessly with crisp, refined silhouettes.

const PixelPainter = preload("res://scripts/views/shared/pixel_painter.gd")

const UMBER_LINE := Color("2e2017")
const WOOD_DK := Color("3e281a")
const WOOD := Color("69452c")
const WOOD_HI := Color("9c6d48")
const WOOD_SPEC := Color("c29368")
const CEDAR_DK := Color("845e37")
const CEDAR := Color("c4965f")
const CEDAR_HI := Color("e8c796")
const CEDAR_SPEC := Color("f8e4c2")
const WASHI_SH := Color("d5c6a9")
const WASHI := Color("f5eedc")
const WASHI_HI := Color("fffbf2")
const GOLD_DK := Color("8b6120")
const GOLD := Color("d9aa48")
const GOLD_HI := Color("fae294")
const GOLD_SPEC := Color("fff6cf")
const BRONZE_DK := Color("4f3c24")
const BRONZE := Color("8d6d40")
const BRONZE_HI := Color("c7a46b")
const SEAL_DK := Color("762016")
const SEAL := Color("b43726")
const SEAL_HI := Color("df5c45")
const INDIGO_DK := Color("1c3246")
const INDIGO := Color("2e5673")
const INDIGO_HI := Color("5689ad")
const CLAY_DK := Color("685546")
const CLAY := Color("97816e")
const CLAY_HI := Color("c3ae9a")
const CORK_DK := Color("704b2c")
const CORK := Color("ab7a4e")
const CORK_HI := Color("d4a679")
const HIDE_SH := Color("cbb48e")
const HIDE := Color("efe2c4")
const HIDE_HI := Color("fcf5e5")
const EMBER := Color("ff8c38")
const EMBER_HI := Color("ffe594")

const OIL_GLAZES := {
	"whetstone": [Color("86281c"), Color("c44732"), Color("ee7d5e"), Color("fde2aa")],
	"ironwax": [Color("234060"), Color("3d6992"), Color("74a4ca"), Color("d8eef9")],
	"windbalm": [Color("215646"), Color("3a866f"), Color("70c0a4"), Color("daf7ea")],
	"emberoil": [Color("884116"), Color("cc6a26"), Color("f49f4c"), Color("ffe8a6")],
}

const SUPPORTED_KINDS: Array[String] = [
	"team_banner_stand",
	"tiger_tally",
	"ceramic_oil_flask",
	"supply_satchel",
	"war_hanko_seal",
	"wakizashi_stand",
	"map_scroll_corner",
	"mini_team_flag",
	"bronze_hourglass",
	"hyoshigi_clappers",
	"bronze_gong",
	"shogi_redeploy",
	"wooden_reset_peg",
	"codex_scroll_seal",
	"gunbai_fan",
]

static var _cache := {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()


static func has_kind(kind: String) -> bool:
	return SUPPORTED_KINDS.has(kind)


static func list_kinds() -> Array[String]:
	return SUPPORTED_KINDS.duplicate()


static func get_texture(kind: String, variant := "normal") -> ImageTexture:
	var key := "%s|%s" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
	var img: Image
	match kind:
		"team_banner_stand":
			img = _draw_team_banner_stand(variant)
		"tiger_tally":
			img = _draw_tiger_tally(variant)
		"ceramic_oil_flask":
			img = _draw_ceramic_oil_flask(variant)
		"supply_satchel":
			img = _draw_supply_satchel(variant)
		"war_hanko_seal":
			img = _draw_war_hanko_seal(variant)
		"wakizashi_stand":
			img = _draw_wakizashi_stand(variant)
		"map_scroll_corner":
			img = _draw_map_scroll_corner(variant)
		"mini_team_flag":
			img = _draw_mini_team_flag(variant)
		"bronze_hourglass":
			img = _draw_bronze_hourglass(variant)
		"hyoshigi_clappers":
			img = _draw_hyoshigi_clappers(variant)
		"bronze_gong":
			img = _draw_bronze_gong(variant)
		"shogi_redeploy":
			img = _draw_shogi_redeploy(variant)
		"wooden_reset_peg":
			img = _draw_wooden_reset_peg(variant)
		"codex_scroll_seal":
			img = _draw_codex_scroll_seal(variant)
		"gunbai_fan":
			img = _draw_gunbai_fan(variant)
		_:
			img = _draw_tiger_tally("normal")
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _blank(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _soft_outline(img: Image, col: Color = UMBER_LINE, alpha := 0.88) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var copy := img.duplicate() as Image
	var rim := Color(col.r, col.g, col.b, alpha)
	for y in h:
		for x in w:
			if copy.get_pixel(x, y).a > 0.12:
				continue
			var cardinal := false
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and copy.get_pixel(nx, ny).a > 0.65:
					cardinal = true
					break
			if cardinal:
				img.set_pixel(x, y, rim)


static func _rrect(img: Image, x: int, y: int, w: int, h: int, col: Color, r := 2) -> void:
	if w <= 0 or h <= 0:
		return
	var rr := mini(r, mini(w / 2, h / 2))
	PixelPainter.blend_rect(img, x + rr, y, w - rr * 2, h, col)
	PixelPainter.blend_rect(img, x, y + rr, w, h - rr * 2, col)
	if rr >= 2:
		PixelPainter.blend_rect(img, x + 1, y + 1, w - 2, h - 2, col)


static func _line(img: Image, x0: float, y0: float, x1: float, y1: float, col: Color, thickness := 1.0) -> void:
	var dist := Vector2(x1 - x0, y1 - y0).length()
	var steps := maxi(1, ceili(dist * 1.6))
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var px := lerpf(x0, x1, t)
		var py := lerpf(y0, y1, t)
		if thickness <= 1.2:
			PixelPainter.blend_pixel(img, roundi(px), roundi(py), col)
		else:
			PixelPainter.blend_disc(img, px, py, thickness * 0.5, col)


static func _shaded_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, dk: Color, mid: Color, hi: Color, spec: Color = Color(0, 0, 0, 0)) -> void:
	var x0 := floori(cx - rx - 1.0)
	var x1 := ceili(cx + rx + 1.0)
	var y0 := floori(cy - ry - 1.0)
	var y1 := ceili(cy + ry + 1.0)
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var nx := (float(px) + 0.5 - cx) / maxf(1.0, rx)
			var ny := (float(py) + 0.5 - cy) / maxf(1.0, ry)
			var d := sqrt(nx * nx + ny * ny)
			if d > 1.04:
				continue
			var cov := clampf((1.04 - d) / 0.14, 0.0, 1.0)
			# Directional top-left warm lighting
			var lit := clampf(0.54 - nx * 0.36 - ny * 0.42, 0.0, 1.0)
			var base_c := dk.lerp(mid, clampf(lit * 1.7, 0.0, 1.0))
			if lit > 0.58:
				base_c = base_c.lerp(hi, clampf((lit - 0.58) / 0.42, 0.0, 1.0))
			if spec.a > 0.01:
				var sd := Vector2(nx + 0.34, ny + 0.36).length()
				if sd < 0.34:
					base_c = base_c.lerp(spec, (1.0 - sd / 0.34) * spec.a)
			PixelPainter.blend_pixel(img, px, py, Color(base_c.r, base_c.g, base_c.b, cov))


## 1. 甲/乙双队风动军旗座 (52×62 native 1x, ground plane y = 52)
static func _draw_team_banner_stand(variant: String) -> Image:
	var parts := variant.split("|")
	var team := int(parts[0]) if parts.size() > 0 else 0
	var state := parts[1] if parts.size() > 1 else "idle"
	var dark := parts.size() > 2 and parts[2] == "dark"
	var active := state == "active" or state == "fighting"
	var fighting := state == "fighting"

	var img := _blank(52, 62)
	var cloth_dk := SEAL_DK if team == 0 else INDIGO_DK
	var cloth := SEAL if team == 0 else INDIGO
	var cloth_hi := SEAL_HI if team == 0 else INDIGO_HI
	if not active:
		cloth_dk = cloth_dk.lerp(Color("4c4239"), 0.28)
		cloth = cloth.lerp(Color("72675a"), 0.26)
		cloth_hi = cloth_hi.lerp(Color("998c7c"), 0.22)
	elif dark:
		cloth = cloth.lightened(0.08)
		cloth_hi = cloth_hi.lightened(0.12)

	# Turned circular walnut pedestal base resting at y = 52
	_shaded_ellipse(img, 24.0, 49.0, 14.5, 4.2, WOOD_DK, WOOD, WOOD_HI)
	_shaded_ellipse(img, 24.0, 47.0, 11.5, 3.0, WOOD, WOOD_HI, WOOD_SPEC)
	# Brushed brass socket collar
	_rrect(img, 17, 41, 6, 6, GOLD_DK, 1)
	PixelPainter.blend_rect(img, 18, 41, 3, 5, GOLD_HI if active else GOLD)
	PixelPainter.blend_rect(img, 18, 41, 1, 4, GOLD_SPEC)

	# Lacquered bamboo pole & horizontal crossbar
	PixelPainter.blend_rect(img, 18, 8, 3, 35, CEDAR_DK)
	PixelPainter.blend_rect(img, 18, 8, 2, 34, CEDAR)
	PixelPainter.blend_rect(img, 18, 8, 1, 33, CEDAR_HI)
	for node_y in [16, 26, 36]:
		PixelPainter.blend_rect(img, 17, node_y, 5, 1, WOOD_DK)
	# Horizontal top crossbar
	PixelPainter.blend_rect(img, 19, 10, 24, 3, CEDAR_DK)
	PixelPainter.blend_rect(img, 19, 10, 23, 2, CEDAR_HI)
	PixelPainter.blend_pixel(img, 42, 11, GOLD_HI)
	# Gilded giboshi finial at pole crown
	_shaded_ellipse(img, 19.5, 6.0, 3.0, 3.2, GOLD_DK, GOLD, GOLD_HI, GOLD_SPEC)
	PixelPainter.blend_rect(img, 19, 2, 2, 2, GOLD_SPEC)

	# Wind-billowed silk sashimono banner (y 13..40) with natural S-curve folds
	for row in 28:
		var y := 13 + row
		var t := float(row) / 27.0
		var sway := sin(t * 2.1) * 2.2 + t * 2.8
		var fold := sin(t * 7.2) * 0.14
		var x0 := roundi(22.0 + sway)
		var bw := roundi(19.0 - t * 2.5)
		for dx in bw:
			var fx := float(dx) / maxf(1.0, float(bw - 1))
			var shade := clampf(0.55 - fx * 0.35 + fold, 0.0, 1.0)
			var col := cloth_dk.lerp(cloth, clampf(shade * 1.4, 0.0, 1.0))
			if shade > 0.62:
				col = col.lerp(cloth_hi, (shade - 0.62) / 0.38)
			PixelPainter.pixel(img, x0 + dx, y, col)
	# Gold brocade header & tail hem trim
	PixelPainter.blend_rect(img, 22, 13, 19, 2, GOLD_HI if active else GOLD)
	PixelPainter.blend_rect(img, 22, 15, 19, 1, GOLD_DK)
	# Swallow-tail gentle notch & gold stitching near bottom
	PixelPainter.blend_rect(img, 25, 39, 15, 1, GOLD if active else WASHI_SH)
	# Three white silk chichi tie loops along pole
	for ty in [15, 24, 33]:
		PixelPainter.blend_rect(img, 19, ty, 4, 2, WASHI_HI)
		PixelPainter.blend_pixel(img, 20, ty + 1, WASHI_SH)

	# Authentic 「甲」 / 「乙」 calligraphy matching project team_a / team_b banners (#f8edd6 ivory on silk)
	var glyph_col := Color("f8edd6") if active else Color("e4dac4")
	var glyph_sh := cloth_dk.darkened(0.28)
	_draw_team_kanji(img, team, 26, 20, glyph_col, glyph_sh, false)

	_soft_outline(img, UMBER_LINE if team == 0 else INDIGO_DK, 0.86)
	# Warm battle ember star on top-right when fighting
	if fighting:
		_shaded_ellipse(img, 42.0, 7.0, 3.0, 3.0, EMBER, EMBER_HI, WASHI_HI)
		PixelPainter.blend_rect(img, 38, 7, 9, 1, EMBER_HI)
		PixelPainter.blend_rect(img, 42, 3, 1, 9, EMBER_HI)
	return img


static func _draw_team_kanji(img: Image, team: int, ox: int, oy: int, col: Color, shadow: Color, compact: bool) -> void:
	var rows: Array[String]
	if compact:
		if team == 0:
			rows = [
				"XXXXXXX",
				"X..X..X",
				"XXXXXXX",
				"X..X..X",
				"XXXXXXX",
				"...X...",
				"...X...",
				"...X...",
			]
		else:
			rows = [
				"XXXXXX.",
				"....XX.",
				"...XX..",
				"..XX...",
				".XX....",
				".XX...X",
				".XX..XX",
				"..XXXX.",
			]
	else:
		if team == 0:
			rows = [
				"XXXXXXXXXXX",
				"XXXXXXXXXXX",
				"XX...X...XX",
				"XX...X...XX",
				"XXXXXXXXXXX",
				"XX...X...XX",
				"XX...X...XX",
				"XXXXXXXXXXX",
				"XXXXXXXXXXX",
				".....X.....",
				".....X.....",
				".....X.....",
				".....X.....",
			]
		else:
			rows = [
				".XXXXXXXX..",
				".XXXXXXXX..",
				".......XX..",
				"......XX...",
				".....XX....",
				"....XX.....",
				"...XX......",
				"..XX.......",
				"..XX.....X.",
				"..XX....XX.",
				"..XX....XX.",
				"...XXXXXX..",
				"....XXXX...",
			]
	for ry in rows.size():
		var row_str := rows[ry]
		for rx in row_str.length():
			if row_str[rx] == "X":
				PixelPainter.blend_pixel(img, ox + rx, oy + ry + 1, shadow)
	for ry in rows.size():
		var row_str := rows[ry]
		for rx in row_str.length():
			if row_str[rx] == "X":
				PixelPainter.pixel(img, ox + rx, oy + ry, col)


## 2. 雕刻虎符 / 兵符 (52×62 native 1x, resting upright on carved display foot at y = 52)
static func _draw_tiger_tally(variant: String) -> Image:
	var dark := variant.contains("dark")
	var hovered := variant.contains("hover")
	var disabled := variant.contains("disabled")
	var img := _blank(52, 62)

	var body_dk := BRONZE_DK if not disabled else Color("4a453f")
	var body := (BRONZE.lightened(0.08) if hovered else BRONZE) if not disabled else Color("706960")
	var body_hi := (GOLD_HI if hovered else BRONZE_HI) if not disabled else Color("9c9387")
	var gold_c := GOLD_HI if (hovered and not disabled) else (GOLD if not disabled else CLAY_HI)
	if dark and not disabled:
		body = body.lightened(0.10)
		body_hi = body_hi.lightened(0.08)

	# Miniature lacquered walnut cradle stand at base (y = 45..52, aligned with other tabletop items!)
	_shaded_ellipse(img, 26.0, 49.0, 14.0, 3.8, WOOD_DK, WOOD, WOOD_HI)
	_rrect(img, 15, 44, 22, 5, WOOD_DK, 1)
	PixelPainter.blend_rect(img, 16, 44, 20, 2, WOOD_HI)

	# Crimson braided kumihimo cord & graceful hanging tassel on left flank
	_line(img, 24.0, 9.0, 13.0, 18.0, SEAL, 2.0)
	_line(img, 13.0, 18.0, 11.0, 31.0, SEAL_DK, 2.0)
	_shaded_ellipse(img, 11.0, 32.0, 2.4, 2.2, GOLD_DK, GOLD, GOLD_HI)
	_rrect(img, 9, 34, 5, 10, SEAL, 2)
	PixelPainter.blend_rect(img, 10, 35, 2, 8, SEAL_HI)
	PixelPainter.blend_rect(img, 13, 35, 1, 8, SEAL_DK)

	# Sculpted split bronze war-tally tablet (x = 16..38, y = 10..46)
	# Rounded arch top + twin interlocking halves
	_rrect(img, 16, 11, 22, 35, body_dk, 4)
	_rrect(img, 17, 11, 10, 34, body, 3)
	PixelPainter.blend_rect(img, 17, 13, 3, 30, body_hi)
	PixelPainter.blend_rect(img, 18, 12, 1, 28, GOLD_SPEC if not disabled else WASHI)
	# Right interlocking half (slightly deeper patinated bronze)
	_rrect(img, 28, 11, 9, 34, body.darkened(0.14), 3)
	PixelPainter.blend_rect(img, 34, 13, 3, 30, body_dk)
	# Central vertical interlocking seam with subtle shadow
	PixelPainter.blend_rect(img, 26, 13, 2, 31, UMBER_LINE)
	# Twin gilded interlocking tiger-tooth dowels bridging left & right halves
	for dy in [19, 32]:
		_rrect(img, 22, dy, 10, 4, GOLD_DK if not disabled else body_dk, 1)
		PixelPainter.blend_rect(img, 23, dy, 8, 2, gold_c)
		PixelPainter.blend_rect(img, 24, dy, 3, 1, GOLD_SPEC if not disabled else WASHI)
	# Top gilded suspension ring collar & carved tiger-crest brow
	_shaded_ellipse(img, 27.0, 11.0, 6.0, 3.2, GOLD_DK if not disabled else body_dk, gold_c, GOLD_SPEC if not disabled else WASHI)
	_shaded_ellipse(img, 27.0, 11.0, 2.2, 1.5, UMBER_LINE, UMBER_LINE, UMBER_LINE)
	# Fine engraved tally flutes along both flanks
	for fy in [15, 25, 28, 38]:
		PixelPainter.blend_rect(img, 19, fy, 5, 1, body_dk)
		PixelPainter.blend_rect(img, 30, fy, 5, 1, gold_c.lerp(body, 0.35))
	# Bottom brass ferrule band
	PixelPainter.blend_rect(img, 17, 42, 20, 3, GOLD_DK if not disabled else body_dk)
	PixelPainter.blend_rect(img, 18, 42, 18, 1, gold_c)

	_soft_outline(img, UMBER_LINE, 0.86)
	return img


## 5b. 兵锋漆鞘短刀 · 胡桃木刀架 (96×64 native 1x; hover draws blade half an inch with cold forged steel gleam!)
static func _draw_wakizashi_stand(variant: String) -> Image:
	var pressed := variant.contains("pressed")
	var hovered := variant.contains("hover")
	var disabled := variant.contains("disabled")
	var dark := variant.contains("dark")
	var img := _blank(96, 64)

	var stand_dk := Color("21160e") if not disabled else Color("2a2623")
	var stand_mid := Color("3f2b1c") if not disabled else Color("4a443e")
	var stand_hi := Color("6b4b32") if not disabled else Color("665e56")
	var stand_spec := Color("9e7752") if not disabled else Color("827970")

	var saya_dk := Color("161214") if not disabled else Color("262322")
	var saya_mid := Color("292123") if not disabled else Color("3b3735")
	var saya_hi := Color("594746") if not disabled else Color("59534f")
	var cord_dk := Color("6b2219") if not disabled else Color("423b37")
	var cord_mid := Color("a83929") if not disabled else Color("625852")
	var cord_hi := Color("d65b45") if not disabled else Color("7e736c")
	var brass_dk := GOLD_DK if not disabled else Color("4d463e")
	var brass := GOLD if not disabled else Color("786f64")
	var brass_hi := GOLD_HI if not disabled else Color("998f82")
	var brass_spec := GOLD_SPEC if not disabled else Color("b5ab9e")
	if dark and not disabled:
		stand_hi = stand_hi.lightened(0.08)
		saya_hi = saya_hi.lightened(0.10)

	# ── 1. Carved dark-walnut katana-kake wooden stand (resting at y = 55) ──
	# Soft broad base feet
	for fx in [21, 55]:
		_rrect(img, fx, 51, 16, 4, stand_dk, 1)
		PixelPainter.blend_rect(img, fx + 1, 51, 14, 2, stand_mid)
		PixelPainter.blend_rect(img, fx + 2, 51, 12, 1, stand_hi)
	# Twin gracefully tapered walnut upright pillars cradling the scabbard
	for px_base in [26, 60]:
		var top_y := 32 if px_base < 40 else 26
		for y in range(top_y, 52):
			var t := float(y - top_y) / maxf(1.0, float(52 - top_y))
			var half_w := 2.4 + t * 1.1
			var x0 := roundi(float(px_base + 3) - half_w)
			var w := maxi(4, roundi(half_w * 2.0))
			PixelPainter.blend_rect(img, x0, y, w, 1, stand_mid)
			PixelPainter.blend_rect(img, x0, y, 2, 1, stand_hi)
			PixelPainter.blend_rect(img, x0 + w - 1, y, 1, 1, stand_dk)
		# Carved U-cradle rim tips
		PixelPainter.blend_rect(img, px_base, top_y - 2, 2, 3, stand_hi)
		PixelPainter.blend_rect(img, px_base + 5, top_y - 2, 2, 3, stand_dk)
	# Horizontal sculpted lower cross-bar connecting the pillars with subtle gold crest inlay
	_rrect(img, 27, 43, 38, 6, stand_dk, 1)
	PixelPainter.blend_rect(img, 28, 43, 36, 4, stand_mid)
	PixelPainter.blend_rect(img, 29, 43, 34, 1, stand_hi)
	PixelPainter.blend_rect(img, 29, 44, 18, 1, Color(stand_spec.r, stand_spec.g, stand_spec.b, 0.45))
	# Tiny centered antique-gold diamond medallion on stand bar
	for dy in range(-2, 3):
		var hw := 2 - absi(dy)
		PixelPainter.blend_rect(img, 46 - hw, 46 + dy, hw * 2 + 1, 1, brass if absi(dy) == 2 else brass_hi)
	PixelPainter.blend_pixel(img, 46, 45, brass_spec)

	# ── 2. Diagonal heroic weapon geometry (gentle ~10° rising slant left -> right) ──
	var dir := Vector2(1.0, -0.175).normalized()
	var nrm := Vector2(-dir.y, dir.x) # downward normal
	var tail := Vector2(10.0, 35.0)
	var mouth := tail + dir * 48.0 # scabbard koiguchi mouth around (57.3, 26.7)
	var draw_shift := 0.0 if disabled else (12.5 if pressed else (8.5 if hovered else 0.0))

	# ── 3. Exposed forged-steel blade (ONLY visible when hovering / drawing!) ──
	if draw_shift > 0.5:
		var blade_start := mouth - dir * 1.5
		var blade_end := mouth + dir * (draw_shift + 1.5)
		var steps := ceili(draw_shift * 2.2) + 4
		for i in range(steps + 1):
			var frac := float(i) / float(maxi(1, steps))
			var pt := blade_start.lerp(blade_end, frac)
			# Upper razor edge (bright mirror steel) -> mid ridge -> shadowed spine
			for off in range(-2, 3):
				var p := pt + nrm * float(off)
				var bcol: Color
				if off == -2:
					bcol = Color("ffffff") if (hovered or pressed) else Color("e5eef7")
				elif off == -1:
					bcol = Color("dce8f5")
				elif off == 0:
					bcol = Color("a9bccf")
				elif off == 1:
					bcol = Color("74879b")
				else:
					bcol = Color("435161")
				# Subtle wavy hamon temper sheen
				if off == -1 and (i % 4 == 1 or i % 4 == 2):
					bcol = Color("f4f9ff")
				PixelPainter.blend_pixel(img, roundi(p.x), roundi(p.y), bcol)
		# Gleaming brass habaki blade collar hugging the tsuba
		var hab_pos := mouth + dir * maxf(0.0, draw_shift - 2.0)
		for h_i in 4:
			var hp := hab_pos + dir * float(h_i) * 0.8
			for off in range(-2, 3):
				var p := hp + nrm * float(off)
				PixelPainter.blend_pixel(img, roundi(p.x), roundi(p.y), brass_spec if off == -2 else (brass_hi if off <= 0 else brass_dk))
		# Crisp star-glint sparkle on exposed edge
		var glint := mouth + dir * (draw_shift * 0.45) - nrm * 2.0
		var gx := roundi(glint.x)
		var gy := roundi(glint.y)
		PixelPainter.blend_rect(img, gx - 3, gy, 7, 1, Color(1.0, 0.99, 0.94, 0.88))
		PixelPainter.blend_rect(img, gx, gy - 3, 1, 7, Color(1.0, 0.99, 0.94, 0.88))
		PixelPainter.pixel(img, gx, gy, Color.WHITE)

	# ── 4. Kuro-urushi black-lacquered wooden scabbard (saya) ──
	var saya_steps := 56
	for i in range(saya_steps + 1):
		var frac := float(i) / float(saya_steps)
		var pt := tail.lerp(mouth, frac)
		var is_cap := frac < 0.09 or frac > 0.94
		for off in range(-3, 4):
			var p := pt + nrm * float(off)
			var col: Color
			if is_cap:
				col = brass_spec if off == -2 else (brass_hi if off < 0 else (brass if off <= 1 else brass_dk))
			else:
				if off == -3:
					col = saya_dk
				elif off == -2:
					col = saya_hi
				elif off == -1:
					col = saya_hi.lerp(Color("a38a7c"), 0.28) if (frac > 0.16 and frac < 0.86) else saya_hi
				elif off <= 1:
					col = saya_mid
				else:
					col = saya_dk
			PixelPainter.blend_pixel(img, roundi(p.x), roundi(p.y), col)
	# Muted cinnabar silk sageo cord wrapped neatly around center of scabbard + gentle hanging bow
	var cord_center := tail.lerp(mouth, 0.56)
	for ci in range(-4, 5):
		var cp := cord_center + dir * float(ci) * 0.95
		for off in range(-3, 4):
			var p := cp + nrm * float(off)
			var stripe := (ci + off) % 2 == 0
			var ccol := cord_hi if off <= -1 else (cord_mid if (stripe and off <= 1) else cord_dk)
			PixelPainter.blend_pixel(img, roundi(p.x), roundi(p.y), ccol)
	# Graceful draped silk sageo knot dipping softly between the two stand pillars
	var knot_base := cord_center + nrm * 3.5
	_line(img, knot_base.x - 1.0, knot_base.y, knot_base.x - 5.0, knot_base.y + 8.0, cord_dk, 2.2)
	_line(img, knot_base.x - 1.0, knot_base.y, knot_base.x - 4.5, knot_base.y + 7.5, cord_mid, 1.4)
	_line(img, knot_base.x + 1.5, knot_base.y, knot_base.x + 4.5, knot_base.y + 9.0, cord_dk, 2.2)
	_line(img, knot_base.x + 1.5, knot_base.y, knot_base.x + 4.0, knot_base.y + 8.5, cord_hi, 1.3)

	# ── 5. Antique-gold oval tsuba guard & diamond-wrapped tsuka hilt ──
	var tsuba_pos := mouth + dir * (draw_shift + 1.5)
	# Tsuba guard disc perpendicular to blade
	for ti in range(-6, 7):
		var tp := tsuba_pos + nrm * float(ti)
		for thick in range(-1, 2):
			var p := tp + dir * float(thick)
			var tcol := brass_spec if (ti <= -3 and thick <= 0) else (brass_hi if thick <= 0 else brass_dk)
			PixelPainter.blend_pixel(img, roundi(p.x), roundi(p.y), tcol)
	# Wrapped tsuka hilt (19px long, slides smoothly with draw_shift)
	var hilt_start := tsuba_pos + dir * 2.0
	var hilt_end := hilt_start + dir * 18.0
	var hilt_steps := 22
	for i in range(hilt_steps + 1):
		var frac := float(i) / float(hilt_steps)
		var pt := hilt_start.lerp(hilt_end, frac)
		var is_fittings := frac < 0.14 or frac > 0.86
		for off in range(-2, 3):
			var p := pt + nrm * float(off)
			var hcol: Color
			if is_fittings:
				hcol = brass_spec if off == -2 else (brass_hi if off <= 0 else brass_dk)
			else:
				# Classic diamond ito-maki crisscross wrap over warm ivory-charcoal ray skin
				var diag_a := (i + off) % 5 == 0
				var diag_b := (i - off + 20) % 5 == 0
				if off == 0 and not diag_a and not diag_b:
					hcol = Color("d8ccb2") if not disabled else Color("8c8478")
				elif diag_a or diag_b:
					hcol = cord_hi if off < 0 else cord_mid
				else:
					hcol = cord_dk if off > 0 else cord_mid
			PixelPainter.blend_pixel(img, roundi(p.x), roundi(p.y), hcol)
	# Tiny golden menuki hilt ornament at hilt center
	var menuki := hilt_start.lerp(hilt_end, 0.50)
	PixelPainter.blend_disc(img, menuki.x, menuki.y, 1.3, brass_spec)

	_soft_outline(img, UMBER_LINE, 0.84)
	return img


## 3. 釉彩陶瓷药瓶 (52×62 native 1x, ground plane y = 52)
static func _draw_ceramic_oil_flask(variant: String) -> Image:
	var parts := variant.split("|")
	var oil_id := parts[0] if parts.size() > 0 else "empty"
	var hovered := variant.contains("hover")
	var dark := variant.contains("dark")
	var has_oil := OIL_GLAZES.has(oil_id)

	var img := _blank(52, 62)
	var g_dk := CLAY_DK
	var g_mid := CLAY
	var g_hi := CLAY_HI
	var g_spec := Color(WASHI_HI.r, WASHI_HI.g, WASHI_HI.b, 0.45)
	if has_oil:
		var pal: Array = OIL_GLAZES[oil_id]
		g_dk = pal[0]
		g_mid = pal[1]
		g_hi = pal[2]
		g_spec = Color(pal[3].r, pal[3].g, pal[3].b, 0.82)
	if hovered:
		g_mid = g_mid.lightened(0.08)
		g_hi = g_hi.lightened(0.08)
	elif dark and not has_oil:
		g_mid = g_mid.lightened(0.10)
		g_hi = g_hi.lightened(0.08)

	# Turned ceramic foot ring resting cleanly at y = 52
	_shaded_ellipse(img, 26.0, 50.0, 10.5, 3.0, WOOD_DK, CLAY_DK, CLAY)
	# Plump smooth hand-thrown gourd belly (y = 24..50)
	_shaded_ellipse(img, 26.0, 38.0, 14.2, 12.2, g_dk, g_mid, g_hi, g_spec)
	# Subtle upper shoulder curve
	_shaded_ellipse(img, 26.0, 26.5, 7.6, 5.2, g_dk, g_mid, g_hi)
	# Narrow ceramic neck & flared lip
	PixelPainter.blend_rect(img, 22, 16, 8, 10, g_mid)
	PixelPainter.blend_rect(img, 22, 16, 3, 10, g_hi)
	PixelPainter.blend_rect(img, 28, 16, 2, 10, g_dk)
	_shaded_ellipse(img, 26.0, 16.0, 6.2, 2.4, g_dk, g_mid, g_hi)
	# Tapered natural cork stopper (pops 2px upward on hover!)
	var cy_off := -2 if hovered else 0
	_rrect(img, 22, 8 + cy_off, 8, 7, CORK, 2)
	PixelPainter.blend_rect(img, 23, 8 + cy_off, 3, 6, CORK_HI)
	PixelPainter.blend_rect(img, 28, 9 + cy_off, 2, 5, CORK_DK)
	# Braided neck cord & hanging knot
	var cord_col := SEAL if has_oil else CEDAR
	var cord_hi := SEAL_HI if has_oil else CEDAR_HI
	PixelPainter.blend_rect(img, 20, 20, 12, 2, cord_col)
	PixelPainter.blend_rect(img, 21, 20, 7, 1, cord_hi)
	_line(img, 31.0, 21.0, 35.0, 28.0, cord_col, 1.8)
	_shaded_ellipse(img, 35.0, 29.0, 2.0, 2.0, GOLD_DK if has_oil else CEDAR_DK, GOLD_HI if has_oil else CEDAR_HI, WASHI_HI)

	# Curved ceramic glaze specular highlight on left belly
	if has_oil:
		_line(img, 17.5, 31.0, 16.5, 41.0, Color(WASHI_HI.r, WASHI_HI.g, WASHI_HI.b, 0.78), 2.0)
		PixelPainter.blend_disc(img, 18.5, 29.5, 1.4, WASHI_HI)
		# Crisp miniature cream washi apothecary label centered on belly
		_rrect(img, 21, 32, 11, 11, WASHI, 1)
		PixelPainter.blend_rect(img, 22, 32, 9, 1, WASHI_HI)
		PixelPainter.blend_rect(img, 23, 35, 7, 1, g_dk)
		PixelPainter.blend_rect(img, 24, 38, 5, 1, g_mid)
		PixelPainter.blend_rect(img, 23, 40, 7, 1, g_dk)
	else:
		# Subtle potter's wheel ridges on unglazed stoneware
		PixelPainter.blend_rect(img, 15, 36, 22, 1, Color(g_dk.r, g_dk.g, g_dk.b, 0.35))
		PixelPainter.blend_rect(img, 16, 40, 20, 1, Color(g_hi.r, g_hi.g, g_hi.b, 0.32))

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 3b. 和风行军布囊 (52×62 native 1x, ground plane y = 52)
static func _draw_supply_satchel(variant: String) -> Image:
	var active := variant.contains("active")
	var hovered := variant.contains("hover")
	var img := _blank(52, 62)

	var cloth_dk := Color("27394c") if active else Color("4a4033")
	var cloth_mid := Color("3b556e") if active else Color("685b49")
	var cloth_hi := Color("597a96") if active else Color("877761")
	var leather_dk := Color("3f2818")
	var leather_mid := Color("634128")
	var leather_hi := Color("845a3a")
	if hovered:
		cloth_mid = cloth_mid.lightened(0.08)
		cloth_hi = cloth_hi.lightened(0.10)

	# Leather reinforced bottom base resting cleanly at y = 52
	_shaded_ellipse(img, 26.0, 49.0, 14.0, 4.0, leather_dk, leather_mid, leather_hi)
	# Plump woven hemp/indigo travel pouch body (y = 24..50)
	_shaded_ellipse(img, 26.0, 39.0, 15.2, 12.0, cloth_dk, cloth_mid, cloth_hi)
	# Lower stitched leather cup around pouch base
	_shaded_ellipse(img, 26.0, 46.5, 13.8, 5.2, leather_dk, leather_mid, leather_hi)
	PixelPainter.blend_rect(img, 14, 43, 24, 1, GOLD if active else CEDAR_HI)
	# Gathered drawstring pouch neck & ruffled mouth (y = 14..26)
	var lift := -1 if hovered else 0
	PixelPainter.blend_rect(img, 18, 17 + lift, 16, 10, cloth_mid)
	PixelPainter.blend_rect(img, 19, 17 + lift, 6, 9, cloth_hi)
	PixelPainter.blend_rect(img, 30, 18 + lift, 4, 9, cloth_dk)
	# Gathered fan folds at mouth rim
	_shaded_ellipse(img, 26.0, 16.0 + lift, 9.0, 3.6, cloth_dk, cloth_mid, cloth_hi)
	PixelPainter.blend_rect(img, 21, 14 + lift, 2, 5, cloth_dk)
	PixelPainter.blend_rect(img, 26, 13 + lift, 2, 6, cloth_dk)
	PixelPainter.blend_rect(img, 30, 14 + lift, 2, 5, cloth_dk)
	# Tiny white scouting feather quill peeking from satchel when active
	if active:
		_line(img, 29.0, 15.0 + lift, 35.0, 7.0 + lift, WASHI_HI, 2.2)
		_line(img, 30.0, 15.0 + lift, 36.0, 9.0 + lift, WASHI, 1.4)
		PixelPainter.blend_rect(img, 28, 14 + lift, 2, 2, SEAL)
	# Drawstring cord & hanging brass bead toggle
	var cord_col := SEAL if active else CEDAR
	var cord_hi := SEAL_HI if active else CEDAR_HI
	PixelPainter.blend_rect(img, 17, 24, 18, 2, cord_col)
	PixelPainter.blend_rect(img, 18, 24, 11, 1, cord_hi)
	_line(img, 26.0, 26.0, 29.0, 34.0, cord_col, 1.8)
	_shaded_ellipse(img, 29.0, 34.5, 2.4, 2.4, GOLD_DK if active else CEDAR_DK, GOLD_HI if active else CEDAR_HI, WASHI_HI)
	# Front woven crest / wax seal tag on pouch belly
	_rrect(img, 19, 31, 11, 9, WASHI if active else CEDAR_HI, 1)
	PixelPainter.blend_rect(img, 20, 31, 9, 1, WASHI_HI)
	PixelPainter.blend_rect(img, 21, 34, 7, 1, SEAL if active else leather_dk)
	PixelPainter.blend_rect(img, 22, 37, 5, 1, cloth_dk)

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 4. 木柄朱泥方印 (68×62 native 1x, ground plane y = 52; plaque center = (34, 34))
static func _draw_war_hanko_seal(variant: String) -> Image:
	var parts := variant.split("|")
	var base_c := Color(parts[0]) if parts.size() > 0 and not parts[0].is_empty() else SEAL
	var hi_c := Color(parts[1]) if parts.size() > 1 and not parts[1].is_empty() else SEAL_HI
	var dk_c := Color(parts[2]) if parts.size() > 2 and not parts[2].is_empty() else SEAL_DK
	var trim_c := Color(parts[3]) if parts.size() > 3 and not parts[3].is_empty() else GOLD_HI
	var state := parts[4] if parts.size() > 4 else "normal"
	var pressed := state == "pressed"
	var hovered := state == "hover"
	var disabled := state == "disabled"

	var img := _blank(68, 62)
	if disabled:
		base_c = base_c.lerp(Color("6f665a"), 0.54)
		hi_c = hi_c.lerp(Color("92877a"), 0.54)
		dk_c = dk_c.lerp(Color("4c453d"), 0.54)
		trim_c = Color("b6aa98")
	elif hovered:
		base_c = base_c.lightened(0.07)
		hi_c = hi_c.lightened(0.09)

	# Shallow round lacquered walnut & cinnabar inkpad dish resting cleanly at y = 52
	_shaded_ellipse(img, 34.0, 48.0, 26.0, 6.2, WOOD_DK, WOOD, WOOD_HI)
	_shaded_ellipse(img, 34.0, 45.8, 22.0, 4.4, dk_c, base_c, hi_c)

	var sy := 3 if pressed else 0

	# Broad beveled square lacquered stamp block (x 14..54, y 22+sy..45+sy)
	_rrect(img, 14, 24 + sy, 40, 21, dk_c, 3)
	_rrect(img, 14, 22 + sy, 40, 20, base_c, 3)
	# Top beveled sunlit lacquer face
	PixelPainter.blend_rect(img, 16, 22 + sy, 36, 3, hi_c)
	PixelPainter.blend_rect(img, 17, 22 + sy, 34, 1, Color(1.0, 0.96, 0.86, 0.45))
	# Recessed center plaque face centered cleanly at (34, 33 + sy)
	_rrect(img, 18, 26 + sy, 32, 14, dk_c.darkened(0.14), 2)
	_rrect(img, 19, 27 + sy, 30, 12, base_c.darkened(0.06), 1)
	# Fine gold corner brackets on the square lacquer seal block
	var corner_hi := trim_c if not disabled else Color("b8ae9e")
	var corner_dk := trim_c.darkened(0.24)
	for cx_pair in [[15, 1], [52, -1]]:
		var bx: int = cx_pair[0]
		var dir: int = cx_pair[1]
		PixelPainter.blend_rect(img, bx if dir > 0 else bx - 4, 23 + sy, 5, 1, corner_hi)
		PixelPainter.blend_rect(img, bx, 23 + sy, 1, 5, corner_hi)
		PixelPainter.blend_rect(img, bx if dir > 0 else bx - 4, 41 + sy, 5, 1, corner_dk)
		PixelPainter.blend_rect(img, bx, 37 + sy, 1, 5, corner_dk)

	# Gracefully turned walnut hourglass handle knob rising cleanly from top center (y 4+sy..23+sy)
	# Flared lower neck
	_shaded_ellipse(img, 34.0, 21.0 + float(sy), 10.0, 3.2, WOOD_DK, WOOD, WOOD_HI)
	PixelPainter.blend_rect(img, 28, 13 + sy, 12, 8, WOOD)
	PixelPainter.blend_rect(img, 29, 13 + sy, 4, 8, WOOD_HI)
	PixelPainter.blend_rect(img, 37, 13 + sy, 3, 8, WOOD_DK)
	# Brushed brass ferrule waist collar
	_rrect(img, 27, 13 + sy, 14, 3, GOLD_DK if not disabled else CLAY_DK, 1)
	PixelPainter.blend_rect(img, 28, 13 + sy, 12, 2, trim_c)
	PixelPainter.blend_rect(img, 29, 13 + sy, 5, 1, GOLD_SPEC if not disabled else WASHI)
	# Polished rounded wooden crown knob
	_shaded_ellipse(img, 34.0, 9.0 + float(sy), 7.8, 5.2, WOOD_DK, WOOD, WOOD_HI, Color(CEDAR_SPEC.r, CEDAR_SPEC.g, CEDAR_SPEC.b, 0.72))

	_soft_outline(img, UMBER_LINE, 0.86)
	return img


## 6. 卷角舆图 (46×42 native 1x)
static func _draw_map_scroll_corner(variant: String) -> Image:
	var hovered := variant.contains("hover")
	var img := _blank(46, 42)
	var paper := WASHI_HI if hovered else WASHI

	# Rolled handmade washi cylinder body (x = 9..37, y = 12..30)
	_rrect(img, 9, 13, 28, 17, WASHI_SH, 3)
	_rrect(img, 9, 12, 28, 14, paper, 3)
	PixelPainter.blend_rect(img, 11, 13, 24, 3, WASHI_HI)
	# Subtle painted ukiyo-e river & mountain strokes peeking on rolled scroll
	_line(img, 12.0, 21.0, 19.0, 19.0, Color("5a84a2", 0.72), 1.6)
	_line(img, 28.0, 18.0, 34.0, 20.0, Color("5c8258", 0.72), 1.6)
	# Crimson silk binding ribbon & dainty bow knot
	PixelPainter.blend_rect(img, 21, 12, 4, 18, SEAL)
	PixelPainter.blend_rect(img, 22, 12, 1, 17, SEAL_HI)
	_line(img, 22.0, 29.0, 18.0, 33.0, SEAL_DK, 1.8)
	_line(img, 24.0, 29.0, 28.0, 33.0, SEAL, 1.8)
	# Left & right polished walnut scroll rods with gilded end-caps
	for rx in [4, 37]:
		_rrect(img, rx, 9, 5, 24, WOOD_DK, 2)
		PixelPainter.blend_rect(img, rx + 1, 10, 2, 22, WOOD_HI)
		_rrect(img, rx, 8, 5, 4, GOLD, 1)
		PixelPainter.blend_rect(img, rx + 1, 8, 2, 2, GOLD_SPEC)
		_rrect(img, rx, 30, 5, 4, GOLD_DK, 1)
		PixelPainter.blend_rect(img, rx + 1, 30, 2, 2, GOLD_HI)

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 7. 战场左上迷你军旗 (38×42 native 1x)
static func _draw_mini_team_flag(variant: String) -> Image:
	var parts := variant.split("|")
	var team := int(parts[0]) if parts.size() > 0 else 0
	var state := parts[1] if parts.size() > 1 else "live"
	var img := _blank(38, 42)
	var cloth_dk := SEAL_DK if team == 0 else INDIGO_DK
	var cloth := SEAL if team == 0 else INDIGO
	var cloth_hi := SEAL_HI if team == 0 else INDIGO_HI
	if state == "idle":
		cloth_dk = Color("4a423a")
		cloth = Color("70665a")
		cloth_hi = Color("968c7e")

	# Slender pole + gilded finial + crossbar
	PixelPainter.blend_rect(img, 9, 7, 3, 29, CEDAR_DK)
	PixelPainter.blend_rect(img, 9, 7, 2, 28, CEDAR_HI)
	PixelPainter.blend_rect(img, 10, 9, 19, 2, CEDAR_HI)
	_shaded_ellipse(img, 10.5, 5.5, 2.4, 2.4, GOLD_DK, GOLD, GOLD_SPEC)
	# Wind-rippled banner
	for row in 21:
		var y := 11 + row
		var sway := roundi(sin(float(row) * 0.22) * 1.4 + float(row) * 0.14)
		PixelPainter.blend_rect(img, 13 + sway, y, 14, 1, cloth)
		PixelPainter.blend_rect(img, 13 + sway, y, 3, 1, cloth_hi)
		PixelPainter.blend_rect(img, 25 + sway, y, 2, 1, cloth_dk)
	PixelPainter.blend_rect(img, 13, 11, 14, 2, GOLD_HI if state == "current" else GOLD)
	# Authentic compact 「甲」 / 「乙」 character on miniature battle team flag
	var glyph_col := Color("f8edd6") if state != "idle" else Color("d8cfc0")
	var glyph_sh := cloth_dk.darkened(0.28)
	_draw_team_kanji(img, team, 17, 16, glyph_col, glyph_sh, true)
	_soft_outline(img, UMBER_LINE if team == 0 else INDIGO_DK, 0.85)
	return img


## 8. 铜漏 / 沙漏 (42×42 native 1x)
static func _draw_bronze_hourglass(variant: String) -> Image:
	var fast := variant.contains("2x")
	var hovered := variant.contains("hover")
	var img := _blank(42, 42)
	var m_dk := GOLD_DK if fast else BRONZE_DK
	var m_mid := (GOLD if fast else BRONZE).lightened(0.08 if hovered else 0.0)
	var m_hi := GOLD_HI if (fast or hovered) else BRONZE_HI

	# Top & bottom turned brass frames
	_rrect(img, 9, 5, 24, 4, m_mid, 2)
	PixelPainter.blend_rect(img, 11, 5, 20, 2, m_hi)
	PixelPainter.blend_rect(img, 12, 5, 10, 1, GOLD_SPEC)
	_rrect(img, 9, 33, 24, 4, m_dk, 2)
	PixelPainter.blend_rect(img, 11, 33, 20, 2, m_mid)
	# Twin turned brass side columns
	for px in [11, 29]:
		PixelPainter.blend_rect(img, px, 9, 2, 24, m_mid)
		PixelPainter.blend_rect(img, px, 9, 1, 24, m_hi)

	# Translucent curved glass bulbs
	var glass := Color("c4e2ea") if not fast else Color("f8e8c0")
	var glass_sh := Color("88aec0") if not fast else Color("d6ba84")
	var sand := EMBER if fast else GOLD
	var sand_hi := EMBER_HI if fast else GOLD_HI
	for row in 12:
		var t := float(row) / 11.0
		var hw := roundi(lerpf(6.5, 1.4, t * t))
		# Upper bulb
		PixelPainter.blend_rect(img, 21 - hw, 9 + row, hw * 2, 1, glass)
		PixelPainter.blend_pixel(img, 21 + hw - 1, 9 + row, glass_sh)
		# Lower bulb
		var lhw := roundi(lerpf(1.4, 6.5, t * t))
		PixelPainter.blend_rect(img, 21 - lhw, 21 + row, lhw * 2, 1, glass)
		PixelPainter.blend_pixel(img, 21 + lhw - 1, 21 + row, glass_sh)
	# Sand inside upper & lower bulbs + pouring golden stream
	for row in 6:
		var hw := maxi(1, 5 - row)
		PixelPainter.blend_rect(img, 21 - hw, 15 + row, hw * 2, 1, sand if row < 4 else sand_hi)
	PixelPainter.blend_rect(img, 20, 20, 2, 7, sand_hi)
	for row in 6:
		var hw := mini(6, 1 + row)
		PixelPainter.blend_rect(img, 21 - hw, 27 + row, hw * 2, 1, sand_hi if row < 2 else sand)
	# Crisp white specular glass highlights
	_line(img, 16.0, 11.0, 18.0, 16.0, Color(1, 1, 1, 0.85), 1.3)
	_line(img, 16.0, 27.0, 16.0, 31.0, Color(1, 1, 1, 0.80), 1.3)

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 9. 拍子木 (44×42 native 1x)
static func _draw_hyoshigi_clappers(variant: String) -> Image:
	var paused := variant.contains("paused")
	var hovered := variant.contains("hover")
	var disabled := variant.contains("disabled")
	var img := _blank(44, 42)

	var w_hi := (GOLD_HI if paused else CEDAR_HI) if not disabled else Color("9e968a")
	var w_mid := (GOLD if paused else CEDAR) if not disabled else Color("7c756b")
	var w_dk := (GOLD_DK if paused else CEDAR_DK) if not disabled else Color("554f48")
	if hovered and not disabled:
		w_mid = w_mid.lightened(0.08)

	# Crimson twisted silk cord arc linking the pair at top
	_line(img, 15.0, 9.0, 22.0, 5.0, SEAL if not disabled else CLAY, 2.2)
	_line(img, 22.0, 5.0, 29.0, 9.0, SEAL if not disabled else CLAY, 2.2)
	PixelPainter.blend_disc(img, 22.0, 5.5, 1.8, SEAL_HI if not disabled else CLAY_HI)

	# Paired beveled hinoki clapper blocks
	var gap := 2 if paused else 5
	var lx := 22 - gap / 2 - 9
	var rx := 22 + (gap + 1) / 2
	for bx in [lx, rx]:
		_rrect(img, bx, 9, 9, 27, w_dk, 2)
		_rrect(img, bx, 9, 8, 26, w_mid, 2)
		PixelPainter.blend_rect(img, bx + 1, 10, 2, 24, w_hi)
		PixelPainter.blend_rect(img, bx + 1, 10, 1, 22, CEDAR_SPEC if not disabled else WASHI)
		# Red silk cord wrap near top
		PixelPainter.blend_rect(img, bx + 1, 13, 7, 2, SEAL if not disabled else CLAY_DK)
		# Subtle wood-grain striation
		PixelPainter.blend_rect(img, bx + 4, 17, 1, 15, Color(w_dk.r, w_dk.g, w_dk.b, 0.35))

	# Warm golden acoustic resonance lines between clappers when paused
	if paused and not disabled:
		PixelPainter.blend_rect(img, 21, 18, 2, 3, EMBER_HI)
		PixelPainter.blend_rect(img, 21, 24, 2, 3, EMBER_HI)

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 10. 鸣金小锣 (44×42 native 1x)
static func _draw_bronze_gong(variant: String) -> Image:
	var armed := variant.contains("armed")
	var hovered := variant.contains("hover")
	var img := _blank(44, 42)

	# Curved dark-wood torii suspension arch
	_rrect(img, 6, 5, 32, 4, WOOD_DK, 2)
	PixelPainter.blend_rect(img, 7, 5, 30, 2, WOOD_HI)
	PixelPainter.blend_rect(img, 9, 9, 3, 27, WOOD)
	PixelPainter.blend_rect(img, 9, 9, 1, 26, WOOD_HI)
	PixelPainter.blend_rect(img, 32, 9, 3, 27, WOOD_DK)
	PixelPainter.blend_rect(img, 32, 9, 1, 26, WOOD)
	# Twin feet
	_rrect(img, 6, 34, 9, 3, WOOD_DK, 1)
	_rrect(img, 29, 34, 9, 3, WOOD_DK, 1)
	# Suspension silk cords
	var cord := SEAL_HI if armed else GOLD
	_line(img, 16.0, 9.0, 17.0, 15.0, cord, 1.5)
	_line(img, 28.0, 9.0, 27.0, 15.0, cord, 1.5)

	# Hammered concentric-ring bronze dora gong disc
	var g_dk := SEAL_DK if armed else BRONZE_DK
	var g_mid := (SEAL if armed else BRONZE).lightened(0.10 if hovered else 0.0)
	var g_hi := (EMBER_HI if armed else GOLD_HI) if (armed or hovered) else BRONZE_HI
	_shaded_ellipse(img, 22.0, 23.0, 10.2, 10.2, g_dk, g_mid, g_hi)
	# Concentric hammered groove ring
	for i in 24:
		var ang := float(i) * (TAU / 24.0)
		PixelPainter.blend_pixel(img, roundi(22.0 + cos(ang) * 7.2), roundi(23.0 + sin(ang) * 7.2), Color(g_dk.r, g_dk.g, g_dk.b, 0.55))
	# Central raised hammered boss dome
	_shaded_ellipse(img, 22.0, 23.0, 3.8, 3.8, g_dk, GOLD_HI if armed else GOLD, GOLD_SPEC)

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 11. 将棋调阵木驹 (42×42 native 1x)
static func _draw_shogi_redeploy(variant: String) -> Image:
	var hovered := variant.contains("hover")
	var img := _blank(42, 42)
	var c_hi := CEDAR_HI.lightened(0.06) if hovered else CEDAR_HI
	var c_mid := CEDAR.lightened(0.06) if hovered else CEDAR
	var c_dk := CEDAR_DK

	# Graceful 3D beveled pentagonal shogi piece silhouette
	for row in 30:
		var y := 6 + row
		var t := float(row) / 29.0
		var half_w: int
		if row < 6:
			half_w = roundi(lerpf(2.0, 11.0, float(row) / 5.0))
		else:
			half_w = roundi(lerpf(11.0, 14.5, (t - 0.2) / 0.8))
		for dx in range(-half_w, half_w + 1):
			var fx := float(dx + half_w) / maxf(1.0, float(half_w * 2))
			var col := c_hi.lerp(c_mid, clampf(fx * 1.1, 0.0, 1.0))
			if fx > 0.78:
				col = col.lerp(c_dk, (fx - 0.78) / 0.22)
			if row < 3:
				col = col.lerp(CEDAR_SPEC, 0.45)
			PixelPainter.pixel(img, 21 + dx, y, col)
	# Thick lower wooden chamfer bevel
	PixelPainter.blend_rect(img, 7, 35, 28, 3, WOOD)
	PixelPainter.blend_rect(img, 8, 35, 26, 1, c_dk)
	# Subtle clean gold-ink geometric formation mark + vermilion base bar
	for dy in range(-4, 5):
		var hw := 4 - absi(dy)
		PixelPainter.blend_rect(img, 21 - hw, 19 + dy, hw * 2 + 1, 1, UMBER_LINE)
	for dy in range(-2, 3):
		var hw := 2 - absi(dy)
		PixelPainter.blend_rect(img, 21 - hw, 19 + dy, hw * 2 + 1, 1, c_hi)
	PixelPainter.blend_rect(img, 14, 28, 14, 2, SEAL)

	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 12. 归位 / 重置木旋钮 (38×38 native 1x)
static func _draw_wooden_reset_peg(variant: String) -> Image:
	var hovered := variant.contains("hover")
	var disabled := variant.contains("disabled")
	var img := _blank(38, 38)
	var w_dk := WOOD_DK if not disabled else Color("4a443e")
	var w_mid := (CEDAR if not disabled else Color("777067")).lightened(0.08 if hovered and not disabled else 0.0)
	var w_hi := CEDAR_HI if not disabled else Color("989085")
	var arc := (GOLD_SPEC if hovered else UMBER_LINE) if not disabled else Color("5c564f")

	# Turned round cedar peg with brass rim
	_shaded_ellipse(img, 19.0, 20.0, 14.0, 13.5, w_dk, w_dk, w_mid)
	_shaded_ellipse(img, 19.0, 18.5, 13.6, 12.6, w_dk, w_mid, w_hi, Color(CEDAR_SPEC.r, CEDAR_SPEC.g, CEDAR_SPEC.b, 0.55))
	# Crisp circular counter-clockwise return arrow inlaid on face
	for i in 22:
		var ang := -0.45 + float(i) * (TAU * 0.72 / 21.0)
		var px := 19.0 + cos(ang) * 6.8
		var py := 18.5 + sin(ang) * 6.5
		PixelPainter.blend_disc(img, px, py, 1.15, arc)
	# Arrowhead at counter-clockwise tip
	_line(img, 24.5, 14.0, 21.0, 11.5, arc, 1.8)
	_line(img, 24.5, 14.0, 25.5, 10.5, arc, 1.8)

	_soft_outline(img, UMBER_LINE, 0.84)
	return img


## 13. 新图鉴和纸小册 (42×42 native 1x)
static func _draw_codex_scroll_seal(variant: String) -> Image:
	var hovered := variant.contains("hover")
	var img := _blank(42, 42)
	var cover := INDIGO.lightened(0.10 if hovered else 0.0)
	_rrect(img, 9, 7, 24, 29, INDIGO_DK, 2)
	_rrect(img, 9, 6, 22, 28, cover, 2)
	PixelPainter.blend_rect(img, 10, 7, 4, 26, INDIGO_HI)
	# Crisp ivory Japanese stab-binding spine threads
	for sy in [11, 17, 23, 29]:
		PixelPainter.blend_rect(img, 9, sy, 5, 1, WASHI_HI)
	PixelPainter.blend_rect(img, 13, 8, 1, 24, Color(WASHI.r, WASHI.g, WASHI.b, 0.55))
	# Cream title slip pasted on cover
	_rrect(img, 18, 11, 9, 17, WASHI, 1)
	PixelPainter.blend_rect(img, 19, 11, 7, 1, WASHI_HI)
	PixelPainter.blend_rect(img, 21, 14, 3, 2, UMBER_LINE)
	PixelPainter.blend_rect(img, 21, 18, 3, 4, UMBER_LINE)
	PixelPainter.blend_rect(img, 21, 24, 3, 2, SEAL)
	# Gleaming vermilion unread wax-seal dot at top-right
	_shaded_ellipse(img, 30.0, 9.0, 4.2, 4.2, SEAL_DK, SEAL, SEAL_HI, Color(EMBER_HI.r, EMBER_HI.g, EMBER_HI.b, 0.85))
	_soft_outline(img, UMBER_LINE, 0.85)
	return img


## 14. 漆木鎏金军配团扇 (Gunbai, 44×44 native 1x) — 战斗右上角唯一常驻军令器物
static func _draw_gunbai_fan(variant: String) -> Image:
	var fast := variant.contains("fast")
	var opened := variant.contains("open") or variant.contains("hover")
	var img := _blank(44, 44)

	# Lacquer paddle tones: calm antique vermilion-mahogany at rest, warm gilded glow at 2x or open
	var fan_dk := Color("6e2818") if not fast else Color("8c5216")
	var fan_mid := Color("a83a28") if not fast else Color("cf882a")
	var fan_hi := Color("d65a40") if not fast else Color("f4bc58")
	var trim_c := GOLD_HI if (opened or fast) else GOLD
	if opened and not fast:
		fan_mid = fan_mid.lightened(0.08)
		fan_hi = fan_hi.lightened(0.08)

	# Turned dark-walnut grip handle & gilded pommel ring extending below paddle (y 28..40)
	PixelPainter.blend_rect(img, 20, 28, 4, 10, WOOD_DK)
	PixelPainter.blend_rect(img, 21, 28, 2, 10, WOOD_HI)
	_rrect(img, 19, 27, 6, 3, GOLD_DK, 1)
	PixelPainter.blend_rect(img, 20, 27, 4, 2, trim_c)
	_shaded_ellipse(img, 22.0, 38.5, 2.8, 2.2, GOLD_DK, trim_c, GOLD_SPEC)
	# Small crimson silk kumihimo cord loop & tassel hanging from pommel
	_line(img, 23.0, 39.0, 29.0, 41.0, SEAL, 1.6)
	PixelPainter.blend_disc(img, 30.0, 41.0, 1.6, SEAL_HI)

	# Authentic hourglass/gourd-curved Sengoku gunbai paddle silhouette (x 9..35, y 6..29)
	for row in 24:
		var y := 6 + row
		var t := float(row) / 23.0
		# Slight classic gunbai waist dip in upper-middle and broad rounded shoulders
		var bulb := sin(t * PI)
		var waist := 1.0 - 0.14 * exp(-pow((t - 0.56) * 5.2, 2.0))
		var hw := roundi(lerpf(3.0, 13.5, pow(bulb, 0.58)) * waist)
		for dx in range(-hw, hw + 1):
			var fx := float(dx) / maxf(1.0, float(hw))
			var lit := clampf(0.56 - fx * 0.34 - (t - 0.35) * 0.32, 0.0, 1.0)
			var col := fan_dk.lerp(fan_mid, clampf(lit * 1.5, 0.0, 1.0))
			if lit > 0.60:
				col = col.lerp(fan_hi, (lit - 0.60) / 0.40)
			# Fine gilded border rim 1px inside paddle silhouette
			if absi(dx) >= hw - 1 or row <= 1 or row >= 22:
				col = trim_c if (dx <= 0 and row <= 12) else GOLD_DK.lerp(trim_c, 0.55)
			PixelPainter.pixel(img, 22 + dx, y, col)

	# Central inlaid dark-wood spine rib running vertically through the gunbai
	PixelPainter.blend_rect(img, 21, 7, 2, 21, WOOD_DK)
	PixelPainter.blend_rect(img, 21, 7, 1, 20, WOOD_HI)
	# Gilded sun-disc & twin crescent battle crest on the fan face
	_shaded_ellipse(img, 22.0, 16.5, 4.6, 4.6, GOLD_DK, trim_c, GOLD_SPEC)
	_shaded_ellipse(img, 22.0, 16.5, 2.2, 2.2, fan_dk, fan_mid, fan_hi)
	PixelPainter.blend_disc(img, 22.0, 16.5, 1.2, GOLD_SPEC if (opened or fast) else GOLD_HI)
	# Tiny twin gold stars flanking the spine
	PixelPainter.blend_disc(img, 14.5, 17.5, 1.1, trim_c)
	PixelPainter.blend_disc(img, 29.5, 17.5, 1.1, trim_c)

	_soft_outline(img, UMBER_LINE, 0.86)
	return img


