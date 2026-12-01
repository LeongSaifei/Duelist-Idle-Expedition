extends BoxContainer
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Handcrafted Japanese pixel study desk & dual-page open washi ledger for 旅途设置 (1120x700).
## Zero wireframe outer borders: depth comes from 560x350 integer-pixel walnut desk art,
## daytime/lantern shader atmosphere, live left-folio specimen illustrations, direct-on-washi
## calligraphy rules, and custom physical instrument gauges & keycaps.

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const Bindings = preload("res://scripts/views/shared/scene_bindings.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const DeskArt = preload("res://scripts/views/shared/settings_desk_art.gd")
const DESK_SHADER = preload("res://assets/settings/shaders/settings_desk.gdshader")

## Emitted when developer mode is changed from the settings UI.
signal developer_changed(enabled: bool)
## Emitted when a developer climate channel (`direction`/`wind`/`rain`/`snow`/`temperature`) changes; `null` restores auto.
signal atmosphere_chosen(channel: String, amount: Variant)
## Emitted continuously while dragging the temperature slider for live sky/camp preview.
signal temperature_previewed(degrees: int)
## Emitted when a valid `{year, season, day}` date is applied in developer mode.
signal date_chosen(date: Dictionary)
## Emitted when season/weather override dropdowns change (`-1` means auto).
signal climate_chosen(season: int, weather: int)
## Emitted when the developer festival/special-event preview selector changes (`""` means auto).
signal occasion_chosen(festival_id: String, event_id: String)
## Emitted when the user requests resetting all developer climate overrides back to auto.
signal climate_reset_requested
## Emitted when the user requests resetting display, FPS, pin, and audio preferences to defaults.
signal defaults_reset_requested
## Emitted when the user selects a frame-rate cap (`60` or `30`).
signal fps_chosen(fps: int)
## Emitted when the user selects a daylight cadence (`cycle`, `realtime`, `day`, `night`).
signal daylight_mode_chosen(mode: String)

const DAYLIGHT_MODES := ["cycle", "realtime", "day", "night"]

static var SECTIONS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/interface.json").data["settings_page.sections"])

const INK_RULE := Color(0.35, 0.26, 0.17, 0.11)
const VERMILION := Color("9e4232")
const QUIET_DOT := Color(0.56, 0.44, 0.30, 0.62)
const NOTE_INK := Color("685b4a")
const LINK_INK := Color("735b42")
const BRASS := Color("d4a44a")
const BRASS_HI := Color("f7dc8d")

var selected_section := 0
var compact := false
var advanced_open := false
var nav_buttons: Array[Button] = []

@onready var nav_panel: PanelContainer = $Navigation
@onready var nav_list: BoxContainer = $Navigation/Body/Categories
@onready var folio_plate: Control = $Navigation/Body/FolioPlate
@onready var main_panel: PanelContainer = $Main
@onready var sections: Array[Node] = $Main/Body/Pages.get_children()
@onready var almanac = $Main/Body/Pages/Almanac/Content
@onready var editor = almanac.get_node("Editor")
@onready var season_options: OptionButton = editor.get_node("Choices/Season/Options")
@onready var weather_options: OptionButton = editor.get_node("Choices/Weather/Options")
@onready var date_input: LineEdit = editor.get_node("DateRow/Input")
@onready var direction_options: OptionButton = editor.get_node("Choices/Direction/Options")
@onready var thunder_switch: CheckButton = almanac.get_node("ThunderRow/Value")
@onready var weather_icon: Control = almanac.get_node("Summary/WeatherBadge/Box/Icon")
var occasion_options: OptionButton
var _occasion_entries: Array[Dictionary] = []

var amount_rows := {}
var dragging_amounts := {}
var displayed_date := ""

var _desk_tex: ImageTexture
var _desk_mat: ShaderMaterial
var _elapsed := 0.0
var _motion_enabled := true
var _ui_audio: Node
var _motion_feedback: Node
var _last_season := 0
var _last_weather := 0
var _last_wind := 0.35
var _last_temp := 12.0
var _last_clock := "08:00"
var _last_rain_norm := 0.0
var _last_snow_norm := 0.0
var _display_scale := 1.0
var _display_pinned := false
var _display_dock_pinned := true
var _display_reduced := false
var _bell_tex: Texture2D
var _bell_muted_tex: Texture2D
var _music_tex: Texture2D
var _music_muted_tex: Texture2D
var _camp_toys_card: PanelContainer
var _flip_tween: Tween
var _vernier_last_bucket := {}
var _dragging_sliders := {}


## Woven washi/silk bookmark strip sitting directly on the left folio page.
class FolioTabStyle extends StyleBox:
	var active := false
	var hovered := false

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 16.0 or rect.size.y < 14.0:
			return
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		if active:
			# Soft warm raised parchment bookmark tab with crimson lacquer silk edge & brass stud.
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 1.0, y + 2.0, rect.size.x - 1.0, rect.size.y), Color(0.16, 0.10, 0.05, 0.14))
			var pts := PackedVector2Array([
				Vector2(x + 2.0, y), Vector2(r - 3.0, y),
				Vector2(r, y + 3.0), Vector2(r, b - 3.0),
				Vector2(r - 3.0, b), Vector2(x + 2.0, b),
				Vector2(x, b - 2.0), Vector2(x, y + 2.0),
			])
			RenderingServer.canvas_item_add_polygon(canvas, pts, PackedColorArray([
				Color("fbf6e8"), Color("f8f1df"),
				Color("f5edd9"), Color("efe4cc"),
				Color("ece0c6"), Color("f3ead6"),
				Color("f3ead6"), Color("fbf6e8"),
			]))
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 2.0, y, rect.size.x - 5.0, 1.0), Color(1.0, 0.99, 0.95, 0.85))
			# Crimson lacquer bookmark stripe on the left.
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x, y + 4.0, 3.5, maxf(4.0, rect.size.y - 8.0)), Color("9e4232"))
			# Subtle tiny brass eyelet on the right tab tip.
			var eye := Vector2(r - 11.0, rect.get_center().y)
			RenderingServer.canvas_item_add_circle(canvas, eye, 2.2, Color(0.32, 0.22, 0.12, 0.25))
			RenderingServer.canvas_item_add_circle(canvas, eye, 1.3, Color("d4a44a"))
		elif hovered:
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 2.0, y + 1.0, rect.size.x - 4.0, rect.size.y - 2.0), Color(0.38, 0.28, 0.18, 0.08))
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 2.0, y + 6.0, 2.0, maxf(4.0, rect.size.y - 12.0)), Color(0.62, 0.26, 0.20, 0.42))


## Carved ivory-and-cedar plaque StyleBox for OptionButton dropdowns (zero wireframe border).
class CarvedOptionStyle extends StyleBox:
	var hovered := false
	var pressed := false

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 12.0 or rect.size.y < 12.0:
			return
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var c := 2.5
		if not pressed:
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 1.0, y + 2.0, rect.size.x - 2.0, rect.size.y), Color(0.18, 0.12, 0.06, 0.14))
		var pts := PackedVector2Array([
			Vector2(x + c, y), Vector2(r - c, y),
			Vector2(r, y + c), Vector2(r, b - c),
			Vector2(r - c, b), Vector2(x + c, b),
			Vector2(x, b - c), Vector2(x, y + c),
		])
		var top_col := Color("ece1c9") if pressed else (Color("fdf9ee") if hovered else Color("f8f1df"))
		var bot_col := Color("e2d5b8") if pressed else (Color("efe4cb") if hovered else Color("eadec3"))
		RenderingServer.canvas_item_add_polygon(canvas, pts, PackedColorArray([
			top_col, top_col, top_col, bot_col, bot_col, bot_col, bot_col, top_col
		]))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + c, y, rect.size.x - c * 2.0, 1.0), Color(1.0, 0.99, 0.95, 0.85))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + c, b - 2.0, rect.size.x - c * 2.0, 2.0), Color("c9b898"))


## Bespoke physical instrument gauge track for Almanac calibration sliders.
## Supports engraved tick marks, thermal spectrum (temperature), and 24h sky spectrum (time).
class GaugeTrackStyle extends StyleBox:
	var mode := "wind"

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 16.0:
			return
		var x := rect.position.x
		var cy := floorf(rect.get_center().y)
		var w := rect.size.x
		var h := 7.0
		var ty := cy - 3.5
		# Recessed wood/parchment groove shadow.
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x, ty - 1.0, w, 1.0), Color(0.20, 0.14, 0.08, 0.24))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x, ty + h, w, 1.0), Color(1.0, 0.98, 0.92, 0.55))

		if mode == "temperature":
			# Continuous cold-frost (-20 C) -> mild parchment (10 C) -> warm vermilion (40 C) spectrum.
			var stops := [Color("598db6"), Color("9ab8c2"), Color("e3d8ba"), Color("d9985a"), Color("b54932")]
			_draw_gradient_bar(canvas, Rect2(x, ty, w, h), stops)
			# Crisp engraved 0 C freeze tick mark at 20/60 = 33.3%.
			var zero_x := floorf(x + w * (20.0 / 60.0))
			RenderingServer.canvas_item_add_rect(canvas, Rect2(zero_x, ty - 2.0, 1.5, h + 4.0), Color("3c2f24"))
		elif mode == "time":
			# Continuous 24h sky spectrum: midnight -> dawn -> midday -> dusk -> midnight.
			var stops := [Color("273552"), Color("475d82"), Color("d98c5c"), Color("8ebad6"), Color("78a9cc"), Color("cc7249"), Color("344668"), Color("273552")]
			_draw_gradient_bar(canvas, Rect2(x, ty, w, h), stops)
			# Engraved 卯 (06:00), 午 (12:00), 酉 (18:00) ticks.
			for frac in [0.25, 0.50, 0.75]:
				var tx := floorf(x + w * float(frac))
				RenderingServer.canvas_item_add_rect(canvas, Rect2(tx, ty - 2.0, 1.2, h + 4.0), Color(0.24, 0.18, 0.12, 0.55))
		else:
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x, ty, w, h), Color("d7cab0"))
			for frac in [0.25, 0.50, 0.75]:
				var tx := floorf(x + w * float(frac))
				RenderingServer.canvas_item_add_rect(canvas, Rect2(tx, ty + 1.0, 1.0, h - 2.0), Color(0.32, 0.24, 0.16, 0.24))

	func _draw_gradient_bar(canvas: RID, r: Rect2, stops: Array) -> void:
		var segs := stops.size() - 1
		if segs <= 0:
			return
		var seg_w := r.size.x / float(segs)
		for i in segs:
			var sx := r.position.x + float(i) * seg_w
			var ex := r.end.x if i == segs - 1 else sx + seg_w
			var c0: Color = stops[i]
			var c1: Color = stops[i + 1]
			RenderingServer.canvas_item_add_polygon(canvas, PackedVector2Array([
				Vector2(sx, r.position.y), Vector2(ex, r.position.y),
				Vector2(ex, r.end.y), Vector2(sx, r.end.y),
			]), PackedColorArray([c0, c1, c1, c0]))


