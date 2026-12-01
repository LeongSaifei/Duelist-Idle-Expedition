extends Node
## Subtle procedural Japanese Foley UI audio (hinoki wood knock, washi rustle, lacquer stamp, soft temple chime).
## Zero external audio assets; caches 22.05kHz PCM buffers on first playback and stays silent in headless runs.

const CharacterFoley := preload("res://scripts/views/shared/character_foley.gd")
var _actor_samples := {}
const Foley := preload("res://scripts/views/shared/procedural_foley.gd")
const ForgeFoley := preload("res://scripts/views/shared/forge_foley.gd")
var _variant_index := {}
const SAMPLE_RATE := 22050
const BATTLE_REPORT_CUES := ["timeout_warning", "mutual_stamp", "timeout_drum", "wipe_drum", "battle_start", "battle_pause", "battle_resume", "taiko_war_drum", "blade_unsheathe", "gong_retreat"]
const SPECIAL_IMPACTS := ["bolt_impact", "ice_impact", "ember_impact", "parry_clang", "guard_block", "shell_deflect"]
const LIGHT_IMPACTS := ["blade_hit", "arrow_hit", "armor_hit"]
const HEAVY_IMPACTS := ["heavy_hit", "boss_impact", "heavy_sub"]
const CRITICAL_CUES := ["battle_start", "boss_windup", "ally_down", "boss_down", "timeout_warning", "wave_drum"]
const SETTLEMENT_CUES := ["victory_stamp", "mutual_stamp", "timeout_drum", "wipe_drum", "defeat_drum"]
const CUE_WINDOW_MS := 240
const BATTLE_CUE_LIMIT := 5
const BACKGROUND_CUE_LIMIT := 2
const DEFAULT_COOLDOWN_MS := 18
const KIND_COOLDOWN_MS := {
	"ema_hover": 42,
	"hall_hover": 75,
	"focus_tick": 28,
	"paper": 32,
	"wood": 24,
	"drawer_open": 80,
	"drawer_close": 80,
	"stair_up": 90,
	"stair_down": 90,
	"level_up": 55,
	"forge_anvil": 55,
	"recruit_seal": 120,
	"lantern_sway": 85,
	"hearth_crackle": 95,
	"blade_ring": 90,
	"incense_chime": 100,
	"locked_thud": 110,
	"blade_sweep": 110, "bow_release": 120, "flame_cast": 155,
	"armor_hit": 80, "boss_windup": 750, "ally_down": 150, "boss_down": 300,
	"blade_hit": 55,
	"arrow_hit": 55,
	"heavy_hit": 95,
	"heavy_sub": 120,
	"parry_clang": 85,
	"guard_block": 85,
	"shell_deflect": 85,
	"fireball_boom": 130,
	"unit_down": 110,
	"wave_drum": 240,
	"book_open": 180,
	"volume_turn": 95,
	"page_flip": 45,
	"ink_brush": 40,
	"lantern_flick": 120,
	"loupe_pick": 75,
	"loupe_put": 75,
	"page_drag": 90,
	"ribbon_pull": 110,
	"rubbing_dust": 140,
	"slip_slide": 80,
	"seal_dip": 110,
	"bolt_on": 28,
	"bolt_off": 28,
	"brass_latch": 55,
	"vernier_tick": 48,
	"furnace_bellows": 110,
	"bellows_draw": 95,
	"molten_pour": 140,
	"quench_hiss": 150,
	"cork_pop": 70,
	"oil_pour": 120,
	"oil_brew": 110,
	"anvil_tink": 38,
	"abacus_clack": 36,
	"lucky_bell": 95,
	"chest_latch": 70,
	"porcelain_tap": 42,
	"silk_rustle": 55,
	"sand_pour": 110,
	"incense_ignite": 120,
	"pouch_cinch": 70,
	"lamp_wick": 90,
	"shop_pick": 32,
	"shop_place": 36,
	"shop_scale_tip": 55,
	"shop_coin_cascade": 70,
	"shop_bell_brush": 90,
	"shop_wrap_cloth": 55,
	"shop_shortage_knock": 80,
	"ritual_bells": 350,
	"cart_roll": 155,
	"stone_lantern": 85,
	"taiko_war_drum": 180,
	"hanko_stamp": 90,
	"flask_cork": 85,
	"clapper_pause": 75,
	"gong_warn": 110,
	"gong_retreat": 180,
	"hourglass_flip": 75,
	"banner_flutter": 65,
	"blade_hover": 95,
	"blade_unsheathe": 160,
}
const CLAIM_PITCHES := [1.0, 1.06, 1.122, 1.189, 1.26]
const GROWTH_PITCHES := [1.0, 1.045, 1.095, 1.15, 1.21, 1.275, 1.345]
const HOVER_GLIDE_PITCHES := [0.98, 1.005, 1.03, 1.055, 1.08]
const ACHIEVEMENT_VOLUME_DB := {
	"ema_hover": -22.5,
	"focus_tick": -20.5,
	"ema_blind_tap": -17.0,
	"ema_tap": -16.0,
	"locked_thud": -16.0,
	"claim_celebrate": -12.5,
	"claim_secret": -12.5,
	"milestone_chime": -12.5,
}
const RESIDENCE_VOLUME_DB := {
	"hall_hover": -26.0,
	"focus_tick": -22.0,
	"paper": -17.5,
	"wood": -16.5,
	"drawer_open": -16.5,
	"drawer_close": -17.5,
	"stair_up": -16.0,
	"stair_down": -16.0,
	"level_up": -13.5,
	"forge_anvil": -13.0,
	"recruit_seal": -12.5,
	"locked_thud": -17.5,
	"lantern_sway": -18.0,
	"hearth_crackle": -16.5,
	"blade_ring": -17.5,
	"incense_chime": -19.0,
	"chime": -15.0,
	"seal": -15.0,
}
const CODEX_VOLUME_DB := {
	"unit_down": -22.5,
	"book_open": -15.5,
	"volume_turn": -16.5,
	"page_flip": -18.0,
	"paper": -18.0,
	"wood": -16.5,
	"ink_brush": -19.5,
	"seal": -15.0,
	"ema_blind_tap": -18.0,
	"chime": -23.0,
	"blade_hit": -22.5,
	"arrow_hit": -22.5,
	"heavy_hit": -22.5,
	"fireball_boom": -22.5,
	"lantern_flick": -16.5,
	"loupe_pick": -17.0,
	"loupe_put": -16.5,
	"page_drag": -20.0,
	"ribbon_pull": -17.5,
	"rubbing_dust": -21.0,
	"slip_slide": -18.5,
	"seal_dip": -16.0,
}
const CAMP_VOLUME_DB := {
	"shoji_slide": -19.0, "shoji_settle": -21.0, "ledger_open": -17.0, "tea_served": -17.0,
	"coin_spill": -17.5, "ingot_clink": -17.0, "hide_fold": -14.5,
	"powder_shift": -15.0, "amber_tap": -16.0, "cart_roll": -15.5,
	"stone_lantern": -17.0, "ritual_bells": -17.5,
	"ema_hover": -25.0,
	"hall_hover": -25.5,
	"focus_tick": -22.0,
	"wood": -16.5,
	"paper": -17.5,
	"page_flip": -18.0,
	"volume_turn": -16.5,
	"seal": -14.5,
	"chime": -15.5,
	"recruit_seal": -12.5,
	"level_up": -13.0,
	"claim_celebrate": -12.5,
	"locked_thud": -17.5,
	"lantern_sway": -18.0,
	"hearth_crackle": -16.5,
	"blade_ring": -17.5,
}
const SETTINGS_VOLUME_DB := {
	"book_open": -16.0,
	"volume_turn": -16.5,
	"bolt_on": -16.5,
	"bolt_off": -18.0,
	"brass_latch": -15.5,
	"vernier_tick": -22.5,
	"ema_hover": -24.0,
	"ink_brush": -18.5,
	"wood": -17.5,
	"paper": -17.5,
	"seal": -15.0,
	"chime": -14.5,
	"locked_thud": -17.0,
}
const ALMANAC_VOLUME_DB := {
	"book_open": -16.0,
	"month": -16.5,
	"day": -18.0,
	"seal": -15.5,
	"ink_brush": -18.5,
	"focus_tick": -22.0,
	"curve_tick": -23.5,
	"boundary": -18.5,
}
const FORGE_VOLUME_DB := {
	"hall_hover": -25.5,
	"focus_tick": -22.0,
	"wood": -16.5,
	"paper": -17.5,
	"seal": -15.0,
	"locked_thud": -17.0,
	"forge_anvil": -13.0,
	"anvil_tink": -17.5,
	"blade_ring": -16.0,
	"hearth_crackle": -15.5,
	"furnace_bellows": -14.5,
	"bellows_draw": -16.5,
	"molten_pour": -15.0,
	"quench_hiss": -15.5,
	"cork_pop": -16.0,
	"oil_pour": -15.0,
	"oil_brew": -15.0,
	"ink_brush": -18.0,
	"level_up": -13.5,
	"recruit_seal": -13.0,
}
const SHOP_VOLUME_DB := {
	"focus_tick": -22.0,
	"abacus_clack": -16.5,
	"lucky_bell": -15.5,
	"chest_latch": -16.0,
	"drawer_open": -17.0,
	"page_flip": -17.5,
	"brass_latch": -15.5,
	"coin_spill": -16.0,
	"ingot_clink": -16.5,
	"oil_brew": -15.5,
	"porcelain_tap": -16.0,
	"silk_rustle": -17.5,
	"sand_pour": -16.5,
	"incense_ignite": -15.5,
	"pouch_cinch": -16.0,
	"lamp_wick": -17.5,
	"shop_pick": -18.0,
	"shop_place": -16.5,
	"shop_scale_tip": -17.0,
	"shop_coin_cascade": -14.5,
	"shop_bell_brush": -21.0,
	"shop_wrap_cloth": -17.5,
	"shop_shortage_knock": -16.5,
	"paper": -17.5,
	"wood": -16.5,
	"seal": -14.5,
	"chime": -15.5,
	"blade_ring": -16.5,
}
const KNOWN_KINDS := [
	"wood", "paper", "water", "seal", "chime",
	"book_open", "volume_turn", "page_flip", "ink_brush",
	"lantern_flick", "loupe_pick", "loupe_put", "page_drag", "ribbon_pull", "rubbing_dust", "slip_slide", "seal_dip",
	"bolt_on", "bolt_off", "brass_latch", "vernier_tick",
	"ema_hover", "ema_tap", "ema_blind_tap", "focus_tick",
	"claim_celebrate", "claim_secret", "milestone_chime", "locked_thud",
	"hall_hover", "drawer_open", "drawer_close", "level_up", "forge_anvil", "anvil_tink", "furnace_bellows", "bellows_draw", "molten_pour", "quench_hiss", "cork_pop", "oil_pour", "oil_brew", "recruit_seal",
	"abacus_clack", "lucky_bell", "chest_latch",
	"porcelain_tap", "silk_rustle", "sand_pour", "incense_ignite", "pouch_cinch", "lamp_wick",
	"shop_pick", "shop_place", "shop_scale_tip", "shop_coin_cascade", "shop_bell_brush", "shop_wrap_cloth", "shop_shortage_knock",
	"stair_up", "stair_down", "lantern_sway", "hearth_crackle", "blade_ring", "incense_chime",
	"blade_hit", "heavy_hit", "heavy_sub", "parry_clang", "guard_block", "shell_deflect", "arrow_hit", "fireball_boom",
	"unit_down", "wave_drum", "victory_stamp", "defeat_drum",
	"taiko_war_drum", "hanko_stamp", "flask_cork", "clapper_pause",
	"gong_warn", "gong_retreat", "hourglass_flip", "banner_flutter",
]
var enabled := true
var _is_headless := false
var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _cursor := 0
var _last_play_by_kind := {}
var _last_ordinary_release_by_side := {}
var _battle_window: Array[int] = []
var _background_window: Array[int] = []
var _recent_impacts: Array[int] = []
var _impact_combo := 0
var _last_impact_ms := -10000
var _mix_busy_until := 0
var _claim_streak := 0
var _last_claim_ms := -10000
var _hover_streak := 0
var _last_hover_ms := -10000
var _growth_streak := 0
var _last_growth_ms := -10000
var _last_growth_kind := ""
var last_requested_kind := ""
var recent_requested_kinds: Array[String] = []

