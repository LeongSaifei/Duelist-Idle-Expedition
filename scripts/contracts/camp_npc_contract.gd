extends RefCounted
## Canonical contract for Camp Neighbors & Lv.5 Keepsakes (营地邻里与挚友信物):
## action IDs, interaction verbs, 7 venues, 3 veranda wings, 14 physical craft artifacts,
## snapshot schema constants, payload formatters, and runtime snapshot validator.

## GameModel.availability() / GameModel.execute() actions owned by the NPC system.
const ACTION_INTERACT := "npc_interact"
const ACTION_WELCOME_ACK := "npc_welcome_ack"
const ACTION_EQUIP_KEEPSAKE := "bag_equip_keepsake"
const VALID_ACTIONS := [
	ACTION_INTERACT,
	ACTION_WELCOME_ACK,
	ACTION_EQUIP_KEEPSAKE,
]

## Supported verbs inside `npc_interact` payload (`<npc_id>@<verb>` or `all@tea_party` / `all@dilemma:<pair>:<a|b>`).
const VERB_GREET := "greet"
const VERB_PLAY := "play"
const VERB_GIFT := "gift"
const VERB_FAVOR := "favor"
const VERB_TOAST := "toast"
const VERB_LESSON := "lesson"
const VERB_RUMOR := "rumor"
const VERB_CHARM := "charm"
const VERB_KEEPSAKE := "keepsake"
const VERB_MOMENT := "moment"
const VERB_VENUE := "venue"
const VERB_WAKE := "wake"
const VERB_TEA_PARTY := "tea_party"
const VERB_DILEMMA := "dilemma"
const VERB_DATE := "date"
const VERB_MARRY := "marry"
const VERB_DIVORCE := "divorce"
const VERB_SPOUSE_GIFT := "spouse_gift"
const VERB_FESTIVAL := "festival"
const VERB_STROLL := "stroll"
const VERB_BIRTHDAY := "birthday"
const VERB_STORY := "story"
const VALID_VERBS := [
	VERB_GREET,
	VERB_PLAY,
	VERB_GIFT,
	VERB_FAVOR,
	VERB_TOAST,
	VERB_LESSON,
	VERB_RUMOR,
	VERB_CHARM,
	VERB_KEEPSAKE,
	VERB_MOMENT,
	VERB_VENUE,
	VERB_WAKE,
	VERB_TEA_PARTY,
	VERB_DILEMMA,
	VERB_DATE,
	VERB_MARRY,
	VERB_DIVORCE,
	VERB_SPOUSE_GIFT,
	VERB_FESTIVAL,
	VERB_STROLL,
	VERB_BIRTHDAY,
	VERB_STORY,
]

## 9 interactive camp venues (6 live strolling buildings + 3-wing panoramic veranda + forge & shop stations).
const VALID_VENUES := [
	"courtyard",
	"storehouse",
	"teahouse",
	"residence",
	"dojo",
	"shrine",
	"veranda",
	"forge",
	"shop",
]

## 3 linear veranda wings navigated via physical sliding Shoji doors (left/right recessed bronze pulls).
const VERANDA_WING_COUNT := 3
static var VERANDA_WING_NAMES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/npc_interactions.json").data["camp_npc_contract.veranda_wing_names"])

## 14 non-rectangular physical Japanese craft artifacts rendered by CampTeaArtifacts.
const VALID_ARTIFACTS := [
	"seal_hanko",
	"teacup_poke",
	"omikuji_box",
	"furoshiki_bundle",
	"favor_scroll",
	"ema_plaque",
	"codex_book",
	"brazier_kettle",
	"wake_bell",
	"sake_cup",
	"craft_lesson",
	"rumor_fan",
	"omamori_charm",
	"keepsake_box",
	"romance_fan",
	"red_knot",
	"spouse_box",
	"festival_lantern",
	"stroll_parasol",
	"birthday_mochi",
	"story_scroll",
]

