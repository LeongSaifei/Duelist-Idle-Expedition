@tool
extends Control
## Crisp 16-bit seasonal pixel-art trees & bamboo grove anchored to the scene's
## CherryTree01 / MapleTree01 / Ginkgo02 / Bamboo01 slots so CampFallingLeaves,
## canopy_centers, and wind motion stay 100% synced with zero style mismatch!
## Supports continuous intra-season phenology (bud -> full bloom -> hazakura /
## green -> crimson & gold -> sparse -> bare winter twigs), wet darkening,
## canopy rainwater drips, hoarfrost/rime ice crystals, lightning & blood-moon light.

var daylight := Vector3.ZERO
var season := 0
var overcast := 0.0
var snow_depth := 0.0
var wind := 0.0
var season_progress := 0.5
var wetness := 0.0
var frost := 0.0
var rime := 0.0
var rain_rate := 0.0
var blood_moon := 0.0
var afterglow := 0.0
var lightning_flash := 0.0
var motion_enabled := true
var elapsed := 0.0
var _tree_shakes := {"CherryTree01": 0.0, "MapleTree01": 0.0, "Ginkgo02": 0.0, "Bamboo01": 0.0}


func pulse_tree(tree_name: String) -> void:
	if not motion_enabled:
		return
	if _tree_shakes.has(tree_name):
		_tree_shakes[tree_name] = 0.34
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(not Engine.is_editor_hint() and motion_enabled)


func set_environment(
	new_daylight: Vector3,
	new_season: int,
	new_overcast: float,
	new_snow_depth: float,
	new_wind: float,
	new_season_progress := 0.5,
	new_wetness := 0.0,
	new_frost := 0.0,
	new_rime := 0.0,
	new_rain_rate := 0.0,
	new_blood_moon := 0.0,
	new_afterglow := 0.0,
	new_lightning := 0.0
) -> void:
	var s := clampi(new_season, 0, 3)
	var ov := clampf(new_overcast, 0.0, 1.0)
	var sn := clampf(new_snow_depth, 0.0, 1.0)
	var sp := clampf(new_season_progress, 0.0, 1.0)
	var wt := clampf(new_wetness, 0.0, 1.0)
	var fr := clampf(new_frost, 0.0, 1.0)
	var rm := clampf(new_rime, 0.0, 1.0)
	var rr := maxf(new_rain_rate, 0.0)
	var bm := clampf(new_blood_moon, 0.0, 1.0)
	var ag := clampf(new_afterglow, 0.0, 1.0)
	var lf := clampf(new_lightning, 0.0, 1.0)
	if (
		not daylight.is_equal_approx(new_daylight)
		or season != s
		or not is_equal_approx(overcast, ov)
		or not is_equal_approx(snow_depth, sn)
		or not is_equal_approx(wind, new_wind)
		or not is_equal_approx(season_progress, sp)
		or not is_equal_approx(wetness, wt)
		or not is_equal_approx(frost, fr)
		or not is_equal_approx(rime, rm)
		or not is_equal_approx(rain_rate, rr)
		or not is_equal_approx(blood_moon, bm)
		or not is_equal_approx(afterglow, ag)
		or not is_equal_approx(lightning_flash, lf)
	):
		daylight = new_daylight
		season = s
		overcast = ov
		snow_depth = sn
		wind = new_wind
		season_progress = sp
		wetness = wt
		frost = fr
		rime = rm
		rain_rate = rr
		blood_moon = bm
		afterglow = ag
		lightning_flash = lf
		queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled and not Engine.is_editor_hint())
	if not enabled:
		elapsed = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	for k in _tree_shakes:
		var t: float = float(_tree_shakes[k])
		if t > 0.0:
			_tree_shakes[k] = maxf(0.0, t - dt)
	queue_redraw()


