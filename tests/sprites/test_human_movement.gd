extends SceneTree
## Exercise actual battle presentation transitions, including retained clip names.
const Battle = preload("res://scripts/views/expedition/battle/expedition_battle.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func _run() -> void:
	for sample in [
		[[&"float"], &"float"], [[&"hover"], &"hover"],
		[[&"runfast"], &"runfast"], [[&"walk"], &"walk"],
		[[&"run"], &"run"], [[&"run", &"float"], &"run"],
		[[&"walk", &"hover"], &"walk"], [[&"walk", &"runfast"], &"walk"], [[], &"idle"],
		[[&"move"], &"move"], [[&"fly"], &"fly"], [[&"crawl"], &"crawl"],
		[[&"slither"], &"slither"], [[&"move", &"float"], &"move"],
	]:
		var view := Battle.new()
		var actor := AnimatedSprite2D.new()
		var frames := SpriteFrames.new()
		frames.remove_animation(&"default")
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		var texture := ImageTexture.create_from_image(image)
		var names: Array = [&"idle"]
		names.append_array(sample[0])
		for name in names:
			frames.add_animation(name)
			frames.set_animation_loop(name, true)
			frames.add_frame(name, texture)
			frames.add_frame(name, texture)
		actor.sprite_frames = frames
		actor.animation = &"idle"
		view._play(actor, "probe", {"hp": 10.0, "phase": "moving"})
		check(actor.animation == sample[1], "moving selects " + str(sample[1]))
		actor.set_frame_and_progress(1, 0.5)
		view._play(actor, "probe", {"hp": 10.0, "phase": "moving"})
		check(actor.frame == 1 and is_equal_approx(actor.frame_progress, 0.5), "movement continues without restarting")
		view._play(actor, "probe", {"hp": 10.0, "phase": "idle"})
		check(actor.animation == &"idle", "stationary unit returns to idle")
		actor.free()
		view.free()
	print("HUMAN AND MONSTER MOVEMENT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