## Roster scale, faction groups, unlock camp tiers & keepsake limits.
const TOTAL_NPCS := 36
const MAX_BOND_LEVEL := 5
const MAX_EQUIPPED_KEEPSAKES := 3
const VALID_GROUPS := ["resident", "artisan", "elder", "pet"]
const UNLOCK_TIERS := [1, 6, 12, 21, 30]

## Required top-level keys of `GameModel.snapshot().camp_npcs`.
const SNAPSHOT_KEYS := [
	"day",
	"items",
	"by_id",
	"wish_ids",
	"favor_ids",
	"tea_party_done",
	"tea_party_cost",
	"tea_party_spirit_cost",
	"tea_spirit_max",
	"tea_spirit_used",
	"tea_spirit_remaining",
	"rumor_daily_cap",
	"rumors_remaining",
	"dilemmas_done",
	"dilemmas_remaining",
	"seen_pairs",
	"active_charm",
	"charm_claimed_today",
	"faction_blessings",
	"keepsakes",
	"equipped_keepsakes",
	"keepsake_bonuses",
	"pending_welcome_tier",
	"pending_welcome_npcs",
	"close_friends",
	"bond_blessing_pct",
	"has_attention",
	"met_count",
	"total",
	"max_bond_level",
	"total_interactions",
	"spouse_id",
	"spouse_name",
	"spouse_bonuses",
	"spouse_bonus_summary",
	"birthday_ids",
	"trinket_discovered",
	"trinket_total",
	"trinkets_discovered",
	"trinkets_total",
]

## Required per-NPC keys inside `snapshot().camp_npcs.items[i]` / `by_id[npc_id]`.
const NPC_ROW_KEYS := [
	"id",
	"name",
	"title",
	"group",
	"unlock_camp",
	"unlocked",
	"met",
	"bond",
	"bond_level",
	"bond_title",
	"bond_max",
	"keepsake_id",
	"keepsake_name",
	"keepsake_claimed",
	"keepsake_claimable",
	"keepsake_equipped",
	"current_venue",
	"current_activity",
	"sleeping",
	"greeted_today",
	"gifted_today",
	"played_today",
	"favor_done_today",
	"venue_done_today",
	"romanceable",
	"romance_unlocked",
	"romance",
	"romance_title",
	"is_spouse",
	"can_marry",
	"date_done_today",
	"spouse_gift_ready",
	"stroll_done_today",
	"festival_done_today",
	"is_birthday_today",
	"birthday_done_today",
	"story_stage",
	"story_total",
	"story_available",
]

## Required keys of `snapshot().camp_npcs.keepsake_bonuses`.
const KEEPSAKE_BONUS_KEYS := [
	"camp_prod",
	"mat_prod",
	"metal_speed",
	"sandglass_bonus",
	"forge_discount",
	"shop_buy_disc",
	"shop_sell_bonus",
	"restock_disc",
	"expedition_loot",
	"curio_drop",
	"scavenge_chance",
	"bond_gain",
	"tea_spirit_max",
	"rumor_cap",
	"dilemma_cap",
	"tea_party_wood_disc",
]


static func format_interact_id(npc_id: String, verb: String) -> String:
	return "%s@%s" % [npc_id, verb]


static func format_venue_verb(venue_id: String) -> String:
	return "%s:%s" % [VERB_VENUE, venue_id]


static func format_moment_verb(moment_key: String) -> String:
	return "%s:%s" % [VERB_MOMENT, moment_key]


static func format_dilemma_verb(pair_id: String, side: String) -> String:
	return "%s:%s:%s" % [VERB_DILEMMA, pair_id, side]


static func format_festival_verb(occasion_id: String) -> String:
	return "%s:%s" % [VERB_FESTIVAL, occasion_id]


static func format_date_verb(choice_idx: int) -> String:
	return "%s:%d" % [VERB_DATE, choice_idx]


static func format_story_verb(choice_idx: int) -> String:
	return "%s:%d" % [VERB_STORY, choice_idx]


