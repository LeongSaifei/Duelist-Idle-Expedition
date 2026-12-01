extends RefCounted
## Canonical contract for the Monster & Folklore Codex (图鉴六卷):
## volume identifiers, entry lifecycle states, action/sound event kinds, and snapshot schema validation.

const CharacterNames := preload("res://scripts/models/roster/character_names.gd")

const VOLUME_MONSTERS := "monsters"
const VOLUME_HUMANS := "humans"
const VOLUME_NEIGHBORS := "neighbors"
const VOLUME_ITEMS := "items"
const VOLUME_REGIONS := "regions"
const VOLUME_ALMANAC := "almanac"

## Display/navigation order of the six protruding right-edge woven bookmark tabs (Q / E cycle).
const VALID_VOLUMES := [
	VOLUME_MONSTERS,
	VOLUME_HUMANS,
	VOLUME_NEIGHBORS,
	VOLUME_ITEMS,
	VOLUME_REGIONS,
	VOLUME_ALMANAC,
]
## Volumes backed by GameModel.state.codex persistence (almanac reads PreferencesStore climate_chronicle).
const DATA_VOLUMES := [
	VOLUME_MONSTERS,
	VOLUME_HUMANS,
	VOLUME_NEIGHBORS,
]

## Three-tier discovery / collection states rendered across CodexCard and CodexPage.
const STATE_UNSEEN := "unseen"
const STATE_SEEN := "seen"
const STATE_DEFEATED := "defeated"
const STATE_LOCKED := "locked"
const STATE_UNRECRUITED := "unrecruited"
const STATE_RECRUITED := "recruited"
const STATE_UPCOMING := "upcoming"
const STATE_UNVISITED := "unvisited"
const STATE_VISITED := "visited"
const STATE_CLEARED := "cleared"
const STATE_UNOWNED := "unowned"
const STATE_DISCOVERED := "discovered"
const STATE_OWNED := "owned"
const VALID_STATES := [
	STATE_UNSEEN,
	STATE_SEEN,
	STATE_DEFEATED,
	STATE_LOCKED,
	STATE_UNRECRUITED,
	STATE_RECRUITED,
	STATE_UPCOMING,
	STATE_UNVISITED,
	STATE_VISITED,
	STATE_CLEARED,
	STATE_UNOWNED,
	STATE_DISCOVERED,
	STATE_OWNED,
]

## Unified three-state collection filter modes shared across directory volumes.
const FILTER_ALL := "all"
const FILTER_COLLECTED := "collected"
const FILTER_UNCOLLECTED := "uncollected"
const COLLECTION_FILTERS := [
	FILTER_ALL,
	FILTER_COLLECTED,
	FILTER_UNCOLLECTED,
]

## Canonical jump targets exposed by Items spread and cross-system links.
const JUMP_BAG := "bag"
const JUMP_SHOP := "shop"
const JUMP_FORGE := "forge"
const JUMP_EXPEDITION := "expedition"
const JUMP_CAMP := "camp"
const VALID_JUMPS := [
	JUMP_BAG,
	JUMP_SHOP,
	JUMP_FORGE,
	JUMP_EXPEDITION,
	JUMP_CAMP,
]

## GameModel execute() actions for Codex (reward claims live in 功绩阁; milestone action kept for save compat).
const ACTION_CLAIM_MILESTONE := "claim_codex_milestone"

## Study-room procedural Foley & softened martial demo audio event kinds emitted via CodexPage.sound_requested.
const SOUND_BOOK_OPEN := "book_open"
const SOUND_VOLUME_TURN := "volume_turn"
const SOUND_PAGE_FLIP := "page_flip"
const SOUND_INK_BRUSH := "ink_brush"
const SOUND_SEAL := "seal"
const SOUND_BLIND_TAP := "ema_blind_tap"
const SOUND_CHIME := "chime"
const SOUND_PAPER := "paper"
const SOUND_WOOD := "wood"
const SOUND_BLADE_HIT := "blade_hit"
const SOUND_HEAVY_HIT := "heavy_hit"
const SOUND_ARROW_HIT := "arrow_hit"
const SOUND_FIREBALL_BOOM := "fireball_boom"
const SOUND_LANTERN_FLICK := "lantern_flick"
const SOUND_LOUPE_PICK := "loupe_pick"
const SOUND_LOUPE_PUT := "loupe_put"
const SOUND_PAGE_DRAG := "page_drag"
const SOUND_RIBBON_PULL := "ribbon_pull"
const SOUND_RUBBING_DUST := "rubbing_dust"
const SOUND_SLIP_SLIDE := "slip_slide"
const SOUND_SEAL_DIP := "seal_dip"

const VALID_SOUNDS := [
	SOUND_BOOK_OPEN,
	SOUND_VOLUME_TURN,
	SOUND_PAGE_FLIP,
	SOUND_INK_BRUSH,
	SOUND_SEAL,
	SOUND_BLIND_TAP,
	SOUND_CHIME,
	SOUND_PAPER,
	SOUND_WOOD,
	SOUND_BLADE_HIT,
	SOUND_HEAVY_HIT,
	SOUND_ARROW_HIT,
	SOUND_FIREBALL_BOOM,
	SOUND_LANTERN_FLICK,
	SOUND_LOUPE_PICK,
	SOUND_LOUPE_PUT,
	SOUND_PAGE_DRAG,
	SOUND_RIBBON_PULL,
	SOUND_RUBBING_DUST,
	SOUND_SLIP_SLIDE,
	SOUND_SEAL_DIP,
	"unit_down",
]

