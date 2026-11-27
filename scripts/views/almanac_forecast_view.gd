class_name AlmanacForecastView
extends RefCounted
## Controller for the Almanac 7-Day Weather Forecast spread ("今朝观天" left folio + "未来七日天气" right folio).
## Owns forecast widget construction, 24h diurnal scrubbing, row locking/hovering, Teru Teru Bozu prayer UI,
## festival countdown, and instant Ukiyo-e Vista time-of-day preview without mutating the live camp clock.

const UI = preload("res://scripts/views/ui_theme.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const WeatherIcon = preload("res://scripts/views/weather_icon.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const AlmanacContract = preload("res://scripts/contracts/almanac_contract.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const Chrome = preload("res://scripts/views/almanac_chrome.gd")

const FORECAST_DAYS := AlmanacContract.FORECAST_DAYS

signal back_requested
signal jump_to_day_requested(day_num: int)
signal weather_prayer_toggled(mode: String)
signal sound_requested(kind: String)
signal quick_back_requested
signal quick_back_input(event: InputEvent)
signal footer_chronicle_input(event: InputEvent)
signal restore_live_vista_requested
signal footer_refresh_requested

var today_box: VBoxContainer
var temp_label: Label
var weather_icon: WeatherIcon
var weather_name: Label
var feels_label: Label
var curve_head_label: Label
var curve_hint_label: Label
var thermal_curve: AlmanacArt.AlmanacThermalCurve
var wind_val: Label
var hum_val: Label
var moon_icon: TextureRect
var moon_val: Label
var blessing_panel: PanelContainer
var blessing_label: Label
var phenology_label: Label

var week_box: VBoxContainer
var week_subtitle: Label
var rows_box: VBoxContainer
var rows: Array[AlmanacChrome.ForecastDayRow] = []
var teru_bozu_btn: Button
var back_btn: Button
var countdown_hit: HBoxContainer
var countdown_icon: TextureRect
var countdown_label: Label
var footer_label: Label

var selected_row := -1
var locked_row := 0
var hover_row := -1
var next_festival_day_num := -1
var countdown_hovered := false
var footer_hovered := false
var _was_curve_pinned := false
var _ctx_provider: Callable = Callable()


func mount(details: VBoxContainer, colophon_idx: int, month_panel: PanelContainer, ctx_provider: Callable) -> void:
	_ctx_provider = ctx_provider
	# 1. Left Folio: 今朝观天 (mounted inside Details right before Colophon)
	today_box = VBoxContainer.new()
	today_box.name = "ForecastTodayBox"
	today_box.visible = false
	today_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	today_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	today_box.add_theme_constant_override("separation", 9)
	details.add_child(today_box)
	details.move_child(today_box, colophon_idx)

	var top_rule := ColorRect.new()
	top_rule.custom_minimum_size = Vector2(0, 1)
	top_rule.color = Color(0.42, 0.34, 0.24, 0.18)
	today_box.add_child(top_rule)

	var live_row := HBoxContainer.new()
	live_row.add_theme_constant_override("separation", 10)
	live_row.alignment = BoxContainer.ALIGNMENT_CENTER
	today_box.add_child(live_row)

	temp_label = Label.new()
	temp_label.theme_type_variation = "DisplayLabel"
	temp_label.add_theme_font_size_override("font_size", 30)
	temp_label.add_theme_color_override("font_color", Chrome.INK_DARK)
	live_row.add_child(temp_label)

	var live_meta := VBoxContainer.new()
	live_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	live_meta.add_theme_constant_override("separation", 1)
	live_row.add_child(live_meta)

	var w_line := HBoxContainer.new()
	w_line.add_theme_constant_override("separation", 6)
	live_meta.add_child(w_line)

	weather_icon = WeatherIcon.new()
	weather_icon.custom_minimum_size = Vector2(20, 20)
	weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	weather_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_line.add_child(weather_icon)

	weather_name = Label.new()
	weather_name.theme_type_variation = "HeadingLabel"
	weather_name.add_theme_font_size_override("font_size", 16)
	weather_name.add_theme_color_override("font_color", Chrome.INK_DARK)
	w_line.add_child(weather_name)

	feels_label = Label.new()
	feels_label.theme_type_variation = "CaptionLabel"
	feels_label.add_theme_font_size_override("font_size", 11)
	feels_label.add_theme_color_override("font_color", Chrome.INK_MUTED)
	live_meta.add_child(feels_label)

	# Borderless hand-inked 24h diurnal curve drawn directly onto washi
	var curve_head_row := HBoxContainer.new()
	curve_head_row.add_theme_constant_override("separation", 6)
	today_box.add_child(curve_head_row)

	curve_head_label = Label.new()
	curve_head_label.text = "今日气温"
	curve_head_label.theme_type_variation = "CaptionLabel"
	curve_head_label.add_theme_font_size_override("font_size", 11)
	curve_head_label.add_theme_color_override("font_color", Chrome.INK_MUTED)
	curve_head_row.add_child(curve_head_label)

	curve_hint_label = Label.new()
	curve_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	curve_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	curve_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	curve_hint_label.text = "悬停预览 · 点击固定"
	curve_hint_label.theme_type_variation = "CaptionLabel"
	curve_hint_label.add_theme_font_size_override("font_size", 10)
	curve_hint_label.add_theme_color_override("font_color", Chrome.INK_FAINT)
	curve_head_row.add_child(curve_hint_label)

	thermal_curve = AlmanacArt.AlmanacThermalCurve.new()
	thermal_curve.name = "ForecastThermalCurve"
	thermal_curve.custom_minimum_size = Vector2(0, 124)
	thermal_curve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thermal_curve.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thermal_curve.gui_input.connect(func(ev: InputEvent): quick_back_input.emit(ev))
	thermal_curve.scrub_hour_changed.connect(func(_hr: int):
		sound_requested.emit(AlmanacContract.SOUND_CURVE_TICK))
	thermal_curve.scrub_changed.connect(_on_curve_scrub_changed)
	today_box.gui_input.connect(func(ev: InputEvent): quick_back_input.emit(ev))
	today_box.add_child(thermal_curve)

	var mid_rule := ColorRect.new()
	mid_rule.custom_minimum_size = Vector2(0, 1)
	mid_rule.color = Color(0.42, 0.34, 0.24, 0.14)
	today_box.add_child(mid_rule)

	# Restrained 3-column borderless weather readings (Wind / Humidity / 3D Moon — no hPa clutter)
	var metrics_row := HBoxContainer.new()
	metrics_row.add_theme_constant_override("separation", 10)
	today_box.add_child(metrics_row)

	wind_val = _add_metric_col(metrics_row, "风力")
	_add_v_sep(metrics_row)
	hum_val = _add_metric_col(metrics_row, "湿度")
	_add_v_sep(metrics_row)

	var moon_col := VBoxContainer.new()
	moon_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moon_col.add_theme_constant_override("separation", 2)
	metrics_row.add_child(moon_col)
	var moon_k := Label.new()
	moon_k.text = "月相"
	moon_k.theme_type_variation = "CaptionLabel"
	moon_k.add_theme_font_size_override("font_size", 11)
	moon_k.add_theme_color_override("font_color", Chrome.INK_FAINT)
	moon_col.add_child(moon_k)
	var moon_v_row := HBoxContainer.new()
	moon_v_row.add_theme_constant_override("separation", 4)
	moon_col.add_child(moon_v_row)
	moon_icon = UI.texture_rect(null, 12)
	moon_v_row.add_child(moon_icon)
	moon_val = Label.new()
	moon_val.theme_type_variation = "CaptionLabel"
	moon_val.add_theme_font_size_override("font_size", 11)
	moon_val.add_theme_color_override("font_color", Chrome.INK_DARK)
	moon_v_row.add_child(moon_val)

	blessing_panel = PanelContainer.new()
	blessing_panel.visible = false
	var fbl_st := Chrome.BlessingNoteStyleBox.new()
	fbl_st.content_margin_left = 9
	fbl_st.content_margin_right = 4
	fbl_st.content_margin_top = 1
	fbl_st.content_margin_bottom = 1
	blessing_panel.add_theme_stylebox_override("panel", fbl_st)
	today_box.add_child(blessing_panel)

	blessing_label = Label.new()
	blessing_label.theme_type_variation = "CaptionLabel"
	blessing_label.add_theme_font_size_override("font_size", 11)
	blessing_label.add_theme_color_override("font_color", Color("8a551f"))
	blessing_panel.add_child(blessing_label)

	phenology_label = Label.new()
	phenology_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phenology_label.theme_type_variation = "CaptionLabel"
	phenology_label.add_theme_font_size_override("font_size", 11)
	phenology_label.add_theme_constant_override("line_spacing", 4)
	phenology_label.add_theme_color_override("font_color", Chrome.INK_MUTED)
	today_box.add_child(phenology_label)

	# 2. Right Folio: 未来七日天气 (mounted inside Month alongside Content)
	week_box = VBoxContainer.new()
	week_box.name = "ForecastWeekBox"
	week_box.visible = false
	week_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	week_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	week_box.add_theme_constant_override("separation", 8)
	week_box.gui_input.connect(func(ev: InputEvent): quick_back_input.emit(ev))
	month_panel.add_child(week_box)

	var fc_nav := HBoxContainer.new()
	fc_nav.add_theme_constant_override("separation", 8)
	week_box.add_child(fc_nav)

	var fc_title := Label.new()
	fc_title.text = "未来七日天气"
	fc_title.theme_type_variation = "DisplayLabel"
	fc_title.add_theme_font_size_override("font_size", 22)
	fc_title.add_theme_color_override("font_color", Chrome.INK_DARK)
	fc_nav.add_child(fc_title)

	week_subtitle = Label.new()
	week_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	week_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	week_subtitle.theme_type_variation = "CaptionLabel"
	week_subtitle.add_theme_font_size_override("font_size", 11)
	week_subtitle.add_theme_color_override("font_color", Chrome.INK_MUTED)
	fc_nav.add_child(week_subtitle)

	teru_bozu_btn = Button.new()
	teru_bozu_btn.name = "TeruBozuBtn"
	teru_bozu_btn.set_meta("ui_custom_audio", true)
	teru_bozu_btn.text = "晴天娃娃"
	teru_bozu_btn.icon = AlmanacArt.teru_bozu_icon_texture("")
	teru_bozu_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	teru_bozu_btn.add_theme_constant_override("h_separation", 4)
	teru_bozu_btn.add_theme_constant_override("icon_max_width", 14)
	teru_bozu_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	teru_bozu_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	teru_bozu_btn.custom_minimum_size = Vector2(88, 30)
	Chrome.apply_craft_button(teru_bozu_btn, "wood_step", 8, 10, Chrome.INK_DARK, Chrome.VERMILION, Chrome.INK_DARK, Chrome.INK_FAINT)
	teru_bozu_btn.pressed.connect(_on_teru_bozu_pressed)
	fc_nav.add_child(teru_bozu_btn)

	back_btn = Button.new()
	back_btn.name = "ForecastBack"
	back_btn.set_meta("ui_custom_audio", true)
	back_btn.text = "← 返回月历"
	back_btn.tooltip_text = "返回月历（F / Esc）"
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.custom_minimum_size = Vector2(96, 30)
	Chrome.style_return_plaque(back_btn)
	back_btn.pressed.connect(func(): back_requested.emit())
	fc_nav.add_child(back_btn)

	var fc_head_rule := ColorRect.new()
	fc_head_rule.custom_minimum_size = Vector2(0, 1)
	fc_head_rule.color = Color(0.45, 0.28, 0.20, 0.22)
	week_box.add_child(fc_head_rule)

	rows_box = VBoxContainer.new()
	rows_box.name = "ForecastRows"
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_box.add_theme_constant_override("separation", 0)
	week_box.add_child(rows_box)

	for i in FORECAST_DAYS + 1:
		var row := Chrome.ForecastDayRow.new()
		row.row_index = i
		row.day_locked.connect(lock_row)
		row.day_double_clicked.connect(func(dn: int): jump_to_day_requested.emit(dn))
		row.row_hovered.connect(_on_row_hovered)
		row.right_clicked.connect(func(): quick_back_requested.emit())
		rows_box.add_child(row)
		rows.append(row)

	var fc_foot := HBoxContainer.new()
	fc_foot.custom_minimum_size = Vector2(0, 22)
	fc_foot.add_theme_constant_override("separation", 6)
	week_box.add_child(fc_foot)

	countdown_hit = HBoxContainer.new()
	countdown_hit.name = "FestivalCountdownHit"
	countdown_hit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	countdown_hit.add_theme_constant_override("separation", 6)
	countdown_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	countdown_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	countdown_hit.gui_input.connect(_on_countdown_input)
	countdown_hit.mouse_entered.connect(func():
		countdown_hovered = true
		countdown_hit.queue_redraw())
	countdown_hit.mouse_exited.connect(func():
		countdown_hovered = false
		countdown_hit.queue_redraw())
	countdown_hit.draw.connect(_draw_countdown_hover)
	fc_foot.add_child(countdown_hit)

	countdown_icon = UI.texture_rect(null, 14)
	countdown_hit.add_child(countdown_icon)

	countdown_label = Label.new()
	countdown_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_label.theme_type_variation = "CaptionLabel"
	countdown_label.add_theme_font_size_override("font_size", 11)
	countdown_label.add_theme_color_override("font_color", Chrome.INK_MUTED)
	countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_hit.add_child(countdown_label)

	footer_label = Label.new()
	footer_label.custom_minimum_size = Vector2(146, 22)
	footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer_label.theme_type_variation = "CaptionLabel"
	footer_label.add_theme_font_size_override("font_size", 11)
	footer_label.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	footer_label.mouse_filter = Control.MOUSE_FILTER_STOP
	footer_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	footer_label.gui_input.connect(func(ev: InputEvent): footer_chronicle_input.emit(ev))
	footer_label.draw.connect(func(): Chrome.draw_right_seal_for(footer_label, footer_hovered))
	footer_label.mouse_entered.connect(func():
		footer_hovered = true
		footer_label.queue_redraw())
	footer_label.mouse_exited.connect(func():
		footer_hovered = false
		footer_label.queue_redraw())
	fc_foot.add_child(footer_label)


func _ctx() -> Dictionary:
	return _ctx_provider.call() if _ctx_provider.is_valid() else {}


func _add_metric_col(parent: HBoxContainer, title: String) -> Label:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	parent.add_child(col)
	var k := Label.new()
	k.text = title
	k.theme_type_variation = "CaptionLabel"
	k.add_theme_font_size_override("font_size", 11)
	k.add_theme_color_override("font_color", Chrome.INK_FAINT)
	col.add_child(k)
	var v := Label.new()
	v.theme_type_variation = "CaptionLabel"
	v.add_theme_font_size_override("font_size", 11)
	v.add_theme_color_override("font_color", Chrome.INK_DARK)
	col.add_child(v)
	return v


func _add_v_sep(parent: HBoxContainer) -> void:
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1, 24)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.color = Color(0.42, 0.34, 0.24, 0.14)
	parent.add_child(sep)


