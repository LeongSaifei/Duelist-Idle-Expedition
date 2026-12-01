extends RefCounted
## Single source of truth for Residence ("居所") layout constants, audio cue IDs,
## animation timings, and snapshot/entry validation contracts.

const SLOTS_PER_FLOOR := 6
const UNIFORM_HERO_ZOOM := 1.25
const DRAWER_WIDTH_PX := 396.0
const BACK_ROW_NY := 0.680
const FRONT_ROW_NY := 0.818
const SINGLE_ROW_NY := 0.775
const NAMEPLATE_MIN_FONT_PX := 10

# Canonical Residence audio cues routed through UIAudio.play_residence(kind).
const SOUND_HALL_HOVER := "hall_hover"
const SOUND_FOCUS_TICK := "focus_tick"
const SOUND_PAPER := "paper"
const SOUND_WOOD := "wood"
const SOUND_DRAWER_OPEN := "drawer_open"
const SOUND_DRAWER_CLOSE := "drawer_close"
const SOUND_STAIR_UP := "stair_up"
const SOUND_STAIR_DOWN := "stair_down"
const SOUND_LEVEL_UP := "level_up"
const SOUND_FORGE_ANVIL := "forge_anvil"
const SOUND_RECRUIT_SEAL := "recruit_seal"
const SOUND_LOCKED_THUD := "locked_thud"
const SOUND_LANTERN_SWAY := "lantern_sway"
const SOUND_HEARTH_CRACKLE := "hearth_crackle"
const SOUND_BLADE_RING := "blade_ring"
const SOUND_INCENSE_CHIME := "incense_chime"

const VALID_SOUNDS: Array[String] = [
	SOUND_HALL_HOVER,
	SOUND_FOCUS_TICK,
	SOUND_PAPER,
	SOUND_WOOD,
	SOUND_DRAWER_OPEN,
	SOUND_DRAWER_CLOSE,
	SOUND_STAIR_UP,
	SOUND_STAIR_DOWN,
	SOUND_LEVEL_UP,
	SOUND_FORGE_ANVIL,
	SOUND_RECRUIT_SEAL,
	SOUND_LOCKED_THUD,
	SOUND_LANTERN_SWAY,
	SOUND_HEARTH_CRACKLE,
	SOUND_BLADE_RING,
	SOUND_INCENSE_CHIME,
]

# Declarative cue specification (volume_db, cooldown_ms, pitch_mode).
const AUDIO_SPECS := {
	SOUND_HALL_HOVER: {"volume_db": -26.0, "cooldown_ms": 75, "pitch_mode": "hover_glide"},
	SOUND_FOCUS_TICK: {"volume_db": -22.0, "cooldown_ms": 28, "pitch_mode": "hover_glide"},
	SOUND_PAPER: {"volume_db": -17.5, "cooldown_ms": 32, "pitch_mode": "subtle_jitter"},
	SOUND_WOOD: {"volume_db": -16.5, "cooldown_ms": 24, "pitch_mode": "subtle_jitter"},
	SOUND_DRAWER_OPEN: {"volume_db": -16.5, "cooldown_ms": 80, "pitch_mode": "subtle_jitter"},
	SOUND_DRAWER_CLOSE: {"volume_db": -17.5, "cooldown_ms": 80, "pitch_mode": "subtle_jitter"},
	SOUND_STAIR_UP: {"volume_db": -16.0, "cooldown_ms": 90, "pitch_mode": "fixed"},
	SOUND_STAIR_DOWN: {"volume_db": -16.0, "cooldown_ms": 90, "pitch_mode": "fixed"},
	SOUND_LEVEL_UP: {"volume_db": -13.5, "cooldown_ms": 55, "pitch_mode": "growth_climb"},
	SOUND_FORGE_ANVIL: {"volume_db": -13.0, "cooldown_ms": 55, "pitch_mode": "growth_climb"},
	SOUND_RECRUIT_SEAL: {"volume_db": -12.5, "cooldown_ms": 120, "pitch_mode": "fixed"},
	SOUND_LOCKED_THUD: {"volume_db": -17.5, "cooldown_ms": 110, "pitch_mode": "subtle_jitter"},
	SOUND_LANTERN_SWAY: {"volume_db": -18.0, "cooldown_ms": 85, "pitch_mode": "subtle_jitter"},
	SOUND_HEARTH_CRACKLE: {"volume_db": -16.5, "cooldown_ms": 95, "pitch_mode": "subtle_jitter"},
	SOUND_BLADE_RING: {"volume_db": -17.5, "cooldown_ms": 90, "pitch_mode": "subtle_jitter"},
	SOUND_INCENSE_CHIME: {"volume_db": -19.0, "cooldown_ms": 100, "pitch_mode": "fixed"},
}

