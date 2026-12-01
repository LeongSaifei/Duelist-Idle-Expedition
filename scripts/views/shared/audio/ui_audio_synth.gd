extends RefCounted
## Pure procedural Japanese UI Foley PCM synthesizers (hinoki wood, washi paper, hanko stamp, brass, porcelain, shop & forge foley).

const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const SAMPLE_RATE := 22050


static func build_cue(kind: String) -> AudioStreamWAV:
	match kind:
		"seal": return _build_seal_stamp()
		"chime": return _build_soft_chime()
		"ema_hover": return _build_ema_hover()
		"ema_tap": return _build_ema_tap()
		"ema_blind_tap": return _build_ema_blind_tap()
		"focus_tick": return _build_focus_tick()
		"claim_celebrate": return _build_claim_celebrate()
		"claim_secret": return _build_claim_secret()
		"milestone_chime": return _build_milestone_chime()
		"locked_thud": return _build_locked_thud()
		"hall_hover": return _build_hall_hover()
		"drawer_open": return _build_drawer_slide(true)
		"drawer_close": return _build_drawer_slide(false)
		"level_up": return _build_level_up()
		"forge_anvil": return _build_forge_anvil()
		"recruit_seal": return _build_recruit_seal()
		"stair_up": return _build_stair_step(true)
		"stair_down": return _build_stair_step(false)
		"lantern_sway": return _build_lantern_sway()
		"hearth_crackle": return _build_hearth_crackle()
		"blade_ring": return _build_blade_ring()
		"incense_chime": return _build_incense_chime()
		"book_open": return _build_book_open()
		"volume_turn": return _build_volume_turn()
		"ink_brush": return _build_ink_brush()
		"lantern_flick": return _build_lantern_flick()
		"loupe_pick": return _build_loupe_pick()
		"loupe_put": return _build_loupe_put()
		"page_drag": return _build_page_drag()
		"ribbon_pull": return _build_ribbon_pull()
		"rubbing_dust": return _build_rubbing_dust()
		"slip_slide": return _build_slip_slide()
		"seal_dip": return _build_seal_dip()
		"bolt_on": return _build_wood_bolt(true)
		"bolt_off": return _build_wood_bolt(false)
		"brass_latch": return _build_brass_latch()
		"vernier_tick": return _build_vernier_tick()
		"furnace_bellows": return _build_furnace_bellows()
		"oil_brew": return _build_oil_brew()
		"anvil_tink": return _build_anvil_tink()
		"abacus_clack": return _build_abacus_clack()
		"lucky_bell": return _build_lucky_bell()
		"chest_latch": return _build_chest_latch()
		"porcelain_tap": return _build_porcelain_tap()
		"silk_rustle": return _build_silk_rustle()
		"sand_pour": return _build_sand_pour()
		"incense_ignite": return _build_incense_ignite()
		"pouch_cinch": return _build_pouch_cinch()
		"lamp_wick": return _build_lamp_wick()
		"shop_pick": return _build_shop_pick()
		"shop_place": return _build_shop_place()
		"shop_scale_tip": return _build_shop_scale_tip()
		"shop_coin_cascade": return _build_shop_coin_cascade()
		"shop_bell_brush": return _build_shop_bell_brush()
		"shop_wrap_cloth": return _build_shop_wrap_cloth()
		"shop_shortage_knock": return _build_shop_shortage_knock()
	return null


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	return Foley.make_wav(samples)

## Weighted vermilion hanko stamp thud with crisp lacquer contact (60ms).
static func _build_seal_stamp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.060)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4129
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var contact := lp * exp(-t * 460.0) * 0.22
		var env := exp(-t * 70.0) * minf(1.0, t * 1850.0)
		var freq := lerpf(218.0, 114.0, minf(1.0, t * 26.0))
		var body := sin(TAU * freq * t) * 0.72 + sin(TAU * 480.0 * t) * exp(-t * 145.0) * 0.28
		buf[i] = clampf((body * env + contact) * 0.54, -1.0, 1.0)
	return _make_wav(buf)

## Gentle warm shrine bell overtone for milestone & reward claims (195ms).
static func _build_soft_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.195)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 17.5) * minf(1.0, t * 920.0)
		var bell := sin(TAU * 660.0 * t) * 0.52 + sin(TAU * 1324.0 * t) * exp(-t * 25.0) * 0.30 + sin(TAU * 1988.0 * t) * exp(-t * 36.0) * 0.18
		buf[i] = bell * env * 0.38
	return _make_wav(buf)

## Crisp feather-light hinoki slat brush when pointer glides across an Ema plaque (24ms).
static func _build_ema_hover() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.024)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 31337
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.55 + noise * 0.45
		var click := lp * exp(-t * 620.0) * 0.24
		var env := exp(-t * 185.0) * minf(1.0, t * 2200.0)
		var wood := sin(TAU * 520.0 * t) * 0.58 + sin(TAU * 1090.0 * t) * 0.28 + sin(TAU * 1940.0 * t) * exp(-t * 320.0) * 0.14
		buf[i] = clampf((wood * env + click) * 0.34, -1.0, 1.0)
	return _make_wav(buf)

## Crisp dry hinoki plaque clack for card taps & category wooden tags (36ms).
static func _build_ema_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.036)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 20261
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.48 + noise * 0.52
		var transient := lp * exp(-t * 540.0) * 0.34
		var env := exp(-t * 130.0) * minf(1.0, t * 2400.0)
		var tone := sin(TAU * 425.0 * t) * 0.56 + sin(TAU * 910.0 * t) * 0.28 + sin(TAU * 1720.0 * t) * exp(-t * 240.0) * 0.16
		buf[i] = clampf((tone * env + transient) * 0.48, -1.0, 1.0)
	return _make_wav(buf)

