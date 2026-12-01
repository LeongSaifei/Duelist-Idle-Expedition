@tool
extends Control
## Smart living miniature pixel-art townsfolk ("营地小人") for the desktop CampDock strip:
## - Differentiated demographics: men (男人), women (女生), elders (老人), children (小孩)
##   with rich multi-style Japanese garments (法被/羽织/围裙/武士袴/披风/蓑衣/小纹和服/振袖/割烹着/巫女服/披肩/半缠/素袍/甚平/棉袄)
##   that automatically adapt to the four seasons and weather.
## - Warm, bustling town life from Lv.1 (~22 outdoor townsfolk + pets + companion scenes)
##   scaling organically up to ~50 townsfolk at Lv.30-39 across all 5 architectural tiers.
## - Lively companion scenes & village pets:
##   * Elder storyteller & attentive child at the Camp courtyard from Lv.1
##   * Mother & child strolling hand-in-hand on clear/mild days (sharing a sun parasol in summer)
##   * Couple sharing a wide vermilion oil-paper umbrella in light rain
##   * Lounging ginger tabby cat (橘猫) by the inn eaves & playful Shiba Inu (柴犬) near children
## - Restrained cursor-proximity micro-responses (zero click blocking; mouse_filter = IGNORE)
##   plus full weather/wind/temperature/day-night/special-phenomena adaptation.

const InteriorStage = preload("res://scripts/views/shared/interior_stage_base.gd")
const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

const INK = CampVillagersSpecs.INK
const SKIN = CampVillagersSpecs.SKIN
const SKIN_WARM = CampVillagersSpecs.SKIN_WARM
const WHITE = CampVillagersSpecs.WHITE
const SILVER_HAIR = CampVillagersSpecs.SILVER_HAIR
const INDIGO = CampVillagersSpecs.INDIGO
const INDIGO_HI = CampVillagersSpecs.INDIGO_HI
const VERMILION = CampVillagersSpecs.VERMILION
const VERMILION_HI = CampVillagersSpecs.VERMILION_HI
const BROWN = CampVillagersSpecs.BROWN
const BROWN_HI = CampVillagersSpecs.BROWN_HI
const OLIVE = CampVillagersSpecs.OLIVE
const OCHRE = CampVillagersSpecs.OCHRE
const CHARCOAL = CampVillagersSpecs.CHARCOAL
const SLATE = CampVillagersSpecs.SLATE
const SAGE = CampVillagersSpecs.SAGE
const TAUPE = CampVillagersSpecs.TAUPE
const SAKURA = CampVillagersSpecs.SAKURA
const WISTERIA = CampVillagersSpecs.WISTERIA
const CELADON = CampVillagersSpecs.CELADON
const PERSIMMON = CampVillagersSpecs.PERSIMMON
const SKY_TUNIC = CampVillagersSpecs.SKY_TUNIC
const MARIGOLD = CampVillagersSpecs.MARIGOLD
const MINT_TUNIC = CampVillagersSpecs.MINT_TUNIC
const PLUM = CampVillagersSpecs.PLUM
const CORAL = CampVillagersSpecs.CORAL
const GOLD = CampVillagersSpecs.GOLD
const EMBER = CampVillagersSpecs.EMBER
const IRON = CampVillagersSpecs.IRON
const SNOW_WHITE = CampVillagersSpecs.SNOW_WHITE
const STRAW = CampVillagersSpecs.STRAW
const STRAW_HI = CampVillagersSpecs.STRAW_HI
const GINGER = CampVillagersSpecs.GINGER
const GINGER_DARK = CampVillagersSpecs.GINGER_DARK
const SHIBA = CampVillagersSpecs.SHIBA
const SHIBA_CREAM = CampVillagersSpecs.SHIBA_CREAM
const UMBRELLA_PALETTES = CampVillagersSpecs.UMBRELLA_PALETTES
const PARASOL_PALETTES = CampVillagersSpecs.PARASOL_PALETTES
const RAINBOW_SPARK_COLORS = CampVillagersSpecs.RAINBOW_SPARK_COLORS

var motion_enabled := true
var bubbles_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var wind := 0.0
var minute := 480.0
var season := 0
var weather_id := 0
var cloud_cover := 0.0
var mist_level := 0.0
var rain_rate := 0.0
var snow_rate := 0.0
var target_rain := 0.0
var target_snow := 0.0
var storm := Vector3.ZERO
var snow_depth := 0.0
var wetness := 0.0
var temperature := 12.0
var phenomena := Vector4.ZERO # x=rainbow, y=meteors, z=blood_moon, w=fireflies
var phenomena_ext := Vector4.ZERO # x=afterglow, y=halo, z=double_rainbow, w=aurora
var moon_illumination := 0.5
var festival_id := ""
var event_id := ""
var term_decor := ""
var elapsed := 0.0

var anchors := {} # Dict of facility_key -> {door, ground_y, ...}
var lamp_positions: Array[Vector2] = []
var residents: Array[Dictionary] = []
var commuters: Array[Dictionary] = []
var pets: Array[Dictionary] = []
var watchman: Dictionary = {}
var particles: Array[Dictionary] = []
var speech_bubbles: Array[Dictionary] = []
var hovered_npc_id := ""
var wish_npc_ids: Array[String] = []
var favor_npc_ids: Array[String] = []
var close_friend_ids: Array[String] = []
var ungreeted_npc_ids: Array[String] = []
var _friend_bubble_cd: Dictionary = {}
var _social_clock := 8.0
var _rng := RandomNumberGenerator.new()
var _last_weather_mode := "clear"
var _last_time_phase := "day"
var _last_phenomenon := ""
var _env_initialized := false
var _last_mouse_pos := Vector2(-9999.0, -9999.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 202604
	set_process(not Engine.is_editor_hint() and motion_enabled)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled and not Engine.is_editor_hint())
	if not enabled and not anchors.is_empty():
		snap_to_environment()
	queue_redraw()


func set_lamp_positions(positions: Array[Vector2]) -> void:
	lamp_positions = positions


func set_occasion(new_fest: String, new_ev: String, new_term_decor: String) -> void:
	var changed := festival_id != new_fest or event_id != new_ev or term_decor != new_term_decor
	festival_id = new_fest
	event_id = new_ev
	term_decor = new_term_decor
	if changed:
		if not anchors.is_empty() and _env_initialized:
			_on_regime_changed(weather_mode(), time_phase(), active_phenomenon())
		queue_redraw()


func active_occasion() -> String:
	return festival_id if not festival_id.is_empty() else event_id


func _is_festive_evening_occasion() -> bool:
	return not festival_id.is_empty() or event_id in ["lantern_night", "bonfire_feast", "starlight_watch"]


func festive_villager_count() -> int:
	var occ := active_occasion()
	if occ.is_empty() and term_decor != "kite":
		return 0
	var count := 0
	for i in residents.size():
		var r: Dictionary = residents[i]
		if String(r.get("state", "inside")) == "inside" or float(r.get("alpha", 0.0)) <= 0.05:
			continue
		var arch := String(r.get("archetype", "man"))
		var base_hat := String(r.get("hat", "none"))
		if _occasion_hat_override(base_hat, arch, i) != base_hat or not _occasion_tool_override("none", arch, false, i, false, false).is_empty() and _occasion_tool_override("none", arch, false, i, false, false) != "none":
			count += 1
	for c in commuters:
		if String(c.get("state", "inside")) == "inside" or float(c.get("alpha", 0.0)) <= 0.05:
			continue
		var arch := String(c.get("archetype", "man"))
		var idx := int(c.get("idx", 0))
		var base_hat := String(c.get("hat", "none"))
		if _occasion_hat_override(base_hat, arch, idx + 7) != base_hat or _occasion_tool_override("none", arch, false, idx + 7, false, false) != "none":
			count += 1
	return count


func _occasion_hat_override(base_hat: String, arch: String, seed_idx: int) -> String:
	return CampVillagersSpecs.occasion_hat_override(active_occasion(), base_hat, arch, seed_idx)


func _occasion_tool_override(base_tool: String, arch: String, is_night: bool, seed_idx: int, has_umbrella: bool, has_parasol: bool) -> String:
	return CampVillagersSpecs.occasion_tool_override(active_occasion(), term_decor, daylight, rain_rate, base_tool, arch, is_night, seed_idx, has_umbrella, has_parasol)


func set_environment(
	new_daylight: Vector3,
	new_wind := 0.0,
	new_minute := -1.0,
	new_season := -1,
	new_weather_id := -1,
	new_rain_rate := -1.0,
	new_snow_rate := -1.0,
	new_target_rain := -1.0,
	new_target_snow := -1.0,
	new_storm := Vector3(-1, -1, -1),
	new_snow_depth := -1.0,
	new_wetness := -1.0,
	new_temperature := NAN,
	snap := false,
	new_phenomena := Vector4(-1, -1, -1, -1),
	new_moon_illumination := -1.0,
	new_cloud_cover := -1.0,
	new_mist := -1.0,
	new_phenomena_ext := Vector4(-1, -1, -1, -1)
) -> void:
	var prev_minute := minute
	daylight = new_daylight
	wind = new_wind
	if new_phenomena.x >= 0.0:
		phenomena = new_phenomena
	if new_phenomena_ext.x >= 0.0:
		phenomena_ext = new_phenomena_ext
	if new_moon_illumination >= 0.0:
		moon_illumination = clampf(new_moon_illumination, 0.0, 1.0)
	if new_minute >= 0.0:
		minute = fposmod(new_minute, 1440.0)
	if new_season >= 0:
		season = clampi(new_season, 0, 3)
	if new_weather_id >= 0:
		weather_id = new_weather_id
	if new_cloud_cover >= 0.0:
		cloud_cover = clampf(new_cloud_cover, 0.0, 1.0)
	elif new_weather_id >= 0 and new_weather_id < Calendar.WEATHERS.size():
		cloud_cover = float(Calendar.WEATHERS[new_weather_id].sky.x)
	if new_mist >= 0.0:
		mist_level = clampf(new_mist, 0.0, 1.0)
	elif new_weather_id >= 0 and new_weather_id < Calendar.WEATHERS.size():
		mist_level = float(Calendar.WEATHERS[new_weather_id].sky.z)
	if new_rain_rate >= 0.0:
		rain_rate = new_rain_rate
	if new_snow_rate >= 0.0:
		snow_rate = new_snow_rate
	if new_target_rain >= 0.0:
		target_rain = new_target_rain
	if new_target_snow >= 0.0:
		target_snow = new_target_snow
	if new_storm.x >= 0.0:
		storm = new_storm
	if new_snow_depth >= 0.0:
		snow_depth = new_snow_depth
	if new_wetness >= 0.0:
		wetness = new_wetness
	if is_finite(new_temperature):
		temperature = new_temperature

	var mode := weather_mode()
	var phase := time_phase()
	var phenom := active_phenomenon()
	var time_jumped := _env_initialized and absf(minute - prev_minute) > 25.0 and absf(minute - prev_minute) < 1415.0
	if not anchors.is_empty():
		if snap or not motion_enabled or not _env_initialized or time_jumped:
			snap_to_environment()
		elif mode != _last_weather_mode or phase != _last_time_phase or phenom != _last_phenomenon:
			_on_regime_changed(mode, phase, phenom)
	_last_weather_mode = mode
	_last_time_phase = phase
	_last_phenomenon = phenom
	_env_initialized = true
	queue_redraw()


