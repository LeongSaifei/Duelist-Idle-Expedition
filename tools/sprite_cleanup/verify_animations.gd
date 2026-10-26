extends SceneTree
var failures := 0
var count := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else "res://outputs/sprite_cleanup/v1/report.json"
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for role in report.roles:
		for output in role.resources:
			var original := "res://assets/animations/characters/" + str(output).get_slice("/animations/", 1)
			var before := load(original) as SpriteFrames
			var after := load(str(output)) as SpriteFrames
			var valid := before != null and after != null
			if valid:
				valid = before.get_animation_names() == after.get_animation_names()
				for action in before.get_animation_names():
					valid = valid and before.get_frame_count(action) == after.get_frame_count(action)
					valid = valid and before.get_animation_loop(action) == after.get_animation_loop(action)
					valid = valid and before.get_animation_speed(action) == after.get_animation_speed(action)
					for frame in before.get_frame_count(action):
						valid = valid and before.get_frame_duration(action, frame) == after.get_frame_duration(action, frame)
						var old_texture := before.get_frame_texture(action, frame)
						var new_texture := after.get_frame_texture(action, frame)
						valid = valid and old_texture != null and new_texture != null
						if old_texture != null and new_texture != null:
							valid = valid and old_texture.get_size() == new_texture.get_size()
			if not valid:
				failures += 1
				push_error("Animation mismatch: " + str(output))
			count += 1
	print("CLEANUP ANIMATIONS: %d resources, %d failures" % [count, failures])
	quit(failures)
