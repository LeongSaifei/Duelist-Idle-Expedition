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

const Calendar = preload("res://scripts/views/camp_calendar.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

const INK := Color("1f1713")
const SKIN := Color("f2cfa8")
const SKIN_WARM := Color("ecc297")
const WHITE := Color("f2ecde")
const SILVER_HAIR := Color("dde1e6")
const INDIGO := Color("334c6b")
const INDIGO_HI := Color("50729c")
const VERMILION := Color("b53e2e")
const VERMILION_HI := Color("db5742")
const BROWN := Color("735238")
const BROWN_HI := Color("99704e")
const OLIVE := Color("546e48")
const OCHRE := Color("c79246")
const CHARCOAL := Color("383436")
const SLATE := Color("626a75")
const SAGE := Color("647a68")
const TAUPE := Color("8b7862")
const SAKURA := Color("d98fa0")
const WISTERIA := Color("8f7ba8")
const CELADON := Color("5b8f88")
const PERSIMMON := Color("d96b38")
const SKY_TUNIC := Color("598eb8")
const MARIGOLD := Color("e0a93b")
const MINT_TUNIC := Color("6ca676")
const PLUM := Color("7d4864")
const CORAL := Color("df7466")
const GOLD := Color("f4d47c")
const EMBER := Color("ff8c38")
const IRON := Color("9fb0bd")
const SNOW_WHITE := Color("eef4f6")
const STRAW := Color("c9a25e")
const STRAW_HI := Color("e0be7b")
const GINGER := Color("d9823b")
const GINGER_DARK := Color("a85922")
const SHIBA := Color("cf8d48")
const SHIBA_CREAM := Color("f5e5c8")

## Traditional rain/snow oil-paper umbrellas (油纸伞).
const UMBRELLA_PALETTES := [
	{"fill": Color("b53e2e"), "hi": Color("e0664e")}, # Vermilion oil-paper
	{"fill": Color("2f4c6e"), "hi": Color("5479a3")}, # Indigo oil-paper
	{"fill": Color("c79246"), "hi": Color("e8bd72")}, # Golden ochre oil-paper
	{"fill": Color("47664b"), "hi": Color("6b9170")}, # Pine green oil-paper
]

## Airy pastel summer sun parasols (夏日太阳伞 / 和纸遮阳伞).
const PARASOL_PALETTES := [
	{"fill": Color("e8a2b2"), "hi": Color("fff0f3"), "trim": Color("f6dce2")}, # Sakura pink
	{"fill": Color("82bfa9"), "hi": Color("dff5ec"), "trim": Color("c5eadb")}, # Mint celadon
	{"fill": Color("b39ad4"), "hi": Color("efe7fb"), "trim": Color("dfd0f5")}, # Wisteria lavender
	{"fill": Color("f0dca2"), "hi": Color("fff9e4"), "trim": Color("e8c87a")}, # Sunlit cream-gold
	{"fill": Color("82b8d9"), "hi": Color("dff1fc"), "trim": Color("c4e3f7")}, # Summer sky azure
]

const RAINBOW_SPARK_COLORS := [
	Color("f27c72"),
	Color("f5bd60"),
	Color("8bd685"),
	Color("72b8e8"),
	Color("b692e0"),
]

var motion_enabled := true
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
	match active_occasion():
		"christmas":
			if arch == "child" or seed_idx % 2 == 0:
				return "santa_hat"
		"halloween":
			if arch == "child":
				return "witch_hat" if seed_idx % 2 == 0 else "fox_mask"
			if seed_idx % 3 == 0:
				return "witch_hat"
		"summer_matsuri":
			if arch == "child" or seed_idx % 3 == 0:
				return "fox_mask"
			if arch == "man" and seed_idx % 2 == 1:
				return "headband_red"
		"hanami":
			if arch == "child" or (arch == "woman" and seed_idx % 2 == 0):
				return "sakura_wreath"
		"new_year", "new_years_eve":
			if arch == "child" and seed_idx % 2 == 0:
				return "headband_red"
	return base_hat


func _occasion_tool_override(base_tool: String, arch: String, is_night: bool, seed_idx: int, has_umbrella: bool, has_parasol: bool) -> String:
	var occ := active_occasion()
	if is_night:
		if occ == "halloween" and (arch == "child" or seed_idx % 2 == 0):
			return "pumpkin_bucket"
		if occ == "mid_autumn" and (arch in ["child", "elder"] or seed_idx % 2 == 0):
			return "rabbit_lantern"
		return base_tool
	if has_umbrella or has_parasol:
		return base_tool
	if base_tool in ["hammer", "shovel", "spear", "bokken", "bachi", "cart_wood", "cart_ore", "pole_water", "pole_baskets"]:
		return base_tool
	match occ:
		"christmas":
			if arch == "child" or seed_idx % 3 == 0:
				return "gift_box"
		"halloween":
			if arch == "child" or seed_idx % 3 == 0:
				return "pumpkin_bucket"
		"summer_matsuri", "new_year", "new_years_eve":
			if arch in ["woman", "elder"] or seed_idx % 3 == 0:
				return "gold_fan"
		"tanabata":
			if arch == "child" or seed_idx % 3 == 0:
				return "wish_strip"
		"mid_autumn":
			if arch == "child":
				return "rabbit_lantern"
		"caravan_market":
			if seed_idx % 2 == 0 and arch != "elder":
				return "merchant_pack"
		"bonfire_feast":
			if arch != "child" and seed_idx % 2 == 0:
				return "feast_cup"
		"":
			if term_decor == "kite" and arch == "child" and daylight.x < 0.48 and rain_rate < 0.10:
				return "kite_spool"
	return base_tool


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
	new_mist := -1.0
) -> void:
	var prev_minute := minute
	daylight = new_daylight
	wind = new_wind
	if new_phenomena.x >= 0.0:
		phenomena = new_phenomena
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
	if has_phenomenon("meteors"):
		return "meteors"
	if has_phenomenon("fireflies"):
		return "fireflies"
	if has_phenomenon("full_moon"):
		return "full_moon"
	return ""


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
	if text.strip_edges().is_empty():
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


func current_env_context() -> Dictionary:
	return {
		"weather_mode": weather_mode(),
		"phase": time_phase(),
		"phenomenon": active_phenomenon(),
		"summer_sun": is_summer_sun(),
	}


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
			_spawn_hover_sparkle(p - Vector2(0.0, 11.0 if String(r.archetype) == "child" else 14.0), String(r.archetype))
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
	queue_redraw()


