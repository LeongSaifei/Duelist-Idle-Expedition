extends RefCounted
## Day-sheet layout, ledger ruling, cell decoration, and vista chrome rendering for AlmanacPage.

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const AlmanacContract = preload("res://scripts/contracts/almanac_contract.gd")
const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const WeatherIcon = preload("res://scripts/views/shared/icons/weather_badge.gd")
const AlmanacArt = preload("res://scripts/views/camp/almanac/almanac_art.gd")
const CampNpcStories = preload("res://scripts/contracts/camp_npc_catalog_view.gd")
const AlmanacChrome = preload("res://scripts/views/camp/almanac/almanac_chrome.gd")

const FORECAST_DAYS := AlmanacContract.FORECAST_DAYS
const INK_DARK := AlmanacChrome.INK_DARK
const INK_MUTED := AlmanacChrome.INK_MUTED
const INK_FAINT := AlmanacChrome.INK_FAINT
const VERMILION := AlmanacChrome.VERMILION
const FORECAST_INK := AlmanacChrome.FORECAST_INK
const GOLD_BRASS := AlmanacChrome.GOLD_BRASS
const BlessingNoteStyleBox = AlmanacChrome.BlessingNoteStyleBox
const DayLeafStyleBox = AlmanacChrome.DayLeafStyleBox


static func draw_vista_hover_cue(host: Control) -> void:
	if host.vista_hover_cue == null or host._vista_cue_alpha <= 0.01:
		return
	var s: Vector2 = host.vista_hover_cue.size
	if s.x < 40.0 or s.y < 14.0:
		return
	var a := clampf(host._vista_cue_alpha, 0.0, 1.0)
	var rise := (1.0 - a) * 2.0
	var f: Font = Typography.CAPTION
	var txt := GameText.camp_ui("almanac_forecast_view.mount.back_btn_text") if host.view_mode == "forecast" else GameText.camp_ui("almanac_page.draw_vista_hover_cue")
	var tw := Typography.text_width(f, txt, 10)
	var pad_x := 8.0
	var bw := tw + pad_x * 2.0
	var bx := s.x - bw - 6.0
	var by := s.y - 20.0 + rise
	host.vista_hover_cue.draw_rect(Rect2(bx, by, bw, 16.0), Color(0.08, 0.10, 0.14, 0.52 * a))
	Typography.draw_text(host.vista_hover_cue, f, Vector2(bx + pad_x, by + 11.5), txt, 10, Color(0.965, 0.933, 0.863, a))


static func draw_vista_corner_scrim(host: Control) -> void:
	if host.vista_corner_scrim == null:
		return
	var s: Vector2 = host.vista_corner_scrim.size
	if s.x < 20.0 or s.y < 10.0:
		return
	var top_l := Color(0.08, 0.10, 0.15, 0.0)
	var top_r := Color(0.08, 0.10, 0.15, 0.44)
	var bot_l := Color(0.08, 0.10, 0.15, 0.0)
	var bot_r := Color(0.08, 0.10, 0.15, 0.0)
	host.vista_corner_scrim.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0.0), Vector2(s.x, s.y), Vector2(0.0, s.y)]),
		PackedColorArray([top_l, top_r, bot_r, bot_l])
	)


static func draw_colophon_rule(host: Control) -> void:
	if host.colophon_label == null:
		return
	var s: Vector2 = host.colophon_label.size
	if s.x < 40.0:
		return
	host.colophon_label.draw_line(Vector2(0.0, 0.5), Vector2(s.x, 0.5), Color(0.42, 0.34, 0.24, 0.16), 1.0)


