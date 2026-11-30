extends Control
## Lightweight diegetic visiting troupe members layer ("庭院闲暇队员串门"):
## Displays 1..2 idle recruited heroes pausing quietly on the courtyard gravel corridor,
## staggered cleanly away from building entrances and courtyard neighbors.
## Clicking a visiting hero plays a brief reaction & opens an Echizen-washi micro-bubble
## with a 1-click "查看档案 ›" jump straight to Residence Hall.

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal hero_inspect_requested(member_id: String)
signal sound_requested(kind: String)

const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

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
var _bubble_panel: PanelContainer
var _bubble_lbl: Label
var _bubble_btn: Button
var _bubble_tween: Tween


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
		a.zoom_ratio = 1.0
		a.visible = false
		a.actor.animation_finished.connect(_on_actor_anim_done.bind(a))
		add_child(a)
		_actors.append(a)
	_build_bubble()
	resized.connect(_layout)


func _build_bubble() -> void:
	_bubble_panel = PanelContainer.new()
	_bubble_panel.name = "HeroVisitBubble"
	_bubble_panel.visible = false
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bubble_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var box := UI.flat_box({
		"bg_color": Color("faf3e2f5"),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 8,
		"shadow_offset": Vector2(0, 3),
		"shadow_color": Color(0.08, 0.05, 0.03, 0.30),
		"content_margin_left": 10.0,
		"content_margin_right": 10.0,
		"content_margin_top": 7.0,
		"content_margin_bottom": 7.0,
	})
	_bubble_panel.add_theme_stylebox_override("panel", box)
	add_child(_bubble_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_bubble_panel.add_child(col)

	_bubble_lbl = Label.new()
	_bubble_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_lbl.custom_minimum_size = Vector2(180.0, 0.0)
	Typography.apply(_bubble_lbl, &"caption")
	_bubble_lbl.add_theme_font_size_override("font_size", 11)
	_bubble_lbl.add_theme_color_override("font_color", UI.INK)
	col.add_child(_bubble_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)

	_bubble_btn = Button.new()
	_bubble_btn.name = "HeroInspectJump"
	UI.set_copy(_bubble_btn, GameText.camp_ui("camp_courtyard_heroes.build_bubble.bubble_btn_text"))
	_bubble_btn.theme_type_variation = "CaptionQuietButton"
	_bubble_btn.focus_mode = Control.FOCUS_NONE
	_bubble_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bubble_btn.set_meta("ui_custom_audio", true)
	_bubble_btn.add_theme_color_override("font_color", UI.SEAL)
	_bubble_btn.pressed.connect(func():
		var target := _selected_id
		dismiss_bubble()
		if not target.is_empty():
			sound_requested.emit("paper")
			hero_inspect_requested.emit(target))
	row.add_child(_bubble_btn)


func set_character_library(source: RefCounted) -> void:
	library = source


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for a in _actors:
		a.set_motion_enabled(enabled)
	if not enabled and _bubble_tween != null:
		_bubble_tween.kill()
		_bubble_tween = null
		if _bubble_panel != null:
			_bubble_panel.modulate = Color.WHITE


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
	var box_w := 92.0
	var box_h := 112.0
	for i in range(mini(_entries.size(), SPOTS.size())):
		var a := _actors[i]
		if not a.visible:
			continue
		var sp: Dictionary = SPOTS[i]
		var fx := roundf(size.x * float(sp.nx))
		var fy := roundf(floor_y_px + float(sp.ny_off))
		a.position = Vector2(roundf(fx - box_w * 0.5), roundf(fy - box_h * a.ground_ratio))
		a.size = Vector2(box_w, box_h)
		a.max_display_size = Vector2(82.0, 96.0)
		a.arrange()
		var mid := String(_entries[i].get("id", ""))
		_hit_rects[mid] = Rect2(fx - 26.0, fy - 76.0, 52.0, 78.0)
	_position_bubble()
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
			var nm := CopyFormat.meta(String(_entries[i].get("name", "")), CopyFormat.level(int(_entries[i].get("level", 1))))
			var f := Typography.CAPTION
			var tw := Typography.text_width(f, nm, 11)
			var pw := roundf(tw + 14.0)
			var pr := Rect2(roundf(cx - pw * 0.5), roundf(fy + 4.0), pw, 20.0)
			draw_rect(pr, Color("38261be6"))
			Typography.draw_text(self, f, Vector2(pr.position.x + 7.0, pr.position.y + 14.0), nm, 11, Color("f8eed6"))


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


func handle_click(pos: Vector2) -> bool:
	var hit := hit_test(pos)
	if hit.is_empty():
		return false
	return interact(hit)


func handle_escape() -> bool:
	return dismiss_bubble()


func interact(member_id: String) -> bool:
	if not _hit_rects.has(member_id):
		return false
	if _selected_id == member_id and _bubble_panel != null and _bubble_panel.visible:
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
	var line: String = GREETINGS[abs(member_id.hash()) % GREETINGS.size()]
	UI.set_copy(_bubble_lbl, GameText.camp_ui("camp_courtyard_heroes.speech_fmt") % [String(entry.get("name", "")), CopyFormat.quote(line)])
	_bubble_panel.visible = true
	_position_bubble()
	if motion_enabled and is_inside_tree():
		if _bubble_tween != null:
			_bubble_tween.kill()
		_bubble_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_bubble_tween = TweenSlots.restart_tween(self, &"bubble_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_bubble_tween.tween_property(_bubble_panel, "modulate:a", 1.0, 0.12)
		_bubble_tween.finished.connect(func(): _bubble_tween = null)
	else:
		_bubble_panel.modulate = Color.WHITE
	sound_requested.emit("wood")
	queue_redraw()
	return true


func dismiss_bubble() -> bool:
	var was_open := _bubble_panel != null and _bubble_panel.visible
	_selected_id = ""
	if _bubble_tween != null:
		_bubble_tween.kill()
		_bubble_tween = null
	if _bubble_panel != null:
		_bubble_panel.visible = false
		_bubble_panel.modulate = Color.WHITE
	queue_redraw()
	return was_open


func _position_bubble() -> void:
	if _bubble_panel == null or not _bubble_panel.visible or not _hit_rects.has(_selected_id):
		return
	var r: Rect2 = _hit_rects[_selected_id]
	_bubble_panel.reset_size()
	var sz := _bubble_panel.get_combined_minimum_size()
	var bx := clampf(roundf(r.get_center().x - sz.x * 0.5), 14.0, maxf(14.0, size.x - sz.x - 14.0))
	var by := clampf(roundf(r.position.y - sz.y - 10.0), 14.0, maxf(14.0, size.y - sz.y - 74.0))
	_bubble_panel.position = Vector2(bx, by)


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
