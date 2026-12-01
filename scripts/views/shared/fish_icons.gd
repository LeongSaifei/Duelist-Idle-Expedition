class_name FishIcons
extends RefCounted
## Procedural 32x32 crisp pixel-art icon generator for all 28 pond fish, coffers & seasonal Kings.
## Decoupled from scripts/models/ via CampForageContract; cached per fish_id for zero per-frame alloc.

const ForageContract = preload("res://scripts/contracts/camp_forage_contract.gd")
const SIZE := 32

static var _cache: Dictionary = {}


static func has_fish(fish_id: String) -> bool:
	return not ForageContract.fish_def(fish_id).is_empty()


static func texture(fish_id: String) -> Texture2D:
	if _cache.has(fish_id):
		return _cache[fish_id]
	var def := ForageContract.fish_def(fish_id)
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if not def.is_empty():
		var shape := String(def.get("shape", "carp"))
		var body_col := Color(String(def.get("color", "9aa8b6")))
		var accent_col := Color(String(def.get("accent", "e8eef4")))
		var rarity := String(def.get("rarity", "common"))
		_paint_fish(img, shape, body_col, accent_col, rarity, fish_id.hash())
	var tex := ImageTexture.create_from_image(img)
	_cache[fish_id] = tex
	return tex


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and x < SIZE and y >= 0 and y < SIZE:
		img.set_pixel(x, y, col)


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(img, xx, yy, col)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	for y in range(maxi(0, int(floor(cy - ry - 1))), mini(SIZE, int(ceil(cy + ry + 2)))):
		for x in range(maxi(0, int(floor(cx - rx - 1))), mini(SIZE, int(ceil(cx + rx + 2)))):
			var dx := (float(x) + 0.5 - cx) / maxf(0.5, rx)
			var dy := (float(y) + 0.5 - cy) / maxf(0.5, ry)
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, col)


static func _add_outline(img: Image, outline_col: Color) -> void:
	var src := img.duplicate() as Image
	var dirs := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(SIZE):
		for x in range(SIZE):
			if src.get_pixel(x, y).a > 0.05:
				continue
			for d: Vector2i in dirs:
				var nx := x + d.x
				var ny := y + d.y
				if nx >= 0 and nx < SIZE and ny >= 0 and ny < SIZE and src.get_pixel(nx, ny).a > 0.5:
					img.set_pixel(x, y, outline_col)
					break