static func build_day_sheet(host: Control) -> void:
	var sheet: PanelContainer = host.get_node("Body/Cards/Details/DaySheet")
	host.day_sheet_style = DayLeafStyleBox.new()
	host.day_sheet_style.content_margin_left = 10
	host.day_sheet_style.content_margin_right = 10
	host.day_sheet_style.content_margin_top = 10
	host.day_sheet_style.content_margin_bottom = 8
	UI.set_panel_style(sheet, host.day_sheet_style)

	var content: VBoxContainer = host.get_node("Body/Cards/Details/DaySheet/Content")
	UI.set_spacing(content, 10)

	var header_row := HBoxContainer.new()
	UI.set_spacing(header_row, 6)
	content.add_child(header_row)

	host.sheet_header_label = Label.new()
	host.sheet_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.sheet_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sheet_header_label.theme_type_variation = "CaptionLabel"
	host.sheet_header_label.add_theme_font_size_override("font_size", 12)
	UI.set_ink(host.sheet_header_label, INK_MUTED)
	header_row.add_child(host.sheet_header_label)

	host.sheet_badge_label = Label.new()
	host.sheet_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sheet_badge_label.theme_type_variation = "CaptionLabel"
	host.sheet_badge_label.add_theme_font_size_override("font_size", 11)
	UI.set_ink(host.sheet_badge_label, VERMILION)
	header_row.add_child(host.sheet_badge_label)

	var focal_row := HBoxContainer.new()
	UI.set_spacing(focal_row, 12)
	focal_row.custom_minimum_size = Vector2(0, 56)
	content.add_child(focal_row)

	host.sheet_num_label = Label.new()
	host.sheet_num_label.custom_minimum_size = Vector2(54, 0)
	host.sheet_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.sheet_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sheet_num_label.theme_type_variation = "DisplayLabel"
	host.sheet_num_label.add_theme_font_size_override("font_size", 40)
	UI.set_ink(host.sheet_num_label, VERMILION)
	focal_row.add_child(host.sheet_num_label)

	var weather_col := VBoxContainer.new()
	weather_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weather_col.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(weather_col, 4)
	focal_row.add_child(weather_col)

	var weather_top := HBoxContainer.new()
	UI.set_spacing(weather_top, 6)
	weather_col.add_child(weather_top)

	host.sheet_weather_icon = WeatherIcon.new()
	host.sheet_weather_icon.custom_minimum_size = Vector2(20, 20)
	host.sheet_weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.sheet_weather_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_top.add_child(host.sheet_weather_icon)

	host.sheet_weather_name = Label.new()
	host.sheet_weather_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.sheet_weather_name.theme_type_variation = "HeadingLabel"
	host.sheet_weather_name.add_theme_font_size_override("font_size", 16)
	UI.set_ink(host.sheet_weather_name, INK_DARK)
	weather_top.add_child(host.sheet_weather_name)

	var moon_row := HBoxContainer.new()
	moon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(moon_row, 4)
	weather_top.add_child(moon_row)

	host.sheet_moon_icon = UI.texture_rect(null, 13)
	moon_row.add_child(host.sheet_moon_icon)

	host.sheet_moon_label = Label.new()
	host.sheet_moon_label.theme_type_variation = "CaptionLabel"
	host.sheet_moon_label.add_theme_font_size_override("font_size", 11)
	UI.set_ink(host.sheet_moon_label, INK_MUTED)
	host.sheet_moon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	moon_row.add_child(host.sheet_moon_label)

	host.sheet_weather_sub = Label.new()
	host.sheet_weather_sub.theme_type_variation = "CaptionLabel"
	host.sheet_weather_sub.add_theme_font_size_override("font_size", 12)
	UI.set_ink(host.sheet_weather_sub, INK_MUTED)
	weather_col.add_child(host.sheet_weather_sub)

	host.sheet_blessing_panel = PanelContainer.new()
	host.sheet_blessing_panel.visible = false
	host.sheet_blessing_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bl_style := BlessingNoteStyleBox.new()
	bl_style.content_margin_left = 9
	bl_style.content_margin_right = 4
	bl_style.content_margin_top = 1
	bl_style.content_margin_bottom = 1
	UI.set_panel_style(host.sheet_blessing_panel, bl_style)
	content.add_child(host.sheet_blessing_panel)

	host.sheet_blessing_label = Label.new()
	host.sheet_blessing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.sheet_blessing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.sheet_blessing_label.theme_type_variation = "CaptionLabel"
	host.sheet_blessing_label.add_theme_font_size_override("font_size", 11)
	UI.set_ink(host.sheet_blessing_label, Color("8a551f"))
	host.sheet_blessing_panel.add_child(host.sheet_blessing_label)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.42, 0.34, 0.24, 0.16)
	content.add_child(rule)

	host.sheet_ledger_summary = Label.new()
	host.sheet_ledger_summary.visible = false
	host.sheet_ledger_summary.theme_type_variation = "CaptionLabel"
	host.sheet_ledger_summary.add_theme_font_size_override("font_size", 11)
	UI.set_ink(host.sheet_ledger_summary, INK_MUTED)
	content.add_child(host.sheet_ledger_summary)

	host.sheet_resource_grid = GridContainer.new()
	host.sheet_resource_grid.columns = 2
	host.sheet_resource_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.sheet_resource_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.sheet_resource_grid.add_theme_constant_override("h_separation", 8)
	host.sheet_resource_grid.add_theme_constant_override("v_separation", 6)
	content.add_child(host.sheet_resource_grid)

	host.sheet_empty_box = VBoxContainer.new()
	host.sheet_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	host.sheet_empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.sheet_empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(host.sheet_empty_box)

	host.sheet_empty_note = Label.new()
	host.sheet_empty_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.sheet_empty_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.sheet_empty_note.theme_type_variation = "CaptionLabel"
	host.sheet_empty_note.add_theme_font_size_override("font_size", 12)
	UI.set_ink(host.sheet_empty_note, INK_FAINT)
	host.sheet_empty_box.add_child(host.sheet_empty_note)


