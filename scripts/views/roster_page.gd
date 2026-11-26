extends "res://scripts/views/character_browser.gd"
## Interactive roster specialization. Shared components own presentation;
## GameView/GameController own recruitment, growth, equipment and party commands.

var compact_search_row: HBoxContainer
var upper_display: VBoxContainer
var info_rail: VBoxContainer
var level_badge := preload("res://scripts/views/level_badge.gd").new()
var sizing_info := false
var stat_rows: Array[HBoxContainer] = []
var stat_delta_labels := {}
var journal_cap_label: Label
var journal_tabs: TabBar
var growth_scroll: ScrollContainer
var equipment_scroll: ScrollContainer
var training_footer: VBoxContainer
var equipment_footer: VBoxContainer
var growth_readout: Label
var equipment_readout: Label
var weapon_forge: Control
var equip_tile_rows := {}
var training_cost: ResourceText
var equipment_cost: ResourceText
var material_source: Button
var camp_expand_link: Button
var camp_cap_bar: HBoxContainer
var camp_cap_note: Label
var _camp_at_maximum := false
var feedback_label: Label
var feedback_timer: Timer
var feedback_sound: AudioStreamPlayer
var feedback_tween: Tween
var compact_stack: VBoxContainer
var identity_header: HBoxContainer
var growth_stats: GridContainer
var equipment_stats: GridContainer
const OverlayScroll = preload("res://scripts/views/overlay_scroll_container.gd")
const WeaponForgeArt = preload("res://scripts/views/weapon_forge_art.gd")
const ResourceText=preload("res://scripts/views/resource_text.gd")
var balance: ResourceText
var growth_data: Dictionary={}
var gold_stock:=0
const UI=preload("res://scripts/views/ui_theme.gd")
const Data=preload("res://scripts/models/game_data.gd")
signal material_source_requested
signal camp_expand_requested
signal drawer_closed
signal tab_audio_requested(kind: String)
signal drawer_toggled(open: bool)
signal drawer_progress_changed(avail_width: float)

var hall_stage: Control
var hall_top_bar: HBoxContainer
var hall_spacer: Control
var drawer_slot: Control
var drawer_panel: PanelContainer
var drawer_column: VBoxContainer
var drawer_close_btn: Button
var tab_ledger_group: VBoxContainer
var ledger_sheet: PanelContainer
var ledger_stack: VBoxContainer
var action_ledge: PanelContainer
var drawer_open := false
var _drawer_t := 0.0
var _drawer_tween: Tween
var _has_results := true
var _hold_btn: Button = null
var _hold_wait := 0.0
var _hold_interval := 0.19
var _hold_elapsed := 0.0
var _hovered_action_tab := -1
var _suppress_tab_audio := false

func _ready() -> void:
	super._ready()
	_build_display()
	_style_journal()
	journal_view.resized.connect(_fit_dossier)
	journal_view.content.minimum_size_changed.connect(func(): call_deferred("_sync_adaptive_drawer_box"))
	_build_growth_tabs()
	character_presented.connect(_reset_dossier_scroll)
	filter = $Index/Content/Filters/Filter
	compact_search_row = HBoxContainer.new()
	compact_search_row.name = "SearchRow"
	compact_search_row.add_theme_constant_override("separation",6)
	index_view.get_node("Content").add_child(compact_search_row)
	index_view.get_node("Content").move_child(compact_search_row,2)
	search.reparent(compact_search_row)
	filter.reparent(compact_search_row)
	search.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	filter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.x = 160
	search.placeholder_text = "搜索名称 / 类别"
	index_view.get_node("Content/Filters").hide()
	var reset: Button = $EmptySelection/Message/Reset
	reset.text = "清除搜索"
	$EmptySelection/Message/Hint.text = "试试其他名称，或切换名录范围。"
	compact_stack = VBoxContainer.new()
	compact_stack.name = "CompactMembers"
	compact_stack.add_theme_constant_override("separation",6)
	add_child(compact_stack)
	compact_stack.hide()
	_build_feedback()
	_build_residence_drawer()
	set_process(false)


func _process(delta: float) -> void:
	if _hold_btn == null or not is_instance_valid(_hold_btn) or not _hold_btn.is_visible_in_tree() or _hold_btn.disabled or not _hold_btn.button_pressed or not drawer_open:
		_stop_hold_repeat()
		return
	_hold_elapsed += delta
	_hold_wait -= delta
	_hold_btn.queue_redraw()
	if _hold_wait <= 0.0:
		_hold_btn.pressed.emit()
		if _hold_btn == null or not is_instance_valid(_hold_btn) or _hold_btn.disabled:
			_stop_hold_repeat()
			return
		_hold_interval = maxf(0.10, _hold_interval * 0.86)
		_hold_wait = _hold_interval


func _bind_hold_repeat(btn: Button, tab_index: int) -> void:
	if btn == null:
		return
	btn.button_down.connect(func():
		if btn.disabled or not drawer_open:
			return
		_hold_btn = btn
		_hold_wait = 0.36
		_hold_interval = 0.19
		_hold_elapsed = 0.0
		set_process(true)
		btn.queue_redraw())
	btn.button_up.connect(_stop_hold_repeat)
	btn.mouse_entered.connect(func(): _set_action_hover_preview(tab_index, true))
	btn.mouse_exited.connect(func():
		_stop_hold_repeat()
		_set_action_hover_preview(tab_index, false))
	btn.focus_entered.connect(func(): _set_action_hover_preview(tab_index, true))
	btn.focus_exited.connect(func(): _set_action_hover_preview(tab_index, false))
	btn.draw.connect(func():
		if _hold_btn == btn and not btn.disabled and btn.size.x > 20.0:
			var frac := clampf(1.0 - (_hold_wait / maxf(0.10, _hold_interval if _hold_elapsed > 0.36 else 0.36)), 0.0, 1.0)
			var w := roundf((btn.size.x - 16.0) * frac)
			if w > 2.0:
				btn.draw_rect(Rect2(8.0, btn.size.y - 3.0, w, 2.0), Color("f7dc8d", 0.78)))


func _stop_hold_repeat() -> void:
	var prev := _hold_btn
	_hold_btn = null
	_hold_wait = 0.0
	_hold_elapsed = 0.0
	set_process(false)
	if prev != null and is_instance_valid(prev):
		prev.queue_redraw()


func _set_action_hover_preview(tab_index: int, active: bool) -> void:
	if active:
		var btn: Button = (training_footer.get_child(0).get_node_or_null("Action") if tab_index == 0 else equipment_footer.get_child(0).get_node_or_null("Action")) if (training_footer != null and equipment_footer != null) else null
		if btn == null or btn.disabled or not drawer_open:
			active = false
	_hovered_action_tab = tab_index if active else (-1 if _hovered_action_tab == tab_index else _hovered_action_tab)
	_apply_hover_preview_tints()


func _apply_hover_preview_tints() -> void:
	if feedback_tween != null and feedback_tween.is_running():
		return
	var stat_keys := ["hp", "atk", "def", "interval"]
	for i in range(mini(stat_rows.size(), 4)):
		var slot := stat_rows[i].get_parent() as Control
		if slot == null:
			continue
		var sk: String = stat_keys[i]
		var dl: Label = stat_delta_labels.get(sk)
		var lit := _hovered_action_tab == 0 and dl != null and dl.visible
		slot.self_modulate = Color("fff3d4") if lit else Color.WHITE
	for sk in equip_tile_rows:
		var bundle: Dictionary = equip_tile_rows[sk]
		var tile: Control = bundle.tile
		var dl: Label = bundle.delta
		var lit := _hovered_action_tab == 1 and dl != null and dl.visible
		tile.self_modulate = Color("eef7df") if lit else Color.WHITE


