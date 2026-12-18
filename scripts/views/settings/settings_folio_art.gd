extends Control
## Direct-on-washi 2x integer-pixel Japanese woodblock & instrument vignettes mounted on the
## left folio of the open Settings ledger. Zero heavy box frame, zero redundant right-page text:
## every pixel sits on the exact same 2x grid as SettingsDeskArt (560x350 -> 1120x700).

signal triple_clicked

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")

const PW := 112
const PH := 76
const TRIPLE_CLICK_WINDOW_MS := 1200

var section := 0
var elapsed := 0.0
var motion_enabled := true

var camp_scale := 1.0
var window_pinned := false
var dock_pinned := true
var reduced_motion := false

var weather_idx := 0
var season_idx := 0
var wind_signed := 0.35
var temperature_c := 12.0
var clock_minute := 480
var clock_text := "08:00"
var thunder_on := true
var rain_norm := 0.0
var snow_norm := 0.0

var save_failed := false
var save_testing := false
var backup_available := false

var economy_active := false
var economy_polluted := false

var _font: Font
var _tex: ImageTexture
var _buf := PackedByteArray()
var _dirty := true
var _anim_accum := 0.0
var _click_count := 0
var _first_click_ms := 0


func _ready() -> void:
	MotionGuard.bind(self, _sync_process, false)
	mouse_exited.connect(_reset_click_streak)
	visibility_changed.connect(_reset_click_streak)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(224, 176)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_buf.resize(PW * PH * 4)
	_font = get_theme_font("font", "CaptionLabel")
	if _font == null:
		_font = ThemeDB.fallback_font
	_sync_process()




func _has_point(point: Vector2) -> bool:
	return _illustration_rect().has_point(point)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	accept_event()
	var now := Time.get_ticks_msec()
	if _click_count == 0 or now - _first_click_ms > TRIPLE_CLICK_WINDOW_MS:
		_first_click_ms = now
		_click_count = 0
	_click_count += 1
	if _click_count == 3:
		_reset_click_streak()
		triple_clicked.emit()


func _reset_click_streak() -> void:
	_click_count = 0


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled and not reduced_motion and (section == 0 or section == 1))


func _process(delta: float) -> void:
	if not visible or not is_visible_in_tree():
		set_process(false)
		return
	if motion_enabled and not reduced_motion and (section == 0 or section == 1):
		elapsed += delta
		_anim_accum += delta
		if _anim_accum >= 0.085:
			_anim_accum = 0.0
			_dirty = true
			queue_redraw()


func set_section(idx: int) -> void:
	if section != idx:
		_reset_click_streak()
		section = idx
		_dirty = true
		queue_redraw()
	_sync_process()


func sync_display(scale_val: float, pinned: bool, reduced: bool, camp_dock_pinned := true) -> void:
	camp_scale = clampf(scale_val, 0.5, 1.0)
	window_pinned = pinned
	dock_pinned = camp_dock_pinned
	reduced_motion = reduced
	_dirty = true
	queue_redraw()
	_sync_process()


func sync_climate(season: int, weather: int, wind: float, temp: float, clock: String, thunder: bool, rain_amount := -1.0, snow_amount := -1.0) -> void:
	season_idx = clampi(season, 0, 3)
	weather_idx = clampi(weather, 0, Calendar.WEATHERS.size() - 1)
	wind_signed = clampf(wind, -1.0, 1.0)
	temperature_c = temp
	clock_text = clock
	var parts := clock.split(":")
	if parts.size() >= 2:
		clock_minute = clampi(int(parts[0]) * 60 + int(parts[1]), 0, 1439)
	thunder_on = thunder
	if rain_amount >= 0.0:
		rain_norm = clampf(rain_amount, 0.0, 1.0)
	if snow_amount >= 0.0:
		snow_norm = clampf(snow_amount, 0.0, 1.0)
	_dirty = true
	queue_redraw()


func sync_archive(failed: bool, testing: bool, has_backup: bool) -> void:
	save_failed = failed
	save_testing = testing
	backup_available = has_backup
	_dirty = true
	queue_redraw()


func sync_economy(active: bool, polluted: bool) -> void:
	economy_active = active
	economy_polluted = polluted
	_dirty = true
	queue_redraw()


