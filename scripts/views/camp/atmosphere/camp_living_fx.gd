extends Control
## Living camp micro-feedback, tactile desk-toy interactions, dusk lamp ignition
## sparks, and 4-tier camp growth/achievement ornaments shared with CampEstateBackdrop.
## Idles at 0% CPU (set_process(false)) when no particles are alive and honors motion_enabled.

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const UIAudio = preload("res://scripts/views/shared/audio/ui_audio.gd")
const ParticleBatch2DScript = preload("res://scripts/views/shared/rendering/particle_batch_2d.gd")

const INK := Color("1f1713")
const GOLD := Color("d9af57")
const GOLD_HI := Color("f6dc8e")
const VERMILION := Color("c43b2e")
const SKY_SAFE_TOP := 34.0
const MAX_PARTICLES := 96

var motion_enabled := true
var _particles: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _lanterns: Array[Dictionary] = []
var _meteors: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _critters: Array[Dictionary] = []
var _eco_weather := 0
var _eco_season := 0
var _eco_daylight := Vector3.ZERO
var _eco_wind := 0.0
var _eco_temp := 15.0
var _eco_wetness := 0.0
var _eco_snow := 0.0
var _eco_frost := 0.0
var _eco_clock := 0.0
var _particle_batch: MultiMeshInstance2D
var _redraw_clock := MotionGuard.RedrawClock.new(1.0 / 30.0)
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_particle_batch = ParticleBatch2DScript.new(MAX_PARTICLES * 4)
	_particle_batch.name = "ParticleBatch"
	add_child(_particle_batch)
	_rng.randomize()
	MotionGuard.bind(self, _sync_process, false)
	set_process(false)


func _sync_process() -> void:
	var active := motion_enabled and not Engine.is_editor_hint() and DisplayServer.get_name() != "headless" and (active_count() > 0 or not _critters.is_empty())
	MotionGuard.sync(self, active)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not motion_enabled:
		_particles.clear()
		_flashes.clear()
		_lanterns.clear()
		_meteors.clear()
		_ripples.clear()
		_critters.clear()
		if is_instance_valid(_particle_batch):
			_particle_batch.clear_instances()
		set_process(false)
		queue_redraw()


func active_count() -> int:
	return _particles.size() + _flashes.size() + _lanterns.size() + _meteors.size() + _ripples.size()


func sync_weather_ecology(weather_id: int, season: int, daylight: Vector3, wind: float, temp: float, wetness: float, snow_depth: float, frost: float) -> void:
	_eco_weather = weather_id
	_eco_season = clampi(season, 0, 3)
	_eco_daylight = daylight
	_eco_wind = wind
	_eco_temp = temp
	_eco_wetness = clampf(wetness, 0.0, 1.0)
	_eco_snow = clampf(snow_depth, 0.0, 1.0)
	_eco_frost = clampf(frost, 0.0, 1.0)
	if not motion_enabled or Engine.is_editor_hint() or DisplayServer.get_name() == "headless" or not is_visible_in_tree():
		_critters.clear()
		return
	var desired_kind := _desired_critter_kind()
	if desired_kind.is_empty():
		_critters.clear()
		return
	var need_rebuild := _critters.is_empty() or String(_critters[0].get("kind", "")) != desired_kind
	if need_rebuild and size.x > 120.0 and size.y > 60.0:
		_critters.clear()
		var cnt := 2
		for ci in cnt:
			var dir := 1.0 if ci % 2 == 0 else -1.0
			_critters.append({
				"kind": desired_kind,
				"pos": Vector2(size.x * (0.24 + float(ci) * 0.46), clampf(size.y * (0.44 + float(ci) * 0.14), SKY_SAFE_TOP + 8.0, size.y - 22.0)),
				"dir": dir,
				"phase": float(ci) * 2.4 + _rng.randf_range(0.0, 1.5),
				"speed": (38.0 if desired_kind == "swallow" else (14.0 if desired_kind == "butterfly" else 22.0)) + float(ci) * 4.0,
			})
		_wake()


func _desired_critter_kind() -> String:
	if _eco_daylight.x >= 0.42:
		return ""
	if _eco_weather in [5, 7, 8, 9, 10, 11, 20, 21, 22, 26] or absf(_eco_wind) > 0.62:
		return ""
	if _eco_season in [0, 1] and _eco_weather in [1, 2, 23, 27]:
		return "swallow"
	if _eco_season in [0, 1] and _eco_weather in [0, 18, 25]:
		return "butterfly"
	if _eco_season == 2 and _eco_weather in [0, 18, 25]:
		return "dragonfly"
	return ""


## Unified 4-tier camp growth & achievement tier shared between CampDock & CampEstateBackdrop.
static func growth_tier(camp_level: int, unlocked_achievements: int) -> int:
	if camp_level >= 22 or unlocked_achievements >= 24:
		return 4
	if camp_level >= 16 or unlocked_achievements >= 15:
		return 3
	if camp_level >= 10 or unlocked_achievements >= 8:
		return 2
	if camp_level >= 5 or unlocked_achievements >= 3:
		return 1
	return 0


func _wake() -> void:
	if not motion_enabled or Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	MotionGuard.sync(self, true)
	if MotionGuard.visible(self):
		queue_redraw()


func _push_particle(p: Dictionary) -> void:
	if _particles.size() >= MAX_PARTICLES:
		_particles.pop_front()
	_particles.append(p)


## Subtle 3-5 pixel motes drifting from HQ eaves when a camp production cycle lands (zero text/noise).
func emit_production_motes(origin: Vector2, has_metals := false) -> void:
	if not motion_enabled:
		return
	var colors: Array[Color] = [Color("f5d26b"), Color("e8b94f"), Color("c9985a")]
	if has_metals:
		colors.append(Color("9be2e8"))
	for i in colors.size():
		_push_particle({
			"pos": origin + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-3.0, 3.0)),
			"vel": Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-20.0, -13.0)),
			"gravity": -2.0,
			"life": 0.0,
			"max_life": _rng.randf_range(1.15, 1.55),
			"size": 2.0,
			"col": colors[i],
			"sway": _rng.randf_range(2.5, 4.5),
			"phase": _rng.randf_range(0.0, TAU),
			"glow": true,
		})
	_wake()


