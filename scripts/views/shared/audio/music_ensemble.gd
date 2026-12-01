extends Node
## Stereo chamber & adaptive Japanese orchestral battle ensemble.
## Zero external audio files: synthesizes each register once on a worker thread,
## transposes cleanly on playback, and shapes stereo room depth.

const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const RATE := 22050
const INV_RATE := 1.0 / 22050.0
const DRUMS := {"D": &"taiko", "t": &"tsuzumi", "r": &"rim", "R": &"rim", "w": &"wood", "m": &"gong", "s": &"suzu"}
const BATTLE_DRUMS := {"D": &"taiko", "T": &"floor_tom", "n": &"field_snare", "r": &"rim", "t": &"tsuzumi"}
const BATTLE_DRUM_LEVELS := {"D": -16.5, "T": -20.5, "n": -22.5, "r": -25.5, "t": -21.5}
const SUSTAINED := [&"bamboo", &"sho", &"bowed", &"horn", &"organ", &"cello", &"shakuhachi"]
const PANS := {
	&"koto": -0.44, &"biwa": -0.36, &"harp": -0.50, &"shamisen": -0.42, &"spiccato": -0.28,
	&"piano": -0.16, &"cello": -0.08, &"taiko": 0.0, &"floor_tom": -0.22,
	&"organ": 0.14, &"field_snare": 0.24, &"rim": 0.26, &"tsuzumi": 0.18,
	&"bamboo": 0.31, &"shakuhachi": 0.34, &"sho": 0.36, &"bowed": 0.38, &"horn": 0.30,
	&"wood": -0.34, &"suzu": 0.48, &"shaker": 0.44, &"cymbal": 0.36, &"gong": 0.0,
}

var samples := {}
var _players: Array[AudioStreamPlayer] = []
var _gain := 1.0


func _ready() -> void:
	for i in 24:
		var player := AudioStreamPlayer.new()
		player.bus = AudioService.resolve_bus(AudioService.BUS_BGM)
		add_child(player)
		_players.append(player)


func silence() -> void:
	for player in _players:
		player.stop()


func set_mix(gain: float) -> void:
	_gain = gain
	for player in _players:
		mix_voice(player, gain)


static func play_voice(player: AudioStreamPlayer, sample: AudioStream, db: float, gain: float) -> void:
	player.stream = sample
	player.set_meta(&"music_note_db", db)
	player.volume_db = db + linear_to_db(maxf(gain, 0.0001))
	player.play()


static func mix_voice(player: AudioStreamPlayer, gain: float) -> void:
	if player.playing:
		player.volume_db = float(player.get_meta(&"music_note_db")) + linear_to_db(maxf(gain, 0.0001))


static func arrange(score: Dictionary, section_bar: int, phrase: int, beat: int, quiet: bool, gain: float, emit_note: Callable) -> void:
	var root := int(score.roots[phrase])
	var third := int(score.thirds[phrase])
	var bridge := section_bar >= 8 and section_bar < 12
	var reprise := section_bar >= 12
	var arp := int(score.arpeggio[beat])
	if arp >= 0 and (not quiet or beat % 2 == 0) and (not bridge or beat % 2 == 0):
		var intervals := [0, third, 7, 12]
		emit_note.call(score.strings, root + 12 + int(intervals[arp]), 0.7, -21.0 + gain + (1.5 if reprise else 0.0))
	if beat == 0 and (section_bar % 4 == 0 or (reprise and section_bar != 15)):
		var pad: StringName = &"bowed" if score.reply == &"sho" else &"sho"
		emit_note.call(pad, root + 7, 1.6, -25.0 + gain)
		if reprise and not quiet:
			emit_note.call(pad, root + 12 + third, 1.6, -28.0 + gain)
	if bridge or (section_bar % 2 == 1 and not quiet):
		var answer: Array = score.answers[(section_bar / 2) % 2]
		var pitch := int(answer[beat])
		if pitch > 0:
			var cells := 1
			while beat + cells < answer.size() and answer[beat + cells] == -1:
				cells += 1
			emit_note.call(score.reply, pitch, cells * 30.0 / float(score.bpm), gain + (-16.5 if bridge else -21.0))
	var hit: String = score.rhythm[beat]
	if DRUMS.has(hit) and (not quiet or beat == 0):
		var db := -17.5 if hit in ["D", "R"] else -23.5
		emit_note.call(DRUMS[hit], 60, 0.5, db + gain)


