extends ScrollContainer

signal page_turned(kind: String)
signal codex_chronicle_requested(sub_filter: String)
signal weather_prayer_toggled(mode: String)

const AlmanacContract = preload("res://scripts/contracts/almanac_contract.gd")
const CardRain = preload("res://scripts/views/almanac_rain.gd")
const CampDock = preload("res://scripts/views/camp_dock.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const WeatherIcon = preload("res://scripts/views/weather_icon.gd")
const SeasonIcon = preload("res://scripts/views/season_icon.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const AlmanacChrome = preload("res://scripts/views/almanac_chrome.gd")
const AlmanacChronicleOverlay = preload("res://scripts/views/almanac_chronicle_overlay.gd")
const AlmanacForecastView = preload("res://scripts/views/almanac_forecast_view.gd")
const BOOK_SHADER = preload("res://assets/ui/shaders/almanac_book.gdshader")

const FORECAST_DAYS := AlmanacContract.FORECAST_DAYS
const SEASON_INKS := AlmanacChrome.SEASON_INKS
const SEASON_TINTS := AlmanacChrome.SEASON_TINTS
const SEASON_CHARS := AlmanacChrome.SEASON_CHARS

const INK_DARK := AlmanacChrome.INK_DARK
const INK_MUTED := AlmanacChrome.INK_MUTED
const INK_FAINT := AlmanacChrome.INK_FAINT
const VERMILION := AlmanacChrome.VERMILION
const FORECAST_INK := AlmanacChrome.FORECAST_INK
const GOLD_BRASS := AlmanacChrome.GOLD_BRASS
const IVORY := AlmanacChrome.IVORY

const FolioStyleBox = AlmanacChrome.FolioStyleBox
const BlessingNoteStyleBox = AlmanacChrome.BlessingNoteStyleBox
const HankoSealStyleBox = AlmanacChrome.HankoSealStyleBox
const DayLeafStyleBox = AlmanacChrome.DayLeafStyleBox
const ForecastDayRow = AlmanacChrome.ForecastDayRow
const PageFlipOverlay = AlmanacChrome.PageFlipOverlay

var sky: ColorRect
var rain: CardRain
var calendar: Calendar
var today := {}
var today_day_num := 1
var selected_day_num := -1
var current_journey_day := 1
var first_play_date_text := ""
var daily_logs: Dictionary = {}
var season_index := 0
var view_mode := "calendar" # "calendar" | "forecast"

var dates: Array[Label] = []
var weather_icons: Array[WeatherIcon] = []
var cell_meta: Array[Dictionary] = []
var season_tabs: Array[PanelContainer] = []

var highlight: StyleBox
var tile: StyleBox
var forecast_tile: StyleBox
var muted_tile: StyleBox
var plain := StyleBoxEmpty.new()

var page_flip: PageFlipOverlay
var motion_enabled := true

var book_backdrop: ColorRect
var book_material: ShaderMaterial
var book_hardware: Control
var bookmark_hit: Control
var bookmark_hovered := false
var _bookmark_pull := 0.0
var _vista_cue_alpha := 0.0
var _spread_tween: Tween
var _folio_tween: Tween
var _sheet_tween: Tween
var _bookmark_tween: Tween
var _vista_cue_tween: Tween
var hovered_cell_index := -1
var _last_wheel_ms := 0

# Left Folio live Ukiyo-e Vista window & whisper-light sky corner readout
var vista_window: AlmanacArt.AlmanacVistaWindow
var vista_corner_scrim: Control
var vista_hover_cue: Control
var vista_hovered := false
var vista_weather_icon: WeatherIcon
var vista_temp_label: Label
var vista_cond_label: Label
var vista_preview_tag: Label
var vista_scrub_badge: PanelContainer
var vista_scrub_badge_label: Label
var vista_season := 0
var vista_moon_phase := 0.5
var hero_minute := 720
var _live_temp := 12.0
var _live_wind := 0.0
var _live_weather := 0
var _live_daylight := Vector3.ZERO
var _live_mist := 0.0
var _live_rain := 0.0
var _live_snow := 0.0
var _live_hail := 0.0
var _live_state := {}

# Left Folio minimalist 3-layer DaySheet & single-line Colophon (Calendar mode)
var day_sheet_style: DayLeafStyleBox
var sheet_header_label: Label
var sheet_badge_label: Label
var sheet_num_label: Label
var sheet_weather_icon: WeatherIcon
var sheet_weather_name: Label
var sheet_moon_icon: TextureRect
var sheet_moon_label: Label
var sheet_weather_sub: Label
var sheet_blessing_panel: PanelContainer
var sheet_blessing_row: HBoxContainer
var sheet_blessing_label: Label
var sheet_phenomenon_label: Label
var sheet_ledger_summary: Label
var sheet_resource_grid: GridContainer
var sheet_empty_box: VBoxContainer
var sheet_empty_note: Label
var colophon_label: Label

# Full-spread Forecast mode views (delegated to AlmanacForecastView; compatibility properties preserved)
var forecast_view: AlmanacForecastView
var forecast_toggle_btn: Button
var forecast_back_btn: Button
var teru_bozu_btn: Button
var forecast_today_box: VBoxContainer
var forecast_curve_head_label: Label
var forecast_thermal_curve: AlmanacArt.AlmanacThermalCurve
var forecast_week_box: VBoxContainer
var forecast_rows: Array[AlmanacChrome.ForecastDayRow] = []
var forecast_countdown_hit: HBoxContainer
var forecast_countdown_icon: TextureRect
var forecast_countdown_label: Label
var forecast_footer_label: Label
var forecast_selected_row: int:
	get:
		return forecast_view.selected_row if forecast_view != null else -1
	set(v):
		if forecast_view != null:
			forecast_view.selected_row = v
var forecast_locked_row: int:
	get:
		return forecast_view.locked_row if forecast_view != null else 0
	set(v):
		if forecast_view != null:
			forecast_view.locked_row = v
var forecast_curve_hint_label: Label:
	get:
		return forecast_view.curve_hint_label if forecast_view != null else null
var forecast_press_val: Label:
	get:
		return null
var forecast_blessing_label: Label:
	get:
		return forecast_view.blessing_label if forecast_view != null else null
var next_festival_day_num: int:
	get:
		return forecast_view.next_festival_day_num if forecast_view != null else -1
	set(v):
		if forecast_view != null:
			forecast_view.next_festival_day_num = v

# Climate chronicle state & backward-compatible in-place stamp overlay (delegated to AlmanacChronicleOverlay)
var climate_chronicle := AlmanacContract.normalize_chronicle({})
var chronicle_overlay: AlmanacChronicleOverlay
var chronicle_open := false
var chronicle_tab := "phenomena" # "phenomena" | "occasions"
var chronicle_header_label: Label
var chronicle_count_label: Label
var chronicle_tab_phenomena: Button
var chronicle_tab_occasions: Button
var chronicle_grid: GridContainer
var chronicle_terms_track: Control

var season_summary_label: Label
var season_summary_hovered := false
var footer_chronicle_hovered := false
var season_best_day_num := -1
var _last_rendered_logs_hash := 0
var _last_overrides_hash := 0


func _ready() -> void:
	# Pure full-canvas open thread-bound Japanese almanac spread resting on a walnut desk.
	var spread: HBoxContainer = $Body/Cards
	spread.resized.connect(_sync_book_surface)
	spread.sort_children.connect(_sync_book_surface)

	var left_edge := Control.new()
	left_edge.name = "LeftEdgePad"
	left_edge.custom_minimum_size = Vector2(36, 0)
	left_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(left_edge)
	spread.move_child(left_edge, 0)

	book_backdrop = ColorRect.new()
	book_backdrop.name = "BookShaderSurface"
	book_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_material = ShaderMaterial.new()
	book_material.shader = BOOK_SHADER
	book_backdrop.material = book_material
	left_edge.add_child(book_backdrop)

	book_hardware = Control.new()
	book_hardware.name = "BookHardware"
	book_hardware.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_hardware.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	book_hardware.draw.connect(_draw_book_hardware)
	left_edge.add_child(book_hardware)

	bookmark_hit = Control.new()
	bookmark_hit.name = "SilkBookmarkHit"
	bookmark_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	bookmark_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bookmark_hit.tooltip_text = "回到今日（T / Home）"
	bookmark_hit.gui_input.connect(_on_bookmark_input)
	bookmark_hit.mouse_entered.connect(_set_bookmark_hover.bind(true))
	bookmark_hit.mouse_exited.connect(_set_bookmark_hover.bind(false))
	left_edge.add_child(bookmark_hit)

	var spine_gutter := Control.new()
	spine_gutter.name = "SpineGutter"
	spine_gutter.custom_minimum_size = Vector2(38, 0)
	spine_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(spine_gutter)
	spread.move_child(spine_gutter, 2)

	var right_edge := Control.new()
	right_edge.name = "RightEdgePad"
	right_edge.custom_minimum_size = Vector2(36, 0)
	right_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(right_edge)

	var details: VBoxContainer = $Body/Cards/Details
	var top_pad := Control.new()
	top_pad.name = "TopPad"
	top_pad.custom_minimum_size = Vector2(0, 16)
	top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(top_pad)
	details.move_child(top_pad, 0)
	var bot_pad := Control.new()
	bot_pad.name = "BotPad"
	bot_pad.custom_minimum_size = Vector2(0, 18)
	bot_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(bot_pad)

	var month_pad := FolioStyleBox.new()
	month_pad.kind = "transparent"
	month_pad.content_margin_left = 4
	month_pad.content_margin_right = 4
	month_pad.content_margin_top = 24
	month_pad.content_margin_bottom = 26
	$Body/Cards/Month.add_theme_stylebox_override("panel", month_pad)
	$Body/Cards/Month.gui_input.connect(_on_month_wheel)

	_build_vista_window()
	_build_day_sheet()
	_build_forecast_views()

	colophon_label = $Body/Cards/Details/Colophon
	colophon_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	colophon_label.add_theme_color_override("font_color", INK_MUTED)
	colophon_label.draw.connect(_draw_colophon_rule)

	# Right folio header, precision-hit clickable chronicle footer, and anchored non-shifting nav buttons
	$Body/Cards/Month/Content/Nav/Title.add_theme_color_override("font_color", INK_DARK)
	var footer_lbl: Label = $Body/Cards/Month/Content/Footer
	footer_lbl.custom_minimum_size = Vector2(0, 22)
	footer_lbl.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	footer_lbl.draw.connect(_draw_footer_seal)
	footer_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	footer_lbl.mouse_default_cursor_shape = Control.CURSOR_ARROW
	footer_lbl.gui_input.connect(_on_calendar_footer_input)
	footer_lbl.mouse_exited.connect(func():
		if footer_chronicle_hovered:
			footer_chronicle_hovered = false
			footer_lbl.mouse_default_cursor_shape = Control.CURSOR_ARROW
			footer_lbl.queue_redraw())

	for button in $Body/Cards/Month/Content/Nav.get_children():
		if button is Button:
			_style_nav_button(button)
	$Body/Cards/Month/Content/Nav/Prev.custom_minimum_size = Vector2(32, 30)
	$Body/Cards/Month/Content/Nav/Next.custom_minimum_size = Vector2(32, 30)
	$Body/Cards/Month/Content/Nav/Today.custom_minimum_size = Vector2(62, 30)
	# Keep ‹ and › permanently anchored side-by-side: place contextual 回今日 BEFORE ‹ so ‹ › never shift!
	var nav_bar: HBoxContainer = $Body/Cards/Month/Content/Nav
	nav_bar.move_child($Body/Cards/Month/Content/Nav/Today, $Body/Cards/Month/Content/Nav/Prev.get_index())

	var grid: GridContainer = $Body/Cards/Month/Content/Grid
	grid.draw.connect(_draw_ruled_ledger_grid)
	grid.resized.connect(grid.queue_redraw)

	var tile_box := FolioStyleBox.new()
	tile_box.kind = "transparent"
	tile_box.content_margin_left = 10
	tile_box.content_margin_right = 6
	tile_box.content_margin_top = 7
	tile_box.content_margin_bottom = 5
	tile = tile_box

	var forecast_box := FolioStyleBox.new()
	forecast_box.kind = "watercolor_forecast"
	forecast_box.content_margin_left = 10
	forecast_box.content_margin_right = 6
	forecast_box.content_margin_top = 7
	forecast_box.content_margin_bottom = 5
	forecast_tile = forecast_box

	var muted_box := FolioStyleBox.new()
	muted_box.kind = "watercolor_veil"
	muted_box.content_margin_left = 10
	muted_box.content_margin_right = 6
	muted_box.content_margin_top = 7
	muted_box.content_margin_bottom = 5
	muted_tile = muted_box

	var seal_box := HankoSealStyleBox.new()
	seal_box.stamp_texture = AlmanacArt.hanko_today_texture()
	seal_box.content_margin_left = 12
	seal_box.content_margin_right = 8
	seal_box.content_margin_top = 9
	seal_box.content_margin_bottom = 6
	highlight = seal_box

	for season in Calendar.SEASONS.size():
		_add_season(season)
	for i in Calendar.DAYS_PER_SEASON:
		var cell := _cell()
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cell.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		cell.custom_minimum_size = Vector2(56, 56)
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.mouse_entered.connect(_on_day_hover.bind(cell, i, true))
		cell.mouse_exited.connect(_on_day_hover.bind(cell, i, false))
		cell.gui_input.connect(_on_day_input.bind(i))
		cell.draw.connect(_draw_day_cell_decor.bind(i))
		var icon := WeatherIcon.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		icon.offset_left = -46
		icon.offset_right = -16
		icon.offset_top = -19
		icon.offset_bottom = 11
		weather_icons.append(icon)
		cell.set_meta("ui_custom_audio", true)
		dates.append(cell)
		cell_meta.append({})

	page_flip = PageFlipOverlay.new()
	page_flip.top_level = true
	page_flip.z_index = 20
	page_flip.visible = visible
	add_child(page_flip)

	$Body/Cards/Month/Content/Nav/Prev.set_meta("ui_custom_audio", true)
	$Body/Cards/Month/Content/Nav/Next.set_meta("ui_custom_audio", true)
	$Body/Cards/Month/Content/Nav/Prev.pressed.connect(func():
		_browse(-4 if Input.is_key_pressed(KEY_SHIFT) else -1))
	$Body/Cards/Month/Content/Nav/Next.pressed.connect(func():
		_browse(4 if Input.is_key_pressed(KEY_SHIFT) else 1))
	$Body/Cards/Month/Content/Nav/Prev.tooltip_text = "上一季（Shift 跳年）"
	$Body/Cards/Month/Content/Nav/Next.tooltip_text = "下一季（Shift 跳年）"
	var today_btn: Button = $Body/Cards/Month/Content/Nav/Today
	today_btn.set_meta("ui_custom_audio", true)
	today_btn.text = "回今日"
	today_btn.tooltip_text = "回到今日（T / Home）"
	today_btn.pressed.connect(func(): show_today(true))

	var nav := $Body/Cards/Month/Content/Nav
	# Mount quiet seasonal harvest summary at bottom-left of Footer (balancing 岁时印录 on bottom-right & decluttering top Nav!)
	season_summary_label = Label.new()
	season_summary_label.name = "SeasonSummary"
	season_summary_label.theme_type_variation = "CaptionLabel"
	season_summary_label.add_theme_font_size_override("font_size", 11)
	season_summary_label.add_theme_color_override("font_color", INK_MUTED)
	season_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	season_summary_label.mouse_filter = Control.MOUSE_FILTER_STOP
	season_summary_label.gui_input.connect(_on_season_summary_input)
	var sum_style := StyleBoxFlat.new()
	sum_style.bg_color = Color(0.86, 0.80, 0.68, 0.0)
	sum_style.set_border_width_all(0)
	sum_style.set_corner_radius_all(3)
	sum_style.content_margin_left = 4
	sum_style.content_margin_right = 6
	sum_style.content_margin_top = 1
	sum_style.content_margin_bottom = 1
	season_summary_label.add_theme_stylebox_override("normal", sum_style)
	season_summary_label.mouse_entered.connect(func():
		season_summary_hovered = true
		sum_style.bg_color = Color(0.86, 0.80, 0.68, 0.24)
		season_summary_label.add_theme_color_override("font_color", INK_DARK)
		season_summary_label.queue_redraw())
	season_summary_label.mouse_exited.connect(func():
		season_summary_hovered = false
		sum_style.bg_color = Color(0.86, 0.80, 0.68, 0.0)
		season_summary_label.add_theme_color_override("font_color", INK_MUTED)
		season_summary_label.queue_redraw())
	footer_lbl.add_child(season_summary_label)
	season_summary_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	season_summary_label.offset_left = 2
	season_summary_label.offset_top = -10
	season_summary_label.offset_bottom = 10

	# Tactile celadon-glazed hinoki bookmark plaque to flip straight into the full 7-day Forecast spread
	forecast_toggle_btn = Button.new()
	forecast_toggle_btn.name = "ForecastToggle"
	forecast_toggle_btn.set_meta("ui_custom_audio", true)
	forecast_toggle_btn.text = "天气预报"
	forecast_toggle_btn.tooltip_text = "查看未来 7 天天气与气温曲线（F）"
	forecast_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	forecast_toggle_btn.custom_minimum_size = Vector2(88, 30)
	_style_forecast_pill(forecast_toggle_btn)
	forecast_toggle_btn.pressed.connect(func(): set_view_mode("forecast", true))
	nav.add_child(forecast_toggle_btn)

	_build_chronicle_overlay()

	resized.connect(_sync_page_flip_bounds)
	_sync_page_flip_bounds.call_deferred()
	_sync_book_surface.call_deferred()


func _build_vista_window() -> void:
	var frame: Control = $Body/Cards/Details/VistaFrame
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	frame.gui_input.connect(_on_vista_input)
	frame.mouse_entered.connect(_set_vista_hover.bind(true))
	frame.mouse_exited.connect(_set_vista_hover.bind(false))

	vista_window = AlmanacArt.AlmanacVistaWindow.new()
	vista_window.name = "VistaWindow"
	vista_window.mouse_filter = Control.MOUSE_FILTER_PASS
	vista_window.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	vista_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_child(vista_window)

	vista_hover_cue = Control.new()
	vista_hover_cue.name = "VistaHoverCue"
	vista_hover_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista_hover_cue.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	vista_hover_cue.offset_left = -126
	vista_hover_cue.offset_right = 0
	vista_hover_cue.offset_top = -26
	vista_hover_cue.offset_bottom = 0
	vista_hover_cue.draw.connect(_draw_vista_hover_cue)
	frame.add_child(vista_hover_cue)

	vista_scrub_badge = PanelContainer.new()
	vista_scrub_badge.name = "VistaScrubBadge"
	vista_scrub_badge.visible = false
	vista_scrub_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista_scrub_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	vista_scrub_badge.offset_left = 8
	vista_scrub_badge.offset_top = 8
	var scrub_sb := StyleBoxFlat.new()
	scrub_sb.bg_color = Color(0.11, 0.09, 0.07, 0.66)
	scrub_sb.set_border_width_all(0)
	scrub_sb.set_corner_radius_all(2)
	scrub_sb.content_margin_left = 7
	scrub_sb.content_margin_right = 7
	scrub_sb.content_margin_top = 2
	scrub_sb.content_margin_bottom = 2
	vista_scrub_badge.add_theme_stylebox_override("panel", scrub_sb)
	vista_scrub_badge_label = Label.new()
	vista_scrub_badge_label.theme_type_variation = "CaptionLabel"
	vista_scrub_badge_label.add_theme_font_size_override("font_size", 10)
	vista_scrub_badge_label.add_theme_color_override("font_color", Color("faf2df"))
	vista_scrub_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista_scrub_badge.add_child(vista_scrub_badge_label)
	frame.add_child(vista_scrub_badge)

	vista_corner_scrim = Control.new()
	vista_corner_scrim.name = "VistaCornerScrim"
	vista_corner_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista_corner_scrim.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	vista_corner_scrim.offset_left = -196
	vista_corner_scrim.offset_right = 0
	vista_corner_scrim.offset_top = 0
	vista_corner_scrim.offset_bottom = 44
	vista_corner_scrim.draw.connect(_draw_vista_corner_scrim)
	frame.add_child(vista_corner_scrim)

	var corner_row := HBoxContainer.new()
	corner_row.name = "VistaCornerRow"
	corner_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_row.alignment = BoxContainer.ALIGNMENT_END
	corner_row.add_theme_constant_override("separation", 5)
	corner_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	corner_row.offset_left = -190
	corner_row.offset_right = -10
	corner_row.offset_top = 7
	corner_row.offset_bottom = 33
	frame.add_child(corner_row)

	vista_preview_tag = Label.new()
	vista_preview_tag.name = "PreviewTag"
	vista_preview_tag.text = "预览"
	vista_preview_tag.visible = false
	vista_preview_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vista_preview_tag.theme_type_variation = "CaptionLabel"
	vista_preview_tag.add_theme_font_size_override("font_size", 11)
	vista_preview_tag.add_theme_color_override("font_color", Color("f4d48c"))
	vista_preview_tag.add_theme_color_override("font_shadow_color", Color(0.05, 0.06, 0.09, 0.65))
	vista_preview_tag.add_theme_constant_override("shadow_offset_x", 0)
	vista_preview_tag.add_theme_constant_override("shadow_offset_y", 1)
	vista_preview_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_row.add_child(vista_preview_tag)

	vista_weather_icon = WeatherIcon.new()
	vista_weather_icon.name = "VistaWeatherIcon"
	vista_weather_icon.custom_minimum_size = Vector2(16, 16)
	vista_weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vista_weather_icon.bright = true
	vista_weather_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_row.add_child(vista_weather_icon)

	vista_temp_label = Label.new()
	vista_temp_label.name = "VistaTemp"
	vista_temp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vista_temp_label.theme_type_variation = "DisplayLabel"
	vista_temp_label.add_theme_font_size_override("font_size", 17)
	vista_temp_label.add_theme_color_override("font_color", IVORY)
	vista_temp_label.add_theme_color_override("font_shadow_color", Color(0.06, 0.07, 0.10, 0.72))
	vista_temp_label.add_theme_constant_override("shadow_offset_x", 0)
	vista_temp_label.add_theme_constant_override("shadow_offset_y", 1)
	vista_temp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_row.add_child(vista_temp_label)

	vista_cond_label = Label.new()
	vista_cond_label.name = "VistaCond"
	vista_cond_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vista_cond_label.theme_type_variation = "CaptionLabel"
	vista_cond_label.add_theme_font_size_override("font_size", 12)
	vista_cond_label.add_theme_color_override("font_color", Color("f2e8d2"))
	vista_cond_label.add_theme_color_override("font_shadow_color", Color(0.06, 0.07, 0.10, 0.72))
	vista_cond_label.add_theme_constant_override("shadow_offset_x", 0)
	vista_cond_label.add_theme_constant_override("shadow_offset_y", 1)
	vista_cond_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner_row.add_child(vista_cond_label)


func _on_vista_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			set_view_mode("calendar" if view_mode == "forecast" else "forecast", true)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_handle_quick_back()
			get_viewport().set_input_as_handled()


func _draw_vista_hover_cue() -> void:
	if vista_hover_cue == null or _vista_cue_alpha <= 0.01:
		return
	var s := vista_hover_cue.size
	if s.x < 40.0 or s.y < 14.0:
		return
	var a := clampf(_vista_cue_alpha, 0.0, 1.0)
	var rise := (1.0 - a) * 2.0
	var f: Font = Typography.CAPTION
	var txt := "← 返回月历" if view_mode == "forecast" else "天气预报 ↗"
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var pad_x := 8.0
	var bw := tw + pad_x * 2.0
	var bx := s.x - bw - 6.0
	var by := s.y - 20.0 + rise
	vista_hover_cue.draw_rect(Rect2(bx, by, bw, 16.0), Color(0.08, 0.10, 0.14, 0.52 * a))
	vista_hover_cue.draw_string(f, Vector2(bx + pad_x, by + 11.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.965, 0.933, 0.863, a))


func _draw_vista_corner_scrim() -> void:
	if vista_corner_scrim == null:
		return
	var s := vista_corner_scrim.size
	if s.x < 20.0 or s.y < 10.0:
		return
	var top_l := Color(0.08, 0.10, 0.15, 0.0)
	var top_r := Color(0.08, 0.10, 0.15, 0.44)
	var bot_l := Color(0.08, 0.10, 0.15, 0.0)
	var bot_r := Color(0.08, 0.10, 0.15, 0.0)
	vista_corner_scrim.draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0.0), Vector2(s.x, s.y), Vector2(0.0, s.y)]),
		PackedColorArray([top_l, top_r, bot_r, bot_l])
	)


