extends ScrollContainer

signal page_turned(kind: String)
signal codex_chronicle_requested(sub_filter: String)

const CardRain = preload("res://scripts/views/almanac_rain.gd")
const CampDock = preload("res://scripts/views/camp_dock.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const WeatherIcon = preload("res://scripts/views/weather_icon.gd")
const SeasonIcon = preload("res://scripts/views/season_icon.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const Instruments = preload("res://scripts/views/almanac_instruments.gd")
const BOOK_SHADER = preload("res://assets/ui/shaders/almanac_book.gdshader")

const FORECAST_DAYS := 7
const SEASON_INKS := [Color("9e4d5e"), Color("43684a"), Color("a05030"), Color("3d6278")]
const SEASON_TINTS := [Color("f7ebe9"), Color("e8efe5"), Color("f6ecde"), Color("e7eff3")]
const SEASON_CHARS := ["春", "夏", "秋", "冬"]

const INK_DARK := Color("2d261f")
const INK_MUTED := Color("6e6251")
const INK_FAINT := Color("948874")
const VERMILION := Color("9c3e2e")
const FORECAST_INK := Color("2f574b")
const FORECAST_BG := Color("cce2d6")
const GOLD_BRASS := Color("b6863c")
const IVORY := Color("fbf5e7")

const RESOURCE_SPECS := [
	{"key": "gold", "label": "金币", "icon": "coin", "color": Color("9b6028")},
	{"key": "wood", "label": "木材", "icon": "wood", "color": Color("3b705a")},
	{"key": "iron", "label": "铁锭", "icon": "iron", "color": Color("474d56")},
	{"key": "hide", "label": "兽皮", "icon": "hide", "color": Color("7f5432")},
	{"key": "dust", "label": "晶尘", "icon": "dust", "color": Color("4a6180")},
	{"key": "ash", "label": "圣灰", "icon": "ash", "color": Color("655e53")},
	{"key": "amber", "label": "琥珀脂", "icon": "amber", "color": Color("a66c26")},
	{"key": "metals", "label": "秘银", "icon": "metal", "color": Color("3b5874")},
]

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

var dates: Array[Label] = []
var weather_icons: Array[WeatherIcon] = []
var cell_meta: Array[Dictionary] = []
var season_tabs: Array[PanelContainer] = []

var highlight: StyleBox
var tile: StyleBox
var forecast_tile: StyleBox
var muted_tile: StyleBox
var plain := StyleBoxEmpty.new()

var wind_pennant: Control
var wind_scale_ticks: Control
var wind_strength_pct := 0
var daylight_arc: Control
var wind_fill: StyleBoxFlat
var page_flip: PageFlipOverlay
var motion_enabled := true

var book_backdrop: ColorRect
var book_material: ShaderMaterial
var book_hardware: Control
var bookmark_hit: Control
var hovered_cell_index := -1
var _last_wheel_ms := 0

var hero_season := 0
var hero_daylight := Vector3.ZERO
var hero_mist := 0.0
var hero_minute := 720
var hero_moon_phase := 0.5
var hero_plaque_rect := Rect2()

# Selected day tear-off sheet nodes
var day_sheet_style: TearSheetStyleBox
var sheet_header_label: Label
var sheet_badge_label: Label
var sheet_badge_style: StyleBoxFlat
var sheet_num_label: Label
var sheet_journey_label: Label
var sheet_weather_icon: WeatherIcon
var sheet_weather_name: Label
var sheet_moon_icon: TextureRect
var sheet_moon_label: Label
var sheet_season_icon: SeasonIcon
var sheet_weather_sub: Label
var sheet_blessing_row: HBoxContainer
var sheet_blessing_label: Label
var sheet_phenomenon_label: Label
var sheet_ledger_summary: Label
var climate_chronicle := {"phenomena": [], "terms": [], "occasions": []}
var chronicle_overlay: PanelContainer
var chronicle_open := false
var chronicle_tab := "phenomena" # "phenomena" | "occasions"
var chronicle_header_label: Label
var chronicle_count_label: Label
var chronicle_tab_phenomena: Button
var chronicle_tab_occasions: Button
var chronicle_grid: GridContainer
var chronicle_terms_track: Control
var sheet_resource_grid: GridContainer
var sheet_empty_box: VBoxContainer
var sheet_empty_art: TextureRect
var sheet_empty_note: Label
var season_summary_label: Label
var season_best_day_num := -1
var _last_rendered_logs_hash := 0
var _last_hero_state_sig := ""


class FolioStyleBox extends StyleBox:
	var kind := "transparent"
	var bg_color := Color("f3ecdb")
	var accent_color := Color("9c3e2e")
	var active := false

	func _oct(rect: Rect2, cut: float) -> PackedVector2Array:
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var c := minf(cut, minf(rect.size.x, rect.size.y) / 3.0)
		return PackedVector2Array([
			Vector2(x + c, y), Vector2(r - c, y),
			Vector2(r, y + c), Vector2(r, b - c),
			Vector2(r - c, b), Vector2(x + c, b),
			Vector2(x, b - c), Vector2(x, y + c),
		])

	func _fill(canvas: RID, points: PackedVector2Array, color: Color) -> void:
		if color.a > 0.0:
			RenderingServer.canvas_item_add_polygon(canvas, points, PackedColorArray([color]))

	func _line(canvas: RID, a: Vector2, b: Vector2, color: Color, width := 1.0) -> void:
		if color.a > 0.0:
			RenderingServer.canvas_item_add_line(canvas, a, b, color, width, false)

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 4.0 or rect.size.y < 4.0:
			return
		if kind == "inset":
			# Semi-translucent recessed wood-parchment tray letting real washi grain & night lamp glow through.
			var outer := _oct(rect, 3.5)
			_fill(canvas, outer, bg_color)
			_fill(canvas, _oct(Rect2(rect.position.x + 1.0, rect.position.y, rect.size.x - 2.0, minf(6.0, rect.size.y * 0.10)), 1.5), Color(0.22, 0.15, 0.08, 0.07))
			_line(canvas, Vector2(rect.position.x + 3.5, rect.position.y + 0.5), Vector2(rect.end.x - 3.5, rect.position.y + 0.5), Color(0.24, 0.17, 0.10, 0.14), 1.0)
			_line(canvas, Vector2(rect.position.x + 3.5, rect.end.y - 0.5), Vector2(rect.end.x - 3.5, rect.end.y - 0.5), Color(1.0, 0.98, 0.92, 0.52), 1.0)
			return
		if kind == "watercolor_forecast":
			# Flush celadon mineral watercolor glaze painted straight inside the woodblock ruled cell (zero detached card gap!).
			var outer := rect.grow(-0.5)
			var pts := PackedVector2Array([
				outer.position, Vector2(outer.end.x, outer.position.y),
				outer.end, Vector2(outer.position.x, outer.end.y),
			])
			var c_top := Color(0.43, 0.65, 0.57, 0.25)
			var c_bot := Color(0.45, 0.67, 0.59, 0.17)
			RenderingServer.canvas_item_add_polygon(canvas, pts, PackedColorArray([c_top, c_top, c_bot, c_bot]))
			return
		if kind == "watercolor_veil":
			# Seamless warm-parchment veil for dates beyond the 7-day astronomical horizon.
			RenderingServer.canvas_item_add_rect(canvas, rect.grow(-0.5), Color(0.46, 0.40, 0.31, 0.068))
			return
		if kind == "season":
			# Physical folded washi index slip (見出し付箋) with subtle mineral pigment underline when active.
			var tab_rect := rect if active else Rect2(rect.position + Vector2(0.0, 2.5), rect.size - Vector2(0.0, 2.5))
			if active:
				_fill(canvas, _oct(Rect2(tab_rect.position + Vector2(0.0, 1.5), tab_rect.size), 2.5), Color(0.18, 0.12, 0.07, 0.12))
			_fill(canvas, _oct(tab_rect, 2.5), bg_color)
			if active:
				_line(canvas, Vector2(tab_rect.position.x + 3.0, tab_rect.position.y + 0.5), Vector2(tab_rect.end.x - 3.0, tab_rect.position.y + 0.5), Color(1.0, 0.98, 0.93, 0.65), 1.0)
				_line(canvas, Vector2(tab_rect.position.x + 12.0, tab_rect.end.y - 1.2), Vector2(tab_rect.end.x - 12.0, tab_rect.end.y - 1.2), Color(accent_color.r, accent_color.g, accent_color.b, 0.68), 2.0)
			return
		if kind == "transparent":
			return


class HankoSealStyleBox extends StyleBox:
	## Organic carved cinnabar ink-stamp (朱印) pressed directly onto the continuous ruled washi grid.
	var stamp_texture: Texture2D

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 8.0 or rect.size.y < 8.0 or stamp_texture == null:
			return
		var stamp_rect := rect.grow(-2.5)
		RenderingServer.canvas_item_add_texture_rect(canvas, Rect2(stamp_rect.position + Vector2(0.5, 1.2), stamp_rect.size), stamp_texture.get_rid(), false, Color(0.16, 0.04, 0.02, 0.18))
		RenderingServer.canvas_item_add_texture_rect(canvas, stamp_rect, stamp_texture.get_rid(), false, Color.WHITE)


class TearSheetStyleBox extends StyleBox:
	var header_color := Color("9c3e2e")
	var paper_color := Color(0.988, 0.968, 0.916, 0.90)

	func _oct(rect: Rect2, cut: float) -> PackedVector2Array:
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var c := minf(cut, minf(rect.size.x, rect.size.y) / 3.0)
		return PackedVector2Array([
			Vector2(x + c, y), Vector2(r - c, y),
			Vector2(r, y + c), Vector2(r, b - c),
			Vector2(r - c, b), Vector2(x + c, b),
			Vector2(x, b - c), Vector2(x, y + c),
		])

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 16.0 or rect.size.y < 36.0:
			return
		# Multi-sheet stacked pad depth with gentle ambient drop shadow onto the left folio.
		var sh := Rect2(rect.position + Vector2(1.5, 5.5), rect.size - Vector2(3.0, 0.0))
		RenderingServer.canvas_item_add_polygon(canvas, _oct(sh, 3.0), PackedColorArray([Color(0.16, 0.11, 0.06, 0.14)]))
		var stack2 := Rect2(rect.position + Vector2(2.0, 3.5), rect.size - Vector2(4.0, 0.0))
		RenderingServer.canvas_item_add_polygon(canvas, _oct(stack2, 2.5), PackedColorArray([Color("d9ccb1")]))
		var stack1 := Rect2(rect.position + Vector2(1.0, 1.8), rect.size - Vector2(2.0, 0.0))
		RenderingServer.canvas_item_add_polygon(canvas, _oct(stack1, 2.5), PackedColorArray([Color("e9dec6")]))
		# Active translucent sunlit cream tear-off leaf (picks up warm lamp/dusk shading underneath)
		var leaf_pts := _oct(rect, 2.5)
		var leaf_top := paper_color
		var leaf_bot := Color(paper_color.r - 0.022, paper_color.g - 0.024, paper_color.b - 0.030, paper_color.a)
		RenderingServer.canvas_item_add_polygon(canvas, leaf_pts, PackedColorArray([
			leaf_top, leaf_top, leaf_top, leaf_bot, leaf_bot, leaf_bot, leaf_bot, leaf_top,
		]))
		# Soft lifted curl highlight & shadow at bottom-right corner
		var curl_shadow := PackedVector2Array([
			Vector2(rect.end.x - 20.0, rect.end.y),
			Vector2(rect.end.x, rect.end.y - 18.0),
			Vector2(rect.end.x, rect.end.y - 2.5),
			Vector2(rect.end.x - 2.5, rect.end.y),
		])
		RenderingServer.canvas_item_add_polygon(canvas, curl_shadow, PackedColorArray([Color(0.24, 0.17, 0.09, 0.10)]))
		# Top lacquered binding header band (30px) with top-down gradient
		var band_h := 30.0
		var band := PackedVector2Array([
			Vector2(rect.position.x + 2.5, rect.position.y),
			Vector2(rect.end.x - 2.5, rect.position.y),
			Vector2(rect.end.x, rect.position.y + 2.5),
			Vector2(rect.end.x, rect.position.y + band_h),
			Vector2(rect.position.x, rect.position.y + band_h),
			Vector2(rect.position.x, rect.position.y + 2.5),
		])
		var h_hi := header_color.lightened(0.06)
		var h_lo := header_color.darkened(0.12)
		RenderingServer.canvas_item_add_polygon(canvas, band, PackedColorArray([h_hi, h_hi, h_hi, h_lo, h_lo, h_hi]))
		RenderingServer.canvas_item_add_line(canvas,
			Vector2(rect.position.x + 3.0, rect.position.y + 0.5),
			Vector2(rect.end.x - 3.0, rect.position.y + 0.5),
			Color(1.0, 0.95, 0.85, 0.36), 1.0, false)
		# Brushed antique-brass binding eyelets with specular highlight
		var hole_y := rect.position.y + 15.0
		for hx in [rect.position.x + 17.0, rect.end.x - 17.0]:
			RenderingServer.canvas_item_add_circle(canvas, Vector2(hx, hole_y + 0.9), 3.7, Color(0.10, 0.05, 0.02, 0.45))
			RenderingServer.canvas_item_add_circle(canvas, Vector2(hx, hole_y), 3.4, Color("c9a458"))
			RenderingServer.canvas_item_add_circle(canvas, Vector2(hx - 0.5, hole_y - 0.6), 2.5, Color("ebd08e"))
			RenderingServer.canvas_item_add_circle(canvas, Vector2(hx, hole_y), 1.7, Color("382316"))
		# Perforated micro-tooth tear line beneath binding header
		var perf_y := rect.position.y + band_h + 1.5
		var px := rect.position.x + 7.0
		while px < rect.end.x - 7.0:
			RenderingServer.canvas_item_add_circle(canvas, Vector2(px, perf_y), 0.9, Color(0.36, 0.28, 0.18, 0.34))
			px += 5.5
		RenderingServer.canvas_item_add_line(canvas,
			Vector2(rect.position.x + 3.0, rect.end.y - 0.5),
			Vector2(rect.end.x - 3.0, rect.end.y - 0.5),
			Color(0.30, 0.22, 0.14, 0.15), 1.2, false)


class PageFlipOverlay extends Control:
	var active := false
	var mode := "month_next" # "month_next", "month_prev", "day_flip"
	var progress := 0.0
	var duration := 0.28
	var target_rect := Rect2()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)

	func trigger(flip_mode: String, rect: Rect2, animated: bool) -> void:
		if not animated or not rect.has_area():
			active = false
			set_process(false)
			queue_redraw()
			return
		mode = flip_mode
		target_rect = rect
		progress = 0.0
		duration = 0.22 if flip_mode == "day_flip" else 0.28
		active = true
		set_process(true)
		queue_redraw()

	func cancel() -> void:
		active = false
		progress = 0.0
		set_process(false)
		queue_redraw()

	func _process(delta: float) -> void:
		if not active:
			set_process(false)
			return
		progress += delta / maxf(0.05, duration)
		if progress >= 1.0:
			active = false
			progress = 1.0
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		if not active or not target_rect.has_area():
			return
		var t := clampf(progress, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 3.0)
		var r := target_rect
		if mode == "day_flip":
			var lift := ease_t
			var fade := 1.0 - smoothstep(0.72, 1.0, t)
			var peel_y := lerpf(r.end.y, r.position.y + 30.0, lift)
			var curl_h := sin(PI * lift) * minf(52.0, r.size.y * 0.28)
			var skew_x := sin(PI * lift) * 18.0
			var shadow_rect := Rect2(r.position.x + 2.0, maxf(r.position.y + 30.0, peel_y - 4.0), r.size.x - 4.0, minf(32.0, r.end.y - peel_y + 18.0))
			if shadow_rect.size.y > 1.0:
				draw_rect(shadow_rect, Color(0.16, 0.11, 0.07, 0.26 * fade))
			var sheet_top := maxf(r.position.y + 30.0, peel_y - curl_h)
			var poly := PackedVector2Array([
				Vector2(r.position.x, sheet_top),
				Vector2(r.end.x, sheet_top),
				Vector2(r.end.x - skew_x, peel_y),
				Vector2(r.position.x + skew_x * 0.35, peel_y),
			])
			draw_colored_polygon(poly, Color(0.955, 0.915, 0.825, 0.96 * fade))
			draw_line(Vector2(r.position.x + skew_x * 0.35, peel_y), Vector2(r.end.x - skew_x, peel_y), Color(1.0, 0.99, 0.94, 0.90 * fade), 2.2, true)
			return

		var forward := mode == "month_next"
		var u := ease_t if forward else (1.0 - ease_t)
		var fold_x := lerpf(r.end.x, r.position.x, u)
		var arc := sin(PI * u)
		var fade := 1.0 - smoothstep(0.78, 1.0, t)
		var leaf_w := clampf(arc * r.size.x * 0.38, 18.0, r.size.x * 0.44)
		var corner_lift := arc * 18.0

		var sh_left := fold_x - leaf_w * 0.50 if forward else fold_x
		var sh_w := leaf_w * 0.55 + 22.0
		var clamped_sh_l := clampf(sh_left, r.position.x, r.end.x)
		var shadow_box := Rect2(clamped_sh_l, r.position.y + 2.0, minf(sh_w, r.end.x - clamped_sh_l), r.size.y - 4.0)
		if shadow_box.size.x > 1.0:
			draw_rect(shadow_box, Color(0.14, 0.10, 0.06, 0.24 * fade * (0.4 + 0.6 * arc)))

		var edge_x := clampf(fold_x + (leaf_w if forward else -leaf_w), r.position.x, r.end.x)
		var top_y := r.position.y + 6.0
		var bot_y := r.end.y - 10.0
		var top_inner := Vector2(fold_x, top_y)
		var bot_inner := Vector2(fold_x, bot_y)
		var top_outer := Vector2(edge_x, top_y - corner_lift * 0.18)
		var bot_outer := Vector2(edge_x - (8.0 if forward else -8.0) * arc, bot_y - corner_lift * 0.28)
		var page_poly := PackedVector2Array([top_inner, top_outer, bot_outer, bot_inner])
		draw_colored_polygon(page_poly, Color(0.955, 0.922, 0.845, 0.96 * fade))
		var mid_x := lerpf(fold_x, edge_x, 0.34)
		var shade_poly := PackedVector2Array([
			top_inner, Vector2(mid_x, lerpf(top_inner.y, top_outer.y, 0.34)),
			Vector2(mid_x, lerpf(bot_inner.y, bot_outer.y, 0.34)), bot_inner,
		])
		draw_colored_polygon(shade_poly, Color(0.50, 0.41, 0.30, 0.22 * fade))
		draw_line(top_inner, bot_inner, Color(1.0, 0.99, 0.95, 0.88 * fade), 2.2, true)
		draw_line(top_outer, bot_outer, Color(0.46, 0.37, 0.26, 0.30 * fade), 1.4, true)


func _ready() -> void:
	# Open physical thread-bound Japanese almanac spread backed by custom washi/wood/lantern shader.
	var spread: HBoxContainer = $Body/Cards
	spread.resized.connect(_sync_book_surface)
	spread.sort_children.connect(_sync_book_surface)

	var left_edge := Control.new()
	left_edge.name = "LeftEdgePad"
	left_edge.custom_minimum_size = Vector2(22, 0)
	left_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(left_edge)
	spread.move_child(left_edge, 0)

	# Mount shader-driven walnut desk + woven bookcloth + 3D curved washi spread behind all book pages.
	book_backdrop = ColorRect.new()
	book_backdrop.name = "BookShaderSurface"
	book_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_material = ShaderMaterial.new()
	book_material.shader = BOOK_SHADER
	book_backdrop.material = book_material
	left_edge.add_child(book_backdrop)

	# Hardware layer drawing antique brass corner-caps, hemp spine stitches & crimson silk bookmark.
	book_hardware = Control.new()
	book_hardware.name = "BookHardware"
	book_hardware.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_hardware.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	book_hardware.draw.connect(_draw_book_hardware)
	left_edge.add_child(book_hardware)

	# Clickable silk bookmark hitbox tucked cleanly below the center spine -> jumps to Today!
	bookmark_hit = Control.new()
	bookmark_hit.name = "SilkBookmarkHit"
	bookmark_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	bookmark_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bookmark_hit.tooltip_text = "点击朱红书签返回今日"
	bookmark_hit.gui_input.connect(_on_bookmark_input)
	left_edge.add_child(bookmark_hit)

	var spine_gutter := Control.new()
	spine_gutter.name = "SpineGutter"
	spine_gutter.custom_minimum_size = Vector2(30, 0)
	spine_gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(spine_gutter)
	spread.move_child(spine_gutter, 2)

	var right_edge := Control.new()
	right_edge.name = "RightEdgePad"
	right_edge.custom_minimum_size = Vector2(22, 0)
	right_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread.add_child(right_edge)

	var details: VBoxContainer = $Body/Cards/Details
	var top_pad := Control.new()
	top_pad.custom_minimum_size = Vector2(0, 8)
	top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(top_pad)
	details.move_child(top_pad, 0)
	var bot_pad := Control.new()
	bot_pad.custom_minimum_size = Vector2(0, 14)
	bot_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_child(bot_pad)

	var month_pad := FolioStyleBox.new()
	month_pad.kind = "transparent"
	month_pad.content_margin_left = 4
	month_pad.content_margin_right = 4
	month_pad.content_margin_top = 12
	month_pad.content_margin_bottom = 16
	$Body/Cards/Month.add_theme_stylebox_override("panel", month_pad)
	$Body/Cards/Month.gui_input.connect(_on_month_wheel)

	var inset_tray := _make_inset_tray(12, 8, 6, 6)
	$Body/Cards/Details/Wind.add_theme_stylebox_override("panel", inset_tray)
	$Body/Cards/Details/Report.add_theme_stylebox_override("panel", inset_tray)

	details.add_theme_constant_override("separation", 7)
	_build_day_sheet()

	# Hero pixel ukiyo-e veranda panorama + suspended charred-cedar lacquer plaque.
	var hero: VBoxContainer = $Body/Hero
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.draw.connect(_draw_hero)
	hero.resized.connect(hero.queue_redraw)
	hero.sort_children.connect(hero.queue_redraw)
	$Body/Hero/Weather/Icon.bright = true
	for lbl in [$Body/Hero/Temperature, $Body/Hero/Weather/Conditions, $Body/Hero/Date/DateTime]:
		lbl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	$Body/Hero/Temperature.add_theme_color_override("font_color", IVORY)
	$Body/Hero/Weather/Conditions.add_theme_color_override("font_color", Color("f4ead4"))
	$Body/Hero/Date/DateTime.add_theme_color_override("font_color", Color("dfd2b6"))

	# High-craft Brass & Walnut Wind Vane + Compass Dial inside Left Folio
	var wind_panel: PanelContainer = $Body/Cards/Details/Wind
	var wind_content: VBoxContainer = $Body/Cards/Details/Wind/Content
	wind_content.get_node("Heading").add_theme_color_override("font_color", INK_MUTED)
	wind_content.get_node("Value").add_theme_color_override("font_color", INK_DARK)
	var wind_holder := Control.new()
	wind_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wind_panel.add_child(wind_holder)
	wind_pennant = Instruments.BrassWindVane.new()
	wind_holder.add_child(wind_pennant)
	wind_pennant.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	wind_pennant.offset_left = -172
	wind_pennant.offset_right = 0
	wind_pennant.offset_top = 0
	wind_pennant.offset_bottom = 0

	var meter: ProgressBar = wind_content.get_node("Strength")
	meter.visible = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.32, 0.24, 0.16, 0.18)
	track.set_border_width_all(0)
	track.set_corner_radius_all(2)
	meter.add_theme_stylebox_override("background", track)
	wind_fill = StyleBoxFlat.new()
	wind_fill.bg_color = Color("526448")
	wind_fill.set_corner_radius_all(2)
	meter.add_theme_stylebox_override("fill", wind_fill)

	# Engraved 5-notch brass Beaufort wind scale replacing the flat modern progress bar
	wind_scale_ticks = Control.new()
	wind_scale_ticks.custom_minimum_size = Vector2(96, 10)
	wind_scale_ticks.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	wind_scale_ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wind_scale_ticks.draw.connect(_draw_wind_scale_ticks)
	wind_content.add_child(wind_scale_ticks)

	# High-craft Brass Sundial + Integrated 24h Diurnal Thermal Curve inside Left Folio
	var report_panel: PanelContainer = $Body/Cards/Details/Report
	var report_content: VBoxContainer = $Body/Cards/Details/Report/Content
	report_content.get_node("Heading").add_theme_color_override("font_color", INK_MUTED)
	report_content.get_node("Clock").add_theme_color_override("font_color", INK_DARK)
	report_content.get_node("Age").add_theme_color_override("font_color", VERMILION)
	var arc_holder := Control.new()
	arc_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	report_panel.add_child(arc_holder)
	daylight_arc = Instruments.BrassSundialThermo.new()
	arc_holder.add_child(daylight_arc)
	daylight_arc.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	daylight_arc.offset_left = -172
	daylight_arc.offset_right = 0
	daylight_arc.offset_top = 0
	daylight_arc.offset_bottom = 0

	# Right folio header, clickable chronicle summary, and borderless Samurai paper nav buttons.
	$Body/Cards/Month/Content/Nav/Title.add_theme_color_override("font_color", INK_DARK)
	$Body/Cards/Month/Content/Footer.add_theme_color_override("font_color", INK_MUTED)
	$Body/Cards/Month/Content/Footer.draw.connect(_draw_footer_legend)
	for button in $Body/Cards/Month/Content/Nav.get_children():
		if button is Button:
			_style_nav_button(button)

	# Continuous woodblock-ruled washi grid:
	# Normal days show real kozo paper straight through; Forecast uses feathered celadon watercolor; Today uses carved cinnabar hanko!
	var grid: GridContainer = $Body/Cards/Month/Content/Grid
	grid.draw.connect(_draw_ruled_ledger_grid)
	grid.resized.connect(grid.queue_redraw)

	var tile_box := FolioStyleBox.new()
	tile_box.kind = "transparent"
	tile_box.content_margin_left = 9
	tile_box.content_margin_right = 5
	tile_box.content_margin_top = 5
	tile_box.content_margin_bottom = 3
	tile = tile_box

	var forecast_box := FolioStyleBox.new()
	forecast_box.kind = "watercolor_forecast"
	forecast_box.content_margin_left = 9
	forecast_box.content_margin_right = 5
	forecast_box.content_margin_top = 5
	forecast_box.content_margin_bottom = 3
	forecast_tile = forecast_box

	var muted_box := FolioStyleBox.new()
	muted_box.kind = "watercolor_veil"
	muted_box.content_margin_left = 9
	muted_box.content_margin_right = 5
	muted_box.content_margin_top = 5
	muted_box.content_margin_bottom = 3
	muted_tile = muted_box

	var seal_box := HankoSealStyleBox.new()
	seal_box.stamp_texture = AlmanacArt.hanko_today_texture()
	seal_box.content_margin_left = 9
	seal_box.content_margin_right = 5
	seal_box.content_margin_top = 5
	seal_box.content_margin_bottom = 3
	highlight = seal_box

	for season in Calendar.SEASONS.size():
		_add_season(season)
	# 纯四季历法：每季固定 30 日（6 列 × 5 行），连续宣纸墨罫排版。
	for i in Calendar.DAYS_PER_SEASON:
		var cell := _cell()
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		cell.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		cell.custom_minimum_size = Vector2(52, 46)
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
		icon.offset_left = -27
		icon.offset_right = -7
		icon.offset_top = -12
		icon.offset_bottom = 8
		weather_icons.append(icon)
		dates.append(cell)
		cell_meta.append({})

	page_flip = PageFlipOverlay.new()
	page_flip.top_level = true
	page_flip.z_index = 20
	add_child(page_flip)

	$Body/Cards/Month/Content/Nav/Prev.pressed.connect(func():
		_browse(-4 if Input.is_key_pressed(KEY_SHIFT) else -1))
	$Body/Cards/Month/Content/Nav/Next.pressed.connect(func():
		_browse(4 if Input.is_key_pressed(KEY_SHIFT) else 1))
	$Body/Cards/Month/Content/Nav/Prev.tooltip_text = "上一季（按住 Shift 跳上一年）"
	$Body/Cards/Month/Content/Nav/Next.tooltip_text = "下一季（按住 Shift 跳下一年）"
	var today_btn: Button = $Body/Cards/Month/Content/Nav/Today
	today_btn.text = "回今日"
	today_btn.tooltip_text = "回到今日（快捷键 T / Home，或点中缝朱红书签）"
	today_btn.pressed.connect(show_today)
	var nav := $Body/Cards/Month/Content/Nav
	season_summary_label = Label.new()
	season_summary_label.name = "SeasonSummary"
	season_summary_label.theme_type_variation = "CaptionLabel"
	season_summary_label.add_theme_font_size_override("font_size", 11)
	season_summary_label.add_theme_color_override("font_color", INK_MUTED)
	season_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	season_summary_label.mouse_filter = Control.MOUSE_FILTER_STOP
	season_summary_label.gui_input.connect(_on_season_summary_input)
	nav.add_child(season_summary_label)
	nav.move_child(season_summary_label, 1)

	var footer_lbl: Label = $Body/Cards/Month/Content/Footer
	footer_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	footer_lbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	footer_lbl.gui_input.connect(_on_footer_chronicle_input)
	_build_chronicle_overlay()

	resized.connect(_sync_page_flip_bounds)
	_sync_page_flip_bounds.call_deferred()
	_sync_book_surface.call_deferred()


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
	return false


