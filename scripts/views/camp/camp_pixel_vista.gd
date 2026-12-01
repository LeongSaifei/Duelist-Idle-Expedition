@tool
extends Control
## Unified pixel-art distant mountain vista, seasonal hills, valley mist & low village backdrop
## for CampDock. Replaces clashing legacy illustrated waterfalls/mountains with zero-outline
## atmospheric pixel silhouettes matching the foreground pixel-art settlement.

var daylight := Vector3.ZERO
var season := 0
var overcast := 0.0
var snow_depth := 0.0
var wind := 0.0
var afterglow := 0.0
var dust_haze := 0.0
var rime := 0.0
var motion_enabled := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_environment(new_daylight: Vector3, new_season: int, new_overcast: float, new_snow_depth: float, new_wind: float, new_afterglow := 0.0, new_dust_haze := 0.0, new_rime := 0.0) -> void:
	var s := clampi(new_season, 0, 3)
	var ov := clampf(new_overcast, 0.0, 1.0)
	var sn := clampf(new_snow_depth, 0.0, 1.0)
	var ag := clampf(new_afterglow, 0.0, 1.0)
	var dh := clampf(new_dust_haze, 0.0, 1.0)
	var rm := clampf(new_rime, 0.0, 1.0)
	if not daylight.is_equal_approx(new_daylight) or season != s or not is_equal_approx(overcast, ov) or not is_equal_approx(snow_depth, sn) or not is_equal_approx(wind, new_wind) or not is_equal_approx(afterglow, ag) or not is_equal_approx(dust_haze, dh) or not is_equal_approx(rime, rm):
		daylight = new_daylight
		season = s
		overcast = ov
		snow_depth = sn
		wind = new_wind
		afterglow = ag
		dust_haze = dh
		rime = rm
		queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	queue_redraw()