func _clear() -> void:
	_buf.fill(0)


func _px(x: int, y: int, c: Color) -> void:
	if x < 0 or x >= PW or y < 0 or y >= PH or c.a <= 0.001:
		return
	var idx := (y * PW + x) * 4
	if c.a >= 0.999 or _buf[idx + 3] == 0:
		_buf[idx] = clampi(int(c.r * 255.0 + 0.5), 0, 255)
		_buf[idx + 1] = clampi(int(c.g * 255.0 + 0.5), 0, 255)
		_buf[idx + 2] = clampi(int(c.b * 255.0 + 0.5), 0, 255)
		_buf[idx + 3] = clampi(int(c.a * 255.0 + 0.5), 0, 255)
		return
	var a := c.a
	var inv := 1.0 - a
	_buf[idx] = clampi(int(float(_buf[idx]) * inv + c.r * 255.0 * a + 0.5), 0, 255)
	_buf[idx + 1] = clampi(int(float(_buf[idx + 1]) * inv + c.g * 255.0 * a + 0.5), 0, 255)
	_buf[idx + 2] = clampi(int(float(_buf[idx + 2]) * inv + c.b * 255.0 * a + 0.5), 0, 255)
	_buf[idx + 3] = maxi(_buf[idx + 3], clampi(int(a * 255.0 + 0.5), 0, 255))