func set_chronicle_open(open: bool) -> void:
	chronicle_open = open
	if chronicle_overlay != null:
		chronicle_overlay.visible = open
		if open:
			_refresh_chronicle_overlay()


func _on_footer_chronicle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		codex_chronicle_requested.emit("")
		get_viewport().set_input_as_handled()


func _build_chronicle_overlay() -> void:
	var month_card: PanelContainer = $Body/Cards/Month
	chronicle_overlay = PanelContainer.new()
	chronicle_overlay.name = "ChronicleOverlay"
	chronicle_overlay.visible = false
	chronicle_overlay.z_index = 12
	chronicle_overlay.clip_contents = true
	chronicle_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.964, 0.935, 0.872, 0.985)
	st.set_corner_radius_all(4)
	st.set_border_width_all(0)
	st.shadow_color = Color(0.14, 0.09, 0.05, 0.20)
	st.shadow_size = 10
	st.shadow_offset = Vector2(0, 3)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 12
	st.content_margin_bottom = 10
	chronicle_overlay.add_theme_stylebox_override("panel", st)
	month_card.add_child(chronicle_overlay)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	chronicle_overlay.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)

	chronicle_header_label = Label.new()
	chronicle_header_label.text = "岁时御朱印帖"
	chronicle_header_label.theme_type_variation = "SectionLabel"
	chronicle_header_label.add_theme_font_size_override("font_size", 15)
	chronicle_header_label.add_theme_color_override("font_color", INK_DARK)
	head.add_child(chronicle_header_label)

	chronicle_tab_phenomena = Button.new()
	chronicle_tab_phenomena.text = "天象 12 印"
	chronicle_tab_phenomena.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_nav_button(chronicle_tab_phenomena)
	chronicle_tab_phenomena.pressed.connect(func():
		chronicle_tab = "phenomena"
		_refresh_chronicle_overlay())
	head.add_child(chronicle_tab_phenomena)

	chronicle_tab_occasions = Button.new()
	chronicle_tab_occasions.text = "节庆 12 印"
	chronicle_tab_occasions.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_nav_button(chronicle_tab_occasions)
	chronicle_tab_occasions.pressed.connect(func():
		chronicle_tab = "occasions"
		_refresh_chronicle_overlay())
	head.add_child(chronicle_tab_occasions)

	chronicle_count_label = Label.new()
	chronicle_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chronicle_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chronicle_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chronicle_count_label.theme_type_variation = "CaptionLabel"
	chronicle_count_label.add_theme_font_size_override("font_size", 12)
	chronicle_count_label.add_theme_color_override("font_color", VERMILION)
	head.add_child(chronicle_count_label)

	var open_in_codex := Button.new()
	open_in_codex.name = "OpenChronicleInCodex"
	open_in_codex.text = "图鉴详览 →"
	open_in_codex.tooltip_text = "前往异闻图鉴 · 岁时卷查看完整御朱印帖与二十四节气"
	open_in_codex.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_nav_button(open_in_codex)
	open_in_codex.pressed.connect(func():
		set_chronicle_open(false)
		codex_chronicle_requested.emit(chronicle_tab))
	head.add_child(open_in_codex)

	var close_stamp := Button.new()
	close_stamp.text = "收起"
	close_stamp.tooltip_text = "收起（Esc）"
	close_stamp.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_nav_button(close_stamp)
	close_stamp.pressed.connect(set_chronicle_open.bind(false))
	head.add_child(close_stamp)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.42, 0.33, 0.22, 0.20)
	box.add_child(rule)

	# 4 x 3 traditional square Goshuincho (御朱印帖) stamp grid
	chronicle_grid = GridContainer.new()
	chronicle_grid.columns = 4
	chronicle_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chronicle_grid.add_theme_constant_override("h_separation", 10)
	chronicle_grid.add_theme_constant_override("v_separation", 10)
	box.add_child(chronicle_grid)

	var foot_rule := ColorRect.new()
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.color = Color(0.42, 0.33, 0.22, 0.16)
	box.add_child(foot_rule)

	chronicle_terms_track = Control.new()
	chronicle_terms_track.custom_minimum_size = Vector2(0, 22)
	chronicle_terms_track.mouse_filter = Control.MOUSE_FILTER_PASS
	chronicle_terms_track.draw.connect(_draw_chronicle_terms_track)
	box.add_child(chronicle_terms_track)


