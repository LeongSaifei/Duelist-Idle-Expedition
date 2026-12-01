@tool
extends "res://scripts/views/shared/interior_stage_base.gd"
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Full-bleed 1120x700 Japanese Tea House ("招贤茶寮") Candidate Stage:
## - 560x350 pure-code procedural pixel Tea House interior (2x nearest-neighbor) + real-time daylight shader
## - Standing animated PixelActors in 1-2 tidy rows on tatami mats (keep_idle_scale = true, zero click shrink)
## - Subtle dark-walnut footplates showing concise hero name & produced material icon
## - Panoramic on entry; clicking a candidate smoothly focuses floor aura, triggers greeting reaction,
##   and shifts standing rows gently left as the dark-walnut 招贤帖 drawer slides out
## - Celebratory vermilion seal & sparkle burst on recruitment; noren sway & shoji light veil on refresh
## - Serene empty scroll ("群贤皆已归帐") when all heroes are recruited

signal candidate_clicked(hero_id: String)
signal empty_clicked
signal prop_interacted(kind: String)
signal doorway_exit_requested

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const TeahouseArt = preload("res://scripts/views/camp/recruit_teahouse_art.gd")
const TeahouseShader = preload("res://assets/camp/teahouse/recruit_teahouse.gdshader")
const ActorLightShader = preload("res://assets/camp/teahouse/teahouse_actor_light.gdshader")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const ZABUTON_GUEST: Texture2D = preload("res://assets/ui/textures/zabuton_guest.png")

const MAX_SLOTS := 10
const UNIFORM_HERO_ZOOM := 1.25 # Matches Residence Hall 2.0x integer room pixel scale (560x350 -> 1120x700)
const BACK_DEPTH_SCALE := 0.88
const FRONT_DEPTH_SCALE := 1.02
const REACTION_PREFERRED := [
	"attack1", "attack", "attack2", "cast", "block", "parry",
	"flagplant", "heal", "drink", "toss", "dash", "step_dash",
]
const REACTION_EXCLUDED := [
	"idle", "death", "dead", "die", "hurt", "hit", "hit_white_silhouette",
	"arrow_move", "arrow_static", "spear", "spear_move", "orb_move", "orb_explode",
	"bolt_move", "shell_move", "shell_explode", "bottle_move", "bottle_impact",
	"dart_move", "bombmove", "bombexplode", "vanish",
	"jump", "fall", "run", "run_fast", "runfast", "walk", "move",
	"going_up", "going_down", "hover", "float", "crouch", "slide", "roll", "smoke",
]

const WOOD_DEEP := Color("3b291c")
const WOOD_DARK := Color("4f3726")
const WOOD_MID := Color("6e4d35")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8d")
const VERMILION := Color("a83f2e")
const VERMILION_HI := Color("cc5640")

var motion_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var season := 0
var elapsed := 0.0

var library: RefCounted
var candidates: Array[Dictionary] = [] # {id, name, visual_id, material, material_name, job}
var selected_id := ""
var hovered_id := ""
var drawer_open := false
var drawer_width := 0.0
var _selection_t := 0.0
var _focus_uv := Vector2(0.50, 0.72)
var _seal_pulse := 0.0
var _refresh_veil := 0.0
var _noren_impulse := 0.0
var _hearth_flare := 0.0
var _lantern_sway := [0.0, 0.0]
var _steam_bursts: Array[Dictionary] = []
var _hovered_prop := ""

var _backdrop: TextureRect
var _backdrop_material: ShaderMaterial
var _markers_layer: Control
var _actors_host: Control
var _actor_nodes: Array[Control] = []
var _vfx_overlay: Control
var _applied_art_key := ""

var _hit_rects := {} # hero_id -> Rect2
var _foot_points := {} # hero_id -> Vector2
var _label_rects := {} # hero_id -> Rect2
var _is_back_map := {} # hero_id -> bool
var _entry_map := {} # hero_id -> Dictionary
var _celebrations: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	configure_stage()
	_rng.seed = 20261126

	_backdrop = make_backdrop("TeahouseBackdrop", TeahouseShader)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_material = _backdrop.material as ShaderMaterial
	add_child(_backdrop)

	_markers_layer = make_overlay("FloorMarkers", _draw_floor_markers)
	add_child(_markers_layer)

	_actors_host = Control.new()
	_actors_host.name = "StandingCandidates"
	_actors_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_actors_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_actors_host)

	for i in range(MAX_SLOTS):
		var preview: Control = PixelActor.new()
		preview.name = "CandidateSlot%d" % i
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.clip_contents = false
		preview.preserve_relative_size = true
		preview.focus_idle_camera = true
		preview.keep_idle_scale = true
		preview.ground_ratio = 0.88
		preview.scale_step = 0.25
		preview.visible = false
		var actor_mat := ShaderMaterial.new()
		actor_mat.shader = ActorLightShader
		preview.actor.material = actor_mat
		preview.actor.animation_finished.connect(_on_slot_animation_finished.bind(preview))
		_actors_host.add_child(preview)
		_actor_nodes.append(preview)

	_vfx_overlay = make_overlay("TeahouseVfxOverlay", _draw_foreground_overlay)
	add_child(_vfx_overlay)

	resized.connect(_layout_candidates)
	MotionGuard.bind(self, _sync_process, false)
	_refresh_backdrop_art()
	_sync_shader_uniforms()
	_sync_process()


func set_character_library(source: RefCounted) -> void:
	library = source
	_sync_actor_visuals()
	_layout_candidates()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for node in _actor_nodes:
		node.set_motion_enabled(enabled)
	if not enabled:
		elapsed = 0.0
		_refresh_veil = 0.0
		_noren_impulse = 0.0
		_particles.clear()
		_celebrations.clear()
		_selection_t = 1.0 if drawer_open else 0.0
		_seal_pulse = 1.0 if drawer_open else 0.0
	_sync_shader_uniforms()
	_sync_process()
	_redraw_all()