func _camp_tier() -> int:
	if camp_level >= 30:
		return 4
	if camp_level >= 21:
		return 3
	if camp_level >= 12:
		return 2
	if camp_level >= 6:
		return 1
	return 0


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
	var specs: Array[Dictionary] = []
	var tier := _camp_tier()

	# 1. 居所 (Roster): Warm inn atmosphere from Lv.1 (5 residents at Tier 0 -> 9 at Tier 4)
	if anchors.has("roster"):
		var a: Dictionary = anchors.roster
		specs.append({
			"role": "innkeeper", "facility": "roster", "action": "sweep",
			"archetype": "woman", "garment": "kappogi", "style_seed": 1,
			"base_pos": Vector2(a.door.x + 11.0, a.ground_y), "facing": 1,
			"tunic": CELADON, "accent": WHITE, "hat": "bun", "phase": 0.4,
			"evening_active": true, "can_parasol": true, "parasol_style": 1, "admires_sky": true,
		})
		if a.has("well"):
			specs.append({
				"role": "well_worker", "facility": "roster", "action": "draw_water",
				"archetype": "man", "garment": "happi", "style_seed": 2,
				"base_pos": Vector2(a.well.x - 10.0, a.ground_y), "facing": 1,
				"tunic": OLIVE, "accent": WHITE, "hat": "kasa", "phase": 1.3,
				"evening_active": false, "admires_sky": false,
			})
		specs.append({
			"role": "chatter_a", "facility": "roster", "action": "chat_left",
			"archetype": "woman", "garment": "kosode", "style_seed": 3,
			"base_pos": Vector2(a.door.x - 20.0, a.ground_y - 0.5), "facing": 1,
			"tunic": SAKURA, "accent": WHITE, "hat": "hairpin", "phase": 1.7,
			"evening_active": false, "can_parasol": true, "parasol_style": 0, "admires_sky": true,
		})
		specs.append({
			"role": "chatter_b", "facility": "roster", "action": "chat_right",
			"archetype": "woman", "garment": "furisode", "style_seed": 4,
			"base_pos": Vector2(a.door.x - 11.0, a.ground_y - 0.5), "facing": -1,
			"tunic": WISTERIA, "accent": GOLD, "hat": "jade_pin", "phase": 1.7,
			"evening_active": false, "can_parasol": true, "parasol_style": 2, "admires_sky": true,
		})
		specs.append({
			"role": "play_child_a", "facility": "roster", "action": "play_hop",
			"archetype": "child", "garment": "festival_vest", "style_seed": 5,
			"base_pos": Vector2(a.door.x + 25.0, a.ground_y + 1.0), "facing": 1,
			"tunic": PERSIMMON, "accent": GOLD, "hat": "child_bob", "phase": 0.9,
			"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "pinwheel",
		})
		if tier >= 1:
			specs.append({
				"role": "play_child_b", "facility": "roster", "action": "play_chase",
				"archetype": "child", "garment": "jinbei", "style_seed": 6,
				"base_pos": Vector2(a.door.x + 34.0, a.ground_y + 1.5), "facing": -1,
				"tunic": SKY_TUNIC, "accent": WHITE, "hat": "twin_bun", "phase": 2.4,
				"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "net",
			})
		if tier >= 2:
			specs.append({
				"role": "herb_woman", "facility": "roster", "action": "inspect",
				"archetype": "woman", "garment": "shawl", "style_seed": 7,
				"base_pos": Vector2(a.door.x - 31.0, a.ground_y + 0.5), "facing": 1,
				"tunic": OCHRE, "accent": CORAL, "hat": "summer_hat", "phase": 1.1,
				"evening_active": true, "can_parasol": true, "parasol_style": 3, "admires_sky": true,
			})
		if tier >= 3:
			specs.append({
				"role": "market_woman", "facility": "roster", "action": "inspect",
				"archetype": "woman", "garment": "kosode", "style_seed": 8,
				"base_pos": Vector2(a.door.x - 40.0, a.ground_y + 0.8), "facing": 1,
				"tunic": PLUM, "accent": GOLD, "hat": "ribbon", "phase": 2.0,
				"evening_active": true, "can_parasol": true, "parasol_style": 4, "admires_sky": true,
			})
		if tier >= 4:
			specs.append({
				"role": "traveling_monk", "facility": "roster", "action": "elder_stroll",
				"archetype": "elder", "garment": "monk_robe", "style_seed": 9,
				"base_pos": Vector2(a.door.x + 43.0, a.ground_y + 0.8), "facing": -1,
				"tunic": TAUPE, "accent": OCHRE, "hat": "kasa", "phase": 0.7,
				"evening_active": false, "can_parasol": true, "parasol_style": 3, "admires_sky": true, "moon_viewer": true,
			})

	# 2. 兵装 (Forge): Blacksmith + Ore apprentice from Lv.1 (living smithy scenery!)
	if anchors.has("forge"):
		var a: Dictionary = anchors.forge
		specs.append({
			"role": "blacksmith", "facility": "forge", "action": "hammer",
			"archetype": "man", "garment": "apron", "style_seed": 10,
			"base_pos": Vector2(a.anvil.x, a.ground_y - 1.0), "facing": -1,
			"tunic": CHARCOAL, "accent": BROWN_HI, "hat": "headband", "phase": 0.2,
			"evening_active": false, "admires_sky": false,
		})
		if a.has("depot"):
			specs.append({
				"role": "forge_hand", "facility": "forge", "action": "haul_loop",
				"archetype": "man", "garment": "happi", "style_seed": 11,
				"start_pos": Vector2(a.door.x + 14.0, a.ground_y),
				"end_pos": Vector2(a.depot.x, a.ground_y),
				"base_pos": Vector2(a.door.x + 14.0, a.ground_y), "facing": 1,
				"tunic": BROWN, "accent": IRON, "hat": "headband", "cargo": "ore", "phase": 0.9,
				"evening_active": false, "admires_sky": false,
			})
		if tier >= 2:
			specs.append({
				"role": "bellows_boy", "facility": "forge", "action": "inspect",
				"archetype": "man", "garment": "apron", "style_seed": 12,
				"base_pos": Vector2(a.door.x - 16.0, a.ground_y + 0.5), "facing": 1,
				"tunic": SLATE, "accent": OCHRE, "hat": "headband", "phase": 1.6,
				"evening_active": false, "admires_sky": false,
			})

	# 3. 本阵 (Camp): Steward, Elder tea guest, Elder storyteller + listening child from Lv.1!
	if anchors.has("camp"):
		var a: Dictionary = anchors.camp
		specs.append({
			"role": "steward", "facility": "camp", "action": "inspect",
			"archetype": "man", "garment": "haori", "style_seed": 13,
			"base_pos": Vector2(a.door.x - 18.0, a.ground_y), "facing": 1,
			"tunic": INDIGO, "accent": GOLD, "hat": "chonmage", "phase": 1.1,
			"evening_active": true, "admires_sky": true,
		})
		if a.has("bench"):
			specs.append({
				"role": "tea_guest", "facility": "camp", "action": "sit_tea",
				"archetype": "elder", "garment": "hanten", "style_seed": 14,
				"base_pos": Vector2(a.bench.x, a.ground_y - 1.0), "facing": -1,
				"tunic": TAUPE, "accent": OCHRE, "hat": "elder_beard", "phase": 2.1,
				"evening_active": false, "admires_sky": true, "moon_viewer": true,
			})
		specs.append({
			"role": "storyteller_elder", "facility": "camp", "action": "story_tell",
			"archetype": "elder", "garment": "haori_elder", "style_seed": 15,
			"base_pos": Vector2(a.door.x + 8.0, a.ground_y + 1.0), "facing": 1,
			"tunic": SLATE, "accent": WHITE, "hat": "elder_beard", "phase": 2.6,
			"evening_active": false, "can_parasol": true, "parasol_style": 3, "admires_sky": true, "moon_viewer": true,
		})
		specs.append({
			"role": "story_child", "facility": "camp", "action": "story_listen",
			"archetype": "child", "garment": "festival_vest", "style_seed": 16,
			"base_pos": Vector2(a.door.x + 16.5, a.ground_y + 1.2), "facing": -1,
			"tunic": MARIGOLD, "accent": VERMILION, "hat": "twin_bun", "phase": 1.4,
			"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "dango",
		})
		if tier >= 1:
			specs.append({
				"role": "carpenter", "facility": "camp", "action": "hammer_wood",
				"archetype": "man", "garment": "apron", "style_seed": 17,
				"base_pos": Vector2(a.door.x + 28.0, a.ground_y), "facing": -1,
				"tunic": BROWN_HI, "accent": WHITE, "hat": "headband", "phase": 0.6,
				"evening_active": false, "admires_sky": false,
			})
			specs.append({
				"role": "tea_maiden", "facility": "camp", "action": "chat_left",
				"archetype": "woman", "garment": "kappogi", "style_seed": 18,
				"base_pos": Vector2(a.door.x - 7.0, a.ground_y + 0.5), "facing": 1,
				"tunic": SAKURA, "accent": GOLD, "hat": "hairpin", "phase": 1.5,
				"evening_active": false, "can_parasol": true, "parasol_style": 0, "admires_sky": true, "moon_viewer": true,
			})
		if tier >= 3:
			specs.append({
				"role": "guard_man", "facility": "camp", "action": "guard",
				"archetype": "man", "garment": "hakama", "style_seed": 19,
				"base_pos": Vector2(a.door.x - 31.0, a.ground_y), "facing": 1,
				"tunic": INDIGO_HI, "accent": VERMILION, "hat": "headband", "phase": 0.3,
				"evening_active": true, "admires_sky": false,
			})
		if tier >= 4:
			specs.append({
				"role": "banner_man", "facility": "camp", "action": "inspect",
				"archetype": "man", "garment": "ronin_cloak", "style_seed": 20,
				"base_pos": Vector2(a.door.x + 37.0, a.ground_y), "facing": -1,
				"tunic": VERMILION, "accent": GOLD, "hat": "chonmage", "phase": 1.8,
				"evening_active": true, "admires_sky": true,
			})
		# Seasonal chores & seasonal snow play
		specs.append({
			"role": "snow_shoveler", "facility": "camp", "action": "shovel_snow",
			"archetype": "man", "garment": "happi", "style_seed": 21,
			"base_pos": Vector2(a.door.x + 22.0, a.ground_y + 0.5), "facing": 1,
			"tunic": OLIVE, "accent": WHITE, "hat": "kasa", "phase": 0.5,
			"evening_active": false, "winter_only": true, "admires_sky": false,
		})
		specs.append({
			"role": "snow_child", "facility": "camp", "action": "snow_play",
			"archetype": "child", "garment": "winter_coat", "style_seed": 22,
			"base_pos": Vector2(a.door.x - 24.0, a.ground_y + 1.5), "facing": 1,
			"tunic": VERMILION_HI, "accent": GOLD, "hat": "twin_bun", "phase": 1.2,
			"evening_active": false, "winter_only": true, "admires_sky": true,
		})
		specs.append({
			"role": "leaf_sweeper", "facility": "camp", "action": "sweep",
			"archetype": "woman", "garment": "shawl", "style_seed": 23,
			"base_pos": Vector2(a.door.x + 22.0, a.ground_y + 0.5), "facing": -1,
			"tunic": OCHRE, "accent": BROWN_HI, "hat": "kasa", "phase": 1.4,
			"evening_active": false, "autumn_only": true, "admires_sky": true,
		})

	# 4. 功绩阁 (Achievements): Shrine keeper miko + Chronicler + Lantern maiden + Noble lady + Festival child
	if anchors.has("achievements"):
		var a: Dictionary = anchors.achievements
		specs.append({
			"role": "shrine_keeper", "facility": "achievements", "action": "sweep",
			"archetype": "woman", "garment": "miko", "style_seed": 24,
			"base_pos": Vector2(a.door.x - 15.0, a.ground_y), "facing": 1,
			"tunic": WHITE, "accent": VERMILION, "hat": "ribbon", "phase": 0.8,
			"evening_active": true, "can_parasol": true, "parasol_style": 0, "admires_sky": true, "moon_viewer": true,
		})
		if tier >= 2 and a.has("board"):
			specs.append({
				"role": "chronicler", "facility": "achievements", "action": "bow",
				"archetype": "elder", "garment": "monk_robe", "style_seed": 25,
				"base_pos": Vector2(a.board.x - 8.0, a.ground_y), "facing": 1,
				"tunic": SAGE, "accent": GOLD, "hat": "elder_bun", "phase": 1.9,
				"evening_active": false, "admires_sky": true, "moon_viewer": true,
			})
		if tier >= 3:
			specs.append({
				"role": "lantern_maiden", "facility": "achievements", "action": "stroll_grace",
				"archetype": "woman", "garment": "miko", "style_seed": 26,
				"base_pos": Vector2(a.door.x + 10.0, a.ground_y + 0.8), "facing": -1,
				"tunic": WHITE, "accent": VERMILION_HI, "hat": "hairpin", "phase": 1.2,
				"evening_active": true, "can_parasol": true, "parasol_style": 1, "admires_sky": true, "moon_viewer": true,
			})
		if tier >= 4:
			specs.append({
				"role": "noble_lady", "facility": "achievements", "action": "stroll_grace",
				"archetype": "woman", "garment": "furisode", "style_seed": 27,
				"base_pos": Vector2(a.door.x + 22.0, a.ground_y + 1.0), "facing": -1,
				"tunic": WISTERIA, "accent": GOLD, "hat": "jade_pin", "phase": 2.2,
				"evening_active": false, "can_parasol": true, "parasol_style": 2, "admires_sky": true, "moon_viewer": true,
			})
			specs.append({
				"role": "festival_child", "facility": "achievements", "action": "play_hop",
				"archetype": "child", "garment": "festival_vest", "style_seed": 28,
				"base_pos": Vector2(a.door.x - 27.0, a.ground_y + 1.5), "facing": 1,
				"tunic": MINT_TUNIC, "accent": WHITE, "hat": "child_bob", "phase": 0.4,
				"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "pinwheel",
			})

	# 5. 竞技场 (Pvp): Sparring fighters in hakama, War drummer, Cheering child & Elder spectator
	if anchors.has("pvp"):
		var a: Dictionary = anchors.pvp
		var stage_y: float = a.stage_y
		var stage_cx: float = a.stage_cx
		specs.append({
			"role": "fighter_a", "facility": "pvp", "action": "spar_left",
			"archetype": "man", "garment": "hakama", "style_seed": 29,
			"base_pos": Vector2(stage_cx - 11.0, stage_y), "facing": 1,
			"tunic": WHITE, "accent": VERMILION, "hat": "headband_red", "phase": 0.0,
			"evening_active": false, "admires_sky": false,
		})
		specs.append({
			"role": "fighter_b", "facility": "pvp", "action": "spar_right",
			"archetype": "man", "garment": "hakama", "style_seed": 30,
			"base_pos": Vector2(stage_cx + 11.0, stage_y), "facing": -1,
			"tunic": INDIGO_HI, "accent": CHARCOAL, "hat": "headband", "phase": 0.0,
			"evening_active": false, "admires_sky": false,
		})
		if tier >= 1 and a.has("drum"):
			specs.append({
				"role": "drummer", "facility": "pvp", "action": "drum",
				"archetype": "man", "garment": "happi", "style_seed": 31,
				"base_pos": Vector2(a.drum.x + 8.0, a.ground_y + 1.0), "facing": -1,
				"tunic": VERMILION, "accent": GOLD, "hat": "headband", "phase": 0.5,
				"evening_active": false, "admires_sky": false,
			})
		if tier >= 2:
			specs.append({
				"role": "arena_kid", "facility": "pvp", "action": "cheer_match",
				"archetype": "child", "garment": "jinbei", "style_seed": 32,
				"base_pos": Vector2(a.door.x - 24.0, a.ground_y + 1.2), "facing": 1,
				"tunic": PERSIMMON, "accent": WHITE, "hat": "child_bob", "phase": 1.3,
				"evening_active": false, "admires_sky": true, "firefly_chaser": true, "child_prop": "pinwheel",
			})
		if tier >= 3:
			specs.append({
				"role": "arena_elder", "facility": "pvp", "action": "elder_watch",
				"archetype": "elder", "garment": "haori_elder", "style_seed": 33,
				"base_pos": Vector2(a.door.x + 24.0, a.ground_y + 1.0), "facing": -1,
				"tunic": SLATE, "accent": OCHRE, "hat": "elder_beard", "phase": 2.0,
				"evening_active": false, "can_parasol": true, "parasol_style": 3, "admires_sky": true,
			})

	return specs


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
	# Balanced demographic & wardrobe roster; includes mother_child pair (idx 1) & shared_umbrella rain couple (idx 5).
	const PROFILES := [
		{"archetype": "man", "garment": "happi", "tunic": INDIGO, "accent": WHITE, "hat": "kasa", "role": "cart_wood", "cargo": "logs", "speed": 24.0, "pair": ""},
		{"archetype": "woman", "garment": "kosode", "tunic": SAKURA, "accent": WHITE, "hat": "hairpin", "role": "stroller", "cargo": "none", "speed": 20.5, "pair": "mother_child"},
		{"archetype": "elder", "garment": "haori_elder", "tunic": SLATE, "accent": GOLD, "hat": "elder_beard", "role": "elder_walk", "cargo": "none", "speed": 15.0, "pair": ""},
		{"archetype": "child", "garment": "festival_vest", "tunic": PERSIMMON, "accent": GOLD, "hat": "child_bob", "role": "child_run", "cargo": "none", "speed": 30.0, "pair": "", "prop": "pinwheel"},
		{"archetype": "man", "garment": "apron", "tunic": BROWN, "accent": GOLD, "hat": "headband", "role": "pole_water", "cargo": "none", "speed": 25.0, "pair": ""},
		{"archetype": "woman", "garment": "furisode", "tunic": CELADON, "accent": GOLD, "hat": "jade_pin", "role": "stroller", "cargo": "none", "speed": 21.5, "pair": "shared_umbrella"},
		{"archetype": "man", "garment": "haori", "tunic": OLIVE, "accent": WHITE, "hat": "chonmage", "role": "messenger", "cargo": "scroll", "speed": 28.0, "pair": ""},
		{"archetype": "child", "garment": "jinbei", "tunic": SKY_TUNIC, "accent": WHITE, "hat": "twin_bun", "role": "child_run", "cargo": "none", "speed": 31.0, "pair": "", "prop": "net"},
		{"archetype": "woman", "garment": "shawl", "tunic": WISTERIA, "accent": WHITE, "hat": "ribbon", "role": "stroller", "cargo": "none", "speed": 22.0, "pair": ""},
		{"archetype": "elder", "garment": "monk_robe", "tunic": SAGE, "accent": WHITE, "hat": "elder_bun", "role": "elder_walk", "cargo": "none", "speed": 14.5, "pair": ""},
		{"archetype": "man", "garment": "ronin_cloak", "tunic": CHARCOAL, "accent": IRON, "hat": "kasa", "role": "cart_ore", "cargo": "ore", "speed": 23.0, "pair": ""},
		{"archetype": "woman", "garment": "kappogi", "tunic": OCHRE, "accent": VERMILION, "hat": "summer_hat", "role": "pole_baskets", "cargo": "none", "speed": 23.5, "pair": ""},
		{"archetype": "child", "garment": "festival_vest", "tunic": MARIGOLD, "accent": VERMILION, "hat": "child_bob", "role": "child_run", "cargo": "none", "speed": 29.5, "pair": "", "prop": "dango"},
		{"archetype": "man", "garment": "hakama", "tunic": INDIGO_HI, "accent": GOLD, "hat": "chonmage", "role": "porter", "cargo": "crate", "speed": 25.5, "pair": ""},
		{"archetype": "elder", "garment": "hanten", "tunic": TAUPE, "accent": OCHRE, "hat": "elder_beard", "role": "elder_walk", "cargo": "none", "speed": 15.5, "pair": ""},
		{"archetype": "woman", "garment": "kosode", "tunic": CORAL, "accent": GOLD, "hat": "bun", "role": "stroller", "cargo": "none", "speed": 23.5, "pair": ""},
		{"archetype": "child", "garment": "jinbei", "tunic": MINT_TUNIC, "accent": WHITE, "hat": "twin_bun", "role": "child_run", "cargo": "none", "speed": 30.5, "pair": "", "prop": "pinwheel"},
		{"archetype": "man", "garment": "ronin_cloak", "tunic": SLATE, "accent": VERMILION, "hat": "kasa", "role": "messenger", "cargo": "scroll", "speed": 26.5, "pair": ""},
		{"archetype": "woman", "garment": "furisode", "tunic": PLUM, "accent": GOLD, "hat": "hairpin", "role": "stroller", "cargo": "none", "speed": 22.0, "pair": ""},
		{"archetype": "elder", "garment": "haori_elder", "tunic": BROWN, "accent": WHITE, "hat": "elder_bun", "role": "elder_walk", "cargo": "none", "speed": 14.8, "pair": ""},
	]
	return PROFILES[idx % PROFILES.size()]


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
		var cap := 2 if phase == "evening" else mini(4, 2 + _camp_tier() / 2)
		return bool(c.can_umbrella) and _umbrella_rank(idx) < cap
	if mode == "rain":
		if arch in ["elder", "child"]:
			return false
		if phase == "evening":
			return bool(c.can_umbrella) and _umbrella_rank(idx) < 2
		var max_umbrellas := clampi(4 + _camp_tier() / 2, 4, 6)
		return bool(c.can_umbrella) and _umbrella_rank(idx) < max_umbrellas
	if mode == "light_snow":
		if arch == "elder":
			return false
		if arch == "child":
			return bool(c.get("snow_player", false)) and phase == "day" and not _is_gusty() and not _is_freezing()
		if phase == "evening":
			return bool(c.can_umbrella) and _umbrella_rank(idx) < 2
		var max_snow_walkers := clampi(4 + _camp_tier() / 2, 4, 6)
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
	for r in residents:
		var allow := _resident_allowed_out(r, mode, phase, phenom)
		r.uses_parasol = allow and _resident_wants_parasol(r)
		var st := String(r.state)
		var door := _facility_door(String(r.facility))
		var arch := String(r.get("archetype", "man"))
		var arch_mult := 0.72 if arch == "elder" else (1.18 if arch == "child" else 1.0)
		if not allow and st != "inside":
			st = "hurry_home"
			r.state = st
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
		else:
			r.alpha = 1.0
			r.pos = Vector2(r.base_pos)
			r.state = _target_resident_phenomenon_state(r, phenom)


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
				# Ginger cat naps gently & occasionally prowls a few pixels under the inn eaves
				var prowl := sin(elapsed * 0.42 + float(pet.phase))
				if absf(prowl) > 0.72 and float(pet.get("hover_react", 0.0)) <= 0.0:
					var nx := base.x + prowl * 5.0
					pet.facing = 1 if nx >= float(Vector2(pet.pos).x) else -1
					pet.pos = Vector2(nx, base.y)
					pet.state = "prowl"
				else:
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