func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	if _is_headless:
		return
	AudioService.ensure_buses()
	for i in 8:
		var player := AudioStreamPlayer.new()
		player.bus = AudioService.resolve_bus(AudioService.BUS_UI)
		add_child(player)
		_players.append(player)

func _stream_for(kind: String) -> AudioStreamWAV:
	var source := "paper" if kind == "page_flip" else kind
	if source in ["wood", "paper", "water", "blade_hit", "arrow_hit"] or Foley.CONTACTS.has(source):
		var index := int(_variant_index.get(kind, 0))
		_variant_index[kind] = (index + 1) % 3
		var key := "%s/%d" % [source, index]
		if not _streams.has(key):
			_streams[key] = Foley.contacts(source, index) if Foley.CONTACTS.has(source) else Foley.material(source, index)
		return _streams[key]
	if not _streams.has(kind):
		_streams[kind] = _build_cue(kind)
	return _streams[kind]

static func _build_cue(kind: String) -> AudioStreamWAV:
	match kind:
		"seal": return _build_seal_stamp()
		"chime": return _build_soft_chime()
		"ema_hover": return _build_ema_hover()
		"ema_tap": return _build_ema_tap()
		"ema_blind_tap": return _build_ema_blind_tap()
		"focus_tick": return _build_focus_tick()
		"claim_celebrate": return _build_claim_celebrate()
		"claim_secret": return _build_claim_secret()
		"milestone_chime": return _build_milestone_chime()
		"locked_thud": return _build_locked_thud()
		"hall_hover": return _build_hall_hover()
		"drawer_open": return _build_drawer_slide(true)
		"drawer_close": return _build_drawer_slide(false)
		"level_up": return _build_level_up()
		"forge_anvil": return _build_forge_anvil()
		"recruit_seal": return _build_recruit_seal()
		"stair_up": return _build_stair_step(true)
		"stair_down": return _build_stair_step(false)
		"lantern_sway": return _build_lantern_sway()
		"hearth_crackle": return _build_hearth_crackle()
		"blade_ring": return _build_blade_ring()
		"incense_chime": return _build_incense_chime()
		"wave_drum": return _build_wave_drum()
		"victory_stamp": return _build_victory_stamp()
		"defeat_drum": return _build_defeat_drum()
		"book_open": return _build_book_open()
		"volume_turn": return _build_volume_turn()
		"ink_brush": return _build_ink_brush()
		"lantern_flick": return _build_lantern_flick()
		"loupe_pick": return _build_loupe_pick()
		"loupe_put": return _build_loupe_put()
		"page_drag": return _build_page_drag()
		"ribbon_pull": return _build_ribbon_pull()
		"rubbing_dust": return _build_rubbing_dust()
		"slip_slide": return _build_slip_slide()
		"seal_dip": return _build_seal_dip()
		"bolt_on": return _build_wood_bolt(true)
		"bolt_off": return _build_wood_bolt(false)
		"brass_latch": return _build_brass_latch()
		"vernier_tick": return _build_vernier_tick()
		"furnace_bellows": return _build_furnace_bellows()
		"bellows_draw": return ForgeFoley.build_bellows_draw()
		"molten_pour": return ForgeFoley.build_molten_pour()
		"quench_hiss": return ForgeFoley.build_quench_hiss()
		"cork_pop": return ForgeFoley.build_cork_pop()
		"oil_pour": return ForgeFoley.build_oil_pour()
		"oil_brew": return _build_oil_brew()
		"anvil_tink": return _build_anvil_tink()
		"abacus_clack": return _build_abacus_clack()
		"lucky_bell": return _build_lucky_bell()
		"chest_latch": return _build_chest_latch()
		"porcelain_tap": return _build_porcelain_tap()
		"silk_rustle": return _build_silk_rustle()
		"sand_pour": return _build_sand_pour()
		"incense_ignite": return _build_incense_ignite()
		"pouch_cinch": return _build_pouch_cinch()
		"lamp_wick": return _build_lamp_wick()
		"shop_pick": return _build_shop_pick()
		"shop_place": return _build_shop_place()
		"shop_scale_tip": return _build_shop_scale_tip()
		"shop_coin_cascade": return _build_shop_coin_cascade()
		"shop_bell_brush": return _build_shop_bell_brush()
		"shop_wrap_cloth": return _build_shop_wrap_cloth()
		"shop_shortage_knock": return _build_shop_shortage_knock()
		"parry_clang": return _build_parry_clang()
		"guard_block": return _build_guard_block()
		"shell_deflect": return _build_shell_deflect()
		"heavy_sub": return _build_heavy_sub()
	return null

func set_enabled(value: bool) -> void:
	enabled = value

func clear_requested_log() -> void:
	last_requested_kind = ""
	recent_requested_kinds.clear()

func play_preview() -> void:
	if _is_headless or _players.is_empty():
		return
	var player := _pick_player(2)
	if not player: return
	player.bus = AudioService.resolve_bus(AudioService.BUS_MASTER)
	player.stream = _stream_for("chime")
	player.volume_db = -10.0
	player.pitch_scale = 1.0
	player.play()

func play_achievement(kind: String) -> void:
	play(kind, float(ACHIEVEMENT_VOLUME_DB.get(kind, -17.0)))

func play_residence(kind: String) -> void:
	play(kind, float(RESIDENCE_VOLUME_DB.get(kind, -16.5)))

func play_codex(kind: String) -> void:
	play(kind, float(CODEX_VOLUME_DB.get(kind, -17.0)))

func play_camp(kind: String) -> void:
	play(kind, float(CAMP_VOLUME_DB.get(kind, -16.5)))

func play_shop(kind: String) -> void:
	play(kind, float(SHOP_VOLUME_DB.get(kind, -16.5)))

func play_almanac(kind: String) -> void:
	match kind:
		"book_open":
			play("book_open", float(ALMANAC_VOLUME_DB.get("book_open", -16.0)))
		"month":
			play("volume_turn", float(ALMANAC_VOLUME_DB.get("month", -16.5)))
		"day":
			play("page_flip", float(ALMANAC_VOLUME_DB.get("day", -18.0)))
		"seal":
			play("seal", float(ALMANAC_VOLUME_DB.get("seal", -15.5)))
		"ink_brush":
			play("ink_brush", float(ALMANAC_VOLUME_DB.get("ink_brush", -18.5)))
		"focus_tick":
			play("focus_tick", float(ALMANAC_VOLUME_DB.get("focus_tick", -22.0)))
		"curve_tick":
			play("vernier_tick", float(ALMANAC_VOLUME_DB.get("curve_tick", -23.5)))
		"boundary":
			play("locked_thud", float(ALMANAC_VOLUME_DB.get("boundary", -18.5)))
		_:
			play(kind, -17.5)

func play_settings(kind: String) -> void:
	play(kind, float(SETTINGS_VOLUME_DB.get(kind, -17.5)))

func play_forge(kind: String) -> void:
	play(kind, float(FORGE_VOLUME_DB.get(kind, -16.0)))


func play_expedition(kind: String, volume_db: float, side := 0) -> bool:
	var battle := kind in BATTLE_REPORT_CUES or kind in SPECIAL_IMPACTS or kind.begins_with("step_") or kind.begins_with("actor:") or kind in ["ground_puff", "boss_impact", "blade_sweep", "bow_release", "flame_cast", "armor_hit", "boss_windup", "ally_down", "boss_down", "blade_hit", "arrow_hit", "heavy_hit", "heavy_sub", "fireball_boom", "unit_down", "wave_drum", "victory_stamp", "defeat_drum"]
	return play(kind, volume_db, AudioService.BUS_SFX if battle else AudioService.BUS_UI, side)

