extends SceneTree

const Paths = preload("res://scripts/backgrounds/background_paths.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Paths.MANIFEST))
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Paths.PROFILES))["profiles"]
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/backgrounds/metadata/catalog.json"))["assets"]
	check(manifest.asset_count == 43 and manifest.assets.size() == catalog.size(), "all 43 active runtime backgrounds covered")
	var seen := {}
	for entry in manifest.assets:
		var id: String = entry.id
		check(not seen.has(id), id + " unique")
		seen[id] = true
		var animated := load(entry.texture) as AnimatedTexture
		check(animated != null and animated.frames == int(entry.frames), id + " declared frame count")
		if animated == null:
			continue
		var profile: Dictionary = profiles[id]
		var has_life: bool = "town_life" in entry.effects
		if id.begins_with("town/"):
			check(has_life and animated.frames == 48, id + " complete six-second life cycle")
		var first_frame := animated.get_frame_texture(0)
		var base_size := first_frame.get_size()
		var hashes := {}
		for i in animated.frames:
			check(is_equal_approx(animated.get_frame_duration(i), 1.0 / float(entry.fps)), id + " playback timing")
			var frame := animated.get_frame_texture(i)
			check(frame.get_size() == base_size, id + " consistent frame dimensions")
			var image := frame.get_image()
			hashes[hash(image.get_data())] = true
			if id == "town/palisade_gate":
				var tick := (i + int(profile.life.phase_offset)) % 48
				if tick >= 7 and tick < 39:
					check(image.get_pixel(225, 100).a == 0.0, "open outdoor gate reveals scenery rather than a solid rectangle")
		check(hashes.size() >= 3, id + " at least three distinct animation images")
		for path in [entry.scene]:
			var prefab := load(path) as PackedScene
			check(prefab != null, id + " prefab loads")
			if prefab != null:
				var sprite := prefab.instantiate() as Sprite2D
				check(sprite.texture is AnimatedTexture, id + " animated prefab")
				check(sprite.offset == Vector2(0, -base_size.y / 2.0), id + " bottom-center anchor")
				sprite.free()
	for entry in catalog:
		check(seen.has(entry.id), entry.id + " catalog covered")
		check(entry.animation.begins_with(Paths.TEXTURES), entry.id + " canonical animation directory")
	for path in ["res://scenes/camp/camp_dock.tscn", "res://scenes/camp/camp_scenery.tscn", "res://scenes/camp/camp_foreground.tscn"]:
		var packed := load(path) as PackedScene
		check(packed != null, path + " scene loads")
		if packed != null:
			var instance := packed.instantiate()
			instance.free()
	print("BACKGROUND_ANIMATION_TEST_COMPLETE assets=%d checks=%d failures=%d" % [seen.size(), checks, failures])
	quit(0 if failures == 0 else 1)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
