@tool
extends Control
## Lightweight dynamic building & night-atmosphere overlay for CampDock:
## - Restores HQ's wind-swaying hanging lanterns, fluttering clan banners & entrance noren
## - Renders soft layered warm night-air halos around roadside streetlamps & doorway lanterns
## - Drifting summer-night pixel fireflies in calm, dry summer evenings/nights

const Calendar = preload("res://scripts/views/camp_calendar.gd")

const INK := Color("1f1713")
const WOOD_DEEP := Color("3e2b1d")
const GOLD := Color("d9af57")
const GOLD_HI := Color("f4d88c")
const VERMILION := Color("a84030")
const SHOJI_WARM := Color("e5d5b3")
const LANTERN_LIT := Color("fad06c")

var motion_enabled := true
var elapsed := 0.0
var daylight := Vector3.ZERO
var wind := 0.0
var season := 0
var minute := 480.0
var rain_rate := 0.0
var storm := Vector3.ZERO
var phenomena := Vector4.ZERO
var festival_id := ""
var event_id := ""
var term_decor := ""

var hq_pack := {}
var hq_rect := Rect2() # Local to this overlay
var streetlamp_anchors: Array[Vector2] = [] # Fire-box centers in overlay local space
var plaque_anchors: Array[Vector2] = [] # Building doorway plaque centers in overlay local space
var forge_anchor := Vector2(-1.0, -1.0) # Active forge hearth mouth in overlay local space

var _fireflies: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_init_fireflies()
	set_process(not Engine.is_editor_hint() and motion_enabled)


func _init_fireflies() -> void:
	_fireflies.clear()
	for i in range(14):
		var u := fposmod(sin(float(i) * 31.7 + 1.1) * 43758.5453, 1.0)
		var v := fposmod(sin(float(i) * 67.3 + 2.9) * 19381.4, 1.0)
		_fireflies.append({
			"u": 0.04 + u * 0.92,
			"v": 0.36 + v * 0.44,
			"phase": float(i) * 1.37,
			"speed": 0.7 + fposmod(float(i) * 0.43, 0.9),
		})


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled and not Engine.is_editor_hint())
	queue_redraw()


func set_hq_layout(pack: Dictionary, local_rect: Rect2) -> void:
	hq_pack = pack
	hq_rect = local_rect
	queue_redraw()


func set_light_anchors(lamps: Array[Vector2], plaques: Array[Vector2]) -> void:
	streetlamp_anchors = lamps
	plaque_anchors = plaques
	queue_redraw()


func set_forge_anchor(anchor: Vector2) -> void:
	forge_anchor = anchor
	queue_redraw()


func set_environment(new_daylight: Vector3, new_wind: float, new_season: int, new_minute: float, new_rain := 0.0, new_storm := Vector3.ZERO, new_phenomena := Vector4(-1, -1, -1, -1)) -> void:
	daylight = new_daylight
	wind = new_wind
	season = clampi(new_season, 0, 3)
	minute = fposmod(new_minute, 1440.0)
	rain_rate = new_rain
	storm = new_storm
	if new_phenomena.x >= 0.0:
		phenomena = new_phenomena
	queue_redraw()


func set_occasion(new_fest: String, new_ev: String, new_term_decor: String) -> void:
	if festival_id == new_fest and event_id == new_ev and term_decor == new_term_decor:
		return
	festival_id = new_fest
	event_id = new_ev
	term_decor = new_term_decor
	queue_redraw()


func active_occasion() -> String:
	return festival_id if not festival_id.is_empty() else event_id


func _process(delta: float) -> void:
	elapsed += minf(delta, 0.05)
	queue_redraw()


func _hq_point(pt: Vector2) -> Vector2:
	var canvas_sz := Vector2(hq_pack.get("canvas_size", Vector2i(160, 140)))
	if canvas_sz.x <= 0.0 or canvas_sz.y <= 0.0:
		return hq_rect.position
	return hq_rect.position + Vector2(
		pt.x * hq_rect.size.x / canvas_sz.x,
		pt.y * hq_rect.size.y / canvas_sz.y
	)


func _draw_soft_halo(center: Vector2, radius: float, col: Color, strength: float) -> void:
	if strength <= 0.01 or radius <= 1.0:
		return
	# Smooth 7-layer quadratic falloff avoids visible concentric step rings in night air.
	const STEPS := 7
	for i in range(STEPS, 0, -1):
		var frac := float(i) / float(STEPS)
		var r := radius * frac
		var falloff := (1.0 - frac * 0.85) * (1.0 - frac * 0.85)
		draw_circle(center, r, Color(col.r, col.g, col.b, strength * (0.025 + 0.085 * falloff)))


