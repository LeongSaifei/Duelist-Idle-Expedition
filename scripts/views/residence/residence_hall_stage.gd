@tool
extends "res://scripts/views/shared/interior_stage_base.gd"
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Immersive full-canvas Japanese Residence Interior Stage ("居所室内大厅"):
## - Pure-code 560x350 procedural 3-floor Machiya inn interior (2x integer pixel scale on 1120x700)
##   with shader-driven daylight/dusk/night beams, radial lantern pools & climate harmony
## - Up to 10 standing animated pixel characters per floor (5x2 staggered rows)
##   with lower floors prioritizing recruited members and upper floors showing remaining heroes
## - Idle-scale locked click reactions & body-only action selection across all 50 Human roles
## - Smooth synchronized selection transition (camera focus, tatami seal pulse, drawer slide)
## - Clickable physical wooden Box-Staircase ("箱阶梯") + smooth vertical floor transitions
## - Dedicated Level-Up ("LV UP!") & Forge celebration VFX right on the standing character

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal character_clicked(visual_id: String)
signal empty_clicked
signal floor_changed(floor_index: int, floor_count: int)
signal prop_interacted(kind: String)
signal feedback_audio_requested(kind: String)

const Contract = preload("res://scripts/contracts/residence_contract.gd")
const CharacterPreview = preload("res://scripts/views/shared/pixel_actor.gd")
const InteriorArt = preload("res://scripts/views/residence/residence_interior_art.gd")
const InteriorShader = preload("res://assets/ui/shaders/residence_interior.gdshader")
const ActorLitShader = preload("res://assets/ui/shaders/residence_actor_lit.gdshader")
const ActorShadowShader = preload("res://assets/ui/shaders/residence_actor_shadow.gdshader")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE
const ZABUTON_OWNED: Texture2D = preload("res://assets/ui/samurai/residence/zabuton_owned.png")
const ZABUTON_GUEST: Texture2D = preload("res://assets/ui/samurai/residence/zabuton_guest.png")

const SLOTS_PER_FLOOR := Contract.SLOTS_PER_FLOOR
const UNIFORM_HERO_ZOOM := Contract.UNIFORM_HERO_ZOOM # Yields exact 2.0x integer pixel scale on front row (matching 560x350 -> 1120x700 2x room art)
static var FLOOR_NUMERALS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/residence_ui.json").data["residence_hall_stage.floor_numerals"])
static var FLOOR_ROOMS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/residence_ui.json").data["residence_hall_stage.floor_rooms"])
static var FLOOR_TITLES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/residence_ui.json").data["residence_hall_stage.floor_titles"])

const REACTION_PREFERRED := [
	"attack1", "attack", "attack2", "attack3", "attack_bow", "attack4",
	"cast", "dash", "flagplant", "block", "parry", "pounce", "step_dash",
	"shield", "drink_potion", "drink", "heal", "toss", "silence_cast",
	"time_rewind", "trap_place", "fire_wave", "shurikenthrow", "shadowstep",
]
const REACTION_EXCLUDED := [
	"idle", "death", "dead", "die", "hurt", "hit", "hit_white_silhouette",
	"arrow_move", "arrow_static", "spear", "spear_move", "orb_move", "orb_explode",
	"bolt_move", "shell_move", "shell_explode", "bottle_move", "bottle_impact",
	"dart_move", "bombmove", "bombexplode", "vanish",
	"jump", "fall", "run", "run_fast", "runfast", "walk", "move",
	"going_up", "going_down", "hover", "float", "crouch", "slide", "roll", "smoke",
]

const INK := Color("241b15")
const WOOD_DEEP := Color("3b291c")
const WOOD_DARK := Color("563c29")
const WOOD_MID := Color("7a573b")
const WOOD_WARM := Color("9c704a")
const WOOD_HI := Color("bc8f63")
const VERMILION := Color("a83f2e")
const VERMILION_HI := Color("cc5640")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8d")
const LOCKED_TINT := Color(0.62, 0.67, 0.74, 0.88)
const BACK_ROW_DEPTH_TINT := Color(0.87, 0.85, 0.82, 1.0)

var motion_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var season := 0
var moon_phase := 0.5
var rain_rate := 0.0
var snow_rate := 0.0
var wind := 0.0
var elapsed := 0.0

var library: RefCounted
var floors: Array = [] # Array of {"title": String, "is_owned_floor": bool, "entries": Array[Dictionary]}
var current_floor := 0
var show_unrecruited_guests := false
var unlocked_floors := 1
var next_floor_camp := -1
var selected_visual := ""
var hovered_visual := ""
var hovered_stairs := "" # "up" | "down" | ""
var hovered_plaque := false
var drawer_open := false
var _last_wheel_ms := 0
var drawer_width := 0.0
var _target_drawer_width := 0.0

# Synchronized selection focus & seal pulse transition state (0..1)
var _selection_t := 0.0
var _focus_nx := 0.42
var _focus_ny := 0.72
var _seal_pulse := 0.0
var _focus_tween: Tween
var _fallback_drawer_tween: Tween

# Vertical floor-climb slide transition (-1..1 normalized offset)
var _floor_slide := 0.0
var _slide_tween: Tween
var last_floor_direction := 0 # +1 up, -1 down
var last_floor_change_manual := true
var _reaction_cursor: Dictionary = {} # visual_id -> int
var _select_bounce_vid := ""
var _select_bounce := 0.0

# Scene layers: RoomBackdrop (shader) -> FloorMarkers -> ActorCastShadows -> StandingActors (6) -> HallVfxOverlay
var _backdrop: TextureRect
var _backdrop_material: ShaderMaterial
var _markers_layer: Control
var _shadows_layer: Control
var _shadow_material: ShaderMaterial
var _actors_host: Control
var _back_plates_layer: Control
var _actor_nodes: Array[Control] = []
var _actor_materials: Array[ShaderMaterial] = []
var _actor_hover_t: Dictionary = {} # visual_id -> float (0..1 smooth hover spring)
var _actor_hop_y: Dictionary = {} # visual_id -> float (ground offset during celebration jump)
var _actor_hit_rects: Dictionary = {} # visual_id -> Rect2
var _actor_foot_points: Dictionary = {} # visual_id -> Vector2
var _actor_col_pitch: Dictionary = {} # visual_id -> float (nearest same-row horizontal pitch)
var _actor_is_back: Dictionary = {} # visual_id -> bool
var _actor_entries: Dictionary = {} # visual_id -> Dictionary
var _stair_up_rect := Rect2()
var _stair_down_rect := Rect2()
var _last_mouse_pos := Vector2(-1.0, -1.0)
var _vfx_overlay: Control

# Active Level-Up / Forge celebration effects (supports overlapping & rapid clicks!)
var _celebrations: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

# Lightweight tactile room-prop easter egg state (zero popups!)
var hovered_prop := "" # "hibachi" | "katana" | "censer" | "lantern_0" | "lantern_1" | ""
var _lantern_angle: Array[float] = [0.0, 0.0]
var _lantern_vel: Array[float] = [0.0, 0.0]
var _hibachi_flare := 0.0
var _katana_gleam := 0.0
var _prop_wisps: Array[Dictionary] = []

# Circadian & weather in-place living rhythm (pure view state, zero auto audio, zero save mutations)
var _actor_life: Dictionary = {} # visual_id -> {"state": String, "flip": bool, "turn_left": float, "wake_t": float, "zzz_cd": float}
var _life_emotes: Array[Dictionary] = [] # [{"visual_id": String, "kind": String, "life": float, "max_life": float, "phase": float}]
var _life_next_tick := 4.5


func _ready() -> void:
	configure_stage()
	_rng.seed = 202611

	_backdrop = make_backdrop("RoomBackdrop", InteriorShader)
	_backdrop_material = _backdrop.material as ShaderMaterial
	add_child(_backdrop)

	_markers_layer = make_overlay("FloorMarkers", _draw_floor_markers)
	add_child(_markers_layer)

	_shadows_layer = Control.new()
	_shadows_layer.name = "ActorCastShadows"
	_shadows_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shadows_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadows_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow_material = ShaderMaterial.new()
	_shadow_material.shader = ActorShadowShader
	_shadows_layer.material = _shadow_material
	_shadows_layer.draw.connect(_draw_actor_cast_shadows)
	add_child(_shadows_layer)

	_actors_host = Control.new()
	_actors_host.name = "StandingActors"
	_actors_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_actors_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_actors_host)

	for i in range(SLOTS_PER_FLOOR):
		var preview: Control = CharacterPreview.new()
		preview.name = "FloorSlot%d" % i
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.clip_contents = false
		preview.preserve_relative_size = true
		preview.focus_idle_camera = true
		preview.keep_idle_scale = true
		preview.ground_ratio = 0.88
		preview.scale_step = 0.25
		preview.visible = false
		var lit_mat := ShaderMaterial.new()
		lit_mat.shader = ActorLitShader
		preview.actor.material = lit_mat
		preview.actor.animation_finished.connect(_on_slot_animation_finished.bind(preview))
		preview.actor.frame_changed.connect(_on_slot_frame_changed.bind(i))
		_actors_host.add_child(preview)
		_actor_nodes.append(preview)
		_actor_materials.append(lit_mat)

	# Mid-depth layer positioned between back-row and front-row actors so resting back-row nameplates never paste over front-row faces!
	_back_plates_layer = Control.new()
	_back_plates_layer.name = "BackRowNameplates"
	_back_plates_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_plates_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_plates_layer.draw.connect(_draw_back_row_nameplates)
	_actors_host.add_child(_back_plates_layer)

	# Foreground VFX overlay drawn ON TOP of standing actors (sparkles, LV UP banner, chamfered nameplates)
	_vfx_overlay = Control.new()
	_vfx_overlay.name = "HallVfxOverlay"
	_vfx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vfx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_overlay.draw.connect(_draw_foreground_overlay)
	add_child(_vfx_overlay)

	resized.connect(_layout_floor_actors)
	mouse_exited.connect(_on_mouse_exited)
	MotionGuard.bind(self, _sync_stage_motion)


func _sync_stage_motion() -> void:
	MotionGuard.sync(self, not Engine.is_editor_hint() and motion_enabled)
	if MotionGuard.visible(self):
		_sync_backdrop_uniforms()
		_redraw_all()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_stage_motion()
	for node in _actor_nodes:
		node.set_motion_enabled(enabled)
	if not enabled:
		if _slide_tween != null:
			_slide_tween.kill()
			_slide_tween = null
		if _focus_tween != null:
			_focus_tween.kill()
			_focus_tween = null
		if _fallback_drawer_tween != null:
			_fallback_drawer_tween.kill()
			_fallback_drawer_tween = null
		_floor_slide = 0.0
		drawer_width = _target_drawer_width
		_selection_t = 1.0 if drawer_open else 0.0
		_seal_pulse = 1.0 if drawer_open else 0.0
		var sel_slot := _slot_norm_for_visual(selected_visual)
		if sel_slot.x > 0.0:
			_focus_nx = sel_slot.x
			_focus_ny = sel_slot.y
		_particles.clear()
		_reset_living_rhythm()
		for c in _celebrations:
			c.time = minf(float(c.time), 0.35)
		_layout_floor_actors()
		_redraw_all()
	else:
		_sync_backdrop_uniforms()


func set_environment(new_daylight: Vector3, new_season := 0, level := 1, new_moon_phase := -1.0, new_rain := -1.0, new_snow := -1.0, new_wind := 0.0) -> void:
	var was_night := day_bucket(daylight, 0.52, 0.42) == 2
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	camp_level = clampi(level, 1, 39)
	if new_moon_phase >= 0.0:
		moon_phase = fposmod(new_moon_phase, 1.0)
	if new_rain >= 0.0:
		rain_rate = clampf(new_rain, 0.0, 1.0)
	if new_snow >= 0.0:
		snow_rate = clampf(new_snow, 0.0, 1.0)
	wind = clampf(new_wind, -1.0, 1.0)
	if was_night and day_bucket(daylight, 0.52, 0.42) != 2:
		_wake_all_dozers()
	_sync_backdrop_texture()
	_sync_backdrop_uniforms()
	_sync_actor_lighting()
	_redraw_all()


func begin_drawer_transition(is_open: bool, target_width: float) -> void:
	drawer_open = is_open
	_target_drawer_width = target_width if is_open else 0.0
	if is_open:
		if not selected_visual.is_empty():
			wake_visual(selected_visual, false)
		_trigger_focus_pulse(selected_visual, true)


func set_drawer_transition(t: float, target_width: float, is_open: bool) -> void:
	drawer_open = is_open
	_target_drawer_width = target_width if is_open else 0.0
	_selection_t = clampf(t, 0.0, 1.0)
	drawer_width = target_width * _selection_t
	_layout_floor_actors()
	_redraw_all()


func set_drawer_inset(is_open: bool, target_width: float, animate := true) -> void:
	drawer_open = is_open
	_target_drawer_width = target_width if is_open else 0.0
	if _fallback_drawer_tween != null:
		_fallback_drawer_tween.kill()
		_fallback_drawer_tween = null
	var target_t := 1.0 if is_open else 0.0
	if animate and motion_enabled and is_inside_tree():
		if is_open:
			_trigger_focus_pulse(selected_visual, true)
		_fallback_drawer_tween = TweenSlots.restart_tween(self, &"fallback_drawer_tween").set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_fallback_drawer_tween.tween_method(func(val: float):
			_selection_t = val
			drawer_width = target_width * val
			_layout_floor_actors()
			_redraw_all(), _selection_t, target_t, 0.17)
	else:
		_selection_t = target_t
		drawer_width = _target_drawer_width
		_seal_pulse = target_t
		var sel_slot := _slot_norm_for_visual(selected_visual)
		if sel_slot.x > 0.0:
			_focus_nx = sel_slot.x
			_focus_ny = sel_slot.y
		_layout_floor_actors()
		_redraw_all()


static func _floor_numeral(floor_idx: int) -> String:
	if floor_idx >= 0 and floor_idx < FLOOR_NUMERALS.size():
		return FLOOR_NUMERALS[floor_idx]
	if floor_idx >= 10 and floor_idx < 19:
		return GameText.residence_ui("residence_hall_stage.floor_numeral") + FLOOR_NUMERALS[floor_idx - 10]
	return str(floor_idx + 1)


static func _floor_title_for(floor_idx: int) -> String:
	var room: String = FLOOR_ROOMS[floor_idx] if floor_idx >= 0 and floor_idx < FLOOR_ROOMS.size() else GameText.residence_ui("residence_hall_stage.floor_title_for")
	return GameText.residence_ui("residence_hall_stage.floor_title_for_2") % [_floor_numeral(floor_idx), room]


func present_roster(source_library: RefCounted, owned_entries: Array, other_entries: Array = [], selected_id := "", unlocked_floor_count := -1, next_unlock_camp := -1) -> void:
	library = source_library
	selected_visual = selected_id
	floors.clear()
	next_floor_camp = next_unlock_camp

	# Residence defaults to displaying recruited members only, with floor count gated by camp level
	# (10 slots/floor, scaling seamlessly up to 50 heroes / 5 floors when ROSTER_LIMIT expands).
	var needed_owned_floors := maxi(1, int(ceil(float(owned_entries.size()) / float(SLOTS_PER_FLOOR))))
	unlocked_floors = unlocked_floor_count if unlocked_floor_count > 0 else needed_owned_floors
	var owned_floor_count := maxi(unlocked_floors, needed_owned_floors)
	for fi in range(owned_floor_count):
		var start_idx := fi * SLOTS_PER_FLOOR
		var slice: Array = owned_entries.slice(start_idx, mini(start_idx + SLOTS_PER_FLOOR, owned_entries.size())) if start_idx < owned_entries.size() else []
		floors.append({"title": _floor_title_for(fi), "is_owned_floor": true, "entries": slice})

	# Optional opt-in catalog guest floors remain supported via show_unrecruited_guests when explicitly enabled.
	if show_unrecruited_guests and not other_entries.is_empty():
		var idx2 := 0
		while idx2 < other_entries.size():
			var slice2 := other_entries.slice(idx2, mini(idx2 + SLOTS_PER_FLOOR, other_entries.size()))
			var f_idx2 := floors.size()
			floors.append({"title": _floor_title_for(f_idx2), "is_owned_floor": false, "entries": slice2})
			idx2 += SLOTS_PER_FLOOR

	var prev_floor := current_floor
	current_floor = clampi(current_floor, 0, maxi(0, floors.size() - 1))
	var floor_clamped := current_floor != prev_floor
	if floor_clamped:
		last_floor_direction = -1 if current_floor < prev_floor else 1
		_last_mouse_pos = Vector2(-1.0, -1.0)
		hovered_visual = ""
		hovered_stairs = ""
		hovered_prop = ""
		hovered_plaque = false
		_celebrations.clear()
		_particles.clear()
		_prop_wisps.clear()
		_reset_living_rhythm()
		_floor_slide = 0.0
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	_sync_floor_actors()
	_layout_floor_actors()
	if floor_clamped:
		floor_changed.emit(current_floor, floors.size())
	_redraw_all()


func floor_count() -> int:
	return maxi(1, floors.size())


func get_stage_state() -> Dictionary:
	var life_summary: Dictionary = {}
	for vid in _actor_foot_points:
		var vid_s := String(vid)
		life_summary[vid_s] = get_actor_life_state(vid_s)
	return {
		"current_floor": current_floor,
		"floor_count": floor_count(),
		"unlocked_floors": unlocked_floors,
		"next_floor_camp": next_floor_camp,
		"drawer_open": drawer_open,
		"motion_enabled": motion_enabled,
		"selected_visual": selected_visual,
		"hovered_visual": hovered_visual,
		"visible_visuals": ordered_floor_visuals(),
		"life_states": life_summary,
		"active_emotes": _life_emotes.size(),
	}


