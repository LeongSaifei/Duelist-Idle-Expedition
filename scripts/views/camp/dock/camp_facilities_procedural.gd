@tool
extends RefCounted
## Pure-code procedural pixel-art generators for all camp village facilities & props
## with STRONG visual & silhouette differentiation across all 5 facilities:
## 1. 居所 (Roster)      — Warm cedar & INDIGO-TILED asymmetric Machiya Inn (pointed gable, noren, hanging lanterns, veranda)
## 2. 装备 (Forge)       — Heavy dark stone, RED-BRICK blast chimneys, IRON-PLATED roof, roaring open forge & anvil
## 3. 本阵 (Camp)        — Dignified symmetrical WHITE-PLASTER & SLATE-TILE Samurai Keep (in camp_buildings_procedural.gd)
## 4. 功绩阁 (Achievements) — Tall slender VERMILION & GOLD Pagoda with COPPER-GREEN / GOLD roofs + iconic RED TORII gate
## 5. 道场 (Pvp)       — Wide open-air SAND-RING Martial Arena, raised fighting stage, GIANT TAIKO WAR DRUM & crimson pennants

const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const Base = preload("res://scripts/views/camp/dock/camp_buildings_procedural.gd")

static var _cache := {}

static var STAGE_NAMES: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/camp_ui.json").data["camp_facilities_procedural.stage_names"])


static func stage_name(facility_key: String, level: int) -> String:
	var tier := Base.stage_tier(level)
	var names: Array = STAGE_NAMES.get(facility_key, STAGE_NAMES.camp)
	return String(names[clampi(tier, 0, names.size() - 1)])


static func _tier_sub(level: int) -> int:
	var tier := Base.stage_tier(level)
	return level - int([1, 6, 12, 21, 30][tier])


static func _get_or_build(key: String, level: int, builder: Callable) -> Dictionary:
	var lvl := clampi(level, 1, 39)
	var cache_key := "%s_%d" % [key, lvl]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var pack: Dictionary = builder.call(lvl)
	_cache[cache_key] = pack
	return pack


static func _make_img(w: int, h: int) -> Image:
	Base._begin_layers(w, h)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	return img


static func _finish_pack(img: Image, level: int, ground_y: int, facility_key := "", plaque_pos := Vector2i(-1, -1)) -> Dictionary:
	var masks := Base._end_layers()
	var pack := {
		"level": level,
		"tier": Base.stage_tier(level),
		"stage_name": stage_name(facility_key, level) if not facility_key.is_empty() else "",
		"texture": ImageTexture.create_from_image(img),
		"roof_mask": masks.roof_mask,
		"light_mask": masks.light_mask,
		"has_roof": masks.has_roof,
		"has_light": masks.has_light,
		"canvas_size": Vector2i(img.get_width(), img.get_height()),
		"ground_y": ground_y,
	}
	if plaque_pos.x >= 0:
		pack["plaque_pos"] = plaque_pos
	return pack


# ==============================================================================
# 1. 居所 (Roster): Warm Cedar & Indigo-Tiled Asymmetric Machiya Inn + Wing + Well
# ==============================================================================

static func roster_inn_pack(level: int) -> Dictionary:
	return _get_or_build("roster_inn", level, _build_roster_inn)


static func roster_barracks_pack(level: int) -> Dictionary:
	return _get_or_build("roster_barracks", level, _build_roster_barracks)


static func roster_well_pack(level: int) -> Dictionary:
	return _get_or_build("roster_well", level, _build_roster_well)


