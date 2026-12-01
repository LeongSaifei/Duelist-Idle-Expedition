extends RefCounted
class_name CampRareWeather
## Multi-year rare weather scheduling, shader parameter synthesis, forecast lookup, and weather-indexed climate tables.

const HUMIDITY_BY_WEATHER := {
	3: 0.86, 13: 0.94, 14: 0.72, 15: 0.78, 17: 0.88, 18: 0.40, 19: 0.58,
	20: 0.91, 21: 0.28, 22: 0.88, 23: 0.94, 24: 0.76, 25: 0.72, 26: 0.90, 27: 0.86,
}
const PRESSURE_BY_WEATHER := {
	13: 1013.0, 17: 1024.0, 19: 1007.0, 20: 1003.0, 22: 994.0, 25: 1018.0, 26: 994.0, 27: 1001.0,
}
const HIGHLIGHT_TAG_BY_WEATHER := {
	28: "camp_calendar_model.phenomena_at.highlight_tag_21",
	29: "camp_calendar_model.phenomena_at.highlight_tag_22",
	30: "camp_calendar_model.phenomena_at.highlight_tag_23",
	31: "camp_calendar_model.phenomena_at.highlight_tag_24",
	32: "camp_calendar_model.phenomena_at.highlight_tag_25",
	26: "camp_calendar_model.phenomena_at.highlight_tag_19",
	22: "camp_calendar_model.phenomena_at.highlight_tag_15",
	15: "camp_calendar_model.phenomena_at.highlight_tag_2",
	17: "camp_calendar_model.phenomena_at.highlight_tag_10",
	20: "camp_calendar_model.phenomena_at.highlight_tag_13",
	23: "camp_calendar_model.phenomena_at.highlight_tag_16",
	24: "camp_calendar_model.phenomena_at.highlight_tag_17",
	25: "camp_calendar_model.phenomena_at.highlight_tag_18",
	27: "camp_calendar_model.phenomena_at.highlight_tag_20",
	19: "camp_calendar_model.phenomena_at.highlight_tag_12",
	18: "camp_calendar_model.phenomena_at.highlight_tag_11",
	21: "camp_calendar_model.phenomena_at.highlight_tag_14",
	14: "camp_calendar_model.phenomena_at.highlight_tag_3",
	13: "camp_calendar_model.phenomena_at.highlight_tag_4",
	16: "camp_calendar_model.phenomena_at.highlight_tag_5",
}


static func spec_for(specs: Array, weathers: Array, weather_idx: int) -> Dictionary:
	for sp: Dictionary in specs:
		if int(sp.id) == weather_idx:
			var out := sp.duplicate(true)
			out["name"] = String(weathers[weather_idx].name)
			return out
	return {}


static func spec_by_key(specs: Array, weathers: Array, key: String) -> Dictionary:
	for sp: Dictionary in specs:
		if String(sp.key) == key:
			var wid := int(sp.id)
			var out := sp.duplicate(true)
			out["name"] = String(weathers[wid].name)
			return out
	return {}


static func weather_at(specs: Array, date_info: Dictionary, seasons_per_year: int, season_override_idx := -1) -> int:
	var year := int(date_info.year)
	var s := clampi(season_override_idx, 0, seasons_per_year - 1) if season_override_idx >= 0 else int(date_info.season)
	var dom := int(date_info.day)
	for sp: Dictionary in specs:
		var first_y := int(sp.first_year)
		var every_y := int(sp.every_years)
		if year >= first_y and (year - first_y) % every_y == 0 and s == int(sp.season) and dom == int(sp.day):
			return int(sp.id)
	return -1


