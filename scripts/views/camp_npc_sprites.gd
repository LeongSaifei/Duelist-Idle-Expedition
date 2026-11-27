@tool
extends RefCounted
## High-craft 28x36 (humans/children) & 28x26 (pets) procedural pixel-art sprite compositor
## for all 14 named Camp Neighbors & Village Pets.
## Designed for exact 2x TEXTURE_FILTER_NEAREST (56x72 / 56x52 screen px) so every neighbor matches
## the 560x350 Teahouse Veranda & 本阵 Courtyard pixel density 1:1 with shaded hair, blinking eyes,
## layered kimono folds/obi, bespoke held craft props, and animated frames (idle_0/idle_1/blink/react).

const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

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


static func _to_silhouette(src: Image) -> Image:
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var a := src.get_pixel(x, y).a
			if a > 0.1:
				out.set_pixel(x, y, Color(SILHOUETTE.r, SILHOUETTE.g, SILHOUETTE.b, SILHOUETTE.a * a))
	return out


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, col)


static func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(img.get_width(), x + w)
	var y1 := mini(img.get_height(), y + h)
	if x1 > x0 and y1 > y0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), col)


static func _outlined_rect(img: Image, x: int, y: int, w: int, h: int, fill: Color, hi: Color, sh: Color) -> void:
	_rect(img, x, y, w, h, INK)
	if w > 2 and h > 2:
		_rect(img, x + 1, y + 1, w - 2, h - 2, fill)
		_rect(img, x + 1, y + 1, w - 2, 1, hi)
		_rect(img, x + 1, y + h - 2, w - 2, 1, sh)
		_rect(img, x + w - 2, y + 2, 1, maxi(0, h - 3), sh)


