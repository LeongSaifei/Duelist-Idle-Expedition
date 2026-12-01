extends Node
## Shared courtyard, indoor and reading-room ambience.
const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const OUTDOOR := ["dock", "camp"]
const READING := ["almanac", "codex", "settings", "achievements", "bag"]
const ROOM_POINTS := {
	"store": ["room_creak"], "visitors": ["tea_cup"], "neighbors": ["tea_cup"],
	"shop": ["room_creak", "cart_roll"], "forge": ["room_bellows"],
	"roster": ["room_creak"], "expansion": ["room_creak"],
}
const ROOM_LEVELS := {"visitors": "kettle", "neighbors": "kettle", "forge": "forge_fire", "expansion": "hearth", "store": "hearth"}

const MIX_RATE := 11025
const LOOP_SECONDS := 4.0
const LONG_LOOP_SECONDS := 6.0

var enabled := true
var ornaments := true
var _drip := AudioStreamPlayer.new()
var _drip_wait := 3.0
var _point := AudioStreamPlayer.new()
var _preview := AudioStreamPlayer.new()
var _point_wait := 2.5
var _point_last := ""
var _space := "dock"
var _forge_station := ""
var _window_open := true
var _wind_chime := 0.0
var _activity_remaining := 0.0
const SYNC_BEDS: Array[String] = [
	"wind", "howl", "ice_patter", "cricket", "cicada", "hearth", "roof", "kettle", "forge_fire",
]
var _rng := RandomNumberGenerator.new()
var _rain_player: AudioStreamPlayer
var _bed_player: AudioStreamPlayer
var _bed_sync: AudioStreamSynchronized
var _point_randomizers: Dictionary[String, AudioStreamRandomizer] = {}
var _targets: Dictionary = {
	"rain": 0.0,
	"roof": 0.0, "kettle": 0.0, "forge_fire": 0.0,
	"wind": 0.0,
	"howl": 0.0,
	"ice_patter": 0.0,
	"cricket": 0.0,
	"bird": 0.0,
	"cicada": 0.0,
	"hearth": 0.0,
	"festival": 0.0,
}
var _levels: Dictionary = {
	"rain": 0.0,
	"roof": 0.0, "kettle": 0.0, "forge_fire": 0.0,
	"wind": 0.0,
	"howl": 0.0,
	"ice_patter": 0.0,
	"cricket": 0.0,
	"bird": 0.0,
	"cicada": 0.0,
	"hearth": 0.0,
	"festival": 0.0,
}
const LAYER_PEAK_DB := {
	"rain": -23.5,
	"roof": -27.0, "kettle": -32.0, "forge_fire": -32.0,
	"wind": -26.0,
	"howl": -28.0,
	"ice_patter": -26.5,
	"cricket": -27.5,
	"cicada": -29.5,
	"hearth": -27.5,
}
var _rain_pitch := 1.0
var _weather_id := 0
var _festival_mode := "fireworks" # Legacy mode tag ("fireworks" | "bell" | occasion id)
var _festival_points: Array[String] = []
var _festival_burst_remaining := 0.0
var _streams_ready := false


func _ready() -> void:
	AudioService.ensure_buses()
	var target_bus := AudioService.resolve_bus(AudioService.BUS_AMBIENT)
	_rng.randomize()
	for player in [_drip, _point, _preview]:
		player.bus = target_bus
		add_child(player)
	# Dedicated rain player preserves dynamic pitch scaling (drizzle/sleet/hail);
	# the remaining 9 loop beds share a single Godot 4.3+ AudioStreamSynchronized mixer.
	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainBed"
	_rain_player.bus = target_bus
	_rain_player.volume_db = -80.0
	add_child(_rain_player)
	_bed_sync = AudioStreamSynchronized.new()
	_bed_sync.stream_count = SYNC_BEDS.size()
	_bed_player = AudioStreamPlayer.new()
	_bed_player.name = "SynchronizedBeds"
	_bed_player.bus = target_bus
	_bed_player.stream = _bed_sync
	add_child(_bed_player)
	set_process(false)


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_stop_all()
	else:
		_sync_process()