## Deeper hollow cedar knock for undiscovered blind secret plaques (40ms).
static func _build_ema_blind_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.040)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9001
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.68 + noise * 0.32
		var transient := lp * exp(-t * 480.0) * 0.28
		var env := exp(-t * 102.0) * minf(1.0, t * 2000.0)
		var f0 := lerpf(255.0, 218.0, minf(1.0, t * 38.0))
		var tone := sin(TAU * f0 * t) * 0.64 + sin(TAU * 490.0 * t) * 0.24 + sin(TAU * 760.0 * t) * exp(-t * 190.0) * 0.12
		buf[i] = clampf((tone * env + transient) * 0.44, -1.0, 1.0)
	return _make_wav(buf)

## Hanko impact, rising D5–A5 bells and a fading bowl resonance (540ms).
static func _build_claim_celebrate() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.54)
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
			var e2 := exp(-t2 * 8.5) * minf(1.0, t2 * 380.0)
			b2 = (sin(TAU * 880.0 * t2) * 0.58 + sin(TAU * 1760.0 * t2) * exp(-t2 * 18.0) * 0.28 + sin(TAU * 2640.0 * t2) * exp(-t2 * 30.0) * 0.14) * e2 * 0.36
		var resonance := sin(TAU * 293.66 * t) * exp(-t * 12.0) * minf(1.0, t * 95.0) * 0.09
		buf[i] = clampf(stamp + b1 + b2 + resonance, -1.0, 1.0) * minf(1.0, (count - i) / 220.0)
	return _make_wav(buf)

## Warm resonant temple chord for secret unsealing & mithril achievement claims (410ms).
static func _build_claim_secret() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.410)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7331
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.55 + noise * 0.45
		var stamp_env := exp(-t * 84.0) * minf(1.0, t * 2400.0)
		var stamp := (sin(TAU * lerpf(205.0, 98.0, minf(1.0, t * 30.0)) * t) * 0.44 + lp * exp(-t * 480.0) * 0.22) * stamp_env
		var t1 := maxf(0.0, t - 0.012)
		var b1 := 0.0
		if t >= 0.012:
			var e1 := exp(-t1 * 12.5) * minf(1.0, t1 * 680.0)
			b1 = (sin(TAU * 440.0 * t1) * 0.48 + sin(TAU * 659.25 * t1) * 0.32 + sin(TAU * 1318.5 * t1) * exp(-t1 * 24.0) * 0.20) * e1 * 0.36
		var t2 := maxf(0.0, t - 0.068)
		var b2 := 0.0
		if t >= 0.068:
			var e2 := exp(-t2 * 10.2) * minf(1.0, t2 * 700.0)
			b2 = (sin(TAU * 987.77 * t2) * 0.55 + sin(TAU * 1975.5 * t2) * exp(-t2 * 20.0) * 0.30) * e2 * 0.34
		buf[i] = clampf(stamp + b1 + b2, -1.0, 1.0)
	return _make_wav(buf)

## Muted double-pulse wooden knock for blocked/disabled interactions (44ms).
static func _build_locked_thud() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.044)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 112.0) * minf(1.0, t * 2200.0)
		var thud := sin(TAU * lerpf(162.0, 96.0, minf(1.0, t * 38.0)) * t) * 0.78 + sin(TAU * 310.0 * t) * 0.22
		buf[i] = thud * env * 0.46
	return _make_wav(buf)

## Snappy crisp wooden step tick for 2D keyboard grid roaming (22ms).
static func _build_focus_tick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.022)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4242
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var click := noise * exp(-t * 780.0) * 0.22
		var env := exp(-t * 195.0) * minf(1.0, t * 2600.0)
		var tick := sin(TAU * 560.0 * t) * 0.60 + sin(TAU * 1180.0 * t) * 0.28
		buf[i] = clampf((tick * env + click) * 0.34, -1.0, 1.0)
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


static func _smooth_edges(buf: PackedFloat32Array) -> PackedFloat32Array:
	var n := buf.size()
	var ramp := mini(int(SAMPLE_RATE * 0.002), n / 4)
	for i in ramp:
		var w := float(i) / float(maxi(1, ramp))
		buf[i] *= w
		buf[n - 1 - i] *= w
	return buf


