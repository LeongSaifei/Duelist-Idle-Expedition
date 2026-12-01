extends Control
## Renders recruited heroes strolling and resting in the Camp Courtyard with click-to-inspect support.
const CourtyardLabels = preload("res://scripts/views/camp/courtyard/camp_courtyard_labels.gd")
signal sound_requested(kind: String)
signal hero_inspect_requested(hero_id: String)

const PixelActor = preload("res://scripts/views/shared/characters/pixel_actor.gd")
const SPOTS := [
	{"nx": 0.305, "ny_off": 14.0, "flip": false},
	{"nx": 0.695, "ny_off": 16.0, "flip": true},
]
static var GREETINGS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/camp_ui.json").data["camp_courtyard_heroes.greetings"])

var library: RefCounted
var motion_enabled := true
var floor_y_px := 560.0
var _entries: Array[Dictionary] = []
var _actors: Array[Control] = []
var _hit_rects: Dictionary = {} # member_id -> Rect2
var _hovered_id := ""
var _selected_id := ""
var _speech := ""
var _env_weather := "clear"
var _env_occasion := ""
var _has_recent_spoils := false


func set_context(env: Dictionary, occasion_name := "", has_spoils := false) -> void:
	_env_weather = String(env.get("weather_mode", "clear"))
	_env_occasion = occasion_name.strip_edges()
	_has_recent_spoils = has_spoils


func _ready() -> void:
	name = "CourtyardVisitingHeroes"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in range(SPOTS.size()):
		var a := PixelActor.new()
		a.name = "CourtyardHero%d" % i
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		a.preserve_relative_size = true
		a.focus_idle_camera = true
		a.keep_idle_scale = true
		a.ground_ratio = 0.88
		a.scale_step = 0.25
		a.zoom_ratio = 1.25
		a.visible = false
		a.actor.animation_finished.connect(_on_actor_anim_done.bind(a))
		add_child(a)
		_actors.append(a)
	resized.connect(_layout)


func set_character_library(source: RefCounted) -> void:
	library = source


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for a in _actors:
		a.set_motion_enabled(enabled)


func set_floor_y(fy: float) -> void:
	if not is_equal_approx(floor_y_px, fy):
		floor_y_px = fy
		_layout()


func present(entries: Array) -> void:
	_entries.clear()
	for raw in entries:
		if raw is Dictionary and _entries.size() < SPOTS.size():
			_entries.append(raw)
	if library == null:
		for a in _actors:
			a.visible = false
		_hit_rects.clear()
		dismiss_bubble()
		return
	var valid_ids: Array[String] = []
	for i in range(SPOTS.size()):
		var a := _actors[i]
		if i < _entries.size():
			var e: Dictionary = _entries[i]
			var vid := String(e.get("visual_id", ""))
			var mid := String(e.get("id", ""))
			valid_ids.append(mid)
			if a.visual_id != vid:
				a.set_visual(library, vid)
				a.play_action(String(library.default_action(vid)))
			a.actor.flip_h = bool(SPOTS[i].flip)
			a.set_motion_enabled(motion_enabled)
			a.visible = true
		else:
			a.visible = false
	if not _selected_id.is_empty() and not valid_ids.has(_selected_id):
		dismiss_bubble()
	_layout()


func _layout() -> void:
	_hit_rects.clear()
	if size.x < 40.0 or size.y < 40.0:
		return
	var box_w := 108.0
	var box_h := 124.0
	for i in range(mini(_entries.size(), SPOTS.size())):
		var a := _actors[i]
		if not a.visible:
			continue
		var sp: Dictionary = SPOTS[i]
		var fx := roundf(size.x * float(sp.nx))
		var fy := roundf(floor_y_px + float(sp.ny_off))
		a.position = Vector2(roundf(fx - box_w * 0.5), roundf(fy - box_h * a.ground_ratio))
		a.size = Vector2(box_w, box_h)
		a.max_display_size = Vector2(96.0, 112.0)
		a.arrange()
		var mid := String(_entries[i].get("id", ""))
		_hit_rects[mid] = Rect2(fx - 28.0, fy - 82.0, 56.0, 84.0)
	queue_redraw()