static func _build_roster_inn(level: int) -> Dictionary:
	const W := 116
	const H := 118
	const GY := 112
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	var sub := _tier_sub(level)
	var plaque_pos := Vector2i(cx, GY - 34)

	if tier == 0:
		# 草顶木旅舍 — Warm cedar cabin inn with prominent indigo cloth noren & wooden veranda bench
		var bw := 68 + mini(sub, 4) * 2
		var base_y := GY - 5
		var wall_y := base_y - 34
		Base._px_stone_base(img, cx, base_y, bw + 4, 5, false)
		Base._px_box(img, cx - bw / 2, wall_y, bw, 34, Base.CEDAR_WARM, Base.INK)
		for px in range(cx - bw / 2 + 5, cx + bw / 2 - 3, 5):
			PixelPainter.rect(img, px, wall_y + 1, 1, 32, Base.WOOD_DARK)
		# Warm engawa veranda floor
		Base._px_box(img, cx - bw / 2 - 3, base_y - 3, bw + 6, 4, Base.CEDAR_HI, Base.INK)
		# Glowing tavern entrance + big indigo noren curtain + flanking lattice windows
		Base._px_shoji(img, cx - 13, base_y - 23, 26, 20, true)
		Base._px_noren(img, cx - 15, base_y - 24, 30, 8, Base.INDIGO, Base.INDIGO_HI)
		Base._px_shoji(img, cx - bw / 2 + 5, wall_y + 12, 13, 12, true)
		Base._px_shoji(img, cx + bw / 2 - 18, wall_y + 12, 13, 12, true)
		# Pointed front gable thatch roof (distinct from HQ flat ridge!)
		Base._px_gable_roof(img, cx, wall_y - 26, bw + 10, 27, Base.CEDAR_HI, Base.THATCH_DARK, Base.THATCH_MID, Base.THATCH_HI, false)
		# Glowing hanging chōchin lanterns + wooden inn doorway plaque ("宿")
		Base._px_lantern(img, cx - bw / 2 - 2, wall_y + 5, true)
		Base._px_lantern(img, cx + bw / 2 + 2, wall_y + 5, true)
		plaque_pos = Vector2i(cx, base_y - 29)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 14, 5, Base.INDIGO, Base.GOLD_HI)
		Base._px_box(img, cx - 22, wall_y + 4, 6, 12, Base.PLASTER_HI, Base.INK)
		PixelPainter.rect(img, cx - 20, wall_y + 6, 2, 8, Base.INDIGO)
		Base._mark_light_rect(cx - 21, wall_y + 5, 4, 10, Color(0.0, 0.65, 0.0, 1.0))
	elif tier == 1:
		# 蓝瓦町家宿 — Warm cedar 2-story Machiya townhouse with pointed INDIGO gable & lattice balcony
		var bw := 78 + mini(sub, 5) * 2
		var base_y := GY - 6
		var f1_y := base_y - 28
		Base._px_stone_base(img, cx, base_y, bw + 4, 6, false)
		# Ground floor: rich warm cedar lattice & glowing inn front
		Base._px_box(img, cx - bw / 2, f1_y, bw, 28, Base.CEDAR_WARM, Base.INK)
		Base._px_box(img, cx - bw / 2 - 3, base_y - 3, bw + 6, 3, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 14, base_y - 22, 28, 19, true)
		Base._px_noren(img, cx - 15, base_y - 23, 30, 8, Base.INDIGO, Base.INDIGO_HI)
		Base._px_shoji(img, cx - bw / 2 + 6, f1_y + 7, 14, 12, true)
		Base._px_shoji(img, cx + bw / 2 - 20, f1_y + 7, 14, 12, true)
		# Indigo-tiled eave canopy
		Base._px_colored_roof(img, cx, f1_y - 8, bw - 8, bw + 14, 10, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, false)
		# Second floor warm timber guest balcony
		var f2_w := bw - 12
		var f2_y := f1_y - 25
		Base._px_box(img, cx - f2_w / 2, f2_y, f2_w, 19, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 20, f2_y + 3, 18, 11, true)
		Base._px_shoji(img, cx + 2, f2_y + 3, 18, 11, true)
		# Wooden balcony railing (高栏)
		Base._px_box(img, cx - f2_w / 2 - 3, f2_y + 14, f2_w + 6, 5, Base.WOOD_DARK, Base.INK)
		for rx in range(cx - f2_w / 2, cx + f2_w / 2, 5):
			PixelPainter.rect(img, rx, f2_y + 15, 2, 3, Base.CEDAR_HI)
		# Sharp pointed indigo Machiya front gable!
		Base._px_gable_roof(img, cx, f2_y - 24, f2_w + 10, 25, Base.PLASTER_HI, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, sub >= 4)
		plaque_pos = Vector2i(cx, base_y - 27)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.INDIGO, Base.GOLD_HI)
		Base._px_lantern(img, cx - bw / 2 + 1, f1_y + 6, true)
		Base._px_lantern(img, cx + bw / 2 - 1, f1_y + 6, true)
	elif tier == 2:
		# 温泉和风旅馆 — Asymmetric stepped Indigo-Tile Ryokan with hanging lanterns & steaming bath wing
		var bw := 88 + mini(sub, 5) * 2
		var base_y := GY - 7
		var f1_y := base_y - 30
		Base._px_stone_base(img, cx, base_y, bw + 6, 7, false)
		# Lower cedar ryokan hall
		Base._px_box(img, cx - bw / 2, f1_y, bw, 30, Base.CEDAR_WARM, Base.INK)
		Base._px_box(img, cx - bw / 2 - 3, base_y - 3, bw + 6, 4, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 16, base_y - 23, 32, 20, true)
		Base._px_noren(img, cx - 17, base_y - 24, 34, 8, Base.INDIGO, Base.INDIGO_HI)
		Base._px_shoji(img, cx - bw / 2 + 5, f1_y + 8, 16, 12, true)
		Base._px_shoji(img, cx + bw / 2 - 21, f1_y + 8, 16, 12, true)
		Base._px_colored_roof(img, cx, f1_y - 9, bw - 10, bw + 14, 11, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, false)
		# Asymmetric left tall pointed gable suite + right steaming hot-spring bathhouse skylight
		var left_cx := cx - 10
		var f2_w := 56
		var f2_y := f1_y - 28
		Base._px_box(img, left_cx - f2_w / 2, f2_y, f2_w, 21, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, left_cx - 20, f2_y + 4, 18, 11, true)
		Base._px_shoji(img, left_cx + 2, f2_y + 4, 18, 11, true)
		Base._px_box(img, left_cx - f2_w / 2 - 3, f2_y + 16, f2_w + 6, 4, Base.INDIGO, Base.INK)
		Base._px_gable_roof(img, left_cx, f2_y - 25, f2_w + 12, 26, Base.PLASTER_HI, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, sub >= 4)
		# Right steam cupola (汤屋气窗)
		var bath_x := cx + 22
		Base._px_box(img, bath_x - 10, f1_y - 22, 22, 14, Base.CEDAR_WARM, Base.INK)
		Base._px_shoji(img, bath_x - 6, f1_y - 19, 14, 8, true)
		Base._px_colored_roof(img, bath_x + 1, f1_y - 31, 14, 28, 10, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, false)
		plaque_pos = Vector2i(cx, base_y - 28)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.INDIGO, Base.GOLD_HI)
		# Lantern row under eaves
		for lx in [cx - bw / 2 + 2, cx - 18, cx + 18, cx + bw / 2 - 2]:
			Base._px_lantern(img, lx, f1_y + 6, true)
	elif tier == 3:
		# 破风武家宿馆 — Grand cedar-and-indigo multi-gable inn with glowing balconies & red lanterns
		var bw := 94 + mini(sub, 4) * 2
		var base_y := GY - 10
		var f1_y := base_y - 28
		Base._px_stone_base(img, cx, base_y, bw + 4, 10, false)
		Base._px_box(img, cx - bw / 2, f1_y, bw, 28, Base.CEDAR_WARM, Base.INK)
		Base._px_box(img, cx - bw / 2 - 3, base_y - 3, bw + 6, 4, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 16, base_y - 22, 32, 19, true)
		Base._px_noren(img, cx - 17, base_y - 23, 34, 8, Base.INDIGO, Base.GOLD)
		Base._px_shoji(img, cx - bw / 2 + 6, f1_y + 7, 16, 12, true)
		Base._px_shoji(img, cx + bw / 2 - 22, f1_y + 7, 16, 12, true)
		Base._px_colored_roof(img, cx, f1_y - 10, bw - 12, bw + 14, 12, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, false)
		# Sweeping second floor warm timber guest gallery
		var f2_w := 74
		var f2_y := f1_y - 26
		Base._px_box(img, cx - f2_w / 2, f2_y, f2_w, 19, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 28, f2_y + 4, 16, 10, true)
		Base._px_shoji(img, cx - 8, f2_y + 4, 16, 10, true)
		Base._px_shoji(img, cx + 12, f2_y + 4, 16, 10, true)
		Base._px_box(img, cx - f2_w / 2 - 3, f2_y + 15, f2_w + 6, 4, Base.VERMILION, Base.INK)
		# Double twin pointed indigo gables!
		Base._px_gable_roof(img, cx - 15, f2_y - 24, 44, 25, Base.PLASTER_HI, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, true)
		Base._px_gable_roof(img, cx + 18, f2_y - 20, 38, 21, Base.PLASTER_HI, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, true)
		plaque_pos = Vector2i(cx, base_y - 27)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.INDIGO, Base.GOLD_HI)
		for lx in [cx - bw / 2 + 2, cx - 18, cx + 18, cx + bw / 2 - 2]:
			Base._px_lantern(img, lx, f1_y + 6, true)
		Base._px_lantern(img, cx - f2_w / 2 + 1, f2_y + 6, true)
		Base._px_lantern(img, cx + f2_w / 2 - 1, f2_y + 6, true)
	else:
		# 蓝瓦御宿大屋 — Opulent Spirited-Away style warm-timber & indigo-tiled grand ryokan palace
		var bw := 100
		var base_y := GY - 11
		var f1_y := base_y - 25
		Base._px_stone_base(img, cx, base_y, bw + 4, 11, false)
		Base._px_box(img, cx - bw / 2, f1_y, bw, 25, Base.CEDAR_WARM, Base.INK)
		Base._px_box(img, cx - bw / 2 - 3, base_y - 3, bw + 6, 4, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 16, base_y - 20, 32, 17, true)
		Base._px_noren(img, cx - 17, base_y - 21, 34, 7, Base.INDIGO, Base.GOLD_HI)
		Base._px_shoji(img, cx - bw / 2 + 6, f1_y + 6, 17, 11, true)
		Base._px_shoji(img, cx + bw / 2 - 23, f1_y + 6, 17, 11, true)
		Base._px_colored_roof(img, cx, f1_y - 9, bw - 14, bw + 14, 11, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, true)
		# Middle glowing veranda story
		var f2_w := 82
		var f2_y := f1_y - 24
		Base._px_box(img, cx - f2_w / 2, f2_y, f2_w, 17, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 32, f2_y + 3, 18, 9, true)
		Base._px_shoji(img, cx - 9, f2_y + 3, 18, 9, true)
		Base._px_shoji(img, cx + 14, f2_y + 3, 18, 9, true)
		Base._px_box(img, cx - f2_w / 2 - 3, f2_y + 13, f2_w + 6, 4, Base.VERMILION, Base.INK)
		PixelPainter.rect(img, cx - f2_w / 2 - 2, f2_y + 14, f2_w + 4, 1, Base.GOLD_HI)
		Base._px_colored_roof(img, cx, f2_y - 10, f2_w - 14, f2_w + 16, 12, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, true)
		# Asymmetric high pointed gable penthouse + right lantern towerlet
		var f3_w := 52
		var f3_y := f2_y - 22
		Base._px_box(img, cx - 8 - f3_w / 2, f3_y, f3_w, 15, Base.CEDAR_HI, Base.INK)
		Base._px_shoji(img, cx - 22, f3_y + 3, 28, 8, true)
		Base._px_gable_roof(img, cx - 8, f3_y - 23, f3_w + 10, 24, Base.PLASTER_HI, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, true)
		# Right steaming rooftop lantern pavilion
		Base._px_box(img, cx + 22, f3_y + 2, 18, 12, Base.VERMILION, Base.INK)
		Base._px_shoji(img, cx + 25, f3_y + 4, 12, 7, true)
		Base._px_colored_roof(img, cx + 31, f3_y - 9, 10, 24, 11, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, true)
		plaque_pos = Vector2i(cx, base_y - 25)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.INDIGO, Base.GOLD_HI)
		for lx in [cx - bw / 2 + 2, cx - 19, cx + 19, cx + bw / 2 - 2]:
			Base._px_lantern(img, lx, f1_y + 6, true)
		Base._px_lantern(img, cx - f2_w / 2 + 1, f2_y + 5, true)
		Base._px_lantern(img, cx + f2_w / 2 - 1, f2_y + 5, true)

	return _finish_pack(img, level, GY, "roster", plaque_pos)


static func _build_roster_barracks(level: int) -> Dictionary:
	const W := 96
	const H := 76
	const GY := 70
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	var bw := 66 + tier * 5
	var base_h := 5 + mini(tier, 2)
	var base_y := GY - base_h
	var wall_h := 24 + mini(tier, 3) * 2
	var wall_y := base_y - wall_h
	Base._px_stone_base(img, cx, base_y, bw + 4, base_h, false)
	# Warm cedar boarding matching the Machiya Inn
	Base._px_box(img, cx - bw / 2, wall_y, bw, wall_h, Base.CEDAR_WARM, Base.INK)
	Base._px_box(img, cx - bw / 2, base_y - 8, bw, 8, Base.WOOD_DARK, Base.INK)
	for px in [cx - bw / 2, cx - 10, cx + 10, cx + bw / 2 - 4]:
		Base._px_box(img, px, wall_y, 4, wall_h, Base.WOOD_DARK, Base.INK)
	Base._px_shoji(img, cx - bw / 2 + 7, wall_y + 6, 14, 10, true)
	Base._px_shoji(img, cx - 6, wall_y + 6, 14, 12, true)
	Base._px_shoji(img, cx + bw / 2 - 21, wall_y + 6, 14, 10, true)
	Base._px_box(img, cx - bw / 2 - 2, base_y - 3, bw + 4, 3, Base.CEDAR_HI, Base.INK)
	if tier == 0:
		Base._px_roof(img, cx, wall_y - 16, bw - 16, bw + 12, 18, true, false)
	else:
		Base._px_colored_roof(img, cx, wall_y - 17 - mini(tier, 2), bw - 16, bw + 12, 19 + mini(tier, 2), Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, tier >= 3)
	if tier >= 1:
		Base._px_lantern(img, cx + bw / 2 - 2, wall_y + 5, true)
	return _finish_pack(img, level, GY)


static func _build_roster_well(level: int) -> Dictionary:
	const W := 36
	const H := 36
	const GY := 34
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	Base._px_stone_base(img, cx, GY - 11, 20, 11, false)
	PixelPainter.rect(img, cx - 7, GY - 12, 14, 2, Base.WATER_MID)
	PixelPainter.rect(img, cx - 4, GY - 12, 5, 1, Base.WATER_HI)
	Base._px_box(img, cx - 10, GY - 24, 3, 15, Base.CEDAR_WARM, Base.INK)
	Base._px_box(img, cx + 7, GY - 24, 3, 15, Base.CEDAR_WARM, Base.INK)
	PixelPainter.rect(img, cx, GY - 21, 1, 7, Base.WOOD_HI)
	Base._px_box(img, cx - 3, GY - 15, 6, 4, Base.CEDAR_HI, Base.INK)
	if tier == 0:
		var canopy := Rect2i(cx - 12, GY - 25, 24, 3)
		Base._px_box(img, canopy.position.x, canopy.position.y, canopy.size.x, canopy.size.y, Base.WOOD_DARK, Base.INK)
		Base._mark_roof_rect(canopy.position.x, canopy.position.y, canopy.size.x, canopy.size.y)
	else:
		Base._px_colored_roof(img, cx, GY - 31, 12, 26, 9, Base.INDIGO_ROOF_DARK, Base.INDIGO_ROOF_MID, Base.INDIGO_ROOF_HI, tier >= 3)
	return _finish_pack(img, level, GY)