func _refresh_chronicle_overlay() -> void:
	if chronicle_grid == null:
		return
	var seen_ph: Array = climate_chronicle.get("phenomena", [])
	var seen_occ: Array = climate_chronicle.get("occasions", [])
	var seen_tm: Array = climate_chronicle.get("terms", [])
	var is_occ := chronicle_tab == "occasions"
	var catalog: Array = Calendar.OCCASIONS_CATALOG if is_occ else Calendar.PHENOMENA_CATALOG
	var seen_list: Array = seen_occ if is_occ else seen_ph
	chronicle_count_label.text = "%d / %d 印" % [seen_list.size(), catalog.size()]
	if chronicle_tab_phenomena != null and chronicle_tab_occasions != null:
		chronicle_tab_phenomena.add_theme_color_override("font_color", VERMILION if not is_occ else INK_MUTED)
		chronicle_tab_occasions.add_theme_color_override("font_color", VERMILION if is_occ else INK_MUTED)
	for child in chronicle_grid.get_children():
		child.queue_free()
	for spec in catalog:
		var pid := String(spec.id)
		var pname := String(spec.name)
		var phint := String(spec.hint)
		var got := seen_list.has(pid)
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.tooltip_text = "%s（已录）\n%s" % [pname, phint] if got else "%s（未遇）\n%s" % [pname, phint]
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
		tile.add_theme_stylebox_override("panel", tst)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 5)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(vb)

		var stamp := TextureRect.new()
		stamp.texture = AlmanacArt.occasion_stamp_texture(pid, got) if is_occ else AlmanacArt.phenomenon_stamp_texture(pid, got)
		stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		stamp.custom_minimum_size = Vector2(48, 48)
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(stamp)

		var title := Label.new()
		title.text = pname
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.theme_type_variation = "SectionLabel" if got else "CaptionLabel"
		title.add_theme_font_size_override("font_size", 12)
		title.add_theme_color_override("font_color", VERMILION if got else INK_FAINT)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(title)
		chronicle_grid.add_child(tile)

	var term_tip_lines: Array[String] = ["二十四节气（已历 %d / 24）" % seen_tm.size()]
	for s_i in 4:
		var seg_names: Array[String] = []
		for t_i in range(s_i * 6, s_i * 6 + 6):
			var tn := String(Calendar.SOLAR_TERMS[t_i].name)
			seg_names.append(("●" if seen_tm.has(tn) else "○") + tn)
		term_tip_lines.append("%s：%s" % [Calendar.SEASONS[s_i], " ".join(seg_names)])
	chronicle_terms_track.tooltip_text = "\n".join(term_tip_lines)
	chronicle_terms_track.queue_redraw()