## 5-tier adaptive battle orchestration.
## Preserves exact quiet-mode thinning ([piano, cello] on non-downbeat beats),
## boss gong entry, and climax recognizability while scaling layers smoothly
## with intensity, peril/advantage, wave progress, and long-fight breathing cycles.
static func arrange_battle(
	score: Dictionary, bar: int, beat: int, quiet: bool, gain: float, emit_note: Callable,
	boss_entry := false, climax := false, state := {}
) -> void:
	var intensity := float(state.get("intensity", 1.0 if climax else (0.78 if bar >= 12 else 0.65)))
	var peril := bool(state.get("peril", false))
	var advantage := bool(state.get("advantage", false))
	var cycle := int(state.get("cycle", 0))
	var breathe := bool(state.get("breathe", false)) and not climax and not boss_entry
	var region := int(state.get("region", -1))
	var lift_db := lerpf(-2.0, 2.2, clampf(intensity, 0.0, 1.0))

	# Layer 0a: Core Piano Motif (thinned briefly during long-fight breathing drop-outs)
	var piano: int = score.piano[bar][beat]
	if piano > 0 and (not breathe or beat in [0, 4]):
		var accent := -18.0 if beat in [0, 4] else -20.5
		var tied: bool = beat < 7 and score.piano[bar][beat + 1] == -1
		var motif_note := piano + (12 if climax and cycle >= 1 and piano <= 74 else 0)
		emit_note.call(&"piano", motif_note, 0.65 if tied else 0.3, accent + gain + (1.8 if climax else 0.0))

	# Layer 0b: Cello Low-End Pulse (always anchors harmonic root motion)
	var bass: int = score.bass[bar][beat]
	if bass > 0 and (not quiet or beat % 2 == 0):
		var bass_db := (-19.5 if beat == 0 else -21.5) + gain + (1.2 if climax else 0.0)
		emit_note.call(&"cello", bass, 0.62 if beat == 0 else 0.3, bass_db)

	# Layer 0c: War Drums & Boss Entrance Gong
	if boss_entry:
		emit_note.call(&"gong", 60, 1.5, -16.0 + gain)
		if not quiet:
			emit_note.call(&"cymbal", 60, 1.2, -25.0 + gain)
	elif not quiet or beat == 0:
		var hit: String = score.drums[bar][beat]
		if BATTLE_DRUMS.has(hit):
			if not breathe or hit in ["D", "t"]:
				var fill_bar := (bar % 4 == 3) and beat >= 5
				var drum_boost := (1.5 if fill_bar else 0.0) + (1.4 if climax else 0.0) + lift_db * 0.45
				emit_note.call(BATTLE_DRUMS[hit], 60, 0.5, gain + float(BATTLE_DRUM_LEVELS[hit]) + drum_boost)
		# Urgent off-beat shaker/sasara pulse in high intensity or peril (never when quiet!)
		if not quiet and not breathe and (climax or intensity >= 0.52 or peril) and beat % 2 == 1:
			emit_note.call(&"shaker", 60, 0.25, -28.5 + gain + (2.0 if climax else 0.0))
		# Phrase-turn cymbal accent on 4-bar peaks & climax downbeats
		if not quiet and not breathe and beat == 0 and (climax and bar % 4 == 0 or (intensity >= 0.80 and bar in [4, 8, 12])):
			emit_note.call(&"cymbal", 60, 1.2, -25.5 + gain)

	# Layer 1: Driving Shamisen & Spiccato Tactical Motor (strictly gated by not quiet!)
	if not quiet and not breathe and score.has("ostinato"):
		var ost: int = score.ostinato[bar][beat]
		if ost > 0 and (climax or intensity >= 0.20 or bar >= 2):
			# Shamisen carries urgent Japanese plucked 8th-note drive
			var shami_on := climax or intensity >= 0.48 or beat in [0, 2, 3, 4, 6, 7]
			if shami_on:
				var shami_note := ost + (12 if (climax or (cycle % 2 == 1 and beat % 2 == 0)) and ost < 64 else 0)
				var shami_db := (-22.0 if beat in [0, 4] else -25.0) + gain + lift_db * 0.65
				emit_note.call(&"shamisen", shami_note, 0.28, shami_db)
			# Spiccato short bowed strings lock into 8th/quarter pulse for orchestral weight
			var spic_on := climax or (intensity >= 0.62) or (intensity >= 0.34 and beat % 2 == 0)
			if spic_on:
				var spic_db := (-24.5 if beat % 2 == 0 else -27.0) + gain + lift_db * 0.55
				emit_note.call(&"spiccato", ost, 0.25, spic_db)

	# Layer 2: Warm Dark Organ / Harmonium Harmonic Bed
	if beat == 0 or (beat == 4 and (climax or bar >= 8 or intensity >= 0.60) and not quiet):
		var chord: Array = score.organ[bar]
		emit_note.call(&"organ", chord[0], 0.66, -26.5 + gain)
		emit_note.call(&"organ", chord[1], 0.66, -29.0 + gain)
		if not quiet:
			emit_note.call(&"organ", chord[2], 0.66, -30.5 + gain)

	# Layer 3 & 4: Adaptive Counter-Melody (Bowed Strings / Shakuhachi / War Horn)
	var answer: int = score.answer[bar][beat]
	if answer > 0 and (not quiet or (climax and beat == 0)):
		var tied: bool = beat < 7 and score.answer[bar][beat + 1] == -1
		var gate := 0.66 if tied else 0.34
		var voice := &"bowed"
		if climax or bar >= 12:
			voice = &"horn"
		elif peril or breathe or (cycle % 2 == 1 and bar < 12) or (region in [2, 3, 5, 6, 7] and bar >= 4 and bar < 8):
			voice = &"shakuhachi"
		elif advantage and bar >= 8:
			voice = &"horn"
		var ans_db := (-20.0 if climax else -22.5) + gain + lift_db * 0.4
		emit_note.call(voice, answer, gate, ans_db)
		# Layer 4 Peak Double: unison Bowed Strings an octave above Horn in Climax or high-intensity Boss!
		if not quiet and (climax or (bar >= 12 and intensity >= 0.78)) and voice == &"horn" and beat in [0, 4]:
			emit_note.call(&"bowed", answer + 12, gate, -25.0 + gain)


