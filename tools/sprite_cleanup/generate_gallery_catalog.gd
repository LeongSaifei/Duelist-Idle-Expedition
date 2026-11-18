extends SceneTree
## Index existing SpriteFrames only; never regenerate or modify artwork.
const ROOT := "res://assets/animations/characters/"
var _existing: Dictionary = {}

func _initialize() -> void:
	if FileAccess.file_exists(ROOT + "gallery_catalog.json"):
		for role in JSON.parse_string(FileAccess.get_file_as_string(ROOT + "gallery_catalog.json")).roles:
			_existing[str(role.id)] = role
	var roles: Array = []
	for category in preload("res://scripts/models/character_names.gd").CATEGORIES:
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
	var args := OS.get_cmdline_user_args()
	if "--output" in args:
		path = args[args.find("--output") + 1]
	if OS.get_cmdline_user_args().has("--check"):
		if not _same_value(JSON.parse_string(FileAccess.get_file_as_string(path)), JSON.parse_string(contents)):
			push_error("Gallery catalog is stale; run tools/sprite_cleanup/generate_gallery_catalog.gd")
			quit(1)
			return
	else:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(contents)
	print("Gallery: %d characters, %d effects, %d animations" % [character_count, roles.size() - character_count, animation_count])
	quit()

func _same_value(a: Variant, b: Variant) -> bool:
	# Godot's JSON writer rounds long decimal FPS values. Ignore only that
	# round-trip error; IDs, ordering, frame counts and metadata stay strict.
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size(): return false
		for key in a:
			if not b.has(key) or not _same_value(a[key], b[key]): return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size(): return false
		for index in a.size():
			if not _same_value(a[index], b[index]): return false
		return true
	if typeof(a) == TYPE_FLOAT and typeof(b) == TYPE_FLOAT:
		return absf(a-b) <= 1e-12 * maxf(1.0, maxf(absf(a), absf(b)))
	return a == b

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
		for key in ["logical_body_height", "logical_canvas", "logical_pivot"]:
			if _existing.get(id, {}).has(key):
				role[key] = _existing[id][key]
		if id.get_slice_count("/") > 3:
			role["parent_id"] = "/".join(id.split("/").slice(0, 3))
		for action in frames.get_animation_names():
			if frames.get_frame_count(action) == 0:
				continue
			role.animations.append({"name": str(action), "frame_count": frames.get_frame_count(action), "fps": frames.get_animation_speed(action), "loop": frames.get_animation_loop(action)})
		roles.append(role)
	for folder in DirAccess.get_directories_at(path):
		_scan(path + "/" + folder, roles)
