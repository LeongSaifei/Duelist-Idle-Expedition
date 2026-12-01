extends RefCounted
## Samples a weather change in real seconds, including time spent outside the game.
const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")
const DRY_SECONDS := 60.0
const ROOF_MELT_SECONDS := 72.0
const GROUND_MELT_SECONDS := 105.0

var target := -1
var rates := Vector2.ZERO
var target_rates := Vector2.ZERO
var _rates_from := Vector2.ZERO
var sky := Vector3.ZERO
var storm := Vector3.ZERO
var wetness := 0.0
var roof_drip := 0.0
## Normalized snow depth on roofs (x) and terrain (y).
var snow_depth := Vector2.ZERO
var active := false

var ice := 0.0
var crust := 0.0
var frost := 0.0
var intraday_rain := 0.0
var intraday_cloud := 0.0
var season := -1
var day := -1
var weather_id := -1
var wind_strength := 0.0
var clock_offset := 0.0
var held_minute := -1
var held_temperature := NAN
var _surface_tick := -1
var _start := 0.0
var _sky_from := Vector3.ZERO
var _storm_from := Vector3.ZERO

func _wet_target() -> float:
	var forecast: Dictionary = Calendar.WEATHERS[target]
	var rain_water := sqrt(clampf((target_rates.x + intraday_rain) / Calendar.MAX_RAIN, 0.0, 1.0))
	return maxf(rain_water, forecast.storm.y * 0.55)

static func _snow_target(snow: float) -> float:
	return sqrt(clampf(snow / Calendar.MAX_SNOW, 0.0, 1.0))

func temperature_at(now: float) -> float:
	if is_finite(held_temperature):
		return held_temperature
	if season < 0:
		return 8.0
	var minute := float(held_minute) if held_minute >= 0 else fposmod((now + clock_offset) / Calendar.CYCLE + 0.5, 1.0) * 1440.0
	if day >= 1:
		var w := weather_id if weather_id >= 0 else target
		return Calendar.temperature_at(season, minute, day, w, wind_strength)
	return Calendar.temperature_at(season, minute)

func _frost_goal(t: float) -> float:
	var weather_frost := float((Calendar.WEATHERS[target] as Dictionary).get("frost", 0.0)) if target >= 0 and target < Calendar.WEATHERS.size() else 0.0
	return maxf(weather_frost, clampf((1.0 - t) / 4.5, 0.0, 0.65) if (t <= 1.0 and target_rates == Vector2.ZERO and weather_frost <= 0.0) else 0.0)


# Integrate on whole real seconds so reopening or rendering at a different FPS
# replays exactly the same deposits, meltwater, evaporation and ice transfers.
func _advance_surfaces(second: int) -> void:
	var age := maxf(0.0, second - _start)
	var t := temperature_at(second - 0.5)
	var heat := maxf(t, 0.0) / 8.0
	var cold := maxf(-t, 0.0)
	var lead := 4.0 if _rates_from == Vector2.ZERO and is_zero_approx(_storm_from.y) else 0.0
	var falling_snow := lerpf(_rates_from.y, target_rates.y, smoothstep(lead, 22.0, age) if target_rates.y > _rates_from.y else smoothstep(0.0, 10.0, age))
	var retention := 1.0 - smoothstep(8.0, 32.0, t)
	var snowfall := _snow_target(falling_snow)
	var goal := snowfall * retention
	var contact_melt := snowfall * (1.0 - retention)
	var before := snow_depth
	var thawing := age > 10.0 or _rates_from.y == 0.0 or target_rates.y > 0.0
	for i in 2:
		var buildup_start := 8.0 if i == 0 else 12.0
		var buildup_seconds := 37.0 if i == 0 else 48.0
		var melt_seconds := ROOF_MELT_SECONDS - 10.0 if i == 0 else GROUND_MELT_SECONDS - 10.0
		if goal > snow_depth[i] and age > buildup_start:
			snow_depth[i] = move_toward(snow_depth[i], goal, 1.0 / buildup_seconds)
		elif thawing and heat > 0.0:
			snow_depth[i] = move_toward(snow_depth[i], minf(goal, snow_depth[i]), heat / melt_seconds)
		if absf(snow_depth[i] - goal) < 0.000001:
			snow_depth[i] = goal
	var melted := (before - snow_depth).max(Vector2.ZERO)
	roof_drip = move_toward(roof_drip, clampf(melted.x * (ROOF_MELT_SECONDS - 10.0) + contact_melt * 0.55, 0.0, 1.0), 0.35)
	if snow_depth == Vector2.ZERO:
		crust = 0.0
	elif t != 0.0:
		crust = move_toward(crust, 1.0 if t < 0.0 else 0.0, cold / 180.0 + heat / 24.0)

	var rain_goal := maxf(_wet_target(), contact_melt * 0.6)
	# Wetness and ice share one basin. Freezing and thawing transfer water;
	# only liquid drains or evaporates.
	var total := wetness + ice
	if rain_goal > total and age > lead + 2.0:
		wetness += minf(rain_goal - total, 1.0 / 28.0)
	elif total > rain_goal and age > 8.0 and melted == Vector2.ZERO:
		wetness -= minf(wetness, minf(total - rain_goal, heat / (DRY_SECONDS - 8.0)))
	wetness = minf(1.0 - ice, wetness + melted.dot(Vector2(0.12, 0.56)))
	var frozen := minf(wetness, cold / 180.0) - minf(ice, heat / 35.0)
	if target == 20:
		# Freezing rain (冻雨) rapidly glazes wet surfaces into translucent ice even near 0 °C.
		frozen = maxf(frozen, minf(wetness, 1.0 / 32.0))
	ice += frozen
	wetness -= frozen
	var frost_goal := _frost_goal(t)
	if frost_goal > frost:
		frost = move_toward(frost, frost_goal, 1.0 / 24.0)
	else:
		frost = move_toward(frost, frost_goal, maxf(0.02, heat / 26.0))

