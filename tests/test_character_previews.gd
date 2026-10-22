extends RefCounted
const Library = preload("res://scripts/views/character_library.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Card = preload("res://scripts/views/character_card.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var library := Library.new()
	check.call(library.roles("Humans").size() == 17 and library.roles("Monsters").size() == 9, "preview catalog contains 17 humans and 9 enemies")
	var grid := GridContainer.new()
	tree.root.add_child(grid)
	var card := Card.new()
	card.preview.set_visual(library, "Humans/Assassin/Assassin")
	grid.add_child(card)
	await tree.process_frame
	await tree.process_frame
	check.call(card.preview.size.x > 40 and card.preview.size.y > 60 and is_equal_approx(card.preview.actor.scale.x, 1.0), "card layout sizes its thumbnail after container placement")
	card.custom_minimum_size = Vector2(120, 180)
	await tree.process_frame
	await tree.process_frame
	check.call(card.preview.actor.position.x == floorf(card.preview.size.x / 2) and is_equal_approx(card.preview.actor.scale.x, 2.0), "thumbnail follows later card resizing")
	await tree.create_timer(0.18).timeout
	check.call(card.preview.actor.is_playing() and (card.preview.actor.frame > 0 or card.preview.actor.frame_progress > 0), "card thumbnail starts idle playback on entering the scene")
	grid.queue_free()
	var preview := PixelActor.new()
	tree.root.add_child(preview)
	for category in ["Humans", "Monsters"]:
		var valid := true
		for role in library.roles(category):
			preview.set_visual(library, role.id)
			valid = valid and preview.actor.sprite_frames != null and preview.actor.animation == "idle"
			for extent in [Vector2(58, 69), Vector2(144, 88), Vector2(280, 216)]:
				preview.size = extent
				preview.arrange()
				var factor := preview.actor.scale.x
				var rect := Rect2(preview.actor.position + (preview.actor.offset + preview.visible_bounds.position) * factor, preview.visible_bounds.size * factor)
				valid = valid and Rect2(Vector2.ZERO, extent).encloses(rect)
				valid = valid and (is_equal_approx(factor, roundf(factor)) or is_equal_approx(1.0 / factor, roundf(1.0 / factor)))
		check.call(valid, category + " previews fit thumbnails and portraits using pixel steps")
	check.call(preview.actor.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and preview.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pixel preview disables smoothing and passes card clicks through")
	preview.set_visual(library, "Humans/Assassin/Assassin")
	preview.play_action("death")
	preview.actor.speed_scale = 100
	await tree.create_timer(0.1).timeout
	check.call(not preview.actor.is_playing() and preview.actor.frame == preview.actor.sprite_frames.get_frame_count("death") - 1, "one-shot preview stops at its final frame")
	preview.hide()
	preview.show()
	check.call(not preview.actor.is_playing(), "showing a completed one-shot does not replay it")
	preview.play_action("idle")
	preview.set_motion_enabled(false)
	var frame := preview.actor.frame
	await tree.create_timer(0.1).timeout
	check.call(not preview.actor.is_playing() and frame == preview.actor.frame, "reduce motion holds portrait frames")
	preview.set_motion_enabled(true)
	check.call(preview.actor.is_playing(), "portrait idle resumes after reduced motion")
	preview.hide()
	check.call(not preview.actor.is_playing(), "hidden portraits pause playback")
	preview.queue_free()
	await tree.process_frame