## Whisper-soft warm cypress touch when pointer glides across Residence hall targets (30ms).
static func _build_hall_hover() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.030)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4127
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var brush := lp * exp(-t * 480.0) * 0.14
		var env := exp(-t * 145.0) * minf(1.0, t * 1100.0)
		var wood := sin(TAU * 465.0 * t) * 0.62 + sin(TAU * 930.0 * t) * 0.24 + sin(TAU * 1395.0 * t) * exp(-t * 240.0) * 0.10
		buf[i] = clampf((wood * env + brush) * 0.28, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Organic cedar shoji-rail slide + gentle wooden latch settle for opening/closing the Residence drawer.
static func _build_drawer_slide(opening: bool) -> AudioStreamWAV:
	var dur := 0.115 if opening else 0.092
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 6113 if opening else 6221
	var lp := 0.0
	var hp_prev := 0.0
	var latch_t := 0.078 if opening else 0.062
	var latch_f := 355.0 if opening else 270.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.76 + white * 0.24
		var rail := (lp - hp_prev * 0.84) * sin(PI * u) * exp(-u * 1.15) * (0.34 if opening else 0.28)
		hp_prev = lp
		var wood_body := sin(TAU * lerpf(220.0 if opening else 275.0, 305.0 if opening else 205.0, u) * t) * sin(PI * u) * 0.12
		var latch := 0.0
		if t >= latch_t:
			var dt := t - latch_t
			latch = (sin(TAU * latch_f * dt) * 0.66 + sin(TAU * latch_f * 2.04 * dt) * 0.24) * exp(-dt * 125.0) * minf(1.0, dt * 1400.0) * (0.32 if opening else 0.26)
		buf[i] = clampf(rail + wood_body + latch, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Crisp Residence level-up: wooden hanko chop + three-note ascending D5->A5->D6 pentatonic kagura bloom (310ms).
static func _build_level_up() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.310)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var stamp := sin(TAU * lerpf(215.0, 118.0, minf(1.0, t * 28.0)) * t) * exp(-t * 88.0) * minf(1.0, t * 1100.0) * 0.34
		var notes := 0.0
		for spec in [[0.008, 587.33, 16.5, 0.34], [0.046, 880.00, 14.0, 0.36], [0.096, 1174.66, 11.5, 0.26]]:
			var st: float = spec[0]
			if t >= st:
				var dt := t - st
				var f: float = spec[1]
				var dec: float = spec[2]
				var amp: float = spec[3]
				var e := exp(-dt * dec) * minf(1.0, dt * 460.0)
				notes += (sin(TAU * f * dt) * 0.60 + sin(TAU * f * 2.0 * dt) * exp(-dt * 24.0) * 0.26 + sin(TAU * f * 3.0 * dt) * exp(-dt * 36.0) * 0.14) * e * amp
		buf[i] = clampf(stamp + notes, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Japanese blacksmith forge: tamahagane steel inharmonic anvil ring + weighted stump thud + warm quench hiss (280ms).
static func _build_forge_anvil() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.280)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 5741
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.50 + white * 0.50
		var hiss_bp := lp - hp_prev * 0.80
		hp_prev = lp
		# Heavy iron hammer impact + cedar stump body resonance
		var hammer := sin(TAU * lerpf(280.0, 96.0, minf(1.0, t * 38.0)) * t) * exp(-t * 68.0) * minf(1.0, t * 1800.0) * 0.46
		# Authentic tamahagane steel inharmonic partials (1.0, 2.76, 4.07, 5.40 + subtle stereo beat)
		var ring_env := exp(-t * 13.5) * minf(1.0, t * 2000.0)
		var anvil := (
			sin(TAU * 1580.0 * t) * 0.42
			+ sin(TAU * 1586.0 * t) * 0.16
			+ sin(TAU * 4360.0 * t) * exp(-t * 24.0) * 0.24
			+ sin(TAU * 2390.0 * t) * exp(-t * 19.0) * 0.26
			+ sin(TAU * 6430.0 * t) * exp(-t * 42.0) * 0.12
		) * ring_env * 0.42
		# Crisp white-hot forging spark snap (12..58ms) — leaves clean headroom for delayed quench_hiss
		var spark := 0.0
		if t >= 0.012 and t <= 0.058:
			var u := (t - 0.012) / 0.046
			spark = hiss_bp * sin(PI * u) * exp(-u * 1.45) * 0.20
		buf[i] = clampf(hammer + anvil + spark, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Welcoming recruit hanko chop + warm E-major pentatonic shrine triad (350ms).
static func _build_recruit_seal() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.350)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var stamp := sin(TAU * lerpf(205.0, 102.0, minf(1.0, t * 24.0)) * t) * exp(-t * 72.0) * minf(1.0, t * 950.0) * 0.44
		var notes := 0.0
		for spec in [[0.014, 659.25, 13.0], [0.068, 987.77, 11.5], [0.128, 1318.51, 9.8]]:
			var start_t: float = spec[0]
			if t >= start_t:
				var dt := t - start_t
				var freq: float = spec[1]
				var decay: float = spec[2]
				var env := exp(-dt * decay) * minf(1.0, dt * 420.0)
				notes += (sin(TAU * freq * dt) * 0.62 + sin(TAU * freq * 2.0 * dt) * exp(-dt * 24.0) * 0.26) * env * 0.28
		buf[i] = clampf(stamp + notes, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Nimble two-step hollow wooden kaidan-dansu staircase footstep with soft scuff transient (148ms).
static func _build_stair_step(going_up: bool) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.168)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3313 if going_up else 3413
	var lp := 0.0
	var f1 := 275.0 if going_up else 365.0
	var f2 := 375.0 if going_up else 250.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.66 + noise * 0.34
		var s1 := (sin(TAU * f1 * t) * 0.60 + sin(TAU * f1 * 2.06 * t) * 0.24 + lp * exp(-t * 240.0) * 0.22) * exp(-t * 86.0) * minf(1.0, t * 900.0) * 0.44
		var s2 := 0.0
		if t >= 0.076:
			var t2 := t - 0.076
			s2 = (sin(TAU * f2 * t2) * 0.60 + sin(TAU * f2 * 2.06 * t2) * 0.24 + lp * exp(-t2 * 240.0) * 0.20) * exp(-t2 * 90.0) * minf(1.0, t2 * 900.0) * 0.42
		buf[i] = clampf(s1 + s2, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Hanging chochin lantern gentle wooden ring & paper bobble (102ms).
static func _build_lantern_sway() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.102)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var n1 := (sin(TAU * 520.0 * t) * 0.58 + sin(TAU * 830.0 * t) * 0.28) * exp(-t * 102.0) * minf(1.0, t * 820.0) * 0.34
		var n2 := 0.0
		if t >= 0.044:
			var t2 := t - 0.044
			n2 = (sin(TAU * 475.0 * t2) * 0.54 + sin(TAU * 760.0 * t2) * 0.24) * exp(-t2 * 110.0) * minf(1.0, t2 * 820.0) * 0.24
		buf[i] = clampf(n1 + n2, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Cozy charcoal hibachi 3-spark ember pop + warm cast-iron kettle steam sigh (155ms).
static func _build_hearth_crackle() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.155)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 8821
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.68 + white * 0.32
		var steam := (lp - hp_prev * 0.86) * sin(PI * u) * exp(-u * 1.05) * 0.34
		hp_prev = lp
		var pops := 0.0
		for spec in [[0.0, 1420.0, 210.0, 0.28], [0.046, 1880.0, 240.0, 0.22], [0.094, 1620.0, 260.0, 0.16]]:
			var st: float = spec[0]
			if t >= st:
				var dt := t - st
				pops += sin(TAU * float(spec[1]) * dt) * exp(-dt * float(spec[2])) * minf(1.0, dt * 1800.0) * float(spec[3])
		buf[i] = clampf(steam + pops, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Delicate katana cold-steel resonance + brief silk-sheath whisper when brushing the sword stand (255ms).
static func _build_blade_ring() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.255)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9311
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.45 + white * 0.55
		var sheath := (lp - hp_prev * 0.88) * exp(-t * 68.0) * minf(1.0, t * 900.0) * 0.16
		hp_prev = lp
		var env := exp(-t * 13.5) * minf(1.0, t * 720.0)
		var ring := (
			sin(TAU * 2180.0 * t) * 0.48
			+ sin(TAU * 3270.0 * t) * exp(-t * 17.0) * 0.32
			+ sin(TAU * 4360.0 * t) * exp(-t * 26.0) * 0.20
		) * env * 0.27
		buf[i] = clampf(sheath + ring, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Serene 2F bronze incense-censer breath & distant singing-bowl overtone (260ms).
static func _build_incense_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.260)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7177
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.78 + white * 0.22
		var breath := (lp - hp_prev * 0.85) * sin(PI * minf(1.0, u * 1.9)) * exp(-u * 2.2) * 0.22
		hp_prev = lp
		var env := exp(-t * 11.5) * minf(1.0, t * 320.0)
		var bowl := (sin(TAU * 784.0 * t) * 0.58 + sin(TAU * 1568.0 * t) * exp(-t * 18.0) * 0.28 + sin(TAU * 2352.0 * t) * exp(-t * 28.0) * 0.14) * env * 0.26
		buf[i] = clampf(breath + bowl, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Clothbound antique codex settling onto walnut desk + soft washi unfold (145ms).
static func _build_book_open() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.145)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 20261
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var thud_env := exp(-t * 58.0) * minf(1.0, t * 480.0)
		var thud_f := lerpf(136.0, 82.0, minf(1.0, t * 18.0))
		var thud := (sin(TAU * thud_f * t) * 0.68 + sin(TAU * 215.0 * t) * exp(-t * 90.0) * 0.22) * thud_env * 0.42
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.76 + white * 0.24
		var bp := lp - hp_prev * 0.84
		hp_prev = lp
		var paper := 0.0
		if t >= 0.026:
			var u := (t - 0.026) / 0.119
			var p_env := sin(PI * clampf(u, 0.0, 1.0)) * exp(-u * 1.15)
			paper = bp * p_env * 0.36
		buf[i] = clampf(thud + paper, -1.0, 1.0)
	return _make_wav(buf)


## Thick multi-leaf volume turn + silk bookmark whisper (128ms).
static func _build_volume_turn() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.128)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 5171
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cutoff := lerpf(0.22, 0.36, clampf(t / 0.128, 0.0, 1.0))
		lp = lp * (1.0 - cutoff) + white * cutoff
		var bp := lp - hp_prev * 0.86
		hp_prev = lp
		var u1 := clampf(t / 0.078, 0.0, 1.0)
		var e1 := sin(PI * u1) * exp(-u1 * 1.1) if t < 0.078 else 0.0
		var e2 := 0.0
		var settle := 0.0
		if t >= 0.042:
			var t2 := t - 0.042
			var u2 := clampf(t2 / 0.086, 0.0, 1.0)
			e2 = sin(PI * u2) * exp(-u2 * 1.45) * 0.82
			settle = sin(TAU * 124.0 * t2) * exp(-t2 * 92.0) * minf(1.0, t2 * 600.0) * 0.16
		buf[i] = clampf(bp * (e1 * 0.44 + e2 * 0.38) + settle, -1.0, 1.0)
	return _make_wav(buf)



