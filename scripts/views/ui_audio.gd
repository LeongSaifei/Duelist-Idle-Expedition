extends Node
## Subtle procedural Japanese Foley UI audio (hinoki wood knock, washi rustle, lacquer stamp, soft temple chime).
## Zero external audio assets; pre-synthesizes tiny 22.05kHz PCM buffers once and stays silent in headless runs.

const SAMPLE_RATE := 22050
const DEFAULT_COOLDOWN_MS := 22
const KIND_COOLDOWN_MS := {
	"ema_hover": 75,
	"focus_tick": 45,
	"paper": 35,
	"wood": 28,
	"blade_hit": 55,
	"arrow_hit": 55,
	"heavy_hit": 95,
	"fireball_boom": 130,
	"unit_down": 110,
	"wave_drum": 240,
}
const CLAIM_PITCHES := [1.0, 1.06, 1.122, 1.189, 1.26]
var enabled := true
var _is_headless := false
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cursor := 0
var _last_play_by_kind := {}
var _claim_streak := 0
var _last_claim_ms := -10000

func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	if _is_headless:
		return
	_streams["wood"] = _build_wood_tap()
	_streams["paper"] = _build_paper_rustle()
	_streams["seal"] = _build_seal_stamp()
	_streams["chime"] = _build_soft_chime()
	_streams["ema_hover"] = _build_ema_hover()
	_streams["ema_tap"] = _build_ema_tap()
	_streams["ema_blind_tap"] = _build_ema_blind_tap()
	_streams["focus_tick"] = _build_focus_tick()
	_streams["claim_celebrate"] = _build_claim_celebrate()
	_streams["claim_secret"] = _build_claim_secret()
	_streams["milestone_chime"] = _build_milestone_chime()
	_streams["locked_thud"] = _build_locked_thud()
	_streams["blade_hit"] = _build_blade_hit()
	_streams["heavy_hit"] = _build_heavy_hit()
	_streams["arrow_hit"] = _build_arrow_hit()
	_streams["fireball_boom"] = _build_fireball_boom()
	_streams["unit_down"] = _build_unit_down()
	_streams["wave_drum"] = _build_wave_drum()
	_streams["victory_stamp"] = _build_victory_stamp()
	_streams["defeat_drum"] = _build_defeat_drum()
	for i in 8:
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_players.append(player)

func set_enabled(value: bool) -> void:
	enabled = value

func play_preview() -> void:
	if _is_headless or _players.is_empty() or not _streams.has("chime"):
		return
	var player := _players[_cursor % _players.size()]
	_cursor += 1
	player.stream = _streams["chime"]
	player.volume_db = -10.0
	player.pitch_scale = 1.0
	player.play()

func play(kind: String, volume_db := -16.0) -> void:
	if _is_headless or not enabled or _players.is_empty() or not _streams.has(kind):
		return
	var now := Time.get_ticks_msec()
	var cooldown := int(KIND_COOLDOWN_MS.get(kind, DEFAULT_COOLDOWN_MS))
	var last := int(_last_play_by_kind.get(kind, -1000))
	if now - last < cooldown:
		return
	_last_play_by_kind[kind] = now
	var player := _players[_cursor % _players.size()]
	_cursor += 1
	player.stream = _streams[kind]
	player.volume_db = volume_db
	if kind in ["claim_celebrate", "claim_secret"]:
		_claim_streak = mini(CLAIM_PITCHES.size() - 1, _claim_streak + 1) if (now - _last_claim_ms <= 2400) else 0
		_last_claim_ms = now
		player.pitch_scale = float(CLAIM_PITCHES[_claim_streak])
	elif kind == "milestone_chime":
		player.pitch_scale = 1.0
	else:
		player.pitch_scale = randf_range(0.96, 1.04)
	player.play()

static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(roundi(samples[i] * 32767.0), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav

## Warm hollow hinoki wood tap (48ms).
static func _build_wood_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.048)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 95.0) * minf(1.0, t * 700.0)
		var tone := sin(TAU * 340.0 * t) * 0.55 + sin(TAU * 710.0 * t) * 0.30 + sin(TAU * 1280.0 * t) * 0.15
		buf[i] = tone * env * 0.48
	return _make_wav(buf)