static func draw_ruled_ledger_grid(host: Control) -> void:
	var grid: GridContainer = host.get_node("Body/Cards/Month/Content/Grid")
	var s := grid.size
	if s.x < 60.0 or s.y < 60.0:
		return
	var cols := 6
	var rows := 5
	var rule_ink := Color(0.32, 0.25, 0.16, 0.11)
	var rule_fine := Color(0.32, 0.25, 0.16, 0.065)
	grid.draw_line(Vector2(6.0, 0.5), Vector2(s.x - 6.0, 0.5), Color(0.45, 0.28, 0.20, 0.18), 1.0)
	grid.draw_line(Vector2(6.0, s.y - 0.5), Vector2(s.x - 6.0, s.y - 0.5), Color(0.32, 0.25, 0.16, 0.12), 1.0)
	for r in range(1, rows):
		var y := roundf(s.y * float(r) / float(rows)) + 0.5
		grid.draw_line(Vector2(6.0, y), Vector2(s.x - 6.0, y), rule_ink, 1.0)
	for c in range(1, cols):
		var x := roundf(s.x * float(c) / float(cols)) + 0.5
		grid.draw_line(Vector2(x, 6.0), Vector2(x, s.y - 6.0), rule_fine, 1.0)
	# Subtle carved woodblock cross-ticks at the 20 interior ruling intersections
	var tick_col := Color(0.32, 0.25, 0.16, 0.16)
	for r in range(1, rows):
		var y := roundf(s.y * float(r) / float(rows)) + 0.5
		for c in range(1, cols):
			var x := roundf(s.x * float(c) / float(cols)) + 0.5
			grid.draw_line(Vector2(x - 2.5, y), Vector2(x + 2.5, y), tick_col, 1.0)
			grid.draw_line(Vector2(x, y - 2.5), Vector2(x, y + 2.5), tick_col, 1.0)