## Tear-off Japanese desk calendar sheet with vermilion top band, brass corner rivets & perforations.
class CalendarCardStyle extends StyleBox:
	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 12.0 or rect.size.y < 28.0:
			return
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var cut := 2.5
		var oct := func(rc: Rect2) -> PackedVector2Array:
			return PackedVector2Array([
				Vector2(rc.position.x + cut, rc.position.y), Vector2(rc.end.x - cut, rc.position.y),
				Vector2(rc.end.x, rc.position.y + cut), Vector2(rc.end.x, rc.end.y - cut),
				Vector2(rc.end.x - cut, rc.end.y), Vector2(rc.position.x + cut, rc.end.y),
				Vector2(rc.position.x, rc.end.y - cut), Vector2(rc.position.x, rc.position.y + cut),
			])
		RenderingServer.canvas_item_add_polygon(canvas, oct.call(Rect2(x + 2.0, y + 4.0, rect.size.x - 4.0, rect.size.y)), PackedColorArray([Color(0.22, 0.16, 0.10, 0.14)]))
		RenderingServer.canvas_item_add_polygon(canvas, oct.call(Rect2(x + 1.0, y + 2.0, rect.size.x - 2.0, rect.size.y)), PackedColorArray([Color("e6dcc5")]))
		RenderingServer.canvas_item_add_polygon(canvas, oct.call(rect), PackedColorArray([Color("fbf6e9")]))
		var band_h := 24.0
		var band := PackedVector2Array([
			Vector2(x + cut, y), Vector2(r - cut, y),
			Vector2(r, y + cut), Vector2(r, y + band_h),
			Vector2(x, y + band_h), Vector2(x, y + cut),
		])
		RenderingServer.canvas_item_add_polygon(canvas, band, PackedColorArray([Color("9c4031")]))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 3.0, y, rect.size.x - 6.0, 1.0), Color(1.0, 0.95, 0.85, 0.34))
		for hx in [x + 7.5, r - 7.5]:
			RenderingServer.canvas_item_add_circle(canvas, Vector2(hx, y + 6.0), 2.0, Color(0.14, 0.07, 0.04, 0.42))
			RenderingServer.canvas_item_add_circle(canvas, Vector2(hx, y + 6.0), 1.3, Color("d4b678"))
		var px := x + 7.0
		while px < r - 7.0:
			RenderingServer.canvas_item_add_rect(canvas, Rect2(px, y + band_h + 1.5, 3.0, 1.0), Color(0.45, 0.36, 0.25, 0.26))
			px += 6.5
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + cut, b - 1.0, rect.size.x - cut * 2.0, 1.0), Color(0.32, 0.24, 0.16, 0.16))


## Bevelled thin ivory physical keycap tile (lightweight, zero wireframe border).
class KeycapStyle extends StyleBox:
	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 8.0 or rect.size.y < 8.0:
			return
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var c := 2.5
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 0.5, y + 1.8, rect.size.x - 1.0, rect.size.y - 0.5), Color(0.16, 0.11, 0.06, 0.09))
		var body := PackedVector2Array([
			Vector2(x + c, y), Vector2(r - c, y),
			Vector2(r, y + c), Vector2(r, b - c),
			Vector2(r - c, b), Vector2(x + c, b),
			Vector2(x, b - c), Vector2(x, y + c),
		])
		RenderingServer.canvas_item_add_polygon(canvas, body, PackedColorArray([
			Color("fdf9ee"), Color("fdf9ee"),
			Color("f7f0df"), Color("efe5ce"),
			Color("ece0c6"), Color("ece0c6"),
			Color("efe5ce"), Color("f7f0df"),
		]))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + c, y, rect.size.x - c * 2.0, 1.0), Color(1.0, 0.99, 0.96, 0.88))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + c, b - 1.5, rect.size.x - c * 2.0, 1.5), Color("d8cab0"))


## Japanese Daifukucho (大福帳) ruled merchant ledger sheet drawn BEHIND EconomySummary text!
class DaifukuchoLedgerStyle extends StyleBox:
	func _draw(canvas: RID, rect: Rect2) -> void:
		var x := rect.position.x
		var y := rect.position.y
		var w := rect.size.x
		var h := rect.size.y
		if w < 40.0 or h < 32.0:
			return
		RenderingServer.canvas_item_add_rect(canvas, rect, Color("f4ecda"))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x, y, w, 1.5), Color(0.24, 0.17, 0.10, 0.10))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x, y + h - 1.0, w, 1.0), Color(1.0, 0.98, 0.93, 0.60))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 10.0, y + 10.0, w - 20.0, 1.2), Color(0.62, 0.26, 0.20, 0.24))
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 10.0, y + 13.0, w - 20.0, 1.0), Color(0.62, 0.26, 0.20, 0.12))
		var ly := y + 40.0
		while ly < y + h - 8.0:
			RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 14.0, floorf(ly), w - 28.0, 1.0), Color(0.36, 0.27, 0.18, 0.075))
			ly += 24.0
		RenderingServer.canvas_item_add_rect(canvas, Rect2(x + 10.0, y + 10.0, 1.0, h - 18.0), Color(0.62, 0.26, 0.20, 0.16))


var camp_time: HSlider
var camp_time_label: Label
var restore_button: Button
var restore_hint: Label
var economy_button: Button
var economy_repair_button: Button
var economy_summary: Label


func _ready() -> void:
	var controls := Bindings.collect(self, "game_ref")
	camp_time = controls.camp_time
	camp_time_label = controls.camp_time_label
	restore_button = controls.restore_progress
	restore_hint = controls.restore_hint
	economy_button = controls.economy_toggle
	economy_repair_button = controls.economy_repair
	economy_summary = controls.economy_summary
	MotionGuard.bind(self, _sync_process, false)
	add_theme_constant_override("separation", 0)
	_desk_mat = ShaderMaterial.new()
	_desk_mat.shader = DESK_SHADER
	_desk_mat.set_shader_parameter("motion_enabled", 1.0)
	material = _desk_mat
	_setup_ledger_chrome()
	_setup_pages()
	_connect_controls()
	select_section(0, true)
	_arrange.call_deferred()
	_sync_process()




func _sync_process() -> void:
	MotionGuard.sync(self, _motion_enabled and not _display_reduced)


func _process(delta: float) -> void:
	if not visible or not is_visible_in_tree():
		set_process(false)
		return
	if _motion_enabled and not _display_reduced:
		_elapsed += delta
		if _desk_mat != null:
			_desk_mat.set_shader_parameter("elapsed", _elapsed)


func _draw() -> void:
	if _desk_tex == null:
		_desk_tex = DeskArt.get_texture()
	if _desk_tex != null and size.x > 16.0 and size.y > 16.0:
		draw_texture_rect(_desk_tex, Rect2(Vector2.ZERO, size), false)


func _draw_folio_numeral() -> void:
	# Whisper-quiet traditional Edo folio numeral (卷一..卷五) drawn unshaded beside the bottom-right 旅 seal.
	if size.x < 600.0 or size.y < 300.0:
		return
	var numerals := [GameText.settings_ui("settings_page.draw_folio_numeral.numerals"), GameText.settings_ui("settings_page.draw_folio_numeral.numerals_2"), GameText.settings_ui("settings_page.draw_folio_numeral.numerals_3"), GameText.settings_ui("settings_page.draw_folio_numeral.numerals_4"), GameText.settings_ui("settings_page.draw_folio_numeral.numerals_5")]
	if selected_section < 0 or selected_section >= numerals.size():
		return
	var f := get_theme_font("font", "SectionLabel")
	if f == null:
		f = get_theme_font("font", "CaptionLabel")
	if f == null:
		return
	var text: String = numerals[selected_section]
	var fsize := 12
	var sz := UI.Typography.text_size(f, text, fsize)
	var seal_left_x := size.x * float(DeskArt.BOOK_R - 41) / float(DeskArt.W) - main_panel.position.x
	var seal_mid_y := size.y * float(DeskArt.BOOK_B - 31) / float(DeskArt.H) - main_panel.position.y
	UI.Typography.draw_text(main_panel, f, Vector2(floorf(seal_left_x - sz.x - 10.0), floorf(seal_mid_y + 4.5)), text, fsize, Color(0.45, 0.34, 0.23, 0.58))


## Binds procedural UI audio and motion feedback helpers owned by GameView.
func bind_feedback(audio: Node, motion: Node) -> void:
	_ui_audio = audio
	_motion_feedback = motion


## Toggles animated desk shader particles, left-folio micro-motion, and section turn animation.
func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled
	if _desk_mat != null:
		_desk_mat.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
	if is_instance_valid(folio_plate):
		folio_plate.motion_enabled = enabled
		if folio_plate.has_method("_sync_process"):
			folio_plate._sync_process()
	_sync_process()


## Updates the miniature screen on the left folio.
func sync_display_preview(scale_val: float, pinned: bool, reduced: bool, dock_pinned := true) -> void:
	_display_scale = scale_val
	_display_pinned = pinned
	_display_dock_pinned = dock_pinned
	_display_reduced = reduced
	if is_instance_valid(folio_plate):
		folio_plate.sync_display(scale_val, pinned, reduced, dock_pinned)
	_sync_process()


## Refreshes the master volume percentage label and bronze shrine bell mute icon.
func show_volume(percent: int) -> void:
	var vol := clampi(percent, 0, 100)
	var row: HBoxContainer = $Main/Body/Pages/Display/Content/VolumeRow
	var amount: Label = row.get_node("Amount")
	UI.set_copy(amount, GameText.settings_ui("settings_page.show_volume.amount_text") if vol <= 0 else "%d%%" % vol)
	amount.add_theme_color_override("font_color", UI.SEAL if vol <= 0 else NOTE_INK)
	var mute_btn: Button = row.get_node("MuteButton")
	mute_btn.icon = _bell_muted_tex if vol <= 0 else _bell_tex


## Refreshes the BGM volume percentage label and antique music-note mute icon.
func show_bgm_volume(percent: int) -> void:
	var vol := clampi(percent, 0, 100)
	var row: HBoxContainer = $Main/Body/Pages/Display/Content/MusicRow
	var amount: Label = row.get_node("Amount")
	UI.set_copy(amount, GameText.settings_ui("settings_page.show_volume.amount_text") if vol <= 0 else "%d%%" % vol)
	amount.add_theme_color_override("font_color", UI.SEAL if vol <= 0 else NOTE_INK)
	var mute_btn: Button = row.get_node_or_null("MuteButton")
	if mute_btn != null:
		mute_btn.icon = _music_muted_tex if vol <= 0 else _music_tex


## Refreshes the `60 | 30 节能` segmented FPS control without emitting `fps_chosen`.
func show_fps(fps: int) -> void:
	var is_30 := fps <= 30
	var b60: Button = $Main/Body/Pages/Display/Content/Scale/FpsChoices/Fps60
	var b30: Button = $Main/Body/Pages/Display/Content/Scale/FpsChoices/Fps30
	b60.set_pressed_no_signal(not is_30)
	b30.set_pressed_no_signal(is_30)


## Refreshes the daylight cadence selector and Almanac badge label without emitting `daylight_mode_chosen`.
func show_daylight_mode(mode: String) -> void:
	var idx := DAYLIGHT_MODES.find(mode)
	if idx < 0: idx = 0
	var opt: OptionButton = almanac.get_node_or_null("DaylightRow/Options")
	if opt != null: opt.select(idx)
	var cadence: Label = almanac.get_node_or_null("Summary/WeatherBadge/Box/Cadence")
	if cadence != null:
		var labels := [
			GameText.settings_ui("settings_page.daylight.cycle"),
			GameText.settings_ui("settings_page.daylight.realtime"),
			GameText.settings_ui("settings_page.daylight.day"),
			GameText.settings_ui("settings_page.daylight.night"),
		]
		UI.set_copy(cadence, String(labels[idx]))


## Updates the left summary text inside the unified ArchiveStrip (`旅团档案`).
func show_archive_meta(text: String) -> void:
	var meta: Label = $Main/Body/Pages/Progress/Content/ArchiveStrip/Row/ArchiveMeta
	UI.set_copy(meta, text)


## Updates the right save-status text and color inside the unified ArchiveStrip (`旅团档案`).
func show_save_status(status: String, alert := false) -> void:
	var lbl: Label = $Main/Body/Pages/Progress/Content/ArchiveStrip/Row/SettingsSave
	UI.set_copy(lbl, status)
	lbl.add_theme_color_override("font_color", UI.ORANGE if alert else NOTE_INK)


## Updates the left-folio Archive sealed scroll preview (`封缄卷宗`).
func sync_archive_preview(failed: bool, testing: bool, has_backup: bool) -> void:
	if is_instance_valid(folio_plate):
		folio_plate.sync_archive(failed, testing, has_backup)


