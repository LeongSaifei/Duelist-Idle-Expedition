class_name ItemIcons
extends RefCounted
## 全站 32×32 和风像素物品图标图集缓存（TEXTURE_FILTER_NEAREST）。
## 覆盖 8 种资材、10 款消耗补给、4 款常备礼盒、4 款战备药油、6 款实体刀铭、6 款常备珍玩与 8 款四时风物（共 46 枚）。

const ATLAS_TEX: Texture2D = preload("res://assets/ui/samurai/items/item_icons_atlas.png")
const KeepsakeIcons = preload("res://scripts/views/camp/camp_npc_keepsake_icons.gd")
const TILE := 32

const SLOTS := {
	# Row 0: Resources (8)
	"coin": Vector2i(0, 0),
	"wood": Vector2i(1, 0),
	"iron": Vector2i(2, 0),
	"hide": Vector2i(3, 0),
	"dust": Vector2i(4, 0),
	"ash": Vector2i(5, 0),
	"amber": Vector2i(6, 0),
	"metal": Vector2i(7, 0),
	# Row 1: Supplies (8)
	"timber_bundle": Vector2i(0, 1),
	"sandglass": Vector2i(1, 1),
	"fortune_omamori": Vector2i(2, 1),
	"artisan_crate": Vector2i(3, 1),
	"reroll_talisman": Vector2i(4, 1),
	"swift_edict": Vector2i(5, 1),
	"temper_sand": Vector2i(6, 1),
	"weather_incense": Vector2i(7, 1),
	# Row 2: Gifts (4) + Oils (4)
	"uji_tea_box": Vector2i(0, 2),
	"wagashi_box": Vector2i(1, 2),
	"whetstone_gift": Vector2i(2, 2),
	"carved_inu": Vector2i(3, 2),
	"oil_whetstone": Vector2i(4, 2),
	"oil_ironwax": Vector2i(5, 2),
	"oil_windbalm": Vector2i(6, 2),
	"oil_vermilion": Vector2i(7, 2),
	# Row 3: Inscriptions (6)
	"ins_ironwall": Vector2i(0, 3),
	"ins_gale": Vector2i(1, 3),
	"ins_farshot": Vector2i(2, 3),
	"ins_ember": Vector2i(3, 3),
	"ins_breaker": Vector2i(4, 3),
	"ins_ward": Vector2i(5, 3),
	"ins_poise": Vector2i(4, 3),
	"ins_vow": Vector2i(5, 3),
	"recruit_invite": Vector2i(6, 3),
	"war_drum_order": Vector2i(7, 3),
	# Row 4: Curios (6)
	"celadon_censer": Vector2i(0, 4),
	"makie_inro": Vector2i(1, 4),
	"brocade_tea_jar": Vector2i(2, 4),
	"amber_netsuke": Vector2i(3, 4),
	"ancient_mirror": Vector2i(4, 4),
	"gold_leaf_fan": Vector2i(5, 4),
	# Row 5: Seasonal Keepsakes & Specialties (8: Spring/Summer/Autumn/Winter × 2)
	"sakura_mochi": Vector2i(0, 5),
	"sakura_branch_fan": Vector2i(1, 5),
	"furin_chime": Vector2i(2, 5),
	"firefly_lantern": Vector2i(3, 5),
	"osmanthus_sake": Vector2i(4, 5),
	"maple_comb": Vector2i(5, 5),
	"yuzu_brazier_pack": Vector2i(6, 5),
	"snow_crystal_jade": Vector2i(7, 5),
}

static var _cache := {}
static var _aliases := {}



static func has_icon(icon_id: String) -> bool:
	if icon_id.begins_with("ks_"):
		return KeepsakeIcons.has_icon(icon_id)
	return SLOTS.has(_aliases.get(icon_id, icon_id))


static func texture(icon_id: String) -> Texture2D:
	if icon_id.begins_with("ks_"):
		return KeepsakeIcons.texture(icon_id)
	var key := String(_aliases.get(icon_id, icon_id))
	if not SLOTS.has(key):
		key = "coin"
	if _cache.has(key):
		return _cache[key]
	var cell: Vector2i = SLOTS[key]
	var tex := AtlasTexture.new()
	tex.atlas = ATLAS_TEX
	tex.region = Rect2(cell.x * TILE, cell.y * TILE, TILE, TILE)
	tex.filter_clip = true
	_cache[key] = tex
	return tex


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon": return Color("466b43")
		"rare": return Color("486d8f")
		"epic": return Color("a8422b")
		_: return Color("7d6b56")


static func rarity_label(rarity: String) -> String:
	match rarity:
		"uncommon": return GameText.interface("item_icons.rarity_label")
		"rare": return GameText.interface("item_icons.rarity_label_2")
		"epic": return GameText.interface("item_icons.rarity_label_3")
		_: return GameText.interface("item_icons.rarity_label_4")


static func _static_init() -> void:
	for item: Dictionary in preload("res://data/bag_shop.json").data.items:
		if item.has("icon_id"):
			_aliases[item.id] = item.icon_id
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
