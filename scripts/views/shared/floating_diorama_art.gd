class_name FloatingDioramaArt
extends RefCounted
## Stateless pixel-art & skeuomorphic material painter for the compact desktop
## companion ("案头微景漆木匣", 360x176). Zero RefCounted back-references.

const UI = preload("res://scripts/views/shared/ui_theme.gd")

const LACQUER_OUTER := Color("2b2019")
const LACQUER_MID := Color("3b2c22")
const LACQUER_HI := Color("5e4838")
const LACQUER_BRASS := Color("c89d54")
const WASHI_PAPER := Color("f5efe0")
const TRAY_TOP := Color("30241c")
const TRAY_BOT := Color("241b15")


static func draw_lacquer_shell(
	canvas: CanvasItem,
	size: Vector2,
	banner_h: float,
	tray_y: float,
	card_hovered: bool,
	tray_reveal: float
) -> void:
	var w := size.x
	var h := size.y
	if w < 80.0 or h < 80.0:
		return

	# 1. Recessed handmade washi paper ledger body
	var paper_rect := Rect2(3.0, banner_h, w - 6.0, maxf(0.0, tray_y - banner_h))
	canvas.draw_rect(paper_rect, WASHI_PAPER)
	UI.draw_washi_grain(canvas, paper_rect, 0.24)
	# Subtle warm paper bevel inside the lacquer frame
	canvas.draw_rect(Rect2(3.0, banner_h, w - 6.0, 1.0), Color(0.20, 0.14, 0.08, 0.18))
	canvas.draw_rect(Rect2(3.0, banner_h + 1.0, w - 6.0, 2.0), Color(0.20, 0.14, 0.08, 0.08))
	canvas.draw_rect(Rect2(3.0, banner_h + 3.0, w - 6.0, 2.0), Color(0.20, 0.14, 0.08, 0.03))
	# Delicate vertical inner edge shading
	canvas.draw_rect(Rect2(3.0, banner_h, 2.0, paper_rect.size.y), Color(0.25, 0.18, 0.11, 0.06))
	canvas.draw_rect(Rect2(w - 5.0, banner_h, 2.0, paper_rect.size.y), Color(0.25, 0.18, 0.11, 0.06))
	canvas.draw_rect(Rect2(3.0, tray_y - 2.0, w - 6.0, 2.0), Color(0.24, 0.17, 0.10, 0.07))

	# 2. Dark-cedar carved craft drawer shelf at bottom (黑檀木屉)
	var tray_h := maxf(0.0, h - 3.0 - tray_y)
	if tray_h > 2.0:
		var warm_tint := Color("3e2f24") if card_hovered else TRAY_TOP
		var top_col := TRAY_TOP.lerp(warm_tint, tray_reveal)
		var bot_col := TRAY_BOT.lerp(Color("2b2018"), tray_reveal * 0.6)
		var bands := 4
		var bh := tray_h / float(bands)
		for i in bands:
			var t := float(i) / float(bands - 1)
			canvas.draw_rect(Rect2(3.0, tray_y + float(i) * bh, w - 6.0, ceilf(bh) + 0.5), top_col.lerp(bot_col, t))
		# Subtle horizontal cedar woodgrain streaks
		canvas.draw_rect(Rect2(8.0, tray_y + 5.0, w - 16.0, 1.0), Color(1.0, 0.90, 0.74, 0.045))
		canvas.draw_rect(Rect2(16.0, tray_y + tray_h - 6.0, w - 32.0, 1.0), Color(0.0, 0.0, 0.0, 0.16))
		# Carved upper wooden lip + centered antique-brass drawer pull glint
		canvas.draw_rect(Rect2(3.0, tray_y, w - 6.0, 1.0), Color("533f30").lerp(Color("7a5e44"), tray_reveal * 0.65))
		canvas.draw_rect(Rect2(3.0, tray_y + 1.0, w - 6.0, 1.0), Color(0.05, 0.03, 0.02, 0.42))
		var pull_w := lerpf(26.0, 40.0, tray_reveal)
		var pull_x := floorf((w - pull_w) * 0.5)
		var brass_a := lerpf(0.42, 0.88, tray_reveal)
		canvas.draw_rect(Rect2(pull_x, tray_y, pull_w, 1.0), Color(LACQUER_BRASS.r, LACQUER_BRASS.g, LACQUER_BRASS.b, brass_a))
		canvas.draw_rect(Rect2(pull_x + 2.0, tray_y + 1.0, pull_w - 4.0, 1.0), Color(0.96, 0.85, 0.58, brass_a * 0.45))

	# 3. Outer 3px dark-cedar lacquer box frame (bevelled woodwork, zero flat stroke)
	canvas.draw_rect(Rect2(0.0, 0.0, w, 3.0), LACQUER_MID)
	canvas.draw_rect(Rect2(0.0, h - 3.0, w, 3.0), LACQUER_OUTER)
	canvas.draw_rect(Rect2(0.0, 0.0, 3.0, h), LACQUER_MID)
	canvas.draw_rect(Rect2(w - 3.0, 0.0, 3.0, h), LACQUER_OUTER)
	# Subtle specular wood rim highlight on top & left edge
	canvas.draw_rect(Rect2(1.0, 0.0, w - 2.0, 1.0), LACQUER_HI)
	canvas.draw_rect(Rect2(0.0, 1.0, 1.0, h - 2.0), Color(LACQUER_HI.r, LACQUER_HI.g, LACQUER_HI.b, 0.65))
	canvas.draw_rect(Rect2(2.0, 2.0, w - 4.0, 1.0), Color(0.08, 0.05, 0.03, 0.55))
	# Antique brass corner inlay pins (2x2 px each)
	var pin_col := Color(LACQUER_BRASS.r, LACQUER_BRASS.g, LACQUER_BRASS.b, 0.86 if card_hovered else 0.62)
	canvas.draw_rect(Rect2(1.0, 1.0, 2.0, 2.0), pin_col)
	canvas.draw_rect(Rect2(w - 3.0, 1.0, 2.0, 2.0), pin_col)
	canvas.draw_rect(Rect2(1.0, h - 3.0, 2.0, 2.0), pin_col)
	canvas.draw_rect(Rect2(w - 3.0, h - 3.0, 2.0, 2.0), pin_col)


