extends Node
## Subtle procedural Japanese Foley UI audio (hinoki wood knock, washi rustle, lacquer stamp, soft temple chime).
## Zero external audio assets; caches 22.05kHz PCM buffers on first playback and stays silent in headless runs.

const CharacterFoley := preload("res://scripts/views/shared/audio/character_foley.gd")
var _actor_samples := {}
var _warming := {}
var _warm_queue: Array[String] = []
var _warm_busy := false
const ACTOR_CACHE_LIMIT := 64
const WARM_BATCH := 3
const Foley := preload("res://scripts/views/shared/audio/procedural_foley.gd")
const ForgeFoley := preload("res://scripts/views/shared/audio/forge_foley.gd")
const UiAudioSynth := preload("res://scripts/views/shared/audio/ui_audio_synth.gd")
const BattleSfx := preload("res://scripts/views/expedition/battle/battle_sfx.gd")
var _variant_index := {}
const SAMPLE_RATE := 22050
const BATTLE_REPORT_CUES := BattleSfx.BATTLE_REPORT_CUES
const SPECIAL_IMPACTS := BattleSfx.SPECIAL_IMPACTS
const LIGHT_IMPACTS := BattleSfx.LIGHT_IMPACTS
const HEAVY_IMPACTS := BattleSfx.HEAVY_IMPACTS
const CRITICAL_CUES := BattleSfx.CRITICAL_CUES
const SETTLEMENT_CUES := BattleSfx.SETTLEMENT_CUES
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
	"finisher_zing": 180,
	"danger_glint": 280,
	"dissolve_ash": 240,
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
	"festival_taiko_far": 280,
	"festival_kagura_bell": 240,
	"festival_sleigh_bell": 240,
	"festival_night_owl": 320,
	"festival_lantern_whoosh": 280,
	"festival_market_chime": 220,
	"festival_star_chime": 260,
	"festival_firework_crackle": 320,
	"festival_new_year_bell": 420,
	"wind_chime": 260,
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
	"scroll_unfurl": 90,
	"loot_clink": 120,
	"plaque_tap": 55,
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
	"festival_taiko_far": -15.5, "festival_kagura_bell": -16.5, "festival_sleigh_bell": -16.5,
	"festival_night_owl": -17.0, "festival_lantern_whoosh": -16.0, "festival_market_chime": -16.5,
	"festival_star_chime": -17.0, "festival_firework_crackle": -15.0, "festival_new_year_bell": -14.5,
	"wind_chime": -19.5,
	"ema_hover": -25.0,
	"hall_hover": -25.5,
	"focus_tick": -22.0,
	"wood": -16.5,
	"paper": -17.5,
	"water": -16.5,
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
	"shoji_slide", "shoji_settle", "ledger_open", "tea_served",
	"coin_spill", "ingot_clink", "hide_fold", "powder_shift", "amber_tap",
	"cart_roll", "stone_lantern", "ritual_bells",
	"festival_taiko_far", "festival_kagura_bell", "festival_sleigh_bell",
	"festival_night_owl", "festival_lantern_whoosh", "festival_market_chime",
	"festival_star_chime", "festival_firework_crackle", "festival_new_year_bell",
	"wind_chime",
	"blade_hit", "heavy_hit", "heavy_sub", "parry_clang", "guard_block", "shell_deflect", "finisher_zing", "danger_glint", "dissolve_ash", "arrow_hit", "fireball_boom",
	"unit_down", "wave_drum", "victory_stamp", "defeat_drum",
	"taiko_war_drum", "hanko_stamp", "flask_cork", "clapper_pause",
	"gong_warn", "gong_retreat", "hourglass_flip", "banner_flutter",
	"blade_hover", "blade_unsheathe", "scroll_unfurl", "loot_clink", "plaque_tap",
]
var enabled := true
var _is_headless := false
var _ui_poly: PolyphonicSfxPlayer
var _sfx_poly: PolyphonicSfxPlayer
var _preview_player: AudioStreamPlayer
var _streams: Dictionary = {}
var _last_play_by_kind := {}
var _last_ordinary_release_by_side := {}
var _battle_window: Array[int] = []
var _background_window: Array[int] = []
var _recent_impacts: Array[int] = []
var _impact_combo := 0
var _last_impact_ms := -10000
var _impact_duck_until := 0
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
	_ui_poly = PolyphonicSfxPlayer.new(12, AudioService.BUS_UI)
	_ui_poly.name = "UiPolyphonic"
	add_child(_ui_poly)
	_sfx_poly = PolyphonicSfxPlayer.new(16, AudioService.BUS_SFX)
	_sfx_poly.name = "SfxPolyphonic"
	add_child(_sfx_poly)
	_preview_player = AudioStreamPlayer.new()
	_preview_player.name = "MasterPreview"
	_preview_player.bus = AudioService.resolve_bus(AudioService.BUS_MASTER)
	add_child(_preview_player)


