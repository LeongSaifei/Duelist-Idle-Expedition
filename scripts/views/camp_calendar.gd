extends RefCounted

const SEASONS := ["春季", "夏季", "秋季", "冬季"]
# List indices are stored in display preferences. Append new forecasts here.
# Sky = cloud cover, precipitation (+rain / -snow), mist.
# Storm = storm shading, hail, lightning. Odds = spring, summer, autumn, winter (%).
const WEATHERS := [
	{"name": "晴天", "sky": Vector3.ZERO, "storm": Vector3.ZERO, "odds": Vector4i(26,31,36,22)},
	{"name": "多云", "sky": Vector3(0.56,0,0), "storm": Vector3.ZERO, "odds": Vector4i(15,13,16,15)},
	{"name": "小雨", "sky": Vector3(0.82,1,0.12), "storm": Vector3.ZERO, "odds": Vector4i(15,7,8,0)},
	{"name": "薄雾", "sky": Vector3(0.5,0,1), "storm": Vector3.ZERO, "odds": Vector4i(9,2,12,9)},
	{"name": "小雪", "sky": Vector3(0.78,-1,0.24), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,22)},
	{"name": "雷阵雨", "sky": Vector3(0.98,2.1,0.38), "storm": Vector3(0.39,0,1), "odds": Vector4i(5,12,3,0)},
	{"name": "大雨", "sky": Vector3(1,2.65,0.48), "storm": Vector3(0.18,0,0), "odds": Vector4i(4,9,3,0)},
	{"name": "中雨", "sky": Vector3(0.92,1.62,0.23), "storm": Vector3(0.08,0,0), "odds": Vector4i(10,9,6,0)},
	{"name": "冰雹", "sky": Vector3(0.96,0,0.14), "storm": Vector3(0.29,1,0), "odds": Vector4i(2,2,1,1)},
	{"name": "飓风", "sky": Vector3(1,2.4,0.58), "storm": Vector3(1,0,0), "odds": Vector4i(0,2,1,0)},
	{"name": "闪电", "sky": Vector3(0.85,0,0), "storm": Vector3(0.14,0,1), "odds": Vector4i(2,4,2,0)},
	{"name": "大雪", "sky": Vector3(0.98,-2.6,0.66), "storm": Vector3(0.36,0,0), "odds": Vector4i(0,0,0,13)},
	{"name": "阴天", "sky": Vector3(1,0,0.05), "storm": Vector3.ZERO, "odds": Vector4i(12,9,12,18)},
]
# Daily low near 04:00 and high near 16:00, in degrees Celsius.
const TEMPERATURE_RANGE := [Vector2(3, 19), Vector2(18, 32), Vector2(-2, 16), Vector2(-10, 6)]

static func temperature_at(season: int, minute: float) -> float:
	var bounds: Vector2 = TEMPERATURE_RANGE[season]
	var warmth := 0.5 - 0.5 * cos((minute - 240.0) * TAU / 1440.0)
	return lerpf(bounds.x, bounds.y, warmth)

const MAX_RAIN := 2.65
const MAX_SNOW := 2.6
const SECONDS_PER_DATE := 86400
const CYCLE := 1200.0
var origin: int
var season_override := -1
var weather_override := -1
# Missing channels follow the almanac. Percentages and direction can be pinned separately.
var overrides := {}

static func default_rates(weather: int) -> Vector2:
	var amount: float = WEATHERS[weather].sky.y
	return Vector2(maxf(amount, 0.0), maxf(-amount, 0.0))

func precipitation(weather: int) -> Vector2:
	var rates := default_rates(weather)
	if overrides.has("rain"):
		rates.x = overrides.rain * MAX_RAIN / 100.0
	if overrides.has("snow"):
		rates.y = overrides.snow * MAX_SNOW / 100.0
	return rates

func wind_at(day: int, minute: float) -> float:
	# Six reproducible wind periods per camp day; blend through calm when the wind turns.
	var period := day * 6 + floori(minute / 240.0)
	var blend := smoothstep(0.0, 45.0, fposmod(minute, 240.0))
	var previous := _period_wind(period - 1)
	var current := _period_wind(period)
	var natural := lerpf(previous, current, blend)
	var strength := absf(natural)
	if overrides.has("wind"):
		strength = overrides.wind * 0.01
	var direction: int = overrides.get("direction", 0 if natural < 0.0 else 1)
	return -strength if direction == 0 else strength

static func _period_wind(period: int) -> float:
	var roll := hash(Vector2i(period, 771))
	var strength := pow(posmod(roll, 101) * 0.01, 1.5)
	var direction := posmod(hash(Vector2i(period, 413)), 2)
	return -strength if direction == 0 else strength

static func cycle_day(seconds: float) -> int:
	# The original daylight cycle starts at noon, with midnight halfway through.
	return floori(seconds / CYCLE + 0.5 + 1.0e-6 / 1440.0)

static func date_number(date: Dictionary) -> int:
	return Time.get_unix_time_from_datetime_dict({"year": date.year, "month": date.month, "day": date.day}) / SECONDS_PER_DATE

static func parse_date(value: String) -> Dictionary:
	var parts := value.strip_edges().split("-")
	if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return {}
	for part in parts:
		if not part.is_valid_int() or part.begins_with("+") or part.begins_with("-"):
			return {}
	var year := int(parts[0])
	var month := int(parts[1])
	var day := int(parts[2])
	if year < 1 or month < 1 or month > 12 or day < 1 or day > 31:
		return {}
	var first := date_number({"year": year, "month": month, "day": 1})
	var date := Time.get_date_dict_from_unix_time((first + day - 1) * SECONDS_PER_DATE)
	return date if date.month == month else {}

func conditions(day: int) -> Dictionary:
	var date := Time.get_date_dict_from_unix_time(day * SECONDS_PER_DATE)
	var season := season_override
	if season < 0:
		season = posmod(int(date.month) - 3, 12) / 3
	var weather := weather_override
	if weather < 0:
		var roll := posmod(hash(Vector2i(day, season)), 100)
		for i in WEATHERS.size():
			roll -= WEATHERS[i].odds[season]
			if roll < 0:
				weather = i
				break
	return {"day": day, "date": "%04d-%02d-%02d" % [date.year, date.month, date.day],
		"season": season, "weather": weather}
