extends Control

const Occasions = preload("res://scripts/models/occasion_catalog.gd")
## Full-bleed close-up 16-bit pixel-art samurai estate courtyard enclosure.
## Clean ukiyo-e pixel sky + pine grove canopy + tiled Japanese plastered compound wall (瓦塀) + raked courtyard ground.
const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const BACKDROP_SHADER := preload("res://assets/camp/shaders/camp_backdrop.gdshader")
const Calendar := preload("res://scripts/views/camp/camp_calendar.gd")

var daylight := Vector3.ZERO
var season := 0
var mist := 0.0
var rain_rate := 0.0
var snow_rate := 0.0
var snow_depth := 0.0
var wetness := 0.0
var storm := Vector3.ZERO
var wind := 0.0
var moon_phase := 0.5
var moon_illumination := 1.0
var phenomena := Vector4.ZERO # x=rainbow, y=meteors, z=blood_moon, w=fireflies
var celestial := Vector4(0.5, 0.72, 0.25, -0.5) # x=sun_x, y=sun_alt, z=moon_x, w=moon_alt
var frost := 0.0
var festival_id := ""
var event_id := ""
var term_decor := ""
var horizon_y := 220.0
var motion_enabled := true
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(queue_redraw)
	MotionGuard.bind(self, _sync_process, false)
	_sync_process()

func _sync_season_trees() -> void:
	queue_redraw()

func _layout_scenery() -> void:
	queue_redraw()

func set_environment(new_daylight: Vector3, new_season: int, new_mist := 0.0, new_rain := -1.0, new_snow := -1.0, new_snow_depth := -1.0, new_wetness := -1.0, new_storm := Vector3(-1, -1, -1), new_wind := 0.0, new_moon_phase := -1.0, new_phenomena := Vector4(-1, -1, -1, -1), new_celestial := Vector4(-9, -9, -9, -9), new_frost := -1.0) -> void:
	var clamped_season := clampi(new_season, 0, 3)
	var clamped_mist := clampf(new_mist, 0.0, 2.0)
	var changed := not daylight.is_equal_approx(new_daylight) or season != clamped_season or not is_equal_approx(mist, clamped_mist) or not is_equal_approx(wind, new_wind)
	if new_moon_phase >= 0.0:
		var wrapped_phase := fposmod(new_moon_phase, 1.0)
		if not is_equal_approx(moon_phase, wrapped_phase):
			moon_phase = wrapped_phase
			moon_illumination = 0.5 * (1.0 - cos(moon_phase * TAU))
			changed = true
	if new_phenomena.x >= 0.0 and not phenomena.is_equal_approx(new_phenomena):
		phenomena = new_phenomena
		changed = true
	if new_celestial.x > -5.0 and not celestial.is_equal_approx(new_celestial):
		celestial = new_celestial
		changed = true
	if new_frost >= 0.0 and not is_equal_approx(frost, clampf(new_frost, 0.0, 1.0)):
		frost = clampf(new_frost, 0.0, 1.0)
		changed = true
	if new_rain >= 0.0 and not is_equal_approx(rain_rate, new_rain):
		rain_rate = new_rain
		changed = true
	if new_snow >= 0.0 and not is_equal_approx(snow_rate, new_snow):
		snow_rate = new_snow
		changed = true
	if new_snow_depth >= 0.0 and not is_equal_approx(snow_depth, clampf(new_snow_depth, 0.0, 1.0)):
		snow_depth = clampf(new_snow_depth, 0.0, 1.0)
		changed = true
	if new_wetness >= 0.0 and not is_equal_approx(wetness, clampf(new_wetness, 0.0, 1.0)):
		wetness = clampf(new_wetness, 0.0, 1.0)
		changed = true
	if new_storm.x >= 0.0 and not storm.is_equal_approx(new_storm):
		storm = new_storm
		changed = true
	daylight = new_daylight
	season = clamped_season
	mist = clamped_mist
	wind = new_wind
	if changed:
		_sync_season_trees()
		queue_redraw()

func set_horizon(value: float) -> void:
	var clamped := clampf(value, 110.0, maxf(140.0, size.y * 0.82))
	if absf(horizon_y - clamped) > 0.5:
		horizon_y = clamped
		_layout_scenery()
		queue_redraw()


func set_occasion(new_fest: String, new_ev: String, new_term_decor: String) -> void:
	new_fest = Occasions.art_id(new_fest)
	new_ev = Occasions.art_id(new_ev)
	if festival_id == new_fest and event_id == new_ev and term_decor == new_term_decor:
		return
	festival_id = new_fest
	event_id = new_ev
	term_decor = new_term_decor
	queue_redraw()

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
	_sync_process()
	queue_redraw()

func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled)

func _process(delta: float) -> void:
	elapsed += minf(delta, 0.1)
	queue_redraw()

func _draw_pixel_cloud(origin: Vector2, p: float, col: Color, hi: Color) -> void:
	var ox := floorf(origin.x / p) * p
	var oy := floorf(origin.y / p) * p
	draw_rect(Rect2(ox + p * 3.0, oy, p * 6.0, p), hi)
	draw_rect(Rect2(ox + p * 1.0, oy + p, p * 11.0, p), hi)
	draw_rect(Rect2(ox, oy + p * 2.0, p * 14.0, p), col)
	draw_rect(Rect2(ox + p * 1.0, oy + p * 3.0, p * 11.0, p), col)

func _draw_canopy_silhouettes(s: Vector2, wall_top_y: float, p: float, col_back: Color, col_front: Color) -> void:
	# Quiet dark Japanese cedar/pine grove silhouettes rising just behind the compound wall (close-range scale).
	var x := 0.0
	var idx := 0
	while x < s.x:
		var u := x / maxf(s.x, 1.0)
		var back_h := floorf((22.0 + sin(u * TAU * 4.5 + 0.6) * 10.0 + cos(u * TAU * 11.0) * 6.0) / p) * p
		if back_h > 0.0:
			draw_rect(Rect2(x, wall_top_y - back_h, p, back_h + 6.0), col_back)
		var front_h := floorf((12.0 + sin(u * TAU * 7.2 + 2.1) * 7.0 + sin(float(idx) * 1.3) * 4.0) / p) * p
		if front_h > 0.0:
			draw_rect(Rect2(x, wall_top_y - front_h, p, front_h + 6.0), col_front)
		x += p
		idx += 1

func _tint_env(col: Color, dark: float, dusk: float) -> Color:
	var out := col.lerp(col * Color(1.08, 0.82, 0.68), dusk * 0.66)
	out = out.lerp(out * Color(0.32, 0.41, 0.58) + Color(0.015, 0.024, 0.045), dark * 0.86)
	out.a = col.a
	return out

func _draw_pixel_branch(x0: float, y0: float, x1: float, y1: float, thickness: float, col: Color, hi: Color) -> void:
	var p := 4.0
	var steps := maxi(3, int(ceilf(Vector2(x1 - x0, y1 - y0).length() / p)))
	for i in range(steps + 1):
		var f := float(i) / float(steps)
		var px := floorf(lerpf(x0, x1, f) / p) * p
		var py := floorf(lerpf(y0, y1, f) / p) * p
		var th := maxf(p, floorf(lerpf(thickness, p, f) / p) * p)
		draw_rect(Rect2(px, py, th, th), col)
		if th >= p * 2.0:
			draw_rect(Rect2(px, py, p, th - p), hi)

func _draw_pixel_canopy_puff(cx: float, cy: float, rx: float, ry: float, c_dark: Color, c_mid: Color, c_hi: Color, snow: float, dark: float, dusk: float, seed_v: int) -> void:
	var p := 4.0
	var ox := floorf(cx / p) * p
	var oy := floorf(cy / p) * p
	var sy_n := maxi(2, int(roundf(ry / p)))
	var sx_n := maxi(2, int(roundf(rx / p)))
	var snow_col := _tint_env(Color("e6eef3"), dark, dusk)
	for iy in range(-sy_n, sy_n + 1):
		var ny := float(iy) / float(sy_n)
		var span := sqrt(maxf(0.0, 1.0 - ny * ny * 0.92))
		var half_x := int(floorf(span * float(sx_n)))
		for ix in range(-half_x, half_x + 1):
			var nx := float(ix) / float(maxi(1, sx_n))
			var dist := nx * nx + ny * ny
			var hval := absf(sin(float((ix + seed_v * 5) * 19 + (iy + seed_v * 3) * 37)))
			if dist > 0.84 and hval < 0.44:
				continue
			var col := c_mid
			if ny > 0.24 or (dist > 0.62 and ny > -0.08):
				col = c_dark
			elif ny < -0.22 and nx < 0.45 and hval > 0.24:
				col = c_hi
			elif hval > 0.78 and ny < 0.16:
				col = c_hi
			elif hval < 0.16:
				col = c_dark
			draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), col)
			if snow > 0.14 and ny < -0.44 and hval > (0.76 - snow * 0.62):
				draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), Color(snow_col.r, snow_col.g, snow_col.b, clampf(snow * 0.92, 0.0, 0.92)))

func _draw_courtyard_trees(s: Vector2, h_y: float, dark: float, dusk: float) -> void:
	# Unified 16-bit seasonal pixel-art courtyard trees rising behind the compound wall at both margins,
	# matching CampPixelTrees & Teahouse window palettes with zero painted-vs-pixel mismatch.
	var sw := (sin(elapsed * 1.9) * 2.5 + wind * 5.0) if motion_enabled else (wind * 3.0)
	var bark_d := _tint_env(Color("423228"), dark, dusk)
	var bark_m := _tint_env(Color("5d483a"), dark, dusk)
	var bark_h := _tint_env(Color("785e4c"), dark, dusk)
	var winter_snow := clampf(snow_depth + (0.28 if season == 3 else 0.0), 0.0, 1.0)

	# Mineral seasonal canopy palette shared with CampDock CampPixelTrees
	var left_d: Color
	var left_m: Color
	var left_h: Color
	var right_d: Color
	var right_m: Color
	var right_h: Color
	if season == 0:
		# Spring: blush sakura on both margins
		left_d = _tint_env(Color("b67a85"), dark, dusk)
		left_m = _tint_env(Color("dda6b0"), dark, dusk)
		left_h = _tint_env(Color("f5d8dc"), dark, dusk)
		right_d = left_d
		right_m = left_m
		right_h = left_h
	elif season == 1:
		# Summer: lush deep cedar-green & sunlit leaf crown
		left_d = _tint_env(Color("3f6142"), dark, dusk)
		left_m = _tint_env(Color("5c8457"), dark, dusk)
		left_h = _tint_env(Color("82a973"), dark, dusk)
		right_d = _tint_env(Color("456847"), dark, dusk)
		right_m = _tint_env(Color("638c5d"), dark, dusk)
		right_h = _tint_env(Color("8bb079"), dark, dusk)
	elif season == 2:
		# Autumn: crimson maple on left, warm golden ginkgo on right
		left_d = _tint_env(Color("8a3829"), dark, dusk)
		left_m = _tint_env(Color("b85138"), dark, dusk)
		left_h = _tint_env(Color("d97a4f"), dark, dusk)
		right_d = _tint_env(Color("9e732a"), dark, dusk)
		right_m = _tint_env(Color("c99c42"), dark, dusk)
		right_h = _tint_env(Color("e8cb72"), dark, dusk)
	else:
		# Winter: frost-dusted dark evergreen pine
		left_d = _tint_env(Color("30443d"), dark, dusk)
		left_m = _tint_env(Color("465e55"), dark, dusk)
		left_h = _tint_env(Color("698278"), dark, dusk)
		right_d = left_d
		right_m = left_m
		right_h = left_h

	var base_y := h_y - 44.0
	# Left Courtyard Tree (leaning gracefully inward from left margin)
	var lx := 18.0
	_draw_pixel_branch(lx - 6.0, base_y + 6.0, lx + 10.0 + sw * 0.2, base_y - 54.0, 14.0, bark_d, bark_m)
	_draw_pixel_branch(lx + 10.0 + sw * 0.2, base_y - 48.0, lx + 52.0 + sw * 0.55, base_y - 86.0, 8.0, bark_d, bark_h)
	_draw_pixel_branch(lx + 4.0 + sw * 0.2, base_y - 50.0, lx - 14.0 + sw * 0.45, base_y - 94.0, 8.0, bark_d, bark_m)
	_draw_pixel_branch(lx + 16.0 + sw * 0.3, base_y - 56.0, lx + 28.0 + sw * 0.70, base_y - 110.0, 6.0, bark_m, bark_h)
	_draw_pixel_canopy_puff(lx + 54.0 + sw * 0.75, base_y - 88.0, 38.0, 24.0, left_d, left_m, left_h, winter_snow, dark, dusk, 1)
	_draw_pixel_canopy_puff(lx + 16.0 + sw * 0.85, base_y - 112.0, 44.0, 28.0, left_d, left_m, left_h, winter_snow, dark, dusk, 2)
	_draw_pixel_canopy_puff(lx - 14.0 + sw * 0.65, base_y - 96.0, 36.0, 26.0, left_d, left_m, left_h, winter_snow, dark, dusk, 3)
	_draw_pixel_canopy_puff(lx + 34.0 + sw * 0.95, base_y - 124.0, 32.0, 22.0, left_d, left_m, left_h, winter_snow, dark, dusk, 4)

	# Right Courtyard Tree (asymmetrical taller twin framing the Tea House margin)
	var rx := s.x - 18.0
	_draw_pixel_branch(rx + 6.0, base_y + 6.0, rx - 12.0 + sw * 0.2, base_y - 60.0, 14.0, bark_d, bark_m)
	_draw_pixel_branch(rx - 12.0 + sw * 0.2, base_y - 52.0, rx - 56.0 + sw * 0.55, base_y - 90.0, 8.0, bark_d, bark_h)
	_draw_pixel_branch(rx - 4.0 + sw * 0.2, base_y - 56.0, rx + 14.0 + sw * 0.45, base_y - 102.0, 8.0, bark_d, bark_m)
	_draw_pixel_branch(rx - 16.0 + sw * 0.3, base_y - 62.0, rx - 30.0 + sw * 0.70, base_y - 118.0, 6.0, bark_m, bark_h)
	_draw_pixel_canopy_puff(rx - 56.0 + sw * 0.75, base_y - 92.0, 38.0, 24.0, right_d, right_m, right_h, winter_snow, dark, dusk, 5)
	_draw_pixel_canopy_puff(rx - 18.0 + sw * 0.85, base_y - 118.0, 46.0, 30.0, right_d, right_m, right_h, winter_snow, dark, dusk, 6)
	_draw_pixel_canopy_puff(rx + 14.0 + sw * 0.65, base_y - 100.0, 36.0, 26.0, right_d, right_m, right_h, winter_snow, dark, dusk, 7)
	_draw_pixel_canopy_puff(rx - 38.0 + sw * 0.95, base_y - 130.0, 32.0, 22.0, right_d, right_m, right_h, winter_snow, dark, dusk, 8)