func set_environment(new_daylight: Vector3, new_season := 0, level := 1) -> void:
	var changed := not daylight.is_equal_approx(new_daylight) or season != clampi(new_season, 0, 3) or camp_level != clampi(level, 1, 39)
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	camp_level = clampi(level, 1, 39)
	if changed:
		_refresh_backdrop_art()
		_sync_shader_uniforms()
		_redraw_all()


func set_drawer_transition(t: float, target_width: float, is_open: bool) -> void:
	drawer_open = is_open
	_selection_t = clampf(t, 0.0, 1.0)
	drawer_width = target_width * _selection_t
	_layout_candidates()
	_update_focus_uv()
	_sync_shader_uniforms()
	_redraw_all()


func set_selected_candidate(hero_id: String, trigger_reaction := false) -> void:
	selected_id = hero_id
	_seal_pulse = 0.0 if motion_enabled else (1.0 if not hero_id.is_empty() else 0.0)
	_update_focus_uv()
	if trigger_reaction and not hero_id.is_empty():
		_play_candidate_reaction(hero_id)
	_sync_shader_uniforms()
	_redraw_all()


func present_candidates(snapshot: Dictionary, current_selected: String) -> void:
	selected_id = current_selected
	candidates.clear()
	_entry_map.clear()
	var lobby: Array = snapshot.get("lobby", [])
	var members: Dictionary = snapshot.get("members", {})
	var mat_income := {}
	for mrow in snapshot.get("material_rows", []):
		mat_income[String(mrow.get("id", ""))] = int(mrow.get("income", 0))
	var owned_jobs := {}
	for mid in members:
		var md: Dictionary = members[mid]
		if bool(md.get("owned", false)):
			var o_arch := String(md.get("hero", {}).get("archetype", ""))
			if not o_arch.is_empty():
				owned_jobs[o_arch] = true
	for row in lobby:
		var cid := String(row.get("id", ""))
		if cid.is_empty():
			continue
		var hero: Dictionary = row.get("hero", {})
		var member_data: Dictionary = members.get(cid, {})
		var mat_id := String(member_data.get("material", "wood"))
		var arch := String(hero.get("archetype", cid))
		var talent: Dictionary = member_data.get("talent", {})
		var t_sum := 0.0
		for tv in talent.values():
			if tv is float or tv is int:
				t_sum += float(tv) - 1.0
		var entry := {
			"id": cid,
			"name": String(hero.get("name", "?")),
			"job": String(hero.get("job", "")),
			"archetype": arch,
			"visual_id": String(hero.get("visual_id", "")),
			"material": mat_id,
			"material_name": String(member_data.get("material_name", GameText.camp_ui("camp_recruit_dossier.present_candidate.mat_name"))),
			"is_new_mat": mat_id != "wood" and int(mat_income.get(mat_id, 0)) <= 0,
			"is_new_job": not arch.is_empty() and not owned_jobs.has(arch),
			"good_talent": t_sum >= 0.05,
		}
		candidates.append(entry)
		_entry_map[cid] = entry
		if candidates.size() >= MAX_SLOTS:
			break
	if not _entry_map.has(selected_id):
		selected_id = ""
	_sync_actor_visuals()
	_layout_candidates()
	_update_focus_uv()
	_sync_shader_uniforms()
	_redraw_all()


var filter_mode := "all"
var preference_filter := ""


func set_filter_mode(mode: String) -> void:
	var next := mode if mode in ["all", "new_mat", "new_job"] else "all"
	if next == filter_mode:
		return
	filter_mode = next
	_sync_actor_lighting()
	_redraw_all()


func set_preference_filter(pref: String) -> void:
	if pref == preference_filter:
		return
	preference_filter = pref
	_sync_actor_lighting()
	_redraw_all()


func matches_filter(entry: Dictionary) -> bool:
	if filter_mode == "new_mat" and not bool(entry.get("is_new_mat", false)):
		return false
	if filter_mode == "new_job" and not bool(entry.get("is_new_job", false)):
		return false
	if preference_filter == "need_mat":
		var any_new_mat := false
		for c in candidates:
			if bool(c.get("is_new_mat", false)):
				any_new_mat = true
				break
		if any_new_mat and not bool(entry.get("is_new_mat", false)):
			return false
	elif not preference_filter.is_empty():
		if String(entry.get("archetype", "")) != preference_filter:
			return false
	return true


func filtered_candidates() -> Array:
	if filter_mode == "all" and preference_filter.is_empty():
		return candidates
	var out: Array = []
	for entry in candidates:
		if matches_filter(entry):
			out.append(entry)
	return out


func filter_counts() -> Dictionary:
	var nm := 0
	var nj := 0
	for entry in candidates:
		if bool(entry.get("is_new_mat", false)):
			nm += 1
		if bool(entry.get("is_new_job", false)):
			nj += 1
	return {"all": candidates.size(), "new_mat": nm, "new_job": nj}


func candidate_hit_rect(hero_id: String) -> Rect2:
	return _hit_rects.get(hero_id, Rect2())


func candidate_label_rect(hero_id: String) -> Rect2:
	return _label_rects.get(hero_id, Rect2())


func tea_table_rects() -> Array[Rect2]:
	return [
		_prop_rect(22.0, 297.0, 58.0, 28.0),
		_prop_rect(478.0, 297.0, 58.0, 28.0),
	]


func candidate_count() -> int:
	return candidates.size()