static func _build_page_flip() -> AudioStreamWAV:
	return Foley.material("paper", 0)

## Soft calligraphic brush bristle sweep across washi fiber (54ms).
static func _build_ink_brush() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.054)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 6133
	for i in count:
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.56 + white * 0.44
		var hp := lp - hp_prev * 0.92
		hp_prev = lp
		var env := sin(PI * u) * exp(-u * 1.1)
		buf[i] = clampf(hp * env * 0.34, -1.0, 1.0)
	return _make_wav(buf)


## Kyoto cedar sliding shoji bolt click: warm wood slide + rising/falling peg seat (44ms / 40ms).
static func _build_wood_bolt(engaging: bool) -> AudioStreamWAV:
	var dur := 0.044 if engaging else 0.040
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 7103 if engaging else 7109
	var f_start := 410.0 if engaging else 470.0
	var f_end := 630.0 if engaging else 290.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var slide := lp * sin(PI * clampf(t / 0.016, 0.0, 1.0)) * 0.16 if t < 0.016 else 0.0
		var peg := 0.0
		if t >= 0.008:
			var tp := t - 0.008
			var env := exp(-tp * (128.0 if engaging else 142.0)) * minf(1.0, tp * 2200.0)
			var f := lerpf(f_start, f_end, clampf(tp * 48.0, 0.0, 1.0))
			var body := sin(TAU * f * tp) * 0.62 + sin(TAU * f * 2.12 * tp) * 0.24
			var brass := sin(TAU * 1940.0 * tp) * exp(-tp * 210.0) * (0.14 if engaging else 0.04)
			peg = (body + brass) * env * 0.50
		buf[i] = clampf(slide + peg, -1.0, 1.0)
	return _make_wav(buf)


