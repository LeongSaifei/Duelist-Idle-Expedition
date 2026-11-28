extends Node
## Ultra-restrained procedural natural ambient white-noise soundscape for the desktop CampDock:
## - RainBed: roof-eave rain patter (crisper tint during hail)
## - WindBed: bamboo/pine breeze scaling with wind speed & winter snow
## - CricketBed: calm dry summer & crisp autumn night insect chorus
## - BirdBed: sparse distant spring/autumn morning birdsong on calm fair days
## - CicadaBed: warm distant summer daytime cicada shimmer & gentle glass wind-chime
## - HearthBed: cozy winter/snow night & brazier/bonfire hearth ember crackle
## - FestivalBed: whisper-soft distant muffled fireworks / temple bell on festive nights
## Zero external audio files; lazy-synthesizes seamless crossfaded AudioStreamWAV loops once,
## stays completely silent in headless tests / hidden windows, and defaults to cozy low volume.

const MIX_RATE := 11025
const LOOP_SECONDS := 4.0
const LONG_LOOP_SECONDS := 6.0

var enabled := true
var ornaments := true
var _drip := AudioStreamPlayer.new()
var _drip_wait := 3.0
var _rng := RandomNumberGenerator.new()
var _players: Dictionary = {}
var _targets: Dictionary = {
	"rain": 0.0,
	"wind": 0.0,
	"cricket": 0.0,
	"bird": 0.0,
	"cicada": 0.0,
	"hearth": 0.0,
	"festival": 0.0,
}
var _levels: Dictionary = {
	"rain": 0.0,
	"wind": 0.0,
	"cricket": 0.0,
	"bird": 0.0,
	"cicada": 0.0,
	"hearth": 0.0,
	"festival": 0.0,
}
const LAYER_PEAK_DB := {
	"rain": -23.5,
	"wind": -26.0,
	"cricket": -27.5,
	"bird": -28.5,
	"cicada": -29.5,
	"hearth": -27.5,
	"festival": -29.0,
}
var _rain_pitch := 1.0
var _festival_mode := "fireworks" # "fireworks" | "bell"
var _streams_ready := false
var _festival_bell_stream: AudioStreamWAV
var _festival_fw_stream: AudioStreamWAV


func _ready() -> void:
	AudioService.ensure_buses()
	var target_bus := AudioService.resolve_bus(AudioService.BUS_AMBIENT)
	_drip.bus = target_bus
	add_child(_drip)
	for key: String in _targets.keys():
		var p := AudioStreamPlayer.new()
		p.name = key.capitalize() + "Bed"
		p.bus = target_bus
		p.volume_db = -80.0
		add_child(p)
		_players[key] = p
	set_process(false)


