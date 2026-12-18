class_name CampForageLayer
extends Control
## Desktop cozy foraging overlay for CampDock (1280x160):
## - Streamside stone brook pond (溪畔石潭) nestled between Roster & Forge with bamboo fishing rod,
##   bobber state machine (IDLE -> CASTING -> WAITING -> BITING -> REELING), winter ice hole,
##   auto-reel safety (zero fish lost), optional right-click 3-cast auto chain, and leaping pixel fish!
## - Tree-shaking wood gather (摇林拾薪) on CherryTree01 / MapleTree01 / Ginkgo02 / Bamboo01 with
##   rhythm combo bursts, flying resource motes, and borderless smoky-ink floating captions.
## - Ginger cat fish-feeding arc & restrained hover whispers (zero native tooltip_text).

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const GameText = preload("res://scripts/contracts/game_text.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const ForageContract = preload("res://scripts/contracts/camp_forage_contract.gd")

signal action_triggered(action: String, payload: String)
signal audio_cue_requested(kind: String)
signal fish_caught_highlight(fish_name: String, rarity: String)
signal fishing_state_changed(active: bool)

enum FishState { IDLE, CASTING, WAITING, BITING, REELING }

const TREE_MAP := {
	"CherryTree01": "cherry",
	"MapleTree01": "maple",
	"Ginkgo02": "ginkgo",
	"Bamboo01": "bamboo",
}
const CHOP_FX_LIFE := 1.9

var motion_enabled := true
var daylight := Vector3.ZERO
var season := 0
var weather_id := 0
var minute := 600.0
var wind := 0.0
var rain_rate := 0.0
var snow_depth := 0.0

var pond_rect := Rect2()
var tree_rects := {} # tree_name -> Rect2 (in local coords)
var wood_target_pos := Vector2(1140.0, 16.0)
var gold_target_pos := Vector2(1070.0, 16.0)

var fish_state: int = FishState.IDLE
var fish_timer := 0.0
var auto_casts_left := 0
var spouse_along := false
var _reel_fish_color := Color("e8523e")
var _reel_progress := 0.0
var _bobber_pos := Vector2.ZERO
var _rod_tip := Vector2.ZERO
var _elapsed := 0.0

var _chop_combo := 0
var _last_chop_ms := -1000
var _chop_fx_tree := ""
var _chop_fx_gain := ""
var _chop_fx_color := Color("f2d99a")
var _chop_fx_time := 0.0
var _hovered_target := "" # "pond" or tree_name
var _forage_snap: Dictionary = {}
var _motes: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _cat_fish_arcs: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "CampForageLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.randomize()
	MotionGuard.bind(self, _sync_process)


func _needs_process() -> bool:
	return fish_state != FishState.IDLE or _chop_fx_time > 0.0 or not _floats.is_empty() or not _motes.is_empty() or not _ripples.is_empty() or not _cat_fish_arcs.is_empty() or (motion_enabled and pond_rect.has_area())


func _sync_process() -> void:
	MotionGuard.sync(self, _needs_process())


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_motes.clear()
		_ripples.clear()
		_cat_fish_arcs.clear()
	_sync_process()
	queue_redraw()


func set_environment(new_daylight: Vector3, new_season: int, new_weather_id: int, new_minute: float, new_wind: float, new_rain: float, new_snow: float) -> void:
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	weather_id = new_weather_id
	minute = new_minute
	wind = new_wind
	rain_rate = maxf(0.0, new_rain)
	snow_depth = clampf(new_snow, 0.0, 1.0)
	queue_redraw()


func set_forage_snapshot(snap: Dictionary) -> void:
	_forage_snap = snap
	queue_redraw()


func sync_layout(dock: Control) -> void:
	if not is_instance_valid(dock):
		return
	var origin := global_position
	tree_rects.clear()
	if is_instance_valid(dock.scenery):
		for tname: String in TREE_MAP:
			if dock.scenery.has_node(tname):
				var node := dock.scenery.get_node(tname) as Control
				if node != null:
					var gr := node.get_global_rect()
					if gr.size.x > 8.0 and gr.size.y > 8.0:
						tree_rects[tname] = Rect2(gr.position - origin, gr.size)
	# Nestle the brook stone pond cleanly in the open grassy meadow between Roster (居所) & Forge (锻造坊).
	var left_bound := 230.0
	var right_bound := 304.0
	var ground_y := maxf(88.0, size.y - 20.0)
	if dock.has_node("Roster") and dock.has_node("Forge"):
		var roster := dock.get_node("Roster") as Control
		var forge := dock.get_node("Forge") as Control
		var r_right := roster.position.x + roster.size.x * 0.80
		for child_path in ["Roster/Barracks", "Roster/StoneWell"]:
			if dock.has_node(child_path):
				var cn := dock.get_node(child_path) as Control
				if cn.visible:
					var vis: Rect2 = cn.get_meta("camp_visible_rect", Rect2(Vector2.ZERO, cn.size))
					r_right = maxf(r_right, (cn.global_position.x - origin.x) + vis.end.x)
		var f_left := forge.position.x + forge.size.x * 0.16
		for child_path in ["Forge/Forge", "Forge/BarrelPile"]:
			if dock.has_node(child_path):
				var fn := dock.get_node(child_path) as Control
				if fn.visible:
					var vis: Rect2 = fn.get_meta("camp_visible_rect", Rect2(Vector2.ZERO, fn.size))
					f_left = minf(f_left, (fn.global_position.x - origin.x) + vis.position.x)
		left_bound = r_right + 4.0
		right_bound = f_left - 4.0
		ground_y = roundf(roster.position.y + roster.size.y - 20.0 - position.y)
	var gap := right_bound - left_bound
	if gap >= 26.0:
		var pw := roundf(clampf(gap - 6.0, 30.0, 46.0))
		var ph := 10.0
		var px := roundf((left_bound + right_bound - pw) * 0.5)
		var py := roundf(ground_y - 7.0)
		pond_rect = Rect2(px, py, pw, ph)
		_rod_tip = Vector2(pond_rect.position.x + 11.0, pond_rect.position.y - 10.0)
		_bobber_pos = Vector2(pond_rect.get_center().x + 4.0, pond_rect.position.y + pond_rect.size.y * 0.52)
	else:
		pond_rect = Rect2()
	if dock.refs.has("wood") and is_instance_valid(dock.refs.wood):
		var wr: Rect2 = (dock.refs.wood as Control).get_global_rect()
		wood_target_pos = wr.get_center() - origin
	if dock.refs.has("gold") and is_instance_valid(dock.refs.gold):
		var gr2: Rect2 = (dock.refs.gold as Control).get_global_rect()
		gold_target_pos = gr2.get_center() - origin
	_sync_process()
	queue_redraw()


func _pond_hit_rect() -> Rect2:
	if not pond_rect.has_area():
		return Rect2()
	return Rect2(pond_rect.position + Vector2(-4.0, -14.0), pond_rect.size + Vector2(8.0, 16.0))


func has_hotspot_at(local_pos: Vector2) -> bool:
	if _pond_hit_rect().has_point(local_pos):
		return true
	for tname: String in tree_rects:
		var r: Rect2 = tree_rects[tname]
		if r.has_point(local_pos):
			return true
	return false


func clear_hover() -> void:
	if not _hovered_target.is_empty():
		_hovered_target = ""
		queue_redraw()


func update_hover(local_pos: Vector2) -> bool:
	var next := ""
	if _pond_hit_rect().has_point(local_pos):
		next = "pond"
	else:
		for tname: String in tree_rects:
			var r: Rect2 = tree_rects[tname]
			if r.has_point(local_pos):
				next = tname
				break
	if next != _hovered_target:
		_hovered_target = next
		queue_redraw()
	return not next.is_empty()


func has_fresh_fish() -> bool:
	return int(_forage_snap.get("fresh_fish", 0)) > 0


func can_feed_cat_today() -> bool:
	if bool(_forage_snap.get("cat_fed_today", false)):
		return false
	var bag_raw: Variant = _forage_snap.get("fish_bag", null)
	if bag_raw is Dictionary:
		var bag: Dictionary = bag_raw
		var locked: Array = _forage_snap.get("locked_fish", []) if _forage_snap.get("locked_fish") is Array else []
		for k in bag:
			var fid := String(k)
			if int(bag[k]) <= 0 or locked.has(fid):
				continue
			var fdef := ForageContract.fish_def(fid)
			if not fdef.is_empty() and not bool(fdef.get("is_coffer", false)):
				return true
		return false
	return has_fresh_fish()


func handle_click(local_pos: Vector2, right_click: bool, dock: Control) -> bool:
	# 1. Pond click -> cast / reel / toggle 3-cast auto chain
	if _pond_hit_rect().has_point(local_pos):
		if right_click:
			if auto_casts_left > 0:
				auto_casts_left = 0
			else:
				auto_casts_left = 3
				if fish_state == FishState.IDLE:
					_start_cast()
			audio_cue_requested.emit("water")
			queue_redraw()
			return true
		match fish_state:
			FishState.IDLE:
				_start_cast()
			FishState.BITING:
				_finish_catch(true)
			FishState.WAITING, FishState.CASTING:
				# Gentle bobber tug feedback while waiting
				_spawn_ripple(_bobber_pos, 10.0)
				audio_cue_requested.emit("water")
			FishState.REELING:
				pass
		queue_redraw()
		return true

	if right_click:
		return false

	# 2. Tree click -> shake tree & gather wood (搖林拾薪)
	for tname: String in tree_rects:
		var r: Rect2 = tree_rects[tname]
		if r.has_point(local_pos):
			var now_ms := Time.get_ticks_msec()
			if now_ms - _last_chop_ms > 2400:
				_chop_combo = 0
			_last_chop_ms = now_ms
			_chop_combo += 1
			if is_instance_valid(dock) and is_instance_valid(dock.scenery) and dock.scenery.has_node("PixelTrees"):
				var ptrees: Node = dock.scenery.get_node("PixelTrees")
				if ptrees.has_method("pulse_tree"):
					ptrees.pulse_tree(tname)
			if is_instance_valid(dock):
				dock.brush_scenery_at(local_pos + position, true)
			var tree_kind := String(TREE_MAP.get(tname, "cherry"))
			_spawn_chop_burst(r.get_center(), tree_kind)
			audio_cue_requested.emit("wood")
			action_triggered.emit("forage_chop", "%s@%d@%d" % [tree_kind, _chop_combo, season])
			queue_redraw()
			return true
	return false


func trigger_cat_fish_toss(cat_local_pos: Vector2) -> void:
	if motion_enabled:
		var start := pond_rect.get_center() if pond_rect.has_area() else (cat_local_pos + Vector2(28.0, 0.0))
		_cat_fish_arcs.append({
			"from": start,
			"to": cat_local_pos,
			"t": 0.0,
			"dur": 0.52,
			"col": Color("9ad4e8"),
		})
		_sync_process()
	action_triggered.emit("forage_feed_cat", "")
	queue_redraw()


func show_action_feedback(feedback: Dictionary, anchor_override := Vector2.ZERO) -> void:
	if feedback.is_empty():
		return
	var kind := String(feedback.get("kind", ""))
	match kind:
		"chop":
			var wood := int(feedback.get("wood", 0))
			var find_name := String(feedback.get("find_name", ""))
			var tree_kind := String(feedback.get("tree", "cherry"))
			var pos := anchor_override if anchor_override != Vector2.ZERO else _last_tree_pos(tree_kind)
			var gain := GameText.camp_ui("camp_forage.float.wood") % wood
			var col := Color("f2d99a")
			if not find_name.is_empty():
				gain = GameText.camp_ui("camp_forage.float.wood_find") % [find_name, wood]
				col = Color(String(feedback.get("find_color", "f7d47c")))
			# 砍树反馈并入树旁那一条常驻文字条（悬停提示 / 砍树反馈同一栏）
			_chop_fx_tree = _tree_name_for_kind(tree_kind)
			_chop_fx_gain = gain
			_chop_fx_color = col
			_chop_fx_time = CHOP_FX_LIFE
			_spawn_motes(pos, wood_target_pos, Color("d4a46a"), mini(4, 1 + int(bool(feedback.get("combo", false)))))
			_sync_process()
		"fish":
			var fname := String(feedback.get("fish_name", ""))
			var rar := String(feedback.get("rarity", "common"))
			var fcol := Color(String(feedback.get("color", "b8dcf5")))
			_reel_fish_color = fcol
			var pos := pond_rect.get_center() - Vector2(0.0, 14.0) if pond_rect.has_area() else Vector2(260.0, 108.0)
			var text := ""
			if not bool(feedback.get("bountiful", true)):
				text = GameText.camp_ui("camp_forage.float.fish_rest") % fname
			elif bool(feedback.get("perfect", false)):
				text = GameText.camp_ui("camp_forage.float.fish_perfect") % fname
			else:
				text = GameText.camp_ui("camp_forage.float.fish_catch") % fname
			_push_float(pos, text, Color("ffe58a") if rar == "legendary" else fcol.lightened(0.28))
			if bool(feedback.get("is_new", false)):
				_push_float(pos - Vector2(0.0, 16.0), GameText.camp_ui("camp_forage.float.fish_new") % fname, Color("ffe28a"))
			if rar in ["rare", "epic", "legendary"]:
				fish_caught_highlight.emit(fname, rar)
		"sell":
			var sg := int(feedback.get("gold", 0))
			if sg > 0:
				var pos := pond_rect.get_center() - Vector2(0.0, 14.0) if pond_rect.has_area() else Vector2(260.0, 108.0)
				_push_float(pos, GameText.camp_ui("camp_forage.float.fish_sold") % sg, Color("f5d26b"))
				_spawn_motes(pos, gold_target_pos, Color("f5d26b"), 3)
		"coffer":
			var cg := int(feedback.get("gold", 0))
			var mat_id := String(feedback.get("mat_id", "iron"))
			var mat_amount := maxi(1, int(feedback.get("mat_amount", 1)))
			var pos := pond_rect.get_center() - Vector2(0.0, 14.0) if pond_rect.has_area() else Vector2(260.0, 108.0)
			_push_float(pos, GameText.camp_ui("camp_forage.float.fish_mat") % [Glossary.resource_name(mat_id), mat_amount, cg], Color("f5d26b"))
			if cg > 0:
				_spawn_motes(pos, gold_target_pos, Color("f5d26b"), 3)
		"release":
			var rname := String(feedback.get("fish_name", ""))
			var pos := pond_rect.get_center() - Vector2(0.0, 16.0) if pond_rect.has_area() else Vector2(260.0, 106.0)
			_push_float(pos, GameText.camp_ui("camp_forage.float.fish_released") % rname, Color("ffe58a"))
			if pond_rect.has_area():
				_spawn_ripple(pond_rect.get_center(), 16.0)
		"gift_fish":
			var gname := String(feedback.get("fish_name", ""))
			var gnpc := String(feedback.get("npc_name", ""))
			var pos := anchor_override if anchor_override != Vector2.ZERO else Vector2(size.x * 0.56, 46.0)
			_push_float(pos, GameText.camp_ui("camp_forage.float.fish_gifted") % [gname, gnpc], Color("ffb5c6"))
		"feed_cat":
			var first_today := bool(feedback.get("first_today", true))
			var pos := anchor_override if anchor_override != Vector2.ZERO else Vector2(140.0, 104.0)
			var text := GameText.camp_ui("camp_forage.float.cat_fed") if first_today else GameText.camp_ui("camp_forage.float.cat_happy")
			_push_float(pos - Vector2(0.0, 14.0), text, Color("ffb5c6"))
		"leaf":
			var pos := anchor_override if anchor_override != Vector2.ZERO else Vector2(size.x * 0.5, size.y - 24.0)
			var lw := int(feedback.get("wood", 0))
			var lg := int(feedback.get("gold", 0))
			if lw > 0:
				_push_float(pos - Vector2(0.0, 12.0), GameText.camp_ui("camp_forage.float.leaf_wood"), Color("dfb77d"))
				_spawn_motes(pos, wood_target_pos, Color("d4a46a"), 2)
			elif lg > 0:
				_push_float(pos - Vector2(0.0, 12.0), GameText.camp_ui("camp_forage.float.leaf_gold") % lg, Color("f5d26b"))
				_spawn_motes(pos, gold_target_pos, Color("f5d26b"), 2)
		"wish":
			var pos := anchor_override if anchor_override != Vector2.ZERO else Vector2(size.x * 0.5, 48.0)
			var wg := int(feedback.get("gold", 0))
			if wg > 0:
				_push_float(pos, GameText.camp_ui("camp_forage.float.star_wish") % wg, Color("fff0a8"))
				_spawn_motes(pos, gold_target_pos, Color("ffe68a"), 3)
	queue_redraw()


func _last_tree_pos(tree_kind: String) -> Vector2:
	var tree_name := _tree_name_for_kind(tree_kind)
	if not tree_name.is_empty() and tree_rects.has(tree_name):
		return (tree_rects[tree_name] as Rect2).get_center()
	return Vector2(60.0, 96.0)


func _tree_name_for_kind(tree_kind: String) -> String:
	for tname: String in TREE_MAP:
		if String(TREE_MAP[tname]) == tree_kind:
			return tname
	return ""


func _start_cast() -> void:
	fish_state = FishState.CASTING
	fish_timer = 0.28
	_spawn_ripple(_bobber_pos, 11.0)
	_sync_process()
	audio_cue_requested.emit("water")
	fishing_state_changed.emit(true)


func _finish_catch(perfect: bool) -> void:
	fish_state = FishState.REELING
	fish_timer = 0.72
	_reel_progress = 0.0
	_spawn_ripple(_bobber_pos, 15.0)
	audio_cue_requested.emit("festival_kagura_bell" if perfect else "water")
	action_triggered.emit("forage_fish", "%d@%d@%d@%d@%d" % [1 if perfect else 0, season, weather_id, int(minute), 1 if spouse_along else 0])


func _spawn_chop_burst(origin: Vector2, tree_kind: String) -> void:
	if not motion_enabled:
		return
	var chip_col := Color("9ac478") if tree_kind == "bamboo" else Color("c9985a")
	for i in 5:
		_motes.append({
			"kind": "chip",
			"pos": origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-4.0, 6.0)),
			"vel": Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-26.0, -10.0)),
			"life": 0.0,
			"max_life": _rng.randf_range(0.45, 0.75),
			"col": chip_col if i % 2 == 0 else Color("855d37"),
		})
	_sync_process()


