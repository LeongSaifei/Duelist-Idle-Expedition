extends Node
## Shared BGM sequencer. Both scores advance independently during a crossfade.
const Scores := preload("res://scripts/views/shared/audio/music_scores.gd")
const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const RATE := Foley.RATE
const Ensemble := preload("res://scripts/views/shared/audio/music_ensemble.gd")
const TweenSlots := preload("res://scripts/views/shared/rendering/tween_slots.gd")
const FORM := [0, 1, 0, 2, 1, 2, 0, 3, 2, 1, 2, 3, 0, 2, 1, 3]
const CROSSFADE_SECONDS := 1.25
const FADE_IN_SECONDS := 0.65
const BATTLE_LEVEL := 0.5
const BATTLE_CROSSFADE_SECONDS := 0.62
const BATTLE_ENTRY_GAIN := 0.42
const SETTLEMENT_HOLD_MS := 460
const BOSS_BAR := 12
enum BattlePhrase { ENGAGE, REST, BOSS, CLIMAX }


class Playback extends Node:
	var id := ""
	var step := 0
	var voice := 0
	var gain := 0.0
	var attention := 1.0
	var rest_gain := 1.0
	var wave_key := ""
	var phrase := BattlePhrase.ENGAGE
	var played_pickup := false
	var climax_pending := false
	var battle_bars := 0
	var battle_cycle := 0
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
		ensemble.set_mix(output_gain())
		for player in lead:
			Ensemble.mix_voice(player, output_gain())
		for player in bass:
			Ensemble.mix_voice(player, output_gain())

	func output_gain() -> float:
		var score_level := BATTLE_LEVEL if id == "battle" else 1.0
		return gain * attention * rest_gain * score_level

	func set_resting(value: bool) -> void:
		timer.paused = value
		rest_gain = 0.35 if value else 1.0
		set_mix(gain)

	func stop() -> void:
		timer.paused = false
		timer.stop()
		ensemble.silence()
		for player in lead + bass:
			player.stop()
		id = ""
		wave_key = ""
		phrase = BattlePhrase.ENGAGE
		played_pickup = false
		climax_pending = false
		battle_bars = 0
		battle_cycle = 0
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
var occasion_id := ""
var weather_mood := "clear" # "clear" | "gentle_wet" | "storm" | "snow_still" | "celestial"
var _positions := {}
var _scores_ready := {}
var _sample_bank := {}
var _audible := false
var _loading := ""
var _worker_task_id := -1
var _worker_result := {}
var _route_moving := Callable()
var _lanes: Array[Playback] = []
var _active: Playback
var _outgoing: Playback
var _mixing := false
var _incoming_start := 0.0
var _outgoing_start := 0.0
var _finished_track := ""
var _attention := 1.0
var _battle_paused := false
var _battle_cue := {}
var _settlement_hold_until := 0
var battle_mix_probe := Callable()


func _ready() -> void:
	for i in 2:
		var lane := Playback.new()
		_lanes.append(lane)
		add_child(lane)
		lane.timer.timeout.connect(_advance.bind(lane))


func set_context(audible: bool, dark: bool, battle: bool, reduced: bool, location := "dock", route_moving := Callable(), battle_paused := false, battle_cue := {}, active_occasion := "", active_weather_mood := "clear") -> void:
	night = dark
	fighting = battle
	restrained = reduced
	occasion_id = active_occasion
	weather_mood = active_weather_mood if active_weather_mood in ["clear", "gentle_wet", "storm", "snow_still", "celestial"] else "clear"
	var next := "battle" if battle else location
	if next == "dock" and not active_occasion.is_empty():
		var fest_track := Scores.occasion_track(active_occasion)
		if not fest_track.is_empty():
			next = fest_track
	if not Scores.TRACKS.has(next):
		next = ""
	if next != track_id:
		_finished_track = ""
	track_id = next
	_route_moving = route_moving
	if not battle_cue.get("settling", false):
		_settlement_hold_until = 0
	elif not _battle_cue.get("settling", false) and _active != null and _active.id == "battle":
		_settlement_hold_until = Time.get_ticks_msec() + SETTLEMENT_HOLD_MS
	_battle_cue = battle_cue
	var pause_score := battle and battle_paused
	if pause_score != _battle_paused:
		_battle_paused = pause_score
		for lane in _lanes:
			lane.set_resting(lane.id == "battle" and _battle_paused)
	if not audible or DisplayServer.get_name() == "headless":
		if _audible:
			_suspend()
		_audible = false
		return
	_audible = true
	_request_playback()