## Antique brass clasp snap for Developer Mode latch & abacus toggle (68ms).
static func _build_brass_latch() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.068)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 8419
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var click := noise * exp(-t * 580.0) * 0.28
		var seat := sin(TAU * lerpf(320.0, 185.0, minf(1.0, t * 42.0)) * t) * exp(-t * 105.0) * minf(1.0, t * 2400.0) * 0.42
		var brass := (
			sin(TAU * 1680.0 * t) * 0.46
			+ sin(TAU * 2520.0 * t) * exp(-t * 52.0) * 0.30
			+ sin(TAU * 3840.0 * t) * exp(-t * 85.0) * 0.16
		) * exp(-t * 58.0) * minf(1.0, t * 2200.0) * 0.34
		buf[i] = clampf(click + seat + brass, -1.0, 1.0)
	return _make_wav(buf)


## Feather-light brass vernier scale detent tick for sliders (18ms).
static func _build_vernier_tick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.018)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3313
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var env := exp(-t * 280.0) * minf(1.0, t * 3200.0)
		var ping := sin(TAU * 1240.0 * t) * 0.52 + sin(TAU * 2480.0 * t) * 0.26 + noise * 0.18
		buf[i] = clampf(ping * env * 0.30, -1.0, 1.0)
	return _make_wav(buf)


## Warm smithy leather bellows rush + glowing charcoal flare for smelting (165ms).
static func _build_furnace_bellows() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 6427
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cutoff := lerpf(0.14, 0.36, sin(PI * u))
		lp = lp * (1.0 - cutoff) + white * cutoff
		var air := (lp - hp_prev * 0.72) * sin(PI * u) * exp(-u * 0.65) * 0.58
		hp_prev = lp
		var hearth := sin(TAU * lerpf(98.0, 142.0, u) * t) * sin(PI * u) * 0.22
		var ember := 0.0
		if t >= 0.055:
			var te := t - 0.055
			ember = sin(TAU * 1580.0 * te) * exp(-te * 190.0) * minf(1.0, te * 1800.0) * 0.22
		buf[i] = clampf(air + hearth + ember, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Ceramic oil flask clink + gentle simmering herb-oil pour (180ms).
static func _build_oil_brew() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.180)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 9719
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.66 + white * 0.34
		var bp := lp - hp_prev * 0.85
		hp_prev = lp
		# Warm stoneware flask tap at 0ms
		var clink := (
			sin(TAU * 1180.0 * t) * 0.52
			+ sin(TAU * 2120.0 * t) * exp(-t * 48.0) * 0.32
		) * exp(-t * 42.0) * minf(1.0, t * 2200.0) * 0.36
		# Soft bubbling oil glug (two gentle rising pitches)
		var b1 := 0.0
		if t >= 0.028:
			var t1 := t - 0.028
			var f1 := lerpf(320.0, 540.0, clampf(t1 * 18.0, 0.0, 1.0))
			b1 = sin(TAU * f1 * t1) * exp(-t1 * 34.0) * minf(1.0, t1 * 650.0) * 0.30
		var b2 := 0.0
		if t >= 0.078:
			var t2 := t - 0.078
			var f2 := lerpf(420.0, 690.0, clampf(t2 * 18.0, 0.0, 1.0))
			b2 = sin(TAU * f2 * t2) * exp(-t2 * 30.0) * minf(1.0, t2 * 650.0) * 0.26
		var shimmer := bp * sin(PI * clampf((t - 0.020) / 0.145, 0.0, 1.0)) * 0.16 if t >= 0.020 else 0.0
		buf[i] = clampf(clink + b1 + b2 + shimmer, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Light cold-iron hammer tap on anvil horn for medallion & tool selection (64ms).
static func _build_anvil_tink() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.064)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4817
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var hit := noise * exp(-t * 640.0) * 0.22
		var tink := (
			sin(TAU * 1920.0 * t) * 0.50
			+ sin(TAU * 2980.0 * t) * exp(-t * 48.0) * 0.32
			+ sin(TAU * 4320.0 * t) * exp(-t * 72.0) * 0.18
		) * exp(-t * 46.0) * minf(1.0, t * 2400.0) * 0.34
		buf[i] = clampf(tink + hit, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Crisp wooden soroban (Japanese abacus) bead double clack for tally/price selection (48ms).
static func _build_abacus_clack() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.048)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7129
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var c1 := (sin(TAU * 1380.0 * t) * 0.62 + sin(TAU * 2240.0 * t) * 0.30 + noise * 0.20) * exp(-t * 210.0) * minf(1.0, t * 2800.0)
		var c2 := 0.0
		if t >= 0.014:
			var t2 := t - 0.014
			c2 = (sin(TAU * 1640.0 * t2) * 0.56 + sin(TAU * 2680.0 * t2) * 0.24 + noise * 0.16) * exp(-t2 * 230.0) * minf(1.0, t2 * 2800.0)
		buf[i] = clampf((c1 * 0.38 + c2 * 0.32), -1.0, 1.0)
	return _make_wav(buf)


## Delicate brass suzu merchant bell shimmer for restocking daily goods (155ms).
static func _build_lucky_bell() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.155)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var b1 := (sin(TAU * 2180.0 * t) * 0.45 + sin(TAU * 3290.0 * t) * 0.32 + sin(TAU * 4620.0 * t) * 0.18) * exp(-t * 28.0) * minf(1.0, t * 1800.0)
		var b2 := 0.0
		if t >= 0.042:
			var t2 := t - 0.042
			b2 = (sin(TAU * 2460.0 * t2) * 0.42 + sin(TAU * 3710.0 * t2) * 0.28 + sin(TAU * 5180.0 * t2) * 0.15) * exp(-t2 * 24.0) * minf(1.0, t2 * 1800.0)
		buf[i] = clampf((b1 * 0.30 + b2 * 0.28), -1.0, 1.0)
	return _make_wav(buf)