func weather_mode() -> String:
	var eff_rain := maxf(rain_rate, target_rain)
	var eff_snow := maxf(snow_rate, target_snow)
	if Calendar.is_severe_weather(weather_id, eff_rain, eff_snow, storm, wind):
		return "severe"
	if weather_id == 10 or (storm.z >= 0.45 and eff_rain <= 0.35):
		return "lightning"
	if weather_id == 16 or eff_rain >= 1.25 or weather_id == 7:
		return "moderate_rain"
	if eff_rain > 0.08 or weather_id == 2 or weather_id == 15:
		return "rain"
	if eff_snow > 0.08 or weather_id == 4:
		return "light_snow"
	if weather_id == 3 or weather_id == 13 or mist_level >= 0.55:
		return "fog"
	return "clear"


func time_phase() -> String:
	return String(Calendar.night_schedule(minute, 0.5).phase)


func has_phenomenon(name: String) -> bool:
	var mode := weather_mode()
	if mode == "severe":
		return false
	match name:
		"rainbow":
			return phenomena.x >= 0.18 and daylight.x < 0.58
		"meteors":
			return phenomena.y >= 0.20 and daylight.x >= 0.45
		"blood_moon":
			return phenomena.z >= 0.20 and daylight.x >= 0.38
		"fireflies":
			return phenomena.w >= 0.20 and daylight.x >= 0.35
		"full_moon":
			return moon_illumination >= 0.90 and daylight.x >= 0.45 and mode in ["clear", "fog"]
		"aurora":
			return phenomena_ext.w >= 0.22 and daylight.x >= 0.45
		"double_rainbow":
			return phenomena_ext.z >= 0.35 and daylight.x < 0.58
		"afterglow":
			return phenomena_ext.x >= 0.42 and daylight.y >= 0.25 and daylight.x < 0.65
	return false


func active_phenomenon() -> String:
	var mode := weather_mode()
	if mode == "severe":
		return ""
	if has_phenomenon("rainbow"):
		return "rainbow"
	if has_phenomenon("blood_moon"):
		return "blood_moon"
	if has_phenomenon("fireflies") and minute < 1230.0:
		return "fireflies"
	if has_phenomenon("aurora") or has_phenomenon("meteors"):
		return "meteors"
	if has_phenomenon("fireflies"):
		return "fireflies"
	if has_phenomenon("full_moon"):
		return "full_moon"
	return ""


func moment_phenomenon() -> String:
	var mode := weather_mode()
	if mode == "severe":
		return ""
	if has_phenomenon("aurora"):
		return "aurora"
	if has_phenomenon("double_rainbow"):
		return "double_rainbow"
	if has_phenomenon("afterglow"):
		return "afterglow"
	return active_phenomenon()


## True on bright warm summer daytime (or hot sunny day >= 26°C) when sun parasols come out.
func is_summer_sun() -> bool:
	var mode := weather_mode()
	if mode != "clear":
		return false
	if daylight.x >= 0.36 or absf(wind) >= 0.55:
		return false
	if cloud_cover >= 0.72:
		return false
	if minute < 450.0 or minute > 1050.0:
		return false
	return season == 1 or temperature >= 26.0


func visible_outdoor_count() -> int:
	var count := 0
	for r in residents:
		if String(r.get("state", "inside")) != "inside" and float(r.get("alpha", 0.0)) > 0.05:
			count += 1
	for c in commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.05:
			count += 1
	if not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) > 0.05:
		count += 1
	return count


func pet_outdoor_count() -> int:
	var count := 0
	for p in pets:
		if String(p.get("state", "inside")) != "inside" and float(p.get("alpha", 0.0)) > 0.05:
			count += 1
	return count


func active_pair_count() -> int:
	var mode := weather_mode()
	var phase := time_phase()
	var count := 0
	var elder_out := false
	var story_child_out := false
	for r in residents:
		if String(r.get("state", "inside")) != "inside" and float(r.get("alpha", 0.0)) > 0.05:
			var role := String(r.get("role", ""))
			if role == "storyteller_elder":
				elder_out = true
			elif role == "story_child":
				story_child_out = true
	if elder_out and story_child_out:
		count += 1
	for c in commuters:
		if String(c.get("state", "inside")) == "inside" or float(c.get("alpha", 0.0)) <= 0.05:
			continue
		if _commuter_pair_active(c, mode, phase):
			count += 1
	return count


func garment_styles_in_use() -> Array[String]:
	var mode := weather_mode()
	var seen := {}
	var out: Array[String] = []
	for r in residents:
		if String(r.get("state", "inside")) == "inside" or float(r.get("alpha", 0.0)) <= 0.05:
			continue
		var g := _effective_garment(String(r.get("garment", "happi")), String(r.get("archetype", "man")), mode, false, int(r.get("style_seed", 0)))
		if not seen.has(g):
			seen[g] = true
			out.append(g)
	for c in commuters:
		if String(c.get("state", "inside")) == "inside" or float(c.get("alpha", 0.0)) <= 0.05:
			continue
		var g := _effective_garment(String(c.get("garment", "happi")), String(c.get("archetype", "man")), mode, bool(c.get("uses_umbrella", false)), int(c.get("idx", 0)))
		if not seen.has(g):
			seen[g] = true
			out.append(g)
	if not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) > 0.05:
		var wg := _effective_garment("ronin_cloak", "man", mode, false, 99)
		if not seen.has(wg):
			seen[wg] = true
			out.append(wg)
	return out


func hover_reacting_count() -> int:
	var count := 0
	for r in residents:
		if float(r.get("hover_react", 0.0)) > 0.01:
			count += 1
	for c in commuters:
		if float(c.get("hover_react", 0.0)) > 0.01:
			count += 1
	for p in pets:
		if float(p.get("hover_react", 0.0)) > 0.01:
			count += 1
	return count


## Finds the nearest visible named NPC or village pet at local_pos (without blocking facility clicks).
func pick_npc_at(local_pos: Vector2, radius := 20.0) -> String:
	var best_id := ""
	var best_dist := radius
	for pet in pets:
		if String(pet.get("state", "inside")) == "inside" or float(pet.get("alpha", 0.0)) < 0.5:
			continue
		var role_k := "pet_cat" if String(pet.get("kind", "cat")) == "cat" else "pet_dog"
		var nid := CampNpcs.role_to_npc_id(role_k)
		if nid.is_empty():
			continue
		var d := Vector2(pet.get("pos", pet.base_pos)).distance_to(local_pos)
		if d < best_dist:
			best_dist = d
			best_id = nid
	for r in residents:
		if String(r.get("state", "inside")) == "inside" or float(r.get("alpha", 0.0)) < 0.5:
			continue
		var nid := CampNpcs.role_to_npc_id(String(r.get("role", "")))
		if nid.is_empty():
			continue
		var p := Vector2(r.get("pos", r.base_pos)) - Vector2(0.0, 5.0)
		var d := p.distance_to(local_pos)
		if d < best_dist:
			best_dist = d
			best_id = nid
	if not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) >= 0.5:
		var wp := Vector2(float(watchman.x), float(watchman.y) - 5.0)
		if wp.distance_to(local_pos) < best_dist:
			best_id = "watchman_tetsuzo"
	return best_id


func _npc_anchor_pos(npc_id: String) -> Vector2:
	for pet in pets:
		var role_k := "pet_cat" if String(pet.get("kind", "cat")) == "cat" else "pet_dog"
		if CampNpcs.role_to_npc_id(role_k) == npc_id and String(pet.get("state", "inside")) != "inside":
			return Vector2(pet.get("pos", pet.base_pos)) - Vector2(0.0, 11.0)
	for r in residents:
		if CampNpcs.role_to_npc_id(String(r.get("role", ""))) == npc_id and String(r.get("state", "inside")) != "inside":
			return Vector2(r.get("pos", r.base_pos)) - Vector2(0.0, 16.0)
	if npc_id == "watchman_tetsuzo" and not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside":
		return Vector2(float(watchman.x), float(watchman.y) - 16.0)
	var entry := CampNpcs.npc_of(npc_id)
	if not entry.is_empty():
		var door := _facility_door(String(entry.get("facility", "camp")))
		if door != Vector2.ZERO:
			return door - Vector2(0.0, 18.0)
	return Vector2(size.x * 0.5, maxf(24.0, size.y - 36.0))


func show_speech_bubble(npc_id: String, text: String, is_heart := false) -> void:
	if not bubbles_enabled or text.strip_edges().is_empty():
		return
	var trimmed := text.strip_edges()
	if trimmed.length() > 18:
		trimmed = trimmed.substr(0, 17) + "…"
	for b in speech_bubbles:
		if String(b.get("npc_id", "")) == npc_id:
			b["text"] = trimmed
			b["life"] = 0.0
			b["max_life"] = 3.2
			b["heart"] = is_heart
			queue_redraw()
			return
	speech_bubbles.append({
		"npc_id": npc_id,
		"text": trimmed,
		"life": 0.0,
		"max_life": 3.2,
		"heart": is_heart,
	})
	var pos := _npc_anchor_pos(npc_id)
	_spawn_hover_sparkle(pos, "pet" if is_heart else "child")
	queue_redraw()


func set_hovered_npc(npc_id: String) -> void:
	if hovered_npc_id != npc_id:
		hovered_npc_id = npc_id
		queue_redraw()


func set_wish_npcs(ids: Array) -> void:
	wish_npc_ids.clear()
	for v in ids:
		wish_npc_ids.append(String(v))
	queue_redraw()


func set_npc_status_sets(wishes: Array, favors: Array, close_friends: Array, ungreeted: Array) -> void:
	wish_npc_ids.clear()
	for v in wishes:
		wish_npc_ids.append(String(v))
	favor_npc_ids.clear()
	for v in favors:
		favor_npc_ids.append(String(v))
	close_friend_ids.clear()
	for v in close_friends:
		close_friend_ids.append(String(v))
	ungreeted_npc_ids.clear()
	for v in ungreeted:
		ungreeted_npc_ids.append(String(v))
	queue_redraw()


func weather_key() -> String:
	match weather_id:
		5:
			return "thunderstorm"
		8:
			return "hail"
		9:
			return "hurricane"
		13:
			return "dense_fog"
		14:
			return "hoarfrost"
		15:
			return "sunshower"
		16:
			return "sleet"
		17:
			return "rime"
		18:
			return "breezy"
		19:
			return "heatwave"
		20:
			return "freezing_rain"
		21:
			return "dust_haze"
		22:
			return "blizzard"
		23:
			return "misty_rain"
		24:
			return "graupel"
		25:
			return "sun_mist"
		26:
			return "thundersnow"
		27:
			return "sultry"
	return ""


func current_env_context() -> Dictionary:
	return {
		"weather_mode": weather_mode(),
		"weather_key": weather_key(),
		"phase": time_phase(),
		"phenomenon": moment_phenomenon(),
		"summer_sun": is_summer_sun(),
		"occasion": active_occasion(),
		"minute": minute,
	}