# ==============================================================================
# 2. 装备 (Forge): Heavy Stone, Red-Brick Blast Chimneys, Iron Roof & Roaring Furnace
# ==============================================================================

static func forge_smithy_pack(level: int) -> Dictionary:
	return _get_or_build("forge_smithy", level, _build_forge_smithy)


static func forge_depot_pack(level: int) -> Dictionary:
	return _get_or_build("forge_depot", level, _build_forge_depot)


static func forge_cart_pack(level: int) -> Dictionary:
	return _get_or_build("forge_cart", level, _build_forge_cart)


static func forge_barrels_pack(level: int) -> Dictionary:
	return _get_or_build("forge_barrels", level, _build_forge_barrels)


static func _px_brick_chimney(img: Image, cx: int, top_y: int, w: int, h: int, glow_top := false) -> void:
	var brick_line := Base.BRICK_DARK.darkened(0.28)
	for row in range(h):
		var expand := roundi(float(row) * 0.14)
		var rw := w + expand * 2
		var rx := cx - rw / 2
		PixelPainter.rect(img, rx - 1, top_y + row, rw + 2, 1, brick_line)
		var col := Base.BRICK_HI if row % 4 == 1 else (Base.BRICK_DARK if row % 4 == 3 else Base.BRICK_MID)
		PixelPainter.rect(img, rx, top_y + row, rw, 1, col)
		if row % 4 == 0:
			PixelPainter.rect(img, rx, top_y + row, rw, 1, brick_line)
		var shift := 3 if (row / 4) % 2 == 1 else 0
		for bx in range(rx + shift + 2, rx + rw - 2, 6):
			img.set_pixel(bx, top_y + row, brick_line)
	# Riveted iron collar cap
	Base._px_box(img, cx - w / 2 - 2, top_y - 3, w + 4, 4, Base.IRON_ROOF_DARK, Base.OUTLINE_TILE)
	PixelPainter.rect(img, cx - w / 2 - 1, top_y - 2, w + 2, 1, Base.IRON_HI)
	if glow_top:
		PixelPainter.rect(img, cx - w / 2 + 1, top_y - 4, w - 2, 2, Color("4a2016"))
		Base._mark_light_rect(cx - w / 2 + 1, top_y - 4, w - 2, 2, Color(0.0, 0.0, 0.76, 1.0))


static func _px_waterwheel(img: Image, cx: int, cy: int, r: int) -> void:
	# Side forge bellows waterwheel / gear wheel
	Base._px_box(img, cx - r, cy - r, r * 2, r * 2, Base.WOOD_DARK, Base.INK)
	Base._px_box(img, cx - r + 3, cy - r + 3, r * 2 - 6, r * 2 - 6, Base.DOOR_DARK, Base.INK)
	PixelPainter.rect(img, cx - r + 1, cy - 1, r * 2 - 2, 2, Base.WOOD_HI)
	PixelPainter.rect(img, cx - 1, cy - r + 1, 2, r * 2 - 2, Base.WOOD_HI)
	Base._px_box(img, cx - 2, cy - 2, 4, 4, Base.IRON_HI, Base.INK)