func play_domain(domain: StringName, kind: String) -> bool:
	if kind.is_empty():
		return false
	match domain:
		AudioService.DOMAIN_ACHIEVEMENT:
			play_achievement(kind)
		AudioService.DOMAIN_RESIDENCE:
			play_residence(kind)
		AudioService.DOMAIN_CODEX:
			play_codex(kind)
		AudioService.DOMAIN_CAMP:
			play_camp(kind)
		AudioService.DOMAIN_SHOP:
			play_shop(kind)
		AudioService.DOMAIN_ALMANAC:
			play_almanac(kind)
		AudioService.DOMAIN_SETTINGS:
			play_settings(kind)
		AudioService.DOMAIN_FORGE:
			play_forge(kind)
		AudioService.DOMAIN_BATTLE:
			play(kind, -15.0, AudioService.BUS_SFX)
		_:
			play(kind)
	return true


func _pick_player(priority: int, protect_equal := false) -> AudioStreamPlayer:
	var n := _players.size()
	var fallback: AudioStreamPlayer
	for offset in n:
		var idx := (_cursor + offset) % n
		if not _players[idx].playing:
			_cursor = idx + 1
			_players[idx].set_meta("priority", priority)
			return _players[idx]
		var rank := int(_players[idx].get_meta("priority", 0))
		var replace_equal := rank == priority and not protect_equal and _players[idx].bus != AudioService.BUS_SFX
		if (rank < priority or replace_equal) and (fallback == null or rank < int(fallback.get_meta("priority", 0))):
			fallback = _players[idx]
	if fallback != null:
		fallback.set_meta("priority", priority)
	_cursor += 1
	return fallback


static func battle_priority(kind: String) -> int:
	if kind in SETTLEMENT_CUES:
		return 4
	if kind in CRITICAL_CUES:
		return 3
	if kind in SPECIAL_IMPACTS or kind in HEAVY_IMPACTS or kind == "fireball_boom" \
			or (kind.begins_with("actor:") and kind.get_slice(":", 2).begins_with("impact_")):
		return 2
	if kind in LIGHT_IMPACTS or (kind.begins_with("actor:") and not _is_ordinary_release(kind)):
		return 1
	return 0


static func _is_ordinary_release(kind: String) -> bool:
	return kind in ["blade_sweep", "bow_release", "flame_cast"] \
		or (kind.begins_with("actor:") and kind.get_slice(":", 2) in ["attack", "attack1"])


func battle_mix_busy() -> bool:
	return Time.get_ticks_msec() < _mix_busy_until


static func _expire_cues(times: Array[int], before: int) -> void:
	while not times.is_empty() and times.front() <= before:
		times.pop_front()


func _observe_impact(kind: String, now: int) -> void:
	var custom_impact := kind.begins_with("actor:") and kind.get_slice(":", 2).begins_with("impact_")
	if not custom_impact and kind not in LIGHT_IMPACTS and kind not in HEAVY_IMPACTS and kind not in SPECIAL_IMPACTS and kind != "fireball_boom":
		return
	_expire_cues(_recent_impacts, now - 340)
	if _recent_impacts.size() < 4:
		_recent_impacts.append(now)
	else:
		_recent_impacts.pop_front()
		_recent_impacts.append(now)
	if _recent_impacts.size() >= 4:
		_mix_busy_until = now + 850
	_impact_combo = mini(8, _impact_combo + 1) if (now - _last_impact_ms <= 2200) else 0
	_last_impact_ms = now


func _can_admit_battle(priority: int, now: int) -> bool:
	if priority >= 3:
		return true
	_expire_cues(_battle_window, now - CUE_WINDOW_MS)
	_expire_cues(_background_window, now - CUE_WINDOW_MS)
	return _battle_window.size() < BATTLE_CUE_LIMIT and (priority >= 2 or _background_window.size() < BACKGROUND_CUE_LIMIT)


func _record_battle_admission(priority: int, now: int) -> void:
	if priority < 3:
		_battle_window.append(now)
	if priority < 2:
		_background_window.append(now)


func play(kind: String, volume_db := -16.0, bus := AudioService.BUS_UI, side := 0) -> bool:
	if bus == AudioService.BUS_UI and not enabled:
		return false
	var actor_voice := kind.begins_with("actor:")
	if actor_voice and (kind.get_slice_count(":") != 3 or not CharacterFoley.PROFILES.has(kind.get_slice(":", 1)) or kind.get_slice(":", 2).is_empty()):
		return false
	if not (actor_voice or kind in KNOWN_KINDS or (Foley.CONTACTS.has(kind) and kind not in Foley.AMBIENT_CONTACTS)):
		return false
	if not _is_headless and _players.is_empty():
		return false
	var sfx := bus == AudioService.BUS_SFX
	var ordinary_release := _is_ordinary_release(kind)
	var footstep := kind.begins_with("step_")
	var priority := battle_priority(kind) if sfx else 1
	if not sfx and kind in ["claim_secret", "claim_celebrate", "milestone_chime"]:
		priority = 2
	var target_bus := AudioService.resolve_bus(bus)
	if not _is_headless and (AudioServer.is_bus_mute(AudioServer.get_bus_index(target_bus)) or AudioServer.is_bus_mute(0)):
		return false
	var now := Time.get_ticks_msec()
	if sfx:
		_observe_impact(kind, now)
		if not _can_admit_battle(priority, now):
			return false
	if ordinary_release and sfx and now - int(_last_ordinary_release_by_side.get(side, -1000)) < 75:
		return false
	var cooldown := int(KIND_COOLDOWN_MS.get(kind, 110 if actor_voice else DEFAULT_COOLDOWN_MS))
	var cooldown_key := "%s/%s" % [bus, kind] if actor_voice else kind
	if footstep:
		cooldown = 360
		cooldown_key = "battle_step/%d" % side
	if bus == AudioService.BUS_SFX and (actor_voice or kind in ["blade_hit", "arrow_hit", "armor_hit", "blade_sweep", "bow_release", "flame_cast"]):
		cooldown_key += "/%d" % side
	if bus == AudioService.BUS_SFX and kind in ["blade_hit", "arrow_hit", "armor_hit"]:
		cooldown_key = "light_impact/%d" % side
	elif bus == AudioService.BUS_SFX and kind in ["heavy_hit", "boss_impact"]:
		cooldown_key = "heavy_impact/%d" % side
		cooldown = 110
	var last := int(_last_play_by_kind.get(cooldown_key, -1000))
	if now - last < cooldown:
		return false
	var player: AudioStreamPlayer
	if not _is_headless:
		player = _pick_player(-1 if footstep else priority, sfx)
		if player == null:
			return false
	if sfx:
		_record_battle_admission(priority, now)
	_last_play_by_kind[cooldown_key] = now
	if ordinary_release and bus == AudioService.BUS_SFX:
		_last_ordinary_release_by_side[side] = now
	last_requested_kind = kind
	recent_requested_kinds.append(kind)
	if recent_requested_kinds.size() > 16:
		recent_requested_kinds.remove_at(0)
	if kind in ["claim_celebrate", "claim_secret"]:
		_claim_streak = mini(CLAIM_PITCHES.size() - 1, _claim_streak + 1) if (now - _last_claim_ms <= 2400) else 0
		_last_claim_ms = now
	elif kind in ["level_up", "forge_anvil", "furnace_bellows", "oil_brew"]:
		_growth_streak = mini(GROWTH_PITCHES.size() - 1, _growth_streak + 1) if (now - _last_growth_ms <= 1400 and _last_growth_kind == kind) else 0
		_last_growth_ms = now
		_last_growth_kind = kind
	elif kind in ["ema_hover", "hall_hover", "focus_tick"]:
		_hover_streak = mini(HOVER_GLIDE_PITCHES.size() - 1, _hover_streak + 1) if (now - _last_hover_ms <= 220) else 0
		_last_hover_ms = now
	if _is_headless:
		return true
	player.bus = target_bus
	if actor_voice:
		if not _actor_samples.has(kind):
			if _actor_samples.size() >= 64:
				_actor_samples.erase(_actor_samples.keys()[0])
			_actor_samples[kind] = CharacterFoley.render(kind.get_slice(":", 1), kind.get_slice(":", 2))
		player.stream = _actor_samples[kind]
	else:
		player.stream = _stream_for(kind)
	if side != 0 and player.stream is AudioStreamWAV:
		player.stream = _side_sample(player.stream, side)
	if sfx:
		volume_db -= 4.0 if priority < 2 else (2.5 if priority == 2 else 1.5)
	player.volume_db = volume_db
	if actor_voice:
		player.pitch_scale = 1.0
	elif kind in ["claim_celebrate", "claim_secret"]:
		player.pitch_scale = float(CLAIM_PITCHES[_claim_streak])
	elif kind in ["level_up", "forge_anvil", "furnace_bellows", "oil_brew"]:
		player.pitch_scale = float(GROWTH_PITCHES[_growth_streak])
	elif kind in ["ema_hover", "hall_hover", "focus_tick"]:
		player.pitch_scale = float(HOVER_GLIDE_PITCHES[_hover_streak]) * randf_range(0.99, 1.01)
	elif kind in ["milestone_chime", "recruit_seal", "stair_up", "stair_down", "incense_chime"]:
		player.pitch_scale = 1.0
	elif kind in ["shop_pick", "shop_place", "shop_coin_cascade", "shop_wrap_cloth", "shop_shortage_knock", "abacus_clack"]:
		player.pitch_scale = randf_range(0.955, 1.045)
	elif kind in ["shop_scale_tip", "shop_bell_brush", "lucky_bell"]:
		player.pitch_scale = randf_range(0.985, 1.018)
	elif sfx and (kind in LIGHT_IMPACTS or kind in SPECIAL_IMPACTS or kind in HEAVY_IMPACTS):
		var tension := 1.0 + minf(0.055, float(_impact_combo) * 0.007)
		player.pitch_scale = randf_range(0.975, 1.025) * (1.0 if kind == "heavy_sub" else tension)
	else:
		player.pitch_scale = randf_range(0.97, 1.03)
	player.play()
	return true

static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	return Foley.make_wav(samples)

