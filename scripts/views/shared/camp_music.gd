extends Node
## Shared BGM sequencer. Both scores advance independently during a crossfade.
const Scores := preload("res://scripts/views/shared/music_scores.gd")
const Foley := preload("res://scripts/views/shared/procedural_foley.gd")
const RATE := Foley.RATE
const Ensemble := preload("res://scripts/views/shared/music_ensemble.gd")
const TweenSlots := preload("res://scripts/views/shared/tween_slots.gd")
const FORM := [0, 1, 0, 2, 1, 2, 0, 3, 2, 1, 2, 3, 0, 2, 1, 3]
const CROSSFADE_SECONDS := 1.25
const FADE_IN_SECONDS := 0.65


class Playback extends Node:
	var id := ""
	var step := 0
	var voice := 0
	var gain := 0.0
	var score := {}
	var notes := {}
	var timer := Timer.new()
	var ensemble := Ensemble.new()
	var lead: Array[AudioStreamPlayer] = []
	var bass: Array[AudioStreamPlayer] = []

	func _ready() -> void:
		timer.ignore_time_scale = true
		add_child(timer)
		add_child(ensemble)
		for i in 3:
			lead.append(_make_player())
			bass.append(_make_player())

	func _make_player() -> AudioStreamPlayer:
		var player := AudioStreamPlayer.new()
		player.bus = AudioService.resolve_bus(AudioService.BUS_BGM)
		add_child(player)
		return player

	func set_mix(value: float) -> void:
		gain = value
		ensemble.set_mix(value)
		for player in lead:
			Ensemble.mix_voice(player, value)
		for player in bass:
			Ensemble.mix_voice(player, value)

	func stop() -> void:
		timer.stop()
		ensemble.silence()
		for player in lead + bass:
			player.stop()
		id = ""
		score = {}
		notes = {}


var track_id := "dock" # Requested score, independent of the players currently audible.
var step: int:
	get:
		return _active.step if _active != null else int(_positions.get(track_id, 0))
	set(value):
		if _active != null:
			_active.step = value
		else:
			_positions[track_id] = value
var night := false
var fighting := false
var restrained := false
var _positions := {}
var _scores_ready := {}
var _sample_bank := {}
var _audible := false
var _loading := ""
var _worker := Thread.new()
var _route_moving := Callable()
var _lanes: Array[Playback] = []
var _active: Playback
var _outgoing: Playback
var _mixing := false
var _incoming_start := 0.0
var _outgoing_start := 0.0
var _finished_track := ""


func _ready() -> void:
	for i in 2:
		var lane := Playback.new()
		_lanes.append(lane)
		add_child(lane)
		lane.timer.timeout.connect(_advance.bind(lane))


func set_context(audible: bool, dark: bool, battle: bool, reduced: bool, location := "dock", route_moving := Callable()) -> void:
	night = dark
	fighting = battle
	restrained = reduced
	var next := "battle" if battle else location
	if not Scores.TRACKS.has(next):
		next = ""
	if next != track_id:
		_finished_track = ""
	track_id = next
	_route_moving = route_moving
	if not audible or DisplayServer.get_name() == "headless":
		if _audible:
			_suspend()
		_audible = false
		return
	_audible = true
	_request_playback()


func _suspend() -> void:
	TweenSlots.kill_tween(self, &"bgm_mix")
	_release(_outgoing)
	_release(_active)
	_active = null
	_outgoing = null
	_mixing = false


func _request_playback(at_beat := false) -> void:
	if not _audible:
		return
	var desired := "" if track_id == _finished_track else track_id
	if desired.is_empty():
		if _active != null and not _mixing:
			_transition_to("")
		return
	if _active != null and (_active.id == desired or (_route_moving.is_valid() and _route_moving.call())):
		return
	if not _scores_ready.has(desired):
		if _loading.is_empty():
			_loading = desired
			if _worker.start(_prepare.bind(desired, _sample_bank.duplicate(true))) != OK:
				_loading = ""
		return
	if _active == null or (not _mixing and (at_beat or _active.timer.is_stopped())):
		_transition_to(desired)