func _draw() -> void:
	if size.x < 40.0 or size.y < 20.0:
		return
	var sched := Calendar.night_schedule(minute, 0.5)
	var plaque_lamp: float = float(sched.plaque_lamp)
	var street_lamp: float = float(sched.street_lamp)
	var night_air := smoothstep(0.28, 0.80, daylight.x)
	var t := elapsed if motion_enabled else 0.0

	# 1. HQ dynamic architectural details (swaying noren, lanterns & fluttering banners)
	if not hq_pack.is_empty() and hq_rect.size.x > 10.0:
		var canvas_sz := Vector2(hq_pack.get("canvas_size", Vector2i(160, 140)))
		var sc := hq_rect.size.x / maxf(canvas_sz.x, 1.0)
		var tier := int(hq_pack.get("tier", 0))

		# 1a. Wind-swaying clan noren curtain hanging cleanly beneath HQ's doorway plaque
		if hq_pack.has("door_rect"):
			var dr: Rect2i = hq_pack.door_rect
			var d_pos := _hq_point(Vector2(dr.position))
			var d_sz := Vector2(dr.size) * sc
			var plaque_bottom_y := _hq_point(Vector2(hq_pack.get("plaque_pos", Vector2i(80, dr.position.y - 4))) + Vector2(0.0, 6.0)).y
			var noren_y := maxf(d_pos.y + maxf(2.0, 2.8 * sc), plaque_bottom_y + 0.5)
			var noren_w := d_sz.x + 1.0
			var noren_h := maxf(3.2, 4.0 * sc)
			var sway_x := (sin(t * 2.8 + wind * 2.0) * (0.9 + absf(wind) * 2.2) + wind * 1.8) if motion_enabled else 0.0
			var noren_col := Color("2e3d4f") if tier < 2 else Color("8f3527")
			noren_col = noren_col.lerp(noren_col * Color(0.45, 0.52, 0.72), daylight.x * 0.68)
			var crest_col := Color("e8cf91").lerp(Color("c9b07a"), daylight.x * 0.45)
			var flaps := 3
			var fw := noren_w / float(flaps)
			for i in flaps:
				var fx := d_pos.x - 1.0 + float(i) * fw
				var tip := sway_x * (0.85 + float(i) * 0.12)
				var poly := PackedVector2Array([
					Vector2(fx + 0.5, noren_y),
					Vector2(fx + fw - 0.5, noren_y),
					Vector2(fx + fw - 0.5 + tip, noren_y + noren_h),
					Vector2(fx + 0.5 + tip, noren_y + noren_h),
				])
				draw_colored_polygon(poly, noren_col)
				draw_rect(Rect2(roundf(fx + fw * 0.5 - 1.0 + tip * 0.4), roundf(noren_y + noren_h * 0.38), 2.0, 1.5), crest_col)

		# 1b. Wind-swaying HQ hanging lanterns (stay warmly lit through evening & late night!)
		var lanterns: Array = hq_pack.get("lanterns", [])
		for idx in lanterns.size():
			var anchor := _hq_point(Vector2(lanterns[idx]))
			var swing := (sin(t * 2.4 + float(idx) * 1.5) * (1.0 + absf(wind) * 2.6) + wind * 2.0) if motion_enabled else 0.0
			var lp := anchor + Vector2(swing, maxf(2.5, 3.6 * sc))
			draw_line(anchor, lp, INK, 1.0)
			if plaque_lamp > 0.05:
				var flick := 0.92 + 0.08 * sin(t * 3.8 + float(idx) * 2.1)
				_draw_soft_halo(lp + Vector2(0.0, 2.0), 11.0 * (0.75 + 0.25 * night_air), Color(1.0, 0.78, 0.34), plaque_lamp * flick * (0.65 + 0.35 * night_air))
			var body_col := LANTERN_LIT if plaque_lamp > 0.12 else SHOJI_WARM.lerp(SHOJI_WARM * Color(0.55, 0.62, 0.80), daylight.x * 0.6)
			draw_rect(Rect2(roundf(lp.x - 2.0), roundf(lp.y), 4.0, 5.0), INK)
			draw_rect(Rect2(roundf(lp.x - 1.0), roundf(lp.y + 1.0), 2.0, 3.0), body_col)
			draw_rect(Rect2(roundf(lp.x - 1.0), roundf(lp.y + 3.0), 2.0, 1.0), VERMILION)

		# 1c. Fluttering clan battle banners flanking higher-level HQ
		var flags: Array = hq_pack.get("flags", [])
		for idx in flags.size():
			var base := _hq_point(Vector2(flags[idx]))
			var pole_h := maxf(13.0, 22.0 * sc)
			var pole_col := WOOD_DEEP.lerp(Color("1c2230"), daylight.x * 0.65)
			draw_rect(Rect2(roundf(base.x - 0.5), roundf(base.y - pole_h), 1.5, pole_h), pole_col)
			draw_rect(Rect2(roundf(base.x - 1.5), roundf(base.y - pole_h - 2.0), 3.0, 2.0), GOLD.lerp(Color("7d6b4a"), daylight.x * 0.5))
			var fdir := 1.0 if wind >= -0.05 else -1.0
			var fw_b := maxf(5.0, 8.5 * sc)
			var fh_b := maxf(8.0, 13.5 * sc)
			var wave := (sin(t * 4.6 + float(idx) * 1.7) * (1.2 + absf(wind) * 2.5)) if motion_enabled else 0.0
			var b_col := (Color("9e3d2d") if tier >= 2 else Color("3a5166"))
			b_col = b_col.lerp(b_col * Color(0.42, 0.50, 0.70), daylight.x * 0.72)
			var poly := PackedVector2Array([
				Vector2(base.x + fdir * 1.0, base.y - pole_h + 1.5),
				Vector2(base.x + fdir * (1.0 + fw_b), base.y - pole_h + 1.5 + wave * 0.25),
				Vector2(base.x + fdir * (1.0 + fw_b + wave * 0.35), base.y - pole_h + 1.5 + fh_b + wave * 0.8),
				Vector2(base.x + fdir * 1.0, base.y - pole_h + 1.5 + fh_b),
			])
			draw_colored_polygon(poly, b_col)
			draw_rect(Rect2(roundf(base.x + fdir * (fw_b * 0.42)), roundf(base.y - pole_h + fh_b * 0.40), 2.0, 2.0), GOLD_HI.lerp(Color("8a7c5d"), daylight.x * 0.55))

	# 2. Soft warm night-air halos around building doorway plaques & roadside streetlamps
	if plaque_lamp > 0.04 and night_air > 0.02:
		for i in plaque_anchors.size():
			var flick := 0.94 + 0.06 * sin(t * 3.1 + float(i) * 1.9)
			_draw_soft_halo(plaque_anchors[i], 13.0, Color(1.0, 0.77, 0.35), plaque_lamp * night_air * flick * 0.62)

	if street_lamp > 0.04 and night_air > 0.02:
		for i in streetlamp_anchors.size():
			var flick := 0.93 + 0.07 * sin(t * 3.6 + float(i) * 2.3)
			_draw_soft_halo(streetlamp_anchors[i], 20.0, Color(1.0, 0.80, 0.38), street_lamp * night_air * flick * 0.92)

	# 2b. Subtle rising 1px forge hearth sparks drifting upward from the smithy furnace
	var hearth_on := float(sched.forge_hearth)
	if forge_anchor.x > 0.0 and hearth_on > 0.35 and rain_rate < 1.2:
		var spark_vis := smoothstep(0.35, 0.85, hearth_on) * (0.65 + 0.35 * night_air)
		for i in range(4):
			var cyc := fposmod(t * (0.55 + float(i) * 0.13) + float(i) * 0.27, 1.0)
			var sx := forge_anchor.x + (float(i) - 1.5) * 3.8 + sin(t * 4.5 + float(i) * 2.1) * 2.2 + wind * cyc * 9.0
			var sy := forge_anchor.y - cyc * (12.0 + float(i % 2) * 5.0)
			var sa := sin(cyc * PI) * spark_vis
			if sa > 0.08:
				var scol := Color(1.0, 0.78, 0.32, sa) if cyc < 0.55 else Color(0.95, 0.42, 0.14, sa * 0.85)
				draw_rect(Rect2(roundf(sx), roundf(sy), 1.0, 1.0), scol)

	# 3. Drifting summer-night fireflies (夏夜萤火虫) synchronized with Calendar.phenomena_at!
	var ff_vis := clampf(phenomena.w, 0.0, 1.0)
	if ff_vis <= 0.0 and season == 1 and daylight.x >= 0.45 and rain_rate < 0.06 and storm.y < 0.05 and absf(wind) < 0.55:
		ff_vis = smoothstep(0.45, 0.75, daylight.x) * (1.0 - clampf(absf(wind) * 1.5, 0.0, 0.8))
	if ff_vis > 0.04:
		for f in _fireflies:
			var ph: float = float(f.phase)
			var sp: float = float(f.speed)
			var pulse := pow(maxf(0.0, 0.5 + 0.5 * sin(t * (1.8 + sp) + ph)), 2.2)
			if pulse < 0.08:
				continue
			var fx := float(f.u) * size.x + sin(t * 0.65 * sp + ph) * 14.0 + wind * 8.0
			var fy := float(f.v) * size.y + cos(t * 0.95 * sp + ph * 1.3) * 6.0
			var pos := Vector2(roundf(fx), roundf(fy))
			var glow_a := pulse * ff_vis
			draw_circle(pos + Vector2(0.5, 0.5), 4.0, Color(0.84, 0.98, 0.44, glow_a * 0.22))
			draw_rect(Rect2(pos, Vector2(1.5, 1.5)), Color(0.95, 1.0, 0.68, glow_a * 0.92))

	# 4. Festivals, Special Events & 24-Solar-Term Micro-Decorations (桌面营地条装扮联动)
	_draw_occasion_decor(t, night_air, plaque_lamp)


