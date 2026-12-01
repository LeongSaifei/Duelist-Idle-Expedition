extends Control
## 相约小叙 · 暗胡桃木三选一约会折帖（CampNpcDateTray）
## 用于可结缘成年邻里（Lv.3+）每日一次的情境互动，根据回应提升心动值（+22 / +12 / +3）与情谊。

signal choice_selected(npc_id: String, choice_idx: int)
signal sound_requested(kind: String)
signal closed

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")

var is_open := false
var current_npc_id := ""
var motion_enabled := true

var _scrim: ColorRect
var _card: PanelContainer
var _portrait: Control
var _title_lbl: Label
var _prompt_lbl: Label
var _choices_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 48

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.06, 0.04, 0.03, 0.44)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			close_tray()
			_scrim.accept_event())
	add_child(_scrim)

	_card = PanelContainer.new()
	_card.name = "DateFolioCard"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -272.0
	_card.offset_right = 272.0
	_card.offset_top = -152.0
	_card.offset_bottom = 152.0
	_card.add_theme_stylebox_override("panel", UI.padded_ornament("362318f8", "c4846c", 18.0, 14.0, "panel", false, "wood_drawer"))
	add_child(_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_card.add_child(col)

	_title_lbl = Label.new()
	Typography.apply(_title_lbl, &"heading")
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color("fae294"))
	col.add_child(_title_lbl)

	# 3x NEAREST neighbor portrait alcove paired beside the warm washi story prompt
	var stage_row := HBoxContainer.new()
	stage_row.add_theme_constant_override("separation", 12)
	col.add_child(stage_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.name = "DatePortraitAlcove"
	portrait_frame.custom_minimum_size = Vector2(96.0, 118.0)
	portrait_frame.add_theme_stylebox_override("panel", UI.padded_ornament("281a12f2", "c99862", 4.0, 4.0, "panel", false, "wood_plaque"))
	stage_row.add_child(portrait_frame)

	_portrait = NpcPortrait.new()
	_portrait.name = "DateNpcPortrait"
	_portrait.custom_minimum_size = Vector2(88.0, 110.0)
	_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait.set_motion_enabled(motion_enabled)
	portrait_frame.add_child(_portrait)

	var inlay := PanelContainer.new()
	inlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inlay.add_theme_stylebox_override("panel", UI.padded_ornament("f5eedc", "c4a87c", 14.0, 10.0, "panel", false, "washi_inlay"))
	stage_row.add_child(inlay)

	_prompt_lbl = Label.new()
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Typography.apply(_prompt_lbl, &"body")
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_prompt_lbl.add_theme_color_override("font_color", UI.INK)
	inlay.add_child(_prompt_lbl)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	col.add_child(_choices_box)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if _portrait != null:
		_portrait.set_motion_enabled(enabled)


func open_for(npc_id: String) -> void:
	if npc_id.is_empty() or not CampNpcs.Romance.is_romanceable(npc_id):
		return
	current_npc_id = npc_id
	var npc := CampNpcs.npc_of(npc_id)
	var sc := CampNpcs.Romance.date_scenario_for(npc_id)
	if _portrait != null:
		_portrait.configure(npc_id, false, 3.0)
		_portrait.trigger_reaction(true)
	UI.set_copy(_title_lbl, CopyFormat.meta(String(npc.get("name", npc_id)), String(sc.get("title", GameText.npc_interactions("camp_npc_date_tray.default_title")))))
	UI.set_copy(_prompt_lbl, String(sc.get("prompt", "")))

	for c in _choices_box.get_children():
		c.queue_free()

	var choices: Array = sc.get("choices", [])
	for i in choices.size():
		var btn := Button.new()
		btn.name = "DateChoice_%d" % i
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 34)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.set_meta("ui_custom_audio", true)
		UI.set_copy(btn, "%d. %s" % [i + 1, String(choices[i])])
		Typography.apply(btn, &"body")
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Color("fbf1dc"))
		btn.add_theme_stylebox_override("normal", UI.padded_ornament("4f3326", "9e6b58", 12.0, 6.0, "panel", false, "wood_plaque"))
		btn.add_theme_stylebox_override("hover", UI.padded_ornament("6b4232", "e09480", 12.0, 6.0, "panel", false, "wood_plaque"))
		btn.add_theme_stylebox_override("pressed", UI.padded_ornament("3b251c", "c97864", 12.0, 6.0, "panel", false, "wood_plaque"))
		var pick := i
		btn.pressed.connect(func():
			var nid := current_npc_id
			sound_requested.emit("paper")
			close_tray()
			choice_selected.emit(nid, pick))
		_choices_box.add_child(btn)

	is_open = true
	visible = true


func close_tray() -> void:
	if not is_open and not visible:
		return
	is_open = false
	visible = false
	closed.emit()


func handle_escape() -> bool:
	if is_open:
		close_tray()
		return true
	return false