func _tint(col: Color) -> Color:
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var out := col
	# Rain wetness darkens bark & leaves with cool damp saturation.
	if wetness > 0.01:
		out = out.lerp(out * Color(0.76, 0.82, 0.86), wetness * 0.58)
	var lum := out.get_luminance()
	out = out.lerp(Color(lum, lum, lum) * Color(0.80, 0.85, 0.91), overcast * 0.45)
	out = out.lerp(out * Color(1.08, 0.82, 0.68), dusk * 0.68)
	if afterglow > 0.02:
		out = out.lerp(out * Color(1.16, 0.84, 0.72) + Color(0.05, 0.018, 0.012), afterglow * 0.42)
	var night_mul := Color(0.28, 0.37, 0.55).lerp(Color(0.42, 0.25, 0.32), blood_moon * 0.68)
	var night_floor := Color(0.015, 0.025, 0.05).lerp(Color(0.042, 0.014, 0.018), blood_moon * 0.75)
	var night := out * night_mul + night_floor
	out = out.lerp(night, dark)
	if frost > 0.02 or rime > 0.02:
		var chill := maxf(frost * 0.45, rime * 0.65)
		out = out.lerp(out * Color(0.94, 0.99, 1.06) + Color(0.014, 0.022, 0.032), chill * 0.40)
	if lightning_flash > 0.01:
		out = out.lerp(out * Color(1.38, 1.46, 1.65) + Color(0.10, 0.13, 0.20), lightning_flash * 0.75)
	out.a = col.a
	return out


func _px(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), maxf(1.0, roundf(w)), maxf(1.0, roundf(h))), col)


func _leaf_puff(cx: float, cy: float, rx: int, ry: int, c_dark: Color, c_mid: Color, c_hi: Color, snow: float, seed := 0, fullness := 1.0) -> void:
	if fullness <= 0.06:
		return
	# Organic hand-pixelated foliage puff (2px pixel steps, soft leafy edges, zero rectangular boxiness!)
	var p := 2.0
	var ox := floorf(cx / p) * p
	var oy := floorf(cy / p) * p
	var eff_rx := maxi(3, int(roundf(float(rx) * clampf(fullness, 0.42, 1.05))))
	var eff_ry := maxi(2, int(roundf(float(ry) * clampf(fullness, 0.42, 1.05))))
	var steps_y := maxi(2, int(roundf(float(eff_ry) / p)))
	var steps_x := maxi(2, int(roundf(float(eff_rx) / p)))
	var sparse_cut := clampf((1.0 - fullness) * 0.65, 0.0, 0.46)
	var ice_coat := maxf(rime, frost * 0.72)
	for iy in range(-steps_y, steps_y + 1):
		var ny := float(iy) / float(steps_y)
		var row_span := sqrt(maxf(0.0, 1.0 - ny * ny * 0.94))
		var half_cols := int(floorf(row_span * float(steps_x)))
		for ix in range(-half_cols, half_cols + 1):
			var nx := float(ix) / float(maxi(1, steps_x))
			var dist := nx * nx + ny * ny
			var hval := absf(sin(float((ix + seed * 3) * 19 + (iy + seed) * 37)))
			# Soft organic scalloped silhouette along outer perimeter + thinning in early bud / late autumn
			if dist > 0.84 and hval < 0.42:
				continue
			if sparse_cut > 0.02 and hval < sparse_cut and dist > 0.25:
				continue
			var col := c_mid
			if ny > 0.25 or (dist > 0.62 and ny > -0.1):
				col = c_dark
			elif ny < -0.22 and nx < 0.45 and hval > 0.25:
				col = c_hi
			elif hval > 0.78 and ny < 0.15:
				col = c_hi
			elif hval < 0.16:
				col = c_dark
			draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), col)
			if snow > 0.14 and ny < -0.45 and hval > (0.75 - snow * 0.65):
				var sc := _tint(Color(0.92, 0.95, 0.97, clampf(snow * 0.92, 0.0, 0.92)))
				draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), sc)
			elif ice_coat > 0.22 and ny < -0.25 and hval > (0.82 - ice_coat * 0.56):
				var twk := 0.75 + 0.25 * sin((elapsed if motion_enabled else 0.4) * 2.5 + float(ix * 3 + iy * 7 + seed))
				var rc := _tint(Color(0.84, 0.95, 1.0, clampf(ice_coat * 0.82 * twk, 0.0, 0.88)))
				draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), rc)