func _on_teru_bozu_pressed() -> void:
	var ctx := _ctx()
	var calendar: Calendar = ctx.get("calendar")
	var today_day_num := int(ctx.get("today_day_num", 1))
	var prayer_valid := calendar != null and (calendar.prayer_target_day == today_day_num or calendar.prayer_target_day == today_day_num + 1)
	var cur := calendar.prayer_mode if prayer_valid else ""
	var next := AlmanacContract.PRAYER_SUNNY if cur.is_empty() else (AlmanacContract.PRAYER_RAINY if cur == AlmanacContract.PRAYER_SUNNY else AlmanacContract.PRAYER_NONE)
	weather_prayer_toggled.emit(next)


func active_row_idx() -> int:
	if hover_row >= 0 and hover_row <= FORECAST_DAYS:
		return hover_row
	return clampi(locked_row, 0, FORECAST_DAYS)


func is_preview_active(view_mode: String) -> bool:
	if view_mode != "forecast":
		return false
	if active_row_idx() > 0:
		return true
	return thermal_curve != null and (thermal_curve.scrub_active or thermal_curve.pinned)


func sync_row_locks() -> void:
	for i in rows.size():
		var is_lk := (i == locked_row)
		if rows[i].locked != is_lk:
			rows[i].locked = is_lk
			rows[i].queue_redraw()