func set_space(space: String, window_open: bool) -> void:
	if _space == space and _window_open == window_open:
		return
	if _space != space:
		_preview.stop()
		_point.stop()
		_drip.stop()
		_point_wait = _rng.randf_range(2.8, 6.0)
		_activity_remaining = 0.0
		if space != "forge":
			_forge_station = ""
	_space = space
	_window_open = window_open
	if not window_open:
		_stop_all()
	else:
		_sync_process()


func set_forge_station(station: String) -> void:
	if _forge_station == station:
		return
	_forge_station = station
	_sync_process()


func set_ornaments(value: bool) -> void:
	ornaments = value
	if not ornaments:
		_point.stop()
		_drip.stop()
	_sync_process()


func add_room_activity() -> void:
	if has_audible_space() and ROOM_LEVELS.has(_space):
		_activity_remaining = 9.0
		_sync_process()


func trigger_festival_burst(occasion_id := "") -> void:
	if not has_audible_space() or not ornaments:
		return
	_festival_burst_remaining = 12.0
	_point_wait = minf(_point_wait, 1.8)
	var cue := ""
	if not _festival_points.is_empty():
		cue = _festival_points[0]
	elif not occasion_id.is_empty():
		cue = "festival_kagura_bell"
	if not cue.is_empty() and _space in OUTDOOR and not _preview.playing:
		_play_point(_point, cue, -25.0)
	_sync_process()


func _space_level(key: String) -> float:
	if _space.is_empty():
		return 0.0
	if _space in OUTDOOR:
		if not ornaments and key in ["bird", "festival"]:
			return 0.0
		return float(_targets.get(key, 0.0))
	if key == "roof":
		return float(_targets.rain) * (0.24 if _space in READING else 0.62)
	if key == "ice_patter":
		return float(_targets.ice_patter) * (0.18 if _space in READING else 0.44)
	if key == "howl":
		return float(_targets.howl) * (0.06 if _space in READING else 0.20)
	if _space == "forge":
		if key == "forge_fire":
			var base := 0.55
			match _forge_station:
				"smelt":
					base = 0.88
				"inscriptions":
					base = 0.64
				"doctrines":
					base = 0.26
				"oils":
					base = 0.44
			return minf(1.0, base + 0.30 * clampf(_activity_remaining / 9.0, 0.0, 1.0))
		if key == "kettle" and _forge_station == "oils":
			return 0.42 + 0.25 * clampf(_activity_remaining / 9.0, 0.0, 1.0)
	if key == ROOM_LEVELS.get(_space, ""):
		var room_base := 0.24 if _space == "store" else (0.38 if _space == "expansion" else 0.55)
		return room_base + 0.3 * clampf(_activity_remaining / 9.0, 0.0, 1.0)
	if key in ["wind", "hearth"]:
		return float(_targets[key]) * (0.08 if _space in READING else 0.24)
	return 0.0


func preview_weather(rates: Vector2, wind: float) -> void:
	if _space != "almanac" or not has_audible_space():
		return
	_preview.stop()
	var kind := ""
	if rates.x > 0.15:
		kind = "weather_rain"
	elif rates.y > 0.15 or absf(wind) > 0.45:
		kind = "weather_wind"
	if not kind.is_empty():
		_play_point(_preview, kind, -27.0)


func target_levels() -> Dictionary:
	return _targets.duplicate()