static func draw_diorama(
	canvas: CanvasItem,
	rect: Rect2,
	env: Dictionary,
	anim_t: float,
	in_activity: bool,
	has_defeat: bool
) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	if w < 64.0 or h < 28.0:
		return

	var daylight: Vector3 = env.get("daylight", Vector3.ZERO)
	var season: int = clampi(int(env.get("season", 0)), 0, 3)
	var weather: int = maxi(0, int(env.get("weather", 0)))
	var snow_depth: float = clampf(float(env.get("snow_depth", 0.0)), 0.0, 1.0)
	var camp_level: int = maxi(1, int(env.get("camp_level", 1)))

	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var snow := clampf(snow_depth + (0.38 if season == 3 else 0.0), 0.0, 1.0)
	var overcast := 0.35 if weather >= 2 else (0.16 if weather == 1 else 0.0)

	# 1. 8-band atmospheric circadian/seasonal sky
	var sky_tops: Array[Color] = [Color("59868c"), Color("3c7288"), Color("6c635f"), Color("51687c")]
	var sky_bots: Array[Color] = [Color("cdd0b8"), Color("a8c6b5"), Color("dbb98d"), Color("bcc7cc")]
	var top_c: Color = sky_tops[season].lerp(Color("4c5664"), overcast)
	var bot_c: Color = sky_bots[season].lerp(Color("8a939a"), overcast)
	top_c = top_c.lerp(Color("3f4162"), dusk * 0.85).lerp(Color("151f37"), dark * 0.94)
	bot_c = bot_c.lerp(Color("df8b50"), dusk * 0.86).lerp(Color("2c4160"), dark * 0.88)
	if has_defeat:
		top_c = top_c.lerp(Color("4c2426"), 0.36)
		bot_c = bot_c.lerp(Color("b65342"), 0.28)
	elif in_activity:
		top_c = top_c.lerp(Color("452b2c"), 0.22)
		bot_c = bot_c.lerp(Color("ca7647"), 0.22)

	var bands := 8
	var bh := h / float(bands)
	for b in bands:
		var tb := float(b) / float(bands - 1)
		canvas.draw_rect(Rect2(x0, y0 + float(b) * bh, w, ceilf(bh) + 0.5), top_c.lerp(bot_c, tb))

	# 2. Celestial body (twinkling stars & crescent moon at night, warm sun & soft clouds by day)
	if dark >= 0.42:
		var sa := smoothstep(0.42, 0.82, dark) * 0.92
		var mx := x0 + floorf((w * 0.44) / 2.0) * 2.0
		var my := y0 + 11.0
		canvas.draw_circle(Vector2(mx + 2.0, my + 2.0), 11.0, Color(0.96, 0.93, 0.78, sa * 0.11))
		canvas.draw_circle(Vector2(mx + 2.0, my + 2.0), 6.0, Color(0.98, 0.95, 0.82, sa * 0.20))
		canvas.draw_rect(Rect2(mx, my, 6.0, 6.0), Color(0.99, 0.96, 0.84, sa))
		# Soft crescent bite
		canvas.draw_rect(Rect2(mx + 3.0, my, 3.0, 3.0), top_c.lerp(bot_c, 0.22))
		var stars := [
			Vector3(0.30, 7.0, 0.0), Vector3(0.38, 16.0, 1.4), Vector3(0.52, 8.0, 2.3),
			Vector3(0.60, 14.0, 0.7), Vector3(0.67, 6.0, 3.1), Vector3(0.75, 12.0, 1.9),
			Vector3(0.83, 8.0, 4.0)
		]
		for st: Vector3 in stars:
			var twinkle := 0.48 + 0.52 * sin(anim_t * 2.1 + st.z)
			var sx := x0 + floorf((w * st.x) / 2.0) * 2.0
			canvas.draw_rect(Rect2(sx, y0 + st.y, 2.0, 2.0), Color(0.97, 0.96, 0.88, sa * twinkle))
	else:
		var sx := x0 + floorf((w * 0.44) / 2.0) * 2.0
		var sy := y0 + 13.0 + dusk * 6.0
		var sun_c := Color(1.0, 0.96, 0.84).lerp(Color(1.0, 0.72, 0.40), dusk)
		var sun_a := (1.0 - overcast * 0.55)
		canvas.draw_circle(Vector2(sx + 2.0, sy + 2.0), 12.0, Color(sun_c.r, sun_c.g, sun_c.b, 0.12 * sun_a))
		canvas.draw_circle(Vector2(sx + 2.0, sy + 2.0), 6.5, Color(sun_c.r, sun_c.g, sun_c.b, 0.24 * sun_a))
		canvas.draw_rect(Rect2(sx, sy, 4.0, 4.0), Color(sun_c.r, sun_c.g, sun_c.b, 0.90 * sun_a))

	# Slow drifting ukiyo-e cloud wisps
	var cloud_col := bot_c.lerp(Color("f7f0e2"), 0.48).darkened(dark * 0.58)
	cloud_col.a = 0.28 if dark < 0.5 else 0.14
	for ci in 2:
		var speed := 2.4 if ci == 0 else 1.5
		var span := w + 56.0
		var cx := x0 - 28.0 + fposmod(anim_t * speed + float(ci) * 145.0, span)
		cx = floorf(cx / 2.0) * 2.0
		var cy := y0 + (10.0 if ci == 0 else 18.0)
		var cw := 28.0 if ci == 0 else 20.0
		var clipped_l := maxf(x0, cx)
		var clipped_r := minf(x0 + w, cx + cw)
		if clipped_r > clipped_l:
			canvas.draw_rect(Rect2(clipped_l, cy, clipped_r - clipped_l, 2.0), cloud_col)
			var inner_l := maxf(x0, cx + 4.0)
			var inner_r := minf(x0 + w, cx + cw - 4.0)
			if inner_r > inner_l:
				canvas.draw_rect(Rect2(inner_l, cy - 2.0, inner_r - inner_l, 2.0), cloud_col)

	# 3. Borderless Mount Fuji & atmospheric pine ridge
	var ground_y := y0 + h - 6.0
	var fuji_c := bot_c.lerp(Color("556a78").darkened(dark * 0.52), 0.50)
	var fuji_snow := bot_c.lerp(Color("f2f5f7").darkened(dark * 0.44), 0.78)
	var fx := x0 + floorf((w * 0.49) / 2.0) * 2.0
	var fuji_rows := 11
	for r in fuji_rows:
		var frac := float(r) / float(fuji_rows)
		var hw := floorf((4.0 + frac * frac * 34.0 + frac * 10.0) / 2.0) * 2.0
		var ry := ground_y - float(fuji_rows - r) * 2.0
		canvas.draw_rect(Rect2(fx - hw, ry, hw * 2.0, 2.0), fuji_c)
		if r < 4:
			var sw := maxf(4.0, floorf((hw * (1.0 - float(r) * 0.06)) / 2.0) * 2.0)
			canvas.draw_rect(Rect2(fx - sw, ry, sw * 2.0, 2.0), fuji_snow)

	# Distant seasonal hills & cedar treeline
	var ridge_pal: Array[Color] = [Color("597558"), Color("42614e"), Color("866846"), Color("607685")]
	var ridge_c: Color = bot_c.lerp(ridge_pal[season].darkened(dark * 0.56), 0.64)
	var far_ridge_c := bot_c.lerp(ridge_c, 0.52)
	var rx := 0.0
	while rx < w:
		var u := rx / maxf(w, 1.0)
		var fh := floorf((10.0 + sin(u * TAU * 1.6 + 1.1) * 4.0) / 2.0) * 2.0
		canvas.draw_rect(Rect2(x0 + rx, ground_y - fh, 2.0, fh), far_ridge_c)
		var rh := floorf((7.0 + sin(u * TAU * 2.6 + 0.4) * 3.0 + cos(u * TAU * 7.0) * 1.2) / 2.0) * 2.0
		canvas.draw_rect(Rect2(x0 + rx, ground_y - rh, 2.0, rh), ridge_c)
		rx += 2.0

	# 4. Courtyard earth / snow verge & warm lantern glow
	var earth_top: Color = Color("74644c").lerp(Color("dce6ec"), snow * 0.70).darkened(dark * 0.52)
	var earth_bot: Color = Color("514333").lerp(Color("b6c4cf"), snow * 0.62).darkened(dark * 0.54)
	canvas.draw_rect(Rect2(x0, ground_y, w, 3.0), earth_top)
	canvas.draw_rect(Rect2(x0, ground_y + 3.0, w, 3.0), earth_bot)

	# Miniature stone lantern (石灯笼) on left courtyard edge
	var lan_x := x0 + floorf((w * 0.31) / 2.0) * 2.0
	var stone_c := Color("8b877d").darkened(dark * 0.48)
	canvas.draw_rect(Rect2(lan_x, ground_y - 10.0, 4.0, 2.0), stone_c)
	canvas.draw_rect(Rect2(lan_x + 1.0, ground_y - 8.0, 2.0, 8.0), stone_c)
	var lan_glow := 0.35 + 0.65 * maxf(dark, dusk * 0.7)
	canvas.draw_circle(Vector2(lan_x + 2.0, ground_y - 7.0), 5.0, Color(1.0, 0.80, 0.42, 0.16 * lan_glow))
	canvas.draw_rect(Rect2(lan_x + 1.0, ground_y - 8.0, 2.0, 2.0), Color(1.0, 0.88, 0.56, 0.55 + 0.45 * lan_glow))

	# 5. Living flickering campfire + rising embers (center-left)
	var camp_x := x0 + floorf((w * 0.42) / 2.0) * 2.0
	var flicker := 0.5 + 0.5 * sin(anim_t * 7.4) * cos(anim_t * 3.1)
	var fire_a := lerpf(0.16, 0.30, maxf(dark, dusk * 0.65)) + flicker * 0.06
	canvas.draw_circle(Vector2(camp_x, ground_y - 3.0), 11.0 + flicker * 2.0, Color(1.0, 0.68, 0.24, fire_a * 0.55))
	canvas.draw_circle(Vector2(camp_x, ground_y - 4.0), 6.0 + flicker, Color(1.0, 0.78, 0.34, fire_a))
	canvas.draw_rect(Rect2(camp_x - 10.0, ground_y, 20.0, 2.0), Color(1.0, 0.72, 0.28, fire_a * 0.85))
	# Charred logs
	canvas.draw_rect(Rect2(camp_x - 4.0, ground_y - 2.0, 8.0, 2.0), Color("463123"))
	# 2-step dancing pixel flame
	var flame_tall := flicker > 0.48
	canvas.draw_rect(Rect2(camp_x - 3.0, ground_y - 4.0, 6.0, 2.0), Color("e66f25"))
	canvas.draw_rect(Rect2(camp_x - 2.0, ground_y - 6.0, 4.0, 2.0), Color("f5a536"))
	canvas.draw_rect(Rect2(camp_x - (1.0 if flame_tall else 0.0), ground_y - (8.0 if flame_tall else 6.0), 2.0, 2.0), Color("ffe48a"))
	# 3 rising embers
	for ei in 3:
		var cycle := fposmod(anim_t * 0.55 + float(ei) * 0.33, 1.0)
		var ex := camp_x - 2.0 + sin(cycle * TAU + float(ei) * 2.1) * 4.0
		var ey := ground_y - 7.0 - cycle * 18.0
		var ea := sin(cycle * PI) * (0.85 if dark > 0.3 else 0.55)
		if ey > y0 + 2.0:
			canvas.draw_rect(Rect2(floorf(ex), floorf(ey), 1.5, 1.5), Color(1.0, 0.80, 0.38, ea))

	# 6. Miniature Edo Tiered HQ Silhouette with warm shoji lantern glow (center-right)
	var hq_x := x0 + floorf((w * 0.60) / 2.0) * 2.0
	var tile_c := Color("353f4a").darkened(dark * 0.42)
	var tile_hi := Color("566473").darkened(dark * 0.45)
	var wall_c := Color("e2d7c2").darkened(dark * 0.50)
	var wood_c := Color("56402f").darkened(dark * 0.42)
	var win_glow := 0.55 + 0.45 * maxf(dark, dusk * 0.7)
	var win_c := Color("f8d67a").lerp(Color("ffea9c"), win_glow * 0.5)
	# Warm shoji glow cast onto courtyard below
	canvas.draw_rect(Rect2(hq_x - 14.0, ground_y, 28.0, 2.0), Color(1.0, 0.82, 0.42, 0.14 * win_glow))
	# Ground floor walls & timber pillars
	canvas.draw_rect(Rect2(hq_x - 14.0, ground_y - 10.0, 28.0, 10.0), wall_c)
	canvas.draw_rect(Rect2(hq_x - 14.0, ground_y - 10.0, 2.0, 10.0), wood_c)
	canvas.draw_rect(Rect2(hq_x + 12.0, ground_y - 10.0, 2.0, 10.0), wood_c)
	# Glowing shoji doorway & side windows
	canvas.draw_rect(Rect2(hq_x - 3.0, ground_y - 7.0, 6.0, 5.0), win_c)
	canvas.draw_rect(Rect2(hq_x - 10.0, ground_y - 7.0, 4.0, 3.0), win_c)
	canvas.draw_rect(Rect2(hq_x + 6.0, ground_y - 7.0, 4.0, 3.0), win_c)
	# Curved lower eaves (瓦檐)
	canvas.draw_rect(Rect2(hq_x - 18.0, ground_y - 12.0, 36.0, 2.0), tile_c)
	canvas.draw_rect(Rect2(hq_x - 16.0, ground_y - 14.0, 32.0, 2.0), tile_c)
	canvas.draw_rect(Rect2(hq_x - 14.0, ground_y - 14.0, 28.0, 1.0), tile_hi)
	if snow > 0.35:
		canvas.draw_rect(Rect2(hq_x - 16.0, ground_y - 14.0, 32.0, 1.0), Color(0.95, 0.98, 1.0, 0.85))
	# Tier 2 (Lv 10+)
	if camp_level >= 10:
		canvas.draw_rect(Rect2(hq_x - 9.0, ground_y - 20.0, 18.0, 6.0), wall_c)
		canvas.draw_rect(Rect2(hq_x - 3.0, ground_y - 18.0, 6.0, 3.0), win_c)
		canvas.draw_rect(Rect2(hq_x - 12.0, ground_y - 22.0, 24.0, 2.0), tile_c)
		canvas.draw_rect(Rect2(hq_x - 9.0, ground_y - 24.0, 18.0, 2.0), tile_c)
		if snow > 0.35:
			canvas.draw_rect(Rect2(hq_x - 9.0, ground_y - 24.0, 18.0, 1.0), Color(0.95, 0.98, 1.0, 0.82))
		# Tier 3 golden crest (Lv 20+)
		if camp_level >= 20:
			canvas.draw_rect(Rect2(hq_x - 5.0, ground_y - 26.0, 10.0, 2.0), Color("ddb152"))
			canvas.draw_rect(Rect2(hq_x - 1.0, ground_y - 28.0, 2.0, 2.0), Color("ffe394"))

	# Expedition war pennant waving beside HQ when active
	if in_activity:
		var flag_x := hq_x + 20.0
		canvas.draw_rect(Rect2(flag_x, ground_y - 14.0, 1.5, 14.0), wood_c)
		var wave := 1.0 if sin(anim_t * 5.2) >= 0.0 else 0.0
		var flag_c := Color("b84032") if has_defeat else Color("c95a38")
		canvas.draw_rect(Rect2(flag_x + 1.5, ground_y - 14.0, 5.0, 3.0), flag_c)
		canvas.draw_rect(Rect2(flag_x + 5.5, ground_y - 14.0 + wave, 3.0, 2.0), Color("e6b85c"))

	# 7. Live weather & seasonal drifting particles
	if weather >= 2 and snow < 0.45:
		# Crisp diagonal rain streaks
		var rain_c := Color(0.82, 0.90, 0.98, 0.42 if dark > 0.4 else 0.34)
		for ri in 10:
			var prog := fposmod(anim_t * 1.9 + float(ri) * 0.17, 1.0)
			var rx_p := x0 + fposmod(float(ri) * 37.0 - prog * 18.0, w - 8.0) + 4.0
			var ry_p := y0 + prog * (h - 6.0)
			canvas.draw_line(Vector2(rx_p, ry_p), Vector2(rx_p - 2.0, ry_p + 5.0), rain_c, 1.0)
	elif snow > 0.25 or weather == 4:
		var snow_c := Color(0.97, 0.99, 1.0, 0.80)
		for si in 8:
			var prog := fposmod(anim_t * 0.22 + float(si) * 0.19, 1.0)
			var px := x0 + fposmod(float(si) * 44.0 + sin(anim_t * 1.4 + float(si)) * 6.0, w - 8.0) + 4.0
			var py := y0 + 2.0 + prog * (h - 8.0)
			canvas.draw_rect(Rect2(floorf(px), floorf(py), 2.0, 2.0), snow_c)
	elif season == 0:
		# Drifting sakura petals
		for pi in 6:
			var prog := fposmod(anim_t * 0.18 + float(pi) * 0.23, 1.0)
			var px := x0 + fposmod(float(pi) * 58.0 + prog * 28.0 + sin(anim_t * 1.8 + float(pi)) * 4.0, w - 10.0) + 5.0
			var py := y0 + 4.0 + prog * (h - 10.0)
			canvas.draw_rect(Rect2(floorf(px), floorf(py), 2.0, 1.5), Color(0.98, 0.78, 0.84, 0.80))
	elif season == 1 and dark > 0.35:
		# Summer night fireflies
		for fi in 4:
			var pulse := 0.25 + 0.75 * maxf(0.0, sin(anim_t * 2.4 + float(fi) * 1.7))
			var px := x0 + w * (0.28 + float(fi) * 0.16) + sin(anim_t * 0.9 + float(fi)) * 6.0
			var py := ground_y - 6.0 - float(fi % 2) * 7.0 + cos(anim_t * 1.2 + float(fi)) * 3.0
			canvas.draw_circle(Vector2(px, py), 3.0, Color(0.84, 0.98, 0.56, 0.18 * pulse))
			canvas.draw_rect(Rect2(floorf(px), floorf(py), 1.5, 1.5), Color(0.92, 1.0, 0.66, 0.90 * pulse))
	elif season == 2:
		# Drifting autumn maple flecks
		for ai in 5:
			var prog := fposmod(anim_t * 0.20 + float(ai) * 0.27, 1.0)
			var px := x0 + fposmod(float(ai) * 66.0 + prog * 24.0, w - 10.0) + 5.0
			var py := y0 + 5.0 + prog * (h - 11.0)
			canvas.draw_rect(Rect2(floorf(px), floorf(py), 2.0, 1.5), Color(0.88, 0.44, 0.24, 0.76))

	# 7b. Miniature Festival & Special-Event Spectacle inside the desk-box diorama
	var occ := String(env.get("occasion", ""))
	if not occ.is_empty():
		_draw_diorama_occasion(canvas, rect, ground_y, hq_x, camp_x, occ, dark, anim_t)

	# 8. Soft corner vignette & warm cedar diorama sill separating scene from washi below
	canvas.draw_rect(Rect2(x0, y0, 3.0, h), Color(0.06, 0.04, 0.03, 0.22))
	canvas.draw_rect(Rect2(x0 + w - 3.0, y0, 3.0, h), Color(0.06, 0.04, 0.03, 0.22))
	canvas.draw_rect(Rect2(x0, y0, w, 2.0), Color(0.05, 0.03, 0.02, 0.28))
	# Cedar window sill (木窗槛)
	canvas.draw_rect(Rect2(x0, y0 + h - 3.0, w, 1.0), Color("6e543e"))
	canvas.draw_rect(Rect2(x0, y0 + h - 2.0, w, 2.0), LACQUER_MID)