func _rect(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(maxi(0, y0), mini(PH - 1, y1) + 1):
		for x in range(maxi(0, x0), mini(PW - 1, x1) + 1):
			_px(x, y, c)


func _line(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy
	var x := x0
	var y := y0
	while true:
		_px(x, y, c)
		if x == x1 and y == y1:
			break
		var e2 := err * 2
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy


func _disc(cx: int, cy: int, rad: float, c: Color) -> void:
	var ri := ceili(rad)
	var r2 := rad * rad
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			if float(dx * dx + dy * dy) <= r2:
				_px(cx + dx, cy + dy, c)


func _rebuild_texture() -> void:
	_clear()
	match section:
		0: _paint_display_px()
		1: _paint_climate_px()
		2, 5: _paint_archive_px()
		3: _paint_controls_px()
		4: _paint_abacus_px()
	var img := Image.create_from_data(PW, PH, false, Image.FORMAT_RGBA8, _buf)
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img)
	_dirty = false


func _paint_display_px() -> void:
	# 2x integer-pixel miniature Japanese shoji screen showing live camp scale, pushpin & leaf motion!
	var sl := 8
	var sr := PW - 9
	var st := 6
	var sb := PH - 10
	# Soft drop shadow + slender carved hinoki wood bezel (2px wide, warm beveled top).
	_rect(sl + 1, st + 2, sr + 1, sb + 2, Color(0.18, 0.12, 0.07, 0.18))
	_rect(sl, st, sr, sb, Color("573f2c"))
	_rect(sl + 1, st, sr - 1, st, Color("866343"))
	_rect(sl + 1, sb, sr - 1, sb, Color("3c2a1c"))
	# 4 tiny brass corner studs on bezel.
	for bp in [Vector2i(sl + 1, st + 1), Vector2i(sr - 1, st + 1), Vector2i(sl + 1, sb - 1), Vector2i(sr - 1, sb - 1)]:
		_px(bp.x, bp.y, Color("d8ae56"))

	var gl := sl + 2
	var gr := sr - 2
	var gt := st + 2
	var gb := sb - 2
	# Soft warm ink-wash sky gradient inside screen.
	for y in range(gt, gb + 1):
		var ty := float(y - gt) / float(gb - gt)
		var sky := Color("cddce3").lerp(Color("e7e6dc"), ty)
		_rect(gl, y, gr, y, sky)
	# Distant misty mountain ridge in crisp 1px silhouette.
	var ridge_y := gb - 13
	for x in range(gl, gr + 1):
		var u := float(x - gl) / float(gr - gl)
		var h := int(roundf(sin(u * PI * 1.9 + 0.4) * 3.0 + sin(u * PI * 3.7) * 1.8))
		_rect(x, ridge_y - h, x, gb, Color("b4c2c5"))
		_rect(x, ridge_y + 3 - h / 2, x, gb, Color("9cb0b0"))

	# Gentle drifting autumn leaves across sky (freeze cleanly when reduced_motion is ON!).
	var t := 0.0 if reduced_motion else elapsed
	for i in 4:
		var fi := float(i)
		var lx := gl + 3 + int(fposmod(fi * 23.0 + t * (7.0 + fi * 1.5), float(gr - gl - 6)))
		var ly := gt + 3 + int(fposmod(fi * 9.0 + t * (3.5 + fi * 0.8), float(gb - gt - 20)))
		var lc := Color("bf5e3c", 0.42 if reduced_motion else 0.88)
		_px(lx, ly, lc)
		_px(lx + 1, ly, lc.lightened(0.18))

	# Miniature open-ledger management window floating in upper center.
	var ml := gl + 20
	var mr := gr - 20
	var mt := gt + 6
	var mb := gt + 30
	_rect(ml + 1, mt + 1, mr + 1, mb + 1, Color(0.14, 0.10, 0.06, 0.24))
	_rect(ml, mt, mr, mb, Color("4a3524"))
	_rect(ml + 1, mt + 1, mr - 1, mb - 1, Color("faf4e6"))
	var spine := ml + 17
	_rect(ml + 1, mt + 1, spine - 1, mb - 1, Color("f0e5cd"))
	_rect(spine, mt + 1, spine, mb - 1, Color("b8a586"))
	_rect(spine, mt + 1, spine, mt + 3, Color("a63d2d")) # tiny crimson ribbon
	# Miniature lines on right page.
	_rect(spine + 3, mt + 5, mr - 5, mt + 5, Color("b09f82"))
	_rect(spine + 3, mt + 9, mr - 9, mt + 9, Color("d1c3a8"))
	_rect(spine + 3, mt + 13, mr - 7, mt + 13, Color("d1c3a8"))
	_rect(spine + 3, mt + 17, mr - 11, mt + 17, Color("d1c3a8"))
	if window_pinned:
		# Glowing pixel brass-and-crimson pushpin with tiny needle anchored into the top-right corner.
		_line(mr - 2, mt + 3, mr, mt + 1, Color("3c2a1c"))
		_disc(mr + 1, mt, 3.2, Color("d9ad52"))
		_disc(mr + 1, mt, 1.8, Color("b83f2d"))
		_px(mr, mt - 1, Color("fff2b8"))
	# Subtle diagonal glass sheen glint in top-left of screen.
	_line(gl + 2, gt + 5, gl + 5, gt + 2, Color(1.0, 1.0, 1.0, 0.26))
	_line(gl + 2, gt + 8, gl + 8, gt + 2, Color(1.0, 1.0, 1.0, 0.14))

	# Live dynamically scaled 3-pavilion camp dock strip along bottom of screen!
	var gw := gr - gl + 1
	var dw := clampi(roundi(float(gw) * camp_scale), 36, gw)
	var dh := clampi(roundi(11.0 * (0.76 + camp_scale * 0.24)), 9, 12)
	var dl := gl + (gw - dw) / 2
	var dr := dl + dw - 1
	var dt := gb - dh
	_rect(dl, dt, dr, gb, Color("5c7058"))
	_rect(dl, dt, dr, dt + dh / 2 - 1, Color("7f9cb0"))
	# Three crisp Japanese roofs (storehouse, main hall, tea house).
	for pav in [[0.22, 4, 3], [0.50, 6, 4], [0.78, 4, 3]]:
		var pcx := dl + roundi(float(dw) * float(pav[0]))
		var hw: int = maxi(3, roundi(float(pav[1]) * clampf(camp_scale + 0.15, 0.7, 1.0)))
		var wh: int = pav[2]
		_rect(pcx - hw + 1, gb - wh - 1, pcx + hw - 1, gb - 2, Color("5f432c"))
		_px(pcx, gb - wh, Color("f6d57a")) # tiny warm lantern window!
		for ry in range(0, 3):
			_rect(pcx - hw + ry, gb - wh - 2 - ry, pcx + hw - ry, gb - wh - 2 - ry, Color("38271a"))
	_rect(dl, gb - 1, dr, gb, Color("6e5036"))
	if dock_pinned:
		# Subtle golden corner pin stud showing desktop dock stays on top.
		_rect(dr - 2, dt + 1, dr - 1, dt + 2, Color("e6c166"))
		_px(dr - 2, dt + 1, Color("fff2b8"))

	# Minimal carved wooden monitor foot below bezel.
	var cx := PW / 2
	_rect(cx - 6, sb + 1, cx + 6, sb + 3, Color("5c432e"))
	_rect(cx - 12, sb + 4, cx + 12, sb + 5, Color("443122"))
	_rect(cx - 11, sb + 4, cx + 11, sb + 4, Color("78583c"))


func _paint_climate_px() -> void:
	# 2x integer-pixel Edo Sundial Sky-Arc (日晷) + Fluttering Wind Pennant (风旗) directly on washi!
	var dl := 10
	var dr := PW - 11
	var dt := 4
	var db := 38
	var is_night := clock_minute < 330 or clock_minute >= 1170
	var is_dusk := (clock_minute >= 330 and clock_minute < 430) or (clock_minute >= 1040 and clock_minute < 1170)
	var is_overcast := rain_norm > 0.05 or snow_norm > 0.05 or weather_idx in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
	var sky_top := Color("24324a") if is_night else (Color("c77d56") if is_dusk else Color("7ea8c4"))
	var sky_bot := Color("374a6b") if is_night else (Color("e8bc89") if is_dusk else Color("bdd4df"))
	if is_overcast:
		sky_top = sky_top.lerp(Color("455260") if is_night else Color("8b98a2"), 0.42)
		sky_bot = sky_bot.lerp(Color("5d6a76") if is_night else Color("bfc8cc"), 0.42)
	# Subtle recessed woodblock ink rim around sky window.
	_rect(dl - 1, dt - 1, dr + 1, db + 1, Color(0.32, 0.24, 0.16, 0.26))
	for y in range(dt, db - 5):
		var ty := float(y - dt) / float(db - 5 - dt)
		_rect(dl, y, dr, y, sky_top.lerp(sky_bot, ty))
	# Grounded courtyard horizon band (gains quiet frost rim during snowfall).
	var ground_col := Color("434d42") if is_night else Color("718365")
	_rect(dl, db - 5, dr, db, ground_col)
	_rect(dl, db - 5, dr, db - 5, Color("dce5ea") if snow_norm > 0.06 else ground_col.lightened(0.12))

	# Pixel dotted sun/moon arc (卯 -> 午 -> 酉).
	var acx := PW / 2
	var acy := db - 5
	var rx := float(dr - dl) * 0.39
	var ry := 21.0
	for step in range(0, 29, 2):
		var ang := PI + (float(step) / 28.0) * PI
		_px(acx + roundi(cos(ang) * rx), acy + roundi(sin(ang) * ry), Color(0.98, 0.93, 0.78, 0.55))
	# Tiny horizon brass notches at 卯, 午, 酉.
	for nx in [dl + 8, acx, dr - 8]:
		_rect(nx, db - 4, nx, db - 2, Color("f0e2c0"))

	# Pixel golden sun or silver crescent moon along arc.
	var day_frac := float(clock_minute) / 1440.0
	var orb_u := clampf((float(clock_minute) - 300.0) / 840.0, 0.0, 1.0) if not is_night else clampf(fposmod(day_frac + 0.25, 1.0), 0.14, 0.86)
	var oang := PI + orb_u * PI
	var ox := acx + roundi(cos(oang) * rx)
	var oy := acy + roundi(sin(oang) * ry)
	if is_night:
		_disc(ox, oy, 3.6, Color(0.84, 0.90, 1.0, 0.25))
		_disc(ox, oy, 2.3, Color("eef4ff"))
		_disc(ox + 1, oy - 1, 1.8, sky_top.lerp(sky_bot, 0.4))
		# 3 tiny twinkling stars at night.
		for st_pt in [Vector2i(dl + 12, dt + 6), Vector2i(dr - 15, dt + 9), Vector2i(acx + 18, dt + 5)]:
			_px(st_pt.x, st_pt.y, Color("f7f2dc"))
	else:
		_disc(ox, oy, 4.4, Color(1.0, 0.88, 0.48, 0.30))
		_disc(ox, oy, 2.6, Color("ffd976"))
		_px(ox - 1, oy - 1, Color("fff7d4"))

	# Restrained live woodblock precipitation micro-scene inside the sky window (rain streaks, snow motes, quiet storm glint).
	var pt := 0.0 if reduced_motion else elapsed
	var sky_w := dr - dl - 2
	var sky_h := db - 6 - dt
	if rain_norm > 0.04:
		var r_count := clampi(roundi(5.0 + rain_norm * 10.0), 5, 14)
		var slant := clampi(roundi(wind_signed * 3.0), -2, 2)
		var rcol := Color(0.84, 0.91, 0.96, 0.62 if not is_night else 0.48)
		for ri in r_count:
			var f := float(ri)
			var rx_p := dl + 2 + int(fposmod(f * 13.7 + pt * (9.0 * wind_signed + 2.0), float(sky_w)))
			var ry_p := dt + 1 + int(fposmod(f * 7.3 + pt * (22.0 + rain_norm * 14.0), float(sky_h - 3)))
			_line(rx_p, ry_p, clampi(rx_p + slant, dl + 1, dr - 1), mini(db - 6, ry_p + 3), rcol)
	if snow_norm > 0.04:
		var s_count := clampi(roundi(7.0 + snow_norm * 11.0), 7, 16)
		var scol := Color(0.97, 0.98, 1.0, 0.86)
		for si in s_count:
			var f := float(si)
			var sx_p := dl + 2 + int(fposmod(f * 11.3 + sin(pt * 1.4 + f) * 2.5 + pt * wind_signed * 4.0, float(sky_w)))
			var sy_p := dt + 1 + int(fposmod(f * 5.9 + pt * (6.5 + snow_norm * 5.0), float(sky_h - 1)))
			_px(sx_p, sy_p, scol)
	if thunder_on and weather_idx in [5, 10] and not reduced_motion and fposmod(elapsed, 6.4) > 6.22:
		var lx := dl + 20 + int(fposmod(floorf(elapsed), 5.0)) * 12
		_line(lx, dt + 1, lx - 2, dt + 10, Color("fff6c4"))
		_line(lx - 2, dt + 10, lx + 1, dt + 18, Color("ffe58a"))

	# Lower half: pixel courtyard wooden mast + crimson fluttering wind pennant directly on washi!
	var mx := PW / 2
	var mtop := db + 6
	var mbot := PH - 6
	_rect(mx - 1, mtop, mx, mbot, Color("5a402a"))
	_px(mx - 1, mtop, Color("8a6544"))
	_rect(mx - 1, mtop - 2, mx, mtop - 1, Color("d4a44a")) # brass finial
	_px(mx - 1, mtop - 2, Color("faeaad"))
	_rect(mx - 6, mbot, mx + 6, mbot + 1, Color("725439"))
	_rect(mx - 8, mbot + 2, mx + 8, mbot + 2, Color(0.28, 0.20, 0.12, 0.24))
	# Tiny cardinal stones left & right.
	_rect(dl + 2, mbot, dl + 4, mbot + 1, Color("b2a286"))
	_rect(dr - 4, mbot, dr - 2, mbot + 1, Color("b2a286"))

	# Pixel crimson wind pennant streaming left or right according to wind_signed.
	var strength := absf(wind_signed)
	var dir := -1 if wind_signed < 0.0 else 1
	var flen := maxi(6, roundi(32.0 * maxf(0.20, strength)))
	var droop := roundi((1.0 - strength) * 5.0)
	var flutter := 0.0 if (reduced_motion or strength < 0.04) else sin(elapsed * (4.5 + strength * 7.5)) * (1.2 + strength * 1.4)
	for step in range(1, flen + 1):
		var u := float(step) / float(flen)
		var fx := mx + dir * step
		var fy := mtop + 2 + roundi(u * float(droop) + sin(u * 4.2 + flutter) * u * (1.6 if strength > 0.05 else 0.0))
		var half_h := 3 if u < 0.55 else (2 if u < 0.85 else 1)
		# Swallowtail notch at the very tip.
		if u > 0.82:
			_px(fx, fy - half_h, Color("a63d2d"))
			_px(fx, fy + half_h, Color("8c3022"))
		else:
			for dy in range(-half_h, half_h + 1):
				var fc := Color("a63d2d")
				if dy == 0 and u < 0.76:
					fc = Color("f6ecda") # crisp white center stripe
				elif dy == -half_h:
					fc = Color("c2523f")
				elif dy == half_h:
					fc = Color("7e2a1e")
				_px(fx, fy + dy, fc)


func _paint_archive_px() -> void:
	# 2x integer-pixel bound parchment travel scroll + carved vermilion wax seal + backup scroll!
	var sl := 18
	var sr := PW - 19
	var st := 10
	var sb := 42
	# Soft scroll cast shadow on washi.
	_rect(sl + 2, st + 2, sr + 2, sb + 3, Color(0.20, 0.14, 0.08, 0.16))
	# Turned dark-walnut wooden scroll end rollers with brass caps.
	for rx in [sl - 4, sr + 1]:
		_rect(rx, st - 3, rx + 3, sb + 3, Color("4f3825"))
		_rect(rx + 1, st - 3, rx + 1, sb + 3, Color("7d5b3d"))
		_rect(rx, st - 5, rx + 3, st - 4, Color("c99c46"))
		_px(rx + 1, st - 5, Color("f7dc8d"))
		_rect(rx, sb + 4, rx + 3, sb + 5, Color("c99c46"))
		_px(rx + 1, sb + 4, Color("f7dc8d"))
	# Handmade cream parchment scroll body with subtle paper curl.
	_rect(sl, st, sr, sb, Color("fbf6e8"))
	_rect(sl, st, sr, st + 1, Color("fffdf6"))
	_rect(sl, sb - 2, sr, sb, Color("dfd2b5"))
	# Faint classical writing lines inside the scroll.
	for ly in [st + 6, st + 10, sb - 10, sb - 6]:
		_rect(sl + 6, ly, sr - 6, ly, Color(0.42, 0.32, 0.21, 0.14))
	# Woven crimson & gold silk tie band across scroll waist.
	var cy := (st + sb) / 2
	_rect(sl, cy - 2, sr, cy + 2, Color("9c3e2e"))
	_rect(sl, cy, sr, cy, Color("d9ad52"))

	# Large crisp pixel carved round seal reflecting live save state (安 / 暂 / 警)!
	var cx := PW / 2
	var scol := Color("b03b2a") if save_failed else (Color("b57b2a") if save_testing else Color("9e3d2d"))
	_disc(cx + 1, cy + 1, 10.5, Color(0.14, 0.08, 0.04, 0.24))
	_disc(cx, cy, 10.2, scol)
	_disc(cx, cy, 8.6, scol.lightened(0.08))
	# Outer pixel ring in ivory/gold.
	for a_i in 32:
		var ang := float(a_i) / 32.0 * TAU
		_px(cx + roundi(cos(ang) * 8.2), cy + roundi(sin(ang) * 8.2), Color("f5e4be"))
	# Pixel-carved seal core glyph (crisp traditional Edo double-diamond crest or alert mark).
	var glyph := [
		"...#...",
		"..#.#..",
		".#...#.",
		"#..#..#",
		".#...#.",
		"..#.#..",
		"...#...",
	] if not save_failed and not save_testing else [
		"...#...",
		"..###..",
		"..###..",
		"...#...",
		".......",
		"..###..",
		"...#...",
	]
	for gy in glyph.size():
		var gs: String = glyph[gy]
		for gx in gs.length():
			if gs[gx] == "#":
				_px(cx - 3 + gx, cy - 3 + gy, Color("fbf3e0"))

	# Secondary smaller backup scroll nestled quietly beneath (lit ivory+gold if backup exists, quiet faded outline if empty).
	var bl := 28
	var br := PW - 29
	var bt := 53
	var bb := 65
	if backup_available:
		_rect(bl + 1, bt + 1, br + 1, bb + 2, Color(0.18, 0.12, 0.06, 0.16))
		for rx in [bl - 3, br + 1]:
			_rect(rx, bt - 1, rx + 2, bb + 1, Color("5c422c"))
			_px(rx + 1, bt - 2, Color("d4a44a"))
			_px(rx + 1, bb + 2, Color("d4a44a"))
		_rect(bl, bt, br, bb, Color("f6eedc"))
		_rect(bl, bt + 5, br, bt + 7, Color("4d7552")) # jade silk tie = backup ready!
		_rect(cx - 2, bt + 4, cx + 2, bt + 8, Color("d4a44a"))
	else:
		# Quiet faint dotted outline silhouette of an empty scroll cradle.
		for x in range(bl, br + 1, 2):
			_px(x, bt, Color(0.45, 0.36, 0.25, 0.30))
			_px(x, bb, Color(0.45, 0.36, 0.25, 0.30))
		for y in range(bt, bb + 1, 2):
			_px(bl, y, Color(0.45, 0.36, 0.25, 0.30))
			_px(br, y, Color(0.45, 0.36, 0.25, 0.30))
		_rect(cx - 3, (bt + bb) / 2, cx + 3, (bt + bb) / 2, Color(0.45, 0.36, 0.25, 0.26))


func _paint_controls_px() -> void:
	# 2x integer-pixel minimalist study desk instrument vignette: carved ivory mouse + miniature ledger & corner float!
	# Left: rounded pixel ivory-and-cedar mouse (x=22..44, y=14..52).
	var mx := 33
	var my := 14
	for dy in range(0, 38):
		var hw := 10
		if dy < 3:
			hw = 6 + dy
		elif dy > 33:
			hw = 10 - (dy - 33)
		_rect(mx - hw + 1, my + dy + 2, mx + hw + 1, my + dy + 2, Color(0.18, 0.12, 0.06, 0.14))
		_rect(mx - hw, my + dy, mx + hw, my + dy, Color("faf4e6"))
		_px(mx - hw, my + dy, Color("d2c3a4"))
		_px(mx + hw, my + dy, Color("d2c3a4"))
		if dy >= 35:
			_rect(mx - hw, my + dy, mx + hw, my + dy, Color("cfc0a2"))
	_rect(mx - 9, my + 14, mx + 9, my + 14, Color("cbbba0"))
	_rect(mx, my + 1, mx, my + 14, Color("cbbba0"))
	# Crimson & brass tactile scroll wheel.
	_rect(mx - 2, my + 4, mx + 2, my + 10, Color("9e4232"))
	_rect(mx - 1, my + 5, mx + 1, my + 9, Color("e6c880"))
	_px(mx, my + 7, Color("7d3124"))

	# Right: crisp miniature open ledger & floating corner badge (x=58..94, y=18..50).
	var wl := 58
	var wr := 94
	var wt := 18
	var wb := 48
	_rect(wl + 1, wt + 2, wr + 1, wb + 2, Color(0.18, 0.12, 0.06, 0.16))
	_rect(wl, wt, wr, wb, Color("563e2b"))
	_rect(wl + 2, wt + 5, wr - 2, wb - 2, Color("faf4e6"))
	_rect(wr - 5, wt + 1, wr - 2, wt + 3, Color("d4a44a")) # tiny corner collapse dot
	# Subtle miniature floating badge tucked at bottom-right.
	_rect(wl + 5, wt + 9, wl + 21, wb - 6, Color("e9dfc7"))
	_rect(wr - 12, wb - 12, wr - 3, wb - 4, Color("9e4232"))
	_rect(wr - 10, wb - 10, wr - 5, wb - 6, Color("f6ecda"))
	# Small pixel dotted motion arc linking main frame to floating badge.
	for step in range(0, 5):
		_px(wl + 18 + step * 2, wt + 17 + step, Color("9e4232"))


func _paint_abacus_px() -> void:
	# 2x integer-pixel Japanese wooden soroban abacus (和式算盘) with brass corner studs & gilded calculation beads!
	var fl := 10
	var fr := PW - 11
	var ft := 10
	var fb := PH - 12
	_rect(fl + 1, ft + 2, fr + 2, fb + 2, Color(0.16, 0.10, 0.05, 0.22))
	_rect(fl, ft, fr, fb, Color("493322"))
	_rect(fl + 1, ft, fr - 1, ft, Color("7a5b3e"))
	_rect(fl + 1, fb, fr - 1, fb, Color("2e1f14"))
	for bp in [Vector2i(fl + 1, ft + 1), Vector2i(fr - 1, ft + 1), Vector2i(fl + 1, fb - 1), Vector2i(fr - 1, fb - 1)]:
		_px(bp.x, bp.y, Color("e3be68"))

	var il := fl + 3
	var ir := fr - 3
	var it := ft + 3
	var ib := fb - 3
	_rect(il, it, ir, ib, Color("f3ead5"))
	# Reckoning beam with antique brass inlay.
	var beam_y := it + 13
	_rect(il, beam_y, ir, beam_y + 2, Color("493322"))
	_rect(il, beam_y + 1, ir, beam_y + 1, Color("d4a44a"))

	var cols := 6
	var span := float(ir - il) / float(cols)
	var active_counts := [2, 1, 2, 1, 0, 2]
	for c in cols:
		var rx := il + roundi(span * (float(c) + 0.5))
		_rect(rx, it, rx, ib, Color("b8a27c"))
		var top_engaged := economy_active and (c % 2 == 0)
		var ty := beam_y - 4 if top_engaged else it + 4
		_paint_bead(rx, ty, economy_active and top_engaged)
		var engaged: int = active_counts[c] if economy_active else 0
		for b in 3:
			var is_up := b < engaged
			var by := beam_y + 6 + b * 6 if is_up else ib - 4 - (2 - b) * 6
			_paint_bead(rx, by, economy_active and is_up)


func _paint_bead(cx: int, cy: int, gilded: bool) -> void:
	# Authentic carved hexagonal/diamond Japanese soroban bead profile.
	var body := Color("c9983b") if gilded else Color("7d5536")
	var hi := Color("f8e39a") if gilded else Color("b3855d")
	var ridge := Color("e6bd64") if gilded else Color("966a47")
	var sh := Color("875e1c") if gilded else Color("4a301d")
	_rect(cx - 1, cy - 2, cx + 1, cy - 2, hi)
	_rect(cx - 3, cy - 1, cx + 3, cy - 1, ridge)
	_rect(cx - 4, cy, cx + 4, cy, body)
	_px(cx - 1, cy - 1, hi)
	_px(cx, cy, hi)
	_rect(cx - 3, cy + 1, cx + 3, cy + 1, body.darkened(0.14))
	_rect(cx - 1, cy + 2, cx + 1, cy + 2, sh)
	_px(cx - 4, cy, sh)
	_px(cx + 4, cy, sh)


func _illustration_rect() -> Rect2:
	if size.x < 80.0 or size.y < 80.0:
		return Rect2()
	# Center crisp exact 2x pixel vignette directly on the handmade washi left page (zero grey box!).
	var draw_w := float(PW * 2)
	var draw_h := float(PH * 2)
	if draw_w > size.x:
		var s := floorf(size.x / float(PW))
		draw_w = float(PW) * maxf(1.0, s)
		draw_h = float(PH) * maxf(1.0, s)
	var ox := floorf((size.x - draw_w) * 0.5)
	var oy := floorf((size.y - draw_h - 14.0) * 0.5) + 12.0
	return Rect2(ox, oy, draw_w, draw_h)


func _draw() -> void:
	var illustration := _illustration_rect()
	if not illustration.has_area():
		return
	if _dirty or _tex == null:
		_rebuild_texture()
	# Quiet 4-character woodblock vignette label directly in muted ink (zero redundant status text!).
	var titles := [
		GameText.settings_ui("settings_folio_art.draw.titles_display"),
		GameText.settings_ui("settings_folio_art.draw.titles"),
		GameText.settings_ui("settings_folio_art.draw.titles_2"),
		GameText.settings_ui("settings_folio_art.draw.titles_3"),
		GameText.settings_ui("settings_folio_art.draw.titles_4"),
	]
	if _font != null and section >= 0 and section < titles.size() and not titles[section].is_empty():
		var title: String = titles[section]
		var sz := UI.Typography.text_size(_font, title, 11)
		UI.Typography.draw_text(self, _font, Vector2(floorf((size.x - sz.x) * 0.5), floorf(illustration.position.y - 4.0)), title, 11, UI.MUTED)
	if _tex != null:
		draw_texture_rect(_tex, illustration, false)