## Whisper-soft handmade washi paper brush (68ms).
static func _build_paper_rustle() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.068)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 1337
	for i in count:
		var u := float(i) / float(count)
		var env := sin(PI * u) * exp(-u * 1.4)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.72 + white * 0.28
		var bp := lp - hp_prev * 0.85
		hp_prev = lp
		buf[i] = clampf(bp * env * 0.42, -1.0, 1.0)
	return _make_wav(buf)

## Weighted vermilion hanko stamp thud (62ms).
static func _build_seal_stamp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.062)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 68.0) * minf(1.0, t * 900.0)
		var freq := lerpf(210.0, 118.0, minf(1.0, t * 24.0))
		var body := sin(TAU * freq * t) * 0.72 + sin(TAU * 460.0 * t) * exp(-t * 140.0) * 0.28
		buf[i] = body * env * 0.54
	return _make_wav(buf)

## Gentle warm shrine bell overtone for milestone & reward claims (190ms).
static func _build_soft_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.190)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 18.0) * minf(1.0, t * 320.0)
		var bell := sin(TAU * 660.0 * t) * 0.52 + sin(TAU * 1324.0 * t) * exp(-t * 26.0) * 0.30 + sin(TAU * 1988.0 * t) * exp(-t * 36.0) * 0.18
		buf[i] = bell * env * 0.36
	return _make_wav(buf)

## Whisper-soft cypress brush when pointer rests on an Ema plaque (30ms).
static func _build_ema_hover() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.030)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 145.0) * minf(1.0, t * 900.0)
		var wood := sin(TAU * 485.0 * t) * 0.65 + sin(TAU * 970.0 * t) * 0.25
		buf[i] = wood * env * 0.28
	return _make_wav(buf)

## Crisp dry hinoki plaque tap for non-claimable card taps & category switches (42ms).
static func _build_ema_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.042)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 105.0) * minf(1.0, t * 850.0)
		var tone := sin(TAU * 395.0 * t) * 0.58 + sin(TAU * 840.0 * t) * 0.28 + sin(TAU * 1560.0 * t) * 0.14
		buf[i] = tone * env * 0.44
	return _make_wav(buf)

## Deeper hollow cedar tap when gently knocking an undiscovered blind secret plaque (44ms).
static func _build_ema_blind_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.044)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 88.0) * minf(1.0, t * 720.0)
		var tone := sin(TAU * 232.0 * t) * 0.64 + sin(TAU * 485.0 * t) * 0.24 + sin(TAU * 710.0 * t) * 0.12
		buf[i] = tone * env * 0.40
	return _make_wav(buf)

## Ceremonial shrine claim: crisp hanko wood stamp + rising D5->A5 kagura bell chime (400ms).
static func _build_claim_celebrate() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.400)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		# Crisp hanko stamp thud at 0ms
		var stamp_env := exp(-t * 78.0) * minf(1.0, t * 950.0)
		var stamp_f := lerpf(215.0, 110.0, minf(1.0, t * 26.0))
		var stamp := sin(TAU * stamp_f * t) * 0.42 * stamp_env
		# First shrine bell (D5 = 587.33Hz) at 14ms
		var t1 := maxf(0.0, t - 0.014)
		var b1 := 0.0
		if t >= 0.014:
			var e1 := exp(-t1 * 13.0) * minf(1.0, t1 * 380.0)
			b1 = (sin(TAU * 587.33 * t1) * 0.56 + sin(TAU * 1174.66 * t1) * exp(-t1 * 20.0) * 0.30 + sin(TAU * 1762.0 * t1) * exp(-t1 * 32.0) * 0.14) * e1 * 0.34
		# Second answering bell (A5 = 880.0Hz) at 74ms
		var t2 := maxf(0.0, t - 0.074)
		var b2 := 0.0
		if t >= 0.074:
			var e2 := exp(-t2 * 10.5) * minf(1.0, t2 * 380.0)
			b2 = (sin(TAU * 880.0 * t2) * 0.58 + sin(TAU * 1760.0 * t2) * exp(-t2 * 18.0) * 0.28 + sin(TAU * 2640.0 * t2) * exp(-t2 * 30.0) * 0.14) * e2 * 0.36
		buf[i] = clampf(stamp + b1 + b2, -1.0, 1.0)
	return _make_wav(buf)

