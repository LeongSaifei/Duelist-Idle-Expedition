@tool
extends EditorImportPlugin

func _get_importer_name() -> String: return "expedition.trimmed_pose"
func _get_visible_name() -> String: return "Transparent character pose"
func _get_recognized_extensions() -> PackedStringArray: return PackedStringArray(["png"])
func _get_save_extension() -> String: return "res"
func _get_resource_type() -> String: return "AtlasTexture"
func _get_priority() -> float: return 0.0
func _get_import_order() -> int: return 0
func _get_preset_count() -> int: return 1
func _get_preset_name(_index: int) -> String: return "Preserve canvas"
func _get_import_options(_path: String, _preset: int) -> Array[Dictionary]:
	return [{"name": "process/fix_alpha_border", "default_value": true}]
func _get_option_visibility(_path: String, _option: StringName, _options: Dictionary) -> bool: return true

func _import(source: String, save_path: String, options: Dictionary, _variants: Array[String], _files: Array[String]) -> Error:
	var image := Image.new()
	var error := image.load_png_from_buffer(FileAccess.get_file_as_bytes(source))
	if error != OK:
		return error
	image.convert(Image.FORMAT_RGBA8)
	var canvas := image.get_size()
	var visible_rect := image.get_used_rect()
	# Keep two transparent texels for the portrait's neighbouring-pixel lighting.
	var rect := visible_rect.grow(2).intersection(Rect2i(Vector2i.ZERO, canvas))
	if not visible_rect.has_area():
		rect = Rect2i(0, 0, 1, 1)
	var pixels := image.get_region(rect)
	if options["process/fix_alpha_border"]:
		pixels.fix_alpha_edges()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(pixels, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var pose := AtlasTexture.new()
	pose.atlas = texture
	pose.region = Rect2(Vector2.ZERO, Vector2(rect.size))
	pose.margin = Rect2(Vector2(rect.position), Vector2(canvas - rect.size))
	pose.filter_clip = true
	pose.set_meta("pose_bounds", visible_rect)
	return ResourceSaver.save(pose, save_path + ".res")
