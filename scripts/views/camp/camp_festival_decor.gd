extends RefCounted
## Modular pixel-art festival & special-event renderer for CampDock.
## Gives every single one of the 12 calendar occasions (8 major festivals + 4 special events)
## its own unmistakable multi-zone architectural dressing, roadside landmarks, sky spectacle,
## and atmospheric particle ecology across all 5 facilities (Roster, Forge, HQ, Achievements, PvP).
## Strictly preserves top y < 34px clear sky UI band and honors reduced-motion keyframes.

const INK := Color("1f1713")
const GOLD := Color("d9af57")
const GOLD_HI := Color("f4d88c")
const VERMILION := Color("c43b2e")
const SKY_SAFE_TOP := 34.0


static func draw_occasion(canvas: CanvasItem, ctx: Dictionary) -> void:
	var occ := String(ctx.get("occ", ""))
	if occ.is_empty():
		return
	draw_atmosphere_wash(canvas, ctx, occ)
	match occ:
		"new_year":
			_draw_new_year(canvas, ctx)
		"hanami":
			_draw_hanami(canvas, ctx)
		"tanabata":
			_draw_tanabata(canvas, ctx)
		"summer_matsuri":
			_draw_summer_matsuri(canvas, ctx)
		"mid_autumn":
			_draw_mid_autumn(canvas, ctx)
		"halloween":
			_draw_halloween(canvas, ctx)
		"christmas":
			_draw_christmas(canvas, ctx)
		"new_years_eve":
			_draw_new_years_eve(canvas, ctx)
		"caravan_market":
			_draw_caravan_market(canvas, ctx)
		"lantern_night":
			_draw_lantern_night(canvas, ctx)
		"bonfire_feast":
			_draw_bonfire_feast(canvas, ctx)
		"starlight_watch":
			_draw_starlight_watch(canvas, ctx)


# ---------------------------------------------------------------------------
# Shared Pixel-Craft Helpers (environment-aware, pixel-snapped, zero generic garlands)
# ---------------------------------------------------------------------------

static func _tint(col: Color, ctx: Dictionary) -> Color:
	var dl: Vector3 = ctx.daylight
	var dark := dl.x
	var dusk := dl.y
	var c := col
	if dusk > 0.05:
		c = c.lerp(Color(c.r * 1.08, c.g * 0.88, c.b * 0.72, c.a), dusk * 0.32)
	if dark > 0.05:
		c = c.lerp(Color(c.r * 0.42, c.g * 0.48, c.b * 0.64, c.a), dark * 0.72)
	return c


static func _soft_halo(canvas: CanvasItem, center: Vector2, radius: float, col: Color, strength: float) -> void:
	if strength <= 0.01 or radius <= 1.0:
		return
	const STEPS := 6
	for i in range(STEPS, 0, -1):
		var frac := float(i) / float(STEPS)
		var r := radius * frac
		var falloff := (1.0 - frac * 0.84) * (1.0 - frac * 0.84)
		canvas.draw_circle(center, r, Color(col.r, col.g, col.b, strength * (0.025 + 0.085 * falloff)))


static func _fac(ctx: Dictionary, key: String) -> Dictionary:
	var layouts: Dictionary = ctx.get("facilities", {})
	if layouts.has(key):
		return layouts[key]
	var s: Vector2 = ctx.size
	var frac := 0.50
	match key:
		"roster": frac = 0.12
		"forge": frac = 0.31
		"camp": frac = 0.50
		"achievements": frac = 0.69
		"pvp": frac = 0.88
	var gy := s.y * 0.84
	return {
		"rect": Rect2(s.x * frac - 44.0, gy - 72.0, 88.0, 72.0),
		"ground_y": gy,
		"eave_y": gy - 32.0,
	}


static func _all_fac_keys() -> Array[String]:
	return ["roster", "forge", "camp", "achievements", "pvp"]


static func _lamp_spans(ctx: Dictionary) -> Array[Dictionary]:
	var lamps: Array = ctx.get("lamps", [])
	var out: Array[Dictionary] = []
	if lamps.size() >= 2:
		for i in range(lamps.size() - 1):
			var a: Vector2 = lamps[i]
			var b: Vector2 = lamps[i + 1]
			if b.x > a.x + 28.0 and b.x - a.x < 320.0:
				out.append({"a": a, "b": b})
	return out


## Draw a real ribbed oval paper chochin lantern (提灯) — NOT a 2px dot!
static func _draw_chochin(canvas: CanvasItem, pos: Vector2, body_col: Color, glow_col: Color, glow_str: float, scale_h := 1.0, tassel := false) -> void:
	var x := roundf(pos.x)
	var y := roundf(pos.y)
	var w := roundf(5.0 * scale_h)
	var h := roundf(6.5 * scale_h)
	if glow_str > 0.04:
		_soft_halo(canvas, Vector2(x, y + h * 0.5), 8.0 * scale_h, glow_col, glow_str)
	# Top & bottom lacquered caps
	canvas.draw_rect(Rect2(x - w * 0.35, y - 1.0, maxf(2.0, w * 0.7), 1.5), INK)
	canvas.draw_rect(Rect2(x - w * 0.35, y + h, maxf(2.0, w * 0.7), 1.5), INK)
	# Oval ribbed body
	canvas.draw_rect(Rect2(x - w * 0.5 - 0.5, y + 0.5, w + 1.0, h - 1.0), INK)
	canvas.draw_rect(Rect2(x - w * 0.5, y + 0.5, w, h - 1.0), body_col)
	# Warm inner paper core highlight
	canvas.draw_rect(Rect2(x - w * 0.25, y + 1.5, maxf(1.5, w * 0.5), maxf(2.0, h - 3.0)), body_col.lightened(0.28))
	# Horizontal bamboo rib line
	canvas.draw_rect(Rect2(x - w * 0.5, y + floorf(h * 0.5), w, 1.0), Color(0.18, 0.12, 0.09, 0.26))
	if tassel:
		canvas.draw_rect(Rect2(x - 0.5, y + h + 1.5, 1.0, 2.5), VERMILION)


## Draw a standing tapered pedestal bonbori paper lamp (和纸雪洞)
static func _draw_bonbori(canvas: CanvasItem, ground_pt: Vector2, paper_col: Color, ctx: Dictionary) -> void:
	var x := roundf(ground_pt.x)
	var y := roundf(ground_pt.y)
	var night_air: float = ctx.night_air
	var wood := _tint(Color("4c3222"), ctx)
	var verm := _tint(Color("b83c32"), ctx)
	# Base & slim wooden stem
	canvas.draw_rect(Rect2(x - 3.0, y - 1.5, 6.0, 1.5), INK)
	canvas.draw_rect(Rect2(x - 0.5, y - 10.0, 1.5, 8.5), wood)
	# Hexagonal tapered shade
	_soft_halo(canvas, Vector2(x, y - 12.5), 9.5, paper_col.lightened(0.15), 0.32 + 0.56 * night_air)
	canvas.draw_rect(Rect2(x - 3.0, y - 15.0, 6.5, 5.5), INK)
	canvas.draw_rect(Rect2(x - 2.5, y - 14.5, 5.5, 4.5), paper_col)
	canvas.draw_rect(Rect2(x - 1.5, y - 13.5, 3.5, 2.5), Color("fff6e4"))
	canvas.draw_rect(Rect2(x - 3.0, y - 15.5, 6.5, 1.2), verm)
	canvas.draw_rect(Rect2(x - 2.5, y - 10.0, 5.5, 1.2), verm)


## Draw a braided Shimenawa rope with stepped white paper Shide zigzags (注连绳 + 纸垂)
static func _draw_shimenawa(canvas: CanvasItem, x0: float, x1: float, y: float, shide_count: int, ctx: Dictionary, with_orange := false) -> void:
	var w := x1 - x0
	if w < 14.0:
		return
	var straw := _tint(Color("cfa855"), ctx)
	var straw_d := _tint(Color("8f6e30"), ctx)
	var paper := _tint(Color("faf4e6"), ctx)
	var segs := maxi(6, int(w / 6.0))
	var prev := Vector2(x0, y)
	for i in range(1, segs + 1):
		var u := float(i) / float(segs)
		var sag := sin(u * PI) * minf(4.5, w * 0.08)
		var cur := Vector2(lerpf(x0, x1, u), y + sag)
		var thick := 2.6 if (u > 0.25 and u < 0.75) else 1.6
		canvas.draw_line(prev, cur, straw_d, thick + 1.0)
		canvas.draw_line(prev, cur, straw, thick)
		prev = cur
	for si in range(shide_count):
		var su := (float(si) + 0.5) / float(shide_count)
		var sx := roundf(lerpf(x0 + 4.0, x1 - 4.0, su))
		var sy := roundf(y + sin(su * PI) * minf(4.5, w * 0.08) + 1.5)
		canvas.draw_rect(Rect2(sx, sy, 2.0, 2.0), paper)
		canvas.draw_rect(Rect2(sx + 1.0, sy + 2.0, 2.0, 2.0), paper)
		canvas.draw_rect(Rect2(sx, sy + 4.0, 2.0, 2.0), paper)
	if with_orange:
		var mx := roundf((x0 + x1) * 0.5)
		var my := roundf(y + minf(4.5, w * 0.08) + 1.0)
		canvas.draw_rect(Rect2(mx - 2.5, my - 1.5, 5.0, 3.0), _tint(Color("2e6138"), ctx))
		canvas.draw_rect(Rect2(mx - 1.5, my, 3.0, 3.0), _tint(Color("eb8426"), ctx))


## Draw multi-layered pixel fireworks (Chrysanthemum, Golden Willow & Double-Ring) cleanly in open sky valleys below SKY_SAFE_TOP
static func _draw_rich_fireworks(canvas: CanvasItem, ctx: Dictionary, palette: Array[Color], seed_offset: int, bursts := 5) -> void:
	var night_air: float = ctx.night_air
	var rain_rate: float = ctx.rain_rate
	if night_air < 0.14 or rain_rate > 1.4:
		return
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var motion: bool = ctx.motion
	var vis := smoothstep(0.14, 0.55, night_air)
	# Open sky valleys between the 5 buildings so every burst blooms cleanly in full view!
	var valley_fracs: Array[float] = [0.21, 0.40, 0.60, 0.79, 0.94, 0.06]
	for bi in range(bursts):
		var cyc := fposmod(t * (0.28 + float(bi % 3) * 0.05) + float(bi) * 0.19 + float(seed_offset) * 0.07, 1.0) if motion else (0.34 + float(bi % 3) * 0.15)
		var cx := roundf(s.x * valley_fracs[bi % valley_fracs.size()])
		var cy := roundf(clampf(SKY_SAFE_TOP + 18.0 + float((bi * 11 + seed_offset * 5) % 18), SKY_SAFE_TOP + 16.0, s.y * 0.42))
		var col: Color = palette[(bi + seed_offset) % palette.size()]
		var col2: Color = palette[(bi + seed_offset + 1) % palette.size()]
		var kind := (bi + seed_offset) % 3 # 0 = chrysanthemum, 1 = golden willow, 2 = double-ring peony
		if cyc < 0.14:
			var rise := cyc / 0.14
			var ry := lerpf(s.y * 0.70, cy, rise)
			if ry >= SKY_SAFE_TOP:
				_soft_halo(canvas, Vector2(cx, ry), 4.5, Color("ffe59e"), vis * 0.50)
				canvas.draw_rect(Rect2(cx, roundf(ry), 2.0, 4.0), Color(1.0, 0.96, 0.80, vis * 0.95))
				canvas.draw_rect(Rect2(cx, roundf(ry + 4.5), 1.2, 5.0), Color(1.0, 0.72, 0.36, vis * 0.50))
			continue
		var burst := (cyc - 0.14) / 0.86
		var fade := (1.0 - smoothstep(0.52, 1.0, burst)) * vis
		if fade <= 0.04:
			continue
		var max_r := 30.0 if kind == 1 else 25.0
		var rad := ease(burst, 0.38) * max_r
		_soft_halo(canvas, Vector2(cx, cy), rad * 1.15, col, fade * 0.34)
		var rays := 16 if kind != 2 else 14
		for r_i in range(rays):
			var ang := TAU * float(r_i) / float(rays) + float(bi) * 0.28
			var droop := burst * burst * (14.0 if kind == 1 else 6.5)
			var px := cx + cos(ang) * rad
			var py := cy + sin(ang) * rad + droop
			if py >= SKY_SAFE_TOP:
				var sz := 2.4 if kind != 1 else 2.0
				canvas.draw_rect(Rect2(roundf(px), roundf(py), sz, sz), Color(col.r, col.g, col.b, fade))
			var px2 := cx + cos(ang) * rad * 0.66
			var py2 := cy + sin(ang) * rad * 0.66 + droop * 0.65
			if py2 >= SKY_SAFE_TOP:
				var c_mid := col2 if kind == 2 else Color(1.0, 0.97, 0.86)
				canvas.draw_rect(Rect2(roundf(px2), roundf(py2), 1.8, 1.8), Color(c_mid.r, c_mid.g, c_mid.b, fade * 0.88))
			if kind == 1:
				var px3 := cx + cos(ang) * rad * 0.38
				var py3 := cy + sin(ang) * rad * 0.38 + droop * 0.35
				if py3 >= SKY_SAFE_TOP:
					canvas.draw_rect(Rect2(roundf(px3), roundf(py3), 1.4, 1.4), Color(1.0, 0.88, 0.50, fade * 0.66))
		if burst < 0.30:
			var core_a := (1.0 - burst / 0.30) * vis
			canvas.draw_rect(Rect2(cx - 2.0, cy - 2.0, 4.0, 4.0), Color(1.0, 0.99, 0.92, core_a))


## Draw a smooth, seamless pixel Milky Way ribbon without discrete circular polka-dots!
static func _draw_milky_way_ribbon(canvas: CanvasItem, s: Vector2, t: float, alpha: float) -> void:
	if alpha <= 0.03:
		return
	# Continuous overlapping feathered horizontal pixel bands forming an arched starry nebula
	var segs := 64
	var seg_w := (s.x * 0.94) / float(segs)
	for i in range(segs):
		var u := float(i) / float(segs - 1)
		var x := s.x * 0.03 + float(i) * seg_w
		var y := lerpf(SKY_SAFE_TOP + 24.0, SKY_SAFE_TOP + 9.0, u) + sin(u * PI * 1.6) * 5.0
		var edge := sin(u * PI)
		canvas.draw_rect(Rect2(floorf(x), floorf(y - 7.0), ceilf(seg_w) + 1.0, 14.0), Color(0.48, 0.72, 1.0, alpha * 0.055 * edge))
		canvas.draw_rect(Rect2(floorf(x), floorf(y - 3.5), ceilf(seg_w) + 1.0, 7.0), Color(0.68, 0.86, 1.0, alpha * 0.085 * edge))
	# Dense twinkling fine stardust inside the ribbon
	for si in range(52):
		var u := fposmod(sin(float(si) * 41.7 + 1.3) * 43758.5, 1.0)
		var v := fposmod(sin(float(si) * 79.3 + 2.7) * 19381.4, 1.0) - 0.5
		var sx := s.x * (0.04 + u * 0.92)
		var sy := lerpf(SKY_SAFE_TOP + 24.0, SKY_SAFE_TOP + 9.0, u) + sin(u * PI * 1.6) * 5.0 + v * 15.0
		if sy < SKY_SAFE_TOP + 2.0:
			continue
		var twk := 0.45 + 0.55 * sin(t * (2.2 + float(si % 5) * 0.5) + float(si) * 1.7)
		var sc := Color(0.96, 0.98, 1.0, alpha * twk * 0.92) if si % 3 != 0 else Color(1.0, 0.92, 0.68, alpha * twk * 0.88)
		var sz := 2.0 if si % 9 == 0 else 1.2
		canvas.draw_rect(Rect2(roundf(sx), roundf(sy), sz, sz), sc)