func reset_for_calendar() -> void:
	locked_row = 0
	hover_row = -1
	set_selected_row(-1)
	sync_row_locks()
	if thermal_curve != null:
		thermal_curve.clear_scrub()
	_was_curve_pinned = false


func lock_row(row_idx: int, play_audio := true) -> void:
	var target := clampi(row_idx, 0, FORECAST_DAYS)
	var changed := target != locked_row
	locked_row = target
	hover_row = -1
	selected_row = target
	for i in rows.size():
		rows[i].keyboard_focused = (i == selected_row)
		rows[i].locked = (i == locked_row)
		rows[i].queue_redraw()
	if thermal_curve != null and (thermal_curve.pinned or thermal_curve.scrub_active):
		_was_curve_pinned = false
		thermal_curve.clear_scrub()
	if play_audio and changed:
		sound_requested.emit(AlmanacContract.SOUND_FOCUS_TICK)
	refresh_left_folio()


func _on_row_hovered(row_idx: int, entering: bool) -> void:
	var ctx := _ctx()
	if String(ctx.get("view_mode", "calendar")) != "forecast":
		return
	var next_hov := clampi(row_idx, 0, FORECAST_DAYS) if entering else -1
	if not entering and hover_row != row_idx:
		return
	if hover_row == next_hov:
		return
	hover_row = next_hov
	refresh_left_folio()


