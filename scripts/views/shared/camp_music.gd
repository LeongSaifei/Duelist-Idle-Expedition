extends Node
## One transport for both windows. Each phrase spans sixteen half beats.
const RATE := 22050
const PHRASES := [
	[62, 0, 69, 67, 0, 0, 0, 0, 50, 0, 57, 0, 0, 0, 0, 0],
	[64, 0, 67, 0, 69, 0, 0, 0, 55, 0, 52, 0, 0, 0, 0, 0],
	[69, 0, 74, 0, 71, 69, 0, 0, 57, 0, 62, 0, 0, 0, 0, 0],
	[67, 0, 64, 62, 0, 0, 0, 0, 50, 0, 0, 0, 0, 0, 0, 0],
]
const FORM := [0, 1, 0, 2, 3, 1, 2, 3]
var step := 0
var night := false
var fighting := false
var restrained := false
var transport := Timer.new()
var strings: Array[AudioStreamPlayer] = []
var percussion := AudioStreamPlayer.new()
var _notes := {}
var _voice := 0

func _ready() -> void:
	transport.wait_time = 0.38
	add_child(transport)
	transport.timeout.connect(_advance)
	for i in 4:
		var player := AudioStreamPlayer.new()
		player.bus = AudioService.resolve_bus(AudioService.BUS_BGM)
		add_child(player)
		strings.append(player)
	percussion.bus = AudioService.resolve_bus(AudioService.BUS_BGM)
	add_child(percussion)

func set_context(audible: bool, dark: bool, battle: bool, reduced: bool) -> void:
	night = dark
	if fighting and not battle:
		percussion.stop()
	fighting = battle
	restrained = reduced
	if audible and DisplayServer.get_name() != "headless":
		if transport.is_stopped():
			transport.start()
	elif not transport.is_stopped():
		transport.stop()
		percussion.stop()
		for player in strings:
			player.stop()

func _advance() -> void:
	var beat := step % 16
	var phrase: Array = PHRASES[FORM[(step / 16) % FORM.size()]]
	var note := int(phrase[beat])
	if night and (beat % 2 == 1 or beat == 10):
		note = 0
	if night and note >= 67:
		note -= 12
	if fighting and beat in [6, 14] and not restrained:
		note = 50
	if note > 0:
		var short_note := fighting and beat >= 6
		var key := note + (128 if short_note else 0)
		if not _notes.has(key):
			_notes[key] = pluck(note, short_note)
		var player := strings[_voice]
		_voice = (_voice + 1) % strings.size()
		player.stream = _notes[key]
		player.volume_db = -22.0 if night or beat >= 8 else -19.0
		player.play()
	if fighting and (beat == 0 or (beat == 8 and not restrained)):
		if percussion.stream == null:
			percussion.stream = preload("res://scripts/views/shared/ui_audio.gd")._build_wave_drum()
		percussion.volume_db = -24.0
		percussion.play()
	step = (step + 1) % (FORM.size() * 16)

static func pluck(note: int, short_note: bool) -> AudioStreamWAV:
	var duration := 0.33 if short_note else 1.5
	var freq := 440.0 * pow(2.0, (note - 69) / 12.0)
	var buf := PackedFloat32Array()
	buf.resize(roundi(RATE * duration))
	for i in buf.size():
		var t := float(i) / RATE
		var phase := TAU * freq * t
		var body := sin(phase) + 0.19 * sin(phase * 1.003)
		var string := 0.44 * sin(phase * 2.001) + 0.21 * sin(phase * 3.008)
		var env := minf(1.0, t * 380.0) * exp(-t * 5.0 / duration) * minf(1.0, (duration - t) * 60.0)
		buf[i] = 0.40 * env * (body + string * exp(-t * 10.0))
	return preload("res://scripts/views/shared/ui_audio.gd")._make_wav(buf)
