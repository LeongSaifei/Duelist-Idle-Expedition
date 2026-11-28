extends Control
## Ultra-Restrained Dual-NPC Social Dilemma Tray ("双人茶话轻抉择漆木托盘").
## - Zero rectangular chrome, zero close × button, zero outcome spoiler text!
## - Top strip: Relation · Name A ↔ Name B + 6 glazed celadon Tea-Spirit beads on walnut rim
## - Center: 1 concise debate topic line
## - Bottom: 2 tactile hand-carved cedar wooden voting slips (hover shows tea cost and resource return)

signal choice_selected(pair_id: String, side: String)
signal closed

const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const HoverPlacement = preload("res://scripts/views/shared/hover_placement.gd")
const Artifacts = preload("res://scripts/views/camp/camp_tea_artifacts.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

const INK := Color("34291f")
const IVORY := Color("fbf1dc")
const GOLD_HI := Color("f7dc8e")
const SEAL := Color("b03f2c")
const SEAL_HI := Color("de5b45")
const INDIGO := Color("365273")
const INDIGO_HI := Color("6c96c4")

var is_open := false
var current_pair: Dictionary = {}

var _snapshot: Dictionary = {}
var _anchor_pos := Vector2.ZERO
var _tea_rem := CampNpcs.TEA_SPIRIT_MAX
var _tea_max := CampNpcs.TEA_SPIRIT_MAX
var _cost_items: Array = []
var _hovered_side := ""

var _dismiss_bg: Control
var _tray: Control
var _relation_lbl: Label
var _names_lbl: Label
var _topic_lbl: Label
var _btn_a: Button
var _btn_b: Button
var _hover_slip: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 42
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_dismiss_bg = Control.new()
	_dismiss_bg.name = "DilemmaDismiss"
	_dismiss_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dismiss_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_dismiss_bg.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			close_tray()
			_dismiss_bg.accept_event())
	add_child(_dismiss_bg)

	_tray = Control.new()
	_tray.name = "DilemmaTray"
	_tray.mouse_filter = Control.MOUSE_FILTER_STOP
	_tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tray.draw.connect(_draw_tray_bg)
	_tray.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			close_tray()
			_tray.accept_event())
	add_child(_tray)

	var header := HBoxContainer.new()
	header.name = "DilemmaHeader"
	header.position = Vector2(22, 9)
	header.add_theme_constant_override("separation", 4)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(header)
	_relation_lbl = Label.new()
	_names_lbl = Label.new()
	var dot := ColorRect.new()
	dot.color = IVORY
	dot.custom_minimum_size = Vector2(2, 2)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_relation_lbl)
	header.add_child(dot)
	header.add_child(_names_lbl)
	for label: Label in [_relation_lbl, _names_lbl]:
		Typography.apply(label, &"heading")
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", IVORY)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_topic_lbl = Label.new()
	_topic_lbl.name = "DilemmaTopic"
	Typography.apply(_topic_lbl, &"body")
	_topic_lbl.add_theme_font_size_override("font_size", 12)
	_topic_lbl.add_theme_color_override("font_color", IVORY)
	_topic_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_topic_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tray.add_child(_topic_lbl)

	_btn_a = _make_wooden_slip("DilemmaChoiceA", "a", SEAL_HI)
	_tray.add_child(_btn_a)

	_btn_b = _make_wooden_slip("DilemmaChoiceB", "b", INDIGO_HI)
	_tray.add_child(_btn_b)

	_hover_slip = Control.new()
	_hover_slip.name = "DilemmaHoverSlip"
	_hover_slip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hover_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_slip.z_index = 10
	_hover_slip.draw.connect(_draw_hover_slip)
	_tray.add_child(_hover_slip)


