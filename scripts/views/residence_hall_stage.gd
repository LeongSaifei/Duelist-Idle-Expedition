@tool
extends Control
## Immersive full-canvas Japanese Residence Interior Stage ("居所室内大厅"):
## - Pure-code 560x350 procedural 3-floor Machiya inn interior (2x integer pixel scale on 1120x700)
##   with shader-driven daylight/dusk/night beams, radial lantern pools & climate harmony
## - Up to 10 standing animated pixel characters per floor (5x2 staggered rows)
##   with lower floors prioritizing recruited members and upper floors showing remaining heroes
## - Idle-scale locked click reactions & body-only action selection across all 50 Human roles
## - Smooth synchronized selection transition (camera focus, tatami seal pulse, drawer slide)
## - Clickable physical wooden Box-Staircase ("箱阶梯") + smooth vertical floor transitions
## - Dedicated Level-Up ("LV UP!") & Forge celebration VFX right on the standing character

signal character_clicked(visual_id: String)
signal empty_clicked
signal floor_changed(floor_index: int, floor_count: int)
signal prop_interacted(kind: String)

const CharacterPreview = preload("res://scripts/views/pixel_actor.gd")
const InteriorArt = preload("res://scripts/views/residence_interior_art.gd")
const InteriorShader = preload("res://assets/ui/shaders/residence_interior.gdshader")
const UI = preload("res://scripts/views/ui_theme.gd")
const PLAQUE_FONT: Font = preload("res://assets/fonts/profiles/plaque.tres")
const ZABUTON_OWNED: Texture2D = preload("res://assets/ui/samurai/residence/zabuton_owned.png")
const ZABUTON_GUEST: Texture2D = preload("res://assets/ui/samurai/residence/zabuton_guest.png")

const SLOTS_PER_FLOOR := 10
const FLOOR_NUMERALS := ["壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]
const FLOOR_ROOMS := ["大堂", "雅阁", "阁楼", "望星轩"]
const FLOOR_TITLES := ["壹楼·大堂", "贰楼·雅阁", "叁楼·阁楼", "肆楼·望星轩"]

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

var motion_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var season := 0
var moon_phase := 0.5
var elapsed := 0.0

var library: RefCounted
var floors: Array = [] # Array of {"title": String, "is_owned_floor": bool, "entries": Array[Dictionary]}
var current_floor := 0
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

# Scene layers: RoomBackdrop (shader) -> FloorMarkers -> StandingActors (10) -> HallVfxOverlay
var _backdrop: TextureRect
var _backdrop_material: ShaderMaterial
var _markers_layer: Control
var _actors_host: Control
var _actor_nodes: Array[Control] = []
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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 202611

	_backdrop = TextureRect.new()
	_backdrop.name = "RoomBackdrop"
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	_backdrop_material = ShaderMaterial.new()
	_backdrop_material.shader = InteriorShader
	_backdrop.material = _backdrop_material
	add_child(_backdrop)

	_markers_layer = Control.new()
	_markers_layer.name = "FloorMarkers"
	_markers_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_markers_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_markers_layer.draw.connect(_draw_floor_markers)
	add_child(_markers_layer)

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
		preview.actor.animation_finished.connect(_on_slot_animation_finished.bind(preview))
		_actors_host.add_child(preview)
		_actor_nodes.append(preview)

	# Foreground VFX overlay drawn ON TOP of standing actors (sparkles, LV UP banner, chamfered nameplates)
	_vfx_overlay = Control.new()
	_vfx_overlay.name = "HallVfxOverlay"
	_vfx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vfx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_overlay.draw.connect(_draw_foreground_overlay)
	add_child(_vfx_overlay)

	resized.connect(_layout_floor_actors)
	mouse_exited.connect(_on_mouse_exited)
	set_process(not Engine.is_editor_hint() and motion_enabled)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled and not Engine.is_editor_hint())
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
		for c in _celebrations:
			c.time = minf(float(c.time), 0.35)
		_layout_floor_actors()
		_redraw_all()
	else:
		_sync_backdrop_uniforms()


func set_environment(new_daylight: Vector3, new_season := 0, level := 1, new_moon_phase := -1.0) -> void:
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	camp_level = clampi(level, 1, 39)
	if new_moon_phase >= 0.0:
		moon_phase = fposmod(new_moon_phase, 1.0)
	_sync_backdrop_uniforms()
	_redraw_all()