static func _draw_kadomatsu(canvas: CanvasItem, base: Vector2, ctx: Dictionary, tall := true) -> void:
	var x := roundf(base.x)
	var y := roundf(base.y)
	var h_sc := 1.25 if tall else 0.92
	var bamboo := _tint(Color("5d8c52"), ctx)
	var bamboo_hi := _tint(Color("92bd79"), ctx)
	var pine := _tint(Color("284e36"), ctx)
	var straw := _tint(Color("cfa855"), ctx)
	var red_tie := _tint(VERMILION, ctx)
	canvas.draw_rect(Rect2(x - 4.0, y - 1.0, 8.0, 1.5), Color(0.08, 0.06, 0.04, 0.28))
	canvas.draw_rect(Rect2(x - 3.5, y - 5.5, 7.0, 5.5), INK)
	canvas.draw_rect(Rect2(x - 2.5, y - 4.5, 5.0, 4.0), straw)
	canvas.draw_rect(Rect2(x - 2.5, y - 3.0, 5.0, 1.0), red_tie)
	canvas.draw_rect(Rect2(x - 4.0, y - 8.5, 8.0, 3.5), pine)
	var b1 := roundf(6.0 * h_sc)
	var b2 := roundf(9.0 * h_sc)
	var b3 := roundf(5.0 * h_sc)
	canvas.draw_rect(Rect2(x - 2.5, y - 7.0 - b1, 1.8, b1), bamboo)
	canvas.draw_rect(Rect2(x - 0.8, y - 7.0 - b2, 2.0, b2), bamboo_hi)
	canvas.draw_rect(Rect2(x + 1.2, y - 7.0 - b3, 1.8, b3), bamboo)
	# Plum blossom accent dot
	canvas.draw_rect(Rect2(x - 2.5, y - 8.0, 1.5, 1.5), _tint(Color("f5b2c2"), ctx))
	canvas.draw_rect(Rect2(x + 1.5, y - 7.5, 1.5, 1.5), _tint(Color("fff0f4"), ctx))


static func _draw_christmas_tree(canvas: CanvasItem, base: Vector2, ctx: Dictionary, big := true) -> void:
	var tx := roundf(base.x)
	var ty := roundf(base.y)
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var sc := 1.25 if big else 0.90
	var pine_d := _tint(Color("1f422e"), ctx)
	var pine_m := _tint(Color("2e6042"), ctx)
	var pine_h := _tint(Color("4c875c"), ctx)
	var snow_c := _tint(Color("eef4fa"), ctx)
	canvas.draw_rect(Rect2(tx - 8.0 * sc, ty - 1.5, 16.0 * sc, 2.5), Color(0.06, 0.05, 0.04, 0.30))
	canvas.draw_rect(Rect2(tx - 2.0 * sc, ty - 5.0 * sc, 4.0 * sc, 5.0 * sc), _tint(Color("5c3c24"), ctx))
	var tiers: Array[Vector3] = [
		Vector3(17.0, 4.5, -8.5),
		Vector3(14.0, 4.5, -13.0),
		Vector3(10.5, 4.0, -17.0),
		Vector3(7.0, 4.0, -21.0),
		Vector3(3.5, 3.5, -24.5),
	]
	for tr: Vector3 in tiers:
		var tw := roundf(tr.x * sc)
		var th := roundf(tr.y * sc)
		var tz := roundf(tr.z * sc)
		canvas.draw_rect(Rect2(tx - tw * 0.5 - 1.0, ty + tz - 1.0, tw + 2.0, th + 1.0), INK)
		canvas.draw_rect(Rect2(tx - tw * 0.5, ty + tz, tw, th), pine_d)
		canvas.draw_rect(Rect2(tx - tw * 0.5 + 1.0, ty + tz, maxf(2.0, tw - 3.0), maxf(1.0, th - 1.0)), pine_m)
		canvas.draw_rect(Rect2(tx - tw * 0.5 + 1.0, ty + tz, maxf(1.0, tw * 0.42), 1.2), pine_h)
		# Snow-dusted bough tips
		canvas.draw_rect(Rect2(tx - tw * 0.5, ty + tz + th - 1.2, 2.0, 1.2), snow_c)
		canvas.draw_rect(Rect2(tx + tw * 0.5 - 2.0, ty + tz + th - 1.2, 2.0, 1.2), snow_c)
	# Radiant golden star topper
	var star_p := Vector2(tx, ty - roundf(27.0 * sc))
	_soft_halo(canvas, star_p, 11.0 * sc, Color("ffe27a"), 0.58 + 0.45 * night_air)
	canvas.draw_rect(Rect2(star_p.x - 1.0, star_p.y - 2.5, 2.0, 5.0), Color("fff6c4"))
	canvas.draw_rect(Rect2(star_p.x - 2.5, star_p.y - 1.0, 5.0, 2.0), Color("f5cc58"))
	# Twinkling colored ornaments
	var bulbs: Array[Array] = [
		[Vector2(-5.0, -6.5), Color("ff5c4d")], [Vector2(4.0, -7.0), Color("ffe078")],
		[Vector2(-3.5, -11.5), Color("7de0ff")], [Vector2(2.5, -11.5), Color("ff6b57")],
		[Vector2(-1.5, -15.5), Color("ffe078")], [Vector2(2.0, -16.0), Color("6ae08c")],
		[Vector2(0.0, -19.5), Color("ff5c4d")], [Vector2(-0.5, -22.5), Color("ffe078")],
	]
	for bi in bulbs.size():
		var bp: Vector2 = Vector2(tx, ty) + (bulbs[bi][0] as Vector2) * sc
		var bc: Color = bulbs[bi][1]
		var blink := 0.62 + 0.38 * sin(t * 4.4 + float(bi) * 1.7 + tx * 0.1)
		_soft_halo(canvas, bp, 4.8, bc, (0.35 + 0.55 * night_air) * blink)
		canvas.draw_rect(Rect2(roundf(bp.x), roundf(bp.y), 1.8, 1.8), bc)
	# Wrapped gift boxes around base
	var gifts: Array[Array] = [
		[-9.0 * sc, Color("c43b30"), Color("f5d26b")],
		[4.0 * sc, Color("3c6e8f"), Color("f2ebe0")],
		[-3.0 * sc, Color("3b7a4a"), Color("ff7866")],
	]
	for gb in gifts:
		var gx := roundf(tx + float(gb[0]))
		canvas.draw_rect(Rect2(gx, ty - 4.5, 5.5, 4.5), INK)
		canvas.draw_rect(Rect2(gx + 1.0, ty - 3.5, 3.5, 2.5), _tint(gb[1], ctx))
		canvas.draw_rect(Rect2(gx + 2.2, ty - 3.5, 1.0, 2.5), _tint(gb[2], ctx))


static func _draw_jack_o_lantern(canvas: CanvasItem, pos: Vector2, ctx: Dictionary, size_sc := 1.0, phase := 0.0) -> void:
	var jx := roundf(pos.x)
	var jy := roundf(pos.y)
	var w := roundf(6.5 * size_sc)
	var h := roundf(5.5 * size_sc)
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var flick := 0.78 + 0.22 * sin(t * 5.2 + phase)
	_soft_halo(canvas, Vector2(jx, jy - h * 0.5), 10.0 * size_sc, Color("ff8c24"), (0.48 + 0.55 * night_air) * flick)
	canvas.draw_rect(Rect2(jx - w * 0.5 - 0.5, jy - h, w + 1.0, h), INK)
	canvas.draw_rect(Rect2(jx - w * 0.5 + 0.5, jy - h + 1.0, w - 1.0, h - 2.0), Color("e06c1f"))
	canvas.draw_rect(Rect2(jx - w * 0.25, jy - h + 1.0, w * 0.5, h - 2.0), Color("eb7d26"))
	canvas.draw_rect(Rect2(jx - 0.5, jy - h - 1.5, 1.5, 2.0), _tint(Color("3b6136"), ctx))
	# Glowing eyes & jagged grin
	canvas.draw_rect(Rect2(jx - w * 0.28, jy - h * 0.65, 1.2, 1.2), Color("ffe87a"))
	canvas.draw_rect(Rect2(jx + w * 0.12, jy - h * 0.65, 1.2, 1.2), Color("ffe87a"))
	canvas.draw_rect(Rect2(jx - w * 0.24, jy - h * 0.32, w * 0.48, 1.2), Color("ffbe42"))


static func _draw_brazier(canvas: CanvasItem, base: Vector2, ctx: Dictionary, scale := 1.0, phase := 0.0) -> void:
	var bx := roundf(base.x)
	var by := roundf(base.y)
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var flick := 0.82 + 0.18 * sin(t * 6.5 + phase)
	_soft_halo(canvas, Vector2(bx, by - 6.0 * scale), 17.0 * scale, Color("ff8e32"), (0.55 + 0.50 * night_air) * flick)
	# Iron tripod + bowl
	canvas.draw_rect(Rect2(bx - 4.5 * scale, by - 4.5 * scale, 9.0 * scale, 4.5 * scale), INK)
	canvas.draw_rect(Rect2(bx - 3.5 * scale, by - 3.5 * scale, 7.0 * scale, 2.5 * scale), Color("453f42"))
	# Dancing layered pixel flame
	var fh := (3.5 + sin(t * 9.0 + phase) * 1.0) * scale
	canvas.draw_rect(Rect2(bx - 2.5 * scale, by - 4.5 * scale - fh, 5.0 * scale, fh + 1.0), Color("ff6e20"))
	canvas.draw_rect(Rect2(bx - 1.5 * scale, by - 5.0 * scale - fh * 0.85, 3.0 * scale, fh * 0.85), Color("ffe278"))
	canvas.draw_rect(Rect2(bx - 0.5, by - 5.5 * scale - fh * 0.6, 1.2, fh * 0.5), Color("fff9d6"))
	# Rising glowing embers
	for ei in range(3):
		var cyc := fposmod(t * (0.55 + float(ei) * 0.15) + phase + float(ei) * 0.33, 1.0)
		var ex := bx + sin(t * 3.0 + float(ei) * 2.1 + phase) * 4.5
		var ey := by - 9.0 * scale - cyc * 24.0 * scale
		if ey >= SKY_SAFE_TOP:
			canvas.draw_rect(Rect2(roundf(ex), roundf(ey), 1.5, 1.5), Color(1.0, 0.78, 0.32, (1.0 - cyc) * 0.88))


# ---------------------------------------------------------------------------
# 1. 新年 (new_year): Kadomatsu, Shimenawa, Nobori Banners, Sun-Fans, Kites & Gold Confetti
# ---------------------------------------------------------------------------
static func _draw_new_year(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var sway: float = ctx.sway
	var wind: float = ctx.wind
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var roster := _fac(ctx, "roster")
	var _forge := _fac(ctx, "forge")
	var pvp := _fac(ctx, "pvp")
	var cr: Rect2 = camp.rect
	var ar: Rect2 = ach.rect

	# 1a. HQ centerpiece: Twin tall Kadomatsu + Grand Shimenawa with orange + Kagami-mochi altar
	_draw_kadomatsu(canvas, Vector2(cr.position.x + 6.0, float(camp.ground_y)), ctx, true)
	_draw_kadomatsu(canvas, Vector2(cr.end.x - 6.0, float(camp.ground_y)), ctx, true)
	_draw_shimenawa(canvas, cr.position.x + 8.0, cr.end.x - 8.0, float(camp.eave_y), 5, ctx, true)
	var kmx := roundf(clampf(cr.position.x - 14.0, 18.0, s.x - 24.0))
	var kmy := roundf(float(camp.ground_y))
	canvas.draw_rect(Rect2(kmx - 5.0, kmy - 4.0, 10.0, 4.0), INK)
	canvas.draw_rect(Rect2(kmx - 4.0, kmy - 3.0, 8.0, 2.5), _tint(Color("9e6b3b"), ctx))
	canvas.draw_rect(Rect2(kmx - 3.5, kmy - 6.5, 7.0, 2.5), _tint(Color("faf4e8"), ctx))
	canvas.draw_rect(Rect2(kmx - 2.5, kmy - 8.5, 5.0, 2.0), _tint(Color("fffcf5"), ctx))
	canvas.draw_rect(Rect2(kmx - 1.0, kmy - 10.0, 2.0, 1.8), _tint(Color("eb8426"), ctx))

	# 1b. Achievements Pavilion: Shimenawa + Twin tall auspicious crimson-gold Nobori banners (初诣旗)
	_draw_shimenawa(canvas, ar.position.x + 8.0, ar.end.x - 8.0, float(ach.eave_y), 3, ctx, false)
	for bi in range(2):
		var bx := roundf(ar.position.x - 6.0) if bi == 0 else roundf(ar.end.x + 6.0)
		var by := roundf(float(ach.ground_y))
		canvas.draw_line(Vector2(bx, by), Vector2(bx, by - 26.0), _tint(Color("5c3d24"), ctx), 1.5)
		canvas.draw_line(Vector2(bx, by - 25.0), Vector2(bx + 7.0, by - 25.0), _tint(Color("5c3d24"), ctx), 1.0)
		var fl := sway * 0.45
		canvas.draw_rect(Rect2(bx + 1.0, by - 24.0, 6.0, 16.0), _tint(VERMILION if bi == 0 else Color("faf2e2"), ctx))
		canvas.draw_rect(Rect2(bx + 2.0 + fl * 0.3, by - 22.0, 4.0, 2.0), _tint(GOLD_HI, ctx))
		canvas.draw_rect(Rect2(bx + 2.5 + fl * 0.5, by - 17.0, 3.0, 6.0), _tint(GOLD if bi == 0 else VERMILION, ctx))

	# 1c. Roster, Forge & PvP: Smaller Kadomatsu / Pine doorway charms & golden-crimson Sun-Fans (祝扇)
	_draw_kadomatsu(canvas, Vector2(roster.rect.position.x + 8.0, float(roster.ground_y)), ctx, false)
	_draw_kadomatsu(canvas, Vector2(pvp.rect.end.x - 10.0, float(pvp.ground_y)), ctx, false)
	for fk: String in ["roster", "forge", "pvp"]:
		var f := _fac(ctx, fk)
		var fr: Rect2 = f.rect
		var fx := roundf(fr.get_center().x)
		var fy := roundf(float(f.eave_y) + 1.0)
		# Golden celebratory folding fan emblem under eave
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(fx, fy + 4.0), Vector2(fx - 7.0, fy - 1.0), Vector2(fx, fy - 3.5), Vector2(fx + 7.0, fy - 1.0)
		]), _tint(GOLD_HI, ctx))
		canvas.draw_rect(Rect2(fx - 1.5, fy - 1.5, 3.0, 2.5), _tint(VERMILION, ctx))
		# Small auspicious pine sprigs at corners
		canvas.draw_rect(Rect2(roundf(fr.position.x + 4.0), fy, 4.0, 3.0), _tint(Color("2d5e3b"), ctx))
		canvas.draw_rect(Rect2(roundf(fr.end.x - 8.0), fy, 4.0, 3.0), _tint(Color("2d5e3b"), ctx))

	# 1d. Streetlamps: Warm auspicious red-gold chochin paired at lamp necks
	var glow_str := 0.25 + 0.52 * float(ctx.night_air)
	for lp: Vector2 in ctx.lamps:
		_draw_chochin(canvas, lp + Vector2(0.0, 4.0), Color("d94032"), Color("ffb957"), glow_str, 0.92, true)

	# 1e. Sky: 3 Japanese Kaku-dako rectangular kites (day/dusk) parked in open sky valleys between roofs!
	if float(ctx.daylight.x) < 0.55 and float(ctx.rain_rate) < 0.20:
		var kite_cols: Array[Color] = [Color("d94538"), Color("3c729e"), Color("e6b84c")]
		var kite_valleys: Array[float] = [0.21, 0.60, 0.79]
		for ki in range(3):
			var kx := s.x * kite_valleys[ki] + sin(t * 1.2 + float(ki) * 2.3) * 8.0 + wind * 6.0
			var ky := clampf(SKY_SAFE_TOP + 10.0 + float(ki % 2) * 6.0 + cos(t * 1.6 + float(ki)) * 2.5, SKY_SAFE_TOP + 6.0, s.y * 0.36)
			canvas.draw_line(Vector2(kx, ky + 4.0), Vector2(kx - 7.0 - sway * 1.2, ky + 18.0), Color(0.96, 0.92, 0.82, 0.42), 1.0)
			canvas.draw_rect(Rect2(roundf(kx - 4.5), roundf(ky - 4.0), 9.0, 8.0), INK)
			canvas.draw_rect(Rect2(roundf(kx - 3.5), roundf(ky - 3.0), 7.0, 6.0), _tint(kite_cols[ki], ctx))
			canvas.draw_rect(Rect2(roundf(kx - 1.5), roundf(ky - 1.5), 3.0, 3.0), _tint(Color("faf4e6"), ctx))
			# Twin paper tails
			canvas.draw_line(Vector2(kx - 3.0, ky + 4.0), Vector2(kx - 4.0 + sway, ky + 10.0), _tint(Color("faf4e6"), ctx), 1.0)
			canvas.draw_line(Vector2(kx + 3.0, ky + 4.0), Vector2(kx + 2.0 + sway, ky + 10.0), _tint(GOLD_HI, ctx), 1.0)
	# Floating auspicious gold-leaf & crimson/ivory paper confetti
	var conf_cols: Array[Color] = [Color("f5d26b"), Color("e04a3a"), Color("fff6e6")]
	for ci in range(18):
		var cyc := fposmod(t * (0.11 + float(ci % 4) * 0.025) + float(ci) * 0.17, 1.0)
		var cx := fposmod(float(ci) * 73.0 + sin(t * 1.8 + float(ci)) * 12.0 + wind * cyc * 32.0, s.x)
		var cy := lerpf(SKY_SAFE_TOP + 2.0, float(camp.ground_y), cyc)
		var cc: Color = conf_cols[ci % conf_cols.size()]
		canvas.draw_rect(Rect2(roundf(cx), roundf(cy), 2.0, 2.0), Color(cc.r, cc.g, cc.b, sin(cyc * PI) * 0.82))


