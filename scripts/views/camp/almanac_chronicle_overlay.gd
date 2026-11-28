class_name AlmanacChronicleOverlay
extends PanelContainer
## Standalone Goshuin stamp collection overlay ("岁时图鉴") mounted over the Almanac right folio.
## Displays Phenomena & Occasions stamp grids plus the 24 Solar Terms seasonal bead track.

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const AlmanacArt = preload("res://scripts/views/camp/almanac_art.gd")
const AlmanacContract = preload("res://scripts/contracts/almanac_contract.gd")
const Chrome = preload("res://scripts/views/camp/almanac_chrome.gd")

signal tab_changed(tab: String)
signal codex_requested(tab: String)
signal close_requested
signal sound_requested(kind: String)

var header_label: Label
var count_label: Label
var tab_phenomena: Button
var tab_occasions: Button
var grid: GridContainer
var terms_track: Control

var _chronicle: Dictionary = {}
var _tab := "phenomena"


func _init() -> void:
	name = "ChronicleOverlay"
	visible = false
	z_index = 12
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var st := UI.flat_box({
		"bg_color": Color(0.964, 0.935, 0.872, 0.985),
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"shadow_color": Color(0.14, 0.09, 0.05, 0.20),
		"shadow_size": 10,
		"shadow_offset": Vector2(0, 3),
		"content_margin_left": 16,
		"content_margin_right": 16,
		"content_margin_top": 12,
		"content_margin_bottom": 10,
	})
	add_theme_stylebox_override("panel", st)
	_build_ui()


func _build_ui() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)

	header_label = Label.new()
	header_label.text = GameText.camp_ui("almanac_chronicle_overlay.build_ui.header_label_text")
	header_label.theme_type_variation = "SectionLabel"
	header_label.add_theme_font_size_override("font_size", 15)
	header_label.add_theme_color_override("font_color", Chrome.INK_DARK)
	head.add_child(header_label)

	tab_phenomena = Button.new()
	tab_phenomena.set_meta("ui_custom_audio", true)
	tab_phenomena.text = GameText.camp_ui("almanac_chronicle_overlay.build_ui.tab_phenomena_text")
	tab_phenomena.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Chrome.style_nav_button(tab_phenomena)
	tab_phenomena.pressed.connect(func():
		if _tab != "phenomena":
			_tab = "phenomena"
			tab_changed.emit(_tab)
			refresh(_chronicle, _tab)
			sound_requested.emit(AlmanacContract.SOUND_DAY))
	head.add_child(tab_phenomena)

	tab_occasions = Button.new()
	tab_occasions.set_meta("ui_custom_audio", true)
	tab_occasions.text = GameText.camp_ui("camp_dock.sync_daylight.occ_prefix")
	tab_occasions.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Chrome.style_nav_button(tab_occasions)
	tab_occasions.pressed.connect(func():
		if _tab != "occasions":
			_tab = "occasions"
			tab_changed.emit(_tab)
			refresh(_chronicle, _tab)
			sound_requested.emit(AlmanacContract.SOUND_DAY))
	head.add_child(tab_occasions)

	count_label = Label.new()
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.theme_type_variation = "CaptionLabel"
	count_label.add_theme_font_size_override("font_size", 12)
	count_label.add_theme_color_override("font_color", Chrome.VERMILION)
	head.add_child(count_label)

	var open_in_codex := Button.new()
	open_in_codex.name = "OpenChronicleInCodex"
	open_in_codex.set_meta("ui_custom_audio", true)
	open_in_codex.text = GameText.camp_ui("almanac_chronicle_overlay.build_ui.open_in_codex_text")
	open_in_codex.tooltip_text = GameText.tooltips("almanac_chronicle_overlay.build_ui.open_in_codex")
	open_in_codex.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Chrome.style_nav_button(open_in_codex)
	open_in_codex.pressed.connect(func():
		sound_requested.emit(AlmanacContract.SOUND_INK_BRUSH)
		close_requested.emit()
		codex_requested.emit(_tab))
	head.add_child(open_in_codex)

	var close_stamp := Button.new()
	close_stamp.set_meta("ui_custom_audio", true)
	close_stamp.text = GameText.camp_ui("almanac_chronicle_overlay.build_ui.close_stamp_text")
	close_stamp.tooltip_text = GameText.tooltips("camp_recruit_dossier.ready.close_btn")
	close_stamp.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Chrome.style_nav_button(close_stamp)
	close_stamp.pressed.connect(func():
		sound_requested.emit(AlmanacContract.SOUND_INK_BRUSH)
		close_requested.emit())
	head.add_child(close_stamp)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.42, 0.33, 0.22, 0.20)
	box.add_child(rule)

	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)

	var foot_rule := ColorRect.new()
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.color = Color(0.42, 0.33, 0.22, 0.16)
	box.add_child(foot_rule)

	terms_track = Control.new()
	terms_track.custom_minimum_size = Vector2(0, 22)
	terms_track.mouse_filter = Control.MOUSE_FILTER_PASS
	terms_track.draw.connect(_draw_terms_track)
	box.add_child(terms_track)