static func draw_day_cell_decor(host: Control, cell_index: int) -> void:
	if cell_index < 0 or cell_index >= host.dates.size() or cell_index >= host.cell_meta.size():
		return
	var meta: Dictionary = host.cell_meta[cell_index]
	if meta.is_empty():
		return
	var cell: Label = host.dates[cell_index]
	var day_num := int(meta.get("day_num", -1))
	var is_today := bool(meta.get("is_today", false))
	var is_forecast := bool(meta.get("is_forecast", false))
	var is_first_day := bool(meta.get("is_first_day", false))
	var has_yield := bool(meta.get("has_yield", false))
	var is_selected: bool = day_num == int(host.selected_day_num)
	var is_key_moon := bool(meta.get("is_key_moon", false))
	var cell_moon_phase := float(meta.get("moon_phase", 0.5))
	var occ_id := String(meta.get("occasion_id", ""))
	var occ_name := String(meta.get("occasion_name", ""))
	var occ_kind := String(meta.get("occasion_kind", ""))
	var occ_col := Color(String(meta.get("occasion_color", "9c3e2e")))
	var f: Font = Typography.CAPTION

	# Tier 2 Festival whisper-soft mineral watercolor glaze (6-7% wash — calm, zero sticker glare)
	if occ_kind == "festival" and not is_today:
		var wash_a := 0.055 if is_forecast else 0.068
		cell.draw_rect(Rect2(Vector2(1.0, 1.0), cell.size - Vector2(2.0, 2.0)), Color(occ_col.r, occ_col.g, occ_col.b, wash_a))

	if host.hovered_cell_index == cell_index and not is_today:
		cell.draw_rect(Rect2(Vector2(2.0, 2.0), cell.size - Vector2(4.0, 4.0)), Color(0.76, 0.60, 0.34, 0.08))
	elif is_selected and not is_today:
		cell.draw_rect(Rect2(Vector2(2.0, 2.0), cell.size - Vector2(4.0, 4.0)), Color(0.76, 0.54, 0.34, 0.065))

	var tag_pad_b := 12.0 if is_today else 9.0
	if is_key_moon:
		var moon_tex := UIIcons.moon_phase(cell_moon_phase, 10, false)
		var m_off_r := 20.0 if is_today else 18.0
		var m_off_t := 10.0 if is_today else 8.0
		cell.draw_texture_rect(moon_tex, Rect2(cell.size.x - m_off_r, m_off_t, 10.0, 10.0), false, Color(1.0, 1.0, 1.0, 0.80))
	if bool(meta.get("prayer_active", false)):
		var p_tex := UIIcons.teru_bozu(String(meta.get("prayer_mode", "")), 12)
		var p_off_r := (34.0 if is_key_moon else 20.0) if not is_today else (36.0 if is_key_moon else 22.0)
		var p_off_t := 9.0 if is_today else 7.0
		cell.draw_texture_rect(p_tex, Rect2(cell.size.x - p_off_r, p_off_t, 12.0, 12.0), false)

	var bdays: Array = meta.get("birthdays", [])
	if not bdays.is_empty():
		var bpos := birthday_dot_position(cell.size, meta)
		cell.draw_circle(bpos, 3.6, Color("e87a90", 0.90))
		cell.draw_circle(bpos, 1.4, Color("fae294"))

	# Distant >+7 cells show a whisper-soft 2x NEAREST suyari-gasumi cloud ribbon watermark (no per-cell temp clutter)
	var icon_cx := cell.size.x - 28.0
	var mid_y := cell.size.y * 0.5
	if bool(meta.get("is_distant", false)):
		var cloud_tex := AlmanacArt.distant_cloud_watermark_texture()
		cell.draw_texture_rect(cloud_tex, Rect2(floorf(icon_cx - 16.0), floorf(mid_y - 8.0), 32.0, 16.0), false, Color(1.0, 1.0, 1.0, 0.78))

	var is_today_festival := bool(meta.get("is_today_festival", false))
	AlmanacChrome.draw_calendar_tag(cell, meta.tag_text, meta.tag_icon, meta.tag_icon_bounds)

	# Today is a Major Festival: top-left numeral is cleanly replaced by the festival name + crisp 14x14 mini-emblem right beside it
	if is_today_festival:
		var f_disp: Font = Typography.DISPLAY
		var title_w := Typography.text_width(f_disp, occ_name, 15)
		var mini_tex := AlmanacArt.calendar_icon_texture(occ_id)
		var em_x := floorf(12.0 + title_w + 4.0)
		if em_x + 14.0 < cell.size.x - 20.0:
			cell.draw_texture_rect(mini_tex, Rect2(em_x, 11.0, 14.0, 14.0), false)

	# Bottom-left founding marker or single subtle harvest gold dot (full yield details stay on the left DaySheet)
	if is_first_day:
		Typography.draw_text(cell, f, Vector2(12.0 if is_today else 10.0, cell.size.y - tag_pad_b), GameText.camp_ui("almanac_page.draw_day_cell_decor"), 10, Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.80))
	elif has_yield:
		var dot_x := 15.0 if is_today else 13.0
		var dot_y := cell.size.y - (tag_pad_b + 3.0)
		cell.draw_circle(Vector2(dot_x, dot_y), 3.8, Color(0.72, 0.53, 0.24, 0.12), true, -1, true)
		cell.draw_circle(Vector2(dot_x, dot_y), 2.3, Color(GOLD_BRASS.r, GOLD_BRASS.g, GOLD_BRASS.b, 0.86), true, -1, true)


	# Selected day: refined 4-corner cinnabar reading brackets (朱批四角印)
	if is_selected and not is_today:
		var corner_col := Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.66)
		var m := 4.5
		var arm := 6.0
		var w := cell.size.x
		var h := cell.size.y
		cell.draw_line(Vector2(m, m + arm), Vector2(m, m), corner_col, 1.3)
		cell.draw_line(Vector2(m, m), Vector2(m + arm, m), corner_col, 1.3)
		cell.draw_line(Vector2(w - m - arm, m), Vector2(w - m, m), corner_col, 1.3)
		cell.draw_line(Vector2(w - m, m), Vector2(w - m, m + arm), corner_col, 1.3)
		cell.draw_line(Vector2(m, h - m - arm), Vector2(m, h - m), corner_col, 1.3)
		cell.draw_line(Vector2(m, h - m), Vector2(m + arm, h - m), corner_col, 1.3)
		cell.draw_line(Vector2(w - m - arm, h - m), Vector2(w - m, h - m), corner_col, 1.3)
		cell.draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - arm), corner_col, 1.3)


