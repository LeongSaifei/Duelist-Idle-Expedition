@tool
extends Control
## Crisp 16-bit seasonal pixel-art trees & bamboo grove anchored to the scene's
## CherryTree01 / MapleTree01 / Ginkgo02 / Bamboo01 slots so CampFallingLeaves,
## canopy_centers, and wind motion stay 100% synced with zero style mismatch!

var daylight := Vector3.ZERO
var season := 0
var overcast := 0.0
var snow_depth := 0.0
var wind := 0.0
var motion_enabled := true
var elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(not Engine.is_editor_hint() and motion_enabled)


func set_environment(new_daylight: Vector3, new_season: int, new_overcast: float, new_snow_depth: float, new_wind: float) -> void:
	var s := clampi(new_season, 0, 3)
	var ov := clampf(new_overcast, 0.0, 1.0)
	var sn := clampf(new_snow_depth, 0.0, 1.0)
	if not daylight.is_equal_approx(new_daylight) or season != s or not is_equal_approx(overcast, ov) or not is_equal_approx(snow_depth, sn) or not is_equal_approx(wind, new_wind):
		daylight = new_daylight
		season = s
		overcast = ov
		snow_depth = sn
		wind = new_wind
		queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled and not Engine.is_editor_hint())
	if not enabled:
		elapsed = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	elapsed += minf(delta, 0.05)
	queue_redraw()


func _tint(col: Color) -> Color:
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var out := col
	var lum := out.get_luminance()
	out = out.lerp(Color(lum, lum, lum) * Color(0.80, 0.85, 0.91), overcast * 0.45)
	out = out.lerp(out * Color(1.08, 0.82, 0.68), dusk * 0.68)
	var night := out * Color(0.28, 0.37, 0.55) + Color(0.015, 0.025, 0.05)
	out = out.lerp(night, dark)
	out.a = col.a
	return out


func _px(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), maxf(1.0, roundf(w)), maxf(1.0, roundf(h))), col)


func _leaf_puff(cx: float, cy: float, rx: int, ry: int, c_dark: Color, c_mid: Color, c_hi: Color, snow: float, seed := 0) -> void:
	# Organic hand-pixelated foliage puff (2px pixel steps, soft leafy edges, zero rectangular boxiness!)
	var p := 2.0
	var ox := floorf(cx / p) * p
	var oy := floorf(cy / p) * p
	var steps_y := maxi(2, int(roundf(float(ry) / p)))
	var steps_x := maxi(2, int(roundf(float(rx) / p)))
	for iy in range(-steps_y, steps_y + 1):
		var ny := float(iy) / float(steps_y)
		var row_span := sqrt(maxf(0.0, 1.0 - ny * ny * 0.94))
		var half_cols := int(floorf(row_span * float(steps_x)))
		for ix in range(-half_cols, half_cols + 1):
			var nx := float(ix) / float(maxi(1, steps_x))
			var dist := nx * nx + ny * ny
			var hval := absf(sin(float((ix + seed * 3) * 19 + (iy + seed) * 37)))
			# Soft organic scalloped silhouette along outer perimeter
			if dist > 0.84 and hval < 0.42:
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
	return roundf((wind * 3.5 + gust * (0.45 + absf(wind) * 1.2)) * scale)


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
	if season == 3:
		# Delicate forked winter cherry twigs with organic snow dusting
		_angled_branch(gx - 16.0 + sw * 0.55, gy - 37.0, gx - 22.0 + sw * 0.7, gy - 43.0, 2.0, bark_d)
		_angled_branch(gx - 12.0 + sw * 0.45, gy - 33.0, gx - 18.0 + sw * 0.65, gy - 35.0, 2.0, bark_m)
		_angled_branch(gx + 17.0 + sw * 0.60, gy - 39.0, gx + 23.0 + sw * 0.75, gy - 44.0, 2.0, bark_d)
		_angled_branch(gx + 7.0 + sw * 0.75, gy - 46.0, gx + 14.0 + sw * 0.85, gy - 50.0, 2.0, bark_m)
		_angled_branch(gx - 4.0 + sw * 0.70, gy - 44.0, gx - 10.0 + sw * 0.85, gy - 50.0, 2.0, bark_m)
		if winter_snow > 0.15:
			var sc := _tint(Color("e8eff4"))
			for pt in [
				Vector2(gx - 18.0 + sw * 0.6, gy - 41.0),
				Vector2(gx - 8.0 + sw * 0.75, gy - 48.0),
				Vector2(gx + 4.0 + sw * 0.75, gy - 47.0),
				Vector2(gx + 15.0 + sw * 0.7, gy - 42.0),
				Vector2(gx - 11.0 + sw * 0.45, gy - 34.0),
			]:
				_px(pt.x, pt.y, 6.0, 2.0, sc)
				_px(pt.x + 2.0, pt.y - 2.0, 4.0, 2.0, sc)
		return

	var c_d: Color
	var c_m: Color
	var c_h: Color
	if season == 0:
		c_d = _tint(Color("b67a85"))
		c_m = _tint(Color("dda6b0"))
		c_h = _tint(Color("f5d8dc"))
	elif season == 1:
		c_d = _tint(Color("456847"))
		c_m = _tint(Color("628a5d"))
		c_h = _tint(Color("88ad77"))
	else:
		c_d = _tint(Color("8f4e37"))
		c_m = _tint(Color("bd724a"))
		c_h = _tint(Color("de9b68"))

	_leaf_puff(gx - 15.0 + sw * 0.65, gy - 37.0, 12, 8, c_d, c_m, c_h, snow_depth, 1)
	_leaf_puff(gx + 14.0 + sw * 0.75, gy - 38.0, 12, 8, c_d, c_m, c_h, snow_depth, 2)
	_leaf_puff(gx - 4.0 + sw * 0.85, gy - 46.0, 13, 9, c_d, c_m, c_h, snow_depth, 3)
	_leaf_puff(gx + 6.0 + sw * 0.90, gy - 45.0, 12, 8, c_d, c_m, c_h, snow_depth, 4)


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

	var c_d: Color
	var c_m: Color
	var c_h: Color
	if season == 0:
		c_d = _tint(Color("5c7a4c"))
		c_m = _tint(Color("7fa064"))
		c_h = _tint(Color("a5bf80"))
	elif season == 1:
		c_d = _tint(Color("3f6243"))
		c_m = _tint(Color("598258"))
		c_h = _tint(Color("7aa370"))
	elif season == 2:
		c_d = _tint(Color("8a3829"))
		c_m = _tint(Color("b85138"))
		c_h = _tint(Color("d97a4f"))
	else:
		c_d = _tint(Color("6b7c85"))
		c_m = _tint(Color("91a4ad"))
		c_h = _tint(Color("c6d4db"))

	_leaf_puff(gx - 9.0 + sw * 0.6, gy - 26.0, 9, 6, c_d, c_m, c_h, snow_depth, 5)
	_leaf_puff(gx + 9.0 + sw * 0.65, gy - 25.0, 9, 6, c_d, c_m, c_h, snow_depth, 6)
	_leaf_puff(gx + sw * 0.85, gy - 33.0, 11, 7, c_d, c_m, c_h, snow_depth, 7)


