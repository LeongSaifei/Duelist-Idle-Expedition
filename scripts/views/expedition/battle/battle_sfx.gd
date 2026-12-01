extends RefCounted
## Battle SFX cue classification, priority mix admission, stereo panning, and procedural war-drum/stamp synthesis.

const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const SAMPLE_RATE := 22050
const BATTLE_REPORT_CUES := ["timeout_warning", "mutual_stamp", "timeout_drum", "wipe_drum", "battle_start", "battle_pause", "battle_resume", "taiko_war_drum", "blade_unsheathe", "gong_retreat"]
const SPECIAL_IMPACTS := ["bolt_impact", "ice_impact", "ember_impact", "parry_clang", "guard_block", "shell_deflect"]
const LIGHT_IMPACTS := ["blade_hit", "arrow_hit", "armor_hit"]
const HEAVY_IMPACTS := ["heavy_hit", "boss_impact", "heavy_sub"]
const CRITICAL_CUES := ["battle_start", "boss_windup", "danger_glint", "finisher_zing", "ally_down", "boss_down", "timeout_warning", "wave_drum"]
const SETTLEMENT_CUES := ["victory_stamp", "mutual_stamp", "timeout_drum", "wipe_drum", "defeat_drum"]
const EXTRA_EXPEDITION_BATTLE_CUES := [
	"ground_puff", "boss_impact", "blade_sweep", "bow_release", "flame_cast",
	"armor_hit", "boss_windup", "danger_glint", "finisher_zing", "dissolve_ash",
	"ally_down", "boss_down", "blade_hit", "arrow_hit",
	"heavy_hit", "heavy_sub", "fireball_boom", "unit_down", "wave_drum", "victory_stamp", "defeat_drum",
]
const CUE_WINDOW_MS := 240
const BATTLE_CUE_LIMIT := 5
const BACKGROUND_CUE_LIMIT := 2
const DUCK_WINDOW_MS := 180
const DUCK_DB := -3.5


static func is_battle_cue(kind: String) -> bool:
	return (
		kind in BATTLE_REPORT_CUES
		or kind in SPECIAL_IMPACTS
		or kind.begins_with("step_")
		or kind.begins_with("actor:")
		or kind in EXTRA_EXPEDITION_BATTLE_CUES
	)


static func priority(kind: String) -> int:
	if kind in SETTLEMENT_CUES:
		return 4
	if kind in CRITICAL_CUES:
		return 3
	if kind in SPECIAL_IMPACTS or kind in HEAVY_IMPACTS or kind == "fireball_boom" \
			or (kind.begins_with("actor:") and kind.get_slice(":", 2).begins_with("impact_")):
		return 2
	if kind in LIGHT_IMPACTS or (kind.begins_with("actor:") and not is_ordinary_release(kind)):
		return 1
	return 0


static func is_ordinary_release(kind: String) -> bool:
	return kind in ["blade_sweep", "bow_release", "flame_cast"] \
		or (kind.begins_with("actor:") and kind.get_slice(":", 2) in ["attack", "attack1"])


static func expire_cues(times: Array[int], before: int) -> void:
	while not times.is_empty() and times.front() <= before:
		times.pop_front()


static func observe_impact(recent_impacts: Array[int], kind: String, now: int) -> int:
	var custom_impact := kind.begins_with("actor:") and kind.get_slice(":", 2).begins_with("impact_")
	if not custom_impact and kind not in LIGHT_IMPACTS and kind not in HEAVY_IMPACTS and kind not in SPECIAL_IMPACTS and kind != "fireball_boom":
		return 0
	expire_cues(recent_impacts, now - 340)
	if recent_impacts.size() < 4:
		recent_impacts.append(now)
	else:
		recent_impacts.pop_front()
		recent_impacts.append(now)
	return now + 850 if recent_impacts.size() >= 4 else 0


static func can_admit(battle_window: Array[int], background_window: Array[int], rank: int, now: int) -> bool:
	if rank >= 3:
		return true
	expire_cues(battle_window, now - CUE_WINDOW_MS)
	expire_cues(background_window, now - CUE_WINDOW_MS)
	return battle_window.size() < BATTLE_CUE_LIMIT and (rank >= 2 or background_window.size() < BACKGROUND_CUE_LIMIT)


static func record_admission(battle_window: Array[int], background_window: Array[int], rank: int, now: int) -> void:
	if rank < 3:
		battle_window.append(now)
	if rank < 2:
		background_window.append(now)


static func build_cue(kind: String) -> AudioStreamWAV:
	match kind:
		"wave_drum": return _build_wave_drum()
		"victory_stamp": return _build_victory_stamp()
		"defeat_drum": return _build_defeat_drum()
		"parry_clang": return _build_parry_clang()
		"guard_block": return _build_guard_block()
		"shell_deflect": return _build_shell_deflect()
		"heavy_sub": return _build_heavy_sub()
		"finisher_zing": return _build_finisher_zing()
		"danger_glint": return _build_danger_glint()
		"dissolve_ash": return _build_dissolve_ash()
	return null


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	return Foley.make_wav(samples)


static func _smooth_edges(samples: PackedFloat32Array) -> PackedFloat32Array:
	var n := samples.size()
	var fade := mini(44, n / 4)
	for i in fade:
		var k := float(i) / float(maxi(1, fade))
		samples[i] *= k
		samples[n - 1 - i] *= k
	return samples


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


## De-click micro fade-in/out (2ms) so procedural PCM streams never pop on playback edges.