func set_conditions(
	rain_rate: float,
	wind_strength: float,
	season: int,
	dark: float,
	snow_rate := 0.0,
	hail_rate := 0.0,
	festival_id := "",
	event_id := "",
	term_decor := "",
	temp := 15.0,
	weather_id := 0
) -> void:
	_weather_id = weather_id
	var wind_abs := clampf(absf(wind_strength), 0.0, 1.0)
	var eff_rain := maxf(rain_rate, hail_rate * 0.85)
	_targets["rain"] = clampf(eff_rain / 2.2, 0.0, 1.0)
	_rain_pitch = 1.12 if hail_rate > 0.15 else (0.90 if weather_id in [2, 23] else (0.94 if snow_rate > 0.25 and rain_rate > 0.25 else 1.0))

	var wind_lv := clampf((wind_abs - 0.14) / 0.86, 0.0, 1.0) * (1.16 if snow_rate > 0.1 or weather_id == 22 else 0.92)
	if weather_id == 27:
		wind_lv *= 0.20
	_targets["wind"] = clampf(wind_lv, 0.0, 1.0)

	# Howling gale/blizzard eave resonance (暴风雪 / 狂风 / 雷雪)
	var howl_lv := 0.0
	if weather_id == 22:
		howl_lv = clampf(0.55 + wind_abs * 0.45, 0.0, 1.0)
	elif weather_id == 9:
		howl_lv = clampf(0.40 + wind_abs * 0.45, 0.0, 0.85)
	elif weather_id == 26:
		howl_lv = clampf(0.32 + wind_abs * 0.35, 0.0, 0.70)
	elif wind_abs > 0.65:
		howl_lv = clampf((wind_abs - 0.65) / 0.35 * 0.55, 0.0, 0.55)
	_targets["howl"] = howl_lv

	# Crisp crystalline pellet tapping on wooden eaves & windowpanes (冰雹 / 冻雨 / 霰雪 / 雨夹雪)
	var ice_lv := 0.0
	if weather_id == 8 or hail_rate >= 0.65:
		ice_lv = clampf(maxf(0.75, hail_rate), 0.0, 1.0)
	elif weather_id == 20:
		ice_lv = 0.72
	elif weather_id == 24 or hail_rate > 0.15:
		ice_lv = clampf(maxf(0.62, hail_rate), 0.0, 0.85)
	elif weather_id == 6:
		ice_lv = 0.32
	_targets["ice_patter"] = ice_lv

	# Calm dry summer & autumn night crickets (hushed in eerie Solar Eclipse stillness)
	var eclipse_hush := weather_id == 28
	var night_calm := (season == 1 or season == 2) and dark >= 0.48 and eff_rain < 0.06 and wind_abs < 0.50 and not eclipse_hush
	var cricket_scale := 1.0 if season == 1 else 0.72
	_targets["cricket"] = clampf(smoothstep(0.48, 0.78, dark) * (1.0 - wind_abs * 1.4) * cricket_scale, 0.0, 1.0) if night_calm else 0.0

	# Sparse calm spring & crisp autumn morning/daytime birdsong (lifted in 晴岚; hushed in 日食)
	var bird_ok := (season == 0 or season == 2 or weather_id == 25) and dark < 0.36 and eff_rain < 0.06 and snow_rate < 0.05 and wind_abs < 0.48 and not eclipse_hush
	var bird_scale := 1.15 if weather_id == 25 else (1.0 if season == 0 else 0.68)
	_targets["bird"] = clampf((1.0 - smoothstep(0.15, 0.36, dark)) * (1.0 - wind_abs * 1.1) * bird_scale, 0.0, 1.0) if bird_ok else 0.0

	# Warm summer daytime cicada shimmer (hushed during Solar Eclipse; chimes lifted during Diamond Dust / Sakura Gale)
	var cicada_ok := season == 1 and dark < 0.38 and eff_rain < 0.08 and wind_abs < 0.62 and temp >= 21.0 and not eclipse_hush
	var chime_boost := 0.26 if (term_decor == "wind_chime" and wind_abs >= 0.12 and wind_abs <= 0.78 and eff_rain < 0.20) else 0.0
	if weather_id in [30, 31]:
		chime_boost = maxf(chime_boost, 0.44)
	var cicada_lv := (1.0 - smoothstep(0.18, 0.38, dark)) * clampf((temp - 19.0) / 9.0, 0.25, 1.0) if cicada_ok else 0.0
	if temp >= 30.0 and cicada_ok:
		cicada_lv = clampf(cicada_lv * 1.22, 0.0, 1.0)
	_targets["cicada"] = clampf(cicada_lv, 0.0, 1.0)
	_wind_chime = chime_boost
	if weather_id == 32:
		_targets["howl"] = maxf(float(_targets.get("howl", 0.0)), 0.72)

	# Cozy winter/snow night or active brazier / bonfire / New Year's Eve / Christmas / Lantern Night hearth crackle
	var hearth_lv := 0.0
	if event_id == "bonfire_feast" or festival_id == "new_years_eve":
		hearth_lv = 0.85 if dark >= 0.28 else 0.48
	elif festival_id == "christmas":
		hearth_lv = 0.68 if dark >= 0.30 else 0.36
	elif event_id == "lantern_night" or festival_id == "halloween":
		hearth_lv = 0.46 if dark >= 0.34 else 0.18
	elif term_decor in ["brazier", "yuzu_hearth"] and (dark >= 0.32 or temp <= 4.0):
		hearth_lv = 0.62 * clampf(maxf(smoothstep(0.32, 0.68, dark), (4.0 - temp) / 10.0), 0.25, 1.0)
	elif (season == 3 or snow_rate > 0.15) and dark >= 0.42:
		hearth_lv = 0.50 * smoothstep(0.42, 0.78, dark)
	if eff_rain > 1.4:
		hearth_lv *= 0.35
	_targets["hearth"] = clampf(hearth_lv, 0.0, 1.0)

	# Rich occasion-aware festival ambience across all 12 calendar festivals & special events
	var occ := festival_id if not festival_id.is_empty() else event_id
	var fest_lv := 0.0
	_festival_points.clear()
	match occ:
		"new_year":
			_festival_mode = "bell"
			if eff_rain < 0.85:
				fest_lv = 0.68 if dark < 0.55 else 0.52
				_festival_points.assign(["festival_new_year_bell", "festival_kagura_bell", "festival_taiko_far"])
		"hanami":
			_festival_mode = "hanami"
			if eff_rain < 0.75:
				fest_lv = 0.56 if dark < 0.55 else 0.42
				_festival_points.assign(["festival_kagura_bell", "wind_chime"])
		"tanabata":
			_festival_mode = "tanabata"
			if eff_rain < 0.75:
				fest_lv = 0.62 if dark >= 0.36 else 0.44
				_festival_points.assign(["wind_chime", "festival_star_chime"])
		"summer_matsuri":
			_festival_mode = "fireworks"
			if dark >= 0.42 and eff_rain < 0.85:
				fest_lv = smoothstep(0.42, 0.72, dark) * 0.88
				_festival_points.assign(["festival_firework_crackle", "festival_taiko_far", "distant_firework"])
			elif eff_rain < 0.70:
				fest_lv = 0.46
				_festival_points.assign(["festival_taiko_far", "festival_kagura_bell"])
		"mid_autumn":
			_festival_mode = "mid_autumn"
			if eff_rain < 0.75:
				fest_lv = 0.60 if dark >= 0.36 else 0.38
				_festival_points.assign(["festival_star_chime", "tea_cup"])
		"halloween":
			_festival_mode = "halloween"
			if eff_rain < 0.90:
				fest_lv = 0.66 if dark >= 0.32 else 0.38
				_festival_points.assign(["festival_night_owl", "stone_lantern"])
		"christmas":
			_festival_mode = "christmas"
			fest_lv = 0.64 if dark >= 0.32 else 0.48
			_festival_points.assign(["festival_sleigh_bell", "festival_kagura_bell"])
		"new_years_eve":
			_festival_mode = "fireworks"
			if dark >= 0.38 and eff_rain < 0.85:
				fest_lv = smoothstep(0.38, 0.70, dark) * 0.92
				_festival_points.assign(["festival_firework_crackle", "festival_new_year_bell", "distant_firework"])
			else:
				fest_lv = 0.52
				_festival_points.assign(["festival_new_year_bell", "festival_kagura_bell"])
		"caravan_market":
			_festival_mode = "caravan_market"
			if eff_rain < 0.85:
				fest_lv = 0.58 if dark < 0.60 else 0.36
				_festival_points.assign(["festival_market_chime", "cart_roll"])
		"lantern_night":
			_festival_mode = "lantern_night"
			if eff_rain < 0.75:
				fest_lv = 0.68 if dark >= 0.32 else 0.36
				_festival_points.assign(["festival_lantern_whoosh", "festival_star_chime"])
		"bonfire_feast":
			_festival_mode = "bonfire_feast"
			if eff_rain < 0.90:
				fest_lv = 0.64 if dark >= 0.28 else 0.44
				_festival_points.assign(["festival_taiko_far", "tea_cup"])
		"starlight_watch":
			_festival_mode = "starlight_watch"
			if eff_rain < 0.50:
				fest_lv = 0.60 if dark >= 0.38 else 0.30
				_festival_points.assign(["festival_star_chime"])
	# Multi-year rare weather signature acoustic point accents (procedural chimes, zero external audio)
	if occ.is_empty():
		if weather_id == 29 and dark >= 0.35:
			fest_lv = maxf(fest_lv, 0.66)
			_festival_points.assign(["festival_star_chime"])
		elif weather_id == 31:
			fest_lv = maxf(fest_lv, 0.52)
			_festival_points.assign(["festival_kagura_bell", "wind_chime"])
		elif weather_id == 30:
			fest_lv = maxf(fest_lv, 0.44)
			_festival_points.assign(["festival_star_chime", "wind_chime"])
	_targets["festival"] = clampf(fest_lv, 0.0, 1.0)

	_sync_process()


