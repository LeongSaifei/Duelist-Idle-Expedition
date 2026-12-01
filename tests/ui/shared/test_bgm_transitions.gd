extends SceneTree
## Native audio regression for the shared score transport. No game save is used.

const Music := preload("res://scripts/views/shared/audio/camp_music.gd")
const TIMEOUT_MS := 7000


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: BGM transitions require the native audio backend")
		quit()
		return
	auto_accept_quit = false
	create_timer(30.0).timeout.connect(func(): quit(1))
	run.call_deferred()


func until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + TIMEOUT_MS
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			return false
		await process_frame
	return true


func run() -> void:
	print("Verifying shared BGM transitions")
	var music := Music.new()
	root.add_child(music)
	music.set_context(true, false, false, false, "camp")
	assert(await until(func(): return music._active != null and not music._mixing), "camp must finish fading in")
	var camp := music._active
	var camp_step := camp.step
	music.set_context(true, false, false, false, "almanac")
	assert(music._active == camp and not camp.timer.is_stopped(), "cold score must leave the old transport running")
	assert(await until(func(): return music._outgoing == camp), "almanac must crossfade with camp")
	var almanac := music._active
	var almanac_step := almanac.step
	await create_timer(0.65).timeout
	assert(camp.step != camp_step and almanac.step != almanac_step, "both scores must keep advancing")
	assert(camp.gain > 0.0 and almanac.gain > 0.0 and is_equal_approx(camp.gain ** 2 + almanac.gain ** 2, 1.0),
		"both scores must be audible at complementary gains")

	# A pending scene can change again while the two lanes are occupied.
	music.set_context(true, false, false, false, "settings")
	music.set_context(true, false, false, false, "camp")
	assert(await until(func(): return music._active != null and music._active.id == "camp" and not music._mixing),
		"the latest scene must win")
	assert(music.step > camp_step and almanac.id.is_empty(), "returning resumes the saved beat and releases the old lane")

	var playing := music._active
	music.set_context(true, false, false, false, "")
	await create_timer(0.45).timeout
	var fading_gain := playing.gain
	music.set_context(true, false, false, false, "camp")
	assert(music._active == playing and is_equal_approx(fading_gain, playing.gain),
		"returning during a fade must restore the same score at its current gain")
	assert(await until(func(): return not music._mixing), "the restored score must finish fading back in")

	music.set_context(true, false, false, false, "")
	assert(music._active == null and music._outgoing == playing and playing.gain > 0.0,
		"an empty score starts a fade instead of cutting off")
	await create_timer(0.5).timeout
	assert(playing.gain > 0.0 and playing.gain < 1.0 and not playing.timer.is_stopped(), "the outgoing score fades while playing")
	assert(await until(func(): return not music._mixing and playing.timer.is_stopped()), "the fade must release the transport")

	music.set_context(true, false, false, false, "almanac")
	assert(await until(func(): return music._active != null and not music._mixing), "cached score must fade back in")
	var ending := music._active
	ending.score = ending.score.merged({"loop": false}, true)
	ending.step = ending.score.bass.size() * Music.FORM.size() - 1
	assert(await until(func(): return music._active == null and music._outgoing == ending), "a finished non-looping score must fade out")
	music.set_context(true, false, false, false, "almanac")
	assert(await until(func(): return not music._mixing), "the ending must complete")
	assert(music._active == null and ending.timer.is_stopped(), "the same context must not restart a finished score")

	music.set_context(true, false, false, false, "camp")
	assert(await until(func(): return music._active != null), "camp must be able to resume")
	var moving := [true]
	music.set_context(true, false, false, false, "almanac", func(): return moving[0])
	await create_timer(0.9).timeout
	assert(music._active.id == "camp", "the shared player must respect a moving viewport")
	moving[0] = false
	assert(await until(func(): return music._active.id == "almanac"), "the transition starts once the viewport is still")
	var muted := music._active
	music.set_context(false, false, false, false, "camp")
	assert(music._active == null and not music._mixing and muted.timer.is_stopped(), "explicit mute must stop immediately")

	music.set_context(true, false, true, false)
	assert(await until(func(): return music._active != null and not music._mixing), "battle score must start")
	var battle := music._active
	assert(is_equal_approx(battle.output_gain(), 0.5), "battle score must leave headroom for impacts")
	for voice in [&"piano", &"organ", &"cello", &"floor_tom", &"field_snare", &"shamisen", &"spiccato", &"shakuhachi", &"shaker", &"cymbal", &"gong"]:
		assert(battle.ensemble.samples.has(voice), "the arrangement prepares %s before battle" % voice)
	var voices: Array[StringName] = []
	var collect := func(voice: StringName, _note: int, _gate: float, _db: float): voices.append(voice)
	Music.Ensemble.arrange_battle(battle.score, 0, 4, false, 0.0, collect)
	assert(&"piano" in voices and &"tsuzumi" in voices and &"bowed" in voices and &"shamisen" in voices,
		"open beats carry melody, hand drum, shamisen ostinato and response")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score, 0, 4, true, 0.0, collect)
	assert(voices == [&"piano", &"cello"], "dense combat retains the motif and bass while thinning the accompaniment")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score, 12, 0, true, 0.0, collect, true)
	assert(&"gong" in voices and &"taiko" not in voices, "the boss entrance replaces the regular downbeat with one gong")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score.climax, 0, 0, true, 0.0, collect, false, true)
	assert(&"piano" in voices and &"horn" in voices and &"taiko" in voices, "the climax remains recognizable during dense hits")
	# Adaptive layering & duration-elastic orchestration checks
	assert(battle.score.climax.piano.size() >= 8, "climax suite spans at least 8 bars to avoid short-loop fatigue")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score, 0, 1, false, 0.0, collect, false, false, {"intensity": 0.12, "peril": false})
	assert(&"spiccato" not in voices and &"shaker" not in voices, "low-intensity opening keeps orchestration lean before escalating")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score, 4, 4, false, 0.0, collect, false, false, {"intensity": 0.78, "peril": true})
	assert(&"shamisen" in voices and &"spiccato" in voices and &"shakuhachi" in voices,
		"high-tension peril state layers shamisen, spiccato and urgent shakuhachi")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score.climax, 0, 0, false, 0.0, collect, false, true, {"intensity": 1.0, "cycle": 1})
	assert(&"horn" in voices and &"bowed" in voices and &"cymbal" in voices and &"shamisen" in voices,
		"climax peak doubles horn with bowed strings, cymbal accent and shamisen motor")
	voices.clear()
	Music.Ensemble.arrange_battle(battle.score, 0, 4, false, 0.0, collect, false, false, {"intensity": 0.65, "cycle": 2, "breathe": true})
	assert(&"shamisen" not in voices and &"shakuhachi" in voices,
		"extended fights open a brief breathing window led by shakuhachi before surging back")
	music.set_context(true, false, true, false, "dock", Callable(), true)
	var paused_step := battle.step
	await create_timer(0.5).timeout
	assert(battle.step == paused_step and battle.output_gain() < battle.gain, "pause holds the beat and quiets the lane")
	music.set_context(true, false, true, false)
	assert(music._active == battle and battle.step == paused_step and not battle.timer.paused, "resume keeps the same lane and beat")
	music.duck_for_cue(-8.0, 0.24)
	await create_timer(0.12).timeout
	assert(battle.output_gain() <= 0.21, "settlement cue briefly lowers the score")
	assert(await until(func(): return is_equal_approx(battle.output_gain(), battle.gain * 0.5)), "cue attenuation must release")
	var wave := {"key": "0/stage_001/0", "wave": 0}
	var pulse := battle.timer.wait_time
	music.set_context(true, false, true, false, "dock", Callable(), false, wave)
	assert(await until(func(): return battle.wave_key == wave.key and battle.step == 1), "first wave lands at the first downbeat")
	battle.step = Music.BOSS_BAR * battle.score.piano[0].size()
	assert(await until(func(): return battle.step == 1), "a long ordinary wave loops without entering the boss phrase")
	var rest := wave.merged({"rest": true, "rest_left": 0.55})
	music.set_context(true, false, true, false, "dock", Callable(), false, rest)
	assert(await until(func(): return battle.phrase == Music.BattlePhrase.REST and battle.played_pickup), "inter-wave rest plays a single pickup")
	var boss := {"key": "0/stage_001/1", "wave": 1, "boss": true}
	music.set_context(true, false, true, false, "dock", Callable(), false, boss)
	assert(await until(func(): return battle.wave_key == boss.key), "new wave updates context at a musical pulse")
	assert(battle.phrase == Music.BattlePhrase.BOSS and battle.step == 12 * battle.score.piano[0].size() + 1, "boss wave starts on its own downbeat")
	var boss_entry := battle.step
	music.set_context(true, false, true, false, "dock", Callable(), false, boss)
	assert(await until(func(): return battle.step > boss_entry), "unchanged snapshots let the phrase advance")
	var climax := boss.merged({"climax": true})
	music.set_context(true, false, true, false, "dock", Callable(), false, climax)
	assert(battle.phrase == Music.BattlePhrase.BOSS, "a climax waits for the next musical accent")
	assert(await until(func(): return battle.phrase == Music.BattlePhrase.CLIMAX and battle.step == 1), "the climax enters on a new downbeat")
	music.set_context(true, false, true, false, "dock", Callable(), false, boss)
	battle.step = battle.score.climax.piano.size() * battle.score.piano[0].size()
	assert(await until(func(): return battle.phrase == Music.BattlePhrase.CLIMAX and battle.step == 1), "a long finish loops the climax until the wave ends")
	assert(is_equal_approx(battle.timer.wait_time, pulse), "section changes preserve the tempo")

	var final_step := battle.step
	music.set_context(true, false, false, false, "camp", Callable(), false, {"settling": true})
	await create_timer(0.24).timeout
	assert(music._active == battle and battle.step == final_step, "settlement holds the region score back while the result cue sounds")
	assert(await until(func(): return music._outgoing == battle), "settlement starts the return to the location score")
	await create_timer(pulse * 2.0).timeout
	assert(battle.step == final_step and battle.gain > 0.0, "settlement fades existing tails without starting more battle notes")
	assert(await until(func(): return not music._mixing and music._active.id == "camp"), "the location score resumes")
	var region := music._active
	music.set_context(true, false, true, false, "camp", Callable(), false, wave)
	assert(await until(func(): return music._outgoing == region), "battle enters from an audible location score")
	assert(music._active.gain >= Music.BATTLE_ENTRY_GAIN, "the first battle accent is audible during the fade")
	var region_step := region.step
	await create_timer(0.45).timeout
	assert(region.step == region_step, "the outgoing location score leaves tails without adding notes under the entrance")

	# Festival & seasonal-occasion BGM routing on desktop camp ("dock") vs indoor courtyard ("camp")
	music.set_context(true, false, false, false, "dock", Callable(), false, {}, "summer_matsuri")
	assert(music.track_id == "festival_festive", "summer matsuri routes dock BGM to festival_festive")
	assert(await until(func(): return not music._mixing and music._active != null and music._active.id == "festival_festive"), "festival_festive score loads and crossfades cleanly")
	music.set_context(true, true, false, false, "dock", Callable(), false, {}, "christmas")
	assert(music.track_id == "festival_winter", "christmas routes dock BGM to festival_winter")
	music.set_context(true, true, false, false, "dock", Callable(), false, {}, "halloween")
	assert(music.track_id == "festival_spooky", "halloween routes dock BGM to festival_spooky")
	music.set_context(true, true, false, false, "dock", Callable(), false, {}, "mid_autumn")
	assert(music.track_id == "festival_starlight", "mid_autumn routes dock BGM to festival_starlight")
	music.set_context(true, false, false, false, "dock", Callable(), false, {}, "hanami")
	assert(music.track_id == "festival_blossom", "hanami routes dock BGM to festival_blossom")
	music.set_context(true, false, false, false, "camp", Callable(), false, {}, "hanami")
	assert(music.track_id == "camp", "camp courtyard keeps its own calm theme while weaving subtle festival bell ornaments")
	music.set_context(true, false, false, false, "dock", Callable(), false, {}, "")
	assert(music.track_id == "dock", "clearing active occasion restores the everyday dock BGM")

	music.free()
	print("BGM_TRANSITIONS_COMPLETE failures=0")
	quit()
