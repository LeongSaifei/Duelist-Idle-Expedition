extends Control
## 营地和风祝言成婚演出 2.0 · 朱红鸟居神前祝言帖（CampWeddingCeremony）
## 献上「同心红线结」结为伴侣时触发：手绘像素鸟居与暖灯画幕、伴侣实时立绘、飘落樱瓣金箔与朱红誓言卷轴。

signal dismissed
signal sound_requested(kind: String)

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")

var is_active := false
var motion_enabled := true
var _petals: Array[Dictionary] = []

var _backdrop: _ToriiBackdrop
var _card: PanelContainer
var _portrait: Control
var _knot_ornament: Control
var _heading_lbl: Label
var _vow_lbl: Label
var _bonus_lbl: Label


class _ToriiBackdrop extends Control:
	var motion_enabled := true
	var _t := 0.0
	var petals: Array[Dictionary] = []

	func _ready() -> void:
		MotionGuard.bind(self, _sync, false)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _sync() -> void:
		MotionGuard.sync(self, motion_enabled and visible)

	func set_active_motion(enabled: bool) -> void:
		motion_enabled = enabled
		_sync()
		queue_redraw()

	func _process(delta: float) -> void:
		_t += minf(delta, 0.05)
		for p in petals:
			p["y"] = fmod(float(p["y"]) + float(p["spd"]) * delta, 1.0)
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		# Deep evening shrine scrim
		draw_rect(rect, Color(0.11, 0.03, 0.035, 0.64), true)
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		# Warm shrine aura glow behind the plaque
		draw_circle(Vector2(cx, cy - 10.0), 210.0, Color(0.95, 0.72, 0.38, 0.09))
		draw_circle(Vector2(cx, cy - 10.0), 140.0, Color(0.96, 0.48, 0.34, 0.08))

		# Hand-crafted 16-bit crimson Torii Shrine Silhouette framing the ceremony card
		var torii_red := Color("9e2d24", 0.92)
		var torii_hi := Color("c94336", 0.92)
		var torii_cap := Color("241512", 0.94)
		var gold := Color("e6bd64", 0.92)
		var top_y := cy - 196.0
		var bot_y := cy + 206.0
		# Twin side pillars
		draw_rect(Rect2(cx - 210.0, top_y + 18.0, 18.0, bot_y - top_y - 18.0), torii_red, true)
		draw_rect(Rect2(cx - 208.0, top_y + 18.0, 5.0, bot_y - top_y - 18.0), torii_hi, true)
		draw_rect(Rect2(cx + 192.0, top_y + 18.0, 18.0, bot_y - top_y - 18.0), torii_red, true)
		draw_rect(Rect2(cx + 194.0, top_y + 18.0, 5.0, bot_y - top_y - 18.0), torii_hi, true)
		# Upper Kasagi beam & curved eaves
		draw_rect(Rect2(cx - 266.0, top_y, 532.0, 16.0), torii_cap, true)
		draw_rect(Rect2(cx - 254.0, top_y + 10.0, 508.0, 14.0), torii_red, true)
		draw_rect(Rect2(cx - 250.0, top_y + 10.0, 500.0, 4.0), torii_hi, true)
		# Lower Nuki tie beam + gilded center plaque
		draw_rect(Rect2(cx - 234.0, top_y + 42.0, 468.0, 10.0), torii_red, true)
		draw_rect(Rect2(cx - 20.0, top_y + 22.0, 40.0, 32.0), torii_cap, true)
		draw_rect(Rect2(cx - 16.0, top_y + 26.0, 32.0, 24.0), gold, false, 2.0)

		# Twin warm festival lanterns hanging from the Torii Nuki beam
		var sway := sin(_t * 1.8) * 3.0 if motion_enabled else 0.0
		for lx in [cx - 224.0, cx + 224.0]:
			draw_line(Vector2(lx, top_y + 52.0), Vector2(lx + sway, top_y + 72.0), gold, 1.5)
			var lpos := Vector2(lx + sway, top_y + 88.0)
			draw_circle(lpos, 24.0, Color(1.0, 0.78, 0.42, 0.16))
			draw_circle(lpos, 13.0, Color("d94e34", 0.94))
			draw_circle(lpos, 7.0, Color("ffe8a6", 0.92))
			draw_rect(Rect2(lpos.x - 8.0, lpos.y - 15.0, 16.0, 4.0), torii_cap, true)
			draw_rect(Rect2(lpos.x - 7.0, lpos.y + 12.0, 14.0, 4.0), torii_cap, true)
			draw_line(Vector2(lpos.x, lpos.y + 16.0), Vector2(lpos.x + sway * 0.4, lpos.y + 28.0), gold, 2.0)

		# Twin crimson silk cords arching gracefully over the top of the vow plaque
		var pulse := 0.88 + 0.12 * sin(_t * 3.0) if motion_enabled else 1.0
		draw_arc(Vector2(cx - 22.0, top_y + 62.0), 16.0, 0.0, TAU, 24, Color("e84a3c", pulse), 3.0, true)
		draw_arc(Vector2(cx + 22.0, top_y + 62.0), 16.0, 0.0, TAU, 24, Color("e84a3c", pulse), 3.0, true)
		draw_circle(Vector2(cx, top_y + 62.0), 6.0, gold)

		# Drifting sakura petals & celebratory gold foil flakes
		for p in petals:
			var px := (float(p["x"]) + sin(_t * 1.4 + float(p["phase"])) * float(p["drift"])) * size.x
			var py := float(p["y"]) * size.y
			var col := Color("f7dc8e", 0.80) if bool(p["gold"]) else Color("f7b5c4", 0.78)
			draw_rect(Rect2(floorf(px), floorf(py), 4.0, 3.0), col, true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 55

	_backdrop = _ToriiBackdrop.new()
	_backdrop.name = "ToriiBackdrop"
	_backdrop.petals = _petals
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			dismiss()
			_backdrop.accept_event())
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.name = "WeddingVowPlaque"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -268.0
	_card.offset_right = 268.0
	_card.offset_top = -132.0
	_card.offset_bottom = 148.0
	_card.add_theme_stylebox_override("panel", UI.padded_ornament("4a1c1af6", "e0b562", 18.0, 14.0, "panel", false, "wood_drawer"))
	add_child(_card)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	_card.add_child(col)

	var badge := Label.new()
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.set_copy(badge, CopyFormat.meta(
		GameText.npc_interactions("camp_wedding.badge.left"),
		GameText.npc_interactions("camp_wedding.badge.right")))
	Typography.apply(badge, &"caption")
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color("f7dc8e"))
	col.add_child(badge)

	var center_row := HBoxContainer.new()
	center_row.alignment = BoxContainer.ALIGNMENT_CENTER
	center_row.add_theme_constant_override("separation", 14)
	col.add_child(center_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.name = "WeddingSpousePortraitBox"
	portrait_frame.custom_minimum_size = Vector2(96, 108)
	portrait_frame.add_theme_stylebox_override("panel", UI.padded_ornament("f7f0de", "e0b562", 5.0, 5.0, "panel", false, "washi_inlay"))
	center_row.add_child(portrait_frame)

	_portrait = NpcPortrait.new()
	_portrait.name = "WeddingSpousePortrait"
	_portrait.custom_minimum_size = Vector2(84, 96)
	_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait.set_motion_enabled(motion_enabled)
	portrait_frame.add_child(_portrait)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 8)
	center_row.add_child(text_col)

	var head_row := HBoxContainer.new()
	head_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	head_row.add_theme_constant_override("separation", 8)
	text_col.add_child(head_row)

	_knot_ornament = Control.new()
	_knot_ornament.name = "MizuhikiKnotCrest"
	_knot_ornament.custom_minimum_size = Vector2(36.0, 32.0)
	_knot_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knot_ornament.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_knot_ornament.draw.connect(_draw_mizuhiki_knot)
	head_row.add_child(_knot_ornament)

	_heading_lbl = Label.new()
	_heading_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Typography.apply(_heading_lbl, &"heading")
	_heading_lbl.add_theme_font_size_override("font_size", 19)
	_heading_lbl.add_theme_color_override("font_color", Color("fff6e0"))
	head_row.add_child(_heading_lbl)

	var inlay := PanelContainer.new()
	inlay.add_theme_stylebox_override("panel", UI.padded_ornament("f7f0de", "d9ad52", 12.0, 9.0, "panel", false, "washi_inlay"))
	text_col.add_child(inlay)

	_vow_lbl = Label.new()
	_vow_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(_vow_lbl, &"body")
	_vow_lbl.add_theme_font_size_override("font_size", 13)
	_vow_lbl.add_theme_color_override("font_color", UI.INK)
	inlay.add_child(_vow_lbl)

	_bonus_lbl = Label.new()
	_bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bonus_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(_bonus_lbl, &"caption")
	_bonus_lbl.add_theme_font_size_override("font_size", 11)
	_bonus_lbl.add_theme_color_override("font_color", Color("fae294"))
	col.add_child(_bonus_lbl)

	var ok_btn := Button.new()
	ok_btn.name = "WeddingConfirmBtn"
	ok_btn.custom_minimum_size = Vector2(132, 32)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ok_btn.set_meta("ui_custom_audio", true)
	UI.set_copy(ok_btn, GameText.npc_interactions("camp_wedding.confirm"))
	Typography.apply(ok_btn, &"heading")
	ok_btn.add_theme_font_size_override("font_size", 13)
	ok_btn.add_theme_color_override("font_color", Color("fff5de"))
	ok_btn.add_theme_stylebox_override("normal", UI.padded_ornament("8c2d24", "e0b562", 14.0, 6.0, "panel", false, "wood_plaque"))
	ok_btn.add_theme_stylebox_override("hover", UI.padded_ornament("ad3b30", "f7dc8e", 14.0, 6.0, "panel", false, "wood_plaque"))
	ok_btn.pressed.connect(dismiss)
	col.add_child(ok_btn)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_petals.clear()
	elif is_active and _petals.is_empty():
		_seed_petals()
	if _backdrop != null:
		_backdrop.set_active_motion(enabled and is_active)
	if _portrait != null:
		_portrait.set_motion_enabled(enabled)