func _spawn_motes(from: Vector2, to: Vector2, col: Color, count: int) -> void:
	if not motion_enabled:
		return
	for i in count:
		_motes.append({
			"kind": "fly",
			"from": from + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-3.0, 3.0)),
			"to": to,
			"life": 0.0,
			"max_life": 0.78 + float(i) * 0.08,
			"arc": -26.0 - float(i) * 6.0,
			"col": col,
		})
	_sync_process()


func _push_float(pos: Vector2, text: String, col: Color) -> void:
	if _floats.size() >= 6:
		_floats.pop_front()
	_floats.append({
		"pos": pos,
		"text": text,
		"col": col,
		"life": 0.0,
		"max_life": 1.9,
	})
	_sync_process()


func _spawn_ripple(pos: Vector2, max_r: float) -> void:
	if not motion_enabled:
		return
	if _ripples.size() >= 10:
		_ripples.pop_front()
	_ripples.append({"pos": pos, "life": 0.0, "max_life": 0.75, "radius": max_r})
	_sync_process()


func _process(delta: float) -> void:
	if not MotionGuard.visible(self):
		set_process(false)
		return
	var dt := minf(delta, 0.05)
	if motion_enabled:
		_elapsed += dt
	var dirty := false

	# Fishing state machine
	if fish_state != FishState.IDLE:
		dirty = true
		fish_timer -= dt
		match fish_state:
			FishState.CASTING:
				if fish_timer <= 0.0:
					fish_state = FishState.WAITING
					fish_timer = _rng.randf_range(6.0, 12.5)
					_spawn_ripple(_bobber_pos, 9.0)
			FishState.WAITING:
				if fish_timer <= 0.0:
					fish_state = FishState.BITING
					fish_timer = 4.0
					_spawn_ripple(_bobber_pos, 14.0)
					audio_cue_requested.emit("water")
			FishState.BITING:
				if fmod(fish_timer, 0.75) < dt:
					_spawn_ripple(_bobber_pos, 12.0)
				if fish_timer <= 0.0:
					# Zero-anxiety gentle auto-reel so idling players never lose their catch!
					_finish_catch(false)
			FishState.REELING:
				_reel_progress = clampf(1.0 - fish_timer / 0.72, 0.0, 1.0)
				if fish_timer <= 0.0:
					if auto_casts_left > 1:
						auto_casts_left -= 1
						_start_cast()
					else:
						auto_casts_left = 0
						fish_state = FishState.IDLE
						fishing_state_changed.emit(false)
	elif pond_rect.has_area() and motion_enabled:
		if rain_rate > 0.12 and _rng.randf() < dt * 2.2:
			_spawn_ripple(Vector2(_rng.randf_range(pond_rect.position.x + 5.0, pond_rect.end.x - 5.0), _rng.randf_range(pond_rect.position.y + 3.0, pond_rect.end.y - 2.0)), 6.0)
			dirty = true
		elif fmod(_elapsed, 0.16) < dt:
			dirty = true

	for i in range(_motes.size() - 1, -1, -1):
		dirty = true
		var m: Dictionary = _motes[i]
		m["life"] = float(m.life) + dt
		if float(m.life) >= float(m.max_life):
			_motes.remove_at(i)
			continue
		if String(m.kind) == "chip":
			var vel := Vector2(m.vel)
			vel.y += 72.0 * dt
			m["vel"] = vel
			m["pos"] = Vector2(m.pos) + vel * dt

	for i in range(_ripples.size() - 1, -1, -1):
		dirty = true
		var r: Dictionary = _ripples[i]
		r["life"] = float(r.life) + dt
		if float(r.life) >= float(r.max_life):
			_ripples.remove_at(i)

	for i in range(_floats.size() - 1, -1, -1):
		dirty = true
		var f: Dictionary = _floats[i]
		f["life"] = float(f.life) + dt
		if float(f.life) >= float(f.max_life):
			_floats.remove_at(i)

	if _chop_fx_time > 0.0:
		dirty = true
		_chop_fx_time = maxf(0.0, _chop_fx_time - dt)
		if _chop_fx_time <= 0.0:
			_chop_fx_tree = ""

	for i in range(_cat_fish_arcs.size() - 1, -1, -1):
		dirty = true
		var a: Dictionary = _cat_fish_arcs[i]
		a["t"] = float(a.t) + dt
		if float(a.t) >= float(a.dur):
			_cat_fish_arcs.remove_at(i)

	if dirty:
		queue_redraw()
	if not _needs_process():
		set_process(false)


