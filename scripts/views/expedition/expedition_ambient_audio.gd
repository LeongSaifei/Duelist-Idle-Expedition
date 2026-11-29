extends Node
## Zero-external-file procedural natural ambient soundscape for the 10 expedition regions.
## Smoothly crossfades gentle nature beds as the player pans across biomes:
##   0 风林: spring birdsong + soft pine breeze
##   1 秋原: warm autumn grassland wind + sparse birds
##   2 古迹: calm moonlit night crickets + whisper-soft distant temple bell
##   3 苇泽: soothing misty rain patter + damp reed breeze
##   4 菌窟 / 5 晶洞: airy subterranean cavern breeze + soft crystalline/cavern resonance
##   6 霜林 / 7 雪岭: winter wind + crisp snow breeze (+ subtle hearth warmth in dusk peaks)
##   8 岩谷 / 9 古垒: crackling ember hearth + low dusk/night breeze
## Completely silent in headless mode, hidden windows, or when ambient audio is disabled.

const MIX_RATE := 11025
const LOOP_SECONDS := 4.0
const LONG_LOOP_SECONDS := 6.0

const LAYER_PEAK_DB := {
	"wind": -25.5,
	"rain": -23.5,
	"bird": -28.0,
	"cricket": -27.5,
	"hearth": -26.5,
	"bell": -30.0,
	"marsh": -34.0, "crystal": -33.0, "snow": -34.0,
}

# Per-region target mix profiles (indexed 0..9 matching Data.REGIONS)
const REGION_MIXES := [
	{"wind": 0.28, "bird": 0.72, "wind_pitch": 1.00},                                   # 0 风林
	{"wind": 0.54, "bird": 0.28, "wind_pitch": 0.94},                                   # 1 秋原
	{"wind": 0.22, "cricket": 0.74, "bell": 0.42, "wind_pitch": 0.88},                  # 2 古迹
	{"rain": 0.82, "wind": 0.34, "wind_pitch": 0.96},                                   # 3 苇泽
	{"wind": 0.40, "bell": 0.26, "wind_pitch": 0.74},                                   # 4 菌窟
	{"wind": 0.44, "bell": 0.48, "wind_pitch": 0.80},                                   # 5 晶洞
	{"wind": 0.56, "wind_pitch": 1.08},                                                 # 6 霜林
	{"wind": 0.82, "hearth": 0.26, "wind_pitch": 1.16},                                 # 7 雪岭
	{"wind": 0.46, "hearth": 0.72, "wind_pitch": 0.84},                                 # 8 岩谷
	{"wind": 0.52, "hearth": 0.86, "bell": 0.24, "wind_pitch": 0.82},                   # 9 古垒
]

var enabled := true
var active := false
const BATTLE_BEDS := {3: "marsh", 5: "crystal", 7: "snow"}
var _in_battle := false
var _region_idx := 0
var _players: Dictionary = {}
var _targets: Dictionary = {"wind": 0.0, "rain": 0.0, "bird": 0.0, "cricket": 0.0, "hearth": 0.0, "bell": 0.0}
var _levels: Dictionary = {"wind": 0.0, "rain": 0.0, "bird": 0.0, "cricket": 0.0, "hearth": 0.0, "bell": 0.0}
var _wind_pitch := 1.0
var _streams_ready := false


func _ready() -> void:
	AudioService.ensure_buses()
	var target_bus := AudioService.resolve_bus(AudioService.BUS_AMBIENT)
	for key: String in BATTLE_BEDS.values():
		_targets[key] = 0.0
		_levels[key] = 0.0
	for key: String in _targets.keys():
		var p := AudioStreamPlayer.new()
		p.name = "Exp" + key.capitalize() + "Bed"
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
		_apply_targets()


func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	if not active:
		for key: String in _targets.keys():
			_targets[key] = 0.0
		_sync_process()
	else:
		_apply_targets()