## Weighted vermilion hanko stamp thud with crisp lacquer contact (60ms).
static func _build_seal_stamp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.060)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4129
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var contact := lp * exp(-t * 460.0) * 0.22
		var env := exp(-t * 70.0) * minf(1.0, t * 1850.0)
		var freq := lerpf(218.0, 114.0, minf(1.0, t * 26.0))
		var body := sin(TAU * freq * t) * 0.72 + sin(TAU * 480.0 * t) * exp(-t * 145.0) * 0.28
		buf[i] = clampf((body * env + contact) * 0.54, -1.0, 1.0)
	return _make_wav(buf)

## Gentle warm shrine bell overtone for milestone & reward claims (195ms).
static func _build_soft_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.195)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 17.5) * minf(1.0, t * 920.0)
		var bell := sin(TAU * 660.0 * t) * 0.52 + sin(TAU * 1324.0 * t) * exp(-t * 25.0) * 0.30 + sin(TAU * 1988.0 * t) * exp(-t * 36.0) * 0.18
		buf[i] = bell * env * 0.38
	return _make_wav(buf)

## Crisp feather-light hinoki slat brush when pointer glides across an Ema plaque (24ms).
static func _build_ema_hover() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.024)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 31337
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.55 + noise * 0.45
		var click := lp * exp(-t * 620.0) * 0.24
		var env := exp(-t * 185.0) * minf(1.0, t * 2200.0)
		var wood := sin(TAU * 520.0 * t) * 0.58 + sin(TAU * 1090.0 * t) * 0.28 + sin(TAU * 1940.0 * t) * exp(-t * 320.0) * 0.14
		buf[i] = clampf((wood * env + click) * 0.34, -1.0, 1.0)
	return _make_wav(buf)

## Crisp dry hinoki plaque clack for card taps & category wooden tags (36ms).
static func _build_ema_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.036)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 20261
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.48 + noise * 0.52
		var transient := lp * exp(-t * 540.0) * 0.34
		var env := exp(-t * 130.0) * minf(1.0, t * 2400.0)
		var tone := sin(TAU * 425.0 * t) * 0.56 + sin(TAU * 910.0 * t) * 0.28 + sin(TAU * 1720.0 * t) * exp(-t * 240.0) * 0.16
		buf[i] = clampf((tone * env + transient) * 0.48, -1.0, 1.0)
	return _make_wav(buf)

## Deeper hollow cedar knock for undiscovered blind secret plaques (40ms).
static func _build_ema_blind_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.040)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9001
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.68 + noise * 0.32
		var transient := lp * exp(-t * 480.0) * 0.28
		var env := exp(-t * 102.0) * minf(1.0, t * 2000.0)
		var f0 := lerpf(255.0, 218.0, minf(1.0, t * 38.0))
		var tone := sin(TAU * f0 * t) * 0.64 + sin(TAU * 490.0 * t) * 0.24 + sin(TAU * 760.0 * t) * exp(-t * 190.0) * 0.12
		buf[i] = clampf((tone * env + transient) * 0.44, -1.0, 1.0)
	return _make_wav(buf)

## Hanko impact, rising D5–A5 bells and a fading bowl resonance (540ms).
static func _build_claim_celebrate() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.54)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		# Crisp hanko stamp thud at 0ms
		var stamp_env := exp(-t * 78.0) * minf(1.0, t * 950.0)
		var stamp_f := lerpf(215.0, 110.0, minf(1.0, t * 26.0))
		var stamp := sin(TAU * stamp_f * t) * 0.42 * stamp_env
		# First shrine bell (D5 = 587.33Hz) at 14ms
		var t1 := maxf(0.0, t - 0.014)
		var b1 := 0.0
		if t >= 0.014:
			var e1 := exp(-t1 * 13.0) * minf(1.0, t1 * 380.0)
			b1 = (sin(TAU * 587.33 * t1) * 0.56 + sin(TAU * 1174.66 * t1) * exp(-t1 * 20.0) * 0.30 + sin(TAU * 1762.0 * t1) * exp(-t1 * 32.0) * 0.14) * e1 * 0.34
		# Second answering bell (A5 = 880.0Hz) at 74ms
		var t2 := maxf(0.0, t - 0.074)
		var b2 := 0.0
		if t >= 0.074:
			var e2 := exp(-t2 * 8.5) * minf(1.0, t2 * 380.0)
			b2 = (sin(TAU * 880.0 * t2) * 0.58 + sin(TAU * 1760.0 * t2) * exp(-t2 * 18.0) * 0.28 + sin(TAU * 2640.0 * t2) * exp(-t2 * 30.0) * 0.14) * e2 * 0.36
		var resonance := sin(TAU * 293.66 * t) * exp(-t * 12.0) * minf(1.0, t * 95.0) * 0.09
		buf[i] = clampf(stamp + b1 + b2 + resonance, -1.0, 1.0) * minf(1.0, (count - i) / 220.0)
	return _make_wav(buf)

## Warm resonant temple chord for secret unsealing & mithril achievement claims (410ms).
static func _build_claim_secret() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.410)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7331
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.55 + noise * 0.45
		var stamp_env := exp(-t * 84.0) * minf(1.0, t * 2400.0)
		var stamp := (sin(TAU * lerpf(205.0, 98.0, minf(1.0, t * 30.0)) * t) * 0.44 + lp * exp(-t * 480.0) * 0.22) * stamp_env
		var t1 := maxf(0.0, t - 0.012)
		var b1 := 0.0
		if t >= 0.012:
			var e1 := exp(-t1 * 12.5) * minf(1.0, t1 * 680.0)
			b1 = (sin(TAU * 440.0 * t1) * 0.48 + sin(TAU * 659.25 * t1) * 0.32 + sin(TAU * 1318.5 * t1) * exp(-t1 * 24.0) * 0.20) * e1 * 0.36
		var t2 := maxf(0.0, t - 0.068)
		var b2 := 0.0
		if t >= 0.068:
			var e2 := exp(-t2 * 10.2) * minf(1.0, t2 * 700.0)
			b2 = (sin(TAU * 987.77 * t2) * 0.55 + sin(TAU * 1975.5 * t2) * exp(-t2 * 20.0) * 0.30) * e2 * 0.34
		buf[i] = clampf(stamp + b1 + b2, -1.0, 1.0)
	return _make_wav(buf)

## Muted double-pulse wooden knock for blocked/disabled interactions (44ms).
static func _build_locked_thud() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.044)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 112.0) * minf(1.0, t * 2200.0)
		var thud := sin(TAU * lerpf(162.0, 96.0, minf(1.0, t * 38.0)) * t) * 0.78 + sin(TAU * 310.0 * t) * 0.22
		buf[i] = thud * env * 0.46
	return _make_wav(buf)

## Snappy crisp wooden step tick for 2D keyboard grid roaming (22ms).
static func _build_focus_tick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.022)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4242
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var click := noise * exp(-t * 780.0) * 0.22
		var env := exp(-t * 195.0) * minf(1.0, t * 2600.0)
		var tick := sin(TAU * 560.0 * t) * 0.60 + sin(TAU * 1180.0 * t) * 0.28
		buf[i] = clampf((tick * env + click) * 0.34, -1.0, 1.0)
	return _make_wav(buf)

## Deep warm temple chime triad for completing all public achievements (520ms).
static func _build_milestone_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.520)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env1 := exp(-t * 7.5) * minf(1.0, t * 300.0)
		var b1 := (sin(TAU * 440.0 * t) * 0.42 + sin(TAU * 880.0 * t) * 0.24) * env1
		var t2 := maxf(0.0, t - 0.065)
		var b2 := 0.0
		if t >= 0.065:
			var env2 := exp(-t2 * 7.0) * minf(1.0, t2 * 300.0)
			b2 = (sin(TAU * 659.25 * t2) * 0.42 + sin(TAU * 1318.5 * t2) * 0.22) * env2
		var t3 := maxf(0.0, t - 0.145)
		var b3 := 0.0
		if t >= 0.145:
			var env3 := exp(-t3 * 6.5) * minf(1.0, t3 * 300.0)
			b3 = (sin(TAU * 880.0 * t3) * 0.44 + sin(TAU * 1760.0 * t3) * 0.20) * env3
		buf[i] = clampf((b1 + b2 + b3) * 0.34, -1.0, 1.0)
	return _make_wav(buf)



## Campaign taiko drum beat for wave start (220ms).
static func _build_wave_drum() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.220)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 14.5) * minf(1.0, t * 800.0)
		var skin := sin(TAU * lerpf(135.0, 74.0, minf(1.0, t * 18.0)) * t) * 0.72
		var rim := sin(TAU * 310.0 * t) * exp(-t * 58.0) * 0.24
		buf[i] = clampf((skin + rim) * env * 0.68, -1.0, 1.0)
	return _make_wav(buf)


## Victory hanko chop slam + warm celebratory kagura chime (360ms).
static func _build_victory_stamp() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.360)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var thud := sin(TAU * lerpf(190.0, 88.0, minf(1.0, t * 24.0)) * t) * exp(-t * 54.0) * 0.62 * minf(1.0, t * 1000.0)
		var chime := 0.0
		if t >= 0.024:
			var tc := t - 0.024
			var ce := exp(-tc * 10.5) * minf(1.0, tc * 380.0)
			chime = (sin(TAU * 587.33 * tc) * 0.45 + sin(TAU * 880.0 * tc) * 0.35 + sin(TAU * 1174.66 * tc) * 0.20) * ce * 0.36
		buf[i] = clampf(thud + chime, -1.0, 1.0)
	return _make_wav(buf)


## Solemn muted low taiko beat for defeat report (280ms).
static func _build_defeat_drum() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.280)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 11.0) * minf(1.0, t * 500.0)
		var low := sin(TAU * lerpf(110.0, 58.0, minf(1.0, t * 10.0)) * t) * 0.65 + sin(TAU * 165.0 * t) * 0.18
		buf[i] = clampf(low * env * 0.58, -1.0, 1.0)
	return _make_wav(buf)


## De-click micro fade-in/out (2ms) so procedural PCM streams never pop on playback edges.
static func _smooth_edges(buf: PackedFloat32Array) -> PackedFloat32Array:
	var n := buf.size()
	var ramp := mini(int(SAMPLE_RATE * 0.002), n / 4)
	for i in ramp:
		var w := float(i) / float(maxi(1, ramp))
		buf[i] *= w
		buf[n - 1 - i] *= w
	return buf


