extends Control
## 相约小叙 & 羁绊小传 · 双折和纸案帖 2.0（CampNpcDateTray）
## 左侧立绘龛窗：实时 2.5× NEAREST 像素立绘（悬停选项时随心意轻颤/泛心），右侧和纸折帖与三枚木札回应。
## 同时承载「相约小叙」（date）与「12 位核心邻里三幕羁绊小传」（story），全 9 处营地场所共用。

signal choice_selected(npc_id: String, choice_idx: int)
signal story_choice_selected(npc_id: String, choice_idx: int)
signal sound_requested(kind: String)
signal closed

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")

const TALLY_NUMS := ["壹", "贰", "叁"]

var is_open := false
var current_npc_id := ""
var mode := "date"
var motion_enabled := true

var _scrim: ColorRect
var _card: PanelContainer
var _portrait: Control
var _seal_lbl: Label
var _npc_name_lbl: Label
var _npc_title_lbl: Label
var _title_lbl: Label
var _subtitle_lbl: Label
var _prompt_lbl: Label
var _choices_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	z_index = 48

	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.05, 0.03, 0.02, 0.50)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			close_tray()
			_scrim.accept_event())
	add_child(_scrim)

	_card = PanelContainer.new()
	_card.name = "DateFolioCard"
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.offset_left = -286.0
	_card.offset_right = 286.0
	_card.offset_top = -152.0
	_card.offset_bottom = 152.0
	_card.add_theme_stylebox_override("panel", UI.padded_ornament("322016fa", "cfa06c", 16.0, 14.0, "panel", false, "wood_drawer"))
	add_child(_card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	_card.add_child(hbox)

	# ── 左侧：暗胡桃木立绘龛窗（2.5x 实时像素立绘 + 朱砂小印 + 名号）───────────────
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(142, 0)
	left_panel.add_theme_stylebox_override("panel", UI.padded_ornament("241710f4", "9e724e", 10.0, 10.0, "panel", false, "wood_plaque"))
	hbox.add_child(left_panel)

	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 6)
	left_panel.add_child(left_col)

	_seal_lbl = Label.new()
	_seal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(_seal_lbl, &"caption")
	_seal_lbl.add_theme_font_size_override("font_size", 11)
	_seal_lbl.add_theme_color_override("font_color", Color("f7dc8e"))
	left_col.add_child(_seal_lbl)

	var stage_box := PanelContainer.new()
	stage_box.custom_minimum_size = Vector2(114, 126)
	stage_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage_box.add_theme_stylebox_override("panel", UI.padded_ornament("f5eedcf4", "c4a87c", 6.0, 6.0, "panel", false, "washi_inlay"))
	left_col.add_child(stage_box)

	_portrait = NpcPortrait.new()
	_portrait.custom_minimum_size = Vector2(100, 112)
	_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_box.add_child(_portrait)

	_npc_name_lbl = Label.new()
	_npc_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(_npc_name_lbl, &"heading")
	_npc_name_lbl.add_theme_font_size_override("font_size", 15)
	_npc_name_lbl.add_theme_color_override("font_color", Color("fff4dc"))
	left_col.add_child(_npc_name_lbl)

	_npc_title_lbl = Label.new()
	_npc_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(_npc_title_lbl, &"caption")
	_npc_title_lbl.add_theme_font_size_override("font_size", 11)
	_npc_title_lbl.add_theme_color_override("font_color", Color("d8c3a2"))
	left_col.add_child(_npc_title_lbl)

	# ── 右侧：手漉和纸折帖 + 三枚无框木札回应 ─────────────────────────────────────
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	hbox.add_child(right_col)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	right_col.add_child(head_row)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Typography.apply(_title_lbl, &"heading")
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", Color("fae294"))
	head_row.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.name = "DateCloseBtn"
	close_btn.flat = true
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.set_copy(close_btn, "暂别")
	Typography.apply(close_btn, &"caption")
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.add_theme_color_override("font_color", Color("d4bda0"))
	close_btn.add_theme_color_override("font_hover_color", Color("fff4dc"))
	close_btn.pressed.connect(close_tray)
	head_row.add_child(close_btn)

	_subtitle_lbl = Label.new()
	Typography.apply(_subtitle_lbl, &"caption")
	_subtitle_lbl.add_theme_font_size_override("font_size", 11)
	_subtitle_lbl.add_theme_color_override("font_color", Color("d6bc98"))
	right_col.add_child(_subtitle_lbl)

	var inlay := PanelContainer.new()
	inlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inlay.add_theme_stylebox_override("panel", UI.padded_ornament("f7f0de", "c4a87c", 12.0, 10.0, "panel", false, "washi_inlay"))
	right_col.add_child(inlay)

	_prompt_lbl = Label.new()
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Typography.apply(_prompt_lbl, &"body")
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_prompt_lbl.add_theme_color_override("font_color", UI.INK)
	inlay.add_child(_prompt_lbl)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	right_col.add_child(_choices_box)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if _portrait != null:
		_portrait.set_motion_enabled(enabled)