# ---------------------------------------------------------------------------
# 2. 花见 (hanami): Bonbori Avenue, Nodate Crimson Parasols, Felt Mats, Saké Barrels & Sakura Blizzard
# ---------------------------------------------------------------------------
static func _draw_hanami(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var wind: float = ctx.wind
	var night_air: float = ctx.night_air
	var camp := _fac(ctx, "camp")
	var roster := _fac(ctx, "roster")
	var ach := _fac(ctx, "achievements")
	var cr: Rect2 = camp.rect
	var _rr: Rect2 = roster.rect
	var ar: Rect2 = ach.rect

	# 2a. Soft pastel-rose sakura twilight ground glow across the lane
	if night_air > 0.15:
		for lp: Vector2 in ctx.lamps:
			_soft_halo(canvas, lp + Vector2(0.0, 14.0), 26.0, Color("f7b5c8"), night_air * 0.18)

	# 2b. Sakura ceremonial valance curtain (花见幕) draped across HQ & Pavilion eaves
	for f: Dictionary in [camp, ach]:
		var fr: Rect2 = f.rect
		var ey := roundf(float(f.eave_y))
		var segs := 6
		var sw := (fr.size.x - 16.0) / float(segs)
		for si in range(segs):
			var sx := roundf(fr.position.x + 8.0 + float(si) * sw)
			var col := Color("f2b3c4") if si % 2 == 0 else Color("fff4f6")
			canvas.draw_rect(Rect2(sx, ey, ceilf(sw), 3.5), _tint(col, ctx))
			canvas.draw_rect(Rect2(sx, ey + 3.5, ceilf(sw), 1.0), _tint(Color("c95774"), ctx))

	# 2c. Full-street Pedestal Bonbori Lamps (和纸雪洞) flanking all 5 zones
	for lp: Vector2 in ctx.lamps:
		_draw_bonbori(canvas, Vector2(lp.x + 9.0, float(camp.ground_y) + 1.0), Color("f7c1d0"), ctx)
	_draw_bonbori(canvas, Vector2(cr.position.x + 4.0, float(camp.ground_y)), Color("ffd4df"), ctx)
	_draw_bonbori(canvas, Vector2(cr.end.x - 4.0, float(camp.ground_y)), Color("ffd4df"), ctx)

	# 2d. Twin Hanami Tea Picnic Mats (绯红毛毡) + Tall Nodate Red Tea Parasols (野点伞) + Saké Barrels in open gaps!
	var forge := _fac(ctx, "forge")
	var picnic_pts: Array[Vector2] = [
		Vector2(clampf((forge.rect.end.x + cr.position.x) * 0.5 - 12.0, 24.0, s.x - 48.0), float(camp.ground_y)),
		Vector2(clampf((cr.end.x + ar.position.x) * 0.5 - 10.0, 24.0, s.x - 48.0), float(ach.ground_y)),
	]
	for pi in range(picnic_pts.size()):
		var mp: Vector2 = picnic_pts[pi]
		var mx := roundf(mp.x)
		var my := roundf(mp.y)
		# Crimson felt mat
		canvas.draw_rect(Rect2(mx, my - 3.0, 26.0, 3.5), _tint(Color("b83534"), ctx))
		canvas.draw_rect(Rect2(mx + 1.0, my - 3.0, 24.0, 1.2), _tint(Color("e05852"), ctx))
		# Lacquer tea tray + tri-color dango
		canvas.draw_rect(Rect2(mx + 4.0, my - 5.0, 7.0, 2.2), INK)
		canvas.draw_rect(Rect2(mx + 5.0, my - 6.2, 1.8, 1.6), _tint(Color("f5a8bc"), ctx))
		canvas.draw_rect(Rect2(mx + 7.0, my - 6.2, 1.8, 1.6), _tint(Color("fff8f0"), ctx))
		canvas.draw_rect(Rect2(mx + 9.0, my - 6.2, 1.8, 1.6), _tint(Color("78b074"), ctx))
		# Nodate red parasol towering gracefully on first mat, woven saké barrels on second
		if pi == 0:
			var ux := mx + 19.0
			canvas.draw_line(Vector2(ux, my - 1.0), Vector2(ux, my - 23.0), _tint(Color("5c3a22"), ctx), 1.8)
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(ux - 14.0, my - 18.0), Vector2(ux, my - 26.0), Vector2(ux + 14.0, my - 18.0)
			]), _tint(Color("cf3a34"), ctx))
			canvas.draw_rect(Rect2(ux - 12.0, my - 18.5, 24.0, 1.8), _tint(Color("f7efe0"), ctx))
		else:
			# Woven straw Komodaru saké barrels (菰樽)
			for bi in range(2):
				var bx := mx + 13.0 + float(bi) * 7.0
				canvas.draw_rect(Rect2(bx, my - 8.5, 6.5, 7.5), INK)
				canvas.draw_rect(Rect2(bx + 1.0, my - 7.5, 4.5, 5.5), _tint(Color("e6d4a8"), ctx))
				canvas.draw_rect(Rect2(bx + 1.0, my - 5.5, 4.5, 1.5), _tint(VERMILION, ctx))
	# Pink-white blossom lantern festoon gently draped across streetlamp heads
	for sp: Dictionary in _lamp_spans(ctx):
		var a: Vector2 = sp.a
		var b: Vector2 = sp.b
		canvas.draw_line(a, b, Color(0.55, 0.36, 0.42, 0.45), 1.0)
		var n := clampi(int((b.x - a.x) / 48.0), 2, 4)
		for li in range(n):
			var u := float(li + 1) / float(n + 1)
			var pt := a.lerp(b, u) + Vector2(0.0, sin(u * PI) * 5.0)
			_draw_chochin(canvas, pt, Color("f7b8c8") if li % 2 == 0 else Color("fff2f5"), Color("ffc8d8"), 0.24 + 0.45 * night_air, 0.80)

	# 2e. Extra blossom bough & soft pink chochin on Roster, Forge & PvP eaves
	for fk: String in ["roster", "forge", "pvp"]:
		var f := _fac(ctx, fk)
		var fr: Rect2 = f.rect
		_draw_chochin(canvas, Vector2(fr.position.x + 10.0, float(f.eave_y) + 1.0), Color("f7bac9"), Color("ffc8d8"), 0.22 + 0.44 * night_air, 0.85)
		_draw_chochin(canvas, Vector2(fr.end.x - 10.0, float(f.eave_y) + 1.0), Color("fff0f4"), Color("ffc8d8"), 0.22 + 0.44 * night_air, 0.85)

	# 2f. Layered swirling Sakura Blizzard (漫天樱吹雪) across the full strip!
	var petal_cols: Array[Color] = [Color("ffd6e2"), Color("f5a6be"), Color("fff0f5")]
	for pi in range(34):
		var cyc := fposmod(t * (0.12 + float(pi % 4) * 0.032) + float(pi) * 0.137, 1.0)
		var px := fposmod(float(pi) * 53.0 + cyc * (70.0 + wind * 55.0) + sin(t * 2.1 + float(pi) * 1.4) * 14.0, s.x)
		var py := lerpf(SKY_SAFE_TOP + 1.0, float(camp.ground_y) + 4.0, cyc)
		var pc: Color = petal_cols[pi % petal_cols.size()]
		var sz := 2.5 if pi % 5 == 0 else 1.8
		canvas.draw_rect(Rect2(roundf(px), roundf(py), sz, maxf(1.2, sz - 0.6)), Color(pc.r, pc.g, pc.b, sin(cyc * PI) * 0.90))