func owns_wave_downbeat() -> bool:
	return _audible and _active != null and _active.id == "battle" and not _active.timer.paused and not _active.timer.is_stopped()


func duck_for_cue(db: float, hold: float) -> void:
	if not _audible:
		return
	var floor_gain := minf(_attention, db_to_linear(db))
	var fade := TweenSlots.restart_tween(self, &"bgm_attention")
	fade.set_ignore_time_scale(true)
	fade.tween_method(_set_attention, _attention, floor_gain, 0.055)
	fade.tween_interval(hold)
	fade.tween_method(_set_attention, floor_gain, 1.0, 0.42)


func _set_attention(gain: float) -> void:
	_attention = gain
	for lane in _lanes:
		lane.attention = gain
		lane.set_mix(lane.gain)


func _suspend() -> void:
	TweenSlots.kill_tween(self, &"bgm_attention")
	_set_attention(1.0)
	TweenSlots.kill_tween(self, &"bgm_mix")
	_release(_outgoing)
	_release(_active)
	_active = null
	_outgoing = null
	_mixing = false


func _request_playback(at_beat := false) -> void:
	if not _audible:
		return
	if Time.get_ticks_msec() < _settlement_hold_until:
		return
	var desired := "" if track_id == _finished_track else track_id
	if desired.is_empty():
		if _active != null and not _mixing:
			_transition_to("")
		return
	if _active != null and (_active.id == desired or (_route_moving.is_valid() and _route_moving.call())):
		if _active.id == desired and _battle_cue.get("deploying", false):
			_prepare_score("battle")
		return
	if not _scores_ready.has(desired):
		_prepare_score(desired)
		return
	if _active == null or (not _mixing and (at_beat or _active.timer.is_stopped())):
		_transition_to(desired)


func _prepare_score(id: String) -> void:
	if _loading.is_empty() and _worker_task_id < 0 and not _scores_ready.has(id):
		_loading = id
		_worker_result = {}
		var seed_bank := _sample_bank.duplicate(true)
		_worker_task_id = WorkerThreadPool.add_task(func() -> void:
			_worker_result = _prepare(id, seed_bank)
		, false, "camp_music_prepare_" + id)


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
			_incoming_start = BATTLE_ENTRY_GAIN if id == "battle" else 0.0
			lane.set_mix(_incoming_start)
			lane.timer.start(30.0 / float(lane.score.bpm))
			lane.set_resting(id == "battle" and _battle_paused)
			if not lane.timer.paused:
				_play_beat(lane)

	var duration := FADE_IN_SECONDS if _outgoing == null else CROSSFADE_SECONDS
	if _outgoing != null and (id == "battle" or _outgoing.id == "battle"):
		duration = BATTLE_CROSSFADE_SECONDS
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
	if id == "battle":
		# Pre-synthesize every orchestral register across normal, peril, boss, cycle-1 and climax states.
		var warm_states := [
			{"intensity": 0.35, "cycle": 0, "peril": false, "advantage": false},
			{"intensity": 0.85, "cycle": 1, "peril": true, "advantage": false},
			{"intensity": 0.90, "cycle": 1, "peril": false, "advantage": true},
		]
		for bar in score.piano.size():
			for beat in score.piano[bar].size():
				for st in warm_states:
					Ensemble.arrange_battle(score, bar, beat, false, 0.0, collect, bar == BOSS_BAR and beat == 0, false, st)
			Ensemble.battle_rest_tones(score, bar, collect)
		for bar in score.climax.piano.size():
			for beat in score.climax.piano[bar].size():
				for cyc in [0, 1]:
					Ensemble.arrange_battle(score.climax, bar, beat, false, 0.0, collect, false, true, {"intensity": 1.0, "cycle": cyc})
		for voice in [&"gong", &"cymbal", &"rim", &"shaker", &"taiko", &"tsuzumi"]:
			collect.call(voice, 60, 0.5, 0.0)
		_preparation_done.call_deferred()
		return {"samples": samples, "notes": notes}
	for section_bar in FORM.size():
		var phrase: int = FORM[section_bar]
		var melody: Array = score.bars[phrase]
		for beat in melody.size():
			Ensemble.arrange(score, section_bar, phrase, beat, false, 0.0, collect)
			var note := int(melody[beat])
			if note > 0:
				var length := _note_length(melody, beat)
				_cache_tone(notes, score.voice, note, length, pulse_seconds)
				if (id == "dock" or id.begins_with("festival_")) and note >= 67:
					_cache_tone(notes, score.voice, note - 12, length, pulse_seconds)
			if score.bass[beat] >= 0:
				_cache_tone(notes, &"bass", score.roots[phrase] + score.bass[beat], 1, pulse_seconds)
	_preparation_done.call_deferred()
	return {"samples": samples, "notes": notes}