## High-moment camp celebration when expanding the camp ("upgrade") or returning victorious ("victory").
func emit_milestone_celebration(kind: String, anchor_x: float, ground_y: float, span_w: float) -> void:
	if not motion_enabled:
		return
	var is_upgrade := kind == "upgrade"
	var palette: Array[Color] = []
	if is_upgrade:
		palette = [GOLD_HI, VERMILION.lightened(0.22), Color("fff4d4")]
	else:
		palette = [Color("e8503e"), GOLD_HI, Color("6ca8d9"), Color("fff4d4")]
	var count := 28 if is_upgrade else 34
	for i in count:
		var sx := anchor_x + _rng.randf_range(-56.0, 56.0) if is_upgrade else _rng.randf_range(span_w * 0.08, span_w * 0.92)
		var sy := ground_y - _rng.randf_range(16.0, 44.0)
		_push_particle({
			"pos": Vector2(sx, sy),
			"vel": Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-42.0, -16.0)),
			"gravity": 26.0,
			"life": 0.0,
			"max_life": _rng.randf_range(1.8, 2.7),
			"size": 2.4 if i % 3 == 0 else 1.8,
			"col": palette[i % palette.size()],
			"sway": _rng.randf_range(4.0, 8.0),
			"phase": _rng.randf_range(0.0, TAU),
			"glow": i % 4 == 0,
		})
	_flashes.append({
		"pos": Vector2(anchor_x, ground_y - 24.0),
		"radius": 38.0 if is_upgrade else 46.0,
		"col": GOLD_HI if is_upgrade else Color("ff925c"),
		"life": 0.0,
		"max_life": 1.15,
	})
	_wake()


## Warm ember ignition spark when a dusk streetlamp switches on (West -> East ritual).
func emit_lamp_ignite(pos: Vector2) -> void:
	if not motion_enabled:
		return
	_flashes.append({"pos": pos, "radius": 15.0, "col": Color("ffd97a"), "life": 0.0, "max_life": 0.65})
	for i in 4:
		_push_particle({
			"pos": pos + Vector2(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-2.0, 2.0)),
			"vel": Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-24.0, -10.0)),
			"gravity": 10.0,
			"life": 0.0,
			"max_life": _rng.randf_range(0.45, 0.75),
			"size": 1.5,
			"col": Color("ffe38a") if i % 2 == 0 else Color("ff9938"),
			"sway": 2.0,
			"phase": float(i) * 1.4,
			"glow": false,
		})
	_wake()


## Buoyant hearts & sparkle popped directly above a petted cat or dog (zero popup dialog).
func emit_pet_hearts(pos: Vector2) -> void:
	if not motion_enabled:
		return
	for i in 3:
		_push_particle({
			"pos": pos + Vector2(float(i - 1) * 5.0, -2.0 - float(i % 2) * 3.0),
			"vel": Vector2(float(i - 1) * 7.0, _rng.randf_range(-26.0, -18.0)),
			"gravity": -4.0,
			"life": 0.0,
			"max_life": _rng.randf_range(0.95, 1.35),
			"size": 2.5,
			"col": Color("f06c7a") if i != 1 else Color("ff9eaa"),
			"sway": 3.5,
			"phase": float(i) * 2.0,
			"heart": true,
			"glow": false,
		})
	_wake()


## Resolves the camp clock minute for user daylight cadence preference:
## "cycle" (20m day), "realtime" (system local clock), "day" (12:00), or "night" (21:30).
static func resolve_daylight_minute(mode: String, base_minute: int) -> int:
	match mode:
		"realtime":
			var dt := Time.get_time_dict_from_system()
			return (int(dt.get("hour", 12)) * 60 + int(dt.get("minute", 0))) % 1440
		"day":
			return 720
		"night":
			return 1290
	return base_minute


## Staggers the 5 roadside streetlamps West-to-East at dusk, returning newly ignited lamp indices.
static func sync_streetlamp_stagger(
	streetlamps: Array,
	prev_lit: PackedFloat32Array,
	minute: float,
	sun_sr: float,
	sun_ss: float,
	calendar_cls: Variant
) -> Dictionary:
	var n := streetlamps.size()
	var vals := PackedFloat32Array()
	vals.resize(n)
	var ignited: Array[int] = []
	var had_prev := prev_lit.size() == n
	for i in n:
		var stagger := float(i) / float(maxi(1, n - 1))
		var lit := float(calendar_cls.night_schedule(minute, stagger, sun_sr, sun_ss).street_lamp)
		vals[i] = lit
		var lamp: CanvasItem = streetlamps[i]
		if lamp != null and lamp.material is ShaderMaterial:
			lamp.material.set_shader_parameter("window_lit", 0.0)
			lamp.material.set_shader_parameter("plaque_lit", lit)
			lamp.material.set_shader_parameter("hearth_lit", 0.0)
		if had_prev and prev_lit[i] < 0.35 and lit >= 0.35:
			ignited.append(i)
	return {"lit": vals, "ignited": ignited}


static func mount_on_dock(dock: Control, rail: float) -> Control:
	var script_cls: GDScript = load("res://scripts/views/camp/atmosphere/camp_living_fx.gd")
	var fx: Control = script_cls.new()
	fx.name = "CampLivingFx"
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.offset_left = rail
	fx.offset_right = -rail
	fx.offset_bottom = -1.0
	fx.set_meta("camp_fx_motion", true)
	dock.add_child(fx)
	if dock.has_node("Atmosphere"):
		dock.move_child(fx, dock.get_node("Atmosphere").get_index())
	return fx


static func cheer_villagers(villagers: Control, kind := "victory") -> void:
	if not is_instance_valid(villagers):
		return
	for r in villagers.residents:
		if String(r.get("state", "inside")) != "inside" and float(r.get("alpha", 0.0)) >= 0.5:
			r["hover_react"] = 1.65
			villagers._spawn_hover_sparkle(Vector2(r.get("pos", r.base_pos)) - Vector2(0.0, 14.0), "pet" if kind == "upgrade" else "child")
	for p in villagers.pets:
		if String(p.get("state", "inside")) != "inside":
			p["hover_react"] = 1.6
	villagers.queue_redraw()