func begin_wedding(npc_id: String, bonus_summary := "") -> void:
	var npc := CampNpcs.npc_of(npc_id)
	UI.set_copy(_heading_lbl, GameText.npc_interactions("camp_wedding.heading") % String(npc.get("name", npc_id)))
	UI.set_copy(_vow_lbl, CampNpcs.Romance.wedding_vow_for(npc_id))
	UI.set_copy(_bonus_lbl, bonus_summary if not bonus_summary.is_empty() else GameText.npc_interactions("camp_wedding.default_bonus"))
	if _portrait != null:
		_portrait.configure(npc_id, false, 2.3)
		_portrait.set_motion_enabled(motion_enabled)
		_portrait.trigger_reaction(true)
	is_active = true
	visible = true
	if motion_enabled:
		_seed_petals()
	else:
		_petals.clear()
	if _backdrop != null:
		_backdrop.set_active_motion(motion_enabled)
	sound_requested.emit("ritual_bells")


func dismiss() -> void:
	if not is_active and not visible:
		return
	is_active = false
	visible = false
	_petals.clear()
	if _backdrop != null:
		_backdrop.set_active_motion(false)
	dismissed.emit()


func handle_escape() -> bool:
	if is_active:
		dismiss()
		return true
	return false


func _seed_petals() -> void:
	_petals.clear()
	for i in 18:
		_petals.append({
			"x": fmod(float(i * 73 + 19), 100.0) / 100.0,
			"y": fmod(float(i * 41 + 7), 100.0) / 100.0,
			"spd": 0.045 + float(i % 5) * 0.012,
			"drift": 0.018 + float(i % 4) * 0.006,
			"gold": (i % 3 == 0),
			"phase": float(i) * 0.7,
		})


func _draw_mizuhiki_knot() -> void:
	var c := _knot_ornament
	var mid := c.size * 0.5
	c.draw_circle(mid, 14.0, Color(0.96, 0.80, 0.40, 0.16))
	c.draw_arc(mid + Vector2(-5.0, -2.0), 7.0, 0.0, TAU, 16, Color("d44032"), 2.0)
	c.draw_arc(mid + Vector2(5.0, -2.0), 7.0, 0.0, TAU, 16, Color("e6b85c"), 2.0)
	c.draw_rect(Rect2(mid.x - 3.0, mid.y + 2.0, 6.0, 4.0), Color("c43628"))
	c.draw_rect(Rect2(mid.x - 2.0, mid.y + 3.0, 4.0, 1.5), Color("f7dc8e"))
	c.draw_rect(Rect2(mid.x - 4.0, mid.y + 6.0, 2.0, 8.0), Color("d44032"))
	c.draw_rect(Rect2(mid.x + 2.0, mid.y + 6.0, 2.0, 8.0), Color("e6b85c"))