func active_voice_count() -> int:
	var count := 0
	if _ui_poly != null:
		count += _ui_poly.active_voice_count()
	if _sfx_poly != null:
		count += _sfx_poly.active_voice_count()
	return count

static func _has_variants(source: String) -> bool:
	return source in ["wood", "paper", "water", "blade_hit", "arrow_hit"] or Foley.CONTACTS.has(source)


static func _make_variant(source: String, index: int) -> AudioStreamWAV:
	return Foley.contacts(source, index) if Foley.CONTACTS.has(source) else Foley.material(source, index)


func _stream_for(kind: String) -> AudioStreamWAV:
	var source := "paper" if kind == "page_flip" else kind
	if _has_variants(source):
		var index := int(_variant_index.get(kind, 0))
		_variant_index[kind] = (index + 1) % 3
		var key := "%s/%d" % [source, index]
		if not _streams.has(key):
			_streams[key] = _make_variant(source, index)
		return _streams[key]
	if not _streams.has(kind):
		_streams[kind] = _build_cue(kind)
	return _streams[kind]

static func _build_cue(kind: String) -> AudioStreamWAV:
	match kind:
		"bellows_draw": return ForgeFoley.build_bellows_draw()
		"molten_pour": return ForgeFoley.build_molten_pour()
		"quench_hiss": return ForgeFoley.build_quench_hiss()
		"cork_pop": return ForgeFoley.build_cork_pop()
		"oil_pour": return ForgeFoley.build_oil_pour()
	var battle_stream := BattleSfx.build_cue(kind)
	if battle_stream != null:
		return battle_stream
	return UiAudioSynth.build_cue(kind)


static func _build_page_flip() -> AudioStreamWAV:
	return UiAudioSynth._build_page_flip()


static func _build_book_open() -> AudioStreamWAV:
	return UiAudioSynth._build_book_open()


static func _build_volume_turn() -> AudioStreamWAV:
	return UiAudioSynth._build_volume_turn()


static func _build_ink_brush() -> AudioStreamWAV:
	return UiAudioSynth._build_ink_brush()


static func _build_lantern_flick() -> AudioStreamWAV:
	return UiAudioSynth._build_lantern_flick()


static func _build_loupe_pick() -> AudioStreamWAV:
	return UiAudioSynth._build_loupe_pick()


static func _build_loupe_put() -> AudioStreamWAV:
	return UiAudioSynth._build_loupe_put()


static func _build_page_drag() -> AudioStreamWAV:
	return UiAudioSynth._build_page_drag()


static func _build_ribbon_pull() -> AudioStreamWAV:
	return UiAudioSynth._build_ribbon_pull()


static func _build_rubbing_dust() -> AudioStreamWAV:
	return UiAudioSynth._build_rubbing_dust()


static func _build_slip_slide() -> AudioStreamWAV:
	return UiAudioSynth._build_slip_slide()


static func _build_seal_dip() -> AudioStreamWAV:
	return UiAudioSynth._build_seal_dip()


static func _build_parry_clang() -> AudioStreamWAV:
	return BattleSfx._build_parry_clang()


static func _build_guard_block() -> AudioStreamWAV:
	return BattleSfx._build_guard_block()


static func _build_shell_deflect() -> AudioStreamWAV:
	return BattleSfx._build_shell_deflect()


static func _build_heavy_sub() -> AudioStreamWAV:
	return BattleSfx._build_heavy_sub()


static func _build_finisher_zing() -> AudioStreamWAV:
	return BattleSfx._build_finisher_zing()


static func _build_danger_glint() -> AudioStreamWAV:
	return BattleSfx._build_danger_glint()


static func _build_dissolve_ash() -> AudioStreamWAV:
	return BattleSfx._build_dissolve_ash()


static func _side_sample(source: AudioStreamWAV, side: int) -> AudioStreamWAV:
	return BattleSfx.side_sample(source, side)

func set_enabled(value: bool) -> void:
	enabled = value


func _cache_actor(kind: String, sample: AudioStreamWAV) -> void:
	if _actor_samples.size() >= ACTOR_CACHE_LIMIT:
		_actor_samples.erase(_actor_samples.keys()[0])
	_actor_samples[kind] = sample


