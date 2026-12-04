extends SceneTree
## Bake geometry and idle texture references from the original SpriteFrames without changing artwork.
const OUTPUT := "res://data/character_idle_previews.json"
const CATALOG := preload("res://assets/characters/gallery_catalog.json")

func _initialize() -> void:
	var records := {}
	for role: Dictionary in CATALOG.data.roles:
		if role.has("parent_id"):
			continue
		var frames := load(role.resource) as SpriteFrames
		var idle := &"idle" if frames.has_animation(&"idle") else StringName(frames.get_animation_names()[0])
		var art: Array = []
		for i in frames.get_frame_count(idle):
			var texture := frames.get_frame_texture(idle, i)
			var frame := {"path": texture.resource_path, "duration": frames.get_frame_duration(idle, i)}
			# An imported PNG may itself be a trimmed AtlasTexture. Loading its path
			# restores that wrapper. Only SpriteFrames-owned regions need reconstruction.
			if texture is AtlasTexture and texture.resource_path.contains("::"):
				var atlas := texture as AtlasTexture
				frame.path = atlas.atlas.resource_path
				frame.region = _rect(atlas.region)
				if atlas.margin != Rect2():
					frame.margin = _rect(atlas.margin)
				if atlas.filter_clip:
					frame.filter_clip = true
			art.append(frame)
		var idle_bounds := Rect2()
		var extent := Vector2.ONE
		for action in frames.get_animation_names():
			var area := Rect2()
			for i in frames.get_frame_count(action):
				var texture := frames.get_frame_texture(action, i)
				var used: Rect2 = texture.get_meta("pose_bounds") if texture.has_meta("pose_bounds") else Rect2(texture.get_image().get_used_rect())
				if used.has_area():
					area = area.merge(used) if area.has_area() else used
			extent = extent.max(area.size)
			if action == idle:
				idle_bounds = area
		var row := {"action": idle, "speed": frames.get_animation_speed(idle), "loop": frames.get_animation_loop(idle),
			"bounds": _rect(idle_bounds), "extent": [extent.x, extent.y], "frames": art}
		records[role.id] = row
	var contents := JSON.stringify(records, "  ", true) + "\n"
	if "--check" in OS.get_cmdline_user_args():
		if JSON.parse_string(contents) != JSON.parse_string(FileAccess.get_file_as_string(OUTPUT)):
			push_error("Idle preview index differs from source SpriteFrames")
			quit(1)
			return
	else:
		var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
		if file == null:
			quit(1)
			return
		file.store_string(contents)
	print("IDLE_PREVIEWS: %d characters" % records.size())
	quit()

func _rect(value: Rect2) -> Array:
	return [value.position.x, value.position.y, value.size.x, value.size.y]