func interact_commuter_at(local_pos: Vector2, radius := 22.0) -> bool:
	var best_idx := -1
	var best_d := radius
	for i in range(commuters.size()):
		var c: Dictionary = commuters[i]
		if String(c.get("state", "inside")) == "inside" or float(c.get("alpha", 0.0)) < 0.5:
			continue
		var p := Vector2(float(c.x), float(c.y) - 5.0)
		var d := p.distance_to(local_pos)
		if d < best_d:
			best_d = d
			best_idx = i
	if best_idx < 0:
		return false
	var target: Dictionary = commuters[best_idx]
	target["hover_react"] = 1.25
	target["facing"] = 1 if local_pos.x >= float(target.x) else -1
	var anchor := Vector2(float(target.x), float(target.y) - 16.0)
	_spawn_hover_sparkle(anchor, String(target.get("archetype", "child")))
	var occ := active_occasion()
	var wmode := weather_mode()
	var line := GameText.camp_ui("camp_villagers.interact_commuter_at.line")
	if not occ.is_empty():
		var occ_lines := {
			"new_year": GameText.camp_ui("camp_villagers.interact_commuter_at.new_year"),
			"hanami": GameText.camp_ui("camp_villagers.interact_commuter_at.hanami"),
			"tanabata": GameText.camp_ui("camp_villagers.interact_commuter_at.tanabata"),
			"summer_matsuri": GameText.camp_ui("camp_villagers.interact_commuter_at.summer_matsuri"),
			"mid_autumn": GameText.camp_ui("camp_villagers.interact_commuter_at.mid_autumn"),
			"halloween": GameText.camp_ui("camp_villagers.interact_commuter_at.halloween"),
			"christmas": GameText.camp_ui("camp_villagers.interact_commuter_at.christmas"),
			"new_years_eve": GameText.camp_ui("camp_villagers.interact_commuter_at.new_years_eve"),
			"caravan_market": GameText.camp_ui("camp_villagers.interact_commuter_at.caravan_market"),
			"lantern_night": GameText.camp_ui("camp_villagers.interact_commuter_at.lantern_night"),
			"bonfire_feast": GameText.camp_ui("camp_villagers.interact_commuter_at.bonfire_feast"),
			"starlight_watch": GameText.camp_ui("camp_villagers.interact_commuter_at.starlight_watch"),
		}
		line = String(occ_lines.get(occ, line))
	elif wmode in ["rain", "moderate_rain", "severe", "lightning"]:
		line = GameText.camp_ui("camp_villagers.interact_commuter_at.line_2")
	elif wmode == "light_snow":
		line = GameText.camp_ui("camp_villagers.interact_commuter_at.line_3")
	elif wmode == "fog":
		line = GameText.camp_ui("camp_villagers.interact_commuter_at.line_4")
	speech_bubbles.append({
		"npc_id": "_commuter_%d" % best_idx,
		"text": line,
		"pos_override": anchor,
		"life": 0.0,
		"max_life": 2.8,
		"heart": false,
	})
	queue_redraw()
	return true


func trigger_tier_welcome(tier: int) -> void:
	var rows := CampNpcs.tier_unlocked_npcs(tier)
	if rows.is_empty():
		return
	var new_ids: Array[String] = []
	for row in rows:
		new_ids.append(String(row.get("id", "")))
	var greeted := 0
	for r in residents:
		var nid := CampNpcs.role_to_npc_id(String(r.get("role", "")))
		if new_ids.has(nid):
			r["arrival_glow"] = 5.5
			r["hover_react"] = 1.4
			var pos := Vector2(r.get("pos", r.base_pos)) - Vector2(0.0, 14.0)
			_spawn_hover_sparkle(pos, "pet")
			if greeted < 2:
				show_speech_bubble(nid, GameText.camp_ui("camp_villagers.trigger_tier_welcome") if greeted == 0 else GameText.camp_ui("camp_villagers.trigger_tier_welcome_2"), true)
				greeted += 1
	queue_redraw()


## Restrained cursor-proximity probe: triggers friendly wave/nod/pet-hop with per-entity cooldown.
## Never consumes mouse events (mouse_filter stays MOUSE_FILTER_IGNORE).
func trigger_hover_probe(local_pos: Vector2) -> int:
	if not motion_enabled or anchors.is_empty():
		return 0
	var triggered := 0
	var radius := 22.0
	for r in residents:
		if String(r.get("state", "inside")) == "inside" or float(r.get("alpha", 0.0)) < 0.7:
			continue
		if float(r.get("hover_cd", 0.0)) > 0.0:
			continue
		var p := Vector2(r.get("pos", r.base_pos))
		if p.distance_to(local_pos) <= radius:
			r["hover_react"] = 0.95
			r["hover_cd"] = 4.2
			r["facing"] = 1 if local_pos.x >= p.x else -1
			var nid := CampNpcs.role_to_npc_id(String(r.get("role", "")))
			var is_close := not nid.is_empty() and close_friend_ids.has(nid)
			_spawn_hover_sparkle(p - Vector2(0.0, 11.0 if String(r.archetype) == "child" else 14.0), "pet" if is_close else String(r.archetype))
			if is_close and (elapsed - float(_friend_bubble_cd.get(nid, -99.0))) >= 22.0:
				_friend_bubble_cd[nid] = elapsed
				show_speech_bubble(nid, CampNpcs.contextual_line(nid, current_env_context(), "greet"), true)
			triggered += 1
	for c in commuters:
		if String(c.get("state", "inside")) == "inside" or float(c.get("alpha", 0.0)) < 0.7:
			continue
		if String(c.get("state", "")) == "hurry_home":
			continue
		if float(c.get("hover_cd", 0.0)) > 0.0:
			continue
		var p := Vector2(float(c.x), float(c.y))
		if p.distance_to(local_pos) <= radius:
			c["hover_react"] = 0.95
			c["hover_cd"] = 4.2
			_spawn_hover_sparkle(p - Vector2(0.0, 11.0 if String(c.archetype) == "child" else 14.0), String(c.archetype))
			triggered += 1
	for pet in pets:
		if String(pet.get("state", "inside")) == "inside" or float(pet.get("alpha", 0.0)) < 0.7:
			continue
		if float(pet.get("hover_cd", 0.0)) > 0.0:
			continue
		var p := Vector2(pet.get("pos", pet.base_pos))
		if p.distance_to(local_pos) <= radius + 4.0:
			pet["hover_react"] = 1.15
			pet["hover_cd"] = 3.8
			var p_role := "pet_cat" if String(pet.get("kind", "cat")) == "cat" else "pet_dog"
			var p_nid := CampNpcs.role_to_npc_id(p_role)
			if not p_nid.is_empty() and close_friend_ids.has(p_nid) and (elapsed - float(_friend_bubble_cd.get(p_nid, -99.0))) >= 22.0:
				_friend_bubble_cd[p_nid] = elapsed
				show_speech_bubble(p_nid, CampNpcs.contextual_line(p_nid, current_env_context(), "greet"), true)
			_spawn_hover_sparkle(p - Vector2(0.0, 8.0), "pet")
			triggered += 1
	if triggered > 0:
		queue_redraw()
	return triggered


func _spawn_hover_sparkle(pos: Vector2, who: String) -> void:
	var col := Color("f5b2c0") if who == "pet" else (GOLD if who == "child" else Color("f2e6c8"))
	particles.append({
		"kind": "wonder_sparkle",
		"pos": pos,
		"vel": Vector2(_rng.randf_range(-2.0, 2.0), -6.5),
		"life": 0.0,
		"max_life": 0.72,
		"size": 1.8,
		"col": col,
	})


func archetype_counts(outdoor_only := false) -> Dictionary:
	var counts := {"man": 0, "woman": 0, "elder": 0, "child": 0}
	for r in residents:
		if outdoor_only and (String(r.get("state", "inside")) == "inside" or float(r.get("alpha", 0.0)) <= 0.05):
			continue
		var k := String(r.get("archetype", "man"))
		counts[k] = int(counts.get(k, 0)) + 1
	for c in commuters:
		if outdoor_only and (String(c.get("state", "inside")) == "inside" or float(c.get("alpha", 0.0)) <= 0.05):
			continue
		var k := String(c.get("archetype", "man"))
		counts[k] = int(counts.get(k, 0)) + 1
	if not watchman.is_empty():
		if not outdoor_only or (String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) > 0.05):
			counts["man"] = int(counts["man"]) + 1
	return counts


func umbrella_bearer_count() -> int:
	var mode := weather_mode()
	if not (mode in ["rain", "moderate_rain", "light_snow"]):
		return 0
	var count := 0
	for c in commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.05 and bool(c.get("uses_umbrella", false)):
			count += 1
	return count


func parasol_bearer_count() -> int:
	if not is_summer_sun():
		return 0
	var count := 0
	for r in residents:
		if String(r.get("state", "inside")) != "inside" and float(r.get("alpha", 0.0)) > 0.05 and bool(r.get("uses_parasol", false)):
			count += 1
	for c in commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.05 and bool(c.get("uses_parasol", false)):
			count += 1
	return count


func reacting_count(phenomenon_name := "") -> int:
	var active := active_phenomenon()
	if active.is_empty():
		return 0
	if not phenomenon_name.is_empty() and active != phenomenon_name:
		return 0
	var count := 0
	for r in residents:
		var st := String(r.get("state", "inside"))
		if st in ["admire", "chase_fireflies", "awe_blood_moon"] and float(r.get("alpha", 0.0)) > 0.05:
			count += 1
	for c in commuters:
		var st := String(c.get("state", "inside"))
		if st in ["admire", "chase_fireflies", "awe_blood_moon"] and float(c.get("alpha", 0.0)) > 0.05:
			count += 1
	if not watchman.is_empty():
		var wst := String(watchman.get("state", "inside"))
		if wst in ["admire", "awe_blood_moon"] and float(watchman.get("alpha", 0.0)) > 0.05:
			count += 1
	return count


func lantern_bearer_count() -> int:
	var phase := time_phase()
	var wants_lantern := phase in ["evening", "curfew", "late_night"] or daylight.x >= 0.45
	if not wants_lantern:
		return 0
	var count := 0
	for r in residents:
		if String(r.get("state", "inside")) != "inside" and float(r.get("alpha", 0.0)) > 0.05:
			count += 1
	for c in commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.05:
			count += 1
	if not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) > 0.05:
		count += 1
	return count


func lantern_positions() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var phase := time_phase()
	if not (phase in ["evening", "curfew", "late_night"] or daylight.x >= 0.45):
		return pts
	if not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) > 0.2:
		pts.append(Vector2(float(watchman.x), float(watchman.y)))
	for c in commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.2:
			pts.append(Vector2(float(c.x), float(c.y)))
	return pts


func configure(level: int, new_anchors: Dictionary) -> void:
	var clamped_level := clampi(level, 1, 39)
	var prev_level := camp_level
	var level_changed := camp_level != clamped_level
	camp_level = clamped_level
	anchors = new_anchors
	if anchors.is_empty():
		return
	var had_residents := not residents.is_empty()
	if level_changed or not had_residents:
		_rebuild_residents()
	else:
		_reanchor_residents()
	_ensure_commuters(level_changed)
	_ensure_pets()
	_ensure_watchman()
	if not _env_initialized or not motion_enabled or level_changed:
		snap_to_environment()
	if had_residents and level_changed and clamped_level > prev_level:
		for t in CampNpcs.UNLOCK_TIERS:
			var tier_v := int(t)
			if tier_v > 1 and prev_level < tier_v and clamped_level >= tier_v:
				trigger_tier_welcome(tier_v)
	queue_redraw()


