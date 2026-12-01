extends RefCounted
## Developer Almanac / climate calibration presenter for SettingsPage.
## Receives `page` by method argument only (zero cyclic strong references).

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const Chrome = preload("res://scripts/views/shared/settings_page_chrome.gd")


static func amount_text(channel: String, amount: int) -> String:
	return "%d °C" % amount if channel == "temperature" else "%d%%" % amount


static func connect_controls(page: Node) -> void:
	var almanac: Node = page.almanac
	var editor: Node = page.editor
	almanac.get_node("DaylightRow/Options").item_selected.connect(func(index: int):
		var mode: String = page.DAYLIGHT_MODES[clampi(index, 0, page.DAYLIGHT_MODES.size() - 1)]
		show_daylight_mode(page, mode)
		page.daylight_mode_chosen.emit(mode))

	page.season_options.add_item(GameText.settings_ui("settings_page.connect_controls"))
	page.weather_options.add_item(GameText.settings_ui("settings_page.connect_controls"))
	for title in Calendar.SEASONS:
		page.season_options.add_item(title)
	for forecast in Calendar.WEATHERS:
		page.weather_options.add_item(forecast.name)
	for options in [page.season_options, page.weather_options]:
		options.item_selected.connect(func(_index):
			if page.advanced_open:
				page.climate_chosen.emit(page.season_options.selected - 1, page.weather_options.selected - 1))
	page.direction_options.item_selected.connect(func(index):
		if page.advanced_open:
			page.atmosphere_chosen.emit("direction", null if index == 0 else index - 1))

	mount_occasion_preview_selector(page)

	for channel in ["wind", "rain", "snow", "temperature"]:
		var row: HBoxContainer = editor.get_node(String(channel).capitalize())
		var slider: HSlider = row.get_node("Slider")
		var auto_btn: Button = row.get_node("Auto")
		auto_btn.set_meta("ui_custom_audio", true)
		Chrome.style_auto_pill(auto_btn)
		page.amount_rows[channel] = row
		page._bind_vernier_slider_audio(slider, channel, 2.0 if channel == "temperature" else 5.0)
		slider.drag_started.connect(func(): page.dragging_amounts[channel] = false)
		slider.value_changed.connect(func(amount):
			UI.set_copy(row.get_node("Amount"), amount_text(channel, roundi(amount)))
			if not page.advanced_open:
				return
			if not page.dragging_amounts.has(channel):
				page.atmosphere_chosen.emit(channel, roundi(amount))
			elif channel == "temperature":
				page.dragging_amounts[channel] = true
				auto_btn.set_pressed_no_signal(false)
				page.temperature_previewed.emit(roundi(amount)))
		slider.drag_ended.connect(func(changed):
			var previewed: bool = page.dragging_amounts.get(channel, false)
			page.dragging_amounts.erase(channel)
			if (changed or previewed) and page.advanced_open:
				page.atmosphere_chosen.emit(channel, roundi(slider.value)))
		auto_btn.toggled.connect(func(automatic):
			if page.advanced_open:
				page._play_sound("wood")
				page.atmosphere_chosen.emit(channel, null if automatic else roundi(slider.value)))

	var apply_btn: Button = editor.get_node("DateRow/Apply")
	apply_btn.set_meta("ui_custom_audio", true)
	page.date_input.text_submitted.connect(func(_text): apply_date(page))
	apply_btn.pressed.connect(func(): apply_date(page))
	editor.get_node("EditorHeader/ResetClimateAuto").pressed.connect(func():
		page.climate_reset_requested.emit())


static func apply_date(page: Node) -> void:
	if not page.advanced_open:
		return
	var date := Calendar.parse_date(page.date_input.text)
	page.editor.get_node("Error").visible = date.is_empty()
	if not date.is_empty():
		page._play_sound("seal")
		page.date_chosen.emit(date)
	else:
		page._play_sound("locked_thud")


