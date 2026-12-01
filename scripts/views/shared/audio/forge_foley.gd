extends RefCounted
## Procedural 22.05kHz PCM Foley builders for the Forge Workshop close-up craft stations.
## Kept separate from ui_audio.gd so shared UI audio stays below the 2000-line script ceiling.

const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const SAMPLE_RATE := 22050


static func _smooth_edges(buf: PackedFloat32Array) -> PackedFloat32Array:
	var n := buf.size()
	var ramp := mini(int(SAMPLE_RATE * 0.002), n / 4)
	for i in ramp:
		var w := float(i) / float(maxi(1, ramp))
		buf[i] *= w
		buf[n - 1 - i] *= w
	return buf


## Wooden box bellows intake draw (cedar piston friction + leather air inhale + valve click, 165ms).
static func build_bellows_draw() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 8123
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / 0.165
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lerpf(lp, noise, 0.16)
		var air_bp := lp - hp_prev * 0.72
		hp_prev = lp
		var env := sin(clampf(u, 0.0, 1.0) * PI)
		var wood_slide := sin(TAU * lerpf(165.0, 265.0, u) * t) * 0.14 * env
		var valve := 0.0
		if t >= 0.128:
			var tv := t - 0.128
			valve = sin(TAU * 420.0 * tv) * exp(-tv * 145.0) * 0.22
		buf[i] = clampf(air_bp * env * 0.48 + wood_slide + valve, -1.0, 1.0)
	return Foley.make_wav(_smooth_edges(buf))


## Heavy molten metal pouring down stone channel into cast-iron mold (250ms).
static func build_molten_pour() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.250)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9311
	var lp := 0.0
	var lp2 := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lerpf(lp, noise, 0.24)
		lp2 = lerpf(lp2, noise, 0.08)
		var env := minf(1.0, t * 26.0) * exp(-maxf(0.0, t - 0.08) * 11.0)
		var bubble := (sin(TAU * (240.0 + sin(t * 42.0) * 70.0) * t) * 0.18 + sin(TAU * (390.0 + cos(t * 58.0) * 55.0) * t) * 0.10)
		var mold_ring := 0.0
		if t >= 0.12:
			var tm := t - 0.12
			mold_ring = (sin(TAU * 940.0 * tm) * 0.22 + sin(TAU * 1880.0 * tm) * 0.10) * exp(-tm * 42.0) * minf(1.0, tm * 1400.0)
		buf[i] = clampf((lp * 0.34 + lp2 * 0.24 + bubble) * env + mold_ring, -1.0, 1.0)
	return Foley.make_wav(_smooth_edges(buf))


## Crisp hot-iron-into-water thermal plunge + resonant steam quench hiss (285ms).
static func build_quench_hiss() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.285)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 6427
	var prev := 0.0
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var hp := noise - prev * 0.68
		prev = noise
		lp = lerpf(lp, noise, 0.18)
		var plunge := sin(TAU * lerpf(320.0, 130.0, minf(1.0, t * 40.0)) * t) * exp(-t * 95.0) * 0.28
		var env := minf(1.0, t * 75.0) * exp(-t * 9.8)
		var sizzle := sin(TAU * (2650.0 + noise * 520.0) * t) * 0.07 * env
		var boil := lp * sin(TAU * 14.0 * t) * 0.14 * env
		buf[i] = clampf(plunge + hp * env * 0.36 + sizzle + boil, -1.0, 1.0)
	return Foley.make_wav(_smooth_edges(buf))


## Hollow glazed ceramic oil bottle Helmholtz cork pop (78ms).
static func build_cork_pop() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.078)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		# Helmholtz upward pitch pop + warm ceramic body ring
		var freq := 290.0 + t * 3800.0
		var pop := sin(TAU * freq * t) * exp(-t * 64.0) * minf(1.0, t * 1200.0)
		var body := (sin(TAU * 580.0 * t) * 0.30 + sin(TAU * 1160.0 * t) * 0.12) * exp(-t * 48.0)
		buf[i] = clampf(pop * 0.56 + body, -1.0, 1.0)
	return Foley.make_wav(_smooth_edges(buf))


## Warm viscous battle-oil 3-drop glug & silky cloth soak onto war banner (220ms).
static func build_oil_pour() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.220)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3917
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lerpf(lp, noise, 0.24)
		var glugs := 0.0
		for spec in [[0.0, 390.0, 980.0, 0.34], [0.052, 480.0, 1120.0, 0.32], [0.106, 560.0, 1260.0, 0.24]]:
			var st: float = spec[0]
			if t >= st:
				var dt := t - st
				glugs += sin(TAU * (float(spec[1]) + dt * float(spec[2])) * dt) * exp(-dt * 42.0) * minf(1.0, dt * 1100.0) * float(spec[3])
		var soak := lp * exp(-maxf(0.0, t - 0.05) * 14.0) * minf(1.0, t * 24.0) * 0.26
		buf[i] = clampf(glugs + soak, -1.0, 1.0)
	return Foley.make_wav(_smooth_edges(buf))