func _draw_colophon_rule() -> void:
	if colophon_label == null:
		return
	var s := colophon_label.size
	if s.x < 40.0:
		return
	colophon_label.draw_line(Vector2(0.0, 0.5), Vector2(s.x, 0.5), Color(0.42, 0.34, 0.24, 0.16), 1.0)


func _build_day_sheet() -> void:
	var sheet: PanelContainer = $Body/Cards/Details/DaySheet
	day_sheet_style = DayLeafStyleBox.new()
	day_sheet_style.content_margin_left = 10
	day_sheet_style.content_margin_right = 10
	day_sheet_style.content_margin_top = 10
	day_sheet_style.content_margin_bottom = 8
	sheet.add_theme_stylebox_override("panel", day_sheet_style)

	var content: VBoxContainer = $Body/Cards/Details/DaySheet/Content
	content.add_theme_constant_override("separation", 10)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	content.add_child(header_row)

	sheet_header_label = Label.new()
	sheet_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_header_label.theme_type_variation = "CaptionLabel"
	sheet_header_label.add_theme_font_size_override("font_size", 12)
	sheet_header_label.add_theme_color_override("font_color", INK_MUTED)
	header_row.add_child(sheet_header_label)

	sheet_badge_label = Label.new()
	sheet_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_badge_label.theme_type_variation = "CaptionLabel"
	sheet_badge_label.add_theme_font_size_override("font_size", 11)
	sheet_badge_label.add_theme_color_override("font_color", VERMILION)
	header_row.add_child(sheet_badge_label)

	var focal_row := HBoxContainer.new()
	focal_row.add_theme_constant_override("separation", 12)
	focal_row.custom_minimum_size = Vector2(0, 56)
	content.add_child(focal_row)

	sheet_num_label = Label.new()
	sheet_num_label.custom_minimum_size = Vector2(54, 0)
	sheet_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_num_label.theme_type_variation = "DisplayLabel"
	sheet_num_label.add_theme_font_size_override("font_size", 40)
	sheet_num_label.add_theme_color_override("font_color", VERMILION)
	focal_row.add_child(sheet_num_label)

	var v_rule := ColorRect.new()
	v_rule.custom_minimum_size = Vector2(1, 42)
	v_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v_rule.color = Color(0.42, 0.34, 0.24, 0.18)
	focal_row.add_child(v_rule)

	var weather_col := VBoxContainer.new()
	weather_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weather_col.alignment = BoxContainer.ALIGNMENT_CENTER
	weather_col.add_theme_constant_override("separation", 4)
	focal_row.add_child(weather_col)

	var weather_top := HBoxContainer.new()
	weather_top.add_theme_constant_override("separation", 6)
	weather_col.add_child(weather_top)

	sheet_weather_icon = WeatherIcon.new()
	sheet_weather_icon.custom_minimum_size = Vector2(20, 20)
	sheet_weather_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sheet_weather_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_top.add_child(sheet_weather_icon)

	sheet_weather_name = Label.new()
	sheet_weather_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_weather_name.theme_type_variation = "HeadingLabel"
	sheet_weather_name.add_theme_font_size_override("font_size", 16)
	sheet_weather_name.add_theme_color_override("font_color", INK_DARK)
	weather_top.add_child(sheet_weather_name)

	var moon_row := HBoxContainer.new()
	moon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	moon_row.add_theme_constant_override("separation", 4)
	weather_top.add_child(moon_row)

	sheet_moon_icon = UI.texture_rect(null, 13)
	moon_row.add_child(sheet_moon_icon)

	sheet_moon_label = Label.new()
	sheet_moon_label.theme_type_variation = "CaptionLabel"
	sheet_moon_label.add_theme_font_size_override("font_size", 11)
	sheet_moon_label.add_theme_color_override("font_color", INK_MUTED)
	sheet_moon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	moon_row.add_child(sheet_moon_label)

	sheet_weather_sub = Label.new()
	sheet_weather_sub.theme_type_variation = "CaptionLabel"
	sheet_weather_sub.add_theme_font_size_override("font_size", 12)
	sheet_weather_sub.add_theme_color_override("font_color", INK_MUTED)
	weather_col.add_child(sheet_weather_sub)

	sheet_blessing_panel = PanelContainer.new()
	sheet_blessing_panel.visible = false
	var bl_style := BlessingNoteStyleBox.new()
	bl_style.content_margin_left = 9
	bl_style.content_margin_right = 4
	bl_style.content_margin_top = 1
	bl_style.content_margin_bottom = 1
	sheet_blessing_panel.add_theme_stylebox_override("panel", bl_style)
	content.add_child(sheet_blessing_panel)

	sheet_blessing_row = HBoxContainer.new()
	sheet_blessing_row.add_theme_constant_override("separation", 6)
	sheet_blessing_panel.add_child(sheet_blessing_row)

	sheet_blessing_label = Label.new()
	sheet_blessing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_blessing_label.theme_type_variation = "CaptionLabel"
	sheet_blessing_label.add_theme_font_size_override("font_size", 11)
	sheet_blessing_label.add_theme_color_override("font_color", Color("8a551f"))
	sheet_blessing_row.add_child(sheet_blessing_label)

	sheet_phenomenon_label = Label.new()
	sheet_phenomenon_label.theme_type_variation = "CaptionLabel"
	sheet_phenomenon_label.add_theme_font_size_override("font_size", 11)
	sheet_phenomenon_label.add_theme_color_override("font_color", FORECAST_INK)
	sheet_blessing_row.add_child(sheet_phenomenon_label)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.42, 0.34, 0.24, 0.16)
	content.add_child(rule)

	var ledger_head := HBoxContainer.new()
	ledger_head.add_theme_constant_override("separation", 6)
	content.add_child(ledger_head)

	var ledger_title := Label.new()
	ledger_title.text = "当日产出"
	ledger_title.theme_type_variation = "SectionLabel"
	ledger_title.add_theme_font_size_override("font_size", 13)
	ledger_title.add_theme_color_override("font_color", INK_DARK)
	ledger_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_head.add_child(ledger_title)

	sheet_ledger_summary = Label.new()
	sheet_ledger_summary.theme_type_variation = "CaptionLabel"
	sheet_ledger_summary.add_theme_font_size_override("font_size", 11)
	sheet_ledger_summary.add_theme_color_override("font_color", INK_MUTED)
	ledger_head.add_child(sheet_ledger_summary)

	sheet_resource_grid = GridContainer.new()
	sheet_resource_grid.columns = 2
	sheet_resource_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_resource_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet_resource_grid.add_theme_constant_override("h_separation", 8)
	sheet_resource_grid.add_theme_constant_override("v_separation", 6)
	content.add_child(sheet_resource_grid)

	sheet_empty_box = VBoxContainer.new()
	sheet_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet_empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(sheet_empty_box)

	sheet_empty_note = Label.new()
	sheet_empty_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet_empty_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_empty_note.theme_type_variation = "CaptionLabel"
	sheet_empty_note.add_theme_font_size_override("font_size", 12)
	sheet_empty_note.add_theme_color_override("font_color", INK_FAINT)
	sheet_empty_box.add_child(sheet_empty_note)