static func vector_at(weathers: Array, weather_idx: int, minute: float, dark: float) -> Vector4:
	var w := clampi(weather_idx, 0, weathers.size() - 1)
	var rk := float(weathers[w].get("rare_kind", 0))
	if rk <= 0.0:
		return Vector4.ZERO
	var m := fposmod(minute, 1440.0)
	match int(rk):
		1:
			# 日食：白昼 09:30–16:30 渐入渐出，11:30–14:30 食甚（中心 13:00）
			var dist := absf(m - 780.0)
			var partial := 1.0 - smoothstep(130.0, 230.0, dist)
			var totality := 1.0 - smoothstep(45.0, 125.0, dist)
			var day_mask := 1.0 - smoothstep(0.55, 0.80, dark)
			var intensity := clampf(partial * day_mask, 0.0, 1.0)
			var phase := clampf(totality * day_mask, 0.0, 1.0)
			var baily := clampf(sin(clampf(partial - totality * 0.45, 0.0, 1.0) * PI), 0.0, 1.0)
			return Vector4(1.0, intensity, phase, baily)
		2:
			# 流星雨：暮色至深夜高密度星瀑，晴昼保留清朗天宇
			var night_pow := clampf(smoothstep(0.28, 0.66, dark), 0.0, 1.0)
			return Vector4(2.0, night_pow, night_pow, 0.85 * night_pow)
		3:
			# 钻石尘：全日极寒悬浮细冰晶，白昼高光日柱 + 夜间清冷月柱
			var sun_pillar := clampf(1.0 - dark * 0.72, 0.22, 1.0)
			return Vector4(3.0, 1.0, sun_pillar, 0.92)
		4:
			# 花吹雪：全日盛春绯云旋樱花瀑，白昼最明媚、夜间柔光飘瓣
			var bloom_glow := clampf(1.0 - dark * 0.42, 0.48, 1.0)
			return Vector4(4.0, 1.0, bloom_glow, 0.95)
		5:
			# 赤霞雷暴：全天赤紫超级雷云，16:30–18:30 暮间开隙必挂双虹
			var break_win := smoothstep(970.0, 1020.0, m) * (1.0 - smoothstep(1090.0, 1140.0, m))
			return Vector4(5.0, 1.0, break_win, 1.0 - break_win * 0.45)
	return Vector4.ZERO


static func next_after(specs: Array, weathers: Array, seasons: Array, days_per_season: int, seasons_per_year: int, day_num: int, max_days := 720) -> Dictionary:
	var start := maxi(1, day_num)
	var days_per_year := days_per_season * seasons_per_year
	for offset in range(0, maxi(1, max_days) + 1):
		var d_n := start + offset
		var z := d_n - 1
		var dd := {"year": z / days_per_year + 1, "season": (z / days_per_season) % seasons_per_year, "day": z % days_per_season + 1}
		var rw := weather_at(specs, dd, seasons_per_year)
		if rw >= 0:
			var sp := spec_for(specs, weathers, rw)
			var s_idx := int(dd.season)
			sp["day_num"] = d_n
			sp["days_away"] = offset
			sp["year"] = int(dd.year)
			sp["season_name"] = String(seasons[s_idx])
			sp["date"] = "%d-%d-%02d" % [int(dd.year), s_idx + 1, int(dd.day)]
			return sp
	return {}


static func in_year(specs: Array, weathers: Array, seasons: Array, days_per_season: int, seasons_per_year: int, year_num: int) -> Array[Dictionary]:
	var y := maxi(1, year_num)
	var days_per_year := days_per_season * seasons_per_year
	var out: Array[Dictionary] = []
	for sp: Dictionary in specs:
		var first_y := int(sp.first_year)
		var every_y := int(sp.every_years)
		if y >= first_y and (y - first_y) % every_y == 0:
			var wid := int(sp.id)
			var s_idx := int(sp.season)
			var dom := int(sp.day)
			var d_n := (y - 1) * days_per_year + s_idx * days_per_season + dom
			var item := spec_for(specs, weathers, wid)
			item["day_num"] = d_n
			item["year"] = y
			item["season_name"] = String(seasons[s_idx])
			item["date"] = "%d-%d-%02d" % [y, s_idx + 1, dom]
			out.append(item)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.day_num) < int(b.day_num))
	return out