func play_recruit_celebration(hero_id: String, hero_name := "") -> void:
	if not motion_enabled:
		return
	var foot: Vector2 = _foot_points.get(hero_id, Vector2(size.x * 0.42, size.y * 0.72))
	_play_candidate_reaction(hero_id)
	_celebrations.append({
		"id": hero_id,
		"pos": foot,
		"label": GameText.camp_ui("recruit_teahouse_stage.play_recruit_celebration.label") if hero_name.is_empty() else GameText.camp_ui("recruit_teahouse_stage.play_recruit_celebration") % hero_name,
		"time": 0.0,
		"duration": 1.35,
	})
	for i in range(18):
		var ang := TAU * float(i) / 18.0 + _rng.randf_range(-0.18, 0.18)
		var spd := _rng.randf_range(55.0, 145.0)
		_particles.append({
			"pos": foot + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-56.0, -14.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 65.0),
			"age": 0.0,
			"life": _rng.randf_range(0.55, 1.05),
			"size": 4.0 if i % 3 == 0 else 3.0,
			"color": GOLD_HI if i % 2 == 0 else VERMILION_HI,
		})
	_redraw_all()


func play_refresh_sway() -> void:
	if not motion_enabled:
		return
	_refresh_veil = 1.0
	_noren_impulse = 1.0
	_sync_shader_uniforms()
	_redraw_all()


func clear_hover_state() -> void:
	var dirty := not hovered_id.is_empty() or not _hovered_prop.is_empty()
	hovered_id = ""
	_hovered_prop = ""
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if dirty:
		_redraw_all()


func reset_session() -> void:
	selected_id = ""
	hovered_id = ""
	_hovered_prop = ""
	filter_mode = "all"
	preference_filter = ""
	drawer_open = false
	drawer_width = 0.0
	_selection_t = 0.0
	_seal_pulse = 0.0
	_refresh_veil = 0.0
	_noren_impulse = 0.0
	_hearth_flare = 0.0
	_celebrations.clear()
	_particles.clear()
	_steam_bursts.clear()
	_sync_shader_uniforms()
	_redraw_all()


func has_active_celebration() -> bool:
	return not _celebrations.is_empty()


func _refresh_backdrop_art() -> void:
	if _backdrop == null:
		return
	var tier := ProceduralBuildings.stage_tier(camp_level)
	var db := 2 if daylight.x >= 0.58 else (1 if daylight.y >= 0.30 else 0)
	var key := "%d_%d_%d" % [tier, db, season]
	if key == _applied_art_key:
		return
	_applied_art_key = key
	_backdrop.texture = TeahouseArt.get_texture(tier, db, season)


func _sync_shader_uniforms() -> void:
	if _backdrop_material == null:
		return
	_backdrop_material.set_shader_parameter("tier", float(ProceduralBuildings.stage_tier(camp_level)))
	_backdrop_material.set_shader_parameter("elapsed", elapsed)
	_backdrop_material.set_shader_parameter("motion_enabled", float(motion_enabled))
	_backdrop_material.set_shader_parameter("focus_uv", _focus_uv)
	_backdrop_material.set_shader_parameter("selection_strength", _selection_t if not selected_id.is_empty() else 0.0)
	_backdrop_material.set_shader_parameter("refresh_veil", _refresh_veil)
	_backdrop_material.set_shader_parameter("hearth_flare", _hearth_flare)
	_sync_actor_lighting()


func _sync_actor_lighting() -> void:
	for node in _actor_nodes:
		if not is_instance_valid(node) or node.actor == null:
			continue
		var mat := node.actor.material as ShaderMaterial
		if mat == null:
			continue
		var cid := String(node.get_meta("candidate_id", ""))
		var is_sel := not cid.is_empty() and cid == selected_id
		var is_hov := not cid.is_empty() and cid == hovered_id
		var is_back := bool(_is_back_map.get(cid, false))
		var matched := cid.is_empty() or not _entry_map.has(cid) or matches_filter(_entry_map[cid])
		node.modulate.a = 1.0 if (matched or is_sel) else 0.34
		mat.set_shader_parameter("selected_boost", _seal_pulse if is_sel else 0.0)
		mat.set_shader_parameter("hover_boost", 1.0 if is_hov else 0.0)
		mat.set_shader_parameter("depth_dim", 0.55 if is_back else 0.0)


func _sync_actor_visuals() -> void:
	for i in range(MAX_SLOTS):
		var node: Control = _actor_nodes[i]
		if i < candidates.size() and library != null:
			var entry: Dictionary = candidates[i]
			var vid := String(entry.visual_id)
			node.visible = true
			node.set_meta("candidate_id", String(entry.id))
			# Strict uniform category-wide ruler matching Residence Hall: preserve true relative sprite proportions.
			node.zoom_ratio = UNIFORM_HERO_ZOOM
			if node.visual_id != vid:
				node.set_visual(library, vid)
			node.set_motion_enabled(motion_enabled)
		else:
			node.visible = false
			node.set_meta("candidate_id", "")