func _env_tint(col: Color) -> Color:
	var night := clampf(daylight.x, 0.0, 1.0)
	var twi := clampf(daylight.y, 0.0, 1.0)
	var out := col.lerp(col * Color(0.46, 0.56, 0.80), night * 0.78)
	return out.lerp(out * Color(1.08, 0.88, 0.74), twi * 0.36)


func _draw() -> void:
	if pond_rect.has_area():
		_draw_pond()
	for r: Dictionary in _ripples:
		var u := clampf(float(r.life) / maxf(0.05, float(r.max_life)), 0.0, 1.0)
		var rp := Vector2(r.pos)
		var rad := lerpf(2.0, float(r.radius), u)
		draw_arc(rp, rad, 0.0, TAU, 16, Color(0.90, 0.96, 1.0, (1.0 - u) * 0.62), 1.0)
	for m: Dictionary in _motes:
		var u := clampf(float(m.life) / maxf(0.05, float(m.max_life)), 0.0, 1.0)
		var col: Color = m.col
		if String(m.kind) == "fly":
			var p: Vector2 = Vector2(m.from).lerp(Vector2(m.to), ease(u, 0.6))
			p.y += sin(PI * u) * float(m.arc)
			col.a = (1.0 - smoothstep(0.75, 1.0, u)) * 0.95
			draw_circle(p, 2.4, Color(col.r, col.g, col.b, col.a * 0.30))
			draw_rect(Rect2(roundf(p.x - 1.0), roundf(p.y - 1.0), 2.0, 2.0), col)
		else:
			var p := Vector2(m.pos)
			col.a = 1.0 - u
			draw_rect(Rect2(roundf(p.x), roundf(p.y), 2.0, 2.0), col)
	for a: Dictionary in _cat_fish_arcs:
		var u := clampf(float(a.t) / maxf(0.05, float(a.dur)), 0.0, 1.0)
		var p: Vector2 = Vector2(a.from).lerp(Vector2(a.to), u)
		p.y -= sin(PI * u) * 20.0
		_draw_mini_fish(p, a.col, -1.0)
	_draw_tree_caption()
	_draw_hover_whisper()
	_draw_floats()