func _tint_env(col: Color) -> Color:
	var n := clampf(daylight.x, 0.0, 1.0)
	var tw := clampf(daylight.y, 0.0, 1.0)
	var c := col.lerp(col * Color(1.06, 0.86, 0.74), tw * 0.42)
	c = c.lerp(c * Color(0.45, 0.54, 0.74), n * 0.68)
	c.a = col.a
	return c


func _draw_pixel_fireworks(t: float, night_air: float, palette: Array[Color], seed_offset: int) -> void:
	if night_air < 0.14 or rain_rate > 1.5:
		return
	var vis := smoothstep(0.14, 0.52, night_air)
	for bi in 3:
		var cyc := fposmod(t * 0.42 + float(bi) * 0.34 + float(seed_offset) * 0.11, 1.0) if motion_enabled else (0.38 + float(bi) * 0.16)
		var cx := size.x * (0.18 + float(bi) * 0.31 + sin(float(bi + seed_offset) * 5.7) * 0.05)
		var cy := size.y * (0.14 + float(bi % 2) * 0.11)
		var col: Color = palette[(bi + seed_offset) % palette.size()]
		var core_c := Color(1.0, 0.98, 0.88)
		if cyc < 0.24:
			var rise := cyc / 0.24
			var ry := lerpf(size.y * 0.52, cy, rise)
			draw_rect(Rect2(roundf(cx), roundf(ry), 1.5, 2.5), Color(1.0, 0.88, 0.52, vis * 0.85))
		else:
			var burst := (cyc - 0.24) / 0.76
			var fade := (1.0 - smoothstep(0.45, 1.0, burst)) * vis
			if fade <= 0.03:
				continue
			var rad := burst * 16.0
			_draw_soft_halo(Vector2(cx, cy), rad * 1.15, col, fade * 0.35)
			for ray in 10:
				var ang := TAU * float(ray) / 10.0 + float(bi) * 0.28
				var px := cx + cos(ang) * rad
				var py := cy + sin(ang) * rad + burst * burst * 5.0
				var dot_c := core_c.lerp(col, clampf(burst * 1.6, 0.0, 1.0))
				dot_c.a = fade
				draw_rect(Rect2(roundf(px), roundf(py), 2.0, 2.0), dot_c)
				if burst > 0.18:
					var px2 := cx + cos(ang) * (rad * 0.58)
					var py2 := cy + sin(ang) * (rad * 0.58) + burst * burst * 3.0
					draw_rect(Rect2(roundf(px2), roundf(py2), 1.0, 1.0), Color(col.r, col.g, col.b, fade * 0.65))