## Updates the left-folio Developer abacus preview (`大福算盘`).
func sync_economy_preview(active: bool, polluted: bool) -> void:
	if is_instance_valid(folio_plate):
		folio_plate.sync_economy(active, polluted)


## Plays the clothbound ledger opening foley when entering Settings.
func play_book_open() -> void:
	_play_sound("book_open")


func _play_sound(kind: String, vol := -17.0) -> void:
	if _ui_audio == null:
		return
	if _ui_audio.has_method("play_settings"):
		_ui_audio.play_settings(kind)
	elif _ui_audio.has_method("play"):
		_ui_audio.play(kind, vol)


func _bind_vernier_slider_audio(slider: HSlider, key: String, bucket_step: float) -> void:
	slider.drag_started.connect(func():
		_dragging_sliders[key] = true
		_vernier_last_bucket[key] = int(floorf(slider.value / bucket_step)))
	slider.value_changed.connect(func(val: float):
		if not bool(_dragging_sliders.get(key, false)):
			return
		var bucket := int(floorf(val / bucket_step))
		if bucket != int(_vernier_last_bucket.get(key, bucket)):
			_vernier_last_bucket[key] = bucket
			_play_sound("vernier_tick"))
	slider.drag_ended.connect(func(_changed: bool):
		_dragging_sliders.erase(key)
		_vernier_last_bucket.erase(key))


func _setup_ledger_chrome() -> void:
	# Both Navigation & Main sit transparently atop the pixel-art open washi ledger.
	nav_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	main_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	main_panel.draw.connect(_draw_folio_numeral)

	$Navigation/Body/BrandHeader/Brand.add_theme_color_override("font_color", UI.INK)

	for rule in [$Navigation/Body/BrandRule, $Navigation/Body/SpineRule]:
		rule.draw.connect(func():
			var w: float = rule.size.x
			if w > 12.0:
				rule.draw_rect(Rect2(4.0, 0.0, w - 8.0, 1.0), Color(0.35, 0.25, 0.16, 0.20))
				rule.draw_rect(Rect2(w * 0.5 - 12.0, 0.0, 24.0, 1.5), Color(0.62, 0.26, 0.20, 0.45)))

	UI.set_copy($Navigation/Body/Version, GameText.settings_ui("settings_page.setup_ledger_chrome.version_text") + str(ProjectSettings.get_setting("application/config/version", "0.1")))
	$Navigation/Body/Version.add_theme_color_override("font_color", UI.MUTED)

	for i in SECTIONS.size():
		var button: Button = nav_list.get_child(i)
		nav_buttons.append(button)
		button.set_meta("ui_custom_audio", true)
		button.toggle_mode = true
		UI.set_copy(button, SECTIONS[i].title)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.button_icon(button, SECTIONS[i].icon, 18)
		button.pressed.connect(select_section.bind(i))
		button.mouse_entered.connect(func():
			if i != selected_section and not button.disabled:
				_play_sound("ema_hover"))

	for node in find_children("*", "CanvasItem", true, false):
		if node is Button or node is TextureRect or node is HSlider:
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _setup_pages() -> void:
	# Direct-on-washi typography styling: vermilion brush-dot & faded ink rule on section headings.
	var section_pad := StyleBoxEmpty.new()
	section_pad.content_margin_left = 14.0
	section_pad.content_margin_bottom = 6.0

	var section_headings := [
		$Main/Body/Pages/Display/Content/VisualHeading,
		$Main/Body/Pages/Display/Content/AudioHeading,
		$Main/Body/Pages/Almanac/Content/ClimateHeading,
		$Main/Body/Pages/Progress/Content/ArchiveCards/BackupCard/Body/BackupHeading,
		$Main/Body/Pages/Progress/Content/ArchiveCards/NewCard/Body/NewHeading,
		$Main/Body/Pages/Controls/Content/NavCard/Body/Heading,
		$Main/Body/Pages/Controls/Content/ActionCards/CameraCard/Body/Heading,
		$Main/Body/Pages/Controls/Content/ActionCards/WindowCard/Body/Heading,
		$Main/Body/Pages/Developer/Content/TestHeading,
		$Main/Body/Pages/Developer/Content/SummaryHeading,
	]
	for h in section_headings:
		h.add_theme_stylebox_override("normal", section_pad)
		var is_danger: bool = (h.name == "NewHeading")
		h.add_theme_color_override("font_color", UI.SEAL if is_danger else UI.INK)
		_attach_section_heading_ornament(h, is_danger)

	# Full-width continuous ink hairlines across header bars with right-aligned quiet seal links.
	for pair in [
		[$Main/Body/Pages/Almanac/Content/SummaryHeader, $Main/Body/Pages/Almanac/Content/SummaryHeader/SummaryHeading],
		[$Main/Body/Pages/Display/Content/LayoutHeader, $Main/Body/Pages/Display/Content/LayoutHeader/LayoutHeading],
		[$Main/Body/Pages/Progress/Content/SaveHeader, $Main/Body/Pages/Progress/Content/SaveHeader/SaveHeading],
	]:
		_attach_header_bar(pair[0], pair[1], section_pad)

	for n in [
		$Main/Body/Pages/Display/Content/Scale/Copy/Note,
		$Main/Body/Pages/Display/Content/Scale/FpsLabel,
		$Main/Body/Pages/Display/Content/Pinned/Copy/Note,
		$Main/Body/Pages/Display/Content/Motion/Copy/Note,
		$Main/Body/Pages/Display/Content/Companion/Copy/Note,
		$Main/Body/Pages/Display/Content/VolumeRow/Amount,
		$Main/Body/Pages/Display/Content/MusicRow/Amount,
		$Main/Body/Pages/Display/Content/UiSfxRow/Copy/Note,
		$Main/Body/Pages/Almanac/Content/DaylightRow/Copy/Note,
		$Main/Body/Pages/Almanac/Content/ThunderRow/Copy/Note,
		$Main/Body/Pages/Almanac/Content/PrecipitationRow/Copy/Note,
		$Main/Body/Pages/Almanac/Content/LeavesRow/Copy/Note,
		$Main/Body/Pages/Almanac/Content/FestivalDecorRow/Copy/Note,
		$Main/Body/Pages/Progress/Content/ArchiveStrip/Row/SettingsSave,
		$Main/Body/Pages/Progress/Content/ArchiveCards/BackupCard/Body/RestoreHint,
		$Main/Body/Pages/Progress/Content/ArchiveCards/NewCard/Body/NewNote,
		$Main/Body/Pages/Developer/Content/TestNote,
	]:
		n.add_theme_color_override("font_color", NOTE_INK)
	for sep in [
		$Main/Body/Pages/Progress/Content/SaveHeader/Sep1,
		$Main/Body/Pages/Progress/Content/SaveHeader/Sep2,
	]:
		sep.add_theme_color_override("font_color", Color(0.45, 0.35, 0.24, 0.35))

	# Whisper-thin ink hairlines ONLY between adjacent rows inside a section (skip trailing last-row rules to reduce noise).
	for row in [
		$Main/Body/Pages/Display/Content/Scale,
		$Main/Body/Pages/Display/Content/Pinned,
		$Main/Body/Pages/Display/Content/Motion,
		$Main/Body/Pages/Display/Content/VolumeRow,
		$Main/Body/Pages/Display/Content/MusicRow,
		almanac.get_node("DaylightRow"),
		almanac.get_node("ThunderRow"),
		almanac.get_node("PrecipitationRow"),
		almanac.get_node("LeavesRow"),
	]:
		_attach_washi_row_rule(row)
	for tail_row in [
		$Main/Body/Pages/Display/Content/Companion,
		$Main/Body/Pages/Display/Content/UiSfxRow,
		almanac.get_node("FestivalDecorRow"),
	]:
		_attach_row_hover_wash(tail_row)

	# FPS choices use the same carved plaque as the scale selector.
	_setup_fps_segment()

	# Canonical pixel antique bronze bell mute button + channel wave icon + brass vernier volume gauge.
	_bell_tex = UIIcons.texture_at("audio", 18)
	_bell_muted_tex = UIIcons.texture_at("mute", 18)
	_music_tex = _make_music_note_icon(false)
	_music_muted_tex = _make_music_note_icon(true)
	var mute_btn: Button = $Main/Body/Pages/Display/Content/VolumeRow/MuteButton
	mute_btn.icon = _bell_tex
	mute_btn.expand_icon = true
	mute_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mute_btn.add_theme_constant_override("icon_max_width", 18)
	_style_bell_mute_button(mute_btn)
	var bgm_mute_btn: Button = $Main/Body/Pages/Display/Content/MusicRow/MuteButton
	bgm_mute_btn.icon = _music_tex
	bgm_mute_btn.expand_icon = true
	bgm_mute_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bgm_mute_btn.add_theme_constant_override("icon_max_width", 18)
	_style_bell_mute_button(bgm_mute_btn)
	$Main/Body/Pages/Display/Content/UiSfxRow/Icon.texture = _make_channel_icon()
	var vol_track := GaugeTrackStyle.new()
	vol_track.mode = "volume"
	vol_track.content_margin_top = 4.0
	vol_track.content_margin_bottom = 4.0
	var vol_fill := UI.box("b88e44", "b88e44", 2, 0)
	vol_fill.content_margin_top = 3.5
	vol_fill.content_margin_bottom = 3.5
	for vol_slider: HSlider in [$Main/Body/Pages/Display/Content/VolumeRow/Slider, $Main/Body/Pages/Display/Content/MusicRow/Slider]:
		vol_slider.add_theme_stylebox_override("slider", vol_track)
		vol_slider.add_theme_icon_override("grabber", _make_vernier_grabber(false))
		vol_slider.add_theme_icon_override("grabber_highlight", _make_vernier_grabber(true))
		vol_slider.add_theme_stylebox_override("grabber_area", vol_fill)
		vol_slider.add_theme_stylebox_override("grabber_area_highlight", vol_fill)

	# Unified recessed parchment status strip for Progress (left: journey summary, right: save status).
	var archive_strip: PanelContainer = $Main/Body/Pages/Progress/Content/ArchiveStrip
	var strip_box := UI.flat_box({
		"bg_color": Color("f4ecda"),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 14.0,
		"content_margin_right": 14.0,
		"content_margin_top": 9.0,
		"content_margin_bottom": 9.0,
	})
	archive_strip.add_theme_stylebox_override("panel", strip_box)
	$Main/Body/Pages/Progress/Content/ArchiveStrip/Row/ArchiveMeta.add_theme_color_override("font_color", UI.INK)
	archive_strip.draw.connect(func():
		if archive_strip.size.y > 10.0:
			archive_strip.draw_rect(Rect2(0.0, 6.0, 2.0, archive_strip.size.y - 12.0), Color(0.56, 0.44, 0.30, 0.42)))

	# Unified Almanac strip: single airy debossed parchment band uniting tear-off calendar, report, and weather cadence.
	var summary_row: HBoxContainer = almanac.get_node("Summary")
	summary_row.draw.connect(func():
		var r := Rect2(Vector2.ZERO, summary_row.size)
		if r.size.x > 40.0 and r.size.y > 24.0:
			summary_row.draw_rect(r, Color("f4ecda"))
			summary_row.draw_rect(Rect2(0.0, 0.0, r.size.x, 1.0), Color(0.24, 0.17, 0.10, 0.08))
			summary_row.draw_rect(Rect2(0.0, r.size.y - 1.0, r.size.x, 1.0), Color(1.0, 0.98, 0.93, 0.60)))
	var cal_style := CalendarCardStyle.new()
	cal_style.content_margin_left = 4.0
	cal_style.content_margin_right = 4.0
	cal_style.content_margin_top = 0.0
	cal_style.content_margin_bottom = 2.0
	almanac.get_node("Summary/Calendar").add_theme_stylebox_override("panel", cal_style)
	almanac.get_node("Summary/Calendar/Date/Month").add_theme_color_override("font_color", Color("faf4e6"))
	almanac.get_node("Summary/Calendar/Date/Day").add_theme_color_override("font_color", UI.INK)
	almanac.get_node("Summary/Report/Conditions").add_theme_color_override("font_color", UI.INK)
	almanac.get_node("Summary/Report/DateTime").add_theme_color_override("font_color", UI.MUTED)
	almanac.get_node("Summary/Report/Wind").add_theme_color_override("font_color", UI.MUTED)

	var badge: PanelContainer = almanac.get_node("Summary/WeatherBadge")
	var badge_box := StyleBoxEmpty.new()
	badge_box.content_margin_left = 12.0
	badge_box.content_margin_right = 10.0
	badge_box.content_margin_top = 6.0
	badge_box.content_margin_bottom = 6.0
	badge.add_theme_stylebox_override("panel", badge_box)
	badge.draw.connect(func():
		if badge.size.y > 20.0:
			badge.draw_rect(Rect2(0.0, 12.0, 1.0, badge.size.y - 24.0), Color(0.35, 0.26, 0.17, 0.16)))
	almanac.get_node("Summary/WeatherBadge/Box/Cadence").add_theme_color_override("font_color", UI.MUTED)
	var blessing_lbl: Label = almanac.get_node("BlessingLine")
	var bl_pad := StyleBoxEmpty.new()
	bl_pad.content_margin_left = 12.0
	bl_pad.content_margin_top = 1.0
	bl_pad.content_margin_bottom = 2.0
	blessing_lbl.add_theme_stylebox_override("normal", bl_pad)
	blessing_lbl.add_theme_color_override("font_color", Color("7a5328"))
	blessing_lbl.draw.connect(func():
		if blessing_lbl.visible and blessing_lbl.size.y > 8.0:
			blessing_lbl.draw_rect(Rect2(2.0, floorf((blessing_lbl.size.y - 4.0) * 0.5), 4.0, 4.0), Color("c49640")))
	almanac.get_node("ThunderRow/Icon").weather = 5
	almanac.get_node("PrecipitationRow/Icon").weather = 16
	almanac.get_node("LeavesRow/Icon").texture = _make_leaf_icon()
	almanac.get_node("FestivalDecorRow/Icon").texture = _make_lantern_icon()

	# Developer Almanac calibration recessed parchment tray.
	var ed_head: Label = editor.get_node("EditorHeader/Heading")
	var ed_pad := StyleBoxEmpty.new()
	ed_pad.content_margin_left = 26.0
	ed_pad.content_margin_top = 8.0
	ed_pad.content_margin_bottom = 2.0
	ed_head.add_theme_stylebox_override("normal", ed_pad)
	ed_head.add_theme_color_override("font_color", UI.INK)
	var reset_cli_btn: Button = editor.get_node("EditorHeader/ResetClimateAuto")
	_style_quiet_seal_link(reset_cli_btn)
	for st_name in ["normal", "hover", "pressed"]:
		var sb: StyleBox = reset_cli_btn.get_theme_stylebox(st_name)
		if sb != null:
			var adjusted := sb.duplicate() as StyleBox
			adjusted.content_margin_top = 7.0
			adjusted.content_margin_bottom = 1.0
			reset_cli_btn.add_theme_stylebox_override(st_name, adjusted)
	var err_pad := StyleBoxEmpty.new()
	err_pad.content_margin_left = 14.0
	editor.get_node("Error").add_theme_stylebox_override("normal", err_pad)
	editor.get_node("Error").add_theme_color_override("font_color", UI.SEAL)
	editor.get_node("CampTime/TimeTag").add_theme_color_override("font_color", UI.MUTED)
	editor.draw.connect(_draw_editor_tray.bind(editor))
	_style_instrument_sliders()

	# Progress page: Backup sits directly on washi; NewCard gets a quiet cinnabar caution wash.
	# Both use identical top padding (10px) so headings align cleanly on one horizontal baseline.
	var backup_pad := StyleBoxEmpty.new()
	backup_pad.content_margin_top = 10.0
	backup_pad.content_margin_bottom = 12.0
	backup_pad.content_margin_right = 8.0
	$Main/Body/Pages/Progress/Content/ArchiveCards/BackupCard.add_theme_stylebox_override("panel", backup_pad)
	var new_card: PanelContainer = $Main/Body/Pages/Progress/Content/ArchiveCards/NewCard
	var new_pad := StyleBoxEmpty.new()
	new_pad.content_margin_left = 16.0
	new_pad.content_margin_right = 14.0
	new_pad.content_margin_top = 10.0
	new_pad.content_margin_bottom = 12.0
	new_card.add_theme_stylebox_override("panel", new_pad)
	new_card.draw.connect(func():
		var r := Rect2(Vector2.ZERO, new_card.size)
		if r.size.x > 20.0 and r.size.y > 20.0:
			new_card.draw_rect(r, Color(0.68, 0.28, 0.22, 0.042))
			new_card.draw_rect(Rect2(0.0, 6.0, 2.5, r.size.y - 12.0), Color(0.62, 0.26, 0.20, 0.38)))

	# Controls page: sit cleanly on washi without nested white cards, with proportionate tactile keycaps!
	var controls_content: VBoxContainer = $Main/Body/Pages/Controls/Content
	for card in [
		controls_content.get_node("NavCard"),
		controls_content.get_node("ActionCards/CameraCard"),
		controls_content.get_node("ActionCards/WindowCard"),
	]:
		var cp := StyleBoxEmpty.new()
		cp.content_margin_top = 4.0
		cp.content_margin_bottom = 6.0
		card.add_theme_stylebox_override("panel", cp)
	var keycap := KeycapStyle.new()
	keycap.content_margin_left = 6.0
	keycap.content_margin_right = 6.0
	keycap.content_margin_top = 2.0
	keycap.content_margin_bottom = 4.0
	for key_label in controls_content.find_children("Key", "Label", true, false):
		key_label.add_theme_stylebox_override("normal", keycap)
		key_label.add_theme_color_override("font_color", UI.INK)
	var icon_keycap := KeycapStyle.new()
	icon_keycap.content_margin_left = 5.0
	icon_keycap.content_margin_right = 5.0
	icon_keycap.content_margin_top = 3.0
	icon_keycap.content_margin_bottom = 4.0
	for key_icon_box in controls_content.find_children("KeyIcon", "PanelContainer", true, false):
		key_icon_box.add_theme_stylebox_override("panel", icon_keycap)
	for ctrl_row in controls_content.find_children("*", "HBoxContainer", true, false):
		if ctrl_row.name != "ActionCards":
			_attach_row_hover_wash(ctrl_row)
	_mount_camp_toys_footer(controls_content)

	# Developer page: merchant Daifukucho (大福帳) ruled ledger StyleBox drawn BEHIND crisp ink text!
	var summary_lbl: Label = $Main/Body/Pages/Developer/Content/EconomySummary
	var ledger_box := DaifukuchoLedgerStyle.new()
	ledger_box.content_margin_left = 20.0
	ledger_box.content_margin_right = 18.0
	ledger_box.content_margin_top = 18.0
	ledger_box.content_margin_bottom = 14.0
	summary_lbl.add_theme_stylebox_override("normal", ledger_box)
	summary_lbl.add_theme_color_override("font_color", UI.INK)
	summary_lbl.add_theme_constant_override("line_spacing", 5)

	# Carved wooden/ivory plaque OptionButtons.
	for opt in [
		$Main/Body/Pages/Display/Content/Scale/UiScale,
		almanac.get_node("DaylightRow/Options"),
		season_options,
		weather_options,
		direction_options,
	]:
		_style_carved_option(opt)

	# Unified Design System tactile buttons + restrained quiet link-seal entries.
	for button in [
		$Main/Body/Pages/Display/Content/Actions/ResetWindows,
		$Main/Body/Pages/Display/Content/Actions/SetCompactButton,
		$Main/Body/Pages/Display/Content/Actions/HideToTrayButton,
		$Main/Body/Pages/Almanac/Content/Editor/DateRow/Apply,
		$Main/Body/Pages/Progress/Content/SaveActions/RequestQuitButton,
		$Main/Body/Pages/Progress/Content/ArchiveCards/BackupCard/Body/RestoreProgress,
		$Main/Body/Pages/Developer/Content/TestActions/EconomyToggle,
		$Main/Body/Pages/Developer/Content/TestActions/EconomyLog,
		$Main/Body/Pages/Developer/Content/TestActions/EconomyRepair,
	]:
		UI.style_tablet_button(button, 12.0, 5.0)
	_mount_diagnostic_export_button()
	for quiet_link in [
		$Main/Body/Pages/Almanac/Content/SummaryHeader/OpenAlmanacButton,
		$Main/Body/Pages/Display/Content/LayoutHeader/ResetDefaultsButton,
		$Main/Body/Pages/Progress/Content/SaveHeader/ExportSaveButton,
		$Main/Body/Pages/Progress/Content/SaveHeader/ImportSaveButton,
		$Main/Body/Pages/Progress/Content/SaveHeader/OpenSaveDirButton,
	]:
		_style_quiet_seal_link(quiet_link)
	UI.button_icon($Main/Body/Pages/Almanac/Content/SummaryHeader/OpenAlmanacButton, "almanac", 14)
	UI.button_icon($Main/Body/Pages/Progress/Content/SaveHeader/ExportSaveButton, "export", 14)
	UI.button_icon($Main/Body/Pages/Progress/Content/SaveHeader/ImportSaveButton, "import", 14)
	UI.style_seal_button($Main/Body/Pages/Progress/Content/SaveActions/EmitSaveButton, 14.0, 5.0, false)
	UI.style_danger_button($Main/Body/Pages/Progress/Content/ArchiveCards/NewCard/Body/ConfirmNewGameButton, 12.0, 5.0)
	_style_wood_toggle_bolts()