static func _draw_diorama_occasion(
	canvas: CanvasItem,
	rect: Rect2,
	ground_y: float,
	hq_x: float,
	camp_x: float,
	occ: String,
	dark: float,
	anim_t: float
) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	match occ:
		"summer_matsuri", "new_years_eve":
			# Twin miniature sky fireworks blooming cleanly above the ridge
			var pal: Array[Color] = [Color("ff624d"), Color("ffdf6e"), Color("7ae6ff")]
			for bi in 2:
				var cyc := fposmod(anim_t * (0.34 + float(bi) * 0.08) + float(bi) * 0.48, 1.0)
				var fx := x0 + w * (0.38 if bi == 0 else 0.72)
				var fy := y0 + (14.0 if bi == 0 else 17.0)
				var col: Color = pal[bi % pal.size()]
				var rad := ease(cyc, 0.36) * 11.0
				var a := (1.0 - smoothstep(0.45, 1.0, cyc)) * (0.55 + 0.45 * dark)
				if a > 0.05:
					canvas.draw_circle(Vector2(fx, fy), rad * 1.1, Color(col.r, col.g, col.b, a * 0.20))
					for ri in 8:
						var ang := TAU * float(ri) / 8.0
						var px := fx + cos(ang) * rad
						var py := fy + sin(ang) * rad + cyc * cyc * 3.0
						canvas.draw_rect(Rect2(floorf(px), floorf(py), 1.6, 1.6), Color(col.r, col.g, col.b, a))
			# Hanging red-white matsuri chochin flanking HQ
			canvas.draw_rect(Rect2(hq_x - 17.0, ground_y - 10.0, 3.0, 4.0), Color("e64938"))
			canvas.draw_rect(Rect2(hq_x + 14.0, ground_y - 10.0, 3.0, 4.0), Color("faf2df"))
		"christmas":
			# Miniature lit Christmas pine + twinkling star beside HQ
			var tx := hq_x - 24.0
			canvas.draw_rect(Rect2(tx - 4.0, ground_y - 5.0, 8.0, 5.0), Color("245238"))
			canvas.draw_rect(Rect2(tx - 3.0, ground_y - 9.0, 6.0, 4.0), Color("2f6a47"))
			canvas.draw_rect(Rect2(tx - 1.5, ground_y - 12.0, 3.0, 3.0), Color("3c8256"))
			var blink := 0.65 + 0.35 * sin(anim_t * 4.5)
			canvas.draw_circle(Vector2(tx, ground_y - 13.0), 4.5, Color(1.0, 0.88, 0.46, 0.30 * blink))
			canvas.draw_rect(Rect2(tx - 1.0, ground_y - 14.0, 2.0, 2.0), Color("fff09e"))
			canvas.draw_rect(Rect2(tx - 2.0, ground_y - 6.0, 1.5, 1.5), Color("ff5c4d"))
			canvas.draw_rect(Rect2(tx + 1.0, ground_y - 8.0, 1.5, 1.5), Color("7de0ff"))
		"halloween":
			# Glowing jack-o'-lanterns & drifting spectral wisp
			for ox in [hq_x - 21.0, hq_x + 18.0]:
				canvas.draw_circle(Vector2(ox, ground_y - 2.5), 6.0, Color(1.0, 0.52, 0.14, 0.24 + 0.22 * dark))
				canvas.draw_rect(Rect2(ox - 2.5, ground_y - 4.5, 5.0, 4.5), Color("e6731e"))
				canvas.draw_rect(Rect2(ox - 1.5, ground_y - 3.5, 1.0, 1.0), Color("ffea80"))
				canvas.draw_rect(Rect2(ox + 0.5, ground_y - 3.5, 1.0, 1.0), Color("ffea80"))
			var wx := x0 + w * 0.50 + sin(anim_t * 2.2) * 18.0
			var wy := y0 + 18.0 + cos(anim_t * 3.1) * 4.0
			canvas.draw_circle(Vector2(wx, wy), 4.5, Color(0.42, 0.92, 0.84, 0.26))
			canvas.draw_rect(Rect2(floorf(wx), floorf(wy), 2.0, 2.0), Color("88f5e6"))
		"mid_autumn":
			# Oversized luminous harvest full moon & warm golden rabbit lamp
			var mx := x0 + floorf(w * 0.52)
			var my := y0 + 13.0
			canvas.draw_circle(Vector2(mx, my), 12.0, Color(1.0, 0.88, 0.52, 0.16 + 0.14 * dark))
			canvas.draw_circle(Vector2(mx, my), 5.0, Color(1.0, 0.94, 0.72, 0.92))
			canvas.draw_rect(Rect2(hq_x - 20.0, ground_y - 4.0, 4.0, 4.0), Color("f5cf6e"))
		"lantern_night":
			# Rising warm-amber sky lanterns floating softly upward
			for li in 5:
				var cyc := fposmod(anim_t * (0.14 + float(li % 2) * 0.04) + float(li) * 0.21, 1.0)
				var lx := x0 + w * (0.34 + float(li) * 0.11) + sin(anim_t * 1.5 + float(li)) * 4.0
				var ly := lerpf(ground_y - 6.0, y0 + 5.0, cyc)
				var a := sin(cyc * PI)
				canvas.draw_circle(Vector2(lx, ly), 5.0, Color(1.0, 0.72, 0.28, a * 0.24))
				canvas.draw_rect(Rect2(floorf(lx - 1.5), floorf(ly - 2.0), 3.0, 4.0), Color(1.0, 0.84, 0.44, a * 0.95))
		"hanami":
			# Pink sakura bonbori lamps & denser blossoms
			for ox in [hq_x - 19.0, hq_x + 17.0]:
				canvas.draw_circle(Vector2(ox, ground_y - 5.0), 5.5, Color(1.0, 0.72, 0.82, 0.25))
				canvas.draw_rect(Rect2(ox - 1.5, ground_y - 6.0, 3.0, 3.0), Color("f7b5c8"))
		"new_year":
			# Twin miniature kadomatsu flanking HQ & falling gold-foil flecks
			for ox in [hq_x - 19.0, hq_x + 16.0]:
				canvas.draw_rect(Rect2(ox, ground_y - 7.0, 3.0, 7.0), Color("4f7d48"))
				canvas.draw_rect(Rect2(ox, ground_y - 3.0, 3.0, 3.0), Color("cfa652"))
			for gi in 5:
				var cyc := fposmod(anim_t * 0.22 + float(gi) * 0.21, 1.0)
				var gx := x0 + w * (0.34 + float(gi) * 0.11)
				var gy := y0 + 5.0 + cyc * (h - 11.0)
				canvas.draw_rect(Rect2(floorf(gx), floorf(gy), 2.0, 1.5), Color(0.98, 0.82, 0.42, 0.82))
		"tanabata", "starlight_watch":
			# Shimmering meteor streak across the upper diorama sky
			var cyc := fposmod(anim_t * 0.28, 1.0)
			if cyc < 0.35:
				var frac := cyc / 0.35
				var sx := lerpf(x0 + w * 0.36, x0 + w * 0.68, frac)
				var sy := lerpf(y0 + 7.0, y0 + 20.0, frac)
				var a := sin(frac * PI)
				canvas.draw_line(Vector2(sx, sy), Vector2(sx - 12.0, sy - 4.5), Color(0.74, 0.92, 1.0, a * 0.85), 1.4)
				canvas.draw_rect(Rect2(floorf(sx), floorf(sy), 2.0, 2.0), Color(1.0, 0.98, 0.86, a))
		"bonfire_feast":
			# Extra-radiant hearth bloom around campfire
			var pulse := 0.8 + 0.2 * sin(anim_t * 6.0)
			canvas.draw_circle(Vector2(camp_x, ground_y - 4.0), 15.0 * pulse, Color(1.0, 0.62, 0.20, 0.22))
		"caravan_market":
			# Warm saffron striped market awning near courtyard edge
			var mx := hq_x - 24.0
			canvas.draw_rect(Rect2(mx - 5.0, ground_y - 7.0, 10.0, 2.5), Color("d48d34"))
			canvas.draw_rect(Rect2(mx - 3.0, ground_y - 7.0, 2.0, 2.5), Color("faf2df"))
			canvas.draw_rect(Rect2(mx + 1.0, ground_y - 7.0, 2.0, 2.5), Color("faf2df"))
			canvas.draw_rect(Rect2(mx - 4.0, ground_y - 4.5, 1.0, 4.5), Color("5c422c"))
			canvas.draw_rect(Rect2(mx + 3.0, ground_y - 4.5, 1.0, 4.5), Color("5c422c"))