func settle(weather: int, amounts := Vector2(-1, -1), now := -1.0) -> void:
	target_rates = Calendar.default_rates(weather) if amounts.x < 0 else amounts
	rates = target_rates
	target = weather
	sky = Calendar.WEATHERS[target].sky
	sky.y = rates.x - rates.y
	storm = Calendar.WEATHERS[target].storm
	_sky_from = sky
	_storm_from = storm
	_rates_from = rates
	_start = now
	_surface_tick = floori(now)
	ice = 0.0
	crust = 0.0
	frost = float((Calendar.WEATHERS[target] as Dictionary).get("frost", 0.0))
	wetness = _wet_target()
	roof_drip = 0.0
	snow_depth = Vector2.ONE * _snow_target(rates.y)
	if now >= 0.0:
		var temp := temperature_at(now)
		snow_depth *= 1.0 - smoothstep(8.0, 32.0, temp)
		if temp < 0.0:
			ice = wetness
			wetness = 0.0
			crust = 1.0 if snow_depth.y > 0.0 else 0.0
			if frost <= 0.0 and target_rates == Vector2.ZERO:
				frost = clampf((1.0 - temp) / 4.5, 0.0, 0.55)
		elif target == 20:
			ice = maxf(ice, wetness * 0.72)
			wetness = maxf(0.0, wetness - ice)
			crust = maxf(crust, 0.85)
	active = false

func change_to(weather: int, now: float, amounts := Vector2(-1, -1)) -> void:
	var next_rates := Calendar.default_rates(weather) if amounts.x < 0 else amounts
	if target == weather and target_rates == next_rates:
		return
	sample(now)
	_rates_from = rates
	_sky_from = sky
	_storm_from = storm
	target = weather
	target_rates = next_rates
	_start = now
	active = true

func sample(now: float) -> void:
	var tick := floori(now)
	if _surface_tick < 0:
		_surface_tick = tick
	# At a fixed, whole-degree frost, water and snow can only accumulate.
	# A full basin freezes within 180 seconds at -1 °C, after deposition.
	var end_tick := mini(tick, _surface_tick + 240) if held_temperature <= 0.0 else tick
	for second in range(_surface_tick + 1, end_tick + 1):
		_advance_surfaces(second)
	_surface_tick = maxi(_surface_tick, tick)
	var age := maxf(0.0, now - _start)
	var next_sky: Vector3 = Calendar.WEATHERS[target].sky
	next_sky.y = target_rates.x - target_rates.y
	var next_storm: Vector3 = Calendar.WEATHERS[target].storm
	var cloud_blend := smoothstep(0.0, 10.0, age) if next_sky.x >= _sky_from.x else smoothstep(5.0, 26.0, age)
	var lead := 4.0 if _rates_from == Vector2.ZERO and is_zero_approx(_storm_from.y) else 0.0
	var building := smoothstep(lead, 22.0, age)
	var easing := smoothstep(0.0, 10.0, age)
	rates.x = clampf(lerpf(_rates_from.x, target_rates.x, building if target_rates.x > _rates_from.x else easing) + intraday_rain, 0.0, Calendar.MAX_RAIN)
	rates.y = lerpf(_rates_from.y, target_rates.y, building if target_rates.y > _rates_from.y else easing)
	sky.x = clampf(lerpf(_sky_from.x, next_sky.x, cloud_blend) + intraday_cloud, 0.0, 1.0)
	sky.y = rates.x - rates.y
	sky.z = lerpf(_sky_from.z, next_sky.z, smoothstep(0.0, 18.0, age))
	storm.x = lerpf(_storm_from.x, next_storm.x, smoothstep(0.0, 16.0, age))
	storm.y = lerpf(_storm_from.y, next_storm.y, building if next_storm.y > _storm_from.y else easing)
	storm.z = lerpf(_storm_from.z, next_storm.z, smoothstep(5.0, 18.0, age))
	var t_now := temperature_at(now)
	var surface_thawing := (target_rates == Vector2.ZERO and intraday_rain <= 0.01 and (wetness > 0.0 or roof_drip > 0.0 or ice > 0.0 or snow_depth != Vector2.ZERO) and t_now > 0.0)
	var frost_changing := absf(frost - _frost_goal(t_now)) > 0.002
	active = rates != target_rates or sky != next_sky or storm != next_storm or surface_thawing or frost_changing or intraday_rain > 0.01 or intraday_cloud > 0.01