static func _draw_ground_shadow(img: Image, cx: int, gy: int, half_w: int) -> void:
	var sh_a := Color(0.10, 0.07, 0.04, 0.28)
	var sh_b := Color(0.10, 0.07, 0.04, 0.16)
	_rect(img, cx - half_w + 1, gy, half_w * 2 - 2, 2, sh_a)
	_rect(img, cx - half_w, gy, 1, 1, sh_b)
	_rect(img, cx + half_w - 1, gy, 1, 1, sh_b)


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
	_rect(img, foot_l, 30, 3, 2, WHITE)
	_rect(img, foot_r, 30, 3, 2, WHITE)
	_rect(img, foot_l - 1, 32, 4, 2, INK)
	_rect(img, foot_l, 32, 2, 1, WOOD_HI)
	_rect(img, foot_r, 32, 4, 2, INK)
	_rect(img, foot_r + 1, 32, 2, 1, WOOD_HI)

	# 2. Layered Traditional Garment & Sleeves (y = 16..30)
	var by := 16 + dy
	if garment == "miko":
		# Crisp white miko chihaya top + wide pleated vermilion hakama
		_outlined_rect(img, cx - 7, by + 1, 14, 7, WHITE, Color("fffdf5"), WHITE_SH)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, VERMILION, VERMILION_HI, VERMILION_DK)
		# Pleat lines on vermilion hakama
		_rect(img, cx - 3, by + 8, 1, 6, VERMILION_DK)
		_rect(img, cx, by + 8, 1, 6, VERMILION_DK)
		_rect(img, cx + 2, by + 8, 1, 6, VERMILION_DK)
		# Red waist cord bow
		_rect(img, cx - 4, by + 6, 8, 2, VERMILION_HI)
		_px(img, cx, by + 7, GOLD_HI)
	elif garment == "furisode":
		# Lush trailing sakura furisode sleeves + gold brocade obi
		_outlined_rect(img, cx - 8, by + 1, 16, 8, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, tunic, tunic_hi, tunic_sh)
		# Ornate golden obi sash & obijime knot
		_rect(img, cx - 5, by + 6, 10, 4, accent)
		_rect(img, cx - 5, by + 6, 10, 1, accent_hi)
		_rect(img, cx - 5, by + 9, 10, 1, accent_sh)
		_rect(img, cx - 2, by + 7, 4, 2, VERMILION_HI)
		# Sakura petal dots on trailing sleeves
		_px(img, cx - 6, by + 4, WHITE)
		_px(img, cx - 5, by + 6, GOLD_HI)
		_px(img, cx + 5, by + 5, WHITE)
		_px(img, cx + 4, by + 11, GOLD_HI)
	elif garment == "kappogi":
		# Celadon kimono sleeves + crisp white kappogi apron & waist bow
		_outlined_rect(img, cx - 7, by + 1, 14, 7, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, tunic, tunic_hi, tunic_sh)
		# Crisp white kappogi apron front with soft shading
		_rect(img, cx - 4, by + 2, 8, 11, WHITE)
		_rect(img, cx - 4, by + 2, 8, 1, Color("fffdf5"))
		_rect(img, cx + 3, by + 3, 1, 10, WHITE_SH)
		_rect(img, cx - 4, by + 12, 8, 1, WHITE_SH)
		# Apron waist tie
		_rect(img, cx - 5, by + 7, 10, 1, WHITE_SH)
		_rect(img, cx - 1, by + 7, 2, 2, Color("fffdf5"))
	elif garment == "kosode":
		# Herbalist Chizuru: sage kosode + warm ochre shoulder shawl + gold obi
		_outlined_rect(img, cx - 7, by + 1, 14, 7, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 6, 12, 9, tunic, tunic_hi, tunic_sh)
		# Draped ochre shawl over shoulders
		_rect(img, cx - 6, by + 1, 12, 3, accent)
		_rect(img, cx - 6, by + 1, 12, 1, accent_hi)
		_rect(img, cx - 5, by + 4, 3, 3, accent_sh)
		_rect(img, cx + 2, by + 4, 3, 3, accent_sh)
		# Waist obi
		_rect(img, cx - 5, by + 8, 10, 2, accent_sh)
		_rect(img, cx - 2, by + 8, 4, 2, GOLD_HI)
	elif garment == "apron":
		# Blacksmith Genzo / Carpenter Tatsukichi: sturdy work tunic + leather/cloth craftsman apron
		_outlined_rect(img, cx - 7, by + 1, 14, 8, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 6, by + 7, 12, 7, tunic_sh, tunic, INK)
		# Thick artisan front apron + shoulder straps + brass clasp
		_rect(img, cx - 4, by + 3, 8, 10, accent)
		_rect(img, cx - 4, by + 3, 8, 1, accent_hi)
		_rect(img, cx + 3, by + 4, 1, 9, accent_sh)
		_rect(img, cx - 3, by + 1, 1, 3, accent_sh)
		_rect(img, cx + 2, by + 1, 1, 3, accent_sh)
		_px(img, cx - 3, by + 3, GOLD)
		_px(img, cx + 2, by + 3, GOLD)
	elif garment == "hakama":
		# Drummer Raizo: crimson festival happi top + wide pleated indigo hakama
		_outlined_rect(img, cx - 7, by + 1, 14, 7, tunic, tunic_hi, tunic_sh)
		_outlined_rect(img, cx - 7, by + 6, 14, 9, NAVY, NAVY_HI, NAVY_DK)
		# Golden festival lapel trim & obi
		_rect(img, cx - 2, by + 1, 1, 5, GOLD_HI)
		_rect(img, cx + 1, by + 1, 1, 5, GOLD_HI)
		_rect(img, cx - 5, by + 6, 10, 2, accent)
		# Hakama pleats
		_rect(img, cx - 4, by + 9, 1, 5, NAVY_DK)
		_rect(img, cx, by + 9, 1, 5, NAVY_DK)
		_rect(img, cx + 3, by + 9, 1, 5, NAVY_DK)
	elif garment == "ronin_cloak":
		# Watchman Tetsuzo: layered night cloak with shoulder mantle & brass clasp
		_outlined_rect(img, cx - 8, by + 1, 16, 13, tunic, tunic_hi, tunic_sh)
		_rect(img, cx - 7, by + 1, 14, 4, tunic_sh)
		_rect(img, cx - 7, by + 1, 14, 1, tunic_hi)
		# Straw rain-trim hem & warm golden clasp
		_rect(img, cx - 6, by + 12, 12, 2, STRAW_DK)
		_rect(img, cx - 1, by + 4, 2, 2, GOLD_HI)
	elif garment == "monk_robe":
		# Monk Genkai: flowing sage robe + diagonal golden kesa surplice
		_outlined_rect(img, cx - 7, by + 1, 14, 14, tunic, tunic_hi, tunic_sh)
		# Diagonal woven golden kesa stole
		for k in range(7):
			_rect(img, cx - 5 + k, by + 2 + k, 3, 2, GOLD if k % 2 == 0 else GOLD_HI)
		_rect(img, cx - 5, by + 8, 10, 2, GOLD_DK)
	elif garment == "haori_elder":
		# Storyteller Soan: open slate haori jacket over crisp white kimono + ochre obi
		_outlined_rect(img, cx - 7, by + 1, 14, 13, tunic, tunic_hi, tunic_sh)
		_rect(img, cx - 2, by + 1, 4, 12, WHITE)
		_rect(img, cx - 3, by + 7, 6, 2, GOLD_DK)
		_px(img, cx - 2, by + 5, GOLD_HI)
		_px(img, cx + 1, by + 5, GOLD_HI)
	else:
		_outlined_rect(img, cx - 7, by + 1, 14, 13, tunic, tunic_hi, tunic_sh)
		_rect(img, cx - 5, by + 7, 10, 2, accent)

	# Crisp diagonal white V-collar (半襟) at throat
	_rect(img, cx - 2, by + 1, 4, 2, WHITE)
	_px(img, cx - 1, by + 3, WHITE)
	_px(img, cx, by + 3, WHITE)

	# 3. Expressive Shaded Head & Face (y = 5..16)
	var hy := 6 + dy
	var head_col := SILVER if is_elder else HAIR_DK
	var head_hi := SILVER_HI if is_elder else HAIR_HI
	# Head outline & hair dome
	_rect(img, cx - 5, hy, 10, 10, INK)
	_rect(img, cx - 4, hy - 1, 8, 11, INK)
	# Hair top & side locks
	_rect(img, cx - 4, hy, 8, 4, head_col)
	_rect(img, cx - 3, hy, 6, 1, head_hi)
	_rect(img, cx - 4, hy + 3, 1, 6 if is_woman else 4, head_col)
	_rect(img, cx + 3, hy + 3, 1, 6 if is_woman else 4, head_col)
	# Warm shaded face
	_rect(img, cx - 3, hy + 3, 6, 6, SKIN)
	_rect(img, cx - 3, hy + 3, 6, 1, SKIN_HI)
	_rect(img, cx - 3, hy + 8, 6, 1, SKIN_SH)
	# Subtle blush on women
	if is_woman:
		_px(img, cx - 3, hy + 6, BLUSH)
		_px(img, cx + 2, hy + 6, BLUSH)
	# Expressive eyes (with natural blink & joyful curved eyes on react!)
	if blinking or (reacting and is_elder):
		_rect(img, cx - 2, hy + 6, 2, 1, INK)
		_rect(img, cx + 1, hy + 6, 2, 1, INK)
	else:
		_rect(img, cx - 2, hy + 5, 2, 2, INK)
		_rect(img, cx + 1, hy + 5, 2, 2, INK)
		_px(img, cx - 2, hy + 5, WHITE)
		_px(img, cx + 1, hy + 5, WHITE)
	# Gentle mouth / elder beard
	if is_elder and hat == "elder_beard":
		_rect(img, cx - 2, hy + 8, 4, 2, SILVER)
		_rect(img, cx - 1, hy + 10, 2, 2, SILVER_HI)
		_rect(img, cx - 2, hy + 4, 2, 1, SILVER_HI)
		_rect(img, cx + 1, hy + 4, 2, 1, SILVER_HI)
	elif reacting:
		_rect(img, cx - 1, hy + 8, 2, 1, Color("b85d52"))
	else:
		_px(img, cx, hy + 8, SKIN_SH)

	# 4. Detailed Headwear & Hair Ornaments
	match hat:
		"bun":
			_rect(img, cx - 2, hy - 3, 4, 3, INK)
			_rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			_rect(img, cx - 4, hy - 2, 8, 1, WOOD_HI)
		"hairpin":
			_rect(img, cx - 2, hy - 3, 4, 3, INK)
			_rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			_rect(img, cx - 4, hy - 2, 3, 1, GOLD_HI)
			_rect(img, cx + 2, hy - 2, 2, 2, VERMILION_HI if npc_id == "tea_maiden_hotaru" else GOLD_HI)
			_px(img, cx + 2, hy - 2, GOLD_HI if npc_id == "tea_maiden_hotaru" else SAGE_HI)
		"ribbon":
			_rect(img, cx - 3, hy - 2, 6, 2, INK)
			_rect(img, cx - 5, hy + 1, 2, 5, VERMILION)
			_rect(img, cx - 5, hy + 1, 1, 4, VERMILION_HI)
			_rect(img, cx + 3, hy + 1, 2, 4, VERMILION)
		"headband":
			_rect(img, cx - 4, hy + 2, 8, 2, WHITE)
			_rect(img, cx - 4, hy + 3, 8, 1, WHITE_SH)
			_rect(img, cx + 4, hy + 2, 2, 2, WHITE)
		"headband_red":
			_rect(img, cx - 4, hy + 2, 8, 2, VERMILION_HI)
			_rect(img, cx - 4, hy + 3, 8, 1, VERMILION_DK)
			_rect(img, cx + 4, hy + 2, 2, 3, VERMILION_HI)
			_px(img, cx + 5, hy + 4, VERMILION)
		"kasa":
			# Woven bamboo conical kasa hat with rim shading
			_rect(img, cx - 8, hy + 1, 16, 2, INK)
			_rect(img, cx - 7, hy + 1, 14, 1, STRAW_DK)
			_rect(img, cx - 6, hy - 1, 12, 2, STRAW)
			_rect(img, cx - 4, hy - 2, 8, 2, STRAW_HI)
			_rect(img, cx - 2, hy - 3, 4, 1, STRAW)
		"elder_bun":
			_rect(img, cx - 2, hy - 3, 4, 3, SILVER_DK)
			_rect(img, cx - 1, hy - 2, 2, 2, SILVER_HI)
		"chonmage":
			_rect(img, cx - 2, hy - 3, 4, 3, INK)
			_rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			_rect(img, cx - 2, hy - 1, 4, 1, GOLD)
		"jade_pin":
			_rect(img, cx - 2, hy - 3, 4, 3, INK)
			_rect(img, cx - 1, hy - 2, 2, 2, HAIR_HI)
			_rect(img, cx - 4, hy - 2, 8, 1, GOLD_HI)
			_rect(img, cx + 2, hy - 2, 2, 2, SAGE_HI)
		"summer_hat":
			_rect(img, cx - 7, hy, 14, 2, INK)
			_rect(img, cx - 6, hy, 12, 1, STRAW_HI)
			_rect(img, cx - 4, hy - 2, 8, 2, STRAW)
			_rect(img, cx - 4, hy - 1, 8, 1, VERMILION)

	# 5. Bespoke Held Craft Props (animated flourish on react!)
	var prop_dy := -2 if reacting else (1 if pose == "idle_1" else 0)
	match npc_id:
		"innkeeper_osuzu":
			# Lacquer tea tray + celadon cup + tiny rising steam
			_rect(img, cx + 5, by + 6 + prop_dy, 7, 2, WOOD_DK)
			_rect(img, cx + 6, by + 4 + prop_dy, 4, 2, Color("d4e6da"))
			_px(img, cx + 7, by + 4 + prop_dy, SAGE_HI)
			_px(img, cx + 7, by + 2 + prop_dy, Color(1, 1, 1, 0.72))
			_px(img, cx + 8, by + 1 + prop_dy, Color(1, 1, 1, 0.50))
		"blacksmith_genzo":
			# Forged iron smith hammer held at side/raised
			_rect(img, cx + 6, by + 2 + prop_dy, 2, 9, WOOD)
			_rect(img, cx + 6, by + 2 + prop_dy, 1, 9, WOOD_HI)
			_outlined_rect(img, cx + 4, by - 1 + prop_dy, 6, 4, IRON, IRON_HI, IRON_DK)
		"storyteller_soan":
			# Open cream-and-vermilion folding fan
			_rect(img, cx + 5, by + 4 + prop_dy, 6, 4, INK)
			_rect(img, cx + 6, by + 4 + prop_dy, 4, 3, WHITE)
			_rect(img, cx + 7, by + 5 + prop_dy, 2, 1, VERMILION_HI)
			_rect(img, cx + 7, by + 7 + prop_dy, 2, 2, WOOD)
		"shrine_kaede":
			# Golden kagura ritual bell + trailing crimson ribbon
			_rect(img, cx + 6, by + 3 + prop_dy, 2, 7, WOOD)
			_rect(img, cx + 5, by + 1 + prop_dy, 4, 4, GOLD)
			_px(img, cx + 6, by + 1 + prop_dy, GOLD_HI)
			_px(img, cx + 8, by + 2 + prop_dy, GOLD_HI)
			_rect(img, cx + 8, by + 5 + prop_dy, 1, 5, VERMILION_HI)
		"tea_maiden_hotaru":
			# Matcha tea bowl + bamboo whisk
			_rect(img, cx + 5, by + 5 + prop_dy, 5, 4, INK)
			_rect(img, cx + 6, by + 6 + prop_dy, 3, 2, Color("5c8266"))
			_rect(img, cx + 6, by + 5 + prop_dy, 3, 1, SAGE_HI)
			_px(img, cx + 7, by + 3 + prop_dy, STRAW_HI)
		"monk_genkai":
			# Tall bronze ringed shakujo staff
			_rect(img, cx + 7, by - 2 + prop_dy, 2, 17, WOOD_DK)
			_rect(img, cx + 7, by - 2 + prop_dy, 1, 16, WOOD_HI)
			_rect(img, cx + 6, by - 5 + prop_dy, 4, 4, GOLD)
			_rect(img, cx + 7, by - 4 + prop_dy, 2, 2, Color(0, 0, 0, 0))
			_px(img, cx + 6, by - 5 + prop_dy, GOLD_HI)
		"watchman_tetsuzo":
			# Warm glowing paper lantern held forward
			_rect(img, cx + 6, by + 3 + prop_dy, 5, 1, WOOD_DK)
			_rect(img, cx + 7, by + 4 + prop_dy, 4, 7, INK)
			_rect(img, cx + 8, by + 5 + prop_dy, 2, 5, GOLD_HI)
			_px(img, cx + 8, by + 6 + prop_dy, Color("fff8dc"))
			_rect(img, cx + 7, by + 4 + prop_dy, 4, 1, VERMILION)
			_rect(img, cx + 7, by + 10 + prop_dy, 4, 1, VERMILION)
		"herbalist_chizuru":
			# Woven bamboo herb basket brimming with sage leaves & marigold
			_rect(img, cx + 5, by + 5 + prop_dy, 6, 5, STRAW_DK)
			_rect(img, cx + 6, by + 6 + prop_dy, 4, 3, STRAW)
			_rect(img, cx + 5, by + 4 + prop_dy, 6, 2, SAGE)
			_px(img, cx + 7, by + 3 + prop_dy, SAGE_HI)
			_px(img, cx + 9, by + 4 + prop_dy, GOLD_HI)
		"drummer_raizo":
			# Twin wooden taiko drumsticks (桴)
			var swing := -2 if reacting else 0
			_rect(img, cx + 6, by + 1 + swing, 2, 7, STRAW_HI)
			_rect(img, cx + 7, by + 2 + swing, 1, 6, STRAW_DK)
			_rect(img, cx - 9, by + 2 - swing, 2, 6, STRAW_HI)
		"carpenter_tatsukichi":
			# Wooden hand plane & brass L-square
			_rect(img, cx + 5, by + 5 + prop_dy, 6, 3, WOOD_DK)
			_rect(img, cx + 6, by + 5 + prop_dy, 4, 2, WOOD_HI)
			_px(img, cx + 8, by + 4 + prop_dy, IRON_HI)
			_rect(img, cx - 8, by + 6, 3, 1, GOLD_HI)
			_rect(img, cx - 8, by + 6, 1, 4, GOLD)
		"steward_kurobe":
			# Wooden abacus (算盘)
			_rect(img, cx + 5, by + 4 + prop_dy, 7, 5, WOOD_DK)
			_rect(img, cx + 6, by + 5 + prop_dy, 5, 3, STRAW_HI)
			_rect(img, cx + 6, by + 6 + prop_dy, 5, 1, WOOD_DK)
			_px(img, cx + 7, by + 5 + prop_dy, GOLD_HI)
			_px(img, cx + 9, by + 7 + prop_dy, GOLD_HI)
		"well_goro":
			# Cedar water bucket with iron hoop
			_rect(img, cx + 5, by + 5 + prop_dy, 6, 6, WOOD_DK)
			_rect(img, cx + 6, by + 6 + prop_dy, 4, 4, WOOD_HI)
			_rect(img, cx + 6, by + 6 + prop_dy, 4, 1, Color("8cc2e0"))
			_rect(img, cx + 5, by + 8 + prop_dy, 6, 1, IRON)
		"neighbor_oharu", "market_woman_kayo":
			# Embroidered silk bolt / pouch
			_rect(img, cx + 5, by + 5 + prop_dy, 6, 5, INK)
			_rect(img, cx + 6, by + 6 + prop_dy, 4, 3, accent_hi)
			_rect(img, cx + 7, by + 7 + prop_dy, 2, 1, GOLD_HI)
		"tea_elder_moku", "arena_master_gan":
			# Warm ceramic tea / sake cup
			_rect(img, cx + 6, by + 5 + prop_dy, 4, 4, INK)
			_rect(img, cx + 7, by + 6 + prop_dy, 2, 2, WHITE)
			_px(img, cx + 7, by + 3 + prop_dy, Color(1, 1, 1, 0.65))
		"forge_hand_shinta", "bellows_boy_toru":
			# Ore basket / iron tongs
			_rect(img, cx + 5, by + 4 + prop_dy, 6, 6, WOOD_DK)
			_rect(img, cx + 6, by + 5 + prop_dy, 4, 4, IRON)
			_px(img, cx + 7, by + 5 + prop_dy, IRON_HI)
		"sparrer_kenji", "guard_toranosuke":
			# Wooden bokken / sheathed katana
			_rect(img, cx + 6, by - 1 + prop_dy, 2, 13, WOOD_DK if npc_id == "sparrer_kenji" else NAVY_DK)
			_rect(img, cx + 6, by - 1 + prop_dy, 1, 11, WOOD_HI if npc_id == "sparrer_kenji" else IRON_HI)
			_rect(img, cx + 5, by + 7 + prop_dy, 4, 1, GOLD_HI)
		"snow_worker_yohei":
			# Wide wooden snow shovel
			_rect(img, cx + 6, by - 1 + prop_dy, 2, 11, WOOD)
			_rect(img, cx + 4, by + 8 + prop_dy, 6, 4, STRAW)
			_rect(img, cx + 5, by + 9 + prop_dy, 4, 2, STRAW_HI)
		"leaf_woman_akine":
			# Bamboo leaf broom
			_rect(img, cx + 6, by - 2 + prop_dy, 2, 12, WOOD_HI)
			_rect(img, cx + 4, by + 9 + prop_dy, 6, 3, STRAW_DK)
			_rect(img, cx + 5, by + 10 + prop_dy, 4, 2, STRAW_HI)
		"taiko_master_jin":
			# Heavy vermilion-lacquered taiko bachi
			_rect(img, cx + 6, by + 1 + prop_dy, 2, 8, VERMILION_HI)
			_rect(img, cx - 9, by + 2 - prop_dy, 2, 7, VERMILION_HI)
		"herb_grandma_sae":
			# Woven herb tray
			_rect(img, cx + 5, by + 5 + prop_dy, 6, 4, STRAW_DK)
			_rect(img, cx + 6, by + 5 + prop_dy, 4, 2, SAGE_HI)
			_px(img, cx + 8, by + 4 + prop_dy, GOLD_HI)
		"lantern_ayane":
			# Vermilion-gold shrine paper lantern
			_rect(img, cx + 6, by + 2 + prop_dy, 5, 1, WOOD_DK)
			_rect(img, cx + 7, by + 3 + prop_dy, 4, 7, INK)
			_rect(img, cx + 8, by + 4 + prop_dy, 2, 5, Color("ffe89e"))
			_rect(img, cx + 7, by + 3 + prop_dy, 4, 1, VERMILION_HI)
		"wandering_monk_ku":
			# Tall bamboo pilgrim staff
			_rect(img, cx + 7, by - 3 + prop_dy, 2, 18, STRAW_DK)
			_rect(img, cx + 7, by - 3 + prop_dy, 1, 17, STRAW_HI)
			_rect(img, cx + 6, by - 4 + prop_dy, 4, 2, GOLD)
		"banner_man_kage":
			# Tall crimson-gold camp war banner!
			_rect(img, cx + 7, by - 6 + prop_dy, 2, 20, WOOD_DK)
			_rect(img, cx + 9, by - 5 + prop_dy, 5, 10, VERMILION)
			_rect(img, cx + 10, by - 4 + prop_dy, 3, 8, VERMILION_HI)
			_rect(img, cx + 10, by - 1 + prop_dy, 2, 2, GOLD_HI)
		"noble_lady_fuji":
			# Golden aristocratic folding fan
			_rect(img, cx + 5, by + 4 + prop_dy, 6, 4, INK)
			_rect(img, cx + 6, by + 4 + prop_dy, 4, 3, GOLD_HI)
			_px(img, cx + 7, by + 5 + prop_dy, VERMILION_HI)

	# Expressive raised greeting hand on react when free
	if reacting and npc_id not in ["drummer_raizo"]:
		_rect(img, cx - 8, by + 1, 2, 3, SKIN)
		_px(img, cx - 8, by + 1, SKIN_HI)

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
	_rect(img, cx - 3, 30 + hop, 2, 2, WHITE)
	_rect(img, cx + 1, 30 + hop, 2, 2, WHITE)
	_rect(img, cx - 4, 32 + hop, 3, 2, INK)
	_rect(img, cx + 1, 32 + hop, 3, 2, INK)

	# Playful festival vest / jinbei body (y = 20..30)
	var by := 20 + hop
	_outlined_rect(img, cx - 6, by, 12, 10, tunic, tunic_hi, tunic_sh)
	_rect(img, cx - 2, by + 1, 4, 2, WHITE)
	_rect(img, cx - 5, by + 6, 10, 2, accent)
	if npc_id == "child_koume":
		_rect(img, cx - 5, by + 1, 1, 8, WHITE)
		_rect(img, cx + 4, by + 1, 1, 8, WHITE)

	# Adorable expressive child head (y = 11..20)
	var hy := 11 + hop
	_rect(img, cx - 5, hy, 10, 10, INK)
	_rect(img, cx - 4, hy - 1, 8, 11, INK)
	_rect(img, cx - 4, hy, 8, 4, HAIR_DK)
	_rect(img, cx - 3, hy, 6, 1, HAIR_HI)
	_rect(img, cx - 4, hy + 3, 1, 5, HAIR_DK)
	_rect(img, cx + 3, hy + 3, 1, 5, HAIR_DK)
	_rect(img, cx - 3, hy + 3, 6, 6, SKIN)
	_rect(img, cx - 3, hy + 3, 6, 1, SKIN_HI)
	# Warm rosy cheeks
	_px(img, cx - 3, hy + 7, BLUSH)
	_px(img, cx + 2, hy + 7, BLUSH)
	if blinking:
		_rect(img, cx - 2, hy + 6, 2, 1, INK)
		_rect(img, cx + 1, hy + 6, 2, 1, INK)
	else:
		_rect(img, cx - 2, hy + 5, 2, 2, INK)
		_rect(img, cx + 1, hy + 5, 2, 2, INK)
		_px(img, cx - 2, hy + 5, WHITE)
		_px(img, cx + 1, hy + 5, WHITE)
	if pose == "react":
		_rect(img, cx - 1, hy + 8, 2, 1, Color("c45448"))
	else:
		_px(img, cx, hy + 8, SKIN_SH)

	if hat == "twin_bun":
		# Twin side hair buns with crimson ribbon ties
		_rect(img, cx - 7, hy, 3, 3, INK)
		_px(img, cx - 6, hy + 1, HAIR_HI)
		_px(img, cx - 5, hy + 2, VERMILION_HI)
		_rect(img, cx + 4, hy, 3, 3, INK)
		_px(img, cx + 5, hy + 1, HAIR_HI)
		_px(img, cx + 4, hy + 2, VERMILION_HI)

	# Signature child toys!
	if npc_id == "child_koume":
		# Bamboo stick + folded origami paper crane
		_rect(img, cx + 6, by - 1, 1, 8, WOOD_HI)
		_rect(img, cx + 4, by - 4, 6, 3, Color("8fd0eb"))
		_rect(img, cx + 5, by - 5, 3, 2, Color("d4f2ff"))
		_px(img, cx + 9, by - 5, WHITE)
	elif npc_id == "story_child_kanta":
		# Three-color dango skewer
		_rect(img, cx + 6, by - 1, 1, 8, WOOD_HI)
		_rect(img, cx + 5, by - 4, 3, 2, Color("f0a3b0"))
		_rect(img, cx + 5, by - 2, 3, 2, WHITE)
		_rect(img, cx + 5, by, 3, 2, SAGE_HI)
	elif npc_id == "snow_child_yuki":
		# Paper snowflake / snow daruma
		_rect(img, cx + 5, by - 2, 5, 5, WHITE)
		_px(img, cx + 7, by, VERMILION_HI)
		_px(img, cx + 6, by - 1, INK)
		_px(img, cx + 8, by - 1, INK)
	elif npc_id == "arena_kid_ryota":
		# Mini wooden training sword
		_rect(img, cx + 6, by - 4, 2, 10, WOOD_HI)
		_rect(img, cx + 5, by + 3, 4, 1, GOLD)
	elif npc_id == "festival_child_maru":
		# Festive chime & ribbon
		_rect(img, cx + 6, by - 1, 1, 8, WOOD_HI)
		_rect(img, cx + 5, by - 4, 3, 3, GOLD_HI)
		_rect(img, cx + 7, by - 1, 1, 4, VERMILION_HI)
	else:
		# Vibrant 4-blade red & gold pinwheel
		_rect(img, cx + 6, by - 1, 1, 9, WOOD_HI)
		var spin := pose in ["idle_1", "react"]
		var c1 := VERMILION_HI if not spin else GOLD_HI
		var c2 := GOLD_HI if not spin else VERMILION_HI
		_rect(img, cx + 4, by - 5, 2, 2, c1)
		_rect(img, cx + 7, by - 5, 2, 2, c2)
		_rect(img, cx + 4, by - 2, 2, 2, c2)
		_rect(img, cx + 7, by - 2, 2, 2, c1)
		_px(img, cx + 6, by - 3, WHITE)

	if pose == "react":
		_rect(img, cx - 7, by - 1, 2, 3, SKIN)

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
	_rect(img, 4 + tail_shift, 9 + hop, 3, 10, INK)
	_rect(img, 5 + tail_shift, 10 + hop, 2, 8, GINGER)
	_rect(img, 5 + tail_shift, 9 + hop, 2, 3, CREAM)
	_rect(img, 6, 17 + hop, 3, 3, GINGER_DK)

	# Plump tabby body + tiger back stripes + cream chest bib
	_outlined_rect(img, 7, 13 + hop, 13, 9, GINGER, GINGER_HI, GINGER_DK)
	# Tabby stripes on back
	_rect(img, 10, 14 + hop, 2, 3, GINGER_DK)
	_rect(img, 14, 14 + hop, 2, 3, GINGER_DK)
	# Soft cream chest & paws
	_rect(img, 16, 17 + hop, 3, 4, CREAM)
	_rect(img, 9, 21 + hop, 3, 2, CREAM)
	_rect(img, 16, 21 + hop, 3, 2, CREAM)
	_px(img, 11, 22 + hop, CREAM_SH)
	_px(img, 18, 22 + hop, CREAM_SH)

	# Expressive round cat head + perked ears + pink inner ears
	var hy := 7 + hop
	_outlined_rect(img, 13, hy, 10, 8, GINGER, GINGER_HI, GINGER_DK)
	# Forehead tabby 'M' mark
	_px(img, 17, hy + 1, GINGER_DK)
	_px(img, 19, hy + 1, GINGER_DK)
	# Ears
	_rect(img, 13, hy - 2, 3, 3, INK)
	_px(img, 14, hy - 1, PINK_EAR)
	_rect(img, 20, hy - 2, 3, 3, INK)
	_px(img, 21, hy - 1, PINK_EAR)
	# Cream muzzle & tiny pink nose
	_rect(img, 15, hy + 5, 6, 2, CREAM)
	_px(img, 18, hy + 5, PINK_EAR)
	# Eyes (amber-ink or happy blink!)
	if blinking or pose == "react":
		_rect(img, 15, hy + 4, 2, 1, INK)
		_rect(img, 19, hy + 4, 2, 1, INK)
	else:
		_rect(img, 15, hy + 3, 2, 2, INK)
		_rect(img, 19, hy + 3, 2, 2, INK)
		_px(img, 15, hy + 3, GOLD_HI)
		_px(img, 19, hy + 3, GOLD_HI)
	# Delicate whiskers
	_px(img, 12, hy + 5, CREAM_SH)
	_px(img, 23, hy + 5, CREAM_SH)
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
	_rect(img, 4 + wag, 9 + hop, 5, 5, INK)
	_rect(img, 5 + wag, 10 + hop, 3, 3, SHIBA_HI)
	_px(img, 6 + wag, 11 + hop, CREAM)

	# Sturdy legs with cream socks
	_rect(img, 8, 19 + hop, 3, 4, INK)
	_rect(img, 9, 20 + hop, 1, 3, CREAM)
	_rect(img, 17, 19 + hop, 3, 4, INK)
	_rect(img, 18, 20 + hop, 1, 3, CREAM)

	# Shiba body with cream urajiro belly + vermilion neckerchief & golden bell
	_outlined_rect(img, 7, 12 + hop, 13, 8, SHIBA, SHIBA_HI, SHIBA_DK)
	_rect(img, 9, 17 + hop, 9, 2, CREAM)
	# Vermilion bandana + golden bell
	_rect(img, 16, 13 + hop, 4, 5, VERMILION_HI)
	_rect(img, 16, 16 + hop, 3, 2, VERMILION)
	_rect(img, 18, 17 + hop, 2, 2, GOLD_HI)

	# Perky Shiba head + pointed ears + eyebrow dots + smiling muzzle
	var hy := 5 + hop
	_outlined_rect(img, 14, hy, 10, 9, SHIBA, SHIBA_HI, SHIBA_DK)
	# Pointed Shiba ears
	_rect(img, 14, hy - 3, 3, 4, INK)
	_px(img, 15, hy - 2, SHIBA_HI)
	_px(img, 15, hy - 1, PINK_EAR)
	_rect(img, 21, hy - 3, 3, 4, INK)
	_px(img, 22, hy - 2, SHIBA_HI)
	_px(img, 22, hy - 1, PINK_EAR)
	# Authentic Shiba cream cheeks, chin & eyebrow dots
	_rect(img, 16, hy + 5, 7, 3, CREAM)
	_px(img, 17, hy + 2, CREAM)
	_px(img, 21, hy + 2, CREAM)
	# Eyes & dark button nose
	if blinking:
		_rect(img, 16, hy + 4, 2, 1, INK)
		_rect(img, 20, hy + 4, 2, 1, INK)
	else:
		_rect(img, 16, hy + 3, 2, 2, INK)
		_rect(img, 20, hy + 3, 2, 2, INK)
		_px(img, 16, hy + 3, WHITE)
		_px(img, 20, hy + 3, WHITE)
	_rect(img, 22, hy + 5, 2, 2, INK)
	if pose == "react":
		_rect(img, 20, hy + 7, 2, 1, Color("df6b62"))
	return img