## Whisper-soft warm cypress touch when pointer glides across Residence hall targets (30ms).
static func _build_hall_hover() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.030)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4127
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var brush := lp * exp(-t * 480.0) * 0.14
		var env := exp(-t * 145.0) * minf(1.0, t * 1100.0)
		var wood := sin(TAU * 465.0 * t) * 0.62 + sin(TAU * 930.0 * t) * 0.24 + sin(TAU * 1395.0 * t) * exp(-t * 240.0) * 0.10
		buf[i] = clampf((wood * env + brush) * 0.28, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Organic cedar shoji-rail slide + gentle wooden latch settle for opening/closing the Residence drawer.
static func _build_drawer_slide(opening: bool) -> AudioStreamWAV:
	var dur := 0.115 if opening else 0.092
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 6113 if opening else 6221
	var lp := 0.0
	var hp_prev := 0.0
	var latch_t := 0.078 if opening else 0.062
	var latch_f := 355.0 if opening else 270.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.76 + white * 0.24
		var rail := (lp - hp_prev * 0.84) * sin(PI * u) * exp(-u * 1.15) * (0.34 if opening else 0.28)
		hp_prev = lp
		var wood_body := sin(TAU * lerpf(220.0 if opening else 275.0, 305.0 if opening else 205.0, u) * t) * sin(PI * u) * 0.12
		var latch := 0.0
		if t >= latch_t:
			var dt := t - latch_t
			latch = (sin(TAU * latch_f * dt) * 0.66 + sin(TAU * latch_f * 2.04 * dt) * 0.24) * exp(-dt * 125.0) * minf(1.0, dt * 1400.0) * (0.32 if opening else 0.26)
		buf[i] = clampf(rail + wood_body + latch, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Crisp Residence level-up: wooden hanko chop + three-note ascending D5->A5->D6 pentatonic kagura bloom (310ms).
static func _build_level_up() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.310)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var stamp := sin(TAU * lerpf(215.0, 118.0, minf(1.0, t * 28.0)) * t) * exp(-t * 88.0) * minf(1.0, t * 1100.0) * 0.34
		var notes := 0.0
		for spec in [[0.008, 587.33, 16.5, 0.34], [0.046, 880.00, 14.0, 0.36], [0.096, 1174.66, 11.5, 0.26]]:
			var st: float = spec[0]
			if t >= st:
				var dt := t - st
				var f: float = spec[1]
				var dec: float = spec[2]
				var amp: float = spec[3]
				var e := exp(-dt * dec) * minf(1.0, dt * 460.0)
				notes += (sin(TAU * f * dt) * 0.60 + sin(TAU * f * 2.0 * dt) * exp(-dt * 24.0) * 0.26 + sin(TAU * f * 3.0 * dt) * exp(-dt * 36.0) * 0.14) * e * amp
		buf[i] = clampf(stamp + notes, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Japanese blacksmith forge: tamahagane steel inharmonic anvil ring + weighted stump thud + warm quench hiss (280ms).
static func _build_forge_anvil() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.280)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 5741
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.50 + white * 0.50
		var hiss_bp := lp - hp_prev * 0.80
		hp_prev = lp
		# Heavy iron hammer impact + cedar stump body resonance
		var hammer := sin(TAU * lerpf(280.0, 96.0, minf(1.0, t * 38.0)) * t) * exp(-t * 68.0) * minf(1.0, t * 1800.0) * 0.46
		# Authentic tamahagane steel inharmonic partials (1.0, 2.76, 4.07, 5.40 + subtle stereo beat)
		var ring_env := exp(-t * 13.5) * minf(1.0, t * 2000.0)
		var anvil := (
			sin(TAU * 1580.0 * t) * 0.42
			+ sin(TAU * 1586.0 * t) * 0.16
			+ sin(TAU * 4360.0 * t) * exp(-t * 24.0) * 0.24
			+ sin(TAU * 2390.0 * t) * exp(-t * 19.0) * 0.26
			+ sin(TAU * 6430.0 * t) * exp(-t * 42.0) * 0.12
		) * ring_env * 0.42
		var quench := 0.0
		if t >= 0.042 and t <= 0.210:
			var u := (t - 0.042) / 0.168
			quench = hiss_bp * sin(PI * u) * exp(-u * 1.15) * 0.22
		buf[i] = clampf(hammer + anvil + quench, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Welcoming recruit hanko chop + warm E-major pentatonic shrine triad (350ms).
static func _build_recruit_seal() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.350)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var stamp := sin(TAU * lerpf(205.0, 102.0, minf(1.0, t * 24.0)) * t) * exp(-t * 72.0) * minf(1.0, t * 950.0) * 0.44
		var notes := 0.0
		for spec in [[0.014, 659.25, 13.0], [0.068, 987.77, 11.5], [0.128, 1318.51, 9.8]]:
			var start_t: float = spec[0]
			if t >= start_t:
				var dt := t - start_t
				var freq: float = spec[1]
				var decay: float = spec[2]
				var env := exp(-dt * decay) * minf(1.0, dt * 420.0)
				notes += (sin(TAU * freq * dt) * 0.62 + sin(TAU * freq * 2.0 * dt) * exp(-dt * 24.0) * 0.26) * env * 0.28
		buf[i] = clampf(stamp + notes, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Nimble two-step hollow wooden kaidan-dansu staircase footstep with soft scuff transient (148ms).
static func _build_stair_step(going_up: bool) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.168)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3313 if going_up else 3413
	var lp := 0.0
	var f1 := 275.0 if going_up else 365.0
	var f2 := 375.0 if going_up else 250.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.66 + noise * 0.34
		var s1 := (sin(TAU * f1 * t) * 0.60 + sin(TAU * f1 * 2.06 * t) * 0.24 + lp * exp(-t * 240.0) * 0.22) * exp(-t * 86.0) * minf(1.0, t * 900.0) * 0.44
		var s2 := 0.0
		if t >= 0.076:
			var t2 := t - 0.076
			s2 = (sin(TAU * f2 * t2) * 0.60 + sin(TAU * f2 * 2.06 * t2) * 0.24 + lp * exp(-t2 * 240.0) * 0.20) * exp(-t2 * 90.0) * minf(1.0, t2 * 900.0) * 0.42
		buf[i] = clampf(s1 + s2, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Hanging chochin lantern gentle wooden ring & paper bobble (102ms).
static func _build_lantern_sway() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.102)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var n1 := (sin(TAU * 520.0 * t) * 0.58 + sin(TAU * 830.0 * t) * 0.28) * exp(-t * 102.0) * minf(1.0, t * 820.0) * 0.34
		var n2 := 0.0
		if t >= 0.044:
			var t2 := t - 0.044
			n2 = (sin(TAU * 475.0 * t2) * 0.54 + sin(TAU * 760.0 * t2) * 0.24) * exp(-t2 * 110.0) * minf(1.0, t2 * 820.0) * 0.24
		buf[i] = clampf(n1 + n2, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Cozy charcoal hibachi 3-spark ember pop + warm cast-iron kettle steam sigh (155ms).
static func _build_hearth_crackle() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.155)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 8821
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.68 + white * 0.32
		var steam := (lp - hp_prev * 0.86) * sin(PI * u) * exp(-u * 1.05) * 0.34
		hp_prev = lp
		var pops := 0.0
		for spec in [[0.0, 1420.0, 210.0, 0.28], [0.046, 1880.0, 240.0, 0.22], [0.094, 1620.0, 260.0, 0.16]]:
			var st: float = spec[0]
			if t >= st:
				var dt := t - st
				pops += sin(TAU * float(spec[1]) * dt) * exp(-dt * float(spec[2])) * minf(1.0, dt * 1800.0) * float(spec[3])
		buf[i] = clampf(steam + pops, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Delicate katana cold-steel resonance + brief silk-sheath whisper when brushing the sword stand (255ms).
static func _build_blade_ring() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.255)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9311
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.45 + white * 0.55
		var sheath := (lp - hp_prev * 0.88) * exp(-t * 68.0) * minf(1.0, t * 900.0) * 0.16
		hp_prev = lp
		var env := exp(-t * 13.5) * minf(1.0, t * 720.0)
		var ring := (
			sin(TAU * 2180.0 * t) * 0.48
			+ sin(TAU * 3270.0 * t) * exp(-t * 17.0) * 0.32
			+ sin(TAU * 4360.0 * t) * exp(-t * 26.0) * 0.20
		) * env * 0.27
		buf[i] = clampf(sheath + ring, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Serene 2F bronze incense-censer breath & distant singing-bowl overtone (260ms).
static func _build_incense_chime() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.260)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7177
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.78 + white * 0.22
		var breath := (lp - hp_prev * 0.85) * sin(PI * minf(1.0, u * 1.9)) * exp(-u * 2.2) * 0.22
		hp_prev = lp
		var env := exp(-t * 11.5) * minf(1.0, t * 320.0)
		var bowl := (sin(TAU * 784.0 * t) * 0.58 + sin(TAU * 1568.0 * t) * exp(-t * 18.0) * 0.28 + sin(TAU * 2352.0 * t) * exp(-t * 28.0) * 0.14) * env * 0.26
		buf[i] = clampf(breath + bowl, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Clothbound antique codex settling onto walnut desk + soft washi unfold (145ms).
static func _build_book_open() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.145)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 20261
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var thud_env := exp(-t * 58.0) * minf(1.0, t * 480.0)
		var thud_f := lerpf(136.0, 82.0, minf(1.0, t * 18.0))
		var thud := (sin(TAU * thud_f * t) * 0.68 + sin(TAU * 215.0 * t) * exp(-t * 90.0) * 0.22) * thud_env * 0.42
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.76 + white * 0.24
		var bp := lp - hp_prev * 0.84
		hp_prev = lp
		var paper := 0.0
		if t >= 0.026:
			var u := (t - 0.026) / 0.119
			var p_env := sin(PI * clampf(u, 0.0, 1.0)) * exp(-u * 1.15)
			paper = bp * p_env * 0.36
		buf[i] = clampf(thud + paper, -1.0, 1.0)
	return _make_wav(buf)


## Thick multi-leaf volume turn + silk bookmark whisper (128ms).
static func _build_volume_turn() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.128)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 5171
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cutoff := lerpf(0.22, 0.36, clampf(t / 0.128, 0.0, 1.0))
		lp = lp * (1.0 - cutoff) + white * cutoff
		var bp := lp - hp_prev * 0.86
		hp_prev = lp
		var u1 := clampf(t / 0.078, 0.0, 1.0)
		var e1 := sin(PI * u1) * exp(-u1 * 1.1) if t < 0.078 else 0.0
		var e2 := 0.0
		var settle := 0.0
		if t >= 0.042:
			var t2 := t - 0.042
			var u2 := clampf(t2 / 0.086, 0.0, 1.0)
			e2 = sin(PI * u2) * exp(-u2 * 1.45) * 0.82
			settle = sin(TAU * 124.0 * t2) * exp(-t2 * 92.0) * minf(1.0, t2 * 600.0) * 0.16
		buf[i] = clampf(bp * (e1 * 0.44 + e2 * 0.38) + settle, -1.0, 1.0)
	return _make_wav(buf)