func _layout_candidates() -> void:
	_hit_rects.clear()
	_foot_points.clear()
	_label_rects.clear()
	_is_back_map.clear()
	if size.x < 80.0 or size.y < 80.0:
		return
	var count := candidates.size()
	if count <= 0:
		return

	# Keep standing candidates, cushions, and minimal foot labels strictly inside the open tatami corridor:
	# - Clears left low tea table (x <= 160 at 1120px -> 0.143w) with generous breathing margin
	# - Clears right low tea table (x >= 956 at 1120px -> 0.854w) in panoramic view
	# - Clears right 招贤帖 lacquer dossier (x >= size.x - drawer_width) when open
	var sx := size.x / float(TeahouseArt.W)
	var left_table_end := 80.0 * sx
	var right_table_start := 478.0 * sx
	var panoramic := drawer_width < 80.0
	var right_limit := (right_table_start - 66.0) if panoramic else minf(size.x - drawer_width - 56.0, right_table_start - 66.0)
	var left_limit := left_table_end + (72.0 if panoramic else 58.0)
	if right_limit - left_limit < 180.0:
		left_limit = maxf(left_table_end + 44.0, left_limit - 18.0)
	var span_w := maxf(160.0, right_limit - left_limit)

	var two_rows := count > 4
	var back_count := count / 2 if two_rows else 0
	var front_count := count - back_count
	var back_y := floorf(size.y * 0.618)
	var front_y := floorf(size.y * (0.810 if two_rows else 0.740))
	var back_right_limit := minf(right_limit, size.x * 0.755) if panoramic else right_limit
	var back_span_w := maxf(140.0, back_right_limit - left_limit)

	# Base hero cell matches Residence Hall (168x204 at 1120x700) so front row renders at crisp 2.0x room scale!
	var cell_w := clampf(size.x * 0.15, 118.0, 168.0)
	var cell_h := clampf(size.y * 0.292, 148.0, 204.0)
	var cap_font: Font = Typography.CAPTION

	for i in range(count):
		var node: Control = _actor_nodes[i]
		var entry: Dictionary = candidates[i]
		var cid := String(entry.id)
		var is_back := two_rows and i < back_count
		var row_idx := i if is_back else (i - back_count)
		var row_total := back_count if is_back else front_count

		var frac := 0.5 if row_total <= 1 else (float(row_idx) / float(row_total - 1))
		var margin := 0.14 if (row_total == 2) else (0.04 if (row_total == 3) else 0.0)
		var row_span := back_span_w if is_back else span_w
		var cx := left_limit + lerpf(margin, 1.0 - margin, frac) * row_span
		if is_back and row_total == front_count and row_total > 1:
			cx = minf(back_right_limit, cx + minf(16.0, row_span * 0.03))
		cx = floorf(cx / 2.0) * 2.0
		var fy := back_y if is_back else front_y

		var depth_s := BACK_DEPTH_SCALE if is_back else FRONT_DEPTH_SCALE
		var box_w := roundf(cell_w * depth_s)
		var box_h := roundf(cell_h * depth_s)
		node.zoom_ratio = UNIFORM_HERO_ZOOM
		node.max_display_size = Vector2(roundf(box_w * 0.92), roundf(box_h * 0.88))
		node.size = Vector2(box_w, box_h)
		node.position = Vector2(floorf(cx - box_w * 0.5), floorf(fy - box_h * node.ground_ratio))
		node.arrange()

		var hit_top := 100.0 if is_back else (108.0 if two_rows else 128.0)
		var hit_bot := 24.0 if is_back else 30.0
		_foot_points[cid] = Vector2(cx, fy)
		_is_back_map[cid] = is_back
		_hit_rects[cid] = Rect2(cx - 52.0, fy - hit_top, 104.0, hit_top + hit_bot)

		var label_text := String(entry.name)
		var tw := Typography.text_width(cap_font, label_text, 13) if cap_font != null else 44.0
		var content_w := 14.0 + 5.0 + tw
		var ly := floorf(fy + (12.0 if is_back else 14.0))
		_label_rects[cid] = Rect2(floorf(cx - content_w * 0.5), ly, ceilf(content_w), 18.0)
	_sync_actor_lighting()


func _update_focus_uv() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	if not selected_id.is_empty() and _foot_points.has(selected_id):
		var fp: Vector2 = _foot_points[selected_id]
		_focus_uv = Vector2(clampf(fp.x / size.x, 0.08, 0.92), clampf((fp.y - 44.0) / size.y, 0.25, 0.88))
	else:
		_focus_uv = Vector2(0.50, 0.72)


func _play_candidate_reaction(hero_id: String) -> void:
	if not motion_enabled or library == null:
		return
	for node in _actor_nodes:
		if not node.visible or String(node.get_meta("candidate_id", "")) != hero_id:
			continue
		var frames: SpriteFrames = node.actor.sprite_frames
		if frames == null:
			return
		var default_act := String(library.default_action(node.visual_id))
		var chosen := ""
		# Pick an existing non-looping reaction animation without mutating the shared SpriteFrames resource!
		for pref in REACTION_PREFERRED:
			if pref != default_act and frames.has_animation(pref) and not frames.get_animation_loop(pref):
				chosen = pref
				break
		if chosen.is_empty():
			for anim in frames.get_animation_names():
				var low := String(anim).to_lower()
				if low == default_act or low in REACTION_EXCLUDED:
					continue
				if low.contains("arrow") or low.contains("orb") or low.contains("bolt") or low.contains("effect"):
					continue
				if not frames.get_animation_loop(anim):
					chosen = String(anim)
					break
		if not chosen.is_empty():
			node.play_action(StringName(chosen))
		return


func _on_slot_animation_finished(preview: Control) -> void:
	if not is_instance_valid(preview) or library == null or String(preview.visual_id).is_empty():
		return
	var idle_name: String = library.default_action(preview.visual_id)
	if preview.actor.sprite_frames != null and preview.actor.sprite_frames.has_animation(idle_name):
		preview.play_action(StringName(idle_name))


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled and not Engine.is_editor_hint())