func _lamp_warmth_at(foot: Vector2) -> float:
	if daylight.x < 0.28 or lamp_positions.is_empty():
		return 0.0
	var best := 0.0
	for lp in lamp_positions:
		var dx := absf(foot.x - lp.x)
		if dx < 64.0:
			best = maxf(best, exp(-(dx * dx) / (34.0 * 34.0)))
	return best * smoothstep(0.28, 0.78, daylight.x)


func _env_tint(col: Color, alpha := 1.0, lamp_warmth := 0.0) -> Color:
	var night := clampf(daylight.x, 0.0, 1.0)
	var twi := clampf(daylight.y, 0.0, 1.0)
	var tinted := col.lerp(col * Color(0.52, 0.60, 0.82), night * 0.80)
	tinted = tinted.lerp(tinted * Color(1.06, 0.90, 0.78), twi * 0.35)
	if lamp_warmth > 0.01:
		var warmed := Color(
			minf(1.0, tinted.r + 0.34 * lamp_warmth),
			minf(1.0, tinted.g + 0.22 * lamp_warmth),
			minf(1.0, tinted.b + 0.07 * lamp_warmth)
		)
		tinted = tinted.lerp(warmed, 0.85)
	return Color(tinted.r, tinted.g, tinted.b, col.a * alpha)


func _draw() -> void:
	if anchors.is_empty():
		return
	var phase := time_phase()
	var mode := weather_mode()
	var phenom := active_phenomenon()
	var is_evening_or_night := phase in ["evening", "curfew", "late_night"] or daylight.x >= 0.45

	# 1. Ambient smoke & steam behind rooflines
	for p in particles:
		var kind := String(p.kind)
		if kind != "smoke" and kind != "hq_smoke" and kind != "steam":
			continue
		var frac := float(p.life) / float(p.max_life)
		var base_a := 0.44 if kind == "smoke" else (0.36 if kind == "hq_smoke" else 0.42)
		var a := (1.0 - frac) * base_a
		var r := float(p.size) + frac * 2.5
		var base_c := Color("4f4b4a") if kind == "smoke" else (Color("dedcd6") if kind == "hq_smoke" else Color("f2f6f5"))
		var c := _env_tint(base_c, a)
		draw_rect(Rect2(roundf(Vector2(p.pos).x - r * 0.5), roundf(Vector2(p.pos).y - r * 0.5), roundf(r), roundf(r)), c)

	# 1b. Winter mini snowman beside HQ when deep snow accumulates
	if season == 3 and snow_depth > 0.24 and anchors.has("camp"):
		_draw_mini_snowman(Vector2(roundf(float(anchors.camp.door.x) - 15.0), roundf(float(anchors.camp.ground_y) + 1.0)))

	# 2. Resident villagers
	for res in residents:
		var alpha := float(res.get("alpha", 1.0))
		if String(res.get("state", "inside")) == "inside" or alpha <= 0.02:
			continue
		_draw_resident(res, is_evening_or_night, mode, phenom)

	# 3. Village pets (ginger cat & Shiba Inu)
	for pet in pets:
		if String(pet.get("state", "inside")) != "inside" and float(pet.get("alpha", 0.0)) > 0.02:
			_draw_pet(pet, phenom)

	# 4. Commuting villagers (Y-sorted) + night watchman
	var walkers: Array[Dictionary] = []
	for c in commuters:
		if String(c.get("state", "inside")) != "inside" and float(c.get("alpha", 0.0)) > 0.02:
			walkers.append(c)
	walkers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.y) < float(b.y))
	for c in walkers:
		_draw_commuter(c, is_evening_or_night, mode, phase, phenom)

	if not watchman.is_empty() and String(watchman.get("state", "inside")) != "inside" and float(watchman.get("alpha", 0.0)) > 0.02:
		_draw_watchman(mode)

	# 5. Foreground effects: sparks, clashes, snow puffs, leaves, puddle splashes, breath, fireflies & sparkles
	for p in particles:
		var kind := String(p.kind)
		if kind == "smoke" or kind == "hq_smoke" or kind == "steam":
			continue
		var frac := float(p.life) / float(p.max_life)
		var pos := Vector2(p.pos)
		if kind == "firefly":
			var pulse := 0.45 + 0.55 * sin(elapsed * 6.0 + float(p.get("phase", 0.0)))
			var fa := sin(PI * frac) * pulse
			draw_circle(pos, 3.5, Color(0.84, 0.96, 0.45, fa * 0.22))
			draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 1.5, 1.5), Color(0.95, 1.0, 0.65, fa * 0.92))
			continue
		if kind == "breath_puff":
			draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 2.0, 2.0), Color(0.92, 0.95, 0.98, (1.0 - frac) * 0.52))
			continue
		if kind == "splash":
			draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 1.5, 1.5), Color(0.74, 0.88, 0.95, (1.0 - frac) * 0.78))
			continue
		if kind == "wonder_sparkle":
			var wc: Color = p.get("col", GOLD)
			wc.a = sin(PI * frac) * 0.90
			draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 2.0, 2.0), wc)
			draw_rect(Rect2(roundf(pos.x) - 1.0, roundf(pos.y) + 1.0, 4.0, 1.0), Color(wc.r, wc.g, wc.b, wc.a * 0.45))
			continue
		var c := GOLD.lerp(EMBER, frac) if kind == "spark" else (SNOW_WHITE if kind == "snow_puff" else (Color("d96b27").lerp(OCHRE, frac) if kind == "autumn_leaf" else WHITE))
		c.a = 1.0 - frac
		draw_rect(Rect2(roundf(pos.x), roundf(pos.y), 2.0, 2.0), c)

	# 6. Restrained borderless washi speech bubbles above interacted NPCs
	var font := ThemeDB.fallback_font
	for b in speech_bubbles:
		var life := float(b.get("life", 0.0))
		var max_life := maxf(0.1, float(b.get("max_life", 3.2)))
		var fade := minf(1.0, life * 6.0) * clampf((max_life - life) * 2.4, 0.0, 1.0)
		if fade <= 0.02 or font == null:
			continue
		var txt := String(b.get("text", ""))
		var anchor := _npc_anchor_pos(String(b.get("npc_id", "")))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var bw := tw + 12.0
		var bh := 16.0
		var bx := clampf(roundf(anchor.x - bw * 0.5), 6.0, maxf(6.0, size.x - bw - 6.0))
		var by := clampf(roundf(anchor.y - bh - 4.0), 4.0, maxf(4.0, size.y - bh - 4.0))
		draw_rect(Rect2(bx + 1.0, by + 2.0, bw, bh), Color(0.10, 0.07, 0.04, 0.20 * fade))
		draw_rect(Rect2(bx, by, bw, bh), Color(0.96, 0.93, 0.85, 0.94 * fade))
		draw_rect(Rect2(bx, by, 2.0, bh), Color(0.71, 0.24, 0.18, 0.92 * fade) if bool(b.get("heart", false)) else Color(0.78, 0.62, 0.34, 0.85 * fade))
		draw_string(font, Vector2(bx + 6.0, by + 11.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.20, 0.16, 0.12, fade))