func _draw_chronicle_terms_track() -> void:
	if chronicle_terms_track == null:
		return
	var s := chronicle_terms_track.size
	if s.x < 120.0:
		return
	var seen_tm: Array = climate_chronicle.get("terms", [])
	var font: Font = Typography.CAPTION
	var fsize := 11
	var y_mid := s.y * 0.5
	var baseline := y_mid + (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	var head_txt := "节气 %d/24" % seen_tm.size()
	chronicle_terms_track.draw_string(font, Vector2(0.0, baseline), head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, INK_MUTED)
	var start_x := font.get_string_size(head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 16.0
	var avail_w := maxf(140.0, s.x - start_x - 4.0)
	var group_gap := 10.0
	var bead_pitch := minf(16.0, (avail_w - group_gap * 3.0) / 24.0)
	var cursor := start_x
	for s_i in 4:
		var col: Color = SEASON_INKS[s_i]
		for k in 6:
			var idx := s_i * 6 + k
			var tn := String(Calendar.SOLAR_TERMS[idx].name)
			var got := seen_tm.has(tn)
			var cx := cursor + float(k) * bead_pitch + bead_pitch * 0.5
			if got:
				chronicle_terms_track.draw_circle(Vector2(cx, y_mid), 3.6, Color(col.r, col.g, col.b, 0.22), true, -1, true)
				chronicle_terms_track.draw_circle(Vector2(cx, y_mid), 2.5, col, true, -1, true)
				chronicle_terms_track.draw_circle(Vector2(cx - 0.6, y_mid - 0.6), 0.9, Color(1.0, 0.98, 0.92, 0.72), true, -1, true)
			else:
				chronicle_terms_track.draw_circle(Vector2(cx, y_mid), 1.8, Color(0.42, 0.35, 0.26, 0.24), true, -1, true)
		cursor += 6.0 * bead_pitch + group_gap
		if s_i < 3:
			var div_x := cursor - group_gap * 0.5
			chronicle_terms_track.draw_line(Vector2(div_x, y_mid - 3.5), Vector2(div_x, y_mid + 3.5), Color(0.45, 0.36, 0.24, 0.22), 1.0)


func _draw_wind_scale_ticks() -> void:
	if wind_scale_ticks == null:
		return
	var s := wind_scale_ticks.size
	if s.x < 40.0:
		return
	var filled := clampi(ceili(float(wind_strength_pct) / 20.0), 0, 5)
	var active_col := VERMILION if wind_strength_pct >= 60 else (GOLD_BRASS if wind_strength_pct >= 30 else Color("526448"))
	var idle_col := Color(0.42, 0.35, 0.26, 0.20)
	var seg_w := 14.0
	var gap := 4.0
	for i in 5:
		var x0 := float(i) * (seg_w + gap)
		var is_lit := i < filled
		var h := 3.0 if is_lit else 2.0
		var y0 := (s.y - h) * 0.5
		wind_scale_ticks.draw_rect(Rect2(x0, y0, seg_w, h), active_col if is_lit else idle_col)
		if is_lit:
			wind_scale_ticks.draw_rect(Rect2(x0, y0, seg_w, 1.0), Color(1.0, 0.96, 0.86, 0.35))


func _step_selected_day(delta_days: int) -> void:
	var base := selected_day_num if selected_day_num >= 1 else today_day_num
	var target := maxi(1, base + delta_days)
	var target_season := (target - 1) / Calendar.DAYS_PER_SEASON
	var prev_season := season_index
	if target_season != season_index:
		season_index = target_season
		selected_day_num = target
		_refresh_month()
		_refresh_day_sheet()
		_trigger_month_flip(1 if season_index > prev_season else -1)
		page_turned.emit("month")
	else:
		select_day(target, true)


func _on_month_wheel(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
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
		bookmark_hit.position = Vector2(spine_x - 10.0, s.y - 24.0)
		bookmark_hit.size = Vector2(20.0, 24.0)


func _build_day_sheet() -> void:
	var sheet: PanelContainer = $Body/Cards/Details/DaySheet
	day_sheet_style = TearSheetStyleBox.new()
	day_sheet_style.content_margin_left = 14
	day_sheet_style.content_margin_right = 14
	day_sheet_style.content_margin_top = 3
	day_sheet_style.content_margin_bottom = 9
	sheet.add_theme_stylebox_override("panel", day_sheet_style)

	var details: VBoxContainer = $Body/Cards/Details
	for child_name in ["DaySheet", "Wind", "Report"]:
		var ctrl: Control = details.get_node(child_name)
		ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var content: VBoxContainer = $Body/Cards/Details/DaySheet/Content
	content.add_theme_constant_override("separation", 5)

	# 1. Tear-off header strip inside 30px perforated header band
	var header_row := HBoxContainer.new()
	header_row.custom_minimum_size = Vector2(0, 24)
	header_row.alignment = BoxContainer.ALIGNMENT_CENTER
	header_row.add_theme_constant_override("separation", 6)
	content.add_child(header_row)

	var hole_spacer_l := Control.new()
	hole_spacer_l.custom_minimum_size = Vector2(14, 1)
	header_row.add_child(hole_spacer_l)

	sheet_header_label = Label.new()
	sheet_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_header_label.theme_type_variation = "CaptionLabel"
	sheet_header_label.add_theme_font_size_override("font_size", 12)
	sheet_header_label.add_theme_color_override("font_color", IVORY)
	header_row.add_child(sheet_header_label)

	sheet_badge_label = Label.new()
	sheet_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_badge_label.theme_type_variation = "CaptionLabel"
	sheet_badge_label.add_theme_font_size_override("font_size", 11)
	sheet_badge_label.add_theme_color_override("font_color", IVORY)
	sheet_badge_style = StyleBoxFlat.new()
	sheet_badge_style.bg_color = Color(0.08, 0.04, 0.02, 0.24)
	sheet_badge_style.set_corner_radius_all(3)
	sheet_badge_style.content_margin_left = 7
	sheet_badge_style.content_margin_right = 7
	sheet_badge_style.content_margin_top = 1
	sheet_badge_style.content_margin_bottom = 2
	sheet_badge_label.add_theme_stylebox_override("normal", sheet_badge_style)
	header_row.add_child(sheet_badge_label)

	var hole_spacer_r := Control.new()
	hole_spacer_r.custom_minimum_size = Vector2(14, 1)
	header_row.add_child(hole_spacer_r)

	# 2. Focal tear-off numeral + unified daily climate range column
	var focal_row := HBoxContainer.new()
	focal_row.add_theme_constant_override("separation", 12)
	focal_row.custom_minimum_size = Vector2(0, 50)
	content.add_child(focal_row)

	var date_col := VBoxContainer.new()
	date_col.alignment = BoxContainer.ALIGNMENT_CENTER
	date_col.custom_minimum_size = Vector2(68, 0)
	date_col.add_theme_constant_override("separation", -3)
	focal_row.add_child(date_col)

	sheet_num_label = Label.new()
	sheet_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet_num_label.theme_type_variation = "DisplayLabel"
	sheet_num_label.add_theme_font_size_override("font_size", 33)
	sheet_num_label.add_theme_color_override("font_color", VERMILION)
	date_col.add_child(sheet_num_label)

	sheet_journey_label = Label.new()
	sheet_journey_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet_journey_label.theme_type_variation = "CaptionLabel"
	sheet_journey_label.add_theme_font_size_override("font_size", 11)
	sheet_journey_label.add_theme_color_override("font_color", INK_MUTED)
	date_col.add_child(sheet_journey_label)

	var v_rule := ColorRect.new()
	v_rule.custom_minimum_size = Vector2(1, 42)
	v_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v_rule.color = Color("d8cab0")
	focal_row.add_child(v_rule)

	var weather_col := VBoxContainer.new()
	weather_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weather_col.alignment = BoxContainer.ALIGNMENT_CENTER
	weather_col.add_theme_constant_override("separation", 2)
	focal_row.add_child(weather_col)

	var weather_top := HBoxContainer.new()
	weather_top.add_theme_constant_override("separation", 7)
	weather_col.add_child(weather_top)

	sheet_weather_icon = WeatherIcon.new()
	sheet_weather_icon.custom_minimum_size = Vector2(22, 22)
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

	sheet_moon_icon = TextureRect.new()
	sheet_moon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet_moon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet_moon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sheet_moon_icon.custom_minimum_size = Vector2(14, 14)
	sheet_moon_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sheet_moon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moon_row.add_child(sheet_moon_icon)

	sheet_moon_label = Label.new()
	sheet_moon_label.theme_type_variation = "CaptionLabel"
	sheet_moon_label.add_theme_font_size_override("font_size", 11)
	sheet_moon_label.add_theme_color_override("font_color", INK_MUTED)
	sheet_moon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	moon_row.add_child(sheet_moon_label)

	var weather_sub_row := HBoxContainer.new()
	weather_sub_row.add_theme_constant_override("separation", 5)
	weather_col.add_child(weather_sub_row)

	sheet_season_icon = SeasonIcon.new()
	sheet_season_icon.custom_minimum_size = Vector2(14, 14)
	sheet_season_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet_season_icon.visible = false
	weather_sub_row.add_child(sheet_season_icon)

	sheet_weather_sub = Label.new()
	sheet_weather_sub.theme_type_variation = "CaptionLabel"
	sheet_weather_sub.add_theme_font_size_override("font_size", 12)
	sheet_weather_sub.add_theme_color_override("font_color", INK_MUTED)
	weather_sub_row.add_child(sheet_weather_sub)

	# 2b. Restrained single-line pure-positive 天时 blessing & intraday phenomenon forecast strip
	sheet_blessing_row = HBoxContainer.new()
	sheet_blessing_row.add_theme_constant_override("separation", 6)
	sheet_blessing_row.visible = false
	content.add_child(sheet_blessing_row)

	sheet_blessing_label = Label.new()
	sheet_blessing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_blessing_label.theme_type_variation = "CaptionLabel"
	sheet_blessing_label.add_theme_font_size_override("font_size", 11)
	sheet_blessing_label.add_theme_color_override("font_color", Color("8f5b22"))
	sheet_blessing_row.add_child(sheet_blessing_label)

	sheet_phenomenon_label = Label.new()
	sheet_phenomenon_label.theme_type_variation = "CaptionLabel"
	sheet_phenomenon_label.add_theme_font_size_override("font_size", 11)
	sheet_phenomenon_label.add_theme_color_override("font_color", FORECAST_INK)
	sheet_blessing_row.add_child(sheet_phenomenon_label)

	# 3. Hand-ruled divider + Daily Resource Ledger heading
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color("dad0b8")
	content.add_child(rule)

	var ledger_head := HBoxContainer.new()
	ledger_head.add_theme_constant_override("separation", 6)
	content.add_child(ledger_head)

	var ledger_title := Label.new()
	ledger_title.text = "产出手记"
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

	# 4. Daily produced resources 2-column ledger grid
	sheet_resource_grid = GridContainer.new()
	sheet_resource_grid.columns = 2
	sheet_resource_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_resource_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet_resource_grid.add_theme_constant_override("h_separation", 8)
	sheet_resource_grid.add_theme_constant_override("v_separation", 4)
	content.add_child(sheet_resource_grid)

	# 5. Restrained empty-state pixel seasonal woodblock vignette + quiet 8-char note
	sheet_empty_box = VBoxContainer.new()
	sheet_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet_empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet_empty_box.add_theme_constant_override("separation", 4)
	content.add_child(sheet_empty_box)

	sheet_empty_art = TextureRect.new()
	sheet_empty_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet_empty_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet_empty_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sheet_empty_art.custom_minimum_size = Vector2(192, 108)
	sheet_empty_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet_empty_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet_empty_box.add_child(sheet_empty_art)

	sheet_empty_note = Label.new()
	sheet_empty_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sheet_empty_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_empty_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet_empty_note.theme_type_variation = "CaptionLabel"
	sheet_empty_note.add_theme_font_size_override("font_size", 12)
	sheet_empty_note.add_theme_color_override("font_color", INK_MUTED)
	sheet_empty_box.add_child(sheet_empty_note)


func _make_inset_tray(pad_l: float, pad_r: float, pad_t: float, pad_b: float) -> FolioStyleBox:
	var box := FolioStyleBox.new()
	box.kind = "inset"
	box.bg_color = Color(0.84, 0.785, 0.675, 0.44)
	box.content_margin_left = pad_l
	box.content_margin_right = pad_r
	box.content_margin_top = pad_t
	box.content_margin_bottom = pad_b
	return box


func _style_nav_button(button: Button) -> void:
	var is_today_pill := button.name == "Today"
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.61, 0.24, 0.18, 0.11) if is_today_pill else Color(0.84, 0.78, 0.67, 0.26)
	normal.set_corner_radius_all(3)
	normal.set_border_width_all(0)
	normal.content_margin_left = 8 if is_today_pill else 6
	normal.content_margin_right = 8 if is_today_pill else 6
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	var hover := normal.duplicate()
	hover.bg_color = Color(0.61, 0.24, 0.18, 0.20) if is_today_pill else Color(0.86, 0.80, 0.68, 0.56)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.61, 0.24, 0.18, 0.28) if is_today_pill else Color(0.76, 0.69, 0.56, 0.52)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.84, 0.78, 0.67, 0.12)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_color", VERMILION if is_today_pill else INK_MUTED)
	button.add_theme_color_override("font_hover_color", VERMILION)
	button.add_theme_color_override("font_pressed_color", INK_DARK)
	button.add_theme_color_override("font_disabled_color", INK_FAINT)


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
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	var first := season_index * Calendar.DAYS_PER_SEASON + 1
	select_day(first + cell_index, true)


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
		page_turned.emit("day")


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
	if not hero_plaque_rect.has_area():
		return Rect2()
	var hero: Control = $Body/Hero
	return Rect2(hero.get_global_rect().position + hero_plaque_rect.position, hero_plaque_rect.size)