func _nearest_door_key(pos_x: float) -> String:
	var best_k := ""
	var best_d := 1e9
	for k in _door_keys():
		var d := absf(float(anchors[k].door.x) - pos_x)
		if d < best_d:
			best_d = d
			best_k = k
	return best_k


func _facility_door(facility_key: String) -> Vector2:
	if anchors.has(facility_key) and anchors[facility_key].has("door"):
		return Vector2(anchors[facility_key].door)
	var keys := _door_keys()
	if not keys.is_empty():
		return Vector2(anchors[keys[0]].door)
	return Vector2.ZERO


func _build_resident_specs() -> Array[Dictionary]:
	return CampVillagersSpecs.build_resident_specs(anchors, InteriorStage.level_tier(camp_level, InteriorStage.CAMP_UPGRADES))


func _rebuild_residents() -> void:
	residents.clear()
	for spec in _build_resident_specs():
		spec["pos"] = Vector2(spec.base_pos)
		spec["state"] = "work"
		spec["alpha"] = 1.0
		spec["timer"] = 0.0
		spec["uses_parasol"] = false
		spec["hover_react"] = 0.0
		spec["hover_cd"] = 0.0
		residents.append(spec)


func _reanchor_residents() -> void:
	var specs := _build_resident_specs()
	if specs.size() != residents.size():
		_rebuild_residents()
		return
	for i in residents.size():
		var prev_base: Vector2 = residents[i].base_pos
		var next_base: Vector2 = specs[i].base_pos
		var delta := next_base - prev_base
		residents[i].base_pos = next_base
		if specs[i].has("start_pos"):
			residents[i].start_pos = specs[i].start_pos
			residents[i].end_pos = specs[i].end_pos
		residents[i].pos = Vector2(residents[i].pos) + delta


func _door_keys() -> Array[String]:
	var keys: Array[String] = []
	for k in ["roster", "forge", "camp", "achievements", "pvp"]:
		if anchors.has(k) and anchors[k].has("door"):
			keys.append(k)
	return keys


func _target_commuter_count() -> int:
	# Bustling right from Lv.1 (8 commuters + 14 residents = 22 daytime townsfolk)
	# and scales smoothly up to 20 commuters (+ 30 residents = 50 townsfolk) at Lv.39.
	return clampi(8 + int(camp_level / 3), 8, 20)


func _commuter_blueprint(idx: int) -> Dictionary:
	return CampVillagersSpecs.commuter_blueprint(idx)


func _ensure_commuters(force_count_update := false) -> void:
	var keys := _door_keys()
	if keys.size() < 2:
		return
	var target_count := _target_commuter_count()
	if not force_count_update and commuters.size() == target_count:
		for c in commuters:
			var dest_k := String(c.dest)
			if anchors.has(dest_k):
				c.y = float(anchors[dest_k].ground_y) + float(c.lane)
		return
	while commuters.size() < target_count:
		var idx := commuters.size()
		var bp := _commuter_blueprint(idx)
		var arch := String(bp.archetype)
		var origin_k := keys[idx % keys.size()]
		var dest_k := keys[(idx + 1 + (idx % 3)) % keys.size()]
		var d0: Vector2 = anchors[origin_k].door
		var d1: Vector2 = anchors[dest_k].door
		var frac := fmod(0.14 + float(idx) * 0.17, 0.86)
		var lane := -1.5 + float(idx % 4) * 1.15
		var start_x := lerpf(d0.x, d1.x, frac)
		var umbrella_slot := idx in [0, 1, 4, 5, 6, 8, 10, 13]
		var evening_slot := (arch == "man" or arch == "woman") and (idx % 2 == 0) and idx != 12
		commuters.append({
			"idx": idx,
			"archetype": arch,
			"garment": String(bp.garment),
			"pair_kind": String(bp.pair),
			"child_prop": String(bp.get("prop", "pinwheel")),
			"origin": origin_k,
			"dest": dest_k,
			"state": "walk",
			"timer": 0.0,
			"x": start_x,
			"y": float(anchors[origin_k].ground_y) + lane,
			"lane": lane,
			"speed": float(bp.speed),
			"facing": 1 if d1.x >= d0.x else -1,
			"tunic": bp.tunic,
			"accent": bp.accent,
			"hat": bp.hat,
			"commuter_role": bp.role,
			"cargo": bp.cargo,
			"can_umbrella": umbrella_slot and (arch == "man" or arch == "woman"),
			"umbrella_style": 0 if String(bp.pair) == "shared_umbrella" else (idx % UMBRELLA_PALETTES.size()),
			"uses_umbrella": false,
			"can_parasol": arch == "woman" or arch == "elder",
			"parasol_style": idx % PARASOL_PALETTES.size(),
			"uses_parasol": false,
			"evening_walker": evening_slot,
			"dusk_lighter": idx == 0,
			"snow_player": arch == "child" and idx <= 7,
			"firefly_chaser": arch == "child" and idx <= 7,
			"alpha": 1.0,
			"phase": _rng.randf_range(0.0, TAU),
			"hover_react": 0.0,
			"hover_cd": 0.0,
		})
	while commuters.size() > target_count:
		commuters.pop_back()


func _ensure_pets() -> void:
	if not anchors.has("roster"):
		pets.clear()
		return
	var a: Dictionary = anchors.roster
	var cat_base := Vector2(float(a.door.x) - 26.0, float(a.ground_y) - 0.5)
	var dog_base := Vector2(float(a.door.x) + 30.0, float(a.ground_y) + 1.8)
	if pets.size() == 2:
		pets[0]["base_pos"] = cat_base
		pets[1]["base_pos"] = dog_base
		if String(pets[0].state) != "inside":
			pets[0]["pos"] = Vector2(clampf(float(Vector2(pets[0].pos).x), cat_base.x - 8.0, cat_base.x + 8.0), cat_base.y)
		if String(pets[1].state) != "inside":
			pets[1]["pos"] = Vector2(clampf(float(Vector2(pets[1].pos).x), dog_base.x - 18.0, dog_base.x + 18.0), dog_base.y)
		return
	pets = [
		{
			"kind": "cat", "facility": "roster",
			"base_pos": cat_base, "pos": cat_base,
			"facing": 1, "state": "nap", "alpha": 1.0,
			"phase": 0.6, "timer": 2.4, "hover_react": 0.0, "hover_cd": 0.0,
		},
		{
			"kind": "dog", "facility": "roster",
			"base_pos": dog_base, "pos": dog_base,
			"facing": -1, "state": "trot", "alpha": 1.0,
			"phase": 1.8, "timer": 1.5, "hover_react": 0.0, "hover_cd": 0.0,
		},
	]


func _ensure_watchman() -> void:
	var keys := _door_keys()
	if keys.is_empty():
		return
	var left_x := float(anchors[keys[0]].door.x)
	var right_x := float(anchors[keys[-1]].door.x)
	var gy := float(anchors[keys[0]].ground_y) + 0.8
	if watchman.is_empty():
		watchman = {
			"archetype": "man",
			"x": lerpf(left_x, right_x, 0.44),
			"y": gy,
			"facing": 1,
			"speed": 14.5,
			"state": "inside",
			"timer": 0.0,
			"alpha": 0.0,
			"clap_phase": 0.0,
		}
	else:
		watchman.y = gy
		watchman.x = clampf(float(watchman.x), minf(left_x, right_x) - 10.0, maxf(left_x, right_x) + 10.0)


func _is_gusty() -> bool:
	return absf(wind) >= 0.55


func _is_freezing() -> bool:
	return temperature <= -6.0


func _is_blazing_hot() -> bool:
	return temperature >= 32.0 and daylight.x < 0.35


func _effective_garment(base_garment: String, arch: String, mode: String, has_umbrella: bool, style_seed: int) -> String:
	# Rain/snow straw mino raincoat (蓑衣) for uncovered outdoor men!
	if arch == "man" and not has_umbrella and mode in ["rain", "moderate_rain", "light_snow"]:
		return "mino"
	if arch == "child":
		if season == 3 or temperature <= 4.0:
			return "winter_coat"
		if season == 1 or temperature >= 26.0:
			return "jinbei"
		return base_garment
	if arch == "elder":
		if season == 3 or temperature <= 4.0:
			return "hanten"
		if (season == 1 or temperature >= 26.0) and base_garment == "hanten":
			return "haori_elder"
		return base_garment
	if arch == "woman":
		if (season == 1 or temperature >= 26.0) and base_garment == "shawl":
			return "kosode"
		if season == 2 and base_garment == "kosode" and style_seed % 2 == 1:
			return "shawl"
		return base_garment
	# Man seasonal adaptation
	if (season == 1 or temperature >= 26.0) and base_garment == "ronin_cloak":
		return "haori"
	return base_garment


func _seasonal_tunic(base_col: Color, arch: String) -> Color:
	if season == 1 or temperature >= 26.0:
		# Cooler, brighter summer yukata/jinbei daylight shift
		if arch == "woman" or arch == "child":
			return base_col.lerp(Color("e8f2f5"), 0.18)
		return base_col.lerp(Color("dce8ee"), 0.12)
	if season == 3 or temperature <= 3.0:
		# Deeper warm winter wool/padded palette
		return base_col.lerp(Color("452b22"), 0.14)
	if season == 2:
		# Warm autumn maple-gold harmonic tint
		return base_col.lerp(Color("9c6335"), 0.10)
	return base_col


func _wears_winter_scarf(arch: String, garment: String) -> bool:
	if garment in ["miko", "mino"]:
		return false
	if season == 3 or temperature <= 4.0:
		return true
	return arch in ["child", "elder"] and temperature <= 7.0


func _commuter_pair_active(c: Dictionary, mode: String, phase: String) -> bool:
	var pair := String(c.get("pair_kind", ""))
	if pair.is_empty():
		return false
	if String(c.get("state", "inside")) in ["inside", "hurry_home"]:
		return false
	if pair == "mother_child":
		if not (mode in ["clear", "fog"]) or weather_id == 13:
			return false
		if not (phase in ["day", "dawn", "dusk"]):
			return false
		if phase == "dusk" and minute >= 1055.0:
			return false
		return not _is_gusty() and not _is_freezing()
	if pair == "shared_umbrella":
		return mode == "rain" and bool(c.get("uses_umbrella", false)) and phase in ["day", "dusk"]
	return false


func _pet_allowed_out(pet: Dictionary, mode: String, phase: String, phenom: String) -> bool:
	if mode in ["severe", "lightning", "rain", "moderate_rain"]:
		return false
	if _is_gusty() or _is_freezing():
		return false
	if phase in ["late_night", "curfew"]:
		return false
	if phenom == "blood_moon":
		return false
	var kind := String(pet.get("kind", "cat"))
	if kind == "cat":
		if mode == "light_snow":
			return false
		if phase == "dawn" and minute < 370.0:
			return false
		if phase == "evening":
			return temperature >= 6.0 and minute < 1210.0
		return temperature >= 4.0
	# Shiba Inu loves clear/fog daytime & gentle snow!
	if mode == "light_snow":
		return phase == "day" and weather_id == 4
	if phase == "evening":
		return false
	if phase == "dawn" and minute < 360.0:
		return false
	if weather_id == 13:
		return false
	return true


func _resident_wants_parasol(res: Dictionary) -> bool:
	if not is_summer_sun():
		return false
	if not bool(res.get("can_parasol", false)):
		return false
	var arch := String(res.get("archetype", "man"))
	if arch == "elder":
		return temperature >= 27.5
	return arch == "woman"


