@tool
extends RefCounted
## High-craft 28x36 (humans/children) & 28x26 (pets) procedural pixel-art sprite compositor
## for all 14 named Camp Neighbors & Village Pets.
## Designed for exact 2x TEXTURE_FILTER_NEAREST (56x72 / 56x52 screen px) so every neighbor matches
## the 560x350 Teahouse Veranda & 本阵 Courtyard pixel density 1:1 with shaded hair, blinking eyes,
## layered kimono folds/obi, bespoke held craft props, and animated frames (idle_0/idle_1/blink/react).

const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")

const HUMAN_W := 28
const HUMAN_H := 36
const PET_W := 28
const PET_H := 26

const INK := Color("241913")
const SKIN_HI := Color("fae0be")
const SKIN := Color("f2cfa8")
const SKIN_SH := Color("d6aa80")
const BLUSH := Color("e8978e")
const HAIR_DK := Color("261d19")
const HAIR_HI := Color("4a3b34")
const SILVER_DK := Color("b4bcc7")
const SILVER := Color("dce2ea")
const SILVER_HI := Color("f5f7fa")
const WHITE := Color("f4eee0")
const WHITE_SH := Color("d6cbb5")
const VERMILION := Color("b83c2c")
const VERMILION_HI := Color("de5b45")
const VERMILION_DK := Color("82241a")
const GOLD := Color("e6bd5c")
const GOLD_HI := Color("fae398")
const GOLD_DK := Color("a67b2d")
const WOOD := Color("8c613e")
const WOOD_HI := Color("b58457")
const WOOD_DK := Color("593b24")
const IRON := Color("9eb0bd")
const IRON_HI := Color("d0dde6")
const IRON_DK := Color("5c6c78")
const STRAW := Color("cfa863")
const STRAW_HI := Color("ebcb8a")
const STRAW_DK := Color("916f37")
const SAGE := Color("698761")
const SAGE_HI := Color("95b884")
const NAVY_DK := Color("243045")
const NAVY := Color("364863")
const NAVY_HI := Color("4f688a")
const GINGER_HI := Color("f0a356")
const GINGER := Color("d67c32")
const GINGER_DK := Color("9c4d19")
const SHIBA_HI := Color("e6a760")
const SHIBA := Color("cc863e")
const SHIBA_DK := Color("965b23")
const CREAM := Color("faf0dc")
const CREAM_SH := Color("dfd0b6")
const PINK_EAR := Color("e89b99")
const SILHOUETTE := Color("211b17f0")

static var _cache := {} # "id|pose|masked" -> ImageTexture


static func sprite_size_for(npc_id: String) -> Vector2i:
	var arch := String(CampNpcs.npc_of(npc_id).get("archetype", "man"))
	if arch == "pet_cat" or arch == "pet_dog":
		return Vector2i(PET_W, PET_H)
	return Vector2i(HUMAN_W, HUMAN_H)


static func get_texture(npc_id: String, pose := "idle_0", masked := false) -> ImageTexture:
	var key := "%s|%s|%d" % [npc_id, pose, 1 if masked else 0]
	if _cache.has(key):
		return _cache[key]
	var spec := CampNpcs.npc_of(npc_id)
	if spec.is_empty():
		return null
	var arch := String(spec.get("archetype", "man"))
	var img: Image
	if arch == "pet_cat":
		img = _compose_cat(pose)
	elif arch == "pet_dog":
		img = _compose_dog(pose)
	elif arch == "child":
		img = _compose_child(npc_id, spec, pose)
	else:
		img = _compose_adult(npc_id, spec, arch, pose)
	if masked:
		img = _to_silhouette(img)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## The visiting trader shares the adult figure, without registering a permanent neighbor.
static func market_trader_texture(pose: String) -> Texture2D:
	var key := "market_trader|" + pose
	if not _cache.has(key):
		var costume := {"garment": "apron", "tunic": "36567b", "accent": "9d683f", "hat": "kasa"}
		var img := _compose_adult("market_trader", costume, "man", pose)
		# The right sleeve and fingers reach across the cart handle.
		PixelPainter.rect(img, 20, 21, 5, 3, INK)
		PixelPainter.rect(img, 20, 21, 3, 2, NAVY_HI)
		PixelPainter.rect(img, 23, 22, 3, 2, SKIN)
		PixelPainter.pixel(img, 24, 22, SKIN_HI)
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]


static func _to_silhouette(src: Image) -> Image:
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var a := src.get_pixel(x, y).a
			if a > 0.1:
				out.set_pixel(x, y, Color(SILHOUETTE.r, SILHOUETTE.g, SILHOUETTE.b, SILHOUETTE.a * a))
	return out


static func _outlined_rect(img: Image, x: int, y: int, w: int, h: int, fill: Color, hi: Color, sh: Color) -> void:
	PixelPainter.rect(img, x, y, w, h, INK)
	if w > 2 and h > 2:
		PixelPainter.rect(img, x + 1, y + 1, w - 2, h - 2, fill)
		PixelPainter.rect(img, x + 1, y + 1, w - 2, 1, hi)
		PixelPainter.rect(img, x + 1, y + h - 2, w - 2, 1, sh)
		PixelPainter.rect(img, x + w - 2, y + 2, 1, maxi(0, h - 3), sh)


static func _draw_ground_shadow(img: Image, cx: int, gy: int, half_w: int) -> void:
	var sh_a := Color(0.10, 0.07, 0.04, 0.28)
	var sh_b := Color(0.10, 0.07, 0.04, 0.16)
	PixelPainter.rect(img, cx - half_w + 1, gy, half_w * 2 - 2, 2, sh_a)
	PixelPainter.rect(img, cx - half_w, gy, 1, 1, sh_b)
	PixelPainter.rect(img, cx + half_w - 1, gy, 1, 1, sh_b)