static func draw_bamboo_clock(
	canvas: CanvasItem,
	rect: Rect2,
	fraction: float,
	anim_t: float,
	pulse_glow: float
) -> void:
	var x0 := floorf(rect.position.x)
	var y0 := floorf(rect.position.y)
	var w := floorf(rect.size.x)
	var h := floorf(rect.size.y)
	if w < 32.0 or h < 6.0:
		return

	var bar_y := y0 + floorf((h - 8.0) * 0.5)
	var spout_w := 10.0
	var trough_x := x0 + spout_w
	var trough_w := maxf(16.0, w - spout_w - 3.0)

	# 1. Left miniature bamboo spout + animated spring-water droplet
	canvas.draw_rect(Rect2(x0, bar_y, 7.0, 4.0), Color("677452"))
	canvas.draw_rect(Rect2(x0, bar_y, 7.0, 1.0), Color("93a677"))
	canvas.draw_rect(Rect2(x0 + 6.0, bar_y + 1.0, 3.0, 2.0), Color("4f5d3e"))
	# Falling water pixel from spout tip into trough
	var drop_phase := fposmod(anim_t * 1.35, 1.0)
	var drop_y := bar_y + 2.0 + floorf(drop_phase * 4.0)
	var drop_a := 0.90 if drop_phase < 0.85 else 0.35
	canvas.draw_rect(Rect2(x0 + 8.0, drop_y, 2.0, 2.0), Color(0.55, 0.82, 0.74, drop_a))

	# 2. Recessed carved bamboo trough body
	canvas.draw_rect(Rect2(trough_x, bar_y, trough_w, 8.0), Color("4b3f30"))
	canvas.draw_rect(Rect2(trough_x, bar_y, trough_w, 1.0), Color("827056"))
	canvas.draw_rect(Rect2(trough_x + 1.0, bar_y + 1.0, trough_w - 2.0, 6.0), Color("e0d5bf"))
	canvas.draw_rect(Rect2(trough_x + 1.0, bar_y + 1.0, trough_w - 2.0, 1.0), Color(0.24, 0.18, 0.11, 0.22))
	# Right brass end-cap
	canvas.draw_rect(Rect2(trough_x + trough_w, bar_y, 3.0, 8.0), Color("8f6e3c"))
	canvas.draw_rect(Rect2(trough_x + trough_w, bar_y + 1.0, 2.0, 2.0), Color("d4ad64"))

	# 3. Mountain-spring celadon-jade water fill
	var f := clampf(fraction, 0.0, 1.0)
	var fill_w := floorf((trough_w - 2.0) * f)
	if fill_w >= 1.0:
		var fx := trough_x + 1.0
		var fy := bar_y + 1.0
		canvas.draw_rect(Rect2(fx, fy, fill_w, 6.0), Color("467562"))
		canvas.draw_rect(Rect2(fx, fy, fill_w, 3.0), Color("629b83"))
		canvas.draw_rect(Rect2(fx, fy, fill_w, 1.0), Color("a1d8c1"))
		# Subtle traveling water-caustic glint pixel
		if fill_w > 12.0:
			var glint_x := fx + floorf(fposmod(anim_t * 24.0, fill_w - 4.0))
			canvas.draw_rect(Rect2(glint_x, fy + 1.0, 3.0, 1.0), Color(0.88, 0.99, 0.94, 0.68))
		# Crisp leading meniscus glint
		canvas.draw_rect(Rect2(fx + fill_w - 1.0, fy, 1.0, 6.0), Color("bcebd7"))

	# 4. Bamboo node rings (竹节) at 25% / 50% / 75%
	for frac_mark in [0.25, 0.50, 0.75]:
		var nx := trough_x + floorf(trough_w * frac_mark)
		canvas.draw_rect(Rect2(nx, bar_y, 1.0, 8.0), Color(0.24, 0.18, 0.11, 0.34))
		canvas.draw_rect(Rect2(nx + 1.0, bar_y, 1.0, 8.0), Color(0.95, 0.90, 0.78, 0.24))

	# 5. Golden cycle-completion splash glow
	if pulse_glow > 0.01:
		var ga := clampf(pulse_glow, 0.0, 1.0)
		canvas.draw_rect(Rect2(trough_x, bar_y - 1.0, trough_w + 3.0, 10.0), Color(0.96, 0.80, 0.40, ga * 0.28))
		canvas.draw_rect(Rect2(trough_x + 1.0, bar_y + 1.0, trough_w - 2.0, 2.0), Color(1.0, 0.92, 0.65, ga * 0.52))