func has_audible_space() -> bool:
	if not enabled or Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return false
	return _window_open and not _space.is_empty()


func _sync_process() -> void:
	var want_sound := false
	if has_audible_space():
		for k: String in _targets.keys():
			if _space_level(k) > 0.02:
				want_sound = true
				break
	if not want_sound and has_audible_space() and ornaments:
		want_sound = ROOM_POINTS.has(_space) or (_space in OUTDOOR and _wind_chime > 0.0)
	if not want_sound and _preview.playing and has_audible_space():
		want_sound = true
	if not want_sound:
		var any_active := false
		for k: String in _levels.keys():
			if float(_levels[k]) > 0.005:
				any_active = true
				break
		if not any_active:
			_stop_all()
			return
	set_process(true)


func _stop_all() -> void:
	for player in [_drip, _point, _preview]:
		player.stop()
	for k: String in _levels.keys():
		_levels[k] = 0.0
	if _rain_player != null and _rain_player.playing:
		_rain_player.stop()
	if _bed_player != null and _bed_player.playing:
		_bed_player.stop()
	set_process(false)


func _ensure_streams() -> void:
	if _streams_ready:
		return
	_streams_ready = true
	_rain_player.stream = _make_rain_loop()
	var streams: Array[AudioStreamWAV] = [
		_make_wind_loop(),
		_make_howl_loop(),
		_make_ice_patter_loop(),
		_make_cricket_loop(),
		_make_cicada_loop(),
		_make_hearth_loop(),
		_make_rain_loop(true),
		_make_room_loop(false),
		_make_room_loop(true),
	]
	for i in SYNC_BEDS.size():
		_bed_sync.set_sync_stream(i, streams[i])
		_bed_sync.set_sync_stream_volume(i, -60.0)