## Warm resonant temple chord for secret unsealing & mithril achievement claims (460ms).
static func _build_claim_secret() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.460)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var stamp_env := exp(-t * 72.0) * minf(1.0, t * 900.0)
		var stamp := sin(TAU * lerpf(185.0, 96.0, minf(1.0, t * 22.0)) * t) * 0.40 * stamp_env
		var t1 := maxf(0.0, t - 0.016)
		var b1 := 0.0
		if t >= 0.016:
			var e1 := exp(-t1 * 11.0) * minf(1.0, t1 * 340.0)
			b1 = (sin(TAU * 440.0 * t1) * 0.48 + sin(TAU * 659.25 * t1) * 0.32 + sin(TAU * 1318.5 * t1) * exp(-t1 * 22.0) * 0.20) * e1 * 0.34
		var t2 := maxf(0.0, t - 0.088)
		var b2 := 0.0
		if t >= 0.088:
			var e2 := exp(-t2 * 9.0) * minf(1.0, t2 * 360.0)
			b2 = (sin(TAU * 987.77 * t2) * 0.55 + sin(TAU * 1975.5 * t2) * exp(-t2 * 18.0) * 0.30) * e2 * 0.32
		buf[i] = clampf(stamp + b1 + b2, -1.0, 1.0)
	return _make_wav(buf)

## Muted low wooden knock for blocked/disabled interactions (48ms).
static func _build_locked_thud() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.048)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 92.0) * minf(1.0, t * 700.0)
		var thud := sin(TAU * lerpf(150.0, 98.0, minf(1.0, t * 30.0)) * t) * 0.78 + sin(TAU * 280.0 * t) * 0.22
		buf[i] = thud * env * 0.42
	return _make_wav(buf)

## Light crisp wooden step tick for 2D keyboard grid roaming (26ms).
static func _build_focus_tick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.026)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 165.0) * minf(1.0, t * 950.0)
		var tick := sin(TAU * 520.0 * t) * 0.62 + sin(TAU * 1080.0 * t) * 0.26
		buf[i] = tick * env * 0.30
	return _make_wav(buf)

## Deep warm temple chime triad for completing all public achievements (520ms).
static func _build_milestone_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.520)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env1 := exp(-t * 7.5) * minf(1.0, t * 300.0)
		var b1 := (sin(TAU * 440.0 * t) * 0.42 + sin(TAU * 880.0 * t) * 0.24) * env1
		var t2 := maxf(0.0, t - 0.065)
		var b2 := 0.0
		if t >= 0.065:
			var env2 := exp(-t2 * 7.0) * minf(1.0, t2 * 300.0)
			b2 = (sin(TAU * 659.25 * t2) * 0.42 + sin(TAU * 1318.5 * t2) * 0.22) * env2
		var t3 := maxf(0.0, t - 0.145)
		var b3 := 0.0
		if t >= 0.145:
			var env3 := exp(-t3 * 6.5) * minf(1.0, t3 * 300.0)
			b3 = (sin(TAU * 880.0 * t3) * 0.44 + sin(TAU * 1760.0 * t3) * 0.20) * env3
		buf[i] = clampf((b1 + b2 + b3) * 0.34, -1.0, 1.0)
	return _make_wav(buf)


## Crisp cold-steel melee impact: short metallic ping + wooden hilt punch (58ms).
static func _build_blade_hit() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.058)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4099
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var punch := sin(TAU * lerpf(240.0, 105.0, minf(1.0, t * 38.0)) * t) * exp(-t * 88.0) * 0.55
		var steel := (sin(TAU * 1860.0 * t) * 0.45 + sin(TAU * 2790.0 * t) * 0.30 + noise * 0.25) * exp(-t * 95.0) * 0.34
		buf[i] = clampf((punch + steel) * minf(1.0, t * 1400.0), -1.0, 1.0)
	return _make_wav(buf)