func bind_window(background: ColorRect, foreground: CardRain, close_button: Button = null) -> void:
	sky = background
	rain = foreground
	rain.page = self
	rain.close_button = close_button
	var primary_eaves: Array[Control] = [$Body/Cards/Details/DaySheet, $Body/Cards/Details/Wind, $Body/Cards/Details/Report, $Body/Cards/Month]
	var roof_eaves: Array[Control] = [$Body/Cards/Details/DaySheet, $Body/Cards/Month]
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
	sky.visible = visible
	rain.visible = visible
	if not visible:
		set_chronicle_open(false)
		if page_flip != null:
			page_flip.cancel()


func _resize_sky() -> void:
	sky.material.set_shader_parameter("extent", sky.size)
	sky.get_node("Air").material.set_shader_parameter("extent", sky.size * 0.9)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if wind_pennant != null and wind_pennant.has_method("set_motion"):
		wind_pennant.set_motion(enabled)
	if book_material != null:
		book_material.set_shader_parameter("motion_enabled", float(enabled))
	if not enabled and page_flip != null:
		page_flip.cancel()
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
	style.content_margin_top = 4
	style.content_margin_bottom = 5
	style.content_margin_left = 6
	style.content_margin_right = 6
	tab.add_theme_stylebox_override("panel", style)
	season_tabs.append(tab)


func _on_season_tab_input(event: InputEvent, target_season: int) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	var year_base := (season_index / Calendar.SEASONS_PER_YEAR) * Calendar.SEASONS_PER_YEAR
	var target_idx := year_base + clampi(target_season, 0, Calendar.SEASONS_PER_YEAR - 1)
	if target_idx == season_index:
		return
	var dir := 1 if target_idx > season_index else -1
	season_index = target_idx
	_refresh_month()
	_trigger_month_flip(dir)
	page_turned.emit("month")


func _cell() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.theme_type_variation = "BodyLabel"
	label.add_theme_font_size_override("font_size", 14)
	$Body/Cards/Month/Content/Grid.add_child(label)
	return label


func present(dock: CampDock, clock: String, created_at: int, first_play_date := "", logs: Dictionary = {}, model_journey_day := 0, chronicle: Dictionary = {}) -> void:
	calendar = dock.calendar
	if not chronicle.is_empty():
		climate_chronicle = chronicle
	var state: Dictionary = dock.conditions
	var wind := dock.wind
	hero_season = int(state.season)
	hero_daylight = dock.daylight
	hero_mist = dock.weather.sky.z
	hero_minute = _parse_clock_minute(clock)
	var new_today_num := maxi(1, int(state.day))
	hero_moon_phase = float(state.get("moon_phase", Calendar.moon_phase_at(new_today_num).phase))
	current_journey_day = model_journey_day if model_journey_day >= 1 else new_today_num
	first_play_date_text = first_play_date if not first_play_date.is_empty() else _date_from_unix(created_at)
	daily_logs = logs
	var logs_hash := hash(logs)
	if rain != null:
		rain.set_conditions(dock.weather.rates.x, wind)

	var changed: bool = today.get("date") != state.date or today_day_num != new_today_num
	var forecast_changed: bool = today.get("weather") != state.weather or today.get("season") != state.season or today.get("occasion_id", "") != String(state.get("occasion_id", ""))
	var logs_changed: bool = logs_hash != _last_rendered_logs_hash
	_last_rendered_logs_hash = logs_hash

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
	if changed or forecast_changed or logs_changed:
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

	var hero := $Body/Hero
	var weather_idx := int(state.weather)
	var term := Calendar.solar_term_at(today_day_num, hero_season)
	var term_name := String(term.name)
	var term_hint := String(term.hint)
	var hero_occ_name := String(state.get("occasion_name", ""))
	var feels := Calendar.feels_like_at(dock.temperature, wind, weather_idx)
	var is_dev_preview := today_day_num != current_journey_day
	hero.get_node("Date/SeasonIcon").season = hero_season
	hero.get_node("Weather/Icon").weather = weather_idx
	hero.get_node("Weather/Icon").night = dock.daylight.x >= 0.5
	hero.get_node("Weather/Conditions").text = String(Calendar.WEATHERS[weather_idx].name)
	hero.get_node("Temperature").text = "%.1f °C" % dock.temperature
	hero.get_node("Date/DateTime").text = "%s · %s · %s" % [
		term_name,
		hero_occ_name if not hero_occ_name.is_empty() else term_hint,
		"试历" if is_dev_preview else ("体感 %d°" % roundi(feels)),
	]
	var hero_moon := Calendar.moon_phase_at(today_day_num)
	var hero_phen := String(term.get("phenology", term_hint))
	var hero_custom := String(term.get("custom", ""))
	var hero_occ_line := ("\n岁时：%s — %s" % [hero_occ_name, String((state.get("festival", {}) as Dictionary).get("desc", (state.get("special_event", {}) as Dictionary).get("desc", "")))]) if not hero_occ_name.is_empty() else ""
	hero.tooltip_text = "%s · %s（%s） · %s\n物候：%s%s%s\n气温 %.1f °C · 体感 %.1f °C\n日出 %s · 日落 %s" % [
		Calendar.format_date(today_day_num),
		term_name,
		term_hint,
		String(hero_moon.alias),
		hero_phen,
		(" · " + hero_custom) if not hero_custom.is_empty() else "",
		hero_occ_line,
		dock.temperature,
		feels,
		String(state.get("sunrise_text", "06:00")),
		String(state.get("sunset_text", "18:00")),
	]
	var hero_sig := "%d|%d|%d|%.2f|%.2f|%.1f|%.3f" % [hero_season, hero_minute, today_day_num, hero_daylight.x, hero_daylight.y, hero_mist, hero_moon_phase]
	if hero_sig != _last_hero_state_sig:
		_last_hero_state_sig = hero_sig
		hero.queue_redraw()

	var strength := roundi(absf(wind) * 100)
	wind_strength_pct = strength
	var wind_card := $Body/Cards/Details/Wind/Content
	wind_card.get_node("Heading").text = "风况 · %s" % _wind_tier(strength)
	wind_card.get_node("Strength").value = strength
	wind_card.get_node("Value").text = "静风" if strength == 0 else "%s  %d%%" % ["←" if wind < 0 else "→", strength]
	wind_card.tooltip_text = "风向 %s · 风力 %d%%（%s）" % ["偏西" if wind < 0 else ("偏东" if wind > 0 else "无风"), strength, _wind_tier(strength)]
	if wind_fill != null:
		wind_fill.bg_color = VERMILION if strength >= 60 else (Color("a77a38") if strength >= 30 else Color("526448"))
	if wind_scale_ticks != null:
		wind_scale_ticks.queue_redraw()
	if wind_pennant != null:
		wind_pennant.set_wind(wind)

	var report_card := $Body/Cards/Details/Report/Content
	var shichen := Calendar.shichen_at(hero_minute)
	report_card.get_node("Heading").text = "时刻 · %s" % String(shichen.precise)
	report_card.get_node("Clock").text = clock
	report_card.get_node("Age").text = "建营第 %d 天" % current_journey_day
	report_card.tooltip_text = "始建于 %s · 日出 %s · 日落 %s\n20 分钟一日 · 离营至多推演 24 日" % [
		first_play_date_text,
		String(state.get("sunrise_text", "06:00")),
		String(state.get("sunset_text", "18:00")),
	]
	if daylight_arc != null:
		var sun := Calendar.sun_window_at(today_day_num, hero_season)
		var curve := PackedFloat32Array()
		curve.resize(25)
		for hr in 25:
			var m_hr := minf(1439.0, float(hr * 60))
			curve[hr] = Calendar.temperature_at(hero_season, m_hr, today_day_num, weather_idx, wind)
		daylight_arc.set_state(hero_minute, hero_daylight, float(sun.sunrise), float(sun.sunset), curve, dock.temperature, hero_moon_phase, today_day_num, hero_season)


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
	for spec in RESOURCE_SPECS:
		if int(entry.get(spec.key, 0)) > 0:
			return true
	return false


