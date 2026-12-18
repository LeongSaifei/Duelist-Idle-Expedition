@tool
extends Control
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Reusable Living Multi-Building Neighbors Layer ("营地各建筑漫步邻里") for 1120x700 architectural scenes.
## Mounts inside Storehouse (土藏库房), Recruit Teahouse (招贤茶寮), Residence 1F Lobby (居所町家),
## Sparring Dojo (道场), and Headquarters Courtyard (本阵庭院).
## - Driven by each NPC's 4-slot daily routine (CampNpcs.venue_cast) + weather indoor shelter
## - Strolls naturally along safe floor lanes clear of all building hotspots, shelves, heroes, and drawers
## - Left-click triggers venue-specific interaction (venue:<venue_id>) with speech bubble, particles & floating reward popup
## - Right-click / Double-click opens 町街茶亭暖廊 focused on that NPC

signal venue_interact_requested(npc_id: String, venue_id: String)
signal npc_interact_requested(npc_id: String, verb: String)
signal codex_jump_requested(npc_id: String)
signal veranda_jump_requested(npc_id: String)

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const NpcPortrait = preload("res://scripts/views/camp/neighbors/camp_npc_portrait.gd")
const QuickMenu = preload("res://scripts/views/camp/neighbors/camp_npc_quick_menu.gd")
const DilemmaTray = preload("res://scripts/views/camp/neighbors/camp_npc_dilemma_tray.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")

const WOOD_DARK := Color("3b271af2")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8e")
const JADE_HI := Color("a8cc93")
const SEAL_HI := Color("de5b45")
const IVORY := Color("fbf1dc")
const INK := Color("34291f")

var venue_id := "courtyard"
var lanes: Array = [] # Array of {x_min, x_max, y, speed, phase}
var allow_umbrellas := false
var sprite_scale := 2.0
var motion_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var env_context := {"weather_mode": "clear", "phase": "day", "phenomenon": "", "summer_sun": false, "occasion": ""}
var elapsed := 0.0

var actors: Array[Dictionary] = [] # {npc_id, lane_idx, norm_x, target_x, pause, facing, activity, action_label, portrait, hit_ctrl}
var hovered_npc_id := ""
var _bubbles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _npcs_by_id: Dictionary = {}
var _full_snapshot: Dictionary = {}
var _cast_signature := ""
var _overlay: Control
var quick_menu: QuickMenu
var dilemma_tray: DilemmaTray
var _dilemma_hits: Array[Dictionary] = [] # {pair, hit_ctrl, hovered}
var _ambient_pairs: Array[Dictionary] = []
var _ambient_timer := 5.5
var _pending_reply: Dictionary = {} # {npc_id, text, delay}
var _rng := RandomNumberGenerator.new()


func configure_venue(new_venue_id: String, new_lanes: Array, umbrellas := false, scale_px := 2.0) -> void:
	venue_id = new_venue_id
	lanes = new_lanes.duplicate(true)
	allow_umbrellas = umbrellas
	sprite_scale = scale_px
	_cast_signature = ""
	if is_inside_tree():
		_rebuild_cast_if_needed()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 20261129 + absi(venue_id.hash()) % 997

	_overlay = Control.new()
	_overlay.name = "VenueNpcOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	quick_menu = QuickMenu.new()
	quick_menu.name = "VenueNpcQuickMenu"
	quick_menu.outside_click_handler = Callable(self, "_handle_quick_menu_outside_click")
	quick_menu.interact_requested.connect(func(nid: String, verb: String):
		npc_interact_requested.emit(nid, verb)
		if verb.begins_with("venue:"):
			venue_interact_requested.emit(nid, venue_id))
	quick_menu.codex_jump_requested.connect(func(nid: String):
		codex_jump_requested.emit(nid))
	quick_menu.veranda_jump_requested.connect(func(nid: String):
		veranda_jump_requested.emit(nid))
	quick_menu.cycle_requested.connect(_cycle_quick_menu_neighbor)
	add_child(quick_menu)

	dilemma_tray = DilemmaTray.new()
	dilemma_tray.name = "VenueDilemmaTray"
	dilemma_tray.choice_selected.connect(func(pid: String, side: String):
		npc_interact_requested.emit("all", "dilemma:%s:%s" % [pid, side]))
	dilemma_tray.closed.connect(func():
		if is_instance_valid(_overlay):
			_overlay.queue_redraw())
	add_child(dilemma_tray)

	resized.connect(_layout_actors)
	MotionGuard.bind(self, _sync_process, false)
	_rebuild_cast_if_needed()
	_sync_process()