static func _cache_tone(notes: Dictionary, voice: StringName, note: int, length: int, seconds: float) -> void:
	var key := "%s/%d/%d" % [voice, note, length]
	if not notes.has(key):
		notes[key] = _tone(voice, note, length * seconds)

func _preparation_done() -> void:
	if _worker_task_id < 0:
		return
	var tid := _worker_task_id
	_worker_task_id = -1
	WorkerThreadPool.wait_for_task_completion(tid)
	var bank: Dictionary = _worker_result
	_worker_result = {}
	if bank.is_empty():
		_loading = ""
		return
	_scores_ready[_loading] = bank.notes
	_sample_bank = bank.samples
	for lane in _lanes:
		lane.ensemble.samples = _sample_bank
	_loading = ""
	_request_playback()

func _exit_tree() -> void:
	if _worker_task_id >= 0:
		var tid := _worker_task_id
		_worker_task_id = -1
		WorkerThreadPool.wait_for_task_completion(tid)
		_worker_result = {}

static func _note_length(melody: Array, beat: int) -> int:
	var length := 1
	while beat + length < melody.size() and melody[beat + length] == -1:
		length += 1
	return length

func _advance(lane: Playback) -> void:
	if lane == _active:
		_request_playback(true)
	if lane == _outgoing and (lane.id == "battle" or (_active != null and _active.id == "battle")):
		return
	_play_beat(lane)


func _play_beat(lane: Playback) -> void:
	if lane.id == "battle":
		_play_battle_beat(lane)
		return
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
	if (night or weather_mood == "storm") and (lane.id == "dock" or lane.id.begins_with("festival_")):
		if lane.id == "dock" and beat % 2 == 1:
			note = 0
		elif night and note >= 67 and lane.id != "festival_starlight" and lane.id != "festival_winter":
			note -= 12
	var gain := -2.4 if (night and lane.id.begins_with("festival_")) else (-3.0 if night else 0.0)
	if lane.id in ["dock", "camp"]:
		if weather_mood == "storm":
			gain -= 2.4
		elif weather_mood in ["gentle_wet", "snow_still"]:
			gain -= 1.4
	if note > 0 and (section_bar < 8 or section_bar >= 12 or beat == 0):
		var length := _note_length(melody, beat)
		var key := "%s/%d/%d" % [score.voice, note, length]
		Ensemble.play_voice(lane.lead[lane.voice], lane.notes[key], -17.0 + gain, lane.output_gain())
	var interval := int(score.bass[beat])
	if interval >= 0:
		var key := "bass/%d/1" % (int(score.roots[bar]) + interval)
		Ensemble.play_voice(lane.bass[lane.voice], lane.notes[key], -22.0 + gain, lane.output_gain())
	# Keep festive percussion & shimmer gently alive at night on festival scores unless reduced-motion is on!
	var quiet_arr := restrained or (night and not lane.id.begins_with("festival_")) or (lane.id in ["dock", "camp"] and weather_mood in ["storm", "gentle_wet", "snow_still"])
	Ensemble.arrange(score, section_bar, bar, beat, quiet_arr, gain, lane.ensemble.play_note)
	# Subtle Kagura bell / celestial harmonic sparkle at phrase boundaries in camp/dock
	if not restrained and beat == 0 and section_bar % 4 == 0:
		if lane.id == "camp" and not occasion_id.is_empty():
			if lane.ensemble.samples.has(&"suzu"):
				lane.ensemble.play_note(&"suzu", 60, 0.5, -24.5 + gain)
		elif lane.id in ["dock", "camp"] and weather_mood == "celestial":
			if lane.ensemble.samples.has(&"suzu"):
				lane.ensemble.play_note(&"suzu", 67, 0.6, -26.5 + gain)
	lane.voice = (lane.voice + 1) % lane.lead.size()
	lane.step += 1


