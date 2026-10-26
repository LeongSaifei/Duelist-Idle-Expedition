extends RefCounted
const Library = preload("res://scripts/views/character_library.gd")
const PREFIX := "res://assets/pixel_style/samurai_dark_v1/"

func run(_tree: SceneTree, check: Callable) -> void:
	var catalog := Library.new(true)
	var all_textures := true
	var all_scenes := true
	var animation_data := true
	var resource_count := 0
	for id in catalog.entries:
		var role: Dictionary = catalog.entries[id]
		var frames: SpriteFrames = catalog.frames(id)
		var original := load("res://assets/animations/characters/" + str(id) + "/sprite_frames.tres") as SpriteFrames
		all_textures = all_textures and frames != null and frames.resource_path.begins_with(PREFIX)
		if frames == null or original == null:
			animation_data = false
			continue
		animation_data = animation_data and frames.get_animation_names() == original.get_animation_names()
		for action in frames.get_animation_names():
			animation_data = animation_data and frames.get_frame_count(action) == original.get_frame_count(action)
			animation_data = animation_data and frames.get_animation_loop(action) == original.get_animation_loop(action)
			animation_data = animation_data and frames.get_animation_speed(action) == original.get_animation_speed(action)
			for index in frames.get_frame_count(action):
				var texture := frames.get_frame_texture(action, index)
				if texture is AtlasTexture:
					texture = texture.atlas
				all_textures = all_textures and texture != null and texture.resource_path.begins_with(PREFIX + "sprites/")
				animation_data = animation_data and frames.get_frame_duration(action, index) == original.get_frame_duration(action, index)
		var packed := load(role.scene) as PackedScene
		if packed == null:
			all_scenes = false
		else:
			var actor := packed.instantiate() as AnimatedSprite2D
			all_scenes = all_scenes and actor != null and actor.sprite_frames.resource_path.begins_with(PREFIX)
			if actor != null:
				actor.free()
		resource_count += 1
	check.call(all_textures and resource_count == catalog.entries.size(), "all character and effect textures use the published cleanup assets, including atlas textures")
	check.call(all_scenes, "all published character scenes use cleaned SpriteFrames without original UID redirects")
	check.call(animation_data, "switching art preserves actions, frame counts, durations, speeds and loop flags")
	var legacy := Library.new()
	var legacy_active := true
	for role in legacy.entries.values():
		legacy_active = legacy_active and str(role.resource).begins_with(PREFIX)
		for action in role.animations:
			legacy_active = legacy_active and str(action.source).begins_with(PREFIX)
	check.call(legacy_active, "roster and equipment catalog use cleaned images as well as the full codex")
