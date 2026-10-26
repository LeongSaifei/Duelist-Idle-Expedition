extends SceneTree

## Deterministic atlas and Sprite2D resources, retaining the source PNG alpha.
const LAYOUT := "res://assets/backgrounds/layout.json"
const OUTPUT := "res://assets/backgrounds/godot/"
const ANIMATIONS := "res://assets/animations/backgrounds/"
var _check_only := false
var _stale: Array[String] = []


func _initialize() -> void:
	_check_only = "--check" in OS.get_cmdline_user_args()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var catalog: Array = []
	var outputs: Dictionary = {}
	for sheet in layout["sheets"]:
		var image := Image.load_from_file(ProjectSettings.globalize_path(sheet["source"]))
		if image == null or image.is_empty() or not image.detect_alpha():
			_fail("Expected a transparent PNG: " + sheet["source"])
			return
		for item in sheet["items"]:
			var c: Array = item["cell"]
			var cell := Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
			if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(cell):
				_fail("Cell out of bounds: " + item["id"])
				return
			var used := image.get_region(cell).get_used_rect()
			if not used.has_area():
				_fail("Empty asset: " + item["id"])
				return
			var region := Rect2i(cell.position + used.position, used.size)
			var texture_path: String = OUTPUT + item["id"] + ".tres"
			var scene_path: String = OUTPUT + item["id"] + ".tscn"
			var scene_texture: String = ANIMATIONS + item["id"] + ".tres"
			outputs[texture_path] = (
				'[gd_resource type="AtlasTexture" load_steps=2 format=3]\n\n'
				+ '[ext_resource type="Texture2D" path=%s id="source"]\n\n' % JSON.stringify(sheet["source"])
				+ '[resource]\nresource_name = %s\natlas = ExtResource("source")\n' % JSON.stringify(item["label"])
				+ 'region = Rect2(%d, %d, %d, %d)\nfilter_clip = true\n' % [region.position.x, region.position.y, region.size.x, region.size.y])
			outputs[scene_path] = (
				'[gd_scene load_steps=2 format=3]\n\n'
				+ '[ext_resource type="Texture2D" path=%s id="texture"]\n\n' % JSON.stringify(scene_texture)
				+ '[node name=%s type="Sprite2D"]\n' % JSON.stringify(item["id"].get_file().to_pascal_case())
				+ 'texture_filter = 1\ntexture = ExtResource("texture")\n'
				+ 'offset = Vector2(0, %.1f)\n' % (-region.size.y / 2.0)
				+ 'metadata/background_id = %s\n' % JSON.stringify(item["id"])
				+ 'metadata/label = %s\n' % JSON.stringify(item["label"]))
			catalog.append({"id": item["id"], "label": item["label"],
				"source": sheet["source"], "texture": texture_path, "scene": scene_path,
				"animation": scene_texture, "animated_scene": ANIMATIONS + item["id"] + ".tscn",
				"region": [region.position.x, region.position.y, region.size.x, region.size.y]})
	outputs[OUTPUT + "catalog.json"] = JSON.stringify({"asset_count": catalog.size(), "assets": catalog}, "\t", false) + "\n"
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
	print("BACKGROUND_ASSETS %s: %d sheets, %d assets" % ["verified" if _check_only else "generated", layout["sheets"].size(), catalog.size()])
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