# ---------------------------------------------------------------------------
# 3. 七夕 (tanabata): Bamboo Wish Groves on All 5 Zones, Fukinagashi Streamers & Milky Way Veil
# ---------------------------------------------------------------------------
static func _draw_tanabata(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var sway: float = ctx.sway
	var night_air: float = ctx.night_air
	var slips: Array[Color] = [Color("e65a50"), Color("f2cc5a"), Color("5ea6d9"), Color("f0a4b8"), Color("f7f2e4")]

	# 3a. Seamless Gossamer Milky Way Ribbon (星河薄幕 — zero polka-dot circles!)
	if night_air > 0.15:
		var sa := smoothstep(0.15, 0.55, night_air)
		_draw_milky_way_ribbon(canvas, s, t, sa)
		# Twin bright stars: Altair & Vega (织女牛郎星)
		for st_p: Vector2 in [Vector2(s.x * 0.39, SKY_SAFE_TOP + 16.0), Vector2(s.x * 0.61, SKY_SAFE_TOP + 12.0)]:
			_soft_halo(canvas, st_p, 8.0, Color("a8dcff"), sa * 0.48)
			canvas.draw_rect(Rect2(st_p.x - 1.0, st_p.y - 2.5, 2.0, 5.0), Color(0.96, 0.99, 1.0, sa))
			canvas.draw_rect(Rect2(st_p.x - 2.5, st_p.y - 1.0, 5.0, 2.0), Color(0.96, 0.99, 1.0, sa))

	# 3b. Tall arching Tanabata Bamboo Wish Stalks (七夕翠竹笹饰) beside ALL 5 buildings!
	var bam := _tint(Color("3f7a48"), ctx)
	var bam_hi := _tint(Color("68a66c"), ctx)
	for fi in range(_all_fac_keys().size()):
		var f := _fac(ctx, _all_fac_keys()[fi])
		var fr: Rect2 = f.rect
		var gy := roundf(float(f.ground_y))
		var bx := roundf(fr.position.x - 5.0) if fi % 2 == 0 else roundf(fr.end.x + 5.0)
		bx = clampf(bx, 16.0, s.x - 16.0)
		var h := 28.0 if fi == 2 else 22.0
		var tip := Vector2(bx + sway * 1.1 + (2.0 if fi % 2 == 0 else -2.0), gy - h)
		canvas.draw_line(Vector2(bx, gy), tip, bam, 1.8)
		# Delicate bamboo leaf fans
		canvas.draw_line(tip, tip + Vector2(-5.0, 3.0), bam_hi, 1.2)
		canvas.draw_line(tip, tip + Vector2(5.0, 2.0), bam_hi, 1.2)
		# 5-color fluttering wish slips (短册)
		for li in range(5):
			var frac := 0.28 + float(li) * 0.16
			var pt := Vector2(bx, gy).lerp(tip, frac)
			var lx := pt.x + (-3.5 if li % 2 == 0 else 2.0) + sway * frac * 0.8
			var slip_c: Color = slips[(li + fi * 2) % slips.size()]
			canvas.draw_rect(Rect2(roundf(lx), roundf(pt.y), 2.2, 4.2), _tint(slip_c, ctx))
			canvas.draw_rect(Rect2(roundf(lx + 0.5), roundf(pt.y), 1.0, 1.0), Color("fffaf0"))

	# 3c. Iconic Tanabata Fukinagashi (纸球吹流 — kusudama pom-pom + long flowing 3-ribbon streamers!)
	var fuki_pts: Array[Vector2] = []
	for lp: Vector2 in ctx.lamps:
		fuki_pts.append(lp + Vector2(0.0, 2.0))
	var camp := _fac(ctx, "camp")
	var cr: Rect2 = camp.rect
	fuki_pts.append(Vector2(cr.position.x + 12.0, float(camp.eave_y)))
	fuki_pts.append(Vector2(cr.end.x - 12.0, float(camp.eave_y)))
	for ki in range(fuki_pts.size()):
		var fp: Vector2 = fuki_pts[ki]
		var main_c: Color = slips[ki % slips.size()]
		var sub_c: Color = slips[(ki + 2) % slips.size()]
		_soft_halo(canvas, fp + Vector2(0.0, 3.0), 7.5, main_c, 0.18 + 0.40 * night_air)
		# Paper Kusudama ball
		canvas.draw_rect(Rect2(roundf(fp.x - 2.5), roundf(fp.y), 5.0, 5.0), INK)
		canvas.draw_rect(Rect2(roundf(fp.x - 2.0), roundf(fp.y + 0.5), 4.0, 4.0), _tint(main_c, ctx))
		canvas.draw_rect(Rect2(roundf(fp.x - 1.0), roundf(fp.y + 1.5), 2.0, 2.0), Color("fff8eb"))
		# 3 long fluttering streamers
		for ri in range(-1, 2):
			var sw := sway * (1.2 + float(absi(ri)) * 0.25) + sin(t * 3.2 + float(ki + ri)) * 1.4
			var rx := fp.x + float(ri) * 1.8
			canvas.draw_line(Vector2(rx, fp.y + 5.0), Vector2(rx + sw, fp.y + 16.0), _tint(main_c if ri == 0 else sub_c, ctx), 1.3)

	# 3d. Rising luminous cyan-gold Wish Sparks (许愿星屑)
	for wi in range(16):
		var cyc := fposmod(t * (0.09 + float(wi % 3) * 0.025) + float(wi) * 0.19, 1.0)
		var wx := s.x * (0.05 + fposmod(float(wi) * 0.23, 0.90)) + sin(t * 1.6 + float(wi)) * 7.0
		var wy := lerpf(float(camp.ground_y) - 6.0, SKY_SAFE_TOP + 6.0, cyc)
		var wc := Color("8be0ff") if wi % 2 == 0 else Color("ffe88a")
		canvas.draw_rect(Rect2(roundf(wx), roundf(wy), 1.8, 1.8), Color(wc.r, wc.g, wc.b, sin(cyc * PI) * (0.50 + 0.45 * night_air)))


# ---------------------------------------------------------------------------
# 4. 夏祭 (summer_matsuri): 3 Distinct Yatai Stalls, Taiko Stand, Full Chochin Rows & Layered Fireworks
# ---------------------------------------------------------------------------
static func _draw_summer_matsuri(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var roster := _fac(ctx, "roster")
	var forge := _fac(ctx, "forge")
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var pvp := _fac(ctx, "pvp")

	# 4a. Multi-layered Chrysanthemum, Willow & Double-Ring Fireworks across the night sky!
	_draw_rich_fireworks(canvas, ctx, [Color("ff5c4d"), Color("ffd85e"), Color("66c9ff"), Color("ff8fc2"), Color("8ef09c")], 1, 6)

	# 4b. Ribbed Red-and-White Festival Chochin Arches across ALL 5 buildings & streetlamp spans!
	var glow_str := 0.28 + 0.55 * night_air
	for fk: String in _all_fac_keys():
		var f := _fac(ctx, fk)
		var fr: Rect2 = f.rect
		var ey := roundf(float(f.eave_y))
		var count := 5 if fk == "camp" else 3
		for ci in range(count):
			var u := (float(ci) + 0.5) / float(count)
			var lx := lerpf(fr.position.x + 8.0, fr.end.x - 8.0, u)
			var is_red := (ci + fk.length()) % 2 == 0
			_draw_chochin(canvas, Vector2(lx, ey + 1.0), Color("d93f32") if is_red else Color("fff4de"), Color("ffae52"), glow_str, 0.90)
	for sp: Dictionary in _lamp_spans(ctx):
		var a: Vector2 = sp.a
		var b: Vector2 = sp.b
		canvas.draw_line(a, b, Color(0.22, 0.16, 0.12, 0.55), 1.0)
		var n := clampi(int((b.x - a.x) / 34.0), 3, 6)
		for li in range(n):
			var u := float(li + 1) / float(n + 1)
			var pt := a.lerp(b, u) + Vector2(0.0, sin(u * PI) * 5.0)
			_draw_chochin(canvas, pt, Color("d93f32") if li % 2 == 0 else Color("fff4de"), Color("ffbc5c"), glow_str, 0.85)

	# 4c. 3 DISTINCT Matsuri Yatai Stalls across Left, Center & Right!
	# Stall 1 (Left — Goldfish Scooping 金鱼捞屋台 between Roster & Forge)
	var s1x := roundf(clampf((roster.rect.end.x + forge.rect.position.x) * 0.5 - 10.0, 24.0, s.x - 40.0))
	var s1y := roundf(float(roster.ground_y))
	_draw_yatai_frame(canvas, s1x, s1y, 20.0, Color("3c78a8"), Color("faf2e2"), ctx)
	# Blue water basin with tiny orange goldfish flecks!
	canvas.draw_rect(Rect2(s1x + 3.0, s1y - 5.5, 14.0, 2.5), _tint(Color("4da3c9"), ctx))
	canvas.draw_rect(Rect2(s1x + 6.0 + sin(t * 2.2) * 1.5, s1y - 4.8, 1.5, 1.0), Color("ff6238"))
	canvas.draw_rect(Rect2(s1x + 12.0 - sin(t * 1.8) * 1.5, s1y - 4.5, 1.5, 1.0), Color("ff8048"))

	# Stall 2 (Center — Takoyaki / Yakisoba Stall 章鱼烧屋台 beside HQ with rising steam!)
	var s2x := roundf(clampf(camp.rect.position.x - 24.0, 18.0, s.x - 40.0))
	var s2y := roundf(float(camp.ground_y))
	_draw_yatai_frame(canvas, s2x, s2y, 20.0, Color("c93d30"), Color("faf2e2"), ctx)
	canvas.draw_rect(Rect2(s2x + 3.0, s2y - 5.5, 14.0, 2.0), Color("362c28"))
	for st_i in range(3):
		var scyc := fposmod(t * 0.55 + float(st_i) * 0.33, 1.0)
		canvas.draw_rect(Rect2(roundf(s2x + 6.0 + float(st_i) * 4.0), roundf(s2y - 7.0 - scyc * 9.0), 2.0, 2.0), Color(0.98, 0.96, 0.90, (1.0 - scyc) * 0.52))

	# Stall 3 (Right — Fox-Mask Stall 狐面屋台 + Festival Taiko Stand between Achievements & PvP)
	var s3x := roundf(clampf((ach.rect.end.x + pvp.rect.position.x) * 0.5 - 10.0, 24.0, s.x - 40.0))
	var s3y := roundf(float(ach.ground_y))
	_draw_yatai_frame(canvas, s3x, s3y, 20.0, Color("d9682e"), Color("ffe8a6"), ctx)
	# Miniature painted fox masks lined up under the eaves!
	for mi in range(4):
		var mx := s3x + 3.0 + float(mi) * 4.0
		canvas.draw_rect(Rect2(mx, s3y - 8.5, 3.0, 3.0), _tint(Color("fff8ee"), ctx))
		canvas.draw_rect(Rect2(mx + 0.5, s3y - 7.5, 2.0, 1.0), _tint(VERMILION if mi % 2 == 0 else Color("3b6496"), ctx))
	# Festive Taiko Drum beside HQ right
	var dx := roundf(clampf(camp.rect.end.x + 12.0, 20.0, s.x - 20.0))
	var dy := roundf(float(camp.ground_y))
	canvas.draw_rect(Rect2(dx - 5.0, dy - 10.0, 10.0, 7.0), INK)
	canvas.draw_rect(Rect2(dx - 4.0, dy - 9.0, 8.0, 5.0), _tint(Color("9e3a2c"), ctx))
	canvas.draw_rect(Rect2(dx - 2.5, dy - 8.5, 5.0, 4.0), _tint(Color("f5e8cc"), ctx))
	canvas.draw_line(Vector2(dx - 4.0, dy), Vector2(dx - 2.0, dy - 4.0), _tint(Color("5c3d24"), ctx), 1.5)
	canvas.draw_line(Vector2(dx + 4.0, dy), Vector2(dx + 2.0, dy - 4.0), _tint(Color("5c3d24"), ctx), 1.5)


static func _draw_yatai_frame(canvas: CanvasItem, sx: float, sy: float, w: float, c1: Color, c2: Color, ctx: Dictionary) -> void:
	var night_air: float = ctx.night_air
	_soft_halo(canvas, Vector2(sx + w * 0.5, sy - 6.5), 13.0, Color("ffbe5c"), 0.38 + 0.54 * night_air)
	canvas.draw_rect(Rect2(sx, sy - 13.0, w, 13.0), INK)
	# Warm glowing interior
	canvas.draw_rect(Rect2(sx + 1.5, sy - 9.5, w - 3.0, 5.0), Color("3b291e") if night_air < 0.2 else Color("6e4b2a"))
	# Counter wood
	canvas.draw_rect(Rect2(sx + 1.0, sy - 4.5, w - 2.0, 4.5), _tint(Color("8c5d38"), ctx))
	# Striped cloth awning
	var stripes := 5
	var sw := (w - 2.0) / float(stripes)
	for si in range(stripes):
		canvas.draw_rect(Rect2(sx + 1.0 + float(si) * sw, sy - 12.5, ceilf(sw), 3.5), _tint(c1 if si % 2 == 0 else c2, ctx))


# ---------------------------------------------------------------------------
# 5. 中秋 (mid_autumn): Luminous Moon Halo, Dango Altar, Pampas Grass, Rabbit Lanterns & Osmanthus Rain
# ---------------------------------------------------------------------------
static func _draw_mid_autumn(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var sway: float = ctx.sway
	var wind: float = ctx.wind
	var night_air: float = ctx.night_air
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var cr: Rect2 = camp.rect
	var ar: Rect2 = ach.rect

	# 5a. Radiant Golden Harvest Moon Glow & Silver-Gold Cloud Ribbons (cleanly below SKY_SAFE_TOP)
	if night_air > 0.10 or float(ctx.daylight.y) > 0.20:
		var ma := maxf(smoothstep(0.10, 0.52, night_air), float(ctx.daylight.y) * 0.65)
		var m_pt := Vector2(s.x * 0.78, SKY_SAFE_TOP + 18.0)
		_soft_halo(canvas, m_pt, 42.0, Color("ffe394"), ma * 0.42)
		canvas.draw_circle(m_pt, 10.5, Color(1.0, 0.94, 0.72, ma * 0.92))
		canvas.draw_circle(m_pt + Vector2(-2.5, -1.5), 2.5, Color(0.92, 0.80, 0.48, ma * 0.40))
		# Soft golden cloud wisps crossing moon rim
		var cd := sin(t * 0.45) * 6.0
		canvas.draw_rect(Rect2(roundf(m_pt.x - 24.0 + cd), roundf(m_pt.y + 4.0), 22.0, 2.5), Color(0.98, 0.90, 0.70, ma * 0.32))
		canvas.draw_rect(Rect2(roundf(m_pt.x + 6.0 - cd), roundf(m_pt.y - 5.0), 18.0, 2.0), Color(0.98, 0.90, 0.70, ma * 0.28))

	# 5b. Moon-viewing Cedar Altar (月见台) with tall Dango pyramid + Swaying Pampas Grass Plumes (芒草)
	var mx := roundf(clampf(cr.position.x - 16.0, 20.0, s.x - 28.0))
	var my := roundf(float(camp.ground_y))
	canvas.draw_rect(Rect2(mx - 7.0, my - 5.0, 14.0, 5.0), INK)
	canvas.draw_rect(Rect2(mx - 6.0, my - 4.0, 12.0, 3.0), _tint(Color("8a5e38"), ctx))
	canvas.draw_rect(Rect2(mx - 4.5, my - 7.0, 9.0, 2.5), _tint(Color("faf4e6"), ctx))
	canvas.draw_rect(Rect2(mx - 3.0, my - 9.5, 6.0, 2.5), _tint(Color("fffcf4"), ctx))
	canvas.draw_rect(Rect2(mx - 1.5, my - 11.5, 3.0, 2.0), _tint(Color("fffcf4"), ctx))
	# Tall swaying golden pampas grass clusters beside HQ & Achievements!
	for p_base: Vector2 in [Vector2(mx + 10.0, my), Vector2(cr.end.x + 8.0, my), Vector2(ar.position.x - 8.0, float(ach.ground_y))]:
		for gi in range(4):
			var gx := p_base.x + float(gi) * 2.4
			var gh := 13.0 + float(gi % 2) * 4.0
			var tip := Vector2(gx + sway * 0.9 + float(gi - 1) * 1.4, p_base.y - gh)
			canvas.draw_line(Vector2(gx, p_base.y), tip, _tint(Color("9e8b52"), ctx), 1.0)
			canvas.draw_rect(Rect2(roundf(tip.x - 1.0), roundf(tip.y - 2.0), 2.5, 4.0), _tint(Color("f0d790"), ctx))

	# 5c. Glowing Pixel Jade-Rabbit Lanterns (玉兔花灯) perched along the entire path!
	var glow_str := 0.32 + 0.56 * night_air
	for lp: Vector2 in ctx.lamps:
		var rx := roundf(lp.x + 7.0)
		var ry := roundf(float(camp.ground_y))
		_soft_halo(canvas, Vector2(rx, ry - 4.0), 10.0, Color("ffe07a"), glow_str)
		# Long rabbit ears + glowing plump oval body
		canvas.draw_rect(Rect2(rx - 2.0, ry - 9.0, 1.5, 3.5), Color("fff6dc"))
		canvas.draw_rect(Rect2(rx + 1.0, ry - 9.0, 1.5, 3.5), Color("fff6dc"))
		canvas.draw_rect(Rect2(rx - 3.5, ry - 6.0, 7.0, 5.5), INK)
		canvas.draw_rect(Rect2(rx - 2.5, ry - 5.0, 5.0, 3.5), Color("fff0ba"))
		canvas.draw_rect(Rect2(rx - 1.5, ry - 4.0, 1.0, 1.0), VERMILION)
		canvas.draw_rect(Rect2(rx + 1.0, ry - 4.0, 1.0, 1.0), VERMILION)

	# 5d. Warm Amber Palace Lanterns with Crimson Tassels on all 5 building eaves
	for fk: String in _all_fac_keys():
		var f := _fac(ctx, fk)
		var fr: Rect2 = f.rect
		var ey := roundf(float(f.eave_y))
		_draw_chochin(canvas, Vector2(fr.position.x + 9.0, ey + 1.0), Color("ffd86b"), Color("ffcf59"), glow_str, 0.95, true)
		_draw_chochin(canvas, Vector2(fr.end.x - 9.0, ey + 1.0), Color("ffd86b"), Color("ffcf59"), glow_str, 0.95, true)

	# 5e. Golden Osmanthus Blossom Rain (金桂花雨) drifting across the entire strip!
	for oi in range(26):
		var cyc := fposmod(t * (0.10 + float(oi % 3) * 0.03) + float(oi) * 0.149, 1.0)
		var ox := fposmod(float(oi) * 61.0 + cyc * (44.0 + wind * 40.0) + sin(t * 2.0 + float(oi)) * 10.0, s.x)
		var oy := lerpf(SKY_SAFE_TOP + 2.0, my + 2.0, cyc)
		var oc := Color("f5cb5c") if oi % 2 == 0 else Color("ffe394")
		canvas.draw_rect(Rect2(roundf(ox), roundf(oy), 1.8, 1.8), Color(oc.r, oc.g, oc.b, sin(cyc * PI) * 0.85))


# ---------------------------------------------------------------------------
# 6. 万圣 (halloween): Stacked Pumpkins, Witch Cauldron, Eave Cobwebs, Bats & Ghost Wisps
# ---------------------------------------------------------------------------
static func _draw_halloween(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var sway: float = ctx.sway
	var night_air: float = ctx.night_air
	var camp := _fac(ctx, "camp")
	var forge := _fac(ctx, "forge")
	var pvp := _fac(ctx, "pvp")
	var cr: Rect2 = camp.rect
	var gy := roundf(float(camp.ground_y))

	# 6a. Subtle violet-amber eerie ground mist along the road
	if night_air > 0.15:
		canvas.draw_rect(Rect2(0.0, gy - 8.0, s.x, 12.0), Color(0.36, 0.20, 0.52, night_air * 0.14))

	# 6b. Pixel Cobwebs + Hanging Paper Bats & Ghost Dolls across ALL 5 building eaves!
	var web_c := Color(0.86, 0.84, 0.92, 0.42)
	for fi in range(_all_fac_keys().size()):
		var f := _fac(ctx, _all_fac_keys()[fi])
		var fr: Rect2 = f.rect
		var ey := roundf(float(f.eave_y))
		# Corner cobweb triangle
		var wx := fr.position.x + 5.0
		canvas.draw_line(Vector2(wx, ey), Vector2(wx + 9.0, ey), web_c, 1.0)
		canvas.draw_line(Vector2(wx, ey), Vector2(wx, ey + 9.0), web_c, 1.0)
		canvas.draw_line(Vector2(wx, ey), Vector2(wx + 7.0, ey + 7.0), web_c, 1.0)
		canvas.draw_line(Vector2(wx + 5.0, ey + 1.0), Vector2(wx + 1.0, ey + 5.0), web_c, 1.0)
		# Floating swaying Teru-ghost or Pumpkin lantern under right eave
		var gx := fr.end.x - 10.0 + sway * 0.7
		var bob := sin(t * 2.8 + float(fi) * 1.4) * 1.8
		if fi % 2 == 0:
			# Glowing mini white sheet-ghost!
			_soft_halo(canvas, Vector2(gx, ey + 6.0 + bob), 6.5, Color("c4a8ff"), 0.22 + 0.40 * night_air)
			canvas.draw_rect(Rect2(roundf(gx - 2.5), roundf(ey + 3.0 + bob), 5.0, 5.5), Color(0.94, 0.92, 0.98, 0.90))
			canvas.draw_rect(Rect2(roundf(gx - 1.5), roundf(ey + 4.5 + bob), 1.0, 1.0), INK)
			canvas.draw_rect(Rect2(roundf(gx + 0.5), roundf(ey + 4.5 + bob), 1.0, 1.0), INK)
		else:
			_draw_chochin(canvas, Vector2(gx, ey + 2.0), Color("e87222"), Color("ff942e"), 0.34 + 0.52 * night_air, 0.85)
	# Tattered purple-orange gothic bunting valance on HQ eave
	var vx0 := cr.position.x + 8.0
	var vw := cr.size.x - 16.0
	for vi in range(7):
		var vx := vx0 + float(vi) * (vw / 7.0)
		var vc := Color("593280") if vi % 2 == 0 else Color("d96b1f")
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(vx, float(camp.eave_y)), Vector2(vx + vw / 7.0, float(camp.eave_y)), Vector2(vx + vw / 14.0, float(camp.eave_y) + 5.0)
		]), _tint(vc, ctx))

	# 6c. Varied Multi-Zone Jack-o'-Lantern Clusters (big, small & stacked!) + Tattered purple-orange lamp bunting!
	_draw_jack_o_lantern(canvas, Vector2(cr.position.x - 10.0, gy), ctx, 1.30, 0.3)
	_draw_jack_o_lantern(canvas, Vector2(cr.position.x - 10.0, gy - 7.0), ctx, 0.86, 1.4)
	_draw_jack_o_lantern(canvas, Vector2(cr.end.x + 12.0, gy), ctx, 1.25, 2.2)
	_draw_jack_o_lantern(canvas, Vector2(cr.end.x + 20.0, gy), ctx, 0.90, 3.1)
	for li in range(ctx.lamps.size()):
		var lp: Vector2 = ctx.lamps[li]
		_draw_jack_o_lantern(canvas, Vector2(lp.x + 7.0, gy), ctx, 0.95 if li % 2 == 0 else 1.15, float(li) * 1.9)
	for sp: Dictionary in _lamp_spans(ctx):
		var a: Vector2 = sp.a
		var b: Vector2 = sp.b
		canvas.draw_line(a, b, Color(0.24, 0.14, 0.32, 0.65), 1.0)
		var n := clampi(int((b.x - a.x) / 28.0), 4, 8)
		for bi in range(n):
			var u := (float(bi) + 0.5) / float(n)
			var pt := a.lerp(b, u) + Vector2(0.0, sin(u * PI) * 5.0)
			var bc := Color("7840a8") if bi % 2 == 0 else Color("eb7d26")
			canvas.draw_colored_polygon(PackedVector2Array([
				pt + Vector2(-4.0, 0.0), pt + Vector2(4.0, 0.0), pt + Vector2(sway * 0.4, 5.5)
			]), _tint(bc, ctx))

	# 6d. Bubbling Witch's Cauldron (女巫坩埚) & Leaning Broom between Forge & HQ
	var cx := roundf(clampf((forge.rect.end.x + cr.position.x) * 0.5, 28.0, s.x - 28.0))
	_soft_halo(canvas, Vector2(cx, gy - 7.0), 13.0, Color("6cf278"), 0.38 + 0.48 * night_air)
	canvas.draw_rect(Rect2(cx - 5.5, gy - 7.5, 11.0, 7.0), INK)
	canvas.draw_rect(Rect2(cx - 4.5, gy - 6.5, 9.0, 5.0), Color("2c2733"))
	canvas.draw_rect(Rect2(cx - 4.0, gy - 7.5, 8.0, 1.8), Color("6cf278"))
	# Rising green & violet magic bubbles
	for bi in range(4):
		var bcyc := fposmod(t * (0.55 + float(bi) * 0.14) + float(bi) * 0.25, 1.0)
		var bx := cx + sin(t * 2.6 + float(bi) * 2.0) * 4.5
		var by := gy - 9.0 - bcyc * 18.0
		var bc := Color("7dff88") if bi % 2 == 0 else Color("c082ff")
		canvas.draw_rect(Rect2(roundf(bx), roundf(by), 2.0, 2.0), Color(bc.r, bc.g, bc.b, (1.0 - bcyc) * 0.90))
	# Leaning witch broom beside cauldron
	canvas.draw_line(Vector2(cx + 8.0, gy), Vector2(cx + 12.0, gy - 14.0), _tint(Color("6e4729"), ctx), 1.4)
	canvas.draw_rect(Rect2(cx + 6.5, gy - 4.0, 3.5, 4.0), _tint(Color("c9a252"), ctx))

	# 6e. Crooked Dead Tree & Perched Crow near PvP
	var px := roundf(clampf(pvp.rect.end.x + 6.0, 20.0, s.x - 16.0))
	canvas.draw_line(Vector2(px, gy), Vector2(px - 2.0, gy - 17.0), INK, 2.0)
	canvas.draw_line(Vector2(px - 2.0, gy - 12.0), Vector2(px - 7.0, gy - 16.0), INK, 1.2)
	canvas.draw_line(Vector2(px - 2.0, gy - 14.0), Vector2(px + 4.0, gy - 18.0), INK, 1.2)

	# 6f. Flapping Silhouette Bats gliding across the sky + Drifting Violet & Amber Ghost Wisps!
	for bi in range(7):
		var bcyc := fposmod(t * (0.075 + float(bi % 3) * 0.02) + float(bi) * 0.17, 1.0)
		var bx := lerpf(-10.0, s.x + 10.0, bcyc)
		var by := clampf(SKY_SAFE_TOP + 10.0 + float(bi % 3) * 11.0 + sin(t * 4.0 + float(bi) * 2.0) * 4.0, SKY_SAFE_TOP + 5.0, s.y * 0.52)
		var flap := 2.0 if sin(t * 11.0 + float(bi) * 2.5) > 0.0 else -1.5
		canvas.draw_line(Vector2(bx - 3.5, by - flap), Vector2(bx, by), Color(0.10, 0.07, 0.14, 0.85), 1.4)
		canvas.draw_line(Vector2(bx, by), Vector2(bx + 3.5, by - flap), Color(0.10, 0.07, 0.14, 0.85), 1.4)
	if night_air > 0.12:
		for wi in range(10):
			var wx := s.x * (0.06 + float(wi) * 0.095) + sin(t * 0.9 + float(wi) * 2.1) * 14.0
			var wy := clampf(s.y * (0.42 + 0.18 * cos(t * 1.3 + float(wi) * 1.7)), SKY_SAFE_TOP + 8.0, gy - 8.0)
			var wcol := Color("b484ff") if wi % 2 == 0 else Color("ffaa42")
			_soft_halo(canvas, Vector2(wx, wy), 7.5, wcol, night_air * 0.48)
			canvas.draw_rect(Rect2(roundf(wx), roundf(wy), 2.0, 2.0), Color(wcol.r, wcol.g, wcol.b, night_air * 0.94))


# ---------------------------------------------------------------------------
# 7. 圣诞 (christmas): Twin Pine Trees, Snowman, Evergreen Holly Garlands, Stockings, Sleigh & Star Snow
# ---------------------------------------------------------------------------
static func _draw_christmas(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var roster := _fac(ctx, "roster")
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var _pvp := _fac(ctx, "pvp")
	var cr: Rect2 = camp.rect
	var gy := roundf(float(camp.ground_y))

	# 7a. Dual Christmas Trees: Grand Pine beside HQ + Cozy Snow-Pine near Achievements/PvP
	_draw_christmas_tree(canvas, Vector2(clampf(cr.position.x - 14.0, 22.0, s.x - 22.0), gy), ctx, true)
	_draw_christmas_tree(canvas, Vector2(clampf(ach.rect.end.x + 14.0, 22.0, s.x - 22.0), float(ach.ground_y)), ctx, false)

	# 7b. Charming Pixel Snowman with Red Scarf & Bucket Hat in the open Roster-Forge gap!
	var forge := _fac(ctx, "forge")
	var smx := roundf(clampf((roster.rect.end.x + forge.rect.position.x) * 0.5 + 8.0, 22.0, s.x - 22.0))
	var smy := roundf(float(roster.ground_y))
	var snow_c := _tint(Color("f4f8fc"), ctx)
	var snow_s := _tint(Color("cfdce8"), ctx)
	canvas.draw_rect(Rect2(smx - 5.0, smy - 7.5, 10.0, 7.5), INK)
	canvas.draw_rect(Rect2(smx - 4.0, smy - 6.5, 8.0, 5.5), snow_c)
	canvas.draw_rect(Rect2(smx - 4.0, smy - 2.5, 8.0, 1.8), snow_s)
	canvas.draw_rect(Rect2(smx - 3.5, smy - 12.5, 7.0, 5.0), INK)
	canvas.draw_rect(Rect2(smx - 2.5, smy - 11.5, 5.0, 3.5), snow_c)
	# Red scarf + carrot nose + tiny top hat
	canvas.draw_rect(Rect2(smx - 3.0, smy - 7.5, 6.0, 1.8), _tint(Color("d9382e"), ctx))
	canvas.draw_rect(Rect2(smx + 1.8, smy - 6.0, 1.8, 3.0), _tint(Color("d9382e"), ctx))
	canvas.draw_rect(Rect2(smx + 1.8, smy - 9.8, 2.5, 1.2), Color("eb7d26"))
	canvas.draw_rect(Rect2(smx - 3.0, smy - 15.5, 6.0, 3.0), _tint(Color("3b4454"), ctx))
	# Warm evergreen-and-fairy-light swag strung cleanly between streetlamp heads!
	for sp: Dictionary in _lamp_spans(ctx):
		var a: Vector2 = sp.a
		var b: Vector2 = sp.b
		var segs := 6
		for si in range(segs):
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var p0 := a.lerp(b, u0) + Vector2(0.0, sin(u0 * PI) * 6.0)
			var p1 := a.lerp(b, u1) + Vector2(0.0, sin(u1 * PI) * 6.0)
			canvas.draw_line(p0, p1, _tint(Color("225236"), ctx), 2.4)
			if si > 0:
				var bc: Color = [Color("ff5c4d"), Color("ffe078"), Color("6ae08c")][si % 3]
				_soft_halo(canvas, p0 + Vector2(0.0, 1.5), 5.5, bc, 0.25 + 0.48 * night_air)
				canvas.draw_rect(Rect2(roundf(p0.x - 1.0), roundf(p0.y + 0.5), 2.0, 2.0), bc)

	# 7c. Lush Evergreen Holly Swags (松枝花环) across ALL 5 building eaves + Hanging Red Stockings!
	var holly_d := _tint(Color("225236"), ctx)
	var holly_h := _tint(Color("3c7a52"), ctx)
	for fi in range(_all_fac_keys().size()):
		var f := _fac(ctx, _all_fac_keys()[fi])
		var fr: Rect2 = f.rect
		var ey := roundf(float(f.eave_y))
		var segs := 6
		for si in range(segs):
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var p0 := Vector2(lerpf(fr.position.x + 6.0, fr.end.x - 6.0, u0), ey + sin(u0 * PI) * 4.0)
			var p1 := Vector2(lerpf(fr.position.x + 6.0, fr.end.x - 6.0, u1), ey + sin(u1 * PI) * 4.0)
			canvas.draw_line(p0, p1, holly_d, 3.2)
			canvas.draw_line(p0, p1, holly_h, 1.6)
			if si % 2 == 1:
				# Red holly bow + twinkling warm golden micro-star
				canvas.draw_rect(Rect2(roundf(p0.x - 1.5), roundf(p0.y - 1.0), 3.0, 2.0), Color("d94032"))
				var twk := 0.65 + 0.35 * sin(t * 4.0 + float(si + fi * 2))
				_soft_halo(canvas, p0 + Vector2(0.0, 1.5), 5.0, Color("ffe27a"), (0.28 + 0.45 * night_air) * twk)
				canvas.draw_rect(Rect2(roundf(p0.x - 0.5), roundf(p0.y + 1.0), 1.5, 1.5), Color("fff4b8"))
		# Hanging stockings on Roster & HQ eaves
		if fi == 0 or fi == 2:
			for stx: float in [fr.position.x + 12.0, fr.end.x - 14.0]:
				canvas.draw_rect(Rect2(roundf(stx), ey + 2.0, 3.0, 1.2), snow_c)
				canvas.draw_rect(Rect2(roundf(stx), ey + 3.2, 3.0, 3.2), _tint(Color("cc3329"), ctx))
				canvas.draw_rect(Rect2(roundf(stx + 1.5), ey + 5.2, 2.5, 1.5), _tint(Color("cc3329"), ctx))

	# 7d. Wreaths on plaques + Glowing Star Lanterns hanging from streetlamps
	for pa: Vector2 in ctx.plaques:
		canvas.draw_rect(Rect2(roundf(pa.x - 3.0), roundf(pa.y - 3.0), 6.0, 6.0), holly_d)
		canvas.draw_rect(Rect2(roundf(pa.x - 1.5), roundf(pa.y - 1.5), 3.0, 3.0), Color(0.12, 0.08, 0.06, 0.48))
		canvas.draw_rect(Rect2(roundf(pa.x - 1.0), roundf(pa.y - 3.0), 2.0, 1.5), Color("e04234"))
	for lp: Vector2 in ctx.lamps:
		_soft_halo(canvas, lp + Vector2(0.0, 6.0), 9.0, Color("ffe68a"), 0.30 + 0.52 * night_air)
		canvas.draw_rect(Rect2(roundf(lp.x - 1.0), roundf(lp.y + 3.5), 2.0, 5.0), Color("fff6c4"))
		canvas.draw_rect(Rect2(roundf(lp.x - 2.5), roundf(lp.y + 5.0), 5.0, 2.0), Color("f5cc58"))

	# 7e. Distant Magical Night Sleigh Silhouette gliding across upper sky (y = 40..48) + Glittering Starlight Snow!
	if night_air > 0.25:
		var sl_u := fposmod(t * 0.032 + 0.28, 1.0) if ctx.motion else 0.72
		var sl_x := lerpf(s.x * 0.08, s.x * 0.92, sl_u)
		var sl_y := SKY_SAFE_TOP + 12.0 + sin(sl_u * PI * 2.0) * 3.0
		var sa := smoothstep(0.25, 0.65, night_air) * sin(sl_u * PI)
		if sa > 0.06:
			_soft_halo(canvas, Vector2(sl_x, sl_y), 12.0, Color("ffe8a6"), sa * 0.24)
			# Sleigh + reindeer silhouette + golden stardust trail
			canvas.draw_rect(Rect2(roundf(sl_x - 7.0), roundf(sl_y), 6.0, 2.5), Color(0.12, 0.10, 0.16, sa * 0.85))
			canvas.draw_rect(Rect2(roundf(sl_x + 2.0), roundf(sl_y - 1.0), 3.0, 2.0), Color(0.12, 0.10, 0.16, sa * 0.85))
			canvas.draw_rect(Rect2(roundf(sl_x + 7.0), roundf(sl_y - 1.5), 3.0, 2.0), Color(0.12, 0.10, 0.16, sa * 0.85))
			canvas.draw_rect(Rect2(roundf(sl_x + 9.5), roundf(sl_y - 1.0), 1.2, 1.2), Color(1.0, 0.35, 0.30, sa))
			for ti in range(5):
				canvas.draw_rect(Rect2(roundf(sl_x - 11.0 - float(ti) * 4.5), roundf(sl_y + sin(float(ti) + t * 5.0) * 1.5), 1.5, 1.5), Color(1.0, 0.92, 0.62, sa * (1.0 - float(ti) * 0.18)))
	# Gentle glittering holiday snow & golden stardust
	for si in range(24):
		var cyc := fposmod(t * (0.09 + float(si % 4) * 0.02) + float(si) * 0.13, 1.0)
		var sx := fposmod(float(si) * 67.0 + sin(t * 1.5 + float(si)) * 10.0, s.x)
		var sy := lerpf(SKY_SAFE_TOP + 2.0, gy + 2.0, cyc)
		var col := Color("fff5c8") if si % 4 == 0 else Color("f2f8ff")
		canvas.draw_rect(Rect2(roundf(sx), roundf(sy), 2.0 if si % 3 == 0 else 1.5, 2.0 if si % 3 == 0 else 1.5), Color(col.r, col.g, col.b, sin(cyc * PI) * 0.82))


# ---------------------------------------------------------------------------
# 8. 除夜 (new_years_eve): Temple Bell with Golden Ripple Rings, 3 Watch-Night Braziers, Brocade Drapes & Finale Fireworks
# ---------------------------------------------------------------------------
static func _draw_new_years_eve(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var roster := _fac(ctx, "roster")
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var pvp := _fac(ctx, "pvp")
	var cr: Rect2 = camp.rect
	var gy := roundf(float(camp.ground_y))

	# 8a. Grand Midnight Gold & Crimson Fireworks!
	_draw_rich_fireworks(canvas, ctx, [Color("ffd95e"), Color("ff5c42"), Color("fff2c4"), Color("ff9e42")], 7, 6)

	# 8b. Joya-no-Kane Temple Bell Belfry (除夜梵钟) beside Achievements with pulsing golden acoustic rings!
	var bell_x := roundf(clampf(ach.rect.position.x - 14.0, 24.0, s.x - 24.0))
	var bell_y := roundf(float(ach.ground_y))
	var wood := _tint(Color("523421"), ctx)
	# Belfry timber posts & pitched roof
	canvas.draw_rect(Rect2(bell_x - 8.0, bell_y - 20.0, 2.0, 20.0), wood)
	canvas.draw_rect(Rect2(bell_x + 6.0, bell_y - 20.0, 2.0, 20.0), wood)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(bell_x - 11.0, bell_y - 19.0), Vector2(bell_x, bell_y - 25.0), Vector2(bell_x + 11.0, bell_y - 19.0)
	]), _tint(Color("3c3430"), ctx))
	# Hanging bronze temple bell
	var b_sway := sin(t * 2.2) * 0.9 if ctx.motion else 0.0
	canvas.draw_rect(Rect2(roundf(bell_x - 3.5 + b_sway), bell_y - 16.0, 7.0, 9.0), INK)
	canvas.draw_rect(Rect2(roundf(bell_x - 2.5 + b_sway), bell_y - 15.0, 5.0, 7.5), _tint(Color("4c6b5e"), ctx))
	canvas.draw_rect(Rect2(roundf(bell_x - 2.5 + b_sway), bell_y - 11.0, 5.0, 1.2), _tint(GOLD, ctx))
	# Expanding golden soundwave ripples (除夜钟声余韵)
	var bell_c := Vector2(bell_x, bell_y - 11.5)
	for ri in range(2):
		var rcyc := fposmod(t * 0.32 + float(ri) * 0.5, 1.0) if ctx.motion else (0.35 + float(ri) * 0.35)
		var rad := 6.0 + rcyc * 28.0
		var ra := (1.0 - rcyc) * (0.36 + 0.32 * night_air)
		canvas.draw_arc(bell_c, rad, 0.0, TAU, 24, Color(1.0, 0.86, 0.44, ra), 1.4)

	# 8c. Three Watch-Night Iron Braziers (守岁火盆) across Left, Center & Right!
	_draw_brazier(canvas, Vector2(clampf(roster.rect.end.x + 10.0, 20.0, s.x - 20.0), float(roster.ground_y)), ctx, 0.95, 0.2)
	_draw_brazier(canvas, Vector2(clampf(cr.position.x - 12.0, 20.0, s.x - 20.0), gy), ctx, 1.20, 1.7)
	_draw_brazier(canvas, Vector2(clampf(pvp.rect.position.x - 10.0, 20.0, s.x - 20.0), float(pvp.ground_y)), ctx, 0.95, 3.1)

	# 8d. Crimson-and-Gold Brocade Valance Drapes (贺正金红幕) & Tall Floor Lanterns (角行灯) across ALL 5 buildings!
	for fk: String in _all_fac_keys():
		var f := _fac(ctx, fk)
		var fr: Rect2 = f.rect
		var ey := roundf(float(f.eave_y))
		canvas.draw_rect(Rect2(fr.position.x + 6.0, ey, fr.size.x - 12.0, 3.0), _tint(VERMILION, ctx))
		canvas.draw_rect(Rect2(fr.position.x + 6.0, ey + 3.0, fr.size.x - 12.0, 1.2), _tint(GOLD_HI, ctx))
		# Warm square wooden standing lantern beside right doorway
		var ax := roundf(fr.end.x - 5.0)
		var ay := roundf(float(f.ground_y))
		_soft_halo(canvas, Vector2(ax, ay - 6.0), 8.5, Color("ffd26b"), 0.34 + 0.54 * night_air)
		canvas.draw_rect(Rect2(ax - 2.5, ay - 10.0, 5.0, 10.0), INK)
		canvas.draw_rect(Rect2(ax - 1.5, ay - 8.5, 3.0, 6.0), Color("ffe496"))