func _attach_header_bar(header: Control, heading: Label, pad: StyleBox) -> void:
	heading.add_theme_stylebox_override("normal", pad)
	heading.add_theme_color_override("font_color", UI.INK)
	heading.draw.connect(func():
		heading.draw_rect(Rect2(1.0, floorf((heading.size.y - 5.0) * 0.5) - 2.0, 4.0, 4.0), QUIET_DOT))
	header.draw.connect(func():
		if header.size.x > 24.0:
			header.draw_rect(Rect2(0.0, header.size.y - 1.5, header.size.x, 1.0), INK_RULE))


func _attach_section_heading_ornament(label: Label, accent_red := false) -> void:
	label.draw.connect(func():
		var w := label.size.x
		var h := label.size.y
		if w < 24.0:
			return
		# Quiet bronze-sepia mark for standard headings; soft vermilion reserved for caution headings.
		var dot_col := Color("9e4232", 0.78) if accent_red else QUIET_DOT
		label.draw_rect(Rect2(1.0, floorf((h - 5.0) * 0.5) - 2.0, 4.0, 4.0), dot_col)
		# Delicate ink ruling line under heading directly on washi.
		label.draw_rect(Rect2(0.0, h - 1.5, w, 1.0), Color(0.62, 0.26, 0.20, 0.18) if accent_red else INK_RULE))


func _attach_row_hover_wash(row: Control) -> void:
	var hovered := [false]
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(func():
		hovered[0] = true
		row.queue_redraw())
	row.mouse_exited.connect(func():
		hovered[0] = false
		row.queue_redraw())
	row.draw.connect(func():
		if hovered[0] and row.size.x > 24.0:
			row.draw_rect(Rect2(-4.0, -1.0, row.size.x + 8.0, row.size.y + 2.0), Color(0.58, 0.42, 0.24, 0.085))
			row.draw_rect(Rect2(-4.0, 5.0, 2.0, maxf(4.0, row.size.y - 10.0)), Color(0.68, 0.46, 0.25, 0.58)))