func _draw_pond() -> void:
	var r := pond_rect
	var frozen := snow_depth >= 0.18 or season == 3
	var moss_rim := _env_tint(Color("526344") if not frozen else Color("6e7e8a"))
	var rim_dark := _env_tint(Color("4a4339"))
	var rim_hi := _env_tint(Color("8a8272"))
	var water_base := _env_tint(Color("c4dce9") if frozen else (Color("568796") if season != 2 else Color("4f7885")))
	var water_hi := _env_tint(Color("e6f3fa") if frozen else Color("82b5c2"))
	# Organic stepped-oval garden brook silhouette (blends softly into meadow grass above the sand road)
	draw_rect(Rect2(r.position.x + 5.0, r.position.y, r.size.x - 10.0, r.size.y), moss_rim)
	draw_rect(Rect2(r.position.x + 2.0, r.position.y + 1.0, r.size.x - 4.0, r.size.y - 2.0), rim_dark)
	draw_rect(Rect2(r.position.x, r.position.y + 3.0, r.size.x, r.size.y - 6.0), moss_rim)
	# Water body
	draw_rect(Rect2(r.position.x + 5.0, r.position.y + 1.5, r.size.x - 10.0, r.size.y - 3.0), water_base)
	draw_rect(Rect2(r.position.x + 2.5, r.position.y + 2.5, r.size.x - 5.0, r.size.y - 5.0), water_base)
	# Smooth lakeside pebbles along upper & lower bank
	for px_off in [4.0, 12.0, r.size.x - 13.0, r.size.x - 7.0]:
		draw_rect(Rect2(r.position.x + px_off, r.position.y + 0.5, 3.0, 1.5), rim_hi)
	draw_rect(Rect2(r.position.x + 7.0, r.end.y - 1.5, 4.0, 1.0), rim_hi)
	draw_rect(Rect2(r.end.x - 11.0, r.end.y - 1.5, 3.0, 1.0), rim_hi)
	# Water shimmer / winter ice fishing hole / night warm reflection
	if frozen:
		draw_rect(Rect2(r.position.x + 7.0, r.position.y + 3.0, 9.0, 1.0), water_hi)
		if fish_state != FishState.IDLE:
			# Chipped dark ice-fishing hole
			draw_rect(Rect2(_bobber_pos.x - 4.0, _bobber_pos.y - 2.0, 8.0, 4.0), _env_tint(Color("27475e")))
	else:
		var shim := (sin(_elapsed * 2.4) * 2.5) if motion_enabled else 0.0
		draw_rect(Rect2(roundf(r.position.x + 8.0 + shim), r.position.y + 4.0, 7.0, 1.0), Color(water_hi.r, water_hi.g, water_hi.b, 0.72))
		draw_rect(Rect2(roundf(r.end.x - 17.0 - shim * 0.7), r.end.y - 4.0, 6.0, 1.0), Color(water_hi.r, water_hi.g, water_hi.b, 0.55))
		if daylight.x > 0.35:
			var lamp_a := smoothstep(0.35, 0.75, daylight.x) * ((0.45 + 0.15 * sin(_elapsed * 3.5)) if motion_enabled else 0.50)
			draw_rect(Rect2(roundf(r.get_center().x - 5.0), r.position.y + 5.0, 10.0, 2.0), Color(0.98, 0.80, 0.42, lamp_a))
		# Lazy swimming underwater fish shadow when idle
		if fish_state == FishState.IDLE:
			var fx := r.position.x + 10.0 + ((0.5 + 0.5 * sin(_elapsed * 0.85)) if motion_enabled else 0.5) * maxf(4.0, r.size.x - 22.0)
			draw_rect(Rect2(roundf(fx), roundf(r.position.y + r.size.y * 0.52), 4.0, 2.0), Color(0.14, 0.25, 0.32, 0.45))

	# Permanently swimming released Legendary King fish in the brook pond!
	var kings: Array = _forage_snap.get("released_kings", []) if _forage_snap.get("released_kings") is Array else []
	for ki in kings.size():
		var kdef := ForageContract.fish_def(String(kings[ki]))
		var kcol := _env_tint(Color(String(kdef.get("color", "f2a4b8"))))
		var kacc := Color(String(kdef.get("accent", "ffe680")))
		var phase := ((_elapsed * (0.55 + float(ki) * 0.14)) if motion_enabled else 0.0) + float(ki) * 1.7
		var u := 0.5 + 0.5 * sin(phase)
		var dir := 1.0 if cos(phase) >= 0.0 else -1.0
		var kx := roundf(r.position.x + 7.0 + u * maxf(4.0, r.size.x - 16.0))
		var ky := roundf(r.position.y + 3.0 + float(ki % 2) * 3.0)
		var alpha := 0.48 if frozen else 0.92
		draw_rect(Rect2(kx - 2.0, ky, 5.0, 2.0), Color(kcol.r, kcol.g, kcol.b, alpha))
		draw_rect(Rect2(kx - dir * 3.0, ky - 0.5, 2.0, 3.0), Color(kacc.r, kacc.g, kacc.b, alpha * 0.85))
		if not frozen and motion_enabled and sin(_elapsed * 4.5 + float(ki)) > 0.55:
			draw_rect(Rect2(kx, ky - 1.0, 1.5, 1.0), Color(1.0, 0.95, 0.72, 0.85))

	# Slanted bamboo fishing rod on left bank
	var rod_base := Vector2(r.position.x + 1.0, r.position.y + 4.0)
	var bend := 2.5 if fish_state == FishState.BITING else (1.2 if fish_state == FishState.REELING else 0.0)
	var tip := _rod_tip + Vector2(0.0, bend)
	draw_line(rod_base, tip, _env_tint(Color("7d633d")), 1.5)
	draw_line(rod_base + Vector2(0.0, -0.5), tip + Vector2(0.0, -0.5), _env_tint(Color("bfa068")), 1.0)
	# Tiny bank creel basket indicator when player holds fresh fish for the ginger cat!
	if has_fresh_fish():
		var bx := r.position.x - 3.0
		var by := r.position.y + 3.0
		draw_rect(Rect2(bx, by, 5.0, 4.0), _env_tint(Color("755233")))
		draw_rect(Rect2(bx + 1.0, by + 1.0, 3.0, 2.0), _env_tint(Color("9ad4e8")))

	# Fishing line, bobber & leaping fish
	if fish_state in [FishState.CASTING, FishState.WAITING, FishState.BITING]:
		var dip := ((sin(_elapsed * 22.0) * 2.0 + 1.5) if fish_state == FishState.BITING else sin(_elapsed * 3.0) * 0.6) if motion_enabled else (1.5 if fish_state == FishState.BITING else 0.0)
		var bp := _bobber_pos + Vector2(0.0, dip)
		draw_line(tip, bp, Color(0.95, 0.93, 0.88, 0.62), 1.0)
		draw_rect(Rect2(roundf(bp.x - 1.0), roundf(bp.y - 2.0), 2.0, 2.0), Color("e64937"))
		draw_rect(Rect2(roundf(bp.x - 1.0), roundf(bp.y), 2.0, 1.0), Color("f7f3e8"))
		if fish_state == FishState.BITING:
			var pulse := (0.55 + 0.45 * sin(_elapsed * 14.0)) if motion_enabled else 0.90
			draw_circle(bp - Vector2(0.0, 5.0), 3.0, Color(1.0, 0.88, 0.42, 0.36 * pulse))
			draw_rect(Rect2(roundf(bp.x - 0.5), roundf(bp.y - 7.0), 1.5, 3.0), Color(1.0, 0.94, 0.64, 0.95))
	elif fish_state == FishState.REELING:
		var arc_p := _bobber_pos.lerp(rod_base + Vector2(2.0, -4.0), _reel_progress)
		arc_p.y -= sin(PI * _reel_progress) * 24.0
		draw_line(tip, arc_p, Color(0.95, 0.93, 0.88, 0.50), 1.0)
		_draw_mini_fish(arc_p, _reel_fish_color, -1.0)


