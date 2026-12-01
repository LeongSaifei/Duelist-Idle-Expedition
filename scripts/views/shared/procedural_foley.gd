extends RefCounted

const RATE := 22050

static func make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		var v := clampi(roundi(samples[i] * 32767.0), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = pcm
	return wav

## Each seed changes both the excitation and the resonator, including at equal playback pitch.
static func material(kind: String, variant: int) -> AudioStreamWAV:
	var duration := float({"wood": 0.10, "paper": 0.19, "water": 0.41, "blade_hit": 0.18, "arrow_hit": 0.11}[kind])
	var buf := PackedFloat32Array()
	buf.resize(roundi(duration * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 827 + variant * 137
	var low := 0.0
	var tuning := 0.94 + variant * 0.058
	for i in buf.size():
		var t := float(i) / RATE
		var phase := TAU * t * tuning
		var noise := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.24)
		var sample := 0.0
		match kind:
			"wood":
				sample = 0.53 * sin(phase * 320) * exp(-52*t) + (0.24 * sin(phase * 835) + noise * 0.2) * exp(-145*t)
			"paper":
				var corner := sin(PI * clampf(t / 0.045, 0, 1))
				var sheet := sin(PI * clampf((t - 0.047) / 0.138, 0, 1))
				sample = (noise - low) * 0.24 * corner + low * 0.80 * sheet * sheet
			"water":
				var drop := sin(phase * (760 + 740 * t)) * exp(-32*t)
				var bowl := sin(phase * 478) + 0.34 * sin(phase * 1203)
				sample = 0.50 * drop + 0.21 * bowl * exp(-12*t)
			"blade_hit":
				var edge := sin(phase * 1740) + 0.36 * sin(phase * 2794)
				sample = (0.48 * sin(phase * 174) + 0.30 * noise) * exp(-100*t) + 0.33 * edge * exp(-31*t)
			"arrow_hit":
				sample = 0.47 * sin(phase * 227) * exp(-69*t) + 0.28 * noise * exp(-155*t) + 0.26 * sin(phase * 593) * exp(-48*t)
		buf[i] = sample * minf(t * 1700.0, 1.0) * minf((duration - t) * 180.0, 1.0)
	return make_wav(buf)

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
}

static func contacts(kind: String, variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash() + variant * 719
	var mix := PackedFloat32Array()
	for event in CONTACTS[kind]:
		var surface: Array = SURFACES[event[1]]
		var onset := roundi(float(event[0]) * RATE * rng.randf_range(0.91, 1.09))
		var hz := float(event[3]) * rng.randf_range(0.95, 1.05)
		var decay := float(surface[2]) * rng.randf_range(0.92, 1.08)
		var count := ceili(6.0 * RATE / decay)
		mix.resize(maxi(mix.size(), onset + count))
		var low := 0.0
		var friction: bool = event[1] in ["cloth", "grain", "ember", "air", "flame"]
		for i in count:
			var t := float(i) / RATE
			low = lerpf(low, rng.randf_range(-1.0, 1.0), surface[4])
			var phase := TAU * t * hz
			var ring := 0.69 * sin(phase * surface[0]) + 0.31 * sin(phase * surface[1]) * exp(-decay*t)
			var env := minf(1, t * (65.0 if friction else 1500.0)) * exp(-decay*t)
			mix[onset+i] += event[2] * env * lerpf(ring, low * 1.65, surface[3]) * minf(1, (count-i-1) / 32.0)
	return make_wav(mix)
