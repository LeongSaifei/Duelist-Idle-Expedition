@tool
extends RefCounted
## Four seasonal emblems for the camp bar, independent of the collected stamps.
static var _textures := {}

static func texture(season: int, size := 16) -> Texture2D:
	var key := Vector2i(season, size)
	if not _textures.has(key):
		var painter = new()
		painter.image = Image.create(size, size, false, Image.FORMAT_RGBA8)
		if size < 16 and season == 3:
			painter._paint_small_snowflake(size)
		else:
			painter._paint(season)
		_textures[key] = ImageTexture.create_from_image(painter.image)
	return _textures[key]

static func clear_cache() -> void:
	_textures.clear()

static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)

var image: Image
const INK := Color("2e231b")

func _px(x: int, y: int, w: int, h: int, color: Color) -> void:
	var scale := image.get_width() / 16.0
	var start := Vector2i((Vector2(x, y) * scale).round())
	var end := Vector2i((Vector2(x + w, y + h) * scale).round())
	image.fill_rect(Rect2i(start, (end - start).max(Vector2i.ONE)), color)

func _paint_small_snowflake(size: int) -> void:
	var ice := Color("5e8ca0")
	var core := size / 2 - 1
	image.fill_rect(Rect2i(1, core, size - 2, 2), ice)
	image.fill_rect(Rect2i(core, 1, 2, size - 2), ice)
	for y: int in [2, size - 4]:
		for x: int in [2, size - 4]:
			image.fill_rect(Rect2i(x, y, 2, 2), ice)
	image.fill_rect(Rect2i(core, core, 2, 2), Color("b9dce6"))

func _paint(season: int) -> void:
	match season:
		0:
			# Spring: 5-petal pixel sakura blossom
			var petal := Color("c97b8a")
			var hi := Color("f0bcc4")
			var core := Color("f3d886")
			_px(6, 1, 4, 4, INK)
			_px(1, 5, 14, 4, INK)
			_px(3, 9, 10, 5, INK)
			_px(7, 2, 2, 3, hi)
			_px(2, 6, 4, 2, hi)
			_px(10, 6, 4, 2, petal)
			_px(4, 9, 3, 4, petal)
			_px(9, 9, 3, 4, petal)
			_px(5, 5, 6, 5, petal)
			_px(7, 6, 2, 2, core)
		1:
			# Summer: pixel radiant sun
			var gold := Color("d49a3d")
			var hi := Color("f5df96")
			_px(7, 1, 2, 2, gold)
			_px(7, 13, 2, 2, gold)
			_px(1, 7, 2, 2, gold)
			_px(13, 7, 2, 2, gold)
			_px(3, 3, 1, 1, gold)
			_px(12, 3, 1, 1, gold)
			_px(3, 12, 1, 1, gold)
			_px(12, 12, 1, 1, gold)
			_px(6, 4, 4, 8, INK)
			_px(4, 6, 8, 4, INK)
			_px(5, 5, 6, 6, gold)
			_px(6, 6, 3, 2, hi)
		2:
			# Autumn: pixel crimson maple leaf
			var red := Color("b85337")
			var hi := Color("de7c52")
			var stem := Color("69462b")
			_px(7, 1, 2, 3, INK)
			_px(4, 3, 8, 3, INK)
			_px(2, 5, 12, 4, INK)
			_px(4, 9, 8, 3, INK)
			_px(7, 2, 2, 3, hi)
			_px(5, 4, 6, 2, hi)
			_px(3, 6, 10, 2, red)
			_px(5, 8, 6, 3, red)
			_px(6, 5, 3, 2, hi)
			_px(7, 11, 2, 4, stem)
		3:
			# Winter: pixel crystalline snowflake
			var ice := Color("5e8ca0")
			var hi := Color("b9dce6")
			_px(7, 1, 2, 14, ice)
			_px(1, 7, 14, 2, ice)
			_px(3, 3, 2, 2, ice)
			_px(11, 3, 2, 2, ice)
			_px(3, 11, 2, 2, ice)
			_px(11, 11, 2, 2, ice)
			_px(5, 5, 6, 6, ice)
			_px(6, 6, 4, 4, hi)
			_px(7, 2, 2, 12, hi)
			_px(2, 7, 12, 2, hi)
			_px(7, 7, 2, 2, Color("f7f3e6"))