## Warm paulownia chest brass clasp & soft wood lid settle (82ms).
static func _build_chest_latch() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.082)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 5189
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var brass := (sin(TAU * 1480.0 * t) * 0.42 + sin(TAU * 2960.0 * t) * 0.22) * exp(-t * 140.0) * minf(1.0, t * 2400.0)
		var thud := 0.0
		if t >= 0.018:
			var t2 := t - 0.018
			thud = (sin(TAU * 210.0 * t2) * 0.65 + noise * 0.18) * exp(-t2 * 75.0) * minf(1.0, t2 * 1600.0)
		buf[i] = clampf(brass * 0.28 + thud * 0.36, -1.0, 1.0)
	return _make_wav(buf)


## Crisp glazed celadon porcelain tap for curio inspection & placement (78ms).
static func _build_porcelain_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.078)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 8231
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var click := noise * exp(-t * 920.0) * 0.16
		var ring := (
			sin(TAU * 2340.0 * t) * 0.48
			+ sin(TAU * 3680.0 * t) * exp(-t * 52.0) * 0.30
			+ sin(TAU * 5420.0 * t) * exp(-t * 88.0) * 0.14
		) * exp(-t * 42.0) * minf(1.0, t * 2600.0) * 0.34
		buf[i] = clampf(click + ring, -1.0, 1.0)
	return _make_wav(buf)


## Soft dyed-silk & braided cord rustle for keepsakes and gift boxes (95ms).
static func _build_silk_rustle() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.095)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var prev := 0.0
	var seed_val := 4157
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.58 + white * 0.42
		var hp := lp - prev * 0.84
		prev = lp
		var env := sin(PI * u) * exp(-u * 0.85)
		var shimmer := sin(TAU * 1860.0 * t) * exp(-t * 68.0) * 0.08
		buf[i] = clampf(hp * env * 0.52 + shimmer, -1.0, 1.0)
	return _make_wav(buf)


## Delicate granular golden-sand flow for flipping sandglass or sprinkling temper sand (165ms).
static func _build_sand_pour() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var prev := 0.0
	var seed_val := 6197
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.44 + white * 0.56
		var bp := lp - prev * 0.88
		prev = lp
		var grain := 0.65 + 0.35 * sin(TAU * 42.0 * t)
		var env := sin(PI * u) * exp(-u * 0.55)
		var glass := sin(TAU * 1720.0 * t) * exp(-t * 64.0) * minf(1.0, t * 1800.0) * 0.16
		buf[i] = clampf(bp * env * grain * 0.48 + glass, -1.0, 1.0)
	return _make_wav(buf)


## Warm incense match spark + distant temple bronze overtone (210ms).
static func _build_incense_ignite() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.210)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 3181
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + white * 0.38
		var spark := lp * exp(-t * 58.0) * minf(1.0, t * 1600.0) * 0.24
		var chime := 0.0
		if t >= 0.025:
			var tc := t - 0.025
			chime = (
				sin(TAU * 988.0 * tc) * 0.46
				+ sin(TAU * 1976.0 * tc) * exp(-tc * 22.0) * 0.22
				+ sin(TAU * 2964.0 * tc) * exp(-tc * 36.0) * 0.10
			) * exp(-tc * 13.0) * minf(1.0, tc * 900.0) * 0.28
		buf[i] = clampf(spark + chime, -1.0, 1.0)
	return _make_wav(buf)


## Drawstring cloth pouch cinch + muffled bronze coin clink for consignment arming (105ms).
static func _build_pouch_cinch() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.105)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 9043
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.70 + white * 0.30
		var cloth := lp * sin(PI * u) * 0.26
		var coin1 := 0.0
		if t >= 0.024:
			var t1 := t - 0.024
			coin1 = (sin(TAU * 2680.0 * t1) * 0.48 + sin(TAU * 4120.0 * t1) * 0.24) * exp(-t1 * 62.0) * minf(1.0, t1 * 2400.0) * 0.26
		var coin2 := 0.0
		if t >= 0.052:
			var t2 := t - 0.052
			coin2 = (sin(TAU * 2940.0 * t2) * 0.44 + sin(TAU * 4480.0 * t2) * 0.20) * exp(-t2 * 56.0) * minf(1.0, t2 * 2400.0) * 0.22
		buf[i] = clampf(cloth + coin1 + coin2, -1.0, 1.0)
	return _make_wav(buf)


## Subtle warm oil-lamp wick crackle & flame bloom when tapping the desk lamp (110ms).
static func _build_lamp_wick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.110)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 2749
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.78 + white * 0.22
		var bloom := (lp * 0.34 + sin(TAU * lerpf(160.0, 240.0, u) * t) * 0.20) * sin(PI * u) * exp(-u * 0.6)
		var snap := white * exp(-t * 380.0) * 0.22
		buf[i] = clampf(bloom + snap, -1.0, 1.0)
	return _make_wav(buf)


## Multi-layer ceramic/wood pickup tap when lifting a shop item off a cedar shelf (56ms).
static func _build_shop_pick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.056)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3141
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var env := minf(1.0, t * 3600.0)
		var wood_cavity := sin(TAU * (310.0 - 45.0 * t) * t) * exp(-t * 115.0) * 0.34
		var ceramic := (sin(TAU * 890.0 * t) * 0.44 + sin(TAU * 1510.0 * t) * 0.24 + sin(TAU * 2340.0 * t) * 0.14) * exp(-t * 135.0)
		var brush := (noise - lp) * exp(-t * 190.0) * 0.18
		buf[i] = clampf((wood_cavity + ceramic + brush) * env * 0.44, -1.0, 1.0)
	return _make_wav(buf)


