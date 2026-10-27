extends SceneTree
## Index existing SpriteFrames only; never regenerate or modify artwork.
const ROOT := "res://assets/animations/characters/"

func _initialize() -> void:
	var roles: Array = []
	for category in ["Humans", "Monsters", "Familiars"]:
		_scan(ROOT + category, roles)
	roles.sort_custom(func(a, b): return a.id < b.id)
	var character_count := 0
	var animation_count := 0
	for role in roles:
		if not role.has("parent_id"):
			character_count += 1
		animation_count += role.animations.size()
	var contents := JSON.stringify({"roles": roles, "character_count": character_count, "effect_count": roles.size() - character_count, "animation_count": animation_count}, "\t") + "\n"
	var path := ROOT + "gallery_catalog.json"
	if OS.get_cmdline_user_args().has("--check"):
		if JSON.parse_string(FileAccess.get_file_as_string(path)) != JSON.parse_string(contents):
			push_error("Gallery catalog is stale; run tools/sprite_cleanup/generate_gallery_catalog.gd")
			quit(1)
			return
	else:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(contents)
	print("Gallery: %d characters, %d effects, %d animations" % [character_count, roles.size() - character_count, animation_count])
	quit()

func _scan(path: String, roles: Array) -> void:
	var resource_path := path + "/sprite_frames.tres"
	if FileAccess.file_exists(resource_path):
		var frames := load(resource_path) as SpriteFrames
		if frames == null:
			push_error("Cannot load " + resource_path)
			quit(1)
			return
		var id := path.trim_prefix(ROOT)
		var role := {"id": id, "name": id.get_file(), "resource": resource_path, "scene": path + "/animated_sprite.tscn", "pixel_density": frames.get_meta("pixel_density", 1.0), "animations": []}
		if id.get_slice_count("/") > 3:
			role["parent_id"] = "/".join(id.split("/").slice(0, 3))
		for action in frames.get_animation_names():
			if frames.get_frame_count(action) == 0:
				continue
			role.animations.append({"name": str(action), "frame_count": frames.get_frame_count(action), "fps": frames.get_animation_speed(action), "loop": frames.get_animation_loop(action)})
		roles.append(role)
	for folder in DirAccess.get_directories_at(path):
		_scan(path + "/" + folder, roles)