func _make_wooden_slip(node_name: String, side: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("ui_custom_feedback", true)
	btn.set_meta("ui_custom_audio", true)
	btn.tooltip_text = ""
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, empty)
	btn.text = ""
	btn.set_meta("side", side)
	btn.set_meta("accent", accent)
	btn.set_meta("slip_title", "")
	btn.set_meta("hovered", false)
	btn.mouse_entered.connect(func():
		btn.set_meta("hovered", true)
		_hovered_side = side
		btn.queue_redraw()
		if is_instance_valid(_hover_slip):
			_hover_slip.queue_redraw())
	btn.mouse_exited.connect(func():
		btn.set_meta("hovered", false)
		if _hovered_side == side:
			_hovered_side = ""
		btn.queue_redraw()
		if is_instance_valid(_hover_slip):
			_hover_slip.queue_redraw())
	btn.draw.connect(_draw_wooden_slip.bind(btn))
	btn.pressed.connect(func():
		var pid := String(current_pair.get("id", ""))
		if not pid.is_empty():
			close_tray()
			choice_selected.emit(pid, side))
	return btn


func open_for_pair(anchor_pos: Vector2, full_snapshot: Dictionary, pair: Dictionary) -> void:
	if pair.is_empty():
		close_tray()
		return
	current_pair = pair.duplicate(true)
	_snapshot = full_snapshot
	_anchor_pos = anchor_pos
	is_open = true
	visible = true
	_hovered_side = ""
	var npcs_data: Dictionary = _snapshot.get("camp_npcs", {})
	_tea_max = int(npcs_data.get("tea_spirit_max", CampNpcs.TEA_SPIRIT_MAX))
	_tea_rem = int(npcs_data.get("tea_spirit_remaining", _tea_max))
	_cost_items = CampNpcs.action_cost_items("all", "dilemma", _snapshot)
	var can_afford := _tea_rem >= 1

	var npc_a := CampNpcs.npc_of(String(pair.a))
	var npc_b := CampNpcs.npc_of(String(pair.b))
	var name_a := String(npc_a.get("name", ""))
	var name_b := String(npc_b.get("name", ""))
	_relation_lbl.text = String(pair.get("relation", GameText.npc_interactions("camp_npc_dilemma_tray.open_for_pair.relation_lbl_text")))
	_names_lbl.text = "%s ↔ %s" % [name_a, name_b]
	_topic_lbl.text = String(pair.get("topic", ""))

	_btn_a.disabled = not can_afford
	_btn_a.set_meta("slip_title", String(pair.get("choice_a", "")))
	_btn_b.disabled = not can_afford
	_btn_b.set_meta("slip_title", String(pair.get("choice_b", "")))

	var tray_w := 348.0 + maxf(0.0, float(_tea_max - CampNpcs.TEA_SPIRIT_MAX) * 10.0)
	var tray_h := 126.0
	var p_sz := size if size.x > 100.0 else Vector2(1120.0, 700.0)
	var tx := clampf(floorf(_anchor_pos.x - tray_w * 0.5), 16.0, maxf(16.0, p_sz.x - tray_w - 16.0))
	var ty := floorf(_anchor_pos.y - tray_h - 62.0)
	if ty < 52.0:
		ty = clampf(floorf(_anchor_pos.y + 18.0), 52.0, maxf(52.0, p_sz.y - tray_h - 16.0))
	_tray.position = Vector2(tx, ty)
	_tray.size = Vector2(tray_w, tray_h)
	_topic_lbl.position = Vector2(16.0, 38.0)
	_topic_lbl.size = Vector2(tray_w - 32.0, 20.0)
	var sw := floorf((tray_w - 52.0) * 0.5)
	var sh := 46.0
	_btn_a.position = Vector2(18.0, 66.0)
	_btn_a.size = Vector2(sw, sh)
	_btn_b.position = Vector2(tray_w - sw - 18.0, 66.0)
	_btn_b.size = Vector2(sw, sh)
	_btn_a.queue_redraw()
	_btn_b.queue_redraw()
	_tray.queue_redraw()
	if is_instance_valid(_hover_slip):
		_hover_slip.queue_redraw()


func set_hovered_side_for_preview(side: String) -> void:
	_hovered_side = side
	if is_instance_valid(_btn_a):
		_btn_a.set_meta("hovered", side == "a")
		_btn_a.queue_redraw()
	if is_instance_valid(_btn_b):
		_btn_b.set_meta("hovered", side == "b")
		_btn_b.queue_redraw()
	if is_instance_valid(_hover_slip):
		_hover_slip.queue_redraw()


func close_tray() -> void:
	if not is_open and not visible:
		return
	is_open = false
	visible = false
	_hovered_side = ""
	closed.emit()


