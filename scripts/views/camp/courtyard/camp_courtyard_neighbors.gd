@tool
extends Control
const CourtyardLabels = preload("res://scripts/views/camp/courtyard/camp_courtyard_labels.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Living high-craft Courtyard Neighbors layer ("本阵庭院漫步邻里") for the 1120x700 本阵 main screen.
## - Displays 3-4 unlocked named townsfolk & village pets using the 28x36 2x-NEAREST CampNpcPortrait engine
## - Automatically curates cast by time-of-day (day/evening/night), weather (oil-paper umbrella in rain/snow), & camp level
## - Patrols strictly along open foreground gravel lanes clear of all 4 building hotspots & bottom VerandaDock
## - Left-click: in-place quick greet + speech bubble + reaction; Right-click / Double-click: open 町街茶亭暖廊 focused on NPC

signal neighbor_quick_greet_requested(npc_id: String)
signal neighbor_veranda_requested(npc_id: String)
signal npc_interact_requested(npc_id: String, verb: String)
signal codex_jump_requested(npc_id: String)

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const CampNpcs = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const NpcPortrait = preload("res://scripts/views/camp/neighbors/camp_npc_portrait.gd")
const QuickMenu = preload("res://scripts/views/camp/neighbors/camp_npc_quick_menu.gd")
const DilemmaTray = preload("res://scripts/views/camp/neighbors/camp_npc_dilemma_tray.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")

const WOOD_DARK := Color("422c1d")
const GOLD := Color("d9ad52")
const IVORY := Color("f7ecd4")

## Open foreground gravel patrol lanes (strictly clear of 商铺, 町街茶亭, 岁时礼仪, building plaques & VerandaDock).
const LANES := [
	{"x_min": 0.05, "x_max": 0.16, "y": 0.864, "speed": 18.0, "phase": 0.4},
	{"x_min": 0.38, "x_max": 0.45, "y": 0.870, "speed": 26.0, "phase": 1.8},
	{"x_min": 0.48, "x_max": 0.56, "y": 0.872, "speed": 28.0, "phase": 2.9},
	{"x_min": 0.57, "x_max": 0.62, "y": 0.862, "speed": 16.0, "phase": 4.1},
]

var bubble_avoid_rects: Array[Rect2] = []

var motion_enabled := true
var camp_level := 1
var daylight := Vector3.ZERO
var env_context := {"weather_mode": "clear", "phase": "day", "phenomenon": "", "summer_sun": false, "occasion": ""}
var elapsed := 0.0

var actors: Array[Dictionary] = [] # {npc_id, lane_idx, pos, target_x, pause, facing, sleeping, portrait, hit_ctrl}
var hovered_npc_id := ""
var _bubbles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _npcs_by_id: Dictionary = {}
var _full_snapshot: Dictionary = {}
var _cast_signature := ""
var _overlay: Control
var quick_menu: QuickMenu
var dilemma_tray: DilemmaTray
var _dilemma_hits: Array[Dictionary] = []
var _ambient_pairs: Array[Dictionary] = []
var _ambient_timer := 6.0
var _pending_reply: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 20261128

	_overlay = Control.new()
	_overlay.name = "CourtyardNpcOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	quick_menu = QuickMenu.new()
	quick_menu.name = "CourtyardNpcQuickMenu"
	quick_menu.outside_click_handler = Callable(self, "_handle_quick_menu_outside_click")
	quick_menu.interact_requested.connect(func(nid: String, verb: String):
		npc_interact_requested.emit(nid, verb)
		if verb == "venue:courtyard":
			neighbor_quick_greet_requested.emit(nid))
	quick_menu.codex_jump_requested.connect(func(nid: String):
		codex_jump_requested.emit(nid))
	quick_menu.veranda_jump_requested.connect(func(nid: String):
		neighbor_veranda_requested.emit(nid))
	quick_menu.cycle_requested.connect(_cycle_quick_menu_neighbor)
	add_child(quick_menu)

	dilemma_tray = DilemmaTray.new()
	dilemma_tray.name = "CourtyardDilemmaTray"
	dilemma_tray.choice_selected.connect(func(pid: String, side: String):
		npc_interact_requested.emit("all", "dilemma:%s:%s" % [pid, side]))
	dilemma_tray.closed.connect(func():
		if is_instance_valid(_overlay):
			_overlay.queue_redraw())
	add_child(dilemma_tray)

	resized.connect(_layout_actors)
	MotionGuard.bind(self, _sync_process, false)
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


func has_npc(npc_id: String) -> bool:
	for a in actors:
		if String(a.npc_id) == npc_id:
			return true
	return false


func _foot_for(npc_id: String) -> Vector2:
	for a in actors:
		if String(a.npc_id) == npc_id:
			var lane: Dictionary = LANES[int(a.lane_idx)]
			return Vector2(floorf(float(a.norm_x) * size.x), floorf(float(lane.y) * size.y))
	return size * 0.5


func open_quick_menu_for(npc_id: String) -> void:
	if quick_menu == null or not has_npc(npc_id):
		return
	quick_menu.open_near(_foot_for(npc_id), _full_snapshot, npc_id, "courtyard", env_context, daylight)


func _handle_quick_menu_outside_click(local_pos: Vector2) -> bool:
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
		if has_npc(lid):
			show_bubble(lid, lline, false)
			if ldelta < 0:
				_popups.append({"npc_id": lid, "text": GameText.npc_interactions("camp_courtyard_neighbors.apply_venue_feedback.text"), "negative": true, "life": 0.0, "max_life": 1.85})
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()
		return
	var nid := String(result.get("npc_id", ""))
	if nid.is_empty() or nid == "all" or not has_npc(nid):
		return
	var line := CampNpcs.feedback_line(result, env_context)
	var delta := int(result.get("bond_delta", 0))
	var is_wake := verb == "wake" or delta < 0
	show_bubble(nid, line, (delta > 0 or bool(result.get("leveled_up", false))) and not is_wake)
	if delta != 0:
		var rew := String(result.get("reward_text", ""))
		var pop := GameText.npc_interactions("camp_neighbors_stage.play_interaction_vfx.pop_txt") if is_wake else GameText.npc_interactions("camp_courtyard_neighbors.apply_venue_feedback.pop")
		if not is_wake and not rew.is_empty():
			pop = CopyFormat.meta(pop, rew)
		_popups.append({
			"npc_id": nid,
			"text": pop,
			"negative": is_wake,
			"life": 0.0,
			"max_life": 1.85,
		})
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for a in actors:
		var p: NpcPortrait = a.portrait
		if is_instance_valid(p):
			p.set_motion_enabled(enabled)
	if quick_menu != null:
		quick_menu.set_motion_enabled(enabled)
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
	_ambient_pairs = CampNpcs.ambient_pairs_in_venue("courtyard", camp_level, env_context, daylight)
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
		hit.name = "CourtyardDilemma_" + String(pair.id)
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


func _layout_dilemma_hits() -> void:
	for d in _dilemma_hits:
		var hit: Control = d.hit_ctrl
		if not is_instance_valid(hit):
			continue
		var mid := (_foot_for(String(d.pair.a)) + _foot_for(String(d.pair.b))) * 0.5
		hit.position = Vector2(floorf(mid.x - 16.0), floorf(mid.y - 84.0))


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
			b["max_life"] = 3.4
			b["heart"] = is_heart
			_overlay.queue_redraw()
			return
	_bubbles.append({"npc_id": npc_id, "text": clean, "life": 0.0, "max_life": 3.4, "heart": is_heart})
	_overlay.queue_redraw()


func active_npc_ids() -> Array[String]:
	var out: Array[String] = []
	for a in actors:
		out.append(String(a.npc_id))
	return out


func trigger_cheer() -> void:
	for a in actors:
		var p: NpcPortrait = a.portrait
		if is_instance_valid(p):
			p.trigger_reaction(true)
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func actor_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for a in actors:
		var h: Control = a.hit_ctrl
		if is_instance_valid(h) and h.visible:
			out.append(Rect2(h.position, h.size))
	return out


func _desired_cast() -> Array[String]:
	var cast := CampNpcs.venue_cast("courtyard", camp_level, env_context, daylight, LANES.size())
	var out: Array[String] = []
	var sp_id := String((_full_snapshot.get("camp_npcs", {}) as Dictionary).get("spouse_id", ""))
	if not sp_id.is_empty() and CampNpcs.is_unlocked(sp_id, camp_level):
		var sp_sched := CampNpcs.current_schedule_for(sp_id, env_context, daylight)
		if not bool(sp_sched.get("sleeping", false)):
			out.append(sp_id)
	for row in cast:
		var id := String(row.id)
		if not out.has(id) and out.size() < LANES.size():
			out.append(id)
	return out


func celebrate_festival(title: String = "") -> void:
	if actors.is_empty():
		return
	var cheer := (GameText.npc_interactions("camp_courtyard_neighbors.festival_cheer") % title) if not title.is_empty() else GameText.npc_interactions("camp_courtyard_neighbors.festival_cheer_default")
	for i in range(mini(2, actors.size())):
		var nid := String(actors[i].npc_id)
		if not bool(actors[i].get("sleeping", false)):
			show_bubble(nid, cheer, true)


func _rebuild_cast_if_needed() -> void:
	var cast := _desired_cast()
	var sig := ",".join(cast)
	if sig == _cast_signature and actors.size() == cast.size():
		return
	_cast_signature = sig
	for a in actors:
		if is_instance_valid(a.portrait):
			(a.portrait as Control).queue_free()
		if is_instance_valid(a.hit_ctrl):
			(a.hit_ctrl as Control).queue_free()
	actors.clear()

	for i in range(mini(cast.size(), LANES.size())):
		var nid := cast[i]
		var lane: Dictionary = LANES[i]
		var portrait := NpcPortrait.new()
		portrait.name = "CourtyardNpc_" + nid
		portrait.configure(nid, false, 2.0)
		portrait.set_motion_enabled(motion_enabled)
		add_child(portrait)

		var hit := Control.new()
		hit.name = "CourtyardHit_" + nid
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sched := CampNpcs.current_schedule_for(nid, env_context, daylight)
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
					neighbor_veranda_requested.emit(nid)
					hit.accept_event()
				elif mb.button_index == MOUSE_BUTTON_LEFT:
					open_quick_menu_for(nid)
					hit.accept_event())
		add_child(hit)

		var mid_x := (float(lane.x_min) + float(lane.x_max)) * 0.5
		actors.append({
			"npc_id": nid,
			"lane_idx": i,
			"norm_x": mid_x,
			"target_x": float(lane.x_max) if i % 2 == 0 else float(lane.x_min),
			"pause": float(lane.phase) * 0.7,
			"facing": 1 if i % 2 == 0 else -1,
			"sleeping": bool(sched.get("sleeping", false)),
			"portrait": portrait,
			"hit_ctrl": hit,
		})
	_raise_interactive_layers()
	_sync_actor_states()
	_layout_actors()


