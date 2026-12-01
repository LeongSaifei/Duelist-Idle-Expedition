extends RefCounted
## Battle SFX cue classification, priority mix admission, stereo panning, and procedural war-drum/stamp synthesis.

const Foley := preload("res://scripts/views/shared/procedural_foley.gd")
const SAMPLE_RATE := 22050
const BATTLE_REPORT_CUES := ["timeout_warning", "mutual_stamp", "timeout_drum", "wipe_drum", "battle_start", "battle_pause", "battle_resume", "taiko_war_drum", "blade_unsheathe", "gong_retreat"]
const SPECIAL_IMPACTS := ["bolt_impact", "ice_impact", "ember_impact"]
const LIGHT_IMPACTS := ["blade_hit", "arrow_hit", "armor_hit"]
const HEAVY_IMPACTS := ["heavy_hit", "boss_impact"]
const CRITICAL_CUES := ["battle_start", "boss_windup", "ally_down", "boss_down", "timeout_warning", "wave_drum"]
const SETTLEMENT_CUES := ["victory_stamp", "mutual_stamp", "timeout_drum", "wipe_drum", "defeat_drum"]
const EXTRA_EXPEDITION_BATTLE_CUES := [
	"ground_puff", "boss_impact", "blade_sweep", "bow_release", "flame_cast",
	"armor_hit", "boss_windup", "ally_down", "boss_down", "blade_hit", "arrow_hit",
	"heavy_hit", "fireball_boom", "unit_down", "wave_drum", "victory_stamp", "defeat_drum",
]
const CUE_WINDOW_MS := 240
const BATTLE_CUE_LIMIT := 5
const BACKGROUND_CUE_LIMIT := 2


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
	return null


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	return Foley.make_wav(samples)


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


## Cache two subtle stereo positions on each source sample so eviction follows the mono sample.
static func side_sample(source: AudioStreamWAV, side: int) -> AudioStreamWAV:
	if source.stereo or source.format != AudioStreamWAV.FORMAT_16_BITS:
		return source
	var key := &"pan_left" if side < 0 else &"pan_right"
	if source.has_meta(key):
		return source.get_meta(key)
	var mono := source.data
	var stereo := PackedByteArray()
	stereo.resize(mono.size() * 2)
	var left_gain := 1.0 if side < 0 else 0.64
	var right_gain := 0.64 if side < 0 else 1.0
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