static func _build_page_flip() -> AudioStreamWAV:
	return Foley.material("paper", 0)

## Soft calligraphic brush bristle sweep across washi fiber (54ms).
static func _build_ink_brush() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.054)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 6133
	for i in count:
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.56 + white * 0.44
		var hp := lp - hp_prev * 0.92
		hp_prev = lp
		var env := sin(PI * u) * exp(-u * 1.1)
		buf[i] = clampf(hp * env * 0.34, -1.0, 1.0)
	return _make_wav(buf)


## Kyoto cedar sliding shoji bolt click: warm wood slide + rising/falling peg seat (44ms / 40ms).
static func _build_wood_bolt(engaging: bool) -> AudioStreamWAV:
	var dur := 0.044 if engaging else 0.040
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 7103 if engaging else 7109
	var f_start := 410.0 if engaging else 470.0
	var f_end := 630.0 if engaging else 290.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var slide := lp * sin(PI * clampf(t / 0.016, 0.0, 1.0)) * 0.16 if t < 0.016 else 0.0
		var peg := 0.0
		if t >= 0.008:
			var tp := t - 0.008
			var env := exp(-tp * (128.0 if engaging else 142.0)) * minf(1.0, tp * 2200.0)
			var f := lerpf(f_start, f_end, clampf(tp * 48.0, 0.0, 1.0))
			var body := sin(TAU * f * tp) * 0.62 + sin(TAU * f * 2.12 * tp) * 0.24
			var brass := sin(TAU * 1940.0 * tp) * exp(-tp * 210.0) * (0.14 if engaging else 0.04)
			peg = (body + brass) * env * 0.50
		buf[i] = clampf(slide + peg, -1.0, 1.0)
	return _make_wav(buf)


## Antique brass clasp snap for Developer Mode latch & abacus toggle (68ms).
static func _build_brass_latch() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.068)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 8419
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var click := noise * exp(-t * 580.0) * 0.28
		var seat := sin(TAU * lerpf(320.0, 185.0, minf(1.0, t * 42.0)) * t) * exp(-t * 105.0) * minf(1.0, t * 2400.0) * 0.42
		var brass := (
			sin(TAU * 1680.0 * t) * 0.46
			+ sin(TAU * 2520.0 * t) * exp(-t * 52.0) * 0.30
			+ sin(TAU * 3840.0 * t) * exp(-t * 85.0) * 0.16
		) * exp(-t * 58.0) * minf(1.0, t * 2200.0) * 0.34
		buf[i] = clampf(click + seat + brass, -1.0, 1.0)
	return _make_wav(buf)


## Feather-light brass vernier scale detent tick for sliders (18ms).
static func _build_vernier_tick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.018)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3313
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var env := exp(-t * 280.0) * minf(1.0, t * 3200.0)
		var ping := sin(TAU * 1240.0 * t) * 0.52 + sin(TAU * 2480.0 * t) * 0.26 + noise * 0.18
		buf[i] = clampf(ping * env * 0.30, -1.0, 1.0)
	return _make_wav(buf)


## Warm smithy leather bellows rush + glowing charcoal flare for smelting (165ms).
static func _build_furnace_bellows() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 6427
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cutoff := lerpf(0.14, 0.36, sin(PI * u))
		lp = lp * (1.0 - cutoff) + white * cutoff
		var air := (lp - hp_prev * 0.72) * sin(PI * u) * exp(-u * 0.65) * 0.58
		hp_prev = lp
		var hearth := sin(TAU * lerpf(98.0, 142.0, u) * t) * sin(PI * u) * 0.22
		var ember := 0.0
		if t >= 0.055:
			var te := t - 0.055
			ember = sin(TAU * 1580.0 * te) * exp(-te * 190.0) * minf(1.0, te * 1800.0) * 0.22
		buf[i] = clampf(air + hearth + ember, -1.0, 1.0)
	return _make_wav(buf)


## Ceramic oil flask clink + gentle simmering herb-oil pour (180ms).
static func _build_oil_brew() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.180)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp_prev := 0.0
	var seed_val := 9719
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.66 + white * 0.34
		var bp := lp - hp_prev * 0.85
		hp_prev = lp
		# Warm stoneware flask tap at 0ms
		var clink := (
			sin(TAU * 1180.0 * t) * 0.52
			+ sin(TAU * 2120.0 * t) * exp(-t * 48.0) * 0.32
		) * exp(-t * 42.0) * minf(1.0, t * 2200.0) * 0.36
		# Soft bubbling oil glug (two gentle rising pitches)
		var b1 := 0.0
		if t >= 0.028:
			var t1 := t - 0.028
			var f1 := lerpf(320.0, 540.0, clampf(t1 * 18.0, 0.0, 1.0))
			b1 = sin(TAU * f1 * t1) * exp(-t1 * 34.0) * minf(1.0, t1 * 650.0) * 0.30
		var b2 := 0.0
		if t >= 0.078:
			var t2 := t - 0.078
			var f2 := lerpf(420.0, 690.0, clampf(t2 * 18.0, 0.0, 1.0))
			b2 = sin(TAU * f2 * t2) * exp(-t2 * 30.0) * minf(1.0, t2 * 650.0) * 0.26
		var shimmer := bp * sin(PI * clampf((t - 0.020) / 0.145, 0.0, 1.0)) * 0.16 if t >= 0.020 else 0.0
		buf[i] = clampf(clink + b1 + b2 + shimmer, -1.0, 1.0)
	return _make_wav(buf)


## Light cold-iron hammer tap on anvil horn for medallion & tool selection (64ms).
static func _build_anvil_tink() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.064)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 4817
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var hit := noise * exp(-t * 640.0) * 0.22
		var tink := (
			sin(TAU * 1920.0 * t) * 0.50
			+ sin(TAU * 2980.0 * t) * exp(-t * 48.0) * 0.32
			+ sin(TAU * 4320.0 * t) * exp(-t * 72.0) * 0.18
		) * exp(-t * 46.0) * minf(1.0, t * 2400.0) * 0.34
		buf[i] = clampf(tink + hit, -1.0, 1.0)
	return _make_wav(buf)


## Crisp wooden soroban (Japanese abacus) bead double clack for tally/price selection (48ms).
static func _build_abacus_clack() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.048)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7129
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var c1 := (sin(TAU * 1380.0 * t) * 0.62 + sin(TAU * 2240.0 * t) * 0.30 + noise * 0.20) * exp(-t * 210.0) * minf(1.0, t * 2800.0)
		var c2 := 0.0
		if t >= 0.014:
			var t2 := t - 0.014
			c2 = (sin(TAU * 1640.0 * t2) * 0.56 + sin(TAU * 2680.0 * t2) * 0.24 + noise * 0.16) * exp(-t2 * 230.0) * minf(1.0, t2 * 2800.0)
		buf[i] = clampf((c1 * 0.38 + c2 * 0.32), -1.0, 1.0)
	return _make_wav(buf)


## Delicate brass suzu merchant bell shimmer for restocking daily goods (155ms).
static func _build_lucky_bell() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.155)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var b1 := (sin(TAU * 2180.0 * t) * 0.45 + sin(TAU * 3290.0 * t) * 0.32 + sin(TAU * 4620.0 * t) * 0.18) * exp(-t * 28.0) * minf(1.0, t * 1800.0)
		var b2 := 0.0
		if t >= 0.042:
			var t2 := t - 0.042
			b2 = (sin(TAU * 2460.0 * t2) * 0.42 + sin(TAU * 3710.0 * t2) * 0.28 + sin(TAU * 5180.0 * t2) * 0.15) * exp(-t2 * 24.0) * minf(1.0, t2 * 1800.0)
		buf[i] = clampf((b1 * 0.30 + b2 * 0.28), -1.0, 1.0)
	return _make_wav(buf)


## Warm paulownia chest brass clasp & soft wood lid settle (82ms).
static func _build_chest_latch() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.082)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 5189
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var brass := (sin(TAU * 1480.0 * t) * 0.42 + sin(TAU * 2960.0 * t) * 0.22) * exp(-t * 140.0) * minf(1.0, t * 2400.0)
		var thud := 0.0
		if t >= 0.018:
			var t2 := t - 0.018
			thud = (sin(TAU * 210.0 * t2) * 0.65 + noise * 0.18) * exp(-t2 * 75.0) * minf(1.0, t2 * 1600.0)
		buf[i] = clampf(brass * 0.28 + thud * 0.36, -1.0, 1.0)
	return _make_wav(buf)


## Crisp glazed celadon porcelain tap for curio inspection & placement (78ms).
static func _build_porcelain_tap() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.078)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 8231
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var click := noise * exp(-t * 920.0) * 0.16
		var ring := (
			sin(TAU * 2340.0 * t) * 0.48
			+ sin(TAU * 3680.0 * t) * exp(-t * 52.0) * 0.30
			+ sin(TAU * 5420.0 * t) * exp(-t * 88.0) * 0.14
		) * exp(-t * 42.0) * minf(1.0, t * 2600.0) * 0.34
		buf[i] = clampf(click + ring, -1.0, 1.0)
	return _make_wav(buf)