func _today_season_index() -> int:
	return maxi(0, (today_day_num - 1) / Calendar.DAYS_PER_SEASON)


func show_today() -> void:
	set_chronicle_open(false)
	if not today.is_empty():
		var prev_season := season_index
		var prev_day := selected_day_num
		season_index = _today_season_index()
		selected_day_num = today_day_num
		_refresh_month()
		_refresh_day_sheet()
		if prev_season != season_index:
			_trigger_month_flip(1 if season_index > prev_season else -1)
			page_turned.emit("month")
		elif prev_day != selected_day_num and prev_day >= 1:
			_trigger_day_flip()
			page_turned.emit("day")


func _browse(change: int) -> void:
	var target := clampi(season_index + change, 0, 9999 * Calendar.SEASONS_PER_YEAR - 1)
	if target == season_index:
		return
	season_index = target
	_refresh_month()
	_trigger_month_flip(change)
	page_turned.emit("month")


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
		var warm_tab := Color("f6eedc").lerp(SEASON_TINTS[i], 0.36)
		style.bg_color = warm_tab if is_active else Color(0.86, 0.81, 0.71, 0.46)
		style.accent_color = SEASON_INKS[i]
		season_tabs[i].modulate.a = 1.0 if is_active else 0.64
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
	var clear_days := 0
	var wet_days := 0
	var observable_days := 0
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
		if not is_distant:
			observable_days += 1
			var wid := int(cond.weather)
			if wid == 0:
				clear_days += 1
			elif wid in [2, 4, 5, 6, 7, 8, 9, 11]:
				wet_days += 1

		cell.text = str(day)
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		weather_icons[i].weather = int(cond.weather)
		weather_icons[i].bright = is_today
		weather_icons[i].visible = not is_distant
		weather_icons[i].modulate.a = 0.94 if is_forecast else 1.0

		if is_today:
			cell.add_theme_stylebox_override("normal", highlight)
			cell.add_theme_color_override("font_color", IVORY)
		elif is_forecast:
			cell.add_theme_stylebox_override("normal", forecast_tile)
			cell.add_theme_color_override("font_color", FORECAST_INK)
		elif is_distant:
			cell.add_theme_stylebox_override("normal", muted_tile)
			cell.add_theme_color_override("font_color", INK_FAINT)
		else:
			cell.add_theme_stylebox_override("normal", tile)
			cell.add_theme_color_override("font_color", INK_DARK)

		var moon := Calendar.moon_phase_at(day_num)
		var fest_d: Dictionary = cond.get("festival", {})
		var ev_d: Dictionary = cond.get("special_event", {})
		var occ_short := String(cond.get("occasion_short", ""))
		var occ_name := String(cond.get("occasion_name", ""))
		var occ_kind := String(cond.get("occasion_kind", ""))
		var occ_col_hex := String(fest_d.get("color", ev_d.get("color", "9c3e2e")))
		cell_meta[i] = {
			"day_num": day_num,
			"is_today": is_today,
			"is_forecast": is_forecast,
			"is_distant": is_distant,
			"is_first_day": is_first_day,
			"has_yield": has_yield,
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
		}
		var occ_tip := ("\n%s：%s" % ["节庆" if occ_kind == "festival" else "事件", occ_name]) if not occ_name.is_empty() else ""
		if is_distant:
			cell.tooltip_text = "%s · %s · %s%s\n点击查看七日外远期" % [Calendar.format_date(day_num), String(term.name), String(moon.name), occ_tip]
		else:
			var bounds := calendar.daily_temperature_bounds(day_num, is_today)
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
			var parts: Array[String] = ["记 %d 日" % logged_days]
			if season_gold > 0:
				parts.append("金 +%s" % _format_number(season_gold))
			elif season_wood > 0:
				parts.append("木 +%s" % _format_number(season_wood))
			season_summary_label.text = " · ".join(parts)
			season_summary_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if season_best_day_num >= 1 else Control.CURSOR_ARROW
			var best_hint := "\n最丰收：第 %d 日（金 +%s，点击直达）" % [int(Calendar.date_dict(season_best_day_num).day), _format_number(best_gold)] if season_best_day_num >= 1 else ""
			season_summary_label.tooltip_text = "本季产出小计（已记 %d 日）\n金币 +%s · 木材 +%s · 胜场 %d\n已观 %d 日：晴 %d · 雨雪 %d%s" % [
				logged_days, _format_number(season_gold), _format_number(season_wood), season_battles,
				observable_days, clear_days, wet_days, best_hint,
			]
		elif observable_days > 0:
			season_summary_label.text = "晴 %d · 降水 %d" % [clear_days, wet_days]
			season_summary_label.mouse_default_cursor_shape = Control.CURSOR_ARROW
			season_summary_label.tooltip_text = "本季暂无产出手记\n已观 %d 日天象：晴天 %d · 降水 %d" % [observable_days, clear_days, wet_days]
		else:
			season_summary_label.text = ""
			season_summary_label.mouse_default_cursor_shape = Control.CURSOR_ARROW
			season_summary_label.tooltip_text = "七日之外，天象与账目未录"


