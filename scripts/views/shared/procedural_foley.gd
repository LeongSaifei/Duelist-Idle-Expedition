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