## Soft dyed-silk & braided cord rustle for keepsakes and gift boxes (95ms).
static func _build_silk_rustle() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.095)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var prev := 0.0
	var seed_val := 4157
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.58 + white * 0.42
		var hp := lp - prev * 0.84
		prev = lp
		var env := sin(PI * u) * exp(-u * 0.85)
		var shimmer := sin(TAU * 1860.0 * t) * exp(-t * 68.0) * 0.08
		buf[i] = clampf(hp * env * 0.52 + shimmer, -1.0, 1.0)
	return _make_wav(buf)


## Delicate granular golden-sand flow for flipping sandglass or sprinkling temper sand (165ms).
static func _build_sand_pour() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var prev := 0.0
	var seed_val := 6197
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.44 + white * 0.56
		var bp := lp - prev * 0.88
		prev = lp
		var grain := 0.65 + 0.35 * sin(TAU * 42.0 * t)
		var env := sin(PI * u) * exp(-u * 0.55)
		var glass := sin(TAU * 1720.0 * t) * exp(-t * 64.0) * minf(1.0, t * 1800.0) * 0.16
		buf[i] = clampf(bp * env * grain * 0.48 + glass, -1.0, 1.0)
	return _make_wav(buf)


## Warm incense match spark + distant temple bronze overtone (210ms).
static func _build_incense_ignite() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.210)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 3181
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + white * 0.38
		var spark := lp * exp(-t * 58.0) * minf(1.0, t * 1600.0) * 0.24
		var chime := 0.0
		if t >= 0.025:
			var tc := t - 0.025
			chime = (
				sin(TAU * 988.0 * tc) * 0.46
				+ sin(TAU * 1976.0 * tc) * exp(-tc * 22.0) * 0.22
				+ sin(TAU * 2964.0 * tc) * exp(-tc * 36.0) * 0.10
			) * exp(-tc * 13.0) * minf(1.0, tc * 900.0) * 0.28
		buf[i] = clampf(spark + chime, -1.0, 1.0)
	return _make_wav(buf)


## Drawstring cloth pouch cinch + muffled bronze coin clink for consignment arming (105ms).
static func _build_pouch_cinch() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.105)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 9043
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.70 + white * 0.30
		var cloth := lp * sin(PI * u) * 0.26
		var coin1 := 0.0
		if t >= 0.024:
			var t1 := t - 0.024
			coin1 = (sin(TAU * 2680.0 * t1) * 0.48 + sin(TAU * 4120.0 * t1) * 0.24) * exp(-t1 * 62.0) * minf(1.0, t1 * 2400.0) * 0.26
		var coin2 := 0.0
		if t >= 0.052:
			var t2 := t - 0.052
			coin2 = (sin(TAU * 2940.0 * t2) * 0.44 + sin(TAU * 4480.0 * t2) * 0.20) * exp(-t2 * 56.0) * minf(1.0, t2 * 2400.0) * 0.22
		buf[i] = clampf(cloth + coin1 + coin2, -1.0, 1.0)
	return _make_wav(buf)


## Subtle warm oil-lamp wick crackle & flame bloom when tapping the desk lamp (110ms).
static func _build_lamp_wick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.110)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 2749
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.78 + white * 0.22
		var bloom := (lp * 0.34 + sin(TAU * lerpf(160.0, 240.0, u) * t) * 0.20) * sin(PI * u) * exp(-u * 0.6)
		var snap := white * exp(-t * 380.0) * 0.22
		buf[i] = clampf(bloom + snap, -1.0, 1.0)
	return _make_wav(buf)


## Multi-layer ceramic/wood pickup tap when lifting a shop item off a cedar shelf (56ms).
static func _build_shop_pick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.056)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 3141
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var env := minf(1.0, t * 3600.0)
		var wood_cavity := sin(TAU * (310.0 - 45.0 * t) * t) * exp(-t * 115.0) * 0.34
		var ceramic := (sin(TAU * 890.0 * t) * 0.44 + sin(TAU * 1510.0 * t) * 0.24 + sin(TAU * 2340.0 * t) * 0.14) * exp(-t * 135.0)
		var brush := (noise - lp) * exp(-t * 190.0) * 0.18
		buf[i] = clampf((wood_cavity + ceramic + brush) * env * 0.44, -1.0, 1.0)
	return _make_wav(buf)


## Tactile velvet-lined urushi lacquer tray settle with subtle secondary micro-settle (82ms).
static func _build_shop_place() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.082)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 6283
	var lp := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.78 + noise * 0.22
		var cavity := (sin(TAU * (168.0 - 30.0 * t) * t) * 0.62 + sin(TAU * 318.0 * t) * 0.26 + sin(TAU * 610.0 * t) * 0.12) * exp(-t * 74.0) * minf(1.0, t * 2600.0)
		var felt := lp * exp(-t * 110.0) * 0.22
		var settle := 0.0
		if t >= 0.022:
			var t2 := t - 0.022
			settle = (sin(TAU * 245.0 * t2) * 0.34 + sin(TAU * 520.0 * t2) * 0.14) * exp(-t2 * 130.0) * minf(1.0, t2 * 2400.0)
		buf[i] = clampf((cavity + felt + settle * 0.55) * 0.48, -1.0, 1.0)
	return _make_wav(buf)


## Brass balance scale fulcrum ping & twin delicate hanging chain settles (165ms).
static func _build_shop_scale_tip() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.165)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var beat := 0.88 + 0.12 * sin(TAU * 9.0 * t)
		var p1 := (sin(TAU * 1820.0 * t) * 0.42 + sin(TAU * 2895.0 * t) * 0.28 + sin(TAU * 4420.0 * t) * 0.16) * beat * exp(-t * 32.0) * minf(1.0, t * 2400.0)
		var p2 := 0.0
		if t >= 0.028:
			var t2 := t - 0.028
			p2 = (sin(TAU * 3140.0 * t2) * 0.36 + sin(TAU * 4710.0 * t2) * 0.20) * exp(-t2 * 38.0) * minf(1.0, t2 * 2600.0)
		var p3 := 0.0
		if t >= 0.064:
			var t3 := t - 0.064
			p3 = (sin(TAU * 2460.0 * t3) * 0.26 + sin(TAU * 3920.0 * t3) * 0.15) * exp(-t3 * 30.0) * minf(1.0, t3 * 2200.0)
		buf[i] = clampf((p1 * 0.30 + p2 * 0.22 + p3 * 0.18), -1.0, 1.0)
	return _make_wav(buf)


## Six staggered antique koban gold coins tumbling into a hollow cedar Zenibako (290ms).
static func _build_shop_coin_cascade() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.290)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var strikes := [
		[0.000, 2610.0, 0.32],
		[0.028, 2940.0, 0.29],
		[0.058, 3290.0, 0.27],
		[0.094, 2760.0, 0.25],
		[0.136, 3480.0, 0.22],
		[0.178, 3110.0, 0.19],
	]
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var s := 0.0
		for st in strikes:
			var dt := t - float(st[0])
			if dt >= 0.0:
				var f1 := float(st[1])
				var amp := float(st[2])
				var env := minf(1.0, dt * 3200.0)
				# Inharmonic brass/gold disc partials + hollow wooden box landing thump
				var metal := (
					sin(TAU * f1 * dt) * 0.48
					+ sin(TAU * (f1 * 1.48) * dt) * 0.28
					+ sin(TAU * (f1 * 2.13) * dt) * 0.16
					+ sin(TAU * (f1 * 2.89) * dt) * 0.08
				) * exp(-dt * 28.0)
				var box_thump := sin(TAU * 212.0 * dt) * exp(-dt * 120.0) * 0.22
				s += (metal + box_thump) * env * amp
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


## Whisper-soft spherical bronze Suzu bell shimmer with natural beating decay (185ms).
static func _build_shop_bell_brush() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.185)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 5501
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var beat := 0.84 + 0.16 * sin(TAU * 5.6 * t)
		var chime := (
			sin(TAU * 2420.0 * t) * 0.42
			+ sin(TAU * 3690.0 * t) * 0.28
			+ sin(TAU * 5210.0 * t) * 0.18
			+ sin(TAU * 6840.0 * t) * 0.10
		) * beat * exp(-t * 19.0) * minf(1.0, t * 1800.0)
		var silk := noise * exp(-t * 85.0) * 0.05
		buf[i] = clampf(chime * 0.28 + silk, -1.0, 1.0)
	return _make_wav(buf)


## Dual-phase indigo cotton furoshiki cloth rustle for wrapping deals or turning bundle pages (155ms).
static func _build_shop_wrap_cloth() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.155)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 9173
	var lp1 := 0.0
	var lp2 := 0.0
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp1 = lp1 * 0.65 + noise * 0.35
		lp2 = lp2 * 0.86 + lp1 * 0.14
		var bp := lp1 - lp2
		var p1 := sin(PI * clampf(t / 0.088, 0.0, 1.0)) * exp(-t * 10.0) if t < 0.088 else 0.0
		var p2 := sin(PI * clampf((t - 0.062) / 0.093, 0.0, 1.0)) * exp(-(t - 0.062) * 14.0) * 0.78 if t >= 0.062 else 0.0
		buf[i] = clampf(bp * (p1 + p2) * 0.56, -1.0, 1.0)
	return _make_wav(buf)


## Hollow cedar Zenibako double knuckle-knock with subtle iron latch rattle (125ms).
static func _build_shop_shortage_knock() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.125)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var seed_val := 7717
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		var k1 := (sin(TAU * 228.0 * t) * 0.58 + sin(TAU * 452.0 * t) * 0.26 + sin(TAU * 780.0 * t) * 0.10 + noise * 0.08) * exp(-t * 78.0) * minf(1.0, t * 2800.0)
		var k2 := 0.0
		if t >= 0.046:
			var t2 := t - 0.046
			k2 = (sin(TAU * 204.0 * t2) * 0.56 + sin(TAU * 418.0 * t2) * 0.24 + sin(TAU * 710.0 * t2) * 0.10) * exp(-t2 * 76.0) * minf(1.0, t2 * 2800.0)
		buf[i] = clampf((k1 * 0.44 + k2 * 0.38), -1.0, 1.0)
	return _make_wav(buf)