# ---------------------------------------------------------------------------
# 9. 集市 (caravan_market): 3 Distinct Merchant Canopies/Wagon, Crisp Triangle Pennants & Silk Rugs
# ---------------------------------------------------------------------------
static func _draw_caravan_market(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var _t: float = ctx.t
	var sway: float = ctx.sway
	var roster := _fac(ctx, "roster")
	var forge := _fac(ctx, "forge")
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var pvp := _fac(ctx, "pvp")

	# 9a. Full-width Crisp Triangular Festival Pennants (万国三角旗 — true triangles, NOT bulbs!)
	var p_cols: Array[Color] = [Color("d95b43"), Color("e8b954"), Color("3c6e96"), Color("4f8c5c"), Color("f2e8d5")]
	for sp: Dictionary in _lamp_spans(ctx):
		var a: Vector2 = sp.a
		var b: Vector2 = sp.b
		canvas.draw_line(a, b, Color(0.26, 0.20, 0.14, 0.65), 1.0)
		var n := clampi(int((b.x - a.x) / 15.0), 6, 14)
		for pi in range(n):
			var u := (float(pi) + 0.5) / float(n)
			var pt := a.lerp(b, u) + Vector2(0.0, sin(u * PI) * 4.5)
			var c: Color = _tint(p_cols[pi % p_cols.size()], ctx)
			canvas.draw_colored_polygon(PackedVector2Array([
				pt + Vector2(-4.5, 0.0), pt + Vector2(4.5, 0.0), pt + Vector2(sway * 0.45, 6.0)
			]), c)

	# 9b. Stall 1 (Left — Indigo-Ochre Silk Canopy 锦缎布棚 between Roster & Forge)
	var m1x := roundf(clampf((roster.rect.end.x + forge.rect.position.x) * 0.5 - 12.0, 20.0, s.x - 42.0))
	var m1y := roundf(float(roster.ground_y))
	_draw_yatai_frame(canvas, m1x, m1y, 24.0, Color("385e82"), Color("f2e6cf"), ctx)
	# Draped colorful silk bolts hanging on counter
	for bi in range(4):
		var bc: Color = p_cols[bi]
		canvas.draw_rect(Rect2(m1x + 3.0 + float(bi) * 4.8, m1y - 8.5, 3.5, 4.5), _tint(bc, ctx))

	# 9c. Stall 2 (Center — Spice & Pottery Bazaar 香料陶器摊 beside HQ + woven road rug)
	var m2x := roundf(clampf(camp.rect.position.x - 26.0, 18.0, s.x - 44.0))
	var m2y := roundf(float(camp.ground_y))
	_draw_yatai_frame(canvas, m2x, m2y, 24.0, Color("c45436"), Color("f0cf7d"), ctx)
	# Stacked terracotta amphorae & crates beside stall
	canvas.draw_rect(Rect2(m2x + 25.0, m2y - 6.0, 5.5, 6.0), INK)
	canvas.draw_rect(Rect2(m2x + 26.0, m2y - 5.0, 3.5, 4.0), _tint(Color("b87f44"), ctx))
	canvas.draw_rect(Rect2(m2x - 5.0, m2y - 5.0, 4.0, 5.0), _tint(Color("c96f44"), ctx))
	canvas.draw_rect(Rect2(m2x - 4.0, m2y - 6.5, 2.0, 1.5), _tint(Color("e69462"), ctx))

	# 9d. Stall 3 (Right — Covered Caravan Supply Wagon 行商货车 between Achievements & PvP)
	var wx := roundf(clampf((ach.rect.end.x + pvp.rect.position.x) * 0.5 - 14.0, 24.0, s.x - 44.0))
	var wy := roundf(float(ach.ground_y))
	# Arched canvas wagon cover + wooden bed + twin spoked wheels
	canvas.draw_rect(Rect2(wx + 2.0, wy - 15.0, 22.0, 9.0), INK)
	canvas.draw_rect(Rect2(wx + 3.0, wy - 14.0, 20.0, 7.5), _tint(Color("e8dcc4"), ctx))
	canvas.draw_rect(Rect2(wx + 3.0, wy - 14.0, 20.0, 2.0), _tint(Color("c45436"), ctx))
	canvas.draw_rect(Rect2(wx, wy - 7.0, 26.0, 4.0), _tint(Color("7d5332"), ctx))
	for wheel_x: float in [wx + 6.0, wx + 20.0]:
		canvas.draw_circle(Vector2(wheel_x, wy - 2.5), 3.2, INK)
		canvas.draw_circle(Vector2(wheel_x, wy - 2.5), 1.8, _tint(Color("b88b52"), ctx))

	# 9e. Tall swaying guild pennants on HQ & PvP roofs
	for f: Dictionary in [camp, pvp]:
		var fr: Rect2 = f.rect
		var px := roundf(fr.end.x - 6.0)
		var py := roundf(maxf(SKY_SAFE_TOP + 6.0, float(f.eave_y) - 10.0))
		canvas.draw_line(Vector2(px, py + 12.0), Vector2(px, py), _tint(Color("5c3d24"), ctx), 1.5)
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(px, py), Vector2(px + 10.0 + sway, py + 2.0), Vector2(px, py + 5.0)
		]), _tint(Color("e8b954"), ctx))