func get_actor_life_state(visual_id: String) -> String:
	if _actor_life.has(visual_id):
		return String(_actor_life[visual_id].get("state", Contract.LIFE_STATE_IDLE))
	return Contract.LIFE_STATE_IDLE


func active_life_emote_count() -> int:
	return _life_emotes.size()


func _reset_living_rhythm() -> void:
	_actor_life.clear()
	_life_emotes.clear()
	_life_next_tick = 4.5
	for node in _actor_nodes:
		if is_instance_valid(node) and is_instance_valid(node.actor):
			node.actor.speed_scale = 1.0
			node.actor.scale.x = absf(float(node.actor.scale.x))


func _wake_all_dozers() -> void:
	var woke_any := false
	for vid in _actor_life.keys():
		if String(_actor_life[vid].get("state", "")) == Contract.LIFE_STATE_DOZE:
			wake_visual(String(vid), false)
			woke_any = true
	if woke_any:
		_layout_floor_actors()


func wake_visual(visual_id: String, playful := true) -> bool:
	if visual_id.is_empty():
		return false
	var st: Dictionary = _actor_life.get(visual_id, {})
	var was_dozing := String(st.get("state", Contract.LIFE_STATE_IDLE)) == Contract.LIFE_STATE_DOZE
	var had_pose := was_dozing or bool(st.get("flip", false)) or float(st.get("turn_left", 0.0)) > 0.0
	if not had_pose:
		return false
	st["state"] = Contract.LIFE_STATE_IDLE
	st["flip"] = false
	st["turn_left"] = 0.0
	st["zzz_cd"] = 0.0
	if playful and was_dozing and motion_enabled:
		st["wake_t"] = float(Contract.MOTION.life_wake_sec)
	_actor_life[visual_id] = st
	for i in range(_life_emotes.size() - 1, -1, -1):
		if String(_life_emotes[i].visual_id) == visual_id and String(_life_emotes[i].kind) == Contract.EMOTE_ZZZ:
			_life_emotes.remove_at(i)
	if playful and was_dozing and motion_enabled:
		_spawn_life_emote(visual_id, Contract.EMOTE_SPARK, 1.15, true)
	var node := _actor_for_visual(visual_id)
	if node != null:
		_sync_actor_life_pose(node, visual_id)
	_sync_actor_lighting()
	_redraw_all()
	return was_dozing


func _spawn_life_emote(visual_id: String, kind: String, duration := -1.0, force := false) -> void:
	if not motion_enabled or visual_id.is_empty() or not Contract.is_valid_emote(kind):
		return
	for i in range(_life_emotes.size() - 1, -1, -1):
		if String(_life_emotes[i].visual_id) == visual_id:
			_life_emotes.remove_at(i)
	var max_n := int(Contract.MOTION.life_max_emotes)
	if _life_emotes.size() >= max_n:
		if force:
			_life_emotes.remove_at(0)
		else:
			return
	var dur := duration if duration > 0.0 else float(Contract.MOTION.life_emote_sec)
	_life_emotes.append({
		"visual_id": visual_id,
		"kind": kind,
		"life": 0.0,
		"max_life": dur,
		"phase": _rng.randf_range(0.0, TAU),
	})


func _has_celebration_for(visual_id: String) -> bool:
	for c in _celebrations:
		if String(c.visual_id) == visual_id:
			return true
	return false


func _sync_actor_life_pose(node: Control, visual_id: String) -> void:
	if node == null or not is_instance_valid(node) or not is_instance_valid(node.actor):
		return
	var st: Dictionary = _actor_life.get(visual_id, {})
	var want_flip := motion_enabled and bool(st.get("flip", false)) and not (drawer_open and visual_id == selected_visual)
	var sx_abs: float = absf(float(node.actor.scale.x))
	node.actor.scale.x = -sx_abs if want_flip else sx_abs
	var is_dozing := motion_enabled and String(st.get("state", "")) == Contract.LIFE_STATE_DOZE and not (drawer_open and visual_id == selected_visual)
	var on_default := library == null or String(node.action) == String(library.default_action(visual_id))
	node.actor.speed_scale = float(Contract.MOTION.life_doze_speed_scale) if (is_dozing and on_default) else 1.0


func trigger_life_beat(target_vid := "") -> String:
	if not motion_enabled or current_floor < 0 or current_floor >= floors.size():
		return ""
	var entries: Array = floors[current_floor].entries
	if entries.is_empty():
		return ""
	var candidates: Array[String] = []
	for e in entries:
		var vid := String(e.get("visual_id", ""))
		if vid.is_empty() or not bool(e.get("owned", false)) or not String(e.get("state", "")).is_empty():
			continue
		if drawer_open and vid == selected_visual:
			continue
		if _has_celebration_for(vid):
			continue
		if not target_vid.is_empty() and vid != target_vid:
			continue
		candidates.append(vid)
	if candidates.is_empty():
		return ""
	var chosen := candidates[_rng.randi_range(0, candidates.size() - 1)]
	var hall_w := _active_hall_width()
	var fp: Vector2 = _actor_foot_points.get(chosen, Vector2(hall_w * 0.5, size.y * 0.8))
	var nx := fp.x / maxf(1.0, hall_w)
	var db := day_bucket(daylight, 0.52, 0.42)
	var is_snowing := snow_rate >= 0.15
	var is_raining := rain_rate >= 0.15
	var near_hibachi := current_floor == 0 and nx >= 0.56
	var st: Dictionary = _actor_life.get(chosen, {
		"state": Contract.LIFE_STATE_IDLE,
		"flip": false,
		"turn_left": 0.0,
		"wake_t": 0.0,
		"zzz_cd": 0.0,
	})
	var hold_t := float(Contract.MOTION.life_turn_hold_sec)

	if db == 2:
		if is_snowing and near_hibachi and _rng.randf() < 0.55:
			st["state"] = Contract.LIFE_STATE_GAZE
			st["flip"] = false
			st["turn_left"] = hold_t
			_actor_life[chosen] = st
			_spawn_life_emote(chosen, Contract.EMOTE_EMBER)
		else:
			var doze_count := 0
			for k in _actor_life:
				if String(_actor_life[k].get("state", "")) == Contract.LIFE_STATE_DOZE:
					doze_count += 1
			var max_dozers := maxi(1, int(ceil(float(candidates.size()) * 0.5)))
			if String(st.get("state", "")) == Contract.LIFE_STATE_DOZE or doze_count < max_dozers or not target_vid.is_empty():
				st["state"] = Contract.LIFE_STATE_DOZE
				st["flip"] = false
				st["turn_left"] = 0.0
				st["zzz_cd"] = _rng.randf_range(5.5, 9.0)
				_actor_life[chosen] = st
				_spawn_life_emote(chosen, Contract.EMOTE_ZZZ, 3.8)
			else:
				st["state"] = Contract.LIFE_STATE_GAZE
				st["flip"] = nx > 0.48
				st["turn_left"] = hold_t
				_actor_life[chosen] = st
				if is_snowing:
					_spawn_life_emote(chosen, Contract.EMOTE_SNOW)
				elif is_raining:
					_spawn_life_emote(chosen, Contract.EMOTE_RAIN)
	elif is_snowing or is_raining:
		st["state"] = Contract.LIFE_STATE_GAZE
		if near_hibachi and (is_snowing or _rng.randf() < 0.45):
			st["flip"] = false
			st["turn_left"] = hold_t
			_actor_life[chosen] = st
			_spawn_life_emote(chosen, Contract.EMOTE_EMBER)
		else:
			st["flip"] = nx > 0.48
			st["turn_left"] = hold_t
			_actor_life[chosen] = st
			_spawn_life_emote(chosen, Contract.EMOTE_SNOW if is_snowing else Contract.EMOTE_RAIN)
	elif db == 1:
		st["state"] = Contract.LIFE_STATE_TEA
		st["flip"] = nx > 0.50
		st["turn_left"] = hold_t
		_actor_life[chosen] = st
		_spawn_life_emote(chosen, Contract.EMOTE_TEA)
	else:
		var acts := choose_reaction_actions(chosen)
		if not acts.is_empty() and (_rng.randf() < 0.65 or not target_vid.is_empty()):
			st["state"] = Contract.LIFE_STATE_DRILL
			st["flip"] = false
			st["turn_left"] = 0.0
			_actor_life[chosen] = st
			play_reaction(chosen, true)
			_spawn_life_emote(chosen, Contract.EMOTE_SPARK, 2.2)
		else:
			st["state"] = Contract.LIFE_STATE_GAZE
			st["flip"] = nx > 0.48
			st["turn_left"] = hold_t
			_actor_life[chosen] = st
			_spawn_life_emote(chosen, Contract.EMOTE_SPARK, 2.0)

	var node := _actor_for_visual(chosen)
	if node != null:
		if String(st.get("state", "")) == Contract.LIFE_STATE_DOZE and library != null:
			var def_act := String(library.default_action(chosen))
			if String(node.action) != def_act:
				node.play_action(def_act)
		_sync_actor_life_pose(node, chosen)
	_sync_actor_lighting()
	_redraw_all()
	return chosen


func _celebration_hop_y(ct: float) -> float:
	var dip_t := float(Contract.MOTION.hop_dip_sec)
	var arc_t := float(Contract.MOTION.hop_arc_sec)
	var settle_t := float(Contract.MOTION.hop_settle_sec)
	var peak := float(Contract.MOTION.hop_height_px)
	if ct < dip_t:
		return sin((ct / dip_t) * PI) * 2.0
	if ct < arc_t:
		var u := (ct - dip_t) / maxf(0.01, arc_t - dip_t)
		return -sin(u * PI) * peak
	if ct < settle_t:
		var s := (ct - arc_t) / maxf(0.01, settle_t - arc_t)
		return sin(s * PI) * 1.5
	return 0.0


func floor_info(index: int) -> Dictionary:
	if index >= 0 and index < floors.size():
		return floors[index]
	return {"title": _floor_title_for(0), "is_owned_floor": true, "entries": []}


func floor_plaque_text(index := -1) -> String:
	var idx := current_floor if index < 0 else index
	var info := floor_info(idx)
	var title := String(info.get("title", _floor_title_for(idx)))
	return title if bool(info.get("is_owned_floor", false)) else GameText.residence_ui("residence_hall_stage.floor_plaque_text") % title


func floor_of_visual(visual_id: String) -> int:
	for fi in range(floors.size()):
		for entry in floors[fi].entries:
			if String(entry.visual_id) == visual_id:
				return fi
	return -1


func focus_visual(visual_id: String, animate := true) -> void:
	selected_visual = visual_id
	var target := floor_of_visual(visual_id)
	if target >= 0 and target != current_floor:
		go_to_floor(target, animate, false)
	if not visual_id.is_empty():
		wake_visual(visual_id, false)
	_trigger_focus_pulse(visual_id, animate)
	_redraw_all()


func _trigger_focus_pulse(visual_id: String, animate: bool) -> void:
	var target_norm := _slot_norm_for_visual(visual_id)
	if target_norm.x <= 0.0:
		target_norm = Vector2(0.42, 0.72)
	if _focus_tween != null:
		_focus_tween.kill()
		_focus_tween = null
	if animate and motion_enabled and is_inside_tree():
		_seal_pulse = 0.0
		if not visual_id.is_empty():
			_select_bounce_vid = visual_id
			_select_bounce = 1.0
		_focus_tween = TweenSlots.restart_tween(self, &"focus_tween").set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_focus_tween.tween_property(self, "_focus_nx", target_norm.x, float(Contract.MOTION.focus_pan_sec))
		_focus_tween.parallel().tween_property(self, "_focus_ny", target_norm.y, float(Contract.MOTION.focus_pan_sec))
		_focus_tween.parallel().tween_property(self, "_seal_pulse", 1.0, float(Contract.MOTION.seal_pulse_sec))
		_focus_tween.parallel().tween_method(_on_focus_tween_step, 0.0, 1.0, float(Contract.MOTION.seal_pulse_sec))
	else:
		_focus_nx = target_norm.x
		_focus_ny = target_norm.y
		_seal_pulse = 1.0 if drawer_open else 0.0
		_layout_floor_actors()
		_redraw_all()


func _on_focus_tween_step(_step: float) -> void:
	_layout_floor_actors()
	_redraw_all()


func _entry_norm_height(entry: Dictionary) -> float:
	if library == null:
		return 0.0
	var vid := String(entry.get("visual_id", ""))
	if vid.is_empty():
		return 0.0
	var b: Rect2 = library.bounds(vid, library.default_action(vid))
	if not b.has_area():
		return 0.0
	return b.size.y / maxf(0.1, library.pixel_density(vid))


func _ordered_entry_indices(entries: Array, formation: Array[Dictionary]) -> Array[int]:
	var entry_count := entries.size()
	var ordered: Array[int] = []
	var back_count := 0
	for slot in formation:
		if bool(slot.is_back):
			back_count += 1
	if back_count <= 0 or entry_count <= back_count:
		for i in range(entry_count):
			ordered.append(i)
		return ordered
	# Natural group-photo ordering: place the tallest sprites in the back row and shorter sprites in front,
	# preserving original relative order within each row so heroes never obscure back-row companions or nameplates.
	var scored: Array[Dictionary] = []
	for i in range(entry_count):
		scored.append({"idx": i, "h": _entry_norm_height(entries[i])})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a.h), float(b.h)):
			return float(a.h) > float(b.h)
		return int(a.idx) < int(b.idx))
	var back_set := {}
	for k in range(mini(back_count, scored.size())):
		back_set[int(scored[k].idx)] = true
	var back_indices: Array[int] = []
	var front_indices: Array[int] = []
	for i in range(entry_count):
		if back_set.has(i):
			back_indices.append(i)
		else:
			front_indices.append(i)
	ordered.append_array(back_indices)
	ordered.append_array(front_indices)
	return ordered


func _slot_norm_for_visual(visual_id: String) -> Vector2:
	if visual_id.is_empty() or current_floor < 0 or current_floor >= floors.size():
		return Vector2.ZERO
	var entries: Array = floors[current_floor].entries
	var formation := _slot_formation(entries.size())
	var ordered_indices := _ordered_entry_indices(entries, formation)
	for draw_idx in range(mini(entries.size(), formation.size())):
		var entry_idx: int = ordered_indices[draw_idx]
		if entry_idx >= 0 and entry_idx < entries.size() and String(entries[entry_idx].visual_id) == visual_id:
			var slot: Dictionary = formation[draw_idx]
			return Vector2(float(slot.nx), float(slot.ny))
	return Vector2.ZERO


func go_to_floor(target_index: int, animate := true, user_initiated := true) -> void:
	if floors.is_empty():
		return
	var clamped := clampi(target_index, 0, floors.size() - 1)
	if clamped == current_floor:
		return
	var going_up := clamped > current_floor
	last_floor_direction = 1 if going_up else -1
	last_floor_change_manual = user_initiated
	current_floor = clamped
	_last_mouse_pos = Vector2(-1.0, -1.0)
	hovered_visual = ""
	hovered_stairs = ""
	hovered_prop = ""
	hovered_plaque = false
	_actor_hover_t.clear()
	_reset_living_rhythm()
	_celebrations.clear()
	_particles.clear()
	_prop_wisps.clear()
	_hibachi_flare = 0.0
	_katana_gleam = 0.0
	_lantern_angle = [0.0, 0.0]
	_lantern_vel = [0.0, 0.0]
	_select_bounce = 0.0
	_select_bounce_vid = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_sync_floor_actors()
	if animate and motion_enabled and is_inside_tree():
		if _slide_tween != null:
			_slide_tween.kill()
		# Climbing UP makes the new upper room slide down into view from above!
		_floor_slide = -1.0 if going_up else 1.0
		_layout_floor_actors()
		_slide_tween = TweenSlots.restart_tween(self, &"slide_tween").set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_method(_set_floor_slide, _floor_slide, 0.0, float(Contract.MOTION.floor_slide_sec))
	else:
		_floor_slide = 0.0
		_layout_floor_actors()
	floor_changed.emit(current_floor, floors.size())
	_redraw_all()


func _set_floor_slide(val: float) -> void:
	_floor_slide = val
	_layout_floor_actors()
	_redraw_all()


func choose_reaction_actions(visual_id: String) -> Array[String]:
	var out: Array[String] = []
	if library == null:
		return out
	var frames: SpriteFrames = library.frames(visual_id)
	var default_act := String(library.default_action(visual_id))
	if frames != null:
		for cand in REACTION_PREFERRED:
			var cname := String(cand)
			if cname != default_act and frames.has_animation(cname) and not frames.get_animation_loop(cname) and not out.has(cname):
				out.append(cname)
	var entries: Array = library.entries.get(visual_id, {}).get("animations", [])
	for e in entries:
		var aname := String(e.name)
		if aname != default_act and aname not in REACTION_EXCLUDED and not out.has(aname):
			if frames == null or not frames.has_animation(aname) or not frames.get_animation_loop(aname):
				out.append(aname)
	return out


func choose_reaction_action(visual_id: String) -> String:
	var actions := choose_reaction_actions(visual_id)
	return actions[0] if not actions.is_empty() else ""