func mount_header_lore_button(btn: Button) -> void:
	if btn == null or identity_header == null:
		return
	if btn.get_parent() != null:
		btn.reparent(identity_header, false)
	else:
		identity_header.add_child(btn)
	if drawer_close_btn != null and drawer_close_btn.get_parent() == identity_header:
		identity_header.move_child(btn, drawer_close_btn.get_index())
	btn.text = ""
	btn.theme_type_variation = "CaptionLabel"
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(26, 26)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE
	btn.icon = UI.icon("book")
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.expand_icon = true
	btn.add_theme_constant_override("icon_max_width", 14)
	btn.add_theme_stylebox_override("normal", UI.padded_ornament("473222d0", "7a583d", 4.0, 2.0, "plaque", false))
	btn.add_theme_stylebox_override("hover", UI.padded_ornament("62452ff5", "a67c52", 4.0, 2.0, "plaque", false))
	btn.add_theme_stylebox_override("pressed", UI.padded_ornament("2f2015fa", "5e4530", 4.0, 2.0, "panel", true, "disabled"))
	btn.add_theme_stylebox_override("focus", UI.padded_ornament("62452ff5", "a67c52", 4.0, 2.0, "plaque", false))
	btn.add_theme_color_override("icon_normal_color", Color("e8d4b0"))
	btn.add_theme_color_override("icon_hover_color", Color("fae098"))
	btn.add_theme_color_override("icon_pressed_color", Color("f4d482"))


func _build_residence_drawer() -> void:
	# Left transparent spacer lets clicks, hovers & scroll reach ResidenceHallStage directly!
	hall_spacer = Control.new()
	hall_spacer.name = "HallViewportSpacer"
	hall_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hall_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hall_spacer)
	move_child(hall_spacer, 0)

	# Wrap Details (portrait_view + journal_view) into a borderless warm washi slide-out right drawer!
	details.size_flags_horizontal = Control.SIZE_SHRINK_END
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.mouse_filter = Control.MOUSE_FILTER_STOP

	drawer_slot = Control.new()
	drawer_slot.name = "DrawerSlideSlot"
	drawer_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(drawer_slot)

	drawer_panel = PanelContainer.new()
	drawer_panel.name = "ResidenceDrawer"
	drawer_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	drawer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drawer_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawer_panel.add_theme_stylebox_override("panel", _wood_drawer_style())
	drawer_slot.add_child(drawer_panel)

	drawer_column = VBoxContainer.new()
	drawer_column.name = "DrawerColumn"
	drawer_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	drawer_column.add_theme_constant_override("separation", 6)
	drawer_panel.add_child(drawer_column)

	portrait_view.reparent(drawer_column, false)
	journal_view.reparent(drawer_column, false)
	portrait_view.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	portrait_view.add_theme_stylebox_override("panel", _wood_flush_style(4.0, 2.0, 2.0))
	journal_view.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	journal_view.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	# Collapse redundant mid-screen stage box inside the right drawer (hero is already standing live in the hall!)
	portrait_view.stage.visible = false
	upper_display.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	drawer_close_btn = Button.new()
	drawer_close_btn.name = "CloseDrawer"
	drawer_close_btn.theme_type_variation = "CaptionLabel"
	drawer_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawer_close_btn.custom_minimum_size = Vector2(26, 26)
	drawer_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drawer_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	drawer_close_btn.focus_mode = Control.FOCUS_NONE
	drawer_close_btn.text = "×"
	drawer_close_btn.tooltip_text = "收起卷宗（Esc）"
	drawer_close_btn.add_theme_font_size_override("font_size", 15)
	drawer_close_btn.add_theme_stylebox_override("normal", UI.padded_ornament("473222d0", "7a583d", 4.0, 2.0, "plaque", false))
	drawer_close_btn.add_theme_stylebox_override("hover", UI.padded_ornament("62452ff5", "a67c52", 4.0, 2.0, "plaque", false))
	drawer_close_btn.add_theme_stylebox_override("pressed", UI.padded_ornament("2f2015fa", "5e4530", 4.0, 2.0, "panel", true, "disabled"))
	drawer_close_btn.add_theme_stylebox_override("focus", UI.padded_ornament("62452ff5", "a67c52", 4.0, 2.0, "plaque", false))
	drawer_close_btn.add_theme_color_override("font_color", Color("e8d4b0"))
	drawer_close_btn.add_theme_color_override("font_hover_color", Color("fae098"))
	drawer_close_btn.add_theme_color_override("font_pressed_color", Color("f4d482"))
	drawer_close_btn.pressed.connect(func():
		set_drawer_open(false, true)
		drawer_closed.emit())
	identity_header.add_child(drawer_close_btn)

	# Panoramic default: start with drawer closed so full Residence Hall interior shines immediately!
	drawer_open = false
	_drawer_t = 0.0
	details.visible = false


func bind_hall_stage(stage_node: Control, top_bar_node: HBoxContainer) -> void:
	hall_stage = stage_node
	hall_top_bar = top_bar_node
	_sync_drawer_layout(false)


func is_drawer_open() -> bool:
	return drawer_open


func set_drawer_open(open: bool, animate := true) -> void:
	var target := open and _has_results
	if not target:
		_stop_hold_repeat()
	var target_t := 1.0 if target else 0.0
	if drawer_open == target and details.visible == target and is_equal_approx(_drawer_t, target_t) and (_drawer_tween == null or not _drawer_tween.is_running()):
		_sync_drawer_layout(false)
		return
	drawer_open = target
	drawer_toggled.emit(drawer_open)
	if _drawer_tween != null:
		_drawer_tween.kill()
		_drawer_tween = null
	var dw := _drawer_target_width()
	if drawer_panel != null:
		drawer_panel.custom_minimum_size.x = dw
		details.custom_minimum_size.x = dw
	if drawer_slot != null:
		drawer_slot.custom_minimum_size.x = dw
	if animate and motion_enabled and is_inside_tree():
		details.visible = _has_results
		if hall_stage != null and hall_stage.has_method("begin_drawer_transition"):
			hall_stage.begin_drawer_transition(drawer_open, dw)
		_drawer_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var dur := 0.24 if drawer_open else 0.21
		_drawer_tween.tween_method(_set_drawer_progress, _drawer_t, target_t, dur)
		_drawer_tween.finished.connect(func():
			_drawer_tween = null
			_set_drawer_progress(1.0 if drawer_open else 0.0)
			details.visible = drawer_open and _has_results)
	else:
		_set_drawer_progress(target_t)
		details.visible = drawer_open and _has_results


func _set_drawer_progress(t: float) -> void:
	_drawer_t = clampf(t, 0.0, 1.0)
	var dw := _drawer_target_width()
	_sync_adaptive_drawer_box()
	if drawer_panel != null:
		var slide_x := roundf((1.0 - _drawer_t) * 36.0)
		drawer_panel.position.x = slide_x
		drawer_panel.modulate.a = clampf(_drawer_t * 1.15, 0.0, 1.0)
	if hall_top_bar != null:
		hall_top_bar.offset_right = -lerpf(12.0, dw + 10.0, _drawer_t)
		drawer_progress_changed.emit(size.x - 12.0 + hall_top_bar.offset_right)
	if hall_stage != null and hall_stage.has_method("set_drawer_transition"):
		hall_stage.set_drawer_transition(_drawer_t, dw, drawer_open)


func _drawer_target_width() -> float:
	return 396.0


func _sync_adaptive_drawer_box() -> void:
	if drawer_panel == null or ledger_sheet == null or journal_tabs == null:
		return
	var dw := _drawer_target_width()
	var avail_h := size.y if size.y > 120.0 else 700.0
	var portrait_h := portrait_view.get_combined_minimum_size().y
	var tabs_h := journal_tabs.get_combined_minimum_size().y
	var ledge_h := action_ledge.get_combined_minimum_size().y if action_ledge != null else 72.0
	var chrome_h := portrait_h + tabs_h + ledge_h + 40.0
	var max_scroll_h := maxf(120.0, avail_h - chrome_h - 32.0)
	var active_scroll: ScrollContainer = journal_view.scroll if journal_tabs.current_tab == 0 else equipment_scroll
	var content_node := active_scroll.get_child(0) as Control if active_scroll.get_child_count() > 0 else null
	var needed_h := (maxf(content_node.get_combined_minimum_size().y, content_node.size.y) + 4.0) if content_node != null else 190.0
	var target_scroll_h := clampf(needed_h, 120.0, max_scroll_h)
	journal_view.scroll.custom_minimum_size.y = target_scroll_h if journal_tabs.current_tab == 0 else 0.0
	equipment_scroll.custom_minimum_size.y = target_scroll_h if journal_tabs.current_tab == 1 else 0.0
	var panel_h := clampf(portrait_h + tabs_h + target_scroll_h + ledge_h + 50.0, 240.0, avail_h - 32.0)
	var slot_h := drawer_slot.size.y if drawer_slot.size.y > 120.0 else avail_h
	drawer_panel.size = Vector2(dw, roundf(panel_h))
	drawer_panel.position.y = roundf(clampf((slot_h - panel_h) * 0.5, 16.0, maxf(16.0, slot_h - panel_h - 16.0)))