func _env_tint(col: Color, depth_fade := 0.0) -> Color:
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var out := col
	# Overcast desaturates and cools distant silhouettes softly
	var grey := Color(out.get_luminance(), out.get_luminance(), out.get_luminance())
	out = out.lerp(grey * Color(0.84, 0.89, 0.94), overcast * 0.55)
	# Warm sunset haze & fiery afterglow (enhanced on distant Mt. Fuji!)
	var sunset_tint := Color(1.06, 0.78, 0.62) if depth_fade > 0.4 else Color(1.04, 0.82, 0.68)
	out = out.lerp(out * sunset_tint + Color(0.08, 0.03, 0.01) * depth_fade, dusk * 0.75)
	if afterglow > 0.02:
		out = out.lerp(out * Color(1.18, 0.78, 0.66) + Color(0.11, 0.035, 0.022) * (0.4 + 0.6 * depth_fade), afterglow * 0.46)
	if dust_haze > 0.02:
		out = out.lerp(Color("cbb185"), dust_haze * (0.28 + 0.32 * depth_fade))
	if rime > 0.05:
		out = out.lerp(Color("d6e8f2"), rime * 0.24 * (0.3 + 0.7 * depth_fade))
	# Moonlit night shift
	var night_col := out * Color(0.28, 0.38, 0.57) + Color(0.02, 0.04, 0.08) * (0.4 + depth_fade * 0.6)
	out = out.lerp(night_col, dark)
	out.a = col.a
	return out


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 64.0 or h < 48.0:
		return
	var horizon := h - 31.0
	var p := 2.0 # Clean 2px logical pixel step so distant silhouettes stay crisp & atmospheric

	# 1. Far Misty Mountain Range + Serene Pixel Mt. Fuji (right-center, zero hard outline)
	var far_palette: Array[Color] = [
		Color("9bb0ab"), # Spring mist-jade
		Color("84a3a7"), # Summer blue-teal
		Color("aea592"), # Autumn warm haze
		Color("93a4b3"), # Winter slate-frost
	]
	var far_col := _env_tint(far_palette[season], 0.85)
	var far_hi := _env_tint(far_palette[season].lightened(0.16), 0.88)
	var snow_col := _env_tint(Color("e8ecef"), 0.72)

	var x := 0.0
	while x < w:
		var u := x / maxf(w, 1.0)
		var ridge := 18.0 + sin(u * TAU * 2.0 + 0.5) * 9.0 + sin(u * TAU * 5.0 + 1.8) * 4.5 + cos(u * TAU * 9.0) * 2.0
		# Soft serene Mt. Fuji silhouette near u = 0.73 (right of Achievements)
		var fuji_d := absf(u - 0.735)
		var fuji_h := 0.0
		if fuji_d < 0.115:
			var f := 1.0 - fuji_d / 0.115
			fuji_h = pow(f, 1.35) * 58.0
			if fuji_d < 0.011:
				fuji_h = minf(fuji_h, 54.0) # Flat crater crown
		# Secondary gentle distant peak on left-center (u = 0.34, replaces old harsh waterfall!)
		var left_d := absf(u - 0.345)
		var left_h := 0.0
		if left_d < 0.14:
			var lf := 1.0 - left_d / 0.14
			left_h = pow(lf, 1.45) * 38.0 + sin(u * 42.0) * 2.0

		var total_h := floorf(maxf(ridge, maxf(fuji_h, left_h)) / p) * p
		if total_h > 0.0:
			var top_y := horizon - total_h
			draw_rect(Rect2(x, top_y, p, total_h + 4.0), far_col)
			# Subtle sunlit left-slope highlight
			if fuji_h >= ridge and fuji_h >= left_h and u < 0.735:
				draw_rect(Rect2(x, top_y, p, minf(6.0, total_h)), far_hi)
			# Iconic snow cap on Mt. Fuji (thicker in winter / snow)
			var cap_threshold := 30.0 - (10.0 if season == 3 else 0.0) - snow_depth * 8.0
			if fuji_h > cap_threshold:
				var jag := floorf(sin(u * 190.0) * 2.0) * p
				var cap_h := maxf(p, floorf((fuji_h - cap_threshold + jag) / p) * p)
				draw_rect(Rect2(x, top_y, p, minf(cap_h, total_h)), snow_col)
		x += p

	# 2. Soft Valley Mist Band separating far peaks from midground foothills
	var mist_palette: Array[Color] = [
		Color(0.87, 0.90, 0.84, 0.36),
		Color(0.82, 0.89, 0.86, 0.28),
		Color(0.91, 0.86, 0.76, 0.34),
		Color(0.84, 0.88, 0.92, 0.42),
	]
	var mist_col := _env_tint(mist_palette[season], 0.92)
	draw_rect(Rect2(0.0, horizon - 20.0, w, 12.0), Color(mist_col.r, mist_col.g, mist_col.b, mist_col.a * 0.55))
	draw_rect(Rect2(0.0, horizon - 10.0, w, 12.0), mist_col)

	# 3. Midground Rolling Hills & Distant Cedar Ridge
	var mid_palette: Array[Color] = [
		Color("7c9580"), # Spring soft sage-pine
		Color("648470"), # Summer deep cedar
		Color("9b8868"), # Autumn ochre-amber hill
		Color("798b96"), # Winter cool frost-hill
	]
	var mid_col := _env_tint(mid_palette[season], 0.50)
	var mid_shade := _env_tint(mid_palette[season].darkened(0.14), 0.42)
	x = 0.0
	var col_idx := 0
	while x < w:
		var u := x / maxf(w, 1.0)
		var hill := 11.0 + sin(u * TAU * 3.0 + 1.1) * 6.0 + cos(u * TAU * 7.0 + 0.4) * 3.0
		# Tiny jagged cedar canopy tips along midground hills
		var pine := 0.0
		if (col_idx % 3) == 0:
			pine = 2.0 + float((col_idx * 7) % 3) * p
		var hh := floorf((hill + pine) / p) * p
		if hh > 0.0:
			draw_rect(Rect2(x, horizon - hh, p, hh + 4.0), mid_col)
			if snow_depth > 0.20 and pine > 0.0:
				var tip_snow := _env_tint(Color(0.90, 0.94, 0.96, clampf(snow_depth * 0.85, 0.0, 0.85)), 0.50)
				draw_rect(Rect2(x, horizon - hh, p, p), tip_snow)
		x += p
		col_idx += 1

	# Subtle distant miniature hillside pagoda silhouette on left-center ridge (u = 0.37, tiny atmospheric landmark)
	var pag_x := floorf((w * 0.372) / p) * p
	var pag_y := horizon - 16.0
	var pag_col := _env_tint(mid_palette[season].darkened(0.18), 0.55)
	draw_rect(Rect2(pag_x - 6.0, pag_y - 2.0, 14.0, 4.0), pag_col)
	draw_rect(Rect2(pag_x - 4.0, pag_y - 8.0, 10.0, 6.0), pag_col)
	draw_rect(Rect2(pag_x - 5.0, pag_y - 10.0, 12.0, 2.0), pag_col)
	draw_rect(Rect2(pag_x - 3.0, pag_y - 15.0, 8.0, 5.0), pag_col)
	draw_rect(Rect2(pag_x - 4.0, pag_y - 17.0, 10.0, 2.0), pag_col)
	draw_rect(Rect2(pag_x, pag_y - 22.0, 2.0, 5.0), pag_col)

	# 4. Near Village Hedge / Distant Shrub Line + Subtle Timber Fence in Building Gaps (breaks flat shelf!)
	var hedge_palette: Array[Color] = [
		Color("678062"), # Spring fresh hedge
		Color("527154"), # Summer lush hedge
		Color("877250"), # Autumn russet hedge
		Color("69787d"), # Winter frost shrub
	]
	var hedge_col := _env_tint(hedge_palette[season], 0.25)
	var fence_col := _env_tint(Color("6b523b"), 0.18)
	var fence_hi := _env_tint(Color("8a6d50"), 0.18)

	# Low broken village garden shrubs right behind GrassGround top
	x = 0.0
	var idx := 0
	while x < w:
		var u := x / maxf(w, 1.0)
		var shrub := 3.0 + sin(u * TAU * 13.0 + 0.7) * 2.5 + cos(u * TAU * 23.0) * 1.8
		var sh := floorf(maxf(2.0, shrub) / p) * p
		draw_rect(Rect2(x, horizon - sh, p, sh + 3.0), hedge_col if (idx % 2 == 0) else mid_shade)
		x += p
		idx += 1

	# Quiet wooden estate fence spans tucked into natural village gaps between facilities
	for span in [Vector2(0.185, 0.245), Vector2(0.365, 0.425), Vector2(0.585, 0.640), Vector2(0.768, 0.818)]:
		var fx0 := floorf((w * span.x) / p) * p
		var fx1 := floorf((w * span.y) / p) * p
		var fy := horizon - 6.0
		# Horizontal timber rails
		draw_rect(Rect2(fx0, fy + 1.0, fx1 - fx0, 2.0), fence_col)
		draw_rect(Rect2(fx0, fy + 4.0, fx1 - fx0, 2.0), fence_col)
		# Vertical fence posts every 10px
		var px := fx0
		while px <= fx1 - 2.0:
			draw_rect(Rect2(px, fy - 1.0, 2.0, 8.0), fence_col)
			draw_rect(Rect2(px, fy - 1.0, 1.0, 6.0), fence_hi)
			px += 10.0