func begin_drawer_transition(is_open: bool, target_width: float) -> void:
	drawer_open = is_open
	_target_drawer_width = target_width if is_open else 0.0
	if is_open:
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
		_fallback_drawer_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fallback_drawer_tween.tween_method(func(val: float):
			_selection_t = val
			drawer_width = target_width * val
			_layout_floor_actors()
			_redraw_all(), _selection_t, target_t, 0.24)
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
		return "拾" + FLOOR_NUMERALS[floor_idx - 10]
	return str(floor_idx + 1)


static func _floor_title_for(floor_idx: int) -> String:
	var room: String = FLOOR_ROOMS[floor_idx] if floor_idx >= 0 and floor_idx < FLOOR_ROOMS.size() else "别馆"
	return "%s楼·%s" % [_floor_numeral(floor_idx), room]


func present_roster(source_library: RefCounted, owned_entries: Array, other_entries: Array, selected_id: String) -> void:
	library = source_library
	selected_visual = selected_id
	floors.clear()

	# Lower floors ALWAYS prioritize recruited/owned members (up to 10 per floor)
	if owned_entries.is_empty():
		floors.append({"title": _floor_title_for(0), "is_owned_floor": true, "entries": []})
	else:
		var idx := 0
		while idx < owned_entries.size():
			var slice := owned_entries.slice(idx, mini(idx + SLOTS_PER_FLOOR, owned_entries.size()))
			var f_idx := floors.size()
			floors.append({"title": _floor_title_for(f_idx), "is_owned_floor": true, "entries": slice})
			idx += SLOTS_PER_FLOOR

	# Upper floors display the remaining (unrecruited / locked / catalog) characters in groups of 10
	if not other_entries.is_empty():
		var idx2 := 0
		while idx2 < other_entries.size():
			var slice2 := other_entries.slice(idx2, mini(idx2 + SLOTS_PER_FLOOR, other_entries.size()))
			var f_idx2 := floors.size()
			floors.append({"title": _floor_title_for(f_idx2), "is_owned_floor": false, "entries": slice2})
			idx2 += SLOTS_PER_FLOOR

	current_floor = clampi(current_floor, 0, maxi(0, floors.size() - 1))
	_sync_floor_actors()
	_layout_floor_actors()
	_redraw_all()


func floor_count() -> int:
	return maxi(1, floors.size())


func floor_info(index: int) -> Dictionary:
	if index >= 0 and index < floors.size():
		return floors[index]
	return {"title": _floor_title_for(0), "is_owned_floor": true, "entries": []}


func floor_plaque_text(index := -1) -> String:
	var idx := current_floor if index < 0 else index
	var info := floor_info(idx)
	var title := String(info.get("title", _floor_title_for(idx)))
	return title if bool(info.get("is_owned_floor", false)) else "%s 名录" % title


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
		go_to_floor(target, animate)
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
		_focus_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_focus_tween.tween_property(self, "_focus_nx", target_norm.x, 0.26)
		_focus_tween.parallel().tween_property(self, "_focus_ny", target_norm.y, 0.26)
		_focus_tween.parallel().tween_property(self, "_seal_pulse", 1.0, 0.28)
		_focus_tween.parallel().tween_method(_on_focus_tween_step, 0.0, 1.0, 0.28)
	else:
		_focus_nx = target_norm.x
		_focus_ny = target_norm.y
		_seal_pulse = 1.0 if drawer_open else 0.0
		_layout_floor_actors()
		_redraw_all()


func _on_focus_tween_step(_step: float) -> void:
	_layout_floor_actors()
	_redraw_all()


func _ordered_entry_indices(entry_count: int, formation: Array[Dictionary]) -> Array[int]:
	var ordered: Array[int] = []
	var back_count := 0
	for slot in formation:
		if bool(slot.is_back):
			back_count += 1
	var front_count := maxi(0, entry_count - back_count)
	for bi in range(back_count):
		ordered.append(front_count + bi)
	for fi in range(front_count):
		ordered.append(fi)
	return ordered