func play_reaction(visual_id: String, cycle := true) -> void:
	if not motion_enabled or library == null:
		return
	var node := _actor_for_visual(visual_id)
	if node == null:
		return
	var actions := choose_reaction_actions(visual_id)
	if actions.is_empty():
		return
	var idx := 0
	if cycle and actions.size() > 1:
		idx = int(_reaction_cursor.get(visual_id, 0)) % actions.size()
		_reaction_cursor[visual_id] = idx + 1
	node.play_action(actions[idx])
	var slot_i := _actor_nodes.find(node)
	if slot_i >= 0:
		_sync_slot_frame_uv(slot_i)
	if is_instance_valid(_shadows_layer):
		_shadows_layer.queue_redraw()


func _on_slot_animation_finished(node: Control) -> void:
	if not is_instance_valid(node) or library == null or node.visual_id.is_empty():
		return
	var vid := String(node.visual_id)
	if _actor_life.has(vid) and String(_actor_life[vid].get("state", "")) == Contract.LIFE_STATE_DRILL:
		_actor_life[vid]["state"] = Contract.LIFE_STATE_IDLE
	var default_act := String(library.default_action(vid))
	if String(node.action) != default_act:
		node.play_action(default_act)
		_sync_actor_life_pose(node, vid)
		var slot_i := _actor_nodes.find(node)
		if slot_i >= 0:
			_sync_slot_frame_uv(slot_i)
		if is_instance_valid(_shadows_layer):
			_shadows_layer.queue_redraw()


func play_level_up_effect(visual_id: String, new_level: int, stat_summary := "") -> void:
	_trigger_celebration(visual_id, "level_up", GameText.residence_ui("residence_hall_stage.play_level_up_effect") % new_level, stat_summary)


func play_forge_effect(visual_id: String, new_gear: int, stat_summary := "") -> void:
	_trigger_celebration(visual_id, "forge", GameText.residence_ui("residence_hall_stage.play_forge_effect") % new_gear, stat_summary)


func play_recruit_effect(visual_id: String, hero_name := "") -> void:
	_trigger_celebration(visual_id, "level_up", GameText.residence_ui("residence_hall_stage.play_recruit_effect"), hero_name)


func _trigger_celebration(visual_id: String, kind: String, headline: String, subline: String) -> void:
	var target_floor := floor_of_visual(visual_id)
	if target_floor >= 0 and target_floor != current_floor:
		go_to_floor(target_floor, false, false)
	for i in range(_celebrations.size() - 1, -1, -1):
		if String(_celebrations[i].visual_id) == visual_id:
			_celebrations.remove_at(i)
	_celebrations.append({
		"visual_id": visual_id,
		"kind": kind,
		"headline": headline,
		"subline": subline,
		"time": 0.0,
		"duration": 0.95,
	})
	play_reaction(visual_id)
	if motion_enabled and _actor_foot_points.has(visual_id):
		var foot: Vector2 = _actor_foot_points[visual_id]
		var count := 24 if kind == "level_up" else 18
		for i in range(count):
			var angle := _rng.randf_range(0.0, TAU)
			var speed_x := cos(angle) * _rng.randf_range(16.0, 56.0)
			var speed_y := -_rng.randf_range(44.0, 128.0)
			var col := GOLD_HI if i % 3 == 0 else (VERMILION_HI if (kind == "level_up" and i % 3 == 1) else Color("ff9e42"))
			if kind == "forge" and i % 3 == 2:
				col = Color("dbe8f0")
			_particles.append({
				"pos": foot + Vector2(_rng.randf_range(-20.0, 20.0), _rng.randf_range(-12.0, 2.0)),
				"vel": Vector2(speed_x, speed_y),
				"life": 0.0,
				"max_life": _rng.randf_range(0.45, 0.88),
				"size": _rng.randf_range(2.5, 4.5),
				"color": col,
				"swirl": _rng.randf_range(-3.0, 3.0),
			})
	_redraw_all()


func has_active_celebration() -> bool:
	return not _celebrations.is_empty()


func _actor_for_visual(visual_id: String) -> Control:
	for node in _actor_nodes:
		if node.visible and node.visual_id == visual_id:
			return node
	return null


func _sync_floor_actors() -> void:
	_actor_entries.clear()
	if library == null or floors.is_empty():
		for node in _actor_nodes:
			node.visible = false
		return
	var entries: Array = floors[current_floor].entries
	var formation := _slot_formation(entries.size())
	var ordered_indices := _ordered_entry_indices(entries, formation)
	for draw_idx in range(SLOTS_PER_FLOOR):
		var node := _actor_nodes[draw_idx]
		if draw_idx < entries.size():
			var entry: Dictionary = entries[ordered_indices[draw_idx]]
			var vid := String(entry.visual_id)
			_actor_entries[vid] = entry
			if node.visual_id != vid:
				node.set_visual(library, vid)
				node.play_action(String(library.default_action(vid)))
			node.set_motion_enabled(motion_enabled)
			var state := String(entry.get("state", ""))
			node.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
			node.visible = true
		else:
			node.visible = false
	if not hovered_visual.is_empty() and not _actor_entries.has(hovered_visual):
		hovered_visual = ""


func _slot_formation(count: int) -> Array[Dictionary]:
	# Returns [{nx, ny, depth_scale, is_back}] for 1..6 characters in a compact, 3D-layered troupe formation:
	# - Up to 4 front-row heroes grouped cleanly across the center tatami mat;
	# - At most 2 back-row heroes stepped forward onto the mid-tatami (ny=0.705) between front-row gaps,
	#   dropping heads below shoji lattices, courtyard vista, Fuji round window, katana rack & staircase.
	var out: Array[Dictionary] = []
	var front_xs: Array[float] = []
	var back_xs: Array[float] = []
	var spread := _selection_t
	match clampi(count, 0, SLOTS_PER_FLOOR):
		1:
			front_xs = [lerpf(0.460, 0.500, spread)]
		2:
			front_xs = [lerpf(0.340, 0.340, spread), lerpf(0.580, 0.660, spread)]
		3:
			front_xs = [lerpf(0.265, 0.220, spread), lerpf(0.460, 0.500, spread), lerpf(0.655, 0.780, spread)]
		4:
			front_xs = [
				lerpf(0.210, 0.145, spread),
				lerpf(0.376, 0.382, spread),
				lerpf(0.542, 0.618, spread),
				lerpf(0.708, 0.855, spread),
			]
		5:
			front_xs = [lerpf(0.265, 0.220, spread), lerpf(0.460, 0.500, spread), lerpf(0.655, 0.780, spread)]
			back_xs = [lerpf(0.355, 0.340, spread), lerpf(0.565, 0.660, spread)]
		6:
			front_xs = [
				lerpf(0.210, 0.145, spread),
				lerpf(0.376, 0.382, spread),
				lerpf(0.542, 0.618, spread),
				lerpf(0.708, 0.855, spread),
			]
			back_xs = [lerpf(0.306, 0.275, spread), lerpf(0.614, 0.725, spread)]
	# Order back row FIRST so front-row actors naturally Z-sort in front of back-row actors!
	# Two-row troupe depth (back ny=0.680, front ny=0.818) keeps front-row nameplates cleanly above 1F strolling visiting neighbors.
	var front_ny := 0.818 if not back_xs.is_empty() else 0.775
	for bx in back_xs:
		out.append({"nx": bx, "ny": 0.680, "depth_scale": 0.86, "is_back": true})
	for fx in front_xs:
		out.append({"nx": fx, "ny": front_ny, "depth_scale": 1.02, "is_back": false})
	return out


func _active_hall_width() -> float:
	return maxf(320.0, size.x - drawer_width)


func _room_camera_rect() -> Rect2:
	# Preserve 1.6:1 square pixel aspect ratio (560x350) with gentle studio focus zoom & pan when selected!
	var zoom := 1.0 + 0.045 * _selection_t
	var room_h := maxf(350.0, size.y * zoom)
	var room_w := maxf(size.x * zoom, room_h * (560.0 / 350.0))
	var hall_w := _active_hall_width()
	var max_pan_x := maxf(0.0, room_w - hall_w)
	var max_pan_y := maxf(0.0, room_h - size.y)
	# Base left shift for drawer + gentle focus toward selected character's horizontal zone
	var target_pan_x := -(drawer_width * 0.26 + (_focus_nx - 0.42) * 110.0 * _selection_t)
	var pan_x := clampf(target_pan_x, -max_pan_x, 0.0)
	var focus_pan_y := clampf(-((_focus_ny - 0.72) * 28.0 * _selection_t + max_pan_y * 0.5 * _selection_t), -max_pan_y, 0.0)
	var pan_y := focus_pan_y + _floor_slide * size.y * 0.45
	return Rect2(roundf(pan_x), roundf(pan_y), roundf(room_w), roundf(room_h))


func _sync_backdrop_texture() -> void:
	if not is_instance_valid(_backdrop):
		return
	var tier := _tier()
	var db := day_bucket(daylight, 0.52, 0.42)
	var has_up := current_floor < floors.size() - 1
	var room_tex: ImageTexture = InteriorArt.get_room_texture(current_floor, tier, db, season, has_up, moon_phase)
	if _backdrop.texture != room_tex:
		_backdrop.texture = room_tex


func _layout_floor_actors() -> void:
	_actor_hit_rects.clear()
	_actor_foot_points.clear()
	_actor_col_pitch.clear()
	_actor_is_back.clear()
	_actor_hop_y.clear()
	if size.x < 40.0 or size.y < 40.0 or floors.is_empty():
		return
	var hall_w := _active_hall_width()
	var h := size.y
	var slide_y := _floor_slide * h * 0.45
	var room_r := _room_camera_rect()

	if is_instance_valid(_backdrop):
		_sync_backdrop_texture()
		_backdrop.position = room_r.position
		_backdrop.size = room_r.size
		_sync_backdrop_uniforms(room_r)

	# Compute staircase clickable rects aligned cleanly to the 560x350 pixel interior!
	var visible_hall := Rect2(0.0, 0.0, hall_w, h)
	var sx0 := room_r.position.x + room_r.size.x * (442.0 / 560.0)
	var sx1 := room_r.position.x + room_r.size.x * (552.0 / 560.0)
	var sy0 := room_r.position.y + room_r.size.y * (46.0 / 350.0)
	var sy1 := room_r.position.y + room_r.size.y * (320.0 / 350.0)
	var can_up := current_floor < floors.size() - 1 and drawer_width < 200.0
	var raw_up := Rect2(sx0, sy0, sx1 - sx0, sy1 - sy0).intersection(visible_hall)
	_stair_up_rect = raw_up if (can_up and raw_up.size.x >= 40.0 and raw_up.size.y >= 60.0) else Rect2()

	var dx0 := room_r.position.x + room_r.size.x * (2.0 / 560.0)
	var dx1 := room_r.position.x + room_r.size.x * (52.0 / 560.0)
	var dy0 := room_r.position.y + room_r.size.y * (70.0 / 350.0)
	var dy1 := room_r.position.y + room_r.size.y * (194.0 / 350.0)
	var can_down := current_floor > 0
	var raw_down := Rect2(dx0, dy0, dx1 - dx0, dy1 - dy0).intersection(visible_hall)
	_stair_down_rect = raw_down if (can_down and raw_down.size.x >= 20.0 and raw_down.size.y >= 48.0) else Rect2()

	var entries: Array = floors[current_floor].entries
	var formation := _slot_formation(entries.size())
	var cell_w := clampf(hall_w * 0.165, 106.0, 168.0)
	var cell_h := clampf(h * 0.31, 138.0, 204.0)

	# Place back row first in child order for proper painter's algorithm overlap!
	var ordered_indices := _ordered_entry_indices(entries, formation)
	var back_count := 0
	for slot in formation:
		if bool(slot.is_back):
			back_count += 1
	if is_instance_valid(_actors_host) and is_instance_valid(_back_plates_layer):
		_actors_host.move_child(_back_plates_layer, clampi(back_count, 0, _actors_host.get_child_count() - 1))
	var front_count := entries.size() - back_count
	var two_rows := back_count > 0 and front_count > 0
	var max_row_hit_h := maxf(28.0, h * 0.136 - 8.0)

	for draw_idx in range(SLOTS_PER_FLOOR):
		var node := _actor_nodes[draw_idx]
		if draw_idx >= entries.size():
			node.visible = false
			continue
		var entry_idx := ordered_indices[draw_idx]
		var entry: Dictionary = entries[entry_idx]
		var vid := String(entry.visual_id)
		var slot: Dictionary = formation[draw_idx]
		if node.visual_id != vid:
			node.set_visual(library, vid)
			node.play_action(String(library.default_action(vid)))
		var state := String(entry.get("state", ""))
		var is_back := bool(slot.is_back)
		node.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
		node.visible = true

		var depth_s := float(slot.depth_scale)
		var box_w := cell_w * depth_s
		var box_h := cell_h * depth_s
		var foot_x := hall_w * float(slot.nx)
		var foot_y := h * float(slot.ny) + slide_y

		# Elastic anticipation + buoyant arc + cushioned landing settle during level-up / forge celebration
		var hop_y := 0.0
		for c in _celebrations:
			if String(c.visual_id) == vid and motion_enabled:
				hop_y = _celebration_hop_y(float(c.time))
		if motion_enabled and _actor_life.has(vid):
			var wt := float(_actor_life[vid].get("wake_t", 0.0))
			if wt > 0.0:
				var wake_dur := maxf(0.05, float(Contract.MOTION.life_wake_sec))
				var wu := clampf(1.0 - wt / wake_dur, 0.0, 1.0)
				hop_y += -sin(wu * PI) * float(Contract.MOTION.life_wake_bounce_px)

		# Strict uniform category-wide ruler: preserve true relative sprite proportions across all heroes.
		node.zoom_ratio = UNIFORM_HERO_ZOOM
		node.position = Vector2(roundf(foot_x - box_w * 0.5), roundf(foot_y - box_h * node.ground_ratio + hop_y))
		node.size = Vector2(roundf(box_w), roundf(box_h))
		node.max_display_size = Vector2(roundf(box_w * 0.92), roundf(box_h * 0.88))
		node.arrange()
		_sync_actor_life_pose(node, vid)

		var min_dx := hall_w * 0.24
		for other_idx in range(mini(entries.size(), formation.size())):
			if other_idx == draw_idx:
				continue
			var other_slot: Dictionary = formation[other_idx]
			if bool(other_slot.is_back) == is_back:
				min_dx = minf(min_dx, absf(foot_x - hall_w * float(other_slot.nx)))

		var hit_w := minf(clampf(box_w * 0.60, 44.0, 96.0), maxf(32.0, min_dx - 4.0))
		var hit_h := clampf(box_h * 0.72, 28.0, 130.0)
		if two_rows:
			hit_h = minf(hit_h, max_row_hit_h)
		var hit_rect := Rect2(foot_x - hit_w * 0.5, foot_y - hit_h + 6.0, hit_w, hit_h)
		if _stair_up_rect.has_area():
			var max_end_x := _stair_up_rect.position.x - 4.0
			if hit_rect.end.x > max_end_x:
				if foot_x < max_end_x - 12.0:
					var clamped_w := minf(hit_w, (max_end_x - foot_x) * 2.0)
					hit_rect = Rect2(foot_x - clamped_w * 0.5, hit_rect.position.y, clamped_w, hit_h)
				else:
					hit_rect.size.x = maxf(24.0, max_end_x - hit_rect.position.x)
		if _stair_down_rect.has_area() and hit_rect.intersects(_stair_down_rect):
			var min_x := _stair_down_rect.end.x + 4.0
			if foot_x > min_x + 12.0:
				var clamped_w := minf(hit_rect.size.x, (foot_x - min_x) * 2.0)
				hit_rect = Rect2(foot_x - clamped_w * 0.5, hit_rect.position.y, clamped_w, hit_rect.size.y)
			elif hit_rect.end.y > _stair_down_rect.end.y + 8.0:
				var cut_top := _stair_down_rect.end.y + 4.0
				hit_rect.size.y = maxf(24.0, hit_rect.end.y - cut_top)
				hit_rect.position.y = cut_top
		_actor_hit_rects[vid] = hit_rect
		_actor_foot_points[vid] = Vector2(foot_x, foot_y)
		_actor_col_pitch[vid] = min_dx
		_actor_is_back[vid] = is_back
		_actor_hop_y[vid] = hop_y
	if _last_mouse_pos.x >= 0.0 and _last_mouse_pos.y >= 0.0 and _last_mouse_pos.x < hall_w:
		hovered_visual = _hit_test_actor(_last_mouse_pos)
		hovered_stairs = _hit_test_stairs(_last_mouse_pos) if hovered_visual.is_empty() else ""
		hovered_plaque = floors.size() > 1 and hovered_visual.is_empty() and hovered_stairs.is_empty() and wall_plaque_rect().has_point(_last_mouse_pos)
		hovered_prop = _hit_test_prop(_last_mouse_pos) if (hovered_visual.is_empty() and hovered_stairs.is_empty() and not hovered_plaque) else ""
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not hovered_visual.is_empty() or not hovered_stairs.is_empty() or hovered_plaque or not hovered_prop.is_empty()) else Control.CURSOR_ARROW
	elif _last_mouse_pos.x >= hall_w:
		hovered_visual = ""
		hovered_stairs = ""
		hovered_plaque = false
		hovered_prop = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
	if is_instance_valid(_actors_host):
		_actors_host.modulate.a = clampf(1.0 - absf(_floor_slide) * 0.42, 0.58, 1.0)
	if is_instance_valid(_shadows_layer):
		_shadows_layer.modulate.a = clampf(1.0 - absf(_floor_slide) * 0.65, 0.35, 1.0)
	_sync_actor_lighting()


