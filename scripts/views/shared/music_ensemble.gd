extends Node
## Stereo chamber ensemble. Sample each register once, transpose on playback.
const RATE := 22050
const DRUMS := {"D": &"taiko", "t": &"tsuzumi", "r": &"rim", "R": &"rim", "w": &"wood", "m": &"gong", "s": &"suzu"}
const BATTLE_DRUMS := {"D": &"taiko", "T": &"floor_tom", "n": &"field_snare", "r": &"rim", "t": &"tsuzumi"}
const BATTLE_DRUM_LEVELS := {"D": -18.5, "T": -23.0, "n": -26.0, "r": -28.0, "t": -25.0}
const SUSTAINED := [&"bamboo", &"sho", &"bowed", &"horn", &"organ", &"cello"]
const PANS := {&"koto": -0.44, &"biwa": -0.36, &"harp": -0.50, &"bamboo": 0.31, &"sho": 0.36, &"bowed": 0.42, &"horn": 0.26, &"wood": -0.34, &"suzu": 0.48, &"rim": 0.25,
	&"piano": -0.19, &"organ": 0.16, &"cello": -0.09, &"floor_tom": -0.24, &"field_snare": 0.19}
var samples := {}
var _players: Array[AudioStreamPlayer] = []
var _gain := 1.0

func _ready() -> void:
	for i in 16:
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

static func arrange_battle(score: Dictionary, bar: int, beat: int, quiet: bool, gain: float, emit_note: Callable, boss_entry := false, climax := false) -> void:
	var piano: int = score.piano[bar][beat]
	if piano > 0:
		var accent := -19.0 if beat in [0, 4] else -21.5
		var tied: bool = beat < 7 and score.piano[bar][beat + 1] == -1
		emit_note.call(&"piano", piano, 0.65 if tied else 0.3, accent + gain + (1.5 if climax else 0.0))
	var bass: int = score.bass[bar][beat]
	if bass > 0 and (not quiet or beat % 2 == 0):
		emit_note.call(&"cello", bass, 0.3, -22.0 + gain)

	if boss_entry:
		emit_note.call(&"gong", 60, 0.5, -18.0 + gain)
	elif not quiet or beat == 0:
		var hit: String = score.drums[bar][beat]
		if BATTLE_DRUMS.has(hit):
			emit_note.call(BATTLE_DRUMS[hit], 60, 0.5, gain + float(BATTLE_DRUM_LEVELS[hit]))

	if beat == 0 or (beat == 4 and (climax or bar >= 8) and not quiet):
		var chord: Array = score.organ[bar]
		emit_note.call(&"organ", chord[0], 0.66, -27.0 + gain)
		emit_note.call(&"organ", chord[1], 0.66, -30.0 + gain)
		if not quiet:
			emit_note.call(&"organ", chord[2], 0.66, -31.0 + gain)

	var answer: int = score.answer[bar][beat]
	if answer > 0 and (not quiet or (climax and beat == 0)):
		var voice := &"horn" if climax or bar >= 12 else &"bowed"
		var tied: bool = beat < 7 and score.answer[bar][beat + 1] == -1
		emit_note.call(voice, answer, 0.6 if tied else 0.3, (-22.5 if climax else -24.5) + gain)


static func battle_rest_tones(score: Dictionary, bar: int, emit_note: Callable) -> void:
	emit_note.call(&"cello", score.bass[bar][0], 0.3, -30.0)
	emit_note.call(&"organ", score.organ[bar][0], 0.66, -34.0)


static func sample_spec(voice: StringName, note: int, gate: float) -> Vector2i:
	var base := roundi(note / 6.0) * 6
	var length := 2 if gate > 1.1 else (1 if gate > 0.54 else 0)
	if voice not in SUSTAINED and voice != &"piano":
		length = 0
	return Vector2i(base, length)

func play_note(voice: StringName, note: int, gate: float, db: float) -> void:
	var spec := sample_spec(voice, note, gate)
	for player in _players:
		if not player.playing:
			player.pitch_scale = pow(2.0, (note - spec.x) / 12.0)
			play_voice(player, samples[voice][spec], db, _gain)
			return