func set_region(region_idx: int, in_battle := false) -> void:
	var clamped := clampi(region_idx, 0, REGION_MIXES.size() - 1)
	if clamped == _region_idx and in_battle == _in_battle and active:
		return
	_region_idx = clamped
	_in_battle = in_battle
	if active:
		_apply_targets()


func _apply_targets() -> void:
	var mix: Dictionary = REGION_MIXES[_region_idx] if active and enabled else {}
	for key: String in _targets.keys():
		_targets[key] = float(mix.get(key, 0.0)) * (0.22 if _in_battle else 1.0)
	if _in_battle and active and enabled and BATTLE_BEDS.has(_region_idx):
		_targets[BATTLE_BEDS[_region_idx]] = 0.85
	_wind_pitch = float(mix.get("wind_pitch", 1.0))
	_sync_process()


func _can_play() -> bool:
	return enabled and DisplayServer.get_name() != "headless"


func _sync_process() -> void:
	if not _can_play():
		_stop_all()
		return
	var any_active := false
	for key: String in _targets.keys():
		if float(_targets[key]) > 0.005 or float(_levels[key]) > 0.005:
			any_active = true
			break
	set_process(any_active)


func _stop_all() -> void:
	for key: String in _players.keys():
		var p: AudioStreamPlayer = _players[key]
		if p.playing:
			p.stop()
		p.volume_db = -80.0
		_levels[key] = 0.0
	set_process(false)


func _ensure_streams() -> void:
	if _streams_ready:
		return
	_streams_ready = true
	_players["wind"].stream = _make_wind_loop()
	_players["rain"].stream = _make_rain_loop()
	_players["bird"].stream = _make_bird_loop()
	_players["cricket"].stream = _make_cricket_loop()
	_players["hearth"].stream = _make_hearth_loop()
	_players["bell"].stream = _make_bell_loop()


func _process(delta: float) -> void:
	if not _can_play():
		_stop_all()
		return
	var any_nonzero := false
	var step := minf(1.0, delta * 2.2)
	for key: String in _targets.keys():
		var target := float(_targets[key])
		var cur := float(_levels[key])
		cur = lerpf(cur, target, step)
		if absf(cur - target) < 0.004:
			cur = target
		_levels[key] = cur
		var p: AudioStreamPlayer = _players[key]
		if cur > 0.008:
			_ensure_streams()
			if p.stream == null:
				p.stream = _make_battle_bed(key)
			if not p.playing:
				p.play()
			if key == "wind":
				p.pitch_scale = lerpf(p.pitch_scale, _wind_pitch, step)
			p.volume_db = float(LAYER_PEAK_DB[key]) + linear_to_db(cur)
			any_nonzero = true
		else:
			if p.playing:
				p.stop()
			p.volume_db = -80.0
	if not any_nonzero:
		set_process(false)


func _pack_loop(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n := samples.size()
	var fade := mini(n / 12, int(MIX_RATE * 0.25))
	for i in fade:
		var t := float(i) / float(fade)
		samples[i] = samples[i] * t + samples[n - fade + i] * (1.0 - t)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in n:
		var v := clampi(int(roundf(clampf(samples[i], -0.96, 0.96) * 32767.0)), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav


func _make_wind_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * LOOP_SECONDS)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41021
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.91 + w * 0.09
		lp2 = lp2 * 0.96 + lp1 * 0.04
		var gust := 0.62 + 0.38 * sin(TAU * t / LOOP_SECONDS)
		out[i] = lp2 * 2.4 * gust
	return _pack_loop(out)


func _make_rain_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * LOOP_SECONDS)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77319
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.62 + w * 0.38
		hp = lp - hp * 0.45
		var drop := 0.45 * rng.randf() if rng.randf() > 0.996 else 0.0
		out[i] = (hp * 0.32 + drop) * 0.65
	return _pack_loop(out)


