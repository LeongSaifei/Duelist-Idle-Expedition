extends SceneTree

const Catalog = preload("res://scripts/models/codex_almanac_catalog.gd")
const CodexArt = preload("res://scripts/views/codex_almanac_art.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const SIZE := 24
const COLUMNS := 16

var images: Array[Image] = []
var ids: Dictionary = {}

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)

	for entry in Catalog.resolve_entries({}):
		for collected in [false, true]:
			entry.collected = collected
			_register(_key(entry.key, collected), CodexArt.entry_stamp_texture(entry))
		if entry.category == Catalog.CAT_TERMS:
			entry.active = true
			_register(String(entry.key) + "/current", CodexArt.entry_stamp_texture(entry))
		elif entry.category == Catalog.CAT_SPELLS:
			for collected in [false, true]:
				_register(_key("slip_spells:" + String(entry.id), collected), AlmanacArt.spell_stamp_texture(entry.id, collected))
	for season in 4:
		_register("season:%d" % season, AlmanacArt.solar_term_stamp_texture(season))

	var atlas := Image.create(SIZE * COLUMNS, SIZE * ceili(float(images.size()) / COLUMNS), false, Image.FORMAT_RGBA8)
	for i in images.size():
		atlas.blit_rect(images[i], Rect2i(Vector2i.ZERO, Vector2i(SIZE, SIZE)), _position(i))
	if atlas.save_png(folder.path_join("stamps.png")) != OK:
		quit(1)
		return
	var manifest := FileAccess.open(folder.path_join("stamps.tres"), FileAccess.WRITE)
	manifest.store_line('[gd_resource type="Resource" format=3]')
	manifest.store_line('')
	manifest.store_line('[ext_resource type="Texture2D" path="res://assets/ui/icons/source/almanac/stamps.png" id="1_atlas"]')
	for i in images.size():
		var pos := _position(i)
		manifest.store_string('\n[sub_resource type="AtlasTexture" id="Stamp_%d"]\natlas = ExtResource("1_atlas")\nregion = Rect2(%d, %d, %d, %d)\nfilter_clip = true\n' % [i, pos.x, pos.y, SIZE, SIZE])
	manifest.store_string('\n[resource]\nmetadata/textures = {\n')
	for key in ids:
		manifest.store_line('"%s": SubResource("Stamp_%d"),' % [key, ids[key]])
	manifest.store_string('}\n')
	manifest.close()
	var expected := FileAccess.open(folder.path_join("pixels.json"), FileAccess.WRITE)
	var pixels := {}
	for key in ids:
		pixels[key] = Marshalls.raw_to_base64(images[ids[key]].get_data())
	expected.store_string(JSON.stringify(pixels))
	expected.close()
	print("Exported %d stamp states in %d distinct 24×24 cells" % [ids.size(), images.size()])
	quit()

static func _key(id: String, collected: bool) -> String:
	return id + ("/collected" if collected else "/unseen")

static func _position(index: int) -> Vector2i:
	return Vector2i(index % COLUMNS, index / COLUMNS) * SIZE

func _register(key: String, texture: Texture2D) -> void:
	var image := texture.get_image()
	assert(image.get_size() == Vector2i(SIZE, SIZE))
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	for i in images.size():
		if data == images[i].get_data():
			ids[key] = i
			return
	ids[key] = images.size()
	images.append(image)