static func draw_charm_accents(
	canvas: CanvasItem,
	canvas_global_pos: Vector2,
	charm_buttons: Dictionary,
	hovered_key: String,
	attention_map: Dictionary,
	anim_t: float,
	tray_reveal: float
) -> void:
	for key: String in charm_buttons:
		var btn: Button = charm_buttons[key]
		if not is_instance_valid(btn) or not btn.visible:
			continue
		var r := Rect2(btn.get_global_rect().position - canvas_global_pos, btn.size)
		var is_hot := key == hovered_key or (btn.has_focus() and UI.is_keyboard_focus_visible())
		if is_hot:
			# Warm lacquered-gold backlit inlay plate behind hovered charm
			canvas.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, r.size.y - 2.0), Color(0.46, 0.35, 0.22, 0.88))
			canvas.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 1.0, r.size.x - 4.0, 1.0), Color(0.94, 0.78, 0.45, 0.86))
			canvas.draw_rect(Rect2(r.position.x + 3.0, r.end.y - 2.0, r.size.x - 6.0, 1.0), Color(0.92, 0.72, 0.36, 0.48))
		elif tray_reveal > 0.15:
			# Subtle recessed wooden seat visible as tray illuminates
			canvas.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, r.size.y - 4.0), Color(0.08, 0.05, 0.03, 0.24 * tray_reveal))

		var urgent_level: int = int(attention_map.get(key, 0))
		if urgent_level > 0:
			var pulse := 0.65 + 0.35 * sin(anim_t * 3.4)
			var pip_col := Color(0.92, 0.34, 0.24, pulse) if urgent_level >= 2 else Color(0.95, 0.75, 0.34, pulse)
			var px := floorf(r.end.x - 5.0)
			var py := floorf(r.position.y + 2.0)
			canvas.draw_rect(Rect2(px - 1.0, py - 1.0, 5.0, 5.0), Color(pip_col.r, pip_col.g, pip_col.b, 0.24 * pulse))
			canvas.draw_rect(Rect2(px, py, 3.0, 3.0), pip_col)