func _draw_canopy_drips(cx: float, base_y: float, span: float, drop_h: float, seed: int) -> void:
	var drip_strength := clampf(maxf(rain_rate * 0.65, wetness * 0.75), 0.0, 1.0)
	if drip_strength < 0.24 or snow_depth > 0.45:
		return
	var t := elapsed if motion_enabled else 0.45
	var count := 3 if drip_strength > 0.65 else 2
	var drop_col := _tint(Color(0.76, 0.88, 0.95, 0.58 * drip_strength))
	for i in count:
		var fi := float(i + seed * 3)
		var phase := fposmod(t * (0.85 + fposmod(fi * 0.37, 0.45)) + fi * 0.41, 1.0)
		var dx := cx + (fposmod(fi * 0.618, 1.0) - 0.5) * span + wind * phase * 4.0
		var dy := base_y + phase * phase * drop_h
		var alpha := (1.0 - smoothstep(0.78, 1.0, phase)) * drop_col.a
		_px(dx, dy, 1.0, 2.0, Color(drop_col.r, drop_col.g, drop_col.b, alpha))


func _draw_branch_rime(pts: Array, intensity: float, snow_amt: float) -> void:
	var ice_coat := maxf(rime, frost * 0.75)
	if snow_amt > 0.15:
		var sc := _tint(Color("e8eff4"))
		for pt: Vector2 in pts:
			_px(pt.x, pt.y, 6.0, 2.0, sc)
			_px(pt.x + 2.0, pt.y - 2.0, 4.0, 2.0, sc)
	if ice_coat > 0.20:
		var t := elapsed if motion_enabled else 0.5
		var idx := 0
		for pt: Vector2 in pts:
			var twk := 0.68 + 0.32 * sin(t * 2.4 + float(idx) * 1.9)
			var rc := _tint(Color(0.83, 0.95, 1.0, clampf(ice_coat * 0.90, 0.0, 0.94)))
			var hi := _tint(Color(0.97, 0.99, 1.0, clampf(ice_coat * twk, 0.0, 1.0)))
			_px(pt.x - 1.0, pt.y, 5.0, 2.0, rc)
			_px(pt.x + 1.0, pt.y - 1.0, 2.0, 1.0, hi)
			if rime > 0.35:
				# Delicate hanging icicle / rime beard under freezing twig
				_px(pt.x + 2.0, pt.y + 2.0, 1.0, 2.0 + (1.0 if idx % 2 == 0 else 0.0), rc)
			idx += 1


func _angled_branch(x0: float, y0: float, x1: float, y1: float, thickness: float, col: Color) -> void:
	var steps := maxi(3, int(ceilf(Vector2(x1 - x0, y1 - y0).length() / 2.0)))
	for i in range(steps + 1):
		var f := float(i) / float(steps)
		var px := floorf(lerpf(x0, x1, f) / 2.0) * 2.0
		var py := floorf(lerpf(y0, y1, f) / 2.0) * 2.0
		var th := maxf(2.0, roundf(lerpf(thickness, 2.0, f)))
		draw_rect(Rect2(px, py, th, th), col)


func _sway(phase: float, scale := 1.0) -> float:
	if not motion_enabled:
		return roundf(wind * 2.5 * scale)
	var gust := sin(elapsed * 2.0 + phase) * 0.8 + sin(elapsed * 3.4 + phase * 1.5) * 0.4
	return roundf((wind * 3.8 + gust * (0.45 + absf(wind) * 1.35)) * scale)