func _draw_garland(y_top: float, x0: float, x1: float, colors: Array[Color], glow: bool, t: float) -> void:
	if x1 - x0 < 16.0 or colors.is_empty():
		return
	var segs := maxi(5, int((x1 - x0) / 10.0))
	var prev := Vector2(x0, y_top)
	for i in range(1, segs + 1):
		var u := float(i) / float(segs)
		var sag := sin(u * PI) * 4.5
		var cur := Vector2(lerpf(x0, x1, u), y_top + sag)
		draw_line(prev, cur, Color(0.16, 0.12, 0.09, 0.72), 1.0)
		prev = cur
		if i < segs:
			var c: Color = colors[i % colors.size()]
			var twk := (0.72 + 0.28 * sin(t * 4.2 + float(i) * 1.7)) if motion_enabled else 0.92
			if glow:
				_draw_soft_halo(cur + Vector2(0.0, 2.0), 6.5, c, (0.45 + 0.45 * daylight.x) * twk)
			draw_rect(Rect2(roundf(cur.x - 1.5), roundf(cur.y + 0.5), 3.0, 3.5), INK)
			draw_rect(Rect2(roundf(cur.x - 1.0), roundf(cur.y + 1.0), 2.0, 2.5), Color(c.r, c.g, c.b, 0.95) if glow else _tint_env(c))