## Tactile velvet-lined urushi lacquer tray settle with subtle secondary micro-settle (82ms).
static func _build_shop_place() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.082)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 6283
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.78 + noise * 0.22
		var cavity := (sin(TAU * (168.0 - 30.0 * t) * t) * 0.62 + sin(TAU * 318.0 * t) * 0.26 + sin(TAU * 610.0 * t) * 0.12) * exp(-t * 74.0) * minf(1.0, t * 2600.0)
		var felt := lp * exp(-t * 110.0) * 0.22
		var settle := 0.0
		if t >= 0.022:
			var t2 := t - 0.022
			settle = (sin(TAU * 245.0 * t2) * 0.34 + sin(TAU * 520.0 * t2) * 0.14) * exp(-t2 * 130.0) * minf(1.0, t2 * 2400.0)
		buf[i] = clampf((cavity + felt + settle * 0.55) * 0.48, -1.0, 1.0)
	return _make_wav(buf)


## Brass balance scale fulcrum ping & twin delicate hanging chain settles (165ms).
static func _build_shop_scale_tip() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var beat := 0.88 + 0.12 * sin(TAU * 9.0 * t)
		var p1 := (sin(TAU * 1820.0 * t) * 0.42 + sin(TAU * 2895.0 * t) * 0.28 + sin(TAU * 4420.0 * t) * 0.16) * beat * exp(-t * 32.0) * minf(1.0, t * 2400.0)
		var p2 := 0.0
		if t >= 0.028:
			var t2 := t - 0.028
			p2 = (sin(TAU * 3140.0 * t2) * 0.36 + sin(TAU * 4710.0 * t2) * 0.20) * exp(-t2 * 38.0) * minf(1.0, t2 * 2600.0)
		var p3 := 0.0
		if t >= 0.064:
			var t3 := t - 0.064
			p3 = (sin(TAU * 2460.0 * t3) * 0.26 + sin(TAU * 3920.0 * t3) * 0.15) * exp(-t3 * 30.0) * minf(1.0, t3 * 2200.0)
		buf[i] = clampf((p1 * 0.30 + p2 * 0.22 + p3 * 0.18), -1.0, 1.0)
	return _make_wav(buf)


## Six staggered antique koban gold coins tumbling into a hollow cedar Zenibako (290ms).
static func _build_shop_coin_cascade() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.290)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var strikes := [
		[0.000, 2610.0, 0.32],
		[0.028, 2940.0, 0.29],
		[0.058, 3290.0, 0.27],
		[0.094, 2760.0, 0.25],
		[0.136, 3480.0, 0.22],
		[0.178, 3110.0, 0.19],
	]
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		for st in strikes:
			var dt := t - float(st[0])
			if dt >= 0.0:
				var f1 := float(st[1])
				var amp := float(st[2])
				var env := minf(1.0, dt * 3200.0)
				# Inharmonic brass/gold disc partials + hollow wooden box landing thump
				var metal := (
					sin(TAU * f1 * dt) * 0.48
					+ sin(TAU * (f1 * 1.48) * dt) * 0.28
					+ sin(TAU * (f1 * 2.13) * dt) * 0.16
					+ sin(TAU * (f1 * 2.89) * dt) * 0.08
				) * exp(-dt * 28.0)
				var box_thump := sin(TAU * 212.0 * dt) * exp(-dt * 120.0) * 0.22
				s += (metal + box_thump) * env * amp
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


## Whisper-soft spherical bronze Suzu bell shimmer with natural beating decay (185ms).
static func _build_shop_bell_brush() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.185)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 5501
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var beat := 0.84 + 0.16 * sin(TAU * 5.6 * t)
		var chime := (
			sin(TAU * 2420.0 * t) * 0.42
			+ sin(TAU * 3690.0 * t) * 0.28
			+ sin(TAU * 5210.0 * t) * 0.18
			+ sin(TAU * 6840.0 * t) * 0.10
		) * beat * exp(-t * 19.0) * minf(1.0, t * 1800.0)
		var silk := noise * exp(-t * 85.0) * 0.05
		buf[i] = clampf(chime * 0.28 + silk, -1.0, 1.0)
	return _make_wav(buf)


## Dual-phase indigo cotton furoshiki cloth rustle for wrapping deals or turning bundle pages (155ms).
static func _build_shop_wrap_cloth() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.155)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9173
	var lp1 := 0.0
	var lp2 := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp1 = lp1 * 0.65 + noise * 0.35
		lp2 = lp2 * 0.86 + lp1 * 0.14
		var bp := lp1 - lp2
		var p1 := sin(PI * clampf(t / 0.088, 0.0, 1.0)) * exp(-t * 10.0) if t < 0.088 else 0.0
		var p2 := sin(PI * clampf((t - 0.062) / 0.093, 0.0, 1.0)) * exp(-(t - 0.062) * 14.0) * 0.78 if t >= 0.062 else 0.0
		buf[i] = clampf(bp * (p1 + p2) * 0.56, -1.0, 1.0)
	return _make_wav(buf)


## Hollow cedar Zenibako double knuckle-knock with subtle iron latch rattle (125ms).
static func _build_shop_shortage_knock() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.125)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7717
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var k1 := (sin(TAU * 228.0 * t) * 0.58 + sin(TAU * 452.0 * t) * 0.26 + sin(TAU * 780.0 * t) * 0.10 + noise * 0.08) * exp(-t * 78.0) * minf(1.0, t * 2800.0)
		var k2 := 0.0
		if t >= 0.046:
			var t2 := t - 0.046
			k2 = (sin(TAU * 204.0 * t2) * 0.56 + sin(TAU * 418.0 * t2) * 0.24 + sin(TAU * 710.0 * t2) * 0.10) * exp(-t2 * 76.0) * minf(1.0, t2 * 2800.0)
		buf[i] = clampf((k1 * 0.44 + k2 * 0.38), -1.0, 1.0)
	return _make_wav(buf)