static func _build_forge_smithy(level: int) -> Dictionary:
	const W := 126
	const H := 118
	const GY := 112
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	var sub := _tier_sub(level)
	var plaque_pos := Vector2i(cx, GY - 34)

	if tier == 0:
		# 野火铁匠棚 — Grounded Japanese smithy with centered overhanging eave, back-left brick chimney & open hearth
		var bw := 78 + mini(sub, 4) * 2
		var base_y := GY - 5
		var wall_y := base_y - 27
		Base._px_stone_base(img, cx, base_y, bw + 4, 5, false)
		# Tapered red-brick chimney rising cleanly from behind the back-left roof slope
		_px_brick_chimney(img, cx - bw / 2 + 16, wall_y - 36, 12, 42, true)
		# Open-front timber workshop interior, stout corner pillars & warm horizontal eave lintel beam
		Base._px_box(img, cx - bw / 2 + 4, wall_y, bw - 8, 27, Color("30241e"), Base.INK)
		Base._px_box(img, cx - bw / 2, wall_y, 5, 27, Base.WOOD_DARK, Base.INK)
		Base._px_box(img, cx + bw / 2 - 5, wall_y, 5, 27, Base.WOOD_DARK, Base.INK)
		PixelPainter.rect(img, cx - bw / 2 + 2, wall_y + 1, bw - 4, 3, Base.WOOD_MID)
		PixelPainter.rect(img, cx - bw / 2 + 2, wall_y + 4, bw - 4, 1, Base.INK)
		# Subtle wooden roof rafters under the eave
		for rx in range(cx - bw / 2 + 6, cx + bw / 2 - 4, 8):
			PixelPainter.rect(img, rx, wall_y + 1, 2, 2, Base.WOOD_HI)
		# Blazing open forge hearth + anvil on left-center
		Base._px_hearth(img, cx - 26, base_y - 18, 26, 18, true)
		# Hot blade worktable + gleaming hanging weapon rack on right bay (eliminates blank wall void)
		Base._px_box(img, cx + 10, base_y - 9, 16, 9, Base.WOOD_MID, Base.INK)
		Base._px_box(img, cx + 8, base_y - 14, 20, 5, Base.IRON_MID, Base.INK)
		PixelPainter.rect(img, cx + 10, base_y - 15, 11, 2, Color("662c1c"))
		Base._mark_light_rect(cx + 10, base_y - 15, 11, 2, Color(0.0, 0.0, 0.76, 1.0))
		for sx in [cx + 12, cx + 18, cx + 24]:
			PixelPainter.rect(img, sx, wall_y + 6, 2, 7, Base.IRON_HI)
			PixelPainter.rect(img, sx - 1, wall_y + 11, 4, 1, Base.GOLD)
		# Symmetrically centered heavy iron-slate pitched roof with crisp left & right eave overhangs
		Base._px_colored_roof(img, cx, wall_y - 17, bw - 16, bw + 16, 19, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, false, true)
		plaque_pos = Vector2i(cx + 4, wall_y + 3)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 14, 5, Base.IRON_ROOF_DARK, Base.GOLD_HI)
	elif tier == 1:
		# 红砖水车锻造坊 — Stone-and-brick blacksmith forge with centered roof eave, tall brick smokestack & bellows wheel
		var bw := 84 + mini(sub, 5) * 2
		var base_y := GY - 6
		var wall_y := base_y - 30
		Base._px_stone_base(img, cx, base_y, bw + 4, 6, false)
		# Soaring red-brick blast stack rising behind left roof slope
		_px_brick_chimney(img, cx - bw / 2 + 16, wall_y - 42, 14, 50, true)
		# Dark stone forge workshop wall + sturdy timber eave beam
		Base._px_stone_base(img, cx, wall_y, bw, 30, false)
		PixelPainter.rect(img, cx - bw / 2 + 2, wall_y + 1, bw - 4, 3, Base.WOOD_DARK)
		# Wide open dark-framed smithing bay
		Base._px_box(img, cx - bw / 2 + 10, wall_y + 5, bw - 20, 25, Color("291f1b"), Base.INK)
		Base._px_hearth(img, cx - 24, base_y - 20, 28, 20, true)
		# Hanging gleaming weapons on right bay wall
		for sx in [cx + 12, cx + 17, cx + 22, cx + 27]:
			PixelPainter.rect(img, sx, wall_y + 8, 2, 11, Base.IRON_HI)
			PixelPainter.rect(img, sx - 1, wall_y + 16, 4, 1, Base.GOLD)
		# Side wooden waterwheel powering bellows
		_px_waterwheel(img, cx + bw / 2 + 2, base_y - 11, 10)
		# Symmetrically centered heavy dark-iron ribbed roof + doorway plaque
		Base._px_colored_roof(img, cx, wall_y - 18, bw - 18, bw + 16, 20, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, false, true)
		plaque_pos = Vector2i(cx + 2, wall_y + 3)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 6, Base.IRON_ROOF_DARK, Base.GOLD_HI)
	elif tier == 2:
		# 重铁名匠工坊 — Industrial stone-and-brick master smithy with twin stacks, iron roof & crossed-sword sign
		var bw := 92 + mini(sub, 5) * 2
		var base_y := GY - 8
		var wall_y := base_y - 36
		Base._px_stone_base(img, cx, base_y, bw + 6, 8, false)
		# Massive asymmetric left smelter chimney + smaller right exhaust stack
		_px_brick_chimney(img, cx - bw / 2 + 15, wall_y - 52, 16, 62, true)
		_px_brick_chimney(img, cx + bw / 2 - 16, wall_y - 40, 11, 48, false)
		# Heavy stone lower hall + riveted dark-iron upper beam
		Base._px_stone_base(img, cx, wall_y, bw, 36, false)
		Base._px_box(img, cx - bw / 2 + 10, wall_y + 8, bw - 20, 28, Color("261c18"), Base.INK)
		Base._px_hearth(img, cx - 18, base_y - 22, 36, 22, true)
		# Side bellows wheel
		_px_waterwheel(img, cx + bw / 2 + 1, base_y - 12, 11)
		# Heavy iron-ribbed pitched roof + smelter skylight clerestory monitor (B channel)
		Base._px_colored_roof(img, cx, wall_y - 18, bw - 18, bw + 14, 20, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, false, true)
		Base._px_box(img, cx - 18, wall_y - 30, 36, 13, Base.IRON_ROOF_MID, Base.INK)
		PixelPainter.rect(img, cx - 14, wall_y - 26, 28, 5, Color("3c1d16"))
		Base._mark_light_rect(cx - 14, wall_y - 26, 28, 5, Color(0.0, 0.0, 0.78, 1.0))
		Base._px_colored_roof(img, cx, wall_y - 38, 22, 44, 10, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, sub >= 4, true)
		# Hanging sword-and-hammer iron doorway plaque (G channel)
		plaque_pos = Vector2i(cx, wall_y - 3)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 7, Base.DOOR_DARK, Base.GOLD_HI)
	elif tier == 3:
		# 熔炉军器铁厂 — Armored brick-and-iron foundry with towering blast cupola & iron-truss crane
		var bw := 98 + mini(sub, 4) * 2
		var base_y := GY - 10
		var wall_y := base_y - 36
		Base._px_stone_base(img, cx, base_y, bw + 4, 10, true)
		# Giant brick blast towers flanking the roof
		_px_brick_chimney(img, cx - bw / 2 + 14, wall_y - 58, 16, 66, true)
		_px_brick_chimney(img, cx + bw / 2 - 14, wall_y - 52, 14, 60, true)
		# Dark red-brick & iron reinforced foundry body
		Base._px_box(img, cx - bw / 2, wall_y, bw, 36, Base.BRICK_MID, Base.INK)
		Base._px_box(img, cx - bw / 2, base_y - 10, bw, 10, Base.STONE_DARK, Base.INK)
		for rx in range(cx - bw / 2 + 8, cx + bw / 2 - 4, 14):
			Base._px_box(img, rx, wall_y, 4, 36, Base.IRON_ROOF_DARK, Base.INK)
		# Wide blazing central blast furnace arch
		Base._px_hearth(img, cx - 20, base_y - 24, 40, 24, true)
		# Side bellows wheel
		_px_waterwheel(img, cx + bw / 2 + 1, base_y - 13, 12)
		# Heavy armored iron roof + smelter monitor cupola (B channel)
		Base._px_colored_roof(img, cx, wall_y - 18, bw - 20, bw + 14, 20, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, false, true)
		Base._px_box(img, cx - 22, wall_y - 34, 44, 17, Base.IRON_ROOF_DARK, Base.INK)
		PixelPainter.rect(img, cx - 18, wall_y - 29, 36, 7, Color("3c1d16"))
		Base._mark_light_rect(cx - 18, wall_y - 29, 36, 7, Color(0.0, 0.0, 0.80, 1.0))
		Base._px_colored_roof(img, cx, wall_y - 44, 26, 52, 12, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, true, true)
		plaque_pos = Vector2i(cx, wall_y - 3)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 7, Base.IRON_ROOF_DARK, Base.GOLD_HI)
	else:
		# 双塔神锻大炉 — Monumental Dragon-Kiln Iron Foundry with glowing molten vents & bronze-gilded heavy iron roofs
		var bw := 104
		var base_y := GY - 12
		var wall_y := base_y - 34
		Base._px_stone_base(img, cx, base_y, bw + 2, 12, true)
		# Massive twin blast-furnace brick & iron towers with blazing crowns
		_px_brick_chimney(img, cx - 36, wall_y - 60, 16, 68, true)
		_px_brick_chimney(img, cx + 36, wall_y - 60, 16, 68, true)
		# Reinforced brick & dark iron foundry body
		Base._px_box(img, cx - bw / 2, wall_y, bw, 34, Base.BRICK_MID, Base.INK)
		Base._px_box(img, cx - bw / 2, base_y - 9, bw, 9, Base.IRON_ROOF_DARK, Base.INK)
		for rx in [cx - 46, cx - 28, cx + 24, cx + 42]:
			Base._px_box(img, rx, wall_y, 5, 34, Base.IRON_ROOF_DARK, Base.INK)
			PixelPainter.rect(img, rx + 2, wall_y + 2, 1, 30, Base.GOLD)
		# Grand blazing royal smelter hearth + anvil
		Base._px_hearth(img, cx - 22, base_y - 24, 44, 24, true)
		# Forge side grates (B channel)
		PixelPainter.rect(img, cx - 40, wall_y + 10, 10, 10, Color("3c1d16"))
		PixelPainter.rect(img, cx + 30, wall_y + 10, 10, 10, Color("3c1d16"))
		Base._mark_light_rect(cx - 40, wall_y + 10, 10, 10, Color(0.0, 0.0, 0.78, 1.0))
		Base._mark_light_rect(cx + 30, wall_y + 10, 10, 10, Color(0.0, 0.0, 0.78, 1.0))
		# Heavy bronze-gilded iron foundry roofs + soaring central furnace dome
		Base._px_colored_roof(img, cx, wall_y - 16, bw - 22, bw + 14, 18, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, true, true)
		Base._px_box(img, cx - 24, wall_y - 34, 48, 19, Base.IRON_ROOF_DARK, Base.INK)
		PixelPainter.rect(img, cx - 20, wall_y - 29, 40, 8, Color("3c1d16"))
		Base._mark_light_rect(cx - 20, wall_y - 29, 40, 8, Color(0.0, 0.0, 0.80, 1.0))
		for gx in range(cx - 14, cx + 16, 6):
			PixelPainter.rect(img, gx, wall_y - 29, 2, 8, Base.IRON_ROOF_DARK)
			Base._set_light_rect(gx, wall_y - 29, 2, 8, Color(0.0, 0.0, 0.2, 1.0))
		Base._px_colored_roof(img, cx, wall_y - 46, 26, 56, 14, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, true, true)
		# Golden hammer-and-blade doorway plaque (G channel)
		plaque_pos = Vector2i(cx, wall_y - 4)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 7, Base.IRON_ROOF_DARK, Base.GOLD_HI)

	return _finish_pack(img, level, GY, "forge", plaque_pos)


static func _build_forge_depot(level: int) -> Dictionary:
	const W := 72
	const H := 68
	const GY := 64
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	var bw := 44 + tier * 3
	var base_y := GY - 6
	var wall_y := base_y - 26
	Base._px_stone_base(img, cx, base_y, bw + 4, 6, tier >= 3)
	var wall_col := Base.WOOD_DARK if tier == 0 else (Base.STONE_MID if tier <= 2 else Base.BRICK_MID)
	Base._px_box(img, cx - bw / 2, wall_y, bw, 26, wall_col, Base.INK)
	Base._px_box(img, cx - 10, base_y - 20, 20, 19, Base.DOOR_DARK, Base.INK)
	PixelPainter.rect(img, cx - 1, base_y - 19, 2, 17, Base.IRON_MID)
	PixelPainter.rect(img, cx - 3, base_y - 11, 2, 2, Base.GOLD)
	PixelPainter.rect(img, cx + 1, base_y - 11, 2, 2, Base.GOLD)
	Base._px_colored_roof(img, cx, wall_y - 13, bw - 12, bw + 12, 15, Base.IRON_ROOF_DARK, Base.IRON_ROOF_MID, Base.IRON_ROOF_HI, tier >= 3, true)
	return _finish_pack(img, level, GY)


static func _build_forge_cart(level: int) -> Dictionary:
	const W := 46
	const H := 32
	const GY := 30
	var img := _make_img(W, H)
	var tier := Base.stage_tier(level)
	var bed_col := Base.BRICK_MID if tier >= 3 else Base.WOOD_MID
	Base._px_box(img, 8, GY - 15, 28, 9, bed_col, Base.INK)
	PixelPainter.rect(img, 9, GY - 14, 26, 1, Base.GOLD_HI if tier >= 4 else Base.WOOD_HI)
	Base._px_box(img, 35, GY - 12, 9, 3, Base.WOOD_DARK, Base.INK)
	if tier == 0:
		for pos in [Vector2i(11, GY - 20), Vector2i(18, GY - 20), Vector2i(25, GY - 20), Vector2i(15, GY - 25)]:
			Base._px_box(img, pos.x, pos.y, 7, 6, Base.WOOD_MID, Base.INK)
			PixelPainter.rect(img, pos.x + 1, pos.y + 1, 5, 4, Base.LOG_END)
	elif tier <= 2:
		for ix in [11, 18, 25]:
			Base._px_box(img, ix, GY - 20, 8, 5, Base.IRON_MID, Base.INK)
			PixelPainter.rect(img, ix + 1, GY - 19, 6, 1, Base.IRON_HI)
		Base._px_box(img, 15, GY - 25, 12, 6, Base.IRON_MID, Base.INK)
		PixelPainter.rect(img, 16, GY - 24, 10, 1, Base.IRON_HI)
	else:
		Base._px_box(img, 10, GY - 24, 12, 10, Base.IRON_ROOF_DARK, Base.INK)
		PixelPainter.rect(img, 11, GY - 23, 10, 2, Base.EMBER_HI)
		Base._px_box(img, 23, GY - 23, 11, 9, Base.IRON_MID, Base.INK)
		PixelPainter.rect(img, 24, GY - 22, 9, 2, Base.GOLD_HI)
	for wx in [14, 28]:
		Base._px_box(img, wx - 4, GY - 9, 9, 9, Base.IRON_ROOF_DARK, Base.INK)
		PixelPainter.rect(img, wx - 2, GY - 7, 5, 5, Base.IRON_HI if tier >= 2 else Base.WOOD_HI)
		PixelPainter.rect(img, wx, GY - 5, 1, 1, Base.INK)
	return _finish_pack(img, level, GY)


