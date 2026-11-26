extends Node
## Ultra-restrained procedural natural ambient white-noise soundscape for the desktop CampDock:
## - Soft roof-eave rain patter (雨声) scaling smoothly with precipitation
## - Gentle sweeping bamboo/pine breeze (微风/寒风) scaling with wind speed
## - Distant summer-night cricket shimmer (夏夜虫鸣) on calm dry summer nights
## Synthesizes seamless looping AudioStreamWAV buffers once on demand (zero external audio files),
## stays completely silent in headless tests / hidden windows, and defaults to cozy low volume.

const MIX_RATE := 11025
const LOOP_SECONDS := 4.0

var enabled := true
var _rain_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _cricket_player: AudioStreamPlayer
var _target_rain := 0.0
var _target_wind := 0.0
var _target_cricket := 0.0
var _cur_rain := 0.0
var _cur_wind := 0.0
var _cur_cricket := 0.0
var _streams_ready := false


func _ready() -> void:
	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "RainBed"
	_rain_player.volume_db = -80.0
	add_child(_rain_player)

	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "WindBed"
	_wind_player.volume_db = -80.0
	add_child(_wind_player)

	_cricket_player = AudioStreamPlayer.new()
	_cricket_player.name = "CricketBed"
	_cricket_player.volume_db = -80.0
	add_child(_cricket_player)
	set_process(false)


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_stop_all()
	else:
		_sync_process()


func set_conditions(rain_rate: float, wind_strength: float, season: int, dark: float, snow_rate := 0.0) -> void:
	_target_rain = clampf(rain_rate / 2.2, 0.0, 1.0)
	var wind_abs := clampf(absf(wind_strength), 0.0, 1.0)
	_target_wind = clampf((wind_abs - 0.14) / 0.86, 0.0, 1.0) * (1.12 if snow_rate > 0.1 else 0.92)
	_target_wind = clampf(_target_wind, 0.0, 1.0)
	var summer_calm := season == 1 and dark >= 0.48 and rain_rate < 0.06 and wind_abs < 0.50
	_target_cricket = clampf(smoothstep(0.48, 0.78, dark) * (1.0 - wind_abs * 1.4), 0.0, 1.0) if summer_calm else 0.0
	_sync_process()


func _can_play() -> bool:
	if not enabled or Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return false
	var win := get_window()
	if win == null or not win.visible:
		return false
	return get_parent() == null or get_parent().is_visible_in_tree()


func _sync_process() -> void:
	var want_sound := _can_play() and (_target_rain > 0.02 or _target_wind > 0.04 or _target_cricket > 0.04)
	if not want_sound and _cur_rain <= 0.005 and _cur_wind <= 0.005 and _cur_cricket <= 0.005:
		_stop_all()
		return
	set_process(true)


func _stop_all() -> void:
	_cur_rain = 0.0
	_cur_wind = 0.0
	_cur_cricket = 0.0
	for p in [_rain_player, _wind_player, _cricket_player]:
		if p != null and p.playing:
			p.stop()
	set_process(false)


func _ensure_streams() -> void:
	if _streams_ready:
		return
	_streams_ready = true
	_rain_player.stream = _make_rain_loop()
	_wind_player.stream = _make_wind_loop()
	_cricket_player.stream = _make_cricket_loop()


func _process(delta: float) -> void:
	var audible := _can_play()
	var step := minf(delta * 1.8, 0.25)
	_cur_rain = move_toward(_cur_rain, _target_rain if audible else 0.0, step)
	_cur_wind = move_toward(_cur_wind, _target_wind if audible else 0.0, step)
	_cur_cricket = move_toward(_cur_cricket, _target_cricket if audible else 0.0, step)

	if _cur_rain <= 0.005 and _cur_wind <= 0.005 and _cur_cricket <= 0.005 and not audible:
		_stop_all()
		return

	_ensure_streams()
	_drive_layer(_rain_player, _cur_rain, -23.5)
	_drive_layer(_wind_player, _cur_wind, -26.0)
	_drive_layer(_cricket_player, _cur_cricket, -27.5)

	if not audible and _cur_rain <= 0.005 and _cur_wind <= 0.005 and _cur_cricket <= 0.005:
		_stop_all()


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


static func _make_rain_loop() -> AudioStreamWAV:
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
		buf[i] = clampf((rain_bed + drop * 0.25) * 0.72, -1.0, 1.0)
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