func handle_escape() -> bool:
	if dilemma_tray != null and dilemma_tray.handle_escape():
		return true
	if quick_menu != null and quick_menu.handle_escape():
		return true
	return false


func open_dilemma_for_pair(pair: Dictionary) -> void:
	if dilemma_tray == null or pair.is_empty():
		return
	if quick_menu != null:
		quick_menu.close_menu()
	var mid := (_foot_for(String(pair.a)) + _foot_for(String(pair.b))) * 0.5
	dilemma_tray.open_for_pair(mid, _full_snapshot, pair)
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func active_dilemma_pairs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in _dilemma_hits:
		out.append(d.pair)
	return out


func open_quick_menu_for(npc_id: String) -> void:
	if quick_menu == null or not has_npc(npc_id):
		return
	quick_menu.open_near(_foot_for(npc_id), _full_snapshot, npc_id, venue_id, env_context, daylight)


func _handle_quick_menu_outside_click(local_pos: Vector2) -> bool:
	# 1-click seamless switching: clicking directly on another NPC switches the tray immediately!
	for a in actors:
		var hit: Control = a.hit_ctrl
		if is_instance_valid(hit) and hit.visible and Rect2(hit.position, hit.size).has_point(local_pos):
			var nid := String(a.npc_id)
			if nid == quick_menu.current_npc_id:
				quick_menu.close_menu()
			else:
				open_quick_menu_for(nid)
			return true
	return false


func _cycle_quick_menu_neighbor(direction: int) -> void:
	var ids := active_npc_ids()
	if ids.size() <= 1 or quick_menu == null:
		return
	var idx := ids.find(quick_menu.current_npc_id)
	var next_idx := posmod(idx + direction, ids.size())
	open_quick_menu_for(ids[next_idx])


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for a in actors:
		var p: NpcPortrait = a.portrait
		if is_instance_valid(p):
			p.set_motion_enabled(enabled)
	if quick_menu != null:
		quick_menu.set_motion_enabled(enabled)
	if not enabled:
		_particles.clear()
	_sync_process()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func set_environment(new_daylight: Vector3, new_env := {}) -> void:
	# present() independently refreshes the cast when progression changes.
	if daylight == new_daylight and env_context == new_env and not actors.is_empty():
		return
	daylight = new_daylight
	if not new_env.is_empty():
		env_context = new_env.duplicate(true)
	_rebuild_cast_if_needed()
	_sync_actor_states()
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_full_snapshot, env_context, daylight)
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func present(full_snapshot: Dictionary) -> void:
	_full_snapshot = full_snapshot
	camp_level = maxi(1, int(full_snapshot.get("camp", {}).get("level", 1)))
	_npcs_by_id = full_snapshot.get("camp_npcs", {}).get("by_id", {}).duplicate(true)
	_rebuild_cast_if_needed()
	_sync_actor_states()
	if quick_menu != null and quick_menu.is_open:
		quick_menu.refresh_if_open(_full_snapshot, env_context, daylight)
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _sync_actor_states() -> void:
	var occ := String(env_context.get("occasion", ""))
	for a in actors:
		var nid := String(a.npc_id)
		var info: Dictionary = _npcs_by_id.get(nid, {})
		var sched := CampNpcs.current_schedule_for(nid, env_context, daylight)
		var asleep := bool(sched.get("sleeping", false)) and not bool(info.get("woken_today", false))
		a["sleeping"] = asleep
		var p: NpcPortrait = a.portrait
		if is_instance_valid(p):
			p.set_sleeping(asleep)
			p.set_occasion(occ)
	_sync_social_pairs()


