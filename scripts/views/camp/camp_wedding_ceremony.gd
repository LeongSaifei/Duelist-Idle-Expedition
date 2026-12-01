extends Control
## 营地和风祝言成婚演出（CampWeddingCeremony）
## 献上「同心红线结」结为伴侣时触发：展示朱红金笺祝言帖、伴侣誓言与双人羁绊加成。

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
var _elapsed := 0.0
var _petals: Array[Dictionary] = []

var _scrim: ColorRect
var _fx_layer: Control
var _card: PanelContainer
var _portrait: Control
var _knot_ornament: Control
var _heading_lbl: Label
var _vow_lbl: Label
var _bonus_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 55

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.11, 0.03, 0.03, 0.62)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			dismiss()
			_scrim.accept_event())
	add_child(_scrim)

	_fx_layer = Control.new()
	_fx_layer.name = "WeddingPetalLayer"
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx_layer.draw.connect(_draw_petals)
	add_child(_fx_layer)

	_card = PanelContainer.new()
	_card.name = "WeddingVowPlaque"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -268.0
	_card.offset_right = 268.0
	_card.offset_top = -184.0
	_card.offset_bottom = 184.0
	_card.add_theme_stylebox_override("panel", UI.padded_ornament("4a1c1af8", "e0b562", 20.0, 16.0, "panel", false, "wood_drawer"))
	add_child(_card)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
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

	# Ceremonial 3x NEAREST spouse portrait paired with a hand-drawn vermilion-gold Mizuhiki knot crest
	var crest_row := HBoxContainer.new()
	crest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	crest_row.add_theme_constant_override("separation", 14)
	col.add_child(crest_row)

	var portrait_box := PanelContainer.new()
	portrait_box.name = "WeddingSpousePortraitBox"
	portrait_box.custom_minimum_size = Vector2(96.0, 114.0)
	portrait_box.add_theme_stylebox_override("panel", UI.padded_ornament("361412f4", "e0b562", 4.0, 4.0, "panel", false, "wood_plaque"))
	crest_row.add_child(portrait_box)

	_portrait = NpcPortrait.new()
	_portrait.name = "WeddingSpousePortrait"
	_portrait.custom_minimum_size = Vector2(88.0, 106.0)
	_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait.set_motion_enabled(motion_enabled)
	portrait_box.add_child(_portrait)

	_knot_ornament = Control.new()
	_knot_ornament.name = "MizuhikiKnotCrest"
	_knot_ornament.custom_minimum_size = Vector2(68.0, 68.0)
	_knot_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knot_ornament.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_knot_ornament.draw.connect(_draw_mizuhiki_knot)
	crest_row.add_child(_knot_ornament)

	_heading_lbl = Label.new()
	_heading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(_heading_lbl, &"heading")
	_heading_lbl.add_theme_font_size_override("font_size", 20)
	_heading_lbl.add_theme_color_override("font_color", Color("fff6e0"))
	col.add_child(_heading_lbl)

	var inlay := PanelContainer.new()
	inlay.add_theme_stylebox_override("panel", UI.padded_ornament("f7f0de", "d9ad52", 14.0, 10.0, "panel", false, "washi_inlay"))
	col.add_child(inlay)

	_vow_lbl = Label.new()
	_vow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	ok_btn.custom_minimum_size = Vector2(124, 32)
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

	MotionGuard.bind(self, _sync_process, false)
	_sync_process()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if _portrait != null:
		_portrait.set_motion_enabled(enabled)
	if not enabled:
		_petals.clear()
	_sync_process()
	if is_instance_valid(_fx_layer):
		_fx_layer.queue_redraw()