func _draw_cherry(rect: Rect2) -> void:
	var gx := rect.position.x + rect.size.x * 0.44
	var gy := rect.end.y
	var sw := _sway(0.3, 1.1)
	var bark_d := _tint(Color("453429"))
	var bark_m := _tint(Color("614a3b"))
	var bark_h := _tint(Color("7d6250"))
	# Soft ground shadow
	_px(gx - 14.0, gy - 2.0, 28.0, 3.0, _tint(Color(0.16, 0.14, 0.11, 0.24)))
	# Gently curved gnarled cherry trunk & flared roots
	_px(gx - 5.0, gy - 4.0, 11.0, 4.0, bark_d)
	_angled_branch(gx - 2.0, gy - 2.0, gx - 1.0 + sw * 0.15, gy - 26.0, 6.0, bark_d)
	_angled_branch(gx - 1.0, gy - 4.0, gx + sw * 0.15, gy - 26.0, 4.0, bark_m)
	_px(gx - 1.0, gy - 22.0, 2.0, 14.0, bark_h)
	# Organic angled boughs
	_angled_branch(gx - 1.0 + sw * 0.15, gy - 24.0, gx - 16.0 + sw * 0.55, gy - 37.0, 4.0, bark_d)
	_angled_branch(gx + 1.0 + sw * 0.15, gy - 25.0, gx + 17.0 + sw * 0.60, gy - 39.0, 4.0, bark_d)
	_angled_branch(gx + sw * 0.2, gy - 26.0, gx - 4.0 + sw * 0.70, gy - 44.0, 3.0, bark_m)
	_angled_branch(gx + 1.0 + sw * 0.2, gy - 26.0, gx + 7.0 + sw * 0.75, gy - 46.0, 3.0, bark_m)

	var winter_snow := clampf(snow_depth + (0.20 if season == 3 else 0.0), 0.0, 1.0)
	var show_twigs := season == 3 or (season == 0 and season_progress < 0.26) or (season == 2 and season_progress > 0.76)
	if show_twigs:
		_angled_branch(gx - 16.0 + sw * 0.55, gy - 37.0, gx - 22.0 + sw * 0.7, gy - 43.0, 2.0, bark_d)
		_angled_branch(gx - 12.0 + sw * 0.45, gy - 33.0, gx - 18.0 + sw * 0.65, gy - 35.0, 2.0, bark_m)
		_angled_branch(gx + 17.0 + sw * 0.60, gy - 39.0, gx + 23.0 + sw * 0.75, gy - 44.0, 2.0, bark_d)
		_angled_branch(gx + 7.0 + sw * 0.75, gy - 46.0, gx + 14.0 + sw * 0.85, gy - 50.0, 2.0, bark_m)
		_angled_branch(gx - 4.0 + sw * 0.70, gy - 44.0, gx - 10.0 + sw * 0.85, gy - 50.0, 2.0, bark_m)
	if season == 3:
		_draw_branch_rime([
			Vector2(gx - 18.0 + sw * 0.6, gy - 41.0),
			Vector2(gx - 8.0 + sw * 0.75, gy - 48.0),
			Vector2(gx + 4.0 + sw * 0.75, gy - 47.0),
			Vector2(gx + 15.0 + sw * 0.7, gy - 42.0),
			Vector2(gx - 11.0 + sw * 0.45, gy - 34.0),
		], rime, winter_snow)
		_draw_canopy_drips(gx + sw * 0.5, gy - 35.0, 32.0, 22.0, 1)
		return

	var c_d: Color
	var c_m: Color
	var c_h: Color
	var fullness := 1.0
	if season == 0:
		# Early spring buds -> Mid spring peak sakura -> Late spring hazakura (fresh green + blossom)
		var hazakura := smoothstep(0.68, 0.98, season_progress)
		fullness = lerpf(0.56, 1.0, smoothstep(0.0, 0.28, season_progress))
		c_d = _tint(Color("b67a85").lerp(Color("4f754d"), hazakura))
		c_m = _tint(Color("dda6b0").lerp(Color("729c67"), hazakura))
		c_h = _tint(Color("f5d8dc").lerp(Color("a0c28a"), hazakura))
	elif season == 1:
		var late_s := smoothstep(0.70, 1.0, season_progress)
		c_d = _tint(Color("456847").lerp(Color("526b42"), late_s * 0.4))
		c_m = _tint(Color("628a5d").lerp(Color("708c55"), late_s * 0.4))
		c_h = _tint(Color("88ad77").lerp(Color("94ad6b"), late_s * 0.4))
	else:
		# Early autumn olive-gold -> Mid autumn warm russet -> Late autumn sparse shedding
		var turn := smoothstep(0.0, 0.42, season_progress)
		fullness = lerpf(1.0, 0.52, smoothstep(0.72, 1.0, season_progress))
		c_d = _tint(Color("5b6e44").lerp(Color("8f4e37"), turn))
		c_m = _tint(Color("7d9154").lerp(Color("bd724a"), turn))
		c_h = _tint(Color("a3b06a").lerp(Color("de9b68"), turn))

	_leaf_puff(gx - 15.0 + sw * 0.65, gy - 37.0, 12, 8, c_d, c_m, c_h, snow_depth, 1, fullness)
	_leaf_puff(gx + 14.0 + sw * 0.75, gy - 38.0, 12, 8, c_d, c_m, c_h, snow_depth, 2, fullness)
	_leaf_puff(gx - 4.0 + sw * 0.85, gy - 46.0, 13, 9, c_d, c_m, c_h, snow_depth, 3, fullness)
	_leaf_puff(gx + 6.0 + sw * 0.90, gy - 45.0, 12, 8, c_d, c_m, c_h, snow_depth, 4, fullness)
	_draw_canopy_drips(gx + sw * 0.6, gy - 31.0, 34.0, 24.0, 1)