func _sync_drawer_layout(_animate := false) -> void:
	var dw := _drawer_target_width()
	if drawer_panel != null:
		drawer_panel.custom_minimum_size.x = dw
		details.custom_minimum_size.x = dw
	if drawer_slot != null:
		drawer_slot.custom_minimum_size.x = dw
	if _drawer_tween == null or not _drawer_tween.is_running():
		_set_drawer_progress(1.0 if drawer_open else 0.0)

func adapt_layout() -> void:
	super.adapt_layout()
	if is_node_ready():
		if compact_stack != null:
			compact_stack.hide()
		portrait_view.show()
		portrait_view.stage.visible = false
		_sync_drawer_layout(false)
		index_view.compact_list = false
		index_view.adapt(false)
		index_view._resize_cards()
		portrait_view.get_node("Content/ActionRow").hide()
		portrait_view.navigation.hide()
		portrait_view.animation_info.hide()
		portrait_view.subtitle.visible = true
		portrait_view.badge.visible = not bool(growth_data.get("owned", false)) and portrait_view.badge.text != "已招募"
		portrait_view.title.theme_type_variation = "SectionLabel"
		portrait_view.add_theme_stylebox_override("panel", _wood_flush_style(4.0, 2.0, 2.0))
		if drawer_panel != null:
			drawer_panel.add_theme_stylebox_override("panel", _wood_drawer_style())
		if drawer_column != null:
			drawer_column.add_theme_constant_override("separation", 6)
		if ledger_sheet != null:
			ledger_sheet.add_theme_stylebox_override("panel", _washi_inlay_style())
		if action_ledge != null:
			action_ledge.add_theme_stylebox_override("panel", _wood_flush_style(4.0, 4.0, 2.0))
		for footer in [training_footer, equipment_footer]:
			if footer != null and footer.get_child_count() > 0:
				var btn: Button = footer.get_child(0).get_node_or_null("Action")
				if btn != null:
					btn.custom_minimum_size = Vector2(0, 38)
					btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					btn.icon = null
		info_rail.custom_minimum_size.x = 0
		_sync_identity()
		for row in stat_rows:row.get_node("Caption").show()
		journal_view.content.get_node("Seal").visible = false
		_fit_dossier()
		portrait_view.preview.max_display_size = Vector2(300, 300)
		portrait_view.preview.arrange()
		journal_view.get_node("Body").add_theme_constant_override("separation", 8)
		if journal_tabs != null:
			for state in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled"]:
				var tab_style: StyleBox = journal_tabs.get_theme_stylebox(state)
				if tab_style != null:
					tab_style.content_margin_top = 6
					tab_style.content_margin_bottom = 6
					tab_style.content_margin_left = 18
					tab_style.content_margin_right = 18
			_show_growth_tab(journal_tabs.current_tab)

func set_has_results(value: bool) -> void:
	_has_results = value
	if not value and _drawer_tween != null:
		_drawer_tween.kill()
		_drawer_tween = null
		_drawer_t = 0.0
	details.visible = value and drawer_open
	$EmptySelection.visible = not value
	if is_instance_valid(hall_spacer):
		hall_spacer.visible = value

func _style_journal() -> void:
	var content := journal_view.content
	content.add_theme_constant_override("separation", 8)
	var attributes := GridContainer.new()
	attributes.name = "Attributes"
	attributes.columns = 2
	attributes.add_theme_constant_override("h_separation", 8)
	attributes.add_theme_constant_override("v_separation", 7)
	content.add_child(attributes)
	content.move_child(attributes, 2)
	for name in ["HpRow", "AtkRow", "DefRow", "IntervalRow"]:
		var row: HBoxContainer = content.get_node(name)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", _bamboo_slot_style())
		attributes.add_child(panel)
		row.reparent(panel)
		stat_rows.append(row)
		row.tooltip_text = "护甲成长在战斗中折算为有效生命，不是直接减去同等伤害。" if name=="DefRow" else row.get_node("Caption").text
		panel.tooltip_text = row.tooltip_text
		row.get_node("Caption").text = "间隔" if name == "IntervalRow" else row.get_node("Caption").text
		row.custom_minimum_size.y = 28
		row.add_theme_constant_override("separation", 5)
		row.get_node("Caption").theme_type_variation = "CaptionLabel"
		row.get_node("Caption").add_theme_color_override("font_color", Color("665644"))
		row.get_node("Value").theme_type_variation = "SectionLabel"
		row.get_node("Value").add_theme_color_override("font_color", Color("2c2117"))
		var delta_lbl := Label.new()
		delta_lbl.name = "Delta"
		delta_lbl.theme_type_variation = "CaptionLabel"
		delta_lbl.add_theme_color_override("font_color", UI.GREEN)
		delta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		delta_lbl.visible = false
		row.add_child(delta_lbl)
		var attr_key: String = str({"HpRow": "hp", "AtkRow": "atk", "DefRow": "def", "IntervalRow": "interval"}.get(name, ""))
		if not attr_key.is_empty():
			stat_delta_labels[attr_key] = delta_lbl
	journal_cap_label = Label.new()
	journal_cap_label.name = "JournalCapHint"
	journal_cap_label.theme_type_variation = "CaptionLabel"
	journal_cap_label.add_theme_color_override("font_color", Color("c9b496"))
	journal_cap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	journal_cap_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	journal_cap_label.mouse_filter = Control.MOUSE_FILTER_PASS
	if identity_header != null:
		identity_header.add_child(journal_cap_label)
	else:
		content.add_child(journal_cap_label)
		content.move_child(journal_cap_label, attributes.get_index() + 1)
	for name in ["Training/Preview", "Training/Reason", "Equipment/Preview", "Equipment/Reason"]:
		var text = content.get_node(name)
		text.theme_type_variation = "CaptionLabel"
		text.add_theme_constant_override("line_spacing", 4)
	for name in ["Seal", "SkillHeading", "Training/Title", "Equipment/Title"]:
		content.get_node(name).theme_type_variation = "SectionLabel"
	for heading_name in ["Seal", "SkillHeading"]:
		var heading_lbl: Label = content.get_node(heading_name)
		heading_lbl.add_theme_color_override("font_color", UI.SEAL)
		heading_lbl.draw.connect(_draw_section_stamp_rule.bind(heading_lbl))
	if content.has_node("Rule1"):
		content.get_node("Rule1").add_theme_stylebox_override("separator", StyleBoxEmpty.new())
		content.get_node("Rule1").custom_minimum_size.y = 4
	content.child_entered_tree.connect(_on_journal_content_child_entered)
	if content.has_node("TalentBlock"):
		call_deferred("_style_talent_block", content.get_node("TalentBlock"))
	journal_view.scroll.follow_focus=true
	var skill_rtl: RichTextLabel = journal_view.content.get_node("Skill")
	skill_rtl.max_lines_visible=0
	skill_rtl.add_theme_color_override("default_color", UI.INK)
	portrait_view.size_flags_stretch_ratio = 1.0
	journal_view.size_flags_stretch_ratio = 1.35

func _fit_dossier() -> void:
	if journal_view.content.has_node("Attributes"):
		journal_view.content.get_node("Attributes").columns=1 if journal_view.size.x<270 else 2