func _draw_mini_snowman(foot: Vector2) -> void:
	var warmth := _lamp_warmth_at(foot)
	var ink := Color(INK.r, INK.g, INK.b, 0.92)
	var body := _env_tint(SNOW_WHITE, 1.0, warmth)
	draw_rect(Rect2(foot.x - 3.0, foot.y - 1.0, 6.0, 1.5), Color(0.10, 0.12, 0.16, 0.28))
	draw_rect(Rect2(foot.x - 3.0, foot.y - 5.0, 6.0, 4.0), ink)
	draw_rect(Rect2(foot.x - 2.0, foot.y - 4.0, 4.0, 3.0), body)
	draw_rect(Rect2(foot.x - 2.0, foot.y - 8.0, 4.0, 3.0), ink)
	draw_rect(Rect2(foot.x - 1.0, foot.y - 7.0, 2.0, 2.0), body)
	draw_rect(Rect2(foot.x - 2.0, foot.y - 5.0, 4.0, 1.0), _env_tint(VERMILION, 1.0, warmth))
	draw_rect(Rect2(foot.x + 1.0, foot.y - 7.0, 1.0, 1.0), _env_tint(EMBER, 1.0, warmth))


func _draw_pet(pet: Dictionary, phenom: String) -> void:
	var alpha := float(pet.get("alpha", 1.0))
	var pos := Vector2(pet.get("pos", pet.base_pos))
	var kind := String(pet.get("kind", "cat"))
	var dir := 1.0 if int(pet.get("facing", 1)) >= 0 else -1.0
	var react := float(pet.get("hover_react", 0.0))
	var warmth := _lamp_warmth_at(pos)
	var ink := Color(INK.r, INK.g, INK.b, alpha)
	var foot := Vector2(roundf(pos.x), roundf(pos.y))

	if kind == "cat":
		# Lounging ginger tabby cat (橘猫) near inn eaves
		var stretch := react > 0.01
		var prowling := String(pet.state) == "prowl"
		draw_rect(Rect2(foot.x - 3.0, foot.y - 1.0, 6.0, 1.5), Color(0.10, 0.08, 0.05, 0.28 * alpha))
		var fur := _env_tint(GINGER, alpha, warmth)
		var stripe := _env_tint(GINGER_DARK, alpha, warmth)
		var cream := _env_tint(SHIBA_CREAM, alpha, warmth)
		var body_h := 3.5 if stretch else 3.0
		var body_y := foot.y - (4.5 if (stretch or prowling) else 3.5)
		# Tiny paws when prowling/stretching
		if prowling or stretch:
			draw_rect(Rect2(foot.x - 2.5, foot.y - 1.5, 1.0, 1.5), ink)
			draw_rect(Rect2(foot.x + 1.5, foot.y - 1.5, 1.0, 1.5), ink)
		# Plump body + tabby stripes
		draw_rect(Rect2(foot.x - 3.0, body_y, 6.0, body_h), ink)
		draw_rect(Rect2(foot.x - 2.0, body_y + 0.5, 4.0, body_h - 1.0), fur)
		draw_rect(Rect2(foot.x - 1.0, body_y + 0.5, 1.0, 1.5), stripe)
		draw_rect(Rect2(foot.x + 0.5, body_y + 0.5, 1.0, 1.5), stripe)
		# Head + perked triangular ears
		var hx := foot.x + dir * 2.2
		var hy := body_y - (1.8 if stretch else 1.0)
		draw_rect(Rect2(hx - 1.5, hy, 3.0, 2.8), ink)
		draw_rect(Rect2(hx - 1.0, hy + 0.5, 2.0, 1.8), fur)
		draw_rect(Rect2(hx - 1.5, hy - 1.0, 1.0, 1.0), fur)
		draw_rect(Rect2(hx + 0.5, hy - 1.0, 1.0, 1.0), fur)
		draw_rect(Rect2(hx + dir * 0.5, hy + 1.5, 1.0, 0.8), cream)
		# Gently flicking upright tail
		var flick := sin(elapsed * (7.5 if stretch else 2.2) + float(pet.phase))
		var tx := foot.x - dir * 3.2
		draw_rect(Rect2(tx, body_y - 1.5 + flick * 0.6, 1.2, 2.8), fur)
		draw_rect(Rect2(tx, body_y - 2.0 + flick * 0.6, 1.2, 1.0), cream)
	else:
		# Playful Shiba Inu (柴犬) trotting near children
		var excited := react > 0.01 or phenom == "rainbow"
		var hop := -absf(sin(elapsed * (12.0 if excited else 7.5) + float(pet.phase))) * (2.2 if excited else 1.1)
		var py := foot.y + hop
		draw_rect(Rect2(foot.x - 3.5, foot.y - 1.0, 7.0, 1.5), Color(0.10, 0.08, 0.05, 0.30 * alpha))
		var coat := _env_tint(SHIBA, alpha, warmth)
		var belly := _env_tint(SHIBA_CREAM, alpha, warmth)
		var collar := _env_tint(VERMILION_HI, alpha, warmth)
		var leg_sw := sin(elapsed * 12.0 + float(pet.phase))
		draw_rect(Rect2(foot.x - 2.5 + (0.6 if leg_sw > 0.0 else -0.6), py - 2.0, 1.2, 2.0), ink)
		draw_rect(Rect2(foot.x + 1.5 + (-0.6 if leg_sw > 0.0 else 0.6), py - 2.0, 1.2, 2.0), ink)
		# Body + cream underbelly + red neckerchief collar
		draw_rect(Rect2(foot.x - 3.5, py - 5.0, 7.0, 3.5), ink)
		draw_rect(Rect2(foot.x - 2.5, py - 4.5, 5.0, 2.2), coat)
		draw_rect(Rect2(foot.x - 2.0, py - 3.0, 4.0, 1.0), belly)
		draw_rect(Rect2(foot.x + dir * 1.5, py - 4.5, 1.2, 2.5), collar)
		# Perky Shiba head + cream cheeks + dark nose
		var hx := foot.x + dir * 3.0
		var hy := py - 7.0
		draw_rect(Rect2(hx - 1.5, hy, 3.5, 3.0), ink)
		draw_rect(Rect2(hx - 1.0, hy + 0.5, 2.5, 2.0), coat)
		draw_rect(Rect2(hx - 0.5, hy + 1.5, 2.0, 1.0), belly)
		draw_rect(Rect2(hx - 1.2, hy - 1.2, 1.0, 1.2), coat)
		draw_rect(Rect2(hx + 0.8, hy - 1.2, 1.0, 1.2), coat)
		draw_rect(Rect2(hx + dir * 1.2, hy + 1.2, 1.0, 1.0), ink)
		# Curled fluffy tail wagging joyfully!
		var wag := sin(elapsed * (16.0 if excited else 6.0) + float(pet.phase)) * 0.9
		var tx := foot.x - dir * 3.8
		draw_rect(Rect2(tx + wag * 0.4, py - 6.8, 2.0, 2.2), coat)
		draw_rect(Rect2(tx + wag * 0.4, py - 6.5, 1.2, 1.0), belly)


func _draw_resident(res: Dictionary, is_night: bool, mode: String, phenom: String) -> void:
	var st := String(res.get("state", "work"))
	var alpha := float(res.get("alpha", 1.0))
	var pos := Vector2(res.get("pos", res.base_pos))
	var facing := int(res.facing)
	var phase := float(res.phase)
	var arch := String(res.get("archetype", "man"))
	var hover_r := float(res.get("hover_react", 0.0))
	var stride := 0.0
	var arm_swing := 0.0
	var tool := ""
	var hunched := false
	var pose := "normal"
	var has_parasol := bool(res.get("uses_parasol", false)) and st != "hurry_home" and not is_night

	if st == "hurry_home":
		stride = sin(elapsed * 17.0 + phase)
		hunched = true
		tool = "lantern" if is_night else "none"
	elif st == "exit_to_work":
		stride = sin(elapsed * 10.0 + phase)
		tool = "lantern" if is_night else "none"
	elif st == "admire":
		facing = 1 if phenom == "rainbow" else facing
		if arch == "child":
			pose = "cheer_sky"
			pos.y -= absf(sin(elapsed * 7.5 + phase)) * 2.5
			arm_swing = sin(elapsed * 9.0 + phase)
		else:
			pose = "point_sky"
			arm_swing = 1.0
		tool = "lantern" if is_night else ("cane" if arch == "elder" else "none")
	elif st == "chase_fireflies":
		pos.x += sin(elapsed * 2.4 + phase) * 9.0
		pos.y -= absf(sin(elapsed * 8.0 + phase)) * 1.5
		facing = 1 if cos(elapsed * 2.4 + phase) >= 0.0 else -1
		stride = sin(elapsed * 13.0 + phase)
		pose = "cheer_sky"
		tool = "net" if is_summer_sun() else "none"
	elif st == "awe_blood_moon":
		pose = "point_sky"
		tool = "lantern" if is_night else "none"
	else:
		var action := String(res.action)
		match action:
			"hammer":
				arm_swing = sin(elapsed * 2.4 * TAU)
				tool = "hammer"
			"hammer_wood":
				arm_swing = sin(elapsed * 1.9 * TAU + phase)
				tool = "hammer"
			"sweep":
				if is_night:
					arm_swing = sin(elapsed * 2.4 + phase) * 0.5
					tool = "lantern"
				else:
					pos.x += sin(elapsed * 1.2 + phase) * 5.0
					stride = sin(elapsed * 5.0 + phase) * 0.5
					arm_swing = sin(elapsed * 4.5 + phase)
					tool = "broom"
			"draw_water":
				arm_swing = sin(elapsed * 2.2 + phase)
				tool = "bucket"
			"haul_loop":
				var t := 0.5 - 0.5 * cos(elapsed * 0.85 + phase)
				var p0: Vector2 = res.start_pos
				var p1: Vector2 = res.end_pos
				pos = p0.lerp(p1, t)
				facing = 1 if sin(elapsed * 0.85 + phase) >= 0.0 else -1
				stride = sin(elapsed * 10.0 + phase)
				tool = "ore"
			"inspect":
				pos.x += sin(elapsed * 0.7 + phase) * 6.0
				stride = sin(elapsed * 4.0 + phase) * 0.4
				tool = "lantern" if is_night else ("fan" if temperature >= 28.0 and not has_parasol else "scroll")
			"guard":
				tool = "lantern" if is_night else "spear"
			"sit_tea":
				pos.y -= 2.0
				arm_swing = sin(elapsed * 1.6 + phase) * 0.4
				tool = "fan" if temperature >= 27.0 else "cup"
			"story_tell":
				arm_swing = sin(elapsed * 2.6 + phase)
				tool = "fan" if not has_parasol else "cane"
			"story_listen":
				pos.y -= absf(sin(elapsed * 3.8 + phase)) * 1.0
				tool = String(res.get("child_prop", "dango")) if (is_summer_sun() or season == 0) else "none"
			"bow":
				arm_swing = maxf(0.0, sin(elapsed * 1.1 + phase))
				tool = "cane" if arch == "elder" else "ema"
			"chat_left", "chat_right":
				var offset_p := 2.2 if action == "chat_right" else 0.0
				arm_swing = sin(elapsed * 3.1 + phase + offset_p)
				tool = "fan" if (temperature >= 27.0 and not has_parasol) else "none"
			"stroll_grace":
				pos.x += sin(elapsed * 0.65 + phase) * 7.0
				stride = sin(elapsed * 4.2 + phase) * 0.45
				facing = 1 if cos(elapsed * 0.65 + phase) >= 0.0 else -1
				tool = "lantern" if is_night else ("fan" if (temperature >= 26.0 and not has_parasol) else "none")
			"elder_stroll":
				pos.x += sin(elapsed * 0.5 + phase) * 5.0
				stride = sin(elapsed * 3.2 + phase) * 0.35
				facing = 1 if cos(elapsed * 0.5 + phase) >= 0.0 else -1
				tool = "cane"
			"elder_watch":
				arm_swing = sin(elapsed * 1.8 + phase) * 0.3
				tool = "cane"
			"play_hop", "play_chase":
				var amp := 8.0 if action == "play_chase" else 5.5
				var spd := 2.0 if action == "play_chase" else 1.5
				pos.x += sin(elapsed * spd + phase) * amp
				pos.y -= absf(sin(elapsed * 6.8 + phase)) * 1.8
				facing = 1 if cos(elapsed * spd + phase) >= 0.0 else -1
				stride = sin(elapsed * 12.0 + phase)
				tool = String(res.get("child_prop", "pinwheel")) if is_summer_sun() else "none"
			"cheer_match":
				pos.y -= absf(sin(elapsed * 5.6 + phase)) * 1.5
				pose = "cheer_sky" if sin(elapsed * 2.2 + phase) > 0.3 else "normal"
				tool = String(res.get("child_prop", "pinwheel")) if is_summer_sun() else "none"
			"snow_play":
				pos.x += sin(elapsed * 1.8 + phase) * 4.0
				pos.y -= absf(sin(elapsed * 6.0 + phase)) * 1.5
				arm_swing = sin(elapsed * 4.5 + phase)
				tool = "snowball"
			"shovel_snow":
				arm_swing = sin(elapsed * 1.3 * TAU + phase)
				tool = "shovel"
			"spar_left":
				var lunge := maxf(0.0, sin(elapsed * 1.45 * TAU))
				pos.x += lunge * 4.0
				pos.y -= absf(sin(elapsed * 2.9 * TAU)) * 1.5
				arm_swing = sin(elapsed * 1.45 * TAU)
				tool = "bokken"
			"spar_right":
				var lunge := maxf(0.0, sin(elapsed * 1.45 * TAU + PI))
				pos.x -= lunge * 4.0
				pos.y -= absf(sin(elapsed * 2.9 * TAU + 1.0)) * 1.5
				arm_swing = sin(elapsed * 1.45 * TAU + PI)
				tool = "bokken"
			"drum":
				arm_swing = sin(elapsed * 3.2 * TAU + phase)
				tool = "bachi"

	# Subtle hover micro-response when cursor passes nearby
	if hover_r > 0.01 and pose == "normal" and st != "hurry_home":
		if arch == "child":
			pose = "wave_hi"
			pos.y -= absf(sin(elapsed * 10.0 + phase)) * 1.8
		else:
			pose = "nod_hi"

	var garment := _effective_garment(String(res.get("garment", "happi")), arch, mode, false, int(res.get("style_seed", 0)))
	var hat := String(res.hat)
	if hat == "summer_hat" and not is_summer_sun():
		hat = "bun"
	var res_seed := int(absf(phase * 10.0))
	hat = _occasion_hat_override(hat, arch, res_seed)
	if st != "hurry_home":
		tool = _occasion_tool_override(tool, arch, is_night, res_seed, false, has_parasol)
	var foot := Vector2(roundf(pos.x), roundf(pos.y))
	_draw_villager(
		foot, facing, arch, _seasonal_tunic(Color(res.tunic), arch), Color(res.accent), hat, garment,
		stride, tool, arm_swing, alpha,
		false, 0, has_parasol, int(res.get("parasol_style", 0)), hunched, pose
	)