# The worker only receives immutable cache keys. Playback owns the cache,
# variant counters and sound admission, including any cold misses during baking.
static func _bake_batch(keys: Array) -> Dictionary:
	var baked := {}
	for key: String in keys:
		if key.begins_with("actor:"):
			baked[key] = CharacterFoley.render(key.get_slice(":", 1), key.get_slice(":", 2))
		elif "/" in key:
			baked[key] = _make_variant(key.get_slice("/", 0), int(key.get_slice("/", 1)))
		else:
			baked[key] = _build_cue(key)
	return baked


func _accept_batch(baked: Dictionary, workers: WorkerService) -> void:
	_warm_busy = false
	for key: String in baked:
		_warming.erase(key)
		if baked[key] == null:
			continue
		if key.begins_with("actor:"):
			if not _actor_samples.has(key):
				_cache_actor(key, baked[key])
		elif not _streams.has(key):
			_streams[key] = baked[key]
	_pump_warm_queue(workers)


func _pump_warm_queue(workers: WorkerService) -> void:
	if _warm_busy or _warm_queue.is_empty():
		return
	var batch := _warm_queue.slice(0, WARM_BATCH)
	_warm_queue = _warm_queue.slice(batch.size())
	_warm_busy = true
	if workers.submit(_bake_batch.bind(batch), _accept_batch.bind(workers), "battle_audio_prewarm") < 0:
		_warm_busy = false
		_warming.clear()
		_warm_queue.clear()


func warm_battle_cues(cues: Array, workers: WorkerService) -> void:
	if _is_headless or workers == null:
		return
	for kind: String in cues:
		var variants := _has_variants(kind)
		for i in (3 if variants else 1):
			var key := "%s/%d" % [kind, i] if variants else kind
			if _warming.has(key) or _streams.has(key) or _actor_samples.has(key):
				continue
			_warming[key] = true
			_warm_queue.append(key)
	_pump_warm_queue(workers)


func warm_common_cues_async(workers: WorkerService) -> int:
	if _is_headless or workers == null:
		return -1
	warm_battle_cues(LIGHT_IMPACTS + HEAVY_IMPACTS + [
		"boss_windup", "danger_glint", "ally_down", "unit_down", "boss_down", "ground_puff",
		"step_soil", "step_stone", "step_water", "step_snow", "fireball_boom",
	], workers)
	var targets: Array[String] = []
	for kind in ["wood", "seal", "chime", "page_flip", "ema_hover", "hall_hover", "drawer_open", "drawer_close"]:
		if not _streams.has(kind):
			targets.append(kind)
	if targets.is_empty():
		return -1
	return workers.submit(func() -> Dictionary:
		var baked := {}
		for kind in targets:
			var stream := _build_cue(kind)
			if stream != null:
				baked[kind] = stream
		return baked
	, func(baked: Variant) -> void:
		if baked is Dictionary:
			for k in baked:
				if not _streams.has(k):
					_streams[k] = baked[k]
	, "ui_audio_prewarm")

func clear_requested_log() -> void:
	last_requested_kind = ""
	recent_requested_kinds.clear()

func play_preview() -> void:
	if _is_headless or _preview_player == null:
		return
	_preview_player.bus = AudioService.resolve_bus(AudioService.BUS_MASTER)
	_preview_player.stream = _stream_for("chime")
	_preview_player.volume_db = -10.0
	_preview_player.pitch_scale = 1.0
	_preview_player.play()

func play_achievement(kind: String) -> void:
	play(kind, float(ACHIEVEMENT_VOLUME_DB.get(kind, -17.0)))

func play_residence(kind: String) -> void:
	play(kind, float(RESIDENCE_VOLUME_DB.get(kind, -16.5)))

func play_codex(kind: String) -> void:
	play(kind, float(CODEX_VOLUME_DB.get(kind, -17.0)))

func play_camp(kind: String) -> void:
	play(kind, float(CAMP_VOLUME_DB.get(kind, -16.5)))


static func ritual_cue_for(occasion_id: String) -> String:
	match occasion_id:
		"new_year", "new_years_eve":
			return "festival_new_year_bell"
		"summer_matsuri":
			return "festival_firework_crackle"
		"hanami":
			return "festival_kagura_bell"
		"tanabata", "mid_autumn", "starlight_watch":
			return "festival_star_chime"
		"halloween":
			return "festival_night_owl"
		"christmas":
			return "festival_sleigh_bell"
		"lantern_night":
			return "festival_lantern_whoosh"
		"bonfire_feast":
			return "festival_taiko_far"
		"caravan_market":
			return "festival_market_chime"
		_:
			return "ritual_bells"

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
	return play(kind, volume_db, AudioService.BUS_SFX if BattleSfx.is_battle_cue(kind) else AudioService.BUS_UI, side)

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