static func pet_villager(villagers: Control, npc_id: String, animate := true) -> Vector2:
	if not is_instance_valid(villagers):
		return Vector2.ZERO
	for p in villagers.pets:
		var rk := "pet_cat" if String(p.get("kind", "cat")) == "cat" else "pet_dog"
		if GameCatalogView.role_to_npc_id(rk) == npc_id and String(p.get("state", "inside")) != "inside":
			if animate:
				p["hover_react"] = 1.5
				villagers.queue_redraw()
			return Vector2(p.get("pos", p.base_pos)) - Vector2(0.0, 10.0)
	return Vector2.ZERO


static func handle_dock_click(dock: Control, pos: Vector2, right_click: bool) -> bool:
	if not is_instance_valid(dock.villagers):
		return false
	if right_click:
		var r_npc: String = dock.villagers.pick_npc_at(pos - dock.villagers.position, 24.0)
		if not r_npc.is_empty():
			if pet_villager(dock.villagers, r_npc, false) != Vector2.ZERO:
				dock.npc_clicked.emit(r_npc)
			else:
				dock.npc_quick_greet_requested.emit(r_npc)
			return true
		if dock.villagers.has_method("interact_commuter_at") and dock.villagers.interact_commuter_at(pos - dock.villagers.position, 24.0):
			return true
		return is_instance_valid(dock.forage_layer) and dock.forage_layer.handle_click(pos - dock.forage_layer.position, true, dock)
	var hit_npc: String = dock.villagers.pick_npc_at(pos - dock.villagers.position)
	if not hit_npc.is_empty():
		var pet_pt := pet_villager(dock.villagers, hit_npc, true)
		if pet_pt != Vector2.ZERO:
			if is_instance_valid(dock.living_fx):
				dock.living_fx.emit_pet_hearts(pet_pt + dock.villagers.position - dock.living_fx.position)
			dock.scenery_audio_requested.emit("festival_kagura_bell")
			if hit_npc == "pet_mikan" and is_instance_valid(dock.forage_layer) and dock.forage_layer.can_feed_cat_today():
				dock.forage_layer.trigger_cat_fish_toss(pet_pt + dock.villagers.position - dock.forage_layer.position)
			else:
				dock.npc_quick_greet_requested.emit(hit_npc)
		else:
			dock.npc_clicked.emit(hit_npc)
		return true
	if dock.villagers.has_method("interact_commuter_at") and dock.villagers.interact_commuter_at(pos - dock.villagers.position):
		return true
	if is_instance_valid(dock.forage_layer) and dock.forage_layer.handle_click(pos - dock.forage_layer.position, right_click, dock):
		return true
	if is_instance_valid(dock.living_fx) and is_instance_valid(dock.building_fx):
		var cue: String = dock.living_fx.try_interact_at(pos - dock.living_fx.position, {
			"lamps": dock.building_fx.streetlamp_anchors, "forge_anchor": dock.building_fx.forge_anchor,
			"facilities": dock.building_fx.facility_layouts, "occ": dock.building_fx.active_occasion(),
			"weather_id": int(dock.conditions.get("weather", 0)),
			"season": int(dock.conditions.get("season", 0)),
			"wind": float(dock.wind),
			"wetness": float(dock.weather.wetness),
			"snow_depth": float(dock.weather.snow_depth.x),
			"frost": float(dock.weather.frost),
		})
		if not cue.is_empty():
			dock.scenery_audio_requested.emit(cue)
			return true
		# Module D: night sky star-wish during meteor shower, or spring/autumn ground leaf-pile sweep
		if not right_click and float(dock.phenomena_vec.y) >= 0.18 and pos.y >= 34.0 and pos.y <= dock.size.y * 0.56:
			dock.living_fx.emit_lamp_ignite(pos - dock.living_fx.position)
			dock.scenery_audio_requested.emit("festival_kagura_bell")
			dock.forage_requested.emit("forage_wish", "")
			return true
		var s_idx := int(dock.conditions.get("season", 0))
		if not right_click and pos.y >= dock.size.y * 0.78 and (s_idx == 0 or s_idx == 2) and float(dock.weather.snow_depth.x) < 0.18:
			dock.brush_scenery_at(pos, true)
			dock.scenery_audio_requested.emit("wood")
			dock.forage_requested.emit("forage_leaf", "")
			return true
	dock.brush_scenery_at(pos, true)
	return false


static func sync_dock_lamps(dock: Control, sun_sr: float, sun_ss: float, calendar_cls: Variant) -> void:
	var res := sync_streetlamp_stagger(dock.streetlamps, dock._streetlamp_lit, dock.current_minute, sun_sr, sun_ss, calendar_cls)
	dock._streetlamp_lit = res.lit
	if is_instance_valid(dock.building_fx):
		dock.building_fx.set_streetlamp_lit(dock._streetlamp_lit)
		if dock.preview_minute < 0.0 and dock.is_visible_in_tree() and is_instance_valid(dock.living_fx):
			for idx: int in res.ignited:
				if idx < dock.building_fx.streetlamp_anchors.size():
					dock.living_fx.emit_lamp_ignite(dock.building_fx.streetlamp_anchors[idx])
			if not (res.ignited as Array).is_empty():
				dock.scenery_audio_requested.emit("stone_lantern")