static func _compose_adult(npc_id: String, spec: Dictionary, arch: String, pose: String) -> Image:
	var img := Image.create(HUMAN_W, HUMAN_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var is_woman := arch == "woman"
	var is_elder := arch == "elder"
	var garment := String(spec.get("garment", "happi"))
	var tunic := Color(String(spec.get("tunic", "5b8f88")))
	var tunic_hi := tunic.lightened(0.20)
	var tunic_sh := tunic.darkened(0.26)
	var accent := Color(String(spec.get("accent", "f2ecde")))
	var accent_hi := accent.lightened(0.18)
	var accent_sh := accent.darkened(0.24)
	var hat := String(spec.get("hat", "none"))

	var dy := 1 if pose == "sleep" else (-1 if pose == "idle_1" else (-1 if pose == "react" else 0))
	var reacting := pose == "react"
	var blinking := pose == "blink" or pose == "sleep"
	var cx := 14

	_draw_ground_shadow(img, cx, 33, 6)

	# 1. Tabi socks & traditional wooden geta / waraji sandals (y = 30..33)
	var foot_l := cx - 4
	var foot_r := cx + 1
	PixelPainter.rect(img, foot_l, 30, 3, 2, WHITE)
	PixelPainter.rect(img, foot_r, 30, 3, 2, WHITE)
	PixelPainter.rect(img, foot_l - 1, 32, 4, 2, INK)
	PixelPainter.rect(img, foot_l, 32, 2, 1, WOOD_HI)
	PixelPainter.rect(img, foot_r, 32, 4, 2, INK)
	PixelPainter.rect(img, foot_r + 1, 32, 2, 1, WOOD_HI)

	# 2. Layered Traditional Garment & Sleeves (y = 16..30)
	var by := 16 + dy
	if garment == "miko":
		# Crisp white miko chihaya top + wide pleated vermilion hakama
		_outlined_rect(img, cx - 7, by + 1, 14, 7, WHITE, Color("fffdf5"), WHITE_SH)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, VERMILION, VERMILION_HI, VERMILION_DK)
		# Pleat lines on vermilion hakama
		PixelPainter.rect(img, cx - 3, by + 8, 1, 6, VERMILION_DK)
		PixelPainter.rect(img, cx, by + 8, 1, 6, VERMILION_DK)
		PixelPainter.rect(img, cx + 2, by + 8, 1, 6, VERMILION_DK)
		# Red waist cord bow
		PixelPainter.rect(img, cx - 4, by + 6, 8, 2, VERMILION_HI)
		PixelPainter.pixel(img, cx, by + 7, GOLD_HI)
	elif garment == "furisode":
		# Lush trailing sakura furisode sleeves + gold brocade obi
		_outlined_rect(img, cx - 8, by + 1, 16, 8, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, tunic, tunic_hi, tunic_sh)
		# Ornate golden obi sash & obijime knot
		PixelPainter.rect(img, cx - 5, by + 6, 10, 4, accent)
		PixelPainter.rect(img, cx - 5, by + 6, 10, 1, accent_hi)
		PixelPainter.rect(img, cx - 5, by + 9, 10, 1, accent_sh)
		PixelPainter.rect(img, cx - 2, by + 7, 4, 2, VERMILION_HI)
		# Sakura petal dots on trailing sleeves
		PixelPainter.pixel(img, cx - 6, by + 4, WHITE)
		PixelPainter.pixel(img, cx - 5, by + 6, GOLD_HI)
		PixelPainter.pixel(img, cx + 5, by + 5, WHITE)
		PixelPainter.pixel(img, cx + 4, by + 11, GOLD_HI)
	elif garment == "kappogi":
		# Celadon kimono sleeves + crisp white kappogi apron & waist bow
		_outlined_rect(img, cx - 7, by + 1, 14, 7, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, tunic, tunic_hi, tunic_sh)
		# Crisp white kappogi apron front with soft shading
		PixelPainter.rect(img, cx - 4, by + 2, 8, 11, WHITE)
		PixelPainter.rect(img, cx - 4, by + 2, 8, 1, Color("fffdf5"))
		PixelPainter.rect(img, cx + 3, by + 3, 1, 10, WHITE_SH)
		PixelPainter.rect(img, cx - 4, by + 12, 8, 1, WHITE_SH)
		# Apron waist tie
		PixelPainter.rect(img, cx - 5, by + 7, 10, 1, WHITE_SH)
		PixelPainter.rect(img, cx - 1, by + 7, 2, 2, Color("fffdf5"))
	elif garment == "kosode":
		# Herbalist Chizuru: sage kosode + warm ochre shoulder shawl + gold obi
		_outlined_rect(img, cx - 7, by + 1, 14, 7, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, tunic, tunic_hi, tunic_sh)
		# Draped ochre shawl over shoulders
		PixelPainter.rect(img, cx - 6, by + 1, 12, 3, accent)
		PixelPainter.rect(img, cx - 6, by + 1, 12, 1, accent_hi)
		PixelPainter.rect(img, cx - 5, by + 4, 3, 3, accent_sh)
		PixelPainter.rect(img, cx + 2, by + 4, 3, 3, accent_sh)
		# Waist obi
		PixelPainter.rect(img, cx - 5, by + 8, 10, 2, accent_sh)
		PixelPainter.rect(img, cx - 2, by + 8, 4, 2, GOLD_HI)
	elif garment == "apron":
		# Blacksmith Genzo / Carpenter Tatsukichi: sturdy work tunic + leather/cloth craftsman apron
		_outlined_rect(img, cx - 7, by + 1, 14, 8, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 7, 12, 7, tunic_sh, tunic, INK)
		# Thick artisan front apron + shoulder straps + brass clasp
		PixelPainter.rect(img, cx - 4, by + 3, 8, 10, accent)
		PixelPainter.rect(img, cx - 4, by + 3, 8, 1, accent_hi)
		PixelPainter.rect(img, cx + 3, by + 4, 1, 9, accent_sh)
		PixelPainter.rect(img, cx - 3, by + 1, 1, 3, accent_sh)
		PixelPainter.rect(img, cx + 2, by + 1, 1, 3, accent_sh)
		PixelPainter.pixel(img, cx - 3, by + 3, GOLD)
		PixelPainter.pixel(img, cx + 2, by + 3, GOLD)
	elif garment == "hakama":
		# Drummer Raizo: crimson festival happi top + wide pleated indigo hakama
		_outlined_rect(img, cx - 7, by + 1, 14, 7, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 7, by + 6, 14, 9, NAVY, NAVY_HI, NAVY_DK)
		# Golden festival lapel trim & obi
		PixelPainter.rect(img, cx - 2, by + 1, 1, 5, GOLD_HI)
		PixelPainter.rect(img, cx + 1, by + 1, 1, 5, GOLD_HI)
		PixelPainter.rect(img, cx - 5, by + 6, 10, 2, accent)
		# Hakama pleats
		PixelPainter.rect(img, cx - 4, by + 9, 1, 5, NAVY_DK)
		PixelPainter.rect(img, cx, by + 9, 1, 5, NAVY_DK)
		PixelPainter.rect(img, cx + 3, by + 9, 1, 5, NAVY_DK)
	elif garment == "ronin_cloak":
		# Watchman Tetsuzo: layered night cloak with shoulder mantle & brass clasp
		_outlined_rect(img, cx - 8, by + 1, 16, 13, tunic, tunic_hi, tunic_sh)
		PixelPainter.rect(img, cx - 7, by + 1, 14, 4, tunic_sh)
		PixelPainter.rect(img, cx - 7, by + 1, 14, 1, tunic_hi)
		# Straw rain-trim hem & warm golden clasp
		PixelPainter.rect(img, cx - 6, by + 12, 12, 2, STRAW_DK)
		PixelPainter.rect(img, cx - 1, by + 4, 2, 2, GOLD_HI)
	elif garment == "monk_robe":
		# Monk Genkai: flowing sage robe + diagonal golden kesa surplice
		_outlined_rect(img, cx - 7, by + 1, 14, 14, tunic, tunic_hi, tunic_sh)
		# Diagonal woven golden kesa stole
		for k in range(7):
			PixelPainter.rect(img, cx - 5 + k, by + 2 + k, 3, 2, GOLD if k % 2 == 0 else GOLD_HI)
		PixelPainter.rect(img, cx - 5, by + 8, 10, 2, GOLD_DK)
	elif garment == "haori_elder":
		# Storyteller Soan: open slate haori jacket over crisp white kimono + ochre obi
		_outlined_rect(img, cx - 7, by + 1, 14, 13, tunic, tunic_hi, tunic_sh)
		PixelPainter.rect(img, cx - 2, by + 1, 4, 12, WHITE)
		PixelPainter.rect(img, cx - 3, by + 7, 6, 2, GOLD_DK)
		PixelPainter.pixel(img, cx - 2, by + 5, GOLD_HI)
		PixelPainter.pixel(img, cx + 1, by + 5, GOLD_HI)
	else:
		_outlined_rect(img, cx - 7, by + 1, 14, 13, tunic, tunic_hi, tunic_sh)
		PixelPainter.rect(img, cx - 5, by + 7, 10, 2, accent)

	# Crisp diagonal white V-collar (半襟) at throat
	PixelPainter.rect(img, cx - 2, by + 1, 4, 2, WHITE)
	PixelPainter.pixel(img, cx - 1, by + 3, WHITE)
	PixelPainter.pixel(img, cx, by + 3, WHITE)

	# 3. Expressive Shaded Head & Face (y = 5..16)
	var hy := 6 + dy
	var head_col := SILVER if is_elder else HAIR_DK
	var head_hi := SILVER_HI if is_elder else HAIR_HI
	# Head outline & hair dome
	PixelPainter.rect(img, cx - 5, hy, 10, 10, INK)
	PixelPainter.rect(img, cx - 4, hy - 1, 8, 11, INK)
	# Hair top & side locks
	PixelPainter.rect(img, cx - 4, hy, 8, 4, head_col)
	PixelPainter.rect(img, cx - 3, hy, 6, 1, head_hi)
	PixelPainter.rect(img, cx - 4, hy + 3, 1, 6 if is_woman else 4, head_col)
	PixelPainter.rect(img, cx + 3, hy + 3, 1, 6 if is_woman else 4, head_col)
	# Warm shaded face
	PixelPainter.rect(img, cx - 3, hy + 3, 6, 6, SKIN)
	PixelPainter.rect(img, cx - 3, hy + 3, 6, 1, SKIN_HI)
	PixelPainter.rect(img, cx - 3, hy + 8, 6, 1, SKIN_SH)
	# Subtle blush on women
	if is_woman:
		PixelPainter.pixel(img, cx - 3, hy + 6, BLUSH)
		PixelPainter.pixel(img, cx + 2, hy + 6, BLUSH)
	# Expressive eyes (with natural blink & joyful curved eyes on react!)
	if blinking or (reacting and is_elder):
		PixelPainter.rect(img, cx - 2, hy + 6, 2, 1, INK)
		PixelPainter.rect(img, cx + 1, hy + 6, 2, 1, INK)
	else:
		PixelPainter.rect(img, cx - 2, hy + 5, 2, 2, INK)
		PixelPainter.rect(img, cx + 1, hy + 5, 2, 2, INK)
		PixelPainter.pixel(img, cx - 2, hy + 5, WHITE)
		PixelPainter.pixel(img, cx + 1, hy + 5, WHITE)
	# Gentle mouth / elder beard
	if is_elder and hat == "elder_beard":
		PixelPainter.rect(img, cx - 2, hy + 8, 4, 2, SILVER)
		PixelPainter.rect(img, cx - 1, hy + 10, 2, 2, SILVER_HI)
		PixelPainter.rect(img, cx - 2, hy + 4, 2, 1, SILVER_HI)
		PixelPainter.rect(img, cx + 1, hy + 4, 2, 1, SILVER_HI)
	elif reacting:
		PixelPainter.rect(img, cx - 1, hy + 8, 2, 1, Color("b85d52"))
	else:
		PixelPainter.pixel(img, cx, hy + 8, SKIN_SH)

	# 4. Detailed Headwear & Hair Ornaments
	match hat:
		"bun":
			PixelPainter.rect(img, cx - 2, hy - 3, 4, 3, INK)
			PixelPainter.rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			PixelPainter.rect(img, cx - 4, hy - 2, 8, 1, WOOD_HI)
		"hairpin":
			PixelPainter.rect(img, cx - 2, hy - 3, 4, 3, INK)
			PixelPainter.rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			PixelPainter.rect(img, cx - 4, hy - 2, 3, 1, GOLD_HI)
			PixelPainter.rect(img, cx + 2, hy - 2, 2, 2, VERMILION_HI if npc_id == "tea_maiden_hotaru" else GOLD_HI)
			PixelPainter.pixel(img, cx + 2, hy - 2, GOLD_HI if npc_id == "tea_maiden_hotaru" else SAGE_HI)
		"ribbon":
			PixelPainter.rect(img, cx - 3, hy - 2, 6, 2, INK)
			PixelPainter.rect(img, cx - 5, hy + 1, 2, 5, VERMILION)
			PixelPainter.rect(img, cx - 5, hy + 1, 1, 4, VERMILION_HI)
			PixelPainter.rect(img, cx + 3, hy + 1, 2, 4, VERMILION)
		"headband":
			PixelPainter.rect(img, cx - 4, hy + 2, 8, 2, WHITE)
			PixelPainter.rect(img, cx - 4, hy + 3, 8, 1, WHITE_SH)
			PixelPainter.rect(img, cx + 4, hy + 2, 2, 2, WHITE)
		"headband_red":
			PixelPainter.rect(img, cx - 4, hy + 2, 8, 2, VERMILION_HI)
			PixelPainter.rect(img, cx - 4, hy + 3, 8, 1, VERMILION_DK)
			PixelPainter.rect(img, cx + 4, hy + 2, 2, 3, VERMILION_HI)
			PixelPainter.pixel(img, cx + 5, hy + 4, VERMILION)
		"kasa":
			# Woven bamboo conical kasa hat with rim shading
			PixelPainter.rect(img, cx - 8, hy + 1, 16, 2, INK)
			PixelPainter.rect(img, cx - 7, hy + 1, 14, 1, STRAW_DK)
			PixelPainter.rect(img, cx - 6, hy - 1, 12, 2, STRAW)
			PixelPainter.rect(img, cx - 4, hy - 2, 8, 2, STRAW_HI)
			PixelPainter.rect(img, cx - 2, hy - 3, 4, 1, STRAW)
		"elder_bun":
			PixelPainter.rect(img, cx - 2, hy - 3, 4, 3, SILVER_DK)
			PixelPainter.rect(img, cx - 1, hy - 2, 2, 2, SILVER_HI)
		"chonmage":
			PixelPainter.rect(img, cx - 2, hy - 3, 4, 3, INK)
			PixelPainter.rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			PixelPainter.rect(img, cx - 2, hy - 1, 4, 1, GOLD)
		"jade_pin":
			PixelPainter.rect(img, cx - 2, hy - 3, 4, 3, INK)
			PixelPainter.rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			PixelPainter.rect(img, cx - 4, hy - 2, 8, 1, GOLD_HI)
			PixelPainter.rect(img, cx + 2, hy - 2, 2, 2, SAGE_HI)
		"summer_hat":
			PixelPainter.rect(img, cx - 7, hy, 14, 2, INK)
			PixelPainter.rect(img, cx - 6, hy, 12, 1, STRAW_HI)
			PixelPainter.rect(img, cx - 4, hy - 2, 8, 2, STRAW)
			PixelPainter.rect(img, cx - 4, hy - 1, 8, 1, VERMILION)

	# 5. Bespoke Held Craft Props (animated flourish on react!)
	var prop_dy := -2 if reacting else (1 if pose == "idle_1" else 0)
	match npc_id:
		"innkeeper_osuzu":
			# Lacquer tea tray + celadon cup + tiny rising steam
			PixelPainter.rect(img, cx + 5, by + 6 + prop_dy, 7, 2, WOOD_DK)
			PixelPainter.rect(img, cx + 6, by + 4 + prop_dy, 4, 2, Color("d4e6da"))
			PixelPainter.pixel(img, cx + 7, by + 4 + prop_dy, SAGE_HI)
			PixelPainter.pixel(img, cx + 7, by + 2 + prop_dy, Color(1, 1, 1, 0.72))
			PixelPainter.pixel(img, cx + 8, by + 1 + prop_dy, Color(1, 1, 1, 0.50))
		"blacksmith_genzo":
			# Forged iron smith hammer held at side/raised
			PixelPainter.rect(img, cx + 6, by + 2 + prop_dy, 2, 9, WOOD)
			PixelPainter.rect(img, cx + 6, by + 2 + prop_dy, 1, 9, WOOD_HI)
			_outlined_rect(img, cx + 4, by - 1 + prop_dy, 6, 4, IRON, IRON_HI, IRON_DK)
		"storyteller_soan":
			# Open cream-and-vermilion folding fan
			PixelPainter.rect(img, cx + 5, by + 4 + prop_dy, 6, 4, INK)
			PixelPainter.rect(img, cx + 6, by + 4 + prop_dy, 4, 3, WHITE)
			PixelPainter.rect(img, cx + 7, by + 5 + prop_dy, 2, 1, VERMILION_HI)
			PixelPainter.rect(img, cx + 7, by + 7 + prop_dy, 2, 2, WOOD)
		"shrine_kaede":
			# Golden kagura ritual bell + trailing crimson ribbon
			PixelPainter.rect(img, cx + 6, by + 3 + prop_dy, 2, 7, WOOD)
			PixelPainter.rect(img, cx + 5, by + 1 + prop_dy, 4, 4, GOLD)
			PixelPainter.pixel(img, cx + 6, by + 1 + prop_dy, GOLD_HI)
			PixelPainter.pixel(img, cx + 8, by + 2 + prop_dy, GOLD_HI)
			PixelPainter.rect(img, cx + 8, by + 5 + prop_dy, 1, 5, VERMILION_HI)
		"tea_maiden_hotaru":
			# Matcha tea bowl + bamboo whisk
			PixelPainter.rect(img, cx + 5, by + 5 + prop_dy, 5, 4, INK)
			PixelPainter.rect(img, cx + 6, by + 6 + prop_dy, 3, 2, Color("5c8266"))
			PixelPainter.rect(img, cx + 6, by + 5 + prop_dy, 3, 1, SAGE_HI)
			PixelPainter.pixel(img, cx + 7, by + 3 + prop_dy, STRAW_HI)
		"monk_genkai":
			# Tall bronze ringed shakujo staff
			PixelPainter.rect(img, cx + 7, by - 2 + prop_dy, 2, 17, WOOD_DK)
			PixelPainter.rect(img, cx + 7, by - 2 + prop_dy, 1, 16, WOOD_HI)
			PixelPainter.rect(img, cx + 6, by - 5 + prop_dy, 4, 4, GOLD)
			PixelPainter.rect(img, cx + 7, by - 4 + prop_dy, 2, 2, Color(0, 0, 0, 0))
			PixelPainter.pixel(img, cx + 6, by - 5 + prop_dy, GOLD_HI)
		"watchman_tetsuzo":
			# Warm glowing paper lantern held forward
			PixelPainter.rect(img, cx + 6, by + 3 + prop_dy, 5, 1, WOOD_DK)
			PixelPainter.rect(img, cx + 7, by + 4 + prop_dy, 4, 7, INK)
			PixelPainter.rect(img, cx + 8, by + 5 + prop_dy, 2, 5, GOLD_HI)
			PixelPainter.pixel(img, cx + 8, by + 6 + prop_dy, Color("fff8dc"))
			PixelPainter.rect(img, cx + 7, by + 4 + prop_dy, 4, 1, VERMILION)
			PixelPainter.rect(img, cx + 7, by + 10 + prop_dy, 4, 1, VERMILION)
		"herbalist_chizuru":
			# Woven bamboo herb basket brimming with sage leaves & marigold
			PixelPainter.rect(img, cx + 5, by + 5 + prop_dy, 6, 5, STRAW_DK)
			PixelPainter.rect(img, cx + 6, by + 6 + prop_dy, 4, 3, STRAW)
			PixelPainter.rect(img, cx + 5, by + 4 + prop_dy, 6, 2, SAGE)
			PixelPainter.pixel(img, cx + 7, by + 3 + prop_dy, SAGE_HI)
			PixelPainter.pixel(img, cx + 9, by + 4 + prop_dy, GOLD_HI)
		"drummer_raizo":
			# Twin wooden taiko drumsticks (桴)
			var swing := -2 if reacting else 0
			PixelPainter.rect(img, cx + 6, by + 1 + swing, 2, 7, STRAW_HI)
			PixelPainter.rect(img, cx + 7, by + 2 + swing, 1, 6, STRAW_DK)
			PixelPainter.rect(img, cx - 9, by + 2 - swing, 2, 6, STRAW_HI)
		"carpenter_tatsukichi":
			# Wooden hand plane & brass L-square
			PixelPainter.rect(img, cx + 5, by + 5 + prop_dy, 6, 3, WOOD_DK)
			PixelPainter.rect(img, cx + 6, by + 5 + prop_dy, 4, 2, WOOD_HI)
			PixelPainter.pixel(img, cx + 8, by + 4 + prop_dy, IRON_HI)
			PixelPainter.rect(img, cx - 8, by + 6, 3, 1, GOLD_HI)
			PixelPainter.rect(img, cx - 8, by + 6, 1, 4, GOLD)
		"steward_kurobe":
			# Wooden abacus (算盘)
			PixelPainter.rect(img, cx + 5, by + 4 + prop_dy, 7, 5, WOOD_DK)
			PixelPainter.rect(img, cx + 6, by + 5 + prop_dy, 5, 3, STRAW_HI)
			PixelPainter.rect(img, cx + 6, by + 6 + prop_dy, 5, 1, WOOD_DK)
			PixelPainter.pixel(img, cx + 7, by + 5 + prop_dy, GOLD_HI)
			PixelPainter.pixel(img, cx + 9, by + 7 + prop_dy, GOLD_HI)
		"well_goro":
			# Cedar water bucket with iron hoop
			PixelPainter.rect(img, cx + 5, by + 5 + prop_dy, 6, 6, WOOD_DK)
			PixelPainter.rect(img, cx + 6, by + 6 + prop_dy, 4, 4, WOOD_HI)
			PixelPainter.rect(img, cx + 6, by + 6 + prop_dy, 4, 1, Color("8cc2e0"))
			PixelPainter.rect(img, cx + 5, by + 8 + prop_dy, 6, 1, IRON)
		"neighbor_oharu", "market_woman_kayo":
			# Embroidered silk bolt / pouch
			PixelPainter.rect(img, cx + 5, by + 5 + prop_dy, 6, 5, INK)
			PixelPainter.rect(img, cx + 6, by + 6 + prop_dy, 4, 3, accent_hi)
			PixelPainter.rect(img, cx + 7, by + 7 + prop_dy, 2, 1, GOLD_HI)
		"tea_elder_moku", "arena_master_gan":
			# Warm ceramic tea / sake cup
			PixelPainter.rect(img, cx + 6, by + 5 + prop_dy, 4, 4, INK)
			PixelPainter.rect(img, cx + 7, by + 6 + prop_dy, 2, 2, WHITE)
			PixelPainter.pixel(img, cx + 7, by + 3 + prop_dy, Color(1, 1, 1, 0.65))
		"forge_hand_shinta", "bellows_boy_toru":
			# Ore basket / iron tongs
			PixelPainter.rect(img, cx + 5, by + 4 + prop_dy, 6, 6, WOOD_DK)
			PixelPainter.rect(img, cx + 6, by + 5 + prop_dy, 4, 4, IRON)
			PixelPainter.pixel(img, cx + 7, by + 5 + prop_dy, IRON_HI)
		"sparrer_kenji", "guard_toranosuke":
			# Wooden bokken / sheathed katana
			PixelPainter.rect(img, cx + 6, by - 1 + prop_dy, 2, 13, WOOD_DK if npc_id == "sparrer_kenji" else NAVY_DK)
			PixelPainter.rect(img, cx + 6, by - 1 + prop_dy, 1, 11, WOOD_HI if npc_id == "sparrer_kenji" else IRON_HI)
			PixelPainter.rect(img, cx + 5, by + 7 + prop_dy, 4, 1, GOLD_HI)
		"snow_worker_yohei":
			# Wide wooden snow shovel
			PixelPainter.rect(img, cx + 6, by - 1 + prop_dy, 2, 11, WOOD)
			PixelPainter.rect(img, cx + 4, by + 8 + prop_dy, 6, 4, STRAW)
			PixelPainter.rect(img, cx + 5, by + 9 + prop_dy, 4, 2, STRAW_HI)
		"leaf_woman_akine":
			# Bamboo leaf broom
			PixelPainter.rect(img, cx + 6, by - 2 + prop_dy, 2, 12, WOOD_HI)
			PixelPainter.rect(img, cx + 4, by + 9 + prop_dy, 6, 3, STRAW_DK)
			PixelPainter.rect(img, cx + 5, by + 10 + prop_dy, 4, 2, STRAW_HI)
		"taiko_master_jin":
			# Heavy vermilion-lacquered taiko bachi
			PixelPainter.rect(img, cx + 6, by + 1 + prop_dy, 2, 8, VERMILION_HI)
			PixelPainter.rect(img, cx - 9, by + 2 - prop_dy, 2, 7, VERMILION_HI)
		"herb_grandma_sae":
			# Woven herb tray
			PixelPainter.rect(img, cx + 5, by + 5 + prop_dy, 6, 4, STRAW_DK)
			PixelPainter.rect(img, cx + 6, by + 5 + prop_dy, 4, 2, SAGE_HI)
			PixelPainter.pixel(img, cx + 8, by + 4 + prop_dy, GOLD_HI)
		"lantern_ayane":
			# Vermilion-gold shrine paper lantern
			PixelPainter.rect(img, cx + 6, by + 2 + prop_dy, 5, 1, WOOD_DK)
			PixelPainter.rect(img, cx + 7, by + 3 + prop_dy, 4, 7, INK)
			PixelPainter.rect(img, cx + 8, by + 4 + prop_dy, 2, 5, Color("ffe89e"))
			PixelPainter.rect(img, cx + 7, by + 3 + prop_dy, 4, 1, VERMILION_HI)
		"wandering_monk_ku":
			# Tall bamboo pilgrim staff
			PixelPainter.rect(img, cx + 7, by - 3 + prop_dy, 2, 18, STRAW_DK)
			PixelPainter.rect(img, cx + 7, by - 3 + prop_dy, 1, 17, STRAW_HI)
			PixelPainter.rect(img, cx + 6, by - 4 + prop_dy, 4, 2, GOLD)
		"banner_man_kage":
			# Tall crimson-gold camp war banner!
			PixelPainter.rect(img, cx + 7, by - 6 + prop_dy, 2, 20, WOOD_DK)
			PixelPainter.rect(img, cx + 9, by - 5 + prop_dy, 5, 10, VERMILION)
			PixelPainter.rect(img, cx + 10, by - 4 + prop_dy, 3, 8, VERMILION_HI)
			PixelPainter.rect(img, cx + 10, by - 1 + prop_dy, 2, 2, GOLD_HI)
		"noble_lady_fuji":
			# Golden aristocratic folding fan
			PixelPainter.rect(img, cx + 5, by + 4 + prop_dy, 6, 4, INK)
			PixelPainter.rect(img, cx + 6, by + 4 + prop_dy, 4, 3, GOLD_HI)
			PixelPainter.pixel(img, cx + 7, by + 5 + prop_dy, VERMILION_HI)

	# Expressive raised greeting hand on react when free
	if reacting and npc_id not in ["drummer_raizo"]:
		PixelPainter.rect(img, cx - 8, by + 1, 2, 3, SKIN)
		PixelPainter.pixel(img, cx - 8, by + 1, SKIN_HI)

	return img