func _process(delta: float) -> void:
	var audible := has_audible_space()
	_activity_remaining = maxf(0.0, _activity_remaining - delta)
	_festival_burst_remaining = maxf(0.0, _festival_burst_remaining - delta)
	var step := minf(delta * 1.8, 0.25)
	var any_nonzero := false
	for k: String in _levels.keys():
		var goal := _space_level(k) if audible else 0.0
		var cur := move_toward(float(_levels[k]), goal, step)
		_levels[k] = cur
		if cur > 0.005:
			any_nonzero = true

	if not any_nonzero and not _preview.playing and not (audible and ornaments and (ROOM_POINTS.has(_space) or (_space in OUTDOOR and _wind_chime > 0.0))):
		_stop_all()
		return

	_ensure_streams()
	if _rain_player != null:
		_rain_player.pitch_scale = _rain_pitch
		_drive_layer(_rain_player, float(_levels["rain"]), float(LAYER_PEAK_DB.get("rain", -23.5)))
	var any_sync_active := false
	for i in SYNC_BEDS.size():
		var bed_key: String = SYNC_BEDS[i]
		var lv := float(_levels[bed_key])
		if lv > 0.008:
			any_sync_active = true
			var peak_db := float(LAYER_PEAK_DB.get(bed_key, -27.0))
			_bed_sync.set_sync_stream_volume(i, peak_db + linear_to_db(clampf(lv, 0.01, 1.0)))
		else:
			_bed_sync.set_sync_stream_volume(i, -60.0)
	if any_sync_active:
		if not _bed_player.playing:
			_bed_player.play()
	elif _bed_player.playing:
		_bed_player.stop()

	if audible and ornaments:
		_schedule_points(delta)
	if audible and ornaments and _space in OUTDOOR and float(_levels.rain) > 0.12:
		_drip_wait -= delta
		if _drip_wait <= 0.0:
			_drip_wait = _rng.randf_range(1.6, 4.8) if _weather_id in [2, 23] else _rng.randf_range(2.7, 8.4)
			if _drip.stream == null:
				_drip.stream = preload("res://scripts/views/shared/audio/procedural_foley.gd").material("water", 1)
			_drip.volume_db = -27.0 + linear_to_db(_levels.rain)
			_drip.pitch_scale = _rng.randf_range(0.81, 1.16)
			_drip.play()


