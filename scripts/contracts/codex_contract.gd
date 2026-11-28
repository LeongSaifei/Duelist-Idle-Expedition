extends RefCounted
## Canonical contract for the Monster & Folklore Codex (异闻图鉴 4.3):
## volume identifiers, entry lifecycle states, action/sound event kinds, and snapshot schema validation.

const CharacterNames := preload("res://scripts/models/character_names.gd")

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

## GameModel execute() actions for Codex (reward claims live in 功绩阁; milestone action kept for save compat).
const ACTION_READ := "codex_read"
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
	"unread_monsters",
	"unread_humans",
	"unread_neighbors",
	"unread_count",
	"milestones",
	"pending_milestones",
	"attention_count",
	"cleared_stages",
]

const MONSTER_ROW_KEYS := [
	"seen",
	"defeated",
	"kills",
	"unread",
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
	"unread",
	"playable",
]

const NEIGHBOR_ROW_KEYS := [
	"met",
	"unread",
	"playable",
	"unlocked",
	"unlock_camp",
	"bond",
	"bond_level",
	"bond_title",
	"talks",
	"gifts",
	"stories",
]


static func format_read_id(volume: String, visual_id: String) -> String:
	return "%s@%s" % [volume, visual_id]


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
	var m_unread := 0
	var b_def := 0
	var b_total := 0
	for id in snapshot.monsters:
		var row: Dictionary = snapshot.monsters[id]
		for key in MONSTER_ROW_KEYS:
			if not row.has(key):
				errors.append("monster %s missing key: %s" % [str(id), key])
		var seen := bool(row.get("seen", false))
		var defeated := bool(row.get("defeated", false))
		var unread := bool(row.get("unread", false))
		var is_boss := bool(row.get("boss", false))
		if defeated and not seen:
			errors.append("monster %s defeated without seen=true" % str(id))
		if unread and not (seen or defeated):
			errors.append("monster %s unread while unseen" % str(id))
		if seen:
			m_seen += 1
		if defeated:
			m_def += 1
		if unread:
			m_unread += 1
		if is_boss:
			b_total += 1
			if defeated:
				b_def += 1

	var h_rec := 0
	var h_unread := 0
	for id in snapshot.humans:
		var row: Dictionary = snapshot.humans[id]
		for key in HUMAN_ROW_KEYS:
			if not row.has(key):
				errors.append("human %s missing key: %s" % [str(id), key])
		var recruited := bool(row.get("recruited", false))
		var unread := bool(row.get("unread", false))
		if unread and not recruited:
			errors.append("human %s unread while unrecruited" % str(id))
		if recruited:
			h_rec += 1
		if unread:
			h_unread += 1

	var n_met := 0
	var n_unread := 0
	for id in snapshot.neighbors:
		var row: Dictionary = snapshot.neighbors[id]
		for key in NEIGHBOR_ROW_KEYS:
			if not row.has(key):
				errors.append("neighbor %s missing key: %s" % [str(id), key])
		var met := bool(row.get("met", false))
		var unread := bool(row.get("unread", false))
		if unread and not met:
			errors.append("neighbor %s unread while unmet" % str(id))
		if met:
			n_met += 1
		if unread:
			n_unread += 1

	if int(snapshot.monsters_seen) != m_seen or int(snapshot.monsters_defeated) != m_def or int(snapshot.monsters_total) != snapshot.monsters.size():
		errors.append("monster counts mismatch")
	if int(snapshot.bosses_defeated) != b_def or int(snapshot.bosses_total) != b_total:
		errors.append("boss counts mismatch")
	if int(snapshot.humans_recruited) != h_rec or int(snapshot.humans_total) != snapshot.humans.size():
		errors.append("human counts mismatch")
	if int(snapshot.neighbors_met) != n_met or int(snapshot.neighbors_total) != snapshot.neighbors.size():
		errors.append("neighbor counts mismatch")
	var expected_unread := m_unread + h_unread + n_unread
	if int(snapshot.unread_monsters) != m_unread or int(snapshot.unread_humans) != h_unread or int(snapshot.unread_neighbors) != n_unread:
		errors.append("per-volume unread counts mismatch")
	if int(snapshot.unread_count) != expected_unread or int(snapshot.attention_count) != expected_unread:
		errors.append("unread_count / attention_count invariant mismatch")
	return errors
