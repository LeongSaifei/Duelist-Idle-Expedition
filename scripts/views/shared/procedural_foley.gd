extends RefCounted
## Pure-GDScript physical foley & combat DSP synthesizer (zero external audio files).
## Uses biquad LP/BP/HP filtering, multi-mode physical resonators, sub-bass punch,
## swept air/flame/water noise shaping, DC blocking, and soft analog limiting.

const RATE := 22050
const INV_RATE := 1.0 / 22050.0


static func make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n := samples.size()
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	# Gentle DC blocker + soft analog saturation for warm, click-free headroom.
	var prev_x := 0.0
	var prev_y := 0.0
	var peak := 0.0
	var shaped := PackedFloat32Array()
	shaped.resize(n)
	for i in n:
		var x := samples[i]
		var y := x - prev_x + 0.994 * prev_y
		prev_x = x
		prev_y = y
		# Soft tanh-like warmth
		var s := tanh(y * 1.18) * 0.92
		shaped[i] = s
		var a := absf(s)
		if a > peak:
			peak = a
	var norm := 0.88 / peak if peak > 0.88 else 1.0
	for i in n:
		var fade_out := minf(1.0, float(n - 1 - i) / 48.0)
		var v := clampi(roundi(shaped[i] * norm * fade_out * 32767.0), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = pcm
	return wav


## Compute Direct Form II Transposed biquad coefficients [b0, b1, b2, a1, a2].
static func biquad_coeffs(mode: String, fc: float, q: float) -> PackedFloat32Array:
	var freq := clampf(fc, 28.0, RATE * 0.46)
	var w0 := TAU * freq * INV_RATE
	var cw := cos(w0)
	var sw := sin(w0)
	var alpha := sw / (2.0 * maxf(0.35, q))
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cw
	var a2 := 1.0 - alpha
	match mode:
		"lp":
			b0 = (1.0 - cw) * 0.5
			b1 = 1.0 - cw
			b2 = b0
		"hp":
			b0 = (1.0 + cw) * 0.5
			b1 = -(1.0 + cw)
			b2 = b0
		_:  # "bp" (constant skirt/peak gain normalized)
			b0 = sw * 0.5
			b1 = 0.0
			b2 = -b0
	var inv_a0 := 1.0 / a0
	return PackedFloat32Array([b0 * inv_a0, b1 * inv_a0, b2 * inv_a0, a1 * inv_a0, a2 * inv_a0])


static func add_sub_thump(mix: PackedFloat32Array, onset: int, dur: float, f_start: float, f_end: float, gain: float, decay := 16.0) -> void:
	var count := maxi(32, roundi(dur * RATE))
	if mix.size() < onset + count:
		mix.resize(onset + count)
	var phase := 0.0
	for i in count:
		var t := float(i) * INV_RATE
		var freq := f_end + (f_start - f_end) * exp(-28.0 * t)
		phase += TAU * freq * INV_RATE
		var env := minf(1.0, t / 0.0025) * exp(-decay * t) * minf(1.0, float(count - 1 - i) / 48.0)
		mix[onset + i] += gain * env * (0.84 * sin(phase) + 0.16 * sin(phase * 2.0) * exp(-18.0 * t))


static func add_modal_bank(
	mix: PackedFloat32Array, onset: int, dur: float, base_hz: float,
	ratios: Array, weights: Array, decays: Array, gain: float,
	pitch_drop := 0.0, fm_hz := 0.0, fm_depth := 0.0, attack_s := 0.002
) -> void:
	var count := maxi(32, roundi(dur * RATE))
	if mix.size() < onset + count:
		mix.resize(onset + count)
	var n_modes := mini(ratios.size(), mini(weights.size(), decays.size()))
	var inv_atk := 1.0 / maxf(0.0008, attack_s)
	var phases := PackedFloat32Array()
	phases.resize(n_modes)
	for i in count:
		var t := float(i) * INV_RATE
		var glide := 1.0 + pitch_drop * exp(-24.0 * t)
		var mod := sin(TAU * fm_hz * t) * fm_depth if fm_hz > 0.0 else 0.0
		var sum := 0.0
		for m in n_modes:
			var f := clampf(base_hz * float(ratios[m]) * glide, 24.0, RATE * 0.45)
			phases[m] += TAU * f * INV_RATE
			sum += float(weights[m]) * sin(phases[m] + mod) * exp(-float(decays[m]) * t)
		var env := minf(1.0, t * inv_atk) * minf(1.0, float(count - 1 - i) / 48.0)
		mix[onset + i] += gain * env * sum


static func add_filtered_noise(
	mix: PackedFloat32Array, onset: int, dur: float, mode: String,
	fc_start: float, fc_end: float, q: float, attack_s: float, decay_rate: float,
	gain: float, rng: RandomNumberGenerator, crackle := 0.0
) -> void:
	var count := maxi(32, roundi(dur * RATE))
	if mix.size() < onset + count:
		mix.resize(onset + count)
	var z1 := 0.0
	var z2 := 0.0
	var inv_atk := 1.0 / maxf(0.0008, attack_s)
	var coeffs := biquad_coeffs(mode, fc_start, q)
	var sweep := absf(fc_end - fc_start) > 15.0
	for i in count:
		var t := float(i) * INV_RATE
		if sweep and (i & 31) == 0:
			var frac := float(i) / float(count)
			var fc := lerpf(fc_start, fc_end, smoothstep(0.0, 1.0, frac))
			coeffs = biquad_coeffs(mode, fc, q)
		var x := rng.randf_range(-1.0, 1.0)
		if crackle > 0.0 and rng.randf() < crackle:
			x = (1.0 if rng.randf() > 0.5 else -1.0) * rng.randf_range(1.6, 2.8)
		var y := coeffs[0] * x + z1
		z1 = coeffs[1] * x - coeffs[3] * y + z2
		z2 = coeffs[2] * x - coeffs[4] * y
		var env := minf(1.0, t * inv_atk) * exp(-decay_rate * t) * minf(1.0, float(count - 1 - i) / 48.0)
		mix[onset + i] += gain * env * y


## Each seed changes both the excitation and the resonator, including at equal playback pitch.
static func material(kind: String, variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 827 + variant * 137 + kind.hash()
	var tuning := 0.94 + variant * 0.055
	var mix := PackedFloat32Array()
	match kind:
		"wood":
			add_modal_bank(mix, 0, 0.11, 315.0 * tuning, [1.0, 2.38, 4.16], [0.58, 0.28, 0.14], [48.0, 95.0, 165.0], 0.62, 0.08)
			add_filtered_noise(mix, 0, 0.032, "bp", 1650.0 * tuning, 920.0, 1.8, 0.001, 140.0, 0.42, rng)
		"paper":
			add_filtered_noise(mix, 0, 0.055, "hp", 2400.0 * tuning, 3100.0, 0.8, 0.012, 34.0, 0.24, rng)
			add_filtered_noise(mix, roundi(0.038 * RATE), 0.155, "bp", 920.0 * tuning, 640.0, 1.1, 0.025, 19.0, 0.46, rng)
		"water":
			add_modal_bank(mix, 0, 0.14, 720.0 * tuning, [1.0, 2.02], [0.65, 0.22], [28.0, 56.0], 0.48, -0.42, 0.0, 0.0, 0.003)
			add_modal_bank(mix, roundi(0.016 * RATE), 0.36, 465.0 * tuning, [1.0, 2.52, 4.05], [0.46, 0.20, 0.09], [11.0, 22.0, 38.0], 0.32)
			add_filtered_noise(mix, 0, 0.085, "bp", 1800.0, 950.0, 1.9, 0.004, 42.0, 0.26, rng)
		"blade_hit":
			# Crisp katana/blade strike: sharp steel shear + grounded body thump + damped metallic ring
			add_sub_thump(mix, 0, 0.095, 210.0 * tuning, 78.0, 0.56, 36.0)
			add_filtered_noise(mix, 0, 0.055, "hp", 2600.0 * tuning, 1400.0, 1.1, 0.001, 88.0, 0.62, rng)
			add_modal_bank(mix, roundi(0.004 * RATE), 0.19, 1380.0 * tuning, [1.0, 1.62, 2.74, 4.12], [0.42, 0.26, 0.20, 0.12], [26.0, 38.0, 55.0, 82.0], 0.44, -0.05)
		"arrow_hit":
			# Tactile Japanese arrow thunk: sharp 2ms point impact + tight wood/body thud + fletch rattle
			add_sub_thump(mix, 0, 0.085, 240.0 * tuning, 102.0, 0.64, 44.0)
			add_modal_bank(mix, 0, 0.095, 560.0 * tuning, [1.0, 2.18, 3.65], [0.48, 0.26, 0.12], [58.0, 105.0, 165.0], 0.46, 0.12)
			add_filtered_noise(mix, 0, 0.042, "bp", 2800.0 * tuning, 1200.0, 1.5, 0.001, 125.0, 0.48, rng)
	return make_wav(mix)


## Each contact has two resonances (Hz), a decay rate, a noise mix and a noise filter.
const SURFACES := {
	"bowstring": [297, 898, 36, 0.12, 0.56],
	"air": [1050, 2300, 31, 0.93, 0.75],
	"flame": [258, 511, 19, 0.58, 0.29],
	"drum": [91, 220, 13, 0.16, 0.30],
	"bronze": [354, 915, 14, 0.14, 0.54],
	"coin": [1430, 2387, 21, 0.09, 0.72],
	"iron": [768, 1970, 26, 0.18, 0.55],
	"stone": [465, 1055, 51, 0.24, 0.36],
	"ceramic": [967, 2093, 28, 0.08, 0.5],
	"wheel": [192, 510, 40, 0.36, 0.32],
	"cloth": [128, 394, 26, 0.96, 0.52],
	"grain": [550, 1080, 43, 0.87, 0.70],
	"bell": [990, 2642, 12, 0.05, 0.64],
	"body": [87, 185, 24, 0.21, 0.22],
	"ember": [160, 480, 36, 0.90, 0.35],
}
const AMBIENT_CONTACTS := [
	"room_creak", "tea_cup", "room_bellows", "wind_chime", "distant_bell",
	"distant_firework", "weather_rain", "weather_wind",
	"festival_taiko_far", "festival_kagura_bell", "festival_sleigh_bell",
	"festival_night_owl", "festival_lantern_whoosh", "festival_market_chime",
	"festival_star_chime", "festival_firework_crackle", "festival_new_year_bell",
]
## Successive contacts in seconds, with independent strength and tuning.
const CONTACTS := {
	"ground_puff": [[0, "grain", 0.37, 0.79], [0.037, "ember", 0.23, 0.71]],
	"room_creak": [[0, "cloth", 0.38, 0.74], [0.078, "wheel", 0.25, 0.86]],
	"tea_cup": [[0, "ceramic", 0.35, 1.08], [0.067, "ceramic", 0.25, 0.94]],
	"room_bellows": [[0, "cloth", 0.39, 0.63], [0.085, "ember", 0.39, 0.68]],
	"wind_chime": [[0, "bell", 0.36, 1.97], [0.067, "bell", 0.22, 2.36]],
	"distant_bell": [[0, "bronze", 0.49, 0.59], [0.13, "bell", 0.17, 0.77]],
	"distant_firework": [[0, "body", 0.54, 0.67], [0.062, "ember", 0.32, 0.72], [0.151, "grain", 0.23, 0.88]],
	"weather_rain": [[0, "ceramic", 0.17, 0.79], [0.048, "air", 0.36, 0.8], [0.12, "grain", 0.31, 1.1], [0.192, "air", 0.31, 0.65]],
	"weather_wind": [[0, "air", 0.42, 0.59], [0.095, "cloth", 0.29, 0.84], [0.16, "air", 0.38, 0.72]],
	"shoji_slide": [[0, "cloth", 0.33, 0.82], [0.037, "wheel", 0.27, 0.83], [0.094, "cloth", 0.35, 0.88]],
	"shoji_settle": [[0, "wheel", 0.47, 1.02], [0.029, "cloth", 0.18, 0.88]],
	"ledger_open": [[0, "wheel", 0.48, 0.69], [0.046, "cloth", 0.47, 1.21], [0.107, "grain", 0.21, 1.13]],
	"tea_served": [[0, "ceramic", 0.38, 0.9], [0.043, "air", 0.38, 0.71], [0.146, "ceramic", 0.26, 1.09]],
	"boss_impact": [[0, "iron", 0.37, 0.92], [0.012, "drum", 0.69, 0.89], [0.06, "stone", 0.34, 1.02], [0.13, "bronze", 0.19, 0.82]],
	"bolt_impact": [[0, "wheel", 0.56, 1.27], [0.021, "bowstring", 0.45, 0.83]],
	"ice_impact": [[0, "coin", 0.35, 1.25], [0.026, "ceramic", 0.36, 1.47], [0.094, "bell", 0.21, 1.3]],
	"ember_impact": [[0, "body", 0.60, 0.78], [0.034, "flame", 0.43, 1.1], [0.087, "ember", 0.30, 0.88]],
	"battle_start": [[0, "iron", 0.38, 1.08], [0.071, "drum", 0.65, 1.07]],
	"battle_pause": [[0, "wheel", 0.41, 0.94], [0.057, "cloth", 0.31, 0.9]],
	"battle_resume": [[0, "wheel", 0.32, 0.94], [0.057, "iron", 0.39, 1.12]],
	"step_soil": [[0, "grain", 0.42, 0.8], [0.014, "body", 0.27, 1.16]],
	"step_snow": [[0, "grain", 0.5, 1.59], [0.048, "cloth", 0.38, 1.35]],
	"step_water": [[0, "ceramic", 0.26, 0.68], [0.026, "air", 0.47, 1.25], [0.066, "ceramic", 0.19, 0.93]],
	"step_stone": [[0, "stone", 0.54, 1.13], [0.039, "stone", 0.25, 0.84]],
	"step_bridge_wood": [[0, "wheel", 0.61, 0.88], [0.04, "wheel", 0.34, 1.12]],

	"timeout_warning": [[0, "wheel", 0.34, 1.2], [0.19, "bronze", 0.27, 1.32]],
	"mutual_stamp": [[0, "wheel", 0.46, 0.82], [0.095, "bell", 0.22, 0.83]],
	"timeout_drum": [[0, "bronze", 0.35, 1.1], [0.12, "drum", 0.28, 0.88]],
	"wipe_drum": [[0, "drum", 0.53, 0.95], [0.21, "drum", 0.41, 0.69]],
	"purchase_receipt": [[0, "ceramic", 0.37, 0.82], [0.025, "coin", 0.48, 0.95], [0.076, "coin", 0.30, 1.21]],
	"sale_receipt": [[0, "wheel", 0.40, 1.08], [0.027, "wheel", 0.32, 1.26], [0.112, "coin", 0.34, 0.89]],
	"item_uncork": [[0, "wheel", 0.33, 1.31], [0.045, "ceramic", 0.36, 1.06], [0.09, "air", 0.30, 0.92]],
	"item_unwrap": [[0, "cloth", 0.4, 1.31], [0.04, "grain", 0.26, 1.18], [0.083, "cloth", 0.33, 0.95]],

	"blade_sweep": [[0, "cloth", 0.27, 1.38], [0.021, "air", 0.53, 0.81]],
	"bow_release": [[0, "wheel", 0.20, 1.7], [0.003, "bowstring", 0.59, 1.0], [0.033, "air", 0.28, 1.41]],
	"flame_cast": [[0, "flame", 0.43, 0.8], [0.055, "flame", 0.37, 1.26], [0.094, "air", 0.33, 1.1]],
	"armor_hit": [[0, "iron", 0.50, 0.76], [0.015, "bronze", 0.29, 1.32], [0.033, "cloth", 0.30, 0.84]],
	"boss_windup": [[0, "drum", 0.46, 0.87], [0.097, "drum", 0.40, 1.21]],
	"ally_down": [[0, "cloth", 0.43, 0.91], [0.040, "body", 0.47, 1.07], [0.087, "bronze", 0.34, 1.4], [0.192, "bronze", 0.32, 1.05]],
	"boss_down": [[0, "iron", 0.46, 0.79], [0.027, "drum", 0.61, 0.76], [0.087, "stone", 0.35, 0.86], [0.156, "bronze", 0.39, 0.65]],

	"coin_spill": [[0, "coin", 0.43, 1.0], [0.035, "coin", 0.32, 1.26], [0.095, "coin", 0.21, 0.92]],
	"ingot_clink": [[0, "iron", 0.50, 1.0], [0.022, "wheel", 0.23, 0.76]],
	"hide_fold": [[0, "cloth", 0.55, 1.0], [0.083, "cloth", 0.36, 0.82]],
	"powder_shift": [[0, "grain", 0.32, 1.0], [0.028, "grain", 0.40, 1.21], [0.068, "grain", 0.24, 0.9]],
	"amber_tap": [[0, "stone", 0.41, 1.55], [0.038, "stone", 0.27, 1.32]],
	"cart_roll": [[0, "wheel", 0.49, 0.9], [0.059, "cloth", 0.36, 1.3], [0.107, "wheel", 0.40, 1.18], [0.164, "wheel", 0.23, 0.81]],
	"stone_lantern": [[0, "stone", 0.46, 0.87], [0.035, "ember", 0.21, 1.1]],
	"ritual_bells": [[0, "bell", 0.37, 1.0], [0.061, "bell", 0.24, 1.5], [0.145, "bell", 0.23, 1.25]],
	"festival_taiko_far": [[0, "drum", 0.46, 0.72], [0.165, "drum", 0.34, 0.84], [0.248, "wheel", 0.16, 1.42]],
	"festival_kagura_bell": [[0, "bell", 0.32, 1.52], [0.052, "bell", 0.26, 1.88], [0.118, "bell", 0.22, 2.24]],
	"festival_sleigh_bell": [[0, "bell", 0.26, 2.15], [0.044, "coin", 0.20, 1.62], [0.095, "bell", 0.24, 2.42], [0.148, "coin", 0.18, 1.80]],
	"festival_night_owl": [[0, "air", 0.26, 0.56], [0.055, "bronze", 0.30, 0.78], [0.195, "bronze", 0.22, 0.66]],
	"festival_lantern_whoosh": [[0, "flame", 0.34, 0.72], [0.065, "air", 0.32, 0.68], [0.145, "bell", 0.18, 1.68]],
	"festival_market_chime": [[0, "coin", 0.30, 1.18], [0.062, "wheel", 0.28, 0.96], [0.135, "bell", 0.22, 1.44]],
	"festival_star_chime": [[0, "bell", 0.28, 1.68], [0.088, "bronze", 0.22, 1.32], [0.182, "bell", 0.24, 2.02]],
	"festival_firework_crackle": [[0, "air", 0.24, 1.45], [0.075, "body", 0.54, 0.64], [0.125, "ember", 0.36, 0.88], [0.198, "grain", 0.28, 1.24], [0.265, "ember", 0.22, 1.05]],
	"festival_new_year_bell": [[0, "bronze", 0.58, 0.48], [0.045, "bronze", 0.36, 0.50], [0.165, "bell", 0.20, 0.72]],
	"oil_apply": [[0, "ceramic", 0.30, 1.06], [0.051, "cloth", 0.5, 0.83], [0.113, "cloth", 0.40, 1.12]],
	"piece_set": [[0, "cloth", 0.31, 1.18], [0.047, "wheel", 0.54, 1.65]],
	"heavy_hit": [[0, "iron", 0.48, 1.37], [0.009, "body", 0.65, 1.09], [0.044, "iron", 0.20, 0.91]],
	"fireball_boom": [[0, "ember", 0.58, 1.35], [0.023, "body", 0.57, 0.84], [0.055, "ember", 0.51, 0.74], [0.108, "grain", 0.24, 1.4]],
	"unit_down": [[0, "cloth", 0.53, 0.88], [0.047, "body", 0.55, 1.18], [0.077, "iron", 0.24, 0.76]],
	"taiko_war_drum": [[0, "wheel", 0.26, 1.42], [0.006, "drum", 0.78, 0.84], [0.042, "body", 0.42, 0.74], [0.145, "drum", 0.34, 1.04]],
	"hanko_stamp": [[0, "wheel", 0.46, 0.84], [0.012, "body", 0.52, 0.92], [0.048, "stone", 0.26, 0.76]],
	"flask_cork": [[0, "ceramic", 0.34, 1.18], [0.032, "wheel", 0.40, 1.46], [0.074, "air", 0.32, 1.14]],
	"clapper_pause": [[0, "wheel", 0.56, 1.62], [0.052, "wheel", 0.48, 1.78]],
	"gong_warn": [[0, "bronze", 0.44, 0.92], [0.035, "bell", 0.24, 0.78]],
	"gong_retreat": [[0, "bronze", 0.62, 0.68], [0.028, "bell", 0.36, 0.62], [0.115, "bronze", 0.28, 0.54]],
	"hourglass_flip": [[0, "bronze", 0.28, 1.48], [0.036, "grain", 0.42, 1.18], [0.095, "grain", 0.32, 1.32]],
	"banner_flutter": [[0, "cloth", 0.48, 1.24], [0.038, "air", 0.34, 1.05], [0.088, "wheel", 0.26, 1.16]],
	"blade_hover": [[0, "iron", 0.20, 2.05], [0.016, "air", 0.26, 1.82]],
	"blade_unsheathe": [[0, "wheel", 0.24, 1.30], [0.012, "iron", 0.56, 1.76], [0.038, "air", 0.44, 1.48], [0.068, "bell", 0.26, 1.94]],
	"scroll_unfurl": [[0, "wheel", 0.26, 1.18], [0.018, "cloth", 0.44, 1.12], [0.068, "grain", 0.30, 1.24], [0.125, "wheel", 0.22, 0.96]],
	"loot_clink": [[0, "coin", 0.36, 1.12], [0.042, "coin", 0.28, 1.34], [0.092, "ceramic", 0.22, 1.08]],
	"plaque_tap": [[0, "wheel", 0.46, 1.48], [0.024, "stone", 0.20, 1.22]],
}


static func _combat_contact(kind: String, variant: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var mix := PackedFloat32Array()
	var tune := 0.94 + variant * 0.058 + rng.randf_range(-0.02, 0.02)
	match kind:
		"bow_release":
			# Finger/bow-limb knock + taut plucked string + swift arrow air-zip
			add_modal_bank(mix, 0, 0.045, 520.0 * tune, [1.0, 2.3], [0.45, 0.22], [95.0, 160.0], 0.32)
			add_modal_bank(mix, roundi(0.003 * RATE), 0.145, 255.0 * tune, [1.0, 2.01, 3.03, 4.07], [0.54, 0.30, 0.15, 0.07], [24.0, 44.0, 74.0, 120.0], 0.56, 0.18)
			add_filtered_noise(mix, roundi(0.012 * RATE), 0.125, "bp", 2900.0 * tune, 980.0, 2.0, 0.008, 28.0, 0.46, rng)
		"blade_sweep":
			add_filtered_noise(mix, 0, 0.14, "bp", 680.0 * tune, 2350.0, 1.8, 0.018, 22.0, 0.52, rng)
			add_filtered_noise(mix, roundi(0.028 * RATE), 0.095, "hp", 2800.0 * tune, 1300.0, 1.2, 0.006, 36.0, 0.26, rng)
			add_modal_bank(mix, roundi(0.018 * RATE), 0.11, 1480.0 * tune, [1.0, 2.66], [0.22, 0.10], [34.0, 62.0], 0.18, -0.06)
		"flame_cast":
			# Flint snap + rising warm fire-whoosh + ember crackle
			add_filtered_noise(mix, 0, 0.032, "hp", 2200.0, 1200.0, 1.2, 0.001, 115.0, 0.36, rng, 0.08)
			add_sub_thump(mix, roundi(0.008 * RATE), 0.16, 170.0 * tune, 68.0, 0.38, 18.0)
			add_filtered_noise(mix, roundi(0.010 * RATE), 0.26, "bp", 340.0 * tune, 1150.0, 1.1, 0.032, 11.5, 0.62, rng, 0.015)
			add_filtered_noise(mix, roundi(0.055 * RATE), 0.19, "hp", 2400.0, 1400.0, 1.4, 0.018, 16.0, 0.24, rng, 0.04)
		"fireball_boom":
			# Authoritative cannon/bomb/meteor detonation: transient crack + sub-bass boom + low fire roar + cinders
			add_filtered_noise(mix, 0, 0.045, "hp", 1800.0, 600.0, 0.9, 0.001, 75.0, 0.66, rng, 0.06)
			add_sub_thump(mix, 0, 0.34, 145.0 * tune, 38.0, 0.88, 9.5)
			add_filtered_noise(mix, roundi(0.008 * RATE), 0.38, "lp", 920.0 * tune, 170.0, 0.85, 0.008, 8.2, 0.72, rng, 0.012)
			add_filtered_noise(mix, roundi(0.065 * RATE), 0.26, "bp", 2600.0, 1100.0, 1.6, 0.015, 13.0, 0.34, rng, 0.055)
		"bolt_impact":
			# Heavy iron crossbow bolt strike
			add_sub_thump(mix, 0, 0.11, 225.0 * tune, 82.0, 0.66, 34.0)
			add_modal_bank(mix, 0, 0.13, 410.0 * tune, [1.0, 2.34, 4.18], [0.46, 0.26, 0.14], [36.0, 62.0, 98.0], 0.48, 0.12)
			add_filtered_noise(mix, 0, 0.05, "bp", 2400.0 * tune, 950.0, 1.6, 0.001, 95.0, 0.52, rng)
		"ice_impact":
			# Crystalline frost shatter: sharp freeze crack + staggered high-Q crystal pings + cold mist
			add_filtered_noise(mix, 0, 0.04, "hp", 3400.0, 1800.0, 1.3, 0.001, 110.0, 0.55, rng, 0.12)
			add_sub_thump(mix, 0, 0.09, 260.0, 115.0, 0.34, 38.0)
			for k in 4:
				var dt := roundi((0.004 + float(k) * 0.022 + rng.randf_range(0.0, 0.008)) * RATE)
				var f := (1720.0 + float(k) * 580.0 + rng.randf_range(-120.0, 160.0)) * tune
				add_modal_bank(mix, dt, 0.19, f, [1.0, 2.41, 3.92], [0.50, 0.28, 0.14], [22.0, 42.0, 74.0], 0.34 - float(k) * 0.04)
			add_filtered_noise(mix, roundi(0.02 * RATE), 0.18, "hp", 3600.0, 2200.0, 1.1, 0.012, 18.0, 0.22, rng)
		"ember_impact":
			# Punchy fire hit + roaring flare + crisp spark crackle
			add_sub_thump(mix, 0, 0.18, 168.0 * tune, 56.0, 0.68, 18.0)
			add_filtered_noise(mix, 0, 0.22, "bp", 860.0 * tune, 260.0, 1.0, 0.004, 14.0, 0.62, rng, 0.025)
			add_filtered_noise(mix, roundi(0.02 * RATE), 0.16, "hp", 2600.0, 1300.0, 1.5, 0.008, 22.0, 0.34, rng, 0.07)
		"armor_hit":
			# Solid iron armor plate impact + damped chest thump + brief bronze overtone
			add_sub_thump(mix, 0, 0.11, 185.0 * tune, 72.0, 0.58, 32.0)
			add_modal_bank(mix, 0, 0.17, 680.0 * tune, [1.0, 1.58, 2.48, 3.85], [0.48, 0.28, 0.18, 0.10], [26.0, 40.0, 62.0, 95.0], 0.54, -0.04)
			add_filtered_noise(mix, 0, 0.038, "bp", 2200.0 * tune, 980.0, 1.5, 0.001, 110.0, 0.44, rng)
		"heavy_hit":
			# Heavy martial impact: crack + deep sub punch + solid iron/wood resonance
			add_sub_thump(mix, 0, 0.19, 152.0 * tune, 48.0, 0.80, 16.0)
			add_filtered_noise(mix, 0, 0.055, "bp", 1900.0 * tune, 620.0, 1.2, 0.001, 78.0, 0.58, rng)
			add_modal_bank(mix, roundi(0.005 * RATE), 0.18, 520.0 * tune, [1.0, 1.92, 3.15], [0.42, 0.24, 0.14], [28.0, 48.0, 82.0], 0.42, -0.08)
		"boss_impact":
			# Massive boss shockwave: taiko + iron + stone crunch + bronze resonance
			add_sub_thump(mix, 0, 0.34, 118.0 * tune, 36.0, 0.90, 8.8)
			add_filtered_noise(mix, 0, 0.14, "lp", 1400.0 * tune, 280.0, 0.9, 0.002, 22.0, 0.56, rng, 0.02)
			add_modal_bank(mix, roundi(0.015 * RATE), 0.30, 315.0 * tune, [1.0, 1.74, 2.68, 3.94], [0.44, 0.26, 0.18, 0.10], [12.0, 22.0, 36.0, 58.0], 0.40)
		"boss_windup":
			add_sub_thump(mix, 0, 0.22, 112.0 * tune, 68.0, 0.54, 11.0)
			add_sub_thump(mix, roundi(0.095 * RATE), 0.22, 138.0 * tune, 82.0, 0.48, 12.0)
			add_modal_bank(mix, roundi(0.01 * RATE), 0.28, 340.0 * tune, [1.0, 2.01, 2.78], [0.32, 0.18, 0.10], [10.0, 18.0, 32.0], 0.24)
		"unit_down":
			add_filtered_noise(mix, 0, 0.12, "bp", 680.0 * tune, 280.0, 1.1, 0.006, 26.0, 0.46, rng)
			add_sub_thump(mix, roundi(0.038 * RATE), 0.15, 135.0 * tune, 52.0, 0.58, 22.0)
			add_modal_bank(mix, roundi(0.068 * RATE), 0.12, 480.0 * tune, [1.0, 2.35], [0.28, 0.14], [38.0, 74.0], 0.24)
		"ally_down":
			add_sub_thump(mix, roundi(0.025 * RATE), 0.19, 128.0 * tune, 48.0, 0.56, 16.0)
			add_filtered_noise(mix, 0, 0.12, "bp", 720.0, 260.0, 1.0, 0.008, 24.0, 0.40, rng)
			add_modal_bank(mix, roundi(0.075 * RATE), 0.34, 420.0 * tune, [1.0, 2.02, 2.76], [0.40, 0.22, 0.10], [10.0, 18.0, 34.0], 0.36)
		"boss_down":
			add_sub_thump(mix, roundi(0.015 * RATE), 0.38, 108.0 * tune, 34.0, 0.85, 7.5)
			add_filtered_noise(mix, 0, 0.22, "lp", 1100.0, 220.0, 0.9, 0.004, 14.0, 0.54, rng, 0.015)
			add_modal_bank(mix, roundi(0.11 * RATE), 0.42, 248.0 * tune, [1.0, 2.0, 2.76, 3.88], [0.46, 0.26, 0.16, 0.08], [7.5, 14.0, 26.0, 46.0], 0.42)
		"ground_puff":
			add_sub_thump(mix, 0, 0.09, 130.0 * tune, 58.0, 0.32, 32.0)
			add_filtered_noise(mix, 0, 0.14, "bp", 620.0 * tune, 240.0, 1.0, 0.008, 24.0, 0.42, rng)
	return mix


static func contacts(kind: String, variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash() + variant * 719
	var bespoke := _combat_contact(kind, variant, rng)
	if not bespoke.is_empty():
		return make_wav(bespoke)
	var mix := PackedFloat32Array()
	for event in CONTACTS[kind]:
		var surface: Array = SURFACES[event[1]]
		var onset := roundi(float(event[0]) * RATE * rng.randf_range(0.92, 1.08))
		var hz := float(event[3]) * rng.randf_range(0.96, 1.04)
		var decay := float(surface[2]) * rng.randf_range(0.92, 1.08)
		var dur := minf(0.55, 5.5 / maxf(4.0, decay))
		var friction: bool = event[1] in ["cloth", "grain", "ember", "air", "flame"]
		var tone_gain := float(event[2]) * (1.0 - float(surface[3]))
		var noise_gain := float(event[2]) * float(surface[3])
		if tone_gain > 0.02:
			var f0 := float(surface[0]) * hz
			var r1 := float(surface[1]) / maxf(1.0, float(surface[0]))
			add_modal_bank(mix, onset, dur, f0, [1.0, r1, r1 * 1.48], [0.64, 0.26, 0.10],
				[decay, decay * 1.65, decay * 2.5], tone_gain, 0.06 if event[1] in ["drum", "body"] else 0.0, 0.0, 0.0, 0.012 if friction else 0.002)
		if noise_gain > 0.02:
			var fc := clampf(float(surface[0]) * hz * (1.8 if friction else 2.2), 180.0, 5200.0)
			var mode := "lp" if event[1] in ["body", "drum", "flame", "ember"] else "bp"
			add_filtered_noise(mix, onset, dur, mode, fc, fc * 0.55, 1.2 if friction else 1.8, 0.014 if friction else 0.002, decay * 1.1, noise_gain * 1.15, rng)
	return make_wav(mix)
