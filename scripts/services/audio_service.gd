class_name AudioService
extends RefCounted
## Unified audio bus controller & domain sound router.
## Manages the 5-bus layout (Master / UI / SFX / Ambient / BGM), per-bus volume/mute state,
## ambient ducking, preference persistence, and centralized domain sound playback.

const BUS_MASTER := &"Master"
const BUS_UI := &"UI"
const BUS_SFX := &"SFX"
const BUS_AMBIENT := &"Ambient"
const BUS_BGM := &"BGM"

const ALL_BUSES: Array[StringName] = [BUS_MASTER, BUS_UI, BUS_SFX, BUS_AMBIENT, BUS_BGM]

const DOMAIN_ACHIEVEMENT := &"achievement"
const DOMAIN_RESIDENCE := &"residence"
const DOMAIN_CODEX := &"codex"
const DOMAIN_CAMP := &"camp"
const DOMAIN_SHOP := &"shop"
const DOMAIN_ALMANAC := &"almanac"
const DOMAIN_SETTINGS := &"settings"
const DOMAIN_FORGE := &"forge"
const DOMAIN_UI := &"ui"
const DOMAIN_BATTLE := &"battle"

var _bus_ref: AppEventBus
var _ui_audio: Node
var _camp_ambient: Node
var _expedition_ambient: Node
var _thunder: Node

var _volumes: Dictionary = {
	BUS_MASTER: 100,
	BUS_UI: 100,
	BUS_SFX: 100,
	BUS_AMBIENT: 100,
	BUS_BGM: 100,
}
var _muted: Dictionary = {
	BUS_MASTER: false,
	BUS_UI: false,
	BUS_SFX: false,
	BUS_AMBIENT: false,
	BUS_BGM: false,
}
var _duck_db: Dictionary = {}
var _window_silent := false
var _compact_quiet := false
var _indoor_muffled := false
var _indoor_cutoff_hz := 20000.0
var _room_reverb_enabled := false
var _room_reverb_wet := 0.08
var _ui_sfx_enabled := true
var _ambient_enabled := true
var _thunder_enabled := true
var _play_history: Array[Dictionary] = []


func _init(event_bus: AppEventBus = null) -> void:
	_bus_ref = event_bus
	ensure_buses()
	if _bus_ref != null:
		_bus_ref.audio_requested.connect(_on_audio_requested)


static func ensure_buses() -> void:
	for bus_name in [BUS_UI, BUS_SFX, BUS_AMBIENT, BUS_BGM]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, BUS_MASTER)
	ensure_bus_effects()


static func ensure_bus_effects() -> void:
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0 and _find_bus_effect_index(master_idx, AudioEffectLimiter) < 0:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.threshold_db = -2.0
		lim.soft_clip_db = 2.0
		AudioServer.add_bus_effect(master_idx, lim)
	var amb_idx := AudioServer.get_bus_index(BUS_AMBIENT)
	if amb_idx >= 0 and _find_bus_effect_index(amb_idx, AudioEffectLowPassFilter) < 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		lp.resonance = 0.5
		AudioServer.add_bus_effect(amb_idx, lp)
		AudioServer.set_bus_effect_enabled(amb_idx, AudioServer.get_bus_effect_count(amb_idx) - 1, false)
	var sfx_idx := AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0 and _find_bus_effect_index(sfx_idx, AudioEffectReverb) < 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.28
		rev.damping = 0.65
		rev.dry = 0.96
		rev.wet = 0.08
		AudioServer.add_bus_effect(sfx_idx, rev)
		AudioServer.set_bus_effect_enabled(sfx_idx, AudioServer.get_bus_effect_count(sfx_idx) - 1, false)


static func _find_bus_effect_index(bus_idx: int, effect_type: Variant) -> int:
	for i in AudioServer.get_bus_effect_count(bus_idx):
		if is_instance_of(AudioServer.get_bus_effect(bus_idx, i), effect_type):
			return i
	return -1


func set_indoor_muffle(muffled: bool, cutoff_hz := 1450.0) -> void:
	_indoor_muffled = muffled
	_indoor_cutoff_hz = clampf(cutoff_hz, 400.0, 20000.0) if muffled else 20000.0
	var bus_idx := AudioServer.get_bus_index(BUS_AMBIENT)
	if bus_idx < 0:
		return
	var fx_idx := _find_bus_effect_index(bus_idx, AudioEffectLowPassFilter)
	if fx_idx < 0:
		ensure_bus_effects()
		fx_idx = _find_bus_effect_index(bus_idx, AudioEffectLowPassFilter)
	if fx_idx >= 0:
		var lp := AudioServer.get_bus_effect(bus_idx, fx_idx) as AudioEffectLowPassFilter
		if lp != null:
			lp.cutoff_hz = _indoor_cutoff_hz
		AudioServer.set_bus_effect_enabled(bus_idx, fx_idx, muffled)