func _on_curve_scrub_changed(_active: bool, _minute: float, is_pinned: bool) -> void:
	if is_pinned != _was_curve_pinned:
		_was_curve_pinned = is_pinned
		sound_requested.emit(AlmanacContract.SOUND_SEAL if is_pinned else AlmanacContract.SOUND_INK_BRUSH)
	var ctx := _ctx()
	if String(ctx.get("view_mode", "calendar")) == "forecast":
		apply_moment()


func set_selected_row(idx: int, play_audio := false) -> void:
	var next_idx := clampi(idx, -1, rows.size() - 1)
	var changed := next_idx != selected_row
	selected_row = next_idx
	if next_idx >= 0:
		locked_row = next_idx
	for i in rows.size():
		var is_sel := i == selected_row
		var is_lk := i == locked_row
		if rows[i].keyboard_focused != is_sel or rows[i].locked != is_lk:
			rows[i].keyboard_focused = is_sel
			rows[i].locked = is_lk
			rows[i].queue_redraw()
	if play_audio and changed and selected_row >= 0:
		sound_requested.emit(AlmanacContract.SOUND_FOCUS_TICK)
	var ctx := _ctx()
	if String(ctx.get("view_mode", "calendar")) == "forecast" and next_idx >= 0:
		if thermal_curve != null and thermal_curve.pinned:
			_was_curve_pinned = false
			thermal_curve.clear_scrub()
		refresh_left_folio()


func _on_countdown_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT and next_festival_day_num >= 1:
		jump_to_day_requested.emit(next_festival_day_num)
		countdown_hit.get_viewport().set_input_as_handled()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		quick_back_requested.emit()
		countdown_hit.get_viewport().set_input_as_handled()


func _draw_countdown_hover() -> void:
	if countdown_hit == null or not countdown_hovered or next_festival_day_num < 1 or countdown_label == null or countdown_label.text.is_empty():
		return
	var end_x := minf(countdown_hit.size.x, countdown_label.position.x + countdown_label.size.x + 4.0)
	countdown_hit.draw_rect(Rect2(-2.0, 1.0, end_x + 4.0, countdown_hit.size.y - 2.0), Color(0.76, 0.60, 0.34, 0.14))
	countdown_hit.draw_line(Vector2(20.0, countdown_hit.size.y - 2.0), Vector2(end_x - 2.0, countdown_hit.size.y - 2.0), Color(Chrome.VERMILION.r, Chrome.VERMILION.g, Chrome.VERMILION.b, 0.36), 1.0)