func _draw_mini_fish(pos: Vector2, col: Color, dir: float) -> void:
	var x := roundf(pos.x)
	var y := roundf(pos.y)
	draw_rect(Rect2(x - 2.0, y - 1.0, 4.0, 2.5), col)
	draw_rect(Rect2(x - dir * 3.0, y - 1.5, 1.5, 3.0), col.darkened(0.18))
	draw_rect(Rect2(x + dir * 1.0, y - 0.5, 1.0, 1.0), Color("1f1713"))


func _draw_tree_caption() -> void:
	var tree_name := _hovered_target if tree_rects.has(_hovered_target) else ""
	if tree_name.is_empty():
		if _chop_fx_time <= 0.0 or not tree_rects.has(_chop_fx_tree):
			return
		tree_name = _chop_fx_tree
	var cap := tree_caption(tree_name)
	if cap.is_empty():
		return
	var accent: Color = cap.accent
	var ink: Color = cap.ink
	_draw_caption_bar(Vector2(cap.anchor), String(cap.text), accent, ink, float(cap.fade))


## 摇林拾薪 树旁唯一文字条：悬停显示「摇林拾薪　林珍 x/y　游戏日余 a，今日余 b」，
## 砍树时同一条切换为含本次所得的反馈（%s 为「+N 木材」或「林珍名 +N 木材」），淡出后回到悬停文案。
func tree_caption(tree_name: String) -> Dictionary:
	if not tree_rects.has(tree_name):
		return {}
	var tr: Rect2 = tree_rects[tree_name]
	var wc := int(_forage_snap.get("wood_count", 0))
	var wt := maxi(1, int(_forage_snap.get("wood_total", ForageContract.wood_finds().size())))
	var gl := int(_forage_snap.get("game_left", 0))
	var rl := int(_forage_snap.get("real_left", 0))
	var text := GameText.camp_ui("camp_forage.tree.hint") % [wc, wt, gl, rl]
	var accent := Color("8cc07c")
	var ink: Color = UI.SKY_INK
	var fade := 1.0
	if _chop_fx_time > 0.0 and _chop_fx_tree == tree_name:
		var u := 1.0 - clampf(_chop_fx_time / CHOP_FX_LIFE, 0.0, 1.0)
		var fx_fade := minf(1.0, 0.40 + u * 12.0) * (1.0 - smoothstep(0.65, 1.0, u))
		if fx_fade > 0.02:
			text = GameText.camp_ui("camp_forage.tree.chop") % [_chop_fx_gain, wc, wt, gl, rl]
			accent = _chop_fx_color
			ink = _chop_fx_color
			fade = 1.0 if _hovered_target == tree_name else fx_fade
		elif _hovered_target != tree_name:
			fade = 0.0
	return {
		"text": text,
		"accent": accent,
		"ink": ink,
		"fade": fade,
		"anchor": Vector2(tr.get_center().x, maxf(38.0, tr.position.y - 4.0)),
	}