func _slot_norm_for_visual(visual_id: String) -> Vector2:
	if visual_id.is_empty() or current_floor < 0 or current_floor >= floors.size():
		return Vector2.ZERO
	var entries: Array = floors[current_floor].entries
	var formation := _slot_formation(entries.size())
	var ordered_indices := _ordered_entry_indices(entries.size(), formation)
	for draw_idx in range(mini(entries.size(), formation.size())):
		var entry_idx: int = ordered_indices[draw_idx]
		if entry_idx >= 0 and entry_idx < entries.size() and String(entries[entry_idx].visual_id) == visual_id:
			var slot: Dictionary = formation[draw_idx]
			return Vector2(float(slot.nx), float(slot.ny))
	return Vector2.ZERO


func go_to_floor(target_index: int, animate := true) -> void:
	if floors.is_empty():
		return
	var clamped := clampi(target_index, 0, floors.size() - 1)
	if clamped == current_floor:
		return
	var going_up := clamped > current_floor
	current_floor = clamped
	hovered_visual = ""
	_sync_floor_actors()
	if animate and motion_enabled and is_inside_tree():
		if _slide_tween != null:
			_slide_tween.kill()
		# Climbing UP makes the new upper room slide down into view from above!
		_floor_slide = -1.0 if going_up else 1.0
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_method(_set_floor_slide, _floor_slide, 0.0, 0.28)
	else:
		_floor_slide = 0.0
		_layout_floor_actors()
	floor_changed.emit(current_floor, floors.size())
	_redraw_all()


func _set_floor_slide(val: float) -> void:
	_floor_slide = val
	_layout_floor_actors()
	_redraw_all()


func choose_reaction_action(visual_id: String) -> String:
	if library == null:
		return ""
	var frames: SpriteFrames = library.frames(visual_id)
	var default_act := String(library.default_action(visual_id))
	if frames != null:
		for cand in REACTION_PREFERRED:
			if cand != default_act and frames.has_animation(cand) and not frames.get_animation_loop(cand):
				return cand
	var entries: Array = library.entries.get(visual_id, {}).get("animations", [])
	for e in entries:
		var aname := String(e.name)
		if aname != default_act and aname not in REACTION_EXCLUDED:
			if frames == null or not frames.has_animation(aname) or not frames.get_animation_loop(aname):
				return aname
	return ""


func play_reaction(visual_id: String) -> void:
	if not motion_enabled or library == null:
		return
	var node := _actor_for_visual(visual_id)
	if node == null:
		return
	var chosen := choose_reaction_action(visual_id)
	if chosen.is_empty():
		return
	node.play_action(chosen)


func _on_slot_animation_finished(node: Control) -> void:
	if not is_instance_valid(node) or library == null or node.visual_id.is_empty():
		return
	var default_act := String(library.default_action(node.visual_id))
	if String(node.action) != default_act:
		node.play_action(default_act)


func play_level_up_effect(visual_id: String, new_level: int, stat_summary := "") -> void:
	_trigger_celebration(visual_id, "level_up", "晋升 · %d 级" % new_level, stat_summary)


func play_forge_effect(visual_id: String, new_gear: int, stat_summary := "") -> void:
	_trigger_celebration(visual_id, "forge", "淬炼 · +%d" % new_gear, stat_summary)


func _trigger_celebration(visual_id: String, kind: String, headline: String, subline: String) -> void:
	var target_floor := floor_of_visual(visual_id)
	if target_floor >= 0 and target_floor != current_floor:
		go_to_floor(target_floor, false)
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
	var ordered_indices := _ordered_entry_indices(entries.size(), formation)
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


