extends RefCounted
## Stateless astronomical, intraday microclimate, phenomenon & blessing evaluators
## extracted from camp_calendar_model.gd (zero circular preloads: receives calendar script via parameter).

const _RareWeather = preload("res://scripts/models/camp/camp_rare_weather.gd")


static func celestial_at(cal: Object, day_num: int, season: int, minute: float) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d: Dictionary = cal.date_dict(safe_day)
	var s := clampi(season, 0, cal.SEASONS_PER_YEAR - 1)
	var m := fposmod(minute, 1440.0)
	var sun: Dictionary = cal.sun_window_at(safe_day, s)
	var sr := float(sun.sunrise)
	var ss := float(sun.sunset)
	var day_span := maxf(180.0, ss - sr)
	var year_day_pos := float(s * cal.DAYS_PER_SEASON + (int(d.day) - 1))
	var summer_factor := sin((year_day_pos - 17.0) * TAU / float(cal.DAYS_PER_YEAR))
	var sun_max_alt := lerpf(0.48, 0.94, 0.5 + 0.5 * summer_factor)

	var sun_x := 0.5
	var sun_alt := -0.45
	if m >= sr and m <= ss:
		var u_sun := clampf((m - sr) / day_span, 0.0, 1.0)
		sun_x = lerpf(0.08, 0.92, u_sun)
		sun_alt = sin(u_sun * PI) * sun_max_alt
	else:
		var night_span := maxf(180.0, 1440.0 - day_span)
		var elapsed_night := (m - ss) if m > ss else (m + 1440.0 - ss)
		var u_n := clampf(elapsed_night / night_span, 0.0, 1.0)
		sun_x = lerpf(0.92, 0.08, u_n)
		sun_alt = -sin(u_n * PI) * 0.48
	var sun_above := sun_alt > -0.02
	var sun_slant := clampf(((sun_x - 0.5) * 2.0) / maxf(0.32, maxf(sun_alt, 0.0) + 0.16), -1.85, 1.85)

	var moon: Dictionary = cal.moon_phase_at(safe_day)
	var phase := float(moon.phase)
	var lum := float(moon.illumination)
	var moon_hour := fposmod(m / 60.0 - phase * 24.0, 24.0)
	var moon_max_alt := clampf(0.76 - 0.14 * summer_factor * cos(phase * TAU), 0.52, 0.92)
	var moon_x := 0.5
	var moon_alt := -0.45
	if moon_hour >= 6.0 and moon_hour <= 18.0:
		var u_m := clampf((moon_hour - 6.0) / 12.0, 0.0, 1.0)
		moon_x = lerpf(0.08, 0.92, u_m)
		moon_alt = sin(u_m * PI) * moon_max_alt
	else:
		var below_h := (moon_hour - 18.0) if moon_hour > 18.0 else (moon_hour + 6.0)
		var u_mb := clampf(below_h / 12.0, 0.0, 1.0)
		moon_x = lerpf(0.92, 0.08, u_mb)
		moon_alt = -sin(u_mb * PI) * 0.45
	var moon_above := moon_alt > -0.02
	var moon_day_vis := clampf(smoothstep(0.04, 0.22, moon_alt) * smoothstep(0.14, 0.42, lum), 0.0, 1.0)

	return {
		"sun_x": sun_x,
		"sun_alt": sun_alt,
		"sun_max_alt": sun_max_alt,
		"sun_above": sun_above,
		"sun_slant": sun_slant,
		"sun_deg": roundi(rad_to_deg(asin(clampf(sun_alt, -1.0, 1.0)))),
		"moon_x": moon_x,
		"moon_alt": moon_alt,
		"moon_above": moon_above,
		"moon_day_vis": moon_day_vis,
		"moon_hour": moon_hour,
		"moon_phase": phase,
		"moon_illumination": lum,
		"vector": Vector4(sun_x, sun_alt, moon_x, moon_alt),
	}