func _build_growth_tabs() -> void:
	var body:=journal_view.get_node("Body")
	tab_ledger_group = VBoxContainer.new()
	tab_ledger_group.name = "TabLedgerGroup"
	tab_ledger_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_ledger_group.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tab_ledger_group.add_theme_constant_override("separation", 0)
	body.add_child(tab_ledger_group)
	body.move_child(tab_ledger_group, 0)

	journal_tabs=TabBar.new();journal_tabs.name="DossierTabs"
	for caption in ["档案","兵装"]:journal_tabs.add_tab(caption)
	journal_tabs.tab_alignment=TabBar.ALIGNMENT_CENTER
	journal_tabs.add_theme_constant_override("h_separation", 4)
	journal_tabs.add_theme_color_override("font_selected_color", UI.INK)
	journal_tabs.add_theme_color_override("font_hovered_color", Color("f9e9c8"))
	journal_tabs.add_theme_color_override("font_unselected_color", Color("d8c5a5"))
	journal_tabs.add_theme_color_override("font_disabled_color", Color("7e6d5a"))
	for key in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled"]:
		var is_sel: bool = str(key) == "tab_selected"
		var is_dis: bool = str(key) == "tab_disabled"
		var bg_hex := "f3ebd7" if is_sel else ("614530" if str(key) == "tab_hovered" else ("332318c8" if is_dis else "4b3524"))
		var style = UI.padded_ornament(bg_hex, "8c6645", 18.0, 6.0, "tab", is_dis, "wood_tab")
		style.selected = is_sel
		style.accent_color = Color("a83f2e")
		journal_tabs.add_theme_stylebox_override(key, style)
	tab_ledger_group.add_child(journal_tabs)

	ledger_sheet = PanelContainer.new()
	ledger_sheet.name = "LedgerSheet"
	ledger_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_sheet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ledger_sheet.add_theme_stylebox_override("panel", _washi_inlay_style())
	ledger_sheet.draw.connect(_draw_ledger_tab_bridge)
	journal_tabs.resized.connect(func():
		if is_instance_valid(ledger_sheet):
			ledger_sheet.queue_redraw())
	tab_ledger_group.add_child(ledger_sheet)

	ledger_stack = VBoxContainer.new()
	ledger_stack.name = "LedgerStack"
	ledger_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_stack.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ledger_stack.add_theme_constant_override("separation", 0)
	ledger_sheet.add_child(ledger_stack)

	journal_view.scroll.reparent(ledger_stack, false)
	journal_view.scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	# Keep hidden backing growth_scroll/growth_stats structure only for clean property safety if queried externally
	growth_scroll = OverlayScroll.new(); growth_scroll.name = "GrowthDetails"; growth_scroll.hide()
	var g_col := VBoxContainer.new(); growth_scroll.add_child(g_col)
	growth_readout = Label.new(); growth_readout.hide(); g_col.add_child(growth_readout)
	growth_stats = GridContainer.new(); growth_stats.columns = 3
	for _gi in range(15):
		growth_stats.add_child(Label.new())
	growth_scroll.get_child(0).add_child(growth_stats)
	var g_ctx := Label.new(); g_ctx.name = "Context"; g_col.add_child(g_ctx)
	ledger_stack.add_child(growth_scroll)

	# Forging / Equipment Tab ("兵装"): Procedural weapon anvil showcase + 2x2 bamboo forge stat tiles
	equipment_scroll = OverlayScroll.new()
	equipment_scroll.name = "EquipmentDetails"
	equipment_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	equipment_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var e_col := VBoxContainer.new()
	e_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_col.add_theme_constant_override("separation", 10)
	equipment_scroll.add_child(e_col)

	equipment_readout = Label.new()
	equipment_readout.theme_type_variation = "SectionLabel"
	equipment_readout.add_theme_color_override("font_color", Color("452d1d"))
	var equipment_heading := HBoxContainer.new()
	equipment_heading.add_theme_constant_override("separation", 6)
	var equipment_icon := TextureRect.new()
	equipment_icon.texture = UI.icon("armor"); equipment_icon.custom_minimum_size = Vector2(18, 18)
	equipment_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	equipment_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; equipment_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	equipment_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER; equipment_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	equipment_heading.add_child(equipment_icon)
	equipment_heading.add_child(equipment_readout)
	e_col.add_child(equipment_heading)

	weapon_forge = WeaponForgeArt.new()
	weapon_forge.name = "WeaponForgeShowcase"
	e_col.add_child(weapon_forge)

	var eq_grid := GridContainer.new()
	eq_grid.name = "EquipmentGrid"
	eq_grid.columns = 2
	eq_grid.add_theme_constant_override("h_separation", 8)
	eq_grid.add_theme_constant_override("v_separation", 7)
	e_col.add_child(eq_grid)
	for spec in [["hp", "生命", "health"], ["atk", "攻击", "weapon"], ["def", "防御", "defense"], ["interval", "间隔", "speed"]]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", _bamboo_slot_style())
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 28
		row.add_theme_constant_override("separation", 5)
		tile.add_child(row)
		var ic := TextureRect.new()
		ic.texture = UI.icon(spec[2]); ic.custom_minimum_size = Vector2(16, 16)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
		var cap := Label.new()
		cap.text = spec[1]; cap.theme_type_variation = "CaptionLabel"
		cap.add_theme_color_override("font_color", Color("665644"))
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cap)
		var val := Label.new()
		val.theme_type_variation = "SectionLabel"; val.add_theme_color_override("font_color", Color("2c2117"))
		row.add_child(val)
		var d_lbl := Label.new()
		d_lbl.theme_type_variation = "CaptionLabel"; d_lbl.add_theme_color_override("font_color", UI.GREEN)
		d_lbl.visible = false
		row.add_child(d_lbl)
		eq_grid.add_child(tile)
		equip_tile_rows[spec[0]] = {"tile": tile, "val": val, "delta": d_lbl}

	equipment_stats = GridContainer.new()
	equipment_stats.columns = 3; equipment_stats.hide()
	for _ei in range(15):
		equipment_stats.add_child(Label.new())
	e_col.add_child(equipment_stats)

	var context := Label.new()
	context.name = "Context"; context.theme_type_variation = "CaptionLabel"
	context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; context.add_theme_color_override("font_color", UI.MUTED)
	context.mouse_filter = Control.MOUSE_FILTER_PASS
	e_col.add_child(context)
	e_col.minimum_size_changed.connect(func(): call_deferred("_sync_adaptive_drawer_box"))
	equipment_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	ledger_stack.add_child(equipment_scroll)

	# Bottom flush action zone resting directly on the unified walnut drawer frame
	action_ledge = PanelContainer.new()
	action_ledge.name = "ActionLedge"
	action_ledge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_ledge.size_flags_vertical = Control.SIZE_SHRINK_END
	action_ledge.add_theme_stylebox_override("panel", _wood_flush_style(4.0, 4.0, 2.0))
	body.add_child(action_ledge)
	journal_view.actions.reparent(action_ledge, false)

	var divider:=HSeparator.new();divider.hide();journal_view.actions.add_child(divider)
	balance=ResourceText.new();balance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	journal_view.actions.add_child(balance)
	training_footer=VBoxContainer.new();equipment_footer=VBoxContainer.new()
	journal_view.actions.add_child(training_footer);journal_view.actions.add_child(equipment_footer)
	var training:=journal_view.content.get_node("Training")
	var equipment:=journal_view.content.get_node("Equipment")
	training.reparent(training_footer);equipment.reparent(equipment_footer)
	training_cost = training.get_node("Preview")
	equipment_cost = equipment.get_node("Preview")
	material_source = Button.new()
	material_source.name = "MaterialSource"
	material_source.theme_type_variation = "CaptionQuietButton"
	material_source.alignment = HORIZONTAL_ALIGNMENT_LEFT
	material_source.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	material_source.add_theme_color_override("font_color", UI.SEAL)
	material_source.add_theme_color_override("font_hover_color", UI.SEAL_PRESSED)
	material_source.pressed.connect(func(): material_source_requested.emit())
	equipment_scroll.get_child(0).add_child(material_source)
	material_source.hide()

	camp_cap_bar = HBoxContainer.new()
	camp_cap_bar.name = "CampCapBar"
	camp_cap_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_cap_bar.add_theme_constant_override("separation", 8)
	camp_cap_note = Label.new()
	camp_cap_note.name = "CampCapNote"
	camp_cap_note.theme_type_variation = "CaptionLabel"
	camp_cap_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_cap_note.add_theme_color_override("font_color", Color("d8c3a0"))
	camp_cap_bar.add_child(camp_cap_note)

	camp_expand_link = Button.new()
	camp_expand_link.name = "CampExpandLink"
	camp_expand_link.text = "前往扩建 →"
	camp_expand_link.theme_type_variation = "CaptionQuietButton"
	camp_expand_link.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	camp_expand_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	camp_expand_link.add_theme_color_override("font_color", Color("f4d485"))
	camp_expand_link.add_theme_color_override("font_hover_color", Color("fff0be"))
	camp_expand_link.pressed.connect(func(): camp_expand_requested.emit())
	camp_cap_bar.add_child(camp_expand_link)
	training.add_child(camp_cap_bar)
	camp_cap_bar.hide()

	for idx in range(2):
		var group: Control = training if idx == 0 else equipment
		group.get_node("Rule").hide()
		var action_btn: Button = group.get_node("Action")
		action_btn.custom_minimum_size = Vector2(0, 38)
		action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		action_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		action_btn.icon = null
		_style_ledge_action_button(action_btn)
		_bind_hold_repeat(action_btn, idx)
		group.get_node("Preview").max_lines_visible=0
		var reason_rtl: RichTextLabel = group.get_node("Reason")
		reason_rtl.max_lines_visible=0
		reason_rtl.add_theme_color_override("default_color", Color("f2cb8c"))
	journal_view.actions.show()
	journal_tabs.tab_changed.connect(func(index: int):
		_stop_hold_repeat()
		_show_growth_tab(index)
		if not _suppress_tab_audio and drawer_open:
			tab_audio_requested.emit("paper"))
	_suppress_tab_audio = true
	_show_growth_tab(0)
	_suppress_tab_audio = false