static func _compose_child(npc_id: String, spec: Dictionary, pose: String) -> Image:
	var img := Image.create(HUMAN_W, HUMAN_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var tunic := Color(String(spec.get("tunic", "d96b38")))
	var tunic_hi := tunic.lightened(0.20)
	var tunic_sh := tunic.darkened(0.24)
	var accent := Color(String(spec.get("accent", "f4d47c")))
	var hat := String(spec.get("hat", "child_bob"))
	var cx := 14
	var hop := 1 if pose == "sleep" else (-2 if pose == "react" else (-1 if pose == "idle_1" else 0))
	var blinking := pose == "blink" or pose == "sleep"

	_draw_ground_shadow(img, cx, 33, 5)

	# Small legs & sandals
	PixelPainter.rect(img, cx - 3, 30 + hop, 2, 2, WHITE)
	PixelPainter.rect(img, cx + 1, 30 + hop, 2, 2, WHITE)
	PixelPainter.rect(img, cx - 4, 32 + hop, 3, 2, INK)
	PixelPainter.rect(img, cx + 1, 32 + hop, 3, 2, INK)

	# Playful festival vest / jinbei body (y = 20..30)
	var by := 20 + hop
	_outlined_rect(img, cx - 6, by, 12, 10, tunic, tunic_hi, tunic_sh)
	PixelPainter.rect(img, cx - 2, by + 1, 4, 2, WHITE)
	PixelPainter.rect(img, cx - 5, by + 6, 10, 2, accent)
	if npc_id == "child_koume":
		PixelPainter.rect(img, cx - 5, by + 1, 1, 8, WHITE)
		PixelPainter.rect(img, cx + 4, by + 1, 1, 8, WHITE)

	# Adorable expressive child head (y = 11..20)
	var hy := 11 + hop
	PixelPainter.rect(img, cx - 5, hy, 10, 10, INK)
	PixelPainter.rect(img, cx - 4, hy - 1, 8, 11, INK)
	PixelPainter.rect(img, cx - 4, hy, 8, 4, HAIR_DK)
	PixelPainter.rect(img, cx - 3, hy, 6, 1, HAIR_HI)
	PixelPainter.rect(img, cx - 4, hy + 3, 1, 5, HAIR_DK)
	PixelPainter.rect(img, cx + 3, hy + 3, 1, 5, HAIR_DK)
	PixelPainter.rect(img, cx - 3, hy + 3, 6, 6, SKIN)
	PixelPainter.rect(img, cx - 3, hy + 3, 6, 1, SKIN_HI)
	# Warm rosy cheeks
	PixelPainter.pixel(img, cx - 3, hy + 7, BLUSH)
	PixelPainter.pixel(img, cx + 2, hy + 7, BLUSH)
	if blinking:
		PixelPainter.rect(img, cx - 2, hy + 6, 2, 1, INK)
		PixelPainter.rect(img, cx + 1, hy + 6, 2, 1, INK)
	else:
		PixelPainter.rect(img, cx - 2, hy + 5, 2, 2, INK)
		PixelPainter.rect(img, cx + 1, hy + 5, 2, 2, INK)
		PixelPainter.pixel(img, cx - 2, hy + 5, WHITE)
		PixelPainter.pixel(img, cx + 1, hy + 5, WHITE)
	if pose == "react":
		PixelPainter.rect(img, cx - 1, hy + 8, 2, 1, Color("c45448"))
	else:
		PixelPainter.pixel(img, cx, hy + 8, SKIN_SH)

	if hat == "twin_bun":
		# Twin side hair buns with crimson ribbon ties
		PixelPainter.rect(img, cx - 7, hy, 3, 3, INK)
		PixelPainter.pixel(img, cx - 6, hy + 1, HAIR_HI)
		PixelPainter.pixel(img, cx - 5, hy + 2, VERMILION_HI)
		PixelPainter.rect(img, cx + 4, hy, 3, 3, INK)
		PixelPainter.pixel(img, cx + 5, hy + 1, HAIR_HI)
		PixelPainter.pixel(img, cx + 4, hy + 2, VERMILION_HI)

	# Signature child toys!
	if npc_id == "child_koume":
		# Bamboo stick + folded origami paper crane
		PixelPainter.rect(img, cx + 6, by - 1, 1, 8, WOOD_HI)
		PixelPainter.rect(img, cx + 4, by - 4, 6, 3, Color("8fd0eb"))
		PixelPainter.rect(img, cx + 5, by - 5, 3, 2, Color("d4f2ff"))
		PixelPainter.pixel(img, cx + 9, by - 5, WHITE)
	elif npc_id == "story_child_kanta":
		# Three-color dango skewer
		PixelPainter.rect(img, cx + 6, by - 1, 1, 8, WOOD_HI)
		PixelPainter.rect(img, cx + 5, by - 4, 3, 2, Color("f0a3b0"))
		PixelPainter.rect(img, cx + 5, by - 2, 3, 2, WHITE)
		PixelPainter.rect(img, cx + 5, by, 3, 2, SAGE_HI)
	elif npc_id == "snow_child_yuki":
		# Paper snowflake / snow daruma
		PixelPainter.rect(img, cx + 5, by - 2, 5, 5, WHITE)
		PixelPainter.pixel(img, cx + 7, by, VERMILION_HI)
		PixelPainter.pixel(img, cx + 6, by - 1, INK)
		PixelPainter.pixel(img, cx + 8, by - 1, INK)
	elif npc_id == "arena_kid_ryota":
		# Mini wooden training sword
		PixelPainter.rect(img, cx + 6, by - 4, 2, 10, WOOD_HI)
		PixelPainter.rect(img, cx + 5, by + 3, 4, 1, GOLD)
	elif npc_id == "festival_child_maru":
		# Festive chime & ribbon
		PixelPainter.rect(img, cx + 6, by - 1, 1, 8, WOOD_HI)
		PixelPainter.rect(img, cx + 5, by - 4, 3, 3, GOLD_HI)
		PixelPainter.rect(img, cx + 7, by - 1, 1, 4, VERMILION_HI)
	else:
		# Vibrant 4-blade red & gold pinwheel
		PixelPainter.rect(img, cx + 6, by - 1, 1, 9, WOOD_HI)
		var spin := pose in ["idle_1", "react"]
		var c1 := VERMILION_HI if not spin else GOLD_HI
		var c2 := GOLD_HI if not spin else VERMILION_HI
		PixelPainter.rect(img, cx + 4, by - 5, 2, 2, c1)
		PixelPainter.rect(img, cx + 7, by - 5, 2, 2, c2)
		PixelPainter.rect(img, cx + 4, by - 2, 2, 2, c2)
		PixelPainter.rect(img, cx + 7, by - 2, 2, 2, c1)
		PixelPainter.pixel(img, cx + 6, by - 3, WHITE)

	if pose == "react":
		PixelPainter.rect(img, cx - 7, by - 1, 2, 3, SKIN)

	return img


static func _compose_cat(pose: String) -> Image:
	# Plump ginger tabby cat "蜜柑" (28x26, crisp 2x NEAREST)
	var img := Image.create(PET_W, PET_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 14
	var hop := 1 if pose == "sleep" else (-1 if pose == "react" else 0)
	var tail_shift := 1 if pose in ["idle_1", "react"] else 0
	var blinking := pose == "blink" or pose == "sleep"

	_draw_ground_shadow(img, cx, 23, 8)

	# Upright swaying cream-tipped tail on left
	PixelPainter.rect(img, 4 + tail_shift, 9 + hop, 3, 10, INK)
	PixelPainter.rect(img, 5 + tail_shift, 10 + hop, 2, 8, GINGER)
	PixelPainter.rect(img, 5 + tail_shift, 9 + hop, 2, 3, CREAM)
	PixelPainter.rect(img, 6, 17 + hop, 3, 3, GINGER_DK)

	# Plump tabby body + tiger back stripes + cream chest bib
	_outlined_rect(img, 7, 13 + hop, 13, 9, GINGER, GINGER_HI, GINGER_DK)
	# Tabby stripes on back
	PixelPainter.rect(img, 10, 14 + hop, 2, 3, GINGER_DK)
	PixelPainter.rect(img, 14, 14 + hop, 2, 3, GINGER_DK)
	# Soft cream chest & paws
	PixelPainter.rect(img, 16, 17 + hop, 3, 4, CREAM)
	PixelPainter.rect(img, 9, 21 + hop, 3, 2, CREAM)
	PixelPainter.rect(img, 16, 21 + hop, 3, 2, CREAM)
	PixelPainter.pixel(img, 11, 22 + hop, CREAM_SH)
	PixelPainter.pixel(img, 18, 22 + hop, CREAM_SH)

	# Expressive round cat head + perked ears + pink inner ears
	var hy := 7 + hop
	_outlined_rect(img, 13, hy, 10, 8, GINGER, GINGER_HI, GINGER_DK)
	# Forehead tabby 'M' mark
	PixelPainter.pixel(img, 17, hy + 1, GINGER_DK)
	PixelPainter.pixel(img, 19, hy + 1, GINGER_DK)
	# Ears
	PixelPainter.rect(img, 13, hy - 2, 3, 3, INK)
	PixelPainter.pixel(img, 14, hy - 1, PINK_EAR)
	PixelPainter.rect(img, 20, hy - 2, 3, 3, INK)
	PixelPainter.pixel(img, 21, hy - 1, PINK_EAR)
	# Cream muzzle & tiny pink nose
	PixelPainter.rect(img, 15, hy + 5, 6, 2, CREAM)
	PixelPainter.pixel(img, 18, hy + 5, PINK_EAR)
	# Eyes (amber-ink or happy blink!)
	if blinking or pose == "react":
		PixelPainter.rect(img, 15, hy + 4, 2, 1, INK)
		PixelPainter.rect(img, 19, hy + 4, 2, 1, INK)
	else:
		PixelPainter.rect(img, 15, hy + 3, 2, 2, INK)
		PixelPainter.rect(img, 19, hy + 3, 2, 2, INK)
		PixelPainter.pixel(img, 15, hy + 3, GOLD_HI)
		PixelPainter.pixel(img, 19, hy + 3, GOLD_HI)
	# Delicate whiskers
	PixelPainter.pixel(img, 12, hy + 5, CREAM_SH)
	PixelPainter.pixel(img, 23, hy + 5, CREAM_SH)
	return img


static func _compose_dog(pose: String) -> Image:
	# Playful Shiba Inu "琥珀" (28x26, crisp 2x NEAREST)
	var img := Image.create(PET_W, PET_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 14
	var hop := 1 if pose == "sleep" else (-2 if pose == "react" else (-1 if pose == "idle_1" else 0))
	var wag := 1 if pose in ["idle_1", "react"] else 0
	var blinking := pose == "blink" or pose == "sleep"

	_draw_ground_shadow(img, cx, 23, 8)

	# Fluffy curled wagging tail
	PixelPainter.rect(img, 4 + wag, 9 + hop, 5, 5, INK)
	PixelPainter.rect(img, 5 + wag, 10 + hop, 3, 3, SHIBA_HI)
	PixelPainter.pixel(img, 6 + wag, 11 + hop, CREAM)

	# Sturdy legs with cream socks
	PixelPainter.rect(img, 8, 19 + hop, 3, 4, INK)
	PixelPainter.rect(img, 9, 20 + hop, 1, 3, CREAM)
	PixelPainter.rect(img, 17, 19 + hop, 3, 4, INK)
	PixelPainter.rect(img, 18, 20 + hop, 1, 3, CREAM)

	# Shiba body with cream urajiro belly + vermilion neckerchief & golden bell
	_outlined_rect(img, 7, 12 + hop, 13, 8, SHIBA, SHIBA_HI, SHIBA_DK)
	PixelPainter.rect(img, 9, 17 + hop, 9, 2, CREAM)
	# Vermilion bandana + golden bell
	PixelPainter.rect(img, 16, 13 + hop, 4, 5, VERMILION_HI)
	PixelPainter.rect(img, 16, 16 + hop, 3, 2, VERMILION)
	PixelPainter.rect(img, 18, 17 + hop, 2, 2, GOLD_HI)

	# Perky Shiba head + pointed ears + eyebrow dots + smiling muzzle
	var hy := 5 + hop
	_outlined_rect(img, 14, hy, 10, 9, SHIBA, SHIBA_HI, SHIBA_DK)
	# Pointed Shiba ears
	PixelPainter.rect(img, 14, hy - 3, 3, 4, INK)
	PixelPainter.pixel(img, 15, hy - 2, SHIBA_HI)
	PixelPainter.pixel(img, 15, hy - 1, PINK_EAR)
	PixelPainter.rect(img, 21, hy - 3, 3, 4, INK)
	PixelPainter.pixel(img, 22, hy - 2, SHIBA_HI)
	PixelPainter.pixel(img, 22, hy - 1, PINK_EAR)
	# Authentic Shiba cream cheeks, chin & eyebrow dots
	PixelPainter.rect(img, 16, hy + 5, 7, 3, CREAM)
	PixelPainter.pixel(img, 17, hy + 2, CREAM)
	PixelPainter.pixel(img, 21, hy + 2, CREAM)
	# Eyes & dark button nose
	if blinking:
		PixelPainter.rect(img, 16, hy + 4, 2, 1, INK)
		PixelPainter.rect(img, 20, hy + 4, 2, 1, INK)
	else:
		PixelPainter.rect(img, 16, hy + 3, 2, 2, INK)
		PixelPainter.rect(img, 20, hy + 3, 2, 2, INK)
		PixelPainter.pixel(img, 16, hy + 3, WHITE)
		PixelPainter.pixel(img, 20, hy + 3, WHITE)
	PixelPainter.rect(img, 22, hy + 5, 2, 2, INK)
	if pose == "react":
		PixelPainter.rect(img, 20, hy + 7, 2, 1, Color("df6b62"))
	return img


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