static func birthday_dot_position(cell_size: Vector2, meta: Dictionary) -> Vector2:
	var day_num := int(meta.get("day_num", 0))
	var is_today := bool(meta.get("is_today", false))
	var is_today_festival := bool(meta.get("is_today_festival", false))
	if not is_today_festival:
		var bx := 32.0 if int(Calendar.date_dict(day_num).day) >= 10 else 25.0
		var by := 13.0 if is_today else 11.0
		return Vector2(bx, by)
	var occ_name := String(meta.get("occasion_name", ""))
	var f_disp: Font = Typography.DISPLAY
	var title_w := Typography.text_width(f_disp, occ_name, 15) if f_disp != null else float(occ_name.length()) * 15.0
	var em_x := floorf(12.0 + title_w + 4.0)
	var fest_end_x := (em_x + 14.0) if (em_x + 14.0 < cell_size.x - 20.0) else (12.0 + title_w)
	var is_key_moon := bool(meta.get("is_key_moon", false))
	var has_prayer := bool(meta.get("prayer_active", false))
	var right_limit := cell_size.x - (40.0 if (has_prayer and is_key_moon) else (26.0 if (has_prayer or is_key_moon) else 10.0))
	if fest_end_x + 10.0 <= right_limit:
		return Vector2(fest_end_x + 6.0, 18.0)
	return Vector2(16.0, 32.0)