## Interactive desk-toy hit test on CampDock open space (outside facility buttons!).
## Returns a Foley cue name to play (or "" if nothing interactive was hit).
func try_interact_at(pos: Vector2, ctx: Dictionary) -> String:
	if pos.y < SKY_SAFE_TOP:
		return ""
	# 1. Roadside stone streetlamps -> poke flame & rising sparks
	var lamps: Array = ctx.get("lamps", [])
	for lp: Vector2 in lamps:
		if lp.distance_to(pos) <= 13.0:
			emit_lamp_ignite(lp)
			return "stone_lantern"
	# 2. Forge hearth mouth -> stoke glowing embers
	var forge_pt: Vector2 = ctx.get("forge_anchor", Vector2(-1.0, -1.0))
	if forge_pt.x > 0.0 and forge_pt.distance_to(pos) <= 15.0:
		_flashes.append({"pos": forge_pt, "radius": 18.0, "col": Color("ff8c34"), "life": 0.0, "max_life": 0.55})
		for i in 7:
			_push_particle({
				"pos": forge_pt + Vector2(_rng.randf_range(-4.0, 4.0), 0.0),
				"vel": Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-34.0, -14.0)),
				"gravity": 22.0,
				"life": 0.0,
				"max_life": _rng.randf_range(0.55, 0.95),
				"size": 1.8,
				"col": Color("ffd86e") if i % 2 == 0 else Color("ff6e26"),
				"sway": 3.0,
				"phase": float(i),
				"glow": i < 3,
			})
		_wake()
		return "hearth_crackle"
	# 3. Weather tactile desk-toys: shake snow/frost off eaves, splash wet courtyard puddles, or swirl breezes!
	var facilities: Dictionary = ctx.get("facilities", {})
	var snow_lv := float(ctx.get("snow_depth", _eco_snow))
	var frost_lv := float(ctx.get("frost", _eco_frost))
	var wet_lv := float(ctx.get("wetness", _eco_wetness))
	var w_id := int(ctx.get("weather_id", _eco_weather))
	var s_idx := int(ctx.get("season", _eco_season))
	var cur_wind := float(ctx.get("wind", _eco_wind))
	if snow_lv >= 0.14 or frost_lv >= 0.30 or w_id in [4, 11, 14, 17, 20, 22, 24, 26]:
		for key: String in facilities:
			var f_info: Dictionary = facilities[key]
			var fr: Rect2 = f_info.get("rect", Rect2())
			var eave_y := float(f_info.get("eave_y", fr.position.y + fr.size.y * 0.45))
			if fr.has_area() and pos.x >= fr.position.x - 4.0 and pos.x <= fr.end.x + 4.0 and absf(pos.y - eave_y) <= 9.0:
				for si in 10:
					_push_particle({
						"pos": pos + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-2.0, 2.0)),
						"vel": Vector2(_rng.randf_range(-14.0, 14.0) + cur_wind * 18.0, _rng.randf_range(-8.0, 8.0)),
						"gravity": 34.0,
						"life": 0.0,
						"max_life": _rng.randf_range(0.55, 1.05),
						"size": 2.0 if si % 2 == 0 else 1.5,
						"col": Color("f4fbff") if si % 3 != 0 else Color("bfe2f5"),
						"sway": 5.0,
						"phase": float(si),
						"glow": si % 4 == 0,
					})
				_wake()
				return "wind_chime"
	var inside_facility := false
	for key: String in facilities:
		var fr: Rect2 = facilities[key].get("rect", Rect2())
		if fr.has_area() and fr.has_point(pos):
			inside_facility = true
			break
	if not inside_facility and wet_lv >= 0.28 and pos.y >= maxf(SKY_SAFE_TOP + 24.0, size.y * 0.72):
		_ripples.append({"pos": pos, "life": 0.0, "max_life": 0.75, "radius": 13.0})
		for di in 5:
			_push_particle({
				"pos": pos + Vector2(_rng.randf_range(-3.0, 3.0), 0.0),
				"vel": Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-26.0, -14.0)),
				"gravity": 58.0,
				"life": 0.0,
				"max_life": _rng.randf_range(0.35, 0.55),
				"size": 1.6,
				"col": Color("c7e6f5"),
				"sway": 0.0,
				"phase": 0.0,
				"glow": false,
			})
		_wake()
		return "water"
	# 4. Active festival / special-event open sky -> launch bespoke interactive spectacle!
	var occ := String(ctx.get("occ", ""))
	if inside_facility:
		return ""
	if not occ.is_empty():
		return _spawn_festival_sky_toy(pos, occ)
	# 5. Open-sky gentle wind/petal/mist swirl on breezy or sunlit-mist days
	if absf(cur_wind) >= 0.22 or w_id in [18, 25]:
		var swirl_col := Color("f8d6a8") if w_id == 25 else (Color("f8bfd0") if s_idx == 0 else (Color("e38446") if s_idx == 2 else Color("d8ead6")))
		var dir := 1.0 if cur_wind >= 0.0 else -1.0
		for wi in 6:
			_push_particle({
				"pos": pos + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-5.0, 5.0)),
				"vel": Vector2(dir * _rng.randf_range(16.0, 32.0), _rng.randf_range(-10.0, 6.0)),
				"gravity": 6.0,
				"life": 0.0,
				"max_life": _rng.randf_range(0.95, 1.55),
				"size": 2.0,
				"col": swirl_col,
				"sway": 7.0,
				"phase": float(wi) * 1.1,
				"glow": w_id == 25 and wi % 2 == 0,
			})
		_wake()
		return "wind_chime"
	return ""