func _slot_formation(count: int) -> Array[Dictionary]:
	# Returns [{nx, ny, depth_scale, is_back}] for 1..10 characters in clean staggered 5x2 formation.
	# In panoramic mode (_selection_t = 0), keeps all characters cleanly left of the right Box-Staircase.
	# When the right drawer opens (_selection_t -> 1), smoothly widens within the unobstructed hall width!
	var out: Array[Dictionary] = []
	var front_xs: Array[float] = []
	var back_xs: Array[float] = []
	var spread := _selection_t
	match clampi(count, 0, SLOTS_PER_FLOOR):
		1:
			front_xs = [0.43]
		2:
			front_xs = [0.30, 0.56]
		3:
			front_xs = [0.22, 0.43, 0.64]
		4:
			front_xs = [0.14, 0.32, 0.50, 0.68]
		5:
			front_xs = [
				lerpf(0.09, 0.105, spread),
				lerpf(0.24, 0.285, spread),
				lerpf(0.39, 0.465, spread),
				lerpf(0.54, 0.645, spread),
				lerpf(0.69, 0.825, spread),
			]
		6:
			front_xs = [0.14, 0.32, 0.50, 0.68]
			back_xs = [0.28, 0.54]
		7:
			front_xs = [0.14, 0.32, 0.50, 0.68]
			back_xs = [0.22, 0.43, 0.64]
		8:
			front_xs = [0.13, 0.31, 0.49, 0.67]
			back_xs = [0.17, 0.35, 0.53, 0.71]
		9:
			front_xs = [
				lerpf(0.085, 0.105, spread),
				lerpf(0.235, 0.285, spread),
				lerpf(0.385, 0.465, spread),
				lerpf(0.535, 0.645, spread),
				lerpf(0.685, 0.825, spread),
			]
			back_xs = [
				lerpf(0.15, 0.19, spread),
				lerpf(0.33, 0.39, spread),
				lerpf(0.51, 0.59, spread),
				lerpf(0.69, 0.79, spread),
			]
		10:
			front_xs = [
				lerpf(0.085, 0.105, spread),
				lerpf(0.235, 0.285, spread),
				lerpf(0.385, 0.465, spread),
				lerpf(0.535, 0.645, spread),
				lerpf(0.685, 0.825, spread),
			]
			back_xs = [
				lerpf(0.120, 0.155, spread),
				lerpf(0.270, 0.335, spread),
				lerpf(0.420, 0.515, spread),
				lerpf(0.570, 0.695, spread),
				lerpf(0.720, 0.875, spread),
			]
	# Order back row FIRST so front-row actors naturally Z-sort in front of back-row actors!
	for bx in back_xs:
		out.append({"nx": bx, "ny": 0.60, "depth_scale": 0.86, "is_back": true})
	for fx in front_xs:
		out.append({"nx": fx, "ny": 0.815, "depth_scale": 1.02, "is_back": false})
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