static func intraday_weather_arc(cal: Object, day_num: int, base_weather: int, season: int) -> Dictionary:
	var weathers: Array = cal.WEATHERS
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, cal.SEASONS_PER_YEAR - 1)
	var w := clampi(base_weather, 0, weathers.size() - 1)
	var roll := float(posmod(hash(Vector3i(safe_day, s, 8821)), 100)) / 100.0
	var morning := w
	var midday := w
	var evening := w
	var shifts: Array[Dictionary] = []

	if w == 25 and (s == 0 or s == 2):
		morning = 25
		midday = 0
		evening = 25 if roll < 0.55 else 0
		shifts.append({"minute": 600.0, "weather": midday, "name": String(weathers[midday].name)})
		if evening != midday:
			shifts.append({"minute": 1020.0, "weather": evening, "name": String(weathers[evening].name)})
	elif w == 27 and s == 1 and roll < 0.62:
		morning = 1
		midday = 27
		evening = 5
		shifts.append({"minute": 630.0, "weather": midday, "name": String(weathers[midday].name)})
		shifts.append({"minute": 990.0, "weather": evening, "name": String(weathers[evening].name)})
	elif w == 19 and s == 1 and roll < 0.40:
		morning = 0
		midday = 19
		evening = 15
		shifts.append({"minute": 630.0, "weather": midday, "name": String(weathers[midday].name)})
		shifts.append({"minute": 960.0, "weather": evening, "name": String(weathers[evening].name)})
	elif w == 13 and (s == 2 or s == 3) and roll < 0.48:
		morning = 13
		midday = 17 if s == 3 else 3
		evening = 0
		shifts.append({"minute": 600.0, "weather": midday, "name": String(weathers[midday].name)})
		shifts.append({"minute": 1020.0, "weather": evening, "name": String(weathers[evening].name)})
	elif w == 4 and s == 3 and roll < 0.38:
		morning = 4
		midday = 24
		evening = 11
		shifts.append({"minute": 660.0, "weather": midday, "name": String(weathers[midday].name)})
		shifts.append({"minute": 1080.0, "weather": evening, "name": String(weathers[evening].name)})
	elif w == 23 and (s == 0 or s == 1) and roll < 0.44:
		morning = 23
		midday = 2
		evening = 3
		shifts.append({"minute": 660.0, "weather": midday, "name": String(weathers[midday].name)})
		shifts.append({"minute": 1050.0, "weather": evening, "name": String(weathers[evening].name)})
	elif w == 1 and (s == 0 or s == 2) and roll < 0.30:
		morning = 3
		midday = 1
		evening = 15
		shifts.append({"minute": 570.0, "weather": midday, "name": String(weathers[midday].name)})
		shifts.append({"minute": 960.0, "weather": evening, "name": String(weathers[evening].name)})

	var has_arc := not shifts.is_empty()
	var chain: Array[String] = [String(weathers[morning].name)]
	if midday != morning:
		chain.append(String(weathers[midday].name))
	if evening != midday:
		chain.append(String(weathers[evening].name))
	return {
		"has_arc": has_arc,
		"morning": morning,
		"midday": midday,
		"evening": evening,
		"shifts": shifts,
		"summary": " → ".join(PackedStringArray(chain)) if has_arc else String(weathers[w].name),
	}


