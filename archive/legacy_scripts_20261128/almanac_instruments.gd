extends RefCounted
## High-craft skeuomorphic brass & walnut observatory instruments for AlmanacPage:
## 1) BrassWindVane: engraved walnut-and-brass compass dial with animated silk windsock & wind scale.
## 2) BrassSundialThermo: brass astronomical horizon dome paired with a live 24h diurnal temperature curve.

const Typography = preload("res://scripts/views/typography.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")


class Bezel extends RefCounted:
	static func oct_rect(r: Rect2, c: float) -> PackedVector2Array:
		var cut := minf(c, minf(r.size.x, r.size.y) / 3.0)
		return PackedVector2Array([
			Vector2(r.position.x + cut, r.position.y), Vector2(r.end.x - cut, r.position.y),
			Vector2(r.end.x, r.position.y + cut), Vector2(r.end.x, r.end.y - cut),
			Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x + cut, r.end.y),
			Vector2(r.position.x, r.end.y - cut), Vector2(r.position.x, r.position.y + cut),
		])

	static func draw_brass_housing(canvas: Control, rect: Rect2, face_top: Color, face_bot: Color) -> Rect2:
		# Soft outer cast shadow onto the washi page
		canvas.draw_colored_polygon(oct_rect(Rect2(rect.position + Vector2(0.0, 2.0), rect.size), 5.0), Color(0.14, 0.09, 0.05, 0.16))
		# Outer dark walnut wood frame with beveled brass inlay
		var outer := oct_rect(rect, 5.0)
		var wood_cols := PackedColorArray([
			Color("4d3928"), Color("493625"),
			Color("3f2e1f"), Color("342518"),
			Color("302216"), Color("332418"),
			Color("3d2d1e"), Color("4b3827"),
		])
		canvas.draw_polygon(outer, wood_cols)
		# Subtle brushed antique-brass rim inside the walnut bezel
		var brass_rect := rect.grow(-2.5)
		var brass_pts := oct_rect(brass_rect, 4.0)
		var brass_cols := PackedColorArray([
			Color("d6b46c"), Color("c6a056"),
			Color("b28b42"), Color("8e6a2d"),
			Color("826026"), Color("8a662b"),
			Color("a7803b"), Color("d2af66"),
		])
		canvas.draw_polygon(brass_pts, brass_cols)
		# Recessed aged-parchment / dark-enamel dial well
		var well := brass_rect.grow(-2.0)
		var well_pts := oct_rect(well, 3.0)
		var well_cols := PackedColorArray([
			face_top, face_top,
			face_top.lerp(face_bot, 0.35), face_bot,
			face_bot, face_bot,
			face_top.lerp(face_bot, 0.35), face_top,
		])
		canvas.draw_polygon(well_pts, well_cols)
		# Top recessed interior shadow + bottom light lip (tactile depth without flat wireframe stroke)
		canvas.draw_rect(Rect2(well.position.x + 2.0, well.position.y, well.size.x - 4.0, 3.0), Color(0.16, 0.11, 0.06, 0.16))
		canvas.draw_line(Vector2(well.position.x + 3.0, well.end.y - 0.5), Vector2(well.end.x - 3.0, well.end.y - 0.5), Color(1.0, 0.98, 0.90, 0.55), 1.0)
		# Four tiny brass corner pins on the walnut frame
		for pin in [
			Vector2(rect.position.x + 4.5, rect.position.y + 4.5),
			Vector2(rect.end.x - 4.5, rect.position.y + 4.5),
			Vector2(rect.position.x + 4.5, rect.end.y - 4.5),
			Vector2(rect.end.x - 4.5, rect.end.y - 4.5),
		]:
			canvas.draw_circle(pin, 1.3, Color("5a411c"))
			canvas.draw_circle(pin + Vector2(-0.3, -0.3), 0.9, Color("edd08a"))
		return well