func _layout_floor_actors() -> void:
	_actor_hit_rects.clear()
	_actor_foot_points.clear()
	_actor_col_pitch.clear()
	_actor_is_back.clear()
	if size.x < 40.0 or size.y < 40.0 or floors.is_empty():
		return
	var hall_w := _active_hall_width()
	var h := size.y
	var slide_y := _floor_slide * h * 0.45
	var room_r := _room_camera_rect()

	if is_instance_valid(_backdrop):
		var tier := _tier()
		var db := _day_bucket()
		var has_up := current_floor < floors.size() - 1
		var room_tex: ImageTexture = InteriorArt.get_room_texture(current_floor, tier, db, season, has_up, moon_phase)
		if _backdrop.texture != room_tex:
			_backdrop.texture = room_tex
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
	var ordered_indices := _ordered_entry_indices(entries.size(), formation)
	var back_count := 0
	for slot in formation:
		if bool(slot.is_back):
			back_count += 1
	var front_count := entries.size() - back_count
	var two_rows := back_count > 0 and front_count > 0
	var max_row_hit_h := maxf(28.0, h * 0.215 - 6.0)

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
		node.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
		node.visible = true

		var depth_s := float(slot.depth_scale)
		var box_w := cell_w * depth_s
		var box_h := cell_h * depth_s
		var foot_x := hall_w * float(slot.nx)
		var foot_y := h * float(slot.ny) + slide_y
		var is_back := bool(slot.is_back)

		# Joyful hop during level-up celebration
		var hop_y := 0.0
		for c in _celebrations:
			if String(c.visual_id) == vid and motion_enabled:
				var ct := float(c.time)
				if ct < 0.36:
					hop_y = -sin((ct / 0.36) * PI) * 14.0

		# Gentle visual height balancing: lift undersized sprites gracefully while keeping tall heroes imposing
		var boost := 1.0
		if library != null:
			var idle_act: String = library.default_action(vid)
			var b: Rect2 = library.bounds(vid, idle_act)
			var density: float = maxf(0.1, library.pixel_density(vid))
			var ref_h: float = maxf(1.0, library.preview_extent(vid.get_slice("/", 0)).y)
			if b.has_area():
				var ratio := clampf((b.size.y / density) / ref_h, 0.35, 1.0)
				boost = clampf(pow(0.78 / ratio, 0.56), 1.0, 1.44)
		node.zoom_ratio = boost
		node.position = Vector2(roundf(foot_x - box_w * 0.5), roundf(foot_y - box_h * node.ground_ratio + hop_y))
		node.size = Vector2(roundf(box_w), roundf(box_h))
		node.max_display_size = Vector2(roundf(box_w * 0.92), roundf(box_h * 0.88))
		node.arrange()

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
	if _last_mouse_pos.x >= 0.0 and _last_mouse_pos.y >= 0.0:
		hovered_visual = _hit_test_actor(_last_mouse_pos)
		hovered_stairs = _hit_test_stairs(_last_mouse_pos) if hovered_visual.is_empty() else ""
		hovered_prop = _hit_test_prop(_last_mouse_pos) if (hovered_visual.is_empty() and hovered_stairs.is_empty()) else ""
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not hovered_visual.is_empty() or not hovered_stairs.is_empty() or not hovered_prop.is_empty()) else Control.CURSOR_ARROW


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
	if is_instance_valid(_vfx_overlay):
		_vfx_overlay.queue_redraw()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	var need_layout := false

	var alive_celeb: Array[Dictionary] = []
	for c in _celebrations:
		c.time = float(c.time) + dt
		if float(c.time) < float(c.duration):
			alive_celeb.append(c)
			if float(c.time) < 0.40:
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

	if need_layout:
		_layout_floor_actors()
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
		hovered_plaque = floors.size() > 1 and hovered_visual.is_empty() and hovered_stairs.is_empty() and wall_plaque_rect().has_point(pos)
		hovered_prop = _hit_test_prop(pos) if (hovered_visual.is_empty() and hovered_stairs.is_empty() and not hovered_plaque) else ""
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not hovered_visual.is_empty() or not hovered_stairs.is_empty() or hovered_plaque or not hovered_prop.is_empty()) else Control.CURSOR_ARROW
		if hovered_visual != prev_hover or hovered_stairs != prev_stair or hovered_plaque != prev_plaque or hovered_prop != prev_prop:
			_redraw_all()
	elif event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		_last_mouse_pos = pos
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and current_floor < floors.size() - 1:
			if _wheel_ready():
				go_to_floor(current_floor + 1, true)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and current_floor > 0:
			if _wheel_ready():
				go_to_floor(current_floor - 1, true)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			empty_clicked.emit()
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var click_pos: Vector2 = event.position
			var hit := _hit_test_actor(click_pos)
			if not hit.is_empty():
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
			if floors.size() > 1 and wall_plaque_rect().has_point(click_pos):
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
	if now - _last_wheel_ms < 260:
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
		prop_interacted.emit("wood")
	elif prop_id == "lantern_1":
		_lantern_vel[1] -= 6.2
		prop_interacted.emit("wood")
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
		prop_interacted.emit("paper")
	elif prop_id == "katana":
		_katana_gleam = 1.0
		prop_interacted.emit("chime")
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
		prop_interacted.emit("paper")
	_redraw_all()


func _hit_test_stairs(pos: Vector2) -> String:
	if pos.x < 0.0 or pos.y < 0.0:
		return ""
	if _stair_up_rect.has_area() and _stair_up_rect.has_point(pos):
		return "up"
	if _stair_down_rect.has_area() and _stair_down_rect.has_point(pos):
		return "down"
	return ""


func _on_mouse_exited() -> void:
	_last_mouse_pos = Vector2(-1.0, -1.0)
	if not hovered_visual.is_empty() or not hovered_stairs.is_empty() or hovered_plaque or not hovered_prop.is_empty():
		hovered_visual = ""
		hovered_stairs = ""
		hovered_plaque = false
		hovered_prop = ""
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		_redraw_all()


func _hit_test_actor(pos: Vector2) -> String:
	# Check front-row actors first (reverse order of _actor_nodes so foreground wins)
	for i in range(SLOTS_PER_FLOOR - 1, -1, -1):
		var node := _actor_nodes[i]
		if not node.visible:
			continue
		var vid := String(node.visual_id)
		if _actor_hit_rects.has(vid) and _actor_hit_rects[vid].has_point(pos):
			return vid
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


func _day_bucket() -> int:
	if daylight.x >= 0.52:
		return 2
	if daylight.y >= 0.42:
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

	# 4. Under-actor golden magic rings & rising light pillars for active Level-Up / Forge!
	_draw_celebration_underlay()