static func intraday_profile(cal: Object, day_num: int, base_weather: int, season: int, minute: float) -> Dictionary:
	var weathers: Array = cal.WEATHERS
	var safe_day := maxi(1, day_num)
	var m := fposmod(minute, 1440.0)
	var s := clampi(season, 0, cal.SEASONS_PER_YEAR - 1)
	var w := clampi(base_weather, 0, weathers.size() - 1)
	var regime := int(weathers[w].regime)
	var roll_mist := float(posmod(hash(Vector3i(safe_day, s, 4111)), 100)) / 100.0
	var roll_shower := float(posmod(hash(Vector3i(safe_day, s, 6197)), 100)) / 100.0

	var has_morning_mist := (w in [0, 1, 3, 17, 23, 25]) and (s != 1 or w == 23) and (roll_mist < 0.38 or w in [3, 17, 23, 25])
	var has_afternoon_shower := (w == 1) and (s in [0, 1, 2]) and roll_shower < 0.34
	var has_post_shower := w == 15 or has_afternoon_shower or (w in [2, 5, 7, 23] and (roll_shower < 0.52 or safe_day % 4 == 0))

	var mist_boost := 0.0
	if has_morning_mist and m >= 270.0 and m <= 570.0:
		mist_boost = sin(PI * clampf((m - 270.0) / 300.0, 0.0, 1.0)) * (0.42 if w not in [3, 17] else 0.18)

	var shower_strength := 0.0
	if has_afternoon_shower and m >= 810.0 and m <= 975.0:
		shower_strength = sin(PI * clampf((m - 810.0) / 165.0, 0.0, 1.0))

	var post_shower := 0.0
	if has_post_shower and m >= 940.0 and m <= 1110.0:
		post_shower = sin(PI * clampf((m - 940.0) / 170.0, 0.0, 1.0))

	var diurnal_dry := 0.5 - 0.5 * cos((m - 240.0) * TAU / 1440.0)
	var base_hum: float = float(_RareWeather.HUMIDITY_BY_WEATHER.get(w, 0.44 if regime == 0 else (0.64 if regime == 1 else (0.84 if regime == 2 else 0.93))))
	var humidity := clampf(base_hum + (1.0 - diurnal_dry) * 0.14 + mist_boost * 0.20 + shower_strength * 0.24 - 0.08 * diurnal_dry, 0.20, 0.99)

	var base_p: float = float(_RareWeather.PRESSURE_BY_WEATHER.get(w, 1020.0 if regime == 0 else (1012.0 if regime == 1 else (1004.0 if regime == 2 else 996.0))))
	var wave_p := sin(float(safe_day) * 0.55 + float(s) * 1.4) * 5.0
	var pressure := roundi(clampf(base_p + wave_p - shower_strength * 4.0 + post_shower * 3.0, 990.0, 1030.0))
	var trend := GameText.camp_ui("camp_calendar_model.intraday_profile.trend") if (post_shower > 0.15 or (regime == 0 and wave_p > 1.2)) else (GameText.camp_ui("camp_calendar_model.intraday_profile") if (shower_strength > 0.15 or regime >= 2 or wave_p < -1.8) else GameText.camp_ui("camp_calendar_model.intraday_profile_2"))

	var t_night: float = cal.temperature_at(s, 180.0, safe_day, w, 0.1)
	var has_frost := w in [14, 17, 20] or (t_night <= 2.0 and regime <= 1)
	var frost_now := 1.0 if w in [14, 17] else (0.85 if w == 20 else (clampf((2.0 - t_night) / 6.0, 0.25, 1.0) if (has_frost and (m >= 1320.0 or m <= 400.0)) else 0.0))

	var pattern_tag := ""
	if has_post_shower:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag")
	elif has_afternoon_shower:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_2")
	elif has_frost:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_3")
	elif has_morning_mist:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_4")

	return {
		"humidity": humidity,
		"pressure_hpa": pressure,
		"pressure_trend": trend,
		"mist_boost": mist_boost,
		"shower_strength": shower_strength,
		"post_shower": post_shower,
		"frost_now": frost_now,
		"has_morning_mist": has_morning_mist,
		"has_afternoon_shower": has_afternoon_shower,
		"has_post_shower": has_post_shower,
		"has_frost": has_frost,
		"pattern_tag": pattern_tag,
	}


