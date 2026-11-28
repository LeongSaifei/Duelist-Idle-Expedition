extends SceneTree
## Extract the current stamp art or pack editable PNGs into the atlas and its resource table.

const Catalog = preload("res://scripts/models/codex_almanac_catalog.gd")

const ATLAS_PATH := "res://assets/ui/icons/source/almanac/stamps.png"
const TABLE_PATH := "res://assets/ui/codex/almanac_stamps.tres"
const CELL := Vector2i(24, 24)
const COLUMNS := 16


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--extract":
		quit(0 if _extract(args[1]) else 1)
	elif args.size() == 3 and args[0] == "--build":
		quit(0 if _build(args[1], args[2]) else 1)
	else:
		push_error("Usage: --extract <source-directory> or --build <source-directory> <output-directory>")
		quit(2)


func _extract(destination: String) -> bool:
	var atlas := Image.new()
	var pack := ResourceLoader.load(TABLE_PATH)
	if atlas.load_png_from_buffer(FileAccess.get_file_as_bytes(ATLAS_PATH)) != OK or pack == null:
		push_error("Could not load the installed stamp pack. Import the project first.")
		return false
	var textures: Dictionary = pack.get_meta("textures")
	for key: String in textures:
		var path := _source_path(destination, key)
		if FileAccess.file_exists(path):
			push_error("Choose a new extraction directory. A source file already exists at " + path)
			return false
	for key: String in textures:
		var texture: AtlasTexture = textures[key]
		var path := _source_path(destination, key)
		if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
			push_error("Could not create directory for " + path)
			return false
		if atlas.get_region(Rect2i(texture.region)).save_png(path) != OK:
			push_error("Could not write " + path)
			return false
	print("Extracted %d stamp states to %s." % [textures.size(), destination])
	return true


func _build(source: String, destination: String) -> bool:
	var images: Array[Image] = []
	var indices: Dictionary = {}
	for key in _required_keys():
		var path := _source_path(source, key)
		var image := Image.load_from_file(path)
		if image == null or image.get_size() != CELL:
			push_error("Expected a 24×24 PNG at " + path)
			return false
		image.convert(Image.FORMAT_RGBA8)
		var index := _matching_cell(images, image)
		if index == images.size():
			images.append(image)
		indices[key] = index

	if DirAccess.make_dir_recursive_absolute(destination) != OK:
		push_error("Could not create output directory " + destination)
		return false
	var atlas := Image.create(CELL.x * COLUMNS, CELL.y * ceili(float(images.size()) / COLUMNS), false, Image.FORMAT_RGBA8)
	for index in images.size():
		atlas.blit_rect(images[index], Rect2i(Vector2i.ZERO, CELL), _cell_position(index))
	if atlas.save_png(destination.path_join("stamps.png")) != OK:
		push_error("Could not write stamps.png in " + destination)
		return false
	var table_path := destination.path_join(TABLE_PATH.get_file())
	var error := _write_table(table_path, images.size(), indices)
	if error != OK:
		push_error("Could not write " + table_path)
		return false
	print("Packed %d stamp states into %d cells in %s." % [indices.size(), images.size(), destination])
	return true


static func _required_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for entry in Catalog.resolve_entries({}):
		var key: String = entry.key
		keys.append(key + "/unseen")
		keys.append(key + "/collected")
		if entry.category == Catalog.CAT_TERMS:
			keys.append(key + "/current")
		elif entry.category == Catalog.CAT_SPELLS:
			var slip := "slip_spells:" + String(entry.id)
			keys.append(slip + "/unseen")
			keys.append(slip + "/collected")
	for season in 4:
		keys.append("season:%d" % season)
	return keys


static func _source_path(directory: String, key: String) -> String:
	return directory.path_join(key.replace(":", "/") + ".png")


static func _matching_cell(images: Array[Image], image: Image) -> int:
	var pixels := image.get_data()
	for i in images.size():
		if images[i].get_data() == pixels:
			return i
	return images.size()


static func _cell_position(index: int) -> Vector2i:
	return Vector2i(index % COLUMNS, index / COLUMNS) * CELL


static func _write_table(path: String, cell_count: int, indices: Dictionary) -> Error:
	var table := FileAccess.open(path, FileAccess.WRITE)
	if table == null:
		return FileAccess.get_open_error()
	table.store_line('[gd_resource type="Resource" format=3]')
	table.store_line('')
	table.store_line('[ext_resource type="Texture2D" path="%s" id="1_atlas"]' % ATLAS_PATH)
	for i in cell_count:
		var point := _cell_position(i)
		table.store_string('\n[sub_resource type="AtlasTexture" id="Stamp_%d"]\natlas = ExtResource("1_atlas")\nregion = Rect2(%d, %d, %d, %d)\nfilter_clip = true\n' % [i, point.x, point.y, CELL.x, CELL.y])
	table.store_string('\n[resource]\nmetadata/textures = {\n')
	for key in indices:
		table.store_line('"%s": SubResource("Stamp_%d"),' % [key, indices[key]])
	table.store_line('}')
	table.flush()
	return table.get_error()