class BrassWindVane extends Control:
	var wind := 0.0
	var motion_enabled := true
	var elapsed := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(168, 82)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		visibility_changed.connect(_sync_process)
		get_window().visibility_changed.connect(_sync_process)
		_sync_process()

	func set_wind(value: float) -> void:
		if not is_equal_approx(wind, value):
			wind = value
			_sync_process()
			queue_redraw()

	func set_motion(enabled: bool) -> void:
		motion_enabled = enabled
		if not enabled:
			elapsed = 0.0
		_sync_process()
		queue_redraw()

	func _sync_process() -> void:
		set_process(is_visible_in_tree() and get_window().visible and motion_enabled and absf(wind) > 0.01)

	func _process(delta: float) -> void:
		elapsed += delta * (1.9 + absf(wind) * 4.6)
		queue_redraw()

	func _draw() -> void:
		if size.x < 50.0 or size.y < 36.0:
			return
		var well := Bezel.draw_brass_housing(self, Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 4.0)), Color("f2ead7"), Color("e2d5b9"))
		var cx := well.get_center().x
		var ground_y := well.end.y - 11.0
		var top_y := well.position.y + 10.0

		# Soft distant ink mountain silhouette inside the recessed dial
		draw_colored_polygon(PackedVector2Array([
			Vector2(well.position.x + 1.0, ground_y),
			Vector2(well.position.x + well.size.x * 0.22, ground_y - 11.0),
			Vector2(well.position.x + well.size.x * 0.42, ground_y - 6.0),
			Vector2(well.position.x + well.size.x * 0.70, ground_y - 14.0),
			Vector2(well.end.x - 1.0, ground_y - 4.0),
			Vector2(well.end.x - 1.0, ground_y),
		]), Color(0.52, 0.47, 0.37, 0.16))

		# Engraved brass scale horizon & cardinal compass ticks
		draw_line(Vector2(well.position.x + 8.0, ground_y), Vector2(well.end.x - 8.0, ground_y), Color("9d8864"), 1.0)
		for tick_i in range(-4, 5):
			var tx := cx + float(tick_i) * (well.size.x * 0.095)
			var th := 4.0 if tick_i % 2 == 0 else 2.2
			draw_line(Vector2(tx, ground_y), Vector2(tx, ground_y + th), Color("8d7755"), 1.0)

		# Subtle wind-rose arcs around mast finial
		var arc_r := minf(well.size.x * 0.32, 46.0)
		var arc_pts := PackedVector2Array()
		for i in 21:
			var ang := lerpf(-PI * 0.84, -PI * 0.16, float(i) / 20.0)
			arc_pts.append(Vector2(cx + cos(ang) * arc_r, ground_y + sin(ang) * (ground_y - top_y - 2.0)))
		draw_polyline(arc_pts, Color(0.60, 0.50, 0.34, 0.24), 1.0, true)

		var f: Font = Typography.CAPTION
		draw_string(f, Vector2(well.position.x + 7.0, ground_y - 3.0), "西", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("7c6b50"))
		draw_string(f, Vector2(well.end.x - 17.0, ground_y - 3.0), "东", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("7c6b50"))

		# Carved wooden & bronze mast with triangular brace & finial orb
		draw_line(Vector2(cx + 1.5, ground_y), Vector2(cx + 1.5, top_y + 2.0), Color(0.18, 0.12, 0.07, 0.20), 2.0)
		draw_line(Vector2(cx, ground_y), Vector2(cx, top_y), Color("4f3b29"), 2.4)
		draw_line(Vector2(cx - 0.8, ground_y - 2.0), Vector2(cx - 0.8, top_y + 2.0), Color("8b6e4e"), 0.8)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 7.0, ground_y), Vector2(cx, ground_y - 6.0), Vector2(cx + 7.0, ground_y),
		]), Color("664d36"))
		draw_circle(Vector2(cx, top_y - 1.5), 3.0, Color("7e5c26"))
		draw_circle(Vector2(cx - 0.5, top_y - 2.0), 2.1, Color("e3c174"))

		# Shaded fluttering crimson-and-gold silk windsock (吹き流し)
		var strength := clampf(absf(wind), 0.0, 1.0)
		var dir := -1.0 if wind < 0.0 else 1.0
		var attach := Vector2(cx, top_y + 4.0)
		if strength < 0.005:
			var drape := PackedVector2Array([
				attach + Vector2(2.0, 0.0),
				attach + Vector2(10.0, 5.0),
				attach + Vector2(8.0, 29.0),
				attach + Vector2(2.0, 26.0),
			])
			draw_colored_polygon(drape, Color("9c3e2e"))
			draw_line(attach + Vector2(4.5, 5.0), attach + Vector2(5.2, 24.0), Color("f0dfba"), 1.6)
			return

		var span := minf(well.size.x * 0.37, 56.0) * lerpf(0.46, 1.0, sqrt(strength))
		var droop := lerpf(13.0, 1.2, pow(strength, 0.65))
		var band_h := 12.5
		var segs := 9
		var top_pts := PackedVector2Array()
		var bot_pts := PackedVector2Array()
		var mid_pts := PackedVector2Array()
		var shadow_pts := PackedVector2Array()
		for i in range(segs + 1):
			var u := float(i) / float(segs)
			var wave := sin(elapsed * 2.5 - u * 5.0) * (1.1 + strength * 2.4) * u
			var x := attach.x + dir * (2.0 + span * u)
			var y := attach.y + droop * u * u + wave
			var taper := lerpf(1.0, 0.44, u)
			top_pts.append(Vector2(x, y))
			bot_pts.append(Vector2(x, y + band_h * taper))
			mid_pts.append(Vector2(x, y + band_h * taper * 0.5))
			shadow_pts.append(Vector2(x, y + band_h * taper + 3.0))
		# Soft cast shadow below the waving cloth
		var sh_poly := PackedVector2Array()
		sh_poly.append_array(bot_pts)
		for i in range(segs, -1, -1):
			sh_poly.append(shadow_pts[i])
		draw_colored_polygon(sh_poly, Color(0.18, 0.12, 0.07, 0.12))
		# Upper & lower shaded crimson halves for volumetric cloth ripple
		var upper_cloth := PackedVector2Array()
		upper_cloth.append_array(top_pts)
		for i in range(segs, -1, -1):
			upper_cloth.append(mid_pts[i])
		draw_colored_polygon(upper_cloth, Color("ae4736"))
		var lower_cloth := PackedVector2Array()
		lower_cloth.append_array(mid_pts)
		for i in range(segs, -1, -1):
			lower_cloth.append(bot_pts[i])
		draw_colored_polygon(lower_cloth, Color("863123"))
		# Woven gold center stripe + upper ridge highlight
		draw_polyline(mid_pts, Color("edd9ab"), 1.8, true)
		draw_polyline(top_pts, Color("d47964"), 1.0, true)
		# Brass collar ring attaching streamer to mast
		draw_rect(Rect2(cx - 2.0, attach.y - 1.0, 4.0, 3.0), Color("cfa95e"))
		# Twin swallowtail silk ribbons at tip
		var tip_top := top_pts[segs]
		var tip_bot := bot_pts[segs]
		var tail_len := 6.5 + strength * 7.5
		var tail_wave := sin(elapsed * 3.3 - 5.8) * (1.4 + strength * 2.0)
		draw_line(tip_top, tip_top + Vector2(dir * tail_len, tail_wave - 1.5), Color("ba5a42"), 1.4, true)
		draw_line(tip_bot, tip_bot + Vector2(dir * tail_len * 0.85, tail_wave + 1.5), Color("964230"), 1.3, true)