func snapshot(day: int) -> Dictionary:
	return {"day": day, "target": target, "target_rates": target_rates, "start": _start,
		"rates": _rates_from, "sky": _sky_from, "storm": _storm_from,
		"surface_tick": _surface_tick, "wet": wetness, "snow": snow_depth,
		"drip": roof_drip, "ice": ice, "crust": crust, "frost": frost}

func restore(saved: Dictionary, day: int, weather: int, now: float, amounts := Vector2(-1, -1)) -> bool:
	var expected := Calendar.default_rates(weather) if amounts.x < 0 else amounts
	if saved.get("day") != day or saved.get("target") != weather:
		return false
	var recorded: Variant = saved.get("target_rates", Calendar.default_rates(weather))
	if not (recorded is Vector2 and expected.is_equal_approx(recorded)):
		return false
	if not saved.has("start"):
		settle(weather, expected, now)
		return true
	if not (saved.get("sky") is Vector3 and saved.get("storm") is Vector3 and saved.get("wet") is float and saved.get("start") is float):
		return false
	if not (saved.sky.is_finite() and saved.storm.is_finite() and is_finite(saved.wet) and is_finite(saved.start)) or saved.start > now:
		return false
	# Older in-progress snapshots only recorded airborne precipitation.
	var source: Variant = saved.get("rates", Vector2(maxf(saved.sky.y, 0.0), maxf(-saved.sky.y, 0.0)))
	if not (source is Vector2 and source.is_finite()):
		return false
	var snow: Variant = saved.get("snow", Vector2.ONE * _snow_target(source.y))
	if not (snow is Vector2 and snow.is_finite()):
		return false
	var drip: Variant = saved.get("drip", 0.0)
	if not (drip is float and is_finite(drip)):
		return false
	roof_drip = clampf(drip, 0.0, 1.0)
	snow_depth = snow.clamp(Vector2.ZERO, Vector2.ONE)
	target = weather
	target_rates = expected
	_rates_from = source.clamp(Vector2.ZERO, Vector2(Calendar.MAX_RAIN, Calendar.MAX_SNOW))
	_sky_from = saved.sky
	_storm_from = saved.storm
	wetness = clampf(saved.wet, 0.0, 1.0)
	_start = saved.start
	var tick: Variant = saved.get("surface_tick", floori(_start))
	var stored_ice: Variant = saved.get("ice", 0.0)
	var stored_crust: Variant = saved.get("crust", 0.0)
	if not (tick is int and tick <= floori(now) and stored_ice is float and is_finite(stored_ice) and stored_crust is float and is_finite(stored_crust)):
		return false
	# Old transition snapshots describe their starting surfaces. A forecast that
	# has run unchanged for days only needs the last two daily temperature cycles.
	_surface_tick = maxi(tick, floori(now - 2.0 * Calendar.CYCLE))
	ice = clampf(stored_ice, 0.0, 1.0 - wetness)
	crust = clampf(stored_crust, 0.0, 1.0)
	var stored_frost: Variant = saved.get("frost", float((Calendar.WEATHERS[weather] as Dictionary).get("frost", 0.0)))
	frost = clampf(float(stored_frost), 0.0, 1.0) if (stored_frost is float or stored_frost is int) and is_finite(float(stored_frost)) else 0.0
	active = true
	sample(now)
	return true