func _draw_live_props(room_r: Rect2, tier: int, night: float) -> void:
	var rx := room_r.position.x
	var ry := room_r.position.y
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0

	# Drifting seasonal courtyard petals (spring), fireflies (summer), maple leaves (autumn), snowflakes (winter)
	if current_floor == 0:
		var win_r := Rect2(rx + 195.0 * sx, ry + 78.0 * sy, 126.0 * sx, 78.0 * sy)
		var petal_c := Color("f7c4d0", 0.78) if season == 0 else (Color("f5e590", 0.55) if season == 1 else (Color("e06a3f", 0.78) if season == 2 else Color("f4f8fc", 0.85)))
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
	var sub_tag := "" if bool(info.get("is_owned_floor", false)) else "名录"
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
	var sub_tag := "" if is_owned_fl else "名录"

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
		var mat_w := 76.0 if is_owned else 66.0
		var mat_h := 24.0 if is_owned else 20.0

		if is_sel or is_hov:
			var pulse := _seal_pulse if is_sel else 1.0
			var hw := mat_w + (10.0 if is_sel else 6.0)
			var hh := mat_h + 4.0
			var glow_a := (0.36 if is_sel else 0.22) * (0.45 + 0.55 * pulse)
			# Soft warm lantern-gold underglow framing the floor cushion
			_markers_layer.draw_rect(Rect2(fx - hw * 0.5 - 4.0, fy - hh * 0.5 - 1.0, hw + 8.0, hh + 4.0), Color(0.95, 0.78, 0.36, glow_a * 0.42))
			_markers_layer.draw_rect(Rect2(fx - hw * 0.5, fy - hh * 0.5 + 1.0, hw, hh), Color(0.98, 0.86, 0.52, glow_a * 0.85))
			# Tactile stepped corner brackets
			var mk := VERMILION_HI if is_sel else GOLD
			mk.a = 0.88 if is_sel else 0.68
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
			var tint := Color(1.08, 1.04, 0.96, 1.0) if (is_sel or is_hov) else Color.WHITE
			_markers_layer.draw_texture_rect(mat_tex, mat_rect, false, tint)
		# Crisp contact shadow directly beneath character boots onto cushion
		_markers_layer.draw_rect(Rect2(fx - 17.0, fy - 1.0, 34.0, 4.0), Color(0.08, 0.05, 0.03, 0.30))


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