func _schedule_points(delta: float) -> void:
	_point_wait -= delta
	if _point_wait > 0.0 or _point.playing or _preview.playing:
		return
	var choices: Array = ROOM_POINTS.get(_space, []).duplicate()
	if _space == "forge" and _forge_station in ["doctrines", "oils"]:
		choices.clear()
	if _space in OUTDOOR:
		if float(_levels.bird) > 0.05:
			choices.append("bird_call")
		if _wind_chime > 0.0:
			choices.append("wind_chime")
		if float(_levels.festival) > 0.05:
			if not _festival_points.is_empty():
				for pt_kind: String in _festival_points:
					choices.append(pt_kind)
			else:
				choices.append("distant_bell" if _festival_mode == "bell" else "distant_firework")
	var lively := _festival_burst_remaining > 0.0 or float(_levels.festival) > 0.45
	_point_wait = _rng.randf_range(3.6, 8.5) if _festival_burst_remaining > 0.0 else (_rng.randf_range(5.8, 14.5) if lively else _rng.randf_range(7.5, 22.0))
	if choices.is_empty():
		return
	if choices.size() > 1:
		choices.erase(_point_last)
	_point_last = choices[_rng.randi_range(0, choices.size() - 1)]
	var point_db := -26.5 if _point_last.begins_with("festival_") else -29.0
	_play_point(_point, _point_last, point_db)


func _play_point(player: AudioStreamPlayer, kind: String, db: float) -> void:
	if not _point_randomizers.has(kind):
		var randomizer := AudioStreamRandomizer.new()
		randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		randomizer.random_pitch = 1.02
		randomizer.random_volume_offset_db = 0.5
		for index in 3:
			var stream := _make_bird_call(index) if kind == "bird_call" else Foley.contacts(kind, index)
			randomizer.add_stream(index, stream, 1.0)
		_point_randomizers[kind] = randomizer
	player.stream = _point_randomizers[kind]
	player.volume_db = db
	player.play()