static func _build_forge_barrels(level: int) -> Dictionary:
	const W := 28
	const H := 24
	const GY := 22
	var img := _make_img(W, H)
	var tier := Base.stage_tier(level)
	# Quenching water tub + iron ingots
	Base._px_box(img, 3, GY - 12, 12, 12, Base.WOOD_DARK, Base.INK)
	PixelPainter.rect(img, 4, GY - 11, 10, 2, Base.WATER_HI)
	PixelPainter.rect(img, 4, GY - 7, 10, 1, Base.IRON_MID)
	Base._px_box(img, 15, GY - 10, 10, 10, Base.IRON_MID, Base.INK)
	PixelPainter.rect(img, 16, GY - 9, 8, 1, Base.GOLD if tier >= 3 else Base.IRON_HI)
	return _finish_pack(img, level, GY)


# ==============================================================================
# 3. 本阵配景 (Camp): ParasolBench companion prop
# ==============================================================================

static func camp_bench_pack(level: int) -> Dictionary:
	return _get_or_build("camp_bench", level, _build_camp_bench)


static func _build_camp_bench(level: int) -> Dictionary:
	const W := 44
	const H := 40
	const GY := 38
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	Base._px_box(img, cx - 16, GY - 9, 32, 5, Base.VERMILION if tier >= 1 else Base.WOOD_MID, Base.INK)
	PixelPainter.rect(img, cx - 15, GY - 8, 30, 1, Base.VERMILION_HI if tier >= 1 else Base.WOOD_HI)
	Base._px_box(img, cx - 13, GY - 4, 3, 4, Base.WOOD_DARK, Base.INK)
	Base._px_box(img, cx + 10, GY - 4, 3, 4, Base.WOOD_DARK, Base.INK)
	Base._px_box(img, cx - 1, GY - 30, 3, 24, Base.WOOD_DARK, Base.INK)
	var canopy_col := Base.THATCH_MID if tier == 0 else (Base.VERMILION if tier < 4 else Base.GOLD)
	var canopy_hi := Base.THATCH_HI if tier == 0 else (Base.VERMILION_HI if tier < 4 else Base.GOLD_HI)
	for row in range(8):
		var rw := 10 + row * 4
		PixelPainter.rect(img, cx - rw / 2 - 1, GY - 34 + row, rw + 2, 1, Base.INK)
		PixelPainter.rect(img, cx - rw / 2, GY - 34 + row, rw, 1, canopy_hi if row % 2 == 0 else canopy_col)
		Base._mark_roof_rect(cx - rw / 2, GY - 34 + row, rw, 1)
	PixelPainter.rect(img, cx - 1, GY - 36, 3, 2, Base.GOLD_HI if tier >= 2 else Base.WOOD_HI)
	return _finish_pack(img, level, GY)


# ==============================================================================
# 4. 功绩阁 (Achievements): Vermilion & Gold Slender Pagoda + Copper-Green Roofs + RED TORII!
# ==============================================================================

static func achievements_pavilion_pack(level: int) -> Dictionary:
	return _get_or_build("achievements_pavilion", level, _build_achievements_pavilion)


static func achievements_board_pack(level: int) -> Dictionary:
	return _get_or_build("achievements_board", level, _build_achievements_board)


static func _px_spire(img: Image, cx: int, tip_y: int, h: int, gilded: bool) -> void:
	# Traditional Sorin pagoda spire (相轮 + 宝珠)
	var col := Base.GOLD if gilded else Base.COPPER_HI
	var hi := Base.GOLD_HI if gilded else Base.PLASTER_HI
	Base._px_box(img, cx - 1, tip_y, 3, h, col, Base.INK)
	PixelPainter.rect(img, cx, tip_y + 1, 1, h - 2, hi)
	for ry in range(tip_y + 3, tip_y + h - 5, 3):
		PixelPainter.rect(img, cx - 3, ry, 7, 1, Base.INK)
		PixelPainter.rect(img, cx - 2, ry, 5, 1, hi)
	Base._px_box(img, cx - 4, tip_y + h - 5, 9, 5, col, Base.INK)
	PixelPainter.rect(img, cx - 3, tip_y + h - 4, 7, 1, hi)