func _process(delta: float) -> void:
	elapsed += delta
	_refresh_veil = maxf(0.0, _refresh_veil - delta * 2.4)
	_noren_impulse = maxf(0.0, _noren_impulse - delta * 1.4)
	_hearth_flare = maxf(0.0, _hearth_flare - delta * 1.15)
	for li in range(2):
		_lantern_sway[li] = maxf(0.0, float(_lantern_sway[li]) - delta * 0.72)
	for i in range(_steam_bursts.size() - 1, -1, -1):
		var sb: Dictionary = _steam_bursts[i]
		sb["age"] = float(sb.age) + delta
		if float(sb.age) >= float(sb.life):
			_steam_bursts.remove_at(i)
			continue
		sb["pos"] = Vector2(sb.pos) + Vector2(sb.vel) * delta
	if not selected_id.is_empty():
		_seal_pulse = move_toward(_seal_pulse, 1.0, delta * 4.5)
	else:
		_seal_pulse = move_toward(_seal_pulse, 0.0, delta * 5.0)

	for i in range(_celebrations.size() - 1, -1, -1):
		_celebrations[i]["time"] = float(_celebrations[i].time) + delta
		if float(_celebrations[i].time) >= float(_celebrations[i].duration):
			_celebrations.remove_at(i)
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["age"] = float(pt.age) + delta
		if float(pt.age) >= float(pt.life):
			_particles.remove_at(i)
			continue
		var vel: Vector2 = pt.vel
		vel.y += 180.0 * delta
		pt["vel"] = vel
		pt["pos"] = Vector2(pt.pos) + vel * delta

	_sync_shader_uniforms()
	_redraw_all()


func _redraw_all() -> void:
	if is_instance_valid(_markers_layer):
		_markers_layer.queue_redraw()
	if is_instance_valid(_vfx_overlay):
		_vfx_overlay.queue_redraw()


func _hit_candidate_at(pos: Vector2) -> String:
	# Iterate front-to-back (reverse order) so front-row candidates capture clicks first!
	for i in range(candidates.size() - 1, -1, -1):
		var cid := String(candidates[i].id)
		var r: Rect2 = _hit_rects.get(cid, Rect2())
		if r.has_point(pos):
			return cid
	return ""


func _prop_rect(ax: float, ay: float, aw: float, ah: float) -> Rect2:
	var sx := size.x / float(TeahouseArt.W)
	var sy := size.y / float(TeahouseArt.H)
	return Rect2(ax * sx, ay * sy, aw * sx, ah * sy)


func _hit_prop_at(pos: Vector2) -> String:
	if size.x < 80.0 or size.y < 80.0:
		return ""
	if _prop_rect(444.0, 134.0, 56.0, 44.0).has_point(pos):
		return "kettle"
	if _prop_rect(38.0, 64.0, 78.0, 114.0).has_point(pos):
		return "noren"
	if _prop_rect(124.0, 44.0, 24.0, 32.0).has_point(pos):
		return "lantern_0"
	if _prop_rect(396.0, 44.0, 24.0, 32.0).has_point(pos):
		return "lantern_1"
	return ""


func doorway_rect() -> Rect2:
	return _prop_rect(38.0, 64.0, 78.0, 114.0)


func _trigger_prop_easter_egg(prop: String) -> void:
	if prop == "kettle":
		_hearth_flare = 1.0
		var sx := size.x / float(TeahouseArt.W)
		var sy := size.y / float(TeahouseArt.H)
		var origin := Vector2(465.0 * sx, 150.0 * sy)
		for i in range(6):
			_steam_bursts.append({
				"pos": origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-4.0, 4.0)),
				"vel": Vector2(_rng.randf_range(-10.0, 12.0), _rng.randf_range(-38.0, -22.0)),
				"age": -float(i) * 0.04,
				"life": _rng.randf_range(0.75, 1.15),
				"size": 6.0 if i % 2 == 0 else 4.0,
			})
		prop_interacted.emit("hearth_crackle")
	elif prop == "noren":
		_noren_impulse = 1.0
		prop_interacted.emit("paper")
	elif prop == "lantern_0":
		_lantern_sway[0] = 1.0
		prop_interacted.emit("lantern_sway")
	elif prop == "lantern_1":
		_lantern_sway[1] = 1.0
		prop_interacted.emit("lantern_sway")
	_sync_shader_uniforms()
	_redraw_all()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit := _hit_candidate_at(mm.position)
		var prop := "" if not hit.is_empty() else _hit_prop_at(mm.position)
		if hovered_id != hit or _hovered_prop != prop:
			var entered_noren := prop == "noren" and _hovered_prop != "noren"
			hovered_id = hit
			_hovered_prop = prop
			var pointer := not hit.is_empty() or not prop.is_empty()
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if pointer else Control.CURSOR_ARROW
			if entered_noren and motion_enabled:
				_noren_impulse = maxf(_noren_impulse, 0.35)
			_sync_actor_lighting()
			_redraw_all()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var hit := _hit_candidate_at(mb.position)
			if not hit.is_empty():
				candidate_clicked.emit(hit)
				return
			var prop := _hit_prop_at(mb.position)
			if prop == "noren":
				_trigger_prop_easter_egg(prop)
				doorway_exit_requested.emit()
				return
			if not prop.is_empty():
				_trigger_prop_easter_egg(prop)
				return
			empty_clicked.emit()