func _sync_social_pairs() -> void:
	_ambient_pairs = CampNpcs.ambient_pairs_in_venue(venue_id, camp_level, env_context, daylight)
	var npcs_data: Dictionary = _full_snapshot.get("camp_npcs", {})
	var done_arr: Array = npcs_data.get("dilemmas_done", [])
	var rem := int(npcs_data.get("dilemmas_remaining", CampNpcs.DILEMMA_DAILY_CAP))
	var wanted: Array[Dictionary] = []
	if rem > 0:
		for pair in _ambient_pairs:
			if has_npc(String(pair.a)) and has_npc(String(pair.b)) and not done_arr.has(String(pair.id)):
				wanted.append(pair)
				if wanted.size() >= 1:
					break
	var prev_ids: Array[String] = []
	for d in _dilemma_hits:
		prev_ids.append(String(d.pair.id))
	var next_ids: Array[String] = []
	for p in wanted:
		next_ids.append(String(p.id))
	if prev_ids == next_ids:
		_raise_interactive_layers()
		_layout_dilemma_hits()
		return
	for d in _dilemma_hits:
		if is_instance_valid(d.hit_ctrl):
			(d.hit_ctrl as Control).queue_free()
	_dilemma_hits.clear()
	for pair in wanted:
		var hit := Control.new()
		hit.name = "DilemmaBadge_" + String(pair.id)
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.size = Vector2(32, 32)
		var rec := {"pair": pair, "hit_ctrl": hit, "hovered": false}
		hit.mouse_entered.connect(func():
			rec["hovered"] = true
			if is_instance_valid(_overlay):
				_overlay.queue_redraw())
		hit.mouse_exited.connect(func():
			rec["hovered"] = false
			if is_instance_valid(_overlay):
				_overlay.queue_redraw())
		hit.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				open_dilemma_for_pair(pair)
				hit.accept_event())
		add_child(hit)
		_dilemma_hits.append(rec)
	_raise_interactive_layers()
	_layout_dilemma_hits()


func _raise_interactive_layers() -> void:
	for d in _dilemma_hits:
		var hit: Control = d.get("hit_ctrl")
		if is_instance_valid(hit):
			move_child(hit, get_child_count() - 1)
	if is_instance_valid(_overlay):
		move_child(_overlay, get_child_count() - 1)
	if is_instance_valid(quick_menu):
		move_child(quick_menu, get_child_count() - 1)
	if is_instance_valid(dilemma_tray):
		move_child(dilemma_tray, get_child_count() - 1)


func _dilemma_seal_origin(pair: Dictionary) -> Vector2:
	var mid := (_foot_for(String(pair.a)) + _foot_for(String(pair.b))) * 0.5
	var max_x := maxf(8.0, size.x - 28.0) if size.x > 40.0 else maxf(8.0, mid.x - 10.0)
	var max_y := maxf(8.0, size.y - 24.0) if size.y > 40.0 else maxf(8.0, mid.y - 24.0)
	return Vector2(clampf(floorf(mid.x - 10.0), 8.0, max_x), clampf(floorf(mid.y - 24.0), 8.0, max_y))


func _layout_dilemma_hits() -> void:
	for d in _dilemma_hits:
		var hit: Control = d.hit_ctrl
		if not is_instance_valid(hit):
			continue
		var origin := _dilemma_seal_origin(d.pair)
		var max_hy := maxf(4.0, size.y - 34.0) if size.y > 40.0 else maxf(4.0, origin.y - 6.0)
		hit.position = Vector2(maxf(2.0, origin.x - 6.0), clampf(origin.y - 6.0, 4.0, max_hy))


func active_npc_ids() -> Array[String]:
	var out: Array[String] = []
	for a in actors:
		out.append(String(a.npc_id))
	return out


func actor_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for a in actors:
		var h: Control = a.hit_ctrl
		if is_instance_valid(h) and h.visible:
			out.append(Rect2(h.position, h.size))
	return out


func has_npc(npc_id: String) -> bool:
	for a in actors:
		if String(a.npc_id) == npc_id:
			return true
	return false