func _forecast_context() -> Dictionary:
	return {
		"calendar": calendar,
		"today": today,
		"today_day_num": today_day_num,
		"vista_season": vista_season,
		"hero_minute": hero_minute,
		"live_state": _live_state,
		"live_weather": _live_weather,
		"live_temp": _live_temp,
		"live_wind": _live_wind,
		"live_daylight": _live_daylight,
		"vista_window": vista_window,
		"vista_scrub_badge": vista_scrub_badge,
		"vista_scrub_badge_label": vista_scrub_badge_label,
		"view_mode": view_mode,
	}


func _build_forecast_views() -> void:
	var details: VBoxContainer = $Body/Cards/Details
	var colophon_idx := $Body/Cards/Details/Colophon.get_index()
	var month_panel: PanelContainer = $Body/Cards/Month
	forecast_view = AlmanacForecastView.new()
	forecast_view.mount(details, colophon_idx, month_panel, _forecast_context)
	forecast_view.back_requested.connect(func(): set_view_mode("calendar", true))
	forecast_view.jump_to_day_requested.connect(_jump_from_forecast_to_day)
	forecast_view.weather_prayer_toggled.connect(func(mode: String): weather_prayer_toggled.emit(mode))
	forecast_view.sound_requested.connect(func(kind: String): page_turned.emit(kind))
	forecast_view.quick_back_requested.connect(_handle_quick_back)
	forecast_view.quick_back_input.connect(_on_quick_back_input)
	forecast_view.footer_chronicle_input.connect(_on_footer_chronicle_input)
	forecast_view.restore_live_vista_requested.connect(_restore_live_vista)
	forecast_view.footer_refresh_requested.connect(_refresh_footer_chronicle)
	forecast_today_box = forecast_view.today_box
	forecast_curve_head_label = forecast_view.curve_head_label
	forecast_thermal_curve = forecast_view.thermal_curve
	forecast_week_box = forecast_view.week_box
	forecast_rows = forecast_view.rows
	teru_bozu_btn = forecast_view.teru_bozu_btn
	forecast_back_btn = forecast_view.back_btn
	forecast_countdown_hit = forecast_view.countdown_hit
	forecast_countdown_icon = forecast_view.countdown_icon
	forecast_countdown_label = forecast_view.countdown_label
	forecast_footer_label = forecast_view.footer_label


func _apply_craft_button(button: Button, kind: String, pad_l: float, pad_r: float, col_normal: Color, col_hover: Color, col_pressed: Color, col_disabled: Color) -> void:
	AlmanacChrome.apply_craft_button(button, kind, pad_l, pad_r, col_normal, col_hover, col_pressed, col_disabled)


func _style_forecast_pill(button: Button) -> void:
	AlmanacChrome.style_forecast_pill(button)


func _style_return_plaque(button: Button) -> void:
	AlmanacChrome.style_return_plaque(button)


func set_view_mode(mode: String, animate := true) -> void:
	var next := "forecast" if mode == "forecast" else "calendar"
	if view_mode == next:
		if next == "forecast":
			_refresh_forecast_views()
		return
	var prev := view_mode
	view_mode = next
	var is_fc := view_mode == "forecast"
	set_chronicle_open(false)

	var vista_frame: Control = $Body/Cards/Details/VistaFrame
	vista_frame.custom_minimum_size = Vector2(0, 168 if is_fc else 208)
	if vista_corner_scrim != null:
		vista_corner_scrim.visible = not is_fc
	var corner_row := vista_frame.get_node_or_null("VistaCornerRow")
	if corner_row != null:
		corner_row.visible = not is_fc
	$Body/Cards/Details/DaySheet.visible = not is_fc
	if forecast_today_box != null:
		forecast_today_box.visible = is_fc
	$Body/Cards/Month/Content.visible = not is_fc
	if forecast_week_box != null:
		forecast_week_box.visible = is_fc
	if is_fc:
		if forecast_view != null:
			forecast_view.locked_row = clampi(forecast_view.locked_row, 0, FORECAST_DAYS)
			forecast_view.hover_row = -1
			forecast_view.sync_row_locks()
		_refresh_forecast_views()
	else:
		if forecast_view != null:
			forecast_view.reset_for_calendar()
		if vista_scrub_badge != null:
			vista_scrub_badge.visible = false
		_restore_live_vista()
	if vista_hover_cue != null:
		vista_hover_cue.queue_redraw()
	if animate and prev != view_mode:
		_trigger_month_flip(1 if is_fc else -1)
		_animate_folio_reveal(forecast_today_box if is_fc else $Body/Cards/Details/DaySheet)
		_nudge_bookmark(3.0)
		page_turned.emit(AlmanacContract.SOUND_MONTH)


func _is_forecast_preview_active() -> bool:
	return forecast_view != null and forecast_view.is_preview_active(view_mode)


func _lock_forecast_row(row_idx: int, play_audio := true) -> void:
	if forecast_view != null:
		forecast_view.lock_row(row_idx, play_audio)