func _commuter_wants_parasol(c: Dictionary) -> bool:
	if not is_summer_sun():
		return false
	if not bool(c.get("can_parasol", false)):
		return false
	var arch := String(c.get("archetype", "man"))
	if arch == "woman":
		return true
	if arch == "elder":
		return temperature >= 27.5
	return false


func _resident_allowed_out(res: Dictionary, mode: String, phase: String, phenom: String) -> bool:
	var arch := String(res.get("archetype", "man"))
	if mode == "severe":
		return false
	if mode == "lightning":
		if arch in ["elder", "child"]:
			return false
		return String(res.get("role", "")) == "guard_man" and phase == "day"
	if mode in ["rain", "moderate_rain"]:
		return false
	if mode == "light_snow":
		if String(res.get("role", "")) == "snow_child":
			return phase == "day" and not _is_gusty() and not _is_freezing()
		return false
	if bool(res.get("winter_only", false)):
		if season != 3 or snow_depth <= 0.10 or phase != "day":
			return false
		if arch == "child" and (_is_gusty() or _is_freezing()):
			return false
		return true
	if bool(res.get("autumn_only", false)):
		return season == 2 and phase == "day"
	if weather_id == 13 and arch == "child":
		return false
	if arch in ["elder", "child"] and (_is_gusty() or _is_freezing()):
		return false
	if arch == "elder" and _is_blazing_hot() and String(res.get("action", "")) != "sit_tea":
		return false
	if phase in ["late_night", "curfew"]:
		return false
	if phase == "dawn":
		if minute < 330.0:
			return false
		if minute < 360.0:
			return bool(res.get("evening_active", false))
	if phase == "evening":
		if phenom == "blood_moon" and arch in ["elder", "child"]:
			return false
		if phenom == "fireflies" and bool(res.get("firefly_chaser", false)) and minute < 1230.0:
			return true
		if phenom == "full_moon" and bool(res.get("moon_viewer", false)) and minute < 1230.0:
			return true
		if _is_festive_evening_occasion() and arch == "child" and bool(res.get("firefly_chaser", false)) and minute < 1320.0:
			return true
		if arch in ["elder", "child"]:
			return false
		return bool(res.get("evening_active", false))
	if phase == "dusk" and arch == "child":
		return phenom in ["rainbow", "fireflies"] or _is_festive_evening_occasion() or minute < 1055.0
	return true


func _commuter_allowed_out(c: Dictionary, mode: String, phase: String, phenom: String) -> bool:
	var arch := String(c.get("archetype", "man"))
	var idx := int(c.idx)
	if mode == "severe":
		return false
	if phase in ["late_night", "curfew"]:
		return false
	if mode == "lightning":
		if arch in ["elder", "child"]:
			return false
		return idx < 2 and phase in ["day", "dusk"]
	if mode == "moderate_rain":
		if arch in ["elder", "child"]:
			return false
		var cap := 2 if phase == "evening" else mini(4, 2 + InteriorStage.level_tier(camp_level, InteriorStage.CAMP_UPGRADES) / 2)
		return bool(c.can_umbrella) and _umbrella_rank(idx) < cap
	if mode == "rain":
		if arch in ["elder", "child"]:
			return false
		if phase == "evening":
			return bool(c.can_umbrella) and _umbrella_rank(idx) < 2
		var max_umbrellas := clampi(4 + InteriorStage.level_tier(camp_level, InteriorStage.CAMP_UPGRADES) / 2, 4, 6)
		return bool(c.can_umbrella) and _umbrella_rank(idx) < max_umbrellas
	if mode == "light_snow":
		if arch == "elder":
			return false
		if arch == "child":
			return bool(c.get("snow_player", false)) and phase == "day" and not _is_gusty() and not _is_freezing()
		if phase == "evening":
			return bool(c.can_umbrella) and _umbrella_rank(idx) < 2
		var max_snow_walkers := clampi(4 + InteriorStage.level_tier(camp_level, InteriorStage.CAMP_UPGRADES) / 2, 4, 6)
		return bool(c.can_umbrella) and _umbrella_rank(idx) < max_snow_walkers
	if weather_id == 13 and arch == "child":
		return false
	if arch in ["elder", "child"] and (_is_gusty() or _is_freezing()):
		return false
	if arch == "elder" and _is_blazing_hot():
		return false
	if phase == "dawn":
		if minute < 330.0:
			return false
		if minute < 360.0:
			return bool(c.evening_walker) and arch != "child"
	if phase == "evening":
		if phenom == "blood_moon":
			return arch == "man" and idx == 0
		if phenom == "fireflies" and bool(c.get("firefly_chaser", false)) and minute < 1230.0:
			return true
		if phenom == "full_moon" and arch == "elder" and idx <= 2 and minute < 1230.0:
			return true
		if _is_festive_evening_occasion() and arch == "child" and idx <= 2 and minute < 1320.0:
			return true
		if arch in ["elder", "child"]:
			return false
		return bool(c.evening_walker)
	if phase == "dusk" and arch == "child":
		return phenom in ["rainbow", "fireflies"] or _is_festive_evening_occasion() or minute < 1055.0
	return true


func _umbrella_rank(idx: int) -> int:
	var rank := 0
	for c in commuters:
		if bool(c.get("can_umbrella", false)):
			if int(c.idx) == idx:
				return rank
			rank += 1
	return 99


func _commuter_wants_umbrella(c: Dictionary, mode: String) -> bool:
	if mode == "rain" or mode == "moderate_rain":
		return bool(c.get("can_umbrella", false))
	if mode == "light_snow":
		# Majority carry oil-paper umbrellas; 1 man strolls in a straw mino + snow-dusted kasa.
		return bool(c.get("can_umbrella", false)) and _umbrella_rank(int(c.idx)) != 2
	return false


func _watchman_allowed_out(mode: String, phase: String) -> bool:
	if mode == "severe":
		return false
	return phase == "late_night"


func _target_resident_phenomenon_state(res: Dictionary, phenom: String) -> String:
	if phenom.is_empty():
		var occ := active_occasion()
		if occ in ["summer_matsuri", "new_years_eve", "lantern_night", "starlight_watch"] and daylight.x >= 0.28 and bool(res.get("admires_sky", false)):
			return "admire"
		return "work"
	var arch := String(res.get("archetype", "man"))
	if phenom == "rainbow" and bool(res.get("admires_sky", false)):
		return "admire"
	if phenom == "fireflies" and bool(res.get("firefly_chaser", false)):
		return "chase_fireflies"
	if phenom == "fireflies" and arch == "woman" and bool(res.get("admires_sky", false)):
		return "admire"
	if phenom == "meteors" and bool(res.get("admires_sky", false)):
		return "admire"
	if phenom == "full_moon" and bool(res.get("moon_viewer", false)):
		return "admire"
	if phenom == "blood_moon":
		return "awe_blood_moon"
	return "work"


func _commuter_reacts_to_phenomenon(c: Dictionary, phenom: String) -> bool:
	if phenom.is_empty():
		var occ := active_occasion()
		if occ in ["summer_matsuri", "new_years_eve", "lantern_night", "starlight_watch"] and daylight.x >= 0.30:
			return String(c.get("archetype", "man")) in ["child", "woman"] or int(c.idx) % 3 == 0
		return false
	var arch := String(c.get("archetype", "man"))
	if phenom == "rainbow":
		return arch in ["child", "woman", "elder"] or int(c.idx) % 2 == 0
	if phenom == "fireflies":
		return arch == "child" or arch == "woman"
	if phenom == "meteors":
		return true
	if phenom == "blood_moon":
		return true
	if phenom == "full_moon":
		return arch in ["elder", "woman"]
	return false


func snap_to_environment() -> void:
	if anchors.is_empty():
		return
	var mode := weather_mode()
	var phase := time_phase()
	var phenom := active_phenomenon()
	var keys := _door_keys()
	for r in residents:
		var allow := _resident_allowed_out(r, mode, phase, phenom)
		r.uses_parasol = allow and _resident_wants_parasol(r)
		if allow:
			r.state = _target_resident_phenomenon_state(r, phenom)
			r.pos = Vector2(r.base_pos)
			r.alpha = 1.0
		else:
			r.state = "inside"
			r.pos = _facility_door(String(r.facility))
			r.alpha = 0.0
	for c in commuters:
		var allow := _commuter_allowed_out(c, mode, phase, phenom)
		c.uses_umbrella = allow and _commuter_wants_umbrella(c, mode)
		c.uses_parasol = allow and not bool(c.uses_umbrella) and _commuter_wants_parasol(c)
		if allow:
			var dest_k := String(c.dest)
			var orig_k := String(c.origin)
			if not anchors.has(dest_k) or not anchors.has(orig_k):
				if keys.size() >= 2:
					orig_k = keys[int(c.idx) % keys.size()]
					dest_k = keys[(int(c.idx) + 1) % keys.size()]
					c.origin = orig_k
					c.dest = dest_k
			c.alpha = 1.0
			if anchors.has(orig_k) and anchors.has(dest_k):
				var frac := fmod(0.18 + float(c.idx) * 0.23, 0.80)
				c.x = lerpf(float(anchors[orig_k].door.x), float(anchors[dest_k].door.x), frac)
				c.y = float(anchors[dest_k].ground_y) + float(c.lane)
				c.facing = 1 if float(anchors[dest_k].door.x) >= float(c.x) else -1
			if _commuter_reacts_to_phenomenon(c, phenom):
				if phenom == "fireflies" and String(c.archetype) == "child":
					c.state = "chase_fireflies"
				elif phenom == "blood_moon":
					c.state = "awe_blood_moon"
				else:
					c.state = "admire"
				c.timer = _rng.randf_range(2.2, 4.8)
				c.facing = 1 if phenom == "rainbow" else int(c.facing)
			else:
				c.state = "walk"
		else:
			c.state = "inside"
			c.alpha = 0.0
			c.timer = _rng.randf_range(0.6, 2.0)
	for pet in pets:
		var p_allow := _pet_allowed_out(pet, mode, phase, phenom)
		if p_allow:
			pet.state = "nap" if String(pet.kind) == "cat" else "trot"
			pet.pos = Vector2(pet.base_pos)
			pet.alpha = 1.0
		else:
			pet.state = "inside"
			pet.pos = _facility_door(String(pet.facility))
			pet.alpha = 0.0
	if not watchman.is_empty():
		if _watchman_allowed_out(mode, phase):
			watchman.state = "awe_blood_moon" if phenom == "blood_moon" else ("admire" if phenom == "meteors" else "patrol")
			watchman.timer = 2.4
			watchman.alpha = 1.0
			if keys.size() >= 2:
				watchman.x = lerpf(float(anchors[keys[0]].door.x), float(anchors[keys[-1]].door.x), 0.44)
				watchman.y = float(anchors[keys[0]].ground_y) + 0.8
		else:
			watchman.state = "inside"
			watchman.alpha = 0.0
	if mode != "clear" or phase in ["evening", "curfew", "late_night"]:
		var kept: Array[Dictionary] = []
		for p in particles:
			if String(p.kind) != "spark" and String(p.kind) != "clash":
				kept.append(p)
		particles = kept
	queue_redraw()