func _attach_washi_row_rule(row: Control) -> void:
	var hovered := [false]
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(func():
		hovered[0] = true
		row.queue_redraw())
	row.mouse_exited.connect(func():
		hovered[0] = false
		row.queue_redraw())
	row.draw.connect(func():
		if row.size.x > 24.0:
			if hovered[0]:
				row.draw_rect(Rect2(0.0, 2.0, row.size.x, maxf(0.0, row.size.y - 4.0)), Color(0.58, 0.42, 0.24, 0.08))
				row.draw_rect(Rect2(0.0, 8.0, 2.0, maxf(4.0, row.size.y - 16.0)), Color(0.68, 0.46, 0.25, 0.55))
			row.draw_rect(Rect2(0.0, row.size.y - 1.0, row.size.x, 1.0), Color(0.35, 0.26, 0.17, 0.065)))


func _setup_fps_segment() -> void:
	for button in $Main/Body/Pages/Display/Content/Scale/FpsChoices.get_children():
		_style_carved_selector(button, 10.0)


func _style_bell_mute_button(button: Button) -> void:
	button.set_meta("ui_custom_audio", true)
	var norm := StyleBoxEmpty.new()
	norm.content_margin_left = 2.0
	norm.content_margin_right = 2.0
	norm.content_margin_top = 2.0
	norm.content_margin_bottom = 2.0
	var hov := UI.flat_box({
		"bg_color": Color(0.58, 0.42, 0.24, 0.12),
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"content_margin_left": 2.0,
		"content_margin_right": 2.0,
		"content_margin_top": 2.0,
		"content_margin_bottom": 2.0,
	})
	var prs := UI.flat_box({
		"bg_color": Color(0.62, 0.26, 0.20, 0.16),
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"content_margin_left": 2.0,
		"content_margin_right": 2.0,
		"content_margin_top": 2.0,
		"content_margin_bottom": 2.0,
	})
	button.add_theme_stylebox_override("normal", norm)
	button.add_theme_stylebox_override("hover", hov)
	button.add_theme_stylebox_override("pressed", prs)
	button.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 4, "focus"))


func _style_quiet_seal_link(button: Button) -> void:
	button.set_meta("ui_custom_audio", true)
	if not button.has_meta("settings_link_audio"):
		button.set_meta("settings_link_audio", true)
		button.pressed.connect(func(): _play_sound("ink_brush"))
	var norm := StyleBoxEmpty.new()
	norm.content_margin_left = 8.0
	norm.content_margin_right = 8.0
	norm.content_margin_top = 3.0
	norm.content_margin_bottom = 3.0
	var hov := UI.flat_box({
		"bg_color": Color(0.56, 0.42, 0.28, 0.13),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"border_width_bottom": 1,
		"border_color": Color(0.62, 0.26, 0.20, 0.36),
		"content_margin_left": 8.0,
		"content_margin_right": 8.0,
		"content_margin_top": 3.0,
		"content_margin_bottom": 3.0,
	})
	var prs := UI.flat_box({
		"bg_color": Color(0.56, 0.42, 0.28, 0.14),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 8.0,
		"content_margin_right": 8.0,
		"content_margin_top": 3.0,
		"content_margin_bottom": 3.0,
	})
	button.add_theme_stylebox_override("normal", norm)
	button.add_theme_stylebox_override("hover", hov)
	button.add_theme_stylebox_override("pressed", prs)
	button.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 3, "focus"))
	button.add_theme_color_override("font_color", LINK_INK)
	button.add_theme_color_override("font_hover_color", UI.SEAL)
	button.add_theme_color_override("font_focus_color", UI.SEAL)
	button.add_theme_color_override("font_pressed_color", UI.SEAL_PRESSED)


static func _make_channel_icon() -> ImageTexture:
	# 10x10 traditional acoustic wave / tuning-chime pixel glyph scaled 2x -> 20x20.
	var pattern := [
		"..........",
		"......#...",
		"..#....#..",
		".#.#.#..#.",
		".#.#..#.#.",
		".#.#..#.#.",
		".#.#.#..#.",
		"..#....#..",
		"......#...",
		"..........",
	]
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	var c_ink := Color("593e18")
	var c_brass := Color("b88c3d")
	for y in 10:
		var row: String = pattern[y]
		for x in 10:
			if row[x] != "#":
				continue
			var col := c_ink if x <= 3 else c_brass
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	return ImageTexture.create_from_image(img)


static func _make_music_note_icon(muted := false) -> ImageTexture:
	# 10x10 antique bronze beamed eighth-note glyph scaled 2x -> 20x20 (with vermilion slash when muted).
	var pattern := [
		"..........",
		"....#####.",
		"....#BBB#.",
		"....#...#.",
		"....#...#.",
		"..###..###",
		".#HB#.#HB#",
		".#BD#.#BD#",
		"..##...##.",
		"..........",
	]
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	var c_rim := Color("593e18") if not muted else Color("6e6252")
	var c_hi := Color("f5da89") if not muted else Color("cbbba0")
	var c_body := Color("c99a44") if not muted else Color("9e907a")
	var c_dark := Color("946c29") if not muted else Color("786b59")
	for y in 10:
		var row: String = pattern[y]
		for x in 10:
			var ch := row[x]
			if ch == ".":
				continue
			var col := c_rim
			if ch == "H": col = c_hi
			elif ch == "B": col = c_body
			elif ch == "D": col = c_dark
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	if muted:
		var slash := Color("a83b2a")
		for i in range(1, 9):
			for dy in 2:
				for dx in 2:
					img.set_pixel(i * 2 + dx, i * 2 + dy, slash)
	return ImageTexture.create_from_image(img)


static func _make_vernier_grabber(highlight := false) -> ImageTexture:
	# 7x9 pixel brass vernier pointer scaled 2x -> 14x18 crisp hardware grabber!
	var pattern := [
		"..###..",
		".#HHH#.",
		".#BBB#.",
		"#BBJBB#",
		"#BBJBB#",
		".#BBB#.",
		".#DDD#.",
		"..#D#..",
		"...#...",
	]
	var pw := 7
	var ph := 9
	var img := Image.create(pw * 2, ph * 2, false, Image.FORMAT_RGBA8)
	var c_rim := Color("7a5b30")
	var c_hi := Color("fff4c4") if highlight else Color("f6df98")
	var c_body := Color("e2bc64") if highlight else Color("cfa652")
	var c_dark := Color("a68038")
	var c_jewel := Color("b84c3a") if highlight else Color("984434")
	for y in ph:
		var row: String = pattern[y]
		for x in pw:
			var ch := row[x]
			if ch == ".":
				continue
			var col := c_rim
			if ch == "H": col = c_hi
			elif ch == "B": col = c_body
			elif ch == "D": col = c_dark
			elif ch == "J": col = c_jewel
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	return ImageTexture.create_from_image(img)


static func _make_wood_toggle_bolt(on: bool) -> ImageTexture:
	# 19x10 pixel Kyoto moss-pine & ivory cedar sliding shoji bolt scaled 2x -> 38x20!
	# Calm pine lacquer replaces loud vermilion on routine ON states, reducing visual hotspots.
	var pw := 19
	var ph := 10
	var img := Image.create(pw * 2, ph * 2, false, Image.FORMAT_RGBA8)
	var track_bg := Color("58745c") if on else Color("ddd2ba")
	var track_top := Color("3e5442") if on else Color("bfb296")
	var track_bot := Color("739077") if on else Color("f2ead8")
	for y in ph:
		for x in pw:
			if (x == 0 or x == pw - 1) and (y == 0 or y == ph - 1):
				continue
			var col := track_bg
			if y == 0:
				col = track_top
			elif y == ph - 1:
				col = track_bot
			elif y == 1:
				col = track_bg.darkened(0.12)
			elif on and x >= 3 and x <= 6 and y >= 4 and y <= 5:
				col = Color("e0c47e") # subtle warm antique brass notch inside pine groove
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	# Carved ivory/cedar sliding wooden peg with brass rivet center.
	var peg_l := 10 if on else 1
	var peg_r := 17 if on else 8
	for y in range(1, ph - 1):
		for x in range(peg_l, peg_r + 1):
			var col := Color("f9f3e3")
			if y == 1:
				col = Color("fffdf7")
			elif y == ph - 2:
				col = Color("cfc0a3")
			elif x == peg_l or x == peg_r:
				col = Color("e4d9c0")
			if x >= peg_l + 3 and x <= peg_r - 3 and y >= 4 and y <= 5:
				col = Color("b59048") if on else Color("968268")
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	return ImageTexture.create_from_image(img)


func _style_wood_toggle_bolts() -> void:
	var on_tex := _make_wood_toggle_bolt(true)
	var off_tex := _make_wood_toggle_bolt(false)
	for sw in _switches():
		sw.add_theme_icon_override("checked", on_tex)
		sw.add_theme_icon_override("unchecked", off_tex)
		sw.add_theme_icon_override("checked_disabled", on_tex)
		sw.add_theme_icon_override("unchecked_disabled", off_tex)
		var hover := sw.get_theme_stylebox("hover")
		var idle := StyleBoxEmpty.new()
		idle.content_margin_left = hover.get_margin(SIDE_LEFT)
		idle.content_margin_right = hover.get_margin(SIDE_RIGHT)
		idle.content_margin_top = hover.get_margin(SIDE_TOP)
		idle.content_margin_bottom = hover.get_margin(SIDE_BOTTOM)
		for state in ["normal", "pressed", "disabled"]:
			sw.add_theme_stylebox_override(state, idle)


func _draw_editor_tray(box: VBoxContainer) -> void:
	if not box.visible or box.size.x < 40.0 or box.size.y < 24.0:
		return
	var r := Rect2(0.0, 0.0, box.size.x, box.size.y)
	box.draw_rect(r, Color("f3ead7", 0.92))
	box.draw_rect(Rect2(0.0, 0.0, r.size.x, 1.5), Color(0.24, 0.17, 0.10, 0.10))
	box.draw_rect(Rect2(0.0, r.size.y - 1.5, r.size.x, 1.5), Color(1.0, 0.98, 0.92, 0.60))
	# Quiet bronze calibration mark centered beside 天象校准 heading.
	box.draw_rect(Rect2(14.0, 19.5, 4.0, 4.0), QUIET_DOT)
	box.draw_rect(Rect2(14.0, 35.0, r.size.x - 28.0, 1.0), INK_RULE)


func _style_carved_option(opt: OptionButton) -> void:
	opt.set_meta("ui_custom_audio", true)
	if not opt.has_meta("settings_opt_audio"):
		opt.set_meta("settings_opt_audio", true)
		opt.pressed.connect(func(): _play_sound("ema_hover"))
		opt.item_selected.connect(func(_idx: int): _play_sound("wood"))
	_style_carved_selector(opt, 24.0)


func _style_carved_selector(button: Button, right_padding: float) -> void:
	var make_style := func(hovered: bool, pressed: bool) -> StyleBox:
		var style := CarvedOptionStyle.new()
		style.hovered = hovered
		style.pressed = pressed
		style.content_margin_left = 10.0
		style.content_margin_right = right_padding
		style.content_margin_top = 4.0
		style.content_margin_bottom = 5.0
		return style
	var selected_style: StyleBox = make_style.call(false, true)
	button.add_theme_stylebox_override("normal", make_style.call(false, false))
	button.add_theme_stylebox_override("hover", make_style.call(true, false))
	button.add_theme_stylebox_override("pressed", selected_style)
	button.add_theme_stylebox_override("hover_pressed", selected_style)
	button.add_theme_stylebox_override("focus", UI.focus_ring())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, UI.INK)


