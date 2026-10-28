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
	card.preview.preserve_relative_size = false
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
	check.call(preview.preserve_relative_size, "character previews preserve source proportions by default")
	preview.preserve_relative_size = false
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
	# Generated bosses and high-density artwork must not shrink other portraits.
	var complete_library := Library.new(true)
	for category in Library.CATEGORIES:
		var fits := true
		var readable := true
		for role in complete_library.roles(category):
			preview.set_visual(complete_library, role.id)
			for extent in [Vector2(54, 48), Vector2(180, 84), Vector2(330, 300)]:
				preview.size = extent
				preview.arrange()
				var drawn := preview.visible_bounds.size * preview.actor.scale
				var origin := preview.actor.position + (preview.actor.offset + preview.visible_bounds.position) * preview.actor.scale
				fits = fits and Rect2(Vector2.ZERO, extent).encloses(Rect2(origin, drawn))
				var room: Vector2 = extent - Vector2(8, 8)
				readable = readable and maxf(drawn.x / room.x, drawn.y / room.y) >= 0.49
		check.call(fits and readable, category + " complete catalog fills individual previews without clipping, including generated artwork")
	card = Card.new()
	grid = GridContainer.new()
	tree.root.add_child(grid)
	grid.add_child(card)
	card.status.text = "未解锁"
	card.preview.set_visual(complete_library, "Humans/Knight/Bulwark")
	await tree.process_frame
	await tree.process_frame
	check.call(card.preview.position.y >= card.status.position.y + card.status.size.y and card.preview.get_rect().end.y <= card.caption.position.y, "enlarged thumbnails reserve separate areas for status and name")
	grid.queue_free()
	preview.preserve_relative_size = true
	preview.max_display_size = Vector2(192, 224)
	for extent in [Vector2(58, 69), Vector2(144, 232), Vector2(280, 248)]:
		preview.size = extent
		var common_scale := -1.0
		var common_baseline := -1.0
		var consistent := true
		for role in library.roles("Humans"):
			preview.set_visual(library, role.id)
			var factor := preview.actor.scale.x
			if common_scale < 0:
				common_scale = factor
				common_baseline = preview.actor.position.y
			var art := Rect2(preview.actor.position + (preview.actor.offset + preview.visible_bounds.position) * factor, preview.visible_bounds.size * factor)
			consistent = consistent and is_equal_approx(factor, common_scale) and is_equal_approx(preview.actor.position.y, common_baseline)
			consistent = consistent and Rect2(Vector2.ZERO, extent).encloses(art)
		check.call(consistent, "portrait selection preserves source size ratios and foot baseline without clipping at %s" % extent)
	preview.set_visual(library, "Humans/Warlock/Necromancer")
	var necromancer_height := preview.visible_bounds.size.y * preview.actor.scale.y
	check.call(is_equal_approx(preview.actor.scale.x, 2.0) and necromancer_height == 208.0, "large necromancer portrait has room for two-times pixel enlargement")
	preview.set_visual(library, "Humans/Knight/Bulwark")
	var knight_height := preview.visible_bounds.size.y * preview.actor.scale.y
	check.call(is_equal_approx(necromancer_height / knight_height, 104.0 / 38.0), "tall necromancer remains proportionally larger than the small knight")
	# Battle uses the same normalized pixels for both teams and imported densities.
	var battle := preload("res://scripts/views/expedition_battle.gd").new()
	tree.root.add_child(battle)
	var units := [
		{"id": "small", "visual": "Humans/Knight/Bulwark"},
		{"id": "tall", "visual": "Humans/Warlock/Necromancer"},
		{"id": "dense", "visual": "Monsters/Swamp/FungalGiant"},
	]
	var ruler := -1.0
	for unit in units:
		var sprite := battle._make_sprite(unit)
		battle.add_child(sprite)
		battle._place(sprite, unit, Vector2(48, 48))
		var normalized := sprite.scale.y * complete_library.pixel_density(unit.visual)
		if ruler < 0:
			ruler = normalized
		check.call(is_equal_approx(normalized, ruler), "battle preserves source size ratios and pixel density: " + unit.visual)
	battle.queue_free()
	preview.preserve_relative_size = false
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