func _layout_actors() -> void:
	if size.x < 40.0 or size.y < 40.0:
		return
	for a in actors:
		var lane: Dictionary = LANES[int(a.lane_idx)]
		var fx := floorf((float(a.norm_x) * size.x) / 2.0) * 2.0
		var fy := floorf((float(lane.y) * size.y) / 2.0) * 2.0
		var pw := 64.0
		var ph := 76.0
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
		var lane: Dictionary = LANES[int(a.lane_idx)]
		if float(a.pause) > 0.0:
			a.pause = float(a.pause) - dt
			continue
		var cur_x := float(a.norm_x)
		var tgt_x := float(a.target_x)
		var spd := float(lane.speed) / maxf(400.0, size.x)
		a.facing = 1 if tgt_x >= cur_x else -1
		cur_x = move_toward(cur_x, tgt_x, spd * dt)
		a.norm_x = cur_x
		moved = true
		if absf(cur_x - tgt_x) <= 0.004:
			a.pause = _rng.randf_range(2.6, 5.2)
			var lo := float(lane.x_min)
			var hi := float(lane.x_max)
			a.target_x = _rng.randf_range(lo, hi)

	for i in range(_bubbles.size() - 1, -1, -1):
		_bubbles[i]["life"] = float(_bubbles[i]["life"]) + dt
		if float(_bubbles[i]["life"]) >= float(_bubbles[i]["max_life"]):
			_bubbles.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["life"] = float(_popups[i]["life"]) + dt
		if float(_popups[i]["life"]) >= float(_popups[i]["max_life"]):
			_popups.remove_at(i)

	if moved:
		_layout_actors()
		_layout_dilemma_hits()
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
	if size.x < 40.0 or size.y < 40.0:
		return
	var ov := _overlay
	var font := Typography.CAPTION
	var wmode := String(env_context.get("weather_mode", "clear"))
	var carry_umbrella := wmode in ["rain", "moderate_rain", "light_snow", "severe", "lightning"]

	for a in actors:
		var nid := String(a.npc_id)
		var lane: Dictionary = LANES[int(a.lane_idx)]
		var foot := Vector2(floorf(float(a.norm_x) * size.x), floorf(float(lane.y) * size.y))
		var is_pet := nid.begins_with("pet_")
		var asleep := bool(a.get("sleeping", false))

		# Miniature pixel oil-paper umbrella over strolling adult/child villagers in rain/snow!
		if carry_umbrella and not is_pet and not asleep:
			var uy := foot.y - 68.0
			ov.draw_rect(Rect2(foot.x - 16.0, uy, 32.0, 4.0), Color("b83c2c"))
			ov.draw_rect(Rect2(foot.x - 12.0, uy - 3.0, 24.0, 4.0), Color("de5b45"))
			ov.draw_rect(Rect2(foot.x - 6.0, uy - 5.0, 12.0, 2.0), Color("b83c2c"))
			ov.draw_rect(Rect2(foot.x - 1.0, uy + 4.0, 2.0, 18.0), Color("593b24"))

		# Subtle 6px Japanese micro-ornament for truly scarce personal beats (birthday > story > keepsake > spouse; no blanket festival red-dot clutter!)
		var sp_id := String((_full_snapshot.get("camp_npcs", {}) as Dictionary).get("spouse_id", ""))
		var is_sp := (not sp_id.is_empty() and nid == sp_id)
		if not asleep:
			var info: Dictionary = _npcs_by_id.get(nid, {})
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
			elif bool(info.get("is_spouse", false)) or is_sp:
				ov.draw_circle(Vector2(mx - 2.0, my), 2.4, Color("c9382e", 0.94))
				ov.draw_circle(Vector2(mx + 2.0, my), 2.4, Color("c9382e", 0.94))
				ov.draw_circle(Vector2(mx, my), 1.4, Color("fae294"))
			if is_sp:
				ov.draw_circle(foot + Vector2(0.0, -3.0), 16.0, Color(0.92, 0.42, 0.34, 0.14))

		# Quiet hover ground pool + compact walnut nameplate (spouse highlighted with warm vermilion star)
		if nid == hovered_npc_id and font != null:
			ov.draw_circle(foot + Vector2(0.0, -3.0), 18.0, Color(0.68, 0.78, 0.96, 0.14) if asleep else (Color(0.96, 0.56, 0.44, 0.22) if is_sp else Color(0.98, 0.84, 0.52, 0.16)))
			var nm := String(CampNpcs.npc_of(nid).get("name", ""))
			if is_sp:
				nm = "★ " + nm
			var label_txt := (GameText.npc_interactions("camp_courtyard_neighbors.draw_overlay.label_txt") % nm) if asleep else nm
			CourtyardLabels.draw_name(ov, foot, label_txt, asleep)

	# Restrained antique-vermilion Dual-NPC Dilemma wooden seal ("议") midway between debate partners (zero yellow glow halo!)
	if (dilemma_tray == null or not dilemma_tray.is_open) and (quick_menu == null or not quick_menu.is_open):
		for d in _dilemma_hits:
			var pair: Dictionary = d.pair
			if not has_npc(String(pair.a)) or not has_npc(String(pair.b)):
				continue
			var mid := (_foot_for(String(pair.a)) + _foot_for(String(pair.b))) * 0.5
			var bob := sin(elapsed * 2.4) * 1.8 if motion_enabled else 0.0
			var hov := bool(d.get("hovered", false))
			var bx := floorf(mid.x - 10.0)
			var by := floorf(mid.y - 78.0 + bob)
			ov.draw_rect(Rect2(bx + 1.0, by + 2.0, 20.0, 19.0), Color(0.05, 0.03, 0.01, 0.26))
			ov.draw_rect(Rect2(bx + 2.0, by, 16.0, 19.0), Color("a84032") if hov else Color("8c362a", 0.90))
			ov.draw_rect(Rect2(bx, by + 2.0, 20.0, 15.0), Color("a84032") if hov else Color("8c362a", 0.90))
			ov.draw_rect(Rect2(bx + 3.0, by + 1.0, 14.0, 1.0), Color("e8cfa0", 0.65))
			if font != null:
				var gw := Typography.text_width(font, GameText.npc_interactions("camp_courtyard_neighbors.draw_overlay.gw"), 11)
				Typography.draw_text(ov, font, Vector2(floorf(bx + 10.0 - gw * 0.5), by + 13.0), GameText.npc_interactions("camp_courtyard_neighbors.draw_overlay.gw"), 11, Color("f7ecd4"))

	# Stepped-pixel washi speech bubbles above greeted courtyard neighbors
	if font != null:
		for b in _bubbles:
			var life := float(b.get("life", 0.0))
			var max_life := maxf(0.1, float(b.get("max_life", 3.4)))
			var fade := 1.0 if not motion_enabled else (minf(1.0, (life + 0.16) * 6.0) * clampf((max_life - life) * 2.2, 0.0, 1.0))
			if fade <= 0.02:
				continue
			var nid := String(b.get("npc_id", ""))
			var foot := Vector2(size.x * 0.5, size.y * 0.85)
			for a in actors:
				if String(a.npc_id) == nid:
					var lane: Dictionary = LANES[int(a.lane_idx)]
					foot = Vector2(floorf(float(a.norm_x) * size.x), floorf(float(lane.y) * size.y))
					break
			var txt := String(b.get("text", ""))
			CourtyardLabels.draw_speech(ov, foot, txt, 68.0 if nid.begins_with("pet_") else 88.0, fade, bool(b.get("heart", false)), bubble_avoid_rects)

		for pop in _popups:
			var life := float(pop.get("life", 0.0))
			var ml := maxf(0.1, float(pop.get("max_life", 1.85)))
			var t := clampf(life / ml, 0.0, 1.0)
			var a := clampf((1.0 - t) * 2.0, 0.0, 1.0)
			var pnid := String(pop.get("npc_id", ""))
			if not has_npc(pnid):
				continue
			var pfoot := _foot_for(pnid)
			var pos := Vector2(pfoot.x, pfoot.y - (94.0 if pnid.begins_with("pet_") else 112.0) - t * 24.0)
			var ptxt := String(pop.get("text", ""))
			var ptw := Typography.text_width(font, ptxt, 11)
			var px := clampf(floorf(pos.x - ptw * 0.5), 14.0, maxf(14.0, size.x - ptw - 14.0))
			var py := clampf(floorf(pos.y), 36.0, size.y - 20.0)
			var pop_c := Color(0.95, 0.44, 0.36, a) if bool(pop.get("negative", false)) else Color(0.98, 0.87, 0.52, a)
			Typography.draw_text(ov, font, Vector2(px + 1.0, py + 1.0), ptxt, 11, Color(0.08, 0.04, 0.02, 0.85 * a))
			Typography.draw_text(ov, font, Vector2(px, py), ptxt, 11, pop_c)