static func _paint_fish(img: Image, shape: String, body: Color, accent: Color, rarity: String, seed_v: int) -> void:
	var ink := Color("1c1614")
	var dark := body.darkened(0.32)
	var hi := body.lightened(0.28)
	var fin := accent.darkened(0.12)

	match shape:
		"coffer":
			# Lacquered wooden river coffer with brass clasps & water sheen
			_rect(img, 6, 11, 20, 14, body)
			_rect(img, 6, 11, 20, 5, hi)
			_rect(img, 6, 21, 20, 4, dark)
			_rect(img, 6, 15, 20, 2, ink)
			_rect(img, 9, 11, 2, 14, accent)
			_rect(img, 21, 11, 2, 14, accent)
			_rect(img, 14, 14, 4, 4, accent.lightened(0.25))
			_px(img, 15, 16, ink)
			_px(img, 16, 16, ink)
			_add_outline(img, ink)
		"shell":
			# Fan-ribbed river clam / spiral conch shell with pearl sheen
			_ellipse(img, 16.0, 18.0, 9.5, 7.5, body)
			_ellipse(img, 16.0, 16.0, 7.5, 5.0, hi)
			_ellipse(img, 16.0, 22.0, 5.0, 3.0, dark)
			for rx in [10, 13, 16, 19, 22]:
				_rect(img, rx, 13, 1, 8, dark)
			_ellipse(img, 16.0, 18.5, 3.0, 2.2, accent)
			_px(img, 15, 17, Color("fffcf2"))
			_add_outline(img, ink)
		"frog":
			# Plump creek frog / mossy pond turtle silhouette
			_ellipse(img, 16.0, 18.0, 8.5, 6.2, body)
			_ellipse(img, 16.0, 16.5, 6.5, 4.0, hi)
			_ellipse(img, 16.0, 21.0, 5.5, 2.5, accent)
			# Fore & hind legs
			_rect(img, 8, 21, 4, 3, dark)
			_rect(img, 20, 21, 4, 3, dark)
			# Perky eyes on top
			_rect(img, 11, 11, 3, 3, body)
			_rect(img, 18, 11, 3, 3, body)
			_px(img, 12, 12, Color("fff8e6"))
			_px(img, 19, 12, Color("fff8e6"))
			_px(img, 12, 13, ink)
			_px(img, 19, 13, ink)
			_add_outline(img, ink)
		"shrimp":
			# Curved river shrimp / crab silhouette with long whiskers
			_ellipse(img, 17.0, 16.0, 7.5, 4.2, body)
			_ellipse(img, 17.0, 14.8, 6.0, 2.2, hi)
			_rect(img, 9, 16, 4, 4, body)
			_rect(img, 7, 19, 4, 3, accent)
			# Banded segments & antennae
			for sx in [14, 17, 20]:
				_rect(img, sx, 13, 1, 6, accent)
			_px(img, 22, 15, ink)
			_px(img, 23, 14, Color("fff8e6"))
			_rect(img, 23, 12, 4, 1, fin)
			_rect(img, 24, 18, 4, 1, fin)
			_add_outline(img, ink)
		"long":
			# Slender undulating eel / loach / sweetfish
			for i in range(18):
				var tx := 6 + i
				var ty := int(round(16.0 + sin(float(i) * 0.42 + float(seed_v % 5)) * 2.4))
				_rect(img, tx, ty - 2, 2, 5, body)
				_px(img, tx, ty - 2, hi)
				_px(img, tx, ty + 2, accent)
			# Tail fin & eye
			_rect(img, 4, 14, 3, 5, fin)
			_px(img, 22, 15, Color("fff8e6"))
			_px(img, 23, 15, ink)
			_add_outline(img, ink)
		"koi":
			# Elegant koi / calico fish with mottled accent patches & flowing fins
			_ellipse(img, 16.5, 16.5, 8.2, 5.2, body)
			_ellipse(img, 16.5, 14.5, 6.4, 2.4, hi)
			# Flowing tail + dorsal + pectoral fins
			_rect(img, 5, 12, 4, 9, fin)
			_rect(img, 4, 11, 2, 3, accent)
			_rect(img, 4, 19, 2, 3, accent)
			_rect(img, 13, 10, 6, 2, accent)
			_rect(img, 15, 21, 5, 2, fin)
			# Calico/brocade patches
			_ellipse(img, 13.5, 15.5, 2.5, 2.2, accent)
			_ellipse(img, 19.0, 17.0, 2.4, 2.0, accent)
			_px(img, 21, 15, Color("fff8e6"))
			_px(img, 22, 15, ink)
			_add_outline(img, ink)
		"king":
			# Majestic legendary seasonal King Fish with flowing veil tail, barbels & golden crown crest
			_ellipse(img, 17.0, 17.0, 8.6, 5.8, body)
			_ellipse(img, 17.0, 14.5, 6.8, 2.8, hi)
			_ellipse(img, 17.0, 20.0, 6.0, 2.0, accent)
			# Grand sweeping veil tail
			_rect(img, 4, 11, 5, 12, fin)
			_rect(img, 3, 9, 3, 5, accent)
			_rect(img, 3, 20, 3, 5, accent)
			# Crest dorsal fin & whisker barbels
			_rect(img, 11, 9, 9, 3, accent)
			_rect(img, 13, 8, 5, 2, Color("ffea98"))
			_rect(img, 25, 18, 3, 1, Color("ffdf7a"))
			_rect(img, 26, 19, 2, 1, Color("ffdf7a"))
			# Golden scale highlights
			for sx in [13, 16, 19]:
				_px(img, sx, 16, accent.lightened(0.25))
				_px(img, sx + 1, 18, hi)
			_px(img, 22, 15, Color("fffbe0"))
			_px(img, 23, 15, ink)
			_add_outline(img, Color("291808"))
		_:
			# Classic rounded carp / crucian / bream silhouette
			_ellipse(img, 16.5, 16.5, 7.6, 5.2, body)
			_ellipse(img, 16.5, 14.5, 5.8, 2.4, hi)
			_ellipse(img, 16.5, 19.5, 5.2, 2.0, accent)
			# Tail + dorsal + ventral fins
			_rect(img, 6, 13, 4, 7, fin)
			_rect(img, 5, 12, 2, 3, dark)
			_rect(img, 5, 18, 2, 3, dark)
			_rect(img, 14, 10, 5, 2, fin)
			_rect(img, 15, 21, 4, 2, dark)
			_px(img, 21, 15, Color("fff8e6"))
			_px(img, 22, 15, ink)
			_add_outline(img, ink)

	# Rarity sparkle pixels for rare / epic / legendary catches
	if rarity in ["rare", "epic", "legendary"]:
		var glint := Color("fff5c2") if rarity == "legendary" else (Color("ffd0a6") if rarity == "epic" else Color("d8ecff"))
		_px(img, 7, 7, glint)
		_px(img, 6, 7, glint.darkened(0.2))
		_px(img, 8, 7, glint.darkened(0.2))
		_px(img, 7, 6, glint.darkened(0.2))
		_px(img, 7, 8, glint.darkened(0.2))
		if rarity == "legendary":
			_px(img, 25, 8, glint)
			_px(img, 24, 8, Color("ffd966"))
			_px(img, 26, 8, Color("ffd966"))
			_px(img, 25, 7, Color("ffd966"))
			_px(img, 25, 9, Color("ffd966"))
			_px(img, 26, 24, glint)