func _on_regime_changed(mode: String, phase: String, phenom: String) -> void:
	for r in residents:
		var allow := _resident_allowed_out(r, mode, phase, phenom)
		var st := String(r.state)
		r.uses_parasol = allow and _resident_wants_parasol(r)
		if not allow and st != "inside":
			r.state = "hurry_home"
		elif allow and st == "inside":
			r.state = "exit_to_work"
			r.pos = _facility_door(String(r.facility))
			r.alpha = 0.0
		elif allow and st == "hurry_home":
			r.state = "exit_to_work"
		elif allow and st in ["work", "admire", "chase_fireflies", "awe_blood_moon"]:
			r.state = _target_resident_phenomenon_state(r, phenom)
	for c in commuters:
		var allow := _commuter_allowed_out(c, mode, phase, phenom)
		var st := String(c.state)
		if not allow and st != "inside":
			var near_k := _nearest_door_key(float(c.x))
			if not near_k.is_empty():
				c.dest = near_k
			c.state = "hurry_home"
			c.uses_umbrella = false
			c.uses_parasol = false
		elif allow and st == "hurry_home":
			c.state = "walk"
			c.uses_umbrella = _commuter_wants_umbrella(c, mode)
			c.uses_parasol = not bool(c.uses_umbrella) and _commuter_wants_parasol(c)
		elif allow and st in ["walk", "pause", "exit_door", "admire", "chase_fireflies", "awe_blood_moon"]:
			c.uses_umbrella = _commuter_wants_umbrella(c, mode)
			c.uses_parasol = not bool(c.uses_umbrella) and _commuter_wants_parasol(c)
			if _commuter_reacts_to_phenomenon(c, phenom):
				c.state = "chase_fireflies" if (phenom == "fireflies" and String(c.archetype) == "child") else ("awe_blood_moon" if phenom == "blood_moon" else "admire")
				c.timer = _rng.randf_range(2.5, 5.0)
				if phenom == "rainbow":
					c.facing = 1
			elif st in ["admire", "chase_fireflies", "awe_blood_moon"]:
				c.state = "walk"
	for pet in pets:
		var p_allow := _pet_allowed_out(pet, mode, phase, phenom)
		var pst := String(pet.state)
		if not p_allow and pst != "inside":
			pet.state = "hurry_home"
		elif p_allow and pst == "inside":
			pet.state = "exit_door"
			pet.pos = _facility_door(String(pet.facility))
			pet.alpha = 0.0
	if not watchman.is_empty():
		var w_allow := _watchman_allowed_out(mode, phase)
		if not w_allow and String(watchman.state) != "inside":
			watchman.state = "hurry_home"
		elif w_allow and String(watchman.state) == "inside":
			watchman.state = "patrol"
			watchman.alpha = 0.0
		elif w_allow and String(watchman.state) == "hurry_home":
			watchman.state = "patrol"


func _process(delta: float) -> void:
	if anchors.is_empty():
		return
	var dt := minf(delta, 0.05)
	elapsed += dt
	_step_hover_probe(dt)
	_step_residents(dt)
	_step_commuters(dt)
	_step_pets(dt)
	_step_watchman(dt)
	_step_particles(dt)
	for i in range(speech_bubbles.size() - 1, -1, -1):
		var b: Dictionary = speech_bubbles[i]
		b["life"] = float(b.get("life", 0.0)) + dt
		if float(b["life"]) >= float(b.get("max_life", 3.2)):
			speech_bubbles.remove_at(i)
	queue_redraw()


func _step_hover_probe(dt: float) -> void:
	for r in residents:
		r["hover_react"] = maxf(0.0, float(r.get("hover_react", 0.0)) - dt)
		r["hover_cd"] = maxf(0.0, float(r.get("hover_cd", 0.0)) - dt)
	for c in commuters:
		c["hover_react"] = maxf(0.0, float(c.get("hover_react", 0.0)) - dt)
		c["hover_cd"] = maxf(0.0, float(c.get("hover_cd", 0.0)) - dt)
	for pet in pets:
		pet["hover_react"] = maxf(0.0, float(pet.get("hover_react", 0.0)) - dt)
		pet["hover_cd"] = maxf(0.0, float(pet.get("hover_cd", 0.0)) - dt)
	if not motion_enabled or not is_visible_in_tree():
		return
	var mp := get_local_mouse_position()
	if Rect2(Vector2.ZERO, size).has_point(mp) and mp.distance_to(_last_mouse_pos) >= 2.0:
		_last_mouse_pos = mp
		trigger_hover_probe(mp)


func _step_residents(dt: float) -> void:
	var mode := weather_mode()
	var phase := time_phase()
	var phenom := active_phenomenon()
	var hurry_base := 58.0 if mode == "severe" else 44.0
	var calm_social := mode in ["clear", "fog"] and phase == "day" and phenom.is_empty()

	# Periodic cozy neighbor social visit trigger (1 stroller at a time on calm days)
	if calm_social and residents.size() >= 3:
		_social_clock -= dt
		if _social_clock <= 0.0:
			_social_clock = _rng.randf_range(16.0, 26.0)
			_try_start_social_visit()

	for r in residents:
		if float(r.get("arrival_glow", 0.0)) > 0.0:
			r["arrival_glow"] = maxf(0.0, float(r.get("arrival_glow", 0.0)) - dt)
		var allow := _resident_allowed_out(r, mode, phase, phenom)
		r.uses_parasol = allow and _resident_wants_parasol(r)
		var st := String(r.state)
		var door := _facility_door(String(r.facility))
		var arch := String(r.get("archetype", "man"))
		var arch_mult := 0.72 if arch == "elder" else (1.18 if arch == "child" else 1.0)
		if not allow and st != "inside":
			st = "hurry_home"
			r.state = st
			r.erase("visit_target")
		if st == "inside":
			r.alpha = 0.0
			r.pos = door
			if allow:
				r.state = "exit_to_work"
				r.alpha = 0.05
		elif st == "hurry_home":
			var pos := Vector2(r.pos)
			var dx := door.x - pos.x
			r.facing = 1 if dx >= 0.0 else -1
			pos.x = move_toward(pos.x, door.x, hurry_base * arch_mult * dt)
			pos.y = move_toward(pos.y, door.y, 26.0 * dt)
			r.pos = pos
			if absf(door.x - pos.x) <= 3.5:
				r.alpha = move_toward(float(r.alpha), 0.0, dt * 3.4)
				if float(r.alpha) <= 0.02:
					r.alpha = 0.0
					r.pos = door
					r.state = "inside"
		elif st == "exit_to_work":
			var target := Vector2(r.base_pos)
			var pos := Vector2(r.pos)
			var dx := target.x - pos.x
			r.facing = 1 if dx >= 0.0 else -1
			pos.x = move_toward(pos.x, target.x, 28.0 * arch_mult * dt)
			pos.y = move_toward(pos.y, target.y, 20.0 * dt)
			r.pos = pos
			r.alpha = move_toward(float(r.alpha), 1.0, dt * 2.4)
			if pos.distance_to(target) <= 2.0 and float(r.alpha) >= 0.98:
				r.pos = target
				r.alpha = 1.0
				r.state = _target_resident_phenomenon_state(r, phenom)
		elif st == "social_walk" or st == "social_chat" or st == "social_return":
			if not calm_social:
				r.state = "exit_to_work"
				r.erase("visit_target")
			elif st == "social_walk":
				var target := Vector2(r.get("visit_target", r.base_pos))
				var pos := Vector2(r.pos)
				r.facing = 1 if target.x >= pos.x else -1
				pos.x = move_toward(pos.x, target.x, 20.0 * arch_mult * dt)
				pos.y = move_toward(pos.y, target.y, 12.0 * dt)
				r.pos = pos
				if pos.distance_to(target) <= 2.5:
					r.state = "social_chat"
					r["visit_timer"] = _rng.randf_range(3.8, 5.6)
					_spawn_hover_sparkle(pos - Vector2(0.0, 14.0), "child")
			elif st == "social_chat":
				r["visit_timer"] = float(r.get("visit_timer", 0.0)) - dt
				if float(r.visit_timer) <= 0.0:
					r.state = "social_return"
			else:
				var home := Vector2(r.base_pos)
				var pos := Vector2(r.pos)
				r.facing = 1 if home.x >= pos.x else -1
				pos.x = move_toward(pos.x, home.x, 22.0 * arch_mult * dt)
				pos.y = move_toward(pos.y, home.y, 14.0 * dt)
				r.pos = pos
				if pos.distance_to(home) <= 2.0:
					r.pos = home
					r.state = _target_resident_phenomenon_state(r, phenom)
					r.erase("visit_target")
		else:
			r.alpha = 1.0
			var base_p := Vector2(r.base_pos)
			# Playful children occasionally scamper gently near their play spot on clear days
			var role_s := String(r.get("role", ""))
			if calm_social and (role_s == "play_child_a" or role_s == "play_child_b"):
				var sway := sin(elapsed * 1.35 + float(r.phase)) * 9.0
				r.pos = Vector2(base_p.x + sway, base_p.y)
				r.facing = 1 if cos(elapsed * 1.35 + float(r.phase)) >= 0.0 else -1
			else:
				r.pos = base_p
			r.state = _target_resident_phenomenon_state(r, phenom)


func _try_start_social_visit() -> void:
	var visitors: Array[Dictionary] = []
	for r in residents:
		var st := String(r.get("state", "inside"))
		if st in ["social_walk", "social_chat", "social_return"]:
			return # Keep at most 1 strolling visit at a time so the town stays serene
		if st == "work" and float(r.get("alpha", 0.0)) >= 0.95:
			var role := String(r.get("role", ""))
			if role in ["innkeeper", "storyteller_elder", "chatter_a", "tea_maiden", "shrine_keeper", "carpenter"]:
				visitors.append(r)
	if visitors.is_empty():
		return
	var mover: Dictionary = visitors[_rng.randi_range(0, visitors.size() - 1)]
	var mpos := Vector2(mover.base_pos)
	var peers: Array[Dictionary] = []
	for other in residents:
		if other == mover or String(other.get("state", "inside")) != "work":
			continue
		var d := mpos.distance_to(Vector2(other.base_pos))
		if d >= 22.0 and d <= 125.0:
			peers.append(other)
	if peers.is_empty():
		return
	var peer: Dictionary = peers[_rng.randi_range(0, peers.size() - 1)]
	var ppos := Vector2(peer.base_pos)
	var side := -10.0 if mpos.x <= ppos.x else 10.0
	mover["visit_target"] = Vector2(ppos.x + side, ppos.y)
	mover["state"] = "social_walk"