static func battle_priority(kind: String) -> int:
	return BattleSfx.priority(kind)


static func _is_ordinary_release(kind: String) -> bool:
	return BattleSfx.is_ordinary_release(kind)

func battle_mix_busy() -> bool:
	return Time.get_ticks_msec() < _mix_busy_until


func _observe_impact(kind: String, now: int) -> void:
	var custom_impact := kind.begins_with("actor:") and kind.get_slice(":", 2).begins_with("impact_")
	if not custom_impact and kind not in LIGHT_IMPACTS and kind not in HEAVY_IMPACTS and kind not in SPECIAL_IMPACTS and kind != "fireball_boom":
		return
	var busy_until := BattleSfx.observe_impact(_recent_impacts, kind, now)
	if busy_until > 0:
		_mix_busy_until = busy_until
	_impact_combo = mini(8, _impact_combo + 1) if (now - _last_impact_ms <= 2200) else 0
	_last_impact_ms = now


func _can_admit_battle(priority: int, now: int) -> bool:
	return BattleSfx.can_admit(_battle_window, _background_window, priority, now)


func _record_battle_admission(priority: int, now: int) -> void:
	BattleSfx.record_admission(_battle_window, _background_window, priority, now)

func play(kind: String, volume_db := -16.0, bus := AudioService.BUS_UI, side := 0) -> bool:
	if bus == AudioService.BUS_UI and not enabled:
		return false
	var actor_voice := kind.begins_with("actor:")
	if actor_voice and (kind.get_slice_count(":") != 3 or not CharacterFoley.PROFILES.has(kind.get_slice(":", 1)) or kind.get_slice(":", 2).is_empty()):
		return false
	if not (actor_voice or kind in KNOWN_KINDS or (Foley.CONTACTS.has(kind) and kind not in Foley.AMBIENT_CONTACTS)):
		return false
	var sfx := bus == AudioService.BUS_SFX
	var poly: PolyphonicSfxPlayer = _sfx_poly if sfx else _ui_poly
	if not _is_headless and poly == null:
		return false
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
	if sfx:
		_record_battle_admission(priority, now)
		if kind in HEAVY_IMPACTS or kind == "finisher_zing" or kind == "boss_down":
			_impact_duck_until = maxi(_impact_duck_until, now + BattleSfx.DUCK_WINDOW_MS)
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
	poly.bus = target_bus
	var sample: AudioStream
	if actor_voice:
		if not _actor_samples.has(kind):
			_cache_actor(kind, CharacterFoley.render(kind.get_slice(":", 1), kind.get_slice(":", 2)))
		sample = _actor_samples[kind]
	else:
		sample = _stream_for(kind)
	if side != 0 and sample is AudioStreamWAV:
		sample = BattleSfx.side_sample(sample, side)
	if sfx:
		volume_db -= 4.0 if priority < 2 else (2.5 if priority == 2 else 1.5)
		if priority <= 1 and now < _impact_duck_until:
			volume_db += BattleSfx.DUCK_DB
	var pitch_scale := 1.0
	if actor_voice:
		pitch_scale = 1.0
	elif kind in ["claim_celebrate", "claim_secret"]:
		pitch_scale = float(CLAIM_PITCHES[_claim_streak])
	elif kind in ["level_up", "forge_anvil", "furnace_bellows", "oil_brew"]:
		pitch_scale = float(GROWTH_PITCHES[_growth_streak])
	elif kind in ["ema_hover", "hall_hover", "focus_tick"]:
		pitch_scale = float(HOVER_GLIDE_PITCHES[_hover_streak]) * randf_range(0.99, 1.01)
	elif kind in ["milestone_chime", "recruit_seal", "stair_up", "stair_down", "incense_chime"]:
		pitch_scale = 1.0
	elif kind in ["shop_pick", "shop_place", "shop_coin_cascade", "shop_wrap_cloth", "shop_shortage_knock", "abacus_clack", "anvil_tink", "oil_pour", "cork_pop"]:
		pitch_scale = randf_range(0.955, 1.045)
	elif kind in ["shop_scale_tip", "shop_bell_brush", "lucky_bell"]:
		pitch_scale = randf_range(0.985, 1.018)
	elif sfx and (kind in LIGHT_IMPACTS or kind in SPECIAL_IMPACTS or kind in HEAVY_IMPACTS):
		var tension := 1.0 + minf(0.055, float(_impact_combo) * 0.007)
		pitch_scale = randf_range(0.975, 1.025) * (1.0 if kind == "heavy_sub" else tension)
	else:
		pitch_scale = randf_range(0.97, 1.03)
	poly.play_voice(sample, volume_db, pitch_scale)
	return true
