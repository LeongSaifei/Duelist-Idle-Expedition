extends SceneTree
## Capture the active animation contract before moving files.
const Library = preload("res://scripts/views/shared/characters/character_library.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	var library := Library.new(true)
	var roles: Dictionary = {}
	for id in library.entries:
		var entry: Dictionary = library.entries[id]
		var frames: SpriteFrames = library.frames(id)
		var animations: Array = []
		for action in frames.get_animation_names():
			var poses: Array = []
			for index in frames.get_frame_count(action):
				var size := frames.get_frame_texture(action, index).get_size()
				poses.append({"duration": frames.get_frame_duration(action, index), "size": [size.x, size.y]})
			animations.append({"name": str(action), "fps": frames.get_animation_speed(action), "loop": frames.get_animation_loop(action), "frames": poses})
		var actor := (load(entry.scene) as PackedScene).instantiate() as AnimatedSprite2D
		roles[id] = {"pixel_density": library.pixel_density(id), "animations": animations,
			"scene": {"scale": [actor.scale.x, actor.scale.y], "offset": [actor.offset.x, actor.offset.y], "centered": actor.centered, "texture_filter": actor.texture_filter, "autoplay": str(actor.autoplay)}}
		actor.free()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(roles, "\t"))
	print("Captured active animation contracts: ", roles.size())
	quit()