func _step_commuters(dt: float) -> void:
	var keys := _door_keys()
	if keys.size() < 2:
		return
	var mode := weather_mode()
	var phase := time_phase()
	var phenom := active_phenomenon()
	var hurry_mult := 2.05 if mode == "severe" else 1.72
	for c in commuters:
		var allow := _commuter_allowed_out(c, mode, phase, phenom)
		var state := String(c.state)
		var dest_k := String(c.dest)
		var origin_k := String(c.origin)
		var arch := String(c.get("archetype", "man"))
		if not anchors.has(dest_k) or not anchors.has(origin_k):
			continue
		if not allow and state != "inside" and state != "enter_door" and state != "hurry_home":
			var near_k := _nearest_door_key(float(c.x))
			if not near_k.is_empty():
				c.dest = near_k
				dest_k = near_k
			c.state = "hurry_home"
			state = "hurry_home"
			c.uses_umbrella = false
			c.uses_parasol = false
		var door_in: Vector2 = anchors[dest_k].door
		var door_out: Vector2 = anchors[origin_k].door
		var road_y := float(anchors[dest_k].ground_y) + float(c.lane)
		if state == "inside":
			c.alpha = 0.0
			if not allow:
				continue
			c.timer = float(c.timer) - dt
			if float(c.timer) <= 0.0:
				c.origin = dest_k
				var role := String(c.get("commuter_role", "porter"))
				var pool: Array[String] = keys
				if role == "cart_wood" or role == "cart_ore":
					var supply_pool: Array[String] = []
					for sk in ["camp", "forge", "roster"]:
						if keys.has(sk):
							supply_pool.append(sk)
					if supply_pool.size() >= 2:
						pool = supply_pool
				var next_k := pool[_rng.randi() % pool.size()]
				if next_k == dest_k:
					next_k = pool[(pool.find(dest_k) + 1 + _rng.randi() % (pool.size() - 1)) % pool.size()]
				c.dest = next_k
				c.x = door_in.x
				c.y = float(anchors[dest_k].ground_y) - 2.0
				c.facing = 1 if float(anchors[next_k].door.x) >= door_in.x else -1
				c.state = "exit_door"
				c.timer = 0.55
				c.uses_umbrella = _commuter_wants_umbrella(c, mode)
				c.uses_parasol = not bool(c.uses_umbrella) and _commuter_wants_parasol(c)
				if arch == "man":
					if dest_k == "forge":
						c.cargo = "ore"
					elif dest_k == "camp":
						c.cargo = "crate" if _rng.randf() < 0.5 else "logs"
					elif dest_k == "achievements":
						c.cargo = "scroll"
					else:
						c.cargo = "none" if _rng.randf() < 0.55 else "crate"
				else:
					c.cargo = "none"
		elif state == "exit_door":
			c.timer = float(c.timer) - dt
			var p := clampf(1.0 - float(c.timer) / 0.55, 0.0, 1.0)
			c.alpha = p
			c.x = door_out.x + float(c.facing) * p * 5.0
			c.y = lerpf(float(anchors[origin_k].ground_y) - 2.0, road_y, p)
			if float(c.timer) <= 0.0:
				c.alpha = 1.0
				c.state = "walk"
		elif state == "enter_door":
			c.timer = float(c.timer) - dt
			var p := clampf(1.0 - float(c.timer) / 0.42, 0.0, 1.0)
			c.alpha = 1.0 - p
			c.x = lerpf(float(c.x), door_in.x, minf(1.0, dt * 10.0))
			c.y = lerpf(road_y, float(anchors[dest_k].ground_y) - 2.0, p)
			if float(c.timer) <= 0.0:
				c.alpha = 0.0
				c.state = "inside"
				c.timer = _rng.randf_range(1.6, 3.8)
		elif state == "hurry_home":
			c.alpha = 1.0
			c.y = lerpf(float(c.y), road_y, minf(1.0, dt * 8.0))
			var dx := door_in.x - float(c.x)
			if absf(dx) <= 4.5:
				c.state = "enter_door"
				c.timer = 0.36
			else:
				var dir := 1.0 if dx > 0.0 else -1.0
				c.facing = int(dir)
				c.x = float(c.x) + dir * float(c.speed) * hurry_mult * dt
		elif state in ["admire", "awe_blood_moon"]:
			c.alpha = 1.0
			c.uses_umbrella = _commuter_wants_umbrella(c, mode)
			c.uses_parasol = not bool(c.uses_umbrella) and _commuter_wants_parasol(c)
			c.timer = float(c.timer) - dt
			if phenom == "rainbow":
				c.facing = 1
			if phenom.is_empty() or float(c.timer) <= 0.0:
				c.state = "walk"
		elif state == "chase_fireflies":
			c.alpha = 1.0
			c.timer = float(c.timer) - dt
			var sway_v := sin(elapsed * 2.1 + float(c.phase)) * 22.0
			c.facing = 1 if sway_v >= 0.0 else -1
			var min_x := float(anchors[keys[0]].door.x)
			var max_x := float(anchors[keys[-1]].door.x)
			c.x = clampf(float(c.x) + sway_v * dt, min_x + 8.0, max_x - 8.0)
			if phenom != "fireflies" or float(c.timer) <= 0.0:
				c.state = "walk"
		elif state == "pause":
			c.timer = float(c.timer) - dt
			c.alpha = 1.0
			if float(c.timer) <= 0.0:
				c.state = "walk"
		else:
			c.alpha = 1.0
			c.uses_umbrella = _commuter_wants_umbrella(c, mode)
			c.uses_parasol = not bool(c.uses_umbrella) and _commuter_wants_parasol(c)
			c.y = lerpf(float(c.y), road_y, minf(1.0, dt * 6.0))
			var dx := door_in.x - float(c.x)
			if absf(dx) <= 4.0:
				c.state = "enter_door"
				c.timer = 0.42
			else:
				var dir := 1.0 if dx > 0.0 else -1.0
				c.facing = int(dir)
				var pace := 1.0
				if mode == "light_snow":
					pace *= 0.80 if arch != "child" else 1.05
				elif mode == "moderate_rain":
					pace *= 1.18
				elif mode == "fog":
					pace *= 0.82
				elif phase == "evening":
					pace *= 0.86
				if absf(wind) > 0.25:
					pace *= clampf(1.0 + wind * dir * 0.24, 0.72, 1.15)
				if temperature >= 29.0 and not bool(c.uses_parasol) and arch != "child":
					pace *= 0.88
				if wetness >= 0.35 and mode == "clear" and arch != "child":
					pace *= 0.92
				if String(c.commuter_role).begins_with("cart_"):
					pace *= 0.82
				c.x = float(c.x) + dir * float(c.speed) * pace * dt
				if _commuter_reacts_to_phenomenon(c, phenom) and _rng.randf() < dt * 0.45:
					c.state = "chase_fireflies" if (phenom == "fireflies" and arch == "child") else ("awe_blood_moon" if phenom == "blood_moon" else "admire")
					c.timer = _rng.randf_range(2.6, 5.2)
					if phenom == "rainbow":
						c.facing = 1
				elif mode in ["clear", "fog"] and _rng.randf() < dt * (0.24 if arch == "elder" else 0.11):
					c.state = "pause"
					c.timer = _rng.randf_range(1.2, 2.5) if arch == "elder" else _rng.randf_range(0.8, 1.8)


func _step_pets(dt: float) -> void:
	var mode := weather_mode()
	var phase := time_phase()
	var phenom := active_phenomenon()
	for pet in pets:
		var allow := _pet_allowed_out(pet, mode, phase, phenom)
		var st := String(pet.state)
		var door := _facility_door(String(pet.facility))
		var base := Vector2(pet.base_pos)
		if not allow and st != "inside":
			st = "hurry_home"
			pet.state = st
		if st == "inside":
			pet.alpha = 0.0
			pet.pos = door
			if allow:
				pet.state = "exit_door"
				pet.alpha = 0.05
		elif st == "hurry_home":
			var pos := Vector2(pet.pos)
			pet.facing = 1 if door.x >= pos.x else -1
			pos.x = move_toward(pos.x, door.x, 52.0 * dt)
			pos.y = move_toward(pos.y, door.y, 26.0 * dt)
			pet.pos = pos
			if absf(door.x - pos.x) <= 4.0:
				pet.alpha = move_toward(float(pet.alpha), 0.0, dt * 3.6)
				if float(pet.alpha) <= 0.02:
					pet.alpha = 0.0
					pet.pos = door
					pet.state = "inside"
		elif st == "exit_door":
			var pos := Vector2(pet.pos)
			pet.facing = 1 if base.x >= pos.x else -1
			pos.x = move_toward(pos.x, base.x, 26.0 * dt)
			pos.y = move_toward(pos.y, base.y, 18.0 * dt)
			pet.pos = pos
			pet.alpha = move_toward(float(pet.alpha), 1.0, dt * 2.5)
			if pos.distance_to(base) <= 2.0 and float(pet.alpha) >= 0.98:
				pet.pos = base
				pet.alpha = 1.0
				pet.state = "nap" if String(pet.kind) == "cat" else "trot"
		else:
			pet.alpha = 1.0
			var kind := String(pet.kind)
			if kind == "cat":
				# Ginger cat naps gently, prowls under eaves, or playfully pounces at spring petals/fireflies!
				var chase_air := (season == 0 and mode == "clear") or phenom == "fireflies"
				var prowl := sin(elapsed * 0.48 + float(pet.phase))
				if chase_air and absf(sin(elapsed * 0.9 + float(pet.phase))) > 0.88:
					pet.pos = Vector2(base.x + prowl * 7.0, base.y - absf(sin(elapsed * 7.5)) * 2.5)
					pet.facing = 1 if prowl >= 0.0 else -1
					pet.state = "prowl"
				elif absf(prowl) > 0.72 and float(pet.get("hover_react", 0.0)) <= 0.0:
					var nx := base.x + prowl * 5.0
					pet.facing = 1 if nx >= float(Vector2(pet.pos).x) else -1
					pet.pos = Vector2(nx, base.y)
					pet.state = "prowl"
				else:
					pet.pos = Vector2(Vector2(pet.pos).x, base.y)
					pet.state = "nap"
			else:
				# Shiba Inu trots playfully around the children
				var sway := sin(elapsed * 1.15 + float(pet.phase)) * 14.0
				var target_x := base.x + sway
				pet.facing = 1 if cos(elapsed * 1.15 + float(pet.phase)) >= 0.0 else -1
				pet.pos = Vector2(target_x, base.y)
				pet.state = "trot"


func _step_watchman(dt: float) -> void:
	if watchman.is_empty():
		return
	var keys := _door_keys()
	if keys.size() < 2:
		return
	var mode := weather_mode()
	var phase := time_phase()
	var phenom := active_phenomenon()
	var allow := _watchman_allowed_out(mode, phase)
	var min_x := float(anchors[keys[0]].door.x)
	var max_x := float(anchors[keys[-1]].door.x)
	var st := String(watchman.state)
	if not allow and st != "inside":
		st = "hurry_home"
		watchman.state = st
	if st == "inside":
		watchman.alpha = 0.0
		if allow:
			watchman.state = "patrol"
			watchman.x = float(anchors[keys[0]].door.x)
			watchman.facing = 1
	elif st == "hurry_home":
		var near_k := _nearest_door_key(float(watchman.x))
		var target_x := float(anchors[near_k].door.x) if not near_k.is_empty() else min_x
		var dx := target_x - float(watchman.x)
		watchman.facing = 1 if dx >= 0.0 else -1
		watchman.x = move_toward(float(watchman.x), target_x, 48.0 * dt)
		if absf(target_x - float(watchman.x)) <= 4.0:
			watchman.alpha = move_toward(float(watchman.alpha), 0.0, dt * 3.0)
			if float(watchman.alpha) <= 0.02:
				watchman.alpha = 0.0
				watchman.state = "inside"
	elif st == "clap_pause":
		watchman.alpha = move_toward(float(watchman.alpha), 1.0, dt * 2.0)
		watchman.timer = float(watchman.timer) - dt
		watchman.clap_phase = float(watchman.clap_phase) + dt * (8.5 if phenom == "blood_moon" else 5.0)
		if float(watchman.timer) <= 0.0:
			watchman.state = "patrol"
	elif st in ["admire", "awe_blood_moon"]:
		watchman.alpha = move_toward(float(watchman.alpha), 1.0, dt * 2.0)
		watchman.timer = float(watchman.timer) - dt
		watchman.clap_phase = float(watchman.clap_phase) + dt * (7.0 if st == "awe_blood_moon" else 0.0)
		if float(watchman.timer) <= 0.0 or not (phenom in ["meteors", "blood_moon", "full_moon"]):
			watchman.state = "patrol"
	else:
		watchman.alpha = move_toward(float(watchman.alpha), 1.0, dt * 1.8)
		watchman.x = float(watchman.x) + float(watchman.facing) * float(watchman.speed) * dt
		if float(watchman.x) >= max_x:
			watchman.facing = -1
		elif float(watchman.x) <= min_x:
			watchman.facing = 1
		if phenom in ["meteors", "blood_moon"] and _rng.randf() < dt * 0.25:
			watchman.state = "awe_blood_moon" if phenom == "blood_moon" else "admire"
			watchman.timer = 2.4
			watchman.clap_phase = 0.0
		elif _rng.randf() < dt * (0.28 if phenom == "blood_moon" else 0.16):
			watchman.state = "clap_pause"
			watchman.timer = 1.4
			watchman.clap_phase = 0.0


