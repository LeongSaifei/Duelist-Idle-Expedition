extends Node
## One sequencer shared by all windows. Each location remembers its place in its own score.
const Scores := preload("res://scripts/views/shared/music_scores.gd")
const Foley := preload("res://scripts/views/shared/procedural_foley.gd")
const RATE := Foley.RATE
const Ensemble := preload("res://scripts/views/shared/music_ensemble.gd")
const FORM := [0, 1, 0, 2, 1, 2, 0, 3, 2, 1, 2, 3, 0, 2, 1, 3]

var track_id := "dock"
var step := 0
var night := false
var fighting := false
var restrained := false
@onready var transport := Timer.new()
var _lead: Array[AudioStreamPlayer] = []
var _bass: Array[AudioStreamPlayer] = []
var _ensemble := Ensemble.new()
var _positions := {}
var _notes := {}
var _scores_ready := {}
var _audible := false
var _loading := ""
var _worker := Thread.new()
var _voice := 0

func _ready() -> void:
	add_child(transport)
	transport.timeout.connect(_advance)
	for i in 3:
		_lead.append(_player())
		_bass.append(_player())
	add_child(_ensemble)

func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = AudioService.resolve_bus(AudioService.BUS_BGM)
	add_child(player)
	return player

func set_context(audible: bool, dark: bool, battle: bool, reduced: bool, location := "dock") -> void:
	night = dark
	fighting = battle
	restrained = reduced
	var next := "battle" if battle else location
	if not Scores.TRACKS.has(next):
		next = "dock"
	if next != track_id:
		_positions[track_id] = step
		track_id = next
		step = int(_positions.get(track_id, 0))
		transport.stop()
		_ensemble.silence()
		# Let the last notes decay across the cut; the new melody starts on the next pulse.
	_audible = audible and DisplayServer.get_name() != "headless"
	if _audible:
		_start_when_ready()
	else:
		transport.stop()
		_ensemble.silence()
		for player in _lead:
			if player.playing: player.stop()
		for player in _bass:
			if player.playing: player.stop()

func _start_when_ready() -> void:
	if not _audible or not transport.is_stopped():
		return
	if _scores_ready.has(track_id):
		_notes = _scores_ready[track_id]
		transport.start(30.0 / float(Scores.TRACKS[track_id].bpm))
	elif _loading.is_empty():
		_loading = track_id
		_worker.start(_prepare.bind(track_id, _ensemble.samples.duplicate(true)))

func _prepare(id: String, samples: Dictionary) -> Dictionary:
	var score: Dictionary = Scores.TRACKS[id]
	var notes := {}
	var pulse_seconds := 30.0 / float(score.bpm)
	var collect := func(voice: StringName, note: int, gate: float, _db: float):
		var spec := Ensemble.sample_spec(voice, note, gate)
		if not samples.has(voice):
			samples[voice] = {}
		if not samples[voice].has(spec):
			samples[voice][spec] = Ensemble._sample(voice, spec.x, spec.y)
	for section_bar in FORM.size():
		var phrase: int = FORM[section_bar]
		var melody: Array = score.bars[phrase]
		for beat in melody.size():
			Ensemble.arrange(score, section_bar, phrase, beat, false, 0.0, collect)
			var note := int(melody[beat])
			if note > 0:
				var length := _note_length(melody, beat)
				_cache_tone(notes, score.voice, note, length, pulse_seconds)
				if id == "dock" and note >= 67:
					_cache_tone(notes, score.voice, note-12, length, pulse_seconds)
			if score.bass[beat] >= 0:
				_cache_tone(notes, &"bass", score.roots[phrase] + score.bass[beat], 1, pulse_seconds)
	_preparation_done.call_deferred()
	return {"samples": samples, "notes": notes}

static func _cache_tone(notes: Dictionary, voice: StringName, note: int, length: int, seconds: float) -> void:
	var key := "%s/%d/%d" % [voice, note, length]
	if not notes.has(key):
		notes[key] = _tone(voice, note, length * seconds)