func _draw_floor_markers() -> void:
	if not is_instance_valid(_markers_layer) or size.x < 80.0 or size.y < 80.0:
		return
	var c := _markers_layer
	var sx := size.x / float(TeahouseArt.W)
	var sy := size.y / float(TeahouseArt.H)

	# 1. Subtle animated swaying lower noren fringe on the left archway (upper transom lattice kept 100% unobstructed)
	var n_sway := (sin(elapsed * 2.2) * (2.0 + _noren_impulse * 9.0)) if motion_enabled else 0.0
	if absf(n_sway) > 0.2:
		var nx := 40.0 * sx
		var ny := 104.0 * sy
		var n_col := Color("a63c2c") if ProceduralBuildings.stage_tier(camp_level) >= 3 else Color("304866")
		for f_i in range(3):
			var fx := nx + float(f_i) * 25.0 * sx
			var fw := 23.0 * sx
			var poly := PackedVector2Array([
				Vector2(fx, ny),
				Vector2(fx + fw, ny),
				Vector2(fx + fw + n_sway, ny + 14.0),
				Vector2(fx + n_sway, ny + 14.0),
			])
			c.draw_colored_polygon(poly, Color(n_col.r, n_col.g, n_col.b, 0.72))

	# 2a. Diegetic Noren Exit Archway hover highlight & floating wooden tag ("← 庭院")
	if _hovered_prop == "noren":
		var er := doorway_rect()
		var epulse := 0.84 + 0.16 * sin(elapsed * 4.2) if motion_enabled else 0.92
		c.draw_rect(Rect2(er.position + Vector2(6.0, 4.0), er.size - Vector2(12.0, 6.0)), Color(1.0, 0.88, 0.56, 0.15 * epulse))
		var tw_e := 88.0
		var th_e := 26.0
		var ex := floorf(er.get_center().x - tw_e * 0.5)
		var ey := floorf(er.end.y - 44.0)
		var tr_e := Rect2(ex, ey, tw_e, th_e)
		c.draw_rect(Rect2(tr_e.position + Vector2(0.0, 2.0), tr_e.size), Color(0.05, 0.03, 0.01, 0.42))
		c.draw_rect(tr_e, WOOD_DEEP)
		c.draw_rect(Rect2(tr_e.position + Vector2(2.0, 2.0), tr_e.size - Vector2(4.0, 4.0)), Color("523825"))
		c.draw_rect(Rect2(tr_e.position.x + 2.0, tr_e.position.y, tr_e.size.x - 4.0, 1.5), Color(0.98, 0.86, 0.54, 0.62))
		c.draw_rect(Rect2(tr_e.position.x + 4.0, tr_e.get_center().y - 1.0, 2.0, 2.0), GOLD_HI)
		c.draw_rect(Rect2(tr_e.end.x - 6.0, tr_e.get_center().y - 1.0, 2.0, 2.0), GOLD_HI)
		var e_font: Font = Typography.CAPTION
		var e_txt := GameText.camp_ui("camp_storehouse_stage.draw_dynamic_scene.tag_txt")
		var ew := Typography.text_width(e_font, e_txt, 12)
		Typography.draw_text(c, e_font, Vector2(ex + (tw_e - ew) * 0.5, ey + 17.0), e_txt, 12, Color("fae6b4"))

	# 2b. Subtle lantern sway highlight on clicked lanterns + seasonal drifting petals/leaves/snow in veranda
	for li in range(2):
		var sw := float(_lantern_sway[li])
		if sw > 0.01:
			var lx := (136.0 if li == 0 else 408.0) * sx
			var ly := 62.0 * sy
			var dx := sin(elapsed * 9.5 + float(li) * 1.4) * 5.0 * sw
			c.draw_circle(Vector2(lx + dx, ly), 14.0, Color(1.0, 0.84, 0.42, 0.16 * sw))

	# 3. Subtle rising pixel steam wisps above the iron tea kettle on the right brazier
	var kettle_x := 466.0 * sx
	var kettle_y := 152.0 * sy
	var t := elapsed if motion_enabled else 0.35
	for i in range(4):
		var phs := fposmod(t * 0.24 + float(i) * 0.25, 1.0)
		var st_x := floorf((kettle_x + sin(phs * 5.0 + float(i) * 1.8) * 7.0) / 2.0) * 2.0
		var st_y := floorf((kettle_y - phs * 44.0) / 2.0) * 2.0
		var st_a := sin(phs * PI) * (0.32 + _hearth_flare * 0.22)
		c.draw_rect(Rect2(st_x, st_y, 4.0, 4.0), Color(0.98, 0.96, 0.90, st_a))
		if phs > 0.35:
			c.draw_rect(Rect2(st_x - 2.0, st_y - 2.0, 8.0, 2.0), Color(0.98, 0.96, 0.90, st_a * 0.65))
	for sb in _steam_bursts:
		var age := float(sb.age)
		if age < 0.0:
			continue
		var frac := clampf(age / float(sb.life), 0.0, 1.0)
		var sa := sin(frac * PI) * 0.56
		var sp: Vector2 = sb.pos
		var ssz := float(sb.size)
		c.draw_rect(Rect2(floorf(sp.x / 2.0) * 2.0, floorf(sp.y / 2.0) * 2.0, ssz, ssz), Color(0.99, 0.97, 0.91, sa))

	# 4. Grounded straw enza cushions, slanted sunlight cast shadows, boot contact AO & warm focus rings
	var night_f := clampf(daylight.x, 0.0, 1.0)
	var twi_f := clampf(daylight.y, 0.0, 1.0)
	var shadow_rgb := Color(0.10, 0.07, 0.04).lerp(Color(0.06, 0.07, 0.13), night_f * 0.72)
	var cast_alpha := lerpf(0.24, 0.16, night_f) + twi_f * 0.04
	for entry in candidates:
		var cid := String(entry.id)
		var fp: Vector2 = _foot_points.get(cid, Vector2.ZERO)
		if fp == Vector2.ZERO:
			continue
		var is_sel := cid == selected_id
		var is_hov := cid == hovered_id
		var is_back := bool(_is_back_map.get(cid, false))
		var row_scale := BACK_DEPTH_SCALE if is_back else 1.0

		# 4a. Soft AO shadow grounding the straw cushion onto the tatami mat
		_draw_ellipse(c, fp + Vector2(2.0, 3.0), 47.0 * row_scale, 13.5 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, 0.30))
		_draw_ellipse(c, fp + Vector2(3.0, 4.0), 51.0 * row_scale, 15.0 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, 0.13))

		# 4b. Slanted directional character cast shadow matching shoji veranda sunbeam (down-right)
		_draw_ellipse(c, fp + Vector2(18.0 * row_scale, 5.0 * row_scale), 36.0 * row_scale, 11.0 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, cast_alpha * 0.52))
		_draw_ellipse(c, fp + Vector2(13.0 * row_scale, 3.5 * row_scale), 27.0 * row_scale, 8.2 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, cast_alpha))

		# 4c. Hand-braided circular straw cushion (圆座) with warm spotlight lift on hover/selection
		if ZABUTON_GUEST != null:
			var cw := 86.0 if is_back else 98.0
			var ch := 26.0 if is_back else 30.0
			var mat_tint := Color(1.08, 1.04, 0.96, 1.0) if (is_sel or is_hov) else (Color(0.94, 0.93, 0.92, 1.0) if is_back else Color.WHITE)
			c.draw_texture_rect(ZABUTON_GUEST, Rect2(floorf(fp.x - cw * 0.5), floorf(fp.y - ch * 0.56), cw, ch), false, mat_tint)

		# 4d. Multi-layer boot contact AO directly beneath character boots onto the cushion
		_draw_ellipse(c, fp + Vector2(6.0 * row_scale, 1.5), 24.0 * row_scale, 7.2 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, 0.24))
		_draw_ellipse(c, fp + Vector2(1.0, 0.5), 20.0 * row_scale, 5.6 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, 0.36))
		_draw_ellipse(c, fp + Vector2(0.0, 0.0), 13.0 * row_scale, 3.6 * row_scale, Color(shadow_rgb.r, shadow_rgb.g, shadow_rgb.b, 0.48))

		if is_sel or is_hov:
			var pulse := (0.85 + 0.15 * sin(elapsed * 3.8)) if motion_enabled else 0.95
			var aura_a := (0.30 * _seal_pulse if is_sel else 0.18) * pulse
			for ring in [Vector3(48.0 * row_scale, 14.5 * row_scale, 0.50), Vector3(34.0 * row_scale, 10.5 * row_scale, 0.90)]:
				var col := Color(1.0, 0.84, 0.42, aura_a * ring.z) if is_sel else Color(0.98, 0.90, 0.68, aura_a * ring.z)
				_draw_ellipse(c, fp, ring.x, ring.y, col)
			if is_sel:
				# Crisp vermilion seal ring accent on floor
				var ring_pts := PackedVector2Array()
				for k in range(25):
					var ang := TAU * float(k) / 24.0
					ring_pts.append(fp + Vector2(cos(ang) * 40.0 * row_scale, sin(ang) * 11.5 * row_scale))
				c.draw_polyline(ring_pts, Color(VERMILION_HI.r, VERMILION_HI.g, VERMILION_HI.b, 0.78 * _seal_pulse), 2.0, false)


