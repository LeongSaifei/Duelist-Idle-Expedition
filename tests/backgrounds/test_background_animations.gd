extends SceneTree

const Paths = preload("res://scripts/backgrounds/background_paths.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Paths.MANIFEST))
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Paths.PROFILES))["profiles"]
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/backgrounds/metadata/catalog.json"))["assets"]
	check(manifest.asset_count == 98 and manifest.assets.size() == catalog.size(), "all 98 backgrounds covered")
	var seen := {}
	var atlases := {}
	for entry in manifest.assets:
		var id: String = entry.id
		check(not seen.has(id), id + " unique")
		seen[id] = true
		var original := load(Paths.STATIC + id + ".tres") as AtlasTexture
		var original_image := original.get_image()
		var animated := load(entry.texture) as AnimatedTexture
		check(animated != null and animated.frames == int(entry.frames), id + " declared frame count")
		if animated == null:
			continue
		var profile: Dictionary = profiles[id]
		var has_life: bool = "town_life" in entry.effects
		if id.begins_with("town/"):
			check(has_life and animated.frames == 48, id + " complete six-second life cycle")
		var deform: bool = "sway" in entry.effects or "cloth" in entry.effects or "swing" in entry.effects or "wheel" in entry.effects
		var hashes := {}
		var max_activity := 0
		for i in animated.frames:
			check(is_equal_approx(animated.get_frame_duration(i), 1.0 / float(entry.fps)), id + " playback timing")
			var frame := animated.get_frame_texture(i)
			check(frame.get_size() == original.get_size(), id + " original crop dimensions")
			var image := frame.get_image()
			hashes[hash(image.get_data())] = true
			if id == "town/palisade_gate":
				var tick := (i + int(profile.life.phase_offset)) % 48
				if tick >= 7 and tick < 39:
					check(image.get_pixel(225, 100).a == 0.0, "open outdoor gate reveals scenery rather than a solid rectangle")
				if tick < 3 or tick >= 45:
					check(image.get_pixel(180, 100).a == original_image.get_pixel(180, 100).a, "closed gate restores its original panel")
			if has_life:
				var activity := 0
				for values in profile.life.allowed_regions:
					var area := Rect2i(values[0], values[1], values[2], values[3]).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
					for y in range(area.position.y, area.end.y):
						for x in range(area.position.x, area.end.x):
							var a := image.get_pixel(x, y)
							var b := original_image.get_pixel(x, y)
							if a.a > 0 and absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.15:
								activity += 1
				max_activity = maxi(max_activity, activity)
			# Structural assets retain original alpha everywhere; flexible parts may move.
			if not deform:
				var alpha_ok := true
				for y in image.get_height():
					for x in image.get_width():
						var allowed := false
						for slot in profile.get("light_slots", []):
							if Rect2i(slot[0], slot[1], slot[2], slot[3]).has_point(Vector2i(x, y)):
								allowed = true
						if has_life:
							for values in profile.life.allowed_regions:
								if Rect2i(values[0], values[1], values[2], values[3]).has_point(Vector2i(x, y)):
									allowed = true
						if not allowed and image.get_pixel(x, y).a != original_image.get_pixel(x, y).a:
							alpha_ok = false
				check(alpha_ok, id + " fixed silhouette and original transparency")
			if "sway" in entry.effects:
				var foot := Rect2i(0, int(image.get_height() * 0.86), image.get_width(), image.get_height() - int(image.get_height() * 0.86))
				var fixed := true
				for y in range(foot.position.y, foot.end.y):
					for x in image.get_width():
						var a := image.get_pixel(x, y)
						var b := original_image.get_pixel(x, y)
						# RGB under alpha=0 may be rewritten by Godot's alpha-border importer.
						if a.a != b.a or (a.a > 0 and a != b):
							fixed = false
				check(fixed, id + " rooted base remains fixed")
		check(hashes.size() >= 3, id + " at least three distinct animation images")
		if has_life:
			check(max_activity >= (6 if profile.life.mode == "lantern" else 200), id + " prominent activity beyond subtle surface tint")
		for path in [entry.scene]:
			var prefab := load(path) as PackedScene
			check(prefab != null, id + " prefab loads")
			if prefab != null:
				var sprite := prefab.instantiate() as Sprite2D
				check(sprite.texture is AnimatedTexture, id + " animated prefab")
				check(sprite.offset == Vector2(0, -original.get_height() / 2.0), id + " bottom-center anchor")
				sprite.free()
		if not atlases.has(entry.atlas_folder):
			atlases[entry.atlas_folder] = true
			for i in int(entry.frames):
				var texture := load(entry.atlas_folder + "/%03d.png" % i) as Texture2D
				check(texture.get_size() == original.atlas.get_size(), id + " complete atlas dimensions")
	for entry in catalog:
		check(seen.has(entry.id), entry.id + " catalog covered")
		check(entry.animation.begins_with(Paths.TEXTURES), entry.id + " canonical animation directory")
	for path in ["res://scenes/camp/camp_dock.tscn", "res://scenes/camp/camp_scenery.tscn", "res://scenes/dev/previews/background_side_scroller.tscn"]:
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