static func _make_bird_call(index: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(Foley.RATE * (0.32 + index * 0.055)))
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / Foley.RATE
		var pulse := fmod(t, 0.11 + index * 0.018) / (0.11 + index * 0.018)
		phase += TAU * (1640.0 + index * 280.0 + pulse * 690.0) / Foley.RATE
		samples[i] = sin(phase) * pow(sin(PI * pulse), 3) * 0.33 * minf(1.0, float(samples.size() - 1 - i) / 650)
	return Foley.make_wav(samples)


static func _make_room_loop(forge: bool) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(MIX_RATE * 8.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 6341 if forge else 6359
	var low := 0.0
	var grit := 0.0
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.07)
		grit *= 0.991
		if rng.randf() < (0.0022 if forge else 0.0048):
			grit = rng.randf_range(0.12, 0.38)
		var swell := 0.7 + 0.25 * sin(TAU * (0.23 if forge else 0.38) * t)
		samples[i] = low * swell * 0.5 + (white if forge else sin(t * TAU * 315.0)) * grit * 0.3
	return _finalize_loop(samples)


static func _drive_layer(player: AudioStreamPlayer, level: float, peak_db: float) -> void:
	if player == null or player.stream == null:
		return
	if level <= 0.008:
		if player.playing:
			player.stop()
		return
	player.volume_db = peak_db + linear_to_db(clampf(level, 0.01, 1.0))
	if not player.playing:
		player.play()


static func _finalize_loop(buf: PackedFloat32Array) -> AudioStreamWAV:
	var count := buf.size()
	# Seamless 0.25s crossfade across loop seam so there is never an audible click.
	var fade_n := mini(count / 8, int(MIX_RATE * 0.25))
	for i in fade_n:
		var u := float(i) / float(fade_n)
		buf[i] = lerpf(buf[count - fade_n + i], buf[i], u)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count - fade_n
	var bytes := PackedByteArray()
	bytes.resize((count - fade_n) * 2)
	for i in (count - fade_n):
		bytes.encode_s16(i * 2, roundi(clampf(buf[i], -1.0, 1.0) * 32767.0))
	wav.data = bytes
	return wav