func _spawn_festival_sky_toy(pos: Vector2, occ: String) -> String:
	var safe_y := clampf(pos.y, SKY_SAFE_TOP + 10.0, maxf(SKY_SAFE_TOP + 14.0, size.y * 0.72))
	var pt := Vector2(pos.x, safe_y)
	match occ:
		"summer_matsuri", "new_years_eve":
			var pal: Array[Color] = [Color("ff5e4d"), Color("ffde6b"), Color("7ce8ff"), Color("ff92b6"), Color("9ef58c")]
			var c1: Color = pal[_rng.randi_range(0, pal.size() - 1)]
			var c2: Color = pal[_rng.randi_range(0, pal.size() - 1)]
			_flashes.append({"pos": pt, "radius": 24.0, "col": c1, "life": 0.0, "max_life": 0.55})
			for ri in 14:
				var ang := TAU * float(ri) / 14.0 + _rng.randf_range(-0.08, 0.08)
				var spd := _rng.randf_range(26.0, 42.0)
				_push_particle({
					"pos": pt, "vel": Vector2(cos(ang), sin(ang)) * spd, "gravity": 22.0,
					"life": 0.0, "max_life": _rng.randf_range(0.75, 1.15), "size": 2.2,
					"col": c1 if ri % 2 == 0 else c2, "sway": 0.0, "phase": 0.0, "glow": ri % 3 == 0,
				})
			_wake()
			return "festival_firework_crackle"
		"lantern_night":
			_lanterns.append({
				"pos": pt,
				"vel_y": _rng.randf_range(-16.0, -11.0),
				"phase": _rng.randf_range(0.0, TAU),
				"life": 0.0,
				"max_life": 4.2,
			})
			_flashes.append({"pos": pt, "radius": 14.0, "col": Color("ffc35c"), "life": 0.0, "max_life": 0.45})
			_wake()
			return "festival_lantern_whoosh"
		"hanami":
			for pi in 12:
				_push_particle({
					"pos": pt + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-6.0, 6.0)),
					"vel": Vector2(_rng.randf_range(-18.0, 24.0), _rng.randf_range(-12.0, 10.0)),
					"gravity": 9.0, "life": 0.0, "max_life": _rng.randf_range(1.3, 2.0), "size": 2.2,
					"col": Color("ffbfd0") if pi % 2 == 0 else Color("fff0f5"), "sway": 6.5, "phase": float(pi), "glow": false,
				})
			_wake()
			return "festival_kagura_bell"
		"tanabata", "starlight_watch":
			_meteors.append({
				"start": pt,
				"vel": Vector2(_rng.randf_range(88.0, 124.0), _rng.randf_range(26.0, 42.0)),
				"col": Color("9be0ff") if _rng.randf() < 0.5 else Color("ffe89c"),
				"life": 0.0,
				"max_life": 0.65,
			})
			_wake()
			return "festival_star_chime"
		"christmas":
			var cols: Array[Color] = [Color("ffe680"), Color("ff6654"), Color("eef8ff")]
			for ci in 12:
				var ang := TAU * float(ci) / 12.0
				_push_particle({
					"pos": pt, "vel": Vector2(cos(ang), sin(ang)) * _rng.randf_range(14.0, 26.0), "gravity": 10.0,
					"life": 0.0, "max_life": _rng.randf_range(1.0, 1.5), "size": 2.0,
					"col": cols[ci % 3], "sway": 4.0, "phase": float(ci), "glow": ci % 2 == 0,
				})
			_wake()
			return "festival_sleigh_bell"
		"halloween":
			_flashes.append({"pos": pt, "radius": 18.0, "col": Color("7ce8d6"), "life": 0.0, "max_life": 0.55})
			for wi in 8:
				var ang := TAU * float(wi) / 8.0
				_push_particle({
					"pos": pt, "vel": Vector2(cos(ang) * 18.0, sin(ang) * 14.0 - 10.0), "gravity": -4.0,
					"life": 0.0, "max_life": _rng.randf_range(1.0, 1.6), "size": 2.2,
					"col": Color("ff922e") if wi % 2 == 0 else Color("6be8d4"), "sway": 8.0, "phase": float(wi), "glow": true,
				})
			_wake()
			return "festival_night_owl"
		_:
			_flashes.append({"pos": pt, "radius": 18.0, "col": GOLD_HI, "life": 0.0, "max_life": 0.50})
			for gi in 10:
				var ang := TAU * float(gi) / 10.0
				_push_particle({
					"pos": pt, "vel": Vector2(cos(ang), sin(ang)) * _rng.randf_range(16.0, 30.0), "gravity": 16.0,
					"life": 0.0, "max_life": _rng.randf_range(0.9, 1.4), "size": 2.0,
					"col": GOLD_HI if gi % 3 != 0 else VERMILION.lightened(0.20), "sway": 4.0, "phase": float(gi), "glow": gi % 2 == 0,
				})
			_wake()
			return UIAudio.ritual_cue_for(occ)


func _process(delta: float) -> void:
	if not MotionGuard.visible(self) or not motion_enabled:
		set_process(false)
		return
	var dt := minf(delta, 0.05)
	var i := _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p.life = float(p.life) + dt
		if float(p.life) >= float(p.max_life):
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p.vel
			vel.y += float(p.gravity) * dt
			var pos: Vector2 = p.pos
			pos += vel * dt
			var sw := float(p.sway)
			if sw > 0.0:
				pos.x += sin(float(p.life) * 5.0 + float(p.phase)) * sw * dt
			p.vel = vel
			p.pos = pos
		i -= 1

	var f := _flashes.size() - 1
	while f >= 0:
		var fl: Dictionary = _flashes[f]
		fl.life = float(fl.life) + dt
		if float(fl.life) >= float(fl.max_life):
			_flashes.remove_at(f)
		f -= 1

	var l := _lanterns.size() - 1
	while l >= 0:
		var ln: Dictionary = _lanterns[l]
		ln.life = float(ln.life) + dt
		if float(ln.life) >= float(ln.max_life):
			_lanterns.remove_at(l)
		else:
			var pos: Vector2 = ln.pos
			pos.y += float(ln.vel_y) * dt
			pos.x += sin(float(ln.life) * 2.2 + float(ln.phase)) * 6.5 * dt
			ln.pos = pos
		l -= 1

	var m := _meteors.size() - 1
	while m >= 0:
		var mt: Dictionary = _meteors[m]
		mt.life = float(mt.life) + dt
		if float(mt.life) >= float(mt.max_life):
			_meteors.remove_at(m)
		m -= 1

	var rp := _ripples.size() - 1
	while rp >= 0:
		var rip: Dictionary = _ripples[rp]
		rip.life = float(rip.life) + dt
		if float(rip.life) >= float(rip.max_life):
			_ripples.remove_at(rp)
		rp -= 1

	if not _critters.is_empty() and is_visible_in_tree():
		_eco_clock += dt
		for cr: Dictionary in _critters:
			var kind := String(cr.get("kind", ""))
			var pos: Vector2 = cr.pos
			var dir := float(cr.dir)
			var spd := float(cr.speed)
			var ph := float(cr.phase)
			if kind == "swallow":
				pos.x += dir * spd * dt
				pos.y += sin(_eco_clock * 3.4 + ph) * 10.0 * dt
			elif kind == "butterfly":
				pos.x += dir * spd * dt + sin(_eco_clock * 2.2 + ph) * 6.0 * dt
				pos.y += cos(_eco_clock * 4.5 + ph) * 8.0 * dt
			else:
				pos.x += dir * spd * dt
				pos.y += sin(_eco_clock * 5.0 + ph) * 5.0 * dt
			if pos.x > size.x + 12.0:
				pos.x = -10.0
			elif pos.x < -12.0:
				pos.x = size.x + 10.0
			pos.y = clampf(pos.y, SKY_SAFE_TOP + 6.0, maxf(SKY_SAFE_TOP + 12.0, size.y - 20.0))
			cr.pos = pos

	if active_count() == 0 and _critters.is_empty():
		set_process(false)
		queue_redraw()
		return
	if _redraw_clock.step(dt):
		queue_redraw()