## Wooden andon desk lantern cedar latch + gentle wick flare/puff toggle (110ms).
static func _build_lantern_flick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.110)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 8231
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cut := lerpf(0.18, 0.42, sin(PI * u))
		lp = lp * (1.0 - cut) + white * cut
		var bp := lp - hp * 0.78
		hp = lp
		var wood_tick := (sin(TAU * 365.0 * t) * 0.65 + sin(TAU * 790.0 * t) * 0.25) * exp(-t * 165.0) * minf(1.0, t * 2600.0) * 0.30
		var flame_whoosh := bp * sin(PI * u) * exp(-u * 0.78) * 0.44
		var spark := 0.0
		if t >= 0.014:
			var ts := t - 0.014
			spark = (sin(TAU * 1920.0 * ts) * 0.6 + sin(TAU * 3140.0 * ts) * 0.4) * exp(-ts * 195.0) * 0.14
		buf[i] = clampf(wood_tick + flame_whoosh + spark, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Light antique brass magnifying loupe lifted from leather desk mat (72ms).
static func _build_loupe_pick() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.072)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 3917
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.62 + noise * 0.38
		var leather := lp * exp(-t * 145.0) * minf(1.0, t * 900.0) * 0.16
		var rim := (
			sin(TAU * 1620.0 * t) * 0.44
			+ sin(TAU * 2790.0 * t) * exp(-t * 48.0) * 0.32
			+ sin(TAU * 4180.0 * t) * exp(-t * 82.0) * 0.18
		) * exp(-t * 44.0) * minf(1.0, t * 2400.0) * 0.34
		buf[i] = clampf(rim + leather, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Brass loupe gently set down on desk felt & walnut wood (84ms).
static func _build_loupe_put() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.084)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 4153
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var noise := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.68 + noise * 0.32
		var thud := sin(TAU * lerpf(232.0, 126.0, minf(1.0, t * 34.0)) * t) * exp(-t * 82.0) * minf(1.0, t * 2100.0) * 0.38
		var brass := 0.0
		if t >= 0.009:
			var tb := t - 0.009
			brass = (sin(TAU * 1460.0 * tb) * 0.46 + sin(TAU * 2540.0 * tb) * 0.26 + sin(TAU * 3720.0 * tb) * 0.14) * exp(-tb * 70.0) * minf(1.0, tb * 2200.0) * 0.25
		buf[i] = clampf(thud + brass + lp * exp(-t * 360.0) * 0.14, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Soft handmade washi corner friction while dragging page edge (84ms).
static func _build_page_drag() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.084)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 6073
	for i in count:
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cut := lerpf(0.36, 0.56, sin(PI * u))
		lp = lp * (1.0 - cut) + white * cut
		var bp := lp - hp * 0.84
		hp = lp
		buf[i] = clampf(bp * sin(PI * u) * 0.36, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Silk bookmark ribbon pull & gentle taut snap-back against book spine (120ms).
static func _build_ribbon_pull() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.120)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 9311
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.48 + white * 0.52
		var silk := (lp - hp * 0.87) * sin(PI * u) * 0.32
		hp = lp
		var snap := 0.0
		if t >= 0.050:
			var ts := t - 0.050
			snap = (sin(TAU * lerpf(520.0, 310.0, minf(1.0, ts * 24.0)) * ts) * 0.72 + sin(TAU * 980.0 * ts) * exp(-ts * 120.0) * 0.28) * exp(-ts * 68.0) * minf(1.0, ts * 2000.0) * 0.25
		buf[i] = clampf(silk + snap, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Multi-grain dry charcoal & ink-rubbing dust brush over stone specimen print (145ms).
static func _build_rubbing_dust() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.145)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 5519
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.42 + white * 0.58
		var grains := 0.65 + 0.22 * sin(TAU * 31.0 * t) + 0.13 * cos(TAU * 53.0 * t + 0.9)
		var grit := (lp - hp * 0.72) * sin(PI * u) * grains * 0.32
		hp = lp
		buf[i] = clampf(grit, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Crisp translucent mulberry-washi margin slip gliding out with delicate fold settle (105ms).
static func _build_slip_slide() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.105)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var hp := 0.0
	var seed_val := 7817
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		var u := float(i) / float(count)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		var cutoff := lerpf(0.28, 0.60, sin(PI * u))
		lp = lp * (1.0 - cutoff) + white * cutoff
		var paper := (lp - hp * 0.85) * sin(PI * u) * 0.39
		hp = lp
		var crease := sin(TAU * 760.0 * t) * exp(-t * 155.0) * 0.12 if t < 0.024 else 0.0
		var settle := 0.0
		if t >= 0.068:
			var ts := t - 0.068
			settle = sin(TAU * 510.0 * ts) * exp(-ts * 170.0) * 0.10
		buf[i] = clampf(paper + crease + settle, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))


## Antique celadon porcelain vermilion paste dip + crisp boxwood hanko chop press (118ms).
static func _build_seal_dip() -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * 0.118)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var seed_val := 6197
	for i in count:
		var t := float(i) / float(SAMPLE_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7FFFFFFF
		var white := (float(seed_val) / 1073741824.0) - 1.0
		lp = lp * 0.64 + white * 0.36
		# Soft porcelain rim clink + paste press at 0ms.
		var clink := (sin(TAU * 1340.0 * t) * 0.42 + sin(TAU * 2680.0 * t) * 0.24) * exp(-t * 95.0) * minf(1.0, t * 2400.0) * 0.26
		# Weighted wooden hanko stamp thud onto washi paper at 34ms.
		var stamp := 0.0
		if t >= 0.034:
			var ts := t - 0.034
			var freq := lerpf(212.0, 108.0, minf(1.0, ts * 28.0))
			stamp = (sin(TAU * freq * ts) * 0.72 + sin(TAU * 465.0 * ts) * exp(-ts * 140.0) * 0.24 + lp * exp(-ts * 420.0) * 0.22) * exp(-ts * 68.0) * minf(1.0, ts * 2000.0) * 0.48
		buf[i] = clampf(clink + stamp, -1.0, 1.0)
	return _make_wav(_smooth_edges(buf))

## Crisp steel-on-steel parry deflect clang with bright Japanese blade overtones (195ms).
static func _build_parry_clang() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.195))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4129
	Foley.add_filtered_noise(mix, 0, 0.036, "hp", 3600.0, 1650.0, 1.4, 0.001, 110.0, 0.56, rng, 0.06)
	Foley.add_sub_thump(mix, 0, 0.065, 290.0, 125.0, 0.34, 48.0)
	Foley.add_modal_bank(mix, roundi(0.002 * Foley.RATE), 0.19, 1240.0, [1.0, 1.82, 2.94, 4.38], [0.54, 0.34, 0.22, 0.12], [18.0, 28.0, 44.0, 72.0], 0.58, -0.04)
	return _make_wav(_smooth_edges(mix))


## Solid iron-bound shield block thud with damped steel rim ring (170ms).
static func _build_guard_block() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.170))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4231
	Foley.add_sub_thump(mix, 0, 0.11, 185.0, 64.0, 0.68, 30.0)
	Foley.add_filtered_noise(mix, 0, 0.045, "bp", 2200.0, 820.0, 1.3, 0.001, 88.0, 0.50, rng, 0.04)
	Foley.add_modal_bank(mix, roundi(0.003 * Foley.RATE), 0.16, 690.0, [1.0, 1.56, 2.42, 3.68], [0.50, 0.30, 0.18, 0.10], [24.0, 38.0, 62.0, 96.0], 0.52, 0.04)
	return _make_wav(_smooth_edges(mix))


## Hard chitin / kinetic ward shield resonant bounce deflect (165ms).
static func _build_shell_deflect() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.165))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4337
	Foley.add_filtered_noise(mix, 0, 0.040, "hp", 3000.0, 1300.0, 1.5, 0.001, 95.0, 0.46, rng, 0.08)
	Foley.add_modal_bank(mix, 0, 0.15, 980.0, [1.0, 2.18, 3.65], [0.52, 0.28, 0.14], [22.0, 40.0, 70.0], 0.54, -0.18)
	Foley.add_sub_thump(mix, 0, 0.085, 225.0, 92.0, 0.44, 38.0)
	return _make_wav(_smooth_edges(mix))


## Clean low-end impact foundation layered under heavy/elemental strikes (155ms).
static func _build_heavy_sub() -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	mix.resize(int(SAMPLE_RATE * 0.155))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4441
	Foley.add_sub_thump(mix, 0, 0.15, 142.0, 44.0, 0.72, 16.0)
	Foley.add_filtered_noise(mix, 0, 0.055, "lp", 480.0, 160.0, 0.9, 0.002, 34.0, 0.36, rng)
	return _make_wav(_smooth_edges(mix))


## Cache two subtle stereo positions on each source sample so eviction follows the mono sample.
static func _side_sample(source: AudioStreamWAV, side: int) -> AudioStreamWAV:
	if source.stereo or source.format != AudioStreamWAV.FORMAT_16_BITS:
		return source
	var key := &"pan_left" if side < 0 else &"pan_right"
	if source.has_meta(key):
		return source.get_meta(key)
	var mono := source.data
	var stereo := PackedByteArray()
	stereo.resize(mono.size() * 2)
	var left_gain := 1.0 if side < 0 else 0.64
	var right_gain := 0.64 if side < 0 else 1.0
	for i in range(0, mono.size(), 2):
		var sample := mono.decode_s16(i)
		stereo.encode_s16(i * 2, roundi(sample * left_gain))
		stereo.encode_s16(i * 2 + 2, roundi(sample * right_gain))
	var stream := AudioStreamWAV.new()
	stream.format = source.format
	stream.mix_rate = source.mix_rate
	stream.stereo = true
	stream.data = stereo
	source.set_meta(key, stream)
	return stream
