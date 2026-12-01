extends RefCounted
## Canonical contract for Camp Headquarters & Cross-System Camp Hub (本阵):
## room IDs, cross-system hub action IDs, audio event kinds, snapshot schema & validator.

const ROOM_COURTYARD := ""
const ROOM_STORE := "store"
const ROOM_EXPANSION := "expansion"
const ROOM_VISITORS := "visitors"
const ROOM_NEIGHBORS := "neighbors"
const ROOM_SHOP := "shop"
const VALID_ROOMS := [
	ROOM_STORE,
	ROOM_EXPANSION,
	ROOM_VISITORS,
	ROOM_NEIGHBORS,
	ROOM_SHOP,
]
const ROOM_ORDER := {
	ROOM_STORE: 0,
	ROOM_EXPANSION: 1,
	ROOM_VISITORS: 2,
	ROOM_NEIGHBORS: 3,
	ROOM_SHOP: 4,
}
const INTERIOR_STAGE_METHODS := [
	"set_environment",
	"set_motion_enabled",
	"clear_hover_state",
	"reset_session",
]

## Model actions accepted by GameModel.availability() / GameModel.execute() for Camp Hub.
const ACTION_CARAVAN_BUY := "camp_caravan_buy"
const ACTION_FESTIVAL_RITUAL := "camp_festival_ritual"
const ACTION_DECREE := "camp_decree"
const VALID_HUB_ACTIONS := [
	ACTION_CARAVAN_BUY,
	ACTION_FESTIVAL_RITUAL,
	ACTION_DECREE,
]

## Procedural camp audio event kinds emitted via CampPage.sound_requested -> UiAudio.play_camp().
const SOUND_EMA_HOVER := "ema_hover"
const SOUND_HALL_HOVER := "hall_hover"
const SOUND_FOCUS_TICK := "focus_tick"
const SOUND_WOOD := "wood"
const SOUND_PAPER := "paper"
const SOUND_WATER := "water"
const SOUND_PAGE_FLIP := "page_flip"
const SOUND_VOLUME_TURN := "volume_turn"
const SOUND_SEAL := "seal"
const SOUND_CHIME := "chime"
const SOUND_RECRUIT_SEAL := "recruit_seal"
const SOUND_LEVEL_UP := "level_up"
const SOUND_CLAIM_CELEBRATE := "claim_celebrate"
const SOUND_LOCKED_THUD := "locked_thud"
const SOUND_LANTERN_SWAY := "lantern_sway"
const SOUND_HEARTH_CRACKLE := "hearth_crackle"
const SOUND_BLADE_RING := "blade_ring"
const VALID_SOUNDS := [
	"shoji_slide", "shoji_settle", "ledger_open", "tea_served",
	"coin_spill", "ingot_clink", "hide_fold", "powder_shift", "amber_tap",
	"cart_roll", "stone_lantern", "ritual_bells",
	SOUND_EMA_HOVER,
	SOUND_HALL_HOVER,
	SOUND_FOCUS_TICK,
	SOUND_WOOD,
	SOUND_PAPER,
	SOUND_WATER,
	SOUND_PAGE_FLIP,
	SOUND_VOLUME_TURN,
	SOUND_SEAL,
	SOUND_CHIME,
	SOUND_RECRUIT_SEAL,
	SOUND_LEVEL_UP,
	SOUND_CLAIM_CELEBRATE,
	SOUND_LOCKED_THUD,
	SOUND_LANTERN_SWAY,
	SOUND_HEARTH_CRACKLE,
	SOUND_BLADE_RING,
]

## Required top-level keys returned by CampHub.snapshot(model, ctx).
const HUB_SNAPSHOT_KEYS := [
	"day",
	"occasion_id",
	"occasion_name",
	"occasion_kind",
	"blessing_title",
	"blessing_short",
	"caravan_active",
	"caravan_next_days",
	"caravan_offers",
	"caravan_bought",
	"ritual_active",
	"ritual_claimed",
	"ritual_id",
	"ritual_title",
	"ritual_verb",
	"ritual_flavor",
	"ritual_reward_text",
	"ritual_action",
	"idle_heroes",
	"last_spoils_seq",
	"last_spoils",
	"last_feast_seq",
	"last_feast",
]

const CARAVAN_OFFER_KEYS := [
	"id",
	"slot",
	"title",
	"subtitle",
	"cost_text",
	"reward_text",
	"cost",
	"reward",
	"bought",
	"action",
]


static func is_valid_room(room: String) -> bool:
	return VALID_ROOMS.has(room)


static func room_index(room: String) -> int:
	return int(ROOM_ORDER.get(room, -1))


static func step_room(current: String, dir: int) -> String:
	var idx := VALID_ROOMS.find(current)
	if idx < 0:
		return ROOM_EXPANSION
	return String(VALID_ROOMS[posmod(idx + dir, VALID_ROOMS.size())])


static func is_valid_action(action: String) -> bool:
	return VALID_HUB_ACTIONS.has(action)


static func is_valid_sound(kind: String) -> bool:
	return VALID_SOUNDS.has(kind)


static func validate_hub_snapshot(snap: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in HUB_SNAPSHOT_KEYS:
		if not snap.has(key):
			errors.append("camp_hub snapshot missing key: " + key)
	if not errors.is_empty():
		return errors
	if int(snap.get("day", 0)) < 1:
		errors.append("camp_hub.day must be >= 1")
	if not (snap.get("caravan_active") is bool):
		errors.append("camp_hub.caravan_active must be bool")
	if int(snap.get("caravan_next_days", -1)) < 0:
		errors.append("camp_hub.caravan_next_days must be >= 0")
	var offers: Variant = snap.get("caravan_offers")
	if not (offers is Array):
		errors.append("camp_hub.caravan_offers must be Array")
	else:
		if bool(snap.get("caravan_active", false)) and (offers as Array).size() != 3:
			errors.append("camp_hub.caravan_offers must have 3 offers when caravan_active")
		for item in offers:
			if not (item is Dictionary):
				errors.append("camp_hub offer must be Dictionary")
				continue
			for ok_key: String in CARAVAN_OFFER_KEYS:
				if not (item as Dictionary).has(ok_key):
					errors.append("camp_hub offer missing key: " + ok_key)
	if not (snap.get("caravan_bought") is Array):
		errors.append("camp_hub.caravan_bought must be Array")
	if not (snap.get("ritual_active") is bool) or not (snap.get("ritual_claimed") is bool):
		errors.append("camp_hub ritual flags must be bool")
	if not (snap.get("ritual_action") is Dictionary):
		errors.append("camp_hub.ritual_action must be Dictionary")
	if not (snap.get("idle_heroes") is Array) or (snap.get("idle_heroes") as Array).size() > 2:
		errors.append("camp_hub.idle_heroes must be Array with size <= 2")
	return errors