func _draw() -> void:
	for fl: Dictionary in _flashes:
		var u := clampf(float(fl.life) / maxf(0.01, float(fl.max_life)), 0.0, 1.0)
		var a := (1.0 - u) * (1.0 - u) * 0.42
		var col: Color = fl.col
		var rad := float(fl.radius) * (0.45 + 0.55 * ease(u, 0.4))
		draw_circle(fl.pos, rad, Color(col.r, col.g, col.b, a * 0.45))
		draw_circle(fl.pos, rad * 0.52, Color(col.r, col.g, col.b, a))

	for ln: Dictionary in _lanterns:
		var u := clampf(float(ln.life) / maxf(0.01, float(ln.max_life)), 0.0, 1.0)
		var a := sin(u * PI)
		var pt: Vector2 = ln.pos
		if pt.y < SKY_SAFE_TOP:
			continue
		draw_circle(pt, 9.0, Color(1.0, 0.72, 0.28, a * 0.26))
		draw_rect(Rect2(roundf(pt.x - 2.0), roundf(pt.y - 2.5), 4.0, 5.0), Color(1.0, 0.80, 0.38, a * 0.96))
		draw_rect(Rect2(roundf(pt.x - 1.0), roundf(pt.y - 1.0), 2.0, 2.5), Color(1.0, 0.97, 0.86, a))

	for mt: Dictionary in _meteors:
		var u := clampf(float(mt.life) / maxf(0.01, float(mt.max_life)), 0.0, 1.0)
		var head: Vector2 = Vector2(mt.start) + Vector2(mt.vel) * float(mt.life)
		var tail := head - Vector2(mt.vel).normalized() * 20.0
		var a := sin(u * PI)
		var col: Color = mt.col
		if head.y >= SKY_SAFE_TOP:
			draw_line(head, tail, Color(col.r, col.g, col.b, a * 0.85), 1.5)
			draw_circle(head, 4.5, Color(col.r, col.g, col.b, a * 0.35))
			draw_rect(Rect2(roundf(head.x - 1.0), roundf(head.y - 1.0), 2.2, 2.2), Color(1.0, 0.99, 0.92, a))

	var use_batch := is_instance_valid(_particle_batch)
	if use_batch:
		_particle_batch.begin()
	for p: Dictionary in _particles:
		var pos: Vector2 = p.pos
		if pos.y < SKY_SAFE_TOP:
			continue
		var u := clampf(float(p.life) / maxf(0.01, float(p.max_life)), 0.0, 1.0)
		var a := sin(minf(u * 4.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.55, 1.0, u))
		var col: Color = p.col
		var c := Color(col.r, col.g, col.b, a)
		if bool(p.get("heart", false)):
			var hx := roundf(pos.x)
			var hy := roundf(pos.y)
			if use_batch:
				_particle_batch.push_quad(Vector2(hx - 1.0, hy), Vector2(2.0, 2.0), c)
				_particle_batch.push_quad(Vector2(hx + 2.0, hy), Vector2(2.0, 2.0), c)
				_particle_batch.push_quad(Vector2(hx + 0.5, hy + 1.0), Vector2(3.0, 2.0), c)
				_particle_batch.push_quad(Vector2(hx + 0.5, hy + 2.5), Vector2(1.0, 1.0), c)
			else:
				draw_rect(Rect2(hx - 2.0, hy - 1.0, 2.0, 2.0), c)
				draw_rect(Rect2(hx + 1.0, hy - 1.0, 2.0, 2.0), c)
				draw_rect(Rect2(hx - 1.0, hy, 3.0, 2.0), c)
				draw_rect(Rect2(hx, hy + 2.0, 1.0, 1.0), c)
			continue
		var sz := float(p.size)
		if bool(p.get("glow", false)):
			draw_circle(pos, sz * 2.2, Color(col.r, col.g, col.b, a * 0.24))
		if use_batch:
			_particle_batch.push_quad(Vector2(roundf(pos.x) + sz * 0.5, roundf(pos.y) + sz * 0.5), Vector2(sz, sz), c)
		else:
			draw_rect(Rect2(roundf(pos.x), roundf(pos.y), sz, sz), c)
	if use_batch:
		_particle_batch.commit()

	for rip: Dictionary in _ripples:
		var u := clampf(float(rip.life) / maxf(0.01, float(rip.max_life)), 0.0, 1.0)
		var a := (1.0 - u) * 0.55
		var rad := 2.0 + u * float(rip.radius)
		var pt: Vector2 = rip.pos
		draw_arc(pt, rad, 0.0, TAU, 16, Color(0.84, 0.94, 1.0, a), 1.0)
		if u > 0.22:
			draw_arc(pt, maxf(1.5, rad * 0.58), 0.0, TAU, 12, Color(0.92, 0.98, 1.0, a * 0.65), 1.0)

	for cr: Dictionary in _critters:
		var pt: Vector2 = cr.pos
		if pt.y < SKY_SAFE_TOP:
			continue
		var kind := String(cr.kind)
		var flap := sin(_eco_clock * (11.0 if kind == "swallow" else 9.0) + float(cr.phase))
		var rx := roundf(pt.x)
		var ry := roundf(pt.y)
		if kind == "swallow":
			var body_c := Color("243144")
			draw_rect(Rect2(rx - 1.0, ry, 3.0, 1.5), body_c)
			var wy := -1.5 if flap >= 0.0 else 1.5
			draw_rect(Rect2(rx - 2.5, ry + wy, 2.0, 1.0), body_c)
			draw_rect(Rect2(rx + 1.5, ry + wy, 2.0, 1.0), body_c)
			draw_rect(Rect2(rx, ry + 1.0, 1.5, 1.0), Color("e8edf2"))
		elif kind == "butterfly":
			var wing_c := Color("f7df8c") if int(cr.phase) % 2 == 0 else Color("f7cfd9")
			var w_h := 2.0 if flap >= 0.0 else 1.0
			draw_rect(Rect2(rx - 2.0, ry - w_h, 2.0, w_h), wing_c)
			draw_rect(Rect2(rx + 1.0, ry - w_h, 2.0, w_h), wing_c)
			draw_rect(Rect2(rx, ry, 1.0, 1.5), Color("4a3b2c"))
		else:
			# Autumn vermilion dragonfly
			draw_rect(Rect2(rx - 2.0, ry, 4.0, 1.0), Color("c4472e"))
			var wy := -1.0 if flap >= 0.0 else 1.0
			draw_rect(Rect2(rx - 1.0, ry + wy, 3.0, 1.0), Color(0.92, 0.96, 1.0, 0.72))