func _draw_occasion_decor(t: float, night_air: float, plaque_lamp: float) -> void:
	var occ := active_occasion()
	var has_hq := not hq_pack.is_empty() and hq_rect.size.x > 12.0
	var ground_y := hq_rect.end.y - 3.0 if has_hq else size.y * 0.84
	var hq_l := hq_rect.position.x if has_hq else size.x * 0.44
	var hq_r := hq_rect.end.x if has_hq else size.x * 0.56
	var hq_eave_y := hq_rect.position.y + hq_rect.size.y * 0.58 if has_hq else size.y * 0.54
	var sway := (sin(t * 2.5) * 1.4 + wind * 2.5) if motion_enabled else (wind * 1.5)

	# A. 8 Major Festivals
	match occ:
		"christmas":
			# 1. Glowing pixel Christmas tree + golden star topper + wrapped gifts beside HQ!
			var tx := roundf(clampf(hq_l - 10.0, 24.0, size.x - 24.0))
			var ty := roundf(ground_y)
			draw_rect(Rect2(tx - 6.0, ty - 1.0, 12.0, 2.0), Color(0.08, 0.06, 0.05, 0.30))
			draw_rect(Rect2(tx - 1.5, ty - 4.0, 3.0, 4.0), _tint_env(Color("5c3c24")))
			var pine_d := _tint_env(Color("244a34"))
			var pine_m := _tint_env(Color("326444"))
			var pine_h := _tint_env(Color("4e885d"))
			# 4 layered pine tiers
			var tiers := [Vector3(14.0, 4.0, -7.0), Vector3(11.0, 4.0, -11.0), Vector3(8.0, 4.0, -15.0), Vector3(4.0, 4.0, -19.0)]
			for tr: Vector3 in tiers:
				draw_rect(Rect2(tx - tr.x * 0.5 - 1.0, ty + tr.z - 1.0, tr.x + 2.0, tr.y + 1.0), INK)
				draw_rect(Rect2(tx - tr.x * 0.5, ty + tr.z, tr.x, tr.y), pine_d)
				draw_rect(Rect2(tx - tr.x * 0.5 + 1.0, ty + tr.z, maxf(2.0, tr.x - 3.0), maxf(1.0, tr.y - 1.0)), pine_m)
				draw_rect(Rect2(tx - tr.x * 0.5 + 1.0, ty + tr.z, maxf(1.0, tr.x * 0.45), 1.0), pine_h)
			# Golden star topper with soft warm halo
			var star_p := Vector2(tx, ty - 21.0)
			_draw_soft_halo(star_p, 9.0, Color("ffe27a"), 0.55 + 0.45 * night_air)
			draw_rect(Rect2(star_p.x - 1.0, star_p.y - 2.0, 2.0, 4.0), Color("fff4b8"))
			draw_rect(Rect2(star_p.x - 2.0, star_p.y - 1.0, 4.0, 2.0), Color("f5cc58"))
			# Blinking pixel fairy bulbs on tree
			var bulbs := [
				[Vector2(-4, -5), Color("ff5c4d")], [Vector2(3, -6), Color("ffe078")],
				[Vector2(-2, -10), Color("7de0ff")], [Vector2(2, -10), Color("ff6b57")],
				[Vector2(0, -14), Color("ffe078")], [Vector2(-1, -17), Color("ff5c4d")],
			]
			for bi in bulbs.size():
				var bp: Vector2 = Vector2(tx, ty) + bulbs[bi][0]
				var bc: Color = bulbs[bi][1]
				var blink := 0.65 + 0.35 * sin(t * 4.5 + float(bi) * 1.9)
				_draw_soft_halo(bp, 4.5, bc, (0.35 + 0.55 * night_air) * blink)
				draw_rect(Rect2(roundf(bp.x), roundf(bp.y), 1.5, 1.5), bc)
			# Wrapped gift boxes under the tree
			for gb in [[tx - 7.0, Color("c43b30"), Color("f5d26b")], [tx + 3.0, Color("3c6e8f"), Color("f2ebe0")]]:
				var gx: float = gb[0]
				draw_rect(Rect2(gx, ty - 4.0, 5.0, 4.0), INK)
				draw_rect(Rect2(gx + 1.0, ty - 3.0, 3.0, 2.0), _tint_env(gb[1]))
				draw_rect(Rect2(gx + 2.0, ty - 3.0, 1.0, 2.0), _tint_env(gb[2]))
			# Holly wreaths on building plaques + festive fairy-light garland across HQ & lamps
			for pa in plaque_anchors:
				draw_rect(Rect2(roundf(pa.x - 2.5), roundf(pa.y - 2.5), 5.0, 5.0), _tint_env(Color("2b5e3b")))
				draw_rect(Rect2(roundf(pa.x - 1.5), roundf(pa.y - 1.5), 3.0, 3.0), Color(0.14, 0.10, 0.08, 0.45))
				draw_rect(Rect2(roundf(pa.x - 0.5), roundf(pa.y - 2.5), 1.5, 1.5), Color("d94032"))
			_draw_garland(hq_eave_y, hq_l + 6.0, hq_r - 6.0, [Color("f25244"), Color("ffe078"), Color("5cd47c"), Color("ffe078")], true, t)
			if streetlamp_anchors.size() >= 2:
				for si in range(streetlamp_anchors.size() - 1):
					var a := streetlamp_anchors[si]
					var b := streetlamp_anchors[si + 1]
					if b.x - a.x < 260.0:
						_draw_garland(minf(a.y, b.y) + 2.0, a.x + 2.0, b.x - 2.0, [Color("f25244"), Color("ffe078"), Color("5cd47c")], true, t + float(si))
			return

		"new_year":
			# Twin Kadomatsu (门松) flanking HQ + braided Shimenawa (注连绳) under eave
			var bamboo := _tint_env(Color("5d8c52"))
			var bamboo_hi := _tint_env(Color("92bd79"))
			var pine_c := _tint_env(Color("2e523a"))
			var straw := _tint_env(Color("c9a252"))
			for kx in [roundf(hq_l + 5.0), roundf(hq_r - 9.0)]:
				var ky := roundf(ground_y)
				draw_rect(Rect2(kx - 1.0, ky - 5.0, 6.0, 5.0), INK)
				draw_rect(Rect2(kx, ky - 4.0, 4.0, 3.0), straw)
				draw_rect(Rect2(kx - 1.0, ky - 7.0, 6.0, 3.0), pine_c)
				draw_rect(Rect2(kx, ky - 10.0, 1.5, 5.0), bamboo)
				draw_rect(Rect2(kx + 1.5, ky - 12.0, 1.5, 7.0), bamboo_hi)
				draw_rect(Rect2(kx + 3.0, ky - 9.0, 1.5, 4.0), bamboo)
			# Braided gold Shimenawa + 3 white Shide paper zigzags across HQ front
			var sm_x0 := roundf(hq_l + 10.0)
			var sm_w := maxf(18.0, roundf(hq_r - hq_l - 20.0))
			draw_rect(Rect2(sm_x0, roundf(hq_eave_y), sm_w, 2.0), straw)
			for si in 3:
				var sx := sm_x0 + sm_w * (0.20 + float(si) * 0.30)
				draw_rect(Rect2(roundf(sx), roundf(hq_eave_y + 2.0), 2.0, 2.0), _tint_env(Color("faf4e6")))
				draw_rect(Rect2(roundf(sx + 1.0), roundf(hq_eave_y + 4.0), 2.0, 2.0), _tint_env(Color("faf4e6")))
			_draw_garland(hq_eave_y - 2.0, hq_l, hq_r, [Color("c93c2e"), Color("faf2e2")], plaque_lamp > 0.1, t)
			return

		"hanami":
			# Sakura lantern garland + crimson picnic felt (毛毡) + extra drifting pink blossoms
			_draw_garland(hq_eave_y, hq_l - 4.0, hq_r + 4.0, [Color("f5b6c4"), Color("fff0f3"), Color("e88fa4")], true, t)
			var mx := roundf(clampf(hq_l - 22.0, 16.0, size.x - 42.0))
			draw_rect(Rect2(mx, roundf(ground_y - 2.0), 18.0, 3.0), _tint_env(Color("b83834")))
			draw_rect(Rect2(mx + 2.0, roundf(ground_y - 4.0), 4.0, 2.0), _tint_env(Color("f5ebd6")))
			draw_rect(Rect2(mx + 10.0, roundf(ground_y - 3.0), 3.0, 2.0), _tint_env(Color("e6b05c")))
			for pi in 10:
				var cyc := fposmod(t * (0.14 + float(pi % 3) * 0.04) + float(pi) * 0.19, 1.0)
				var px := fposmod(float(pi) * 97.0 + cyc * (50.0 + wind * 40.0) + sin(t * 2.2 + float(pi)) * 8.0, size.x)
				var py := lerpf(6.0, ground_y, cyc)
				draw_rect(Rect2(roundf(px), roundf(py), 2.0, 1.5), Color(0.98, 0.78, 0.85, sin(cyc * PI) * 0.85))
			return

		"tanabata":
			# Twin emerald Tanabata bamboo stalks (笹饰) with fluttering 5-color wish slips (短册)
			var bam := _tint_env(Color("457a4c"))
			var slips: Array[Color] = [Color("e65a50"), Color("f2cc5a"), Color("5ea6d9"), Color("f0a4b8"), Color("f7f2e4")]
			for bi in 2:
				var bx := roundf(hq_l - 8.0) if bi == 0 else roundf(hq_r + 6.0)
				bx = clampf(bx, 18.0, size.x - 18.0)
				var by := roundf(ground_y)
				draw_line(Vector2(bx, by), Vector2(bx + sway * 0.8, by - 22.0), bam, 1.5)
				for li in 5:
					var ly := by - 7.0 - float(li) * 3.0
					var lx := bx + (-3.0 if li % 2 == 0 else 2.0) + sway * (0.3 + float(li) * 0.12)
					draw_rect(Rect2(roundf(lx), roundf(ly), 2.0, 3.5), _tint_env(slips[(li + bi * 2) % slips.size()]))
			_draw_garland(hq_eave_y, hq_l, hq_r, [Color("7db4e8"), Color("ffe58a"), Color("f5b0c4")], true, t)
			return

		"summer_matsuri":
			# Red-and-white festival lantern garland + wooden yatai stall + night pixel fireworks!
			_draw_garland(hq_eave_y, hq_l + 6.0, hq_r - 6.0, [Color("d94232"), Color("fff5e0")], true, t)
			if streetlamp_anchors.size() >= 2:
				for si in range(streetlamp_anchors.size() - 1):
					var a := streetlamp_anchors[si]
					var b := streetlamp_anchors[si + 1]
					if b.x - a.x < 260.0:
						_draw_garland(minf(a.y, b.y) + 1.0, a.x + 2.0, b.x - 2.0, [Color("d94232"), Color("fff5e0")], true, t + float(si))
			# Miniature festival yatai stall beside HQ
			var sx := roundf(clampf(hq_l - 24.0, 14.0, size.x - 36.0))
			var sy := roundf(ground_y)
			draw_rect(Rect2(sx, sy - 11.0, 16.0, 11.0), INK)
			draw_rect(Rect2(sx + 1.0, sy - 4.0, 14.0, 4.0), _tint_env(Color("8c5d38")))
			draw_rect(Rect2(sx + 1.0, sy - 10.0, 14.0, 3.0), _tint_env(Color("c93d30")))
			draw_rect(Rect2(sx + 4.0, sy - 10.0, 3.0, 3.0), _tint_env(Color("faf2e0")))
			draw_rect(Rect2(sx + 10.0, sy - 10.0, 3.0, 3.0), _tint_env(Color("faf2e0")))
			_draw_soft_halo(Vector2(sx + 8.0, sy - 6.0), 9.0, Color("ffbe5c"), 0.40 + 0.50 * night_air)
			_draw_pixel_fireworks(t, night_air, [Color("ff6352"), Color("ffd85e"), Color("66c9ff"), Color("ff92c2")], 1)
			return

		"mid_autumn":
			# Moon-viewing stand (月见台) with stacked white mochi + golden pampas grass + warm rabbit lanterns
			var mx := roundf(clampf(hq_l - 14.0, 18.0, size.x - 24.0))
			var my := roundf(ground_y)
			draw_rect(Rect2(mx - 5.0, my - 4.0, 10.0, 4.0), INK)
			draw_rect(Rect2(mx - 4.0, my - 3.0, 8.0, 2.0), _tint_env(Color("855c38")))
			# Stacked mochi pyramid
			draw_rect(Rect2(mx - 3.0, my - 6.0, 6.0, 2.0), _tint_env(Color("faf4e6")))
			draw_rect(Rect2(mx - 2.0, my - 8.0, 4.0, 2.0), _tint_env(Color("fffaf0")))
			draw_rect(Rect2(mx - 1.0, my - 9.0, 2.0, 1.0), _tint_env(Color("fffaf0")))
			# Swaying golden pampas plumes beside stand
			for gi in 3:
				var gx := mx + 6.0 + float(gi) * 2.0
				draw_line(Vector2(gx, my), Vector2(gx + sway * 0.6 + float(gi - 1), my - 11.0), _tint_env(Color("d9b86c")), 1.0)
			_draw_garland(hq_eave_y, hq_l, hq_r, [Color("ffd970"), Color("fff2c4")], true, t)
			return

		"halloween":
			# Glowing pixel jack-o'-lanterns along HQ & streetlamps + purple/orange bunting + drifting ghost wisps!
			_draw_garland(hq_eave_y, hq_l + 6.0, hq_r - 6.0, [Color("eb7d26"), Color("7848a8"), Color("ffbb42")], true, t)
			var jack_xs: Array[float] = [clampf(hq_l - 8.0, 14.0, size.x - 14.0), clampf(hq_r + 6.0, 14.0, size.x - 14.0)]
			for sl in streetlamp_anchors:
				jack_xs.append(sl.x + 5.0)
			for ji in jack_xs.size():
				var jx := roundf(jack_xs[ji])
				var jy := roundf(ground_y)
				var flick := 0.78 + 0.22 * sin(t * 5.2 + float(ji) * 2.1)
				_draw_soft_halo(Vector2(jx, jy - 3.0), 8.5, Color("ff8c24"), (0.45 + 0.55 * night_air) * flick)
				draw_rect(Rect2(jx - 3.0, jy - 5.0, 6.0, 5.0), INK)
				draw_rect(Rect2(jx - 2.0, jy - 4.0, 4.0, 3.0), Color("e06c1f"))
				draw_rect(Rect2(jx - 0.5, jy - 6.0, 1.5, 1.5), _tint_env(Color("3b6136")))
				# Glowing carved eyes & smile
				draw_rect(Rect2(jx - 1.5, jy - 3.5, 1.0, 1.0), Color("ffe87a"))
				draw_rect(Rect2(jx + 0.5, jy - 3.5, 1.0, 1.0), Color("ffe87a"))
				draw_rect(Rect2(jx - 1.0, jy - 2.0, 2.0, 1.0), Color("ffbe42"))
			if night_air > 0.15:
				for wi in 6:
					var wx := size.x * (0.10 + float(wi) * 0.16) + sin(t * 0.9 + float(wi) * 2.1) * 14.0
					var wy := size.y * (0.34 + 0.18 * cos(t * 1.3 + float(wi) * 1.7))
					var wcol := Color("a97dff") if wi % 2 == 0 else Color("ffaa42")
					_draw_soft_halo(Vector2(wx, wy), 5.5, wcol, night_air * 0.42)
					draw_rect(Rect2(roundf(wx), roundf(wy), 1.5, 1.5), Color(wcol.r, wcol.g, wcol.b, night_air * 0.92))
			return

		"new_years_eve":
			# Glowing iron brazier (守岁篝火盆) + auspicious gold-crimson lanterns + celebratory midnight fireworks!
			var bx := roundf(clampf(hq_l - 12.0, 18.0, size.x - 24.0))
			var by := roundf(ground_y)
			_draw_soft_halo(Vector2(bx, by - 5.0), 14.0, Color("ff9238"), 0.55 + 0.45 * night_air)
			draw_rect(Rect2(bx - 4.0, by - 4.0, 8.0, 4.0), INK)
			draw_rect(Rect2(bx - 3.0, by - 3.0, 6.0, 2.0), Color("453f42"))
			draw_rect(Rect2(bx - 2.0, by - 6.0, 4.0, 3.0), Color("ff7a24"))
			draw_rect(Rect2(bx - 1.0, by - 7.0, 2.0, 2.0), Color("ffe278"))
			_draw_garland(hq_eave_y, hq_l - 4.0, hq_r + 4.0, [Color("d94030"), Color("ffd466")], true, t)
			_draw_pixel_fireworks(t, night_air, [Color("ffd95e"), Color("ff5c42"), Color("fff2c4")], 7)
			return

		# B. 4 Periodic/Random Special Events
		"caravan_market":
			# Striped merchant stall canopy + festive triangular pennants + wooden crates
			var mx := roundf(clampf(hq_l - 26.0, 12.0, size.x - 40.0))
			var my := roundf(ground_y)
			draw_rect(Rect2(mx, my - 12.0, 20.0, 12.0), INK)
			draw_rect(Rect2(mx + 1.0, my - 5.0, 18.0, 5.0), _tint_env(Color("8a613b")))
			for st in 5:
				var sc_c := Color("3b5c7d") if st % 2 == 0 else Color("f2e6cf")
				draw_rect(Rect2(mx + 1.0 + float(st) * 3.6, my - 11.0, 3.6, 4.0), _tint_env(sc_c))
			draw_rect(Rect2(mx + 21.0, my - 4.0, 5.0, 4.0), _tint_env(Color("b38144")))
			_draw_garland(hq_eave_y, hq_l - 8.0, hq_r + 8.0, [Color("d95b43"), Color("e8b954"), Color("4a7a9c"), Color("5a8f62")], false, t)
			return

		"lantern_night":
			# Rising warm-amber pixel sky lanterns (天灯) across dusk/night sky!
			_draw_garland(hq_eave_y, hq_l, hq_r, [Color("ffbe52"), Color("ffe28a")], true, t)
			var vis := smoothstep(0.18, 0.55, daylight.x) if daylight.x >= 0.18 else 0.35
			for li in 9:
				var cyc := fposmod(t * (0.045 + float(li % 3) * 0.015) + float(li) * 0.13, 1.0)
				var lx := size.x * (0.08 + float(li) * 0.105) + sin(t * 0.8 + float(li) * 1.9) * 8.0 + wind * cyc * 24.0
				var ly := lerpf(ground_y - 10.0, 4.0, cyc)
				var la := sin(cyc * PI) * vis
				if la <= 0.05:
					continue
				_draw_soft_halo(Vector2(lx, ly), 7.5, Color("ffa638"), la * 0.58)
				draw_rect(Rect2(roundf(lx - 1.5), roundf(ly - 2.0), 3.0, 4.0), Color(0.98, 0.68, 0.28, la))
				draw_rect(Rect2(roundf(lx - 0.5), roundf(ly - 0.5), 1.5, 2.0), Color(1.0, 0.94, 0.72, la))
			return

		"bonfire_feast":
			# Central crackling feast bonfire cauldron + warm ground glow + rising steam puffs!
			var fx := roundf(clampf(hq_l - 14.0, 18.0, size.x - 26.0))
			var fy := roundf(ground_y)
			_draw_soft_halo(Vector2(fx, fy - 4.0), 16.0, Color("ff8c30"), 0.55 + 0.45 * night_air)
			draw_rect(Rect2(fx - 5.0, fy - 3.0, 10.0, 3.0), _tint_env(Color("5c3a22")))
			draw_rect(Rect2(fx - 3.0, fy - 6.0, 6.0, 4.0), Color("ff7a24"))
			draw_rect(Rect2(fx - 1.5, fy - 8.0, 3.0, 3.0), Color("ffe47a"))
			for si in 3:
				var scyc := fposmod(t * 0.45 + float(si) * 0.33, 1.0)
				draw_rect(Rect2(roundf(fx - 1.0 + sin(t * 2.0 + float(si)) * 2.0), roundf(fy - 10.0 - scyc * 12.0), 2.5, 2.5), Color(0.96, 0.94, 0.88, (1.0 - scyc) * 0.45))
			return

		"starlight_watch":
			# Deep-indigo stargazing mat + gleaming miniature brass armillary sphere + extra night shimmer
			var sx := roundf(clampf(hq_l - 16.0, 18.0, size.x - 28.0))
			var sy := roundf(ground_y)
			draw_rect(Rect2(sx - 6.0, sy - 2.0, 14.0, 2.5), _tint_env(Color("2c4266")))
			draw_rect(Rect2(sx, sy - 8.0, 2.0, 6.0), _tint_env(Color("cfa24a")))
			draw_rect(Rect2(sx - 2.0, sy - 10.0, 6.0, 4.0), _tint_env(Color("f2d47e")))
			if night_air > 0.20:
				for ki in 12:
					var kx := size.x * (0.06 + fposmod(float(ki) * 0.29 + 0.07, 0.88))
					var ky := size.y * (0.08 + fposmod(float(ki) * 0.19, 0.28))
					var twk := 0.45 + 0.55 * sin(t * 3.0 + float(ki) * 2.3)
					draw_rect(Rect2(roundf(kx), roundf(ky), 1.5, 1.5), Color(0.92, 0.96, 1.0, night_air * twk * 0.88))
			return

	# C. 24 Solar-Term Subtle Micro-Decorations (when no major festival/event overrides)
	match term_decor:
		"kite":
			if daylight.x < 0.48 and rain_rate < 0.15:
				for ki in 2:
					var kx := size.x * (0.28 + float(ki) * 0.42) + sin(t * 1.4 + float(ki) * 2.1) * 8.0 + wind * 10.0
					var ky := size.y * (0.16 + float(ki) * 0.08) + cos(t * 1.9 + float(ki)) * 3.0
					var kc := Color("d95342") if ki == 0 else Color("538eb8")
					draw_line(Vector2(kx, ky + 3.0), Vector2(kx - 4.0, ky + 14.0), Color(0.92, 0.88, 0.78, 0.45), 1.0)
					draw_colored_polygon(PackedVector2Array([
						Vector2(kx, ky - 3.5), Vector2(kx + 3.0, ky), Vector2(kx, ky + 3.5), Vector2(kx - 3.0, ky)
					]), _tint_env(kc))
					draw_rect(Rect2(roundf(kx - 0.5), roundf(ky - 0.5), 1.0, 1.0), _tint_env(Color("faf2de")))
		"plum":
			var px := roundf(clampf(hq_l - 6.0, 14.0, size.x - 14.0))
			draw_line(Vector2(px, ground_y), Vector2(px + 2.0, ground_y - 9.0), _tint_env(Color("523a29")), 1.0)
			draw_rect(Rect2(px, ground_y - 10.0, 2.0, 2.0), _tint_env(Color("de6f84")))
			draw_rect(Rect2(px + 2.0, ground_y - 8.0, 2.0, 2.0), _tint_env(Color("f2a8b8")))
		"wind_chime":
			var wx := roundf(hq_l + 8.0)
			var wy := roundf(hq_eave_y + 1.0)
			draw_line(Vector2(wx, wy), Vector2(wx + sway * 0.35, wy + 3.0), INK, 1.0)
			draw_rect(Rect2(roundf(wx - 1.5 + sway * 0.35), wy + 3.0, 3.0, 2.5), _tint_env(Color("78c4d4")))
			draw_rect(Rect2(roundf(wx - 0.5 + sway * 0.7), wy + 6.0, 1.5, 4.0), _tint_env(Color("d95545")))
		"persimmon":
			for pi in 3:
				var px := roundf(hq_l + 8.0 + float(pi) * 5.0)
				var py := roundf(hq_eave_y + 1.0)
				draw_line(Vector2(px, py), Vector2(px, py + 7.0), Color(0.32, 0.24, 0.16, 0.65), 1.0)
				draw_rect(Rect2(px - 1.0, py + 2.0, 2.0, 2.0), _tint_env(Color("e0722b")))
				draw_rect(Rect2(px - 1.0, py + 5.0, 2.0, 2.0), _tint_env(Color("cf5c24")))
		"brazier", "yuzu_hearth":
			var bx := roundf(clampf(hq_l - 8.0, 16.0, size.x - 16.0))
			var by := roundf(ground_y)
			_draw_soft_halo(Vector2(bx, by - 3.0), 7.5, Color("ff8e36"), 0.35 + 0.45 * night_air)
			draw_rect(Rect2(bx - 2.5, by - 3.0, 5.0, 3.0), INK)
			draw_rect(Rect2(bx - 1.5, by - 3.5, 3.0, 1.5), Color("ff9236"))
			if term_decor == "yuzu_hearth":
				var sc := fposmod(t * 0.42, 1.0)
				draw_rect(Rect2(roundf(bx + sin(t * 2.0) * 1.5), roundf(by - 6.0 - sc * 7.0), 1.5, 1.5), Color(0.98, 0.94, 0.72, (1.0 - sc) * 0.55))