static func _draw_ellipse(canvas: Control, center: Vector2, rx: float, ry: float, color: Color, segments := 20) -> void:
	if rx <= 0.5 or ry <= 0.5 or color.a <= 0.005:
		return
	var pts := PackedVector2Array()
	pts.resize(segments)
	for k in range(segments):
		var ang := TAU * float(k) / float(segments)
		pts[k] = center + Vector2(cos(ang) * rx, sin(ang) * ry)
	canvas.draw_colored_polygon(pts, color)


func _draw_foreground_overlay() -> void:
	if not is_instance_valid(_vfx_overlay) or size.x < 80.0 or size.y < 80.0:
		return
	var ov := _vfx_overlay

	# 1. Empty tea house state: quiet centered dark-walnut hanging scroll ("群贤皆已归帐")
	if candidates.is_empty():
		var sw := 228.0
		var sh := 64.0
		var sx := floorf((size.x - sw) * 0.5)
		var sy := floorf(size.y * 0.54)
		ov.draw_rect(Rect2(sx, sy + 4.0, sw, sh), Color(0.05, 0.03, 0.02, 0.36))
		ov.draw_rect(Rect2(sx, sy, sw, sh), WOOD_DEEP)
		ov.draw_rect(Rect2(sx + 3.0, sy + 3.0, sw - 6.0, sh - 6.0), WOOD_DARK)
		ov.draw_rect(Rect2(sx + 3.0, sy, sw - 6.0, 1.5), Color(0.96, 0.85, 0.65, 0.32))
		for pt in [Vector2(sx + 7.0, sy + 7.0), Vector2(sx + sw - 9.0, sy + 7.0), Vector2(sx + 7.0, sy + sh - 9.0), Vector2(sx + sw - 9.0, sy + sh - 9.0)]:
			ov.draw_rect(Rect2(pt, Vector2(2.0, 2.0)), GOLD)
		var fnt: Font = Typography.HEADING
		var txt := GameText.camp_ui("camp_management_presenter.update_courtyard_tooltips.v_txt")
		var tw := Typography.text_width(fnt, txt, 18)
		Typography.draw_text(ov, fnt, Vector2(sx + (sw - tw) * 0.5, sy + 39.0), txt, 18, Color("f6ebd0"))
	else:
		# 2. High-legibility boxless tatami-ink foot caption (soft feathered mist clears straw weave, zero hard box!)
		var name_font: Font = Typography.SECTION if Typography.SECTION != null else Typography.CAPTION
		var is_night := daylight.x >= 0.52
		var icon_surface: StringName = &"dark_color" if is_night else &"light"
		for entry in candidates:
			var cid := String(entry.id)
			var fp: Vector2 = _foot_points.get(cid, Vector2.ZERO)
			if fp == Vector2.ZERO:
				continue
			var is_sel := cid == selected_id
			var is_hov := cid == hovered_id
			var matched := matches_filter(entry)
			var dim_a := 1.0 if (matched or is_sel) else 0.36
			var label_text := String(entry.name)
			var tw := Typography.text_width(name_font, label_text, 13)
			var icon_sz := 14.0
			var gap := 5.0
			var total_w := icon_sz + gap + tw
			var lr: Rect2 = _label_rects.get(cid, Rect2(floorf(fp.x - total_w * 0.5), floorf(fp.y + 14.0), ceilf(total_w), 18.0))
			var x0 := floorf(fp.x - total_w * 0.5)
			var y0 := lr.position.y
			var center := Vector2(fp.x, y0 + 9.0)

			# Whisper-soft feathered elliptical washi/night mist directly behind text to calm woven tatami noise (zero hard border/box)
			var mist_rgb := Color("1a1512") if is_night else Color("f8f2e2")
			var mist_boost := (1.18 if (is_sel or is_hov) else 1.0) * dim_a
			_draw_ellipse(ov, center, total_w * 0.5 + 11.0, 11.5, Color(mist_rgb.r, mist_rgb.g, mist_rgb.b, 0.24 * mist_boost), 24)
			_draw_ellipse(ov, center, total_w * 0.5 + 6.0, 9.0, Color(mist_rgb.r, mist_rgb.g, mist_rgb.b, 0.44 * mist_boost), 24)
			_draw_ellipse(ov, center, total_w * 0.5 + 2.0, 6.8, Color(mist_rgb.r, mist_rgb.g, mist_rgb.b, 0.56 * mist_boost), 24)

			# Crisp 14x14 material pixel icon
			var mat_tex := UIIcons.texture_at(String(entry.material), 14, icon_surface)
			if mat_tex != null:
				ov.draw_texture_rect(mat_tex, Rect2(x0, y0 + 2.0, icon_sz, icon_sz), false, Color(1.0, 1.0, 1.0, dim_a))

			var text_pos := Vector2(x0 + icon_sz + gap, y0 + 13.5)
			var text_col: Color
			var halo_col: Color
			if is_night:
				text_col = Color("ffe08c") if is_sel else (Color("fff8e6") if is_hov else Color("f5ebd6"))
				halo_col = Color(0.04, 0.02, 0.01, 0.88 * dim_a)
			else:
				text_col = Color("962413") if is_sel else (Color("170e07") if is_hov else Color("23160c"))
				halo_col = Color(0.99, 0.96, 0.88, 0.86 * dim_a)
			text_col.a *= dim_a

			# Crisp 4-direction subtle contrast halo so every stroke pops sharply against the tatami
			for off in [Vector2(0.0, 1.0), Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(-1.0, 0.0)]:
				Typography.draw_text(ov, name_font, text_pos + off, label_text, 13, halo_col)
			Typography.draw_text(ov, name_font, text_pos, label_text, 13, text_col)

			# Miniature vermilion hanko seal ("新") beside candidates unlocking an unproduced material!
			if bool(entry.get("is_new_mat", false)):
				var sx_n := floorf(x0 + total_w + 4.0)
				var sy_n := floorf(y0 + 2.0)
				ov.draw_rect(Rect2(sx_n, sy_n, 13.0, 13.0), Color(0.68, 0.22, 0.16, 0.92 * dim_a))
				ov.draw_rect(Rect2(sx_n + 1.0, sy_n + 1.0, 11.0, 1.0), Color(0.98, 0.86, 0.62, 0.45 * dim_a))
				var stamp_font: Font = Typography.CAPTION if Typography.CAPTION != null else name_font
				Typography.draw_text(ov, stamp_font, Vector2(sx_n + 2.0, sy_n + 10.5), GameText.camp_ui("recruit_teahouse.badge.new_short"), 9, Color(0.99, 0.95, 0.86, dim_a))

			if is_sel:
				var line_col := Color("f5be6b", 0.92) if is_night else Color("a83220", 0.90)
				ov.draw_rect(Rect2(x0 + icon_sz + gap, y0 + 16.5, tw, 1.5), line_col)
			elif bool(entry.get("good_talent", false)):
				var gold_line := Color("e6c26e", 0.72 * dim_a) if is_night else Color("b5822c", 0.68 * dim_a)
				ov.draw_rect(Rect2(x0 + icon_sz + gap, y0 + 16.5, tw, 1.2), gold_line)

	# 3. Recruitment Celebration Vermilion Seal Stamp & Golden Sparkles
	for pt in _particles:
		var a := 1.0 - clampf(float(pt.age) / float(pt.life), 0.0, 1.0)
		var col: Color = pt.color
		col.a = a
		var sz := float(pt.size)
		var ppos := Vector2(floorf(pt.pos.x / 2.0) * 2.0, floorf(pt.pos.y / 2.0) * 2.0)
		ov.draw_rect(Rect2(ppos, Vector2(sz, sz)), col)

	for cel in _celebrations:
		var frac := clampf(float(cel.time) / float(cel.duration), 0.0, 1.0)
		var pos: Vector2 = cel.pos + Vector2(0.0, -76.0 - frac * 28.0)
		var a := smoothstep(0.0, 0.14, frac) * (1.0 - smoothstep(0.62, 1.0, frac))
		var lbl := String(cel.label)
		var fnt: Font = Typography.SECTION
		var tw := Typography.text_width(fnt, lbl, 15)
		var bw := tw + 24.0
		var bh := 28.0
		var br := Rect2(floorf(pos.x - bw * 0.5), floorf(pos.y - bh * 0.5), bw, bh)
		ov.draw_rect(br, Color(VERMILION.r, VERMILION.g, VERMILION.b, a * 0.94))
		ov.draw_rect(Rect2(br.position.x + 2.0, br.position.y, br.size.x - 4.0, 1.5), Color(1.0, 0.90, 0.72, a * 0.55))
		Typography.draw_text(ov, fnt, Vector2(br.position.x + 12.0, br.position.y + 19.0), lbl, 15, Color(1.0, 0.95, 0.84, a))