# ---------------------------------------------------------------------------
# 10. 天灯 (lantern_night): 3-Depth Sky Lantern Sea, Launch Tables & Roadside Ground Luminaries
# ---------------------------------------------------------------------------
static func _draw_lantern_night(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var wind: float = ctx.wind
	var night_air: float = ctx.night_air
	var camp := _fac(ctx, "camp")
	var roster := _fac(ctx, "roster")
	var ach := _fac(ctx, "achievements")
	var gy := roundf(float(camp.ground_y))

	# 10a. Warm amber atmospheric sky wash from hundreds of rising lanterns
	var vis := smoothstep(0.10, 0.52, float(ctx.daylight.x)) if float(ctx.daylight.x) >= 0.10 else 0.48
	canvas.draw_rect(Rect2(0.0, SKY_SAFE_TOP, s.x, gy - SKY_SAFE_TOP), Color(1.0, 0.72, 0.30, vis * 0.055))

	# 10b. Far depth layer: 16 distant tiny glowing lantern specks across the horizon
	for fi in range(16):
		var cyc := fposmod(t * (0.025 + float(fi % 4) * 0.008) + float(fi) * 0.073, 1.0)
		var lx := fposmod(s.x * (0.04 + float(fi) * 0.062) + wind * cyc * 18.0 + sin(t * 0.5 + float(fi)) * 5.0, s.x)
		var ly := lerpf(gy - 18.0, SKY_SAFE_TOP + 4.0, cyc)
		var la := sin(cyc * PI) * vis * 0.65
		if la > 0.04:
			canvas.draw_circle(Vector2(lx, ly), 3.5, Color(1.0, 0.72, 0.30, la * 0.22))
			canvas.draw_rect(Rect2(roundf(lx), roundf(ly), 1.5, 2.0), Color(1.0, 0.86, 0.54, la))

	# 10c. Mid depth layer: 12 crisp rising pixel sky lanterns
	for mi in range(12):
		var cyc := fposmod(t * (0.042 + float(mi % 3) * 0.012) + float(mi) * 0.097, 1.0)
		var lx := s.x * (0.06 + float(mi) * 0.082) + sin(t * 0.75 + float(mi) * 1.9) * 10.0 + wind * cyc * 26.0
		var ly := lerpf(gy - 12.0, SKY_SAFE_TOP + 5.0, cyc)
		var la := sin(cyc * PI) * vis
		if la > 0.05:
			_soft_halo(canvas, Vector2(lx, ly), 8.5, Color("ffa638"), la * 0.48)
			canvas.draw_rect(Rect2(roundf(lx - 2.0), roundf(ly - 2.5), 4.0, 5.0), Color(0.98, 0.64, 0.24, la))
			canvas.draw_rect(Rect2(roundf(lx - 1.0), roundf(ly - 1.0), 2.0, 2.5), Color(1.0, 0.94, 0.74, la))

	# 10d. Foreground Hero Sky Lanterns (6 larger ribbed lanterns lifting right above camp!)
	for hi in range(6):
		var cyc := fposmod(t * (0.055 + float(hi % 2) * 0.014) + float(hi) * 0.165, 1.0)
		var lx := s.x * (0.12 + float(hi) * 0.15) + sin(t * 0.9 + float(hi) * 2.3) * 12.0 + wind * cyc * 30.0
		var ly := lerpf(gy - 8.0, SKY_SAFE_TOP + 8.0, cyc)
		var la := sin(cyc * PI) * vis
		if la > 0.06:
			_soft_halo(canvas, Vector2(lx, ly), 13.0, Color("ff9e32"), la * 0.56)
			canvas.draw_rect(Rect2(roundf(lx - 3.0), roundf(ly - 4.0), 6.0, 7.5), Color(0.96, 0.58, 0.20, la))
			canvas.draw_rect(Rect2(roundf(lx - 2.0), roundf(ly - 2.5), 4.0, 4.5), Color(1.0, 0.86, 0.48, la))
			canvas.draw_rect(Rect2(roundf(lx - 1.0), roundf(ly + 0.5), 2.0, 2.0), Color(1.0, 0.98, 0.86, la))

	# 10e. Lantern Launch Tables (天灯放飞台) at Roster, HQ & Achievements + Full-length Ground Luminaries (和纸地灯)
	for f: Dictionary in [roster, camp, ach]:
		var fr: Rect2 = f.rect
		var tx := roundf(clampf(fr.position.x - 14.0, 18.0, s.x - 28.0))
		var ty := roundf(float(f.ground_y))
		canvas.draw_rect(Rect2(tx - 6.0, ty - 4.0, 12.0, 4.0), INK)
		canvas.draw_rect(Rect2(tx - 5.0, ty - 3.0, 10.0, 2.0), _tint(Color("7d5232"), ctx))
		# Lantern being warmed before release
		_soft_halo(canvas, Vector2(tx, ty - 7.0), 10.0, Color("ffaa3b"), 0.40 + 0.50 * night_air)
		canvas.draw_rect(Rect2(tx - 2.5, ty - 10.5, 5.0, 6.0), Color("f59a38"))
		canvas.draw_rect(Rect2(tx - 1.5, ty - 8.5, 3.0, 3.0), Color("fff2b8"))
	# Warm ground luminaries lining the stone path
	var gx := 28.0
	while gx < s.x - 24.0:
		_soft_halo(canvas, Vector2(gx, gy - 2.5), 7.0, Color("ffb84d"), 0.25 + 0.45 * night_air)
		canvas.draw_rect(Rect2(roundf(gx - 2.0), gy - 4.5, 4.0, 4.5), INK)
		canvas.draw_rect(Rect2(roundf(gx - 1.2), gy - 3.8, 2.4, 3.0), Color("ffe088"))
		gx += 72.0


# ---------------------------------------------------------------------------
# 11. 丰宴 (bonfire_feast): Central Roaring Cauldron Bonfire, Banquet Table, Grill, Kegs & Torches
# ---------------------------------------------------------------------------
static func _draw_bonfire_feast(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var roster := _fac(ctx, "roster")
	var forge := _fac(ctx, "forge")
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var cr: Rect2 = camp.rect
	var gy := roundf(float(camp.ground_y))

	# 11a. Centerpiece: Roaring Feast Bonfire + Iron Tripod Stew Cauldron (大篝火吊锅) beside HQ!
	var fx := roundf(clampf(cr.position.x - 16.0, 24.0, s.x - 32.0))
	_soft_halo(canvas, Vector2(fx, gy - 7.0), 26.0, Color("ff8828"), 0.56 + 0.48 * night_air)
	# Crossed logs
	canvas.draw_rect(Rect2(fx - 7.0, gy - 3.5, 14.0, 3.5), _tint(Color("5c3a22"), ctx))
	# Tripod poles + hanging iron pot
	canvas.draw_line(Vector2(fx - 8.0, gy), Vector2(fx, gy - 18.0), _tint(Color("452c1b"), ctx), 1.5)
	canvas.draw_line(Vector2(fx + 8.0, gy), Vector2(fx, gy - 18.0), _tint(Color("452c1b"), ctx), 1.5)
	canvas.draw_rect(Rect2(fx - 4.5, gy - 11.5, 9.0, 5.5), INK)
	canvas.draw_rect(Rect2(fx - 3.5, gy - 10.5, 7.0, 3.5), Color("3c3638"))
	# Crackling layered flames beneath cauldron
	var fl := sin(t * 9.5) * 1.2
	canvas.draw_rect(Rect2(fx - 4.5, gy - 7.0 - fl * 0.5, 9.0, 4.5), Color("ff6e20"))
	canvas.draw_rect(Rect2(fx - 2.5, gy - 8.0 - fl, 5.0, 4.0), Color("ffe278"))
	# Savory rising steam clouds from stew pot
	for si in range(4):
		var scyc := fposmod(t * 0.42 + float(si) * 0.25, 1.0)
		var sx := fx + sin(t * 2.2 + float(si) * 1.8) * 3.5
		var sy := gy - 13.0 - scyc * 18.0
		canvas.draw_rect(Rect2(roundf(sx - 1.5), roundf(sy), 3.0, 2.5), Color(0.98, 0.95, 0.88, (1.0 - scyc) * 0.52))

	# 11b. Long Wooden Banquet Table (丰宴长桌) between Roster & Forge
	var tx := roundf(clampf((roster.rect.end.x + forge.rect.position.x) * 0.5 - 14.0, 22.0, s.x - 42.0))
	var ty := roundf(float(roster.ground_y))
	canvas.draw_rect(Rect2(tx, ty - 6.0, 26.0, 6.0), INK)
	canvas.draw_rect(Rect2(tx + 1.0, ty - 5.5, 24.0, 2.5), _tint(Color("b84434"), ctx)) # Crimson runner
	canvas.draw_rect(Rect2(tx + 2.0, ty - 3.0, 2.0, 3.0), _tint(Color("6e492b"), ctx))
	canvas.draw_rect(Rect2(tx + 22.0, ty - 3.0, 2.0, 3.0), _tint(Color("6e492b"), ctx))
	# Platters, roast & sake pitchers on table!
	canvas.draw_rect(Rect2(tx + 4.0, ty - 7.5, 5.0, 2.0), _tint(Color("f5ebd6"), ctx))
	canvas.draw_rect(Rect2(tx + 5.0, ty - 8.5, 3.0, 1.5), _tint(Color("c96234"), ctx))
	canvas.draw_rect(Rect2(tx + 12.0, ty - 8.0, 2.5, 2.5), _tint(Color("e8d8b8"), ctx))
	canvas.draw_rect(Rect2(tx + 17.0, ty - 7.5, 5.0, 2.0), _tint(Color("f5ebd6"), ctx))
	canvas.draw_rect(Rect2(tx + 18.0, ty - 8.5, 3.0, 1.5), _tint(Color("e8b24c"), ctx))

	# 11c. Charcoal Skewer Grill & Stacked Oak Ale Kegs beside Achievements
	var gx := roundf(clampf(ach.rect.position.x - 16.0, 20.0, s.x - 36.0))
	var gy2 := roundf(float(ach.ground_y))
	_draw_brazier(canvas, Vector2(gx, gy2), ctx, 0.90, 2.4)
	# Stacked ale kegs
	for ki in range(2):
		var kx := gx + 9.0 + float(ki) * 6.0
		canvas.draw_rect(Rect2(kx, gy2 - 6.5, 5.5, 6.5), INK)
		canvas.draw_rect(Rect2(kx + 1.0, gy2 - 5.5, 3.5, 4.5), _tint(Color("8a5a32"), ctx))
		canvas.draw_rect(Rect2(kx + 1.0, gy2 - 4.0, 3.5, 1.0), Color("4c4846"))

	# 11d. Flaming Festival Torches (篝火火把) beside every streetlamp + abundant warm drifting embers!
	for li in range(ctx.lamps.size()):
		var lp: Vector2 = ctx.lamps[li]
		var flx := roundf(lp.x - 7.0)
		canvas.draw_rect(Rect2(flx - 0.5, gy - 14.0, 1.5, 14.0), _tint(Color("5c3a22"), ctx))
		var pulse := 0.8 + 0.2 * sin(t * 7.5 + float(li) * 1.7)
		_soft_halo(canvas, Vector2(flx, gy - 15.5), 10.0, Color("ff8c30"), (0.42 + 0.50 * night_air) * pulse)
		canvas.draw_rect(Rect2(flx - 1.5, gy - 16.5, 3.0, 3.0), Color("ff7a24"))
		canvas.draw_rect(Rect2(flx - 0.8, gy - 17.5, 1.6, 2.0), Color("ffe47a"))
	for ei in range(20):
		var cyc := fposmod(t * (0.28 + float(ei % 4) * 0.06) + float(ei) * 0.17, 1.0)
		var ex := s.x * (0.06 + fposmod(float(ei) * 0.19, 0.88)) + sin(t * 2.4 + float(ei)) * 10.0
		var ey := lerpf(gy - 6.0, SKY_SAFE_TOP + 6.0, cyc)
		canvas.draw_rect(Rect2(roundf(ex), roundf(ey), 1.6, 1.6), Color(1.0, 0.72, 0.28, (1.0 - cyc) * 0.85))


# ---------------------------------------------------------------------------
# 12. 观象 (starlight_watch): Milky Way & Constellations, Shooting Stars, Brass Armillary & Telescope
# ---------------------------------------------------------------------------
static func _draw_starlight_watch(canvas: CanvasItem, ctx: Dictionary) -> void:
	var s: Vector2 = ctx.size
	var t: float = ctx.t
	var night_air: float = ctx.night_air
	var roster := _fac(ctx, "roster")
	var camp := _fac(ctx, "camp")
	var ach := _fac(ctx, "achievements")
	var cr: Rect2 = camp.rect
	var gy := roundf(float(camp.ground_y))

	# 12a. Seamless Sweeping Milky Way Band + Constellation Line Art + Shooting Stars (safely below SKY_SAFE_TOP)
	var vis := smoothstep(0.12, 0.56, night_air) if night_air >= 0.12 else 0.35
	_draw_milky_way_ribbon(canvas, s, t, vis)
	# Crisp 2 constellation diagrams (Dipper-like left + Cassiopeia-like right)
	var const_l: Array[Vector2] = [
		Vector2(s.x * 0.14, SKY_SAFE_TOP + 16.0), Vector2(s.x * 0.19, SKY_SAFE_TOP + 13.0),
		Vector2(s.x * 0.24, SKY_SAFE_TOP + 17.0), Vector2(s.x * 0.29, SKY_SAFE_TOP + 14.0),
		Vector2(s.x * 0.33, SKY_SAFE_TOP + 22.0),
	]
	var const_r: Array[Vector2] = [
		Vector2(s.x * 0.67, SKY_SAFE_TOP + 12.0), Vector2(s.x * 0.72, SKY_SAFE_TOP + 20.0),
		Vector2(s.x * 0.77, SKY_SAFE_TOP + 13.0), Vector2(s.x * 0.82, SKY_SAFE_TOP + 21.0),
		Vector2(s.x * 0.87, SKY_SAFE_TOP + 11.0),
	]
	for chain: Array[Vector2] in [const_l, const_r]:
		for ci in range(chain.size() - 1):
			canvas.draw_line(chain[ci], chain[ci + 1], Color(0.76, 0.88, 1.0, vis * 0.26), 1.0)
		for ci in range(chain.size()):
			var sp: Vector2 = chain[ci]
			var twk := 0.62 + 0.38 * sin(t * 2.8 + float(ci) * 1.7)
			_soft_halo(canvas, sp, 5.5, Color("a8dcff"), vis * twk * 0.42)
			canvas.draw_rect(Rect2(roundf(sp.x - 1.0), roundf(sp.y - 1.0), 2.0, 2.0), Color(0.95, 0.98, 1.0, vis * twk))
	# Periodic crisp Shooting Star streaking across sky
	for si in range(2):
		var scyc := fposmod(t * 0.22 + float(si) * 0.52, 1.0) if ctx.motion else (0.18 + float(si) * 0.45)
		if scyc < 0.26:
			var frac := scyc / 0.26
			var sx := lerpf(s.x * (0.28 + float(si) * 0.36), s.x * (0.44 + float(si) * 0.36), frac)
			var sy := lerpf(SKY_SAFE_TOP + 6.0, SKY_SAFE_TOP + 26.0, frac)
			var sa := sin(frac * PI) * vis
			canvas.draw_line(Vector2(sx, sy), Vector2(sx - 18.0, sy - 7.0), Color(0.94, 0.98, 1.0, sa * 0.85), 1.5)
			canvas.draw_rect(Rect2(roundf(sx - 1.0), roundf(sy - 1.0), 2.0, 2.0), Color(1.0, 0.98, 0.86, sa))

	# 12b. Center Observatory: Indigo Embroidered Stargazing Mat + Gleaming Brass Armillary Sphere (青铜浑天仪)
	var ox := roundf(clampf(cr.position.x - 18.0, 22.0, s.x - 32.0))
	canvas.draw_rect(Rect2(ox - 8.0, gy - 2.5, 22.0, 2.8), _tint(Color("263d66"), ctx))
	canvas.draw_rect(Rect2(ox - 7.0, gy - 2.0, 20.0, 1.0), _tint(GOLD, ctx))
	# Brass pedestal + nested rings
	canvas.draw_rect(Rect2(ox - 1.0, gy - 11.0, 2.2, 8.5), _tint(Color("cfa24a"), ctx))
	canvas.draw_arc(Vector2(ox, gy - 13.5), 5.0, 0.0, TAU, 18, _tint(GOLD_HI, ctx), 1.4)
	canvas.draw_line(Vector2(ox - 4.5, gy - 13.5), Vector2(ox + 4.5, gy - 13.5), _tint(GOLD, ctx), 1.0)
	canvas.draw_line(Vector2(ox - 3.0, gy - 17.0), Vector2(ox + 3.0, gy - 10.0), _tint(GOLD_HI, ctx), 1.0)
	_soft_halo(canvas, Vector2(ox, gy - 13.5), 9.0, Color("9ad8ff"), 0.20 + 0.35 * night_air)
	# Open star-chart scroll beside sphere
	canvas.draw_rect(Rect2(ox + 7.0, gy - 4.0, 6.0, 2.0), _tint(Color("dce8f5"), ctx))

	# 12c. Left Observatory: Tripod Brass Telescope (单筒望远镜) near Roster
	var tx := roundf(clampf(roster.rect.end.x + 12.0, 22.0, s.x - 24.0))
	var ty := roundf(float(roster.ground_y))
	canvas.draw_line(Vector2(tx - 4.0, ty), Vector2(tx, ty - 11.0), _tint(Color("5c3d24"), ctx), 1.2)
	canvas.draw_line(Vector2(tx + 4.0, ty), Vector2(tx, ty - 11.0), _tint(Color("5c3d24"), ctx), 1.2)
	canvas.draw_line(Vector2(tx - 4.0, ty - 9.0), Vector2(tx + 5.0, ty - 15.0), _tint(GOLD_HI, ctx), 2.4)

	# 12d. Right Observatory & Streetlamps: Cool Star-Blue Glass Lanterns (星光琉璃灯)
	var glow_str := 0.28 + 0.52 * night_air
	for lp: Vector2 in ctx.lamps:
		_draw_chochin(canvas, lp + Vector2(0.0, 4.0), Color("82c4f5"), Color("94d4ff"), glow_str, 0.88)
	var ax := roundf(clampf(ach.rect.position.x - 10.0, 18.0, s.x - 18.0))
	_draw_bonbori(canvas, Vector2(ax, float(ach.ground_y)), Color("94d4ff"), ctx)

	# 12e. Ethereal silver-blue & pale-gold Stardust Motes across the camp!
	for di in range(22):
		var cyc := fposmod(t * (0.07 + float(di % 3) * 0.02) + float(di) * 0.15, 1.0)
		var dx := s.x * (0.04 + fposmod(float(di) * 0.21, 0.92)) + sin(t * 1.4 + float(di)) * 8.0
		var dy := lerpf(gy - 4.0, SKY_SAFE_TOP + 6.0, cyc)
		var dc := Color("b8e2ff") if di % 2 == 0 else Color("fff2b8")
		canvas.draw_rect(Rect2(roundf(dx), roundf(dy), 1.5, 1.5), Color(dc.r, dc.g, dc.b, sin(cyc * PI) * (0.42 + 0.48 * night_air)))


# ---------------------------------------------------------------------------
# 13. Festival Atmospheric Lighting Wash & Ground Reflections (all 12 occasions)
# ---------------------------------------------------------------------------
static func draw_atmosphere_wash(canvas: CanvasItem, ctx: Dictionary, occ: String) -> void:
	var s: Vector2 = ctx.size
	var night_air: float = clampf(float(ctx.get("night_air", 0.0)), 0.0, 1.0)
	var t: float = float(ctx.get("t", 0.0))
	var motion: bool = bool(ctx.get("motion", true))
	var gy := float(_fac(ctx, "camp").get("ground_y", s.y * 0.84))
	var sky_col := Color.TRANSPARENT
	var ground_col := Color.TRANSPARENT
	var strength := 0.0
	match occ:
		"new_year":
			sky_col = Color("e8844c")
			ground_col = Color("e5543e")
			strength = 0.08 + 0.08 * night_air
		"hanami":
			sky_col = Color("f09db5")
			ground_col = Color("f5b6c9")
			strength = 0.08 + 0.07 * night_air
		"tanabata":
			sky_col = Color("5a9be8")
			ground_col = Color("64c8e8")
			strength = 0.06 + 0.11 * night_air
		"summer_matsuri":
			sky_col = Color("e8683a")
			ground_col = Color("f29a44")
			strength = 0.07 + 0.12 * night_air
		"mid_autumn":
			sky_col = Color("e6c878")
			ground_col = Color("f0d484")
			strength = 0.06 + 0.11 * night_air
		"halloween":
			sky_col = Color("7b46a8")
			ground_col = Color("f27e26")
			strength = 0.07 + 0.13 * night_air
		"christmas":
			sky_col = Color("4a87b8")
			ground_col = Color("f5cc64")
			strength = 0.06 + 0.11 * night_air
		"new_years_eve":
			sky_col = Color("c94836")
			ground_col = Color("f28b38")
			strength = 0.07 + 0.13 * night_air
		"caravan_market":
			sky_col = Color("d99a42")
			ground_col = Color("e8ad52")
			strength = 0.06 + 0.07 * night_air
		"lantern_night":
			sky_col = Color("e89e3c")
			ground_col = Color("f5b956")
			strength = 0.06 + 0.13 * night_air
		"bonfire_feast":
			sky_col = Color("d96832")
			ground_col = Color("f2923d")
			strength = 0.07 + 0.12 * night_air
		"starlight_watch":
			sky_col = Color("4e88cc")
			ground_col = Color("86c4f2")
			strength = 0.05 + 0.10 * night_air
	if strength <= 0.005:
		return

	# Soft lower-horizon atmospheric tint strictly below SKY_SAFE_TOP (zero top-bar intrusion)
	var band_top := SKY_SAFE_TOP + 6.0
	var band_h := maxf(8.0, gy - band_top)
	var steps := 5
	for i in steps:
		var frac := float(i + 1) / float(steps)
		var y0 := band_top + band_h * (float(i) / float(steps))
		var h := ceilf(band_h / float(steps)) + 0.5
		var a := strength * frac * frac * 0.72
		canvas.draw_rect(Rect2(0.0, y0, s.x, h), Color(sky_col.r, sky_col.g, sky_col.b, a))

	# Warm roadside festival bounce pools reflected along the courtyard street
	var pool_h := maxf(4.0, s.y - gy)
	var breath := (0.86 + 0.14 * sin(t * 2.8)) if motion else 0.94
	var lamps: Array = ctx.get("lamps", [])
	for idx in lamps.size():
		var lp: Vector2 = lamps[idx]
		var px := roundf(lp.x)
		var pulse := (0.85 + 0.15 * sin(t * 3.4 + float(idx) * 1.9)) if motion else 0.94
		var pool_a := (0.08 + 0.15 * night_air) * pulse
		canvas.draw_rect(Rect2(px - 26.0, gy + 1.0, 52.0, minf(pool_h, 6.0)), Color(ground_col.r, ground_col.g, ground_col.b, pool_a * 0.55))
		canvas.draw_rect(Rect2(px - 14.0, gy + 1.0, 28.0, minf(pool_h, 4.0)), Color(ground_col.r, ground_col.g, ground_col.b, pool_a))
	# Central hearth / courtyard bounce glow
	var cx := roundf(s.x * 0.5)
	canvas.draw_rect(Rect2(cx - 72.0, gy + 1.0, 144.0, minf(pool_h, 5.0)), Color(ground_col.r, ground_col.g, ground_col.b, (0.06 + 0.11 * night_air) * breath))


# ---------------------------------------------------------------------------
# 14. Festival Ritual Celebration Climax (triggered on camp_festival_ritual)
# ---------------------------------------------------------------------------
static func draw_celebration_burst(canvas: CanvasItem, ctx: Dictionary, occ: String, progress: float) -> void:
	var p := clampf(progress, 0.0, 1.0)
	if p <= 0.0 or p >= 1.0:
		return
	var s: Vector2 = ctx.size
	var motion: bool = bool(ctx.get("motion", true))
	var gy := float(_fac(ctx, "camp").get("ground_y", s.y * 0.84))
	var env_alpha := sin(p * PI)
	if env_alpha <= 0.02:
		return

	match occ:
		"summer_matsuri", "new_years_eve":
			# Grand multi-valley pixel firework salute!
			var pal: Array[Color] = [Color("ff5e4d"), Color("ffde6b"), Color("7ce8ff"), Color("ff92b6"), Color("9ef58c")]
			var valleys: Array[float] = [0.16, 0.34, 0.52, 0.70, 0.86]
			for bi in valleys.size():
				var local_p := clampf((p - float(bi) * 0.08) / 0.62, 0.0, 1.0) if motion else 0.42
				if local_p <= 0.01 or local_p >= 0.99:
					continue
				var cx := roundf(s.x * valleys[bi])
				var cy := roundf(SKY_SAFE_TOP + 18.0 + float((bi * 9) % 16))
				var col: Color = pal[bi % pal.size()]
				var rad := ease(local_p, 0.35) * 32.0
				var fade := (1.0 - smoothstep(0.45, 1.0, local_p)) * env_alpha
				_soft_halo(canvas, Vector2(cx, cy), rad * 1.25, col, fade * 0.42)
				for ri in 16:
					var ang := TAU * float(ri) / 16.0 + float(bi) * 0.3
					var droop := local_p * local_p * 11.0
					var px := cx + cos(ang) * rad
					var py := cy + sin(ang) * rad + droop
					if py >= SKY_SAFE_TOP:
						canvas.draw_rect(Rect2(roundf(px), roundf(py), 2.2, 2.2), Color(col.r, col.g, col.b, fade))
					var px2 := cx + cos(ang) * rad * 0.56
					var py2 := cy + sin(ang) * rad * 0.56 + droop * 0.5
					if py2 >= SKY_SAFE_TOP:
						canvas.draw_rect(Rect2(roundf(px2), roundf(py2), 1.6, 1.6), Color(1.0, 0.96, 0.82, fade * 0.90))
		"hanami":
			# Swirling pink sakura blizzard sweeping across the entire camp
			for pi in 36:
				var seed_u := fposmod(float(pi) * 0.271, 1.0)
				var px := fposmod(s.x * seed_u + p * (140.0 + float(pi % 5) * 28.0), s.x)
				var py := lerpf(SKY_SAFE_TOP + 4.0, gy - 2.0, fposmod(float(pi) * 0.173 + p * 1.1, 1.0)) + sin(p * 12.0 + float(pi)) * 4.0
				var col := Color("ffbfd0") if pi % 2 == 0 else Color("fff0f5")
				canvas.draw_rect(Rect2(roundf(px), roundf(py), 2.5, 1.8), Color(col.r, col.g, col.b, env_alpha * 0.92))
		"tanabata", "starlight_watch":
			# Luminous golden-cyan meteor shower arcing cleanly below SKY_SAFE_TOP
			for si in 6:
				var local_p := clampf((p - float(si) * 0.10) / 0.45, 0.0, 1.0) if motion else 0.45
				if local_p <= 0.01 or local_p >= 0.99:
					continue
				var sx := lerpf(s.x * (0.10 + float(si) * 0.14), s.x * (0.28 + float(si) * 0.14), local_p)
				var sy := lerpf(SKY_SAFE_TOP + 5.0, SKY_SAFE_TOP + 34.0, local_p)
				var sa := sin(local_p * PI) * env_alpha
				var col := Color("9be0ff") if si % 2 == 0 else Color("ffe89c")
				canvas.draw_line(Vector2(sx, sy), Vector2(sx - 22.0, sy - 8.0), Color(col.r, col.g, col.b, sa * 0.85), 1.6)
				_soft_halo(canvas, Vector2(sx, sy), 6.0, col, sa * 0.55)
				canvas.draw_rect(Rect2(roundf(sx - 1.0), roundf(sy - 1.0), 2.4, 2.4), Color(1.0, 0.99, 0.92, sa))
		"lantern_night", "mid_autumn":
			# Rising fleet of glowing warm golden sky-lanterns
			for li in 12:
				var lx := s.x * (0.08 + float(li) * 0.078) + sin(p * 7.0 + float(li) * 1.7) * 8.0
				var ly := lerpf(gy - 10.0, SKY_SAFE_TOP + 8.0, clampf(p * (0.85 + float(li % 3) * 0.18), 0.0, 1.0))
				if ly < SKY_SAFE_TOP:
					continue
				_soft_halo(canvas, Vector2(lx, ly), 9.0, Color("ffba52"), env_alpha * 0.46)
				canvas.draw_rect(Rect2(roundf(lx - 2.0), roundf(ly - 2.5), 4.0, 5.0), Color(1.0, 0.82, 0.42, env_alpha * 0.95))
				canvas.draw_rect(Rect2(roundf(lx - 1.0), roundf(ly - 1.0), 2.0, 2.5), Color(1.0, 0.97, 0.86, env_alpha))
		"christmas":
			# Shimmering snow-starlight cascade & golden-red festive sparkles
			for ci in 32:
				var cx := s.x * fposmod(float(ci) * 0.193, 1.0) + sin(p * 8.0 + float(ci)) * 6.0
				var cy := lerpf(SKY_SAFE_TOP + 4.0, gy - 2.0, fposmod(float(ci) * 0.23 + p * 0.95, 1.0))
				var cc: Color = [Color("ffe680"), Color("ff6654"), Color("eef8ff")][ci % 3]
				_soft_halo(canvas, Vector2(cx, cy), 4.0, cc, env_alpha * 0.30)
				canvas.draw_rect(Rect2(roundf(cx), roundf(cy), 2.0, 2.0), Color(cc.r, cc.g, cc.b, env_alpha * 0.95))
		"halloween":
			# Spiraling amber & spectral-teal will-o'-wisps
			for wi in 14:
				var wx := s.x * (0.07 + float(wi) * 0.068) + sin(p * 10.0 + float(wi) * 1.5) * 12.0
				var wy := lerpf(gy - 8.0, SKY_SAFE_TOP + 12.0, clampf(p * 0.9 + float(wi % 4) * 0.05, 0.0, 1.0))
				var wc := Color("ff922e") if wi % 2 == 0 else Color("6be8d4")
				_soft_halo(canvas, Vector2(wx, wy), 8.5, wc, env_alpha * 0.48)
				canvas.draw_rect(Rect2(roundf(wx - 1.0), roundf(wy - 1.0), 2.4, 2.4), Color(wc.r, wc.g, wc.b, env_alpha))
		_:
			# New Year / Caravan Market / Bonfire Feast: gilded gold-foil & vermilion celebration shower
			for gi in 30:
				var gx := s.x * fposmod(float(gi) * 0.217, 1.0) + sin(p * 9.0 + float(gi) * 1.9) * 9.0
				var gy_p := lerpf(gy - 12.0, SKY_SAFE_TOP + 6.0, clampf(fposmod(float(gi) * 0.14 + p * 1.15, 1.0), 0.0, 1.0))
				var gc := GOLD_HI if gi % 3 != 0 else VERMILION.lightened(0.22)
				canvas.draw_rect(Rect2(roundf(gx), roundf(gy_p), 2.2, 2.2), Color(gc.r, gc.g, gc.b, env_alpha * 0.94))