## Wooden andon desk lantern cedar latch + gentle wick flare/puff toggle (110ms).
static func _build_lantern_flick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.110)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 8231
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cut := lerpf(0.18, 0.42, sin(PI * u))
		lp = lp * (1.0 - cut) + white * cut
		var bp := lp - hp * 0.78
		hp = lp
		var wood_tick := (sin(TAU * 365.0 * t) * 0.65 + sin(TAU * 790.0 * t) * 0.25) * exp(-t * 165.0) * minf(1.0, t * 2600.0) * 0.30
		var flame_whoosh := bp * sin(PI * u) * exp(-u * 0.78) * 0.44
		var spark := 0.0
		if t >= 0.014:
			var ts := t - 0.014
			spark = (sin(TAU * 1920.0 * ts) * 0.6 + sin(TAU * 3140.0 * ts) * 0.4) * exp(-ts * 195.0) * 0.14
		buf[i] = clampf(wood_tick + flame_whoosh + spark, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Light antique brass magnifying loupe lifted from leather desk mat (72ms).
static func _build_loupe_pick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.072)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 3917
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var leather := lp * exp(-t * 145.0) * minf(1.0, t * 900.0) * 0.16
		var rim := (
			sin(TAU * 1620.0 * t) * 0.44
			+ sin(TAU * 2790.0 * t) * exp(-t * 48.0) * 0.32
			+ sin(TAU * 4180.0 * t) * exp(-t * 82.0) * 0.18
		) * exp(-t * 44.0) * minf(1.0, t * 2400.0) * 0.34
		buf[i] = clampf(rim + leather, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Brass loupe gently set down on desk felt & walnut wood (84ms).
static func _build_loupe_put() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.084)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 4153
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.68 + noise * 0.32
		var thud := sin(TAU * lerpf(232.0, 126.0, minf(1.0, t * 34.0)) * t) * exp(-t * 82.0) * minf(1.0, t * 2100.0) * 0.38
		var brass := 0.0
		if t >= 0.009:
			var tb := t - 0.009
			brass = (sin(TAU * 1460.0 * tb) * 0.46 + sin(TAU * 2540.0 * tb) * 0.26 + sin(TAU * 3720.0 * tb) * 0.14) * exp(-tb * 70.0) * minf(1.0, tb * 2200.0) * 0.25
		buf[i] = clampf(thud + brass + lp * exp(-t * 360.0) * 0.14, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Soft handmade washi corner friction while dragging page edge (84ms).
static func _build_page_drag() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.084)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 6073
	for i in count:
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cut := lerpf(0.36, 0.56, sin(PI * u))
		lp = lp * (1.0 - cut) + white * cut
		var bp := lp - hp * 0.84
		hp = lp
		buf[i] = clampf(bp * sin(PI * u) * 0.36, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Silk bookmark ribbon pull & gentle taut snap-back against book spine (120ms).
static func _build_ribbon_pull() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.120)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 9311
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.48 + white * 0.52
		var silk := (lp - hp * 0.87) * sin(PI * u) * 0.32
		hp = lp
		var snap := 0.0
		if t >= 0.050:
			var ts := t - 0.050
			snap = (sin(TAU * lerpf(520.0, 310.0, minf(1.0, ts * 24.0)) * ts) * 0.72 + sin(TAU * 980.0 * ts) * exp(-ts * 120.0) * 0.28) * exp(-ts * 68.0) * minf(1.0, ts * 2000.0) * 0.25
		buf[i] = clampf(silk + snap, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Multi-grain dry charcoal & ink-rubbing dust brush over stone specimen print (145ms).
static func _build_rubbing_dust() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.145)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 5519
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.42 + white * 0.58
		var grains := 0.65 + 0.22 * sin(TAU * 31.0 * t) + 0.13 * cos(TAU * 53.0 * t + 0.9)
		var grit := (lp - hp * 0.72) * sin(PI * u) * grains * 0.32
		hp = lp
		buf[i] = clampf(grit, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Crisp translucent mulberry-washi margin slip gliding out with delicate fold settle (105ms).
static func _build_slip_slide() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.105)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 7817
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cutoff := lerpf(0.28, 0.60, sin(PI * u))
		lp = lp * (1.0 - cutoff) + white * cutoff
		var paper := (lp - hp * 0.85) * sin(PI * u) * 0.39
		hp = lp
		var crease := sin(TAU * 760.0 * t) * exp(-t * 155.0) * 0.12 if t < 0.024 else 0.0
		var settle := 0.0
		if t >= 0.068:
			var ts := t - 0.068
			settle = sin(TAU * 510.0 * ts) * exp(-ts * 170.0) * 0.10
		buf[i] = clampf(paper + crease + settle, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Antique celadon porcelain vermilion paste dip + crisp boxwood hanko chop press (118ms).
static func _build_seal_dip() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.118)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 6197
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.64 + white * 0.36
		# Soft porcelain rim clink + paste press at 0ms.
		var clink := (sin(TAU * 1340.0 * t) * 0.42 + sin(TAU * 2680.0 * t) * 0.24) * exp(-t * 95.0) * minf(1.0, t * 2400.0) * 0.26
		# Weighted wooden hanko stamp thud onto washi paper at 34ms.
		var stamp := 0.0
		if t >= 0.034:
			var ts := t - 0.034
			var freq := lerpf(212.0, 108.0, minf(1.0, ts * 28.0))
			stamp = (sin(TAU * freq * ts) * 0.72 + sin(TAU * 465.0 * ts) * exp(-ts * 140.0) * 0.24 + lp * exp(-ts * 420.0) * 0.22) * exp(-ts * 68.0) * minf(1.0, ts * 2000.0) * 0.48
		buf[i] = clampf(clink + stamp, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))