func show_bubble(npc_id: String, text: String, is_heart := false) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	var found := false
	for a in actors:
		if String(a.npc_id) == npc_id:
			found = true
			var p: NpcPortrait = a.portrait
			if is_instance_valid(p):
				p.trigger_reaction(is_heart)
			break
	if not found:
		return
	for b in _bubbles:
		if String(b.get("npc_id", "")) == npc_id:
			b["text"] = clean
			b["life"] = 0.0
			b["max_life"] = 3.6
			b["heart"] = is_heart
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()
			return
	_bubbles.append({"npc_id": npc_id, "text": clean, "life": 0.0, "max_life": 3.6, "heart": is_heart})
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func apply_venue_feedback(result: Dictionary) -> void:
	if not bool(result.get("ok", false)):
		return
	var verb := String(result.get("verb", "greet"))
	if verb == "dilemma":
		var wid := String(result.get("npc_id", ""))
		var lid := String(result.get("partner_id", ""))
		var wline := String(result.get("custom_line", ""))
		var lline := String(result.get("partner_line", ""))
		var ldelta := int(result.get("partner_delta", 0))
		var rew := String(result.get("reward_text", ""))
		if has_npc(wid):
			show_bubble(wid, wline, true)
			var wpop := GameText.npc_interactions("camp_courtyard_neighbors.apply_venue_feedback.wpop")
			if not rew.is_empty():
				wpop = CopyFormat.meta(wpop, rew)
			_popups.append({"npc_id": wid, "text": wpop, "negative": false, "life": 0.0, "max_life": 2.0})
			_spawn_venue_particles(_foot_for(wid) - Vector2(0.0, 38.0))
		if has_npc(lid):
			show_bubble(lid, lline, false)
			if ldelta < 0:
				_popups.append({"npc_id": lid, "text": GameText.npc_interactions("camp_courtyard_neighbors.apply_venue_feedback.text"), "negative": true, "life": 0.0, "max_life": 1.85})
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()
		return
	var nid := String(result.get("npc_id", ""))
	if not has_npc(nid):
		return
	var line := CampNpcs.feedback_line(result, env_context)
	var delta := int(result.get("bond_delta", 0))
	var rew := String(result.get("reward_text", ""))
	var tag := String(result.get("play_tag", ""))
	var is_wake := String(result.get("verb", "")) == "wake" or delta < 0
	show_bubble(nid, line, delta > 0)
	if delta != 0:
		var foot := _foot_for(nid)
		var pop := GameText.npc_interactions("camp_neighbors_stage.play_interaction_vfx.pop_txt") if is_wake else GameText.npc_interactions("camp_courtyard_neighbors.apply_venue_feedback.pop")
		if not is_wake:
			if not rew.is_empty():
				pop = CopyFormat.meta(pop, rew)
			elif not tag.is_empty():
				pop = CopyFormat.meta(tag, pop)
		_popups.append({
			"npc_id": nid,
			"text": pop,
			"negative": is_wake,
			"life": 0.0,
			"max_life": 1.85,
		})
		if not is_wake:
			_spawn_venue_particles(foot - Vector2(0.0, 38.0))
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _spawn_venue_particles(origin: Vector2) -> void:
	if not motion_enabled:
		return
	var col_a := GOLD_HI
	var col_b := JADE_HI
	match venue_id:
		"storehouse":
			col_a = GOLD_HI
			col_b = Color("b8c8d2")
		"teahouse":
			col_a = Color("f4b8c8")
			col_b = GOLD_HI
		"residence":
			col_a = Color("f7ecd4")
			col_b = JADE_HI
		"dojo":
			col_a = SEAL_HI
			col_b = GOLD_HI
	for i in range(8):
		var ang := -PI * 0.85 + (PI * 0.70) * (float(i) / 7.0) + _rng.randf_range(-0.16, 0.16)
		var spd := _rng.randf_range(28.0, 56.0)
		_particles.append({
			"pos": origin + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 16.0),
			"col": col_a if i % 2 == 0 else col_b,
			"size": 4.0 if i % 2 == 0 else 3.0,
			"life": 0.0,
			"max_life": _rng.randf_range(0.55, 0.90),
		})


func _foot_for(npc_id: String) -> Vector2:
	for a in actors:
		if String(a.npc_id) == npc_id:
			var lane: Dictionary = lanes[int(a.lane_idx)]
			return Vector2(floorf(float(a.norm_x) * size.x), floorf(float(lane.y) * size.y))
	return size * 0.5