func _make_bird_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * LONG_LOOP_SECONDS)
	var out := PackedFloat32Array()
	out.resize(n)
	var calls := [
		{"t0": 0.65, "dur": 0.16, "f0": 2150.0, "f1": 2780.0},
		{"t0": 0.88, "dur": 0.14, "f0": 2640.0, "f1": 2250.0},
		{"t0": 3.40, "dur": 0.18, "f0": 1980.0, "f1": 2560.0},
		{"t0": 3.66, "dur": 0.12, "f0": 2480.0, "f1": 2920.0},
	]
	for call in calls:
		var s0 := int(float(call.t0) * MIX_RATE)
		var dur_n := int(float(call.dur) * MIX_RATE)
		var ph := 0.0
		for k in dur_n:
			var idx := s0 + k
			if idx >= n:
				break
			var u := float(k) / float(dur_n)
			var freq := lerpf(float(call.f0), float(call.f1), u)
			ph += TAU * freq / float(MIX_RATE)
			var env := sin(PI * u) * sin(PI * u)
			out[idx] += sin(ph) * env * 0.34
	return _pack_loop(out)


func _make_cricket_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * LOOP_SECONDS)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var burst := maxf(0.0, sin(TAU * t * 1.5))
		var trill := 0.5 + 0.5 * sin(TAU * t * 34.0)
		var env := pow(burst, 4.0) * trill
		out[i] = (sin(TAU * 3650.0 * t) * 0.55 + sin(TAU * 4120.0 * t) * 0.25) * env * 0.26
	return _pack_loop(out)


func _make_hearth_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * LOOP_SECONDS)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91823
	var lp := 0.0
	var crackle := 0.0
	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.94 + w * 0.06
		if rng.randf() > 0.9975:
			crackle = rng.randf_range(-0.9, 0.9)
		crackle *= 0.82
		out[i] = lp * 1.35 + crackle * 0.48
	return _pack_loop(out)


func _make_bell_loop() -> AudioStreamWAV:
	var n := int(MIX_RATE * LONG_LOOP_SECONDS)
	var out := PackedFloat32Array()
	out.resize(n)
	var start := int(0.8 * MIX_RATE)
	for k in range(n - start):
		var t := float(k) / float(MIX_RATE)
		var env := exp(-t * 1.15) * minf(1.0, t * 28.0)
		var s := sin(TAU * 224.0 * t) * 0.55 + sin(TAU * 448.0 * t) * 0.28 + sin(TAU * 676.0 * t) * 0.14
		out[start + k] = s * env * 0.36
	return _pack_loop(out)

func _make_battle_bed(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var samples := PackedFloat32Array()
	samples.resize(MIX_RATE * 8)
	var low := 0.0
	for i in samples.size():
		var t := float(i) / MIX_RATE
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.06)
		match kind:
			"marsh":
				var ripple := pow(maxf(0.0, sin(TAU * 0.68 * t)), 4)
				var reed := 0.5 + 0.35 * sin(TAU * 0.41 * t)
				samples[i] = (white - low) * 0.1 * reed + low * 0.5 * ripple
				samples[i] += sin(TAU * (610 * t + 0.3 * sin(TAU * 2.3 * t))) * ripple * 0.065
			"snow":
				var gust := 0.55 + 0.4 * sin(TAU * 0.32 * t)
				var scuff := pow(maxf(0.0, sin(TAU * 0.79 * t)), 12)
				samples[i] = low * 0.65 * gust + (white - low) * 0.14 * scuff
			"crystal":
				var strike := fmod(t, 2.71)
				var chime := sin(TAU * 1050 * strike) + 0.42 * sin(TAU * 1531 * strike)
				var echo := maxf(0.0, strike - 0.095)
				samples[i] = low * 0.07 + chime * minf(1.0, strike * 500) * exp(-strike * 26) * 0.16
				samples[i] += sin(TAU * 1050 * echo) * exp(-echo * 17) * minf(1.0, echo * 500) * 0.065
	return _pack_loop(samples)