static func format_clock_min(minute: float) -> String:
	var m := posmod(roundi(minute), 1440)
	return "%02d:%02d" % [m / 60, m % 60]


func refresh_left_folio() -> void:
	var ctx := _ctx()
	var calendar: Calendar = ctx.get("calendar")
	var today: Dictionary = ctx.get("today", {})
	if calendar == null or today.is_empty() or today_box == null:
		return
	var today_day_num := int(ctx.get("today_day_num", 1))
	var vista_season := int(ctx.get("vista_season", 0))
	var hero_minute := int(ctx.get("hero_minute", 720))
	var live_state: Dictionary = ctx.get("live_state", {})
	var live_weather := int(ctx.get("live_weather", 0))
	var live_temp := float(ctx.get("live_temp", 12.0))

	var off := active_row_idx()
	var dn := today_day_num + off
	var is_td := (off == 0)
	var cond: Dictionary = (live_state if not live_state.is_empty() else today) if is_td else calendar.conditions(dn, false)
	var s_idx := vista_season if is_td else int(cond.season)
	var w_idx := clampi(live_weather if is_td else int(cond.weather), 0, Calendar.WEATHERS.size() - 1)
	var sun := Calendar.sun_window_at(dn, s_idx)
	var sunrise_txt := String(cond.get("sunrise_text", String(sun.sunrise_text)))
	var sunset_txt := String(cond.get("sunset_text", String(sun.sunset_text)))

	var curve := PackedFloat32Array()
	curve.resize(25)
	var temp_pinned := is_td and calendar.overrides.has("temperature")
	for hr in 25:
		if temp_pinned:
			curve[hr] = float(calendar.overrides.temperature)
		else:
			var m_hr := minf(1439.0, float(hr * 60))
			var hr_wind := calendar.wind_at(dn, m_hr, is_td)
			curve[hr] = Calendar.temperature_at(s_idx, m_hr, dn, w_idx, hr_wind)

	var windows := Calendar.daily_phenomenon_windows(dn, s_idx, w_idx)
	thermal_curve.set_is_today(is_td)
	thermal_curve.set_data(curve, float(sun.sunrise), float(sun.sunset), float(hero_minute), live_temp, sunrise_txt, sunset_txt)
	thermal_curve.set_phenomena_windows(windows)

	apply_moment()