static func refresh_day_sheet(host: Control) -> void:
	if host.calendar == null or host.today.is_empty() or host.selected_day_num < 1:
		return
	var day_num: int = int(host.selected_day_num)
	var is_today: bool = day_num == int(host.today_day_num)
	var use_live_weather: bool = is_today and day_num == int(host._forecast_day())
	var is_forecast: bool = day_num > int(host.today_day_num) and day_num <= int(host.today_day_num) + FORECAST_DAYS
	var is_distant: bool = day_num > int(host.today_day_num) + FORECAST_DAYS
	var is_first_day := day_num == 1
	var cond: Dictionary = host.today if is_today else host.calendar.conditions(day_num, false)
	var d := Calendar.date_dict(day_num)
	var log_entry: Dictionary = host._day_log(day_num)

	var today_btn: Button = host.get_node("Body/Cards/Month/Content/Nav/Today")
	var on_today: bool = int(host.season_index) == int(host._today_season_index()) and int(host.selected_day_num) == int(host.today_day_num)
	today_btn.disabled = on_today
	today_btn.visible = not on_today

	if is_today:
		host.day_sheet_style.accent_color = VERMILION
		UI.set_copy(host.sheet_badge_label, GameText.camp_ui("almanac_forecast_view.apply_moment.day_tag"))
		UI.set_ink(host.sheet_badge_label, VERMILION)
		UI.set_ink(host.sheet_num_label, VERMILION)
	elif is_forecast:
		host.day_sheet_style.accent_color = FORECAST_INK
		UI.set_copy(host.sheet_badge_label, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_badge_label_text") % (day_num - host.today_day_num))
		UI.set_ink(host.sheet_badge_label, FORECAST_INK)
		UI.set_ink(host.sheet_num_label, FORECAST_INK)
	elif is_first_day:
		host.day_sheet_style.accent_color = Color("8c552b")
		UI.set_copy(host.sheet_badge_label, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_badge_label_text_2"))
		UI.set_ink(host.sheet_badge_label, Color("8c552b"))
		UI.set_ink(host.sheet_num_label, Color("7a4620"))
	elif is_distant:
		host.day_sheet_style.accent_color = INK_FAINT
		UI.set_copy(host.sheet_badge_label, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_badge_label_text_3"))
		UI.set_ink(host.sheet_badge_label, INK_FAINT)
		UI.set_ink(host.sheet_num_label, INK_MUTED)
	else:
		host.day_sheet_style.accent_color = INK_MUTED
		UI.set_copy(host.sheet_badge_label, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_badge_label_text_4"))
		UI.set_ink(host.sheet_badge_label, INK_MUTED)
		UI.set_ink(host.sheet_num_label, INK_DARK)
	host.get_node("Body/Cards/Details/DaySheet").queue_redraw()

	var season_idx := int(cond.season)
	var weather_idx := int(cond.weather)
	var term := Calendar.solar_term_at(day_num, season_idx)
	var term_name := String(term.name)
	var term_hint := String(term.hint)
	var day_fest_id := String(cond.get("festival_id", ""))
	var day_ev_id := String(cond.get("special_event_id", ""))
	var day_occ_name := String(cond.get("occasion_name", ""))

	UI.set_copy(host.sheet_header_label, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_header_label_text") % [
		term_name,
		(CopyFormat.META_SPACE + day_occ_name) if not day_occ_name.is_empty() else "",
	])
	UI.set_copy(host.sheet_num_label, str(int(d.day)))

	var day_moon := Calendar.moon_phase_at(day_num)
	if host.sheet_moon_icon != null and host.sheet_moon_label != null:
		host.sheet_moon_icon.texture = UIIcons.moon_phase(float(day_moon.phase), 13, false)
		UI.set_copy(host.sheet_moon_label, String(day_moon.name))

	if is_distant:
		host.sheet_weather_icon.visible = false
		UI.set_copy(host.sheet_weather_name, day_occ_name if not day_occ_name.is_empty() else GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_weather_name_text"))
		UI.set_copy(host.sheet_weather_sub, term_hint)
	else:
		host.sheet_weather_icon.visible = true
		host.sheet_weather_icon.weather = weather_idx
		host.sheet_weather_icon.bright = false
		UI.set_copy(host.sheet_weather_name, String(Calendar.WEATHERS[weather_idx].name))
		var bounds: Vector2 = host.calendar.daily_temperature_bounds(day_num, use_live_weather)
		var temp_str := (GameText.camp_ui("almanac_page.refresh_day_sheet.temp_str") % roundi(bounds.x)) if (use_live_weather and host.calendar.overrides.has("temperature")) else ("%d° ~ %d°C" % [roundi(bounds.x), roundi(bounds.y)])
		UI.set_copy(host.sheet_weather_sub, temp_str)

	var day_bdays := CampNpcStories.birthday_on_season_day(season_idx, int(d.day), 30)
	var bday_names: Array[String] = []
	for bd: Dictionary in day_bdays:
		bday_names.append(String(bd.get("name", "")))
	var bday_tail := (GameText.camp_ui("almanac_day_sheet.birthday_tail") % "、".join(bday_names)) if not bday_names.is_empty() else ""

	if host.sheet_blessing_panel != null:
		var bl_style := host.sheet_blessing_panel.get_theme_stylebox("panel") as BlessingNoteStyleBox
		if is_distant:
			var dist_parts: Array[String] = []
			if not day_occ_name.is_empty():
				dist_parts.append(day_occ_name)
			if not bday_tail.is_empty():
				dist_parts.append(bday_tail)
			var dist_txt := CopyFormat.join_meta(dist_parts)
			host.sheet_blessing_panel.visible = not dist_txt.is_empty()
			if not dist_txt.is_empty():
				UI.set_copy(host.sheet_blessing_label, dist_txt)
				host.sheet_blessing_label.visible = true
				if bl_style != null:
					bl_style.accent_color = Color("c95a72") if day_occ_name.is_empty() else Color("a87430")
		else:
			var bl := Calendar.climate_blessing_at(day_num, season_idx, weather_idx, float(host.hero_minute) if use_live_weather else 720.0, day_fest_id, day_ev_id)
			var bl_text := AlmanacChrome.blessing_text(bl)
			if not bday_tail.is_empty():
				bl_text = CopyFormat.meta(bl_text, bday_tail) if not bl_text.is_empty() else bday_tail
			UI.set_copy(host.sheet_blessing_label, bl_text)
			host.sheet_blessing_label.visible = not bl_text.is_empty()
			if bl_style != null:
				bl_style.accent_color = Color("a87430") if not bl_text.is_empty() else FORECAST_INK
				host.sheet_blessing_panel.queue_redraw()
			host.sheet_blessing_panel.visible = not bl_text.is_empty()

	for child in host.sheet_resource_grid.get_children():
		child.queue_free()

	var notes: Array[String] = []
	if day_num == host.season_best_day_num and int(log_entry.get("gold", 0)) > 0:
		notes.append(GameText.camp_ui("almanac_page.refresh_day_sheet"))
	var offline_s := int(log_entry.get("offline_s", 0))
	var battles := int(log_entry.get("battles", 0))
	if offline_s >= 60:
		notes.append(GameText.camp_ui("almanac_page.refresh_day_sheet_2") % maxi(1, roundi(float(offline_s) / 60.0)))
	elif offline_s > 0:
		notes.append(GameText.camp_ui("almanac_page.refresh_day_sheet_3") % offline_s)
	if battles > 0:
		notes.append(GameText.camp_ui("almanac_page.refresh_day_sheet_4") % battles)
	UI.set_copy(host.sheet_ledger_summary, CopyFormat.join_meta(notes))
	host.sheet_ledger_summary.visible = not notes.is_empty()

	var shown := 0
	for spec in UI.Resources.entries():
		var amount := int(log_entry.get(spec.key, 0))
		if amount <= 0:
			continue
		host.sheet_resource_grid.add_child(build_resource_chip(spec, amount))
		shown += 1

	host.sheet_resource_grid.visible = shown > 0
	host.sheet_empty_box.visible = shown == 0
	if shown == 0:
		if is_today:
			UI.set_copy(host.sheet_empty_note, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_empty_note_text"))
		elif is_forecast:
			UI.set_copy(host.sheet_empty_note, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_empty_note_text_2"))
		elif is_distant:
			UI.set_copy(host.sheet_empty_note, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_empty_note_text_3"))
		else:
			UI.set_copy(host.sheet_empty_note, GameText.camp_ui("almanac_page.refresh_day_sheet.sheet_empty_note_text_4"))


static func build_resource_chip(spec: Dictionary, amount: int) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UI.flat_box({
		"bg_color": Color(0.86, 0.81, 0.70, 0.14),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 6,
		"content_margin_right": 7,
		"content_margin_top": 3,
		"content_margin_bottom": 3,
	})
	UI.set_panel_style(chip, style)

	var row := HBoxContainer.new()
	UI.set_spacing(row, 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(row)

	var key := String(spec.key)
	row.add_child(UI.icon_rect(key, 18))

	var name_lbl := Label.new()
	UI.set_copy(name_lbl, String(spec.name))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.theme_type_variation = "CaptionLabel"
	name_lbl.add_theme_font_size_override("font_size", 12)
	UI.set_ink(name_lbl, INK_MUTED)
	row.add_child(name_lbl)

	var val_lbl := Label.new()
	UI.set_copy(val_lbl, "+%s" % UI.Resources.exact(amount))
	val_lbl.theme_type_variation = "BodyLabel"
	val_lbl.add_theme_font_size_override("font_size", 13)
	UI.set_ink(val_lbl, UI.Resources.color(key, &"paper"))
	row.add_child(val_lbl)
	return chip