func _sync_backdrop_uniforms(room_r := Rect2()) -> void:
	if _backdrop_material == null:
		return
	if room_r.size.x <= 0.0:
		room_r = _room_camera_rect()
	_backdrop_material.set_shader_parameter("floor_idx", float(clampi(current_floor, 0, 2)))
	_backdrop_material.set_shader_parameter("tier", float(_tier()))
	_backdrop_material.set_shader_parameter("has_up_stairs", 1.0 if current_floor < floors.size() - 1 else 0.0)
	_backdrop_material.set_shader_parameter("elapsed", elapsed)
	_backdrop_material.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
	_backdrop_material.set_shader_parameter("selection_strength", _selection_t)
	_backdrop_material.set_shader_parameter("hibachi_flare", _hibachi_flare)
	var focus_uv := Vector2(0.5, 0.70)
	if not selected_visual.is_empty() and _actor_foot_points.has(selected_visual) and room_r.size.x > 1.0 and room_r.size.y > 1.0:
		var fp: Vector2 = _actor_foot_points[selected_visual] - Vector2(0.0, 42.0)
		focus_uv = ((fp - room_r.position) / room_r.size).clamp(Vector2(0.05, 0.15), Vector2(0.95, 0.92))
	_backdrop_material.set_shader_parameter("focus_uv", focus_uv)


func _redraw_all() -> void:
	queue_redraw()
	if is_instance_valid(_markers_layer):
		_markers_layer.queue_redraw()
	if is_instance_valid(_shadows_layer):
		_shadows_layer.queue_redraw()
	if is_instance_valid(_back_plates_layer):
		_back_plates_layer.queue_redraw()
	if is_instance_valid(_vfx_overlay):
		_vfx_overlay.queue_redraw()


func _is_stage_active() -> bool:
	if not is_visible_in_tree():
		return false
	var win := get_window()
	return win == null or win.visible


func _process(delta: float) -> void:
	if not _is_stage_active():
		return
	var dt := minf(delta, 0.05)
	elapsed += dt
	if _select_bounce > 0.0:
		_select_bounce = maxf(0.0, _select_bounce - dt * float(Contract.MOTION.select_bounce_rate))
	# Smooth per-hero hover lantern glow & cushion spring
	var spring_step := dt * float(Contract.MOTION.hover_spring_rate)
	var hover_changed := false
	for vid in _actor_foot_points:
		var vid_s := String(vid)
		var target_h := 1.0 if vid_s == hovered_visual else 0.0
		var cur_h := float(_actor_hover_t.get(vid_s, 0.0))
		var next_h := target_h if not motion_enabled else move_toward(cur_h, target_h, spring_step)
		if not is_equal_approx(cur_h, next_h):
			_actor_hover_t[vid_s] = next_h
			hover_changed = true
	var need_layout := false
	for hy in _actor_hop_y.values():
		if not is_zero_approx(float(hy)):
			need_layout = true
			break

	var alive_celeb: Array[Dictionary] = []
	for c in _celebrations:
		c.time = float(c.time) + dt
		if float(c.time) < float(c.duration):
			alive_celeb.append(c)
			if float(c.time) < float(Contract.MOTION.hop_settle_sec) + 0.04:
				need_layout = true
	_celebrations = alive_celeb

	var alive_p: Array[Dictionary] = []
	for p in _particles:
		p.life = float(p.life) + dt
		if float(p.life) < float(p.max_life):
			var vel := Vector2(p.vel)
			vel.x += sin(elapsed * 9.0 + float(p.swirl)) * 22.0 * dt
			vel.y *= (1.0 - 0.8 * dt)
			p.vel = vel
			p.pos = Vector2(p.pos) + vel * dt
			alive_p.append(p)
	_particles = alive_p

	# Damped lantern pendulum & interactive prop decay
	if motion_enabled:
		for li in range(2):
			var acc := -28.0 * _lantern_angle[li] - 3.2 * _lantern_vel[li]
			_lantern_vel[li] += acc * dt
			_lantern_angle[li] += _lantern_vel[li] * dt
	_hibachi_flare = maxf(0.0, _hibachi_flare - dt * 1.35)
	_katana_gleam = maxf(0.0, _katana_gleam - dt * 2.1)
	var alive_w: Array[Dictionary] = []
	for w in _prop_wisps:
		w.life = float(w.life) + dt
		if float(w.life) < float(w.max_life):
			w.pos = Vector2(w.pos) + Vector2(sin(elapsed * 4.5 + float(w.phase)) * 10.0, float(w.vy)) * dt
			alive_w.append(w)
	_prop_wisps = alive_w

	# Circadian & weather in-place living rhythm (pure visual, zero auto audio)
	var life_changed := false
	if motion_enabled and absf(_floor_slide) <= 0.05:
		for vid_k in _actor_life.keys():
			var vid_s := String(vid_k)
			var st: Dictionary = _actor_life[vid_k]
			var tl := float(st.get("turn_left", 0.0))
			if tl > 0.0:
				tl = maxf(0.0, tl - dt)
				st["turn_left"] = tl
				if tl <= 0.0:
					st["flip"] = false
					if String(st.get("state", "")) in [Contract.LIFE_STATE_TEA, Contract.LIFE_STATE_GAZE]:
						st["state"] = Contract.LIFE_STATE_IDLE
					var node_t := _actor_for_visual(vid_s)
					if node_t != null:
						_sync_actor_life_pose(node_t, vid_s)
					life_changed = true
			var wt := float(st.get("wake_t", 0.0))
			if wt > 0.0:
				st["wake_t"] = maxf(0.0, wt - dt)
				need_layout = true
			if String(st.get("state", "")) == Contract.LIFE_STATE_DOZE and not (drawer_open and vid_s == selected_visual):
				var zcd := float(st.get("zzz_cd", 6.0)) - dt
				if zcd <= 0.0:
					st["zzz_cd"] = _rng.randf_range(6.5, 10.5)
					if not _has_celebration_for(vid_s):
						_spawn_life_emote(vid_s, Contract.EMOTE_ZZZ, 3.8)
				else:
					st["zzz_cd"] = zcd
			_actor_life[vid_k] = st
		_life_next_tick -= dt
		if _life_next_tick <= 0.0:
			_life_next_tick = _rng.randf_range(float(Contract.MOTION.life_tick_min_sec), float(Contract.MOTION.life_tick_max_sec))
			trigger_life_beat()
	var alive_e: Array[Dictionary] = []
	for em in _life_emotes:
		em.life = float(em.life) + dt
		if float(em.life) < float(em.max_life):
			alive_e.append(em)
	_life_emotes = alive_e

	if need_layout:
		_layout_floor_actors()
	elif hover_changed or life_changed:
		_sync_actor_lighting()
	if _backdrop_material != null:
		_backdrop_material.set_shader_parameter("elapsed", elapsed)
		_backdrop_material.set_shader_parameter("hibachi_flare", _hibachi_flare)
	_redraw_all()


func ordered_floor_visuals() -> Array[String]:
	var out: Array[String] = []
	if current_floor < 0 or current_floor >= floors.size():
		return out
	var entries: Array = floors[current_floor].entries
	var items: Array[Dictionary] = []
	for i in range(entries.size()):
		var vid := String(entries[i].get("visual_id", ""))
		if vid.is_empty():
			continue
		var fp: Vector2 = _actor_foot_points.get(vid, Vector2(float(i), 0.0))
		items.append({"vid": vid, "x": fp.x, "y": fp.y})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if absf(float(a.x) - float(b.x)) > 16.0:
			return float(a.x) < float(b.x)
		return float(a.y) < float(b.y))
	for item in items:
		out.append(String(item.vid))
	return out


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var pos: Vector2 = event.position
		_last_mouse_pos = pos
		var prev_hover := hovered_visual
		var prev_stair := hovered_stairs
		var prev_plaque := hovered_plaque
		var prev_prop := hovered_prop
		hovered_visual = _hit_test_actor(pos)
		hovered_stairs = _hit_test_stairs(pos) if hovered_visual.is_empty() else ""
		hovered_plaque = floors.size() > 1 and pos.x < _active_hall_width() and hovered_visual.is_empty() and hovered_stairs.is_empty() and wall_plaque_rect().has_point(pos)
		hovered_prop = _hit_test_prop(pos) if (hovered_visual.is_empty() and hovered_stairs.is_empty() and not hovered_plaque) else ""
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not hovered_visual.is_empty() or not hovered_stairs.is_empty() or hovered_plaque or not hovered_prop.is_empty()) else Control.CURSOR_ARROW
		if hovered_visual != prev_hover or hovered_stairs != prev_stair or hovered_plaque != prev_plaque or hovered_prop != prev_prop:
			var entered_target := (
				(hovered_visual != prev_hover and not hovered_visual.is_empty())
				or (hovered_stairs != prev_stair and not hovered_stairs.is_empty())
				or (hovered_plaque and not prev_plaque)
				or (hovered_prop != prev_prop and not hovered_prop.is_empty())
			)
			if entered_target and absf(_floor_slide) <= 0.05:
				feedback_audio_requested.emit("hall_hover")
			if hovered_visual != prev_hover:
				_sync_actor_depth_tints()
			_redraw_all()
	elif event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		_last_mouse_pos = pos
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if _wheel_ready():
				if current_floor < floors.size() - 1:
					go_to_floor(current_floor + 1, true)
				elif floors.size() > 1:
					feedback_audio_requested.emit("locked_thud")
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _wheel_ready():
				if current_floor > 0:
					go_to_floor(current_floor - 1, true)
				elif floors.size() > 1:
					feedback_audio_requested.emit("locked_thud")
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if floors.size() > 1 and pos.x < _active_hall_width() and wall_plaque_rect().has_point(pos):
				go_to_floor(posmod(current_floor - 1, floors.size()), true)
			else:
				empty_clicked.emit()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var click_pos: Vector2 = event.position
			var hit := _hit_test_actor(click_pos)
			if not hit.is_empty():
				wake_visual(hit, true)
				if motion_enabled:
					_select_bounce_vid = hit
					_select_bounce = 1.0
				play_reaction(hit)
				character_clicked.emit(hit)
				accept_event()
				return
			if _stair_up_rect.has_area() and _stair_up_rect.has_point(click_pos):
				go_to_floor(current_floor + 1, true)
				accept_event()
				return
			if _stair_down_rect.has_area() and _stair_down_rect.has_point(click_pos):
				go_to_floor(current_floor - 1, true)
				accept_event()
				return
			if floors.size() > 1 and click_pos.x < _active_hall_width() and wall_plaque_rect().has_point(click_pos):
				go_to_floor(posmod(current_floor + 1, floors.size()), true)
				accept_event()
				return
			var prop_hit := _hit_test_prop(click_pos)
			if not prop_hit.is_empty():
				_trigger_prop_interaction(prop_hit)
				accept_event()
				return
			empty_clicked.emit()


func _wheel_ready() -> bool:
	var now := Time.get_ticks_msec()
	if now - _last_wheel_ms < 185:
		return false
	_last_wheel_ms = now
	return true


func _prop_rect_screen(room_r: Rect2, px: float, py: float, pw: float, ph: float) -> Rect2:
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0
	return Rect2(room_r.position.x + px * sx, room_r.position.y + py * sy, pw * sx, ph * sy)


func _hit_test_prop(pos: Vector2) -> String:
	if pos.x < 0.0 or pos.y < 0.0 or pos.x >= _active_hall_width():
		return ""
	var room_r := _room_camera_rect()
	var lantern_xs: Array = [112.0, 408.0] if current_floor == 0 else ([184.0, 338.0] if current_floor == 1 else [156.0, 358.0])
	for i in range(lantern_xs.size()):
		var lr := _prop_rect_screen(room_r, float(lantern_xs[i]) - 14.0, 44.0, 28.0, 40.0)
		if lr.has_point(pos):
			return "lantern_%d" % i
	if current_floor == 0:
		if _prop_rect_screen(room_r, 392.0, 134.0, 44.0, 48.0).has_point(pos):
			return "hibachi"
		if _prop_rect_screen(room_r, 50.0, 132.0, 70.0, 48.0).has_point(pos):
			return "katana"
	elif current_floor == 1:
		if _prop_rect_screen(room_r, 70.0, 142.0, 20.0, 32.0).has_point(pos):
			return "censer"
	return ""


func _trigger_prop_interaction(prop_id: String) -> void:
	var room_r := _room_camera_rect()
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0
	if prop_id == "lantern_0":
		_lantern_vel[0] += 6.2
		prop_interacted.emit("lantern_sway")
	elif prop_id == "lantern_1":
		_lantern_vel[1] -= 6.2
		prop_interacted.emit("lantern_sway")
	elif prop_id == "hibachi":
		_hibachi_flare = 1.0
		var origin := Vector2(room_r.position.x + 414.0 * sx, room_r.position.y + 140.0 * sy)
		for i in range(7):
			_prop_wisps.append({
				"pos": origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-4.0, 4.0)),
				"vy": _rng.randf_range(-34.0, -22.0),
				"life": 0.0,
				"max_life": _rng.randf_range(0.85, 1.35),
				"phase": _rng.randf_range(0.0, TAU),
				"color": Color(0.98, 0.96, 0.91, 0.55),
				"size": _rng.randf_range(3.0, 5.0),
			})
		prop_interacted.emit("hearth_crackle")
	elif prop_id == "katana":
		_katana_gleam = 1.0
		prop_interacted.emit("blade_ring")
	elif prop_id == "censer":
		var origin := Vector2(room_r.position.x + 80.0 * sx, room_r.position.y + 144.0 * sy)
		for i in range(6):
			_prop_wisps.append({
				"pos": origin + Vector2(_rng.randf_range(-5.0, 5.0), 0.0),
				"vy": _rng.randf_range(-28.0, -18.0),
				"life": 0.0,
				"max_life": _rng.randf_range(1.0, 1.55),
				"phase": _rng.randf_range(0.0, TAU),
				"color": Color(0.86, 0.92, 0.96, 0.52),
				"size": 3.0,
			})
		prop_interacted.emit(Contract.SOUND_INCENSE_CHIME)
	_redraw_all()


func _hit_test_stairs(pos: Vector2) -> String:
	if pos.x < 0.0 or pos.y < 0.0 or pos.x >= _active_hall_width():
		return ""
	if _stair_up_rect.has_area() and _stair_up_rect.has_point(pos):
		return "up"
	if _stair_down_rect.has_area() and _stair_down_rect.has_point(pos):
		return "down"
	return ""


func _on_slot_frame_changed(slot_idx: int) -> void:
	if not _is_stage_active():
		return
	_sync_slot_frame_uv(slot_idx)
	if is_instance_valid(_shadows_layer):
		_shadows_layer.queue_redraw()