func _draw_caption_bar(anchor: Vector2, text: String, accent: Color, ink: Color, fade: float) -> void:
	var font := ThemeDB.fallback_font
	if font == null or text.is_empty() or fade <= 0.02:
		return
	var font_sz := 10
	var tw := ceilf(UI.Typography.text_width(font, text, font_sz))
	var bw := tw + 12.0
	var bh := 15.0
	var bx := clampf(roundf(anchor.x - bw * 0.5), 4.0, maxf(4.0, size.x - bw - 4.0))
	var by := clampf(roundf(anchor.y - bh), 34.0, maxf(34.0, size.y - bh - 4.0))
	draw_rect(Rect2(bx, by, bw, bh), Color(0.10, 0.085, 0.07, 0.80 * fade))
	draw_rect(Rect2(bx, by + 2.0, 2.0, bh - 4.0), Color(accent.r, accent.g, accent.b, 0.95 * fade))
	var ascent := font.get_ascent(font_sz)
	UI.Typography.draw_text(self, font, Vector2(bx + 6.5, by + roundf((bh - font.get_height(font_sz)) * 0.5 + ascent)), text, font_sz, Color(ink.r, ink.g, ink.b, fade))


func _draw_hover_whisper() -> void:
	if _hovered_target != "pond" or not pond_rect.has_area():
		return
	var text := ""
	var anchor := Vector2(pond_rect.get_center().x, pond_rect.position.y - 16.0)
	if fish_state == FishState.BITING:
		text = GameText.camp_ui("camp_forage.pond.hint_bite")
	elif auto_casts_left > 0:
		text = GameText.camp_ui("camp_forage.pond.hint_auto") % auto_casts_left
	elif fish_state in [FishState.CASTING, FishState.WAITING]:
		text = GameText.camp_ui("camp_forage.pond.hint_wait")
	else:
		var cc := int(_forage_snap.get("caught_count", 0))
		var ft := maxi(1, int(_forage_snap.get("fish_total", ForageContract.fish_pool().size())))
		var ff := int(_forage_snap.get("fresh_fish", 0))
		text = GameText.camp_ui("camp_forage.pond.hint_idle") % [cc, ft, ff]
	_draw_caption_bar(anchor, text, Color("8ecae6"), UI.SKY_INK, 1.0)