func _style_instrument_sliders() -> void:
	var grab_norm := _make_vernier_grabber(false)
	var grab_hi := _make_vernier_grabber(true)
	var configs := {
		"Wind": ["wind", "5d7f84"],
		"Rain": ["rain", "4e7091"],
		"Snow": ["snow", "86a0b3"],
		"Temperature": ["temperature", ""],
		"CampTime": ["time", ""],
	}
	for node_name in configs:
		var slider: HSlider = editor.get_node("%s/Slider" % node_name)
		var mode: String = configs[node_name][0]
		var fill_hex: String = configs[node_name][1]
		var track := GaugeTrackStyle.new()
		track.mode = mode
		track.content_margin_top = 4.0
		track.content_margin_bottom = 4.0
		slider.add_theme_stylebox_override("slider", track)
		slider.add_theme_icon_override("grabber", grab_norm)
		slider.add_theme_icon_override("grabber_highlight", grab_hi)
		if fill_hex.is_empty():
			# Spectrum tracks (Temperature & 24h Time) keep their full color gradient visible!
			var clear_fill := StyleBoxEmpty.new()
			slider.add_theme_stylebox_override("grabber_area", clear_fill)
			slider.add_theme_stylebox_override("grabber_area_highlight", clear_fill)
		else:
			var fill := UI.box(fill_hex, fill_hex, 2, 0)
			fill.content_margin_top = 3.5
			fill.content_margin_bottom = 3.5
			slider.add_theme_stylebox_override("grabber_area", fill)
			slider.add_theme_stylebox_override("grabber_area_highlight", fill)


func _connect_controls() -> void:
	for button in _switches():
		button.set_meta("ui_custom_audio", true)
		button.toggled.connect(func(value: bool):
			sync_switches()
			_play_sound("bolt_on" if value else "bolt_off")
			_update_local_previews())

	_bind_vernier_slider_audio($Main/Body/Pages/Display/Content/VolumeRow/Slider, "volume", 5.0)
	_bind_vernier_slider_audio($Main/Body/Pages/Display/Content/MusicRow/Slider, "bgm_volume", 5.0)
	_bind_vernier_slider_audio(editor.get_node("CampTime/Slider"), "camp_time", 30.0)
	_sync_controls_keycaps()

	$Main/Body/Pages/Display/Content/Scale/UiScale.item_selected.connect(func(index):
		var scales := [1.0, 0.85, 0.70, 0.50]
		_display_scale = scales[clampi(index, 0, scales.size() - 1)]
		_update_local_previews())
	almanac.get_node("DaylightRow/Options").item_selected.connect(func(index: int):
		var mode: String = DAYLIGHT_MODES[clampi(index, 0, DAYLIGHT_MODES.size() - 1)]
		show_daylight_mode(mode)
		daylight_mode_chosen.emit(mode))

	resized.connect(_arrange)
	visibility_changed.connect(_arrange)
	folio_plate.triple_clicked.connect(func(): _change_developer_mode(not advanced_open))

	season_options.add_item(GameText.settings_ui("settings_page.connect_controls"))
	weather_options.add_item(GameText.settings_ui("settings_page.connect_controls"))
	for title in Calendar.SEASONS:
		season_options.add_item(title)
	for forecast in Calendar.WEATHERS:
		weather_options.add_item(forecast.name)
	for options in [season_options, weather_options]:
		options.item_selected.connect(func(_index):
			if advanced_open:
				climate_chosen.emit(season_options.selected - 1, weather_options.selected - 1))
	direction_options.item_selected.connect(func(index):
		if advanced_open:
			atmosphere_chosen.emit("direction", null if index == 0 else index - 1))

	_mount_occasion_preview_selector()

	for channel in ["wind", "rain", "snow", "temperature"]:
		var row: HBoxContainer = editor.get_node(String(channel).capitalize())
		var slider: HSlider = row.get_node("Slider")
		var auto_btn: Button = row.get_node("Auto")
		auto_btn.set_meta("ui_custom_audio", true)
		_style_auto_pill(auto_btn)
		amount_rows[channel] = row
		_bind_vernier_slider_audio(slider, channel, 2.0 if channel == "temperature" else 5.0)
		slider.drag_started.connect(func(): dragging_amounts[channel] = false)
		slider.value_changed.connect(func(amount):
			UI.set_copy(row.get_node("Amount"), _amount_text(channel, roundi(amount)))
			if not advanced_open:
				return
			if not dragging_amounts.has(channel):
				atmosphere_chosen.emit(channel, roundi(amount))
			elif channel == "temperature":
				dragging_amounts[channel] = true
				auto_btn.set_pressed_no_signal(false)
				temperature_previewed.emit(roundi(amount)))
		slider.drag_ended.connect(func(changed):
			var previewed: bool = dragging_amounts.get(channel, false)
			dragging_amounts.erase(channel)
			if (changed or previewed) and advanced_open:
				atmosphere_chosen.emit(channel, roundi(slider.value)))
		auto_btn.toggled.connect(func(automatic):
			if advanced_open:
				_play_sound("wood")
				atmosphere_chosen.emit(channel, null if automatic else roundi(slider.value)))

	var apply_btn: Button = editor.get_node("DateRow/Apply")
	apply_btn.set_meta("ui_custom_audio", true)
	date_input.text_submitted.connect(func(_text): _apply_date())
	apply_btn.pressed.connect(_apply_date)
	editor.get_node("EditorHeader/ResetClimateAuto").pressed.connect(func():
		climate_reset_requested.emit())
	$Main/Body/Pages/Display/Content/LayoutHeader/ResetDefaultsButton.pressed.connect(func():
		defaults_reset_requested.emit())
	var fps60: Button = $Main/Body/Pages/Display/Content/Scale/FpsChoices/Fps60
	var fps30: Button = $Main/Body/Pages/Display/Content/Scale/FpsChoices/Fps30
	fps60.set_meta("ui_custom_audio", true)
	fps30.set_meta("ui_custom_audio", true)
	fps60.pressed.connect(func():
		show_fps(60)
		_play_sound("wood")
		fps_chosen.emit(60))
	fps30.pressed.connect(func():
		show_fps(30)
		_play_sound("wood")
		fps_chosen.emit(30))
	var econ_btn: Button = $Main/Body/Pages/Developer/Content/TestActions/EconomyToggle
	econ_btn.set_meta("ui_custom_audio", true)
	econ_btn.pressed.connect(func(): _play_sound("brass_latch"))


func _update_local_previews() -> void:
	_display_pinned = $Main/Body/Pages/Display/Content/Pinned/Value.button_pressed
	_display_dock_pinned = $Main/Body/Pages/Display/Content/Pinned/DockPinned.button_pressed
	_display_reduced = $Main/Body/Pages/Display/Content/Motion/Value.button_pressed
	if is_instance_valid(folio_plate):
		folio_plate.sync_display(_display_scale, _display_pinned, _display_reduced, _display_dock_pinned)
		folio_plate.sync_climate(_last_season, _last_weather, _last_wind, _last_temp, _last_clock, thunder_switch.button_pressed)


func _switches() -> Array[CheckButton]:
	return [
		$Main/Body/Pages/Display/Content/Pinned/DockPinned,
		$Main/Body/Pages/Display/Content/Pinned/Value,
		$Main/Body/Pages/Display/Content/Motion/Value,
		$Main/Body/Pages/Display/Content/Companion/Bubbles,
		$Main/Body/Pages/Display/Content/Companion/StartCompact,
		$Main/Body/Pages/Display/Content/UiSfxRow/Value,
		$Main/Body/Pages/Display/Content/UiSfxRow/AmbientAudio,
		$Main/Body/Pages/Display/Content/UiSfxRow/Battle,
		thunder_switch,
		almanac.get_node("PrecipitationRow/Value"),
		almanac.get_node("LeavesRow/Value"),
		almanac.get_node("FestivalDecorRow/Value"),
	]


func _style_auto_pill(button: Button) -> void:
	button.add_theme_stylebox_override("normal", UI.padded_ornament("f3ebd8", "8b6b49", 7.0, 2.0, "button", false))
	button.add_theme_stylebox_override("hover", UI.padded_ornament("faf4e6", "8b6b49", 7.0, 2.0, "button", false))
	button.add_theme_stylebox_override("pressed", UI.padded_ornament("e0d4ba", "5e4530", 7.0, 2.0, "button", true))
	button.add_theme_stylebox_override("hover_pressed", UI.padded_ornament("e6dcc4", "5e4530", 7.0, 2.0, "button", true))
	button.add_theme_color_override("font_color", UI.INK)
	button.add_theme_color_override("font_hover_color", UI.INK)
	button.add_theme_color_override("font_focus_color", UI.INK)
	button.add_theme_color_override("font_pressed_color", UI.GREEN)
	button.add_theme_color_override("font_hover_pressed_color", UI.GREEN)


func _apply_date() -> void:
	if not advanced_open:
		return
	var date := Calendar.parse_date(date_input.text)
	editor.get_node("Error").visible = date.is_empty()
	if not date.is_empty():
		_play_sound("seal")
		date_chosen.emit(date)
	else:
		_play_sound("locked_thud")


func _change_developer_mode(enabled: bool) -> void:
	set_developer_mode(enabled)
	_play_sound("brass_latch")
	developer_changed.emit(enabled)


## Shows or hides developer controls (`天象校准` and the `开发工具` folio) without emitting `developer_changed`.
func set_developer_mode(enabled: bool) -> void:
	advanced_open = enabled
	editor.visible = enabled
	for n_name in ["ClimateGap", "ClimateHeading", "DaylightRow", "PrecipitationRow", "LeavesRow", "FestivalDecorRow"]:
		var node := almanac.get_node_or_null(n_name)
		if node != null:
			node.visible = not enabled
	editor.get_node("Error").hide()
	if not enabled and selected_section == 4:
		select_section(0, true)
	_arrange()


## Updates the unified Almanac tear-off calendar, deduplicated conditions, solar-term blessing, and climate dropdowns.
func show_conditions(state: Dictionary, season: int, weather: int) -> void:
	displayed_date = String(state.date)
	_last_season = int(state.season)
	_last_weather = int(state.weather)
	var d := Calendar.date_dict(int(state.day))
	var term_name := String(state.get("solar_term_name", ""))
	UI.set_copy(almanac.get_node("Summary/Calendar/Date/Month"), GameText.settings_ui("settings_page.show_conditions.text") % [int(d.year), Calendar.SEASONS[_last_season]])
	UI.set_copy(almanac.get_node("Summary/Calendar/Date/Day"), "%02d" % int(d.day))
	# Avoid repeating the season name already shown on the tear-off calendar header.
	var cond_parts: PackedStringArray = []
	if not term_name.is_empty():
		cond_parts.append(term_name)
	var occ_name := String(state.get("occasion_name", ""))
	if not occ_name.is_empty():
		cond_parts.append(occ_name)
	cond_parts.append(String(Calendar.WEATHERS[_last_weather].name))
	UI.set_copy(almanac.get_node("Summary/Report/Conditions"), CopyFormat.join_meta(cond_parts))
	var blessing: Dictionary = state.get("blessing", {})
	var bl_lbl: Label = almanac.get_node("BlessingLine")
	var bl_title := String(blessing.get("title", ""))
	if not bl_title.is_empty():
		var bl_short := String(blessing.get("short", ""))
		UI.set_copy(bl_lbl, GameText.settings_ui("settings_page.show_conditions.bl_lbl_text") % [bl_title, bl_short] if not bl_short.is_empty() else (GameText.settings_ui("settings_page.show_conditions.bl_lbl_text_2") % bl_title))
		bl_lbl.visible = true
	else:
		bl_lbl.visible = false
	if is_instance_valid(weather_icon):
		weather_icon.weather = _last_weather
	if not date_input.has_focus():
		date_input.text = displayed_date
	date_input.placeholder_text = GameText.settings_ui("settings_page.show_conditions.date_input_placeholder_text")
	UI.set_copy(editor.get_node("Error"), GameText.settings_ui("settings_page.show_conditions.text_2"))
	season_options.select(season + 1)
	weather_options.select(weather + 1)
	if is_instance_valid(folio_plate):
		folio_plate.sync_climate(_last_season, _last_weather, _last_wind, _last_temp, _last_clock, thunder_switch.button_pressed, _last_rain_norm, _last_snow_norm)


func _amount_text(channel: String, amount: int) -> String:
	return "%d °C" % amount if channel == "temperature" else "%d%%" % amount