func _sync_slot_frame_uv(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _actor_nodes.size() or slot_idx >= _actor_materials.size():
		return
	var node := _actor_nodes[slot_idx]
	var mat := _actor_materials[slot_idx]
	if mat == null or not node.visible or node.actor.sprite_frames == null:
		return
	var sf: SpriteFrames = node.actor.sprite_frames
	var anim: StringName = node.actor.animation
	if not sf.has_animation(anim) or sf.get_frame_count(anim) <= 0:
		return
	var fi := clampi(int(node.actor.frame), 0, sf.get_frame_count(anim) - 1)
	var tex: Texture2D = sf.get_frame_texture(anim, fi)
	if tex == null:
		return
	var vb: Rect2 = node.visible_bounds
	if not vb.has_area():
		vb = Rect2(Vector2.ZERO, tex.get_size())
	if tex is AtlasTexture and tex.atlas != null:
		var atex: AtlasTexture = tex
		var atlas_sz: Vector2 = atex.atlas.get_size().max(Vector2.ONE)
		var reg: Rect2 = atex.region
		mat.set_shader_parameter("uv_bounds", Vector4(
			(reg.position.x + vb.position.x) / atlas_sz.x,
			(reg.position.y + vb.position.y) / atlas_sz.y,
			maxf(1.0, vb.size.x) / atlas_sz.x,
			maxf(1.0, vb.size.y) / atlas_sz.y
		))
		mat.set_shader_parameter("frame_uv_clamp", Vector4(
			(reg.position.x + 0.5) / atlas_sz.x,
			(reg.position.y + 0.5) / atlas_sz.y,
			(reg.end.x - 0.5) / atlas_sz.x,
			(reg.end.y - 0.5) / atlas_sz.y
		))
	else:
		var tex_sz: Vector2 = tex.get_size().max(Vector2.ONE)
		mat.set_shader_parameter("uv_bounds", Vector4(
			vb.position.x / tex_sz.x,
			vb.position.y / tex_sz.y,
			maxf(1.0, vb.size.x) / tex_sz.x,
			maxf(1.0, vb.size.y) / tex_sz.y
		))
		mat.set_shader_parameter("frame_uv_clamp", Vector4(0.0, 0.0, 1.0, 1.0))


func _sync_actor_lighting() -> void:
	var light := _floor_light_slant()
	var slant := float(light.slant)
	var hall_w := _active_hall_width()
	for i in range(mini(_actor_nodes.size(), _actor_materials.size())):
		var node := _actor_nodes[i]
		var mat := _actor_materials[i]
		if mat == null or not node.visible:
			continue
		var vid := String(node.visual_id)
		var entry: Dictionary = _actor_entries.get(vid, {})
		var state := String(entry.get("state", ""))
		var is_back := bool(_actor_is_back.get(vid, false))
		var is_hov := vid == hovered_visual
		var is_sel := vid == selected_visual and drawer_open
		if not state.is_empty():
			node.modulate = LOCKED_TINT
		else:
			node.modulate = Color.WHITE
		var fp: Vector2 = _actor_foot_points.get(vid, Vector2(hall_w * 0.5, size.y * 0.8))
		var nx := fp.x / maxf(1.0, hall_w)
		# Unified indoor light arriving from rear-upper doorway/window + sun azimuth slant
		var flip_sign := -1.0 if (node.actor.flip_h or node.actor.scale.x < 0.0) else 1.0
		var skew_x := _actor_shadow_skew(nx, slant)
		var ldir := Vector2(-skew_x * flip_sign, -0.78).normalized()
		# Sunbeam exposure peaks near the center doorway / 2F round Fuji window
		var sun_dist := absf(nx - 0.46)
		var sun_exp := clampf(1.18 - sun_dist * 1.15, 0.62, 1.25)
		# Nearest hanging Chochin lantern / 1F right-wall Hibachi hearth provides warm side fill light
		var lan_l_x := 0.200 if current_floor == 0 else (0.328 if current_floor == 1 else 0.279)
		var lan_r_x := 0.729 if current_floor == 0 else (0.604 if current_floor == 1 else 0.639)
		var near_src_x := lan_l_x if absf(nx - lan_l_x) <= absf(nx - lan_r_x) else lan_r_x
		var fill_dx := clampf((near_src_x - nx) * 2.8, -0.92, 0.92)
		if absf(fill_dx) < 0.25:
			fill_dx = 0.55 if skew_x > 0.0 else -0.55
		var fdir := Vector2(fill_dx * flip_sign, -0.62).normalized()
		var fill_str := 0.78 if (current_floor == 0 and nx > 0.56) else 0.58
		var hov_t := (1.0 if is_hov else 0.0) if not motion_enabled else float(_actor_hover_t.get(vid, 1.0 if is_hov else 0.0))
		mat.set_shader_parameter("light_dir", ldir)
		mat.set_shader_parameter("fill_dir", fdir)
		mat.set_shader_parameter("sun_exposure", sun_exp)
		mat.set_shader_parameter("fill_strength", fill_str)
		mat.set_shader_parameter("rim_strength", 0.50 if is_back else 0.42)
		mat.set_shader_parameter("depth_dim", 0.0 if is_sel else ((1.0 - hov_t) if is_back else 0.0))
		mat.set_shader_parameter("hover_lift", maxf(0.72 if is_sel else 0.0, 0.52 * hov_t))
		_sync_slot_frame_uv(i)


func _sync_actor_depth_tints() -> void:
	_sync_actor_lighting()


func _on_mouse_exited() -> void:
	_last_mouse_pos = Vector2(-1.0, -1.0)
	if not hovered_visual.is_empty() or not hovered_stairs.is_empty() or hovered_plaque or not hovered_prop.is_empty():
		hovered_visual = ""
		hovered_stairs = ""
		hovered_plaque = false
		hovered_prop = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		_sync_actor_depth_tints()
		_redraw_all()


func _hit_test_actor(pos: Vector2) -> String:
	if pos.x < 0.0 or pos.y < 0.0 or pos.x >= _active_hall_width():
		return ""
	# Check front-row actors first (reverse order of _actor_nodes so foreground wins)
	for i in range(SLOTS_PER_FLOOR - 1, -1, -1):
		var node := _actor_nodes[i]
		if not node.visible:
			continue
		var vid := String(node.visual_id)
		if _actor_hit_rects.has(vid) and _actor_hit_rects[vid].has_point(pos):
			return vid
	# Also allow clicking/hovering the hero's wooden nameplate beneath their zabuton without altering disjoint body hitboxes
	var plates := compute_nameplate_layouts()
	for i in range(plates.size() - 1, -1, -1):
		if Rect2(plates[i].rect).has_point(pos):
			return String(plates[i].vid)
	return ""


func _tier() -> int:
	if camp_level >= 30:
		return 4
	if camp_level >= 21:
		return 3
	if camp_level >= 12:
		return 2
	if camp_level >= 6:
		return 1
	return 0


func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	var night := clampf(daylight.x, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color("2e2016").lerp(Color("17110d"), night * 0.6))


func _draw_floor_markers() -> void:
	if not is_instance_valid(_markers_layer) or size.x < 10.0 or size.y < 10.0:
		return
	var room_r := _room_camera_rect()
	var tier := _tier()
	var night := clampf(daylight.x, 0.0, 1.0)

	# 1. Hanging Chōchin lanterns + subtle pixel steam / incense wisps (shader supplies smooth radial pools)
	_draw_live_props(room_r, tier, night)

	# 2. Architectural Wooden Floor Title Plaque ("楼层匾额") mounted directly onto the back wall!
	_draw_wall_floor_plaque(room_r, tier, night)

	# 3. Pixel-aligned contact shadows & selection tatami seal highlights UNDER standing actors!
	_draw_actor_floor_markers()
	_draw_empty_floor_whisper(room_r)

	# 4. Under-actor golden magic rings & rising light pillars for active Level-Up / Forge!
	_draw_celebration_underlay()


func _draw_empty_floor_whisper(room_r: Rect2) -> void:
	if current_floor <= 0 or current_floor >= floors.size():
		return
	var info: Dictionary = floors[current_floor]
	var entries: Array = info.get("entries", [])
	if not entries.is_empty() or not bool(info.get("is_owned_floor", false)):
		return
	var font_caption := get_theme_font("font", "CaptionLabel")
	var font_title := get_theme_font("font", "SectionLabel")
	if font_caption == null:
		return
	var hfont: Font = font_title if font_title != null else font_caption
	var raw_title := String(info.get("title", _floor_title_for(current_floor)))
	var room_name := CopyFormat.split_meta(raw_title, true, 1)[-1]
	if room_name.is_empty():
		room_name = GameText.residence_ui("residence_hall_stage.draw_empty_floor_whisper.room_name")
	var headline := GameText.residence_ui("residence_hall_stage.draw_empty_floor_whisper.headline") % room_name
	var subline := GameText.residence_ui("residence_hall_stage.draw_empty_floor_whisper.subline")
	var head_fs := 15
	var sub_fs := 12
	var hw := hfont.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, head_fs).x
	var sw := font_caption.get_string_size(subline, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs).x
	var seal_sz := 5.0
	var seal_gap := 8.0
	var row1_w := seal_sz + seal_gap + hw
	var card_w := roundf(clampf(maxf(row1_w, sw) + 56.0, 272.0, maxf(272.0, _active_hall_width() - 48.0)))
	var card_h := 74.0
	# Anchor squarely to the geometric center of the tatami mat (x=32..428 -> 230, y=190..315 -> 252)
	var tatami_cx := room_r.position.x + room_r.size.x * (230.0 / 560.0)
	var tatami_cy := room_r.position.y + room_r.size.y * (252.0 / 350.0)
	var hall_w := _active_hall_width()
	var cx := roundf(clampf(tatami_cx, card_w * 0.5 + 16.0, maxf(card_w * 0.5 + 16.0, hall_w - card_w * 0.5 - 16.0)))
	var cy := roundf(clampf(tatami_cy, card_h * 0.5 + 16.0, maxf(card_h * 0.5 + 16.0, size.y - card_h * 0.5 - 16.0)))
	var r := Rect2(roundf(cx - card_w * 0.5), roundf(cy - card_h * 0.5), card_w, card_h)

	var night := clampf(daylight.x, 0.0, 1.0)
	var paper_bg := Color("fbf2dbf5").lerp(Color("2b2119f2"), night * 0.92)
	var top_hi := Color(1.0, 0.99, 0.94, 0.80) if night < 0.5 else Color(0.95, 0.84, 0.64, 0.24)
	var bot_lip := Color(0.46, 0.34, 0.21, 0.28) if night < 0.5 else Color(0.05, 0.03, 0.01, 0.52)
	var rule_c := Color(0.56, 0.44, 0.29, 0.24) if night < 0.5 else Color(0.82, 0.72, 0.56, 0.20)
	var head_c := Color("2b2016") if night < 0.5 else Color("f6ebd2")
	var sub_c := Color("5d4a36") if night < 0.5 else Color("cbb99a")

	# Soft two-layer ambient occlusion shadow onto tatami (zero outer borders)
	_markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 4.0, r.size.x - 2.0, r.size.y), Color(0.09, 0.06, 0.03, 0.11))
	_markers_layer.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 2.0, r.size.x - 1.0, r.size.y), Color(0.08, 0.05, 0.03, 0.17))
	# Borderless handmade warm-washi slip with stepped 2px corners
	_markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, r.size.y), paper_bg)
	_markers_layer.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, r.size.y - 2.0), paper_bg)
	_markers_layer.draw_rect(Rect2(r.position.x, r.position.y + 2.0, r.size.x, r.size.y - 4.0), paper_bg)
	_markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.0), top_hi)
	_markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.end.y - 1.5, r.size.x - 4.0, 1.5), bot_lip)

	# Row 1: Vermilion seal accent + room heading
	var row1_x := roundf(cx - row1_w * 0.5)
	var head_mid_y := r.position.y + 23.0
	var head_base_y := roundf(head_mid_y + (hfont.get_ascent(head_fs) - hfont.get_descent(head_fs)) * 0.5)
	_markers_layer.draw_rect(Rect2(row1_x, roundf(head_mid_y - seal_sz * 0.5), seal_sz, seal_sz), VERMILION_HI if night >= 0.5 else VERMILION)
	_markers_layer.draw_string(hfont, Vector2(row1_x + seal_sz + seal_gap, head_base_y), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, head_fs, head_c)

	# Subtle centered hairline divider
	var rule_y := roundf(r.position.y + 39.0)
	_markers_layer.draw_rect(Rect2(r.position.x + 28.0, rule_y, r.size.x - 56.0, 1.0), rule_c)

	# Row 2: Crisp invitation copy
	var sub_mid_y := r.position.y + 55.0
	var sub_base_y := roundf(sub_mid_y + (font_caption.get_ascent(sub_fs) - font_caption.get_descent(sub_fs)) * 0.5)
	_markers_layer.draw_string(font_caption, Vector2(roundf(cx - sw * 0.5), sub_base_y), subline, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs, sub_c)


func _draw_live_props(room_r: Rect2, tier: int, night: float) -> void:
	var rx := room_r.position.x
	var ry := room_r.position.y
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0

	# Live courtyard window weather & seasonal ecology: real rain streaks / snowfall / dry seasonal petals & summer fireflies
	if current_floor == 0:
		var win_r := Rect2(rx + 195.0 * sx, ry + 78.0 * sy, 126.0 * sx, 78.0 * sy)
		if rain_rate > 0.08:
			var drops := clampi(int(10.0 + rain_rate * 9.0), 10, 26)
			var rain_c := Color(0.80, 0.90, 0.98, clampf(0.48 + rain_rate * 0.14, 0.48, 0.82))
			var slant := wind * 6.5
			for i in range(drops):
				var fi := float(i)
				var ph := fposmod((elapsed * (0.95 + float(i % 3) * 0.22) if motion_enabled else 0.0) + fi * 0.19, 1.0)
				var px_r := win_r.position.x + fposmod(fi * 0.29 + ph * slant * 0.04, 1.0) * win_r.size.x
				var py_r := win_r.position.y + ph * (win_r.size.y - 8.0)
				_markers_layer.draw_line(
					Vector2(roundf(px_r), roundf(py_r)),
					Vector2(roundf(px_r + slant * 0.45), roundf(py_r + 8.0 + rain_rate * 2.2)),
					rain_c, 1.4
				)
		if snow_rate > 0.08:
			var flakes := clampi(int(8.0 + snow_rate * 8.0), 8, 20)
			var snow_c := Color(0.95, 0.98, 1.0, clampf(0.62 + snow_rate * 0.14, 0.62, 0.92))
			for i in range(flakes):
				var fi := float(i)
				var ph := fposmod((elapsed * (0.16 + float(i % 3) * 0.04) if motion_enabled else 0.0) + fi * 0.17, 1.0)
				var px_s := win_r.position.x + fposmod(fi * 0.31 + sin(ph * TAU + fi) * 0.09 + ph * wind * 0.30, 1.0) * win_r.size.x
				var py_s := win_r.position.y + ph * (win_r.size.y - 3.0)
				var sz := 3.0 if (i % 3 == 0 and snow_rate > 1.0) else 2.0
				_markers_layer.draw_rect(Rect2(roundf(px_s), roundf(py_s), sz, sz), snow_c)
		if rain_rate <= 0.08 and snow_rate <= 0.08:
			var draw_dry := season == 0 or season == 2 or (season == 1 and night >= 0.35)
			if draw_dry:
				var petal_c := Color("f7c4d0", 0.78) if season == 0 else (Color("f5e590", 0.62) if season == 1 else Color("e06a3f", 0.78))
				for i in range(6):
					var fi := float(i)
					var ph := fposmod((elapsed * (0.14 + float(i % 3) * 0.03) if motion_enabled else 0.0) + fi * 0.17, 1.0)
					var px_p := win_r.position.x + fposmod(0.85 - ph * 0.65 + sin(ph * TAU + fi) * 0.08 + fi * 0.19, 1.0) * win_r.size.x
					var py_p := win_r.position.y + ph * win_r.size.y
					var sz := 3.0 if (i % 2 == 0) else 2.0
					_markers_layer.draw_rect(Rect2(roundf(px_p), roundf(py_p), sz, sz), petal_c)

	var lantern_xs: Array = [112.0, 408.0] if current_floor == 0 else ([184.0, 338.0] if current_floor == 1 else [156.0, 358.0])
	for li in range(lantern_xs.size()):
		var is_hov_l := hovered_prop == ("lantern_%d" % li)
		_draw_hanging_lantern(Vector2(rx + float(lantern_xs[li]) * sx, ry + 44.0 * sy), night, tier >= 3, _lantern_angle[li], is_hov_l)

	if current_floor == 0:
		# Rising kettle steam wisps above the cast-iron tetsubin
		var hearth_p := Vector2(rx + 414.0 * sx, ry + 140.0 * sy)
		for i in range(4):
			var phase := fposmod(elapsed * 0.55 + float(i) * 0.25, 1.0) if motion_enabled else float(i) * 0.25
			var sp := Vector2(hearth_p.x + sin(phase * TAU + float(i)) * 4.5, hearth_p.y - phase * 30.0)
			var sa := sin(phase * PI) * (0.32 + _hibachi_flare * 0.28)
			_markers_layer.draw_rect(Rect2(roundf(sp.x), roundf(sp.y), 3.0, 3.0), Color(0.96, 0.95, 0.90, sa))
		# Katana blade steel-gleam flash when clicked or softly glinting on hover
		if _katana_gleam > 0.02:
			var gx := lerpf(56.0, 108.0, 1.0 - _katana_gleam)
			_markers_layer.draw_rect(Rect2(roundf(rx + gx * sx), roundf(ry + 141.0 * sy), 8.0 * sx, 16.0 * sy), Color(1.0, 0.97, 0.84, _katana_gleam * 0.65))
		elif hovered_prop == "katana":
			_markers_layer.draw_rect(Rect2(roundf(rx + 66.0 * sx), roundf(ry + 153.0 * sy), 20.0 * sx, 2.0 * sy), Color(1.0, 0.95, 0.78, 0.50))
		if hovered_prop == "hibachi":
			_markers_layer.draw_rect(Rect2(roundf(rx + 404.0 * sx), roundf(ry + 156.0 * sy), 20.0 * sx, 4.0 * sy), Color(1.0, 0.72, 0.28, 0.35))
	elif current_floor == 1:
		var inc_p := Vector2(rx + 80.0 * sx, ry + 142.0 * sy)
		for i in range(3):
			var phase := fposmod(elapsed * 0.42 + float(i) * 0.33, 1.0) if motion_enabled else float(i) * 0.33
			var sp := Vector2(inc_p.x + sin(phase * TAU + float(i)) * 3.0, inc_p.y - phase * 26.0)
			_markers_layer.draw_rect(Rect2(roundf(sp.x), roundf(sp.y), 3.0, 3.0), Color(0.90, 0.93, 0.96, sin(phase * PI) * 0.26))

	# Interactive prop-click steam / incense curls
	for w in _prop_wisps:
		var frac := float(w.life) / maxf(0.01, float(w.max_life))
		var wc: Color = w.color
		wc.a *= sin(frac * PI)
		var wp := Vector2(w.pos)
		var wsz := float(w.size)
		_markers_layer.draw_rect(Rect2(roundf(wp.x), roundf(wp.y), wsz, wsz), wc)


