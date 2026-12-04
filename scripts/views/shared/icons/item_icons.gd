class_name ItemIcons
extends RefCounted
## 全站 32×32 和风像素物品图标解析器（TEXTURE_FILTER_NEAREST）。
## 统一走 assets/icons/_generated/index.gd（46 枚常规物品 + 4 枚远征补给 + 180 枚远征战利品 + 55 枚程序绘制小物/节日物品/同心结 + 36 枚挚友信物）。

const Index = preload("res://assets/icons/_generated/index.gd")
const FishIcons = preload("res://scripts/views/shared/icons/fish_icons.gd")
const KeepsakeIcons = Index.PROVIDERS.keepsakes
const ItemProvider = Index.PROVIDERS.items
const ATLAS_TEX: Texture2D = Index.ITEM_ATLAS
const TILE := Index.ITEM_TILE
const SLOTS := Index.ITEM_SLOTS

static var _aliases := {}



static func id_for(value: String) -> String:
	var key := str(_aliases.get(value, value))
	if key.contains("/"):
		return key
	return ("keepsakes/" if key.begins_with("ks_") else "items/") + key

static func has_icon(icon_id: String) -> bool:
	var id := id_for(icon_id)
	if id.begins_with("items/fish_") and FishIcons.has_fish(id.trim_prefix("items/fish_")):
		return true
	return Index.REGIONS.has(id) or Index.QUALIFIED_SYMBOLS.has(id) or Index.PROVIDER_IDS.has(id) or Index.PACK_PATHS.has(id)

static func texture(icon_id: String) -> Texture2D:
	var id := id_for(icon_id)
	if id.begins_with("items/fish_"):
		var ftex := FishIcons.texture(id.trim_prefix("items/fish_"))
		if ftex != null:
			return ftex
	if id.begins_with("keepsakes/"):
		return KeepsakeIcons.texture(id.trim_prefix("keepsakes/"))
	if Index.PROVIDER_IDS.get(id, "") == "items":
		var ptex: Texture2D = ItemProvider.texture(id.trim_prefix("items/"))
		if ptex != null:
			return ptex
	if Index.QUALIFIED_SYMBOLS.has(id):
		return load(Index.SYMBOL_PATHS[Index.QUALIFIED_SYMBOLS[id]])
	if Index.PACK_PATHS.has(id): return load(Index.PACK_PATHS[id])
	return Index.REGIONS.get(id, Index.REGIONS["items/coin"])

static func rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon": return Color("466b43")
		"rare": return Color("486d8f")
		"epic": return Color("a8422b")
		"legendary": return Color("c98b1e")
		_: return Color("7d6b56")


static func rarity_label(rarity: String) -> String:
	match rarity:
		"uncommon": return GameText.interface("item_icons.rarity_label")
		"rare": return GameText.interface("item_icons.rarity_label_2")
		"epic": return GameText.interface("item_icons.rarity_label_3")
		"legendary": return GameText.interface("item_icons.rarity_label_legendary")
		_: return GameText.interface("item_icons.rarity_label_4")


static func _static_init() -> void:
	for item: Dictionary in preload("res://data/bag_shop.json").data.items:
		if item.has("icon_id"):
			_aliases[item.id] = item.icon_id
