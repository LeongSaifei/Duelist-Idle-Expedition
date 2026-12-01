class_name GameCatalogView
extends RefCounted
## Read-only contract facade for view scripts that need static catalog metadata
## (job caps, character titles/groups, neighbor static profiles, occasion art IDs, stage summaries)
## without importing mutable model modules directly.

const _GameData = preload("res://scripts/models/game_data.gd")
const _CharacterNames = preload("res://scripts/models/character_names.gd")
const _CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const _CampHub = preload("res://scripts/models/camp_hub.gd")
const _Expedition = preload("res://scripts/models/expedition.gd")
const _Occasions = preload("res://scripts/models/occasion_catalog.gd")
const _GameplayCatalog = preload("res://scripts/models/gameplay_catalog.gd")
const _ExpeditionDrops = preload("res://scripts/models/expedition_drops.gd")
const _BagShop = preload("res://scripts/models/bag_shop.gd")

const CHARACTER_CATEGORIES := _CharacterNames.CATEGORIES


static func job_cap(camp_level: int) -> int:
	return _GameData.job_cap(camp_level)


static func character_title(character_id: String) -> String:
	return _CharacterNames.title(character_id)


static func character_group_id(character_id: String) -> String:
	return _CharacterNames.group_id(character_id)


static func character_group_label(group_key: String) -> String:
	return _CharacterNames.group_label(group_key)


static func character_group_title(character_id: String) -> String:
	return _CharacterNames.group_title(character_id)


static func character_profiles() -> Dictionary:
	return _CharacterNames.profiles()


static func neighbor_profile(npc_id: String) -> Dictionary:
	return _CampNpcs.npc_of(npc_id)


static func neighbor_record(npc_id: String) -> Dictionary:
	return _GameplayCatalog.neighbor(npc_id)


static func neighbor_ids() -> Array[String]:
	return _CampNpcs.all_ids()


static func role_to_npc_id(role_name: String) -> String:
	return _CampNpcs.role_to_npc_id(role_name)


static func occasion_art_id(occasion_id: String) -> String:
	return _Occasions.art_id(occasion_id)


static func freeze(value: Variant) -> void:
	_GameplayCatalog.freeze(value)


static func total_expedition_stages() -> int:
	return _Expedition.total_stages()


static func residence_next_floor_camp(camp_level: int) -> int:
	return _GameData.residence_next_floor_camp(camp_level)


static func residence_unlocked_floors(camp_level: int) -> int:
	return _GameData.residence_unlocked_floors(camp_level)


static func neighbor_unlock_tiers() -> Array:
	return _CampNpcs.UNLOCK_TIERS


static func neighbor_tier_unlocked_count(camp_level: int) -> int:
	return _CampNpcs.tier_unlocked_npcs(camp_level).size()


static func camp_decree_default() -> String:
	return _CampHub.DEFAULT_DECREE


static func camp_decree_short(decree_id: String) -> String:
	return _CampHub.decree_short(decree_id)


static func camp_decree_specs(active_id: String) -> Array:
	return _CampHub.decree_specs(active_id)


static func expedition_drop_sources(item_id: String) -> Array:
	return _ExpeditionDrops.sources_for_item(item_id)


static func expedition_monster_drops(visual: String) -> Array:
	return _ExpeditionDrops.drops_for_monster(visual)


static func bag_item_def(item_id: String) -> Dictionary:
	return _BagShop.item_def(item_id)


static func max_charm_wins() -> int:
	return _BagShop.MAX_CHARM_WINS


static func region_name(region_index: int) -> String:
	if region_index < 0 or region_index >= _GameData.REGIONS.size():
		return ""
	return String(_GameData.REGIONS[region_index].name)