func _restore_live_vista() -> void:
	if vista_window == null or calendar == null or today.is_empty():
		return
	var state: Dictionary = _live_state if not _live_state.is_empty() else today
	var w_idx := clampi(_live_weather, 0, Calendar.WEATHERS.size() - 1)
	var term := Calendar.solar_term_at(today_day_num, vista_season)
	var cel := Calendar.celestial_at(today_day_num, vista_season, float(hero_minute))
	var phen := Calendar.phenomena_at(today_day_num, vista_season, w_idx, float(hero_minute), _live_wind, _live_temp, _live_daylight.x)
	var intra: Dictionary = phen.get("intraday", {})
	var fest_id := String(state.get("festival_id", ""))
	var ev_id := String(state.get("special_event_id", ""))
	var term_decor := String(term.get("decor", ""))
	var frost_val := maxf(float(Calendar.WEATHERS[w_idx].get("frost", 0.0)), float(intra.get("frost_now", 0.0)))
	vista_window.set_state(
		vista_season,
		w_idx,
		_live_daylight,
		_live_mist,
		_live_wind,
		_live_rain,
		_live_snow,
		_live_hail,
		frost_val,
		today_day_num,
		float(hero_minute),
		cel,
		phen,
		fest_id,
		ev_id,
		term_decor
	)


func _set_forecast_selected_row(idx: int, play_audio := false) -> void:
	if forecast_view != null:
		forecast_view.set_selected_row(idx, play_audio)


func _jump_from_forecast_to_day(day_num: int) -> void:
	if calendar == null or day_num < 1:
		return
	var target := maxi(1, day_num)
	var target_season := (target - 1) / Calendar.DAYS_PER_SEASON
	season_index = target_season
	selected_day_num = target
	set_view_mode("calendar", true)
	_refresh_month()
	_refresh_day_sheet()


func _refresh_forecast_views() -> void:
	if forecast_view != null:
		forecast_view.refresh_all()


func _on_countdown_input(event: InputEvent) -> void:
	if forecast_view != null:
		forecast_view._on_countdown_input(event)

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or calendar == null or today.is_empty():
		return
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo or ke.ctrl_pressed or ke.alt_pressed or ke.meta_pressed:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return
	if handle_shortcut(ke):
		get_viewport().set_input_as_handled()


func handle_shortcut(ke: InputEventKey) -> bool:
	if not is_visible_in_tree() or calendar == null or today.is_empty():
		return false
	if ke.keycode == KEY_F:
		set_view_mode("calendar" if view_mode == "forecast" else "forecast", true)
		return true
	if view_mode == "forecast":
		match ke.keycode:
			KEY_DOWN, KEY_S:
				var next_r := 0 if forecast_selected_row < 0 else (forecast_selected_row + 1) % maxi(1, forecast_rows.size())
				_set_forecast_selected_row(next_r, true)
				return true
			KEY_UP, KEY_W:
				var prev_r := (forecast_rows.size() - 1) if forecast_selected_row < 0 else posmod(forecast_selected_row - 1, maxi(1, forecast_rows.size()))
				_set_forecast_selected_row(prev_r, true)
				return true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if forecast_selected_row >= 0 and forecast_selected_row < forecast_rows.size():
					var dn := int(forecast_rows[forecast_selected_row].data.get("day_num", -1))
					if dn >= 1:
						_jump_from_forecast_to_day(dn)
						return true
				return false
			KEY_LEFT, KEY_BACKSPACE:
				set_view_mode("calendar", true)
				return true
			KEY_HOME, KEY_T:
				show_today(true)
				return true
		return false
	match ke.keycode:
		KEY_LEFT, KEY_A:
			_step_selected_day(-1)
			return true
		KEY_RIGHT, KEY_D:
			_step_selected_day(1)
			return true
		KEY_UP, KEY_W:
			_step_selected_day(-6)
			return true
		KEY_DOWN, KEY_S:
			_step_selected_day(6)
			return true
		KEY_PAGEUP, KEY_Q:
			_browse(-4 if ke.shift_pressed else -1)
			return true
		KEY_PAGEDOWN, KEY_E:
			_browse(4 if ke.shift_pressed else 1)
			return true
		KEY_HOME, KEY_T:
			show_today()
			return true
	return false


func handle_escape() -> bool:
	if chronicle_open:
		set_chronicle_open(false)
		return true
	if view_mode == "forecast":
		if forecast_thermal_curve != null and forecast_thermal_curve.pinned:
			forecast_thermal_curve.unpin()
			return true
		if forecast_locked_row > 0:
			_lock_forecast_row(0, false)
			page_turned.emit(AlmanacContract.SOUND_INK_BRUSH)
			return true
		set_view_mode("calendar", true)
		return true
	return false


func set_chronicle_open(open: bool) -> void:
	chronicle_open = open
	if chronicle_overlay != null:
		chronicle_overlay.visible = open
		if open:
			_refresh_chronicle_overlay()


func _footer_seal_x(lbl: Label) -> float:
	if lbl == null or lbl.size.x < 96.0 or lbl.text.is_empty():
		return INF
	var tw := Typography.CAPTION.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var text_x := floorf(lbl.size.x - tw - 7.0)
	var seal_x := floorf(text_x - 17.0)
	return maxf(0.0, floorf(seal_x - 6.0))


func _on_calendar_footer_input(event: InputEvent) -> void:
	var footer_lbl: Label = $Body/Cards/Month/Content/Footer
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var in_seal: bool = mm.position.x >= _footer_seal_x(footer_lbl)
		if footer_chronicle_hovered != in_seal:
			footer_chronicle_hovered = in_seal
			footer_lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if in_seal else Control.CURSOR_ARROW
			footer_lbl.queue_redraw()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.position.x >= _footer_seal_x(footer_lbl):
			page_turned.emit(AlmanacContract.SOUND_INK_BRUSH)
			codex_chronicle_requested.emit("")
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_handle_quick_back()
			get_viewport().set_input_as_handled()


func _on_footer_chronicle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			page_turned.emit(AlmanacContract.SOUND_INK_BRUSH)
			codex_chronicle_requested.emit("")
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_handle_quick_back()
			get_viewport().set_input_as_handled()


func _on_quick_back_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if _handle_quick_back():
			get_viewport().set_input_as_handled()


func _handle_quick_back() -> bool:
	if chronicle_open:
		set_chronicle_open(false)
		return true
	if view_mode == "forecast":
		if forecast_thermal_curve != null and forecast_thermal_curve.pinned:
			forecast_thermal_curve.unpin()
			return true
		if forecast_locked_row > 0:
			_lock_forecast_row(0, false)
			page_turned.emit(AlmanacContract.SOUND_INK_BRUSH)
			return true
		set_view_mode("calendar", true)
		return true
	var on_today := season_index == _today_season_index() and selected_day_num == today_day_num
	if not on_today:
		show_today()
		return true
	return false


func _build_chronicle_overlay() -> void:
	var month_card: PanelContainer = $Body/Cards/Month
	chronicle_overlay = AlmanacChronicleOverlay.new()
	chronicle_overlay.tab_changed.connect(func(tab: String): chronicle_tab = tab)
	chronicle_overlay.codex_requested.connect(func(tab: String): codex_chronicle_requested.emit(tab))
	chronicle_overlay.close_requested.connect(func(): set_chronicle_open(false))
	chronicle_overlay.sound_requested.connect(func(kind: String): page_turned.emit(kind))
	month_card.add_child(chronicle_overlay)
	chronicle_header_label = chronicle_overlay.header_label
	chronicle_count_label = chronicle_overlay.count_label
	chronicle_tab_phenomena = chronicle_overlay.tab_phenomena
	chronicle_tab_occasions = chronicle_overlay.tab_occasions
	chronicle_grid = chronicle_overlay.grid
	chronicle_terms_track = chronicle_overlay.terms_track


func _refresh_chronicle_overlay() -> void:
	if chronicle_overlay != null:
		chronicle_overlay.refresh(climate_chronicle, chronicle_tab)


func _step_selected_day(delta_days: int) -> void:
	var base := selected_day_num if selected_day_num >= 1 else today_day_num
	var target := maxi(1, base + delta_days)
	if target == base:
		page_turned.emit(AlmanacContract.SOUND_BOUNDARY)
		return
	var target_season := (target - 1) / Calendar.DAYS_PER_SEASON
	var prev_season := season_index
	if target_season != season_index:
		season_index = target_season
		selected_day_num = target
		_refresh_month()
		_refresh_day_sheet()
		_trigger_month_flip(1 if season_index > prev_season else -1)
		_animate_sheet_settle()
		_nudge_bookmark(3.0)
		page_turned.emit(AlmanacContract.SOUND_MONTH)
	else:
		select_day(target, true)