func _draw_hanging_lantern(anchor: Vector2, night: float, gilded: bool, extra_angle := 0.0, hovered := false) -> void:
	var idle_sway := sin(elapsed * 1.45 + anchor.x * 0.02) * 1.6 if motion_enabled else 0.0
	var sway := roundf(idle_sway + clampf(extra_angle * 6.5, -10.0, 10.0))
	var p := Vector2(roundf(anchor.x + sway), roundf(anchor.y + 14.0))
	_markers_layer.draw_line(Vector2(roundf(anchor.x), roundf(anchor.y)), Vector2(p.x, p.y), INK, 2.0, false)
	var cap_c := GOLD if gilded else WOOD_DEEP
	var cap_hi := GOLD_HI if gilded else WOOD_MID
	var paper_c := Color("f7da8e").lerp(Color("ffbe59"), night * 0.45)
	var paper_hi := Color("fff4cc").lerp(Color("ffe08a"), night * 0.35)
	if hovered:
		_markers_layer.draw_rect(Rect2(p.x - 11.0, p.y - 2.0, 22.0, 30.0), Color(1.0, 0.86, 0.48, 0.22))
	_markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 2.0, 16.0, 26.0), Color(0.08, 0.05, 0.03, 0.22))
	_markers_layer.draw_rect(Rect2(p.x - 8.0, p.y, 16.0, 4.0), cap_c)
	_markers_layer.draw_rect(Rect2(p.x - 7.0, p.y, 14.0, 1.0), cap_hi)
	_markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 4.0, 16.0, 18.0), paper_c)
	_markers_layer.draw_rect(Rect2(p.x - 4.0, p.y + 4.0, 8.0, 18.0), paper_hi)
	_markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 8.0, 16.0, 2.0), VERMILION)
	_markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 16.0, 16.0, 2.0), VERMILION)
	_markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 22.0, 16.0, 4.0), cap_c)
	# Subtle bottom silk tassel hanging below lantern
	_markers_layer.draw_rect(Rect2(p.x - 1.0, p.y + 26.0, 2.0, 5.0), VERMILION)
	_markers_layer.draw_rect(Rect2(p.x - 1.0, p.y + 26.0, 2.0, 2.0), GOLD)


func wall_plaque_rect() -> Rect2:
	var room_r := _room_camera_rect()
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0
	var cx_px := 258.0 if current_floor == 0 else (262.0 if current_floor == 1 else 266.0)
	var ph := 46.0
	var font_plaque: Font = PLAQUE_FONT if PLAQUE_FONT != null else get_theme_font("font", "SectionLabel")
	var font_caption := get_theme_font("font", "CaptionLabel")
	if font_plaque == null:
		font_plaque = ThemeDB.fallback_font
	if font_caption == null:
		font_caption = font_plaque
	var info := floor_info(current_floor)
	var title := String(info.get("title", _floor_title_for(current_floor)))
	var sub_tag := "" if bool(info.get("is_owned_floor", false)) else GameText.residence_ui("residence_hall_stage.wall_plaque_rect.sub_tag")
	var content_w := 92.0
	if font_plaque != null:
		var title_w := font_plaque.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var sub_w := font_caption.get_string_size(sub_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if (not sub_tag.is_empty() and font_caption != null) else 0.0
		content_w = title_w + ((8.0 + sub_w) if not sub_tag.is_empty() else 0.0)
	var pw := roundf(clampf(content_w + 46.0, 140.0, 240.0))
	var px := roundf(room_r.position.x + cx_px * sx - pw * 0.5)
	var py := roundf(room_r.position.y + 37.0 * sy)
	return Rect2(px, py, pw, ph)


func _draw_wall_floor_plaque(room_r: Rect2, tier: int, night: float) -> void:
	var font_plaque: Font = PLAQUE_FONT if PLAQUE_FONT != null else get_theme_font("font", "SectionLabel")
	var font_caption := get_theme_font("font", "CaptionLabel")
	if font_plaque == null:
		font_plaque = ThemeDB.fallback_font
	if font_caption == null:
		font_caption = font_plaque
	if font_plaque == null:
		return

	var info := floor_info(current_floor)
	var title := String(info.get("title", _floor_title_for(current_floor)))
	var is_owned_fl := bool(info.get("is_owned_floor", false))
	var sub_tag := "" if is_owned_fl else GameText.residence_ui("residence_hall_stage.wall_plaque_rect.sub_tag")

	var sy := room_r.size.y / 350.0
	var rect := wall_plaque_rect()
	var title_fs := 21
	var sub_fs := 11
	var title_w := font_plaque.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs).x
	var sub_w := font_caption.get_string_size(sub_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs).x if not sub_tag.is_empty() else 0.0
	var gap := 8.0 if not sub_tag.is_empty() else 0.0

	# 1. Two wrought-iron hanging brackets anchoring the Gaku plaque into the ceiling tie-beam
	var hook_col := Color("241a13").lerp(Color("16100c"), night * 0.5)
	for hx in [rect.position.x + 18.0, rect.end.x - 22.0]:
		_markers_layer.draw_rect(Rect2(roundf(hx), roundf(rect.position.y - 5.0 * sy), 4.0, roundf(6.0 * sy)), hook_col)
		_markers_layer.draw_rect(Rect2(roundf(hx + 1.0), roundf(rect.position.y - 4.0 * sy), 2.0, 2.0), GOLD.lerp(WOOD_MID, night * 0.3))

	# 2. Soft wall drop shadow (AO depth onto plaster/transom behind the wooden plaque)
	_markers_layer.draw_rect(Rect2(rect.position + Vector2(2.0, 4.0), rect.size), Color(0.06, 0.04, 0.02, 0.28))
	_markers_layer.draw_rect(Rect2(rect.position + Vector2(1.0, 2.0), rect.size), Color(0.06, 0.04, 0.02, 0.20))

	# 3. Carved walnut outer plaque frame & recessed hinoki/lacquer writing board (zero outer wireframe!)
	var frame_c := Color("4a3322").lerp(Color("2d2018"), night * 0.45)
	var frame_hi := (GOLD_HI.lerp(Color("d9ad52"), 0.35) if hovered_plaque else Color("8c6645")).lerp(Color("594230"), night * (0.20 if hovered_plaque else 0.45))
	var frame_lo := Color("261911").lerp(Color("140d09"), night * 0.45)
	var inner_base := Color("3b281b") if tier >= 2 else Color("543b27")
	if tier >= 4:
		inner_base = Color("2e1f16")
	var inner_c := inner_base.lerp(Color("221812"), night * 0.42)
	if hovered_plaque:
		inner_c = inner_c.lightened(0.10)
	var inner_hi := inner_c.lightened(0.09)

	_markers_layer.draw_rect(rect, frame_c)
	_markers_layer.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2.0)), frame_hi)
	_markers_layer.draw_rect(Rect2(rect.position.x, rect.end.y - 2.0, rect.size.x, 2.0), frame_lo)
	var inner := rect.grow(-4.0)
	_markers_layer.draw_rect(inner, inner_c)
	_markers_layer.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1.5)), Color(0.08, 0.05, 0.03, 0.38))
	_markers_layer.draw_rect(Rect2(inner.position.x, inner.end.y - 1.5, inner.size.x, 1.5), inner_hi)

	# Brass corner studs on carved wooden frame
	var stud_c := (GOLD_HI if (tier >= 3 or hovered_plaque) else GOLD).lerp(Color("b38e46"), night * 0.35)
	for pt in [
		rect.position + Vector2(3.0, 3.0),
		Vector2(rect.end.x - 5.0, rect.position.y + 3.0),
		Vector2(rect.position.x + 3.0, rect.end.y - 5.0),
		rect.end - Vector2(5.0, 5.0),
	]:
		_markers_layer.draw_rect(Rect2(Vector2(pt), Vector2(2.0, 2.0)), stud_c)

	# 4. Clean centered gilded brush calligraphy title + floor status tag; quiet floor pips appear ONLY on hover
	var content_w := title_w + gap + sub_w
	var cursor_x := roundf(inner.position.x + (inner.size.x - content_w) * 0.5)
	var mid_y := inner.get_center().y - (3.0 if (hovered_plaque and floors.size() > 1) else 0.0)
	var title_base_y := roundf(mid_y + (font_plaque.get_ascent(title_fs) - font_plaque.get_descent(title_fs)) * 0.5)

	var title_col := (Color("fff1be") if hovered_plaque else (Color("f8e09e") if tier >= 2 else Color("f6e6c2"))).lerp(Color("e8d29c"), night * 0.20)
	_markers_layer.draw_string(font_plaque, Vector2(cursor_x + 1.0, title_base_y + 1.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs, Color(0.06, 0.03, 0.02, 0.68))
	_markers_layer.draw_string(font_plaque, Vector2(cursor_x, title_base_y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_fs, title_col)
	if not sub_tag.is_empty():
		cursor_x += title_w + gap
		var sub_col := Color("d6c3a4").lerp(Color("b09e82"), night * 0.25)
		_markers_layer.draw_string(font_caption, Vector2(cursor_x, mid_y + float(sub_fs) * 0.36), sub_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_fs, sub_col)
	if hovered_plaque and floors.size() > 1:
		var n := floors.size()
		var pip_w := 4.0
		var pip_gap := 5.0
		var total_w := float(n) * pip_w + float(n - 1) * pip_gap
		var px0 := roundf(inner.get_center().x - total_w * 0.5)
		var py := roundf(inner.end.y - 5.0)
		for fi in range(n):
			var is_cur := fi == current_floor
			var pc := GOLD_HI if is_cur else Color("b59b78", 0.52)
			_markers_layer.draw_rect(Rect2(px0 + float(fi) * (pip_w + pip_gap), py, pip_w, 3.0 if is_cur else 2.0), pc)


func _floor_light_slant() -> Dictionary:
	var night := clampf(daylight.x, 0.0, 1.0)
	var twilight := clampf(daylight.y, 0.0, 1.0)
	# Match doorway/window light slant without calling GLES3-unsupported global_shader_parameter_get.
	var day_slant := lerpf(0.08, 0.14, twilight)
	var night_slant := lerpf(-0.07, 0.09, clampf(moon_phase, 0.0, 1.0))
	var slant := lerpf(day_slant, night_slant, night)
	var strength := lerpf(lerpf(0.95, 1.10, twilight), 0.62, night)
	return {"slant": slant, "strength": strength}


func _actor_shadow_skew(nx: float, slant: float) -> float:
	# Strong diagonal cast shadow sweeping cleanly out past the nameplate across the sunlit tatami mat
	var radial := clampf((nx - 0.46) * 0.36, -0.14, 0.14)
	var base := signf(slant) * lerpf(0.76, 1.02, clampf(absf(slant) / 0.14, 0.0, 1.0))
	if absf(slant) < 0.01:
		base = 0.76
	return clampf(base + radial, -1.12, 1.12)


func _draw_actor_cast_shadows() -> void:
	if not is_instance_valid(_shadows_layer) or size.x < 10.0 or size.y < 10.0:
		return
	var light := _floor_light_slant()
	var slant := float(light.slant)
	var light_str := float(light.strength)
	var night := clampf(daylight.x, 0.0, 1.0)
	if _shadow_material != null:
		var day_tint := Color(0.17, 0.11, 0.08, 1.0)
		var night_tint := Color(0.06, 0.08, 0.16, 1.0)
		_shadow_material.set_shader_parameter("shadow_tint", day_tint.lerp(night_tint, night * 0.85))
	var hall_w := _active_hall_width()
	for node in _actor_nodes:
		if not node.visible or node.actor.sprite_frames == null:
			continue
		var vid := String(node.visual_id)
		if not _actor_foot_points.has(vid):
			continue
		var sf: SpriteFrames = node.actor.sprite_frames
		var anim: StringName = node.actor.animation
		if not sf.has_animation(anim) or sf.get_frame_count(anim) <= 0:
			continue
		var fi := clampi(int(node.actor.frame), 0, sf.get_frame_count(anim) - 1)
		var tex: Texture2D = sf.get_frame_texture(anim, fi)
		if tex == null:
			continue
		var foot: Vector2 = _actor_foot_points[vid]
		var is_back := bool(_actor_is_back.get(vid, false))
		var hop_lift := absf(float(_actor_hop_y.get(vid, 0.0)))
		var hop_fade := clampf(1.0 - hop_lift / 28.0, 0.45, 1.0)
		var sx: float = node.actor.scale.x * (-1.0 if node.actor.flip_h else 1.0)
		var sy: float = node.actor.scale.y
		var nx := foot.x / maxf(1.0, hall_w)
		var skew_x := _actor_shadow_skew(nx, slant)
		var squash_y := (0.26 if is_back else 0.22) * (1.0 - hop_lift * 0.008)
		var origin := Vector2(roundf(foot.x), roundf(foot.y + 1.0))

		# Two-pass pixel-art cast silhouette: soft outer penumbra + crisp readable inner umbra!
		var base_alpha := (0.37 if is_back else 0.43) * light_str * hop_fade
		var penumbra_xform := Transform2D(
			Vector2(sx * 1.04, 0.0),
			Vector2(-sy * skew_x * 1.12, -sy * squash_y * 1.12),
			origin + Vector2(signf(skew_x) * 3.0, 1.0)
		)
		_shadows_layer.draw_set_transform_matrix(penumbra_xform)
		_shadows_layer.draw_texture(tex, node.actor.offset, Color(1.0, 1.0, 1.0, base_alpha * 0.38))

		var umbra_xform := Transform2D(
			Vector2(sx, 0.0),
			Vector2(-sy * skew_x * 0.94, -sy * squash_y * 0.92),
			origin
		)
		_shadows_layer.draw_set_transform_matrix(umbra_xform)
		_shadows_layer.draw_texture(tex, node.actor.offset, Color(1.0, 1.0, 1.0, base_alpha * 0.72))
	_shadows_layer.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_actor_floor_markers() -> void:
	for vid in _actor_foot_points:
		var vid_s := String(vid)
		var foot: Vector2 = _actor_foot_points[vid]
		var entry: Dictionary = _actor_entries.get(vid_s, {})
		var is_sel: bool = vid_s == selected_visual and drawer_open
		var is_hov: bool = vid_s == hovered_visual
		var is_owned := bool(entry.get("owned", false))

		var fx := roundf(foot.x)
		var fy := roundf(foot.y)
		var is_back := bool(_actor_is_back.get(vid_s, false))
		var mat_scale := 0.88 if is_back else 1.0
		var mat_w := roundf((76.0 if is_owned else 66.0) * mat_scale)
		var mat_h := roundf((24.0 if is_owned else 20.0) * mat_scale)

		# Layered 3D floor AO shadow directly beneath cushion (crisper in front row for tactile foreground lift)
		var ao_outer_a := 0.14 if is_back else 0.19
		var ao_inner_a := 0.24 if is_back else 0.30
		_markers_layer.draw_rect(Rect2(roundf(fx - mat_w * 0.54), roundf(fy - mat_h * 0.24 + 3.0), roundf(mat_w * 1.08), roundf(mat_h * 0.78)), Color(0.08, 0.05, 0.03, ao_outer_a))
		_markers_layer.draw_rect(Rect2(roundf(fx - mat_w * 0.48), roundf(fy - mat_h * 0.18 + 2.0), roundf(mat_w * 0.96), roundf(mat_h * 0.66)), Color(0.07, 0.04, 0.02, ao_inner_a))

		var hov_t := (1.0 if is_hov else 0.0) if not motion_enabled else float(_actor_hover_t.get(vid_s, 1.0 if is_hov else 0.0))
		var highlight_t := maxf(_seal_pulse if is_sel else 0.0, hov_t)
		if is_sel or highlight_t > 0.02:
			var pulse := _seal_pulse if is_sel else hov_t
			var hw := mat_w + (10.0 if is_sel else lerpf(2.0, 7.0, hov_t))
			var hh := mat_h + (4.0 if is_sel else lerpf(1.0, 4.0, hov_t))
			var glow_a := (0.36 if is_sel else 0.24 * hov_t) * (0.45 + 0.55 * pulse)
			# Soft warm lantern-gold underglow framing the floor cushion
			_markers_layer.draw_rect(Rect2(fx - hw * 0.5 - 4.0, fy - hh * 0.5 - 1.0, hw + 8.0, hh + 4.0), Color(0.95, 0.78, 0.36, glow_a * 0.42))
			_markers_layer.draw_rect(Rect2(fx - hw * 0.5, fy - hh * 0.5 + 1.0, hw, hh), Color(0.98, 0.86, 0.52, glow_a * 0.85))
			# Tactile stepped corner brackets
			var mk := VERMILION_HI if is_sel else GOLD
			mk.a = (0.88 if is_sel else 0.70 * hov_t)
			var x0 := roundf(fx - hw * 0.5)
			var y0 := roundf(fy - hh * 0.5 + 1.0)
			var x1 := roundf(fx + hw * 0.5)
			var y1 := roundf(fy + hh * 0.5 + 1.0)
			for cx in [x0, x1 - 6.0]:
				_markers_layer.draw_rect(Rect2(cx, y0, 6.0, 2.0), mk)
				_markers_layer.draw_rect(Rect2(cx, y1 - 2.0, 6.0, 2.0), mk)
			for cy in [y0, y1 - 4.0]:
				_markers_layer.draw_rect(Rect2(x0, cy, 2.0, 4.0), mk)
				_markers_layer.draw_rect(Rect2(x1 - 2.0, cy, 2.0, 4.0), mk)

		# High-craft pixel brocade zabuton (owned) or braided straw enza mat (guest)
		var mat_tex: Texture2D = ZABUTON_OWNED if is_owned else ZABUTON_GUEST
		if mat_tex != null:
			var mat_rect := Rect2(roundf(fx - mat_w * 0.5), roundf(fy - mat_h * 0.44), mat_w, mat_h)
			var tint := Color(1.08, 1.04, 0.96, 1.0) if (is_sel or is_hov) else (Color(0.88, 0.86, 0.83, 1.0) if is_back else Color.WHITE)
			_markers_layer.draw_texture_rect(mat_tex, mat_rect, false, tint)
		# Crisp two-step contact shadow directly beneath character boots onto cushion
		var boot_w := roundf(36.0 * mat_scale)
		_markers_layer.draw_rect(Rect2(fx - boot_w * 0.5, fy - 2.0, boot_w, 5.0), Color(0.08, 0.05, 0.03, 0.24 if is_back else 0.30))
		_markers_layer.draw_rect(Rect2(fx - boot_w * 0.36, fy - 1.0, roundf(boot_w * 0.72), 3.0), Color(0.05, 0.03, 0.02, 0.36 if is_back else 0.44))


func _draw_celebration_underlay() -> void:
	for c in _celebrations:
		var vid := String(c.visual_id)
		if not _actor_foot_points.has(vid):
			continue
		var foot: Vector2 = _actor_foot_points[vid]
		var t := float(c.time)
		var dur := float(c.duration)
		var p := clampf(t / dur, 0.0, 1.0)
		var is_lvl := String(c.kind) == "level_up"

		if motion_enabled:
			var dim_a := sin(minf(p * 1.4, 1.0) * PI) * 0.22
			if dim_a > 0.01:
				_markers_layer.draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.08, 0.05, dim_a))

		var ring_r := lerpf(16.0, 68.0, ease(minf(p * 1.6, 1.0), 0.4))
		var ring_a := (1.0 - p) * 0.85
		_markers_layer.draw_set_transform(foot + Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.34))
		var outer_c := GOLD_HI if is_lvl else Color("ffaa4a")
		outer_c.a = ring_a
		_markers_layer.draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 32, outer_c, 3.5)
		var inner_c := VERMILION_HI if is_lvl else Color("e0edf5")
		inner_c.a = ring_a * 0.75
		_markers_layer.draw_arc(Vector2.ZERO, ring_r * 0.68, 0.0, TAU, 28, inner_c, 2.0)
		_markers_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var col_a := sin(minf(p * 1.5, 1.0) * PI) * (0.34 if is_lvl else 0.28)
		var col_w := lerpf(46.0, 74.0, p)
		var col_h := 160.0 + p * 80.0
		var beam := GOLD_HI if is_lvl else Color("ff9e42")
		beam.a = col_a
		_markers_layer.draw_rect(Rect2(foot.x - col_w * 0.5, foot.y - col_h, col_w, col_h + 6.0), beam)
		var core := Color(1.0, 0.97, 0.86, col_a * 1.3)
		_markers_layer.draw_rect(Rect2(foot.x - col_w * 0.22, foot.y - col_h * 0.9, col_w * 0.44, col_h * 0.9 + 4.0), core)