func apply_moment() -> void:
	var ctx := _ctx()
	var calendar: Calendar = ctx.get("calendar")
	var today: Dictionary = ctx.get("today", {})
	if calendar == null or today.is_empty() or today_box == null:
		return
	var today_day_num := int(ctx.get("today_day_num", 1))
	var vista_season := int(ctx.get("vista_season", 0))
	var hero_minute := int(ctx.get("hero_minute", 720))
	var live_state: Dictionary = ctx.get("live_state", {})
	var live_weather := int(ctx.get("live_weather", 0))
	var live_temp := float(ctx.get("live_temp", 12.0))
	var live_wind := float(ctx.get("live_wind", 0.0))
	var live_daylight: Vector3 = ctx.get("live_daylight", Vector3.ZERO)
	var vista_window = ctx.get("vista_window")
	var vista_scrub_badge: Control = ctx.get("vista_scrub_badge")

	var off := active_row_idx()
	var dn := today_day_num + off
	var is_td := (off == 0)
	var cond: Dictionary = (live_state if not live_state.is_empty() else today) if is_td else calendar.conditions(dn, false)
	var s_idx := vista_season if is_td else int(cond.season)
	var w_idx := clampi(live_weather if is_td else int(cond.weather), 0, Calendar.WEATHERS.size() - 1)
	var sun := Calendar.sun_window_at(dn, s_idx)
	var scrubbing := thermal_curve != null and thermal_curve.scrub_active and thermal_curve.scrub_minute >= 0.0
	var is_pinned := thermal_curve != null and thermal_curve.pinned
	var previewing := (not is_td) or scrubbing

	var pm := float(thermal_curve.scrub_minute) if scrubbing else float(hero_minute)
	var temp := live_temp if (is_td and not scrubbing) else thermal_curve.sample_temp_at_minute(pm)
	var wind := live_wind if (is_td and not scrubbing) else calendar.wind_at(dn, pm, is_td)
	var dl := live_daylight if (is_td and not scrubbing) else Calendar.daylight_at_minute(pm, float(sun.sunrise), float(sun.sunset))
	var cel := Calendar.celestial_at(dn, s_idx, pm)
	var phen := Calendar.phenomena_at(dn, s_idx, w_idx, pm, wind, temp, dl.x)
	var intra: Dictionary = phen.get("intraday", {})
	var moon := Calendar.moon_phase_at(dn)
	var term := Calendar.solar_term_at(dn, s_idx)
	var feels := Calendar.feels_like_at(temp, wind, w_idx)

	# 1. Left Folio readings synced to target day + moment
	temp_label.text = "%.1f°C" % temp
	weather_icon.weather = w_idx
	weather_icon.night = dl.x >= 0.5
	weather_name.text = String(Calendar.WEATHERS[w_idx].name)
	feels_label.text = "体感 %d°C · 白昼 %.1f 小时" % [roundi(feels), float(sun.daylight_hours)]

	var d := Calendar.date_dict(dn)
	var day_tag := "今日" if off == 0 else ("明日" if off == 1 else ("后日" if off == 2 else ("%s%d日" % [Chrome.SEASON_CHARS[s_idx], int(d.day)])))
	var clk_str := format_clock_min(pm)
	if curve_head_label != null:
		if is_pinned:
			curve_head_label.text = "%s %s · 已固定" % [day_tag, clk_str]
			curve_head_label.add_theme_color_override("font_color", Chrome.VERMILION)
		elif scrubbing:
			curve_head_label.text = "%s %s · 预览" % [day_tag, clk_str]
			curve_head_label.add_theme_color_override("font_color", Chrome.FORECAST_INK)
		elif not is_td:
			curve_head_label.text = "%s气温 · 预览" % day_tag
			curve_head_label.add_theme_color_override("font_color", Chrome.FORECAST_INK)
		else:
			curve_head_label.text = "今日气温"
			curve_head_label.add_theme_color_override("font_color", Chrome.INK_MUTED)
	if curve_hint_label != null:
		if is_pinned:
			curve_hint_label.text = "点击取消固定"
			curve_hint_label.add_theme_color_override("font_color", Chrome.INK_FAINT)
		else:
			var top_hint := ""
			var windows: Array[Dictionary] = thermal_curve.phenomena_windows if thermal_curve != null else []
			for win: Dictionary in windows:
				var nm := String(win.get("name", ""))
				if nm.is_empty():
					continue
				var s_m := float(win.get("start_min", 0.0))
				if s_m < 1.0:
					for w2: Dictionary in windows:
						if String(w2.get("name", "")) == nm and float(w2.get("start_min", 0.0)) > 720.0:
							s_m = float(w2.get("start_min", s_m))
							break
				top_hint = "%s %s" % [nm, format_clock_min(s_m)]
				break
			if top_hint.is_empty():
				curve_hint_label.text = "悬停预览 · 点击固定"
				curve_hint_label.add_theme_color_override("font_color", Chrome.INK_FAINT)
			else:
				curve_hint_label.text = top_hint
				curve_hint_label.add_theme_color_override("font_color", Chrome.FORECAST_INK)

	var strength := roundi(absf(wind) * 100.0)
	var wind_dir := "偏西" if wind < -0.02 else ("偏东" if wind > 0.02 else "无风")
	wind_val.text = "无风" if strength == 0 else "%s %d%%" % [wind_dir, strength]
	hum_val.text = "%d%%" % roundi(float(intra.get("humidity", 0.5)) * 100.0)
	moon_icon.texture = AlmanacArt.moon_phase_icon_texture(float(moon.phase), 12, false)
	moon_val.text = "%s" % String(moon.name)

	var fest_id := String(cond.get("festival_id", ""))
	var ev_id := String(cond.get("special_event_id", ""))
	var bl := Calendar.climate_blessing_at(dn, s_idx, w_idx, pm, fest_id, ev_id)
	var bl_title := String(bl.get("title", ""))
	var bl_short := String(bl.get("short", ""))
	if not bl_title.is_empty():
		blessing_label.text = "加成：%s · %s" % [bl_title, bl_short]
		blessing_panel.visible = true
	else:
		blessing_panel.visible = false

	var term_phen := String(term.get("phenology", String(term.hint)))
	var term_custom := String(term.get("custom", ""))
	phenology_label.text = "%s · %s" % [
		String(term.name),
		term_custom if not term_custom.is_empty() else String(term.hint),
	]
	phenology_label.tooltip_text = "%s：%s" % [String(term.name), term_phen]

	# 2. Live Ukiyo-e Vista Window instant time-of-day & forecast-day preview (zero clock mutation, zero floating box over art!)
	if vista_window != null:
		if not previewing:
			restore_live_vista_requested.emit()
		else:
			var w_spec: Dictionary = Calendar.WEATHERS[w_idx]
			var rates: Vector2 = Calendar.default_rates(w_idx)
			var storm_v: Vector3 = w_spec.get("storm", Vector3.ZERO) if w_spec.get("storm") is Vector3 else Vector3.ZERO
			var sky_v: Vector3 = w_spec.get("sky", Vector3.ZERO) if w_spec.get("sky") is Vector3 else Vector3.ZERO
			var sh_rate := float(intra.get("shower_strength", 0.0)) if w_idx == 1 else 0.0
			var p_rain := maxf(rates.x, sh_rate * 0.55)
			var p_snow := rates.y
			var p_hail := float(storm_v.y)
			var p_mist := clampf(float(sky_v.z) + float(intra.get("mist_boost", 0.0)), 0.0, 2.0)
			var p_frost := maxf(float(w_spec.get("frost", 0.0)), float(intra.get("frost_now", 0.0)))
			vista_window.set_state(
				s_idx,
				w_idx,
				dl,
				p_mist,
				wind,
				p_rain,
				p_snow,
				p_hail,
				p_frost,
				dn,
				pm,
				cel,
				phen,
				fest_id,
				ev_id,
				String(term.get("decor", ""))
			)

	# Keep Vista painting completely unobstructed; preview/pin state lives quietly in the curve header line above.
	if vista_scrub_badge != null:
		vista_scrub_badge.visible = false