func _draw_commuter(c: Dictionary, is_night: bool, mode: String, phase: String, phenom: String) -> void:
	var alpha := float(c.alpha)
	var st := String(c.state)
	var arch := String(c.get("archetype", "man"))
	var hurrying := st == "hurry_home"
	var walking := st in ["walk", "exit_door", "enter_door", "hurry_home", "chase_fireflies"]
	var stride_freq := 16.5 if hurrying else (13.5 if arch == "child" else (7.5 if arch == "elder" else 10.5))
	var stride := sin(elapsed * stride_freq + float(c.phase)) if walking else 0.0
	var hop := 0.0
	var hover_r := float(c.get("hover_react", 0.0))
	if arch == "child" and (walking or st == "admire" or hover_r > 0.01):
		hop = -absf(sin(elapsed * (9.5 if (st == "admire" or hover_r > 0.01) else 11.0) + float(c.phase))) * (2.0 if st == "admire" else 1.4)
	var foot := Vector2(roundf(float(c.x)), roundf(float(c.y) + hop))
	var facing := int(c.facing)
	var dir := 1.0 if facing >= 0 else -1.0
	var has_umbrella := bool(c.get("uses_umbrella", false)) and not hurrying
	var has_parasol := bool(c.get("uses_parasol", false)) and not hurrying and not has_umbrella and not is_night
	var role := String(c.get("commuter_role", "porter"))
	var hat := String(c.hat)
	if mode == "light_snow" and not has_umbrella and arch != "child":
		hat = "kasa"
	elif hat == "summer_hat" and not is_summer_sun():
		hat = "bun"

	var pose := "normal"
	if st == "admire":
		pose = "cheer_sky" if arch == "child" else "point_sky"
		if phenom == "rainbow":
			facing = 1
			dir = 1.0
	elif st == "chase_fireflies":
		pose = "cheer_sky"
	elif st == "awe_blood_moon":
		pose = "point_sky"
	elif hover_r > 0.01 and not hurrying:
		pose = "wave_hi" if arch == "child" else "nod_hi"

	var tool := String(c.cargo)
	var arm_swing := 0.0
	if hurrying:
		tool = "lantern" if is_night else ("cane" if arch == "elder" else "none")
	elif is_night:
		tool = "lantern"
	elif mode == "fog" and (weather_id == 13 or phase == "dawn" or phase == "dusk" or daylight.x >= 0.25):
		tool = "lantern"
	elif phase == "dusk" and bool(c.get("dusk_lighter", false)) and not has_umbrella:
		tool = "light_pole"
	elif st == "pause" and temperature >= 28.0 and not has_parasol and arch != "child":
		tool = "fan"
		arm_swing = sin(elapsed * 7.0 + float(c.phase))
	elif arch == "elder":
		tool = "cane"
	elif arch == "child":
		if mode == "light_snow":
			tool = "snowball"
		elif is_summer_sun():
			tool = String(c.get("child_prop", "pinwheel"))
		else:
			tool = "none"
	elif not has_umbrella and not has_parasol:
		if role == "cart_wood" or role == "cart_ore":
			tool = role
		elif role == "pole_water" or role == "pole_baskets":
			tool = role

	var c_seed := int(c.get("idx", 0)) + 7
	hat = _occasion_hat_override(hat, arch, c_seed)
	if not hurrying:
		tool = _occasion_tool_override(tool, arch, is_night, c_seed, has_umbrella, has_parasol)

	var garment := _effective_garment(String(c.get("garment", "happi")), arch, mode, has_umbrella, int(c.get("idx", 0)))
	var pair_on := _commuter_pair_active(c, mode, phase)
	var pair_kind := String(c.get("pair_kind", "")) if pair_on else ""

	# Companion Scene A: Mother & Child hand-in-hand (drawn smoothly together!)
	if pair_kind == "mother_child":
		var child_hop := -absf(sin(elapsed * 10.5 + float(c.phase) + 1.0)) * (1.8 if st == "admire" else 1.1)
		var child_foot := Vector2(roundf(foot.x - dir * 5.0), roundf(foot.y + 0.5 + child_hop))
		var child_garment := _effective_garment("festival_vest", "child", mode, false, 77)
		var child_tool := "pinwheel" if is_summer_sun() else "dango"
		var child_pose := "cheer_sky" if st == "admire" else ("wave_hi" if hover_r > 0.01 else "normal")
		# Draw little child first, then linked hand pixel, then mother + shared parasol shading both!
		_draw_villager(
			child_foot, facing, "child", _seasonal_tunic(SKY_TUNIC, "child"), GOLD, "twin_bun", child_garment,
			stride * 1.1, child_tool, 0.0, alpha,
			false, 0, false, 0, false, child_pose
		)
		draw_rect(Rect2(roundf((foot.x + child_foot.x) * 0.5) - 0.5, foot.y - 4.5, 2.0, 1.0), _env_tint(SKIN, alpha, _lamp_warmth_at(foot)))
		_draw_villager(
			foot, facing, arch, _seasonal_tunic(Color(c.tunic), arch), Color(c.accent), hat, garment,
			stride, tool, arm_swing, alpha,
			false, 0, has_parasol, int(c.get("parasol_style", 0)),
			hurrying or (absf(wind) >= 0.45 and wind * dir < 0.0), pose, true
		)
		return

	# Companion Scene B: Couple sharing a wide vermilion oil-paper umbrella in light rain!
	if pair_kind == "shared_umbrella":
		var partner_foot := Vector2(roundf(foot.x - dir * 4.5), roundf(foot.y - 0.5))
		var partner_garment := _effective_garment("haori", "man", mode, true, 55)
		# Draw partner closely beside her, then woman holding the wide shared umbrella spanning both!
		_draw_villager(
			partner_foot, facing, "man", _seasonal_tunic(INDIGO, "man"), GOLD, "chonmage", partner_garment,
			stride, "none", 0.0, alpha,
			false, 0, false, 0, false, pose
		)
		_draw_villager(
			foot, facing, arch, _seasonal_tunic(Color(c.tunic), arch), Color(c.accent), hat, garment,
			stride, "none", arm_swing, alpha,
			true, 0, false, 0, false, pose, true
		)
		return

	_draw_villager(
		foot, facing, arch, _seasonal_tunic(Color(c.tunic), arch), Color(c.accent), hat, garment,
		stride, tool, arm_swing, alpha,
		has_umbrella, int(c.get("umbrella_style", 0)),
		has_parasol, int(c.get("parasol_style", 0)),
		hurrying or (absf(wind) >= 0.45 and wind * dir < 0.0), pose
	)


func _draw_watchman(mode: String) -> void:
	var alpha := float(watchman.alpha)
	var st := String(watchman.state)
	var walking := st == "patrol" or st == "hurry_home"
	var stride := sin(elapsed * (16.0 if st == "hurry_home" else 8.0)) if walking else 0.0
	var foot := Vector2(roundf(float(watchman.x)), roundf(float(watchman.y)))
	var clap := sin(float(watchman.clap_phase)) if st in ["clap_pause", "awe_blood_moon"] else 0.0
	var pose := "point_sky" if st in ["admire", "awe_blood_moon"] else "normal"
	var garment := _effective_garment("ronin_cloak", "man", mode, false, 99)
	_draw_villager(
		foot, int(watchman.facing), "man", CHARCOAL, GOLD, "kasa", garment, stride, "watch_lantern",
		clap, alpha, false, 0, false, 0, st == "hurry_home", pose
	)