func _transition_to(id: String) -> void:
	if _active != null:
		_outgoing = _active
	_active = null
	_mixing = true
	_incoming_start = 0.0
	_outgoing_start = _outgoing.gain if _outgoing != null else 0.0
	if not id.is_empty():
		if _outgoing != null and _outgoing.id == id and not _outgoing.timer.is_stopped():
			_active = _outgoing
			_outgoing = null
			_incoming_start = _active.gain
		else:
			var lane := _lanes[1] if _outgoing == _lanes[0] else _lanes[0]
			_active = lane
			lane.id = id
			lane.step = int(_positions.get(id, 0))
			lane.voice = 0
			lane.score = Scores.TRACKS[id]
			lane.notes = _scores_ready[id]
			lane.set_mix(0.0)
			lane.timer.start(30.0 / float(lane.score.bpm))
			_play_beat(lane)

	var duration := FADE_IN_SECONDS if _outgoing == null else CROSSFADE_SECONDS
	var mix := TweenSlots.restart_tween(self, &"bgm_mix")
	mix.set_ignore_time_scale(true)
	mix.tween_method(_mix, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	mix.finished.connect(_finish_transition, CONNECT_ONE_SHOT)


func _mix(fraction: float) -> void:
	var angle := fraction * PI * 0.5
	if _outgoing != null:
		_outgoing.set_mix(_outgoing_start * cos(angle))
	if _active != null:
		_active.set_mix(lerpf(_incoming_start, 1.0, sin(angle)))


func _finish_transition() -> void:
	_release(_outgoing)
	_outgoing = null
	_mixing = false
	_request_playback()
	if not _mixing and _active != null and _active.timer.is_stopped():
		_transition_to("")


func _release(lane: Playback) -> void:
	if lane == null:
		return
	_positions[lane.id] = lane.step
	lane.stop()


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
	_sample_bank = bank.samples
	for lane in _lanes:
		lane.ensemble.samples = _sample_bank
	_loading = ""
	_request_playback()

func _exit_tree() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()

static func _note_length(melody: Array, beat: int) -> int:
	var length := 1
	while beat + length < melody.size() and melody[beat + length] == -1:
		length += 1
	return length

func _advance(lane: Playback) -> void:
	if lane == _active:
		_request_playback(true)
	_play_beat(lane)


func _play_beat(lane: Playback) -> void:
	var score := lane.score
	var beats: int = score.bass.size()
	var loop_length := beats * FORM.size()
	if lane.step >= loop_length:
		lane.step = 0
		if not bool(score.get("loop", true)):
			_positions[lane.id] = 0
			lane.timer.stop()
			if lane == _active:
				if lane.id == track_id:
					_finished_track = lane.id
				if not _mixing:
					_transition_to("")
			return

	var beat := lane.step % beats
	var section_bar := lane.step / beats
	var bar: int = FORM[section_bar]
	var melody: Array = score.bars[bar]
	var note := int(melody[beat])
	if night and lane.id == "dock":
		if beat % 2 == 1:
			note = 0
		elif note >= 67:
			note -= 12
	var quiet_night := night and lane.id != "battle"
	var gain := -3.0 if quiet_night else 0.0
	if note > 0 and (section_bar < 8 or section_bar >= 12 or beat == 0):
		var length := _note_length(melody, beat)
		var key := "%s/%d/%d" % [score.voice, note, length]
		Ensemble.play_voice(lane.lead[lane.voice], lane.notes[key], -17.0 + gain, lane.gain)
	var interval := int(score.bass[beat])
	if interval >= 0:
		var key := "bass/%d/1" % (int(score.roots[bar]) + interval)
		Ensemble.play_voice(lane.bass[lane.voice], lane.notes[key], -22.0 + gain, lane.gain)
	Ensemble.arrange(score, section_bar, bar, beat, restrained or quiet_night, gain, lane.ensemble.play_note)
	lane.voice = (lane.voice + 1) % lane.lead.size()
	lane.step += 1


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