func handle_escape() -> bool:
	if is_open:
		close_tray()
		return true
	return false


func _draw_tray_bg() -> void:
	var s := _tray.size
	if s.x < 80.0 or s.y < 60.0:
		return
	var bevel := 8.0
	var sh_poly := PackedVector2Array([
		Vector2(bevel, 5.0), Vector2(s.x - bevel, 5.0),
		Vector2(s.x + 1.0, s.y + 4.0), Vector2(-1.0, s.y + 4.0),
	])
	_tray.draw_colored_polygon(sh_poly, Color(0.03, 0.02, 0.01, 0.30))
	var top_poly := PackedVector2Array([
		Vector2(bevel, 2.0), Vector2(s.x - bevel, 2.0),
		Vector2(s.x - 1.0, s.y - 3.0), Vector2(1.0, s.y - 3.0),
	])
	_tray.draw_colored_polygon(top_poly, Color("302016ec"))
	_tray.draw_rect(Rect2(2.0, s.y - 4.0, s.x - 4.0, 4.0), Color("21150e"))
	_tray.draw_rect(Rect2(bevel + 2.0, 2.0, s.x - bevel * 2.0 - 4.0, 1.5), Color("e8cfa0", 0.24))

	# Unified calm dark-walnut header (matching QuickMenu, zero glaring white box!)
	_tray.draw_rect(Rect2(14.0, 31.0, s.x - 28.0, 1.0), Color(0.92, 0.84, 0.70, 0.12))
	_tray.draw_rect(Rect2(15.0, 11.0, 2.0, 14.0), Color("b54938"))
	Artifacts.draw_tea_spirit_beads(_tray, s.x - 18.0, 18.0, _tea_rem, _tea_max)


func _draw_wooden_slip(btn: Button) -> void:
	# Understated hand-cut cedar voting tally ("桧木评理签", muted lacquer & zero wireframe!)
	var s := btn.size
	var hov := bool(btn.get_meta("hovered", false)) and not btn.disabled
	var side := String(btn.get_meta("side", "a"))
	var muted_acc := Color("9e4436") if side == "a" else Color("4a6480")
	var lift := -1.5 if hov else 0.0
	var r := Rect2(0.0, 2.0 + lift, s.x, s.y - 4.0)
	var wood_c := Color("efe5ce") if hov else (Color("e3d6ba") if not btn.disabled else Color("9e927f"))
	btn.draw_rect(Rect2(2.0, r.end.y, s.x - 4.0, 2.5), Color(0.05, 0.03, 0.01, 0.24))
	btn.draw_rect(Rect2(r.position.x + 3.0, r.position.y, r.size.x - 6.0, r.size.y), wood_c)
	btn.draw_rect(Rect2(r.position.x, r.position.y + 3.0, r.size.x, r.size.y - 6.0), wood_c)
	btn.draw_rect(Rect2(r.position.x + 3.0, r.position.y, r.size.x - 6.0, 1.5), Color(1.0, 0.98, 0.92, 0.42 if not btn.disabled else 0.16))
	btn.draw_rect(Rect2(r.position.x + 7.0, r.position.y + 6.0, 2.5, r.size.y - 12.0), muted_acc if not btn.disabled else Color("7d7263"))

	var hfont := Typography.HEADING
	var title := String(btn.get_meta("slip_title", ""))
	var baseline := r.get_center().y + (hfont.get_ascent(13) - hfont.get_descent(13)) * 0.5
	btn.draw_string(hfont, Vector2(10, roundf(baseline)), title, HORIZONTAL_ALIGNMENT_CENTER, s.x - 14, 13, INK if not btn.disabled else Color("5c5246"))



func _draw_hover_slip() -> void:
	if _hovered_side.is_empty() or _cost_items.is_empty():
		return
	var font := Typography.CAPTION
	if font == null:
		return
	var target_btn: Button = _btn_a if _hovered_side == "a" else _btn_b
	Artifacts.draw_action_slip(
		_hover_slip,
		HoverPlacement.rect_in(_hover_slip, target_btn),
		"", _cost_items, font, Callable(UI, "resource_icon"), "",
		current_pair.get("reward_a" if _hovered_side == "a" else "reward_b", {})
	)