static func _build_achievements_pavilion(level: int) -> Dictionary:
	const W := 142
	const H := 144
	const GY := 138
	var img := _make_img(W, H)
	var tier := Base.stage_tier(level)
	var sub := _tier_sub(level)
	# Put the iconic RED TORII GATE on the left foreground, and the tall VERMILION-GOLD SHRINE PAGODA on center-right!
	var shrine_cx := 84
	var torii_cx := 24
	var plaque_pos := Vector2i(shrine_cx, GY - 34)

	if tier == 0:
		# 朱柱绘马亭 — Vermilion-pillared open shrine booth + iconic Red Torii Gate!
		var bw := 62 + mini(sub, 4) * 2
		var base_y := GY - 6
		var wall_y := base_y - 34
		Base._px_stone_base(img, shrine_cx, base_y, bw + 6, 6, false)
		Base._px_box(img, shrine_cx - 10, base_y, 20, 6, Base.VERMILION, Base.INK)
		Base._px_box(img, shrine_cx - bw / 2 - 2, base_y - 3, bw + 4, 3, Base.VERMILION_HI, Base.INK)
		Base._px_box(img, shrine_cx - bw / 2 + 4, wall_y, bw - 8, 31, Base.PLASTER_MID, Base.INK)
		for px in [shrine_cx - bw / 2 + 2, shrine_cx - 12, shrine_cx + 8, shrine_cx + bw / 2 - 6]:
			Base._px_box(img, px, wall_y, 4, 31, Base.VERMILION, Base.INK)
			PixelPainter.rect(img, px + 1, wall_y + 1, 1, 29, Base.VERMILION_HI)
		Base._px_shoji(img, shrine_cx - 8, wall_y + 8, 16, 20, true)
		# Golden shrine bell & braided rope (铃绪) + doorway plaque
		PixelPainter.rect(img, shrine_cx - 1, wall_y + 5, 3, 4, Base.GOLD_HI)
		PixelPainter.rect(img, shrine_cx, wall_y + 9, 1, 9, Base.VERMILION_HI)
		# Copper-green / cedar-bark shrine roof (桧皮葺 / 青铜瓦)
		Base._px_colored_roof(img, shrine_cx, wall_y - 20, bw - 26, bw + 16, 22, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, false)
		plaque_pos = Vector2i(shrine_cx, wall_y + 1)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 14, 5, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, shrine_cx - bw / 2 + 4, wall_y + 7, true)
		Base._px_lantern(img, shrine_cx + bw / 2 - 4, wall_y + 7, true)
		_px_spire(img, shrine_cx, wall_y - 29, 9, false)
		Base._px_torii(img, torii_cx, GY, 34, 42, false)
	elif tier == 1:
		# 铜顶鸟居社殿 — Vivid vermilion shrine hall with gleaming verdigris copper-green roof & Torii
		var bw := 72 + mini(sub, 5) * 2
		var base_y := GY - 8
		var wall_y := base_y - 36
		Base._px_stone_base(img, shrine_cx, base_y, bw + 6, 8, false)
		Base._px_box(img, shrine_cx - 11, base_y, 22, 8, Base.STONE_MID, Base.INK)
		Base._px_box(img, shrine_cx - bw / 2, wall_y, bw, 36, Base.PLASTER_HI, Base.INK)
		for px in [shrine_cx - bw / 2, shrine_cx - 14, shrine_cx + 10, shrine_cx + bw / 2 - 4]:
			Base._px_box(img, px, wall_y, 4, 36, Base.VERMILION, Base.INK)
			PixelPainter.rect(img, px + 1, wall_y + 1, 1, 34, Base.VERMILION_HI)
		Base._px_box(img, shrine_cx - bw / 2 - 3, base_y - 5, bw + 6, 5, Base.VERMILION, Base.INK)
		Base._px_shoji(img, shrine_cx - 10, wall_y + 8, 20, 22, true)
		Base._px_colored_roof(img, shrine_cx, wall_y - 24, bw - 30, bw + 18, 26, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, sub >= 3)
		plaque_pos = Vector2i(shrine_cx, wall_y + 1)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 6, Base.DOOR_DARK, Base.GOLD_HI)
		_px_spire(img, shrine_cx, wall_y - 36, 12, true)
		Base._px_lantern(img, shrine_cx - bw / 2 + 2, wall_y + 8, true)
		Base._px_lantern(img, shrine_cx + bw / 2 - 2, wall_y + 8, true)
		Base._px_torii(img, torii_cx, GY, 36, 48, sub >= 3)
	elif tier == 2:
		# 金阁绘马双层楼 — Slender 2-tier VERMILION & GOLD pavilion with copper-green sweeping eaves + Torii
		var bw := 78
		var base_y := GY - 9
		var f1_y := base_y - 30
		Base._px_stone_base(img, shrine_cx, base_y, bw + 6, 9, false)
		Base._px_box(img, shrine_cx - 12, base_y, 24, 9, Base.STONE_MID, Base.INK)
		Base._px_box(img, shrine_cx - bw / 2, f1_y, bw, 30, Base.VERMILION, Base.INK)
		Base._px_box(img, shrine_cx - bw / 2 + 5, f1_y + 3, bw - 10, 24, Base.PLASTER_HI, Base.INK)
		for px in [shrine_cx - bw / 2, shrine_cx - 14, shrine_cx + 10, shrine_cx + bw / 2 - 4]:
			Base._px_box(img, px, f1_y, 4, 30, Base.VERMILION, Base.INK)
		Base._px_shoji(img, shrine_cx - 10, f1_y + 7, 20, 20, true)
		Base._px_colored_roof(img, shrine_cx, f1_y - 13, bw - 22, bw + 18, 15, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		plaque_pos = Vector2i(shrine_cx, f1_y + 1)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, shrine_cx - 18, f1_y + 7, true)
		Base._px_lantern(img, shrine_cx + 18, f1_y + 7, true)
		# Warm plaster upper shrine tier with gilded eaves & frieze (restrained, harmonious with village)
		var f2_w := 52
		var f2_y := f1_y - 33
		Base._px_box(img, shrine_cx - f2_w / 2, f2_y, f2_w, 22, Base.PLASTER_HI, Base.INK)
		PixelPainter.rect(img, shrine_cx - f2_w / 2 + 1, f2_y + 1, f2_w - 2, 3, Base.GOLD)
		Base._px_shoji(img, shrine_cx - 12, f2_y + 5, 24, 12, true)
		Base._px_box(img, shrine_cx - f2_w / 2 - 3, f2_y + 18, f2_w + 6, 4, Base.VERMILION, Base.INK)
		Base._px_colored_roof(img, shrine_cx, f2_y - 21, f2_w - 24, f2_w + 22, 23, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		_px_spire(img, shrine_cx, f2_y - 36, 15, true)
		Base._px_torii(img, torii_cx, GY, 38, 52, true)
	elif tier == 3:
		# 朱金三重功绩塔 — Slender 3-tier Vermilion & Gilded-Plaster Pagoda with weathered copper-slate roofs + Grand Torii
		var base_y := GY - 10
		var f1_w := 80
		var f1_y := base_y - 26
		Base._px_stone_base(img, shrine_cx, base_y, f1_w + 4, 10, false)
		Base._px_box(img, shrine_cx - 12, base_y, 24, 10, Base.STONE_MID, Base.INK)
		# Tier 1: Vermilion & white sanctuary
		Base._px_box(img, shrine_cx - f1_w / 2, f1_y, f1_w, 26, Base.VERMILION, Base.INK)
		Base._px_box(img, shrine_cx - f1_w / 2 + 5, f1_y + 3, f1_w - 10, 20, Base.PLASTER_HI, Base.INK)
		Base._px_shoji(img, shrine_cx - 12, f1_y + 5, 24, 18, true)
		Base._px_colored_roof(img, shrine_cx, f1_y - 11, f1_w - 22, f1_w + 18, 13, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		plaque_pos = Vector2i(shrine_cx, f1_y + 1)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, shrine_cx - 19, f1_y + 6, true)
		Base._px_lantern(img, shrine_cx + 19, f1_y + 6, true)
		# Tier 2: Warm gilded-plaster middle floor
		var f2_w := 60
		var f2_y := f1_y - 27
		Base._px_box(img, shrine_cx - f2_w / 2, f2_y, f2_w, 18, Base.PLASTER_HI, Base.INK)
		PixelPainter.rect(img, shrine_cx - f2_w / 2 + 1, f2_y + 1, f2_w - 2, 2, Base.GOLD)
		Base._px_shoji(img, shrine_cx - 14, f2_y + 4, 28, 10, true)
		Base._px_box(img, shrine_cx - f2_w / 2 - 3, f2_y + 14, f2_w + 6, 4, Base.VERMILION, Base.INK)
		Base._px_colored_roof(img, shrine_cx, f2_y - 12, f2_w - 22, f2_w + 20, 14, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		# Tier 3: Slender gilded crown
		var f3_w := 40
		var f3_y := f2_y - 26
		Base._px_box(img, shrine_cx - f3_w / 2, f3_y, f3_w, 16, Base.GOLD, Base.INK)
		PixelPainter.rect(img, shrine_cx - f3_w / 2 + 2, f3_y + 2, f3_w - 4, 10, Base.PLASTER_HI)
		Base._px_shoji(img, shrine_cx - 8, f3_y + 4, 16, 8, true)
		Base._px_box(img, shrine_cx - f3_w / 2 - 3, f3_y + 12, f3_w + 6, 4, Base.VERMILION, Base.INK)
		Base._px_colored_roof(img, shrine_cx, f3_y - 16, f3_w - 22, f3_w + 22, 18, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		_px_spire(img, shrine_cx, f3_y - 34, 18, true)
		Base._px_torii(img, torii_cx, GY, 40, 56, true)
	else:
		# 金阁相轮大社殿 — Dignified 3-Tier Kinkaku Pagoda (white plaster + antique gold trim + weathered copper roofs) & Grand Torii
		var base_y := GY - 11
		var f1_w := 84
		var f1_y := base_y - 25
		Base._px_stone_base(img, shrine_cx, base_y, f1_w + 4, 11, false)
		Base._px_box(img, shrine_cx - 13, base_y, 26, 11, Base.STONE_MID, Base.INK)
		# Tier 1: Lacquered vermilion colonnade + warm plaster hall
		Base._px_box(img, shrine_cx - f1_w / 2, f1_y, f1_w, 25, Base.VERMILION, Base.INK)
		Base._px_box(img, shrine_cx - f1_w / 2 + 5, f1_y + 3, f1_w - 10, 19, Base.PLASTER_HI, Base.INK)
		for px in [shrine_cx - f1_w / 2, shrine_cx - 16, shrine_cx + 12, shrine_cx + f1_w / 2 - 4]:
			Base._px_box(img, px, f1_y, 4, 25, Base.VERMILION, Base.INK)
		Base._px_shoji(img, shrine_cx - 12, f1_y + 5, 24, 17, true)
		Base._px_colored_roof(img, shrine_cx, f1_y - 11, f1_w - 24, f1_w + 18, 13, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		plaque_pos = Vector2i(shrine_cx, f1_y + 1)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 16, 5, Base.DOOR_DARK, Base.GOLD_HI)
		# Tier 2: Antique-gilded sanctuary
		var f2_w := 64
		var f2_y := f1_y - 27
		Base._px_box(img, shrine_cx - f2_w / 2, f2_y, f2_w, 18, Base.GOLD, Base.INK)
		PixelPainter.rect(img, shrine_cx - f2_w / 2 + 2, f2_y + 2, f2_w - 4, 11, Base.PLASTER_HI)
		Base._px_shoji(img, shrine_cx - 16, f2_y + 4, 32, 10, true)
		Base._px_box(img, shrine_cx - f2_w / 2 - 3, f2_y + 14, f2_w + 6, 4, Base.VERMILION, Base.INK)
		PixelPainter.rect(img, shrine_cx - f2_w / 2 - 2, f2_y + 15, f2_w + 4, 1, Base.GOLD_HI)
		Base._px_colored_roof(img, shrine_cx, f2_y - 12, f2_w - 24, f2_w + 22, 14, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		# Tier 3: Antique gold bell crown + tall Sorin spire
		var f3_w := 44
		var f3_y := f2_y - 27
		Base._px_box(img, shrine_cx - f3_w / 2, f3_y, f3_w, 17, Base.GOLD, Base.INK)
		PixelPainter.rect(img, shrine_cx - f3_w / 2 + 1, f3_y + 1, f3_w - 2, 2, Base.GOLD_HI)
		Base._px_shoji(img, shrine_cx - 10, f3_y + 4, 20, 9, true)
		Base._px_box(img, shrine_cx - f3_w / 2 - 3, f3_y + 13, f3_w + 6, 4, Base.VERMILION, Base.INK)
		Base._px_colored_roof(img, shrine_cx, f3_y - 17, f3_w - 22, f3_w + 24, 19, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, true)
		_px_spire(img, shrine_cx, f3_y - 38, 21, true)
		Base._px_lantern(img, shrine_cx - 19, f1_y + 6, true)
		Base._px_lantern(img, shrine_cx + 19, f1_y + 6, true)
		Base._px_torii(img, torii_cx, GY, 42, 60, true)

	return _finish_pack(img, level, GY, "achievements", plaque_pos)


static func _build_achievements_board(level: int) -> Dictionary:
	const W := 42
	const H := 40
	const GY := 38
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	Base._px_box(img, 5, GY - 28, 4, 28, Base.VERMILION, Base.INK)
	Base._px_box(img, W - 9, GY - 28, 4, 28, Base.VERMILION, Base.INK)
	Base._px_box(img, 8, GY - 26, W - 16, 19, Base.WOOD_DEEP, Base.INK)
	var cols := mini(5, 2 + tier)
	var rows := 2 if tier >= 1 else 1
	for r in range(rows):
		for c in range(cols):
			var ex := 10 + c * 5
			var ey := GY - 24 + r * 8
			if ex + 4 <= W - 9:
				var ema_col := Base.GOLD_HI if (tier >= 2 or (r + c) % 2 == 0) else Base.SHOJI_WARM
				Base._px_box(img, ex, ey, 4, 6, ema_col, Base.INK)
				PixelPainter.rect(img, ex + 1, ey + 1, 2, 1, Base.VERMILION)
	Base._px_colored_roof(img, cx, GY - 34, 22, 36, 9, Base.COPPER_DARK, Base.COPPER_MID, Base.COPPER_HI, tier >= 3)
	return _finish_pack(img, level, GY)


# ==============================================================================
# 5. 道场 (Pvp): Open-Air Sand-Ring Martial Arena, Giant Taiko War Drum,
#    Crimson Battle Pennants & Slender Drum Watchtower! (NOT another closed house!)
# ==============================================================================

static func pvp_gate_pack(level: int) -> Dictionary:
	return _get_or_build("pvp_gate", level, _build_pvp_gate)


static func pvp_tower_pack(level: int) -> Dictionary:
	return _get_or_build("pvp_tower", level, _build_pvp_tower)


static func pvp_weapons_pack(level: int) -> Dictionary:
	return _get_or_build("pvp_weapons", level, _build_pvp_weapons)


static func pvp_barrels_pack(level: int) -> Dictionary:
	return _get_or_build("pvp_barrels", level, _build_pvp_barrels)


static func _px_arena_ring(img: Image, cx: int, ground_y: int, w: int, h: int, stone: bool, gilded := false) -> void:
	# Raised open-air martial sparring platform (演武擂台 / 土俵)
	if stone:
		Base._px_stone_base(img, cx, ground_y - h, w, h, false)
	else:
		Base._px_box(img, cx - w / 2, ground_y - h, w, h, Base.WOOD_MID, Base.INK)
		PixelPainter.rect(img, cx - w / 2 + 1, ground_y - h + 1, w - 2, 2, Base.WOOD_HI)
	# Golden sand fighting floor on top of the ring
	Base._px_box(img, cx - w / 2 + 2, ground_y - h - 4, w - 4, 5, Base.SAND_MID, Base.INK)
	PixelPainter.rect(img, cx - w / 2 + 4, ground_y - h - 3, w - 8, 2, Base.SAND_HI)
	# Arena corner posts & crimson rope / railing
	var post_col := Base.VERMILION if gilded or stone else Base.WOOD_DARK
	for px in [cx - w / 2 + 1, cx + w / 2 - 5]:
		Base._px_box(img, px, ground_y - h - 18, 4, 15, post_col, Base.INK)
		if gilded:
			PixelPainter.rect(img, px, ground_y - h - 20, 4, 2, Base.GOLD_HI)
	# Rope / wooden bar connecting back of ring
	PixelPainter.rect(img, cx - w / 2 + 5, ground_y - h - 13, w - 10, 2, Base.VERMILION_HI if stone else Base.WOOD_HI)


static func _px_crossed_blades(img: Image, cx: int, cy: int, gilded: bool) -> void:
	var blade := Base.GOLD_HI if gilded else Base.IRON_HI
	for i in range(-6, 7):
		PixelPainter.rect(img, cx + i, cy + i / 2, 2, 2, Base.INK)
		PixelPainter.rect(img, cx + i, cy - i / 2, 2, 2, Base.INK)
	for i in range(-5, 6):
		img.set_pixel(cx + i, cy + i / 2, blade)
		img.set_pixel(cx + i, cy - i / 2, blade)
	Base._px_box(img, cx - 2, cy - 2, 5, 5, Base.VERMILION, Base.INK)
	PixelPainter.rect(img, cx - 1, cy - 1, 3, 3, Base.GOLD_HI)


static func _build_pvp_gate(level: int) -> Dictionary:
	const W := 130
	const H := 102
	const GY := 96
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)
	var sub := _tier_sub(level)
	var plaque_pos := Vector2i(cx, GY - 34)

	if tier == 0:
		# 木栅演武场 — Open log palisade arena ring, sand fighting platform, wooden archway & crimson banner
		var pw := 106
		var left_x := cx - pw / 2
		# Rear log palisade fence
		for lx in range(left_x, left_x + pw - 4, 6):
			var h_var := 22 + ((lx / 6) % 2) * 3
			Base._px_box(img, lx, GY - h_var - 6, 6, h_var, Base.WOOD_MID, Base.INK)
			PixelPainter.rect(img, lx + 2, GY - h_var - 8, 2, 2, Base.LOG_END)
		# Open wooden frame archway framing the sparring pit
		Base._px_box(img, cx - 32, GY - 54, 6, 48, Base.WOOD_DARK, Base.INK)
		Base._px_box(img, cx + 26, GY - 54, 6, 48, Base.WOOD_DARK, Base.INK)
		Base._px_box(img, cx - 38, GY - 54, 76, 6, Base.WOOD_MID, Base.INK)
		Base._mark_roof_rect(cx - 37, GY - 54, 74, 4)
		plaque_pos = Vector2i(cx, GY - 53)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, Base.WOOD_DEEP, Base.GOLD_HI)
		Base._px_lantern(img, cx - 32, GY - 48, true)
		Base._px_lantern(img, cx + 31, GY - 48, true)
		# Raised open sand sparring stage in front!
		_px_arena_ring(img, cx, GY, 84, 8, false, false)
		# Tall fluttering crimson clan banners flanking the arena
		Base._px_banner(img, cx - 48, GY, 48, Base.VERMILION, Base.PLASTER_HI, false)
		if sub >= 2:
			Base._px_banner(img, cx + 46, GY, 48, Base.VERMILION, Base.PLASTER_HI, true)
	elif tier == 1:
		# 太鼓木台斗场 — Open wooden arena stage + giant mounted Taiko War Drum + crimson-framed gantry
		var pw := 110
		# Rear spectator wooden fence wall
		Base._px_box(img, cx - pw / 2, GY - 30, pw, 22, Base.WOOD_MID, Base.INK)
		Base._px_box(img, cx - pw / 2 - 2, GY - 33, pw + 4, 4, Base.VERMILION, Base.INK)
		# Tall vermilion arena gantry arch (演武牌坊)
		Base._px_box(img, cx - 34, GY - 60, 6, 52, Base.VERMILION, Base.INK)
		Base._px_box(img, cx + 28, GY - 60, 6, 52, Base.VERMILION, Base.INK)
		Base._px_box(img, cx - 40, GY - 60, 80, 7, Base.WOOD_DEEP, Base.INK)
		Base._px_colored_roof(img, cx, GY - 71, 56, 86, 12, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, false)
		plaque_pos = Vector2i(cx, GY - 59)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, cx - 35, GY - 52, true)
		Base._px_lantern(img, cx + 34, GY - 52, true)
		# Giant mounted Taiko war drum on left side of ring
		Base._px_taiko(img, cx - 42, GY - 8, 8)
		# Open raised sparring stage in center!
		_px_arena_ring(img, cx + 4, GY, 78, 9, false, false)
		Base._px_banner(img, cx - 52, GY, 58, Base.VERMILION, Base.GOLD, false)
		Base._px_banner(img, cx + 50, GY, 58, Base.VERMILION, Base.GOLD, true)
	elif tier == 2:
		# 朱幡演武大擂台 — Grand open martial arena with warm cedar-slate canopy arch, big Taiko & 4 battle banners
		var pw := 114
		# Stepped wooden spectator bleachers behind the ring
		Base._px_box(img, cx - pw / 2, GY - 36, pw, 26, Base.WOOD_DARK, Base.INK)
		for sy in [GY - 31, GY - 24, GY - 17]:
			PixelPainter.rect(img, cx - pw / 2 + 2, sy, pw - 4, 2, Base.WOOD_HI)
		Base._px_box(img, cx - pw / 2 - 2, GY - 39, pw + 4, 4, Base.VERMILION, Base.INK)
		# Grand sweeping open arena archway (NO closed front wall — keeps arena visibly open!)
		Base._px_box(img, cx - 36, GY - 64, 7, 54, Base.VERMILION, Base.INK)
		Base._px_box(img, cx + 29, GY - 64, 7, 54, Base.VERMILION, Base.INK)
		Base._px_colored_roof(img, cx, GY - 78, 56, 92, 15, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		plaque_pos = Vector2i(cx, GY - 63)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 18, 6, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, cx - 37, GY - 56, true)
		Base._px_lantern(img, cx + 36, GY - 56, true)
		# Giant Taiko war drum + raised stone-trimmed sparring ring
		Base._px_taiko(img, cx - 44, GY - 9, 9)
		_px_arena_ring(img, cx + 4, GY, 80, 10, true, false)
		# Tall forest of crimson banners
		Base._px_banner(img, cx - 54, GY, 66, Base.VERMILION, Base.GOLD_HI, false)
		Base._px_banner(img, cx + 52, GY, 66, Base.VERMILION, Base.GOLD_HI, true)
	elif tier == 3:
		# 石垣武斗道场 — Stone-walled open colosseum amphitheater with curved cedar-slate arch & huge Taiko drum
		var pw := 118
		# Curved stone colosseum backdrop wall with spectator rail
		Base._px_stone_base(img, cx, GY - 40, pw, 30, false)
		Base._px_box(img, cx - pw / 2 - 2, GY - 44, pw + 4, 5, Base.VERMILION, Base.INK)
		PixelPainter.rect(img, cx - pw / 2 - 1, GY - 43, pw + 2, 1, Base.GOLD)
		# Open colosseum arches in rear wall
		for ax in [cx - 38, cx - 12, cx + 14, cx + 38]:
			Base._px_box(img, ax - 6, GY - 34, 12, 16, Base.DOOR_DARK, Base.INK)
		# Monumental crimson-pillared & gilded-tile open victory arch over the sparring stage
		Base._px_box(img, cx - 38, GY - 68, 7, 56, Base.VERMILION, Base.INK)
		Base._px_box(img, cx + 31, GY - 68, 7, 56, Base.VERMILION, Base.INK)
		Base._px_colored_roof(img, cx, GY - 83, 58, 96, 16, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		plaque_pos = Vector2i(cx, GY - 66)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 20, 6, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, cx - 39, GY - 60, true)
		Base._px_lantern(img, cx + 38, GY - 60, true)
		# Giant Taiko drum + raised gilded stone fighting stage
		Base._px_taiko(img, cx - 46, GY - 10, 10)
		_px_arena_ring(img, cx + 4, GY, 84, 11, true, true)
		Base._px_banner(img, cx - 56, GY, 72, Base.VERMILION, Base.GOLD_HI, false)
		Base._px_banner(img, cx + 54, GY, 72, Base.VERMILION, Base.GOLD_HI, true)
	else:
		# 御前金幡大斗场 — Imperial Tournament Colosseum with gleaming crimson-gold arch, elevated royal stage & pennant forest
		var pw := 122
		Base._px_stone_base(img, cx, GY - 42, pw, 30, false)
		Base._px_box(img, cx - pw / 2 - 2, GY - 46, pw + 4, 5, Base.VERMILION, Base.INK)
		PixelPainter.rect(img, cx - pw / 2 - 1, GY - 45, pw + 2, 2, Base.GOLD_HI)
		# Warm illuminated royal spectator loges
		for ax in [cx - 42, cx - 18, cx + 6, cx + 30]:
			Base._px_shoji(img, ax, GY - 36, 12, 14, true)
		# Towering crimson-lacquer & gold tournament canopy arch
		Base._px_box(img, cx - 40, GY - 72, 8, 58, Base.VERMILION, Base.INK)
		PixelPainter.rect(img, cx - 37, GY - 70, 2, 54, Base.GOLD_HI)
		Base._px_box(img, cx + 32, GY - 72, 8, 58, Base.VERMILION, Base.INK)
		PixelPainter.rect(img, cx + 35, GY - 70, 2, 54, Base.GOLD_HI)
		Base._px_colored_roof(img, cx, GY - 88, 60, 102, 17, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		plaque_pos = Vector2i(cx, GY - 70)
		Base._px_doorway_plaque(img, plaque_pos.x, plaque_pos.y, 20, 6, Base.DOOR_DARK, Base.GOLD_HI)
		Base._px_lantern(img, cx - 41, GY - 63, true)
		Base._px_lantern(img, cx + 40, GY - 63, true)
		# Giant imperial Taiko war drum + elevated royal sand tournament ring
		Base._px_taiko(img, cx - 48, GY - 11, 10)
		_px_arena_ring(img, cx + 4, GY, 86, 12, true, true)
		# Four soaring battle standards
		Base._px_banner(img, cx - 58, GY, 78, Base.VERMILION, Base.GOLD_HI, false)
		Base._px_banner(img, cx + 56, GY, 78, Base.VERMILION, Base.GOLD_HI, true)
		Base._px_banner(img, cx - 42, GY - 46, 26, Base.GOLD, Base.VERMILION, false)
		Base._px_banner(img, cx + 40, GY - 46, 26, Base.GOLD, Base.VERMILION, true)

	return _finish_pack(img, level, GY, "pvp", plaque_pos)


static func _build_pvp_tower(level: int) -> Dictionary:
	const W := 56
	const H := 112
	const GY := 106
	var img := _make_img(W, H)
	var cx := W / 2
	var tier := Base.stage_tier(level)

	if tier == 0:
		# Stilted timber referee/lookout scaffold
		Base._px_box(img, cx - 12, GY - 54, 4, 54, Base.WOOD_DARK, Base.INK)
		Base._px_box(img, cx + 8, GY - 54, 4, 54, Base.WOOD_DARK, Base.INK)
		for ly in range(GY - 48, GY - 4, 8):
			PixelPainter.rect(img, cx - 9, ly, 18, 2, Base.WOOD_MID)
		Base._px_box(img, cx - 16, GY - 60, 32, 6, Base.WOOD_MID, Base.INK)
		Base._px_box(img, cx - 15, GY - 76, 30, 16, Base.WOOD_DEEP, Base.INK)
		Base._px_shoji(img, cx - 8, GY - 73, 16, 10, true)
		Base._px_roof(img, cx, GY - 90, 18, 38, 15, true, false)
	elif tier == 1:
		# Cedar-slate wooden drum lookout tower with restrained vermilion trim
		Base._px_stone_base(img, cx, GY - 10, 28, 10, false)
		Base._px_box(img, cx - 12, GY - 56, 24, 46, Base.WOOD_MID, Base.INK)
		Base._px_box(img, cx - 15, GY - 76, 30, 22, Base.WOOD_DARK, Base.INK)
		PixelPainter.rect(img, cx - 14, GY - 57, 28, 2, Base.VERMILION)
		Base._px_shoji(img, cx - 9, GY - 72, 18, 11, true)
		Base._px_colored_roof(img, cx, GY - 92, 18, 42, 17, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, false)
		Base._px_lantern(img, cx - 15, GY - 52, true)
	elif tier == 2:
		# Open timber-and-vermilion Taiko war-drum tower (太鼓望楼)
		Base._px_stone_base(img, cx, GY - 16, 30, 16, true)
		Base._px_box(img, cx - 13, GY - 54, 26, 38, Base.WOOD_DARK, Base.INK)
		Base._px_box(img, cx - 15, GY - 58, 30, 5, Base.VERMILION, Base.INK)
		Base._px_box(img, cx - 14, GY - 78, 28, 20, Base.PLASTER_MID, Base.INK)
		Base._px_shoji(img, cx - 10, GY - 74, 20, 10, true)
		Base._px_colored_roof(img, cx, GY - 95, 18, 42, 18, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		Base._px_lantern(img, cx - 14, GY - 54, true)
	elif tier == 3:
		# Stone-based warm-timber & vermilion arena signal tower
		Base._px_stone_base(img, cx, GY - 22, 30, 22, true)
		Base._px_box(img, cx - 14, GY - 56, 28, 34, Base.WOOD_MID, Base.INK)
		Base._px_shoji(img, cx - 8, GY - 48, 16, 10, true)
		Base._px_colored_roof(img, cx, GY - 65, 24, 42, 10, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, false)
		Base._px_box(img, cx - 14, GY - 84, 28, 20, Base.PLASTER_HI, Base.INK)
		PixelPainter.rect(img, cx - 13, GY - 67, 26, 3, Base.VERMILION)
		Base._px_shoji(img, cx - 10, GY - 80, 20, 10, true)
		Base._px_colored_roof(img, cx, GY - 100, 18, 44, 17, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		Base._px_lantern(img, cx - 15, GY - 60, true)
	else:
		# Imperial cedar-slate & vermilion-gold tournament bell & drum turret
		Base._px_stone_base(img, cx, GY - 24, 30, 24, true)
		Base._px_box(img, cx - 15, GY - 56, 30, 32, Base.PLASTER_MID, Base.INK)
		PixelPainter.rect(img, cx - 14, GY - 54, 28, 3, Base.VERMILION)
		Base._px_shoji(img, cx - 10, GY - 49, 20, 11, true)
		Base._px_colored_roof(img, cx, GY - 65, 24, 44, 10, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		Base._px_box(img, cx - 14, GY - 85, 28, 21, Base.PLASTER_HI, Base.INK)
		PixelPainter.rect(img, cx - 13, GY - 68, 26, 3, Base.VERMILION)
		PixelPainter.rect(img, cx - 13, GY - 66, 26, 1, Base.GOLD_HI)
		Base._px_shoji(img, cx - 10, GY - 81, 20, 10, true)
		Base._px_colored_roof(img, cx, GY - 101, 20, 46, 18, Base.ARENA_ROOF_DARK, Base.ARENA_ROOF_MID, Base.ARENA_ROOF_HI, true)
		Base._px_lantern(img, cx - 16, GY - 60, true)
		Base._px_lantern(img, cx + 16, GY - 60, true)

	return _finish_pack(img, level, GY)


static func _build_pvp_weapons(level: int) -> Dictionary:
	const W := 30
	const H := 32
	const GY := 30
	var img := _make_img(W, H)
	var tier := Base.stage_tier(level)
	Base._px_box(img, 4, GY - 14, 3, 14, Base.VERMILION if tier >= 1 else Base.WOOD_DARK, Base.INK)
	Base._px_box(img, W - 7, GY - 14, 3, 14, Base.VERMILION if tier >= 1 else Base.WOOD_DARK, Base.INK)
	Base._px_box(img, 3, GY - 11, W - 6, 3, Base.GOLD if tier >= 3 else Base.WOOD_MID, Base.INK)
	var tip_col := Base.GOLD_HI if tier >= 3 else Base.IRON_HI
	for sx in [9, 14, 19]:
		PixelPainter.rect(img, sx, GY - 24, 2, 23, Base.WOOD_MID)
		Base._px_box(img, sx - 1, GY - 28, 4, 6, tip_col, Base.INK)
		if tier >= 1:
			PixelPainter.rect(img, sx - 2, GY - 22, 2, 3, Base.VERMILION)
	return _finish_pack(img, level, GY)


static func _build_pvp_barrels(level: int) -> Dictionary:
	const W := 24
	const H := 24
	const GY := 22
	var img := _make_img(W, H)
	var tier := Base.stage_tier(level)
	Base._px_box(img, 3, GY - 13, 11, 13, Base.VERMILION, Base.INK)
	PixelPainter.rect(img, 4, GY - 10, 9, 1, Base.GOLD if tier >= 2 else Base.IRON_MID)
	PixelPainter.rect(img, 4, GY - 5, 9, 1, Base.GOLD if tier >= 2 else Base.IRON_MID)
	Base._px_box(img, 12, GY - 10, 9, 10, Base.WOOD_DARK, Base.INK)
	PixelPainter.rect(img, 13, GY - 7, 7, 1, Base.IRON_MID)
	return _finish_pack(img, level, GY)


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
