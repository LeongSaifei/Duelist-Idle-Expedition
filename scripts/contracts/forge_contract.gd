extends RefCounted
## Canonical contract for the Forge Workshop (锻造坊):
## station keys, gameplay action IDs, procedural smithy audio events, snapshot schema & validator.

const STATION_SMELT := "smelt"
const STATION_INSCRIPTIONS := "inscriptions"
const STATION_DOCTRINES := "doctrines"
const STATION_OILS := "oils"
const VALID_STATIONS := [
	STATION_SMELT,
	STATION_INSCRIPTIONS,
	STATION_DOCTRINES,
	STATION_OILS,
]

## Model actions accepted by GameModel.availability() / GameModel.execute() for Forge Workshop.
const ACTION_SMELT := "forge_smelt"
const ACTION_CRAFT_INSCRIPTION := "forge_craft_inscription"
const ACTION_UPGRADE_INSCRIPTION := "forge_upgrade_inscription"
const ACTION_EQUIP_INSCRIPTION := "forge_equip_inscription"
const ACTION_UNEQUIP_INSCRIPTION := "forge_unequip_inscription"
const ACTION_SALVAGE_INSCRIPTION := "forge_salvage_inscription"
const ACTION_RESEARCH := "forge_research"
const ACTION_BREW_OIL := "forge_brew_oil"
const ACTION_APPLY_OIL := "forge_apply_oil"
const ACTION_BREW_AND_APPLY_OIL := "forge_brew_and_apply_oil"
const VALID_ACTIONS := [
	ACTION_SMELT,
	ACTION_CRAFT_INSCRIPTION,
	ACTION_UPGRADE_INSCRIPTION,
	ACTION_EQUIP_INSCRIPTION,
	ACTION_UNEQUIP_INSCRIPTION,
	ACTION_SALVAGE_INSCRIPTION,
	ACTION_RESEARCH,
	ACTION_BREW_OIL,
	ACTION_APPLY_OIL,
	ACTION_BREW_AND_APPLY_OIL,
]

## Procedural smithy audio events emitted via ForgePage.sound_requested -> UiAudio.play_forge().
const SOUND_HALL_HOVER := "hall_hover"
const SOUND_FOCUS_TICK := "focus_tick"
const SOUND_WOOD := "wood"
const SOUND_PAPER := "paper"
const SOUND_SEAL := "seal"
const SOUND_LOCKED_THUD := "locked_thud"
const SOUND_FORGE_ANVIL := "forge_anvil"
const SOUND_ANVIL_TINK := "anvil_tink"
const SOUND_BLADE_RING := "blade_ring"
const SOUND_HEARTH_CRACKLE := "hearth_crackle"
const SOUND_FURNACE_BELLOWS := "furnace_bellows"
const SOUND_OIL_BREW := "oil_brew"
const SOUND_INK_BRUSH := "ink_brush"
const SOUND_LEVEL_UP := "level_up"
const SOUND_RECRUIT_SEAL := "recruit_seal"
const SOUND_BELLOWS_DRAW := "bellows_draw"
const SOUND_MOLTEN_POUR := "molten_pour"
const SOUND_QUENCH_HISS := "quench_hiss"
const SOUND_CORK_POP := "cork_pop"
const SOUND_OIL_POUR := "oil_pour"
const VALID_SOUNDS := [
	SOUND_HALL_HOVER,
	SOUND_FOCUS_TICK,
	SOUND_WOOD,
	SOUND_PAPER,
	SOUND_SEAL,
	SOUND_LOCKED_THUD,
	SOUND_FORGE_ANVIL,
	SOUND_ANVIL_TINK,
	SOUND_BLADE_RING,
	SOUND_HEARTH_CRACKLE,
	SOUND_FURNACE_BELLOWS,
	SOUND_OIL_BREW,
	SOUND_INK_BRUSH,
	SOUND_LEVEL_UP,
	SOUND_RECRUIT_SEAL,
	SOUND_BELLOWS_DRAW,
	SOUND_MOLTEN_POUR,
	SOUND_QUENCH_HISS,
	SOUND_CORK_POP,
	SOUND_OIL_POUR,
]

## Required top-level keys returned by ForgeWorkshop.snapshot(model).
const SNAPSHOT_KEYS := [
	"camp",
	"unlocks",
	"genzo",
	"smelt_level",
	"smelt_gold",
	"smelt_ratios",
	"rack",
	"rack_cap",
	"recipes",
	"doctrines",
	"doctrine_total",
	"oils",
	"team_oils",
	"oil_charges",
	"materials",
	"material_list",
	"equip_targets",
	"stats",
]

const UNLOCK_KEYS := [
	"smelt",
	"inscriptions",
	"doctrines",
	"oils",
	"tier2",
	"tier3",
	"inscriptions_camp",
	"doctrines_camp",
]

const GENZO_KEYS := [
	"id",
	"bond_level",
	"bond_title",
	"discount_pct",
	"discount",
]


static func is_valid_station(key: String) -> bool:
	return VALID_STATIONS.has(key)


static func is_valid_action(action: String) -> bool:
	return VALID_ACTIONS.has(action)


static func is_valid_sound(kind: String) -> bool:
	return VALID_SOUNDS.has(kind)


static func validate_snapshot(snap: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in SNAPSHOT_KEYS:
		if not snap.has(key):
			errors.append("forge snapshot missing key: " + key)
	if not errors.is_empty():
		return errors
	if int(snap.get("camp", 0)) < 1:
		errors.append("forge.camp must be >= 1")
	var unlocks: Variant = snap.get("unlocks")
	if not (unlocks is Dictionary):
		errors.append("forge.unlocks must be Dictionary")
	else:
		for uk: String in UNLOCK_KEYS:
			if not (unlocks as Dictionary).has(uk):
				errors.append("forge.unlocks missing key: " + uk)
	var genzo: Variant = snap.get("genzo")
	if not (genzo is Dictionary):
		errors.append("forge.genzo must be Dictionary")
	else:
		for gk: String in GENZO_KEYS:
			if not (genzo as Dictionary).has(gk):
				errors.append("forge.genzo missing key: " + gk)
		var disc := int((genzo as Dictionary).get("discount_pct", -1))
		if disc < 0 or disc > 20:
			errors.append("forge.genzo.discount_pct out of range 0..20")
	if not (snap.get("rack") is Array):
		errors.append("forge.rack must be Array")
	if not (snap.get("recipes") is Array) or (snap.get("recipes") as Array).size() != 6:
		errors.append("forge.recipes must contain 6 inscription recipes")
	if not (snap.get("doctrines") is Array) or (snap.get("doctrines") as Array).size() != 4:
		errors.append("forge.doctrines must contain 4 doctrines")
	if not (snap.get("oils") is Array) or (snap.get("oils") as Array).size() != 4:
		errors.append("forge.oils must contain 4 oils")
	if not (snap.get("team_oils") is Array) or (snap.get("team_oils") as Array).is_empty():
		errors.append("forge.team_oils must be non-empty Array")
	var mats: Variant = snap.get("materials")
	if not (mats is Dictionary) or (mats as Dictionary).has("metals"):
		errors.append("forge.materials must be Dictionary excluding metals")
	if int(snap.get("oil_charges", 0)) < 3:
		errors.append("forge.oil_charges must be >= 3")
	return errors