## Crisp steel-on-steel parry deflect clang with bright Japanese blade overtones (195ms).
static func _build_parry_clang() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.195))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4129
	Foley.add_filtered_noise(mix, 0, 0.036, "hp", 3600.0, 1650.0, 1.4, 0.001, 110.0, 0.56, rng, 0.06)
	Foley.add_sub_thump(mix, 0, 0.065, 290.0, 125.0, 0.34, 48.0)
	Foley.add_modal_bank(mix, roundi(0.002 * Foley.RATE), 0.19, 1240.0, [1.0, 1.82, 2.94, 4.38], [0.54, 0.34, 0.22, 0.12], [18.0, 28.0, 44.0, 72.0], 0.58, -0.04)
	return _make_wav(_smooth_edges(mix))


## Solid iron-bound shield block thud with damped steel rim ring (170ms).
static func _build_guard_block() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.170))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4231
	Foley.add_sub_thump(mix, 0, 0.11, 185.0, 64.0, 0.68, 30.0)
	Foley.add_filtered_noise(mix, 0, 0.045, "bp", 2200.0, 820.0, 1.3, 0.001, 88.0, 0.50, rng, 0.04)
	Foley.add_modal_bank(mix, roundi(0.003 * Foley.RATE), 0.16, 690.0, [1.0, 1.56, 2.42, 3.68], [0.50, 0.30, 0.18, 0.10], [24.0, 38.0, 62.0, 96.0], 0.52, 0.04)
	return _make_wav(_smooth_edges(mix))


## Hard chitin / kinetic ward shield resonant bounce deflect (165ms).
static func _build_shell_deflect() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.165))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4337
	Foley.add_filtered_noise(mix, 0, 0.040, "hp", 3000.0, 1300.0, 1.5, 0.001, 95.0, 0.46, rng, 0.08)
	Foley.add_modal_bank(mix, 0, 0.15, 980.0, [1.0, 2.18, 3.65], [0.52, 0.28, 0.14], [22.0, 40.0, 70.0], 0.54, -0.18)
	Foley.add_sub_thump(mix, 0, 0.085, 225.0, 92.0, 0.44, 38.0)
	return _make_wav(_smooth_edges(mix))


## Clean low-end impact foundation layered under heavy/elemental strikes (155ms).
static func _build_heavy_sub() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.155))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4441
	Foley.add_sub_thump(mix, 0, 0.15, 142.0, 44.0, 0.72, 16.0)
	Foley.add_filtered_noise(mix, 0, 0.055, "lp", 480.0, 160.0, 0.9, 0.002, 34.0, 0.36, rng)
	return _make_wav(_smooth_edges(mix))


## Crisp high-register Japanese katana finisher ring aligned to 1-frame kill-slash gleam (240ms).
static func _build_finisher_zing() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.240))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4519
	Foley.add_filtered_noise(mix, 0, 0.048, "hp", 4200.0, 2200.0, 1.5, 0.001, 78.0, 0.44, rng, 0.04)
	Foley.add_modal_bank(mix, roundi(0.002 * Foley.RATE), 0.23, 1840.0, [1.0, 1.46, 2.24, 3.18], [0.46, 0.34, 0.22, 0.12], [11.5, 16.0, 24.0, 38.0], 0.56, 0.03)
	Foley.add_sub_thump(mix, 0, 0.095, 165.0, 56.0, 0.36, 26.0)
	return _make_wav(_smooth_edges(mix))


## Sharp gold-steel boss windup telegraph chime (145ms).
static func _build_danger_glint() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.145))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4621
	Foley.add_filtered_noise(mix, 0, 0.030, "bp", 2400.0, 4400.0, 1.8, 0.002, 90.0, 0.34, rng)
	Foley.add_modal_bank(mix, roundi(0.004 * Foley.RATE), 0.138, 1760.0, [1.0, 1.67, 2.52], [0.48, 0.30, 0.16], [19.0, 28.0, 44.0], 0.50, -0.10)
	return _make_wav(_smooth_edges(mix))


## Soft drifting ink-ash dissolve breeze with faint ember crackle for fallen bosses (260ms).
static func _build_dissolve_ash() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.260))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4729
	Foley.add_filtered_noise(mix, 0, 0.25, "bp", 920.0, 320.0, 0.85, 0.018, 11.5, 0.42, rng, 0.16)
	Foley.add_filtered_noise(mix, roundi(0.015 * Foley.RATE), 0.18, "hp", 2800.0, 1600.0, 1.2, 0.010, 18.0, 0.22, rng, 0.24)
	return _make_wav(_smooth_edges(mix))


## Cache 5-step smooth stereo pan positions (-2, -1, 0, +1, +2) on each source sample.
static func side_sample(source: AudioStreamWAV, side: int) -> AudioStreamWAV:
	var clamped := clampi(side, -2, 2)
	if clamped == 0 or source.stereo or source.format != AudioStreamWAV.FORMAT_16_BITS:
		return source
	var key := &"pan_l2" if clamped == -2 else (&"pan_l1" if clamped == -1 else (&"pan_r1" if clamped == 1 else &"pan_r2"))
	if source.has_meta(key):
		return source.get_meta(key)
	var mono := source.data
	var stereo := PackedByteArray()
	stereo.resize(mono.size() * 2)
	var left_gain := 1.0
	var right_gain := 1.0
	match clamped:
		-2:
			left_gain = 1.0
			right_gain = 0.46
		-1:
			left_gain = 1.0
			right_gain = 0.72
		1:
			left_gain = 0.72
			right_gain = 1.0
		2:
			left_gain = 0.46
			right_gain = 1.0
	for i in range(0, mono.size(), 2):
		var sample := mono.decode_s16(i)
		stereo.encode_s16(i * 2, roundi(sample * left_gain))
		stereo.encode_s16(i * 2 + 2, roundi(sample * right_gain))
	var stream := AudioStreamWAV.new()
	stream.format = source.format
	stream.mix_rate = source.mix_rate
	stream.stereo = true
	stream.data = stereo
	source.set_meta(key, stream)
	return stream