# ---------------------------------------------------------------------------
# 4-Tier Camp Growth & Achievement Ornaments (Desktop CampDock)
# ---------------------------------------------------------------------------
static func _tint(col: Color, dl: Vector3) -> Color:
	var c := col
	if dl.y > 0.05:
		c = c.lerp(Color(c.r * 1.08, c.g * 0.88, c.b * 0.72, c.a), dl.y * 0.30)
	if dl.x > 0.05:
		c = c.lerp(Color(c.r * 0.44, c.g * 0.50, c.b * 0.66, c.a), dl.x * 0.70)
	return c


static func draw_dock_growth_ornaments(canvas: CanvasItem, ctx: Dictionary, tier: int) -> void:
	if tier <= 0:
		return
	var layouts: Dictionary = ctx.get("facilities", {})
	var camp_l: Dictionary = layouts.get("camp", {})
	var pvp_l: Dictionary = layouts.get("pvp", {})
	var ach_l: Dictionary = layouts.get("achievements", {})
	var cr: Rect2 = camp_l.get("rect", Rect2())
	if cr.size.x < 24.0:
		return
	var gy := float(camp_l.get("ground_y", cr.end.y))
	var eave_y := float(camp_l.get("eave_y", cr.position.y + cr.size.y * 0.56))
	var dl: Vector3 = ctx.get("daylight", Vector3.ZERO)
	var night_air: float = float(ctx.get("night_air", 0.0))
	var season: int = clampi(int(ctx.get("season", 0)), 0, 3)
	var sway: float = float(ctx.get("sway", 0.0))

	# Tier 1: Paired carved mossy stone lanterns flanking HQ steps
	var stone := _tint(Color("8a857a"), dl)
	var stone_hi := _tint(Color("aba598"), dl)
	for lx in [roundf(cr.position.x - 10.0), roundf(cr.end.x + 8.0)]:
		canvas.draw_rect(Rect2(lx - 2.5, gy - 1.5, 5.0, 1.5), INK)
		canvas.draw_rect(Rect2(lx - 1.0, gy - 7.5, 2.0, 6.0), stone)
		canvas.draw_rect(Rect2(lx - 2.5, gy - 9.5, 5.0, 2.0), stone_hi)
		var g := 0.25 + 0.65 * night_air
		canvas.draw_circle(Vector2(lx, gy - 7.0), 5.5, Color(1.0, 0.82, 0.42, g * 0.22))
		canvas.draw_rect(Rect2(lx - 1.0, gy - 7.5, 2.0, 2.0), Color(1.0, 0.90, 0.58, 0.55 + 0.45 * g))

	# Tier 2: Seasonal wooden planters along courtyard road + miniature ema rack by Achievements
	if tier >= 2:
		var wood := _tint(Color("5d432e"), dl)
		var leaf := _tint([Color("5e8554"), Color("3e6c49"), Color("87653e"), Color("425e52")][season], dl)
		var bloom := _tint([Color("f4a6bc"), Color("78b6e6"), Color("d96b38"), Color("d44640")][season], dl)
		for px in [roundf(cr.position.x - 22.0), roundf(cr.end.x + 20.0)]:
			canvas.draw_rect(Rect2(px - 4.0, gy - 4.0, 8.0, 4.0), INK)
			canvas.draw_rect(Rect2(px - 3.0, gy - 3.0, 6.0, 2.5), wood)
			canvas.draw_rect(Rect2(px - 3.5, gy - 6.5, 7.0, 3.0), leaf)
			canvas.draw_rect(Rect2(px - 2.0, gy - 7.5, 2.0, 2.0), bloom)
			canvas.draw_rect(Rect2(px + 1.0, gy - 6.5, 1.8, 1.8), bloom)
		var ar: Rect2 = ach_l.get("rect", Rect2())
		if ar.size.x > 16.0:
			var ex := roundf(ar.position.x - 10.0)
			var agy := float(ach_l.get("ground_y", gy))
			canvas.draw_rect(Rect2(ex - 4.0, agy - 9.0, 8.0, 1.5), wood)
			canvas.draw_rect(Rect2(ex - 3.5, agy - 8.0, 1.2, 8.0), wood)
			canvas.draw_rect(Rect2(ex + 2.3, agy - 8.0, 1.2, 8.0), wood)
			for ei in 3:
				canvas.draw_rect(Rect2(ex - 2.0 + float(ei) * 2.0, agy - 7.0, 1.5, 2.2), _tint(Color("ead9b4"), dl))

	# Tier 3: Twin guild honor war pennants fluttering beside HQ & Dojo
	if tier >= 3:
		var pole_c := _tint(Color("4e3826"), dl)
		var anchors: Array[Array] = [
			[roundf(cr.position.x - 4.0), gy, Color("b83c2e")],
			[roundf(cr.end.x + 3.0), gy, Color("3c5e8a")],
		]
		var pr: Rect2 = pvp_l.get("rect", Rect2())
		if pr.size.x > 16.0:
			anchors.append([roundf(pr.position.x - 6.0), float(pvp_l.get("ground_y", gy)), Color("b83c2e")])
		for item: Array in anchors:
			var bx := float(item[0])
			var by := float(item[1])
			var bc := _tint(item[2], dl)
			var wv := clampf(sway * 0.45, -2.5, 2.5)
			canvas.draw_rect(Rect2(bx, by - 18.0, 1.5, 18.0), pole_c)
			canvas.draw_rect(Rect2(bx - 0.5, by - 19.0, 2.5, 1.5), _tint(GOLD_HI, dl))
			canvas.draw_rect(Rect2(bx + 1.5, by - 17.0, 4.5, 9.0), bc)
			canvas.draw_rect(Rect2(bx + 2.0 + wv * 0.35, by - 8.0, 3.5, 3.0), bc.darkened(0.12))
			canvas.draw_rect(Rect2(bx + 2.5, by - 14.5, 2.2, 2.2), _tint(GOLD_HI, dl))

	# Tier 4: Gilded hexagonal palace lanterns hanging under HQ eaves with warm gold night glow
	if tier >= 4:
		var lg := 0.38 + 0.58 * night_air
		for hx in [roundf(cr.position.x + 12.0), roundf(cr.end.x - 12.0)]:
			var hy := roundf(eave_y + 2.0)
			canvas.draw_circle(Vector2(hx, hy + 3.5), 10.5, Color(1.0, 0.84, 0.44, lg * 0.30))
			canvas.draw_rect(Rect2(hx - 2.5, hy, 5.0, 1.2), _tint(GOLD, dl))
			canvas.draw_rect(Rect2(hx - 2.5, hy + 1.0, 5.0, 5.5), INK)
			canvas.draw_rect(Rect2(hx - 2.0, hy + 1.5, 4.0, 4.5), Color("ffdf82"))
			canvas.draw_rect(Rect2(hx - 1.0, hy + 2.2, 2.0, 3.0), Color("fff7d6"))
			canvas.draw_rect(Rect2(hx - 2.0, hy + 6.5, 4.0, 1.2), _tint(GOLD, dl))
			canvas.draw_rect(Rect2(hx - 0.5, hy + 7.5, 1.0, 2.2), VERMILION)