func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		_stop_all()
	else:
		_sync_process()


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
	temp := 15.0
) -> void:
	var wind_abs := clampf(absf(wind_strength), 0.0, 1.0)
	var eff_rain := maxf(rain_rate, hail_rate * 0.85)
	_targets["rain"] = clampf(eff_rain / 2.2, 0.0, 1.0)
	_rain_pitch = 1.12 if hail_rate > 0.15 else (0.94 if snow_rate > 0.25 and rain_rate > 0.25 else 1.0)

	var wind_lv := clampf((wind_abs - 0.14) / 0.86, 0.0, 1.0) * (1.12 if snow_rate > 0.1 else 0.92)
	_targets["wind"] = clampf(wind_lv, 0.0, 1.0)

	# Calm dry summer & autumn night crickets
	var night_calm := (season == 1 or season == 2) and dark >= 0.48 and eff_rain < 0.06 and wind_abs < 0.50
	var cricket_scale := 1.0 if season == 1 else 0.72
	_targets["cricket"] = clampf(smoothstep(0.48, 0.78, dark) * (1.0 - wind_abs * 1.4) * cricket_scale, 0.0, 1.0) if night_calm else 0.0

	# Sparse calm spring & crisp autumn morning/daytime birdsong
	var bird_ok := (season == 0 or season == 2) and dark < 0.36 and eff_rain < 0.06 and snow_rate < 0.05 and wind_abs < 0.48
	var bird_scale := 1.0 if season == 0 else 0.68
	_targets["bird"] = clampf((1.0 - smoothstep(0.15, 0.36, dark)) * (1.0 - wind_abs * 1.1) * bird_scale, 0.0, 1.0) if bird_ok else 0.0

	# Warm summer daytime cicada shimmer (plus subtle glass wind-chime when breezing under summer decor)
	var cicada_ok := season == 1 and dark < 0.38 and eff_rain < 0.08 and wind_abs < 0.60 and temp >= 21.0
	var chime_boost := 0.24 if (term_decor == "wind_chime" and wind_abs >= 0.12 and wind_abs <= 0.62 and eff_rain < 0.20) else 0.0
	var cicada_lv := (1.0 - smoothstep(0.18, 0.38, dark)) * clampf((temp - 19.0) / 10.0, 0.25, 1.0) if cicada_ok else 0.0
	_targets["cicada"] = clampf(maxf(cicada_lv, chime_boost), 0.0, 1.0)

	# Cozy winter/snow night or active brazier / bonfire / New Year's Eve hearth ember crackle
	var hearth_lv := 0.0
	if event_id == "bonfire_feast" or festival_id == "new_years_eve":
		hearth_lv = 0.85 if dark >= 0.28 else 0.45
	elif term_decor in ["brazier", "yuzu_hearth"] and (dark >= 0.32 or temp <= 4.0):
		hearth_lv = 0.62 * clampf(maxf(smoothstep(0.32, 0.68, dark), (4.0 - temp) / 10.0), 0.25, 1.0)
	elif (season == 3 or snow_rate > 0.15) and dark >= 0.42:
		hearth_lv = 0.50 * smoothstep(0.42, 0.78, dark)
	if eff_rain > 1.4:
		hearth_lv *= 0.35
	_targets["hearth"] = clampf(hearth_lv, 0.0, 1.0)

	# Ultra-soft distant festival ambience (summer matsuri / NYE fireworks, or New Year bronze temple bell)
	var fest_lv := 0.0
	if festival_id == "summer_matsuri" and dark >= 0.42 and eff_rain < 0.85:
		_festival_mode = "fireworks"
		fest_lv = smoothstep(0.42, 0.72, dark) * 0.85
	elif festival_id == "new_years_eve" and dark >= 0.38 and eff_rain < 0.85:
		_festival_mode = "fireworks"
		fest_lv = smoothstep(0.38, 0.70, dark) * 0.90
	elif festival_id == "new_year" and dark < 0.45 and eff_rain < 0.50:
		_festival_mode = "bell"
		fest_lv = 0.55
	_targets["festival"] = clampf(fest_lv, 0.0, 1.0)

	_sync_process()


func _can_play() -> bool:
	if not enabled or Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return false
	var win := get_window()
	if win == null or not win.visible:
		return false
	return get_parent() == null or get_parent().is_visible_in_tree()


func _sync_process() -> void:
	var want_sound := false
	if _can_play():
		for k: String in _targets.keys():
			if float(_targets[k]) > 0.02:
				want_sound = true
				break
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
	_drip.stop()
	for k: String in _levels.keys():
		_levels[k] = 0.0
		var p: AudioStreamPlayer = _players.get(k)
		if p != null and p.playing:
			p.stop()
	set_process(false)


func _ensure_streams() -> void:
	if _streams_ready:
		return
	_streams_ready = true
	_players["rain"].stream = _make_rain_loop()
	_players["wind"].stream = _make_wind_loop()
	_players["cricket"].stream = _make_cricket_loop()
	_players["bird"].stream = _make_bird_loop()
	_players["cicada"].stream = _make_cicada_loop()
	_players["hearth"].stream = _make_hearth_loop()
	_festival_fw_stream = _make_distant_fireworks_loop()
	_festival_bell_stream = _make_distant_bell_loop()
	_players["festival"].stream = _festival_fw_stream


func _process(delta: float) -> void:
	var audible := _can_play()
	var step := minf(delta * 1.8, 0.25)
	var any_nonzero := false
	for k: String in _levels.keys():
		var goal := float(_targets[k]) if audible else 0.0
		var cur := move_toward(float(_levels[k]), goal, step)
		_levels[k] = cur
		if cur > 0.005:
			any_nonzero = true

	if not any_nonzero:
		_stop_all()
		return

	_ensure_streams()
	var rain_p: AudioStreamPlayer = _players["rain"]
	if rain_p != null:
		rain_p.pitch_scale = _rain_pitch
	var fest_p: AudioStreamPlayer = _players["festival"]
	if fest_p != null:
		var desired := _festival_bell_stream if _festival_mode == "bell" else _festival_fw_stream
		if fest_p.stream != desired:
			var was_playing := fest_p.playing
			fest_p.stop()
			fest_p.stream = desired
			if was_playing and float(_levels["festival"]) > 0.008:
				fest_p.play()

	for k: String in _levels.keys():
		_drive_layer(_players.get(k), float(_levels[k]), float(LAYER_PEAK_DB.get(k, -27.0)))

	if audible and ornaments and float(_levels.rain) > 0.12:
		_drip_wait -= delta
		if _drip_wait <= 0.0:
			_drip_wait = _rng.randf_range(2.7, 8.4)
			if _drip.stream == null:
				_drip.stream = preload("res://scripts/views/shared/procedural_foley.gd").material("water", 1)
			_drip.volume_db = -27.0 + linear_to_db(_levels.rain)
			_drip.pitch_scale = _rng.randf_range(0.81, 1.16)
			_drip.play()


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