func _draw_compound_wall(s: Vector2, h_y: float, dark: float, dusk: float) -> void:
	# Traditional Japanese plastered-and-tiled samurai compound wall (瓦塀) enclosing the HQ yard.
	# Uses material-tinted colored outlines so the background wall steps cleanly behind the 3 hero buildings!
	var wall_h := 56.0
	var top_y := h_y - wall_h

	var tile_dark: Color = Color("3a3f46").lerp(Color("362d35"), dusk * 0.45).lerp(Color("272d3a"), dark * 0.65)
	var tile_mid: Color = Color("515760").lerp(Color("4e4045"), dusk * 0.45).lerp(Color("353c4c"), dark * 0.65)
	var tile_hi: Color = Color("6c737d").lerp(Color("725954"), dusk * 0.42).lerp(Color("485164"), dark * 0.62)
	var tile_line: Color = tile_dark.darkened(0.24)

	var plaster_base: Color = Color("cfc3ac").lerp(Color("ae8b72"), dusk * 0.55).lerp(Color("565563"), dark * 0.72)
	var plaster_shade: Color = plaster_base.darkened(0.13)
	var wood_post: Color = Color("614835").lerp(Color("503628"), dusk * 0.45).lerp(Color("342a27"), dark * 0.68)
	var wood_hi: Color = wood_post.lightened(0.15)
	var wood_line: Color = wood_post.darkened(0.28)

	var stone_base: Color = Color("6d6961").lerp(Color("5b4e47"), dusk * 0.45).lerp(Color("3a3b44"), dark * 0.68)
	var stone_hi: Color = stone_base.lightened(0.14)
	var stone_line: Color = stone_base.darkened(0.28)

	# 1. Plastered upper wall body + subtle under-eave shadow band.
	var plaster_y := top_y + 12.0
	var plaster_h := 30.0
	draw_rect(Rect2(0.0, plaster_y, s.x, plaster_h), plaster_base)
	draw_rect(Rect2(0.0, plaster_y, s.x, 6.0), plaster_shade)
	# Subtle wooden wainscot trim strip at bottom of plaster.
	draw_rect(Rect2(0.0, plaster_y + plaster_h - 4.0, s.x, 2.0), wood_line)
	draw_rect(Rect2(0.0, plaster_y + plaster_h - 2.0, s.x, 4.0), wood_post)

	# 2. Stone block foundation (石垣) along the base of the compound wall.
	var stone_y := h_y - 12.0
	draw_rect(Rect2(0.0, stone_y - 2.0, s.x, 2.0), stone_line)
	draw_rect(Rect2(0.0, stone_y, s.x, 12.0), stone_base)
	var bx := 0.0
	var b_idx := 0
	while bx < s.x:
		var bw := 24.0 if b_idx % 2 == 0 else 18.0
		draw_rect(Rect2(bx, stone_y, bw - 2.0, 2.0), stone_hi)
		draw_rect(Rect2(bx + bw - 2.0, stone_y, 2.0, 12.0), stone_line)
		if b_idx % 3 == 0:
			draw_rect(Rect2(bx + 2.0, stone_y + 6.0, bw - 6.0, 2.0), stone_base.darkened(0.14))
		bx += bw
		b_idx += 1

	# 3. Repeating vertical cedar structural timber posts along the compound wall.
	var px := 28.0
	while px < s.x:
		draw_rect(Rect2(px - 2.0, plaster_y, 10.0, plaster_h), wood_line)
		draw_rect(Rect2(px, plaster_y, 6.0, plaster_h), wood_post)
		draw_rect(Rect2(px, plaster_y, 2.0, plaster_h), wood_hi)
		px += 96.0

	# 4. Dark clay-tiled coping roof (瓦) capping the estate wall (+ snow dusting in winter/snow!).
	draw_rect(Rect2(0.0, top_y - 2.0, s.x, 2.0), tile_line)
	draw_rect(Rect2(0.0, top_y, s.x, 4.0), tile_hi)
	draw_rect(Rect2(0.0, top_y + 4.0, s.x, 6.0), tile_mid)
	draw_rect(Rect2(0.0, top_y + 10.0, s.x, 2.0), tile_dark)
	draw_rect(Rect2(0.0, top_y + 12.0, s.x, 2.0), tile_line)
	var tx := 0.0
	while tx < s.x:
		draw_rect(Rect2(tx, top_y + 4.0, 2.0, 8.0), tile_dark)
		draw_rect(Rect2(tx + 2.0, top_y + 4.0, 2.0, 4.0), tile_hi)
		tx += 12.0
	var wall_snow := clampf(snow_depth + (0.16 if season == 3 else 0.0), 0.0, 1.0)
	if wall_snow > 0.10:
		var snow_cap := Color("dce5ea").lerp(Color("687c96"), dark * 0.65)
		snow_cap.a = clampf(wall_snow * 0.95, 0.0, 0.95)
		draw_rect(Rect2(0.0, top_y, s.x, 4.0 if wall_snow > 0.45 else 2.0), snow_cap)
	elif frost > 0.08:
		var rime_cap := Color("d6edf5").lerp(Color("6c88a4"), dark * 0.55)
		rime_cap.a = clampf(frost * 0.72, 0.0, 0.75)
		draw_rect(Rect2(0.0, top_y, s.x, 2.0), rime_cap)
		var fx_w := 6.0
		while fx_w < s.x:
			draw_rect(Rect2(fx_w, top_y + 2.0, 4.0, 2.0), Color(rime_cap.r, rime_cap.g, rime_cap.b, rime_cap.a * 0.65))
			fx_w += 18.0