func _fit_nameplate(font: Font, font_num: Font, hero_name: String, is_owned: bool, level: int, max_pill_w: float) -> Dictionary:
	var num_f: Font = font_num if font_num != null else font
	if is_owned:
		var lv_str := str(level)
		for spec in [[12, 10, 13, 7.0, 2.0, 20.0], [11, 9, 12, 5.0, 1.5, 14.0]]:
			var name_fs: int = spec[0]
			var lv_fs: int = spec[1]
			var num_fs: int = spec[2]
			var sep_gap: float = spec[3]
			var lv_gap: float = spec[4]
			var outer_pad: float = spec[5]
			var nw := font.get_string_size(hero_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x
			var lvw := font.get_string_size("LV", HORIZONTAL_ALIGNMENT_LEFT, -1, lv_fs).x
			var numw := num_f.get_string_size(lv_str, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs).x
			var total_w := nw + sep_gap + lvw + lv_gap + numw
			if total_w + outer_pad <= max_pill_w:
				return {
					"structured": true,
					"text": "%s LV %d" % [hero_name, level],
					"name_text": hero_name,
					"name_fs": name_fs,
					"name_w": nw,
					"lv_fs": lv_fs,
					"lv_w": lvw,
					"lv_gap": lv_gap,
					"num_text": lv_str,
					"num_fs": num_fs,
					"num_w": numw,
					"sep_gap": sep_gap,
					"font_size": name_fs,
					"text_w": total_w,
					"pill_w": roundf(maxf(74.0, total_w + outer_pad)),
				}
	var candidates: Array[String] = []
	if is_owned:
		candidates = ["%s LV%d" % [hero_name, level], "%s %d" % [hero_name, level]]
	else:
		candidates = [hero_name]
	var full_w := font.get_string_size(candidates[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	if full_w + 20.0 <= max_pill_w:
		return {"structured": false, "text": candidates[0], "font_size": 12, "text_w": full_w, "pill_w": roundf(maxf(62.0, full_w + 20.0))}
	for fsize in [11, 10, 9]:
		var pad_x := 14.0 if fsize >= 10 else 8.0
		for cand in candidates:
			var cw := font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			if cw + pad_x <= max_pill_w:
				return {"structured": false, "text": cand, "font_size": fsize, "text_w": cw, "pill_w": roundf(cw + pad_x)}
	var fallback := candidates[candidates.size() - 1]
	var max_text_w := maxf(16.0, max_pill_w - 6.0)
	var trimmed := fallback
	while trimmed.length() > 1 and font.get_string_size(trimmed + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > max_text_w:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	if trimmed != fallback:
		trimmed += "…"
	var tw := font.get_string_size(trimmed, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	return {"structured": false, "text": trimmed, "font_size": 9, "text_w": tw, "pill_w": minf(max_pill_w, roundf(tw + 6.0))}


func compute_nameplate_layouts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var font_caption := get_theme_font("font", "CaptionLabel")
	var font_num := get_theme_font("font", "SectionLabel")
	if font_caption == null:
		font_caption = ThemeDB.fallback_font
	if font_num == null:
		font_num = font_caption
	if font_caption == null or _actor_foot_points.is_empty():
		return out
	var hall_w := _active_hall_width()
	var pill_h := 22.0
	var base_y_off := 11.0
	var rows := {true: [], false: []}
	for vid in _actor_foot_points:
		var vid_s := String(vid)
		var foot: Vector2 = _actor_foot_points[vid]
		var entry: Dictionary = _actor_entries.get(vid_s, {})
		var hero_name := String(entry.get("name", ""))
		if hero_name.is_empty():
			continue
		var is_sel: bool = vid_s == selected_visual and drawer_open
		var is_hov: bool = vid_s == hovered_visual
		var is_owned := bool(entry.get("owned", false))
		# Quiet multi-floor catalog: hide resting nameplates on 2F+ guest floors until hovered or selected.
		if not is_owned and not is_sel and not is_hov:
			continue
		var lvl := int(entry.get("level", 1))
		var min_dx := float(_actor_col_pitch.get(vid_s, hall_w * 0.24))
		var max_pill_w := clampf(floorf(min_dx - 4.0), 40.0, maxf(40.0, hall_w - 8.0))
		var fit := _fit_nameplate(font_caption, font_num, hero_name, is_owned, lvl, max_pill_w)
		var pill_w := float(fit.pill_w)
		var lift := -2.0 * _seal_pulse if is_sel else 0.0
		if vid_s == _select_bounce_vid and _select_bounce > 0.01 and motion_enabled:
			lift -= sin(_select_bounce * PI) * 3.0
		var py := roundf(foot.y + base_y_off + lift)
		var px := clampf(roundf(foot.x - pill_w * 0.5), 4.0, maxf(4.0, hall_w - 4.0 - pill_w))
		var is_back := bool(_actor_is_back.get(vid_s, false))
		var row_item := fit.duplicate()
		row_item["vid"] = vid_s
		row_item["foot_x"] = foot.x
		row_item["rect"] = Rect2(px, py, pill_w, pill_h)
		row_item["is_sel"] = is_sel
		row_item["is_hov"] = is_hov
		row_item["is_owned"] = is_owned
		row_item["is_back"] = is_back
		rows[is_back].append(row_item)
	for row_key in [true, false]:
		var row_items: Array = rows[row_key]
		row_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.foot_x) < float(b.foot_x))
		for i in range(1, row_items.size()):
			var prev_r: Rect2 = row_items[i - 1].rect
			var curr_r: Rect2 = row_items[i].rect
			if curr_r.position.x < prev_r.end.x + 3.0:
				curr_r.position.x = prev_r.end.x + 3.0
				row_items[i].rect = curr_r
		for i in range(row_items.size() - 1, -1, -1):
			var r: Rect2 = row_items[i].rect
			var max_end := hall_w - 4.0 if i == row_items.size() - 1 else (Rect2(row_items[i + 1].rect).position.x - 3.0)
			if r.end.x > max_end:
				r.position.x = maxf(4.0, max_end - r.size.x)
				row_items[i].rect = r
		for item in row_items:
			out.append(item)
	return out


func actor_nameplate_rects() -> Dictionary:
	var rects := {}
	for item in compute_nameplate_layouts():
		rects[String(item.vid)] = Rect2(item.rect)
	return rects


func _draw_back_row_nameplates() -> void:
	if not is_instance_valid(_back_plates_layer):
		return
	var font_caption := get_theme_font("font", "CaptionLabel")
	var font_title := get_theme_font("font", "SectionLabel")
	if font_caption == null:
		return
	var font_num: Font = font_title if font_title != null else font_caption
	for item in compute_nameplate_layouts():
		if bool(item.get("is_back", false)) and not bool(item.is_sel) and not bool(item.is_hov):
			_draw_nameplate_item(_back_plates_layer, item, font_caption, font_num)


func _draw_nameplate_item(canvas: Control, item: Dictionary, font_caption: Font, font_num: Font) -> void:
	var pill: Rect2 = item.rect
	var is_sel := bool(item.is_sel)
	var is_hov := bool(item.is_hov)
	var tag_text := String(item.text)
	var fsize := int(item.font_size)
	var tw := float(item.text_w)

	var wood_bg := Color("4f3421fa") if is_sel else (Color("452e1df5") if is_hov else Color("342317ee"))
	var top_rim := Color("f5d57d", 0.78) if is_sel else (Color("e3be76", 0.56) if is_hov else Color("a8835a", 0.34))
	var bot_lip := Color(0.05, 0.03, 0.01, 0.55 if (is_sel or is_hov) else 0.42)
	# Soft AO drop shadow onto tatami
	canvas.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y + 2.0, pill.size.x - 1.0, pill.size.y), Color(0.06, 0.03, 0.01, 0.28 if (is_sel or is_hov) else 0.18))
	# High-contrast opaque carved walnut slip
	canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.position.y, pill.size.x - 4.0, pill.size.y), wood_bg)
	canvas.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y + 1.0, pill.size.x - 2.0, pill.size.y - 2.0), wood_bg)
	canvas.draw_rect(Rect2(pill.position.x, pill.position.y + 2.0, pill.size.x, pill.size.y - 4.0), wood_bg)
	canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.position.y, pill.size.x - 4.0, 1.0), top_rim)
	canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.end.y - 1.0, pill.size.x - 4.0, 1.0), bot_lip)
	# Active selection vermilion lacquer seal stripe along bottom bevel
	if is_sel:
		canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.end.y - 2.0, (pill.size.x - 4.0) * maxf(0.25, _seal_pulse), 2.0), VERMILION_HI)

	var shadow_c := Color(0.05, 0.03, 0.01, 0.72)
	var mid_y := pill.position.y + (pill.size.y - (1.0 if is_sel else 0.0)) * 0.5
	if bool(item.get("structured", false)):
		var name_txt := String(item.name_text)
		var name_fs := int(item.name_fs)
		var name_w := float(item.name_w)
		var sep_gap := float(item.sep_gap)
		var lv_fs := int(item.lv_fs)
		var lv_w := float(item.lv_w)
		var lv_gap := float(item.lv_gap)
		var num_txt := String(item.num_text)
		var num_fs := int(item.num_fs)
		var cur_x := roundf(pill.position.x + maxf(4.0, (pill.size.x - tw) * 0.5))
		var name_col := Color("fff8e6") if (is_sel or is_hov) else Color("f8eed6")
		var name_y := roundf(mid_y + (font_caption.get_ascent(name_fs) - font_caption.get_descent(name_fs)) * 0.5)
		canvas.draw_string(font_caption, Vector2(cur_x + 0.5, name_y + 1.0), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs, shadow_c)
		canvas.draw_string(font_caption, Vector2(cur_x, name_y), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs, name_col)
		cur_x += name_w + sep_gap
		# Clean readable warm-gold LV + bright Crimson Pro numeral (no confusing vertical bar or dot)
		var lv_col := Color("f0d290") if (is_sel or is_hov) else Color("dfc080")
		var num_col := Color("fff0b4") if (is_sel or is_hov) else Color("fbe29c")
		var num_y := roundf(mid_y + (font_num.get_ascent(num_fs) - font_num.get_descent(num_fs)) * 0.5)
		canvas.draw_string(font_caption, Vector2(cur_x + 0.5, num_y + 1.0), "LV", HORIZONTAL_ALIGNMENT_LEFT, -1, lv_fs, shadow_c)
		canvas.draw_string(font_caption, Vector2(cur_x, num_y), "LV", HORIZONTAL_ALIGNMENT_LEFT, -1, lv_fs, lv_col)
		cur_x += lv_w + lv_gap
		canvas.draw_string(font_num, Vector2(cur_x + 0.5, num_y + 1.0), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs, shadow_c)
		canvas.draw_string(font_num, Vector2(cur_x, num_y), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, num_fs, num_col)
	else:
		var text_col := Color("ffefb8") if is_sel else (Color("faf0d7") if is_hov else Color("e8d9bc", 0.92))
		var tx := roundf(pill.position.x + maxf(4.0, (pill.size.x - tw) * 0.5))
		var ty := roundf(mid_y + (font_caption.get_ascent(fsize) - font_caption.get_descent(fsize)) * 0.5)
		canvas.draw_string(font_caption, Vector2(tx + 0.5, ty + 1.0), tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow_c)
		canvas.draw_string(font_caption, Vector2(tx, ty), tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)


func _draw_foreground_overlay() -> void:
	if not is_instance_valid(_vfx_overlay):
		return
	var font_caption := get_theme_font("font", "CaptionLabel")
	var font_title := get_theme_font("font", "SectionLabel")

	# 0. Warm golden lantern hover highlights & landing tags for upstairs / downstairs staircases + subtle prop glint
	var room_r := _room_camera_rect()
	_draw_staircase_hover_highlight(room_r, font_title)
	_draw_prop_hover_glint(room_r)

	# 1. Foreground wooden nameplates (front-row + hovered/selected back-row popped cleanly above all actors)
	if font_caption != null:
		var font_num: Font = font_title if font_title != null else font_caption
		for item in compute_nameplate_layouts():
			if bool(item.get("is_back", false)) and not bool(item.is_sel) and not bool(item.is_hov):
				continue
			_draw_nameplate_item(_vfx_overlay, item, font_caption, font_num)

	# 2. Bright pixel-art gold-leaf & sakura/ember celebration particles!
	for p in _particles:
		var frac := float(p.life) / float(p.max_life)
		var c: Color = p.color
		c.a = (1.0 - frac) * 0.95
		var pos := Vector2(p.pos)
		var sz := float(p.size)
		_vfx_overlay.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), sz, sz), c)

	# 2b. Frameless wordless pixel micro-emotes for circadian & weather living rhythm
	_draw_life_emotes()

	# 3. Frameless Japanese gilded brush-calligraphy celebration callout (clamped safely inside active hall)
	var callout_font: Font = PLAQUE_FONT if PLAQUE_FONT != null else font_title
	var hall_w := _active_hall_width()
	for c in _celebrations:
		var vid := String(c.visual_id)
		if not _actor_foot_points.has(vid) or callout_font == null:
			continue
		var foot: Vector2 = _actor_foot_points[vid]
		var p := clampf(float(c.time) / float(c.duration), 0.0, 1.0)
		var is_lvl := String(c.kind) == "level_up"
		var lift := ease(p, 0.35) * 32.0
		var fade := 1.0 if p < 0.72 else (1.0 - (p - 0.72) / 0.28)
		var headline := String(c.headline)
		var subline := String(c.subline)
		var call_fs := 22
		var hw := callout_font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, call_fs).x
		var sw := font_caption.get_string_size(subline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x if (not subline.is_empty() and font_caption != null) else 0.0
		var half_w := maxf(hw, sw) * 0.5
		var cx := clampf(foot.x, half_w + 12.0, maxf(half_w + 12.0, hall_w - half_w - 12.0))
		var call_pos := Vector2(roundf(cx), roundf(foot.y - 118.0 - lift))

		var halo_c := (GOLD_HI if is_lvl else Color("ffaa4a"))
		halo_c.a = 0.44 * fade
		_vfx_overlay.draw_arc(call_pos + Vector2(0.0, -5.0), 18.0, 0.0, TAU, 24, halo_c, 1.6)
		var shadow_c := Color(0.08, 0.04, 0.02, 0.86 * fade)
		var gold_c := Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, fade) if is_lvl else Color(1.0, 0.88, 0.62, fade)
		for off in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 2.0)]:
			_vfx_overlay.draw_string(callout_font, Vector2(call_pos.x - hw * 0.5, call_pos.y) + off, headline, HORIZONTAL_ALIGNMENT_LEFT, -1, call_fs, shadow_c)
		_vfx_overlay.draw_string(callout_font, Vector2(call_pos.x - hw * 0.5, call_pos.y), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, call_fs, gold_c)

		if not subline.is_empty() and font_caption != null:
			for off in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
				_vfx_overlay.draw_string(font_caption, Vector2(call_pos.x - sw * 0.5, call_pos.y + 17.0) + off, subline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, shadow_c)
			_vfx_overlay.draw_string(font_caption, Vector2(call_pos.x - sw * 0.5, call_pos.y + 17.0), subline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.95, 0.86, 0.98 * fade))