func _rebuild_cast_if_needed() -> void:
	if lanes.is_empty():
		return
	var cast := CampNpcs.venue_cast(venue_id, camp_level, env_context, daylight, lanes.size())
	var sig_parts: Array[String] = []
	for row in cast:
		sig_parts.append("%s:%s" % [String(row.id), String(row.activity)])
	var sig := "|".join(sig_parts)
	if sig == _cast_signature and actors.size() == cast.size():
		return
	_cast_signature = sig
	for a in actors:
		if is_instance_valid(a.portrait):
			(a.portrait as Control).queue_free()
		if is_instance_valid(a.hit_ctrl):
			(a.hit_ctrl as Control).queue_free()
	actors.clear()
	var next_ids := {}
	for row in cast:
		next_ids[String(row.id)] = true
	for i in range(_bubbles.size() - 1, -1, -1):
		if not next_ids.has(String(_bubbles[i].get("npc_id", ""))):
			_bubbles.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		if not next_ids.has(String(_popups[i].get("npc_id", ""))):
			_popups.remove_at(i)

	for i in range(mini(cast.size(), lanes.size())):
		var row: Dictionary = cast[i]
		var nid := String(row.id)
		var lane: Dictionary = lanes[i]
		var act_text := String(row.get("activity", GameText.npc_interactions("camp_npcs.current_schedule_for.activity")))
		var verb_text := String(row.get("action_label", GameText.npc_interactions("camp_npcs.venue_interaction_spec")))

		var portrait := NpcPortrait.new()
		portrait.name = "VenueNpc_" + nid
		portrait.configure(nid, false, sprite_scale)
		portrait.set_motion_enabled(motion_enabled)
		add_child(portrait)

		var hit := Control.new()
		hit.name = "VenueHit_" + nid
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.mouse_entered.connect(func():
			hovered_npc_id = nid
			if is_instance_valid(_overlay):
				_overlay.queue_redraw())
		hit.mouse_exited.connect(func():
			if hovered_npc_id == nid:
				hovered_npc_id = ""
				if is_instance_valid(_overlay):
					_overlay.queue_redraw())
		hit.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_RIGHT or (mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click):
					if quick_menu != null:
						quick_menu.close_menu()
					veranda_jump_requested.emit(nid)
					hit.accept_event()
				elif mb.button_index == MOUSE_BUTTON_LEFT:
					open_quick_menu_for(nid)
					hit.accept_event())
		add_child(hit)

		var mid_x := lerpf(float(lane.x_min), float(lane.x_max), 0.35 + 0.30 * float(i % 2))
		actors.append({
			"npc_id": nid,
			"name": String(row.name),
			"lane_idx": i,
			"norm_x": mid_x,
			"target_x": float(lane.x_max) if i % 2 == 0 else float(lane.x_min),
			"pause": float(lane.get("phase", 1.2)) * 0.65,
			"facing": 1 if i % 2 == 0 else -1,
			"activity": act_text,
			"action_label": verb_text,
			"sleeping": bool(row.get("sleeping", false)),
			"portrait": portrait,
			"hit_ctrl": hit,
		})
	_raise_interactive_layers()
	_sync_actor_states()
	_layout_actors()