const SNAPSHOT_KEYS := [
	"volumes",
	"monsters",
	"humans",
	"neighbors",
	"monsters_seen",
	"monsters_defeated",
	"monsters_total",
	"bosses_defeated",
	"bosses_total",
	"humans_recruited",
	"humans_total",
	"neighbors_met",
	"neighbors_total",
	"milestones",
	"pending_milestones",
	"cleared_stages",
]

const MONSTER_ROW_KEYS := [
	"seen",
	"defeated",
	"kills",
	"playable",
	"boss",
	"boss_title",
	"clue",
	"first_stage",
	"first_wave",
	"regions",
]

const HUMAN_ROW_KEYS := [
	"recruited",
	"playable",
]

const NEIGHBOR_ROW_KEYS := [
	"met",
	"playable",
	"unlocked",
	"unlock_camp",
	"bond",
	"bond_level",
	"bond_title",
	"talks",
	"gifts",
	"stories",
	"keepsake_id",
	"keepsake_name",
	"keepsake_claimed",
	"signature_trinket_id",
	"signature_trinket_name",
	"signature_trinket_owned",
	"romanceable",
	"romance",
	"romance_title",
	"is_spouse",
	"spouse_bonus_summary",
]

const ITEM_ROW_KEYS := [
	"serial",
	"id",
	"kind",
	"icon_id",
	"name",
	"category",
	"rarity",
	"season",
	"season_tag",
	"qty",
	"state",
	"owned",
	"collected",
	"sell_unit",
	"buy_base",
	"source",
	"jump",
	"short",
	"desc",
	"extra_meta",
	"giver_npc",
	"fav_recipient",
	"festival_id",
	"displayable",
	"osuzu_note",
]

## Canonical Codex 10.0 spread interface implemented uniformly by Items, Regions & Almanac spreads.
const SPREAD_METHODS := [
	"bind_whisper",
	"layout_pages",
	"set_daylight",
	"set_motion_enabled",
	"step_entry",
	"pulse_active",
	"focus_featured",
	"tuck_margin_slip",
	"play_hanko_stamp",
	"loupe_inspect",
	"get_right_page",
	"current_entry_id",
	"is_full_mastery",
]


static func validate_spread_interface(spread: Object) -> Array[String]:
	var missing: Array[String] = []
	if spread == null:
		missing.append("spread is null")
		return missing
	for method_name: String in SPREAD_METHODS:
		if not spread.has_method(method_name):
			missing.append("missing spread method: " + method_name)
	return missing


static func is_valid_volume(volume: String) -> bool:
	return VALID_VOLUMES.has(volume)


static func is_valid_sound(kind: String) -> bool:
	if kind.begins_with("actor:"):
		return kind.get_slice_count(":") == 3 and CharacterNames.NAMES.has(kind.get_slice(":", 1)) and kind.get_slice(":", 2).is_valid_identifier()
	return VALID_SOUNDS.has(kind)


## Validates that snapshot().codex strictly conforms to the Codex contract.
## Returns an empty array when valid, or human-readable error strings otherwise.
static func validate_snapshot(snapshot: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in SNAPSHOT_KEYS:
		if not snapshot.has(key):
			errors.append("codex snapshot missing key: " + key)
	if not errors.is_empty():
		return errors
	if not snapshot.volumes is Array:
		errors.append("codex snapshot.volumes must be Array")
	if not snapshot.monsters is Dictionary or not snapshot.humans is Dictionary or not snapshot.neighbors is Dictionary:
		errors.append("codex snapshot volume buckets must be Dictionary")
		return errors

	var m_seen := 0
	var m_def := 0
	var b_def := 0
	var b_total := 0
	for id in snapshot.monsters:
		var row: Dictionary = snapshot.monsters[id]
		for key in MONSTER_ROW_KEYS:
			if not row.has(key):
				errors.append("monster %s missing key: %s" % [str(id), key])
		var seen := bool(row.get("seen", false))
		var defeated := bool(row.get("defeated", false))
		var is_boss := bool(row.get("boss", false))
		if defeated and not seen:
			errors.append("monster %s defeated without seen=true" % str(id))
		if seen:
			m_seen += 1
		if defeated:
			m_def += 1
		if is_boss:
			b_total += 1
			if defeated:
				b_def += 1

	var h_rec := 0
	for id in snapshot.humans:
		var row: Dictionary = snapshot.humans[id]
		for key in HUMAN_ROW_KEYS:
			if not row.has(key):
				errors.append("human %s missing key: %s" % [str(id), key])
		var recruited := bool(row.get("recruited", false))
		if recruited:
			h_rec += 1

	var n_met := 0
	for id in snapshot.neighbors:
		var row: Dictionary = snapshot.neighbors[id]
		for key in NEIGHBOR_ROW_KEYS:
			if not row.has(key):
				errors.append("neighbor %s missing key: %s" % [str(id), key])
		var met := bool(row.get("met", false))
		if met:
			n_met += 1

	if int(snapshot.monsters_seen) != m_seen or int(snapshot.monsters_defeated) != m_def or int(snapshot.monsters_total) != snapshot.monsters.size():
		errors.append("monster counts mismatch")
	if int(snapshot.bosses_defeated) != b_def or int(snapshot.bosses_total) != b_total:
		errors.append("boss counts mismatch")
	if int(snapshot.humans_recruited) != h_rec or int(snapshot.humans_total) != snapshot.humans.size():
		errors.append("human counts mismatch")
	if int(snapshot.neighbors_met) != n_met or int(snapshot.neighbors_total) != snapshot.neighbors.size():
		errors.append("neighbor counts mismatch")
	return errors