func _draw() -> void:
	for i in range(mini(_entries.size(), SPOTS.size())):
		var a := _actors[i]
		if not a.visible:
			continue
		var mid := String(_entries[i].get("id", ""))
		var r: Rect2 = _hit_rects.get(mid, Rect2())
		if not r.has_area():
			continue
		var cx := r.get_center().x
		var fy := r.end.y - 2.0
		draw_rect(Rect2(roundf(cx - 16.0), roundf(fy - 2.0), 32.0, 5.0), Color(0.08, 0.05, 0.03, 0.30))
		if mid == _hovered_id or mid == _selected_id:
			CourtyardLabels.draw_name(self, Vector2(cx, fy), String(_entries[i].name))
		if mid == _selected_id:
			CourtyardLabels.draw_speech(self, Vector2(cx, fy), _speech, 88.0)


func hit_test(pos: Vector2) -> String:
	if not visible:
		return ""
	for mid in _hit_rects:
		if (_hit_rects[mid] as Rect2).has_point(pos):
			return String(mid)
	return ""


func set_hovered(member_id: String) -> void:
	if _hovered_id != member_id:
		_hovered_id = member_id
		queue_redraw()


func handle_motion(pos: Vector2) -> bool:
	var hit := hit_test(pos)
	set_hovered(hit)
	return not hit.is_empty()


func handle_click(pos: Vector2, double_click := false) -> bool:
	var hit := hit_test(pos)
	if hit.is_empty():
		return false
	if double_click:
		dismiss_bubble()
		hero_inspect_requested.emit(hit)
		return true
	return interact(hit)


func handle_escape() -> bool:
	return dismiss_bubble()


func interact(member_id: String) -> bool:
	if not _hit_rects.has(member_id):
		return false
	if _selected_id == member_id:
		dismiss_bubble()
		sound_requested.emit("paper")
		return true
	_selected_id = member_id
	var entry := {}
	for i in range(_entries.size()):
		if String(_entries[i].get("id", "")) == member_id:
			entry = _entries[i]
			_play_reaction(_actors[i])
			break
	if entry.is_empty():
		return false
	_speech = _pick_greeting(member_id)
	sound_requested.emit("wood")
	queue_redraw()
	return true


func _pick_greeting(member_id: String) -> String:
	if not _env_occasion.is_empty():
		return GameText.camp_ui("camp_courtyard_heroes.greet.occasion") % _env_occasion
	if _has_recent_spoils:
		return GameText.camp_ui("camp_courtyard_heroes.greet.spoils")
	if _env_weather in ["rain", "moderate_rain", "severe", "lightning"]:
		return GameText.camp_ui("camp_courtyard_heroes.greet.rain")
	if _env_weather == "light_snow":
		return GameText.camp_ui("camp_courtyard_heroes.greet.snow")
	return GREETINGS[absi(member_id.hash()) % GREETINGS.size()]


func dismiss_bubble() -> bool:
	var was_open := not _selected_id.is_empty()
	_selected_id = ""
	_speech = ""
	queue_redraw()
	return was_open


func _play_reaction(actor_ctrl: Control) -> void:
	if not motion_enabled or library == null or actor_ctrl == null or actor_ctrl.visual_id.is_empty():
		return
	var frames: SpriteFrames = library.frames(actor_ctrl.visual_id)
	var def_act := String(library.default_action(actor_ctrl.visual_id))
	if frames == null:
		return
	for cand in ["attack1", "attack", "cast", "block", "heal", "dash"]:
		if cand != def_act and frames.has_animation(cand) and not frames.get_animation_loop(cand):
			actor_ctrl.play_action(cand)
			return


func _on_actor_anim_done(actor_ctrl: Control) -> void:
	if is_instance_valid(actor_ctrl) and library != null and not actor_ctrl.visual_id.is_empty():
		actor_ctrl.play_action(String(library.default_action(actor_ctrl.visual_id)))
