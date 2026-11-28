extends Node
## One sequencer shared by all windows. Each location remembers its place in its own score.
const Scores := preload("res://scripts/views/shared/music_scores.gd")
const Foley := preload("res://scripts/views/shared/procedural_foley.gd")
const RATE := Foley.RATE
const FORM := [0, 1, 0, 2, 1, 2, 0, 3]
const DRUMS := {
	"battle": [0, 3, 4, 6],
	"pvp": [0, 4],
	"forge": [0, 3, 6],
	"region_8": [0, 4],
	"region_9": [0],
}

var track_id := "dock"
var step := 0
var night := false
var fighting := false
var restrained := false
@onready var transport := Timer.new()
var _lead: Array[AudioStreamPlayer] = []
var _bass: Array[AudioStreamPlayer] = []
var _percussion: AudioStreamPlayer
var _positions := {}
var _notes := {}
var _voice := 0

func _ready() -> void:
	add_child(transport)
	transport.timeout.connect(_advance)
	for i in 3:
		_lead.append(_player())
		_bass.append(_player())
	_percussion = _player()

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
		_percussion.stop()
		# Let the last notes decay across the cut; the new melody starts on the next pulse.
		_notes.clear()
	if audible and DisplayServer.get_name() != "headless":
		if transport.is_stopped():
			transport.start(30.0 / float(Scores.TRACKS[track_id].bpm))
	else:
		transport.stop()
		_percussion.stop()
		for player in _lead:
			if player.playing: player.stop()
		for player in _bass:
			if player.playing: player.stop()

func _advance() -> void:
	var score: Dictionary = Scores.TRACKS[track_id]
	var beats: int = score.bass.size()
	var beat := step % beats
	var bar: int = FORM[(step / beats) % FORM.size()]
	var melody: Array = score.bars[bar]
	var note := int(melody[beat])
	if night and track_id == "dock":
		if beat % 2 == 1:
			note = 0
		elif note >= 67:
			note -= 12
	var gain := -3.0 if night and not fighting else 0.0
	if note > 0:
		var length := 1
		while beat + length < beats and melody[beat + length] == -1:
			length += 1
		_sound(_lead[_voice], score.voice, note, length, -17.0 + gain)
	var interval := int(score.bass[beat])
	if interval >= 0:
		_sound(_bass[_voice], &"bass", int(score.roots[bar]) + interval, 1, -22.0 + gain)
	if DRUMS.has(track_id) and beat in DRUMS[track_id] and (not restrained or beat == 0):
		if _percussion.stream == null:
			_percussion.stream = preload("res://scripts/views/shared/ui_audio.gd")._build_wave_drum()
		_percussion.volume_db = -18.5 if fighting and beat == 0 else -23.0
		_percussion.play()
	_voice = (_voice + 1) % _lead.size()
	step = (step + 1) % (beats * FORM.size())

func _sound(player: AudioStreamPlayer, voice: StringName, note: int, length: int, db: float) -> void:
	var key := "%s/%d/%d" % [voice, note, length]
	if not _notes.has(key):
		var seconds := length * 30.0 / float(Scores.TRACKS[track_id].bpm)
		_notes[key] = _tone(voice, note, seconds)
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
