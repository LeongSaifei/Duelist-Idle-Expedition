class_name ItemIcons
extends RefCounted
## 全站 32×32 和风像素物品图标图集缓存（TEXTURE_FILTER_NEAREST）。
## 覆盖 8 种资材、10 款消耗补给、4 款常备礼盒、4 款战备药油、6 款实体刀铭、6 款常备珍玩与 8 款四时风物（共 46 枚）。

const Index = preload("res://assets/icons/_generated/index.gd")
const KeepsakeIcons = Index.PROVIDERS.keepsakes
const ATLAS_TEX: Texture2D = Index.ITEM_ATLAS
const TILE := Index.ITEM_TILE
const SLOTS := Index.ITEM_SLOTS

static var _aliases := {}



static func has_icon(icon_id: String) -> bool:
	if icon_id.begins_with("ks_"):
		return KeepsakeIcons.has_icon(icon_id)
	var id := "items/" + str(_aliases.get(icon_id, icon_id)).trim_prefix("items/")
	return Index.REGIONS.has(id) or Index.QUALIFIED_SYMBOLS.has(id) or Index.PACK_TEXTURES.has(id)


static func texture(icon_id: String) -> Texture2D:
	if icon_id.begins_with("ks_"):
		return KeepsakeIcons.texture(icon_id)
	var id := "items/" + str(_aliases.get(icon_id, icon_id)).trim_prefix("items/")
	if Index.QUALIFIED_SYMBOLS.has(id):
		return Index.SYMBOLS[Index.QUALIFIED_SYMBOLS[id]]
	return Index.PACK_TEXTURES.get(id, Index.REGIONS.get(id, Index.REGIONS["items/coin"]))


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