static func battle_rest_tones(score: Dictionary, bar: int, emit_note: Callable) -> void:
	emit_note.call(&"cello", score.bass[bar][0], 0.66, -28.0)
	emit_note.call(&"organ", score.organ[bar][0], 0.66, -32.5)
	emit_note.call(&"taiko", 60, 0.5, -29.0)


static func sample_spec(voice: StringName, note: int, gate: float) -> Vector2i:
	var base := roundi(note / 6.0) * 6
	var length := 2 if gate > 1.1 else (1 if gate > 0.54 else 0)
	if voice not in SUSTAINED and voice != &"piano":
		length = 0
	return Vector2i(base, length)


func play_note(voice: StringName, note: int, gate: float, db: float) -> void:
	var spec := sample_spec(voice, note, gate)
	if not samples.has(voice) or not samples[voice].has(spec):
		return
	for player in _players:
		if not player.playing:
			player.pitch_scale = pow(2.0, (note - spec.x) / 12.0)
			play_voice(player, samples[voice][spec], db, _gain)
			return
	# Voice stealing fallback: steal the quietest active voice if all 24 slots are busy
	var victim: AudioStreamPlayer = _players[0]
	for player in _players:
		if player.volume_db < victim.volume_db:
			victim = player
	victim.pitch_scale = pow(2.0, (note - spec.x) / 12.0)
	play_voice(victim, samples[voice][spec], db, _gain)


