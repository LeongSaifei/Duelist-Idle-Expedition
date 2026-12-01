extends RefCounted
const Library = preload("res://scripts/views/shared/characters/character_library.gd")
const ROOT := "res://assets/characters/"
const SPRITES := "res://assets/characters/"
const MANIFEST := ROOT + "asset_manifest.json"

func run(_tree: SceneTree, check: Callable) -> void:
	var catalog := Library.new(true)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var all_textures := true
	var all_scenes := true
	var animation_data := true
	for id in catalog.entries:
		var role: Dictionary = catalog.entries[id]
		var expected: Dictionary = manifest.roles.get(id, {})
		var frames: SpriteFrames = catalog.frames(id)
		all_textures = all_textures and frames != null and frames.resource_path == ROOT + str(id).get_slice("/", 0) + "/" + "/".join(str(id).split("/").slice(2)) + "/sprite_frames.tres"
		if frames == null or expected.is_empty():
			animation_data = false
			continue
		animation_data = animation_data and frames.get_animation_names().size() == expected.animations.size()
		for action in expected.animations:
			var name: StringName = action.name
			if not frames.has_animation(name):
				animation_data = false
				continue
			animation_data = animation_data and frames.get_frame_count(name) == action.frames.size()
			animation_data = animation_data and frames.get_animation_loop(name) == action.loop
			animation_data = animation_data and frames.get_animation_speed(name) == action.fps
			for index in frames.get_frame_count(name):
				var texture := frames.get_frame_texture(name, index)
				var size: Array = action.frames[index].size
				animation_data = animation_data and texture.get_size() == Vector2(size[0], size[1])
				# SpriteFrames durations are float32; JSON keeps the rational hold as float64.
				animation_data = animation_data and is_equal_approx(frames.get_frame_duration(name, index), float(action.frames[index].duration))
				if texture is AtlasTexture and not texture.has_meta("pose_bounds"):
					texture = texture.atlas
				all_textures = all_textures and texture != null and texture.resource_path.begins_with(SPRITES)
		var packed := load(role.scene) as PackedScene
		all_scenes = all_scenes and str(role.scene) == ROOT + str(id).get_slice("/", 0) + "/" + "/".join(str(id).split("/").slice(2)) + "/animated_sprite.tscn"
		if packed == null:
			all_scenes = false
		else:
			var actor := packed.instantiate() as AnimatedSprite2D
			all_scenes = all_scenes and actor != null and actor.sprite_frames.resource_path.begins_with(ROOT)
			if actor != null:
				actor.free()
	check.call(all_textures and catalog.entries.size() == manifest.roles.size(), "all active role and effect textures use their character folder without archive references")
	check.call(all_scenes, "all canonical character scenes resolve their current SpriteFrames")
	check.call(animation_data, "asset reorganization preserves every recorded action, frame size, duration, speed and loop flag")
	var legacy := Library.new()
	var legacy_active := true
	for role in legacy.entries.values():
		legacy_active = legacy_active and str(role.resource).begins_with(ROOT)
		for action in role.animations:
			legacy_active = legacy_active and str(action.source).begins_with(SPRITES)
	check.call(legacy_active, "roster and equipment use the same canonical sprite directory as the full codex")