func _on_month_wheel(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if _handle_quick_back():
			get_viewport().set_input_as_handled()
		return
	if view_mode != "calendar":
		return
	if mb.button_index != MOUSE_BUTTON_WHEEL_UP and mb.button_index != MOUSE_BUTTON_WHEEL_DOWN:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_wheel_ms < 220:
		return
	_last_wheel_ms = now_ms
	_browse(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)


func _on_bookmark_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		show_today()


func _on_season_summary_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if season_best_day_num >= 1:
		if selected_day_num == season_best_day_num:
			page_turned.emit(AlmanacContract.SOUND_INK_BRUSH)
		else:
			select_day(season_best_day_num, true)


func _sync_book_surface() -> void:
	var spread: HBoxContainer = $Body/Cards
	if book_backdrop == null or spread == null:
		return
	var s := spread.size
	if s.x < 40.0 or s.y < 40.0:
		return
	book_backdrop.position = Vector2.ZERO
	book_backdrop.size = s
	if book_hardware != null:
		book_hardware.position = Vector2.ZERO
		book_hardware.size = s
		book_hardware.queue_redraw()
	var spine_node: Control = spread.get_node_or_null("SpineGutter")
	var spine_x: float = (spine_node.position.x + spine_node.size.x * 0.5) if spine_node != null else (s.x * 0.36)
	if book_material != null:
		book_material.set_shader_parameter("surface_size", s)
		book_material.set_shader_parameter("spine_x_norm", clampf(spine_x / maxf(s.x, 1.0), 0.15, 0.85))
	if bookmark_hit != null:
		bookmark_hit.position = Vector2(spine_x - 10.0, s.y - 28.0)
		bookmark_hit.size = Vector2(20.0, 28.0)


func _style_nav_button(button: Button) -> void:
	AlmanacChrome.style_nav_button(button)


func _on_day_hover(cell: Label, cell_index: int, entered: bool) -> void:
	hovered_cell_index = cell_index if entered else (-1 if hovered_cell_index == cell_index else hovered_cell_index)
	if cell_index < dates.size():
		cell.queue_redraw()


func _on_day_input(event: InputEvent, cell_index: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_on_month_wheel(event)
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		if _handle_quick_back():
			get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	var first := season_index * Calendar.DAYS_PER_SEASON + 1
	var day_num := first + cell_index
	if mb.double_click and day_num >= today_day_num and day_num <= today_day_num + FORECAST_DAYS:
		set_view_mode("forecast", true)
		_set_forecast_selected_row(day_num - today_day_num)
		get_viewport().set_input_as_handled()
		return
	select_day(day_num, true)


func select_day(day_num: int, animate := true) -> void:
	if calendar == null or day_num < 1:
		return
	var target := maxi(1, day_num)
	if selected_day_num == target:
		return
	selected_day_num = target
	var today_btn: Button = $Body/Cards/Month/Content/Nav/Today
	var on_today := season_index == _today_season_index() and selected_day_num == today_day_num
	today_btn.disabled = on_today
	today_btn.visible = not on_today
	_refresh_day_sheet()
	for cell in dates:
		cell.queue_redraw()
	if animate:
		_trigger_day_flip()
		_animate_sheet_settle()
		page_turned.emit(AlmanacContract.SOUND_DAY)


func play_book_open() -> void:
	page_turned.emit(AlmanacContract.SOUND_BOOK_OPEN)
	if not motion_enabled or not is_visible_in_tree():
		return
	var spread: Control = $Body/Cards
	if _spread_tween != null and _spread_tween.is_valid():
		_spread_tween.kill()
	spread.modulate.a = 0.82
	_spread_tween = create_tween()
	_spread_tween.tween_property(spread, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_nudge_bookmark(4.8)


func _animate_folio_reveal(node: Control) -> void:
	if node == null or not motion_enabled or not is_visible_in_tree():
		if node != null:
			node.modulate.a = 1.0
		return
	if _folio_tween != null and _folio_tween.is_valid():
		_folio_tween.kill()
	node.modulate.a = 0.68
	_folio_tween = create_tween()
	_folio_tween.tween_property(node, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _animate_sheet_settle() -> void:
	var content: Control = $Body/Cards/Details/DaySheet/Content
	if content == null or not motion_enabled or not is_visible_in_tree():
		if content != null:
			content.modulate.a = 1.0
		return
	if _sheet_tween != null and _sheet_tween.is_valid():
		_sheet_tween.kill()
	content.modulate.a = 0.74
	_sheet_tween = create_tween()
	_sheet_tween.tween_property(content, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_bookmark_hover(hovered: bool) -> void:
	if bookmark_hovered == hovered:
		return
	bookmark_hovered = hovered
	var target := 4.5 if hovered else 0.0
	if not motion_enabled or not is_visible_in_tree():
		_bookmark_pull = target
		if book_hardware != null:
			book_hardware.queue_redraw()
		return
	if _bookmark_tween != null and _bookmark_tween.is_valid():
		_bookmark_tween.kill()
	_bookmark_tween = create_tween()
	_bookmark_tween.tween_method(_set_bookmark_pull_val, _bookmark_pull, target, 0.14 if hovered else 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _nudge_bookmark(peak_pull: float) -> void:
	var rest := 4.5 if bookmark_hovered else 0.0
	if not motion_enabled or not is_visible_in_tree():
		_bookmark_pull = rest
		if book_hardware != null:
			book_hardware.queue_redraw()
		return
	if _bookmark_tween != null and _bookmark_tween.is_valid():
		_bookmark_tween.kill()
	_bookmark_tween = create_tween()
	_bookmark_tween.tween_method(_set_bookmark_pull_val, _bookmark_pull, maxf(peak_pull, rest), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_bookmark_tween.tween_method(_set_bookmark_pull_val, maxf(peak_pull, rest), rest, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_bookmark_pull_val(val: float) -> void:
	_bookmark_pull = val
	if book_hardware != null:
		book_hardware.queue_redraw()


func _set_vista_hover(hovered: bool) -> void:
	if vista_hovered == hovered:
		return
	vista_hovered = hovered
	var target := 1.0 if hovered else 0.0
	if not motion_enabled or not is_visible_in_tree():
		_vista_cue_alpha = target
		if vista_hover_cue != null:
			vista_hover_cue.queue_redraw()
		return
	if _vista_cue_tween != null and _vista_cue_tween.is_valid():
		_vista_cue_tween.kill()
	_vista_cue_tween = create_tween()
	_vista_cue_tween.tween_method(_set_vista_cue_alpha_val, _vista_cue_alpha, target, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_vista_cue_alpha_val(val: float) -> void:
	_vista_cue_alpha = val
	if vista_hover_cue != null:
		vista_hover_cue.queue_redraw()


func _cancel_micro_tweens() -> void:
	for tw: Tween in [_spread_tween, _folio_tween, _sheet_tween, _bookmark_tween, _vista_cue_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	_spread_tween = null
	_folio_tween = null
	_sheet_tween = null
	_bookmark_tween = null
	_vista_cue_tween = null
	var spread := get_node_or_null("Body/Cards") as Control
	if spread != null:
		spread.modulate.a = 1.0
	var sheet := get_node_or_null("Body/Cards/Details/DaySheet") as Control
	if sheet != null:
		sheet.modulate.a = 1.0
	var sheet_content := get_node_or_null("Body/Cards/Details/DaySheet/Content") as Control
	if sheet_content != null:
		sheet_content.modulate.a = 1.0
	if forecast_today_box != null:
		forecast_today_box.modulate.a = 1.0
	_bookmark_pull = 4.5 if bookmark_hovered else 0.0
	if book_hardware != null:
		book_hardware.queue_redraw()
	_vista_cue_alpha = 1.0 if vista_hovered else 0.0
	if vista_hover_cue != null:
		vista_hover_cue.queue_redraw()


func _trigger_day_flip() -> void:
	if page_flip == null:
		return
	_sync_page_flip_bounds()
	var sheet: Control = $Body/Cards/Details/DaySheet
	var local_rect := Rect2(sheet.get_global_rect().position - page_flip.get_global_rect().position, sheet.size)
	page_flip.trigger("day_flip", local_rect, motion_enabled and is_visible_in_tree())


func _trigger_month_flip(direction: int) -> void:
	if page_flip == null:
		return
	_sync_page_flip_bounds()
	var month_panel: Control = $Body/Cards/Month
	var local_rect := Rect2(month_panel.get_global_rect().position - page_flip.get_global_rect().position, month_panel.size)
	page_flip.trigger("month_next" if direction >= 0 else "month_prev", local_rect, motion_enabled and is_visible_in_tree())


func _sync_page_flip_bounds() -> void:
	if page_flip == null:
		return
	var host := get_global_rect()
	page_flip.global_position = host.position
	page_flip.size = host.size


func hero_plaque_global_rect() -> Rect2:
	return Rect2()


func bind_window(background: ColorRect, foreground: CardRain, close_button: Button = null) -> void:
	sky = background
	rain = foreground
	rain.page = self
	rain.close_button = close_button
	var vista_frame: Control = $Body/Cards/Details/VistaFrame
	var primary_eaves: Array[Control] = [vista_frame, $Body/Cards/Details/DaySheet, $Body/Cards/Month]
	var roof_eaves: Array[Control] = [vista_frame, $Body/Cards/Month]
	if close_button != null:
		primary_eaves.append(close_button)
		roof_eaves.append(close_button)
	rain.eaves.assign(roof_eaves)
	rain.cards.assign(primary_eaves)
	for node in $Body/Cards/Month/Content/Nav.get_children():
		if node is Button:
			rain.cards.append(node)
	rain.cards.append_array(season_tabs)
	rain.cards.append_array(dates)
	sky.resized.connect(_resize_sky)
	visibility_changed.connect(_sync_weather_visibility)
	_resize_sky()
	_sync_weather_visibility()


func _sync_weather_visibility() -> void:
	if sky != null:
		sky.visible = visible
	if rain != null:
		rain.visible = visible
	if page_flip != null:
		page_flip.visible = visible
	if not visible:
		set_chronicle_open(false)
		set_view_mode("calendar", false)
		if page_flip != null:
			page_flip.cancel()
		_cancel_micro_tweens()


func _resize_sky() -> void:
	sky.material.set_shader_parameter("extent", sky.size)
	sky.get_node("Air").material.set_shader_parameter("extent", sky.size * 0.9)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if vista_window != null:
		vista_window.set_motion(enabled)
	if book_material != null:
		book_material.set_shader_parameter("motion_enabled", float(enabled))
	if not enabled:
		if page_flip != null:
			page_flip.cancel()
		_cancel_micro_tweens()
	if sky != null:
		sky.material.set_shader_parameter("motion_enabled", float(enabled))
		sky.get_node("Air").material.set_shader_parameter("motion_enabled", float(enabled))
		rain.set_motion_enabled(enabled)


func _add_season(season: int) -> void:
	var tab := PanelContainer.new()
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.mouse_filter = Control.MOUSE_FILTER_STOP
	tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tab.gui_input.connect(_on_season_tab_input.bind(season))
	$Body/Cards/Month/Content/Seasons.add_child(tab)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(row)
	var icon := SeasonIcon.new()
	icon.custom_minimum_size = Vector2(16, 16)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.season = season
	row.add_child(icon)
	var name_label := Label.new()
	name_label.text = Calendar.SEASONS[season]
	name_label.theme_type_variation = "CaptionLabel"
	name_label.add_theme_color_override("font_color", SEASON_INKS[season])
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var style := FolioStyleBox.new()
	style.kind = "season"
	style.accent_color = SEASON_INKS[season]
	style.content_margin_top = 5
	style.content_margin_bottom = 6
	style.content_margin_left = 10
	style.content_margin_right = 8
	tab.add_theme_stylebox_override("panel", style)
	tab.mouse_entered.connect(func():
		style.hovered = true
		tab.queue_redraw())
	tab.mouse_exited.connect(func():
		style.hovered = false
		tab.queue_redraw())
	season_tabs.append(tab)


func _on_season_tab_input(event: InputEvent, target_season: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		if _handle_quick_back():
			get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	var year_base := (season_index / Calendar.SEASONS_PER_YEAR) * Calendar.SEASONS_PER_YEAR
	var target_idx := year_base + clampi(target_season, 0, Calendar.SEASONS_PER_YEAR - 1)
	if target_idx == season_index:
		return
	var dir := 1 if target_idx > season_index else -1
	season_index = target_idx
	selected_day_num = _default_anchor_day_for_season(season_index)
	_refresh_month()
	_refresh_day_sheet()
	_trigger_month_flip(dir)
	_animate_sheet_settle()
	_nudge_bookmark(3.0)
	page_turned.emit(AlmanacContract.SOUND_MONTH)


func _cell() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.theme_type_variation = "DisplayLabel"
	label.add_theme_font_size_override("font_size", 18)
	$Body/Cards/Month/Content/Grid.add_child(label)
	return label


func present(dock: CampDock, clock: String, created_at: int, first_play_date := "", logs: Dictionary = {}, model_journey_day := 0, chronicle: Dictionary = {}) -> void:
	calendar = dock.calendar
	if not chronicle.is_empty():
		climate_chronicle = AlmanacContract.normalize_chronicle(chronicle)
	var state: Dictionary = dock.conditions
	var wind := dock.wind
	vista_season = int(state.season)
	hero_minute = _parse_clock_minute(clock)
	_live_temp = dock.temperature
	_live_wind = wind
	_live_weather = int(state.weather)
	_live_daylight = dock.daylight
	_live_mist = dock.weather.sky.z
	_live_rain = dock.weather.rates.x
	_live_snow = dock.weather.rates.y
	_live_hail = dock.weather.storm.y
	_live_state = state.duplicate()
	var new_today_num := maxi(1, int(state.day))
	vista_moon_phase = float(state.get("moon_phase", Calendar.moon_phase_at(new_today_num).phase))
	current_journey_day = model_journey_day if model_journey_day >= 1 else new_today_num
	first_play_date_text = first_play_date if not first_play_date.is_empty() else _date_from_unix(created_at)
	daily_logs = logs
	var logs_hash := hash(logs)
	if rain != null:
		rain.set_conditions(dock.weather.rates.x, wind)

	var ovr_hash := hash([calendar.overrides, calendar.prayer_mode, calendar.prayer_target_day])
	var changed: bool = today.get("date") != state.date or today_day_num != new_today_num
	var forecast_changed: bool = today.get("weather") != state.weather or today.get("season") != state.season or today.get("occasion_id", "") != String(state.get("occasion_id", ""))
	var logs_changed: bool = logs_hash != _last_rendered_logs_hash
	var ovr_changed: bool = ovr_hash != _last_overrides_hash
	_last_rendered_logs_hash = logs_hash
	_last_overrides_hash = ovr_hash

	if changed:
		var follow_today := today.is_empty() or season_index == _today_season_index()
		var follow_selected := selected_day_num < 0 or selected_day_num == today_day_num
		today_day_num = new_today_num
		today = Calendar.date_dict(today_day_num)
		today.date = String(state.date)
		today.day_num = today_day_num
		if follow_today:
			season_index = _today_season_index()
		if follow_selected:
			selected_day_num = today_day_num
	if changed or forecast_changed or logs_changed or ovr_changed:
		today.weather = int(state.weather)
		today.season = int(state.season)
		today.solar_term = int(state.get("solar_term", Calendar.solar_term_index(today_day_num, int(state.season))))
		today.solar_term_name = String(state.get("solar_term_name", Calendar.solar_term_at(today_day_num, int(state.season)).name))
		today.solar_term_hint = String(state.get("solar_term_hint", Calendar.solar_term_at(today_day_num, int(state.season)).hint))
		today.festival = state.get("festival", {})
		today.festival_id = String(state.get("festival_id", ""))
		today.festival_name = String(state.get("festival_name", ""))
		today.festival_short = String(state.get("festival_short", ""))
		today.special_event = state.get("special_event", {})
		today.special_event_id = String(state.get("special_event_id", ""))
		today.special_event_name = String(state.get("special_event_name", ""))
		today.special_event_short = String(state.get("special_event_short", ""))
		today.occasion_id = String(state.get("occasion_id", ""))
		today.occasion_name = String(state.get("occasion_name", ""))
		today.occasion_short = String(state.get("occasion_short", ""))
		today.occasion_kind = String(state.get("occasion_kind", ""))
		if selected_day_num < 0:
			selected_day_num = today_day_num
		_refresh_month()
		_refresh_day_sheet()
	else:
		_refresh_footer_chronicle()

	# Update live Ukiyo-e seasonal window + whisper-light corner live readout
	var weather_idx := int(state.weather)
	var term := Calendar.solar_term_at(today_day_num, vista_season)
	var cel := Calendar.celestial_at(today_day_num, vista_season, float(hero_minute))
	var phen := Calendar.phenomena_at(today_day_num, vista_season, weather_idx, float(hero_minute), wind, dock.temperature, dock.daylight.x)
	var intra: Dictionary = phen.get("intraday", {})
	var fest_id := String(state.get("festival_id", ""))
	var ev_id := String(state.get("special_event_id", ""))
	var term_decor := String(term.get("decor", ""))
	var frost_val := maxf(float(Calendar.WEATHERS[clampi(weather_idx, 0, Calendar.WEATHERS.size() - 1)].get("frost", 0.0)), float(intra.get("frost_now", 0.0)))
	if vista_window != null and not _is_forecast_preview_active():
		vista_window.set_state(
			vista_season,
			weather_idx,
			dock.daylight,
			dock.weather.sky.z,
			wind,
			dock.weather.rates.x,
			dock.weather.rates.y,
			dock.weather.storm.y,
			frost_val,
			today_day_num,
			float(hero_minute),
			cel,
			phen,
			fest_id,
			ev_id,
			term_decor
		)

	var is_dev_preview := today_day_num != current_journey_day
	var weather_name := String(Calendar.WEATHERS[clampi(weather_idx, 0, Calendar.WEATHERS.size() - 1)].name)
	if vista_weather_icon != null:
		vista_weather_icon.weather = weather_idx
		vista_weather_icon.night = dock.daylight.x >= 0.5
	if vista_temp_label != null:
		vista_temp_label.text = "%.1f°" % dock.temperature
	if vista_cond_label != null:
		vista_cond_label.text = "· %s" % weather_name
	if vista_preview_tag != null:
		vista_preview_tag.visible = is_dev_preview

	# Single-line quiet ink Colophon at bottom of Left Folio; full auxiliary meteorology on hover
	var live_moon := Calendar.moon_phase_at(today_day_num)
	var strength := roundi(absf(wind) * 100.0)
	var wind_dir := "偏西" if wind < -0.02 else ("偏东" if wind > 0.02 else "无风")
	var feels := Calendar.feels_like_at(dock.temperature, wind, weather_idx)
	var hum_pct := roundi(float(intra.get("humidity", 0.5)) * 100.0)
	var sunrise_txt := String(state.get("sunrise_text", "06:00"))
	var sunset_txt := String(state.get("sunset_text", "18:00"))
	var term_name := String(term.name)
	var occ_name := String(state.get("occasion_name", ""))

	var detail_tip := "%s · %s · %s\n风力 %s %d%%（%s）· 体感 %.1f°C · 湿度 %d%%\n日出 %s · 日落 %s%s" % [
		Calendar.format_date(today_day_num),
		term_name,
		String(live_moon.name),
		wind_dir,
		strength,
		_wind_tier(strength),
		feels,
		hum_pct,
		sunrise_txt,
		sunset_txt,
		("\n节庆：%s" % occ_name) if not occ_name.is_empty() else "",
	]
	if vista_window != null:
		vista_window.tooltip_text = detail_tip + "\n点击切换月历 / 预报（F）"
	if colophon_label != null:
		colophon_label.text = "%s · %s · 建营第 %d 天" % [
			clock,
			String(live_moon.name),
			current_journey_day,
		]
		colophon_label.tooltip_text = detail_tip

	if view_mode == "forecast":
		_refresh_forecast_views()


static func _date_from_unix(ts: int) -> String:
	var d := Time.get_date_dict_from_unix_time(ts)
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]


static func _parse_clock_minute(clock: String) -> int:
	var parts := clock.split(":")
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return clampi(int(parts[0]) * 60 + int(parts[1]), 0, 1439)
	return 720


static func _wind_tier(strength: int) -> String:
	if strength == 0:
		return "静风"
	if strength < 20:
		return "微风"
	if strength < 42:
		return "和风"
	if strength < 68:
		return "劲风"
	if strength < 88:
		return "疾风"
	return "烈风"


static func journey_day(created_at: int, now: int) -> int:
	return 1 + floori(maxi(0, now - created_at) / Calendar.CYCLE)


func _day_log(day_num: int) -> Dictionary:
	if day_num < 1:
		return {}
	var raw: Variant = daily_logs.get(str(day_num), {})
	return raw if raw is Dictionary else {}


func _has_logged_production(entry: Dictionary) -> bool:
	for key in UI.Resources.ORDER:
		if int(entry.get(key, 0)) > 0:
			return true
	return false


func _today_season_index() -> int:
	return maxi(0, (today_day_num - 1) / Calendar.DAYS_PER_SEASON)


func show_today(animate := true) -> void:
	var was_forecast := view_mode == "forecast"
	set_chronicle_open(false)
	if was_forecast:
		set_view_mode("calendar", false)
	if not today.is_empty():
		var prev_season := season_index
		var prev_day := selected_day_num
		season_index = _today_season_index()
		selected_day_num = today_day_num
		_refresh_month()
		_refresh_day_sheet()
		if animate:
			if was_forecast or prev_season != season_index:
				_trigger_month_flip(1 if season_index > prev_season else -1)
				_animate_folio_reveal($Body/Cards/Details/DaySheet)
				_nudge_bookmark(6.0)
				page_turned.emit(AlmanacContract.SOUND_SEAL)
			elif prev_day != selected_day_num and prev_day >= 1:
				_trigger_day_flip()
				_animate_sheet_settle()
				_nudge_bookmark(5.0)
				page_turned.emit(AlmanacContract.SOUND_SEAL)
			else:
				_nudge_bookmark(4.5)
				page_turned.emit(AlmanacContract.SOUND_INK_BRUSH)


func _default_anchor_day_for_season(target_season_idx: int) -> int:
	if target_season_idx == _today_season_index():
		return today_day_num
	var first := target_season_idx * Calendar.DAYS_PER_SEASON + 1
	var best_day := -1
	var best_gold := -1
	var first_fest_day := -1
	for i in Calendar.DAYS_PER_SEASON:
		var dn := first + i
		var entry := _day_log(dn)
		if _has_logged_production(entry):
			var g := int(entry.get("gold", 0))
			if g > best_gold:
				best_gold = g
				best_day = dn
		if first_fest_day < 0 and not Calendar.camp_festival_at(dn).is_empty():
			first_fest_day = dn
	if best_day >= 1:
		return best_day
	if first_fest_day >= 1:
		return first_fest_day
	return first


func _browse(change: int) -> void:
	var target := clampi(season_index + change, 0, 9999 * Calendar.SEASONS_PER_YEAR - 1)
	if target == season_index:
		page_turned.emit(AlmanacContract.SOUND_BOUNDARY)
		return
	season_index = target
	selected_day_num = _default_anchor_day_for_season(season_index)
	_refresh_month()
	_refresh_day_sheet()
	_trigger_month_flip(change)
	_animate_sheet_settle()
	_nudge_bookmark(3.0)
	page_turned.emit(AlmanacContract.SOUND_MONTH)


func _refresh_month() -> void:
	if calendar == null or today.is_empty():
		return
	var year := season_index / Calendar.SEASONS_PER_YEAR + 1
	var season := posmod(season_index, Calendar.SEASONS_PER_YEAR)
	var first := season_index * Calendar.DAYS_PER_SEASON + 1
	var forecast_end := today_day_num + FORECAST_DAYS

	for i in season_tabs.size():
		var style: FolioStyleBox = season_tabs[i].get_theme_stylebox("panel")
		var is_active := i == season
		style.active = is_active
		var warm_tab := Color("f7f0e0").lerp(SEASON_TINTS[i], 0.28)
		style.bg_color = warm_tab if is_active else Color(0.89, 0.84, 0.75, 0.32)
		style.accent_color = SEASON_INKS[i]
		season_tabs[i].modulate.a = 1.0 if is_active else 0.58
		season_tabs[i].queue_redraw()

	$Body/Cards/Month/Content/Nav/Title.text = "第 %d 年 · %s" % [year, Calendar.SEASONS[season]]
	$Body/Cards/Month/Content/Nav/Prev.disabled = season_index <= 0
	$Body/Cards/Month/Content/Nav/Next.disabled = season_index >= 9999 * Calendar.SEASONS_PER_YEAR - 1
	var on_today := season_index == _today_season_index() and selected_day_num == today_day_num
	var today_btn: Button = $Body/Cards/Month/Content/Nav/Today
	today_btn.disabled = on_today
	today_btn.visible = not on_today

	_refresh_footer_chronicle()

	var logged_days := 0
	var season_gold := 0
	var season_wood := 0
	var season_battles := 0
	var best_gold := 0
	season_best_day_num = -1

	for i in dates.size():
		var day := i + 1
		var day_num := first + i
		var cell := dates[i]
		cell.self_modulate = Color.WHITE
		cell.visible = true

		var is_today := day_num == today_day_num
		var is_forecast := day_num > today_day_num and day_num <= forecast_end
		var is_distant := day_num > forecast_end
		var is_first_day := day_num == 1
		var log_entry := _day_log(day_num)
		var has_yield := _has_logged_production(log_entry)
		var cond: Dictionary = today if is_today else calendar.conditions(day_num, false)
		var term := Calendar.solar_term_at(day_num, int(cond.season))
		var g_amt := int(log_entry.get("gold", 0))
		var w_amt := int(log_entry.get("wood", 0))
		if has_yield:
			logged_days += 1
			season_gold += g_amt
			season_wood += w_amt
			season_battles += int(log_entry.get("battles", 0))
			if g_amt > best_gold:
				best_gold = g_amt
				season_best_day_num = day_num

		var moon := Calendar.moon_phase_at(day_num)
		var fest_d: Dictionary = cond.get("festival", {})
		var ev_d: Dictionary = cond.get("special_event", {})
		var occ_short := String(cond.get("occasion_short", ""))
		var occ_name := String(cond.get("occasion_name", ""))
		var occ_kind := String(cond.get("occasion_kind", ""))
		var occ_col_hex := String(fest_d.get("color", ev_d.get("color", "9c3e2e")))
		var is_today_festival := is_today and occ_kind == "festival" and not occ_short.is_empty()

		cell.text = occ_short if is_today_festival else str(day)
		cell.add_theme_font_size_override("font_size", 15 if is_today_festival else 18)
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		weather_icons[i].weather = int(cond.weather)
		weather_icons[i].bright = false
		weather_icons[i].visible = not is_distant
		weather_icons[i].modulate.a = 0.92 if is_forecast else 1.0

		if is_today:
			cell.add_theme_stylebox_override("normal", highlight)
			cell.add_theme_color_override("font_color", VERMILION)
		elif is_forecast:
			cell.add_theme_stylebox_override("normal", forecast_tile)
			cell.add_theme_color_override("font_color", FORECAST_INK)
		elif is_distant:
			cell.add_theme_stylebox_override("normal", muted_tile)
			cell.add_theme_color_override("font_color", INK_FAINT)
		else:
			cell.add_theme_stylebox_override("normal", tile)
			cell.add_theme_color_override("font_color", INK_DARK)

		var temp_text := ""
		var bounds := Vector2.ZERO
		if not is_distant:
			bounds = calendar.daily_temperature_bounds(day_num, is_today)
			temp_text = ("%d°" % roundi(bounds.x)) if (is_today and calendar.overrides.has("temperature")) else ("%d°~%d°" % [roundi(bounds.x), roundi(bounds.y)])
		var yield_short := ""
		if has_yield:
			if g_amt > 0:
				yield_short = "+%s" % _format_compact(g_amt)
			elif w_amt > 0:
				yield_short = "+%s" % _format_compact(w_amt)
		cell_meta[i] = {
			"day_num": day_num,
			"is_today": is_today,
			"is_today_festival": is_today_festival,
			"is_forecast": is_forecast,
			"is_distant": is_distant,
			"is_first_day": is_first_day,
			"has_yield": has_yield,
			"yield_short": yield_short,
			"temp_text": temp_text,
			"season": int(cond.season),
			"term_name": String(term.name),
			"is_term_start": bool(term.is_first_day),
			"term_major": bool(term.get("major", false)),
			"moon_phase": float(moon.phase),
			"moon_name": String(moon.name),
			"is_key_moon": bool(moon.is_key),
			"occasion_id": String(cond.get("occasion_id", "")),
			"occasion_short": occ_short,
			"occasion_name": occ_name,
			"occasion_kind": occ_kind,
			"occasion_color": occ_col_hex,
			"spell_short": String(cond.get("spell_short", "")),
			"prayer_active": bool(cond.get("prayer_active", false)),
			"prayer_mode": String(cond.get("prayer_mode", "")),
		}
		var occ_tip := ("\n%s：%s" % ["节日" if occ_kind == "festival" else "事件", occ_name]) if not occ_name.is_empty() else ""
		var spell_name_c := String(cond.get("spell_name", ""))
		if not spell_name_c.is_empty():
			occ_tip += "\n连日天气：%s（%s %d/%d）" % [spell_name_c, String(cond.get("spell_phase", "")), int(cond.get("spell_day", 0)), int(cond.get("spell_duration", 0))]
		if bool(cond.get("prayer_active", false)):
			occ_tip += "\n晴天娃娃：已挂起（%s）" % ("祈晴" if String(cond.get("prayer_mode", "")) == "sunny" else "祈雨")
		if is_distant:
			cell.tooltip_text = "%s · %s · %s%s\n点击查看" % [Calendar.format_date(day_num), String(term.name), String(moon.name), occ_tip]
		else:
			cell.tooltip_text = "%s · %s · %s\n%s  %.0f° ~ %.0f°C%s" % [
				Calendar.format_date(day_num),
				String(term.name),
				String(moon.name),
				String(Calendar.WEATHERS[int(cond.weather)].name),
				bounds.x,
				bounds.y,
				occ_tip,
			]
		cell.queue_redraw()

	$Body/Cards/Month/Content/Grid.queue_redraw()

	if season_summary_label != null:
		if logged_days > 0:
			var parts: Array[String] = ["共 %d 天" % logged_days]
			if season_gold > 0:
				parts.append("金 +%s" % _format_number(season_gold))
			elif season_wood > 0:
				parts.append("木 +%s" % _format_number(season_wood))
			season_summary_label.text = " · ".join(parts)
			season_summary_label.visible = true
			season_summary_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if season_best_day_num >= 1 else Control.CURSOR_ARROW
			var best_hint := "\n产出最高：第 %d 天（金 +%s，点击查看）" % [int(Calendar.date_dict(season_best_day_num).day), _format_number(best_gold)] if season_best_day_num >= 1 else ""
			season_summary_label.tooltip_text = "本季产出汇总（共 %d 天）\n金币 +%s · 木材 +%s · 胜场 %d%s" % [
				logged_days, _format_number(season_gold), _format_number(season_wood), season_battles, best_hint,
			]
		else:
			season_summary_label.text = ""
			season_summary_label.visible = false
			season_summary_label.tooltip_text = ""


func _draw_ruled_ledger_grid() -> void:
	var grid: GridContainer = $Body/Cards/Month/Content/Grid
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


func _draw_day_cell_decor(cell_index: int) -> void:
	if cell_index < 0 or cell_index >= dates.size() or cell_index >= cell_meta.size():
		return
	var meta: Dictionary = cell_meta[cell_index]
	if meta.is_empty():
		return
	var cell := dates[cell_index]
	var day_num := int(meta.get("day_num", -1))
	var is_today := bool(meta.get("is_today", false))
	var is_forecast := bool(meta.get("is_forecast", false))
	var is_first_day := bool(meta.get("is_first_day", false))
	var has_yield := bool(meta.get("has_yield", false))
	var is_selected := day_num == selected_day_num
	var is_term_start := bool(meta.get("is_term_start", false))
	var term_name := String(meta.get("term_name", ""))
	var is_key_moon := bool(meta.get("is_key_moon", false))
	var cell_moon_phase := float(meta.get("moon_phase", 0.5))
	var occ_id := String(meta.get("occasion_id", ""))
	var occ_short := String(meta.get("occasion_short", ""))
	var occ_kind := String(meta.get("occasion_kind", ""))
	var occ_col := Color(String(meta.get("occasion_color", "9c3e2e")))
	var f: Font = Typography.CAPTION

	# Tier 2 Festival whisper-soft mineral watercolor glaze (6-7% wash — calm, zero sticker glare)
	if occ_kind == "festival" and not is_today:
		var wash_a := 0.055 if is_forecast else 0.068
		cell.draw_rect(Rect2(Vector2(1.0, 1.0), cell.size - Vector2(2.0, 2.0)), Color(occ_col.r, occ_col.g, occ_col.b, wash_a))

	if hovered_cell_index == cell_index and not is_today:
		cell.draw_rect(Rect2(Vector2(2.0, 2.0), cell.size - Vector2(4.0, 4.0)), Color(0.76, 0.60, 0.34, 0.08))
	elif is_selected and not is_today:
		cell.draw_rect(Rect2(Vector2(2.0, 2.0), cell.size - Vector2(4.0, 4.0)), Color(0.76, 0.54, 0.34, 0.065))

	var tag_pad_b := 12.0 if is_today else 9.0
	var tag_pad_r := 12.0 if is_today else 9.0
	if is_key_moon:
		var moon_tex := AlmanacArt.moon_phase_icon_texture(cell_moon_phase, 10, false)
		var m_off_r := 20.0 if is_today else 18.0
		var m_off_t := 10.0 if is_today else 8.0
		cell.draw_texture_rect(moon_tex, Rect2(cell.size.x - m_off_r, m_off_t, 10.0, 10.0), false, Color(1.0, 1.0, 1.0, 0.80))
	if bool(meta.get("prayer_active", false)):
		var p_tex := AlmanacArt.teru_bozu_icon_texture(String(meta.get("prayer_mode", "")))
		var p_off_r := (34.0 if is_key_moon else 20.0) if not is_today else (36.0 if is_key_moon else 22.0)
		var p_off_t := 9.0 if is_today else 7.0
		cell.draw_texture_rect(p_tex, Rect2(cell.size.x - p_off_r, p_off_t, 12.0, 12.0), false)

	# Center-right visual anchor: whisper-soft daily temperature beneath the 30x30 weather icon,
	# or a poetic 2x NEAREST suyari-gasumi cloud ribbon watermark on distant >+7 cells.
	var icon_cx := cell.size.x - 31.0
	var mid_y := cell.size.y * 0.5
	var temp_txt := String(meta.get("temp_text", ""))
	if not temp_txt.is_empty():
		var t_w := f.get_string_size(temp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var t_col := VERMILION.lerp(INK_DARK, 0.35) if is_today else (FORECAST_INK if is_forecast else INK_MUTED)
		t_col.a = 0.68 if is_today else 0.56
		cell.draw_string(f, Vector2(floorf(icon_cx - t_w * 0.5), floorf(mid_y + 23.0)), temp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, t_col)
	elif bool(meta.get("is_distant", false)):
		var cloud_tex := AlmanacArt.distant_cloud_watermark_texture()
		cell.draw_texture_rect(cloud_tex, Rect2(floorf(icon_cx - 16.0), floorf(mid_y - 8.0), 32.0, 16.0), false, Color(1.0, 1.0, 1.0, 0.78))

	# Compute right-side tag start so bottom-left yield readout never collides with festival stamps
	var is_today_festival := bool(meta.get("is_today_festival", false))
	var f_fest: Font = Typography.HEADING
	var right_tag_left := cell.size.x - 10.0
	if occ_kind == "festival" and not occ_short.is_empty() and not is_today_festival:
		var ow_est := f_fest.get_string_size(occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		right_tag_left = cell.size.x - ow_est - tag_pad_r - 20.0
	elif not occ_short.is_empty() and not is_today_festival:
		var ow_est := f.get_string_size(occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		right_tag_left = cell.size.x - ow_est - tag_pad_r - 10.0
	elif is_term_start and not term_name.is_empty():
		var tw_est := f.get_string_size(term_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		right_tag_left = cell.size.x - tw_est - tag_pad_r - 8.0

	# Today is a Major Festival: top-left numeral is cleanly replaced by the festival name + crisp 14x14 mini-emblem right beside it
	if is_today_festival:
		var f_disp: Font = Typography.DISPLAY
		var title_w := f_disp.get_string_size(occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var mini_tex := AlmanacArt.festival_mini_icon_texture(occ_id)
		var em_x := floorf(12.0 + title_w + 4.0)
		if em_x + 14.0 < cell.size.x - 20.0:
			cell.draw_texture_rect(mini_tex, Rect2(em_x, 11.0, 14.0, 14.0), false)

	# Bottom-left founding marker or harvest gold dot + whisper-soft compact yield readout (+1.2k)
	if is_first_day:
		cell.draw_string(f, Vector2(12.0 if is_today else 10.0, cell.size.y - tag_pad_b), "始", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.80))
	elif has_yield:
		var dot_x := 15.0 if is_today else 13.0
		var dot_y := cell.size.y - (tag_pad_b + 3.0)
		cell.draw_circle(Vector2(dot_x, dot_y), 3.8, Color(0.72, 0.53, 0.24, 0.12), true, -1, true)
		cell.draw_circle(Vector2(dot_x, dot_y), 2.3, Color(GOLD_BRASS.r, GOLD_BRASS.g, GOLD_BRASS.b, 0.86), true, -1, true)
		var y_txt := String(meta.get("yield_short", ""))
		if not y_txt.is_empty():
			var yw := f.get_string_size(y_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			if dot_x + 6.0 + yw < right_tag_left - 3.0:
				var y_col := GOLD_BRASS.darkened(0.14)
				y_col.a = 0.74
				cell.draw_string(f, Vector2(dot_x + 5.5, cell.size.y - tag_pad_b), y_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, y_col)

	# Bottom-right 4-tier festival / special event / solar-term marks (restrained mineral ink, zero opaque sticker blocks!)
	if is_today_festival:
		pass
	elif occ_kind == "festival" and not occ_short.is_empty():
		var ow := f_fest.get_string_size(occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tx := floorf(cell.size.x - ow - tag_pad_r)
		var ty := cell.size.y - tag_pad_b
		var fcol := occ_col
		fcol.a = 0.92 if not bool(meta.get("is_distant", false)) else 0.72
		cell.draw_string(f_fest, Vector2(tx, ty), occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, fcol)
		var mini_tex := AlmanacArt.festival_mini_icon_texture(occ_id)
		var icon_x := floorf(tx - 17.0)
		if icon_x > 22.0:
			cell.draw_texture_rect(mini_tex, Rect2(icon_x, floorf(ty - 12.0), 14.0, 14.0), false, Color(1.0, 1.0, 1.0, 0.94 if not bool(meta.get("is_distant", false)) else 0.76))
	elif not occ_short.is_empty():
		# Tier 3: Periodic Special Event — light diamond marker + colored ink text (secondary to Festivals)
		var ocol := occ_col
		if not is_today and bool(meta.get("is_distant", false)):
			ocol.a = 0.70
		var ow := f.get_string_size(occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var tx := cell.size.x - ow - tag_pad_r
		var ty := cell.size.y - tag_pad_b
		var dcx := tx - 5.5
		var dcy := ty - 3.5
		var d_pts := PackedVector2Array([
			Vector2(dcx, dcy - 2.4), Vector2(dcx + 2.4, dcy),
			Vector2(dcx, dcy + 2.4), Vector2(dcx - 2.4, dcy),
		])
		cell.draw_colored_polygon(d_pts, Color(ocol.r, ocol.g, ocol.b, ocol.a * 0.85))
		cell.draw_string(f, Vector2(tx, ty), occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ocol)
	elif is_term_start and not term_name.is_empty():
		# Tier 4: Quiet 24 Solar Term start label
		var s_idx := clampi(int(meta.get("season", 0)), 0, 3)
		var tcol: Color = VERMILION if is_today else SEASON_INKS[s_idx]
		if not is_today:
			tcol.a = 0.86
		var tw := f.get_string_size(term_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		cell.draw_string(f, Vector2(cell.size.x - tw - tag_pad_r, cell.size.y - tag_pad_b), term_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tcol)
		if bool(meta.get("term_major", false)):
			cell.draw_circle(Vector2(cell.size.x - tw - tag_pad_r - 4.0, cell.size.y - tag_pad_b - 3.0), 1.6, GOLD_BRASS, true, -1, true)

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


func _refresh_day_sheet() -> void:
	if calendar == null or today.is_empty() or selected_day_num < 1:
		return
	var day_num := selected_day_num
	var is_today := day_num == today_day_num
	var is_forecast := day_num > today_day_num and day_num <= today_day_num + FORECAST_DAYS
	var is_distant := day_num > today_day_num + FORECAST_DAYS
	var is_first_day := day_num == 1
	var cond: Dictionary = today if is_today else calendar.conditions(day_num, false)
	var d := Calendar.date_dict(day_num)
	var log_entry := _day_log(day_num)

	var today_btn: Button = $Body/Cards/Month/Content/Nav/Today
	var on_today := season_index == _today_season_index() and selected_day_num == today_day_num
	today_btn.disabled = on_today
	today_btn.visible = not on_today

	if is_today:
		day_sheet_style.accent_color = VERMILION
		sheet_badge_label.text = "今日 · 预览" if today_day_num != current_journey_day else "今日"
		sheet_badge_label.add_theme_color_override("font_color", VERMILION)
		sheet_num_label.add_theme_color_override("font_color", VERMILION)
	elif is_forecast:
		day_sheet_style.accent_color = FORECAST_INK
		sheet_badge_label.text = "预报 +%d天" % (day_num - today_day_num)
		sheet_badge_label.add_theme_color_override("font_color", FORECAST_INK)
		sheet_num_label.add_theme_color_override("font_color", FORECAST_INK)
	elif is_first_day:
		day_sheet_style.accent_color = Color("8c552b")
		sheet_badge_label.text = "建营首日"
		sheet_badge_label.add_theme_color_override("font_color", Color("8c552b"))
		sheet_num_label.add_theme_color_override("font_color", Color("7a4620"))
	elif is_distant:
		day_sheet_style.accent_color = INK_FAINT
		sheet_badge_label.text = "未知"
		sheet_badge_label.add_theme_color_override("font_color", INK_FAINT)
		sheet_num_label.add_theme_color_override("font_color", INK_MUTED)
	else:
		day_sheet_style.accent_color = INK_MUTED
		sheet_badge_label.text = "历史"
		sheet_badge_label.add_theme_color_override("font_color", INK_MUTED)
		sheet_num_label.add_theme_color_override("font_color", INK_DARK)
	$Body/Cards/Details/DaySheet.queue_redraw()

	var season_idx := int(cond.season)
	var weather_idx := int(cond.weather)
	var term := Calendar.solar_term_at(day_num, season_idx)
	var term_name := String(term.name)
	var term_hint := String(term.hint)
	var term_phen := String(term.get("phenology", term_hint))
	var term_custom := String(term.get("custom", ""))
	var day_fest_id := String(cond.get("festival_id", ""))
	var day_ev_id := String(cond.get("special_event_id", ""))
	var day_occ_name := String(cond.get("occasion_name", ""))
	var day_occ_desc := String((cond.get("festival", {}) as Dictionary).get("desc", (cond.get("special_event", {}) as Dictionary).get("desc", "")))

	sheet_header_label.text = "第 %d 年 %s · %s%s" % [
		int(d.year),
		Calendar.SEASONS[season_idx],
		term_name,
		(" · " + day_occ_name) if not day_occ_name.is_empty() else "",
	]
	sheet_num_label.text = str(int(d.day))

	var day_moon := Calendar.moon_phase_at(day_num)
	if sheet_moon_icon != null and sheet_moon_label != null:
		sheet_moon_icon.texture = AlmanacArt.moon_phase_icon_texture(float(day_moon.phase), 13, false)
		sheet_moon_label.text = String(day_moon.name)
		var lum_pct := roundi(float(day_moon.illumination) * 100.0)
		sheet_moon_label.tooltip_text = "月相：%s（光照 %d%%）" % [String(day_moon.name), lum_pct]

	if is_distant:
		sheet_weather_icon.visible = false
		sheet_weather_name.text = day_occ_name if not day_occ_name.is_empty() else "暂不可预测"
		sheet_weather_sub.text = "%s · %s" % [Calendar.SEASONS[season_idx], term_custom if not term_custom.is_empty() else term_hint]
		sheet_weather_sub.tooltip_text = "%s：%s" % [term_name, term_phen]
	else:
		sheet_weather_icon.visible = true
		sheet_weather_icon.weather = weather_idx
		sheet_weather_icon.bright = false
		sheet_weather_name.text = String(Calendar.WEATHERS[weather_idx].name)
		var bounds := calendar.daily_temperature_bounds(day_num, is_today)
		var temp_str := ("%d°C（固定）" % roundi(bounds.x)) if (is_today and calendar.overrides.has("temperature")) else ("%d° ~ %d°C" % [roundi(bounds.x), roundi(bounds.y)])
		sheet_weather_sub.text = "%s · %s" % [temp_str, term_custom if not term_custom.is_empty() else term_hint]
		sheet_weather_sub.tooltip_text = "%s：%s%s" % [term_name, term_phen, ("\n" + day_occ_desc) if not day_occ_desc.is_empty() else ""]

	if sheet_blessing_panel != null:
		var bl_style := sheet_blessing_panel.get_theme_stylebox("panel") as BlessingNoteStyleBox
		if is_distant:
			sheet_blessing_panel.visible = not day_occ_name.is_empty()
			if not day_occ_name.is_empty():
				sheet_blessing_label.text = day_occ_name
				sheet_blessing_label.visible = true
				sheet_phenomenon_label.text = term_phen
				sheet_phenomenon_label.visible = not term_phen.is_empty()
				if bl_style != null:
					bl_style.accent_color = Color("a87430")
				sheet_blessing_panel.tooltip_text = day_occ_desc
		else:
			var bl := Calendar.climate_blessing_at(day_num, season_idx, weather_idx, float(hero_minute) if is_today else 720.0, day_fest_id, day_ev_id)
			var ph := Calendar.phenomena_at(day_num, season_idx, weather_idx, float(hero_minute) if is_today else 720.0)
			var bl_title := String(bl.get("title", ""))
			var bl_short := String(bl.get("short", ""))
			var ph_tag := String(ph.get("highlight_tag", ""))
			if ph_tag.is_empty() and not String(cond.get("spell_short", "")).is_empty():
				ph_tag = "%s %d/%d" % [String(cond.get("spell_short", "")), int(cond.get("spell_day", 0)), int(cond.get("spell_duration", 0))]
			if bool(cond.get("prayer_active", false)):
				var p_lbl := "祈晴" if String(cond.get("prayer_mode", "")) == "sunny" else "祈雨"
				ph_tag = p_lbl if ph_tag.is_empty() else ("%s · %s" % [ph_tag, p_lbl])
			var bl_text := ("%s · %s" % [bl_title, bl_short]) if not bl_title.is_empty() else ""
			sheet_blessing_label.text = bl_text
			sheet_blessing_label.visible = not bl_text.is_empty()
			sheet_phenomenon_label.text = ph_tag
			sheet_phenomenon_label.visible = not ph_tag.is_empty()
			if bl_style != null:
				bl_style.accent_color = Color("a87430") if not bl_text.is_empty() else FORECAST_INK
				sheet_blessing_panel.queue_redraw()
			sheet_blessing_panel.tooltip_text = day_occ_desc if not day_occ_desc.is_empty() else ("%s · %s" % [term_name, term_phen])
			sheet_blessing_panel.visible = not bl_text.is_empty() or not ph_tag.is_empty()

	for child in sheet_resource_grid.get_children():
		child.queue_free()

	var notes: Array[String] = []
	if day_num == season_best_day_num and int(log_entry.get("gold", 0)) > 0:
		notes.append("本季丰收")
	var offline_s := int(log_entry.get("offline_s", 0))
	var battles := int(log_entry.get("battles", 0))
	if offline_s >= 60:
		notes.append("挂机 %d 分" % maxi(1, roundi(float(offline_s) / 60.0)))
	elif offline_s > 0:
		notes.append("挂机 %d 秒" % offline_s)
	if battles > 0:
		notes.append("胜 %d 场" % battles)
	sheet_ledger_summary.text = " · ".join(notes)

	var shown := 0
	for spec in UI.Resources.entries():
		var amount := int(log_entry.get(spec.key, 0))
		if amount <= 0:
			continue
		sheet_resource_grid.add_child(_build_resource_chip(spec, amount))
		shown += 1

	sheet_resource_grid.visible = shown > 0
	sheet_empty_box.visible = shown == 0
	if shown == 0:
		if is_today:
			sheet_empty_note.text = "今日暂无产出"
		elif is_forecast:
			sheet_empty_note.text = "未来日期，尚未到来"
		elif is_distant:
			sheet_empty_note.text = "7 天外暂不可预测"
		else:
			sheet_empty_note.text = "当日无产出"


func _build_resource_chip(spec: Dictionary, amount: int) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.86, 0.81, 0.70, 0.14)
	style.set_border_width_all(0)
	style.set_corner_radius_all(3)
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(row)

	var key := String(spec.key)
	row.add_child(UI.icon_rect(key, 18))

	var name_lbl := Label.new()
	name_lbl.text = String(spec.name)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.theme_type_variation = "CaptionLabel"
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", INK_MUTED)
	row.add_child(name_lbl)

	var val_lbl := Label.new()
	val_lbl.text = "+%s" % _format_number(amount)
	val_lbl.theme_type_variation = "BodyLabel"
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", UI.Resources.color(key, &"paper"))
	row.add_child(val_lbl)
	return chip


static func _format_number(n: int) -> String:
	return UI.Resources.exact(n)


static func _format_compact(n: int) -> String:
	if n >= 10000:
		return "%.1fw" % (float(n) / 10000.0)
	if n >= 1000:
		return "%.1fk" % (float(n) / 1000.0)
	return str(n)


func _draw_book_hardware() -> void:
	if book_hardware == null:
		return
	var spread: HBoxContainer = $Body/Cards
	var spine_node: Control = spread.get_node_or_null("SpineGutter")
	var spine_x: float = (spine_node.position.x + spine_node.size.x * 0.5) if spine_node != null else (book_hardware.size.x * 0.36)
	AlmanacChrome.draw_book_hardware(book_hardware, spine_x, bookmark_hovered, _bookmark_pull)


func _refresh_footer_chronicle() -> void:
	var footer: Label = $Body/Cards/Month/Content/Footer
	var seen_ph: Array = climate_chronicle.get("phenomena", [])
	var seen_occ: Array = climate_chronicle.get("occasions", [])
	var seen_tm: Array = climate_chronicle.get("terms", [])
	var seen_sp: Array = climate_chronicle.get("spells", [])
	var total_stamps := Calendar.PHENOMENA_CATALOG.size() + Calendar.SYNOPTIC_SPELLS.size() + Calendar.SOLAR_TERMS.size() + Calendar.OCCASIONS_CATALOG.size()
	var got_stamps := seen_ph.size() + seen_sp.size() + seen_tm.size() + seen_occ.size()
	var label_txt := "岁时图鉴 %d/%d  →" % [got_stamps, total_stamps]
	footer.text = label_txt
	var ph_lines: Array[String] = [
		"前往「异闻图鉴 · 岁时卷」",
		"天象 %d/%d · 节庆 %d/%d · 节气 %d/24 · 连日天气 %d/%d" % [
			seen_ph.size(), Calendar.PHENOMENA_CATALOG.size(),
			seen_occ.size(), Calendar.OCCASIONS_CATALOG.size(),
			seen_tm.size(),
			seen_sp.size(), Calendar.SYNOPTIC_SPELLS.size(),
		],
	]
	if not first_play_date_text.is_empty():
		ph_lines.append("建营于 %s · 20 分钟一天" % first_play_date_text)
	var tip_txt := "\n".join(ph_lines)
	footer.tooltip_text = tip_txt
	footer.queue_redraw()
	if forecast_footer_label != null:
		forecast_footer_label.text = label_txt
		forecast_footer_label.tooltip_text = tip_txt
		forecast_footer_label.queue_redraw()
	if chronicle_open:
		_refresh_chronicle_overlay()


func _draw_footer_seal() -> void:
	var footer: Label = $Body/Cards/Month/Content/Footer
	AlmanacChrome.draw_right_seal_for(footer, footer_chronicle_hovered)