static func phenomena_at(cal: Object, day_num: int, season: int, weather: int, minute: float, wind := 0.0, temp := 12.0, daylight_x := -1.0) -> Dictionary:
	var weathers: Array = cal.WEATHERS
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, cal.SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, weathers.size() - 1)
	var m := fposmod(minute, 1440.0)
	var sun: Dictionary = cal.sun_window_at(safe_day, s)
	var dl_est: Vector3 = cal.daylight_at_minute(m, float(sun.sunrise), float(sun.sunset))
	var dark := daylight_x if daylight_x >= 0.0 else dl_est.x
	var twilight := dl_est.y
	var moon: Dictionary = cal.moon_phase_at(safe_day)
	var intra := intraday_profile(cal, safe_day, w, s, m)

	var rainbow := 0.0
	if w == 15 and dark < 0.58:
		rainbow = clampf(0.90 * (1.0 - smoothstep(0.32, 0.58, dark)), 0.0, 1.0)
	elif float(intra.post_shower) > 0.05 and dark < 0.58:
		rainbow = clampf(float(intra.post_shower) * (1.0 - smoothstep(0.32, 0.58, dark)), 0.0, 1.0)

	var fireflies := 0.0
	if s == 1 and dark >= 0.42 and (w in [0, 1, 3, 19]) and absf(wind) < 0.55:
		fireflies = clampf(smoothstep(0.42, 0.72, dark) * (1.0 - clampf(absf(wind) * 1.4, 0.0, 0.75)), 0.0, 1.0)

	var meteors := 0.0
	if float(moon.illumination) <= 0.16 and (w in [0, 14, 17, 18, 19, 25]) and dark >= 0.50:
		meteors = clampf(smoothstep(0.50, 0.80, dark) * (1.0 - float(moon.illumination) * 4.5), 0.0, 1.0)

	var blood_moon := 0.0
	if cal.is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14, 17, 18, 19, 25]) and dark >= 0.40:
		blood_moon = clampf(smoothstep(0.40, 0.72, dark), 0.0, 1.0)

	var afterglow := 0.0
	if twilight > 0.18 and (w in [0, 1, 15, 18, 19, 25]):
		var flare_roll := float(posmod(hash(Vector3i(safe_day, s, 8821)), 100)) / 100.0
		var afterglow_ok := w == 25 or bool(intra.has_post_shower) or w == 15 or float(intra.humidity) >= 0.54 or flare_roll < 0.46
		if afterglow_ok:
			var boost := 1.0 if (w == 25 or bool(intra.has_post_shower) or w == 15) else 0.78
			afterglow = clampf(smoothstep(0.18, 0.76, twilight) * boost, 0.0, 1.0)

	var halo := 0.0
	if w in [0, 1, 3, 14, 17, 18, 19, 25]:
		var tomorrow_w: int = cal._natural_weather_at(safe_day + 1)
		if tomorrow_w in [2, 4, 5, 6, 7, 8, 9, 11, 16, 20, 22, 23, 24, 26]:
			if dark < 0.45:
				halo = clampf(0.76 * (1.0 - smoothstep(0.24, 0.45, dark)), 0.0, 1.0)
			elif float(moon.illumination) >= 0.35 and dark >= 0.52:
				halo = clampf(0.82 * smoothstep(0.52, 0.80, dark) * smoothstep(0.32, 0.65, float(moon.illumination)), 0.0, 1.0)

	if w == 29 and dark >= 0.35:
		meteors = maxf(meteors, clampf(smoothstep(0.35, 0.65, dark), 0.0, 1.0))
	if w == 32 and m >= 985.0 and m <= 1125.0:
		var break_r := smoothstep(985.0, 1020.0, m) * (1.0 - smoothstep(1090.0, 1125.0, m))
		rainbow = maxf(rainbow, break_r)
	var double_rainbow := clampf(smoothstep(0.48, 0.90, rainbow) * 0.88, 0.0, 1.0)
	if w == 32 and m >= 985.0 and m <= 1125.0:
		double_rainbow = maxf(double_rainbow, rainbow)

	var aurora := 0.0
	if s == 3 and cal.is_aurora_day(safe_day) and (w in [0, 14, 17, 18]) and dark >= 0.48:
		aurora = clampf(smoothstep(0.48, 0.80, dark), 0.0, 1.0)

	var w_spec: Dictionary = weathers[w]
	var rare_spec: Dictionary = cal.rare_weather_spec(w)
	var rare_key := String(rare_spec.get("key", ""))
	var rare_kind := int(w_spec.get("rare_kind", 0))
	var rare_vec: Vector4 = cal.rare_weather_vector_at(w, m, sun, dark)
	var s_prog: float = cal.season_progress_at(safe_day, m)
	var heat_haze := clampf(
		float(w_spec.get("heat_haze", 0.0)) * (1.0 - smoothstep(0.28, 0.58, dark))
		+ (0.36 * (1.0 - smoothstep(0.24, 0.48, dark)) if (s == 1 and w == 0 and temp >= 29.0) else 0.0),
		0.0, 1.0
	)
	var sultry := clampf(float(w_spec.get("sultry", 0.0)), 0.0, 1.0)
	var dust_haze := clampf(float(w_spec.get("dust_haze", 0.0)), 0.0, 1.0)
	var warm_mist := clampf(float(w_spec.get("warm_mist", 0.0)), 0.0, 1.0)
	var rime_glaze := clampf(maxf(float(w_spec.get("rime", 0.0)), 0.42 if w == 14 else 0.0), 0.0, 1.0)
	var micro_y := -sultry if sultry > 0.01 else heat_haze
	var micro_z := -warm_mist if warm_mist > 0.01 else dust_haze

	var active_ids: Array[String] = []
	if not rare_key.is_empty():
		active_ids.append(rare_key)
	if rainbow >= 0.18:
		active_ids.append("rainbow")
	if fireflies >= 0.20:
		active_ids.append("fireflies")
	if meteors >= 0.20:
		active_ids.append("meteors")
	if blood_moon >= 0.20:
		active_ids.append("blood_moon")
	if afterglow >= 0.35:
		active_ids.append("afterglow")
	if halo >= 0.35:
		active_ids.append("halo")
	if double_rainbow >= 0.35:
		active_ids.append("double_rainbow")
	if aurora >= 0.22:
		active_ids.append("aurora")
	if int(moon.id) == 4 and dark >= 0.45 and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		active_ids.append("full_moon")
	if w in [4, 11, 22, 24, 26]:
		active_ids.append("first_snow")
	if w in [5, 10, 26, 32]:
		active_ids.append("thunderstorm")
	if w in [3, 23, 25] or float(intra.mist_boost) >= 0.18:
		active_ids.append("morning_mist")
	if w == 13:
		active_ids.append("dense_fog")
	if w in [14, 17, 30] or float(intra.frost_now) >= 0.45:
		active_ids.append("hoarfrost")
	if w == 15:
		active_ids.append("sunshower")
	if w == 16:
		active_ids.append("sleet")

	var highlight_tag := ""
	if cal.is_rare_weather(w):
		highlight_tag = GameText.camp_ui(String(_RareWeather.HIGHLIGHT_TAG_BY_WEATHER[w]))
	elif cal.is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag")
	elif s == 3 and cal.is_aurora_day(safe_day) and (w in [0, 14, 17, 18]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_9")
	elif _RareWeather.HIGHLIGHT_TAG_BY_WEATHER.has(w):
		highlight_tag = GameText.camp_ui(String(_RareWeather.HIGHLIGHT_TAG_BY_WEATHER[w]))
	elif bool(intra.has_post_shower):
		highlight_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag")
	elif int(moon.id) == 4 and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_6")
	elif float(moon.illumination) <= 0.16 and (w in [0, 14, 17, 18, 19, 25]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_7")
	elif s == 1 and (w in [0, 1, 3, 19]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_8")
	else:
		highlight_tag = String(intra.pattern_tag)

	return {
		"rainbow": rainbow,
		"meteors": meteors,
		"blood_moon": blood_moon,
		"fireflies": fireflies,
		"afterglow": afterglow,
		"halo": halo,
		"double_rainbow": double_rainbow,
		"aurora": aurora,
		"season_progress": s_prog,
		"heat_haze": heat_haze,
		"sultry": sultry,
		"dust_haze": dust_haze,
		"warm_mist": warm_mist,
		"rime_glaze": rime_glaze,
		"vector": Vector4(rainbow, meteors, blood_moon, fireflies),
		"ext_vector": Vector4(afterglow, halo, double_rainbow, aurora),
		"microclimate_vector": Vector4(s_prog, micro_y, micro_z, rime_glaze),
		"rare_vector": rare_vec,
		"rare_kind": rare_kind,
		"rare_key": rare_key,
		"active_ids": active_ids,
		"highlight_tag": highlight_tag,
		"intraday": intra,
	}


static func daily_phenomenon_windows(cal: Object, day_num: int, season: int, weather: int, wind_hint := 0.15) -> Array[Dictionary]:
	var weathers: Array = cal.WEATHERS
	var specs: Array = cal.SPECS
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, cal.SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, weathers.size() - 1)
	var sun: Dictionary = cal.sun_window_at(safe_day, s)
	var sr := float(sun.sunrise)
	var ss := float(sun.sunset)
	const STEP := 15
	const SAMPLES := 96
	var scores := {}
	for sp: Dictionary in specs:
		var arr: Array[float] = []
		arr.resize(SAMPLES)
		arr.fill(0.0)
		scores[String(sp.id)] = arr

	var arr_bm: Array[float] = scores["blood_moon"]
	var arr_rb: Array[float] = scores["rainbow"]
	var arr_mt: Array[float] = scores["meteors"]
	var arr_ff: Array[float] = scores["fireflies"]
	var arr_sh: Array[float] = scores["shower"]
	var arr_ms: Array[float] = scores["morning_mist"]

	for idx in SAMPLES:
		var m := float(idx * STEP)
		var dl: Vector3 = cal.daylight_at_minute(m, sr, ss)
		var ph := phenomena_at(cal, safe_day, s, w, m, wind_hint, 12.0, dl.x)
		var intra: Dictionary = ph.get("intraday", {})
		arr_bm[idx] = float(ph.get("blood_moon", 0.0))
		arr_rb[idx] = float(ph.get("rainbow", 0.0))
		arr_mt[idx] = float(ph.get("meteors", 0.0))
		arr_ff[idx] = float(ph.get("fireflies", 0.0))
		arr_sh[idx] = float(intra.get("shower_strength", 0.0)) if w == 1 else 0.0
		arr_ms[idx] = float(intra.get("mist_boost", 0.0)) if (w in [0, 1, 2]) else 0.0

	var out: Array[Dictionary] = []
	for sp: Dictionary in specs:
		var pid := String(sp.id)
		var arr: Array[float] = scores[pid]
		var thresh := 0.20 if pid != "morning_mist" else 0.16
		var in_seg := false
		var seg_start := 0
		var peak_idx := 0
		var peak_val := 0.0
		for idx in range(SAMPLES + 1):
			var v := arr[idx] if idx < SAMPLES else 0.0
			if v >= thresh:
				if not in_seg:
					in_seg = true
					seg_start = idx
					peak_idx = idx
					peak_val = v
				elif v > peak_val:
					peak_val = v
					peak_idx = idx
			elif in_seg:
				in_seg = false
				var start_m := float(seg_start * STEP)
				var end_m := float(idx * STEP)
				if end_m - start_m >= 30.0:
					var lbl := String(sp.name)
					if pid == "rainbow" and w != 15:
						lbl = String(sp.alt_name)
					out.append({
						"id": pid,
						"name": lbl,
						"start_min": start_m,
						"end_min": minf(1440.0, end_m),
						"peak_min": float(peak_idx * STEP) + float(STEP) * 0.5,
						"color_hex": String(sp.color),
					})
	return out


const _WEATHER_BLESSINGS := {
	28: ["solar_eclipse_blessing", "camp_calendar_model.climate_blessing_at.title_25", "camp_calendar_model.climate_blessing_at.short_25", 1.20, 1.0, 1.40, 1.25, 0.0],
	29: ["meteor_storm_blessing", "camp_calendar_model.climate_blessing_at.title_26", "camp_calendar_model.climate_blessing_at.short_26", 1.25, 1.25, 1.25, 1.25, 0.0],
	30: ["diamond_dust_blessing", "camp_calendar_model.climate_blessing_at.title_27", "camp_calendar_model.climate_blessing_at.short_27", 1.0, 1.0, 1.35, 1.30, 0.0],
	31: ["sakura_gale_blessing", "camp_calendar_model.climate_blessing_at.title_28", "camp_calendar_model.climate_blessing_at.short_28", 1.35, 1.30, 1.0, 1.0, 0.15],
	32: ["crimson_tempest_blessing", "camp_calendar_model.climate_blessing_at.title_29", "camp_calendar_model.climate_blessing_at.short_29", 1.0, 1.0, 1.50, 1.35, 0.0],
	15: ["sunshower_blessing", "camp_calendar_model.climate_blessing_at.title_4", "camp_calendar_model.climate_blessing_at.short_4", 1.12, 1.10, 1.0, 1.0, 0.0],
	14: ["hoarfrost_blessing", "camp_calendar_model.climate_blessing_at.title_5", "camp_calendar_model.climate_blessing_at.short_5", 1.0, 1.0, 1.10, 1.12, 0.0],
	13: ["dense_fog_blessing", "camp_calendar_model.climate_blessing_at.title_6", "camp_calendar_model.climate_blessing_at.short_6", 1.0, 1.10, 1.08, 1.0, 0.0],
	16: ["sleet_blessing", "camp_calendar_model.climate_blessing_at.title_7", "camp_calendar_model.climate_blessing_at.short_7", 1.0, 1.08, 1.0, 1.14, 0.0],
	2: ["rain_wood_blessing", "camp_calendar_model.climate_blessing_at.title_8", "camp_calendar_model.climate_blessing_at.short_8", 1.0, 1.12, 1.0, 1.0, 0.0],
	7: ["rain_wood_blessing", "camp_calendar_model.climate_blessing_at.title_8", "camp_calendar_model.climate_blessing_at.short_8", 1.0, 1.12, 1.0, 1.0, 0.0],
	5: ["thunder_temper_blessing", "camp_calendar_model.climate_blessing_at.title_9", "camp_calendar_model.climate_blessing_at.short_9", 1.0, 1.0, 1.08, 1.12, 0.0],
	10: ["thunder_temper_blessing", "camp_calendar_model.climate_blessing_at.title_9", "camp_calendar_model.climate_blessing_at.short_9", 1.0, 1.0, 1.08, 1.12, 0.0],
	6: ["storm_rain_blessing", "camp_calendar_model.climate_blessing_at.title_10", "camp_calendar_model.climate_blessing_at.short_10", 1.0, 1.15, 1.0, 1.08, 0.0],
	9: ["storm_rain_blessing", "camp_calendar_model.climate_blessing_at.title_10", "camp_calendar_model.climate_blessing_at.short_10", 1.0, 1.15, 1.0, 1.08, 0.0],
	8: ["hail_crystal_blessing", "camp_calendar_model.climate_blessing_at.title_11", "camp_calendar_model.climate_blessing_at.short_11", 1.0, 1.0, 1.08, 1.14, 0.0],
	4: ["snow_forge_blessing", "camp_calendar_model.climate_blessing_at.title_12", "camp_calendar_model.climate_blessing_at.short_12", 1.0, 1.0, 1.0, 1.15, 0.0],
	11: ["snow_forge_blessing", "camp_calendar_model.climate_blessing_at.title_12", "camp_calendar_model.climate_blessing_at.short_12", 1.0, 1.0, 1.0, 1.15, 0.0],
	17: ["rime_blessing", "camp_calendar_model.climate_blessing_at.title_14", "camp_calendar_model.climate_blessing_at.short_14", 1.0, 1.0, 1.10, 1.14, 0.0],
	18: ["breezy_blessing", "camp_calendar_model.climate_blessing_at.title_15", "camp_calendar_model.climate_blessing_at.short_15", 1.10, 1.08, 1.0, 1.0, 0.0],
	19: ["heatwave_blessing", "camp_calendar_model.climate_blessing_at.title_16", "camp_calendar_model.climate_blessing_at.short_16", 1.08, 1.0, 1.12, 1.0, 0.0],
	20: ["freezing_rain_blessing", "camp_calendar_model.climate_blessing_at.title_17", "camp_calendar_model.climate_blessing_at.short_17", 1.0, 1.0, 1.10, 1.14, 0.0],
	21: ["dust_haze_blessing", "camp_calendar_model.climate_blessing_at.title_18", "camp_calendar_model.climate_blessing_at.short_18", 1.10, 1.0, 1.0, 1.08, 0.0],
	22: ["blizzard_blessing", "camp_calendar_model.climate_blessing_at.title_19", "camp_calendar_model.climate_blessing_at.short_19", 1.0, 1.0, 1.10, 1.16, 0.0],
	23: ["misty_rain_blessing", "camp_calendar_model.climate_blessing_at.title_20", "camp_calendar_model.climate_blessing_at.short_20", 1.08, 1.14, 1.0, 1.0, 0.0],
	24: ["graupel_blessing", "camp_calendar_model.climate_blessing_at.title_21", "camp_calendar_model.climate_blessing_at.short_21", 1.0, 1.08, 1.0, 1.14, 0.0],
	25: ["sun_mist_blessing", "camp_calendar_model.climate_blessing_at.title_22", "camp_calendar_model.climate_blessing_at.short_22", 1.12, 1.10, 1.0, 1.0, 0.0],
	26: ["thundersnow_blessing", "camp_calendar_model.climate_blessing_at.title_23", "camp_calendar_model.climate_blessing_at.short_23", 1.0, 1.0, 1.14, 1.12, 0.0],
	27: ["sultry_blessing", "camp_calendar_model.climate_blessing_at.title_24", "camp_calendar_model.climate_blessing_at.short_24", 1.0, 1.0, 1.12, 1.10, 0.0],
	0: ["clear_harvest_blessing", "camp_calendar_model.climate_blessing_at.title_13", "camp_calendar_model.climate_blessing_at.short_13", 1.10, 1.0, 1.0, 1.0, 0.0],
}


static func _make_weather_blessing(row: Array) -> Dictionary:
	var out := {
		"id": String(row[0]),
		"title": GameText.camp_ui(String(row[1])),
		"short": GameText.camp_ui(String(row[2])),
		"gold_mult": float(row[3]),
		"wood_mult": float(row[4]),
		"metal_mult": float(row[5]),
		"material_mult": float(row[6]),
	}
	if float(row[7]) > 0.0:
		out["recruit_discount"] = float(row[7])
	return out


static func climate_blessing_at(cal: Object, day_num: int, season: int, weather: int, _minute := 720.0, festival_id := "", event_id := "") -> Dictionary:
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, cal.SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, cal.WEATHERS.size() - 1)
	var moon: Dictionary = cal.moon_phase_at(safe_day)
	var term: Dictionary = cal.solar_term_at(safe_day, s)

	var base := {
		"id": "",
		"title": "",
		"short": "",
		"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.0,
		"recruit_discount": 0.0,
	}
	if w >= 28 and _WEATHER_BLESSINGS.has(w):
		base = _make_weather_blessing(_WEATHER_BLESSINGS[w])
	elif cal.is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		base = {
			"id": "blood_moon_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short"),
			"gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.25, "material_mult": 1.0,
		}
	elif int(moon.id) == 4:
		base = {
			"id": "full_moon_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_2"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_2"),
			"gold_mult": 1.08, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.0,
		}
	elif bool(term.is_first_day):
		base = {
			"id": "solar_term_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_3") % String(term.name),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_3"),
			"gold_mult": 1.10, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif _WEATHER_BLESSINGS.has(w):
		base = _make_weather_blessing(_WEATHER_BLESSINGS[w])

	var occ: Dictionary = {}
	if not festival_id.is_empty():
		occ = cal.festival_by_id(festival_id)
	elif not event_id.is_empty():
		occ = cal.special_event_by_id(event_id)
	else:
		occ = cal.camp_festival_at(safe_day, s)
		if occ.is_empty():
			occ = cal.camp_special_event_at(safe_day, s, w)
	if not occ.is_empty() and occ.has("blessing"):
		var ob: Dictionary = occ.blessing
		return {
			"id": "occasion_" + String(occ.id),
			"title": String(ob.get("title", occ.name)),
			"short": String(ob.get("short", "")),
			"gold_mult": minf(1.30, maxf(float(base.get("gold_mult", 1.0)), float(ob.get("gold_mult", 1.0))) + (0.04 if float(base.get("gold_mult", 1.0)) > 1.0 and float(ob.get("gold_mult", 1.0)) > 1.0 else 0.0)),
			"wood_mult": minf(1.30, maxf(float(base.get("wood_mult", 1.0)), float(ob.get("wood_mult", 1.0))) + (0.04 if float(base.get("wood_mult", 1.0)) > 1.0 and float(ob.get("wood_mult", 1.0)) > 1.0 else 0.0)),
			"metal_mult": minf(1.35, maxf(float(base.get("metal_mult", 1.0)), float(ob.get("metal_mult", 1.0))) + (0.04 if float(base.get("metal_mult", 1.0)) > 1.0 and float(ob.get("metal_mult", 1.0)) > 1.0 else 0.0)),
			"material_mult": minf(1.30, maxf(float(base.get("material_mult", 1.0)), float(ob.get("material_mult", 1.0))) + (0.04 if float(base.get("material_mult", 1.0)) > 1.0 and float(ob.get("material_mult", 1.0)) > 1.0 else 0.0)),
			"recruit_discount": clampf(maxf(float(base.get("recruit_discount", 0.0)), float(ob.get("recruit_discount", 0.0))), 0.0, 0.15),
		}
	if String(base.get("id", "")) != "blood_moon_blessing":
		var spell: Dictionary = cal.synoptic_spell_at(safe_day, s)
		if not spell.is_empty() and spell.has("blessing"):
			var sb: Dictionary = spell.blessing
			return {
				"id": "spell_" + String(spell.id),
				"title": String(sb.get("title", spell.name)),
				"short": String(sb.get("short", "")),
				"gold_mult": minf(1.28, maxf(float(base.get("gold_mult", 1.0)), float(sb.get("gold_mult", 1.0)))),
				"wood_mult": minf(1.28, maxf(float(base.get("wood_mult", 1.0)), float(sb.get("wood_mult", 1.0)))),
				"metal_mult": minf(1.30, maxf(float(base.get("metal_mult", 1.0)), float(sb.get("metal_mult", 1.0)))),
				"material_mult": minf(1.28, maxf(float(base.get("material_mult", 1.0)), float(sb.get("material_mult", 1.0)))),
				"recruit_discount": float(base.get("recruit_discount", 0.0)),
			}
	return base