func _draw() -> void:
	var s := size
	if s.x < 40.0 or s.y < 40.0:
		return
	var p := 4.0
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var h_y := floorf(clampf(horizon_y, minf(120.0, s.y * 0.42), s.y * 0.80) / p) * p

	# 1. Clean 12-band pixel sky (uncluttered, harmonious backdrop for the HQ hall).
	var sky_top_day: Color = [Color("598388"), Color("3e7184"), Color("6c635f"), Color("4f667a")][season]
	var sky_mid_day: Color = [Color("7fa09a"), Color("6896a0"), Color("99846d"), Color("748996")][season]
	var sky_bot_day: Color = [Color("b4bea6"), Color("9cbba9"), Color("cbb189"), Color("a4b0b5")][season]

	var sky_top: Color = sky_top_day.lerp(Color("3e4663"), dusk * 0.84).lerp(Color("202f49"), dark * 0.90)
	var sky_mid: Color = sky_mid_day.lerp(Color("7c5e68"), dusk * 0.82).lerp(Color("2d405f"), dark * 0.88)
	var sky_bot: Color = sky_bot_day.lerp(Color("d99259"), dusk * 0.82).lerp(Color("3f5370"), dark * 0.85)
	if dark > 0.35:
		var moon_sky_lift := lerpf(-0.045, 0.065, moon_illumination) * smoothstep(0.35, 0.85, dark)
		sky_top = sky_top.lightened(moon_sky_lift) if moon_sky_lift >= 0.0 else sky_top.darkened(-moon_sky_lift)
		sky_mid = sky_mid.lightened(moon_sky_lift * 0.85) if moon_sky_lift >= 0.0 else sky_mid.darkened(-moon_sky_lift * 0.85)
		sky_bot = sky_bot.lightened(moon_sky_lift * 0.70) if moon_sky_lift >= 0.0 else sky_bot.darkened(-moon_sky_lift * 0.70)

	var bands := 28
	var band_h := maxf(4.0, ceilf(h_y / float(bands)))
	for b in bands:
		var t_b := float(b) / float(bands - 1)
		var col := sky_top.lerp(sky_mid, t_b * 2.0) if t_b < 0.5 else sky_mid.lerp(sky_bot, (t_b - 0.5) * 2.0)
		var y0 := float(b) * band_h
		var y1 := h_y if b == bands - 1 else minf(h_y, y0 + band_h)
		draw_rect(Rect2(0.0, y0, s.x, maxf(0.0, y1 - y0)), col)
		if b + 1 < bands and y1 < h_y - 2.0:
			var t_n := float(b + 1) / float(bands - 1)
			var next_c := sky_top.lerp(sky_mid, t_n * 2.0) if t_n < 0.5 else sky_mid.lerp(sky_bot, (t_n - 0.5) * 2.0)
			var dx := 0.0
			while dx < s.x:
				draw_rect(Rect2(dx, y1 - 2.0, 2.0, 2.0), next_c)
				dx += 6.0

	# 2. Pixel-grid stars, strict astronomical lunar orb (night + daytime pale moon), moving solar arc & slanted sunbeams!
	var mp := 2.0
	var sky_usable_h := maxf(80.0, h_y - 58.0)
	var sun_x_n := clampf(celestial.x, 0.08, 0.92)
	var sun_alt := celestial.y
	var moon_x_n := clampf(celestial.z, 0.08, 0.92)
	var moon_alt := celestial.w
	var moon_cx := floorf(s.x * moon_x_n / mp) * mp
	var moon_cy := floorf((18.0 + (1.0 - clampf(moon_alt, 0.0, 1.0)) * (sky_usable_h - 32.0)) / mp) * mp
	var moon_above := moon_alt > -0.02
	if dark >= 0.45:
		var star_a := smoothstep(0.45, 0.85, dark) * 0.85 * (1.0 - clampf((mist - 0.8) * 0.65, 0.0, 0.72))
		var eff_lum := moon_illumination if moon_above else 0.0
		var star_boost := lerpf(1.32, 0.80, eff_lum)
		for idx in 28:
			var fx := fposmod(sin(float(idx) * 19.7 + 1.3) * 43758.5453, 1.0)
			var fy := fposmod(sin(float(idx) * 37.1 + 2.9) * 23421.631, 1.0)
			var sx := floorf(s.x * (0.04 + fx * 0.92) / 2.0) * 2.0
			var sy := floorf(h_y * (0.06 + fy * 0.48) / 2.0) * 2.0
			if moon_above and Vector2(sx - moon_cx, sy - moon_cy).length() < p * 4.8:
				continue
			var blink := 1.0 if sin(elapsed * 1.8 + float(idx) * 2.3) >= 0.0 else 0.55
			var col := Color(0.97, 0.95, 0.84, clampf(star_a * star_boost * blink, 0.0, 0.96))
			draw_rect(Rect2(sx, sy, 2.0, 2.0), col)
			if idx % 5 == 0:
				var cross := Color(0.97, 0.95, 0.84, clampf(star_a * star_boost * blink * 0.45, 0.0, 0.55))
				draw_rect(Rect2(sx - 2.0, sy, 2.0, 2.0), cross)
				draw_rect(Rect2(sx + 2.0, sy, 2.0, 2.0), cross)
				draw_rect(Rect2(sx, sy - 2.0, 2.0, 2.0), cross)
				draw_rect(Rect2(sx, sy + 2.0, 2.0, 2.0), cross)
		# Crisp 2px pixel-grid moon at strict astronomical (moon_x, moon_alt) — omitted cleanly when below horizon!
		if moon_above and star_a > 0.02:
			var m_hor_fade := smoothstep(-0.02, 0.08, moon_alt)
			var m_a := star_a * m_hor_fade
			var blood := clampf(phenomena.z, 0.0, 1.0)
			if moon_illumination > 0.08:
				var halo_outer_a := m_a * lerpf(0.0, 0.085, moon_illumination)
				var halo_inner_a := m_a * lerpf(0.02, 0.16, moon_illumination)
				var halo_outer_c := Color(0.88, 0.87, 0.76, halo_outer_a).lerp(Color(0.82, 0.28, 0.22, halo_outer_a * 1.25), blood)
				var halo_inner_c := Color(0.96, 0.92, 0.76, halo_inner_a).lerp(Color(0.92, 0.36, 0.24, halo_inner_a * 1.3), blood)
				for dy in range(-12, 13):
					for dx in range(-12, 13):
						var d2 := float(dx * dx + dy * dy)
						if d2 > 64.0 and d2 <= 104.0:
							draw_rect(Rect2(moon_cx + float(dx) * mp, moon_cy + float(dy) * mp, mp, mp), halo_inner_c)
						elif d2 > 104.0 and d2 <= 148.0 and moon_illumination > 0.35:
							draw_rect(Rect2(moon_cx + float(dx) * mp, moon_cy + float(dy) * mp, mp, mp), halo_outer_c)

			var moon_hi := Color(0.99, 0.96, 0.85, m_a).lerp(Color(0.96, 0.48, 0.30, m_a), blood)
			var moon_mid := Color(0.92, 0.87, 0.71, m_a).lerp(Color(0.84, 0.30, 0.20, m_a), blood)
			var moon_maria := Color(0.80, 0.75, 0.60, m_a).lerp(Color(0.56, 0.18, 0.15, m_a), blood)
			var moon_dark := Color(0.13, 0.19, 0.31, m_a * 0.56).lerp(Color(0.24, 0.10, 0.10, m_a * 0.65), blood)
			var moon_earth_rim := Color(0.32, 0.42, 0.58, m_a * 0.44).lerp(Color(0.60, 0.24, 0.20, m_a * 0.55), blood)
			var moon_r := 7.6
			for dy in range(-8, 9):
				for dx in range(-8, 9):
					var u := float(dx) / moon_r
					var v := float(dy) / moon_r
					var r2 := u * u + v * v
					if r2 > 1.0:
						continue
					var lit := Calendar.moon_lit_at(u, v, moon_phase)
					var cell_col: Color
					if lit > 0.02:
						var is_maria := ((dx + 2) * (dx + 2) + (dy + 2) * (dy + 2) <= 4) \
							or ((dx - 2) * (dx - 2) + (dy + 1) * (dy + 1) <= 3) \
							or ((dx + 1) * (dx + 1) + (dy - 3) * (dy - 3) <= 3)
						if r2 > 0.68 and lit > 0.34:
							cell_col = moon_hi
						elif is_maria:
							cell_col = moon_maria
						else:
							cell_col = moon_mid
					else:
						cell_col = moon_earth_rim if r2 > 0.78 else moon_dark
					draw_rect(Rect2(moon_cx + float(dx) * mp, moon_cy + float(dy) * mp, mp, mp), cell_col)

		# Diagonal stepped pixel shooting meteors on clear New Moon nights!
		var meteor_str := clampf(phenomena.y, 0.0, 1.0)
		if meteor_str > 0.05:
			for m_i in 2:
				var cyc := fposmod(elapsed * 0.24 + float(m_i) * 0.52, 1.0) if motion_enabled else (0.28 + float(m_i) * 0.14)
				var gate := smoothstep(0.05, 0.16, cyc) * (1.0 - smoothstep(0.55, 0.72, cyc))
				if gate <= 0.02:
					continue
				var x0 := floorf((s.x * (0.20 + float(m_i) * 0.48) + cyc * 130.0) / mp) * mp
				var y0 := floorf((h_y * (0.14 + float(m_i) * 0.09) + cyc * 48.0) / mp) * mp
				var head_a := clampf(star_a * meteor_str * gate, 0.0, 1.0)
				draw_rect(Rect2(x0, y0, mp, mp), Color(1.0, 0.99, 0.90, head_a))
				var glint_col := Color(0.96, 0.98, 1.0, head_a * 0.48)
				draw_rect(Rect2(x0 - mp, y0, mp, mp), glint_col)
				draw_rect(Rect2(x0 + mp, y0, mp, mp), glint_col)
				draw_rect(Rect2(x0, y0 - mp, mp, mp), glint_col)
				draw_rect(Rect2(x0, y0 + mp, mp, mp), glint_col)
				for seg in range(1, 13):
					var f_seg := pow(1.0 - float(seg) / 13.0, 1.15)
					var px_m := floorf((x0 - float(seg) * 2.6) / mp) * mp
					var py_m := floorf((y0 - float(seg) * 1.15) / mp) * mp
					var col_m := Color(0.95, 0.98, 1.0, head_a * f_seg * 0.88)
					draw_rect(Rect2(px_m, py_m, mp, mp), col_m)
	else:
		# Moving pixel Sun tracking strict astronomical (sun_x, sun_alt) + low-angle golden warmth!
		var precip_veil := 0.0 if phenomena.x > 0.45 else clampf((rain_rate + snow_rate) * 0.62, 0.0, 0.92)
		var sun_vis := smoothstep(-0.04, 0.08, sun_alt) * clampf(1.0 - dark * 1.65, 0.0, 1.0) * (1.0 - clampf((mist - 0.55) * 0.72, 0.0, 0.88)) * (1.0 - precip_veil)
		var low_sun := 1.0 - smoothstep(0.08, 0.55, maxf(sun_alt, 0.0))
		if sun_vis > 0.02:
			# Circular 2px pixel-grid Sun disc & concentric stepped corona (harmonizes seamlessly with the 2px circular moon!)
			var sun_cx := floorf(s.x * sun_x_n / mp) * mp
			var sun_cy := floorf((18.0 + (1.0 - clampf(sun_alt, 0.0, 1.0)) * (sky_usable_h - 32.0)) / mp) * mp
			var sun_tint := Color(1.0, 0.96, 0.84).lerp(Color(1.0, 0.74, 0.42), low_sun * 0.75)
			var sun_rim := sun_tint.lerp(Color(1.0, 0.86, 0.56), 0.35)
			var sun_outer_c := Color(sun_tint.r, sun_tint.g, sun_tint.b, (0.065 + 0.045 * low_sun) * sun_vis)
			var sun_inner_c := Color(sun_tint.r, sun_tint.g, sun_tint.b, (0.145 + 0.075 * low_sun) * sun_vis)
			for dy in range(-13, 14):
				for dx in range(-13, 14):
					var d2 := float(dx * dx + dy * dy)
					if d2 <= 30.0:
						var col_s := Color(1.0, 0.99, 0.92, 0.95 * sun_vis) if d2 <= 14.0 else Color(sun_rim.r, sun_rim.g, sun_rim.b, 0.88 * sun_vis)
						draw_rect(Rect2(sun_cx + float(dx) * mp, sun_cy + float(dy) * mp, mp, mp), col_s)
					elif d2 <= 74.0:
						draw_rect(Rect2(sun_cx + float(dx) * mp, sun_cy + float(dy) * mp, mp, mp), sun_inner_c)
					elif d2 <= 152.0:
						draw_rect(Rect2(sun_cx + float(dx) * mp, sun_cy + float(dy) * mp, mp, mp), sun_outer_c)
			# Feathered 3-pass soft-edge oblique Tyndall sunbeams angled from the live solar position!
			if rain_rate < 0.95 and snow_rate < 0.40:
				var slant_px := clampf(-(sun_x_n - 0.5) * 2.0 / maxf(0.30, maxf(sun_alt, 0.0) + 0.16), -1.4, 1.4) * (h_y * 0.46)
				var beam_base := (0.018 + 0.016 * low_sun) * sun_vis * (1.0 - clampf(rain_rate * 0.35, 0.0, 0.5))
				var y_bot := h_y - 52.0
				for bi in 3:
					var bx_top := s.x * (0.20 + float(bi) * 0.28) - slant_px * 0.42
					var bw := 54.0 + float(bi % 2) * 24.0
					for layer_i in 3:
						var expand := float(2 - layer_i) * 18.0
						var la := beam_base * (0.45 if layer_i == 0 else (0.75 if layer_i == 1 else 1.0))
						var top_c := Color(sun_tint.r, sun_tint.g, sun_tint.b, la)
						var bot_c := Color(sun_tint.r, sun_tint.g, sun_tint.b, la * 0.12)
						draw_polygon(
							PackedVector2Array([
								Vector2(bx_top - expand, 0.0),
								Vector2(bx_top + bw + expand, 0.0),
								Vector2(bx_top + bw + expand + slant_px, y_bot),
								Vector2(bx_top - expand + slant_px, y_bot),
							]),
							PackedColorArray([top_c, top_c, bot_c, bot_c])
						)
		# Translucent chalk-pale daytime moon (白昼淡月) when quarter/gibbous moon sits above daytime horizon!
		var day_moon_a := smoothstep(0.06, 0.24, moon_alt) * smoothstep(0.14, 0.42, moon_illumination) * (1.0 - clampf(mist * 0.65, 0.0, 0.9)) * (1.0 - clampf(rain_rate * 0.5, 0.0, 0.9))
		if day_moon_a > 0.04:
			var dm_r := 7.0
			for dy in range(-7, 8):
				for dx in range(-7, 8):
					var u := float(dx) / dm_r
					var v := float(dy) / dm_r
					if u * u + v * v > 1.0:
						continue
					if Calendar.moon_lit_at(u, v, moon_phase) > 0.04:
						draw_rect(Rect2(moon_cx + float(dx) * mp, moon_cy + float(dy) * mp, mp, mp), Color(0.95, 0.97, 1.0, 0.30 * day_moon_a))

	# Continuous gap-free stepped-pixel post-shower rainbow arc rising gently behind the cedar grove!
	var rb_str := clampf(phenomena.x, 0.0, 1.0) * (1.0 - smoothstep(0.35, 0.62, dark))
	if rb_str > 0.04:
		var rb_cx := s.x * 0.54
		var rb_cy := h_y + 14.0
		var rb_outer := minf(s.x * 0.35, h_y * 0.93)
		var rb_thick := p * 7.5
		var rb_inner := maxf(p * 4.0, rb_outer - rb_thick)
		var rb_colors: Array[Color] = [
			Color("e67367"), Color("f0a95b"), Color("ebd975"),
			Color("7fc48a"), Color("6baad9"), Color("8f7bc9"),
		]
		var y_min := maxf(0.0, floorf((rb_cy - rb_outer) / p) * p)
		var y_max := floorf((h_y - 46.0) / p) * p
		var gy := y_min
		while gy <= y_max:
			var dy := (gy + p * 0.5) - rb_cy
			var dy2 := dy * dy
			if dy2 < rb_outer * rb_outer:
				var dx_out := sqrt(rb_outer * rb_outer - dy2) * 1.24
				var dx_in := sqrt(rb_inner * rb_inner - dy2) * 1.24 if absf(dy) < rb_inner else 0.0
				var horizon_fade := smoothstep(h_y - 46.0, h_y - 110.0, gy)
				var spans: Array[Vector2] = []
				if dx_in <= 0.5:
					spans.append(Vector2(rb_cx - dx_out, rb_cx + dx_out))
				else:
					spans.append(Vector2(rb_cx - dx_out, rb_cx - dx_in))
					spans.append(Vector2(rb_cx + dx_in, rb_cx + dx_out))
				for sp_v in spans:
					var gx := maxf(0.0, floorf(sp_v.x / p) * p)
					var gx_end := minf(s.x - p, ceilf(sp_v.y / p) * p)
					while gx <= gx_end:
						var rx_n := ((gx + p * 0.5) - rb_cx) / 1.24
						var rad := sqrt(rx_n * rx_n + dy2)
						if rad >= rb_inner and rad <= rb_outer:
							var t_b := clampf((rb_outer - rad) / rb_thick, 0.0, 0.9999)
							var b_idx := int(floor(t_b * float(rb_colors.size())))
							var edge_a := sin(t_b * PI)
							var bc: Color = rb_colors[b_idx]
							bc.a = rb_str * horizon_fade * lerpf(0.14, 0.34, edge_a)
							draw_rect(Rect2(gx, gy, p, p), bc)
						gx += p
			gy += p

	var cloud_col: Color = Color("e2dec9") if dark < 0.45 else Color("2b3952")
	var cloud_hi: Color = Color("f4efe0") if dark < 0.45 else Color("3a4b68")
	cloud_col = cloud_col.lerp(Color("d9946e"), dusk * 0.65)
	cloud_hi = cloud_hi.lerp(Color("f4ba8c"), dusk * 0.65)
	cloud_col.a = 0.42 if dark < 0.45 else 0.30
	cloud_hi.a = 0.52 if dark < 0.45 else 0.38
	var drift := fposmod(elapsed * 4.0, s.x + 120.0) if motion_enabled else 0.0
	_draw_pixel_cloud(Vector2(fposmod(s.x * 0.24 + drift, s.x + 80.0) - 40.0, h_y * 0.24), p, cloud_col, cloud_hi)
	_draw_pixel_cloud(Vector2(fposmod(s.x * 0.78 + drift * 0.7, s.x + 80.0) - 40.0, h_y * 0.16), p, cloud_col, cloud_hi)

	# 3. Three-layer misty distant mountain ridge + close-range cedar grove behind the tiled compound wall (瓦塀).
	var ridge_far := sky_bot.lerp(Color("4b6166").lerp(Color("243045"), dark * 0.82), 0.42)
	var rx_m := 0.0
	while rx_m < s.x:
		var u := rx_m / maxf(s.x, 1.0)
		var mh := floorf((44.0 + sin(u * TAU * 1.6 + 0.4) * 20.0 + cos(u * TAU * 3.8 + 1.1) * 10.0) / p) * p
		if mh > 0.0:
			draw_rect(Rect2(rx_m, h_y - 56.0 - mh, p, mh + 6.0), ridge_far)
		rx_m += p
	var grove_back_day: Color = [Color("3a5343"), Color("2f4b3b"), Color("594433"), Color("3c4b55")][season]
	var grove_front_day: Color = [Color("2d4235"), Color("233b2e"), Color("463427"), Color("2f3b43")][season]
	var grove_back: Color = grove_back_day.lerp(Color("3c2c2c"), dusk * 0.55).lerp(Color("222e3d"), dark * 0.80)
	var grove_front: Color = grove_front_day.lerp(Color("2f2122"), dusk * 0.55).lerp(Color("1b2532"), dark * 0.82)
	_draw_canopy_silhouettes(s, h_y - 56.0, p, grove_back, grove_front)
	_draw_courtyard_trees(s, h_y, dark, dusk)
	_draw_courtyard_sky_occasions(s, h_y, dark, dusk, p)
	_draw_compound_wall(s, h_y, dark, dusk)
	_draw_courtyard_wall_occasions(s, h_y, dark, dusk, p)

	# 4. Crisp pixel-art courtyard terrace ground (mossy grass verge along wall base + packed earth courtyard).
	var grass_day: Color = [Color("596d49"), Color("4a6540"), Color("786440"), Color("6b787d")][season]
	var grass_col: Color = grass_day.lerp(Color("4c3d32"), dusk * 0.52).lerp(Color("2f3932"), dark * 0.74)
	var grass_hi := grass_col.lightened(0.14)
	var earth_top_day := Color("6e5f4a").lerp(Color("686c70"), float(season == 3) * 0.42)
	var earth_mid_day := Color("524535").lerp(Color("4b4f54"), float(season == 3) * 0.35)
	var earth_bot_day := Color("392f24").lerp(Color("323539"), float(season == 3) * 0.30)

	var earth_top: Color = earth_top_day.lerp(Color("5d4333"), dusk * 0.48).lerp(Color("443b32"), dark * 0.74)
	var earth_mid: Color = earth_mid_day.lerp(Color("443227"), dusk * 0.48).lerp(Color("372f28"), dark * 0.76)
	var earth_bot: Color = earth_bot_day.lerp(Color("2e211a"), dusk * 0.45).lerp(Color("2c251f"), dark * 0.78)
	if wetness > 0.05:
		earth_top = earth_top.darkened(wetness * 0.22)
		earth_mid = earth_mid.darkened(wetness * 0.24)
		earth_bot = earth_bot.darkened(wetness * 0.22)
	if snow_depth > 0.05:
		var snow_g := Color("d7e0e5").lerp(Color("526580"), dark * 0.68)
		earth_top = earth_top.lerp(snow_g, snow_depth * 0.75)
		earth_mid = earth_mid.lerp(snow_g.darkened(0.08), snow_depth * 0.68)
		earth_bot = earth_bot.lerp(snow_g.darkened(0.16), snow_depth * 0.58)
	elif frost > 0.05:
		var frost_g := Color("d0e4ee").lerp(Color("566e88"), dark * 0.62)
		grass_col = grass_col.lerp(frost_g, frost * 0.52)
		grass_hi = grass_hi.lerp(Color("e8f5fa"), frost * 0.55)
		earth_top = earth_top.lerp(frost_g, frost * 0.24)

	draw_rect(Rect2(0.0, h_y - 2.0, s.x, 3.0), Color(0.11, 0.08, 0.05, 0.34))
	draw_rect(Rect2(0.0, h_y, s.x, 10.0), grass_col)
	var gx := 0.0
	var g_idx := 0
	while gx < s.x:
		if g_idx % 3 == 0:
			draw_rect(Rect2(gx, h_y - 4.0, 4.0, 4.0), grass_col)
			draw_rect(Rect2(gx, h_y, 4.0, 4.0), grass_hi)
		elif g_idx % 5 == 1:
			draw_rect(Rect2(gx, h_y + 6.0, 4.0, 4.0), earth_top)
		gx += 8.0
		g_idx += 1

	var g_y0 := h_y + 10.0
	var g_y1 := floorf(lerpf(g_y0, s.y, 0.36) / p) * p
	var g_y2 := floorf(lerpf(g_y0, s.y, 0.70) / p) * p
	draw_rect(Rect2(0.0, g_y0, s.x, maxf(0.0, g_y1 - g_y0)), earth_top)
	draw_rect(Rect2(0.0, g_y1, s.x, maxf(0.0, g_y2 - g_y1)), earth_mid)
	draw_rect(Rect2(0.0, g_y2, s.x, maxf(0.0, s.y - g_y2)), earth_bot)

	# 4a. Dynamic solar-angle cast ground shadows stretching opposite the sun (long morning/evening, crisp short noon)!
	var shadow_vis := smoothstep(0.02, 0.16, sun_alt) * (1.0 - smoothstep(0.35, 0.65, dark)) * (1.0 - clampf(mist * 0.55, 0.0, 0.85)) * (1.0 - clampf(rain_rate * 0.45, 0.0, 0.75))
	if shadow_vis > 0.03:
		var sh_skew := clampf(-(sun_x_n - 0.5) * 2.0 / maxf(0.28, sun_alt + 0.16), -1.55, 1.55) * 46.0
		var sh_len := clampf(16.0 / maxf(0.24, sun_alt + 0.14), 10.0, 52.0)
		var sh_col := Color(0.09, 0.08, 0.12, 0.16 * shadow_vis)
		# Compound wall directional ground shadow strip
		draw_rect(Rect2(0.0, h_y + 2.0, s.x, clampf(sh_len * 0.34, 4.0, 18.0)), Color(0.09, 0.08, 0.12, 0.12 * shadow_vis))
		# Directional skewed cast shadows behind the 3 courtyard buildings (storehouse, HQ hall, tea house)
		for b_span: Vector2 in [Vector2(0.07, 0.22), Vector2(0.39, 0.61), Vector2(0.78, 0.93)]:
			var bx0: float = s.x * b_span.x
			var bx1: float = s.x * b_span.y
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx0, h_y + 4.0),
				Vector2(bx1, h_y + 4.0),
				Vector2(bx1 + sh_skew, h_y + 4.0 + sh_len),
				Vector2(bx0 + sh_skew, h_y + 4.0 + sh_len),
			]), sh_col)

	# 4b. Organic gentle raked karesansui gravel ripples + corner mossy garden stone clusters (景石)
	var rake_hi := earth_top.lightened(0.07)
	var rake_lo := earth_mid.darkened(0.10)
	var ry_rake := g_y0 + 10.0
	var rake_idx := 0
	while ry_rake < s.y - 66.0:
		var band_col := rake_hi if rake_idx % 2 == 0 else rake_lo
		band_col.a = 0.28 if snow_depth < 0.4 else 0.12
		# Subtle wavy pixel-stepped karesansui groove instead of rigid ruler straight lines
		var seg_x := 0.0
		while seg_x < s.x:
			var wave_y := roundf(sin(seg_x * 0.025 + float(rake_idx) * 0.7) * 1.5) * 2.0
			draw_rect(Rect2(seg_x, ry_rake + wave_y, 28.0, 2.0), band_col)
			seg_x += 32.0
		ry_rake += 10.0 if ry_rake < g_y1 else 12.0
		rake_idx += 1

	# Mossy garden boulder accents tucked along far-left & far-right foreground garden margins
	var rock_dk := Color("46433e").darkened(dark * 0.45)
	var rock_md := Color("69645b").darkened(dark * 0.40)
	var rock_hi := Color("8e877a").darkened(dark * 0.36)
	var moss_r := grass_col.lightened(0.08)
	for cluster in [Vector2(34.0, g_y0 + 44.0), Vector2(s.x - 52.0, g_y0 + 48.0)]:
		var cx_r := floorf(cluster.x / 2.0) * 2.0
		var cy_r := floorf(cluster.y / 2.0) * 2.0
		draw_rect(Rect2(cx_r - 18.0, cy_r + 4.0, 36.0, 4.0), Color(0.06, 0.04, 0.02, 0.28))
		draw_rect(Rect2(cx_r - 14.0, cy_r - 6.0, 22.0, 12.0), rock_dk)
		draw_rect(Rect2(cx_r - 12.0, cy_r - 8.0, 18.0, 10.0), rock_md)
		draw_rect(Rect2(cx_r - 10.0, cy_r - 8.0, 12.0, 4.0), rock_hi)
		draw_rect(Rect2(cx_r - 12.0, cy_r - 2.0, 8.0, 4.0), moss_r)
		draw_rect(Rect2(cx_r + 6.0, cy_r - 2.0, 12.0, 8.0), rock_dk)
		draw_rect(Rect2(cx_r + 8.0, cy_r - 4.0, 8.0, 6.0), rock_md)

	var pebble_hi := earth_top.lightened(0.16)
	var pebble_lo := earth_bot.darkened(0.22)
	var petal_col: Color = [Color("e2b2b0"), Color("6f8d58"), Color("b86730"), Color("d5dde0")][season]
	petal_col = petal_col.darkened(dark * 0.45)
	for i in 56:
		var rx := fposmod(sin(float(i) * 41.3 + 7.1) * 19381.4, 1.0)
		var ry := fposmod(sin(float(i) * 73.7 + 2.3) * 11427.9, 1.0)
		var px := floorf((rx * s.x) / p) * p
		var py := floorf((g_y0 + 4.0 + ry * maxf(8.0, s.y - g_y0 - 72.0)) / p) * p
		if i % 5 == 0:
			draw_rect(Rect2(px, py, p, p * 0.5), petal_col)
		elif i % 2 == 0:
			draw_rect(Rect2(px, py, p * 1.5, p * 0.5), pebble_hi)
		else:
			draw_rect(Rect2(px, py, p, p * 0.5), pebble_lo)

	# 4c. Subtle seasonal drifting courtyard atmosphere (spring sakura petals, summer dusk fireflies, autumn maple leaves)
	var t_atmo := elapsed if motion_enabled else 0.35
	if season == 0 or season == 2:
		var leaf_c := Color("f2bcc6") if season == 0 else Color("d96b38")
		leaf_c = leaf_c.lerp(Color("7b6478"), dark * 0.52)
		for i in 14:
			var ph := fposmod(t_atmo * (0.045 + fposmod(float(i) * 0.017, 0.03)) + float(i) * 0.13, 1.0)
			var lx := floorf(fposmod(float(i) * 89.0 + ph * (120.0 + wind * 80.0) + sin(t_atmo * 1.8 + float(i)) * 18.0, s.x) / 2.0) * 2.0
			var ly := floorf(lerpf(h_y * 0.28, s.y - 76.0, ph) / 2.0) * 2.0
			draw_rect(Rect2(lx, ly, 4.0, 2.0), Color(leaf_c.r, leaf_c.g, leaf_c.b, sin(ph * PI) * 0.72))
	elif clampf(phenomena.w, 0.0, 1.0) > 0.04 or (season == 1 and (dark > 0.25 or dusk > 0.25) and rain_rate < 0.05):
		var ff_str := clampf(phenomena.w, 0.0, 1.0)
		var glow_a := ff_str if ff_str > 0.04 else maxf(dark, dusk) * 0.65
		for fi in 16:
			var u0 := fposmod(sin(float(fi) * 31.7 + 1.1) * 43758.5453, 1.0)
			var v0 := fposmod(sin(float(fi) * 67.3 + 2.9) * 19381.4, 1.0)
			var ph := float(fi) * 1.43
			var sp := 0.65 + fposmod(float(fi) * 0.37, 0.75)
			var pulse := pow(maxf(0.0, 0.5 + 0.5 * sin(t_atmo * (1.7 + sp) + ph)), 2.0) if motion_enabled else (0.55 + 0.45 * sin(ph))
			if pulse < 0.10:
				continue
			var fx := floorf((s.x * (0.06 + u0 * 0.88) + sin(t_atmo * 0.6 * sp + ph) * 22.0) / 2.0) * 2.0
			var fy := floorf((h_y - 42.0 + v0 * maxf(64.0, s.y - h_y - 80.0) + cos(t_atmo * 0.85 * sp + ph) * 10.0) / 2.0) * 2.0
			draw_rect(Rect2(fx - 2.0, fy - 2.0, 6.0, 6.0), Color(0.84, 0.98, 0.42, glow_a * pulse * 0.22))
			draw_rect(Rect2(fx, fy, 2.0, 2.0), Color(0.96, 1.0, 0.70, glow_a * pulse * 0.95))

	# 5. Live courtyard rain streaks (sunlit gold in sunshower!), snowfall, dense fog banks & sparkling hoarfrost motes!
	var t := elapsed if motion_enabled else 0.0
	if mist > 0.35:
		var fog_str := clampf((mist - 0.35) / 1.45, 0.0, 1.0)
		var fog_col := Color("dde5e4").lerp(Color("4c5c70"), dark * 0.72)
		var fog_drift := fposmod(t * (10.0 + absf(wind) * 28.0), s.x + 320.0)
		# Soft atmospheric horizon wash + multi-tiered stepped-pixel fog ribbons (zero hard rectangular boxes!)
		draw_rect(Rect2(0.0, 0.0, s.x, h_y + 18.0), Color(fog_col.r, fog_col.g, fog_col.b, fog_str * 0.24))
		for fi in 5:
			var fy := floorf((h_y - 84.0 + float(fi) * 32.0) / p) * p
			var fh := floorf((22.0 + float(fi % 2) * 10.0) / p) * p
			var fa := fog_str * (0.11 + 0.045 * float(fi % 3))
			draw_rect(Rect2(0.0, fy, s.x, fh), Color(fog_col.r, fog_col.g, fog_col.b, fa))
			draw_rect(Rect2(0.0, fy + p, s.x, maxf(p, fh - p * 2.0)), Color(fog_col.r, fog_col.g, fog_col.b, fa * 0.55))
			# Feathered 3-tier drifting pixel fog wisp (tapered ends, zero sharp vertical edge)
			var wisp_x := floorf((fposmod(float(fi) * 290.0 + fog_drift * (0.55 + float(fi) * 0.14), s.x + 300.0) - 260.0) / p) * p
			draw_rect(Rect2(wisp_x, fy + p, 240.0, maxf(p, fh - p)), Color(fog_col.r, fog_col.g, fog_col.b, fa * 0.35))
			draw_rect(Rect2(wisp_x + 28.0, fy, 184.0, fh), Color(fog_col.r, fog_col.g, fog_col.b, fa * 0.45))
			draw_rect(Rect2(wisp_x + 60.0, fy - p, 120.0, fh), Color(fog_col.r, fog_col.g, fog_col.b, fa * 0.40))
	if frost > 0.08:
		var wall_top_f := floorf((h_y - 56.0) / p) * p
		for wi in 18:
			var wx_f := floorf((float(wi) + 0.5) / 18.0 * s.x / 2.0) * 2.0
			var wtwk := 0.40 + 0.60 * sin(t * (2.2 + float(wi % 4) * 0.5) + float(wi) * 1.6) if motion_enabled else 0.70
			if wtwk > 0.52:
				draw_rect(Rect2(wx_f, wall_top_f + 4.0, 2.0, 2.0), Color(0.92, 0.98, 1.0, frost * wtwk * 0.80))
		for ki in 26:
			var kx := fposmod(sin(float(ki) * 41.3 + 2.1) * 43758.5, 1.0)
			var ky := fposmod(sin(float(ki) * 83.7 + 4.9) * 19381.4 - t * 0.03, 1.0)
			var twk := 0.45 + 0.55 * sin(t * (2.5 + float(ki % 5) * 0.6) + float(ki) * 1.9) if motion_enabled else (0.55 + 0.45 * sin(float(ki) * 1.7))
			if twk < 0.35:
				continue
			var fx_k := floorf((kx * s.x + sin(t * 0.9 + float(ki)) * 6.0) / 2.0) * 2.0
			var fy_k := floorf((h_y * 0.30 + ky * (s.y - h_y * 0.30 - 74.0)) / 2.0) * 2.0
			draw_rect(Rect2(fx_k, fy_k, 2.0, 2.0), Color(0.88, 0.97, 1.0, frost * twk * 0.78))
	if rain_rate > 0.05:
		var drops := clampi(int(22.0 + rain_rate * 26.0), 18, 86)
		var is_sunshower := dark < 0.45 and phenomena.x > 0.45 and rain_rate < 1.25
		if is_sunshower:
			# Delicate diagonal warm sunlit shafts slanting behind sunshower raindrops
			var shaft_a := clampf((0.45 - dark) * 0.22, 0.04, 0.11)
			for si in 3:
				var sx0 := s.x * (0.18 + float(si) * 0.28)
				var poly := PackedVector2Array([
					Vector2(sx0, 0.0), Vector2(sx0 + 46.0, 0.0),
					Vector2(sx0 + 132.0, s.y), Vector2(sx0 + 68.0, s.y),
				])
				draw_colored_polygon(poly, Color(1.0, 0.93, 0.68, shaft_a))
		var rain_col := Color(0.98, 0.91, 0.68, clampf(0.32 + rain_rate * 0.14, 0.32, 0.62)) if is_sunshower else Color(0.76, 0.85, 0.92, clampf(0.24 + rain_rate * 0.14, 0.24, 0.58))
		var slant := wind * 14.0
		for i in drops:
			var rx := fposmod(sin(float(i) * 43.1 + 3.7) * 43758.5, 1.0)
			var ry := fposmod(sin(float(i) * 71.9 + 1.3) * 19381.4 + t * (1.2 + fposmod(float(i) * 0.17, 0.6)), 1.0)
			var x0 := fposmod(rx * s.x + ry * slant * 8.0, s.x)
			var y0 := ry * s.y
			draw_line(Vector2(x0, y0), Vector2(x0 + slant * 0.35, y0 + 10.0 + rain_rate * 3.0), rain_col, 1.5)
	if snow_rate > 0.05:
		var flakes := clampi(int(24.0 + snow_rate * 28.0), 20, 92)
		var flake_col := Color(0.95, 0.97, 0.99, clampf(0.50 + snow_rate * 0.16, 0.50, 0.88))
		for i in flakes:
			var rx := fposmod(sin(float(i) * 29.3 + 5.1) * 43758.5, 1.0)
			var ry := fposmod(sin(float(i) * 53.7 + 2.1) * 19381.4 + t * (0.14 + fposmod(float(i) * 0.11, 0.12)), 1.0)
			var fx := floorf(fposmod(rx * s.x + sin(t * 1.4 + float(i)) * 12.0 + t * wind * 32.0, s.x) / 2.0) * 2.0
			var fy := floorf((ry * s.y) / 2.0) * 2.0
			var sz := 4.0 if (i % 4 == 0 and snow_rate > 1.2) else 2.0
			draw_rect(Rect2(fx, fy, sz, sz), flake_col)


