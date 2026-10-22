extends SceneTree

var failures := 0
var checked_frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/animations/characters/catalog.json"))
	for role in catalog["roles"]:
		var frames := load(role["resource"]) as SpriteFrames
		check(frames != null, "SpriteFrames loads: " + role["id"])
		if frames == null:
			continue
		check(frames.get_animation_names().size() == role["animations"].size(), "Action coverage")
		for action in role["animations"]:
			var name: StringName = action["name"]
			check(frames.has_animation(name), "Action exists: " + str(name))
			check(frames.get_frame_count(name) == action["frame_count"], "Frame count")
			check(frames.get_animation_loop(name) == action["loop"], "Loop mode")
			check(is_equal_approx(frames.get_animation_speed(name), action["fps"]), "FPS")
			for frame in range(frames.get_frame_count(name)):
				var texture := frames.get_frame_texture(name, frame) as AtlasTexture
				check(texture != null and texture.atlas != null, "Atlas texture loads")
				if texture == null or texture.atlas == null:
					continue
				var size := Vector2(action["frame_size"][0], action["frame_size"][1])
				check(texture.region == Rect2(Vector2(frame * size.x, 0), size), "Frame order and dimensions")
				check(texture.region.end.x <= texture.atlas.get_width(), "Horizontal bounds")
				check(texture.region.end.y == texture.atlas.get_height(), "Original canvas preserved")
				checked_frames += 1
		var packed := load(role["scene"]) as PackedScene
		check(packed != null, "Character scene loads")
		if packed != null:
			var instance := packed.instantiate() as AnimatedSprite2D
			check(instance != null, "AnimatedSprite2D scene root")
			if instance != null:
				check(instance.autoplay == "idle", "Autoplay idle")
				check(instance.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Pixel filtering")
				instance.free()
	check(checked_frames == catalog["frame_count"], "All frames checked")
	# Independently check the rectangular sheets inspected from the source art.
	for sample in [
		["Humans/Assassin/Rogue", "idle", 4],
		["Humans/Samurai/Warlord", "run", 8],
		["Humans/Warlock/Sorcerer", "idle", 6],
		["Monsters/Undead/BladeCaller", "sword", 8],
		["Humans/Ranger/Skirmisher", "spear", 1],
		["Humans/Ranger/Skirmisher", "spear_move", 4],
		["Humans/Ranger/Marksman", "arrow_static", 1],
		["Humans/Ranger/Marksman", "arrow_move", 2],
	]:
		var resource := load("res://assets/animations/characters/%s/sprite_frames.tres" % sample[0]) as SpriteFrames
		check(resource.get_frame_count(sample[1]) == sample[2], "Rectangular sheet: " + sample[0] + "/" + sample[1])
	var actor := load("res://assets/animations/characters/Humans/Assassin/Assassin/animated_sprite.tscn").instantiate() as AnimatedSprite2D
	root.add_child(actor)
	actor.speed_scale = 20
	actor.play("death")
	await create_timer(0.2).timeout
	check(not actor.is_playing(), "Death stops after one play")
	check(actor.frame == actor.sprite_frames.get_frame_count("death") - 1, "Death holds final frame")
	actor.play("idle")
	await create_timer(0.15).timeout
	check(actor.is_playing(), "Idle continues looping")
	actor.pause()
	var paused_frame := actor.frame
	await create_timer(0.05).timeout
	check(actor.frame == paused_frame and not actor.is_playing(), "Pause preserves current frame")
	actor.free()
	print("SPRITE_TEST_COMPLETE roles=%d animations=%d frames=%d failures=%d" % [
		catalog["role_count"], catalog["animation_count"], checked_frames, failures])
	quit(0 if failures == 0 else 1)


func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + description)