# Canonical Residence motion timing & spring constants (seconds / rates).
const MOTION := {
	"drawer_open_sec": 0.19,
	"drawer_close_sec": 0.15,
	"floor_slide_sec": 0.23,
	"focus_pan_sec": 0.21,
	"seal_pulse_sec": 0.24,
	"page_flip_sec": 0.12,
	"tab_switch_sec": 0.13,
	"celebration_sec": 1.05,
	"hop_dip_sec": 0.04,
	"hop_arc_sec": 0.36,
	"hop_settle_sec": 0.46,
	"hop_height_px": 16.0,
	"hover_spring_rate": 11.5,
	"select_bounce_rate": 5.6,
	"hold_initial_wait_sec": 0.30,
	"hold_start_interval_sec": 0.15,
	"hold_min_interval_sec": 0.085,
	"hold_decel_factor": 0.84,
	"wheel_debounce_ms": 185,
	"forge_flash_decay_rate": 1.75,
	"life_tick_min_sec": 7.0,
	"life_tick_max_sec": 14.0,
	"life_max_emotes": 2,
	"life_emote_sec": 3.4,
	"life_turn_hold_sec": 4.2,
	"life_doze_speed_scale": 0.48,
	"life_wake_bounce_px": 5.0,
	"life_wake_sec": 0.28,
}

# Canonical Residence circadian & weather in-place living states (pure view-layer, zero save impact).
const LIFE_STATE_IDLE := "idle"
const LIFE_STATE_DRILL := "drill"
const LIFE_STATE_TEA := "tea"
const LIFE_STATE_DOZE := "doze"
const LIFE_STATE_GAZE := "gaze"

const VALID_LIFE_STATES: Array[String] = [
	LIFE_STATE_IDLE,
	LIFE_STATE_DRILL,
	LIFE_STATE_TEA,
	LIFE_STATE_DOZE,
	LIFE_STATE_GAZE,
]

# Wordless frameless pixel micro-emote motifs rendered beside hero heads.
const EMOTE_SPARK := "spark"
const EMOTE_TEA := "tea"
const EMOTE_ZZZ := "zzz"
const EMOTE_EMBER := "ember"
const EMOTE_RAIN := "rain"
const EMOTE_SNOW := "snow"

const VALID_EMOTES: Array[String] = [
	EMOTE_SPARK,
	EMOTE_TEA,
	EMOTE_ZZZ,
	EMOTE_EMBER,
	EMOTE_RAIN,
	EMOTE_SNOW,
]


static func is_valid_sound(kind: String) -> bool:
	return kind in VALID_SOUNDS


static func is_valid_life_state(state: String) -> bool:
	return state in VALID_LIFE_STATES


static func is_valid_emote(kind: String) -> bool:
	return kind in VALID_EMOTES


static func sound_volume_db(kind: String) -> float:
	if AUDIO_SPECS.has(kind):
		return float(AUDIO_SPECS[kind].get("volume_db", -16.5))
	return -16.5


static func sound_cooldown_ms(kind: String) -> int:
	if AUDIO_SPECS.has(kind):
		return int(AUDIO_SPECS[kind].get("cooldown_ms", 24))
	return 24


static func make_hall_entry(visual_id: String, member_id: String, display_name: String, owned: bool, level: int, state := "", status := "", sort_rank := 0) -> Dictionary:
	return {
		"visual_id": visual_id,
		"member_id": member_id,
		"name": display_name,
		"owned": owned,
		"level": maxi(1, level),
		"state": state,
		"status": status,
		"sort_rank": sort_rank,
	}


static func validate_hall_entry(entry: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for key in ["visual_id", "name", "owned", "level", "state"]:
		if not entry.has(key):
			errs.append("missing key '%s'" % key)
	if String(entry.get("visual_id", "")).is_empty():
		errs.append("visual_id must be non-empty")
	if int(entry.get("level", 0)) < 1:
		errs.append("level must be >= 1")
	return errs


static func validate_stage_state(state: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for key in ["current_floor", "floor_count", "unlocked_floors", "drawer_open", "motion_enabled", "visible_visuals"]:
		if not state.has(key):
			errs.append("missing stage state key '%s'" % key)
	var fc := int(state.get("floor_count", 0))
	var cf := int(state.get("current_floor", -1))
	if fc < 1:
		errs.append("floor_count must be >= 1")
	if cf < 0 or cf >= maxi(1, fc):
		errs.append("current_floor out of bounds: %d / %d" % [cf, fc])
	var visuals = state.get("visible_visuals", [])
	if not (visuals is Array) or visuals.size() > SLOTS_PER_FLOOR:
		errs.append("visible_visuals exceeds SLOTS_PER_FLOOR (%d)" % SLOTS_PER_FLOOR)
	return errs