func _draw_ledger_tab_bridge() -> void:
	if not is_instance_valid(ledger_sheet) or not is_instance_valid(journal_tabs) or journal_tabs.tab_count == 0:
		return
	var idx := journal_tabs.current_tab
	if idx < 0 or idx >= journal_tabs.tab_count:
		return
	var tr := journal_tabs.get_tab_rect(idx)
	if tr.size.x <= 4.0:
		return
	var x0 := tr.position.x + (journal_tabs.position.x - ledger_sheet.position.x)
	var bridge_x := clampf(x0, 1.0, maxf(1.0, ledger_sheet.size.x - 2.0))
	var bridge_w := minf(tr.size.x, ledger_sheet.size.x - bridge_x - 1.0)
	if bridge_w > 2.0:
		ledger_sheet.draw_rect(Rect2(bridge_x, 0.0, bridge_w, 6.0), Color("f3ebd7").lightened(0.02))

func _draw_stat_ledger(grid: GridContainer) -> void:
	if grid.get_child_count() < 15 or grid.size.x < 20.0:
		return
	var v_sep := float(grid.get_theme_constant("v_separation"))
	var pad_x := 6.0
	var pad_top := 4.0
	var pad_bot := 4.0
	var header_cell: Control = grid.get_child(0)
	var hdr_rect := Rect2(-pad_x, header_cell.position.y - pad_top, grid.size.x + pad_x * 2.0, header_cell.size.y + pad_top + pad_bot)
	grid.draw_rect(hdr_rect, Color("523a27"))
	grid.draw_rect(Rect2(hdr_rect.position, Vector2(hdr_rect.size.x, 1.0)), Color(0.95, 0.84, 0.65, 0.25))
	grid.draw_rect(Rect2(hdr_rect.position.x, hdr_rect.end.y - 1.5, hdr_rect.size.x, 1.5), Color(0.10, 0.06, 0.03, 0.42))
	for row in [2, 4]:
		var cell: Control = grid.get_child(row * 3)
		grid.draw_rect(Rect2(-pad_x, cell.position.y - 4.0, grid.size.x + pad_x * 2.0, cell.size.y + 8.0), Color(0.55, 0.43, 0.28, 0.10))
	for row in [1, 2, 3]:
		var cell: Control = grid.get_child(row * 3)
		var rule_y := roundf(cell.position.y + cell.size.y + v_sep * 0.5)
		grid.draw_rect(Rect2(-pad_x + 2.0, rule_y, grid.size.x + (pad_x - 2.0) * 2.0, 1.0), Color(0.56, 0.45, 0.31, 0.16))

func _style_ledge_action_button(button: Button) -> void:
	UI.style_ledge_seal_button(button, 18.0, 6.0)

func _wood_drawer_style() -> StyleBox:
	return UI.padded_ornament("3b291cf7", "8c6645", 12.0, 10.0, "panel", false, "wood_drawer")

func _wood_flush_style(pad_x := 4.0, pad_top := 2.0, pad_bottom := 2.0) -> StyleBoxEmpty:
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_top
	sb.content_margin_bottom = pad_bottom
	return sb

func _wood_plaque_style(is_header: bool) -> StyleBox:
	return UI.padded_ornament("4a3322" if is_header else "442f1f", "8c6645", 12.0, 8.0, "panel", false, "wood_plaque")

func _washi_inlay_style() -> StyleBox:
	return UI.padded_ornament("f3ebd7", "9c734b", 12.0, 10.0, "panel", false, "washi_inlay")

func _bamboo_slot_style() -> StyleBox:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("ece2cd")
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb

func _ledger_table_style() -> StyleBox:
	return UI.padded_ornament("eae0c8", "9c734b", 8.0, 8.0, "panel", false, "estate_cubby")

func _draw_section_stamp_rule(lbl: Label) -> void:
	if not is_instance_valid(lbl) or lbl.size.x < 40.0 or lbl.text.is_empty():
		return
	var font := lbl.get_theme_font("font")
	var fs := lbl.get_theme_font_size("font_size")
	if font == null:
		return
	var tw := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var rx := tw + 8.0
	if rx >= lbl.size.x - 10.0:
		return
	var cy := roundf(lbl.size.y * 0.5)
	lbl.draw_rect(Rect2(rx, cy, maxf(0.0, lbl.size.x - rx), 1.0), Color(0.62, 0.50, 0.35, 0.36))
	lbl.draw_rect(Rect2(rx, cy + 1.0, maxf(0.0, lbl.size.x - rx), 1.0), Color(1.0, 0.98, 0.92, 0.50))

func _on_journal_content_child_entered(node: Node) -> void:
	if node == null or node.name != "TalentBlock":
		return
	call_deferred("_style_talent_block", node)

func _style_talent_block(block: Node) -> void:
	if not is_instance_valid(block) or not (block is VBoxContainer):
		return
	var vb := block as VBoxContainer
	vb.add_theme_constant_override("separation", 5)
	if vb.get_child_count() >= 1 and vb.get_child(0) is HSeparator:
		var sep := vb.get_child(0) as HSeparator
		sep.add_theme_stylebox_override("separator", StyleBoxEmpty.new())
		sep.custom_minimum_size.y = 4
	if vb.get_child_count() >= 2 and vb.get_child(1) is HBoxContainer:
		var heading := vb.get_child(1) as HBoxContainer
		if not heading.draw.is_connected(_draw_talent_heading_rule):
			heading.draw.connect(_draw_talent_heading_rule.bind(heading))
	if vb.get_child_count() >= 3 and vb.get_child(2) is BoxContainer and not vb.has_node("TalentLedgerCard"):
		var rows := vb.get_child(2) as BoxContainer
		rows.add_theme_constant_override("separation", 12)
		var card := PanelContainer.new()
		card.name = "TalentLedgerCard"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_sb := StyleBoxFlat.new()
		card_sb.bg_color = Color("ece2cd")
		card_sb.set_border_width_all(0)
		card_sb.set_corner_radius_all(3)
		card_sb.content_margin_left = 10.0
		card_sb.content_margin_right = 10.0
		card_sb.content_margin_top = 5.0
		card_sb.content_margin_bottom = 5.0
		card.add_theme_stylebox_override("panel", card_sb)
		vb.add_child(card)
		rows.reparent(card, false)
		if not rows.draw.is_connected(_draw_talent_row_rules):
			rows.draw.connect(_draw_talent_row_rules.bind(rows))