func _draw_ginkgo(rect: Rect2) -> void:
	var gx := rect.position.x + rect.size.x * 0.50
	var gy := rect.end.y
	var sw := _sway(2.9, 0.95)
	var bark_d := _tint(Color("4e4034"))
	var bark_m := _tint(Color("6d5a49"))
	_px(gx - 8.0, gy - 2.0, 16.0, 3.0, _tint(Color(0.16, 0.14, 0.11, 0.22)))
	_px(gx - 2.0, gy - 24.0, 4.0, 24.0, bark_d)
	_px(gx - 1.0, gy - 23.0, 2.0, 22.0, bark_m)

	var c_d: Color
	var c_m: Color
	var c_h: Color
	if season == 0:
		c_d = _tint(Color("658052"))
		c_m = _tint(Color("88a66a"))
		c_h = _tint(Color("b0c988"))
	elif season == 1:
		c_d = _tint(Color("476b48"))
		c_m = _tint(Color("648c5d"))
		c_h = _tint(Color("89ad78"))
	elif season == 2:
		c_d = _tint(Color("a3782c"))
		c_m = _tint(Color("cfa246"))
		c_h = _tint(Color("ebd078"))
	else:
		c_d = _tint(Color("667680"))
		c_m = _tint(Color("8b9da8"))
		c_h = _tint(Color("bfd0d9"))

	_leaf_puff(gx - 5.0 + sw * 0.55, gy - 28.0, 8, 6, c_d, c_m, c_h, snow_depth, 8)
	_leaf_puff(gx + 5.0 + sw * 0.55, gy - 29.0, 8, 6, c_d, c_m, c_h, snow_depth, 9)
	_leaf_puff(gx + sw * 0.80, gy - 37.0, 10, 8, c_d, c_m, c_h, snow_depth, 10)
	_leaf_puff(gx + sw * 0.95, gy - 45.0, 7, 6, c_d, c_m, c_h, snow_depth, 11)


func _draw_bamboo(rect: Rect2) -> void:
	var gx := rect.position.x + rect.size.x * 0.50
	var gy := rect.end.y
	var sw := _sway(4.1, 1.2)
	var stalk_d := _tint(Color("3c5c3e"))
	var stalk_m := _tint(Color("5c8256"))
	var stalk_h := _tint(Color("85a874"))
	var leaf_d := _tint(Color("3a593c") if season != 3 else Color("5c7570"))
	var leaf_m := _tint(Color("5b8255") if season != 3 else Color("829c98"))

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
			var lean := sw * frac * 0.85
			_px(sx + lean, y0, 2.0, seg_h - 1.0, stalk_m)
			_px(sx + lean, y0, 1.0, seg_h - 1.0, stalk_h)
			_px(sx + lean - 0.5, y0 + seg_h - 1.0, 3.0, 1.0, stalk_d)
		var top_x := sx + sw * 0.9
		var top_y := gy - sh
		_px(top_x - 5.0, top_y + 2.0, 5.0, 2.0, leaf_m)
		_px(top_x + 1.0, top_y + 4.0, 5.0, 2.0, leaf_d)
		_px(top_x - 3.0, top_y - 1.0, 6.0, 2.0, leaf_m)
		if snow_depth > 0.25:
			_px(top_x - 3.0, top_y - 3.0, 6.0, 1.5, _tint(Color("e8f0f4")))


func _draw() -> void:
	var parent := get_parent()
	if parent == null:
		return
	if parent.has_node("CherryTree01"):
		_draw_cherry((parent.get_node("CherryTree01") as Control).get_rect())
	if parent.has_node("MapleTree01"):
		_draw_maple((parent.get_node("MapleTree01") as Control).get_rect())
	if parent.has_node("Ginkgo02"):
		_draw_ginkgo((parent.get_node("Ginkgo02") as Control).get_rect())
	if parent.has_node("Bamboo01"):
		_draw_bamboo((parent.get_node("Bamboo01") as Control).get_rect())