static func _make_bird_loop() -> AudioStreamWAV:
	# Sparse tranquil distant spring bush-warbler / sparrow notes over soft morning air.
	var count := int(MIX_RATE * (LONG_LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2473
	var air := 0.0
	var ph := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.035)
		var bird := 0.0
		# Two spaced gentle phrases across a 6-second loop
		if t >= 0.75 and t <= 1.25:
			var u := (t - 0.75) / 0.50
			var env := sin(u * PI) * (0.45 + 0.55 * smoothstep(0.35, 0.70, u))
			var freq := lerpf(1850.0, 2420.0, smoothstep(0.25, 0.72, u)) + sin(u * TAU * 5.0) * 45.0
			ph += TAU * freq / float(MIX_RATE)
			bird = sin(ph) * env * 0.24
		elif t >= 3.85 and t <= 4.18:
			var u := (t - 3.85) / 0.33
			var env := sin(u * PI)
			var freq := lerpf(2680.0, 2120.0, u)
			ph += TAU * freq / float(MIX_RATE)
			bird = sin(ph) * env * 0.18
		buf[i] = clampf(air * 0.14 + bird, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_cicada_loop() -> AudioStreamWAV:
	# Soft distant Japanese summer cicada hum + one delicate crystalline glass wind-chime ping.
	var count := int(MIX_RATE * (LONG_LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5321
	var lp := 0.0
	var chime_ph1 := 0.0
	var chime_ph2 := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.30)
		var swell := 0.55 + 0.45 * sin(t * TAU / LONG_LOOP_SECONDS)
		var buzz := (sin(t * TAU * 3180.0) * 0.45 + sin(t * TAU * 3490.0) * 0.35 + (white - lp) * 0.55) * (0.5 + 0.5 * sin(t * TAU * 14.0))
		var chime := 0.0
		if t >= 2.20 and t <= 3.10:
			var dt := t - 2.20
			var env := exp(-dt * 4.8) * smoothstep(0.0, 0.012, dt)
			chime_ph1 += TAU * 2637.0 / float(MIX_RATE)
			chime_ph2 += TAU * 3951.0 / float(MIX_RATE)
			chime = (sin(chime_ph1) * 0.7 + sin(chime_ph2) * 0.3) * env * 0.22
		buf[i] = clampf(buzz * 0.10 * swell + chime, -1.0, 1.0)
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


static func _make_distant_fireworks_loop() -> AudioStreamWAV:
	# Ultra-soft muffled distant festival booms with gentle crackling shimmer.
	var count := int(MIX_RATE * (LONG_LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3307
	var lp := 0.0
	var burst_times := [1.10, 3.65]
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.08)
		var out := lp * 0.10
		for bt: float in burst_times:
			var dt := t - bt
			if dt >= 0.0 and dt <= 0.75:
				var thump := sin(dt * TAU * lerpf(92.0, 48.0, clampf(dt / 0.30, 0.0, 1.0))) * exp(-dt * 9.0) * 0.42
				var crackle := white * exp(-maxf(0.0, dt - 0.10) * 7.5) * smoothstep(0.08, 0.14, dt) * 0.16
				out += thump + crackle
		buf[i] = clampf(out, -1.0, 1.0)
	return _finalize_loop(buf)


static func _make_distant_bell_loop() -> AudioStreamWAV:
	# One serene distant Japanese bronze temple bell (梵钟) harmonic toll per 6s loop.
	var count := int(MIX_RATE * (LONG_LOOP_SECONDS + 0.25))
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var dt := t - 0.60
		var bell := 0.0
		if dt >= 0.0 and dt <= 4.5:
			var env := exp(-dt * 1.05) * smoothstep(0.0, 0.02, dt)
			var shimmer := 0.88 + 0.12 * sin(dt * TAU * 1.8)
			bell = (sin(dt * TAU * 196.0) * 0.65 + sin(dt * TAU * 392.0) * 0.22 + sin(dt * TAU * 587.0) * 0.10) * env * shimmer * 0.34
		buf[i] = clampf(bell, -1.0, 1.0)
	return _finalize_loop(buf)