static func is_valid_action(action: String) -> bool:
	return VALID_ACTIONS.has(action)


static func is_valid_verb(raw_verb: String) -> bool:
	var base := raw_verb.get_slice(":", 0)
	return base == "talk" or VALID_VERBS.has(base)


static func is_valid_venue(venue_id: String) -> bool:
	return VALID_VENUES.has(venue_id)


static func validate_snapshot(snap: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in SNAPSHOT_KEYS:
		if not snap.has(key):
			errors.append("camp_npcs snapshot missing key: " + key)
	if not errors.is_empty():
		return errors

	if int(snap.get("day", 0)) < 1:
		errors.append("camp_npcs.day must be >= 1")
	var items: Variant = snap.get("items")
	var by_id: Variant = snap.get("by_id")
	if not (items is Array) or not (by_id is Dictionary):
		errors.append("camp_npcs.items must be Array and by_id must be Dictionary")
		return errors
	var item_arr: Array = items
	var by_dict: Dictionary = by_id
	if item_arr.size() != TOTAL_NPCS or by_dict.size() != TOTAL_NPCS or int(snap.get("total", 0)) != TOTAL_NPCS:
		errors.append("camp_npcs must expose all %d named NPCs" % TOTAL_NPCS)

	var tea_max := int(snap.get("tea_spirit_max", 0))
	var tea_used := int(snap.get("tea_spirit_used", -1))
	var tea_rem := int(snap.get("tea_spirit_remaining", -1))
	if tea_max < 6 or tea_used < 0 or tea_rem < 0 or tea_used + tea_rem != tea_max:
		errors.append("camp_npcs tea_spirit accounting invariant violated")

	var owned_ks: Variant = snap.get("keepsakes")
	var eq_ks: Variant = snap.get("equipped_keepsakes")
	if not (owned_ks is Array) or not (eq_ks is Array):
		errors.append("camp_npcs keepsakes and equipped_keepsakes must be Arrays")
	else:
		var o_arr: Array = owned_ks
		var e_arr: Array = eq_ks
		if o_arr.size() > TOTAL_NPCS:
			errors.append("camp_npcs.keepsakes size exceeds %d" % TOTAL_NPCS)
		if e_arr.size() > MAX_EQUIPPED_KEEPSAKES:
			errors.append("camp_npcs.equipped_keepsakes exceeds max %d" % MAX_EQUIPPED_KEEPSAKES)
		for kid in e_arr:
			if not o_arr.has(kid):
				errors.append("camp_npcs equipped keepsake not in owned list: " + String(kid))

	var ksb: Variant = snap.get("keepsake_bonuses")
	if not (ksb is Dictionary):
		errors.append("camp_npcs.keepsake_bonuses must be Dictionary")
	else:
		for bk: String in KEEPSAKE_BONUS_KEYS:
			if not (ksb as Dictionary).has(bk):
				errors.append("camp_npcs.keepsake_bonuses missing key: " + bk)

	var p_tier := int(snap.get("pending_welcome_tier", 0))
	if p_tier != 0 and not UNLOCK_TIERS.has(p_tier):
		errors.append("camp_npcs.pending_welcome_tier invalid: %d" % p_tier)

	for row_raw in item_arr:
		if not (row_raw is Dictionary):
			errors.append("camp_npcs.items entry must be Dictionary")
			continue
		var row: Dictionary = row_raw
		for rk: String in NPC_ROW_KEYS:
			if not row.has(rk):
				errors.append("camp_npcs row missing key: " + rk)
		var blv := int(row.get("bond_level", -1))
		if blv < 0 or blv > MAX_BOND_LEVEL:
			errors.append("camp_npcs row bond_level out of bounds: %d" % blv)
		if bool(row.get("keepsake_equipped", false)) and not bool(row.get("keepsake_claimed", false)):
			errors.append("camp_npcs row cannot have keepsake_equipped without keepsake_claimed")
	return errors