func _draw_maple(rect: Rect2) -> void:
	var gx := rect.position.x + rect.size.x * 0.50
	var gy := rect.end.y
	var sw := _sway(1.7, 0.9)
	var bark_d := _tint(Color("4c3b2e"))
	var bark_m := _tint(Color("695341"))
	_px(gx - 9.0, gy - 2.0, 18.0, 3.0, _tint(Color(0.16, 0.14, 0.11, 0.22)))
	_angled_branch(gx - 1.0, gy - 2.0, gx + sw * 0.15, gy - 22.0, 4.0, bark_d)
	_px(gx, gy - 20.0, 2.0, 16.0, bark_m)
	_angled_branch(gx + sw * 0.15, gy - 20.0, gx - 9.0 + sw * 0.45, gy - 27.0, 2.0, bark_d)
	_angled_branch(gx + sw * 0.15, gy - 20.0, gx + 9.0 + sw * 0.45, gy - 26.0, 2.0, bark_d)

	if season == 3:
		# Graceful bare winter maple twigs dusted with snow & crystal rime!
		_angled_branch(gx - 9.0 + sw * 0.45, gy - 27.0, gx - 14.0 + sw * 0.65, gy - 32.0, 2.0, bark_d)
		_angled_branch(gx + 9.0 + sw * 0.45, gy - 26.0, gx + 14.0 + sw * 0.65, gy - 31.0, 2.0, bark_d)
		_angled_branch(gx + sw * 0.20, gy - 21.0, gx - 2.0 + sw * 0.72, gy - 35.0, 2.0, bark_m)
		_angled_branch(gx + sw * 0.20, gy - 21.0, gx + 4.0 + sw * 0.75, gy - 34.0, 2.0, bark_m)
		var winter_snow := clampf(snow_depth + 0.18, 0.0, 1.0)
		_draw_branch_rime([
			Vector2(gx - 12.0 + sw * 0.55, gy - 30.0),
			Vector2(gx - 3.0 + sw * 0.70, gy - 34.0),
			Vector2(gx + 6.0 + sw * 0.65, gy - 29.0),
		], rime, winter_snow)
		_draw_canopy_drips(gx + sw * 0.45, gy - 24.0, 20.0, 18.0, 2)
		return

	var c_d: Color
	var c_m: Color
	var c_h: Color
	var fullness := 1.0
	if season == 0:
		fullness = lerpf(0.62, 1.0, smoothstep(0.0, 0.30, season_progress))
		c_d = _tint(Color("6c8a56").lerp(Color("527347"), season_progress))
		c_m = _tint(Color("92b372").lerp(Color("72975d"), season_progress))
		c_h = _tint(Color("bad190").lerp(Color("95b878"), season_progress))
	elif season == 1:
		c_d = _tint(Color("3f6243"))
		c_m = _tint(Color("598258"))
		c_h = _tint(Color("7aa370"))
	else:
		# Early autumn green->orange -> Mid autumn deep crimson -> Late autumn thinning branches
		var turn := smoothstep(0.0, 0.45, season_progress)
		fullness = lerpf(1.0, 0.48, smoothstep(0.72, 1.0, season_progress))
		c_d = _tint(Color("4d663f").lerp(Color("8a3829"), turn))
		c_m = _tint(Color("75884a").lerp(Color("b85138"), turn))
		c_h = _tint(Color("a3a659").lerp(Color("d97a4f"), turn))

	_leaf_puff(gx - 9.0 + sw * 0.6, gy - 26.0, 9, 6, c_d, c_m, c_h, snow_depth, 5, fullness)
	_leaf_puff(gx + 9.0 + sw * 0.65, gy - 25.0, 9, 6, c_d, c_m, c_h, snow_depth, 6, fullness)
	_leaf_puff(gx + sw * 0.85, gy - 33.0, 11, 7, c_d, c_m, c_h, snow_depth, 7, fullness)
	_draw_canopy_drips(gx + sw * 0.5, gy - 21.0, 22.0, 18.0, 2)