static func show_daylight_mode(page: Node, mode: String) -> void:
	var idx: int = page.DAYLIGHT_MODES.find(mode)
	if idx < 0:
		idx = 0
	var almanac: Node = page.almanac
	var opt: OptionButton = almanac.get_node_or_null("DaylightRow/Options")
	if opt != null:
		opt.select(idx)
	var cadence: Label = almanac.get_node_or_null("Summary/WeatherBadge/Box/Cadence")
	if cadence != null:
		var labels := [
			GameText.settings_ui("settings_page.daylight.cycle"),
			GameText.settings_ui("settings_page.daylight.realtime"),
			GameText.settings_ui("settings_page.daylight.day"),
			GameText.settings_ui("settings_page.daylight.night"),
		]
		UI.set_copy(cadence, String(labels[idx]))


static func show_conditions(page: Node, state: Dictionary, season: int, weather: int) -> void:
	page.displayed_date = String(state.date)
	page._last_season = int(state.season)
	page._last_weather = int(state.weather)
	var d := Calendar.date_dict(int(state.day))
	var term_name := String(state.get("solar_term_name", ""))
	var almanac: Node = page.almanac
	var summary: Node = almanac.get_node("Summary")
	var cal_date: Node = summary.get_node("Calendar/Date")
	var report: Node = summary.get_node("Report")
	UI.set_copy(cal_date.get_node("Month"), GameText.settings_ui("settings_page.show_conditions.text") % [int(d.year), Calendar.SEASONS[page._last_season]])
	UI.set_copy(cal_date.get_node("Day"), "%02d" % int(d.day))
	var cond_parts: PackedStringArray = []
	if not term_name.is_empty():
		cond_parts.append(term_name)
	var occ_name := String(state.get("occasion_name", ""))
	if not occ_name.is_empty():
		cond_parts.append(occ_name)
	cond_parts.append(String(Calendar.WEATHERS[page._last_weather].name))
	UI.set_copy(report.get_node("Conditions"), CopyFormat.join_meta(cond_parts))
	var blessing: Dictionary = state.get("blessing", {})
	var bl_lbl: Label = almanac.get_node("BlessingLine")
	var bl_title := String(blessing.get("title", ""))
	if not bl_title.is_empty():
		var bl_short := String(blessing.get("short", ""))
		UI.set_copy(bl_lbl, GameText.settings_ui("settings_page.show_conditions.bl_lbl_text") % [bl_title, bl_short] if not bl_short.is_empty() else (GameText.settings_ui("settings_page.show_conditions.bl_lbl_text_2") % bl_title))
		bl_lbl.visible = true
	else:
		bl_lbl.visible = false
	if is_instance_valid(page.weather_icon):
		page.weather_icon.weather = page._last_weather
	page.date_input.placeholder_text = GameText.settings_ui("settings_page.show_conditions.date_input_placeholder_text")
	UI.set_copy(page.editor.get_node("Error"), GameText.settings_ui("settings_page.show_conditions.text_2"))
	page.season_options.select(season + 1)
	page.weather_options.select(weather + 1)
	if is_instance_valid(page.folio_plate):
		page.folio_plate.sync_climate(page._last_season, page._last_weather, page._last_wind, page._last_temp, page._last_clock, page.thunder_switch.button_pressed, page._last_rain_norm, page._last_snow_norm)


static func show_atmosphere(page: Node, overrides: Dictionary, wind: float, rates: Vector2, temperature: float) -> void:
	page._last_wind = wind
	page._last_temp = temperature
	page._last_rain_norm = clampf(rates.x / Calendar.MAX_RAIN, 0.0, 1.0)
	page._last_snow_norm = clampf(rates.y / Calendar.MAX_SNOW, 0.0, 1.0)
	var auto_values := {
		"temperature": roundi(temperature),
		"wind": roundi(absf(wind) * 100),
		"rain": roundi(page._last_rain_norm * 100.0),
		"snow": roundi(page._last_snow_norm * 100.0),
	}
	var wind_text := GameText.settings_ui("settings_page.show_atmosphere.wind_text") if auto_values.wind == 0 else GameText.settings_ui("settings_page.show_atmosphere") % [GameText.settings_ui("settings_page.show_atmosphere_2") if wind < 0.0 else GameText.settings_ui("settings_page.show_atmosphere_3"), auto_values.wind]
	UI.set_copy(page.almanac.get_node("Summary/Report/Wind"), wind_text)
	page.direction_options.select(overrides.get("direction", -1) + 1)
	for channel in page.amount_rows:
		if page.dragging_amounts.has(channel):
			continue
		var row: HBoxContainer = page.amount_rows[channel]
		var amount: int = overrides.get(channel, auto_values[channel])
		row.get_node("Slider").set_value_no_signal(amount)
		UI.set_copy(row.get_node("Amount"), amount_text(channel, amount))
		var automatic: Button = row.get_node("Auto")
		automatic.set_pressed_no_signal(not overrides.has(channel))
	if is_instance_valid(page.folio_plate):
		page.folio_plate.sync_climate(page._last_season, page._last_weather, page._last_wind, page._last_temp, page._last_clock, page.thunder_switch.button_pressed, page._last_rain_norm, page._last_snow_norm)