func is_indoor_muffled() -> bool:
	return _indoor_muffled


func set_room_reverb(enabled: bool, wet := 0.10) -> void:
	_room_reverb_enabled = enabled
	_room_reverb_wet = clampf(wet, 0.0, 0.35)
	var bus_idx := AudioServer.get_bus_index(BUS_SFX)
	if bus_idx < 0:
		return
	var fx_idx := _find_bus_effect_index(bus_idx, AudioEffectReverb)
	if fx_idx < 0:
		ensure_bus_effects()
		fx_idx = _find_bus_effect_index(bus_idx, AudioEffectReverb)
	if fx_idx >= 0:
		var rev := AudioServer.get_bus_effect(bus_idx, fx_idx) as AudioEffectReverb
		if rev != null:
			rev.wet = _room_reverb_wet
		AudioServer.set_bus_effect_enabled(bus_idx, fx_idx, enabled)


func is_room_reverb_enabled() -> bool:
	return _room_reverb_enabled


func dsp_state() -> Dictionary:
	return {
		"indoor_muffled": _indoor_muffled,
		"indoor_cutoff_hz": _indoor_cutoff_hz,
		"room_reverb_enabled": _room_reverb_enabled,
		"room_reverb_wet": _room_reverb_wet,
	}


static func resolve_bus(preferred: StringName) -> StringName:
	return preferred if AudioServer.get_bus_index(preferred) >= 0 else BUS_MASTER


func bind_backends(ui_audio: Node, camp_ambient: Node = null, expedition_ambient: Node = null, thunder: Node = null) -> void:
	_ui_audio = ui_audio
	_camp_ambient = camp_ambient
	_expedition_ambient = expedition_ambient
	_thunder = thunder
	_sync_backends()


func play(domain: StringName, kind: String) -> bool:
	if kind.is_empty():
		return false
	_play_history.append({"domain": domain, "kind": kind})
	if _play_history.size() > 64:
		_play_history.pop_front()
	var bus := BUS_SFX if domain == DOMAIN_BATTLE else BUS_UI
	if _window_silent or is_bus_muted(bus) or is_bus_muted(BUS_MASTER):
		return false
	if is_instance_valid(_ui_audio):
		if _ui_audio.has_method("play_domain"):
			return bool(_ui_audio.play_domain(domain, kind))
		match domain:
			DOMAIN_ACHIEVEMENT:
				_ui_audio.play_achievement(kind)
			DOMAIN_RESIDENCE:
				_ui_audio.play_residence(kind)
			DOMAIN_CODEX:
				_ui_audio.play_codex(kind)
			DOMAIN_CAMP:
				_ui_audio.play_camp(kind)
			DOMAIN_SHOP:
				_ui_audio.play_shop(kind)
			DOMAIN_ALMANAC:
				_ui_audio.play_almanac(kind)
			DOMAIN_SETTINGS:
				_ui_audio.play_settings(kind)
			DOMAIN_FORGE:
				_ui_audio.play_forge(kind)
			_:
				_ui_audio.play(kind)
		return true
	return false


func set_ui_sfx_enabled(enabled: bool) -> void:
	_ui_sfx_enabled = enabled
	set_bus_muted(BUS_UI, not enabled)
	if is_instance_valid(_ui_audio) and _ui_audio.has_method("set_enabled"):
		_ui_audio.set_enabled(enabled)


func is_ui_sfx_enabled() -> bool:
	return _ui_sfx_enabled


func set_ambient_enabled(enabled: bool) -> void:
	_ambient_enabled = enabled
	set_bus_muted(BUS_AMBIENT, not enabled)
	if is_instance_valid(_camp_ambient) and _camp_ambient.has_method("set_enabled"):
		_camp_ambient.set_enabled(enabled)
	if is_instance_valid(_expedition_ambient) and _expedition_ambient.has_method("set_enabled"):
		_expedition_ambient.set_enabled(enabled)


func is_ambient_enabled() -> bool:
	return _ambient_enabled


func set_thunder_enabled(enabled: bool) -> void:
	_thunder_enabled = enabled


func set_window_silent(value: bool) -> void:
	if _window_silent != value:
		_window_silent = value
		_apply_bus_state(BUS_MASTER)


func set_compact_quiet(value: bool) -> void:
	if _compact_quiet != value:
		_compact_quiet = value
		for bus_name in [BUS_BGM, BUS_AMBIENT, BUS_SFX]:
			_apply_bus_state(bus_name)