# ---------------------------------------------------------------------------
# 4-Tier Camp Growth & Achievement Ornaments (Camp Management Courtyard)
# ---------------------------------------------------------------------------
static func draw_courtyard_growth_ornaments(
	canvas: CanvasItem,
	s: Vector2,
	h_y: float,
	dl: Vector3,
	season: int,
	t: float,
	tier: int
) -> void:
	if tier <= 0 or s.x < 200.0:
		return
	var night_air := clampf(dl.x * 0.85 + dl.y * 0.45, 0.0, 1.0)
	var stone := _tint(Color("8a857a"), dl)
	var stone_hi := _tint(Color("b2ac9e"), dl)

	# Tier 1: Carved courtyard stone lanterns beside compound terrace path
	for frac in [0.16, 0.84]:
		var lx := roundf(s.x * frac)
		var ly := roundf(h_y + 18.0)
		canvas.draw_rect(Rect2(lx - 6.0, ly - 3.0, 12.0, 3.0), INK)
		canvas.draw_rect(Rect2(lx - 3.0, ly - 17.0, 6.0, 14.0), stone)
		canvas.draw_rect(Rect2(lx - 7.0, ly - 23.0, 14.0, 4.0), stone_hi)
		var g := 0.25 + 0.65 * night_air
		canvas.draw_circle(Vector2(lx, ly - 15.0), 18.0, Color(1.0, 0.82, 0.42, g * 0.24))
		canvas.draw_rect(Rect2(lx - 3.0, ly - 18.0, 6.0, 5.0), Color(1.0, 0.90, 0.58, 0.55 + 0.45 * g))

	# Tier 2: Seasonal courtyard flower planters along compound wall base
	if tier >= 2:
		var wood := _tint(Color("5d432e"), dl)
		var leaf := _tint([Color("5e8554"), Color("3e6c49"), Color("87653e"), Color("425e52")][season], dl)
		var bloom := _tint([Color("f4a6bc"), Color("78b6e6"), Color("d96b38"), Color("d44640")][season], dl)
		for frac in [0.24, 0.76]:
			var px := roundf(s.x * frac)
			var py := roundf(h_y + 12.0)
			canvas.draw_rect(Rect2(px - 10.0, py - 8.0, 20.0, 8.0), INK)
			canvas.draw_rect(Rect2(px - 8.0, py - 6.0, 16.0, 5.0), wood)
			canvas.draw_rect(Rect2(px - 10.0, py - 14.0, 20.0, 7.0), leaf)
			canvas.draw_rect(Rect2(px - 6.0, py - 16.0, 4.0, 4.0), bloom)
			canvas.draw_rect(Rect2(px + 2.0, py - 15.0, 4.0, 4.0), bloom)

	# Tier 3: Tall swaying guild honor banners along compound wall corners
	if tier >= 3:
		var pole := _tint(Color("4e3826"), dl)
		var wave := sin(t * 2.4) * 3.0
		for pair in [[0.11, Color("b83c2e")], [0.89, Color("3c5e8a")]]:
			var bx := roundf(s.x * float(pair[0]))
			var by := roundf(h_y + 10.0)
			var bc := _tint(pair[1], dl)
			canvas.draw_rect(Rect2(bx, by - 46.0, 3.0, 46.0), pole)
			canvas.draw_rect(Rect2(bx - 1.0, by - 49.0, 5.0, 3.0), _tint(GOLD_HI, dl))
			canvas.draw_rect(Rect2(bx + 3.0, by - 44.0, 11.0, 22.0), bc)
			canvas.draw_rect(Rect2(bx + 4.0 + wave * 0.4, by - 22.0, 9.0, 8.0), bc.darkened(0.12))
			canvas.draw_rect(Rect2(bx + 6.0, by - 37.0, 5.0, 5.0), _tint(GOLD_HI, dl))

	# Tier 4: Glowing gilded hexagonal courtyard pole-lanterns flanking the estate terrace
	if tier >= 4:
		var lg := 0.36 + 0.58 * night_air
		var pole := _tint(Color("422e20"), dl)
		for frac in [0.31, 0.69]:
			var gx := roundf(s.x * frac)
			var gy := roundf(h_y + 14.0)
			canvas.draw_rect(Rect2(gx - 1.5, gy - 32.0, 3.0, 32.0), pole)
			canvas.draw_rect(Rect2(gx - 5.0, gy - 33.0, 10.0, 2.0), _tint(GOLD, dl))
			canvas.draw_circle(Vector2(gx, gy - 25.0), 22.0, Color(1.0, 0.84, 0.44, lg * 0.30))
			canvas.draw_rect(Rect2(gx - 5.0, gy - 31.0, 10.0, 12.0), INK)
			canvas.draw_rect(Rect2(gx - 4.0, gy - 30.0, 8.0, 10.0), Color("ffe084"))
			canvas.draw_rect(Rect2(gx - 2.0, gy - 28.0, 4.0, 6.0), Color("fff8dc"))
			canvas.draw_rect(Rect2(gx - 4.0, gy - 19.0, 8.0, 2.0), _tint(GOLD, dl))
			canvas.draw_rect(Rect2(gx - 1.0, gy - 17.0, 2.0, 5.0), VERMILION)