static func _make_rain_loop(sheltered := false) -> AudioStreamWAV:
	var count := int(MIX_RATE * (LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4109
	var lp1 := 0.0
	var lp2 := 0.0
	var drop_env := 0.0
	var drop_phase := 0.0
	var drop_freq := 1400.0
	var roof := 0.0
	for i in count:
		var white := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, white, 0.22)
		lp2 = lerpf(lp2, lp1, 0.14)
		var rain_bed := (lp1 - lp2 * 0.55) * 0.58
		if rng.randf() < 0.0014:
			drop_env = rng.randf_range(0.18, 0.34)
			drop_freq = rng.randf_range(950.0, 2100.0)
			drop_phase = 0.0
		var drop := 0.0
		if drop_env > 0.002:
			drop_phase += TAU * drop_freq / float(MIX_RATE)
			drop = sin(drop_phase) * drop_env
			drop_env *= 0.992
		roof = lerpf(roof, rain_bed + drop * 0.15, 0.055)
		buf[i] = clampf(roof * 1.7 if sheltered else (rain_bed + drop * 0.25) * 0.72, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_wind_loop() -> AudioStreamWAV:
	var count := int(MIX_RATE * (LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6733
	var low := 0.0
	var mid := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.045)
		mid = lerpf(mid, low, 0.04)
		var gust := 0.55 + 0.45 * sin(t * TAU / LOOP_SECONDS) * 0.7 + 0.18 * sin(t * TAU * 2.0 / LOOP_SECONDS)
		buf[i] = clampf((low - mid * 0.45) * 2.2 * gust, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_cricket_loop() -> AudioStreamWAV:
	var count := int(MIX_RATE * (LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9187
	var air := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.04)
		var cycle := fposmod(t, 1.0)
		var chirp_gate := smoothstep(0.05, 0.10, cycle) * (1.0 - smoothstep(0.36, 0.42, cycle))
		var pulse := 0.5 + 0.5 * sin(t * TAU * 26.0)
		var tone := sin(t * TAU * 3650.0) * 0.7 + sin(t * TAU * 3920.0) * 0.3
		buf[i] = clampf(air * 0.18 + tone * pulse * chirp_gate * 0.18, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_cicada_loop() -> AudioStreamWAV:
	# Soft distant Japanese summer cicada hum + one delicate crystalline glass wind-chime ping.
	var count := int(MIX_RATE * (LONG_LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5321
	var lp := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.30)
		var swell := 0.55 + 0.45 * sin(t * TAU / LONG_LOOP_SECONDS)
		var buzz := (sin(t * TAU * 3180.0) * 0.45 + sin(t * TAU * 3490.0) * 0.35 + (white - lp) * 0.55) * (0.5 + 0.5 * sin(t * TAU * 14.0))
		buf[i] = clampf(buzz * 0.10 * swell, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_hearth_loop() -> AudioStreamWAV:
	# Cozy low-passed warm charcoal brazier / hearth rumble with soft random wood pops.
	var count := int(MIX_RATE * (LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8191
	var low := 0.0
	var pop_env := 0.0
	for i in count:
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.055)
		if rng.randf() < 0.0012:
			pop_env = rng.randf_range(0.22, 0.48)
		var pop := 0.0
		if pop_env > 0.004:
			pop = rng.randf_range(-1.0, 1.0) * pop_env
			pop_env *= 0.94
		buf[i] = clampf(low * 0.72 + pop * 0.26, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_howl_loop() -> AudioStreamWAV:
	# Resonant sweeping gale/blizzard eave howl + soft powdery snow hiss.
	var count := int(MIX_RATE * (LONG_LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7417
	var bp1 := 0.0
	var bp2 := 0.0
	var hiss := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var swell := 0.50 + 0.50 * sin(t * TAU / LONG_LOOP_SECONDS)
		var freq := 255.0 + 165.0 * swell + 28.0 * sin(t * TAU * 2.0 / LONG_LOOP_SECONDS)
		phase += TAU * freq / float(MIX_RATE)
		bp1 = lerpf(bp1, white, 0.035)
		bp2 = lerpf(bp2, bp1, 0.030)
		hiss = lerpf(hiss, white, 0.18)
		var flute := sin(phase) * (0.14 + 0.16 * swell) * (0.55 + 0.45 * absf(bp1 * 3.0))
		var wind_body := (bp1 - bp2 * 0.5) * 1.45 * (0.6 + 0.4 * swell)
		var snow_hiss := (white - hiss) * 0.055 * (0.5 + 0.5 * swell)
		buf[i] = clampf(wind_body + flute + snow_hiss, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_ice_patter_loop() -> AudioStreamWAV:
	# Crisp crystalline pellets (graupel / freezing rain / hail) tapping wooden eaves & window glass.
	var count := int(MIX_RATE * (LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7901
	var env := 0.0
	var phase := 0.0
	var freq := 2400.0
	var env2 := 0.0
	var phase2 := 0.0
	var freq2 := 3100.0
	for i in count:
		if rng.randf() < 0.0055:
			env = rng.randf_range(0.22, 0.52)
			freq = rng.randf_range(1900.0, 3400.0)
			phase = 0.0
		if rng.randf() < 0.0038:
			env2 = rng.randf_range(0.18, 0.42)
			freq2 = rng.randf_range(2600.0, 4100.0)
			phase2 = 0.0
		var sig := 0.0
		if env > 0.002:
			phase += TAU * freq / float(MIX_RATE)
			sig += (sin(phase) * 0.7 + sin(phase * 2.3) * 0.3) * env
			env *= 0.962
		if env2 > 0.002:
			phase2 += TAU * freq2 / float(MIX_RATE)
			sig += sin(phase2) * env2
			env2 *= 0.955
		buf[i] = clampf(sig * 0.62, -1.0, 1.0)
	return _finalize_loop(buf)