func set_bus_volume(bus_name: StringName, percent: int) -> void:
	var clamped := clampi(percent, 0, 100)
	_volumes[bus_name] = clamped
	_apply_bus_state(bus_name)


func get_bus_volume(bus_name: StringName) -> int:
	return int(_volumes.get(bus_name, 100))


func set_bus_muted(bus_name: StringName, muted: bool) -> void:
	_muted[bus_name] = muted
	_apply_bus_state(bus_name)


func is_bus_muted(bus_name: StringName) -> bool:
	return bool(_muted.get(bus_name, false))


func duck_ambient(db_offset: float) -> void:
	_duck_db[BUS_AMBIENT] = clampf(db_offset, -40.0, 0.0)
	_apply_bus_state(BUS_AMBIENT)


func clear_ambient_duck() -> void:
	_duck_db.erase(BUS_AMBIENT)
	_apply_bus_state(BUS_AMBIENT)


func apply_preferences(values: Dictionary) -> void:
	set_bus_volume(BUS_MASTER, int(values.get("master_volume", 100)))
	set_bus_volume(BUS_UI, int(values.get("ui_volume", 100)))
	set_bus_volume(BUS_SFX, int(values.get("sfx_volume", 100)))
	set_bus_volume(BUS_AMBIENT, int(values.get("ambient_volume", 100)))

	var sfx_on: Variant = values.get("ui_sfx_enabled", true)
	set_ui_sfx_enabled(sfx_on if sfx_on is bool else true)
	var amb_on: Variant = values.get("ambient_audio_enabled", true)
	set_ambient_enabled(amb_on if amb_on is bool else true)
	var battle_on: Variant = values.get("battle_audio_enabled", _ui_sfx_enabled)
	set_bus_muted(BUS_SFX, not (battle_on if battle_on is bool else _ui_sfx_enabled))
	var level: Variant = values.get("bgm_volume", 100)
	var bgm := clampi(int(level), 0, 100) if level is float or level is int else 100
	# Older builds exported the unused BGM bus at 100 even for entirely silent profiles.
	if not values.has("battle_audio_enabled") and not _ui_sfx_enabled and not _ambient_enabled and bgm == 100:
		bgm = 0
	set_bus_volume(BUS_BGM, bgm)
	var th_on: Variant = values.get("thunder_enabled", true)
	set_thunder_enabled(th_on if th_on is bool else true)


func export_preferences() -> Dictionary:
	return {
		"master_volume": get_bus_volume(BUS_MASTER),
		"ui_volume": get_bus_volume(BUS_UI),
		"sfx_volume": get_bus_volume(BUS_SFX),
		"ambient_volume": get_bus_volume(BUS_AMBIENT),
		"bgm_volume": get_bus_volume(BUS_BGM),
		"battle_audio_enabled": not is_bus_muted(BUS_SFX),
		"ui_sfx_enabled": _ui_sfx_enabled,
		"ambient_audio_enabled": _ambient_enabled,
		"thunder_enabled": _thunder_enabled,
	}


func recent_plays() -> Array[Dictionary]:
	return _play_history.duplicate(true)


func clear_history() -> void:
	_play_history.clear()


func _apply_bus_state(bus_name: StringName) -> void:
	ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var percent := get_bus_volume(bus_name)
	var compact_muted := _compact_quiet and (bus_name == BUS_BGM or bus_name == BUS_AMBIENT or bus_name == BUS_SFX)
	var muted := is_bus_muted(bus_name) or percent <= 0 or (bus_name == BUS_MASTER and _window_silent) or compact_muted
	AudioServer.set_bus_mute(idx, muted)
	if not muted:
		var base_db := linear_to_db(float(percent) / 100.0)
		var duck := float(_duck_db.get(bus_name, 0.0))
		AudioServer.set_bus_volume_db(idx, base_db + duck)


func _sync_backends() -> void:
	for bus_name in ALL_BUSES:
		_apply_bus_state(bus_name)
	if is_instance_valid(_ui_audio) and _ui_audio.has_method("set_enabled"):
		_ui_audio.set_enabled(_ui_sfx_enabled)
	if is_instance_valid(_camp_ambient) and _camp_ambient.has_method("set_enabled"):
		_camp_ambient.set_enabled(_ambient_enabled)
	if is_instance_valid(_expedition_ambient) and _expedition_ambient.has_method("set_enabled"):
		_expedition_ambient.set_enabled(_ambient_enabled)


func _on_audio_requested(domain: StringName, kind: String) -> void:
	play(domain, kind)