static func show_time(page: Node, clock: String, temperature: float) -> void:
	page._last_clock = clock
	page._last_temp = temperature
	UI.set_copy(page.almanac.get_node("Summary/Report/DateTime"), GameText.settings_ui("settings_page.show_time.text") % [clock, snappedf(temperature, 0.1)])
	if is_instance_valid(page.folio_plate):
		page.folio_plate.sync_climate(page._last_season, page._last_weather, page._last_wind, page._last_temp, page._last_clock, page.thunder_switch.button_pressed, page._last_rain_norm, page._last_snow_norm)


static func mount_occasion_preview_selector(page: Node) -> void:
	var editor: Node = page.editor
	var choices := editor.get_node_or_null("Choices")
	if choices == null or page.occasion_options != null:
		return
	var row := HBoxContainer.new()
	row.name = "OccasionRow"
	row.add_theme_constant_override("separation", 8)
	var row_pad := MarginContainer.new()
	row_pad.name = "OccasionPad"
	row_pad.add_theme_constant_override("margin_left", 14)
	row_pad.add_theme_constant_override("margin_right", 14)
	row_pad.add_child(row)
	editor.add_child(row_pad)
	editor.move_child(row_pad, choices.get_index() + 1)

	var lbl := Label.new()
	UI.set_copy(lbl, GameText.settings_ui("settings_page.mount_occasion_preview_selector.lbl_text"))
	lbl.custom_minimum_size = Vector2(40, 28)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.theme_type_variation = &"WashiInkBodyLabel"
	row.add_child(lbl)

	var opt := OptionButton.new()
	opt.name = "Options"
	opt.custom_minimum_size = Vector2(204, 28)
	opt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Chrome.style_carved_option(page, opt)
	row.add_child(opt)
	page.occasion_options = opt

	var hint := Label.new()
	UI.set_copy(hint, GameText.settings_ui("settings_page.mount_occasion_preview_selector.hint_text"))
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.theme_type_variation = &"WashiCaptionMuted"
	row.add_child(hint)

	page._occasion_entries.clear()
	page._occasion_entries.append({"fest": "", "ev": ""})
	opt.add_item(GameText.settings_ui("settings_page.connect_controls"))
	for fspec: Dictionary in Calendar.FESTIVALS:
		page._occasion_entries.append({"fest": String(fspec.id), "ev": ""})
		opt.add_item(GameText.settings_ui("settings_page.mount_occasion_preview_selector") + String(fspec.name))
	for espec: Dictionary in Calendar.SPECIAL_EVENTS:
		page._occasion_entries.append({"fest": "", "ev": String(espec.id)})
		opt.add_item(GameText.settings_ui("settings_page.mount_occasion_preview_selector_2") + String(espec.name))
	opt.item_selected.connect(func(index: int):
		if page.advanced_open and index >= 0 and index < page._occasion_entries.size():
			var entry: Dictionary = page._occasion_entries[index]
			page.occasion_chosen.emit(String(entry.fest), String(entry.ev)))


static func show_occasion(page: Node, fest_override: String, ev_override: String) -> void:
	if page.occasion_options == null:
		return
	var target := 0
	for i in page._occasion_entries.size():
		var e: Dictionary = page._occasion_entries[i]
		if String(e.fest) == fest_override and String(e.ev) == ev_override:
			target = i
			break
	page.occasion_options.select(target)