static func _sample(voice: StringName, note: int, length: int) -> AudioStreamWAV:
	var hz := 440.0 * pow(2.0, (note - 69) / 12.0)
	var sustained := voice in SUSTAINED
	var gate := float([0.31, 0.67, 1.55][length])
	var seconds := gate + 0.23 if sustained else 0.85
	if voice == &"piano":
		seconds = gate + 0.17
	var dry := PackedFloat32Array()
	dry.resize(roundi(seconds * RATE))
	var seed_value := 3701
	var breath := 0.0
	for i in dry.size():
		var t := float(i) / RATE
		var p := TAU * hz * t
		seed_value = (seed_value * 1664525 + 1013904223) & 0xffffffff
		breath = 0.66 * breath + 0.34 * (float(seed_value) / 2147483648.0 - 1.0)
		var v := 0.0
		match voice:
			&"koto":
				var shimmer := 0.22 * sin(2.006 * p) * exp(-5.5 * t)
				v = (sin(p) + 0.45*sin(1.0035*p) + 0.46*sin(2.002*p)*exp(-7*t) + shimmer + 0.26*sin(3*p)*exp(-11*t)) * exp(-3.6*t)
			&"biwa":
				var snap := p + 0.9*(1-exp(-36*t))
				v = (sin(snap) + 0.48*sin(2*snap) + 0.43*sin(4*snap)*exp(-8*t) + breath*exp(-24*t)) * exp(-6*t)
			&"harp":
				v = (sin(p) + 0.36*sin(2*p)*exp(-2.8*t) + 0.16*sin(3*p)*exp(-5.0*t) + 0.08*sin(4*p)*exp(-9.0*t)) * exp(-3.0*t)
			&"bamboo":
				var flute := p + 0.11*sin(28*t) + 0.32*exp(-24*t)
				v = sin(flute) + 0.20*sin(2*flute) + 0.06*sin(3*flute) + 0.18*breath
			&"sho":
				v = 0.62*sin(p) + 0.42*sin(1.003*p) + 0.27*sin(3*p) + 0.11*sin(5*p)
			&"bowed":
				var bow := p + 0.18*sin(30*t)
				v = sin(bow) + 0.44*sin(2*bow) + 0.26*sin(3*bow) + 0.11*sin(5*bow) + 0.07*breath
			&"horn":
				v = sin(p) + 0.55*sin(2*p) + 0.22*sin(3*p) + 0.12*sin(4*p)
			&"piano":
				var strings := 0.66 * sin(p) + 0.19 * sin(p * 1.0016) + 0.15 * sin(p * 0.9987)
				var partials := 0.48 * sin(p * 2.002) * exp(-4.0*t) + 0.30 * sin(p * 3.008) * exp(-8.0*t)
				var hammer := (0.22 * sin(p * 4.018) + 0.14 * breath) * exp(-48.0*t)
				v = (strings + partials + hammer) * exp(-(2.3 + hz * 0.0018) * t)
			&"organ":
				v = 0.65 * sin(p) + 0.23 * sin(2*p) + 0.13 * sin(3*p) + 0.07 * sin(4*p) + 0.045 * sin(6*p)
			&"cello":
				var bowed := p + 0.08 * sin(30.0*t)
				v = (0.78*sin(bowed) + 0.43*sin(2*bowed) + 0.32*sin(3*bowed) + 0.12*sin(4*bowed) + 0.05*breath) * exp(-2.2*t)
			&"taiko":
				v = sin(TAU*61*t + 3.0*(1-exp(-33*t)))*exp(-6*t) + 0.43*sin(TAU*138*t)*exp(-11*t) + breath*exp(-40*t)
			&"tsuzumi":
				v = sin(TAU*202*t + 4.5*(1-exp(-53*t)))*exp(-14*t) + 0.6*breath*exp(-30*t)
			&"floor_tom":
				v = sin(TAU*83*t + 2.7*(1-exp(-32*t)))*exp(-11*t) + 0.31*sin(TAU*153*t)*exp(-17*t) + 0.18*breath*exp(-55*t)
			&"field_snare":
				v = 0.55*breath*exp(-27*t) + 0.22*sin(TAU*188*t)*exp(-35*t) + 0.12*sin(TAU*311*t)*exp(-44*t)
			&"rim", &"wood":
				var f := 1050.0 if voice == &"rim" else 640.0
				v = (sin(TAU*f*t) + 0.57*sin(TAU*f*1.61*t) + breath)*exp(-42*t)
			&"gong":
				v = (sin(TAU*320*t) + 0.55*sin(TAU*477*t) + 0.21*sin(TAU*858*t))*exp(-4.6*t)
			&"suzu":
				# Bright layered Kagura / winter sleigh bell shimmer with gentle jingle modulation
				v = (0.82*sin(TAU*1820*t) + 0.54*sin(TAU*2440*t) + 0.34*sin(TAU*3260*t) + 0.18*sin(TAU*4410*t))*(0.72 + 0.28*sin(58*t))*exp(-7.2*t)
		var attack := minf(t * (9.0 if sustained else 600.0), 1.0)
		var tail := 0.23 if sustained else (0.15 if voice == &"piano" else 0.05)
		var release := clampf((seconds-t) / tail, 0.0, 1.0)
		dry[i] = v * attack * release * 0.42
	var pcm := PackedByteArray()
	var delay_l := 397
	var delay_r := 683
	var delay_l2 := 1129
	var delay_r2 := 1481
	pcm.resize((dry.size() + delay_r2) * 4)
	var pan := float(PANS.get(voice, 0.0))
	for i in dry.size() + delay_r2:
		var direct := dry[i] if i < dry.size() else 0.0
		var left := direct * sqrt(0.5 - pan * 0.5)
		var right := direct * sqrt(0.5 + pan * 0.5)
		if i >= delay_l and i - delay_l < dry.size():
			left += dry[i - delay_l] * 0.10
		if i >= delay_r and i - delay_r < dry.size():
			right += dry[i - delay_r] * 0.12
		if i >= delay_l2 and i - delay_l2 < dry.size():
			left += dry[i - delay_l2] * 0.055
		if i >= delay_r2 and i - delay_r2 < dry.size():
			right += dry[i - delay_r2] * 0.05
		pcm.encode_s16(i*4, roundi(clampf(left, -1, 1) * 32767))
		pcm.encode_s16(i*4+2, roundi(clampf(right, -1, 1) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	wav.data = pcm
	return wav
