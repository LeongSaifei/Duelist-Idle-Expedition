class_name GameCatalogView
extends RefCounted
## Read-only contract facade for view scripts that need static catalog metadata
## (job caps, character titles, neighbor static profiles, stage summaries) without
## importing mutable model modules directly.

const _GameData = preload("res://scripts/models/game_data.gd")
const _CharacterNames = preload("res://scripts/models/character_names.gd")
const _CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const _Expedition = preload("res://scripts/models/expedition.gd")


static func job_cap(camp_level: int) -> int:
	return _GameData.job_cap(camp_level)


static func character_title(character_id: String) -> String:
	return _CharacterNames.title(character_id)


static func character_group_label(group_key: String) -> String:
	return _CharacterNames.group_label(group_key)


static func neighbor_profile(npc_id: String) -> Dictionary:
	return _CampNpcs.npc_of(npc_id)


static func neighbor_ids() -> Array[String]:
	return _CampNpcs.all_ids()


static func role_to_npc_id(role_name: String) -> String:
	return _CampNpcs.role_to_npc_id(role_name)


static func total_expedition_stages() -> int:
	return _Expedition.total_stages()