func _draw_talent_heading_rule(heading: HBoxContainer) -> void:
	if not is_instance_valid(heading) or heading.get_child_count() < 2:
		return
	var left_lbl := heading.get_child(0) as Label
	var right_lbl := heading.get_child(1) as Label
	if left_lbl == null or right_lbl == null:
		return
	var rfont := right_lbl.get_theme_font("font")
	var rfs := right_lbl.get_theme_font_size("font_size")
	var rw := rfont.get_string_size(right_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x if rfont != null else 28.0
	var x0 := left_lbl.position.x + left_lbl.size.x + 8.0
	var x1 := heading.size.x - rw - 8.0
	if x1 <= x0 + 8.0:
		return
	var cy := roundf(heading.size.y * 0.5)
	heading.draw_rect(Rect2(x0, cy, x1 - x0, 1.0), Color(0.62, 0.50, 0.35, 0.36))
	heading.draw_rect(Rect2(x0, cy + 1.0, x1 - x0, 1.0), Color(1.0, 0.98, 0.92, 0.50))

func _draw_talent_row_rules(rows: BoxContainer) -> void:
	if not is_instance_valid(rows) or rows.size.x < 24.0:
		return
	if rows is HBoxContainer:
		for i in range(rows.get_child_count() - 1):
			var child := rows.get_child(i) as Control
			if child != null:
				var lx := roundf(child.position.x + child.size.x + 6.0)
				rows.draw_rect(Rect2(lx, 2.0, 1.0, maxf(4.0, rows.size.y - 4.0)), Color(0.56, 0.45, 0.31, 0.18))
		return
	for i in range(rows.get_child_count() - 1):
		var child := rows.get_child(i) as Control
		if child != null:
			var ly := child.position.y + child.size.y + 2.0
			rows.draw_rect(Rect2(0.0, ly, rows.size.x, 1.0), Color(0.56, 0.45, 0.31, 0.16))

func _reset_dossier_scroll() -> void:
	_stop_hold_repeat()
	_hovered_action_tab = -1
	_apply_hover_preview_tints()
	for page in [journal_scroll, equipment_scroll]:
		page.scroll_vertical = 0

func present_growth(data: Dictionary, gold: int, camp_at_max := false) -> void:
	if journal_tabs==null:return
	var previous := growth_data
	growth_data=data
	gold_stock=gold
	_camp_at_maximum = camp_at_max
	var owned:=bool(data.get("owned",false))
	journal_tabs.set_tab_disabled(1,not owned)
	if not owned and journal_tabs.current_tab!=0:journal_tabs.current_tab=0
	var amounts: Dictionary={"gold":gold}
	if owned:amounts[str(data.get("material","wood"))]=int(data.get("material_have",0))
	balance.set_amounts(amounts)
	var mat_name := str(ResourceText.NAMES.get(str(data.get("material","wood")),"木材"))
	var mat_have := ResourceText.compact_amount(int(data.get("material_have",0)))
	if data.is_empty():
		growth_readout.text="暂未开放修习";equipment_readout.text="入团后管理兵装"
	else:
		var level:=int(data.get("member",{}).get("level",1))
		growth_readout.text="Lv.%d → %d"%[level,level+1] if owned and not data.get("level_at_limit",false) else "Lv.%d · 上限"%level if owned else "入团后开放修习"
		equipment_readout.text="%s兵装 · +%d"%[str(data.get("hero",{}).get("job","职业")),int(data.get("member",{}).get("gear",0))]
	if equipment_readout != null and equipment_readout.get_parent() is Control:
		(equipment_readout.get_parent() as Control).visible = not owned
	if journal_cap_label != null:
		journal_cap_label.visible = owned
		if owned:
			var level := int(data.get("member", {}).get("level", 1))
			var cap := int(data.get("level_cap", 1))
			journal_cap_label.text = "/ %d" % cap
			journal_cap_label.tooltip_text = "当前修习上限 %d 级（已 %d 级） · 持有金币 %s" % [cap, level, ResourceText.compact_amount(gold)]
	if equipment_scroll.get_child(0).has_node("Context"):
		var e_ctx: Label = equipment_scroll.get_child(0).get_node("Context")
		e_ctx.text = ""
		e_ctx.custom_minimum_size.y = 1.0
		e_ctx.tooltip_text = "使用%s（持有 %s） · 强化绑定该成员" % [mat_name, mat_have]
	if is_instance_valid(weapon_forge) and owned:
		var m_gear := int(data.get("member", {}).get("gear", 0))
		var m_cap := int(data.get("gear_cap", Data.MAX_GEAR))
		weapon_forge.present(current_selection, str(data.get("hero", {}).get("job", "")), m_gear, m_cap, mat_name)
	_present_inline_stat_deltas(data)
	_present_stat_grid(growth_stats,data,"level_growth");_present_stat_grid(equipment_stats,data,"gear_growth")
	_present_equip_tiles(data)
	_show_growth_tab(journal_tabs.current_tab)
	_present_growth_feedback(previous,data)
	call_deferred("_sync_adaptive_drawer_box")


func _present_inline_stat_deltas(data: Dictionary) -> void:
	var owned := bool(data.get("owned", false))
	var capped := bool(data.get("level_at_limit", false))
	var stats: Dictionary = data.get("stats", {})
	var next_stats := stats
	if owned and not capped and not data.get("display_member", {}).is_empty():
		var nxt: Dictionary = data.display_member.duplicate(true)
		nxt["level"] = int(nxt.get("level", 1)) + 1
		next_stats = Data.stats(nxt)
	for key in ["hp", "atk", "def", "interval"]:
		var lbl: Label = stat_delta_labels.get(key)
		if lbl == null:
			continue
		if not owned or capped or data.is_empty():
			lbl.visible = false
			continue
		var gain := snappedf(float(next_stats.get(key, 0)) - float(stats.get(key, 0)), 0.01)
		if is_zero_approx(gain):
			lbl.visible = false
		elif key == "interval":
			lbl.text = "快%.2f" % absf(gain) if gain < 0.0 else "+%.2f" % gain
			lbl.visible = true
		else:
			lbl.text = "%+d" % int(gain)
			lbl.visible = true


func _present_equip_tiles(data: Dictionary) -> void:
	var stats: Dictionary = data.get("stats", {})
	var capped := bool(data.get("gear_at_limit", false))
	var next_stats := stats
	if not capped and not data.get("display_member", {}).is_empty():
		var nxt: Dictionary = data.display_member.duplicate(true)
		nxt["gear"] = int(nxt.get("gear", 0)) + 1
		next_stats = Data.stats(nxt)
	for key in ["hp", "atk", "def", "interval"]:
		var bundle: Dictionary = equip_tile_rows.get(key, {})
		if bundle.is_empty():
			continue
		var val_lbl: Label = bundle.val
		var d_lbl: Label = bundle.delta
		var cur := float(stats.get(key, 0))
		val_lbl.text = ("%.2f 秒" % cur if key == "interval" else str(int(cur))) if not data.is_empty() else "—"
		if data.is_empty() or capped:
			d_lbl.visible = false
		else:
			var gain := snappedf(float(next_stats.get(key, 0)) - cur, 0.01)
			if is_zero_approx(gain):
				d_lbl.visible = false
			elif key == "interval":
				d_lbl.text = "快%.2f" % absf(gain) if gain < 0.0 else "+%.2f" % gain
				d_lbl.visible = true
			else:
				d_lbl.text = "%+d" % int(gain)
				d_lbl.visible = true

func _present_stat_grid(grid: GridContainer,data: Dictionary,delta_key: String) -> void:
	var stats: Dictionary=data.get("stats",{})
	var next_member: Dictionary=data.get("display_member",{}).duplicate(true)
	var capped:=bool(data.get("level_at_limit" if delta_key=="level_growth" else "gear_at_limit",false))
	var next_stats:=stats
	if not next_member.is_empty() and not capped:
		var field: String="level" if delta_key=="level_growth" else "gear"
		next_member[field]=int(next_member.get(field,0))+1
		next_stats=Data.stats(next_member)
	var values: Array = ["属性", "当前", "强化后" if delta_key=="gear_growth" else "升级后"]
	var changes: Array[bool] = []
	for stat in [["hp","生命"],["atk","攻击"],["def","防御"],["interval","间隔"]]:
		var key: String = stat[0]
		var current := float(stats.get(key,0))
		var after := float(next_stats.get(key,0))
		var gain := snappedf(after-current,0.01)
		var timed := key=="interval"
		var before_text := "%.2f 秒"%current if timed else str(int(current))
		var after_text := "%.2f"%after if timed else str(int(after))
		var changed := not is_zero_approx(gain)
		var delta_text := (("快%.2f"%absf(gain) if gain<0 else "慢%.2f"%gain) if timed else "%+d"%int(gain)) if changed else "不变"
		values.append_array([stat[1],before_text if not data.is_empty() else "—",(after_text+"  "+delta_text) if not data.is_empty() and not capped else "—"])
		changes.append(changed and not capped)
	for i in values.size():grid.get_child(i).text=values[i]
	for row in range(1,5):
		var label: Label=grid.get_child(row*3+2)
		label.add_theme_color_override("font_color",UI.GREEN if changes[row-1] else UI.MUTED)
		label.tooltip_text="本次不改变该属性" if not changes[row-1] else "强化后攻击间隔更短，出手更快" if row==4 else "操作后的实际属性与本次增量"
		label.mouse_filter=Control.MOUSE_FILTER_PASS
	grid.get_child(9).mouse_filter=Control.MOUSE_FILTER_PASS
	grid.get_child(12).mouse_filter=Control.MOUSE_FILTER_PASS
	grid.get_child(9).tooltip_text="护甲成长在战斗中折算为有效生命，不是直接减去同等伤害。"
	grid.get_child(12).tooltip_text="攻击间隔以秒计，越短出手越快。"

func _show_growth_tab(index: int) -> void:
	journal_view.scroll.visible = index == 0
	growth_scroll.visible = false
	equipment_scroll.visible = index == 1
	training_footer.visible = index == 0
	equipment_footer.visible = index == 1 and bool(growth_data.get("owned",false))
	var training_parent: Node = training_footer.get_child(0)
	if training_cost.get_parent()!=training_parent:training_cost.reparent(training_parent)
	training_parent.move_child(training_cost,1)
	if equipment_cost.get_parent()!=equipment_footer.get_child(0):equipment_cost.reparent(equipment_footer.get_child(0))
	equipment_footer.get_child(0).move_child(equipment_cost,1)
	# Match cost text color to the dark walnut action ledge consistently across both tabs.
	training_cost.add_theme_color_override("default_color", Color("f4e8d0"))
	equipment_cost.add_theme_color_override("default_color", Color("f4e8d0"))
	equipment_scroll.get_child(0).move_child(material_source,equipment_scroll.get_child(0).get_child_count()-1)
	if equipment_scroll.get_child(0).has_node("Context"):
		equipment_scroll.get_child(0).get_node("Context").visible = true
	equipment_scroll.get_child(0).add_theme_constant_override("separation", 8)
	if is_instance_valid(ledger_sheet):
		ledger_sheet.queue_redraw()
	balance.hide()
	for footer in [training_footer,equipment_footer]:
		var group: VBoxContainer=footer.get_child(0)
		group.get_node("Title").hide()
		for key in ["Reason"]:
			var label=group.get_node(key)
			if key=="Reason":
				label.max_lines_visible=0
				label.visible=not label.text.is_empty()
	var owned := bool(growth_data.get("owned", false))
	training_cost.visible = owned or not training_cost.source_text.is_empty()
	_refresh_action_costs()
	call_deferred("_sync_adaptive_drawer_box")

func _refresh_action_costs() -> void:
	var owned:=bool(growth_data.get("owned",false))
	material_source.visible = owned and journal_tabs.current_tab==1 and int(growth_data.get("material_have",0))<int(growth_data.get("actions",{}).get("forge",{}).get("cost",0))
	material_source.text = "查看%s产出 →"%str(ResourceText.NAMES.get(str(growth_data.get("material","wood")),"材料"))
	var cap_redirect_active := false
	if camp_cap_bar != null:
		var wall := int(growth_data.get("level_cap", 40))
		var capped_by_camp := owned and bool(growth_data.get("level_at_limit", false)) and not _camp_at_maximum and wall < 40
		cap_redirect_active = journal_tabs.current_tab == 0 and capped_by_camp
		camp_cap_bar.visible = cap_redirect_active
		if cap_redirect_active and training_footer != null and training_footer.get_child_count() > 0:
			var t_group := training_footer.get_child(0)
			if camp_cap_bar.get_parent() == t_group:
				t_group.move_child(camp_cap_bar, t_group.get_node("Action").get_index())
			if camp_cap_note != null:
				var raw_reason: String = t_group.get_node("Reason").source_text
				var rx := RegEx.new()
				rx.compile("营火\\s*Lv\\.\\d+")
				var m := rx.search(raw_reason)
				camp_cap_note.text = "%s 上限" % (m.get_string() if m != null else "当前营火")
	if not owned:return
	var stock: Dictionary={"gold":gold_stock,str(growth_data.get("material","wood")):int(growth_data.get("material_have",0))}
	for entry in [[training_footer,"upgrade","level_at_limit",training_cost],[equipment_footer,"forge","gear_at_limit",equipment_cost]]:
		var group: VBoxContainer=entry[0].get_child(0)
		var preview: ResourceText=entry[3]
		var offer: Dictionary=growth_data.get("actions",{}).get(entry[1],{})
		var capped:=bool(growth_data.get(entry[2],false))
		preview.visible=not capped
		if not capped:
			var costs: Dictionary={"gold":int(offer.get("cost",0))} if entry[1]=="upgrade" else {"gold":int(offer.get("gold_cost",0)),str(growth_data.get("material","wood")):int(offer.get("cost",0))}
			preview.set_costs(costs,stock)
		var reason: ResourceText=group.get_node("Reason")
		# Material shortages already sit beside their price; camp-cap bar deduplicates verbose expansion prose.
		var suppressed_by_cap: bool = str(entry[1]) == "upgrade" and cap_redirect_active
		reason.visible = not suppressed_by_cap and not reason.source_text.is_empty() and not reason.source_text.begins_with("还差")
		group.get_node("Action").tooltip_text=preview.tooltip_text+("\n"+reason.source_text if not reason.source_text.is_empty() else "")

func _build_display() -> void:
	var content := portrait_view.get_node("Content")
	upper_display = VBoxContainer.new()
	upper_display.name = "CharacterDisplay"
	upper_display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper_display.add_theme_constant_override("separation",8)
	content.add_child(upper_display)
	content.move_child(upper_display,0)
	identity_header = HBoxContainer.new()
	identity_header.add_theme_constant_override("separation",8)
	upper_display.add_child(identity_header)
	info_rail = VBoxContainer.new()
	info_rail.name = "CharacterInformation"
	info_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_rail.add_theme_constant_override("separation",2)
	identity_header.add_child(info_rail)
	for label in [portrait_view.title,portrait_view.subtitle]:
		label.reparent(info_rail)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	info_rail.resized.connect(_sync_identity)
	portrait_view.title.add_theme_color_override("font_color", Color("fbf1dc"))
	portrait_view.subtitle.theme_type_variation = "CaptionLabel"
	portrait_view.subtitle.add_theme_color_override("font_color", Color("d4bfa0"))
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation",6)
	badges.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badges.alignment = BoxContainer.ALIGNMENT_END
	identity_header.add_child(badges)
	_style_drawer_level_badge()
	badges.add_child(level_badge)
	portrait_view.badge.reparent(badges)
	badges.custom_minimum_size.x = 0
	portrait_view.badge.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	portrait_view.badge.theme_type_variation = "CaptionLabel"
	portrait_view.badge.add_theme_color_override("font_color", Color("b7d9a0"))
	portrait_view.stage.reparent(upper_display)
	portrait_view.stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_view.use_residence_stage()

func _style_drawer_level_badge() -> void:
	if level_badge == null or level_badge.get_child_count() == 0:
		return
	var plate := level_badge.get_child(0) as PanelContainer
	if plate != null:
		var seal := StyleBoxFlat.new()
		seal.bg_color = Color("a83f2e")
		seal.set_border_width_all(0)
		seal.content_margin_left = 4
		seal.content_margin_right = 4
		seal.content_margin_top = 1
		seal.content_margin_bottom = 1
		seal.corner_radius_top_left = 2
		seal.corner_radius_bottom_right = 2
		seal.shadow_size = 1
		seal.shadow_offset = Vector2(0, 1)
		seal.shadow_color = Color(0.06, 0.03, 0.01, 0.38)
		plate.add_theme_stylebox_override("panel", seal)
	level_badge.stamp.add_theme_color_override("font_color", Color("fbf2dc"))
	level_badge.number.add_theme_color_override("font_color", Color("f8e2a3"))
	level_badge.suffix.add_theme_color_override("font_color", Color("e3cfa6"))

func _sync_identity() -> void:
	if info_rail == null or sizing_info:return
	sizing_info = true
	portrait_view.subtitle.tooltip_text=portrait_view.subtitle.text
	portrait_view.title.tooltip_text=portrait_view.title.text+" · "+portrait_view.subtitle.text
	portrait_view.badge.add_theme_color_override("font_color", Color("b7d9a0") if portrait_view.badge.text == "已招募" else Color("ccb89a"))
	for label in [portrait_view.title,portrait_view.subtitle]:
		var font: Font=label.get_theme_font("font")
		var font_size: int=label.get_theme_font_size("font_size")
		var rows:=0
		for line in label.text.split("\n"):
			rows+=maxi(1,ceili(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x/maxf(info_rail.size.x,80)))
		label.custom_minimum_size.y=ceilf(font.get_height(font_size)*rows)+2
	sizing_info = false

func set_motion_enabled(enabled: bool) -> void:
	super.set_motion_enabled(enabled)
	if not enabled:
		if _drawer_tween != null:
			_drawer_tween.kill()
			_drawer_tween = null
		_set_drawer_progress(1.0 if drawer_open else 0.0)
		details.visible = drawer_open and _has_results
	if is_instance_valid(hall_stage):
		hall_stage.set_motion_enabled(enabled)
	if is_instance_valid(weapon_forge):
		weapon_forge.set_motion_enabled(enabled)
	if not enabled and feedback_tween!=null:
		feedback_tween.kill()
		level_badge.modulate=Color.WHITE
		level_badge.scale=Vector2.ONE
		for row in stat_rows:
			row.modulate = Color.WHITE
			var slot := row.get_parent() as Control
			if slot != null:
				slot.self_modulate = Color.WHITE
		for bundle in equip_tile_rows.values():
			bundle.tile.modulate = Color.WHITE
			bundle.tile.self_modulate = Color.WHITE

func _build_feedback() -> void:
	feedback_label = Label.new()
	feedback_label.name = "GrowthFeedback"
	feedback_label.theme_type_variation = "CaptionLabel"
	feedback_label.add_theme_color_override("font_color", Color("ead394"))
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.hide()
	journal_view.actions.add_child(feedback_label)
	journal_view.actions.move_child(feedback_label,1)
	feedback_timer = Timer.new()
	feedback_timer.one_shot = true
	feedback_timer.wait_time = 2.2
	add_child(feedback_timer)
	feedback_timer.timeout.connect(func(): feedback_label.hide())
	feedback_sound = AudioStreamPlayer.new()
	feedback_sound.name = "GrowthSound"
	feedback_sound.volume_db = -28.0
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	var count := 3087
	samples.resize(count*2)
	for index in count:
		var time := float(index)/stream.mix_rate
		var envelope := sin(PI*index/count)*exp(-time*24.0)
		var tone := sin(TAU*660.0*time)*0.65+sin(TAU*880.0*time)*0.35
		samples.encode_u16(index*2,int(tone*envelope*16000.0)&0xffff)
	stream.data = samples
	feedback_sound.stream = stream
	add_child(feedback_sound)

func _present_growth_feedback(before: Dictionary, after: Dictionary) -> void:
	if feedback_label==null:return
	if before.get("hero",{}).get("id","")!=after.get("hero",{}).get("id",""):
		feedback_label.hide()
		feedback_timer.stop()
		return
	var old_member: Dictionary=before.get("member",{})
	var new_member: Dictionary=after.get("member",{})
	if old_member.is_empty() or new_member.is_empty():return
	var upgraded := int(new_member.get("level",1))>int(old_member.get("level",1))
	var forged := int(new_member.get("gear",0))>int(old_member.get("gear",0))
	if not upgraded and not forged:return
	var parts: PackedStringArray=[]
	parts.append("升至 %d 级"%int(new_member.level) if upgraded else "兵装强化至 +%d"%int(new_member.gear))
	for stat in [["hp","生命"],["atk","攻击"],["def","防御"],["interval","间隔"]]:
		var delta:=snappedf(float(after.get("stats",{}).get(stat[0],0))-float(before.get("stats",{}).get(stat[0],0)),0.01)
		if is_zero_approx(delta):continue
		parts.append("%s %+.2f 秒"%[stat[1],delta] if stat[0]=="interval" else "%s %+d"%[stat[1],int(delta)])
	feedback_label.text = parts[0]
	feedback_label.tooltip_text=" · ".join(parts)
	# Never display redundant text in ActionLedge; let calligraphy VFX + bamboo highlight tell the story cleanly.
	feedback_label.hide()
	feedback_timer.stop()
	# Trigger dedicated on-character Level-Up / Forge celebration animation right in the Residence Hall!
	if is_instance_valid(hall_stage):
		var delta_list: PackedStringArray = parts.slice(1)
		var delta_text := "  ".join(delta_list)
		if upgraded:
			hall_stage.play_level_up_effect(current_selection, int(new_member.level), delta_text)
		else:
			hall_stage.play_forge_effect(current_selection, int(new_member.gear), delta_text)
	if not is_visible_in_tree():return
	feedback_sound.play()
	if feedback_tween!=null:feedback_tween.kill()
	level_badge.modulate=Color.WHITE
	level_badge.scale=Vector2.ONE
	if motion_enabled:
		level_badge.pivot_offset = level_badge.size * 0.5
		level_badge.modulate=Color("f4d88c") if upgraded else Color("d2dfbd")
		level_badge.scale = Vector2(1.22, 1.22)
		feedback_tween=create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		feedback_tween.tween_property(level_badge,"scale",Vector2.ONE,0.30)
		feedback_tween.parallel().tween_property(level_badge,"modulate",Color.WHITE,0.34)
		var stat_keys := ["hp","atk","def","interval"]
		for row_idx in range(mini(stat_rows.size(), 4)):
			var sk: String = stat_keys[row_idx]
			if is_equal_approx(float(before.get("stats",{}).get(sk,0)),float(after.get("stats",{}).get(sk,0))):continue
			if upgraded:
				var slot := stat_rows[row_idx].get_parent() as Control
				if slot != null:
					slot.self_modulate = Color("f6e09a")
					feedback_tween.parallel().tween_property(slot, "self_modulate", Color.WHITE, 0.38)
			elif equip_tile_rows.has(sk):
				var eq_slot: Control = equip_tile_rows[sk].tile
				eq_slot.self_modulate = Color("dcebc2")
				feedback_tween.parallel().tween_property(eq_slot, "self_modulate", Color.WHITE, 0.38)