## Heavy / Boss / Crit impact: deep taiko body + bright katana ring (105ms).
static func _build_heavy_hit() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.105)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7919
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var drum := sin(TAU * lerpf(165.0, 62.0, minf(1.0, t * 22.0)) * t) * exp(-t * 36.0) * 0.72
		var clang := (sin(TAU * 1320.0 * t) * 0.42 + sin(TAU * 2180.0 * t) * 0.28 + noise * 0.22) * exp(-t * 58.0) * 0.34
		buf[i] = clampf((drum + clang) * minf(1.0, t * 1200.0), -1.0, 1.0)
	return _make_wav(buf)


## Dry arrow strike: taut wooden shaft thwack (40ms).
static func _build_arrow_hit() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.040)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 2029
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var thwack := sin(TAU * lerpf(580.0, 220.0, minf(1.0, t * 48.0)) * t) * exp(-t * 115.0) * 0.50
		var crisp := noise * exp(-t * 140.0) * 0.28
		buf[i] = clampf((thwack + crisp) * minf(1.0, t * 1600.0), -1.0, 1.0)
	return _make_wav(buf)


## Warm ember fireball detonation: low bass bloom + filtered fire crackle (170ms).
static func _build_fireball_boom() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.170)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 9137
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.86 + white * 0.14
		var bass := sin(TAU * lerpf(130.0, 48.0, minf(1.0, t * 14.0)) * t) * exp(-t * 22.0) * 0.62
		var roar := lp * exp(-t * 16.0) * 0.65
		buf[i] = clampf((bass + roar) * minf(1.0, t * 650.0), -1.0, 1.0)
	return _make_wav(buf)


## Unit defeated: crisp Japanese hyoshigi wooden clapper knock + soft fall thud (115ms).
static func _build_unit_down() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.115)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var clack := (sin(TAU * 780.0 * t) * 0.45 + sin(TAU * 1560.0 * t) * 0.25) * exp(-t * 62.0)
		var thud := sin(TAU * lerpf(175.0, 88.0, minf(1.0, t * 24.0)) * t) * exp(-t * 36.0) * 0.46
		buf[i] = clampf((clack + thud) * minf(1.0, t * 1100.0) * 0.68, -1.0, 1.0)
	return _make_wav(buf)


## Campaign taiko drum beat for wave start (220ms).
static func _build_wave_drum() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.220)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 14.5) * minf(1.0, t * 800.0)
		var skin := sin(TAU * lerpf(135.0, 74.0, minf(1.0, t * 18.0)) * t) * 0.72
		var rim := sin(TAU * 310.0 * t) * exp(-t * 58.0) * 0.24
		buf[i] = clampf((skin + rim) * env * 0.68, -1.0, 1.0)
	return _make_wav(buf)


## Victory hanko chop slam + warm celebratory kagura chime (360ms).
static func _build_victory_stamp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.360)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var thud := sin(TAU * lerpf(190.0, 88.0, minf(1.0, t * 24.0)) * t) * exp(-t * 54.0) * 0.62 * minf(1.0, t * 1000.0)
		var chime := 0.0
		if t >= 0.024:
			var tc := t - 0.024
			var ce := exp(-tc * 10.5) * minf(1.0, tc * 380.0)
			chime = (sin(TAU * 587.33 * tc) * 0.45 + sin(TAU * 880.0 * tc) * 0.35 + sin(TAU * 1174.66 * tc) * 0.20) * ce * 0.36
		buf[i] = clampf(thud + chime, -1.0, 1.0)
	return _make_wav(buf)


## Solemn muted low taiko beat for defeat report (280ms).
static func _build_defeat_drum() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.280)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 11.0) * minf(1.0, t * 500.0)
		var low := sin(TAU * lerpf(110.0, 58.0, minf(1.0, t * 10.0)) * t) * 0.65 + sin(TAU * 165.0 * t) * 0.18
		buf[i] = clampf(low * env * 0.58, -1.0, 1.0)
	return _make_wav(buf)