func _preparation_done() -> void:
	if not _worker.is_started():
		return
	var bank: Dictionary = _worker.wait_to_finish()
	_scores_ready[_loading] = bank.notes
	_ensemble.samples = bank.samples
	_loading = ""
	_start_when_ready()

func _exit_tree() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()

static func _note_length(melody: Array, beat: int) -> int:
	var length := 1
	while beat + length < melody.size() and melody[beat + length] == -1:
		length += 1
	return length

func _advance() -> void:
	var score: Dictionary = Scores.TRACKS[track_id]
	var beats: int = score.bass.size()
	var beat := step % beats
	var section_bar := (step / beats) % FORM.size()
	var bar: int = FORM[section_bar]
	var melody: Array = score.bars[bar]
	var note := int(melody[beat])
	if night and track_id == "dock":
		if beat % 2 == 1:
			note = 0
		elif note >= 67:
			note -= 12
	var gain := -3.0 if night and not fighting else 0.0
	if note > 0 and (section_bar < 8 or section_bar >= 12 or beat == 0):
		var length := _note_length(melody, beat)
		_sound(_lead[_voice], score.voice, note, length, -17.0 + gain)
	var interval := int(score.bass[beat])
	if interval >= 0:
		_sound(_bass[_voice], &"bass", int(score.roots[bar]) + interval, 1, -22.0 + gain)
	Ensemble.arrange(score, section_bar, bar, beat, restrained or (night and not fighting), gain, _ensemble.play_note)
	_voice = (_voice + 1) % _lead.size()
	step = (step + 1) % (beats * FORM.size())

func _sound(player: AudioStreamPlayer, voice: StringName, note: int, length: int, db: float) -> void:
	var key := "%s/%d/%d" % [voice, note, length]
	player.stream = _notes[key]
	player.volume_db = db
	player.play()

static func _tone(voice: StringName, note: int, gate: float) -> AudioStreamWAV:
	var frequency := 440.0 * pow(2.0, (note - 69) / 12.0)
	var sustained := voice in [&"reed", &"horn"]
	var release := 0.55 if voice == &"bell" else 0.13
	var buf := PackedFloat32Array()
	buf.resize(roundi((gate + release) * RATE))
	for i in buf.size():
		var t := float(i) / RATE
		var phase := TAU * frequency * t
		var attack := minf(1.0, t * (18.0 if sustained else 400.0))
		var tail := clampf(1.0 - (t - gate) / release, 0.0, 1.0)
		var tone := 0.0
		match voice:
			&"reed":
				var breath := phase + 0.065 * sin(TAU * 4.7 * t) + 0.11 * exp(-t * 25.0)
				tone = (sin(breath) + 0.24 * sin(2.0 * breath) + 0.10 * sin(3.0 * breath)) * (0.86 + 0.14 * exp(-t * 4.0))
			&"horn":
				tone = (sin(phase) + 0.45 * sin(phase * 2.0) + 0.22 * sin(phase * 3.0)) * (0.8 + 0.2 * sin(TAU * 1.2 * t))
			&"bell":
				tone = sin(phase) * exp(-2.5*t) + 0.42 * sin(phase*2.72) * exp(-6.0*t) + 0.16 * sin(phase*5.13) * exp(-11.0*t)
			&"mallet":
				tone = sin(phase) * exp(-7.5*t) + 0.48 * sin(phase*3.98) * exp(-21.0*t)
			&"snap":
				tone = (sin(phase) + 0.55*sin(phase*2.0) + 0.28*sin(phase*4.01)) * exp(-9.0*t)
			&"bass":
				tone = (sin(phase) + 0.32*sin(phase*2.0)) * exp(-4.6*t)
			_:
				tone = (sin(phase) + 0.19*sin(phase*1.003) + 0.50*sin(phase*2.001)*exp(-9.0*t)) * exp(-4.0*t)
		buf[i] = 0.40 * tone * attack * tail * tail
	return Foley.make_wav(buf)