func _draw_prop_hover_glint(room_r: Rect2) -> void:
	# Hibachi, katana, and lanterns already draw bespoke form-fitting hover highlights in _draw_live_props().
	# Reserve this overlay exclusively for the 2F incense censer so props never double-highlight.
	if hovered_prop != "censer" or current_floor != 1 or room_r.size.x <= 1.0 or room_r.size.y <= 1.0:
		return
	var r := _prop_rect_screen(room_r, 73.0, 145.0, 14.0, 6.0)
	if not r.has_area():
		return
	var pulse := (0.78 + 0.22 * sin(elapsed * 5.0)) if motion_enabled else 0.92
	_vfx_overlay.draw_rect(r, Color(0.86, 0.94, 0.98, 0.28 * pulse))
	_vfx_overlay.draw_rect(Rect2(r.position.x + 2.0, r.position.y, maxf(2.0, r.size.x - 4.0), 1.5), Color(0.96, 0.98, 1.0, 0.62 * pulse))


func _draw_staircase_hover_highlight(room_r: Rect2, font_title: Font) -> void:
	if hovered_stairs.is_empty() or room_r.size.x <= 1.0 or room_r.size.y <= 1.0:
		return
	var rx := room_r.position.x
	var ry := room_r.position.y
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0
	var pulse := (0.86 + 0.14 * sin(elapsed * 5.2)) if motion_enabled else 0.96
	var wash_col := Color(1.0, 0.89, 0.54, 0.28 * pulse)
	var tread_wash := Color(1.0, 0.87, 0.48, 0.30 * pulse)
	var rim_col := Color(1.0, 0.96, 0.76, 0.88 * pulse)
	var jamb_col := Color(1.0, 0.86, 0.50, 0.62 * pulse)

	if hovered_stairs == "up" and _stair_up_rect.has_area():
		# Upstairs shoji archway glow + timber jamb rims
		var portal := Rect2(rx + 502.0 * sx, ry + 51.0 * sy, 48.0 * sx, 69.0 * sy)
		_vfx_overlay.draw_rect(portal, wash_col)
		_vfx_overlay.draw_rect(Rect2(rx + 498.0 * sx, ry + 46.0 * sy, 54.0 * sx, 2.0 * sy), jamb_col)
		_vfx_overlay.draw_rect(Rect2(rx + 498.0 * sx, ry + 46.0 * sy, 2.5 * sx, 74.0 * sy), jamb_col)
		_vfx_overlay.draw_rect(Rect2(rx + 549.5 * sx, ry + 46.0 * sy, 2.5 * sx, 74.0 * sy), jamb_col)
		# All 6 Kaidan-dansu treads gleam along their wooden nosing
		var steps := 6
		var step_h := 33
		var base_y := 320
		for s in range(steps):
			var sy_px := float(base_y - (s + 1) * step_h)
			var sx_px := float(442 + s * 12 - 4)
			var sw_px := float(550.0 - sx_px)
			_vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, 8.0 * sy), tread_wash)
			_vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, maxf(2.0, 2.0 * sy)), rim_col)
		# Diagonal wooden handrail catch-light riding the top bevel
		var p0 := Vector2(rx + 440.0 * sx, ry + float(base_y - step_h - 25) * sy)
		var p1 := Vector2(rx + 504.0 * sx, ry + float(base_y - steps * step_h - 25) * sy)
		_vfx_overlay.draw_line(p0, p1, Color(1.0, 0.94, 0.68, 0.72 * pulse), maxf(1.5, 1.8 * sy), false)
		# Carved walnut directional plaque beside landing
		_draw_stair_directional_badge(
			Vector2(rx + 496.0 * sx, clampf(ry + 68.0 * sy, 16.0, size.y - 44.0)),
			true,
			GameText.residence_ui("residence_hall_stage.draw_staircase_hover_highlight") % (current_floor + 2),
			font_title,
			pulse
		)
	elif hovered_stairs == "down" and _stair_down_rect.has_area():
		# Left descending stairwell glow + timber jamb rims
		var portal := Rect2(rx + 8.0 * sx, ry + 78.0 * sy, 40.0 * sx, 112.0 * sy)
		_vfx_overlay.draw_rect(portal, wash_col)
		_vfx_overlay.draw_rect(Rect2(rx + 4.0 * sx, ry + 72.0 * sy, 48.0 * sx, 2.0 * sy), jamb_col)
		_vfx_overlay.draw_rect(Rect2(rx + 4.0 * sx, ry + 76.0 * sy, 2.5 * sx, 114.0 * sy), jamb_col)
		_vfx_overlay.draw_rect(Rect2(rx + 48.0 * sx, ry + 76.0 * sy, 2.5 * sx, 114.0 * sy), jamb_col)
		for step_i in range(5):
			var sy_px := float(76 + 42 + step_i * 12)
			var sx_px := float(6 + 4 + step_i * 3)
			var sw_px := float(44 - 8 - step_i * 4)
			_vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, 6.0 * sy), tread_wash)
			_vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, maxf(2.0, 2.0 * sy)), rim_col)
		_draw_stair_directional_badge(
			Vector2(rx + 58.0 * sx, clampf(ry + 84.0 * sy, 16.0, size.y - 44.0)),
			false,
			GameText.residence_ui("residence_hall_stage.draw_staircase_hover_highlight_2") % current_floor,
			font_title,
			pulse
		)


func _draw_stair_directional_badge(anchor: Vector2, align_right: bool, text: String, font_title: Font, pulse: float) -> void:
	if font_title == null:
		return
	var fs := 13
	var tw := font_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var bw := roundf(tw + 22.0)
	var bh := 26.0
	var bx := (anchor.x - bw - 8.0) if align_right else (anchor.x + 6.0)
	bx = clampf(bx, 10.0, maxf(10.0, _active_hall_width() - bw - 10.0))
	var pill := Rect2(roundf(bx), roundf(anchor.y), bw, bh)
	_vfx_overlay.draw_rect(Rect2(pill.position + Vector2(1.0, 2.5), pill.size), Color(0.05, 0.03, 0.01, 0.28))
	_vfx_overlay.draw_rect(pill, Color("3c281bf0"))
	_vfx_overlay.draw_rect(Rect2(pill.position, Vector2(pill.size.x, 1.5)), Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.65 * pulse))
	_vfx_overlay.draw_rect(Rect2(pill.position.x, pill.end.y - 1.5, pill.size.x, 1.5), Color(0.06, 0.03, 0.01, 0.48))
	var text_col := Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.98)
	var base_y := roundf(pill.get_center().y + (font_title.get_ascent(fs) - font_title.get_descent(fs)) * 0.5)
	_vfx_overlay.draw_string(font_title, Vector2(pill.position.x + 11.0, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)


func _actor_head_anchor(visual_id: String) -> Vector2:
	if not _actor_foot_points.has(visual_id):
		return Vector2(-1.0, -1.0)
	var foot: Vector2 = _actor_foot_points[visual_id]
	var hop_y := float(_actor_hop_y.get(visual_id, 0.0))
	var node := _actor_for_visual(visual_id)
	var head_h := 72.0
	var head_w := 34.0
	if node != null and is_instance_valid(node) and is_instance_valid(node.actor):
		var bounds: Rect2 = node.visible_bounds
		if library != null:
			var idle_b: Rect2 = library.bounds(visual_id, library.default_action(visual_id))
			if idle_b.has_area():
				bounds = idle_b
		if bounds.has_area():
			head_h = clampf(bounds.size.y * absf(float(node.actor.scale.y)), 46.0, 146.0)
			head_w = clampf(bounds.size.x * absf(float(node.actor.scale.x)), 24.0, 76.0)
	var hall_w := _active_hall_width()
	var is_flipped: bool = node != null and is_instance_valid(node.actor) and (bool(node.actor.flip_h) or float(node.actor.scale.x) < 0.0)
	var side := -1.0 if (is_flipped or foot.x > hall_w - 58.0) else 1.0
	if foot.x < 58.0:
		side = 1.0
	var ax := clampf(foot.x + side * (head_w * 0.42 + 12.0), 22.0, maxf(22.0, hall_w - 22.0))
	var ay := clampf(foot.y + hop_y - head_h - 6.0, 56.0, maxf(56.0, size.y - 46.0))
	return Vector2(roundf(ax), roundf(ay))


func _draw_life_emotes() -> void:
	if _life_emotes.is_empty() or not is_instance_valid(_vfx_overlay):
		return
	var p := 2.0
	for em in _life_emotes:
		var vid := String(em.get("visual_id", ""))
		if vid.is_empty() or _has_celebration_for(vid) or not _actor_foot_points.has(vid):
			continue
		var frac := clampf(float(em.life) / maxf(0.1, float(em.max_life)), 0.0, 1.0)
		var fade := minf(1.0, frac / 0.16) * (1.0 if frac < 0.72 else maxf(0.0, (1.0 - frac) / 0.28))
		if fade <= 0.02:
			continue
		var anchor := _actor_head_anchor(vid)
		if anchor.x < 0.0:
			continue
		var phase := float(em.get("phase", 0.0))
		var kind := String(em.get("kind", ""))
		match kind:
			Contract.EMOTE_ZZZ:
				_draw_px_emote_zzz(anchor, frac, fade, phase, p)
			Contract.EMOTE_TEA:
				_draw_px_emote_tea(anchor, frac, fade, phase, p)
			Contract.EMOTE_SPARK:
				_draw_px_emote_spark(anchor, frac, fade, phase, p)
			Contract.EMOTE_EMBER:
				_draw_px_emote_ember(anchor, frac, fade, phase, p)
			Contract.EMOTE_RAIN:
				_draw_px_emote_rain(anchor, frac, fade, phase, p)
			Contract.EMOTE_SNOW:
				_draw_px_emote_snow(anchor, frac, fade, phase, p)


func _draw_px_cell(origin: Vector2, gx: int, gy: int, p: float, col: Color, shadow_a := 0.52, shadow_col := Color(0.11, 0.08, 0.07)) -> void:
	var x := roundf(origin.x + float(gx) * p)
	var y := roundf(origin.y + float(gy) * p)
	if shadow_a > 0.01:
		var sc := Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_a * col.a)
		_vfx_overlay.draw_rect(Rect2(x, y + p * 0.5, p, p), sc)
		_vfx_overlay.draw_rect(Rect2(x + p * 0.5, y + p * 0.5, p, p), Color(sc.r, sc.g, sc.b, sc.a * 0.62))
	_vfx_overlay.draw_rect(Rect2(x, y, p, p), col)


func _draw_px_emote_zzz(anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var specs := [
		{"delay": 0.00, "dx": -1.0, "dy": 4.0, "big": false},
		{"delay": 0.14, "dx": 7.0, "dy": -6.0, "big": false},
		{"delay": 0.28, "dx": 16.0, "dy": -17.0, "big": true},
	]
	var ink := Color(0.08, 0.11, 0.24)
	for s in specs:
		var u := clampf((frac - float(s.delay)) / maxf(0.15, 1.0 - float(s.delay)), 0.0, 1.0)
		if u <= 0.01:
			continue
		var a := fade * minf(1.0, u * 3.5) * (0.98 if bool(s.big) else 0.90)
		var drift := Vector2(sin(elapsed * 2.0 + phase + float(s.delay) * 5.0) * 2.0 + float(s.dx), -u * 11.0 + float(s.dy))
		var o := Vector2(roundf(anchor.x + drift.x), roundf(anchor.y + drift.y))
		var col := Color(0.86, 0.93, 1.0, a)
		if bool(s.big):
			for pt in [[0, 0], [1, 0], [2, 0], [3, 0], [2, 1], [1, 2], [0, 3], [1, 3], [2, 3], [3, 3]]:
				_draw_px_cell(o, int(pt[0]), int(pt[1]), p, col, 0.85, ink)
		else:
			for pt in [[0, 0], [1, 0], [2, 0], [1, 1], [0, 2], [1, 2], [2, 2]]:
				_draw_px_cell(o, int(pt[0]), int(pt[1]), p, col, 0.80, ink)


func _draw_px_emote_tea(anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var bob := sin(elapsed * 2.6 + phase) * 1.5 - frac * 3.0
	var o := Vector2(roundf(anchor.x - 5.0), roundf(anchor.y + 1.0 + bob))
	var cup := Color(0.46, 0.66, 0.56, 0.96 * fade)
	var cup_hi := Color(0.76, 0.88, 0.80, 0.98 * fade)
	var tea := Color(0.60, 0.36, 0.14, 0.96 * fade)
	var saucer := Color(0.30, 0.19, 0.11, 0.95 * fade)
	for gx in range(1, 5):
		_draw_px_cell(o, gx, 0, p, tea, 0.36)
	for gx in range(1, 5):
		_draw_px_cell(o, gx, 1, p, cup_hi if gx == 1 else cup, 0.44)
	for gx in range(1, 5):
		_draw_px_cell(o, gx, 2, p, cup, 0.48)
	for gx in range(0, 6):
		_draw_px_cell(o, gx, 3, p, saucer, 0.52)
	for si in range(2):
		var su := fposmod(elapsed * 0.75 + phase + float(si) * 0.5, 1.0)
		var sa := sin(su * PI) * 0.86 * fade
		var sx := (2 if si == 0 else 4) + int(roundf(sin(su * TAU) * 0.6))
		var sy := -1 - int(floorf(su * 3.2))
		_draw_px_cell(o, sx, sy, p, Color(0.99, 0.97, 0.90, sa), 0.38, Color(0.32, 0.24, 0.18))


func _draw_px_emote_spark(anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var pulse := 0.78 + 0.22 * sin(elapsed * 9.0 + phase)
	var o := Vector2(roundf(anchor.x - 2.0), roundf(anchor.y - 2.0 - frac * 6.0))
	var umber := Color(0.38, 0.21, 0.05)
	var core := Color(1.0, 0.98, 0.84, fade)
	var gold := Color(0.96, 0.72, 0.18, fade * pulse)
	var tip := Color(0.84, 0.54, 0.10, fade * 0.88 * pulse)
	_draw_px_cell(o, 0, 0, p, core, 0.68, umber)
	for pt in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		_draw_px_cell(o, int(pt[0]), int(pt[1]), p, gold, 0.62, umber)
	if pulse > 0.74:
		for pt in [[-2, 0], [2, 0], [0, -2], [0, 2]]:
			_draw_px_cell(o, int(pt[0]), int(pt[1]), p, tip, 0.48, umber)
	var o2 := o + Vector2(8.0, -5.0)
	_draw_px_cell(o2, 0, 0, p, Color(0.98, 0.78, 0.26, fade * 0.90), 0.56, umber)


func _draw_px_emote_ember(anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var flick := sin(elapsed * 11.0 + phase)
	var o := Vector2(roundf(anchor.x - 3.0), roundf(anchor.y + 1.0 - frac * 4.0))
	var outer := Color(0.94, 0.38, 0.14, 0.95 * fade)
	var mid := Color(1.0, 0.72, 0.22, 0.98 * fade)
	var core := Color(1.0, 0.96, 0.78, 0.98 * fade)
	var tip_x := 2 if flick >= 0.0 else 1
	_draw_px_cell(o, tip_x, -1, p, outer, 0.42)
	for gx in range(1, 3):
		_draw_px_cell(o, gx, 0, p, outer, 0.42)
	_draw_px_cell(o, 0, 1, p, outer, 0.48)
	_draw_px_cell(o, 1, 1, p, mid, 0.40)
	_draw_px_cell(o, 2, 1, p, mid, 0.40)
	_draw_px_cell(o, 3, 1, p, outer, 0.48)
	_draw_px_cell(o, 1, 2, p, core, 0.48)
	_draw_px_cell(o, 2, 2, p, mid, 0.48)
	var su := fposmod(elapsed * 1.1 + phase, 1.0)
	_draw_px_cell(o, 2 if flick < 0.0 else 1, -2 - int(floorf(su * 2.5)), p, Color(1.0, 0.78, 0.30, sin(su * PI) * 0.90 * fade), 0.36)


func _draw_px_emote_rain(anchor: Vector2, _frac: float, fade: float, phase: float, p: float) -> void:
	var drop_c := Color(0.28, 0.58, 0.86, 0.95 * fade)
	var hi_c := Color(0.76, 0.92, 1.0, 0.98 * fade)
	var ink := Color(0.08, 0.18, 0.32)
	for i in range(2):
		var u := fposmod(elapsed * 1.35 + phase + float(i) * 0.5, 1.0)
		var a := sin(u * PI) * fade
		if a <= 0.04:
			continue
		var o := Vector2(roundf(anchor.x - 4.0 + float(i) * 7.0 - u * 2.0), roundf(anchor.y - 6.0 + u * 8.0))
		_draw_px_cell(o, 1, 0, p, Color(drop_c.r, drop_c.g, drop_c.b, a * 0.90), 0.58, ink)
		_draw_px_cell(o, 0, 1, p, Color(hi_c.r, hi_c.g, hi_c.b, a * 0.96), 0.60, ink)
		_draw_px_cell(o, 0, 2, p, Color(drop_c.r, drop_c.g, drop_c.b, a * 0.94), 0.60, ink)


func _draw_px_emote_snow(anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var sway := sin(elapsed * 2.2 + phase) * 3.0
	var o := Vector2(roundf(anchor.x - 2.0 + sway), roundf(anchor.y - 5.0 + frac * 7.0))
	var ink := Color(0.14, 0.24, 0.38)
	var core := Color(0.96, 0.99, 1.0, 0.98 * fade)
	var arm := Color(0.46, 0.72, 0.94, 0.95 * fade)
	_draw_px_cell(o, 0, 0, p, core, 0.70, ink)
	for pt in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		_draw_px_cell(o, int(pt[0]), int(pt[1]), p, core, 0.64, ink)
	for pt in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		_draw_px_cell(o, int(pt[0]), int(pt[1]), p, arm, 0.58, ink)