func refresh(chronicle: Dictionary, tab: String) -> void:
	_chronicle = chronicle
	_tab = tab
	if grid == null:
		return
	var seen_ph: Array = _chronicle.get("phenomena", [])
	var seen_occ: Array = _chronicle.get("occasions", [])
	var seen_tm: Array = _chronicle.get("terms", [])
	var is_occ := _tab == "occasions"
	var catalog: Array = Calendar.OCCASIONS_CATALOG if is_occ else Calendar.PHENOMENA_CATALOG
	var seen_list: Array = seen_occ if is_occ else seen_ph
	count_label.text = GameText.camp_ui("almanac_chronicle_overlay.refresh.count_label_text") % [seen_list.size(), catalog.size()]
	if tab_phenomena != null and tab_occasions != null:
		tab_phenomena.add_theme_color_override("font_color", Chrome.VERMILION if not is_occ else Chrome.INK_MUTED)
		tab_occasions.add_theme_color_override("font_color", Chrome.VERMILION if is_occ else Chrome.INK_MUTED)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for spec in catalog:
		var pid := String(spec.id)
		var pname := String(spec.name)
		var phint := String(spec.hint)
		var got := seen_list.has(pid)
		var cell_panel := PanelContainer.new()
		cell_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell_panel.mouse_filter = Control.MOUSE_FILTER_PASS
		cell_panel.tooltip_text = GameText.tooltips("almanac_chronicle_overlay.refresh.cell_panel") % [pname, phint] if got else GameText.tooltips("almanac_chronicle_overlay.refresh.cell_panel_2") % [pname, phint]
		var tst := StyleBoxFlat.new()
		tst.bg_color = Color("f6eedc") if got else Color(0.87, 0.82, 0.73, 0.34)
		tst.set_corner_radius_all(3)
		tst.set_border_width_all(0)
		if got:
			tst.shadow_color = Color(0.16, 0.11, 0.06, 0.10)
			tst.shadow_size = 3
			tst.shadow_offset = Vector2(0, 1)
		tst.content_margin_left = 6
		tst.content_margin_right = 6
		tst.content_margin_top = 8
		tst.content_margin_bottom = 6
		cell_panel.add_theme_stylebox_override("panel", tst)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 5)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell_panel.add_child(vb)

		var stamp := UI.texture_rect(AlmanacArt.occasion_stamp_texture(pid, got) if is_occ else AlmanacArt.phenomenon_stamp_texture(pid, got), 48)
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(stamp)

		var title := Label.new()
		title.text = pname
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.theme_type_variation = "SectionLabel" if got else "CaptionLabel"
		title.add_theme_font_size_override("font_size", 12)
		title.add_theme_color_override("font_color", Chrome.VERMILION if got else Chrome.INK_FAINT)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(title)
		grid.add_child(cell_panel)

	var term_tip_lines: Array[String] = [GameText.camp_ui("almanac_chronicle_overlay.refresh") % seen_tm.size()]
	for s_i in 4:
		var seg_names: Array[String] = []
		for t_i in range(s_i * 6, s_i * 6 + 6):
			var tn := String(Calendar.SOLAR_TERMS[t_i].name)
			seg_names.append(("●" if seen_tm.has(tn) else "○") + tn)
		term_tip_lines.append("%s：%s" % [Calendar.SEASONS[s_i], " ".join(seg_names)])
	terms_track.tooltip_text = "\n".join(term_tip_lines)
	terms_track.queue_redraw()


func _draw_terms_track() -> void:
	if terms_track == null:
		return
	var s := terms_track.size
	if s.x < 120.0:
		return
	var seen_tm: Array = _chronicle.get("terms", [])
	var font: Font = Typography.CAPTION
	var fsize := 11
	var y_mid := s.y * 0.5
	var baseline := y_mid + (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	var head_txt := GameText.camp_ui("almanac_chronicle_overlay.draw_terms_track.head_txt") % seen_tm.size()
	terms_track.draw_string(font, Vector2(0.0, baseline), head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Chrome.INK_MUTED)
	var start_x := font.get_string_size(head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 16.0
	var avail_w := maxf(140.0, s.x - start_x - 4.0)
	var group_gap := 10.0
	var bead_pitch := minf(16.0, (avail_w - group_gap * 3.0) / 24.0)
	var cursor := start_x
	for s_i in 4:
		var col: Color = Chrome.SEASON_INKS[s_i]
		for k in 6:
			var idx := s_i * 6 + k
			var tn := String(Calendar.SOLAR_TERMS[idx].name)
			var got := seen_tm.has(tn)
			var cx := cursor + float(k) * bead_pitch + bead_pitch * 0.5
			if got:
				terms_track.draw_circle(Vector2(cx, y_mid), 3.6, Color(col.r, col.g, col.b, 0.22), true, -1, true)
				terms_track.draw_circle(Vector2(cx, y_mid), 2.5, col, true, -1, true)
				terms_track.draw_circle(Vector2(cx - 0.6, y_mid - 0.6), 0.9, Color(1.0, 0.98, 0.92, 0.72), true, -1, true)
			else:
				terms_track.draw_circle(Vector2(cx, y_mid), 1.8, Color(0.42, 0.35, 0.26, 0.24), true, -1, true)
		cursor += 6.0 * bead_pitch + group_gap
		if s_i < 3:
			var div_x := cursor - group_gap * 0.5
			terms_track.draw_line(Vector2(div_x, y_mid - 3.5), Vector2(div_x, y_mid + 3.5), Color(0.45, 0.36, 0.24, 0.22), 1.0)