func _draw_courtyard_sky_occasions(s: Vector2, h_y: float, dark: float, dusk: float, p: float) -> void:
	var occ := festival_id if not festival_id.is_empty() else event_id
	var t := elapsed if motion_enabled else 0.35
	match occ:
		"summer_matsuri", "new_years_eve":
			# Multi-layered Chrysanthemum, Golden Willow & Double-Ring Pixel Fireworks!
			if dark >= 0.20 and rain_rate < 1.5:
				var vis := smoothstep(0.20, 0.58, dark)
				var pal: Array[Color] = [Color("ff6654"), Color("ffd85e"), Color("6bcaff"), Color("ff92c2"), Color("8ef09c")]
				if occ == "new_years_eve":
					pal = [Color("ffd966"), Color("ff5c42"), Color("fff2c4"), Color("ff9e42")]
				for bi in range(5):
					var cyc := fposmod(t * (0.32 + float(bi % 3) * 0.05) + float(bi) * 0.21, 1.0) if motion_enabled else (0.38 + float(bi % 3) * 0.14)
					var cx := floorf(s.x * (0.12 + float(bi) * 0.19) / 2.0) * 2.0
					var cy := floorf(h_y * (0.20 + float(bi % 2) * 0.16) / 2.0) * 2.0
					var col: Color = pal[bi % pal.size()]
					var col2: Color = pal[(bi + 1) % pal.size()]
					if cyc > 0.18:
						var burst := (cyc - 0.18) / 0.82
						var fade := (1.0 - smoothstep(0.42, 1.0, burst)) * vis
						if fade > 0.04:
							var rad := ease(burst, 0.45) * (66.0 if bi % 2 == 1 else 54.0)
							draw_circle(Vector2(cx, cy), rad * 0.92, Color(col.r, col.g, col.b, fade * 0.16))
							for ray in range(14):
								var ang := TAU * float(ray) / 14.0 + float(bi) * 0.25
								var droop := burst * burst * (26.0 if bi % 2 == 1 else 16.0)
								var px := floorf((cx + cos(ang) * rad) / 2.0) * 2.0
								var py := floorf((cy + sin(ang) * rad + droop) / 2.0) * 2.0
								draw_rect(Rect2(px, py, 4.0, 4.0), Color(col.r, col.g, col.b, fade))
								var px2 := floorf((cx + cos(ang) * rad * 0.62) / 2.0) * 2.0
								var py2 := floorf((cy + sin(ang) * rad * 0.62 + droop * 0.6) / 2.0) * 2.0
								draw_rect(Rect2(px2, py2, 2.5, 2.5), Color(col2.r, col2.g, col2.b, fade * 0.84))
		"lantern_night":
			# 3-Depth Sea of Glowing Golden Sky Lanterns rising over the compound!
			var vis := smoothstep(0.12, 0.52, dark) if dark >= 0.12 else 0.46
			for fi in range(14):
				var cyc := fposmod(t * (0.025 + float(fi % 3) * 0.009) + float(fi) * 0.08, 1.0)
				var lx := floorf((s.x * (0.05 + float(fi) * 0.068) + wind * cyc * 24.0) / 2.0) * 2.0
				var ly := floorf(lerpf(h_y - 54.0, 14.0, cyc) / 2.0) * 2.0
				var la := sin(cyc * PI) * vis * 0.65
				if la > 0.04:
					draw_circle(Vector2(lx + 2.0, ly + 2.0), 7.0, Color(1.0, 0.72, 0.28, la * 0.22))
					draw_rect(Rect2(lx, ly, 4.0, 5.0), Color(0.98, 0.70, 0.30, la))
			for li in range(12):
				var cyc := fposmod(t * (0.042 + float(li % 3) * 0.015) + float(li) * 0.095, 1.0)
				var lx := floorf((s.x * (0.06 + float(li) * 0.082) + sin(t * 0.8 + float(li) * 1.7) * 18.0 + wind * cyc * 42.0) / 2.0) * 2.0
				var ly := floorf(lerpf(h_y - 46.0, 16.0, cyc) / 2.0) * 2.0
				var la := sin(cyc * PI) * vis
				if la > 0.05:
					draw_circle(Vector2(lx + 4.0, ly + 5.0), 16.0, Color(1.0, 0.68, 0.24, la * 0.22))
					draw_rect(Rect2(lx, ly, 8.0, 10.0), Color(0.95, 0.62, 0.24, la))
					draw_rect(Rect2(lx + 2.0, ly + 3.0, 4.0, 5.0), Color(1.0, 0.92, 0.68, la))
		"starlight_watch", "tanabata":
			# Sweeping Milky Way ribbon + Constellation lines + Shooting stars!
			var sa := smoothstep(0.18, 0.65, dark) if dark >= 0.18 else 0.35
			for mi in range(24):
				var u := float(mi) / 23.0
				var mx := lerpf(s.x * 0.04, s.x * 0.96, u)
				var my := lerpf(h_y * 0.44, h_y * 0.12, u) + sin(u * PI * 2.0) * 14.0
				draw_circle(Vector2(mx, my), 26.0, Color(0.56, 0.78, 1.0, sa * 0.055))
				var twk := 0.5 + 0.5 * sin(t * 2.4 + float(mi) * 1.9)
				draw_rect(Rect2(floorf(mx / 2.0) * 2.0, floorf(my / 2.0) * 2.0, 3.0, 3.0), Color(0.92, 0.97, 1.0, sa * twk * 0.85))
			if occ == "starlight_watch":
				var chain: Array[Vector2] = [
					Vector2(s.x * 0.22, h_y * 0.26), Vector2(s.x * 0.30, h_y * 0.20),
					Vector2(s.x * 0.38, h_y * 0.28), Vector2(s.x * 0.47, h_y * 0.21), Vector2(s.x * 0.56, h_y * 0.30),
				]
				for ci in range(chain.size() - 1):
					draw_line(chain[ci], chain[ci + 1], Color(0.76, 0.90, 1.0, sa * 0.30), 1.5)
				for pt: Vector2 in chain:
					draw_circle(pt, 9.0, Color(0.68, 0.88, 1.0, sa * 0.22))
					draw_rect(Rect2(pt.x - 2.0, pt.y - 2.0, 4.0, 4.0), Color(0.96, 0.99, 1.0, sa))
				var scyc := fposmod(t * 0.24, 1.0) if motion_enabled else 0.14
				if scyc < 0.28:
					var frac := scyc / 0.28
					var sx := lerpf(s.x * 0.58, s.x * 0.84, frac)
					var sy := lerpf(h_y * 0.10, h_y * 0.40, frac)
					draw_line(Vector2(sx, sy), Vector2(sx - 36.0, sy - 14.0), Color(0.95, 0.98, 1.0, sin(frac * PI) * sa * 0.88), 2.0)
		"mid_autumn":
			# Oversized luminous Harvest Moon halo + floating golden Osmanthus blossoms!
			var ma := maxf(smoothstep(0.14, 0.54, dark), dusk * 0.7)
			if ma > 0.08:
				var mp := Vector2(s.x * 0.76, h_y * 0.28)
				draw_circle(mp, 74.0, Color(1.0, 0.88, 0.52, ma * 0.12))
				draw_circle(mp, 42.0, Color(1.0, 0.92, 0.64, ma * 0.20))
				draw_circle(mp, 20.0, Color(1.0, 0.95, 0.76, ma * 0.92))
			for oi in range(28):
				var cyc := fposmod(t * (0.10 + float(oi % 3) * 0.03) + float(oi) * 0.14, 1.0)
				var ox := floorf(fposmod(float(oi) * 67.0 + cyc * 90.0 + sin(t * 1.8 + float(oi)) * 16.0, s.x) / 2.0) * 2.0
				var oy := floorf(lerpf(12.0, h_y + 40.0, cyc) / 2.0) * 2.0
				draw_rect(Rect2(ox, oy, 3.0, 3.0), Color(0.98, 0.82, 0.36, sin(cyc * PI) * 0.85))
		"hanami":
			# Abundant multi-depth Sakura Blossom Blizzard!
			for pi in range(36):
				var cyc := fposmod(t * (0.11 + float(pi % 4) * 0.03) + float(pi) * 0.13, 1.0)
				var px := floorf(fposmod(float(pi) * 53.0 + cyc * (120.0 + wind * 60.0) + sin(t * 2.0 + float(pi)) * 18.0, s.x) / 2.0) * 2.0
				var py := floorf(lerpf(8.0, h_y + 50.0, cyc) / 2.0) * 2.0
				var pc := Color("ffd6e2") if pi % 2 == 0 else Color("f5a4bc")
				draw_rect(Rect2(px, py, 4.0 if pi % 5 == 0 else 3.0, 2.5), Color(pc.r, pc.g, pc.b, sin(cyc * PI) * 0.88))
		"halloween":
			# Flapping bat silhouettes + eerie violet/amber ghost wisps!
			for bi in range(6):
				var cyc := fposmod(t * (0.07 + float(bi % 3) * 0.02) + float(bi) * 0.18, 1.0)
				var bx := lerpf(-20.0, s.x + 20.0, cyc)
				var by := h_y * (0.16 + float(bi % 3) * 0.12) + sin(t * 3.8 + float(bi) * 2.0) * 10.0
				var fl := 4.5 if sin(t * 10.0 + float(bi) * 2.1) > 0.0 else -3.0
				draw_line(Vector2(bx - 8.0, by - fl), Vector2(bx, by), Color(0.10, 0.07, 0.14, 0.88), 2.5)
				draw_line(Vector2(bx, by), Vector2(bx + 8.0, by - fl), Color(0.10, 0.07, 0.14, 0.88), 2.5)
			if dark > 0.15:
				for wi in range(10):
					var wx := s.x * (0.07 + float(wi) * 0.095) + sin(t * 0.9 + float(wi) * 2.1) * 24.0
					var wy := h_y * (0.34 + 0.22 * cos(t * 1.2 + float(wi) * 1.7))
					var wcol := Color("b484ff") if wi % 2 == 0 else Color("ffaa42")
					draw_circle(Vector2(wx, wy), 12.0, Color(wcol.r, wcol.g, wcol.b, dark * 0.26))
					draw_rect(Rect2(floorf(wx / 2.0) * 2.0, floorf(wy / 2.0) * 2.0, 4.0, 4.0), Color(wcol.r, wcol.g, wcol.b, dark * 0.92))
		"christmas":
			# Magical Night Sleigh silhouette + glittering holiday starlight snow!
			if dark > 0.22:
				var sl_u := fposmod(t * 0.03 + 0.30, 1.0) if motion_enabled else 0.72
				var sl_x := lerpf(s.x * 0.08, s.x * 0.92, sl_u)
				var sl_y := h_y * 0.22 + sin(sl_u * PI * 2.0) * 10.0
				var sa := smoothstep(0.22, 0.62, dark) * sin(sl_u * PI)
				if sa > 0.05:
					draw_circle(Vector2(sl_x, sl_y), 20.0, Color(1.0, 0.90, 0.60, sa * 0.18))
					draw_rect(Rect2(sl_x - 14.0, sl_y, 12.0, 5.0), Color(0.12, 0.10, 0.16, sa * 0.88))
					draw_rect(Rect2(sl_x + 4.0, sl_y - 2.0, 6.0, 4.0), Color(0.12, 0.10, 0.16, sa * 0.88))
					draw_rect(Rect2(sl_x + 14.0, sl_y - 3.0, 6.0, 4.0), Color(0.12, 0.10, 0.16, sa * 0.88))
					draw_rect(Rect2(sl_x + 19.0, sl_y - 2.0, 2.5, 2.5), Color(1.0, 0.34, 0.30, sa))
			for si in range(26):
				var cyc := fposmod(t * (0.09 + float(si % 4) * 0.02) + float(si) * 0.14, 1.0)
				var sx := floorf(fposmod(float(si) * 63.0 + sin(t * 1.4 + float(si)) * 14.0, s.x) / 2.0) * 2.0
				var sy := floorf(lerpf(8.0, h_y + 40.0, cyc) / 2.0) * 2.0
				var col := Color("fff4c2") if si % 4 == 0 else Color("f2f8ff")
				draw_rect(Rect2(sx, sy, 3.0, 3.0), Color(col.r, col.g, col.b, sin(cyc * PI) * 0.82))
		"new_year":
			# Japanese Kaku-dako kites soaring over courtyard + gold-leaf & crimson/ivory confetti!
			if dark < 0.52 and rain_rate < 0.20:
				var k_cols: Array[Color] = [Color("d94538"), Color("3c729e"), Color("e6b84c")]
				for ki in range(3):
					var kx := floorf((s.x * (0.20 + float(ki) * 0.30) + sin(t * 1.2 + float(ki) * 2.1) * 20.0) / 2.0) * 2.0
					var ky := floorf((h_y * (0.22 + float(ki % 2) * 0.12) + cos(t * 1.6 + float(ki)) * 7.0) / 2.0) * 2.0
					draw_line(Vector2(kx, ky + 10.0), Vector2(kx - 14.0, ky + 38.0), Color(0.95, 0.90, 0.80, 0.45), 1.5)
					draw_rect(Rect2(kx - 10.0, ky - 8.0, 20.0, 16.0), Color("1f1713"))
					draw_rect(Rect2(kx - 8.0, ky - 6.0, 16.0, 12.0), _tint_env(k_cols[ki], dark, dusk))
					draw_rect(Rect2(kx - 3.0, ky - 3.0, 6.0, 6.0), _tint_env(Color("faf4e6"), dark, dusk))
			var conf_c: Array[Color] = [Color("f5d26b"), Color("e04a3a"), Color("fff6e6")]
			for ci in range(22):
				var cyc := fposmod(t * (0.10 + float(ci % 4) * 0.025) + float(ci) * 0.16, 1.0)
				var cx := floorf(fposmod(float(ci) * 73.0 + sin(t * 1.7 + float(ci)) * 18.0, s.x) / 2.0) * 2.0
				var cy := floorf(lerpf(10.0, h_y + 30.0, cyc) / 2.0) * 2.0
				var cc: Color = conf_c[ci % conf_c.size()]
				draw_rect(Rect2(cx, cy, 3.0, 3.0), Color(cc.r, cc.g, cc.b, sin(cyc * PI) * 0.84))
		"bonfire_feast":
			# Rising warm feast embers over the courtyard!
			for ei in range(24):
				var cyc := fposmod(t * (0.24 + float(ei % 4) * 0.05) + float(ei) * 0.15, 1.0)
				var ex := floorf((s.x * (0.08 + fposmod(float(ei) * 0.19, 0.84)) + sin(t * 2.2 + float(ei)) * 18.0) / 2.0) * 2.0
				var ey := floorf(lerpf(h_y + 10.0, 18.0, cyc) / 2.0) * 2.0
				draw_rect(Rect2(ex, ey, 3.0, 3.0), Color(1.0, 0.74, 0.28, (1.0 - cyc) * 0.88))
		_:
			if occ.is_empty() and term_decor == "kite" and dark < 0.45 and rain_rate < 0.15:
				for ki in 2:
					var kx := floorf((s.x * (0.28 + float(ki) * 0.42) + sin(t * 1.2 + float(ki) * 2.0) * 16.0) / 2.0) * 2.0
					var ky := floorf((h_y * (0.26 + float(ki) * 0.08) + cos(t * 1.7 + float(ki)) * 6.0) / 2.0) * 2.0
					var kc := _tint_env(Color("d95342") if ki == 0 else Color("538eb8"), dark, 0.0)
					draw_line(Vector2(kx, ky + 8.0), Vector2(kx - 10.0, ky + 34.0), Color(0.95, 0.90, 0.80, 0.45), 1.5)
					draw_colored_polygon(PackedVector2Array([
						Vector2(kx, ky - 8.0), Vector2(kx + 7.0, ky), Vector2(kx, ky + 8.0), Vector2(kx - 7.0, ky)
					]), kc)
					draw_rect(Rect2(kx - 2.0, ky - 2.0, p, p), Color("faf2de"))