func _draw_ginkgo(rect: Rect2) -> void:
	var gx := rect.position.x + rect.size.x * 0.50
	var gy := rect.end.y
	var sw := _sway(2.9, 0.95)
	var bark_d := _tint(Color("4e4034"))
	var bark_m := _tint(Color("6d5a49"))
	_px(gx - 8.0, gy - 2.0, 16.0, 3.0, _tint(Color(0.16, 0.14, 0.11, 0.22)))
	_px(gx - 2.0, gy - 24.0, 4.0, 24.0, bark_d)
	_px(gx - 1.0, gy - 23.0, 2.0, 22.0, bark_m)

	if season == 3:
		# Upright tapering bare winter ginkgo branches with snow & rime
		_angled_branch(gx + sw * 0.12, gy - 22.0, gx + sw * 0.65, gy - 44.0, 3.0, bark_d)
		_angled_branch(gx + sw * 0.20, gy - 26.0, gx - 9.0 + sw * 0.55, gy - 33.0, 2.0, bark_d)
		_angled_branch(gx + sw * 0.20, gy - 27.0, gx + 9.0 + sw * 0.55, gy - 34.0, 2.0, bark_d)
		_angled_branch(gx + sw * 0.40, gy - 34.0, gx - 6.0 + sw * 0.72, gy - 40.0, 2.0, bark_m)
		_angled_branch(gx + sw * 0.40, gy - 35.0, gx + 6.0 + sw * 0.75, gy - 41.0, 2.0, bark_m)
		var winter_snow := clampf(snow_depth + 0.18, 0.0, 1.0)
		_draw_branch_rime([
			Vector2(gx - 8.0 + sw * 0.55, gy - 32.0),
			Vector2(gx + 3.0 + sw * 0.55, gy - 33.0),
			Vector2(gx - 3.0 + sw * 0.72, gy - 42.0),
		], rime, winter_snow)
		_draw_canopy_drips(gx + sw * 0.45, gy - 25.0, 18.0, 20.0, 3)
		return

	var c_d: Color
	var c_m: Color
	var c_h: Color
	var fullness := 1.0
	if season == 0:
		fullness = lerpf(0.62, 1.0, smoothstep(0.0, 0.28, season_progress))
		c_d = _tint(Color("658052"))
		c_m = _tint(Color("88a66a"))
		c_h = _tint(Color("b0c988"))
	elif season == 1:
		c_d = _tint(Color("476b48"))
		c_m = _tint(Color("648c5d"))
		c_h = _tint(Color("89ad78"))
	else:
		# Early autumn chartreuse -> Mid autumn glowing gold -> Late autumn sparse gold
		var turn := smoothstep(0.0, 0.42, season_progress)
		fullness = lerpf(1.0, 0.50, smoothstep(0.74, 1.0, season_progress))
		c_d = _tint(Color("597343").lerp(Color("a3782c"), turn))
		c_m = _tint(Color("7f9952").lerp(Color("cfa246"), turn))
		c_h = _tint(Color("a8bd68").lerp(Color("ebd078"), turn))

	_leaf_puff(gx - 5.0 + sw * 0.55, gy - 28.0, 8, 6, c_d, c_m, c_h, snow_depth, 8, fullness)
	_leaf_puff(gx + 5.0 + sw * 0.55, gy - 29.0, 8, 6, c_d, c_m, c_h, snow_depth, 9, fullness)
	_leaf_puff(gx + sw * 0.80, gy - 37.0, 10, 8, c_d, c_m, c_h, snow_depth, 10, fullness)
	_leaf_puff(gx + sw * 0.95, gy - 45.0, 7, 6, c_d, c_m, c_h, snow_depth, 11, fullness)
	_draw_canopy_drips(gx + sw * 0.5, gy - 23.0, 18.0, 20.0, 3)