func refresh_all() -> void:
	var ctx := _ctx()
	var calendar: Calendar = ctx.get("calendar")
	var today: Dictionary = ctx.get("today", {})
	if calendar == null or today.is_empty() or today_box == null:
		return
	var today_day_num := int(ctx.get("today_day_num", 1))
	var hero_minute := int(ctx.get("hero_minute", 720))
	var live_state: Dictionary = ctx.get("live_state", {})
	var state: Dictionary = live_state if not live_state.is_empty() else today
	var temp := float(ctx.get("live_temp", 12.0))

	refresh_left_folio()

	var td := Calendar.date_dict(today_day_num)
	week_subtitle.text = "第 %d 年 · %s" % [int(td.year), Calendar.SEASONS[int(td.season)]]
	if teru_bozu_btn != null:
		var prayer_valid := calendar.prayer_target_day == today_day_num or calendar.prayer_target_day == today_day_num + 1
		var p_mode := calendar.prayer_mode if prayer_valid else ""
		teru_bozu_btn.icon = AlmanacArt.teru_bozu_icon_texture(p_mode)
		match p_mode:
			"sunny":
				teru_bozu_btn.text = "祈晴中"
				teru_bozu_btn.add_theme_color_override("font_color", Chrome.VERMILION)
				teru_bozu_btn.tooltip_text = CopyCatalog.ALMANAC["teru_sunny_tip"]
			"rainy":
				teru_bozu_btn.text = "祈雨中"
				teru_bozu_btn.add_theme_color_override("font_color", Color("3b5d85"))
				teru_bozu_btn.tooltip_text = CopyCatalog.ALMANAC["teru_rainy_tip"]
			_:
				teru_bozu_btn.text = "晴天娃娃"
				teru_bozu_btn.add_theme_color_override("font_color", Chrome.INK_DARK)
				teru_bozu_btn.tooltip_text = CopyCatalog.ALMANAC["teru_idle_tip"]

	var row_entries: Array[Dictionary] = []
	var week_min := 999.0
	var week_max := -999.0
	var seen_phenoms := {}
	for off in range(FORECAST_DAYS + 1):
		var dn := today_day_num + off
		var is_td := off == 0
		var cond: Dictionary = today if is_td else calendar.conditions(dn, false)
		var d := Calendar.date_dict(dn)
		var s_idx := int(cond.season)
		var wid := int(cond.weather)
		var bounds := calendar.daily_temperature_bounds(dn, is_td)
		week_min = minf(week_min, bounds.x)
		week_max = maxf(week_max, bounds.y)

		var t_info := Calendar.solar_term_at(dn, s_idx)
		var m_info := Calendar.moon_phase_at(dn)
		var d_fest_id := String(cond.get("festival_id", ""))
		var d_ev_id := String(cond.get("special_event_id", ""))
		var d_occ_id := String(cond.get("occasion_id", ""))
		var d_occ_short := String(cond.get("occasion_short", ""))
		var d_occ_name := String(cond.get("occasion_name", ""))
		var d_occ_kind := String(cond.get("occasion_kind", ""))
		var fest_d: Dictionary = cond.get("festival", {})
		var ev_d: Dictionary = cond.get("special_event", {})
		var occ_col_hex := String(fest_d.get("color", ev_d.get("color", "9c3e2e")))

		var d_bl := Calendar.climate_blessing_at(dn, s_idx, wid, float(hero_minute) if is_td else 720.0, d_fest_id, d_ev_id)
		var d_ph := Calendar.phenomena_at(dn, s_idx, wid, float(hero_minute) if is_td else 720.0)
		var raw_bl_short := String(d_bl.get("short", ""))
		var raw_ph_tag := String(d_ph.get("highlight_tag", ""))
		var is_routine_bl := d_occ_short.is_empty() and (raw_bl_short == "金币 +10%" or raw_bl_short == "金币/木材 +10%")
		var bl_tag := ""
		if not raw_bl_short.is_empty() and (is_td or not is_routine_bl):
			bl_tag = ("%s · %s" % [d_occ_short, raw_bl_short]) if (d_occ_kind == "festival" and not d_occ_short.is_empty()) else raw_bl_short
		var ph_tag := ""
		if not raw_ph_tag.is_empty():
			if is_td or not seen_phenoms.has(raw_ph_tag):
				ph_tag = raw_ph_tag
				seen_phenoms[raw_ph_tag] = true

		var rel_lbl := "今日" if off == 0 else ("明日" if off == 1 else ("后日" if off == 2 else ("%s %d日" % [Chrome.SEASON_CHARS[s_idx], int(d.day)])))
		var spell_d: Dictionary = cond.get("synoptic_spell", {})
		var spell_id := String(cond.get("spell_id", ""))
		var spell_name := String(cond.get("spell_name", ""))
		var spell_short := String(cond.get("spell_short", ""))
		var spell_day := int(cond.get("spell_day", 0))
		var spell_dur := int(cond.get("spell_duration", 0))
		var spell_phase := String(cond.get("spell_phase", ""))
		var spell_col_hex := String(spell_d.get("color", "5c7a8a"))
		var prayer_act := bool(cond.get("prayer_active", false))
		var prayer_md := String(cond.get("prayer_mode", ""))

		var date_prefix := ("%s%d日 · " % [Chrome.SEASON_CHARS[s_idx], int(d.day)]) if off <= 2 else ""
		var sub_lbl := "%s%s" % [date_prefix, String(t_info.name)]
		if d_occ_kind == "event" and not d_occ_name.is_empty():
			sub_lbl = "%s%s" % [date_prefix, d_occ_name]
		elif not spell_id.is_empty() and spell_dur > 0:
			sub_lbl = "%s%s %d/%d" % [date_prefix, spell_short, spell_day, spell_dur]

		var spell_tip := ("\n连日天气：%s（%s · 第 %d/%d 天）" % [spell_name, spell_phase, spell_day, spell_dur]) if not spell_id.is_empty() else ""
		var prayer_tip := ("\n晴天娃娃：%s" % ("祈晴中" if prayer_md == "sunny" else "祈雨中")) if prayer_act else ""

		var entry := {
			"day_num": dn,
			"is_today": is_td,
			"rel_label": rel_lbl,
			"sub_label": sub_lbl,
			"weather": wid,
			"weather_name": String(Calendar.WEATHERS[clampi(wid, 0, Calendar.WEATHERS.size() - 1)].name),
			"t_low": bounds.x,
			"t_high": bounds.y,
			"moon_phase": float(m_info.phase),
			"is_key_moon": bool(m_info.is_key),
			"occasion_id": d_occ_id,
			"occasion_short": d_occ_short,
			"occasion_kind": d_occ_kind,
			"occasion_color": occ_col_hex,
			"spell_id": spell_id,
			"spell_short": spell_short,
			"spell_day": spell_day,
			"spell_duration": spell_dur,
			"spell_color": spell_col_hex,
			"prayer_active": prayer_act,
			"prayer_mode": prayer_md,
			"blessing_tag": bl_tag,
			"phenom_tag": ph_tag,
			"term_hint": String(t_info.hint),
			"tooltip": "%s · %s · %s\n%s  %.0f° ~ %.0f°C%s%s%s%s\n单击预览 · 双击切月历" % [
				Calendar.format_date(dn),
				String(t_info.name),
				String(m_info.name),
				String(Calendar.WEATHERS[clampi(wid, 0, Calendar.WEATHERS.size() - 1)].name),
				bounds.x,
				bounds.y,
				("\n加成：" + String(d_bl.get("title", "")) + "（" + String(d_bl.get("short", "")) + "）") if not String(d_bl.get("title", "")).is_empty() else "",
				("\n节庆：" + d_occ_name) if not d_occ_name.is_empty() else "",
				spell_tip,
				prayer_tip,
			],
		}
		if is_td:
			entry["live_temp"] = temp
		row_entries.append(entry)

	for i in mini(rows.size(), row_entries.size()):
		rows[i].set_row_data(row_entries[i], week_min, week_max)

	# 3. Upcoming Major Festival Countdown
	var next_fest_id := ""
	var next_fest_name := ""
	var next_fest_days := -1
	next_festival_day_num = -1
	for look in range(0, Calendar.DAYS_PER_YEAR + 1):
		var f_dict: Dictionary = state.get("festival", {}) if look == 0 else Calendar.camp_festival_at(today_day_num + look)
		if not f_dict.is_empty():
			next_fest_id = String(f_dict.get("id", ""))
			next_fest_name = String(f_dict.get("name", ""))
			next_fest_days = look
			next_festival_day_num = today_day_num + look
			break
	if not next_fest_id.is_empty():
		countdown_icon.texture = AlmanacArt.festival_mini_icon_texture(next_fest_id)
		countdown_icon.visible = true
		if next_fest_days == 0:
			countdown_label.text = "今日节日：%s" % next_fest_name
			countdown_label.add_theme_color_override("font_color", Chrome.VERMILION)
		else:
			countdown_label.text = "距「%s」还有 %d 天" % [next_fest_name, next_fest_days]
			countdown_label.add_theme_color_override("font_color", Chrome.INK_MUTED)
		if countdown_hit != null:
			countdown_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			countdown_hit.tooltip_text = "跳至月历「%s」（%s）" % [next_fest_name, Calendar.format_date(next_festival_day_num)]
	else:
		countdown_icon.visible = false
		countdown_label.text = ""
		if countdown_hit != null:
			countdown_hit.mouse_default_cursor_shape = Control.CURSOR_ARROW
			countdown_hit.tooltip_text = ""

	footer_refresh_requested.emit()
