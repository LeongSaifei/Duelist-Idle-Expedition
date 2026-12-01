class_name CampNpcCatalogView
extends RefCounted
## Read-only contract facade for view scripts needing neighbor/NPC catalog metadata,
## schedules, bond titles, story helpers, and gift/action previews without importing
## mutable model modules (scripts/models/neighbors/camp_npcs.gd or camp_npc_stories.gd) directly.

const _CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const _CampNpcStories = preload("res://scripts/models/neighbors/camp_npc_stories.gd")

static var NPCS: Array = _CampNpcs.NPCS
const UNLOCK_TIERS := _CampNpcs.UNLOCK_TIERS
const TEA_SPIRIT_MAX: int = _CampNpcs.TEA_SPIRIT_MAX
const TEA_PARTY_BOND: int = _CampNpcs.TEA_PARTY_BOND
const TEA_PARTY_SPIRIT_COST: int = _CampNpcs.TEA_PARTY_SPIRIT_COST
const TEA_PARTY_WOOD_COST: int = _CampNpcs.TEA_PARTY_WOOD_COST
const RUMOR_DAILY_CAP: int = _CampNpcs.RUMOR_DAILY_CAP
const DILEMMA_DAILY_CAP: int = _CampNpcs.DILEMMA_DAILY_CAP
const CHARM_BOND_LEVEL: int = _CampNpcs.CHARM_BOND_LEVEL

const Ext = _CampNpcs.Ext
const Festivals = _CampNpcs.Festivals
const Keepsakes = _CampNpcs.Keepsakes
const Romance = _CampNpcs.Romance
const Stories = _CampNpcs.Stories
const Trinkets = _CampNpcs.Trinkets


static func all_ids() -> Array[String]:
	return _CampNpcs.all_ids()


static func npc_of(id: String) -> Dictionary:
	return _CampNpcs.npc_of(id)


static func is_known(id: String) -> bool:
	return _CampNpcs.is_known(id)


static func role_to_npc_id(role_name: String) -> String:
	return _CampNpcs.role_to_npc_id(role_name)


static func is_unlocked(id: String, camp_level: int) -> bool:
	return _CampNpcs.is_unlocked(id, camp_level)


static func bond_title(level: int) -> String:
	return _CampNpcs.bond_title(level)


static func tier_unlocked_npcs(tier_level: int) -> Array[Dictionary]:
	return _CampNpcs.tier_unlocked_npcs(tier_level)


static func group_label(group_id: String) -> String:
	return _CampNpcs.group_label(group_id)


static func home_venue_of(id: String) -> String:
	return _CampNpcs.home_venue_of(id)


static func venue_label(venue_id: String) -> String:
	return _CampNpcs.venue_label(venue_id)


static func current_schedule_for(id: String, env := {}, daylight := Vector3.ZERO) -> Dictionary:
	return _CampNpcs.current_schedule_for(id, env, daylight)


static func venue_cast(venue_id: String, camp_level: int, env := {}, daylight := Vector3.ZERO, max_count := 4) -> Array[Dictionary]:
	return _CampNpcs.venue_cast(venue_id, camp_level, env, daylight, max_count)


static func curated_extra_verbs(id: String, has_favor: bool, has_moment: bool, max_extras := 2, bond_level := 5) -> Array[String]:
	return _CampNpcs.curated_extra_verbs(id, has_favor, has_moment, max_extras, bond_level)


static func action_cost_items(id: String, verb: String, snap: Dictionary) -> Array[Dictionary]:
	return _CampNpcs.action_cost_items(id, verb, snap)


static func action_plain_ui(id: String, verb: String, snap: Dictionary, venue_id := "veranda", env := {}) -> Dictionary:
	return _CampNpcs.action_plain_ui(id, verb, snap, venue_id, env)


static func active_festival_id(env := {}, snap := {}) -> String:
	return _CampNpcs.active_festival_id(env, snap)


static func owned_bag_gifts(snap: Dictionary, npc_id: String, env := {}) -> Array[Dictionary]:
	return _CampNpcs.owned_bag_gifts(snap, npc_id, env)


static func ambient_pairs_in_venue(venue_id: String, camp_level: int, env := {}, daylight := Vector3.ZERO) -> Array[Dictionary]:
	return _CampNpcs.ambient_pairs_in_venue(venue_id, camp_level, env, daylight)


static func charm_spec_of(id: String) -> Dictionary:
	return _CampNpcs.charm_spec_of(id)


static func active_moment_for(id: String, env := {}) -> Dictionary:
	return _CampNpcs.active_moment_for(id, env)


static func contextual_line(id: String, env := {}, verb := "greet", story_index := 0, bond_level := -1, day := 0, news_kind := "") -> String:
	return _CampNpcs.contextual_line(id, env, verb, story_index, bond_level, day, news_kind)


static func feedback_line(result: Dictionary, env := {}) -> String:
	return _CampNpcs.feedback_line(result, env)


static func birthday_on_season_day(season: int, day_in_season: int, days_per_season := 30) -> Array[Dictionary]:
	return _CampNpcStories.birthday_on_season_day(season, day_in_season, days_per_season)