func _draw_bamboo(rect: Rect2) -> void:
	var gx := rect.position.x + rect.size.x * 0.50
	var gy := rect.end.y
	var sw := _sway(4.1, 1.35)
	var stalk_d := _tint(Color("3c5c3e"))
	var stalk_m := _tint(Color("5c8256"))
	var stalk_h := _tint(Color("85a874"))
	var leaf_d := _tint(Color("3a593c") if season != 3 else Color("546e69"))
	var leaf_m := _tint(Color("5b8255") if season != 3 else Color("779490"))
	var ice_coat := maxf(rime, frost * 0.72)

	var stalks := [
		{"dx": -9.0, "h": 34.0},
		{"dx": -3.0, "h": 40.0},
		{"dx": 3.0, "h": 36.0},
		{"dx": 8.0, "h": 30.0},
	]
	for s in stalks:
		var sx := gx + float(s.dx)
		var sh := float(s.h)
		for seg in range(4):
			var frac := float(seg) / 4.0
			var seg_h := sh * 0.25
			var y0 := gy - (frac + 0.25) * sh
			var lean := sw * frac * 0.92
			_px(sx + lean, y0, 2.0, seg_h - 1.0, stalk_m)
			_px(sx + lean, y0, 1.0, seg_h - 1.0, stalk_h)
			_px(sx + lean - 0.5, y0 + seg_h - 1.0, 3.0, 1.0, stalk_d)
		var top_x := sx + sw * 0.95
		var top_y := gy - sh
		_px(top_x - 5.0, top_y + 2.0, 5.0, 2.0, leaf_m)
		_px(top_x + 1.0, top_y + 4.0, 5.0, 2.0, leaf_d)
		_px(top_x - 3.0, top_y - 1.0, 6.0, 2.0, leaf_m)
		if snow_depth > 0.22:
			_px(top_x - 3.0, top_y - 3.0, 6.0, 1.5, _tint(Color("e8f0f4")))
		elif ice_coat > 0.24:
			_px(top_x - 3.0, top_y - 2.0, 6.0, 1.5, _tint(Color(0.84, 0.95, 1.0, clampf(ice_coat * 0.85, 0.0, 0.90))))
	_draw_canopy_drips(gx + sw * 0.6, gy - 28.0, 18.0, 22.0, 4)


func _tree_rect_with_shake(parent: Node, tree_name: String) -> Rect2:
	var r: Rect2 = (parent.get_node(tree_name) as Control).get_rect()
	var t: float = float(_tree_shakes.get(tree_name, 0.0))
	if t > 0.001 and motion_enabled:
		var dx := roundf(sin(t * 48.0) * (t / 0.34) * 2.5)
		return Rect2(r.position + Vector2(dx, 0.0), r.size)
	return r


func _draw() -> void:
	var parent := get_parent()
	if parent == null:
		return
	if parent.has_node("CherryTree01"):
		_draw_cherry(_tree_rect_with_shake(parent, "CherryTree01"))
	if parent.has_node("MapleTree01"):
		_draw_maple(_tree_rect_with_shake(parent, "MapleTree01"))
	if parent.has_node("Ginkgo02"):
		_draw_ginkgo(_tree_rect_with_shake(parent, "Ginkgo02"))
	if parent.has_node("Bamboo01"):
		_draw_bamboo(_tree_rect_with_shake(parent, "Bamboo01"))