func _fit_nameplate(font: Font, hero_name: String, is_owned: bool, level: int, max_pill_w: float) -> Dictionary:
	var candidates: Array[String] = []
	if is_owned:
		candidates = [
			"%s · Lv.%d" % [hero_name, level],
			"%s Lv%d" % [hero_name, level],
			"%s·%d" % [hero_name, level],
		]
	else:
		candidates = [hero_name]
	var full_w := font.get_string_size(candidates[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if full_w + 26.0 <= max_pill_w:
		return {"text": candidates[0], "font_size": 11, "text_w": full_w, "pill_w": roundf(maxf(72.0, full_w + 26.0))}
	for fsize in [11, 10, 9]:
		var pad_x := 16.0 if fsize >= 10 else 10.0
		for cand in candidates:
			var cw := font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			if cw + pad_x <= max_pill_w:
				return {"text": cand, "font_size": fsize, "text_w": cw, "pill_w": roundf(cw + pad_x)}
	var fallback := candidates[candidates.size() - 1]
	var max_text_w := maxf(16.0, max_pill_w - 6.0)
	var trimmed := fallback
	while trimmed.length() > 1 and font.get_string_size(trimmed + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x > max_text_w:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	if trimmed != fallback:
		trimmed += "…"
	var tw := font.get_string_size(trimmed, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	return {"text": trimmed, "font_size": 9, "text_w": tw, "pill_w": minf(max_pill_w, roundf(tw + 6.0))}


func compute_nameplate_layouts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var font_caption := get_theme_font("font", "CaptionLabel")
	if font_caption == null:
		font_caption = ThemeDB.fallback_font
	if font_caption == null or _actor_foot_points.is_empty():
		return out
	var hall_w := _active_hall_width()
	var pill_h := 18.0
	var base_y_off := 12.0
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
		var fit := _fit_nameplate(font_caption, hero_name, is_owned, lvl, max_pill_w)
		var pill_w := float(fit.pill_w)
		var lift := -2.0 * _seal_pulse if is_sel else 0.0
		var py := roundf(foot.y + base_y_off + lift)
		var px := clampf(roundf(foot.x - pill_w * 0.5), 4.0, maxf(4.0, hall_w - 4.0 - pill_w))
		var is_back := bool(_actor_is_back.get(vid_s, false))
		rows[is_back].append({
			"vid": vid_s,
			"foot_x": foot.x,
			"rect": Rect2(px, py, pill_w, pill_h),
			"text": String(fit.text),
			"font_size": int(fit.font_size),
			"text_w": float(fit.text_w),
			"is_sel": is_sel,
			"is_hov": is_hov,
			"is_owned": is_owned,
		})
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


func _draw_foreground_overlay() -> void:
	if not is_instance_valid(_vfx_overlay):
		return
	var font_caption := get_theme_font("font", "CaptionLabel")
	var font_title := get_theme_font("font", "SectionLabel")

	# 0. Warm golden lantern hover highlights & landing tags for upstairs / downstairs staircases + subtle prop glint
	var room_r := _room_camera_rect()
	_draw_staircase_hover_highlight(room_r, font_title)
	_draw_prop_hover_glint(room_r)

	# 1. Carved dark-walnut urushi wooden nameplates ("木札") replacing bright white stickers
	if font_caption != null:
		for item in compute_nameplate_layouts():
			var pill: Rect2 = item.rect
			var is_sel := bool(item.is_sel)
			var is_hov := bool(item.is_hov)
			var is_owned := bool(item.is_owned)
			var tag_text := String(item.text)
			var fsize := int(item.font_size)
			var tw := float(item.text_w)

			var wood_bg := Color("593c26f2") if is_sel else (Color("4e3522e8") if is_hov else Color("382619b8"))
			var top_rim := Color("f5d57d", 0.72) if is_sel else (Color("e3be76", 0.50) if is_hov else Color("a8835a", 0.24))
			var bot_lip := Color(0.06, 0.03, 0.01, 0.45 if (is_sel or is_hov) else 0.26)
			# Soft AO drop shadow onto tatami (whisper-light at rest, deeper on focus)
			_vfx_overlay.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y + 2.0, pill.size.x - 1.0, pill.size.y), Color(0.06, 0.03, 0.01, 0.26 if (is_sel or is_hov) else 0.14))
			# Slim chamfered dark-walnut slip (rivet-free for calm tatami readability)
			_vfx_overlay.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y, pill.size.x - 2.0, pill.size.y), wood_bg)
			_vfx_overlay.draw_rect(Rect2(pill.position.x, pill.position.y + 1.0, pill.size.x, pill.size.y - 2.0), wood_bg)
			_vfx_overlay.draw_rect(Rect2(pill.position.x + 2.0, pill.position.y, pill.size.x - 4.0, 1.0), top_rim)
			_vfx_overlay.draw_rect(Rect2(pill.position.x + 1.0, pill.end.y - 1.0, pill.size.x - 2.0, 1.0), bot_lip)
			# Active selection vermilion lacquer seal stripe along bottom bevel
			if is_sel:
				_vfx_overlay.draw_rect(Rect2(pill.position.x + 2.0, pill.end.y - 2.0, (pill.size.x - 4.0) * maxf(0.25, _seal_pulse), 2.0), VERMILION_HI)
			var text_col := Color("ffefb8") if is_sel else (Color("faf0d7") if is_hov else Color("e8d9bc", 0.92))
			var tx := pill.position.x + maxf(4.0, (pill.size.x - tw) * 0.5)
			var ty := pill.position.y + pill.size.y * 0.5 + float(fsize) * 0.35
			_vfx_overlay.draw_string(font_caption, Vector2(tx + 0.5, ty + 1.0), tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.06, 0.03, 0.01, 0.48))
			_vfx_overlay.draw_string(font_caption, Vector2(tx, ty), tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)

	# 2. Bright pixel-art gold-leaf & sakura/ember celebration particles!
	for p in _particles:
		var frac := float(p.life) / float(p.max_life)
		var c: Color = p.color
		c.a = (1.0 - frac) * 0.95
		var pos := Vector2(p.pos)
		var sz := float(p.size)
		_vfx_overlay.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), sz, sz), c)

	# 3. Frameless Japanese gilded calligraphy & seal aureole celebration callout
	for c in _celebrations:
		var vid := String(c.visual_id)
		if not _actor_foot_points.has(vid) or font_title == null:
			continue
		var foot: Vector2 = _actor_foot_points[vid]
		var p := clampf(float(c.time) / float(c.duration), 0.0, 1.0)
		var is_lvl := String(c.kind) == "level_up"
		var lift := ease(p, 0.35) * 32.0
		var fade := 1.0 if p < 0.72 else (1.0 - (p - 0.72) / 0.28)
		var call_pos := Vector2(foot.x, foot.y - 118.0 - lift)

		var headline := String(c.headline)
		var hw := font_title.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var halo_c := (GOLD_HI if is_lvl else Color("ffaa4a"))
		halo_c.a = 0.48 * fade
		_vfx_overlay.draw_arc(call_pos + Vector2(0.0, -3.0), 17.0, 0.0, TAU, 24, halo_c, 1.8)
		var shadow_c := Color(0.10, 0.06, 0.02, 0.86 * fade)
		var gold_c := Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, fade) if is_lvl else Color(1.0, 0.88, 0.62, fade)
		for off in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 2.0)]:
			_vfx_overlay.draw_string(font_title, Vector2(call_pos.x - hw * 0.5, call_pos.y) + off, headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, shadow_c)
		_vfx_overlay.draw_string(font_title, Vector2(call_pos.x - hw * 0.5, call_pos.y), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, gold_c)

		var subline := String(c.subline)
		if not subline.is_empty() and font_caption != null:
			var sw := font_caption.get_string_size(subline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			for off in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
				_vfx_overlay.draw_string(font_caption, Vector2(call_pos.x - sw * 0.5, call_pos.y + 16.0) + off, subline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, shadow_c)
			_vfx_overlay.draw_string(font_caption, Vector2(call_pos.x - sw * 0.5, call_pos.y + 16.0), subline, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.95, 0.86, 0.98 * fade))


