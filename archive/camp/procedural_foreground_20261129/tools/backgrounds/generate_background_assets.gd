extends SceneTree

## Build camp decoration resources from their numbered PNG frames.
const Paths = preload("res://scripts/backgrounds/background_paths.gd")
var _check_only := false
var _stale: Array[String] = []


func _initialize() -> void:
	_check_only = "--check" in OS.get_cmdline_user_args()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Paths.MANIFEST))
	var catalog: Array = []
	var outputs: Dictionary = {}
	for item in manifest["assets"]:
		var folder := Paths.ROOT + str(item.id).get_file() + "/"
		var count := int(item.frames)
		if count < 1 or item.fps <= 0 or outputs.has(folder + "animation.tres"):
			_fail("Invalid animation declaration: " + str(item.id))
			return
		var animation := '[gd_resource type="AnimatedTexture" load_steps=%d format=3]\n\n' % (count + 1)
		var properties := '[resource]\nresource_name = %s\nframes = %d\nspeed_scale = 1.0\n' % [JSON.stringify(item.label), count]
		for i in count:
			var frame := folder + "%03d.png" % i
			if not FileAccess.file_exists(frame):
				_fail("Missing frame: " + frame)
				return
			animation += '[ext_resource type="Texture2D" path=%s id="frame_%d"]\n' % [JSON.stringify(frame), i]
			properties += 'frame_%d/texture = ExtResource("frame_%d")\nframe_%d/duration = %.6f\n' % [i, i, i, 1.0 / item.fps]
		var scene_texture := folder + "animation.tres"
		outputs[scene_texture] = animation + "\n" + properties
		catalog.append({"id": item.id, "label": item.label, "texture": folder + "000.png",
			"animation": scene_texture, "region": item.region})
	outputs[Paths.CATALOG] = JSON.stringify({"asset_count": catalog.size(), "assets": catalog}, "\t", false) + "\n"
	# Validate the whole input before writing any output.
	for path in outputs:
		var contents: String = outputs[path]
		if _check_only:
			if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != contents:
				_stale.append(path)
		else:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				_fail("Cannot write: " + path)
				return
			file.store_string(contents)
			file.close()
	if not _stale.is_empty():
		_fail("Outdated generated assets: " + str(_stale))
		return
	print("BACKGROUND_ASSETS %s: %d assets" % ["verified" if _check_only else "generated", catalog.size()])
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