func _draw_ruled_ledger_grid() -> void:
	## Draws delicate traditional Japanese woodblock interior ink rulings (墨罫) directly on continuous washi.
	## Intentionally leaves out outer box strokes to uphold borderless hand-ruled manuscript purity.
	var grid: GridContainer = $Body/Cards/Month/Content/Grid
	var s := grid.size
	if s.x < 60.0 or s.y < 60.0:
		return
	var cols := 6
	var rows := 5
	var rule_ink := Color(0.32, 0.25, 0.16, 0.145)
	var rule_fine := Color(0.32, 0.25, 0.16, 0.085)
	# Subtle top & bottom ledger header ink rules (single hairline, no enclosed rectangle box).
	grid.draw_line(Vector2(6.0, 0.5), Vector2(s.x - 6.0, 0.5), Color(0.45, 0.28, 0.20, 0.22), 1.0)
	grid.draw_line(Vector2(6.0, s.y - 0.5), Vector2(s.x - 6.0, s.y - 0.5), Color(0.32, 0.25, 0.16, 0.16), 1.0)
	# Interior horizontal woodblock rules
	for r in range(1, rows):
		var y := roundf(s.y * float(r) / float(rows)) + 0.5
		grid.draw_line(Vector2(6.0, y), Vector2(s.x - 6.0, y), rule_ink, 1.0)
	# Interior vertical woodblock rules
	for c in range(1, cols):
		var x := roundf(s.x * float(c) / float(cols)) + 0.5
		grid.draw_line(Vector2(x, 6.0), Vector2(x, s.y - 6.0), rule_fine, 1.0)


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
	var f: Font = Typography.CAPTION

	if hovered_cell_index == cell_index and not is_today:
		cell.draw_rect(Rect2(Vector2(2.0, 2.0), cell.size - Vector2(4.0, 4.0)), Color(0.76, 0.60, 0.34, 0.11))

	# Restrained 10x10 miniature lunar phase mark strictly on key syzygy/quarter days (Day 1/8/15/23).
	if is_key_moon:
		var moon_tex := AlmanacArt.moon_phase_icon_texture(cell_moon_phase, 10, is_today)
		cell.draw_texture_rect(moon_tex, Rect2(cell.size.x - 16.0, 6.0, 10.0, 10.0), false, Color(1.0, 1.0, 1.0, 0.92 if is_today else 0.84))

	if is_first_day:
		var tag_col := IVORY if is_today else VERMILION
		cell.draw_string(f, Vector2(9.0, cell.size.y - 6.0), "始", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tag_col)
	elif has_yield:
		var dot_col := Color("f6e1a8") if is_today else GOLD_BRASS
		cell.draw_circle(Vector2(12.0, cell.size.y - 9.0), 2.6, dot_col, true, -1, true)
		if not is_today:
			cell.draw_circle(Vector2(12.0, cell.size.y - 9.0), 4.2, Color(0.72, 0.53, 0.24, 0.18), true, -1, true)
	elif is_forecast:
		cell.draw_circle(Vector2(12.0, cell.size.y - 9.0), 2.1, Color(0.22, 0.44, 0.38, 0.58), true, -1, true)

	var occ_short := String(meta.get("occasion_short", ""))
	var occ_kind := String(meta.get("occasion_kind", ""))
	var occ_col := Color(String(meta.get("occasion_color", "9c3e2e")))
	if not occ_short.is_empty():
		var ocol := Color(0.99, 0.94, 0.80, 0.98) if is_today else occ_col
		if not is_today and bool(meta.get("is_distant", false)):
			ocol.a = 0.72
		var ow := f.get_string_size(occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		if occ_kind == "festival" and not is_today:
			cell.draw_rect(Rect2(cell.size.x - ow - 12.0, cell.size.y - 16.0, ow + 6.0, 12.0), Color(ocol.r, ocol.g, ocol.b, 0.14))
		cell.draw_string(f, Vector2(cell.size.x - ow - 9.0, cell.size.y - 6.0), occ_short, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ocol)
	elif is_term_start and not term_name.is_empty():
		var s_idx := clampi(int(meta.get("season", 0)), 0, 3)
		var tcol: Color = Color(0.99, 0.93, 0.80, 0.94) if is_today else SEASON_INKS[s_idx]
		if not is_today:
			tcol.a = 0.84
		var tw := f.get_string_size(term_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		cell.draw_string(f, Vector2(cell.size.x - tw - 9.0, cell.size.y - 6.0), term_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, tcol)
		if bool(meta.get("term_major", false)):
			cell.draw_circle(Vector2(cell.size.x - tw - 13.0, cell.size.y - 9.0), 1.6, Color(0.95, 0.85, 0.56, 0.90) if is_today else GOLD_BRASS, true, -1, true)

	# Selected day: hand-brushed cinnabar reading corner marks (朱批角印), or delicate outer gold corners on Today's carved seal
	if is_selected:
		var corner_col := Color(0.95, 0.85, 0.56, 0.86) if is_today else VERMILION
		var m := 1.8 if is_today else 4.5
		var arm := 6.5 if is_today else 7.0
		var w := cell.size.x
		var h := cell.size.y
		cell.draw_line(Vector2(m, m + arm), Vector2(m, m), corner_col, 1.8)
		cell.draw_line(Vector2(m, m), Vector2(m + arm, m), corner_col, 1.8)
		cell.draw_line(Vector2(w - m - arm, h - m), Vector2(w - m, h - m), corner_col, 1.8)
		cell.draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - arm), corner_col, 1.8)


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

	$Body/Cards/Month/Content/Nav/Today.disabled = season_index == _today_season_index() and selected_day_num == today_day_num

	if is_today:
		day_sheet_style.header_color = VERMILION
		sheet_badge_label.text = "今日 · 试历" if today_day_num != current_journey_day else "今日"
		sheet_num_label.add_theme_color_override("font_color", VERMILION)
	elif is_forecast:
		day_sheet_style.header_color = Color("3e6055")
		sheet_badge_label.text = "推算 +%d" % (day_num - today_day_num)
		sheet_num_label.add_theme_color_override("font_color", FORECAST_INK)
	elif is_first_day:
		day_sheet_style.header_color = Color("8c552b")
		sheet_badge_label.text = "初日"
		sheet_num_label.add_theme_color_override("font_color", Color("7a4620"))
	elif is_distant:
		day_sheet_style.header_color = Color("736a5c")
		sheet_badge_label.text = "未明"
		sheet_num_label.add_theme_color_override("font_color", INK_MUTED)
	else:
		day_sheet_style.header_color = Color("5a4734")
		sheet_badge_label.text = "手记"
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

	sheet_header_label.text = "%s · %s%s" % [Calendar.format_short_date(day_num), term_name, (" · " + day_occ_name) if not day_occ_name.is_empty() else ""]
	sheet_num_label.text = str(int(d.day))
	sheet_journey_label.text = ("试历第 %d 天" % day_num) if (is_today and today_day_num != current_journey_day) else ("历第 %d 天" % day_num)

	sheet_season_icon.season = season_idx
	var day_moon := Calendar.moon_phase_at(day_num)
	if sheet_moon_icon != null and sheet_moon_label != null:
		sheet_moon_icon.texture = AlmanacArt.moon_phase_icon_texture(float(day_moon.phase), 14, false)
		sheet_moon_label.text = String(day_moon.alias)
		var lum_pct := roundi(float(day_moon.illumination) * 100.0)
		sheet_moon_label.tooltip_text = "月相：%s（盈照 %d%%）" % [String(day_moon.name), lum_pct]
	if is_distant:
		sheet_weather_icon.visible = false
		sheet_weather_name.text = day_occ_name if not day_occ_name.is_empty() else "天象未明"
		sheet_weather_sub.text = "%s · %s" % [Calendar.SEASONS[season_idx], term_custom if not term_custom.is_empty() else term_hint]
		sheet_weather_sub.tooltip_text = "%s · 物候：%s" % [term_name, term_phen]
	else:
		sheet_weather_icon.visible = true
		sheet_weather_icon.weather = weather_idx
		sheet_weather_icon.bright = false
		sheet_weather_name.text = String(Calendar.WEATHERS[weather_idx].name)
		var bounds := calendar.daily_temperature_bounds(day_num, is_today)
		sheet_weather_sub.text = "%d° ~ %d°C · %s" % [roundi(bounds.x), roundi(bounds.y), term_custom if not term_custom.is_empty() else term_hint]
		sheet_weather_sub.tooltip_text = "%s · 物候：%s%s" % [term_name, term_phen, ("\n" + day_occ_desc) if not day_occ_desc.is_empty() else ""]
	if sheet_blessing_row != null:
		if is_distant:
			sheet_blessing_row.visible = not day_occ_name.is_empty()
			if not day_occ_name.is_empty():
				sheet_blessing_label.text = day_occ_name
				sheet_phenomenon_label.text = term_phen
				sheet_phenomenon_label.tooltip_text = day_occ_desc
		else:
			var bl := Calendar.climate_blessing_at(day_num, season_idx, weather_idx, float(hero_minute) if is_today else 720.0, day_fest_id, day_ev_id)
			var ph := Calendar.phenomena_at(day_num, season_idx, weather_idx, float(hero_minute) if is_today else 720.0)
			var intra: Dictionary = ph.get("intraday", {})
			var bl_title := String(bl.get("title", ""))
			var bl_short := String(bl.get("short", ""))
			var ph_tag := String(ph.get("highlight_tag", ""))
			sheet_blessing_label.text = ("%s · %s" % [bl_title, bl_short]) if not bl_title.is_empty() else ""
			var p_hpa := int(intra.get("pressure_hpa", 1013))
			var p_tr := String(intra.get("pressure_trend", "稳"))
			var hum_pct := roundi(float(intra.get("humidity", 0.5)) * 100.0)
			sheet_phenomenon_label.text = ph_tag if not ph_tag.is_empty() else ("湿 %d%% · %dhPa%s" % [hum_pct, p_hpa, p_tr])
			sheet_phenomenon_label.tooltip_text = "湿度 %d%% · 气压 %d hPa（%s）%s" % [hum_pct, p_hpa, p_tr, ("\n" + day_occ_desc) if not day_occ_desc.is_empty() else ""]
			sheet_blessing_row.visible = not sheet_blessing_label.text.is_empty() or not sheet_phenomenon_label.text.is_empty()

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
	sheet_ledger_summary.text = " · ".join(notes) if not notes.is_empty() else ("推算" if is_forecast else ("实时" if is_today else ""))

	var shown := 0
	for spec in RESOURCE_SPECS:
		var amount := int(log_entry.get(spec.key, 0))
		if amount <= 0:
			continue
		sheet_resource_grid.add_child(_build_resource_chip(spec, amount))
		shown += 1

	sheet_resource_grid.visible = shown > 0
	sheet_empty_box.visible = shown == 0
	if shown == 0:
		sheet_empty_art.texture = AlmanacArt.season_vignette_texture(season_idx)
		if is_today:
			sheet_empty_note.text = "炉火初燃，静候入账"
		elif is_forecast:
			sheet_empty_note.text = "推算所得，尚未临营"
		elif is_distant:
			sheet_empty_note.text = "七日之外，天机未明"
		else:
			sheet_empty_note.text = "此日清闲，无产出"


func _build_resource_chip(spec: Dictionary, amount: int) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.88, 0.83, 0.72, 0.34)
	style.set_border_width_all(0)
	style.border_width_bottom = 1
	style.border_color = Color(0.42, 0.34, 0.24, 0.14)
	style.set_corner_radius_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(row)

	var icon := TextureRect.new()
	icon.texture = UI.ICONS.get(String(spec.icon))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(18, 18)
	row.add_child(icon)

	var name_lbl := Label.new()
	name_lbl.text = String(spec.label)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.theme_type_variation = "CaptionLabel"
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", INK_MUTED)
	row.add_child(name_lbl)

	var val_lbl := Label.new()
	val_lbl.text = "+%s" % _format_number(amount)
	val_lbl.theme_type_variation = "BodyLabel"
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", spec.color)
	row.add_child(val_lbl)
	return chip


static func _format_number(n: int) -> String:
	var s := str(n)
	if s.length() <= 3:
		return s
	var parts: Array[String] = []
	var idx := s.length()
	while idx > 0:
		var start := maxi(0, idx - 3)
		parts.push_front(s.substr(start, idx - start))
		idx = start
	return ",".join(parts)


static func _oct_points(r: Rect2, c: float) -> PackedVector2Array:
	var cut := minf(c, minf(r.size.x, r.size.y) / 3.0)
	return PackedVector2Array([
		Vector2(r.position.x + cut, r.position.y), Vector2(r.end.x - cut, r.position.y),
		Vector2(r.end.x, r.position.y + cut), Vector2(r.end.x, r.end.y - cut),
		Vector2(r.end.x - cut, r.end.y), Vector2(r.position.x + cut, r.end.y),
		Vector2(r.position.x, r.end.y - cut), Vector2(r.position.x, r.position.y + cut),
	])


func _draw_book_hardware() -> void:
	## Draws engraved antique-brass corner-caps (角金物), traditional 4-hole hemp stitches (四目綴じ),
	## and braided vermilion silk ribbon bookmark (栞紐) over the shader-rendered book spread.
	if book_hardware == null:
		return
	var s := book_hardware.size
	if s.x < 120.0 or s.y < 100.0:
		return
	var spread: HBoxContainer = $Body/Cards
	var spine_node: Control = spread.get_node_or_null("SpineGutter")
	var spine_x: float = (spine_node.position.x + spine_node.size.x * 0.5) if spine_node != null else (s.x * 0.36)
	var cover := Rect2(Vector2(6.0, 3.0), Vector2(s.x - 12.0, s.y - 14.0))
	var paper := Rect2(cover.position + Vector2(12.0, 4.0), cover.size - Vector2(24.0, 13.0))

	# 1. Engraved antique-brass corner brackets (24x24 pixel craft flipped cleanly into all 4 corners)
	var corner_tex := AlmanacArt.brass_corner_texture()
	var cs := 24.0
	book_hardware.draw_texture_rect(corner_tex, Rect2(cover.position.x, cover.position.y, cs, cs), false)
	book_hardware.draw_texture_rect(corner_tex, Rect2(cover.end.x, cover.position.y, -cs, cs), false)
	book_hardware.draw_texture_rect(corner_tex, Rect2(cover.position.x, cover.end.y, cs, -cs), false)
	book_hardware.draw_texture_rect(corner_tex, Rect2(cover.end.x, cover.end.y, -cs, -cs), false)

	# 2. Braided crimson silk ribbon running delicately down the spine valley & peeking out the bottom
	book_hardware.draw_rect(Rect2(spine_x - 2.0, paper.position.y + 2.0, 4.0, paper.size.y - 2.0), Color(0.58, 0.19, 0.13, 0.24))
	var rib_top := paper.end.y - 2.0
	var rib_shadow := PackedVector2Array([
		Vector2(spine_x - 4.0, rib_top + 1.5),
		Vector2(spine_x + 5.0, rib_top + 1.5),
		Vector2(spine_x + 5.0, rib_top + 13.5),
		Vector2(spine_x + 0.5, rib_top + 9.0),
		Vector2(spine_x - 4.0, rib_top + 13.5),
	])
	book_hardware.draw_colored_polygon(rib_shadow, Color(0.08, 0.04, 0.02, 0.34))
	var rib := PackedVector2Array([
		Vector2(spine_x - 4.5, rib_top),
		Vector2(spine_x + 4.5, rib_top),
		Vector2(spine_x + 4.5, rib_top + 12.0),
		Vector2(spine_x, rib_top + 7.5),
		Vector2(spine_x - 4.5, rib_top + 12.0),
	])
	book_hardware.draw_colored_polygon(rib, VERMILION)
	book_hardware.draw_line(Vector2(spine_x - 1.5, rib_top + 1.0), Vector2(spine_x - 1.5, rib_top + 9.0), Color("e6c278"), 1.0)
	book_hardware.draw_line(Vector2(spine_x + 1.5, rib_top + 1.0), Vector2(spine_x + 1.5, rib_top + 9.0), Color("682218"), 1.0)

	# 3. Traditional Japanese 4-hole hemp-thread stab-binding stitches along the center crease (和綴じ四目)
	var stitch_ys := [0.14, 0.38, 0.62, 0.86]
	for ratio in stitch_ys:
		var sy := paper.position.y + paper.size.y * float(ratio)
		# Punched sewing holes
		book_hardware.draw_circle(Vector2(spine_x - 5.5, sy), 1.6, Color(0.18, 0.12, 0.07, 0.52))
		book_hardware.draw_circle(Vector2(spine_x + 5.5, sy), 1.6, Color(0.18, 0.12, 0.07, 0.52))
		# Soft cast shadow beneath twine
		book_hardware.draw_line(Vector2(spine_x - 5.5, sy + 1.2), Vector2(spine_x + 5.5, sy + 1.2), Color(0.12, 0.08, 0.04, 0.28), 1.6)
		# Natural twisted hemp cord with bright top highlight strand
		book_hardware.draw_line(Vector2(spine_x - 5.5, sy), Vector2(spine_x + 5.5, sy), Color("8c7454"), 2.0)
		book_hardware.draw_line(Vector2(spine_x - 4.5, sy - 0.6), Vector2(spine_x + 4.5, sy - 0.6), Color("cbb58f"), 0.8)