func _draw_floats() -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	for f: Dictionary in _floats:
		var u := clampf(float(f.life) / maxf(0.1, float(f.max_life)), 0.0, 1.0)
		var fade := minf(1.0, 0.45 + u * 12.0) * (1.0 - smoothstep(0.65, 1.0, u))
		if fade <= 0.02:
			continue
		var txt := String(f.text)
		var font_sz := 11
		var tw := ceilf(UI.Typography.text_width(font, txt, font_sz))
		var bw := tw + 12.0
		var bh := 16.0
		var base := Vector2(f.pos)
		var bx := clampf(roundf(base.x - bw * 0.5), 4.0, maxf(4.0, size.x - bw - 4.0))
		var by := clampf(roundf(base.y - u * 16.0 - bh * 0.5), 34.0, maxf(34.0, size.y - bh - 4.0))
		var accent: Color = f.col
		draw_rect(Rect2(bx, by, bw, bh), Color(0.09, 0.075, 0.06, 0.82 * fade))
		draw_rect(Rect2(bx, by + 2.0, 2.0, bh - 4.0), Color(accent.r, accent.g, accent.b, 0.95 * fade))
		var ascent := font.get_ascent(font_sz)
		UI.Typography.draw_text(self, font, Vector2(bx + 6.5, by + roundf((bh - font.get_height(font_sz)) * 0.5 + ascent)), txt, font_sz, Color(accent.r, accent.g, accent.b, fade))