func _draw_courtyard_wall_occasions(s: Vector2, h_y: float, dark: float, dusk: float, p: float) -> void:
	var occ := festival_id if not festival_id.is_empty() else event_id
	var wall_top := h_y - 56.0
	var t := elapsed if motion_enabled else 0.35
	var lg_x := floorf(s.x * 0.295 / p) * p # Left open courtyard vista gap
	var rg_x := floorf(s.x * 0.715 / p) * p # Right open courtyard vista gap
	var cy := floorf((h_y + 10.0) / p) * p
	match occ:
		"christmas":
			# Left gap: Decorated Pine Tree + wrapped gifts; Right gap: Smiling Snowman + gift stack!
			draw_rect(Rect2(lg_x - 20.0, cy - 2.0, 40.0, 6.0), Color(0.06, 0.05, 0.04, 0.30))
			draw_rect(Rect2(lg_x - 4.0, cy - 12.0, 8.0, 12.0), _tint_env(Color("5c3d26"), dark, dusk))
			var pine_d := _tint_env(Color("224833"), dark, dusk)
			var pine_m := _tint_env(Color("316444"), dark, dusk)
			var pine_h := _tint_env(Color("528c61"), dark, dusk)
			for tr: Vector3 in [Vector3(48.0, 12.0, -22.0), Vector3(38.0, 12.0, -34.0), Vector3(28.0, 12.0, -46.0), Vector3(16.0, 12.0, -58.0)]:
				draw_rect(Rect2(lg_x - tr.x * 0.5, cy + tr.z, tr.x, tr.y), pine_d)
				draw_rect(Rect2(lg_x - tr.x * 0.5 + p, cy + tr.z, tr.x - p * 2.0, tr.y - p), pine_m)
				draw_rect(Rect2(lg_x - tr.x * 0.5 + p, cy + tr.z, tr.x * 0.45, p), pine_h)
			draw_circle(Vector2(lg_x, cy - 64.0), 18.0, Color(1.0, 0.88, 0.45, 0.24 + 0.28 * dark))
			draw_rect(Rect2(lg_x - 2.0, cy - 68.0, 4.0, 8.0), Color("fff4b8"))
			draw_rect(Rect2(lg_x - 4.0, cy - 66.0, 8.0, 4.0), Color("f5cc58"))
			var b_pts: Array[Vector2] = [Vector2(-12, -16), Vector2(10, -18), Vector2(-8, -30), Vector2(8, -28), Vector2(0, -42), Vector2(-4, -52)]
			var b_cols: Array[Color] = [Color("ff5c4d"), Color("ffe078"), Color("78dcff")]
			for bi in b_pts.size():
				var bp: Vector2 = Vector2(lg_x, cy) + b_pts[bi]
				var bc: Color = b_cols[bi % b_cols.size()]
				var blink := 0.65 + 0.35 * sin(t * 4.0 + float(bi) * 1.8)
				draw_circle(bp + Vector2(2.0, 2.0), 7.0, Color(bc.r, bc.g, bc.b, (0.18 + 0.28 * dark) * blink))
				draw_rect(Rect2(bp.x, bp.y, 4.0, 4.0), bc)
			draw_rect(Rect2(lg_x - 22.0, cy - 10.0, 12.0, 10.0), _tint_env(Color("c43b30"), dark, dusk))
			draw_rect(Rect2(lg_x - 17.0, cy - 10.0, 2.0, 10.0), _tint_env(Color("f5d26b"), dark, dusk))
			draw_rect(Rect2(lg_x + 10.0, cy - 8.0, 10.0, 8.0), _tint_env(Color("3c6e8f"), dark, dusk))
			draw_rect(Rect2(lg_x + 14.0, cy - 8.0, 2.0, 8.0), _tint_env(Color("f2ebe0"), dark, dusk))
			# Right gap: Snowman with red scarf + gift parcels
			var snow_c := _tint_env(Color("f4f8fc"), dark, dusk)
			draw_rect(Rect2(rg_x - 12.0, cy - 18.0, 22.0, 18.0), snow_c)
			draw_rect(Rect2(rg_x - 8.0, cy - 32.0, 14.0, 14.0), snow_c)
			draw_rect(Rect2(rg_x - 9.0, cy - 19.0, 16.0, 4.0), _tint_env(Color("cc3329"), dark, dusk))
			draw_rect(Rect2(rg_x + 3.0, cy - 26.0, 6.0, 3.0), Color("eb7d26"))
			draw_rect(Rect2(rg_x - 8.0, cy - 40.0, 14.0, 8.0), _tint_env(Color("3b4454"), dark, dusk))
			draw_rect(Rect2(rg_x + 14.0, cy - 12.0, 14.0, 12.0), _tint_env(Color("316444"), dark, dusk))
			draw_rect(Rect2(rg_x + 20.0, cy - 12.0, 2.0, 12.0), _tint_env(Color("f5d26b"), dark, dusk))
			# Evergreen pine garland + red holly bows & warm bulbs along wall coping
			var wx := 24.0
			var wi := 0
			while wx < s.x - 16.0:
				draw_rect(Rect2(wx - 10.0, wall_top + 12.0, 38.0, 6.0), pine_d)
				draw_rect(Rect2(wx - 4.0, wall_top + 14.0, 26.0, 3.0), pine_h)
				var c: Color = [Color("f25244"), Color("ffe078"), Color("5cd47c")][wi % 3]
				draw_circle(Vector2(wx + 2.0, wall_top + 17.0), 9.0, Color(c.r, c.g, c.b, 0.16 + 0.26 * dark))
				draw_rect(Rect2(wx, wall_top + 15.0, 4.0, 4.0), c)
				wx += 38.0
				wi += 1
		"new_year":
			# Twin grand Kadomatsu in left & right courtyard vistas + Shimenawa with Shide across wall!
			var bam := _tint_env(Color("5d8c52"), dark, dusk)
			var bam_h := _tint_env(Color("92bd79"), dark, dusk)
			var pine_c := _tint_env(Color("284e36"), dark, dusk)
			var straw := _tint_env(Color("cfa855"), dark, dusk)
			for kx: float in [lg_x, rg_x]:
				draw_rect(Rect2(kx - 12.0, cy - 16.0, 24.0, 16.0), straw)
				draw_rect(Rect2(kx - 12.0, cy - 10.0, 24.0, 3.0), _tint_env(Color("c43b2e"), dark, dusk))
				draw_rect(Rect2(kx - 16.0, cy - 26.0, 32.0, 12.0), pine_c)
				draw_rect(Rect2(kx - 9.0, cy - 44.0, 5.0, 22.0), bam)
				draw_rect(Rect2(kx - 2.0, cy - 54.0, 6.0, 32.0), bam_h)
				draw_rect(Rect2(kx + 5.0, cy - 40.0, 5.0, 18.0), bam)
			# Wall Shimenawa rope + white zigzag Shide every 68px
			draw_rect(Rect2(16.0, wall_top + 12.0, s.x - 32.0, 5.0), straw)
			var sx := 44.0
			while sx < s.x - 36.0:
				draw_rect(Rect2(sx, wall_top + 17.0, 5.0, 5.0), _tint_env(Color("faf4e6"), dark, dusk))
				draw_rect(Rect2(sx + 3.0, wall_top + 22.0, 5.0, 5.0), _tint_env(Color("faf4e6"), dark, dusk))
				draw_rect(Rect2(sx, wall_top + 27.0, 5.0, 5.0), _tint_env(Color("faf4e6"), dark, dusk))
				sx += 72.0
		"hanami":
			# Left gap: Crimson Nodate Tea Parasol + scarlet felt tea bench; Right gap: Komodaru Saké Barrels!
			draw_rect(Rect2(lg_x - 24.0, cy - 10.0, 48.0, 10.0), _tint_env(Color("b83534"), dark, dusk))
			draw_line(Vector2(lg_x + 6.0, cy - 8.0), Vector2(lg_x + 6.0, cy - 52.0), _tint_env(Color("5c3a22"), dark, dusk), 4.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(lg_x - 26.0, cy - 42.0), Vector2(lg_x + 6.0, cy - 60.0), Vector2(lg_x + 38.0, cy - 42.0)
			]), _tint_env(Color("c93832"), dark, dusk))
			# Right gap: Stacked woven saké barrels
			for bi in range(2):
				var bx := rg_x - 16.0 + float(bi) * 18.0
				draw_rect(Rect2(bx, cy - 22.0, 16.0, 22.0), _tint_env(Color("e6d4a8"), dark, dusk))
				draw_rect(Rect2(bx, cy - 14.0, 16.0, 4.0), _tint_env(Color("c43b2e"), dark, dusk))
			# Pink-white pedestal Bonbori lamps along wall coping
			var lx := 34.0
			while lx < s.x - 28.0:
				draw_circle(Vector2(lx + 4.0, wall_top - 10.0), 16.0, Color(0.98, 0.72, 0.80, 0.16 + 0.28 * dark))
				draw_rect(Rect2(lx + 3.0, wall_top - 4.0, 2.0, 10.0), _tint_env(Color("4c3222"), dark, dusk))
				draw_rect(Rect2(lx - 2.0, wall_top - 16.0, 12.0, 12.0), Color("f7c1d0"))
				draw_rect(Rect2(lx, wall_top - 14.0, 8.0, 8.0), Color("fff4f6"))
				lx += 82.0
		"tanabata":
			# Twin lush Tanabata Bamboo Wish Trees in BOTH courtyard gaps + wall Fukinagashi streamers!
			var bam := _tint_env(Color("3f7a48"), dark, dusk)
			var slips: Array[Color] = [Color("e65a50"), Color("f2cc5a"), Color("5ea6d9"), Color("f0a4b8"), Color("f7f2e4")]
			var sw := sin(t * 2.2) * 5.0 if motion_enabled else 0.0
			for ti in range(2):
				var tx: float = lg_x if ti == 0 else rg_x
				draw_line(Vector2(tx, cy), Vector2(tx + sw, cy - 64.0), bam, 4.0)
				for li in range(6):
					var ly := cy - 16.0 - float(li) * 8.0
					var lx := tx + (-12.0 if li % 2 == 0 else 6.0) + sw * (0.3 + float(li) * 0.12)
					draw_rect(Rect2(lx, ly, 6.0, 10.0), _tint_env(slips[(li + ti * 2) % slips.size()], dark, dusk))
			var fx := 40.0
			var fi := 0
			while fx < s.x - 32.0:
				var c: Color = slips[fi % slips.size()]
				draw_circle(Vector2(fx + 5.0, wall_top + 16.0), 12.0, Color(c.r, c.g, c.b, 0.14 + 0.24 * dark))
				draw_rect(Rect2(fx, wall_top + 11.0, 10.0, 10.0), c)
				draw_line(Vector2(fx + 2.0, wall_top + 21.0), Vector2(fx + 2.0 + sw * 0.6, wall_top + 44.0), c, 2.0)
				draw_line(Vector2(fx + 8.0, wall_top + 21.0), Vector2(fx + 8.0 + sw * 0.6, wall_top + 42.0), slips[(fi + 2) % slips.size()], 2.0)
				fx += 78.0
				fi += 1
		"summer_matsuri":
			# Left gap: Striped Festival Yatai Stall; Right gap: Festival Taiko Drum + Red-White Chochin rows!
			draw_circle(Vector2(lg_x, cy - 18.0), 28.0, Color(1.0, 0.74, 0.32, 0.18 + 0.28 * dark))
			draw_rect(Rect2(lg_x - 24.0, cy - 34.0, 48.0, 34.0), Color("1f1713"))
			draw_rect(Rect2(lg_x - 22.0, cy - 14.0, 44.0, 14.0), _tint_env(Color("8c5d38"), dark, dusk))
			for st in range(6):
				draw_rect(Rect2(lg_x - 22.0 + float(st) * 7.3, cy - 32.0, 7.5, 10.0), _tint_env(Color("c93d30") if st % 2 == 0 else Color("faf2e2"), dark, dusk))
			# Right gap: Taiko Drum on timber frame
			draw_rect(Rect2(rg_x - 14.0, cy - 28.0, 28.0, 20.0), _tint_env(Color("9e3a2c"), dark, dusk))
			draw_rect(Rect2(rg_x - 9.0, cy - 25.0, 18.0, 14.0), _tint_env(Color("f5e8cc"), dark, dusk))
			draw_line(Vector2(rg_x - 12.0, cy), Vector2(rg_x - 6.0, cy - 10.0), _tint_env(Color("5c3d24"), dark, dusk), 3.0)
			draw_line(Vector2(rg_x + 12.0, cy), Vector2(rg_x + 6.0, cy - 10.0), _tint_env(Color("5c3d24"), dark, dusk), 3.0)
			var lx := 24.0
			var li := 0
			while lx < s.x - 24.0:
				var c := Color("d94232") if li % 2 == 0 else Color("fff5e0")
				draw_circle(Vector2(lx + 5.0, wall_top + 18.0), 14.0, Color(1.0, 0.72, 0.34, 0.16 + 0.28 * dark))
				draw_rect(Rect2(lx, wall_top + 12.0, 10.0, 13.0), c)
				draw_rect(Rect2(lx + 1.0, wall_top + 10.0, 8.0, 2.0), Color("1f1713"))
				draw_rect(Rect2(lx + 1.0, wall_top + 25.0, 8.0, 2.0), Color("1f1713"))
				lx += 54.0
				li += 1
		"mid_autumn":
			# Left gap: Moon-viewing Dango Altar + Tall Swaying Pampas Grass; Right gap: Glowing Rabbit Lanterns!
			draw_rect(Rect2(lg_x - 16.0, cy - 14.0, 32.0, 14.0), _tint_env(Color("8a5e38"), dark, dusk))
			draw_rect(Rect2(lg_x - 12.0, cy - 22.0, 24.0, 8.0), _tint_env(Color("faf4e6"), dark, dusk))
			draw_rect(Rect2(lg_x - 8.0, cy - 30.0, 16.0, 8.0), _tint_env(Color("fffcf4"), dark, dusk))
			draw_rect(Rect2(lg_x - 4.0, cy - 36.0, 8.0, 6.0), _tint_env(Color("fffcf4"), dark, dusk))
			var sw := sin(t * 2.0) * 4.0 if motion_enabled else 0.0
			for gi in range(4):
				var gx := lg_x + 18.0 + float(gi) * 5.0
				draw_line(Vector2(gx, cy), Vector2(gx + sw + float(gi - 1) * 3.0, cy - 38.0), _tint_env(Color("d9b86c"), dark, dusk), 2.0)
			# Glowing rabbit lanterns perched along the wall coping & right gap
			for rx: float in [rg_x - 8.0, rg_x + 12.0]:
				draw_circle(Vector2(rx, cy - 10.0), 18.0, Color(1.0, 0.86, 0.44, 0.22 + 0.30 * dark))
				draw_rect(Rect2(rx - 4.0, cy - 22.0, 3.0, 8.0), Color("fff6dc"))
				draw_rect(Rect2(rx + 2.0, cy - 22.0, 3.0, 8.0), Color("fff6dc"))
				draw_rect(Rect2(rx - 8.0, cy - 14.0, 16.0, 12.0), Color("fff0ba"))
			var lx := 36.0
			while lx < s.x - 28.0:
				draw_circle(Vector2(lx + 4.0, wall_top + 18.0), 14.0, Color(1.0, 0.84, 0.40, 0.16 + 0.28 * dark))
				draw_rect(Rect2(lx, wall_top + 12.0, 10.0, 12.0), Color("ffd970"))
				draw_rect(Rect2(lx + 4.0, wall_top + 24.0, 2.0, 6.0), Color("c43b2e"))
				lx += 68.0
		"halloween":
			# Left gap: Bubbling Witch Cauldron + glowing emerald bubbles; Right gap: Stacked Pumpkins + Wall Pumpkins!
			draw_circle(Vector2(lg_x, cy - 16.0), 26.0, Color(0.42, 0.95, 0.48, 0.18 + 0.28 * dark))
			draw_rect(Rect2(lg_x - 16.0, cy - 22.0, 32.0, 20.0), Color("241e2c"))
			draw_rect(Rect2(lg_x - 12.0, cy - 24.0, 24.0, 4.0), Color("6cf278"))
			for bi in range(4):
				var bcyc := fposmod(t * (0.5 + float(bi) * 0.15) + float(bi) * 0.25, 1.0)
				draw_rect(Rect2(lg_x - 6.0 + float(bi) * 4.0, cy - 28.0 - bcyc * 30.0, 4.0, 4.0), Color(0.50, 1.0, 0.56, (1.0 - bcyc) * 0.90))
			var pump_fracs: Array[float] = [0.04, 0.24, 0.33, 0.69, 0.74, 0.95]
			for ji in pump_fracs.size():
				var px := floorf(s.x * pump_fracs[ji] / 2.0) * 2.0
				var flick := 0.80 + 0.20 * sin(t * 4.8 + float(ji) * 1.9)
				draw_circle(Vector2(px + 3.0, wall_top - 6.0), 16.0, Color(1.0, 0.56, 0.16, (0.22 + 0.34 * dark) * flick))
				draw_rect(Rect2(px - 4.0, wall_top - 12.0, 14.0, 10.0), Color("e06c1f"))
				draw_rect(Rect2(px + 2.0, wall_top - 16.0, 2.0, 4.0), _tint_env(Color("3b6136"), dark, dusk))
				draw_rect(Rect2(px - 1.0, wall_top - 9.0, 2.0, 2.0), Color("ffe87a"))
				draw_rect(Rect2(px + 5.0, wall_top - 9.0, 2.0, 2.0), Color("ffe87a"))
				draw_rect(Rect2(px, wall_top - 5.0, 6.0, 2.0), Color("ffbe42"))
			# Right gap stacked big pumpkin
			draw_circle(Vector2(rg_x, cy - 12.0), 22.0, Color(1.0, 0.54, 0.14, 0.22 + 0.32 * dark))
			draw_rect(Rect2(rg_x - 14.0, cy - 20.0, 28.0, 18.0), Color("e06c1f"))
			draw_rect(Rect2(rg_x - 7.0, cy - 14.0, 4.0, 4.0), Color("ffe87a"))
			draw_rect(Rect2(rg_x + 3.0, cy - 14.0, 4.0, 4.0), Color("ffe87a"))
			draw_rect(Rect2(rg_x - 6.0, cy - 7.0, 12.0, 3.0), Color("ffbe42"))
		"new_years_eve":
			# Left gap: Watch-Night Iron Brazier; Right gap: Courtyard Temple Bell with golden sound ripples!
			draw_circle(Vector2(lg_x, cy - 16.0), 34.0, Color(1.0, 0.56, 0.18, 0.24 + 0.34 * dark))
			draw_rect(Rect2(lg_x - 12.0, cy - 12.0, 24.0, 12.0), Color("3c3638"))
			draw_rect(Rect2(lg_x - 8.0, cy - 24.0, 16.0, 14.0), Color("ff7424"))
			draw_rect(Rect2(lg_x - 4.0, cy - 28.0, 8.0, 12.0), Color("ffe478"))
			# Right gap: Temple Bell Belfry + Golden acoustic ring
			draw_rect(Rect2(rg_x - 18.0, cy - 46.0, 4.0, 46.0), _tint_env(Color("523421"), dark, dusk))
			draw_rect(Rect2(rg_x + 14.0, cy - 46.0, 4.0, 46.0), _tint_env(Color("523421"), dark, dusk))
			draw_colored_polygon(PackedVector2Array([
				Vector2(rg_x - 24.0, cy - 44.0), Vector2(rg_x, cy - 58.0), Vector2(rg_x + 24.0, cy - 44.0)
			]), _tint_env(Color("3c3430"), dark, dusk))
			draw_rect(Rect2(rg_x - 8.0, cy - 38.0, 16.0, 20.0), _tint_env(Color("4c6b5e"), dark, dusk))
			var rcyc := fposmod(t * 0.30, 1.0) if motion_enabled else 0.42
			draw_arc(Vector2(rg_x, cy - 28.0), 12.0 + rcyc * 46.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.44, (1.0 - rcyc) * 0.55), 2.0)
			# Gold-crimson brocade drape across wall
			draw_rect(Rect2(16.0, wall_top + 12.0, s.x - 32.0, 8.0), _tint_env(Color("c43b2e"), dark, dusk))
			draw_rect(Rect2(16.0, wall_top + 20.0, s.x - 32.0, 3.0), _tint_env(Color("f5d26b"), dark, dusk))
		"caravan_market":
			# Left gap: Striped Merchant Canopy + Silk rolls; Right gap: Caravan Supply Crates + Wall Triangle Pennants!
			draw_rect(Rect2(lg_x - 24.0, cy - 34.0, 48.0, 34.0), Color("1f1713"))
			draw_rect(Rect2(lg_x - 22.0, cy - 14.0, 44.0, 14.0), _tint_env(Color("8a613b"), dark, dusk))
			for st in range(6):
				draw_rect(Rect2(lg_x - 22.0 + float(st) * 7.3, cy - 32.0, 7.5, 10.0), _tint_env(Color("385e82") if st % 2 == 0 else Color("f2e6cf"), dark, dusk))
			draw_rect(Rect2(rg_x - 16.0, cy - 16.0, 16.0, 16.0), _tint_env(Color("b87f44"), dark, dusk))
			draw_rect(Rect2(rg_x + 2.0, cy - 12.0, 14.0, 12.0), _tint_env(Color("9e6b3b"), dark, dusk))
			var p_cols: Array[Color] = [Color("d95b43"), Color("e8b954"), Color("3c6e96"), Color("4f8c5c")]
			var px := 20.0
			var pi := 0
			while px < s.x - 20.0:
				var c: Color = _tint_env(p_cols[pi % p_cols.size()], dark, dusk)
				draw_colored_polygon(PackedVector2Array([
					Vector2(px, wall_top + 12.0), Vector2(px + 20.0, wall_top + 12.0), Vector2(px + 10.0, wall_top + 26.0)
				]), c)
				px += 26.0
				pi += 1
		"lantern_night":
			# Courtyard launch tables with glowing paper lanterns + wall ground luminaries!
			for tx: float in [lg_x, rg_x]:
				draw_rect(Rect2(tx - 16.0, cy - 10.0, 32.0, 10.0), _tint_env(Color("7d5232"), dark, dusk))
				draw_circle(Vector2(tx, cy - 20.0), 24.0, Color(1.0, 0.68, 0.24, 0.24 + 0.30 * dark))
				draw_rect(Rect2(tx - 6.0, cy - 26.0, 12.0, 16.0), Color("f59a38"))
				draw_rect(Rect2(tx - 3.0, cy - 22.0, 6.0, 8.0), Color("fff2b8"))
			var lx := 36.0
			while lx < s.x - 28.0:
				draw_circle(Vector2(lx + 4.0, wall_top - 4.0), 14.0, Color(1.0, 0.74, 0.30, 0.18 + 0.28 * dark))
				draw_rect(Rect2(lx, wall_top - 10.0, 8.0, 10.0), Color("ffe088"))
				lx += 74.0
		"bonfire_feast":
			# Left gap: Roaring Feast Cauldron Bonfire; Right gap: Banquet Table + Wall Torches!
			draw_circle(Vector2(lg_x, cy - 16.0), 38.0, Color(1.0, 0.54, 0.16, 0.26 + 0.36 * dark))
			draw_line(Vector2(lg_x - 18.0, cy), Vector2(lg_x, cy - 42.0), _tint_env(Color("4c2e1c"), dark, dusk), 3.0)
			draw_line(Vector2(lg_x + 18.0, cy), Vector2(lg_x, cy - 42.0), _tint_env(Color("4c2e1c"), dark, dusk), 3.0)
			draw_rect(Rect2(lg_x - 10.0, cy - 26.0, 20.0, 12.0), Color("363032"))
			draw_rect(Rect2(lg_x - 10.0, cy - 14.0, 20.0, 12.0), Color("ff6e20"))
			draw_rect(Rect2(lg_x - 5.0, cy - 16.0, 10.0, 10.0), Color("ffe278"))
			# Right gap: Crimson-runner banquet table
			draw_rect(Rect2(rg_x - 24.0, cy - 14.0, 48.0, 6.0), _tint_env(Color("b84434"), dark, dusk))
			draw_rect(Rect2(rg_x - 20.0, cy - 8.0, 4.0, 8.0), _tint_env(Color("6e492b"), dark, dusk))
			draw_rect(Rect2(rg_x + 16.0, cy - 8.0, 4.0, 8.0), _tint_env(Color("6e492b"), dark, dusk))
			var tx := 48.0
			while tx < s.x - 36.0:
				draw_circle(Vector2(tx, wall_top - 12.0), 16.0, Color(1.0, 0.58, 0.18, 0.20 + 0.30 * dark))
				draw_rect(Rect2(tx - 1.5, wall_top - 10.0, 3.0, 14.0), _tint_env(Color("5c3a22"), dark, dusk))
				draw_rect(Rect2(tx - 3.0, wall_top - 16.0, 6.0, 6.0), Color("ff8024"))
				tx += 96.0
		"starlight_watch":
			# Left gap: Gleaming Brass Armillary Sphere on indigo mat; Right gap: Tripod Telescope + Star-blue lanterns!
			draw_rect(Rect2(lg_x - 22.0, cy - 6.0, 44.0, 6.0), _tint_env(Color("263d66"), dark, dusk))
			draw_rect(Rect2(lg_x - 3.0, cy - 26.0, 6.0, 20.0), _tint_env(Color("cfa24a"), dark, dusk))
			draw_arc(Vector2(lg_x, cy - 32.0), 12.0, 0.0, TAU, 20, _tint_env(Color("f4d88c"), dark, dusk), 3.0)
			draw_circle(Vector2(lg_x, cy - 32.0), 22.0, Color(0.56, 0.82, 1.0, 0.16 + 0.24 * dark))
			draw_line(Vector2(rg_x - 10.0, cy), Vector2(rg_x, cy - 26.0), _tint_env(Color("5c3d24"), dark, dusk), 3.0)
			draw_line(Vector2(rg_x + 10.0, cy), Vector2(rg_x, cy - 26.0), _tint_env(Color("5c3d24"), dark, dusk), 3.0)
			draw_line(Vector2(rg_x - 10.0, cy - 20.0), Vector2(rg_x + 14.0, cy - 36.0), _tint_env(Color("f4d88c"), dark, dusk), 5.0)
			var lx := 42.0
			while lx < s.x - 32.0:
				draw_circle(Vector2(lx + 4.0, wall_top + 16.0), 14.0, Color(0.56, 0.84, 1.0, 0.16 + 0.28 * dark))
				draw_rect(Rect2(lx, wall_top + 12.0, 8.0, 10.0), Color("88ccff"))
				lx += 82.0
		_:
			if term_decor == "persimmon":
				var px := 60.0
				while px < s.x - 40.0:
					draw_rect(Rect2(px, wall_top + 14.0, 4.0, 4.0), _tint_env(Color("e0722b"), dark, dusk))
					draw_rect(Rect2(px, wall_top + 20.0, 4.0, 4.0), _tint_env(Color("cf5c24"), dark, dusk))
					px += 128.0
			elif term_decor == "wind_chime":
				var wx := 72.0
				while wx < s.x - 40.0:
					draw_rect(Rect2(wx, wall_top + 14.0, 6.0, 4.0), _tint_env(Color("78c4d4"), dark, dusk))
					draw_rect(Rect2(wx + 2.0, wall_top + 19.0, 2.0, 8.0), _tint_env(Color("d95545"), dark, dusk))
					wx += 160.0