func _is_resident_working(role_name: String) -> bool:
	for r in residents:
		if String(r.role) == role_name:
			return String(r.state) == "work" and float(r.alpha) > 0.8
	return false


func _step_particles(dt: float) -> void:
	var sched := Calendar.night_schedule(minute, 0.5)
	var hearth_on := float(sched.forge_hearth)
	var cold_boost := 1.0 + clampf((8.0 - temperature) / 14.0, 0.0, 1.0) * 0.95 + snow_depth * 0.5
	var w_mode := weather_mode()
	var phenom := active_phenomenon()

	if anchors.has("forge") and anchors.forge.has("chimney"):
		var rate := (0.65 + 3.0 * hearth_on) * cold_boost
		if _rng.randf() < dt * rate:
			var ch: Vector2 = anchors.forge.chimney
			particles.append({
				"kind": "smoke",
				"pos": ch + Vector2(_rng.randf_range(-2.0, 2.0), 0.0),
				"vel": Vector2(wind * 12.0 + _rng.randf_range(-2.0, 4.0), -_rng.randf_range(8.5, 14.5)),
				"life": 0.0, "max_life": _rng.randf_range(1.2, 2.2),
				"size": _rng.randf_range(2.0, 3.6 + cold_boost * 0.5),
			})
	if anchors.has("camp") and anchors.camp.has("chimney"):
		var hq_fire := 0.25 if String(sched.phase) == "late_night" else 1.0
		var hq_rate := (1.0 + (1.5 if season == 3 or temperature < 6.0 else 0.35)) * hq_fire
		if _rng.randf() < dt * hq_rate:
			var ch: Vector2 = anchors.camp.chimney
			particles.append({
				"kind": "hq_smoke",
				"pos": ch + Vector2(_rng.randf_range(-1.5, 1.5), 0.0),
				"vel": Vector2(wind * 10.0 + _rng.randf_range(-1.5, 2.5), -_rng.randf_range(7.0, 11.5)),
				"life": 0.0, "max_life": _rng.randf_range(1.3, 2.2),
				"size": _rng.randf_range(2.0, 3.2 + (0.8 if season == 3 else 0.0)),
			})
	if camp_level >= 12 and anchors.has("roster") and anchors.roster.has("steam"):
		if _rng.randf() < dt * 2.0 * cold_boost:
			var st_pt: Vector2 = anchors.roster.steam
			particles.append({
				"kind": "steam",
				"pos": st_pt + Vector2(_rng.randf_range(-3.0, 3.0), 0.0),
				"vel": Vector2(wind * 6.0 + _rng.randf_range(-1.5, 1.5), -_rng.randf_range(6.0, 10.0)),
				"life": 0.0, "max_life": _rng.randf_range(0.9, 1.6),
				"size": 2.5,
			})

	if _is_resident_working("blacksmith") and anchors.has("forge") and anchors.forge.has("anvil"):
		if floori(elapsed * 2.4) > floori((elapsed - dt) * 2.4):
			var anv: Vector2 = anchors.forge.anvil + Vector2(-4.0, -7.0)
			for _s in range(4):
				particles.append({
					"kind": "spark", "pos": anv,
					"vel": Vector2(_rng.randf_range(-22.0, 16.0), -_rng.randf_range(16.0, 30.0)),
					"life": 0.0, "max_life": _rng.randf_range(0.28, 0.48), "size": 1.5,
				})
	if _is_resident_working("fighter_a") and anchors.has("pvp") and anchors.pvp.has("stage_cx"):
		if floori(elapsed * 1.45) > floori((elapsed - dt) * 1.45):
			var clash := Vector2(float(anchors.pvp.stage_cx), float(anchors.pvp.stage_y) - 9.0)
			for _c in range(3):
				particles.append({
					"kind": "clash", "pos": clash,
					"vel": Vector2(_rng.randf_range(-16.0, 16.0), -_rng.randf_range(10.0, 20.0)),
					"life": 0.0, "max_life": 0.25, "size": 1.5,
				})

	if _is_resident_working("snow_shoveler") and anchors.has("camp"):
		if floori(elapsed * 1.3) > floori((elapsed - dt) * 1.3):
			var sp := Vector2(float(anchors.camp.door.x) + 27.0, float(anchors.camp.ground_y) - 3.0)
			for _n in range(3):
				particles.append({
					"kind": "snow_puff", "pos": sp,
					"vel": Vector2(_rng.randf_range(6.0, 18.0), -_rng.randf_range(10.0, 20.0)),
					"life": 0.0, "max_life": 0.36, "size": 1.5,
				})
	if _is_resident_working("snow_child") and anchors.has("camp"):
		if floori(elapsed * 0.9) > floori((elapsed - dt) * 0.9):
			var sc := Vector2(float(anchors.camp.door.x) - 21.0, float(anchors.camp.ground_y) - 5.0)
			particles.append({
				"kind": "snow_puff", "pos": sc,
				"vel": Vector2(_rng.randf_range(10.0, 20.0), -_rng.randf_range(14.0, 22.0)),
				"life": 0.0, "max_life": 0.42, "size": 2.0,
			})
	if season == 2 and _is_resident_working("leaf_sweeper") and anchors.has("camp"):
		if floori(elapsed * 1.5) > floori((elapsed - dt) * 1.5):
			var lp := Vector2(float(anchors.camp.door.x) + 19.0, float(anchors.camp.ground_y) - 2.0)
			for _l in range(3):
				particles.append({
					"kind": "autumn_leaf", "pos": lp,
					"vel": Vector2(_rng.randf_range(-16.0, -5.0) + wind * 8.0, -_rng.randf_range(8.0, 17.0)),
					"life": 0.0, "max_life": 0.45, "size": 1.5,
				})

	if wetness >= 0.22 and w_mode == "clear":
		if floori(elapsed * 2.2) > floori((elapsed - dt) * 2.2):
			for c in commuters:
				if String(c.archetype) == "child" and String(c.state) == "walk" and float(c.alpha) > 0.7:
					for _w in range(2):
						particles.append({
							"kind": "splash",
							"pos": Vector2(float(c.x), float(c.y) - 1.0),
							"vel": Vector2(_rng.randf_range(-12.0, 12.0), -_rng.randf_range(12.0, 20.0)),
							"life": 0.0, "max_life": 0.30, "size": 1.5,
						})
					break

	if (temperature <= 2.0 or weather_id == 14) and w_mode != "severe":
		if floori(elapsed * 0.9) > floori((elapsed - dt) * 0.9):
			for c in commuters:
				if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.6:
					var head_off := 7.0 if String(c.archetype) == "child" else 9.0
					particles.append({
						"kind": "breath_puff",
						"pos": Vector2(float(c.x) + float(c.get("facing", 1.0)) * 2.5, float(c.y) - head_off),
						"vel": Vector2(float(c.get("facing", 1.0)) * 4.0 + wind * 6.0, -7.0),
						"life": 0.0, "max_life": 0.72, "size": 1.6,
					})
					break

	if has_phenomenon("fireflies") and size.x > 40.0 and size.y > 40.0:
		if _rng.randf() < dt * 3.8:
			var gy := size.y - 26.0
			if anchors.has("camp"):
				gy = float(anchors.camp.ground_y)
			particles.append({
				"kind": "firefly",
				"pos": Vector2(_rng.randf_range(24.0, maxf(48.0, size.x - 24.0)), gy - _rng.randf_range(6.0, 34.0)),
				"vel": Vector2(_rng.randf_range(-8.0, 8.0) + wind * 5.0, _rng.randf_range(-4.0, 4.0)),
				"life": 0.0, "max_life": _rng.randf_range(1.6, 2.8), "size": 2.0,
				"phase": _rng.randf_range(0.0, TAU),
			})

	if not phenom.is_empty():
		var sparkle_freq := 1.8 if phenom == "rainbow" else 1.0
		if floori(elapsed * sparkle_freq) > floori((elapsed - dt) * sparkle_freq):
			var reactors: Array[Vector2] = []
			for r in residents:
				if String(r.state) in ["admire", "chase_fireflies", "awe_blood_moon"] and float(r.alpha) > 0.6:
					var h_off := 11.0 if String(r.archetype) == "child" else 15.0
					reactors.append(Vector2(r.pos) - Vector2(0.0, h_off))
			for c in commuters:
				if String(c.state) in ["admire", "chase_fireflies", "awe_blood_moon"] and float(c.alpha) > 0.6:
					var h_off := 11.0 if String(c.archetype) == "child" else 15.0
					reactors.append(Vector2(float(c.x), float(c.y) - h_off))
			if not reactors.is_empty():
				var chosen := reactors[_rng.randi() % reactors.size()]
				var w_col := GOLD
				if phenom == "rainbow":
					w_col = RAINBOW_SPARK_COLORS[_rng.randi() % RAINBOW_SPARK_COLORS.size()]
				elif phenom == "blood_moon":
					w_col = Color("e85d4a")
				elif phenom == "fireflies":
					w_col = Color("d9f482")
				elif phenom == "meteors":
					w_col = Color("cfe4ff")
				particles.append({
					"kind": "wonder_sparkle",
					"pos": chosen,
					"vel": Vector2(_rng.randf_range(-2.5, 2.5), -7.0),
					"life": 0.0, "max_life": 0.95, "size": 2.0, "col": w_col,
				})

	var alive: Array[Dictionary] = []
	for p in particles:
		p.life = float(p.life) + dt
		if float(p.life) < float(p.max_life):
			var k := String(p.kind)
			if k == "firefly":
				var ph := float(p.get("phase", 0.0)) + elapsed * 3.0
				p.pos = Vector2(p.pos) + (Vector2(p.vel) + Vector2(sin(ph) * 6.0, cos(ph * 1.3) * 5.0)) * dt
			else:
				p.pos = Vector2(p.pos) + Vector2(p.vel) * dt
				if k in ["spark", "snow_puff", "autumn_leaf", "splash"]:
					p.vel = Vector2(p.vel) + Vector2(0.0, 42.0 if k == "autumn_leaf" else 62.0) * dt
			alive.append(p)
	particles = alive


func _draw() -> void:
	CampVillagersRenderer.draw_all(self)