func _draw_prop_hover_glint(room_r: Rect2) -> void:
	if hovered_prop.is_empty() or room_r.size.x <= 1.0 or room_r.size.y <= 1.0:
		return
	var r := Rect2()
	if hovered_prop == "hibachi" and current_floor == 0:
		r = _prop_rect_screen(room_r, 396.0, 140.0, 36.0, 36.0)
	elif hovered_prop == "katana" and current_floor == 0:
		r = _prop_rect_screen(room_r, 54.0, 136.0, 62.0, 38.0)
	elif hovered_prop == "censer" and current_floor == 1:
		r = _prop_rect_screen(room_r, 72.0, 144.0, 16.0, 26.0)
	elif hovered_prop.begins_with("lantern_"):
		var idx := int(hovered_prop.get_slice("_", 1))
		var lantern_xs: Array = [112.0, 408.0] if current_floor == 0 else ([184.0, 338.0] if current_floor == 1 else [156.0, 358.0])
		if idx >= 0 and idx < lantern_xs.size():
			r = _prop_rect_screen(room_r, float(lantern_xs[idx]) - 10.0, 48.0, 20.0, 32.0)
	if not r.has_area():
		return
	var pulse := (0.78 + 0.22 * sin(elapsed * 5.0)) if motion_enabled else 0.92
	_vfx_overlay.draw_rect(r, Color(1.0, 0.91, 0.62, 0.14 * pulse))
	_vfx_overlay.draw_rect(Rect2(r.position.x + 2.0, r.position.y, maxf(2.0, r.size.x - 4.0), 2.0), Color(1.0, 0.94, 0.72, 0.62 * pulse))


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
			"▲ 上%d楼" % (current_floor + 2),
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
			"▼ 下%d楼" % current_floor,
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
	_vfx_overlay.draw_rect(Rect2(pill.position + Vector2(1.0, 3.0), pill.size), Color(0.05, 0.03, 0.01, 0.34))
	_vfx_overlay.draw_rect(pill, Color("3c281bf2"))
	_vfx_overlay.draw_rect(Rect2(pill.position, Vector2(pill.size.x, 1.5)), Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.65 * pulse))
	_vfx_overlay.draw_rect(Rect2(pill.position.x, pill.end.y - 1.5, pill.size.x, 1.5), Color(0.06, 0.03, 0.01, 0.55))
	for pt in [pill.position + Vector2(4.0, 4.0), Vector2(pill.end.x - 6.0, pill.position.y + 4.0)]:
		_vfx_overlay.draw_rect(Rect2(pt, Vector2(2.0, 2.0)), Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.85))
	var text_col := Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.98)
	_vfx_overlay.draw_string(font_title, Vector2(pill.position.x + 11.0, pill.position.y + 18.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