func open_for(npc_id: String) -> void:
	if npc_id.is_empty() or not CampNpcs.Romance.is_romanceable(npc_id):
		return
	mode = "date"
	current_npc_id = npc_id
	var npc := CampNpcs.npc_of(npc_id)
	var sc := CampNpcs.Romance.date_scenario_for(npc_id)
	var default_title := GameText.npc_interactions("camp_npc_date_tray.default_title")
	_populate_folio(
		npc,
		default_title,
		CopyFormat.meta(String(npc.get("name", npc_id)), String(sc.get("title", default_title))),
		"静坐片刻，选一句最贴近心意的话回应",
		String(sc.get("prompt", "")),
		sc.get("choices", [])
	)


func open_story_for(npc_id: String, act: Dictionary) -> void:
	if npc_id.is_empty() or act.is_empty():
		return
	mode = "story"
	current_npc_id = npc_id
	var npc := CampNpcs.npc_of(npc_id)
	var stage_n := int(act.get("stage", 0)) + 1
	var total_n := maxi(1, int(act.get("total_stages", 3)))
	var arc_title := String(act.get("arc_title", "羁绊小传"))
	var act_title := String(act.get("title", "往事章节"))
	_populate_folio(
		npc,
		"羁绊小传 第%d/%d幕" % [stage_n, total_n],
		CopyFormat.meta(arc_title, act_title),
		"倾听%s的往事，你的回应将记入营地志" % String(npc.get("name", "")),
		String(act.get("prompt", "")),
		act.get("choices", [])
	)


func _populate_folio(npc: Dictionary, seal_text: String, title_text: String, subtitle_text: String, prompt_text: String, choices: Array) -> void:
	UI.set_copy(_seal_lbl, seal_text)
	UI.set_copy(_npc_name_lbl, String(npc.get("name", current_npc_id)))
	UI.set_copy(_npc_title_lbl, String(npc.get("title", "")))
	UI.set_copy(_title_lbl, title_text)
	UI.set_copy(_subtitle_lbl, subtitle_text)
	UI.set_copy(_prompt_lbl, prompt_text)
	if _portrait != null:
		_portrait.configure(current_npc_id, false, 2.5)
		_portrait.set_motion_enabled(motion_enabled)
		_portrait.trigger_reaction(mode == "date")

	for c in _choices_box.get_children():
		c.queue_free()

	for i in choices.size():
		var btn := Button.new()
		btn.name = "DateChoice_%d" % i
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.set_meta("ui_custom_audio", true)
		var glyph := String(TALLY_NUMS[i]) if i < TALLY_NUMS.size() else str(i + 1)
		UI.set_copy(btn, CopyFormat.meta(glyph, String(choices[i])))
		Typography.apply(btn, &"body")
		btn.add_theme_font_size_override("font_size", 12)
		btn.add_theme_color_override("font_color", Color("fbf1dc"))
		btn.add_theme_color_override("font_hover_color", Color("fff8e8"))
		var accent_b := "c97864" if mode == "date" else "cfa45a"
		btn.add_theme_stylebox_override("normal", UI.padded_ornament("472e22", "8f624c", 12.0, 6.0, "panel", false, "wood_plaque"))
		btn.add_theme_stylebox_override("hover", UI.padded_ornament("693f2e", accent_b, 12.0, 6.0, "panel", false, "wood_plaque"))
		btn.add_theme_stylebox_override("pressed", UI.padded_ornament("362118", accent_b, 12.0, 6.0, "panel", false, "wood_plaque"))
		var pick := i
		btn.mouse_entered.connect(func():
			if _portrait != null and motion_enabled:
				_portrait.trigger_reaction(mode == "date"))
		btn.pressed.connect(func():
			var nid := current_npc_id
			var cur_mode := mode
			sound_requested.emit("paper")
			close_tray()
			if cur_mode == "story":
				story_choice_selected.emit(nid, pick)
			else:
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