func _draw_villager(
	foot: Vector2,
	facing: int,
	archetype: String,
	tunic: Color,
	accent: Color,
	hat: String,
	garment: String,
	stride: float,
	tool: String,
	arm_swing: float,
	alpha: float,
	has_umbrella := false,
	umbrella_style := 0,
	has_parasol := false,
	parasol_style := 0,
	hunched := false,
	pose := "normal",
	wide_canopy := false
) -> void:
	var dir := 1.0 if facing >= 0 else -1.0
	var is_child := archetype == "child"
	var is_woman := archetype == "woman"
	var is_elder := archetype == "elder"
	var bob := -1.0 if absf(stride) > 0.55 else 0.0
	var bow_drop := 1.0 if ((tool == "ema" and arm_swing > 0.5) or hunched or is_elder or pose == "nod_hi") else 0.0
	var self_lantern := 0.55 if tool in ["lantern", "watch_lantern", "pumpkin_bucket", "rabbit_lantern"] else 0.0
	var warmth := maxf(_lamp_warmth_at(foot), self_lantern)
	var ink := Color(INK.r, INK.g, INK.b, alpha)
	var body_c := _env_tint(tunic, alpha, warmth)
	var acc_c := _env_tint(accent, alpha, warmth)
	var skin_c := _env_tint(SKIN_WARM if is_child else SKIN, alpha, warmth)
	var silver_c := _env_tint(SILVER_HAIR, alpha, warmth)
	var white_c := _env_tint(WHITE, alpha, warmth)

	# Ground contact shadow (+ warm lantern ground spill at night)
	if tool in ["lantern", "watch_lantern", "pumpkin_bucket", "rabbit_lantern"] and daylight.x >= 0.30:
		var pool_a := smoothstep(0.30, 0.75, daylight.x) * alpha
		var pc := Vector2(foot.x + dir * 3.0, foot.y)
		for ring in [Vector3(13.0, 3.0, 0.10), Vector3(8.5, 2.0, 0.16), Vector3(4.5, 1.3, 0.22)]:
			var pts := PackedVector2Array()
			for st_i in 12:
				var ang := TAU * float(st_i) / 12.0
				pts.append(pc + Vector2(cos(ang) * ring.x, sin(ang) * ring.y))
			draw_colored_polygon(pts, Color(1.0, 0.80, 0.36, ring.z * pool_a))
	var shadow_w := 4.5 if is_child else 6.0
	draw_rect(Rect2(foot.x - shadow_w * 0.5, foot.y - 1.0, shadow_w, 2.0), Color(0.10, 0.08, 0.05, 0.34 * alpha))

	# Handcart in front of porter
	if tool == "cart_wood" or tool == "cart_ore":
		var cx := foot.x + dir * 8.0
		var cy := foot.y
		var wheel_bob := -0.5 if absf(stride) > 0.5 else 0.0
		draw_rect(Rect2(cx - 5.0, cy - 1.0, 10.0, 2.0), Color(0.10, 0.08, 0.05, 0.30 * alpha))
		draw_rect(Rect2(minf(foot.x + dir * 2.0, cx - dir * 4.0), cy - 5.5 + wheel_bob, 5.0, 1.0), _env_tint(BROWN_HI, alpha, warmth))
		draw_rect(Rect2(cx - 5.0, cy - 7.0 + wheel_bob, 10.0, 4.0), ink)
		draw_rect(Rect2(cx - 4.0, cy - 6.0 + wheel_bob, 8.0, 2.0), _env_tint(BROWN, alpha, warmth))
		if tool == "cart_wood":
			draw_rect(Rect2(cx - 4.0, cy - 9.0 + wheel_bob, 8.0, 2.0), ink)
			draw_rect(Rect2(cx - 3.0, cy - 8.5 + wheel_bob, 6.0, 1.5), _env_tint(OCHRE, alpha, warmth))
		else:
			draw_rect(Rect2(cx - 4.0, cy - 9.0 + wheel_bob, 8.0, 2.0), ink)
			draw_rect(Rect2(cx - 3.0, cy - 8.5 + wheel_bob, 6.0, 1.5), _env_tint(IRON, alpha, warmth))
		draw_rect(Rect2(cx - 4.0, cy - 3.0, 3.0, 3.0), ink)
		draw_rect(Rect2(cx - 3.0, cy - 2.0, 1.0, 1.0), _env_tint(BROWN_HI, alpha, warmth))
		draw_rect(Rect2(cx + 1.0, cy - 3.0, 3.0, 3.0), ink)
		draw_rect(Rect2(cx + 2.0, cy - 2.0, 1.0, 1.0), _env_tint(BROWN_HI, alpha, warmth))

	# Legs & Multi-Style Japanese Garments
	var leg_l := -1.0 if stride > 0.3 else 0.0
	var leg_r := 1.0 if stride < -0.3 else 0.0
	var by := 0.0
	var hy := 0.0
	if is_child:
		draw_rect(Rect2(foot.x - 1.5 + leg_l, foot.y - 2.0, 1.5, 2.0), ink)
		draw_rect(Rect2(foot.x + 0.5 + leg_r, foot.y - 2.0, 1.5, 2.0), ink)
		by = foot.y - 6.0 + bob
		if garment == "winter_coat":
			# Cozy wider padded winter coat with cream plush collar
			draw_rect(Rect2(foot.x - 3.0, by, 6.0, 4.5), ink)
			draw_rect(Rect2(foot.x - 2.0, by + 1.0, 4.0, 2.8), body_c)
			draw_rect(Rect2(foot.x - 2.0, by + 0.8, 4.0, 1.0), white_c)
		elif garment == "jinbei":
			# Breezy summer two-piece jinbei
			draw_rect(Rect2(foot.x - 2.5, by, 5.0, 4.2), ink)
			draw_rect(Rect2(foot.x - 1.5, by + 0.8, 3.0, 2.6), body_c)
			draw_rect(Rect2(foot.x - 0.5, by + 1.0, 1.0, 1.8), white_c)
		else:
			# Festival sleeveless vest over crisp white sleeves
			draw_rect(Rect2(foot.x - 2.5, by, 5.0, 4.5), ink)
			draw_rect(Rect2(foot.x - 2.0, by + 1.0, 4.0, 2.0), white_c)
			draw_rect(Rect2(foot.x - 1.2, by + 0.8, 2.4, 2.8), body_c)
			draw_rect(Rect2(foot.x - 1.5, by + 2.6, 3.0, 1.0), acc_c)
		hy = by - 3.5
		draw_rect(Rect2(foot.x - 2.0, hy, 4.0, 4.0), ink)
		draw_rect(Rect2(foot.x - 1.0, hy + 1.0, 2.0, 2.0), skin_c)
		draw_rect(Rect2(foot.x + (0.5 if dir > 0 else -1.0), hy + (1.0 if pose in ["point_sky", "cheer_sky"] else 1.5), 1.0, 1.0), ink)
	elif is_woman:
		draw_rect(Rect2(foot.x - 1.5 + leg_l * 0.6, foot.y - 2.0, 1.5, 2.0), ink)
		draw_rect(Rect2(foot.x + leg_r * 0.6, foot.y - 2.0, 1.5, 2.0), ink)
		by = foot.y - 8.5 + bob + (1.0 if hunched else 0.0)
		if garment == "miko":
			# Crisp white chihaya top + flowing vermilion hakama skirt
			draw_rect(Rect2(foot.x - 2.5, by, 5.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 3.2, by + 3.0, 6.4, 3.8), ink)
			draw_rect(Rect2(foot.x - 1.8, by + 0.8, 3.6, 2.4), white_c)
			draw_rect(Rect2(foot.x - 2.4, by + 3.0, 4.8, 2.8), _env_tint(VERMILION, alpha, warmth))
			draw_rect(Rect2(foot.x - 2.0, by + 2.8, 4.0, 0.9), _env_tint(VERMILION_HI, alpha, warmth))
		elif garment == "furisode":
			# Graceful long hanging sleeves + festive obi bow on back
			draw_rect(Rect2(foot.x - 3.5, by + 1.0, 7.0, 4.0), ink)
			draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.6), ink)
			draw_rect(Rect2(foot.x - 2.5, by + 1.2, 5.0, 3.0), body_c)
			draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.6), body_c)
			draw_rect(Rect2(foot.x - 2.2, by + 2.8, 4.4, 1.2), acc_c)
			# Prominent raised obi bow on back
			draw_rect(Rect2(foot.x - dir * 3.0, by + 2.2, 1.8, 2.0), acc_c)
		elif garment == "kappogi":
			# Protective white cooking/inn apron over kimono
			draw_rect(Rect2(foot.x - 2.5, by, 5.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 1.5, by + 1.0, 3.0, 2.5), body_c)
			draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.5), body_c)
			draw_rect(Rect2(foot.x - 1.5, by + 1.2, 3.0, 3.4), white_c)
		elif garment == "shawl":
			# Kimono draped with warm woven autumn/winter shawl
			draw_rect(Rect2(foot.x - 3.0, by, 6.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.6), body_c)
			draw_rect(Rect2(foot.x - 2.4, by + 0.8, 4.8, 2.2), acc_c)
			draw_rect(Rect2(foot.x - 1.8, by + 3.0, 3.6, 1.0), white_c)
		else:
			# Kosode floral/patterned kimono with contrasting hem dots & obi
			draw_rect(Rect2(foot.x - 2.5, by, 5.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 3.0, by + 3.0, 6.0, 3.5), ink)
			draw_rect(Rect2(foot.x - 1.5, by + 1.0, 3.0, 2.5), body_c)
			draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 2.5), body_c)
			draw_rect(Rect2(foot.x - 2.0, by + 3.0, 4.0, 1.0), acc_c)
			draw_rect(Rect2(foot.x - 1.5, by + 4.5, 1.0, 1.0), acc_c)
			draw_rect(Rect2(foot.x + 0.8, by + 4.5, 1.0, 1.0), acc_c)
		hy = by - 4.0
		draw_rect(Rect2(foot.x - 2.0, hy, 4.5, 4.5), ink)
		draw_rect(Rect2(foot.x - 1.0, hy + 1.0, 2.5, 2.5), skin_c)
		draw_rect(Rect2(foot.x + dir * 0.5, hy + (1.0 if pose == "point_sky" else 2.0), 1.0, 1.0), ink)
	else:
		# Man or Elder
		var lean := dir * 0.6 if is_elder else 0.0
		draw_rect(Rect2(foot.x - 2.0 + leg_l, foot.y - 3.0, 2.0, 3.0), ink)
		draw_rect(Rect2(foot.x + leg_r, foot.y - 3.0, 2.0, 3.0), ink)
		by = foot.y - 9.0 + bob + bow_drop
		if garment == "mino":
			# Rain/snow golden woven straw raincoat (蓑衣)
			var straw_c := _env_tint(STRAW, alpha, warmth)
			var straw_h := _env_tint(STRAW_HI, alpha, warmth)
			draw_rect(Rect2(foot.x - 3.5 + lean, by, 7.0, 6.5), ink)
			draw_rect(Rect2(foot.x - 2.8 + lean, by + 0.8, 5.6, 5.0), straw_c)
			draw_rect(Rect2(foot.x - 2.0 + lean, by + 1.2, 1.0, 4.0), straw_h)
			draw_rect(Rect2(foot.x + 0.8 + lean, by + 1.2, 1.0, 4.0), straw_h)
		elif garment == "hakama":
			# Upper gi + wider flared pleated hakama trousers
			draw_rect(Rect2(foot.x - 2.8 + lean, by, 5.6, 3.2), ink)
			draw_rect(Rect2(foot.x - 3.4 + lean, by + 2.8, 6.8, 4.2), ink)
			draw_rect(Rect2(foot.x - 1.8 + lean, by + 0.8, 3.6, 2.2), body_c)
			draw_rect(Rect2(foot.x - 2.4 + lean, by + 3.0, 4.8, 3.2), acc_c)
		elif garment == "ronin_cloak":
			# Traveler mantle draped across shoulders
			draw_rect(Rect2(foot.x - 3.5 + lean, by, 7.0, 6.2), ink)
			draw_rect(Rect2(foot.x - 2.5 + lean, by + 0.8, 5.0, 4.5), body_c)
			draw_rect(Rect2(foot.x - 2.8 + lean, by + 0.8, 5.6, 2.2), body_c.darkened(0.20))
			draw_rect(Rect2(foot.x - 0.5 + lean, by + 2.0, 1.2, 1.0), acc_c)
		elif garment == "apron":
			# Artisan coat + sturdy waist-to-knee craftsperson apron
			draw_rect(Rect2(foot.x - 3.0 + lean, by, 6.0, 6.0), ink)
			draw_rect(Rect2(foot.x - 2.0 + lean, by + 1.0, 4.0, 4.0), body_c)
			draw_rect(Rect2(foot.x - 1.5 + lean, by + 2.2, 3.0, 3.5), acc_c)
		elif garment == "haori" or garment == "haori_elder":
			# Layered open-front outer haori showing light inner kosode
			draw_rect(Rect2(foot.x - 3.2 + lean, by, 6.4, 6.0), ink)
			draw_rect(Rect2(foot.x - 2.2 + lean, by + 1.0, 4.4, 4.2), body_c)
			draw_rect(Rect2(foot.x - 0.8 + lean, by + 1.0, 1.6, 4.2), white_c)
			draw_rect(Rect2(foot.x - 1.2 + lean, by + 2.8, 2.4, 0.9), acc_c)
		elif garment == "monk_robe":
			# Flowing surplice robe with diagonal kesa stole
			draw_rect(Rect2(foot.x - 3.0 + lean, by, 6.0, 6.4), ink)
			draw_rect(Rect2(foot.x - 2.0 + lean, by + 0.8, 4.0, 4.8), body_c)
			draw_rect(Rect2(foot.x - 1.8 + lean, by + 1.2, 1.5, 1.5), acc_c)
			draw_rect(Rect2(foot.x - 0.2 + lean, by + 2.6, 1.8, 1.5), acc_c)
		elif garment == "hanten":
			# Cozy quilted padded coat with plush lapel
			draw_rect(Rect2(foot.x - 3.3 + lean, by, 6.6, 6.0), ink)
			draw_rect(Rect2(foot.x - 2.3 + lean, by + 0.9, 4.6, 4.2), body_c)
			draw_rect(Rect2(foot.x - 1.2 + lean, by + 0.9, 2.4, 1.4), acc_c)
		else:
			# Happi festival/artisan short coat with bold collar lapel & waist sash
			draw_rect(Rect2(foot.x - 3.0 + lean, by, 6.0, 6.0), ink)
			draw_rect(Rect2(foot.x - 2.0 + lean, by + 1.0, 4.0, 4.0), body_c)
			draw_rect(Rect2(foot.x - 2.0 + lean, by + 3.0, 4.0, 1.0), acc_c)
			draw_rect(Rect2(foot.x - 0.6 + lean, by + 1.0, 1.2, 2.0), acc_c)
		hy = by - 4.0
		draw_rect(Rect2(foot.x - 2.5 + lean, hy, 5.0, 5.0), ink)
		draw_rect(Rect2(foot.x - 1.5 + lean, hy + 1.0, 3.0, 3.0), skin_c)
		draw_rect(Rect2(foot.x + dir * 0.5 + lean, hy + (1.0 if pose == "point_sky" else 2.0), 1.0, 1.0), ink)
		if is_elder:
			draw_rect(Rect2(foot.x - 1.5 + lean, hy, 3.0, 1.0), silver_c)

	# Cozy winter scarf (冬日围巾) when chilly or winter
	if _wears_winter_scarf(archetype, garment):
		var scarf_col := _env_tint(VERMILION_HI if (is_child or is_woman) else GOLD, alpha, warmth)
		var sw := 3.6 if is_child else 4.6
		draw_rect(Rect2(foot.x - sw * 0.5, by + 0.2, sw, 1.2), scarf_col)
		draw_rect(Rect2(foot.x - dir * (sw * 0.35), by + 1.2, 1.2, 1.8), scarf_col)

	# Raised arms for sky cheering, pointing, or friendly hover wave!
	if pose == "cheer_sky":
		var wave := -1.0 if sin(elapsed * 12.0 + foot.x) > 0.0 else 0.0
		draw_rect(Rect2(foot.x - 3.0, by - 1.5 + wave, 1.5, 2.5), skin_c)
		draw_rect(Rect2(foot.x + 2.0, by - 1.5 - wave, 1.5, 2.5), skin_c)
	elif pose == "wave_hi":
		var wave := -1.2 if sin(elapsed * 14.0 + foot.x) > 0.0 else 0.0
		draw_rect(Rect2(foot.x + dir * 2.2, by - 1.5 + wave, 1.5, 2.5), skin_c)
	elif pose == "point_sky":
		draw_rect(Rect2(foot.x + dir * 2.5, by - 1.5, 2.0, 1.5), skin_c)

	# Demographic headwear & hairstyles
	match hat:
		"kasa":
			var kasa_c := _env_tint(STRAW, alpha, warmth)
			draw_rect(Rect2(foot.x - 4.0, hy, 8.0, 2.0), ink)
			draw_rect(Rect2(foot.x - 3.0, hy - 1.0, 6.0, 2.0), kasa_c)
			draw_rect(Rect2(foot.x - 1.0, hy - 2.0, 2.0, 1.0), kasa_c)
			if snow_rate > 0.08 or weather_id == 4:
				draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.0), _env_tint(SNOW_WHITE, alpha, warmth))
		"summer_hat":
			var sh_c := _env_tint(STRAW_HI, alpha, warmth)
			draw_rect(Rect2(foot.x - 4.0, hy + 0.2, 8.0, 1.5), ink)
			draw_rect(Rect2(foot.x - 3.5, hy - 0.8, 7.0, 1.6), sh_c)
			draw_rect(Rect2(foot.x - 2.0, hy - 1.5, 4.0, 1.2), sh_c)
			draw_rect(Rect2(foot.x - 2.0, hy - 0.5, 4.0, 0.8), _env_tint(CORAL, alpha, warmth))
		"headband":
			draw_rect(Rect2(foot.x - 2.0, hy + 1.0, 4.0, 1.0), white_c)
		"headband_red":
			draw_rect(Rect2(foot.x - 2.0, hy + 1.0, 4.0, 1.0), _env_tint(VERMILION_HI, alpha, warmth))
		"chonmage":
			draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.0, 1.5), ink)
		"bun":
			draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 2.0), ink)
		"hairpin":
			draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 2.0), ink)
			draw_rect(Rect2(foot.x - dir * 1.5, hy - 1.0, 1.5, 1.0), _env_tint(GOLD, alpha, warmth))
			draw_rect(Rect2(foot.x + dir * 1.0, hy - 1.5, 1.5, 1.5), _env_tint(VERMILION_HI, alpha, warmth))
		"jade_pin":
			draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 2.0), ink)
			draw_rect(Rect2(foot.x - dir * 1.5, hy - 1.2, 1.8, 1.0), _env_tint(CELADON, alpha, warmth))
			draw_rect(Rect2(foot.x + dir * 1.0, hy - 1.5, 1.4, 1.4), _env_tint(GOLD, alpha, warmth))
		"ribbon":
			draw_rect(Rect2(foot.x - 1.5, hy - 1.0, 3.0, 1.5), ink)
			draw_rect(Rect2(foot.x - dir * 2.0, hy, 1.5, 2.0), _env_tint(VERMILION_HI, alpha, warmth))
		"elder_beard":
			draw_rect(Rect2(foot.x + dir * 0.5, hy + 3.0, 2.0, 2.0), silver_c)
			draw_rect(Rect2(foot.x - 1.5, hy - 1.0, 3.0, 1.5), silver_c)
		"elder_bun":
			draw_rect(Rect2(foot.x - 1.0, hy - 1.5, 2.5, 1.5), silver_c)
		"twin_bun":
			draw_rect(Rect2(foot.x - 2.5, hy - 1.0, 1.5, 1.5), ink)
			draw_rect(Rect2(foot.x + 1.0, hy - 1.0, 1.5, 1.5), ink)
			draw_rect(Rect2(foot.x - 2.5, hy, 1.0, 1.0), _env_tint(VERMILION_HI, alpha, warmth))
			draw_rect(Rect2(foot.x + 1.5, hy, 1.0, 1.0), _env_tint(VERMILION_HI, alpha, warmth))
		"child_bob":
			draw_rect(Rect2(foot.x - 2.0, hy, 4.0, 1.5), ink)
		"santa_hat":
			# Festive crimson Santa cap with snowy fur cuff & drooping pom-pom!
			draw_rect(Rect2(foot.x - 2.5, hy - 0.5, 5.0, 1.5), _env_tint(SNOW_WHITE, alpha, warmth))
			draw_rect(Rect2(foot.x - 2.0, hy - 2.5, 4.0, 2.0), _env_tint(Color("cc3329"), alpha, warmth))
			draw_rect(Rect2(foot.x - 1.0, hy - 3.5, 2.5, 1.5), _env_tint(Color("de4638"), alpha, warmth))
			draw_rect(Rect2(foot.x - dir * 2.5, hy - 2.5, 1.5, 1.5), _env_tint(SNOW_WHITE, alpha, warmth))
		"witch_hat":
			# Tall pointy Halloween plum-black witch hat with glowing amber buckle band
			draw_rect(Rect2(foot.x - 4.0, hy, 8.0, 1.5), ink)
			draw_rect(Rect2(foot.x - 2.5, hy - 2.0, 5.0, 2.0), _env_tint(Color("3a264d"), alpha, warmth))
			draw_rect(Rect2(foot.x - 2.0, hy - 1.0, 4.0, 1.0), _env_tint(Color("eb8826"), alpha, warmth))
			draw_rect(Rect2(foot.x - 1.0, hy - 4.0, 2.5, 2.0), _env_tint(Color("4e3366"), alpha, warmth))
		"fox_mask":
			# Traditional Japanese white-and-vermilion festival fox mask (狐面) perched on head!
			draw_rect(Rect2(foot.x - 2.0, hy - 2.0, 4.0, 2.5), white_c)
			draw_rect(Rect2(foot.x - 2.0, hy - 3.0, 1.5, 1.5), _env_tint(VERMILION_HI, alpha, warmth))
			draw_rect(Rect2(foot.x + 0.5, hy - 3.0, 1.5, 1.5), _env_tint(VERMILION_HI, alpha, warmth))
			draw_rect(Rect2(foot.x - 1.0, hy - 1.0, 2.0, 1.0), _env_tint(VERMILION, alpha, warmth))
		"sakura_wreath":
			# Delicate Hanami cherry-blossom crown
			draw_rect(Rect2(foot.x - 2.5, hy - 1.0, 5.0, 1.5), _env_tint(Color("f5b6c4"), alpha, warmth))
			draw_rect(Rect2(foot.x - 1.5, hy - 1.5, 1.5, 1.0), _env_tint(Color("fff0f3"), alpha, warmth))
			draw_rect(Rect2(foot.x + 0.5, hy - 1.5, 1.5, 1.0), _env_tint(Color("e07b96"), alpha, warmth))

	# Held tools, props, toys & glowing lanterns
	var hx := foot.x + dir * (2.5 if is_child else 3.0)
	var hand_y := by + (1.5 if is_child else 2.0)
	match tool:
		"cane":
			var cx := foot.x + dir * 3.5
			draw_rect(Rect2(cx, hand_y, 1.0, foot.y - hand_y), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(cx - dir * 0.5, hand_y - 0.5, 2.0, 1.0), _env_tint(BROWN, alpha, warmth))
		"fan":
			var flutter := sin(elapsed * 8.0 + foot.x) * 1.0
			draw_rect(Rect2(hx - 1.0, hand_y - 1.5 + flutter * 0.5, 3.0, 2.5), white_c)
			draw_rect(Rect2(hx - 0.5, hand_y - 1.0 + flutter * 0.5, 2.0, 1.0), _env_tint(VERMILION_HI, alpha, warmth))
		"pinwheel":
			var px := foot.x + dir * 3.0
			var py := by - 2.0
			draw_rect(Rect2(px, py + 1.0, 1.0, 4.0), _env_tint(BROWN_HI, alpha, warmth))
			var spin_col := _env_tint(VERMILION_HI if int(elapsed * 8.0) % 2 == 0 else GOLD, alpha, warmth)
			draw_rect(Rect2(px - 1.0, py - 1.0, 3.0, 3.0), spin_col)
			draw_rect(Rect2(px, py, 1.0, 1.0), white_c)
		"dango":
			# Three-color Japanese sweet skewer (三色团子)
			var dx := foot.x + dir * 2.8
			draw_rect(Rect2(dx, by - 1.5, 1.0, 4.2), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(dx - 0.5, by - 2.2, 1.8, 1.1), _env_tint(SAKURA, alpha, warmth))
			draw_rect(Rect2(dx - 0.5, by - 1.1, 1.8, 1.1), white_c)
			draw_rect(Rect2(dx - 0.5, by, 1.8, 1.1), _env_tint(MINT_TUNIC, alpha, warmth))
		"net":
			# Summer butterfly/firefly net (捕虫网)
			var nx := foot.x + dir * 3.2
			draw_rect(Rect2(nx, by - 4.0, 1.0, 6.0), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(nx - 1.0, by - 6.0, 3.2, 2.4), _env_tint(Color("dce8e4"), alpha * 0.85, warmth))
		"snowball":
			draw_rect(Rect2(hx - 0.5, hand_y - 1.0, 2.0, 2.0), _env_tint(SNOW_WHITE, alpha, warmth))
		"spear":
			var sx := foot.x + dir * 3.5
			draw_rect(Rect2(sx, by - 5.0, 1.0, 11.0), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(sx - 0.5, by - 7.0, 2.0, 2.5), _env_tint(IRON, alpha, warmth))
		"hammer":
			var raise := -3.0 if arm_swing > 0.0 else 1.0
			draw_rect(Rect2(hx, hand_y + raise - 2.0, 1.0, 4.0), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(hx + dir * 1.0 - 1.0, hand_y + raise - 3.0, 3.0, 2.0), _env_tint(IRON, alpha, warmth))
		"broom":
			var sw := sin(arm_swing * 2.0) * 1.5
			draw_rect(Rect2(hx + sw, hand_y - 1.0, 1.0, 6.0), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(hx + sw - 1.0, foot.y - 2.0, 3.0, 2.0), _env_tint(OCHRE, alpha, warmth))
		"shovel":
			var scoop := sin(arm_swing) * 1.5
			draw_rect(Rect2(hx + scoop, hand_y - 1.0, 1.0, 6.0), _env_tint(BROWN_HI, alpha, warmth))
			draw_rect(Rect2(hx + scoop - 1.0, foot.y - 2.5, 3.5, 2.5), _env_tint(SNOW_WHITE, alpha, warmth))
		"bucket":
			var pull := arm_swing * 2.0
			draw_rect(Rect2(hx, hand_y + pull, 3.0, 3.0), _env_tint(BROWN, alpha, warmth))
			draw_rect(Rect2(hx + 0.5, hand_y + pull, 2.0, 1.0), _env_tint(Color("82b5c9"), alpha, warmth))
		"pole_water", "pole_baskets":
			var sway := roundf(stride * 0.8)
			draw_rect(Rect2(foot.x - 7.0, by - 0.5, 14.0, 1.5), _env_tint(Color("b89658"), alpha, warmth))
			var load_col := _env_tint(Color("6ba3ba") if tool == "pole_water" else OCHRE, alpha, warmth)
			for side_x in [foot.x - 6.5, foot.x + 5.5]:
				draw_rect(Rect2(side_x, by + 1.0, 1.0, 3.0), ink)
				draw_rect(Rect2(side_x - 1.5 + sway * 0.5, by + 3.5, 4.0, 3.0), ink)
				draw_rect(Rect2(side_x - 0.5 + sway * 0.5, by + 4.0, 2.0, 2.0), load_col)
		"crate":
			var bx := foot.x + dir * 2.0 - 2.0
			draw_rect(Rect2(bx, by, 5.0, 4.0), ink)
			draw_rect(Rect2(bx + 1.0, by + 1.0, 3.0, 2.0), _env_tint(OCHRE, alpha, warmth))
		"logs":
			var lx := foot.x - 3.0
			draw_rect(Rect2(lx, hy - 2.0, 7.0, 3.0), ink)
			draw_rect(Rect2(lx + 1.0, hy - 1.0, 5.0, 1.0), _env_tint(BROWN_HI, alpha, warmth))
		"ore":
			var ox := foot.x + dir * 2.0 - 2.0
			draw_rect(Rect2(ox, by, 5.0, 4.0), ink)
			draw_rect(Rect2(ox + 1.0, by + 1.0, 3.0, 2.0), _env_tint(IRON, alpha, warmth))
		"scroll":
			draw_rect(Rect2(hx, hand_y - 1.0, 3.0, 4.0), white_c)
		"cup":
			draw_rect(Rect2(hx - 0.5, hand_y, 2.0, 2.0), white_c)
		"light_pole":
			var px := foot.x + dir * 4.0
			draw_rect(Rect2(px, by - 7.0, 1.0, 11.0), _env_tint(BROWN_HI, alpha, warmth))
			draw_circle(Vector2(px + 0.5, by - 7.5), 3.5, Color(1.0, 0.78, 0.30, 0.28 * alpha))
			draw_rect(Rect2(px - 0.5, by - 8.5, 2.0, 2.0), Color(GOLD.r, GOLD.g, GOLD.b, alpha))
		"bokken":
			var swing_y := -4.0 if arm_swing > 0.1 else -1.0
			var bx_r := Rect2(hx, hand_y + swing_y, 5.0, 1.5) if dir > 0 else Rect2(hx - 5.0, hand_y + swing_y, 5.0, 1.5)
			draw_rect(bx_r, _env_tint(BROWN_HI, alpha, warmth))
		"bachi":
			var beat := -2.0 if arm_swing > 0.0 else 0.0
			draw_rect(Rect2(hx - 2.0, hand_y + beat, 3.0, 1.5), white_c)
		"lantern", "watch_lantern":
			var lx := foot.x + dir * 4.0
			var ly := hand_y + 1.0
			var halo_r := 9.0 if tool == "watch_lantern" else 7.5
			draw_circle(Vector2(lx + 1.0, ly + 1.0), halo_r, Color(1.0, 0.76, 0.30, 0.14 * alpha))
			draw_circle(Vector2(lx + 1.0, ly + 1.0), halo_r * 0.55, Color(1.0, 0.84, 0.42, 0.26 * alpha))
			draw_rect(Rect2(lx - 0.5, ly - 1.0, 3.0, 4.0), ink)
			draw_rect(Rect2(lx, ly, 2.0, 2.0), Color(GOLD.r, GOLD.g, GOLD.b, alpha))
			if tool == "watch_lantern":
				var cx_w := foot.x - dir * 3.5
				var clap_shift := 1.0 if arm_swing > 0.2 else 0.0
				draw_rect(Rect2(cx_w, hand_y - clap_shift, 2.0, 2.5), _env_tint(OCHRE, alpha, warmth))
		"gift_box":
			var gx := foot.x + dir * 2.5 - 1.5
			draw_rect(Rect2(gx - 0.5, hand_y - 1.0, 4.0, 4.0), ink)
			draw_rect(Rect2(gx, hand_y - 0.5, 3.0, 3.0), _env_tint(Color("c9382e"), alpha, warmth))
			draw_rect(Rect2(gx + 1.0, hand_y - 0.5, 1.0, 3.0), _env_tint(GOLD, alpha, warmth))
			draw_rect(Rect2(gx, hand_y + 0.5, 3.0, 1.0), _env_tint(GOLD, alpha, warmth))
		"pumpkin_bucket":
			var px := foot.x + dir * 3.5
			var py := hand_y + 1.0
			draw_circle(Vector2(px + 1.0, py + 1.0), 6.5, Color(1.0, 0.54, 0.14, 0.24 * alpha))
			draw_rect(Rect2(px - 1.0, py - 1.0, 4.0, 3.5), ink)
			draw_rect(Rect2(px - 0.5, py - 0.5, 3.0, 2.5), Color(0.94, 0.46, 0.12, alpha))
			draw_rect(Rect2(px, py, 2.0, 1.0), Color(1.0, 0.92, 0.48, alpha))
		"rabbit_lantern":
			var rx := foot.x + dir * 4.0
			var ry := hand_y + 0.5
			draw_circle(Vector2(rx + 1.0, ry + 1.0), 7.5, Color(1.0, 0.86, 0.46, 0.24 * alpha))
			draw_rect(Rect2(rx - 0.5, ry - 2.0, 1.0, 2.0), Color(1.0, 0.96, 0.85, alpha))
			draw_rect(Rect2(rx + 1.5, ry - 2.0, 1.0, 2.0), Color(1.0, 0.96, 0.85, alpha))
			draw_rect(Rect2(rx - 1.0, ry, 4.0, 3.0), ink)
			draw_rect(Rect2(rx - 0.5, ry + 0.5, 3.0, 2.0), Color(1.0, 0.95, 0.78, alpha))
		"gold_fan":
			var fl := sin(elapsed * 7.5 + foot.x) * 1.0
			draw_rect(Rect2(hx - 1.0, hand_y - 1.5 + fl * 0.5, 3.5, 2.5), _env_tint(GOLD, alpha, warmth))
			draw_rect(Rect2(hx, hand_y - 1.0 + fl * 0.5, 1.5, 1.0), _env_tint(VERMILION_HI, alpha, warmth))
		"wish_strip":
			var wx := foot.x + dir * 3.0
			draw_rect(Rect2(wx, by - 3.0, 1.0, 6.0), _env_tint(Color("4c824e"), alpha, warmth))
			draw_rect(Rect2(wx + dir * 1.0, by - 2.0, 1.5, 3.0), _env_tint(Color("f2cc5a"), alpha, warmth))
			draw_rect(Rect2(wx - dir * 1.0, by - 1.0, 1.5, 2.5), _env_tint(Color("66b0e0"), alpha, warmth))
		"kite_spool":
			var kx := foot.x + dir * 8.0 + sin(elapsed * 2.5 + foot.x) * 2.5
			var ky := hy - 9.0 + cos(elapsed * 3.0 + foot.x) * 1.5
			draw_line(Vector2(hx, hand_y), Vector2(kx, ky + 2.0), Color(0.92, 0.88, 0.78, 0.55 * alpha), 1.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(kx, ky - 2.5), Vector2(kx + 2.0, ky), Vector2(kx, ky + 2.5), Vector2(kx - 2.0, ky)
			]), _env_tint(VERMILION_HI, alpha, warmth))
		"feast_cup":
			draw_rect(Rect2(hx - 0.5, hand_y - 0.5, 2.5, 2.0), _env_tint(VERMILION_HI, alpha, warmth))
			draw_rect(Rect2(hx, hand_y - 1.0, 1.5, 1.0), _env_tint(GOLD, alpha, warmth))
		"merchant_pack":
			var mx := foot.x - dir * 2.5
			draw_rect(Rect2(mx - 1.5, by + 0.5, 4.0, 4.0), ink)
			draw_rect(Rect2(mx - 1.0, by + 1.0, 3.0, 3.0), _env_tint(Color("3c6e8f"), alpha, warmth))
			draw_rect(Rect2(mx - 0.5, by + 1.5, 2.0, 1.0), _env_tint(GOLD, alpha, warmth))

	# Rain/snow oil-paper umbrella (油纸伞; wider when shared by a couple!)
	if has_umbrella:
		var pal: Dictionary = UMBRELLA_PALETTES[umbrella_style % UMBRELLA_PALETTES.size()]
		var u_fill := _env_tint(pal.fill, alpha, warmth)
		var u_hi := _env_tint(pal.hi, alpha, warmth)
		var wind_tilt := clampf(wind * 3.5, -2.5, 2.5)
		var extra := 3.0 if wide_canopy else 0.0
		var shift_x := -dir * 2.0 if wide_canopy else dir * 1.0
		var ux := foot.x + shift_x + roundf(wind_tilt)
		var uy := hy - 4.0
		draw_line(Vector2(foot.x + (0.0 if wide_canopy else dir * 2.0), by + 2.0), Vector2(ux, uy + 1.0), _env_tint(BROWN_HI, alpha, warmth), 1.0)
		draw_rect(Rect2(ux - 6.0 - extra * 0.5, uy + 1.0, 12.0 + extra, 2.0), ink)
		draw_rect(Rect2(ux - 5.0 - extra * 0.5, uy, 10.0 + extra, 2.0), u_fill)
		draw_rect(Rect2(ux - 3.0 - extra * 0.3, uy - 1.0, 6.0 + extra * 0.6, 2.0), u_hi)
		draw_rect(Rect2(ux - 1.0, uy - 2.0, 2.0, 1.0), ink)
		draw_rect(Rect2(ux, uy, 1.0, 2.0), _env_tint(WHITE, alpha * 0.75, warmth))
	# Airy pastel summer sun parasol (夏日太阳伞; slightly wider when shading mother + child!)
	elif has_parasol:
		var ppal: Dictionary = PARASOL_PALETTES[parasol_style % PARASOL_PALETTES.size()]
		var p_fill := _env_tint(ppal.fill, alpha, warmth)
		var p_hi := _env_tint(ppal.hi, alpha, warmth)
		var p_trim := _env_tint(ppal.trim, alpha, warmth)
		var sun_tilt := clampf(-daylight.z * 1.4 + wind * 1.5, -1.8, 1.8)
		var extra := 2.5 if wide_canopy else 0.0
		var shift_x := -dir * 1.5 if wide_canopy else dir * 1.0
		var px := foot.x + shift_x + roundf(sun_tilt)
		var py := hy - 4.5
		draw_line(Vector2(foot.x + (0.5 * dir if wide_canopy else dir * 2.0), by + 1.5), Vector2(px, py + 1.0), _env_tint(OCHRE, alpha, warmth), 1.0)
		draw_rect(Rect2(px - 6.0 - extra * 0.5, py + 1.5, 12.0 + extra, 1.5), ink)
		draw_rect(Rect2(px - 5.5 - extra * 0.5, py + 1.0, 11.0 + extra, 1.5), p_trim)
		draw_rect(Rect2(px - 5.0 - extra * 0.5, py, 10.0 + extra, 1.5), p_fill)
		draw_rect(Rect2(px - 3.0 - extra * 0.3, py - 1.0, 6.0 + extra * 0.6, 1.5), p_hi)
		draw_rect(Rect2(px - 1.0, py - 2.0, 2.0, 1.0), _env_tint(OCHRE, alpha, warmth))
