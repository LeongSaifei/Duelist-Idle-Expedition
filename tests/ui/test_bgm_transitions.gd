extends SceneTree
## Native audio regression for the shared score transport. No game save is used.

const Music := preload("res://scripts/views/shared/camp_music.gd")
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

	music.free()
	print("BGM_TRANSITIONS_COMPLETE failures=0")
	quit()
