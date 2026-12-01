extends Control
## 营地和风祝言成婚演出（CampWeddingCeremony）
## 献上「同心红线结」结为伴侣时触发：展示朱红金笺祝言帖、伴侣誓言与双人羁绊加成。

signal dismissed

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

var is_active := false

var _scrim: ColorRect
var _card: PanelContainer
var _heading_lbl: Label
var _vow_lbl: Label
var _bonus_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 55

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.10, 0.03, 0.03, 0.58)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			dismiss()
			_scrim.accept_event())
	add_child(_scrim)

	_card = PanelContainer.new()
	_card.name = "WeddingVowPlaque"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -246.0
	_card.offset_right = 246.0
	_card.offset_top = -126.0
	_card.offset_bottom = 126.0
	_card.add_theme_stylebox_override("panel", UI.padded_ornament("4a1c1af6", "e0b562", 18.0, 16.0, "panel", false, "wood_drawer"))
	add_child(_card)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	_card.add_child(col)

	var badge := Label.new()
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.set_copy(badge, CopyFormat.meta("营地祝言", "红线定情"))
	Typography.apply(badge, &"caption")
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color("f7dc8e"))
	col.add_child(badge)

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
	UI.set_copy(ok_btn, "铭记此约")
	Typography.apply(ok_btn, &"heading")
	ok_btn.add_theme_font_size_override("font_size", 13)
	ok_btn.add_theme_color_override("font_color", Color("fff5de"))
	ok_btn.add_theme_stylebox_override("normal", UI.padded_ornament("8c2d24", "e0b562", 14.0, 6.0, "panel", false, "wood_plaque"))
	ok_btn.add_theme_stylebox_override("hover", UI.padded_ornament("ad3b30", "f7dc8e", 14.0, 6.0, "panel", false, "wood_plaque"))
	ok_btn.pressed.connect(dismiss)
	col.add_child(ok_btn)


func begin_wedding(npc_id: String, bonus_summary := "") -> void:
	var npc := CampNpcs.npc_of(npc_id)
	UI.set_copy(_heading_lbl, "与 %s 结为营地伴侣" % String(npc.get("name", npc_id)))
	UI.set_copy(_vow_lbl, CampNpcs.Romance.wedding_vow_for(npc_id))
	UI.set_copy(_bonus_lbl, bonus_summary if not bonus_summary.is_empty() else "每日可在茶亭免费领取伴侣暖心手作")
	is_active = true
	visible = true


func dismiss() -> void:
	if not is_active and not visible:
		return
	is_active = false
	visible = false
	dismissed.emit()


func handle_escape() -> bool:
	if is_active:
		dismiss()
		return true
	return false