func _layout_actors() -> void:
	if size.x < 40.0 or size.y < 40.0 or lanes.is_empty():
		return
	for a in actors:
		var lane: Dictionary = lanes[int(a.lane_idx)]
		var fx := floorf((float(a.norm_x) * size.x) / 2.0) * 2.0
		var fy := floorf((float(lane.y) * size.y) / 2.0) * 2.0
		var pw := 64.0 * (sprite_scale / 2.0)
		var ph := 76.0 * (sprite_scale / 2.0)
		var portrait: NpcPortrait = a.portrait
		if is_instance_valid(portrait):
			portrait.position = Vector2(fx - pw * 0.5, fy - ph + 6.0)
			portrait.size = Vector2(pw, ph)
			portrait.set_facing(int(a.facing))
		var hit: Control = a.hit_ctrl
		if is_instance_valid(hit):
			var hw := 48.0
			var hh := 54.0 if String(a.npc_id).begins_with("pet_") else 68.0
			hit.position = Vector2(fx - hw * 0.5, fy - hh + 4.0)
			hit.size = Vector2(hw, hh)


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled and not Engine.is_editor_hint())


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	var moved := false
	for a in actors:
		if bool(a.get("sleeping", false)):
			continue
		var lane: Dictionary = lanes[int(a.lane_idx)]
		if float(a.pause) > 0.0:
			a.pause = float(a.pause) - dt
			continue
		var cur_x := float(a.norm_x)
		var tgt_x := float(a.target_x)
		var spd := float(lane.get("speed", 20.0)) / maxf(400.0, size.x)
		a.facing = 1 if tgt_x >= cur_x else -1
		cur_x = move_toward(cur_x, tgt_x, spd * dt)
		a.norm_x = cur_x
		moved = true
		if absf(cur_x - tgt_x) <= 0.004:
			a.pause = _rng.randf_range(2.8, 5.4)
			a.target_x = _rng.randf_range(float(lane.x_min), float(lane.x_max))

	for i in range(_bubbles.size() - 1, -1, -1):
		_bubbles[i]["life"] = float(_bubbles[i]["life"]) + dt
		if float(_bubbles[i]["life"]) >= float(_bubbles[i]["max_life"]):
			_bubbles.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["life"] = float(_popups[i]["life"]) + dt
		if float(_popups[i]["life"]) >= float(_popups[i]["max_life"]):
			_popups.remove_at(i)
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["life"] = float(pt["life"]) + dt
		pt["pos"] = Vector2(pt["pos"]) + Vector2(pt["vel"]) * dt
		pt["vel"] = Vector2(pt["vel"]) + Vector2(0.0, 32.0) * dt
		if float(pt["life"]) >= float(pt["max_life"]):
			_particles.remove_at(i)

	if moved:
		_layout_actors()
		_layout_dilemma_hits()
	# Silent NPC-to-NPC ambient banter when a social pair is awake together in this venue!
	if not _pending_reply.is_empty():
		_pending_reply["delay"] = float(_pending_reply["delay"]) - dt
		if float(_pending_reply["delay"]) <= 0.0:
			var r_id := String(_pending_reply.get("npc_id", ""))
			var r_txt := String(_pending_reply.get("text", ""))
			_pending_reply = {}
			if has_npc(r_id):
				show_bubble(r_id, r_txt, false)
	elif not _ambient_pairs.is_empty() and (quick_menu == null or not quick_menu.is_open) and (dilemma_tray == null or not dilemma_tray.is_open):
		_ambient_timer -= dt
		if _ambient_timer <= 0.0:
			_ambient_timer = _rng.randf_range(8.5, 13.0)
			var pair: Dictionary = _ambient_pairs[_rng.randi() % _ambient_pairs.size()]
			if has_npc(String(pair.a)) and has_npc(String(pair.b)):
				show_bubble(String(pair.a), String(pair.get("ambient_a", "")), false)
				_pending_reply = {"npc_id": String(pair.b), "text": String(pair.get("ambient_b", "")), "delay": 2.1}
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	if size.x < 40.0 or size.y < 40.0 or lanes.is_empty():
		return
	var ov := _overlay
	var font := Typography.CAPTION
	var wmode := String(env_context.get("weather_mode", "clear"))
	var carry_umbrella := allow_umbrellas and wmode in ["rain", "moderate_rain", "light_snow", "severe", "lightning"]

	for a in actors:
		var nid := String(a.npc_id)
		var lane: Dictionary = lanes[int(a.lane_idx)]
		var foot := Vector2(floorf(float(a.norm_x) * size.x), floorf(float(lane.y) * size.y))
		var is_pet := nid.begins_with("pet_")
		var info: Dictionary = _npcs_by_id.get(nid, {})
		var _venue_done := bool(info.get("venue_done_today", false))
		var asleep := bool(a.get("sleeping", false))

		# Subtle grounded contact shadow beneath feet
		ov.draw_rect(Rect2(foot.x - 14.0, foot.y - 2.0, 28.0, 4.0), Color(0.05, 0.03, 0.01, 0.24))

		# Outdoor oil-paper umbrella in rain/snow (not when sleeping)
		if carry_umbrella and not is_pet and not asleep:
			var uy := foot.y - 68.0
			ov.draw_rect(Rect2(foot.x - 16.0, uy, 32.0, 4.0), Color("b83c2c"))
			ov.draw_rect(Rect2(foot.x - 12.0, uy - 3.0, 24.0, 4.0), Color("de5b45"))
			ov.draw_rect(Rect2(foot.x - 6.0, uy - 5.0, 12.0, 2.0), Color("b83c2c"))
			ov.draw_rect(Rect2(foot.x - 1.0, uy + 4.0, 2.0, 18.0), Color("593b24"))

		# Subtle 6px Japanese micro-ornament for truly scarce personal beats (birthday > story > keepsake > spouse; no blanket festival red-dot clutter!)
		if not asleep:
			var my := floorf(foot.y - (52.0 if is_pet else 72.0))
			var mx := floorf(foot.x + 14.0)
			if bool(info.get("is_birthday_today", false)) and not bool(info.get("birthday_done_today", false)):
				ov.draw_circle(Vector2(mx, my), 4.0, Color("f58fa4", 0.94))
				ov.draw_circle(Vector2(mx, my), 1.6, Color("fae294"))
			elif bool(info.get("story_available", false)):
				ov.draw_rect(Rect2(mx - 3.0, my - 2.0, 6.0, 4.0), Color("e8c468", 0.92))
				ov.draw_rect(Rect2(mx - 1.0, my - 1.0, 2.0, 2.0), Color("b83c2c"))
			elif bool(info.get("keepsake_claimable", false)):
				ov.draw_rect(Rect2(mx - 3.0, my - 2.5, 6.0, 5.0), Color("d9ad52", 0.94))
				ov.draw_rect(Rect2(mx - 1.0, my - 1.0, 2.0, 2.0), Color("fff4d4"))
			elif bool(info.get("is_spouse", false)):
				ov.draw_circle(Vector2(mx - 2.0, my), 2.4, Color("c9382e", 0.94))
				ov.draw_circle(Vector2(mx + 2.0, my), 2.4, Color("c9382e", 0.94))
				ov.draw_circle(Vector2(mx, my), 1.4, Color("fae294"))

		# Quiet hover ground pool + compact walnut nameplate (ZERO idle overhead diamonds or action pill boxes!)
		if nid == hovered_npc_id and font != null:
			ov.draw_circle(foot + Vector2(0.0, -3.0), 18.0, Color(0.68, 0.78, 0.96, 0.14) if asleep else Color(0.98, 0.84, 0.52, 0.16))
			var main_txt := (GameText.npc_interactions("camp_courtyard_neighbors.draw_overlay.label_txt") % String(a.name)) if asleep else String(a.name)
			var mw := Typography.text_width(font, main_txt, 11)
			var pw := mw + 16.0
			var ph := 18.0
			var px := clampf(floorf(foot.x - pw * 0.5), 10.0, maxf(10.0, size.x - pw - 10.0))
			var py := minf(size.y - ph - 6.0, floorf(foot.y + 4.0))
			ov.draw_rect(Rect2(px + 1.0, py + 2.0, pw, ph), Color(0.05, 0.03, 0.02, 0.24))
			ov.draw_rect(Rect2(px + 2.0, py, pw - 4.0, ph), Color("202536e8") if asleep else Color("302016e8"))
			ov.draw_rect(Rect2(px, py + 2.0, pw, ph - 4.0), Color("202536e8") if asleep else Color("302016e8"))
			ov.draw_rect(Rect2(px + 2.0, py + ph - 1.5, pw - 4.0, 1.5), Color("7b9cd0", 0.75) if asleep else Color("d9ad52", 0.75))
			Typography.draw_text(ov, font, Vector2(px + 8.0, py + 13.0), main_txt, 11, IVORY)

	# Restrained antique-vermilion Dual-NPC Dilemma wooden seal ("议") midway between active debate partners!
	if (dilemma_tray == null or not dilemma_tray.is_open) and (quick_menu == null or not quick_menu.is_open):
		for d in _dilemma_hits:
			var pair: Dictionary = d.pair
			if not has_npc(String(pair.a)) or not has_npc(String(pair.b)):
				continue
			var origin := _dilemma_seal_origin(pair)
			var bob := sin(elapsed * 2.4) * 1.2 if motion_enabled else 0.0
			var hov := bool(d.get("hovered", false))
			var bx := origin.x
			var by := floorf(origin.y + bob)
			ov.draw_rect(Rect2(bx + 1.0, by + 2.0, 20.0, 19.0), Color(0.05, 0.03, 0.01, 0.26))
			ov.draw_rect(Rect2(bx + 2.0, by, 16.0, 19.0), Color("a84032") if hov else Color("8c362a", 0.90))
			ov.draw_rect(Rect2(bx, by + 2.0, 20.0, 15.0), Color("a84032") if hov else Color("8c362a", 0.90))
			ov.draw_rect(Rect2(bx + 3.0, by + 1.0, 14.0, 1.0), Color("e8cfa0", 0.65))
			if font != null:
				var gw := Typography.text_width(font, GameText.npc_interactions("camp_courtyard_neighbors.draw_overlay.gw"), 11)
				Typography.draw_text(ov, font, Vector2(floorf(bx + 10.0 - gw * 0.5), by + 13.0), GameText.npc_interactions("camp_courtyard_neighbors.draw_overlay.gw"), 11, Color("f7ecd4"))

	# Pixel particles
	for pt in _particles:
		var life := float(pt.get("life", 0.0))
		var ml := maxf(0.1, float(pt.get("max_life", 0.7)))
		var a := clampf(1.0 - life / ml, 0.0, 1.0)
		var c: Color = pt.get("col", GOLD_HI)
		c.a *= a
		var sz := float(pt.get("size", 3.0))
		var pos: Vector2 = pt.get("pos", Vector2.ZERO)
		ov.draw_rect(Rect2(floorf(pos.x), floorf(pos.y), sz, sz), c)

	# Stepped-pixel handmade washi speech bubbles
	if font != null:
		for b in _bubbles:
			var life := float(b.get("life", 0.0))
			var max_life := maxf(0.1, float(b.get("max_life", 3.6)))
			var fade := 1.0 if not motion_enabled else (minf(1.0, (life + 0.16) * 6.0) * clampf((max_life - life) * 2.2, 0.0, 1.0))
			if fade <= 0.02:
				continue
			var nid := String(b.get("npc_id", ""))
			if not has_npc(nid):
				continue
			var foot := _foot_for(nid)
			var txt := String(b.get("text", ""))
			var tw := Typography.text_width(font, txt, 11)
			var bw := tw + 22.0
			var bh := 24.0
			var bx := clampf(floorf(foot.x - bw * 0.5), 14.0, maxf(14.0, size.x - bw - 14.0))
			var by := clampf(floorf(foot.y - (70.0 if nid.begins_with("pet_") else 88.0)), 44.0, size.y - bh - 16.0)
			var paper_c := Color(0.96, 0.93, 0.85, 0.97 * fade)
			ov.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.08, 0.05, 0.03, 0.24 * fade))
			ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper_c)
			ov.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper_c)
			var tx := clampf(floorf(foot.x), bx + 10.0, bx + bw - 10.0)
			ov.draw_rect(Rect2(tx - 3.0, by + bh, 6.0, 2.0), paper_c)
			ov.draw_rect(Rect2(tx - 1.5, by + bh + 2.0, 3.0, 2.0), paper_c)
			var seal_c := Color(0.70, 0.24, 0.18, 0.94 * fade) if bool(b.get("heart", false)) else Color(0.78, 0.58, 0.26, 0.90 * fade)
			ov.draw_rect(Rect2(bx + 6.0, by + 9.5, 4.5, 4.5), seal_c)
			Typography.draw_text(ov, font, Vector2(bx + 15.0, by + 16.0), txt, 11, Color(0.20, 0.16, 0.12, fade))

		# Rising "+14 情谊 · 铁锭 ×1" reward popups tracking above the NPC's speech bubble
		for pop in _popups:
			var life := float(pop.get("life", 0.0))
			var ml := maxf(0.1, float(pop.get("max_life", 1.85)))
			var t := clampf(life / ml, 0.0, 1.0)
			var a := clampf((1.0 - t) * 2.0, 0.0, 1.0)
			var pnid := String(pop.get("npc_id", ""))
			if not has_npc(pnid):
				continue
			var pfoot := _foot_for(pnid)
			var base_dy := 96.0 if pnid.begins_with("pet_") else 112.0
			var pos := Vector2(pfoot.x, pfoot.y - base_dy - t * 24.0)
			var txt := String(pop.get("text", ""))
			var tw := Typography.text_width(font, txt, 11)
			var px := clampf(floorf(pos.x - tw * 0.5), 14.0, maxf(14.0, size.x - tw - 14.0))
			var py := clampf(floorf(pos.y), 36.0, size.y - 20.0)
			var pop_c := Color(0.95, 0.44, 0.36, a) if bool(pop.get("negative", false)) else Color(0.98, 0.87, 0.52, a)
			Typography.draw_text(ov, font, Vector2(px + 1.0, py + 1.0), txt, 11, Color(0.08, 0.04, 0.02, 0.85 * a))
			Typography.draw_text(ov, font, Vector2(px, py), txt, 11, pop_c)