func _play_battle_beat(lane: Playback) -> void:
	if _battle_cue.get("settling", false):
		return
	var beats: int = lane.score.piano[0].size()
	var previous_phrase := lane.phrase
	var entry := lane == _active and not _battle_cue.is_empty() and _sync_battle_phrase(lane, beats)
	var climax := lane.phrase == BattlePhrase.CLIMAX
	var score: Dictionary = lane.score.climax if climax else lane.score
	if climax:
		if lane.step >= beats * score.piano.size():
			lane.step %= beats * score.piano.size()
			lane.battle_cycle += 1
	elif lane.phrase == BattlePhrase.BOSS and lane.step >= beats * score.piano.size():
		lane.step = BOSS_BAR * beats
		lane.battle_cycle += 1
	elif lane.phrase == BattlePhrase.ENGAGE:
		if lane.step >= BOSS_BAR * beats:
			lane.step %= BOSS_BAR * beats
			lane.battle_cycle += 1
	else:
		lane.step %= beats * score.piano.size()
	var beat := lane.step % beats
	var bar := lane.step / beats
	if beat == 0 and lane.phrase != BattlePhrase.REST and not entry:
		lane.battle_bars += 1
	if lane.phrase == BattlePhrase.REST:
		_play_rest(lane, beat, bar, previous_phrase != BattlePhrase.REST)
	else:
		var busy: bool = battle_mix_probe.is_valid() and battle_mix_probe.call()
		var default_intensity := 1.0 if climax else (0.78 if lane.phrase == BattlePhrase.BOSS else clampf(0.32 + float(lane.battle_bars) * 0.06, 0.32, 0.85))
		var intensity := float(_battle_cue.get("intensity", default_intensity))
		var breathe := lane.battle_cycle >= 2 and (bar % 4) < 2 and not climax and lane.phrase != BattlePhrase.BOSS and not bool(_battle_cue.get("peril", false))
		var battle_state := {
			"intensity": intensity,
			"peril": bool(_battle_cue.get("peril", false)),
			"advantage": bool(_battle_cue.get("advantage", false)),
			"cycle": lane.battle_cycle,
			"breathe": breathe,
			"region": int(_battle_cue.get("region", -1)),
			"final_wave": bool(_battle_cue.get("final_wave", false)),
		}
		Ensemble.arrange_battle(score, bar, beat, restrained or busy, 0.0, lane.ensemble.play_note,
			entry and lane.phrase == BattlePhrase.BOSS, climax, battle_state)
	lane.step += 1


## A wave can begin between bars. Give the next musical pulse a downbeat
## without changing the tempo or delaying the battle simulation.
func _sync_battle_phrase(lane: Playback, beats: int) -> bool:
	if _battle_cue.get("rest", false):
		if lane.phrase != BattlePhrase.REST:
			lane.phrase = BattlePhrase.REST
			lane.played_pickup = false
		return false
	var wave_key: String = _battle_cue.get("key", "")
	var boss: bool = _battle_cue.get("boss", false)
	var entry := not wave_key.is_empty() and (lane.wave_key != wave_key or lane.phrase == BattlePhrase.REST)
	if entry:
		lane.wave_key = wave_key
		var phrase_bar := BOSS_BAR if boss else (int(_battle_cue.get("wave", 0)) % 3) * 4
		lane.step = phrase_bar * beats
		lane.played_pickup = false
		lane.phrase = BattlePhrase.BOSS if boss else BattlePhrase.ENGAGE
		lane.climax_pending = false
		lane.battle_bars = 0
		lane.battle_cycle = 0
	lane.climax_pending = lane.climax_pending or _battle_cue.get("climax", false)
	if not entry and lane.climax_pending and lane.phrase != BattlePhrase.CLIMAX and lane.step % (beats / 2) == 0:
		lane.phrase = BattlePhrase.CLIMAX
		lane.step = 0
		lane.battle_cycle = 0
	return entry


func _play_rest(lane: Playback, beat: int, bar: int, entered: bool) -> void:
	if entered or beat == 0:
		Ensemble.battle_rest_tones(lane.score, bar, lane.ensemble.play_note)
	if not lane.played_pickup and float(_battle_cue.get("rest_left", 5.0)) <= 0.64:
		lane.played_pickup = true
		if not restrained:
			lane.ensemble.play_note(&"rim", 60, 0.5, -23.0)
			lane.ensemble.play_note(&"tsuzumi", 60, 0.5, -24.5)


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