func begin_wedding(npc_id: String, bonus_summary := "") -> void:
	var npc := CampNpcs.npc_of(npc_id)
	if _portrait != null:
		_portrait.configure(npc_id, false, 3.0)
		_portrait.trigger_reaction(true)
	UI.set_copy(_heading_lbl, GameText.npc_interactions("camp_wedding.heading") % String(npc.get("name", npc_id)))
	UI.set_copy(_vow_lbl, CampNpcs.Romance.wedding_vow_for(npc_id))
	UI.set_copy(_bonus_lbl, bonus_summary if not bonus_summary.is_empty() else GameText.npc_interactions("camp_wedding.default_bonus"))
	is_active = true
	visible = true
	_elapsed = 0.0
	_seed_petals()
	_sync_process()
	if is_instance_valid(_fx_layer):
		_fx_layer.queue_redraw()
	sound_requested.emit("ritual_bells")


func dismiss() -> void:
	if not is_active and not visible:
		return
	is_active = false
	visible = false
	_petals.clear()
	_sync_process()
	dismissed.emit()


func handle_escape() -> bool:
	if is_active:
		dismiss()
		return true
	return false


func _sync_process() -> void:
	MotionGuard.sync(self, is_active and motion_enabled and is_visible_in_tree())


func _seed_petals() -> void:
	_petals.clear()
	var w := maxf(size.x, 1120.0)
	var h := maxf(size.y, 700.0)
	for i in 22:
		var is_gold := (i % 4 == 0)
		_petals.append({
			"x": fposmod(float(i) * 53.0 + 36.0, w),
			"y": fposmod(float(i) * 37.0, h),
			"vy": 24.0 + float(i % 5) * 7.0,
			"vx": -10.0 + float(i % 3) * 8.0,
			"phase": float(i) * 0.71,
			"size": 4.0 if is_gold else 6.0,
			"col": Color("f7dc8e") if is_gold else (Color("f8c2d0") if i % 2 == 0 else Color("ee9ab0")),
		})


func _process(delta: float) -> void:
	_elapsed += delta
	var w := maxf(size.x, 1120.0)
	var h := maxf(size.y, 700.0)
	for p in _petals:
		p["x"] = fposmod(float(p.x) + (float(p.vx) + sin(_elapsed * 2.1 + float(p.phase)) * 18.0) * delta, w)
		p["y"] = fposmod(float(p.y) + float(p.vy) * delta, h)
	if is_instance_valid(_fx_layer):
		_fx_layer.queue_redraw()


func _draw_petals() -> void:
	if not is_active:
		return
	for p in _petals:
		var col: Color = p.col
		col.a = 0.80 if motion_enabled else 0.45
		var px := floorf(float(p.x) / 2.0) * 2.0
		var py := floorf(float(p.y) / 2.0) * 2.0
		var sz := float(p.size)
		_fx_layer.draw_rect(Rect2(px, py, sz, sz * 0.65), col)


func _draw_mizuhiki_knot() -> void:
	var c := _knot_ornament
	var mid := c.size * 0.5
	# Subtle golden ceremonial aura disc
	c.draw_circle(mid, 28.0, Color(0.96, 0.80, 0.40, 0.16))
	# Twin interlocking vermilion-gold Mizuhiki rings (Awaji-musubi motif)
	c.draw_arc(mid + Vector2(-9.0, -3.0), 13.0, 0.0, TAU, 20, Color("d44032"), 3.0)
	c.draw_arc(mid + Vector2(9.0, -3.0), 13.0, 0.0, TAU, 20, Color("e6b85c"), 3.0)
	c.draw_arc(mid + Vector2(-9.0, -3.0), 10.0, 0.0, TAU, 16, Color("f6d98c"), 1.5)
	c.draw_arc(mid + Vector2(9.0, -3.0), 10.0, 0.0, TAU, 16, Color("e86452"), 1.5)
	# Center binding knot & twin hanging red-gold tassels
	c.draw_rect(Rect2(mid.x - 5.0, mid.y + 4.0, 10.0, 6.0), Color("c43628"))
	c.draw_rect(Rect2(mid.x - 4.0, mid.y + 5.0, 8.0, 2.0), Color("f7dc8e"))
	c.draw_rect(Rect2(mid.x - 6.0, mid.y + 10.0, 3.0, 16.0), Color("d44032"))
	c.draw_rect(Rect2(mid.x + 3.0, mid.y + 10.0, 3.0, 16.0), Color("e6b85c"))