## Updates wind readout, developer atmosphere sliders/auto pills, and left-folio precipitation micro-scene.
func show_atmosphere(overrides: Dictionary, wind: float, rates: Vector2, temperature: float) -> void:
	_last_wind = wind
	_last_temp = temperature
	_last_rain_norm = clampf(rates.x / Calendar.MAX_RAIN, 0.0, 1.0)
	_last_snow_norm = clampf(rates.y / Calendar.MAX_SNOW, 0.0, 1.0)
	var auto_values := {
		"temperature": roundi(temperature),
		"wind": roundi(absf(wind) * 100),
		"rain": roundi(_last_rain_norm * 100.0),
		"snow": roundi(_last_snow_norm * 100.0),
	}
	var wind_text := GameText.settings_ui("settings_page.show_atmosphere.wind_text") if auto_values.wind == 0 else GameText.settings_ui("settings_page.show_atmosphere") % [GameText.settings_ui("settings_page.show_atmosphere_2") if wind < 0.0 else GameText.settings_ui("settings_page.show_atmosphere_3"), auto_values.wind]
	UI.set_copy(almanac.get_node("Summary/Report/Wind"), wind_text)
	direction_options.select(overrides.get("direction", -1) + 1)
	for channel in amount_rows:
		if dragging_amounts.has(channel):
			continue
		var row: HBoxContainer = amount_rows[channel]
		var amount: int = overrides.get(channel, auto_values[channel])
		row.get_node("Slider").set_value_no_signal(amount)
		UI.set_copy(row.get_node("Amount"), _amount_text(channel, amount))
		var automatic: Button = row.get_node("Auto")
		automatic.set_pressed_no_signal(not overrides.has(channel))
	if is_instance_valid(folio_plate):
		folio_plate.sync_climate(_last_season, _last_weather, _last_wind, _last_temp, _last_clock, thunder_switch.button_pressed, _last_rain_norm, _last_snow_norm)


## Updates the Almanac clock/temperature readout and left-folio sundial arc position.
func show_time(clock: String, temperature: float) -> void:
	_last_clock = clock
	_last_temp = temperature
	UI.set_copy(almanac.get_node("Summary/Report/DateTime"), GameText.settings_ui("settings_page.show_time.text") % [clock, snappedf(temperature, 0.1)])
	if is_instance_valid(folio_plate):
		folio_plate.sync_climate(_last_season, _last_weather, _last_wind, _last_temp, _last_clock, thunder_switch.button_pressed, _last_rain_norm, _last_snow_norm)


func _mount_occasion_preview_selector() -> void:
	var choices := editor.get_node_or_null("Choices")
	if choices == null or occasion_options != null:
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
	lbl.theme_type_variation = "BodyLabel"
	lbl.add_theme_color_override("font_color", UI.INK)
	row.add_child(lbl)

	occasion_options = OptionButton.new()
	occasion_options.name = "Options"
	occasion_options.custom_minimum_size = Vector2(204, 28)
	occasion_options.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	occasion_options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	occasion_options.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_style_carved_option(occasion_options)
	row.add_child(occasion_options)

	var hint := Label.new()
	UI.set_copy(hint, GameText.settings_ui("settings_page.mount_occasion_preview_selector.hint_text"))
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.theme_type_variation = "CaptionLabel"
	hint.add_theme_color_override("font_color", NOTE_INK)
	row.add_child(hint)

	_occasion_entries = [{"fest": "", "ev": ""}]
	occasion_options.add_item(GameText.settings_ui("settings_page.connect_controls"))
	for fspec: Dictionary in Calendar.FESTIVALS:
		_occasion_entries.append({"fest": String(fspec.id), "ev": ""})
		occasion_options.add_item(GameText.settings_ui("settings_page.mount_occasion_preview_selector") + String(fspec.name))
	for espec: Dictionary in Calendar.SPECIAL_EVENTS:
		_occasion_entries.append({"fest": "", "ev": String(espec.id)})
		occasion_options.add_item(GameText.settings_ui("settings_page.mount_occasion_preview_selector_2") + String(espec.name))
	occasion_options.item_selected.connect(func(index: int):
		if advanced_open and index >= 0 and index < _occasion_entries.size():
			var entry: Dictionary = _occasion_entries[index]
			occasion_chosen.emit(String(entry.fest), String(entry.ev)))


## Selects the matching festival/special-event override in the developer climate preview dropdown.
func show_occasion(fest_override: String, ev_override: String) -> void:
	if occasion_options == null:
		return
	var target := 0
	for i in _occasion_entries.size():
		var e: Dictionary = _occasion_entries[i]
		if String(e.fest) == fest_override and String(e.ev) == ev_override:
			target = i
			break
	occasion_options.select(target)


func _nav_style(active: bool, hover := false) -> StyleBox:
	var style := FolioTabStyle.new()
	style.active = active
	style.hovered = hover
	style.content_margin_left = 14.0
	style.content_margin_right = 20.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _arrange() -> void:
	if not is_node_ready():
		return
	compact = false
	vertical = false
	add_theme_constant_override("separation", 0)

	# Align Navigation width to exact pixel book spine (182/560 = 32.5% -> 364px at 1120px).
	var spine_px := maxf(336.0, roundf(size.x * float(DeskArt.SPINE_X) / float(DeskArt.W))) if size.x > 600.0 else 364.0
	nav_panel.custom_minimum_size.x = spine_px
	nav_panel.size_flags_horizontal = Control.SIZE_FILL
	nav_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Margins align strictly inside the left & right pixel-art washi classical frames!
	var nav_style: StyleBox = nav_panel.get_theme_stylebox("panel")
	if nav_style != null:
		nav_style.content_margin_left = 84.0
		nav_style.content_margin_right = 32.0
		nav_style.content_margin_top = 74.0
		nav_style.content_margin_bottom = 78.0

	var main_style: StyleBox = main_panel.get_theme_stylebox("panel")
	if main_style != null:
		main_style.content_margin_left = 44.0
		main_style.content_margin_right = 84.0
		main_style.content_margin_top = 76.0
		main_style.content_margin_bottom = 74.0

	var nav_body: BoxContainer = $Navigation/Body
	nav_body.vertical = true
	nav_body.add_theme_constant_override("separation", 8)
	nav_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_list.vertical = true
	nav_buttons[4].visible = advanced_open
	# Keep left-page specimen plate neatly sized whether 4 or 5 tabs are visible.
	folio_plate.custom_minimum_size.y = 156 if advanced_open else 192
	_sync_switches()

	var nav_focus := UI.ornament("00000000", "9e4232", 4, "focus")
	for i in nav_buttons.size():
		var button: Button = nav_buttons[i]
		var active := i == selected_section
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.set_copy(button, SECTIONS[i].title)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.theme_type_variation = "Button"
		button.custom_minimum_size.y = 36
		button.add_theme_stylebox_override("normal", _nav_style(active, false))
		button.add_theme_stylebox_override("hover", _nav_style(active, true))
		button.add_theme_stylebox_override("pressed", _nav_style(true, false))
		button.add_theme_stylebox_override("hover_pressed", _nav_style(true, true))
		button.add_theme_stylebox_override("focus", nav_focus)
		var text_col := UI.SEAL_PRESSED if active else UI.INK
		var hover_col := UI.SEAL_PRESSED if active else UI.INK
		button.add_theme_color_override("font_color", text_col)
		button.add_theme_color_override("font_focus_color", hover_col)
		button.add_theme_color_override("font_hover_color", hover_col)
		button.add_theme_color_override("font_pressed_color", UI.SEAL_PRESSED)
		button.add_theme_color_override("font_hover_pressed_color", UI.SEAL_PRESSED)

	queue_redraw()
	if is_instance_valid(main_panel):
		main_panel.queue_redraw()


## Steps forward (`+1`) or backward (`-1`) across currently visible folio sections (wrapping around).
func step_section(delta: int) -> bool:
	var count := 5 if advanced_open else 4
	if count <= 1:
		return false
	var next_idx := posmod(selected_section + delta, count)
	if next_idx == selected_section:
		return false
	select_section(next_idx, false)
	return true