func _draw_hero() -> void:
	var hero: VBoxContainer = $Body/Hero
	var s := hero.size
	if s.x < 80.0 or s.y < 40.0:
		hero_plaque_rect = Rect2()
		return
	var dark := clampf(hero_daylight.x, 0.0, 1.0)
	var dusk := clampf(hero_daylight.y, 0.0, 1.0)

	# 1. Crisp 4x integer-scaled procedural pixel ukiyo-e landscape + veranda cedar eave.
	var pano := AlmanacArt.hero_panorama_texture(hero_season, dark, dusk, hero_mist)
	hero.draw_texture_rect(pano, Rect2(Vector2.ZERO, s), false)

	# 2. Central Charred-Cedar Lacquer Observation Signboard (縁側観天扁額) suspended from the eave.
	var temp_node: Control = hero.get_node("Temperature")
	var date_node: Control = hero.get_node("Date")
	var top_edge := temp_node.position.y - 2.0
	var bot_edge := date_node.position.y + date_node.size.y + 9.0
	var plaque_h := clampf(bot_edge - top_edge, 78.0, s.y - 10.0)
	var plaque_w := clampf(408.0, 280.0, s.x - 24.0)
	var px := (s.x - plaque_w) * 0.5
	var py := clampf(top_edge, 8.0, maxf(8.0, s.y - plaque_h - 3.0))
	hero_plaque_rect = Rect2(px, py, plaque_w, plaque_h)

	# Twin wrought-brass suspension cords & eave rings hanging from the top veranda timber beam.
	for cord_x in [px + 34.0, px + plaque_w - 34.0]:
		hero.draw_line(Vector2(cord_x, 4.0), Vector2(cord_x, py + 2.0), Color("9d7c41"), 2.0)
		hero.draw_line(Vector2(cord_x - 0.7, 4.0), Vector2(cord_x - 0.7, py + 1.0), Color("dfc27e"), 0.8)
		hero.draw_circle(Vector2(cord_x, py + 2.5), 2.8, Color("5a411a"))
		hero.draw_circle(Vector2(cord_x, py + 2.0), 1.8, Color("e0bf76"))

	# Multi-layer soft shadow behind hanging plaque
	var cut := 5.0
	hero.draw_colored_polygon(_oct_points(Rect2(hero_plaque_rect.position + Vector2(-2.0, 6.0), hero_plaque_rect.size + Vector2(4.0, 2.0)), cut + 1.0), Color(0.03, 0.04, 0.05, 0.22))
	hero.draw_colored_polygon(_oct_points(Rect2(hero_plaque_rect.position + Vector2(0.0, 3.0), hero_plaque_rect.size), cut), Color(0.04, 0.05, 0.07, 0.34))

	# Gradient dark urushi charred-cedar wood plaque body + subtle woodgrain planks
	var p_pts := _oct_points(hero_plaque_rect, cut)
	var p_top := Color(0.145, 0.135, 0.125, 0.88)
	var p_bot := Color(0.085, 0.088, 0.095, 0.90)
	hero.draw_polygon(p_pts, PackedColorArray([p_top, p_top, p_top, p_bot, p_bot, p_bot, p_bot, p_top]))
	for row_off in [16.0, 34.0, 52.0, 68.0]:
		if row_off < plaque_h - 6.0:
			hero.draw_line(
				Vector2(px + 8.0, py + row_off),
				Vector2(px + plaque_w - 8.0, py + row_off),
				Color(0.85, 0.76, 0.60, 0.045), 1.0
			)
	# Warm gold lacquer top specular bevel + lower recessed shadow lip
	hero.draw_line(hero_plaque_rect.position + Vector2(6.0, 1.0), Vector2(hero_plaque_rect.end.x - 6.0, hero_plaque_rect.position.y + 1.0), Color(0.95, 0.86, 0.66, 0.36), 1.0)
	hero.draw_line(Vector2(hero_plaque_rect.position.x + 6.0, hero_plaque_rect.end.y - 1.0), Vector2(hero_plaque_rect.end.x - 6.0, hero_plaque_rect.end.y - 1.0), Color(0.02, 0.02, 0.03, 0.48), 1.5)
	# Tiny gold maki-e corner studs inside the lacquer plaque
	for stud in [
		Vector2(px + 8.0, py + 8.0), Vector2(px + plaque_w - 8.0, py + 8.0),
		Vector2(px + 8.0, py + plaque_h - 8.0), Vector2(px + plaque_w - 8.0, py + plaque_h - 8.0),
	]:
		hero.draw_circle(stud, 1.3, Color(0.86, 0.72, 0.44, 0.45))

	if plaque_w >= 290.0:
		# Carved weathered stone cinnabar season seal on the left
		var seal_size := 30.0 if plaque_h >= 78.0 else 26.0
		var seal_rect := Rect2(hero_plaque_rect.position.x + 17.0, hero_plaque_rect.position.y + (plaque_h - seal_size) * 0.5, seal_size, seal_size)
		hero.draw_rect(Rect2(seal_rect.position + Vector2(0.0, 1.5), seal_rect.size), Color(0.04, 0.02, 0.02, 0.36))
		hero.draw_texture_rect(AlmanacArt.plaque_seal_texture(), seal_rect, false)
		var seal_font: Font = Typography.SECTION
		var glyph: String = SEASON_CHARS[clampi(hero_season, 0, 3)]
		var fsize := 15 if seal_size >= 28.0 else 13
		var gsize := seal_font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var gpos := Vector2(seal_rect.position.x + (seal_size - gsize.x) * 0.5, seal_rect.position.y + (seal_size + seal_font.get_ascent(fsize) - seal_font.get_descent(fsize)) * 0.5 - 0.5)
		hero.draw_string(seal_font, gpos, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, IVORY)
		hero.draw_line(Vector2(seal_rect.end.x + 12.0, hero_plaque_rect.position.y + 14.0), Vector2(seal_rect.end.x + 12.0, hero_plaque_rect.end.y - 14.0), Color(0.84, 0.74, 0.56, 0.20), 1.0)

		# Vertical antique-gold Shichen inscription + restrained pixel lunar phase emblem on the right
		var shichen := String(Calendar.shichen_at(hero_minute).precise)
		var col_x := hero_plaque_rect.end.x - 32.0
		var col_font: Font = Typography.CAPTION
		var col_size := 12
		var char_h := 14.5
		var moon_s := 12.0
		var block_h := char_h * shichen.length() + 4.0 + moon_s
		var start_y := hero_plaque_rect.position.y + (plaque_h - block_h) * 0.5 + col_font.get_ascent(col_size) - 1.0
		hero.draw_line(Vector2(col_x - 9.0, hero_plaque_rect.position.y + 14.0), Vector2(col_x - 9.0, hero_plaque_rect.end.y - 14.0), Color(0.82, 0.70, 0.46, 0.28), 1.0)
		for idx in shichen.length():
			var ch := shichen.substr(idx, 1)
			var cw := col_font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, col_size).x
			hero.draw_string(col_font, Vector2(col_x + (14.0 - cw) * 0.5, start_y + idx * char_h), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, col_size, Color(0.90, 0.81, 0.62, 0.92))
		var plaque_moon_y := hero_plaque_rect.position.y + (plaque_h - block_h) * 0.5 + char_h * shichen.length() + 4.0
		var plaque_moon_tex := AlmanacArt.moon_phase_icon_texture(hero_moon_phase, 12, true)
		hero.draw_texture_rect(plaque_moon_tex, Rect2(col_x + 1.0, plaque_moon_y, moon_s, moon_s), false)


func _refresh_footer_chronicle() -> void:
	var footer: Label = $Body/Cards/Month/Content/Footer
	var seen_ph: Array = climate_chronicle.get("phenomena", [])
	var seen_occ: Array = climate_chronicle.get("occasions", [])
	var seen_tm: Array = climate_chronicle.get("terms", [])
	footer.text = "       风物 %d/%d · 节庆 %d/%d · 节气 %d/24  → 图鉴" % [seen_ph.size(), Calendar.PHENOMENA_CATALOG.size(), seen_occ.size(), Calendar.OCCASIONS_CATALOG.size(), seen_tm.size()]
	var ph_lines: Array[String] = ["点击前往「异闻图鉴 · 岁时卷」（天象 %d/%d · 节庆 %d/%d · 节气 %d/24）" % [seen_ph.size(), Calendar.PHENOMENA_CATALOG.size(), seen_occ.size(), Calendar.OCCASIONS_CATALOG.size(), seen_tm.size()]]
	for spec in Calendar.PHENOMENA_CATALOG:
		var got := seen_ph.has(String(spec.id))
		ph_lines.append("%s %s — %s" % ["●" if got else "○", String(spec.name), String(spec.hint) if got else "未遇"])
	if not first_play_date_text.is_empty():
		ph_lines.append("始建 %s · 20 分一日" % first_play_date_text)
	footer.tooltip_text = "\n".join(ph_lines)
	footer.queue_redraw()
	if chronicle_open:
		_refresh_chronicle_overlay()


func _draw_footer_legend() -> void:
	var footer: Label = $Body/Cards/Month/Content/Footer
	if footer.size.x < 300.0:
		return
	var font: Font = Typography.CAPTION
	var fsize := 11
	var y_mid := footer.size.y * 0.5
	var baseline := y_mid + (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	# Miniature carved cinnabar hanko seal pill framing the clickable 风物 chronicle entry!
	var pill_w := font.get_string_size(footer.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 10.0
	var pill_r := Rect2(0.0, y_mid - 9.0, pill_w, 18.0)
	footer.draw_rect(pill_r, Color(0.85, 0.79, 0.68, 0.34))
	footer.draw_rect(Rect2(0.0, y_mid - 9.0, pill_w, 1.0), Color(1.0, 0.98, 0.92, 0.55))
	var seal_tex := AlmanacArt.mini_seal_icon_texture()
	footer.draw_texture_rect(seal_tex, Rect2(4.0, floorf(y_mid - 6.0), 12.0, 12.0), false)

	var cursor := footer.size.x - 2.0

	var items := [
		{"text": "有产出", "col": GOLD_BRASS, "kind": "dot", "text_col": INK_MUTED},
		{"text": "七日推算", "col": FORECAST_BG, "kind": "forecast", "text_col": FORECAST_INK},
		{"text": "今日", "col": VERMILION, "kind": "box", "text_col": VERMILION},
	]
	for item in items:
		var tw := font.get_string_size(String(item.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		cursor -= tw
		footer.draw_string(font, Vector2(cursor, baseline), String(item.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, item.text_col)
		if String(item.kind) == "dot":
			footer.draw_circle(Vector2(cursor - 7.0, y_mid), 2.8, item.col, true, -1, true)
			cursor -= 22.0
		elif String(item.kind) == "forecast":
			var fbox := Rect2(cursor - 13.0, y_mid - 4.5, 9.0, 9.0)
			footer.draw_rect(fbox, item.col)
			cursor -= 24.0
		else:
			var tbox := Rect2(cursor - 13.0, y_mid - 4.5, 9.0, 9.0)
			footer.draw_rect(tbox, item.col)
			cursor -= 24.0