class BrassSundialThermo extends Control:
	var minute := 720
	var daylight := Vector3.ZERO
	var sunrise_minute := 360.0
	var sunset_minute := 1080.0
	var temp_curve := PackedFloat32Array()
	var current_temp := 12.0
	var moon_phase := 0.5
	var day_num := 1
	var season := 0
	var scrub_minute := -1

	func _init() -> void:
		custom_minimum_size = Vector2(168, 96)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_exited.connect(_clear_scrub)

	func _clear_scrub() -> void:
		if scrub_minute != -1:
			scrub_minute = -1
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			var chart_l := 15.0
			var chart_r := maxf(chart_l + 20.0, size.x - 15.0)
			var u := clampf((mm.position.x - chart_l) / (chart_r - chart_l), 0.0, 1.0)
			var snapped := clampi(roundi(u * 96.0) * 15, 0, 1425)
			if snapped != scrub_minute:
				scrub_minute = snapped
				queue_redraw()

	func set_state(new_minute: int, new_daylight: Vector3, new_sunrise := 360.0, new_sunset := 1080.0, curve := PackedFloat32Array(), temp_now := 12.0, new_moon_phase := -1.0, new_day_num := -1, new_season := -1) -> void:
		var eff_moon := fposmod(new_moon_phase, 1.0) if new_moon_phase >= 0.0 else moon_phase
		var eff_day := maxi(1, new_day_num) if new_day_num >= 1 else day_num
		var eff_season := clampi(new_season, 0, 3) if new_season >= 0 else season
		var curve_changed := curve.size() != temp_curve.size()
		if not curve_changed and curve.size() > 0:
			curve_changed = not is_equal_approx(curve[0], temp_curve[0]) or not is_equal_approx(curve[curve.size() / 2], temp_curve[temp_curve.size() / 2])
		if minute != new_minute or not daylight.is_equal_approx(new_daylight) or not is_equal_approx(sunrise_minute, new_sunrise) or not is_equal_approx(sunset_minute, new_sunset) or curve_changed or not is_equal_approx(current_temp, temp_now) or not is_equal_approx(moon_phase, eff_moon) or day_num != eff_day or season != eff_season:
			minute = new_minute
			daylight = new_daylight
			sunrise_minute = new_sunrise
			sunset_minute = new_sunset
			temp_curve = curve
			current_temp = temp_now
			moon_phase = eff_moon
			day_num = eff_day
			season = eff_season
			queue_redraw()

	func _sample_curve(m_val: float) -> float:
		if temp_curve.size() < 2:
			return current_temp
		var idx_f := clampf(m_val / 1440.0 * float(temp_curve.size() - 1), 0.0, float(temp_curve.size() - 1))
		var i0 := int(floor(idx_f))
		var i1 := mini(temp_curve.size() - 1, i0 + 1)
		return lerpf(temp_curve[i0], temp_curve[i1], idx_f - float(i0))

	func _draw() -> void:
		if size.x < 50.0 or size.y < 48.0:
			return
		var active_min := scrub_minute if scrub_minute >= 0 else minute
		var cel := Calendar.celestial_at(day_num, season, float(active_min))
		var sun_alt := float(cel.sun_alt)
		var sun_x := float(cel.sun_x)
		var moon_alt := float(cel.moon_alt)
		var moon_x := float(cel.moon_x)
		var is_night := float(active_min) < sunrise_minute or float(active_min) >= sunset_minute
		var face_top := Color("d6dde2") if is_night else Color("f3ead6")
		var face_bot := Color("c2ccd4") if is_night else Color("e3d6b9")
		var well := Bezel.draw_brass_housing(self, Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 4.0)), face_top, face_bot)

		var cx := well.get_center().x
		var caption_font: Font = Typography.CAPTION

		# === UPPER HALF: Engraved Brass Celestial Horizon Dome (Live Sun + Real Astronomical Moon!) ===
		var horizon_y := well.position.y + well.size.y * 0.51
		var rx := minf(well.size.x * 0.39, 56.0)
		var ry := maxf(14.0, horizon_y - well.position.y - 13.0)

		# Subtle tinted celestial dome arc wash
		var dome_pts := PackedVector2Array()
		dome_pts.append(Vector2(cx - rx, horizon_y))
		for i in 25:
			var a := PI * (1.0 - float(i) / 24.0)
			dome_pts.append(Vector2(cx + cos(a) * rx, horizon_y - sin(a) * ry))
		dome_pts.append(Vector2(cx + rx, horizon_y))
		draw_colored_polygon(dome_pts, Color(0.24, 0.34, 0.45, 0.14) if is_night else Color(0.84, 0.68, 0.35, 0.14))

		# Engraved meridian horizon rule & sunrise/noon/sunset marks
		draw_line(Vector2(well.position.x + 8.0, horizon_y), Vector2(well.end.x - 8.0, horizon_y), Color("9a8664"), 1.0)
		var sr_txt := "%d:%02d" % [roundi(sunrise_minute) / 60, roundi(sunrise_minute) % 60]
		var ss_txt := "%d:%02d" % [roundi(sunset_minute) / 60, roundi(sunset_minute) % 60]
		var marks := [ss_txt, "子", sr_txt] if is_night else [sr_txt, "午", ss_txt]
		var xs := [cx - rx, cx, cx + rx]
		for idx in 3:
			var tx: float = xs[idx]
			draw_line(Vector2(tx, horizon_y - 2.5), Vector2(tx, horizon_y + 1.5), Color("887352"), 1.0)
			var gw := caption_font.get_string_size(marks[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(caption_font, Vector2(tx - gw * 0.5, horizon_y + 8.5), marks[idx], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("72634b"))

		# Ecliptic track + illuminated traveled arc
		var track := PackedVector2Array()
		for i in 25:
			var ang := PI * (1.0 - float(i) / 24.0)
			track.append(Vector2(cx + cos(ang) * rx, horizon_y - sin(ang) * ry))
		draw_polyline(track, Color("b9a784") if not is_night else Color("8b9aa6"), 1.3, true)

		var frac := 0.5
		var m_f := float(active_min)
		if not is_night:
			frac = clampf((m_f - sunrise_minute) / maxf(60.0, sunset_minute - sunrise_minute), 0.0, 1.0)
		else:
			var night_span := maxf(60.0, 1440.0 - (sunset_minute - sunrise_minute))
			var night_elapsed := (m_f - sunset_minute) if m_f >= sunset_minute else (m_f + 1440.0 - sunset_minute)
			frac = clampf(night_elapsed / night_span, 0.0, 1.0)

		var steps := maxi(2, roundi(frac * 24.0))
		var passed := PackedVector2Array()
		for i in range(steps + 1):
			var u := frac * float(i) / float(steps)
			var ang := PI * (1.0 - u)
			passed.append(Vector2(cx + cos(ang) * rx, horizon_y - sin(ang) * ry))
		draw_polyline(passed, Color("445c76") if is_night else Color("c48528"), 2.0, true)

		if is_night:
			var moon_lum := float(cel.moon_illumination)
			var star_col := Color("4f6882") if (moon_lum < 0.35 or moon_alt <= 0.0) else Color("687e94")
			for star in [Vector2(cx - rx * 0.58, well.position.y + 9.0), Vector2(cx + rx * 0.52, well.position.y + 11.0), Vector2(cx + rx * 0.14, well.position.y + 7.5)]:
				draw_circle(star, 1.1 if moon_lum < 0.35 else 0.9, star_col)

		# True Astronomical Moon plotted on the brass horizon dome whenever above horizon (even daytime quarter moons!)
		if moon_alt > 0.0:
			var mx_u := clampf((moon_x - 0.08) / 0.84, 0.0, 1.0)
			var m_orb := Vector2(lerpf(cx - rx, cx + rx, mx_u), horizon_y - clampf(moon_alt, 0.0, 1.0) * ry)
			var moon_lum := float(cel.moon_illumination)
			var m_alpha := 1.0 if is_night else clampf(float(cel.moon_day_vis) * 0.72, 0.0, 0.72)
			if m_alpha > 0.08:
				if is_night:
					draw_circle(m_orb, 6.2, Color(0.86, 0.76, 0.44, lerpf(0.06, 0.28, moon_lum)), true, -1, true)
				var moon_tex := AlmanacArt.moon_phase_icon_texture(moon_phase, 12, false)
				var m_sz := 11.0 if is_night else 9.0
				draw_texture_rect(moon_tex, Rect2(m_orb - Vector2(m_sz * 0.5, m_sz * 0.5), Vector2(m_sz, m_sz)), false, Color(1.0, 1.0, 1.0, m_alpha))

		# True Astronomical Sun plotted on the brass dome when above horizon (tracks seasonal winter/summer peak height!)
		if sun_alt > 0.0:
			var sx_u := clampf((sun_x - 0.08) / 0.84, 0.0, 1.0)
			var s_orb := Vector2(lerpf(cx - rx, cx + rx, sx_u), horizon_y - clampf(sun_alt, 0.0, 1.0) * ry)
			draw_circle(s_orb, 6.8, Color(0.88, 0.65, 0.22, 0.24), true, -1, true)
			draw_circle(s_orb, 4.0, Color("c88824"), true, -1, true)
			draw_circle(s_orb + Vector2(-0.8, -0.8), 1.6, Color("fae098"), true, -1, true)
			for i in 8:
				var ray := Vector2.UP.rotated(i * TAU / 8.0)
				draw_line(s_orb + ray * 5.2, s_orb + ray * 6.8, Color("c88824"), 1.0, true)

		# === LOWER BAND: Integrated 24-Hour Diurnal Temperature Curve (寒暑走势 + Hover Scrubbing) ===
		if temp_curve.size() < 4:
			return
		var chart_top := horizon_y + 13.0
		var chart_bot := well.end.y - 4.0
		var chart_h := chart_bot - chart_top
		if chart_h < 10.0:
			return
		var chart_l := well.position.x + 10.0
		var chart_r := well.end.x - 10.0
		var chart_w := chart_r - chart_l

		draw_rect(Rect2(chart_l - 2.0, chart_top, chart_w + 4.0, chart_h), Color(0.28, 0.22, 0.14, 0.055))

		var t_min := temp_curve[0]
		var t_max := temp_curve[0]
		for v in temp_curve:
			t_min = minf(t_min, v)
			t_max = maxf(t_max, v)
		var pad := maxf(1.5, (t_max - t_min) * 0.18)
		var lo := t_min - pad
		var hi := t_max + pad
		var span_t := maxf(2.0, hi - lo)

		if lo < 0.0 and hi > 0.0:
			var y_zero := chart_bot - clampf((0.0 - lo) / span_t, 0.0, 1.0) * chart_h
			draw_line(Vector2(chart_l, y_zero), Vector2(chart_r, y_zero), Color(0.30, 0.48, 0.64, 0.36), 1.0)
			draw_string(caption_font, Vector2(chart_l + 1.0, y_zero - 1.5), "0°", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.28, 0.44, 0.58, 0.72))

		var curve_pts := PackedVector2Array()
		var fill_pts := PackedVector2Array()
		fill_pts.append(Vector2(chart_l, chart_bot))
		var count := temp_curve.size()
		for i in count:
			var u := float(i) / float(count - 1)
			var px := chart_l + u * chart_w
			var py := chart_bot - clampf((temp_curve[i] - lo) / span_t, 0.0, 1.0) * chart_h
			curve_pts.append(Vector2(px, py))
			fill_pts.append(Vector2(px, py))
		fill_pts.append(Vector2(chart_r, chart_bot))

		var warm_fill := Color(0.76, 0.44, 0.24, 0.18) if t_max >= 14.0 else Color(0.34, 0.52, 0.68, 0.20)
		var line_col := Color("a65232") if t_max >= 14.0 else Color("3e647e")
		draw_colored_polygon(fill_pts, warm_fill)
		draw_polyline(curve_pts, line_col, 1.6, true)

		# Live current-minute bead + optional interactive scrub cursor!
		var now_u := clampf(float(minute) / 1440.0, 0.0, 1.0)
		var now_x := chart_l + now_u * chart_w
		var now_y := chart_bot - clampf((current_temp - lo) / span_t, 0.0, 1.0) * chart_h
		var live_a := 0.45 if scrub_minute >= 0 else 1.0
		draw_line(Vector2(now_x, chart_top), Vector2(now_x, chart_bot), Color(0.62, 0.25, 0.19, 0.26 * live_a), 1.0)
		draw_circle(Vector2(now_x, now_y), 3.4, Color(0.62, 0.25, 0.19, 0.26 * live_a), true, -1, true)
		draw_circle(Vector2(now_x, now_y), 2.1, Color(0.61, 0.25, 0.19, live_a), true, -1, true)
		draw_circle(Vector2(now_x - 0.5, now_y - 0.5), 0.9, Color(0.98, 0.91, 0.78, live_a), true, -1, true)

		if scrub_minute >= 0:
			var sc_u := clampf(float(scrub_minute) / 1440.0, 0.0, 1.0)
			var sc_x := chart_l + sc_u * chart_w
			var sc_temp := _sample_curve(float(scrub_minute))
			var sc_y := chart_bot - clampf((sc_temp - lo) / span_t, 0.0, 1.0) * chart_h
			draw_line(Vector2(sc_x, chart_top - 2.0), Vector2(sc_x, chart_bot), Color("9c3e2e"), 1.2)
			draw_circle(Vector2(sc_x, sc_y), 4.0, Color(0.61, 0.24, 0.18, 0.28), true, -1, true)
			draw_circle(Vector2(sc_x, sc_y), 2.4, Color("9c3e2e"), true, -1, true)
			draw_circle(Vector2(sc_x - 0.5, sc_y - 0.5), 1.0, Color("fff4dc"), true, -1, true)
			var sh_tag := String(Calendar.shichen_at(float(scrub_minute)).precise)
			var cel_tag := ("日%d°" % int(cel.sun_deg)) if sun_alt > 0.0 else (("月%d°" % roundi(rad_to_deg(asin(clampf(moon_alt, 0.0, 1.0))))) if moon_alt > 0.0 else "星夜")
			var probe_txt := "%s %02d:%02d · %d° · %s" % [sh_tag, scrub_minute / 60, scrub_minute % 60, roundi(sc_temp), cel_tag]
			var pw := caption_font.get_string_size(probe_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var px_t := clampf(well.position.x + 5.0, well.position.x + 4.0, well.end.x - pw - 4.0)
			draw_rect(Rect2(px_t - 2.0, well.position.y + 2.0, pw + 4.0, 11.0), Color(face_top.r, face_top.g, face_top.b, 0.88))
			draw_string(caption_font, Vector2(px_t, well.position.y + 10.5), probe_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("7e3224"))
		else:
			var range_tag := "%d°~%d°" % [roundi(t_min), roundi(t_max)]
			var tw := caption_font.get_string_size(range_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(caption_font, Vector2(well.end.x - tw - 5.0, well.position.y + 10.5), range_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("6c5e48") if not is_night else Color("4a5d6f"))