## Activates a folio section by index (`0..4`). Pass `silent = true` to suppress paper sound and turn motion.
func select_section(index: int, silent := false) -> void:
	if index < 0 or index >= sections.size():
		return
	if index == 4 and not advanced_open:
		return
	var prev_idx := selected_section
	var changed := index != selected_section
	selected_section = index
	if _flip_tween != null and _flip_tween.is_running():
		_flip_tween.kill()
	for i in sections.size():
		var sec: Control = sections[i]
		sec.visible = i == index
		sec.modulate.a = 1.0
		if sec.get_child_count() > 0:
			var body := sec.get_child(0) as Control
			if body != null:
				body.position.x = 0.0
		nav_buttons[i].set_pressed_no_signal(i == index)
	if is_instance_valid(folio_plate):
		folio_plate.set_section(index)
	if index == 3:
		_sync_controls_keycaps()
	_arrange()
	if changed and not silent:
		_play_sound("volume_turn")
		if _motion_enabled and not _display_reduced and is_inside_tree():
			var target: Control = sections[index]
			var body := target.get_child(0) as Control if target.get_child_count() > 0 else null
			var dir := 1.0 if index > prev_idx else -1.0
			target.modulate.a = 0.65
			_flip_tween = TweenSlots.restart_tween(self, &"flip_tween").set_parallel(true)
			_flip_tween.tween_property(target, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			if body != null:
				body.position.x = dir * 6.0
				_flip_tween.tween_property(body, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Switches to the section owning `control` (enabling developer mode if needed) and scrolls it into view.
func reveal_control(control: Control) -> void:
	# Allows deep links and keyboard helpers to reveal the real category first.
	for i in sections.size():
		if sections[i].is_ancestor_of(control):
			if i == 4 and not advanced_open:
				_change_developer_mode(true)
			select_section(i, true)
			sections[i].call_deferred("ensure_control_visible", control)
			return


## Refreshes label text and font colors on all Settings wooden toggle bolts after programmatic state updates.
func sync_switches() -> void:
	var paired_labels := {
		$Main/Body/Pages/Display/Content/UiSfxRow/Battle: GameText.settings_ui("settings_page.sync_switches.battle"),
		$Main/Body/Pages/Display/Content/Pinned/DockPinned: GameText.settings_ui("settings_page.sync_switches"),
		$Main/Body/Pages/Display/Content/Pinned/Value: GameText.settings_ui("settings_page.sync_switches_2"),
		$Main/Body/Pages/Display/Content/UiSfxRow/Value: GameText.settings_ui("settings_page.sync_switches_3"),
		$Main/Body/Pages/Display/Content/UiSfxRow/AmbientAudio: GameText.settings_ui("settings_page.sync_switches_4"),
		$Main/Body/Pages/Display/Content/Companion/Bubbles: GameText.settings_ui("settings_page.sync_switches_bubbles"),
		$Main/Body/Pages/Display/Content/Companion/StartCompact: GameText.settings_ui("settings_page.sync_switches_start_compact"),
	}
	for button in _switches():
		UI.Typography.apply(button, &"caption")
		if paired_labels.has(button):
			UI.set_copy(button, paired_labels[button])
			var pcol := UI.INK if button.button_pressed else NOTE_INK
			for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
				button.add_theme_color_override(state, pcol)
		else:
			UI.set_copy(button, GameText.settings_ui("settings_page.sync_switches.button_text") if button.button_pressed else GameText.settings_ui("settings_page.sync_switches.button_text_2"))
			var color := UI.GREEN if button.button_pressed else NOTE_INK
			for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
				button.add_theme_color_override(state, color)

		# CheckButton's hover style needs room for both the full text and the wooden bolt.
		var font := button.get_theme_font("font")
		var font_size := button.get_theme_font_size("font_size")
		var text_width := UI.Typography.text_width(font, button.text, font_size)
		var icon_width := button.get_theme_icon("checked").get_width()
		var padding := button.get_theme_stylebox("hover").get_minimum_size().x
		button.custom_minimum_size.x = ceilf(text_width + icon_width + padding + button.get_theme_constant("h_separation"))


func _sync_switches() -> void:
	sync_switches()


func snapshot_domains() -> Array[String]:
	return ["common", "calendar", "economy"]


func snapshot_context_keys() -> Array[String]:
	return ["restore_available", "backup_info", "save_status", "save_failed"]


func present_snapshot(snapshot: Dictionary, context: Dictionary) -> void:
	var has_backup := bool(context.get("restore_available", false))
	_present_economy(snapshot)
	restore_button.disabled = not has_backup
	UI.set_copy(restore_hint, _format_backup_hint(has_backup, context.get("backup_info", {})))
	_present_archive_meta(snapshot)
	present_save_status(snapshot, String(context.get("save_status", GameText.interface("game_view.save_status"))), bool(context.get("save_failed", false)), has_backup)


func present_save_status(snapshot: Dictionary, save_status: String, save_failed: bool, restore_available: bool) -> void:
	var testing := bool(snapshot.get("economy", {}).get("test_mode", false))
	var status := GameText.settings_ui("settings_page.present_save_status.status") if save_status == GameText.interface("game_view.save_status") else save_status
	if testing:
		status = GameText.settings_ui("settings_page.present_save_status.status_2")
	show_save_status(status, save_failed or testing)
	sync_archive_preview(save_failed, testing, restore_available)


func _present_economy(snapshot: Dictionary) -> void:
	if economy_button == null or economy_summary == null:
		return
	var data: Dictionary = snapshot.get("economy", {})
	var enabled := bool(data.get("test_mode", false))
	UI.set_copy(economy_button, GameText.settings_ui("settings_page.present_economy.economy_button_text") % (GameText.settings_ui("settings_page.present_economy.economy_button_text_2") if enabled else GameText.settings_ui("settings_page.present_economy.economy_button_text_3")))
	if enabled:
		var brass_normal := UI.padded_ornament("ead092", "946b32", 12.0, 5.0, "button", true)
		var brass_hover := UI.padded_ornament("f2dba4", "946b32", 12.0, 5.0, "button", true)
		economy_button.add_theme_stylebox_override("normal", brass_normal)
		economy_button.add_theme_stylebox_override("hover", brass_hover)
		economy_button.add_theme_stylebox_override("pressed", brass_normal)
		economy_button.add_theme_stylebox_override("hover_pressed", brass_hover)
		for col in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			economy_button.add_theme_color_override(col, UI.INK)
	else:
		UI.style_tablet_button(economy_button, 12.0, 5.0)
	if economy_repair_button != null:
		# 没有脏痕迹时按钮就是灰的：让"要不要点"变成看得见的事实，而不是点了才知道。
		economy_repair_button.disabled = enabled or not bool(data.get("pollution", false))
	var body := String(data.get("summary", GameText.settings_ui("settings_page.present_economy.body")))
	if body.ends_with("。"):
		body = body.left(body.length() - 1)
	var path := String(data.get("path", ""))
	if not path.is_empty():
		body += "\n" + path
	UI.set_copy(economy_summary, body)
	sync_economy_preview(enabled, bool(data.get("pollution", false)))


func _format_backup_hint(restore_available: bool, backup_info: Dictionary) -> String:
	if not restore_available:
		return CopyCatalog.HELP["no_backup_short"]
	var ts := int(backup_info.get("unix", 0))
	if ts > 0:
		var tz_bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var dt := Time.get_datetime_dict_from_unix_time(ts + tz_bias)
		return GameText.settings_ui("settings_page.format_backup_hint") % [
			int(dt.year), int(dt.month), int(dt.day), int(dt.hour), int(dt.minute)]
	return GameText.settings_ui("settings_page.format_backup_hint_2")


func _present_archive_meta(snapshot: Dictionary) -> void:
	var day_num := maxi(1, int(snapshot.get("journey_day", 1)))
	var camp_lv := int(snapshot.get("camp", {}).get("level", 1))
	var members_dict: Dictionary = snapshot.get("members", {})
	var owned := 0
	for entry in members_dict.values():
		if entry is Dictionary and bool(entry.get("owned", false)):
			owned += 1
	var region_idx := int(snapshot.get("region", 0)) + 1
	var stage_num := int(snapshot.get("stage", 1))
	show_archive_meta(GameText.settings_ui("settings_page.present_archive_meta") % [
		day_num, camp_lv, maxi(1, owned), region_idx, stage_num])


func apply_environment_context(env: Dictionary) -> void:
	match env.get("display_event", &""):
		&"conditions":
			show_conditions(env.conditions, int(env.season_override), int(env.weather_override))
			show_occasion(String(env.festival_override), String(env.event_override))
		&"clock":
			camp_time.set_value_no_signal(int(env.display_minute))
			UI.set_copy(camp_time_label, String(env.clock_text))
			show_time(camp_time_label.text, float(env.temperature))
			show_atmosphere(env.overrides, float(env.wind), env.target_rates, float(env.temperature))


func _mount_diagnostic_export_button() -> void:
	var host: Control = $Main/Body/Pages/Developer/Content/TestActions
	if host == null or host.has_node("DiagnosticExport"):
		return
	var btn := Button.new()
	btn.name = "DiagnosticExport"
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.set_copy(btn, GameText.settings_ui("settings_page.diagnostic_export.button"))
	UI.style_tablet_button(btn, 12.0, 5.0)
	btn.set_meta("ui_custom_audio", true)
	btn.pressed.connect(_on_diagnostic_export_pressed)
	host.add_child(btn)

func _on_diagnostic_export_pressed() -> void:
	var svc := AppServices.of(self)
	if svc == null: return
	var dir_path := "user://diagnostics"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var out_path := "%s/expedition-guild-diagnostic-%d.json" % [dir_path, int(Time.get_unix_time_from_system())]
	var err := svc.export_diagnostic_bundle(out_path, {"source": "settings_developer"})
	if svc.logger != null: svc.logger.info(&"diagnostics", "manual_export", {"ok": err == OK, "error": err})
	if svc.notifications != null:
		svc.notifications.notify((GameText.settings_ui("settings_page.diagnostic_export.ok") % out_path) if err == OK else (GameText.settings_ui("settings_page.diagnostic_export.fail") % err), &"diagnostics", "", 0)
	_play_sound("seal" if err == OK else "locked_thud")


func handle_shortcut(event: InputEventKey, _viewport: Viewport) -> bool:
	var kc := event.keycode
	var step := InputActions.tab_step(event)
	if step < 0 or kc == KEY_BRACKETLEFT:
		if has_method("step_section"):
			step_section(-1)
			return true
	elif step > 0 or kc == KEY_BRACKETRIGHT:
		if has_method("step_section"):
			step_section(1)
			return true
	return false


static func _make_leaf_icon() -> ImageTexture:
	# 12x12 autumn maple leaf & drifting spring petal pixel icon scaled 2x -> 24x24.
	var pattern := [
		"............",
		".....##.....",
		"....#HH#....",
		"..##HBBH##..",
		".#HBBBBBBH#.",
		"..#BBDDDB#..",
		"...#BDDD#...",
		"....##S#..PP",
		".....#S#.PPP",
		".....#S#..P.",
		"......#.....",
		"............",
	]
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var palette := {
		"#": Color("4b3120"), "H": Color("df7b4d"), "B": Color("c25534"),
		"D": Color("8e3824"), "S": Color("6a482c"), "P": Color("e29aa8"),
	}
	for y in 12:
		var row: String = pattern[y]
		for x in 12:
			var ch := row[x]
			if not palette.has(ch):
				continue
			var col: Color = palette[ch]
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	return ImageTexture.create_from_image(img)


static func _make_lantern_icon() -> ImageTexture:
	# 12x12 warm paper festival chochin lantern pixel icon scaled 2x -> 24x24.
	var pattern := [
		".....##.....",
		"....#KK#....",
		"...#HHHH#...",
		"..#HGGGGH#..",
		"..#GLLLLG#..",
		"..#GRRRRG#..",
		"..#GLLLLG#..",
		"..#HGGGGH#..",
		"...#DDDD#...",
		"....#KK#....",
		".....TT.....",
		".....T......",
	]
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var palette := {
		"#": Color("472d1d"), "K": Color("2f2018"), "H": Color("df6d4d"),
		"G": Color("c84b36"), "L": Color("f6ce74"), "R": Color("b33a2a"),
		"D": Color("8f2e22"), "T": Color("c99844"),
	}
	for y in 12:
		var row: String = pattern[y]
		for x in 12:
			var ch := row[x]
			if not palette.has(ch):
				continue
			var col: Color = palette[ch]
			for dy in 2:
				for dx in 2:
					img.set_pixel(x * 2 + dx, y * 2 + dy, col)
	return ImageTexture.create_from_image(img)


func _mount_camp_toys_footer(controls_content: VBoxContainer) -> void:
	if _camp_toys_card != null or controls_content == null:
		return
	var panel := PanelContainer.new()
	panel.name = "CampToysNote"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.flat_box({
		"bg_color": Color("f4ecda"),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 12.0, "content_margin_right": 12.0,
		"content_margin_top": 7.0, "content_margin_bottom": 7.0,
	}))
	panel.draw.connect(func():
		var r := Rect2(Vector2.ZERO, panel.size)
		if r.size.x > 24.0 and r.size.y > 12.0:
			panel.draw_rect(Rect2(0.0, 5.0, 2.0, r.size.y - 10.0), Color(0.56, 0.44, 0.30, 0.42)))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)
	var tag := Label.new()
	tag.theme_type_variation = "CaptionLabel"
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.set_copy(tag, GameText.settings_ui("settings_page.controls.camp_toys_heading"))
	tag.add_theme_color_override("font_color", UI.INK)
	hbox.add_child(tag)
	var note := Label.new()
	note.name = "Note"
	note.theme_type_variation = "CaptionLabel"
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.set_copy(note, GameText.settings_ui("settings_page.controls.camp_toys_note"))
	note.add_theme_color_override("font_color", NOTE_INK)
	hbox.add_child(note)
	controls_content.add_child(panel)
	_camp_toys_card = panel


## Syncs Volume 4 keycap labels live from InputActions so rebound keys stay accurate.
func _sync_controls_keycaps() -> void:
	var ctrl: Node = get_node_or_null("Main/Body/Pages/Controls/Content")
	if ctrl == null:
		return
	var grid_map := [
		["NavCard/Body/Grid/0/Key", &"nav_page_1"],
		["NavCard/Body/Grid/1/Key", &"nav_page_2"],
		["NavCard/Body/Grid/2/Key", &"nav_page_3"],
		["NavCard/Body/Grid/3/Key", &"nav_page_4"],
		["NavCard/Body/Grid/4/Key", &"nav_page_5"],
		["NavCard/Body/Grid/5/Key", &"nav_page_6"],
		["NavCard/Body/Grid/6/Key", &"nav_page_7"],
		["NavCard/Body/Grid/7/Key", &"nav_page_8"],
		["NavCard/Body/Grid/8/Key", &"nav_page_9"],
		["NavCard/Body/Grid/9/Key", &"nav_shop"],
		["NavCard/Body/Grid/10/Key", &"nav_bag"],
		["NavCard/Body/Grid/11/Key", &"toggle_mute"],
		["ActionCards/CameraCard/Body/4/Key", &"battle_pause"],
		["ActionCards/WindowCard/Body/0/Key", &"nav_back"],
	]
	for pair in grid_map:
		var lbl := ctrl.get_node_or_null(String(pair[0])) as Label
		if lbl != null:
			var txt := InputActions.display_label(pair[1])
			if not txt.is_empty():
				UI.set_copy(lbl, txt)
	var tab_lbl := ctrl.get_node_or_null("ActionCards/CameraCard/Body/0/Key") as Label
	if tab_lbl != null:
		var prev_k := InputActions.display_label(InputActions.NAV_TAB_PREV)
		var next_k := InputActions.display_label(InputActions.NAV_TAB_NEXT)
		if not prev_k.is_empty() and not next_k.is_empty():
			UI.set_copy(tab_lbl, "%s / %s" % [prev_k, next_k])