## In-place Direct Form II Transposed biquad filter pass for rich physical instrument timbres.
static func _filter_buffer(buf: PackedFloat32Array, mode: String, fc: float, q: float) -> void:
	var c := Foley.biquad_coeffs(mode, fc, q)
	var b0 := c[0]
	var b1 := c[1]
	var b2 := c[2]
	var a1 := c[3]
	var a2 := c[4]
	var z1 := 0.0
	var z2 := 0.0
	for i in buf.size():
		var x := buf[i]
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		buf[i] = y


static func _sample(voice: StringName, note: int, length: int) -> AudioStreamWAV:
	var hz := 440.0 * pow(2.0, (note - 69) / 12.0)
	var sustained := voice in SUSTAINED
	var gate := float([0.31, 0.67, 1.55][length])
	var seconds := gate + 0.28 if sustained else 0.90
	if voice == &"piano":
		seconds = gate + 0.22
	elif voice in [&"shamisen", &"spiccato"]:
		seconds = 0.44
	elif voice in [&"shaker", &"rim", &"wood"]:
		seconds = 0.22
	elif voice == &"gong":
		seconds = 1.85
	elif voice == &"cymbal":
		seconds = 1.25
	var dry := PackedFloat32Array()
	dry.resize(roundi(seconds * RATE))
	var seed_value := 3701 + String(voice).hash() + note * 17
	var breath := 0.0
	var filter_mode := ""
	var filter_fc := 2000.0
	var filter_q := 0.85

	for i in dry.size():
		var t := float(i) * INV_RATE
		var p := TAU * hz * t
		seed_value = (seed_value * 1664525 + 1013904223) & 0xffffffff
		var white := float(seed_value) / 2147483648.0 - 1.0
		breath = 0.64 * breath + 0.36 * white
		var v := 0.0
		match voice:
			&"koto":
				var shimmer := 0.22 * sin(2.006 * p) * exp(-5.5 * t)
				v = (sin(p) + 0.45 * sin(1.0035 * p) + 0.46 * sin(2.002 * p) * exp(-7.0 * t) + shimmer + 0.26 * sin(3.0 * p) * exp(-11.0 * t)) * exp(-3.6 * t)
			&"biwa":
				var snap := p + 0.9 * (1.0 - exp(-36.0 * t))
				v = (sin(snap) + 0.48 * sin(2.0 * snap) + 0.43 * sin(4.0 * snap) * exp(-8.0 * t) + breath * exp(-24.0 * t)) * exp(-6.0 * t)
			&"shamisen":
				# Authentic Japanese Shamisen sawari buzz + sharp bachi plectrum slap
				var bend := p + 0.42 * (1.0 - exp(-48.0 * t))
				var sawari := sin(bend) + 0.62 * sin(2.003 * bend) + 0.44 * sin(3.009 * bend) * exp(-4.5 * t) \
					+ 0.28 * sin(4.018 * bend) * exp(-7.5 * t) + 0.16 * sin(5.03 * bend) * exp(-11.0 * t)
				var bachi := white * 0.72 * exp(-120.0 * t)
				v = (sawari * exp(-5.8 * t) + bachi) * 0.76
				filter_mode = "lp"
				filter_fc = clampf(hz * 6.5, 1800.0, 6200.0)
				filter_q = 1.05
			&"spiccato":
				# Tight, biting orchestral spiccato string stroke (urgency motor)
				var rosin := white * 0.55 * exp(-78.0 * t)
				var body := 0.75 * sin(p) + 0.52 * sin(2.0 * p) * exp(-3.5 * t) + 0.34 * sin(3.0 * p) * exp(-6.0 * t) \
					+ 0.22 * sin(4.0 * p) * exp(-9.0 * t) + 0.12 * sin(5.0 * p) * exp(-12.0 * t)
				v = (body * exp(-8.5 * t) + rosin) * 0.78
				filter_mode = "lp"
				filter_fc = clampf(hz * 5.2, 1400.0, 4800.0)
				filter_q = 1.1
			&"harp":
				v = (sin(p) + 0.36 * sin(2.0 * p) * exp(-2.8 * t) + 0.16 * sin(3.0 * p) * exp(-5.0 * t) + 0.08 * sin(4.0 * p) * exp(-9.0 * t)) * exp(-3.0 * t)
			&"bamboo":
				var flute := p + 0.11 * sin(28.0 * t) + 0.32 * exp(-24.0 * t)
				v = sin(flute) + 0.20 * sin(2.0 * flute) + 0.06 * sin(3.0 * flute) + 0.18 * breath
			&"shakuhachi":
				# Expressive Japanese Shakuhachi: meri pitch-scoop onset + warm breathy tube
				var vib := 0.14 * sin(TAU * 5.4 * t) * smoothstep(0.08, 0.28, t)
				var scoop := -0.45 * exp(-22.0 * t)
				var ph := p + vib + scoop
				var air_burst := white * (0.48 * exp(-14.0 * t) + 0.22)
				v = (0.78 * sin(ph) + 0.24 * sin(2.0 * ph) + 0.18 * sin(3.0 * ph) + 0.08 * sin(5.0 * ph) + air_burst * 0.55) * 0.78
				filter_mode = "bp"
				filter_fc = clampf(hz * 1.65, 620.0, 3400.0)
				filter_q = 0.72
			&"sho":
				v = 0.62 * sin(p) + 0.42 * sin(1.004 * p) + 0.29 * sin(3.0 * p) + 0.12 * sin(5.0 * p)
			&"bowed":
				# Lush dramatic string section (detuned chorus + resonant warmth)
				var vib := 0.18 * sin(TAU * 5.8 * t) * smoothstep(0.06, 0.22, t)
				var p1 := p + vib
				var p2 := p * 1.0028 - vib * 0.4
				var s1 := 0.72 * sin(p1) + 0.44 * sin(2.0 * p1) + 0.28 * sin(3.0 * p1) + 0.16 * sin(4.0 * p1) + 0.09 * sin(5.0 * p1)
				var s2 := 0.58 * sin(p2) + 0.34 * sin(2.0 * p2) + 0.18 * sin(3.0 * p2)
				v = (0.62 * s1 + 0.38 * s2 + 0.10 * breath) * 0.72
				filter_mode = "lp"
				filter_fc = clampf(hz * 4.8, 1600.0, 4600.0)
				filter_q = 0.9
			&"horn":
				# Heroic tense War Horn: brassy upper harmonics bloom after 40ms!
				var bloom := smoothstep(0.015, 0.11, t)
				var swell := 0.82 + 0.18 * sin(TAU * 4.5 * t) * smoothstep(0.12, 0.35, t)
				var p1 := p + 0.04 * exp(-18.0 * t)
				v = (0.76 * sin(p1) + (0.58 + 0.16 * bloom) * sin(2.0 * p1)
					+ (0.34 + 0.22 * bloom) * sin(3.0 * p1)
					+ (0.14 + 0.18 * bloom) * sin(4.0 * p1)
					+ 0.09 * bloom * sin(5.0 * p1) + 0.07 * breath * exp(-20.0 * t)) * swell * 0.68
				filter_mode = "lp"
				filter_fc = clampf(hz * 4.6, 1100.0, 3800.0)
				filter_q = 0.85
			&"piano":
				# Dark chamber grand piano with woody felt hammer & unison shimmer
				var strings := 0.64 * sin(p) + 0.20 * sin(p * 1.0014) + 0.16 * sin(p * 0.9988)
				var partials := 0.44 * sin(p * 2.0015) * exp(-3.8 * t) + 0.26 * sin(p * 3.006) * exp(-7.5 * t) + 0.14 * sin(p * 4.015) * exp(-13.0 * t)
				var hammer := (0.24 * sin(p * 5.02) + 0.22 * white) * exp(-62.0 * t)
				v = (strings + partials + hammer) * exp(-(2.1 + hz * 0.0015) * t) * 0.82
				filter_mode = "lp"
				filter_fc = clampf(hz * 5.8, 1500.0, 5200.0)
				filter_q = 0.78
			&"organ":
				# Warm dark reed/harmonium harmonic pad (filtered smooth, zero harsh buzz)
				v = (0.72 * sin(p) + 0.28 * sin(2.0 * p) + 0.14 * sin(3.0 * p) + 0.06 * sin(4.0 * p)) * 0.76
				filter_mode = "lp"
				filter_fc = clampf(hz * 3.2, 650.0, 2100.0)
				filter_q = 0.75
			&"cello":
				# Deep resonant cello bass with warm low-end weight and bow bite
				var bowed := p + 0.06 * sin(TAU * 4.8 * t) * smoothstep(0.08, 0.25, t)
				var bite := white * 0.24 * exp(-55.0 * t)
				v = (0.86 * sin(bowed) + 0.50 * sin(2.0 * bowed) + 0.30 * sin(3.0 * bowed) + 0.16 * sin(4.0 * bowed) + 0.08 * sin(5.0 * bowed) + bite) * exp(-1.8 * t) * 0.78
				filter_mode = "lp"
				filter_fc = clampf(hz * 4.5, 420.0, 1650.0)
				filter_q = 0.95
			&"taiko":
				# Visceral Odaiko: deep hide skin drop (68->44Hz) + barrel shell + bachi stick slap
				var skin := sin(TAU * 46.0 * t + 3.4 * (1.0 - exp(-26.0 * t))) * exp(-4.8 * t)
				var barrel := 0.46 * sin(TAU * 112.0 * t + 1.4 * (1.0 - exp(-42.0 * t))) * exp(-9.5 * t)
				var slap := white * 0.65 * exp(-72.0 * t)
				v = (skin * 1.15 + barrel + slap) * 0.85
				filter_mode = "lp"
				filter_fc = 860.0
				filter_q = 0.85
			&"floor_tom":
				var tom := sin(TAU * 68.0 * t + 2.8 * (1.0 - exp(-30.0 * t))) * exp(-8.5 * t)
				var rim_body := 0.36 * sin(TAU * 144.0 * t) * exp(-15.0 * t)
				v = (tom + rim_body + white * 0.32 * exp(-85.0 * t)) * 0.86
				filter_mode = "lp"
				filter_fc = 1150.0
				filter_q = 0.85
			&"field_snare":
				# Crisp marching snare: taut drumhead crack + high-passed wire rattle
				var head := (0.48 * sin(TAU * 186.0 * t + 1.5 * (1.0 - exp(-65.0 * t))) + 0.22 * sin(TAU * 314.0 * t)) * exp(-28.0 * t)
				var wires := white * 0.92 * exp(-21.0 * t)
				v = (head + wires) * 0.85
				filter_mode = "hp"
				filter_fc = 520.0
				filter_q = 0.8
			&"tsuzumi":
				# Crisp Japanese hourglass drum pitch-snap
				v = (sin(TAU * 178.0 * t + 5.2 * (1.0 - exp(-48.0 * t))) * exp(-11.5 * t) + 0.42 * white * exp(-48.0 * t)) * 0.90
				filter_mode = "bp"
				filter_fc = 540.0
				filter_q = 0.75
			&"shaker":
				# Crisp Japanese sasara / tactical rhythmic breath pulse
				v = white * exp(-38.0 * t) * 0.90
				filter_mode = "hp"
				filter_fc = 3800.0
				filter_q = 0.9
			&"rim", &"wood":
				var f := 1120.0 if voice == &"rim" else 640.0
				v = (sin(TAU * f * t) + 0.58 * sin(TAU * f * 1.62 * t) + 0.35 * white) * exp(-46.0 * t) * 0.86
			&"gong":
				# Deep shimmering bronze war-gong with slow metallic bloom
				var bloom := smoothstep(0.0, 0.08, t)
				var shimmer := 0.85 + 0.15 * sin(TAU * 6.5 * t)
				var body := sin(TAU * 176.0 * t) * exp(-1.6 * t) \
					+ 0.62 * sin(TAU * 272.0 * t) * exp(-2.1 * t) \
					+ 0.40 * sin(TAU * 428.0 * t) * exp(-2.8 * t) \
					+ 0.26 * sin(TAU * 684.0 * t) * exp(-3.9 * t) \
					+ 0.16 * sin(TAU * 1090.0 * t) * exp(-5.4 * t)
				var splash := white * 0.42 * exp(-14.0 * t)
				v = (body * shimmer * (0.55 + 0.45 * bloom) + splash) * 0.68
				filter_mode = "lp"
				filter_fc = 2900.0
				filter_q = 0.8
			&"cymbal":
				# Restrained crisp bronze cymbal crash for phrase turns & climax peaks
				var metal := sin(TAU * 1240.0 * t) * 0.22 + sin(TAU * 1890.0 * t) * 0.18 + sin(TAU * 2760.0 * t) * 0.15
				v = (white * 0.88 + metal) * exp(-3.6 * t) * 0.65
				filter_mode = "hp"
				filter_fc = 2600.0
				filter_q = 0.85
			&"suzu":
				# Bright layered Kagura / winter sleigh bell shimmer with gentle jingle modulation
				v = (0.82 * sin(TAU * 1820.0 * t) + 0.54 * sin(TAU * 2440.0 * t) + 0.34 * sin(TAU * 3260.0 * t) + 0.18 * sin(TAU * 4410.0 * t)) * (0.72 + 0.28 * sin(58.0 * t)) * exp(-7.2 * t)
		var attack := minf(t * (11.0 if sustained else 650.0), 1.0)
		var tail := 0.26 if sustained else (0.18 if voice == &"piano" else (0.35 if voice in [&"gong", &"cymbal"] else 0.04))
		var release := clampf((seconds - t) / tail, 0.0, 1.0)
		dry[i] = v * attack * release * 0.46

	if not filter_mode.is_empty():
		_filter_buffer(dry, filter_mode, filter_fc, filter_q)

	# Soft analog warmth + 4-tap decorrelated stereo hall early reflections
	var tap_l1 := 373   # ~17ms
	var tap_r1 := 641   # ~29ms
	var tap_l2 := 947   # ~43ms
	var tap_r2 := 1327  # ~60ms
	var total := dry.size() + tap_r2
	var pcm := PackedByteArray()
	pcm.resize(total * 4)
	var pan := float(PANS.get(voice, 0.0))
	var gl := sqrt(0.5 - pan * 0.5)
	var gr := sqrt(0.5 + pan * 0.5)
	var wet := 0.16 if sustained or voice in [&"gong", &"cymbal", &"piano", &"taiko"] else 0.11
	for i in total:
		var direct := dry[i] if i < dry.size() else 0.0
		var left := direct * gl
		var right := direct * gr
		if i >= tap_l1 and i - tap_l1 < dry.size():
			left += dry[i - tap_l1] * wet
		if i >= tap_r1 and i - tap_r1 < dry.size():
			right += dry[i - tap_r1] * wet * 0.92
		if i >= tap_l2 and i - tap_l2 < dry.size():
			left += dry[i - tap_l2] * wet * 0.55
		if i >= tap_r2 and i - tap_r2 < dry.size():
			right += dry[i - tap_r2] * wet * 0.48
		left = tanh(left * 1.15) * 0.94
		right = tanh(right * 1.15) * 0.94
		pcm.encode_s16(i * 4, roundi(clampf(left, -1.0, 1.0) * 32767.0))
		pcm.encode_s16(i * 4 + 2, roundi(clampf(right, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	wav.data = pcm
	return wav
