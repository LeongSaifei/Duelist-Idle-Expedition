class_name AlmanacChrome
extends RefCounted
## Shared visual chrome, manuscript StyleBoxes, ForecastDayRow, PageFlipOverlay,
## and book hardware / goshuin-seal renderers for the Japanese Almanac spread.

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const WeatherIcon = preload("res://scripts/views/shared/icons/weather_badge.gd")
const AlmanacArt = preload("res://scripts/views/camp/almanac/almanac_art.gd")

const SEASON_INKS := [Color("9e4d5e"), Color("43684a"), Color("a05030"), Color("3d6278")]
const SEASON_TINTS := [Color("f7ebe9"), Color("e8efe5"), Color("f6ecde"), Color("e7eff3")]
static var SEASON_CHARS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["almanac_chrome.season_chars"])

const INK_DARK := Color("2d261f")
const INK_MUTED := Color("6e6251")
const INK_FAINT := Color("7b6f5c")
const VERMILION := Color("9c3e2e")
const FORECAST_INK := Color("2f574b")
const GOLD_BRASS := Color("b6863c")
const IVORY := Color("fbf5e7")


## Draw the lower-right calendar label and return the left edge available to yield markers.
static func draw_calendar_tag(cell: Control, text: String, icon: Texture2D, icon_bounds: Rect2i) -> float:
	const FONT_SIZE := 11
	const INSET := 11.0
	const ICON_GAP := 6.0
	if text.is_empty():
		return cell.size.x - INSET

	var font: Font = Typography.CJK_SERIF
	var text_width := Typography.text_width(font, text, FONT_SIZE)
	var text_x := floorf(cell.size.x - INSET - text_width)
	var baseline := floorf(cell.size.y - INSET)
	var icon_x := text_x - ICON_GAP - icon_bounds.size.x
	var text_center := baseline - (font.get_ascent(FONT_SIZE) - font.get_descent(FONT_SIZE)) * 0.5
	var icon_y := roundf(text_center - icon_bounds.size.y * 0.5)
	cell.draw_texture_rect_region(icon, Rect2(Vector2(icon_x, icon_y), Vector2(icon_bounds.size)), Rect2(icon_bounds))
	Typography.draw_text(cell, font, Vector2(text_x, baseline), text, FONT_SIZE, INK_DARK)
	return icon_x


class FolioStyleBox extends StyleBox:
	var kind := "transparent"
	var bg_color := Color("f3ecdb")
	var accent_color := Color("9c3e2e")
	var active := false
	var hovered := false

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
		if kind == "watercolor_forecast":
			var outer := rect.grow(-0.5)
			var pts := PackedVector2Array([
				outer.position, Vector2(outer.end.x, outer.position.y),
				outer.end, Vector2(outer.position.x, outer.end.y),
			])
			var c_top := Color(0.43, 0.65, 0.57, 0.16)
			var c_bot := Color(0.45, 0.67, 0.59, 0.09)
			RenderingServer.canvas_item_add_polygon(canvas, pts, PackedColorArray([c_top, c_top, c_bot, c_bot]))
			return
		if kind == "watercolor_veil":
			RenderingServer.canvas_item_add_rect(canvas, rect.grow(-0.5), Color(0.46, 0.40, 0.31, 0.048))
			return
		if kind == "season":
			# Restrained folded handmade dyed-paper index slip (見出し付箋) — symmetric, zero left-edge noise
			var lift := 0.0 if active else (1.0 if hovered else 2.2)
			var tab_rect := Rect2(rect.position + Vector2(0.0, lift), rect.size - Vector2(0.0, lift))
			if active:
				_fill(canvas, _oct(Rect2(tab_rect.position + Vector2(0.0, 2.0), tab_rect.size), 2.5), Color(0.18, 0.12, 0.07, 0.08))
				_fill(canvas, _oct(Rect2(tab_rect.position + Vector2(0.0, 0.8), tab_rect.size), 2.5), Color(0.18, 0.12, 0.07, 0.05))
			elif hovered:
				_fill(canvas, _oct(Rect2(tab_rect.position + Vector2(0.0, 1.2), tab_rect.size), 2.5), Color(0.18, 0.12, 0.07, 0.05))
			var fill_c := bg_color.lightened(0.03) if (hovered and not active) else bg_color
			_fill(canvas, _oct(tab_rect, 2.5), fill_c)
			if active:
				_line(canvas, Vector2(tab_rect.position.x + 3.0, tab_rect.position.y + 0.5), Vector2(tab_rect.end.x - 3.0, tab_rect.position.y + 0.5), Color(1.0, 0.99, 0.94, 0.82), 1.0)
				_line(canvas, Vector2(tab_rect.position.x + 14.0, tab_rect.end.y - 1.2), Vector2(tab_rect.end.x - 14.0, tab_rect.end.y - 1.2), Color(accent_color.r, accent_color.g, accent_color.b, 0.68), 1.8)
			else:
				_line(canvas, Vector2(tab_rect.position.x + 3.0, tab_rect.position.y + 0.5), Vector2(tab_rect.end.x - 3.0, tab_rect.position.y + 0.5), Color(1.0, 0.98, 0.92, 0.36), 1.0)
				_line(canvas, Vector2(tab_rect.position.x + 2.0, tab_rect.end.y - 0.8), Vector2(tab_rect.end.x - 2.0, tab_rect.end.y - 0.8), Color(0.28, 0.21, 0.13, 0.10), 1.0)
			return


static func blessing_text(blessing: Dictionary) -> String:
	var parts := PackedStringArray()
	for spec: Array in [["gold_mult", GameText.camp_ui("almanac_chrome.blessing_text")], ["wood_mult", GameText.camp_ui("camp_recruit_dossier.present_candidate.mat_name")], ["metal_mult", GameText.camp_ui("almanac_chrome.blessing_text_2")], ["material_mult", GameText.camp_ui("almanac_chrome.blessing_text_3")]]:
		var percent := roundi((float(blessing.get(spec[0], 1.0)) - 1.0) * 100.0)
		if percent > 0:
			parts.append("%s %s" % [spec[1], CopyFormat.percent_delta(percent)])
	var discount := roundi(float(blessing.get("recruit_discount", 0.0)) * 100.0)
	if discount > 0:
		parts.append(GameText.camp_ui("almanac_chrome.blessing_text_4") % CopyFormat.percent_delta(-discount))
	return CopyFormat.join_meta(parts)


static func phenomenon_text(phenomena: Dictionary) -> String:
	var highlight := String(phenomena.get("highlight_tag", ""))
	return "" if highlight == GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_3") else highlight


class BlessingNoteStyleBox extends StyleBox:
	## Pure ink-on-washi margin stroke for 天时增益 notes (zero filled beige box!).
	var accent_color := Color("a87430")

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.y < 6.0:
			return
		RenderingServer.canvas_item_add_rect(canvas, Rect2(rect.position.x, rect.position.y + 2.0, 2.0, rect.size.y - 4.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.72))


class HankoSealStyleBox extends StyleBox:
	## Hand-carved vermilion frame-stamp with breathing washi margins pressed onto Today's cell.
	var stamp_texture: Texture2D

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 8.0 or rect.size.y < 8.0 or stamp_texture == null:
			return
		var stamp_rect := rect.grow(-0.5)
		RenderingServer.canvas_item_add_texture_rect(canvas, stamp_rect, stamp_texture.get_rid(), false, Color.WHITE)


class DayLeafStyleBox extends StyleBox:
	## Seamless borderless manuscript leaf printed straight onto the left washi folio (zero box edges).
	var accent_color := Color("9c3e2e")

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 16.0 or rect.size.y < 24.0:
			return
		RenderingServer.canvas_item_add_line(canvas,
			Vector2(rect.position.x, rect.position.y + 0.5),
			Vector2(rect.end.x, rect.position.y + 0.5),
			Color(0.38, 0.30, 0.20, 0.16), 1.0, false)
		RenderingServer.canvas_item_add_line(canvas,
			Vector2(rect.position.x, rect.position.y + 0.5),
			Vector2(rect.position.x + minf(36.0, rect.size.x * 0.16), rect.position.y + 0.5),
			Color(accent_color.r, accent_color.g, accent_color.b, 0.85), 2.0, false)


class ForecastDayRow extends Control:
	## Single row of the aligned 7-Day Japanese manuscript weather forecast scroll.
	signal day_clicked(day_num: int)
	signal day_locked(row_idx: int)
	signal day_double_clicked(day_num: int)
	signal row_hovered(row_idx: int, entering: bool)
	signal right_clicked()

	var row_index := 0
	var data := {}
	var week_min := 0.0
	var week_max := 20.0
	var hovered := false
	var keyboard_focused := false
	var locked := false
	var icon_node: WeatherIcon

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_node = WeatherIcon.new()
		icon_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_node.custom_minimum_size = Vector2(22, 22)
		add_child(icon_node)
		mouse_entered.connect(func():
			hovered = true
			row_hovered.emit(row_index, true)
			queue_redraw())
		mouse_exited.connect(func():
			hovered = false
			row_hovered.emit(row_index, false)
			queue_redraw())

	func set_row_data(p_data: Dictionary, p_wmin: float, p_wmax: float) -> void:
		data = p_data
		week_min = p_wmin
		week_max = maxf(p_wmin + 2.0, p_wmax)
		if icon_node != null:
			icon_node.weather = int(data.get("weather", 0))
			icon_node.bright = false
			icon_node.night = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var dn := int(data.get("day_num", -1))
				if dn >= 1:
					if event.double_click:
						day_double_clicked.emit(dn)
						day_clicked.emit(dn)
					else:
						day_locked.emit(row_index)
					accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				right_clicked.emit()
				accept_event()

	static func weather_column_layout(w_name: String, font: Font, has_prayer: bool, has_moon: bool) -> Dictionary:
		var name_x := 162.0
		var col2_end := 250.0
		var reserve_w := (18.0 if has_prayer else 0.0) + (13.0 if has_moon else 0.0)
		var max_name_w := maxf(32.0, col2_end - name_x - reserve_w)
		var measured_w := ceilf(Typography.text_width(font, w_name, 13)) if font != null else float(w_name.length()) * 13.0
		var drawn_w := minf(max_name_w, measured_w)
		var badge_x := floorf(name_x + drawn_w + 4.0)
		var prayer_x := badge_x
		if has_prayer:
			badge_x += 17.0
		return {
			"name_x": name_x,
			"max_name_w": max_name_w,
			"name_end_x": name_x + drawn_w,
			"prayer_x": prayer_x,
			"moon_x": badge_x,
			"col2_end": col2_end,
		}

	func _draw() -> void:
		var s := size
		if s.x < 240.0 or s.y < 28.0 or data.is_empty():
			return
		var is_today := bool(data.get("is_today", false))
		var occ_kind := String(data.get("occasion_kind", ""))
		var occ_col := Color(String(data.get("occasion_color", "9c3e2e")))
		var spell_id := String(data.get("spell_id", ""))
		var spell_day := int(data.get("spell_day", 0))
		var spell_dur := int(data.get("spell_duration", 0))
		var spell_col := Color(String(data.get("spell_color", "5c7a8a")))

		# Subtle row tint for Locked Preview, Today, Festivals, Synoptic Spells, Keyboard Focus, or Hover
		if locked and not is_today:
			draw_rect(Rect2(2.0, 1.0, s.x - 4.0, s.y - 2.0), Color(0.76, 0.58, 0.30, 0.13))
		elif hovered or keyboard_focused:
			draw_rect(Rect2(2.0, 1.0, s.x - 4.0, s.y - 2.0), Color(0.76, 0.60, 0.34, 0.10 if keyboard_focused else 0.08))
		elif is_today:
			draw_rect(Rect2(2.0, 1.0, s.x - 4.0, s.y - 2.0), Color(0.61, 0.24, 0.18, 0.045))
		elif occ_kind == "festival":
			draw_rect(Rect2(2.0, 1.0, s.x - 4.0, s.y - 2.0), Color(occ_col.r, occ_col.g, occ_col.b, 0.045))
		elif not spell_id.is_empty():
			draw_rect(Rect2(2.0, 1.0, s.x - 4.0, s.y - 2.0), Color(spell_col.r, spell_col.g, spell_col.b, 0.032))

		# Delicate bottom woodblock ruling hairline
		draw_line(Vector2(6.0, s.y - 0.5), Vector2(s.x - 6.0, s.y - 0.5), Color(0.32, 0.25, 0.16, 0.10), 1.0)
		if is_today:
			draw_rect(Rect2(2.0, 10.0, 2.0, s.y - 20.0), Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.82))
		elif locked or keyboard_focused:
			draw_rect(Rect2(2.0, 10.0, 2.0, s.y - 20.0), Color(FORECAST_INK.r, FORECAST_INK.g, FORECAST_INK.b, 0.82 if locked else 0.68))
		if not spell_id.is_empty() and spell_dur > 0:
			var y0 := 0.0 if spell_day > 1 else 7.0
			var y1 := s.y if spell_day < spell_dur else s.y - 7.0
			draw_rect(Rect2(5.5, y0, 2.5, maxf(2.0, y1 - y0)), Color(spell_col.r, spell_col.g, spell_col.b, 0.78))
			if spell_day == 1:
				draw_rect(Rect2(5.5, y0, 5.0, 1.5), Color(spell_col.r, spell_col.g, spell_col.b, 0.72))
			if spell_day == spell_dur:
				draw_rect(Rect2(5.5, y1 - 1.5, 5.0, 1.5), Color(spell_col.r, spell_col.g, spell_col.b, 0.72))

		var f_head: Font = Typography.HEADING
		var f_body: Font = Typography.BODY
		var f_cap: Font = Typography.CAPTION
		var mid_y := s.y * 0.5

		# Position WeatherIcon cleanly in Column 2
		if icon_node != null:
			icon_node.position = Vector2(134.0, floorf(mid_y - 11.0))
			icon_node.size = Vector2(22.0, 22.0)

		# Dates share the same icon-and-text row for festivals, events and solar terms.
		var rel_txt := String(data.get("rel_label", ""))
		var sub_txt := String(data.get("sub_label", ""))
		var date_marks: Array = data.get("date_marks", [])
		var has_subtitle := not date_marks.is_empty() or not sub_txt.is_empty()
		var date_baseline := mid_y - 3.0 if has_subtitle else mid_y + 4.0
		var rel_col := VERMILION if is_today else INK_DARK
		Typography.draw_text(self, f_head, Vector2(12.0, date_baseline), rel_txt, 14, rel_col)
		if not date_marks.is_empty():
			const ICON_SIZE := 14.0
			const MARK_GAP := 5.0
			const MARK_FONT_SIZE := 11
			var mark_x := 12.0
			for mark: Dictionary in date_marks:
				var icon := AlmanacArt.calendar_icon_texture(mark.id)
				draw_texture_rect(icon, Rect2(mark_x, floorf(mid_y + 3.0), ICON_SIZE, ICON_SIZE), false)
				var text_x := mark_x + ICON_SIZE + MARK_GAP
				var mark_text := String(mark.text)
				Typography.draw_text(self, f_head, Vector2(text_x, mid_y + 14.0), mark_text, MARK_FONT_SIZE, mark.color)
				mark_x = text_x + Typography.text_width(f_head, mark_text, MARK_FONT_SIZE) + 10.0
		elif not sub_txt.is_empty():
			Typography.draw_text(self, f_cap, Vector2(12.0, mid_y + 14.0), sub_txt, 11, INK_MUTED)

		# Column 2 (x = 134..250): WeatherIcon (child) + Weather Name + Teru Teru Bozu prayer talisman + Key Moon glyph
		var w_name := String(data.get("weather_name", ""))
		var has_prayer := bool(data.get("prayer_active", false))
		var has_moon := bool(data.get("is_key_moon", false))
		var col2 := weather_column_layout(w_name, f_body, has_prayer, has_moon)
		Typography.draw_bounded_text(self, f_body, Vector2(float(col2.name_x), mid_y + 5.0), w_name, HORIZONTAL_ALIGNMENT_LEFT, float(col2.max_name_w), 13, INK_DARK)
		if has_prayer:
			var p_tex := UIIcons.teru_bozu(String(data.get("prayer_mode", "")), 14)
			draw_texture_rect(p_tex, Rect2(float(col2.prayer_x), floorf(mid_y - 7.0), 14.0, 14.0), false)
		if has_moon:
			var m_tex := UIIcons.moon_phase(float(data.get("moon_phase", 0.5)), 10, false)
			draw_texture_rect(m_tex, Rect2(float(col2.moon_x), floorf(mid_y - 5.0), 10.0, 10.0), false)

		# Column 3 (x = 252..466): Normalized 8-day temperature range track & refined 5px silk gradient bar
		var t_lo := float(data.get("t_low", 5.0))
		var t_hi := float(data.get("t_high", 15.0))
		var lo_str := "%d°" % roundi(t_lo)
		var hi_str := "%d°" % roundi(t_hi)
		Typography.draw_bounded_text(self, f_cap, Vector2(252.0, mid_y + 4.0), lo_str, HORIZONTAL_ALIGNMENT_RIGHT, 26.0, 12, Color(INK_MUTED.r, INK_MUTED.g, INK_MUTED.b, 0.78))
		var bar_x0 := 284.0
		var bar_w := 142.0
		var bar_h := 5.0
		var bar_y := floorf(mid_y - bar_h * 0.5)
		draw_rect(Rect2(bar_x0, bar_y, bar_w, bar_h), Color(0.45, 0.37, 0.26, 0.10))
		var span := maxf(2.0, week_max - week_min)
		var u0 := clampf((t_lo - week_min) / span, 0.0, 1.0)
		var u1 := clampf((t_hi - week_min) / span, u0 + 0.06, 1.0)
		var seg_x0 := bar_x0 + u0 * bar_w
		var seg_x1 := bar_x0 + u1 * bar_w
		var segs := maxi(4, roundi((seg_x1 - seg_x0) / 4.0))
		for k in segs:
			var a := float(k) / float(segs)
			var b := float(k + 1) / float(segs)
			var sx0 := lerpf(seg_x0, seg_x1, a)
			var sx1 := lerpf(seg_x0, seg_x1, b)
			var temp_mid := lerpf(t_lo, t_hi, (a + b) * 0.5)
			var c := AlmanacArt.AlmanacThermalCurve._temp_color(temp_mid)
			draw_rect(Rect2(sx0, bar_y, maxf(1.0, sx1 - sx0 + 0.5), bar_h), Color(c.r, c.g, c.b, 0.86))
		if is_today and data.has("live_temp"):
			var live_u := clampf((float(data.live_temp) - week_min) / span, u0, u1)
			var dot_x := bar_x0 + live_u * bar_w
			draw_circle(Vector2(dot_x, mid_y), 3.6, VERMILION, true, -1, true)
			draw_circle(Vector2(dot_x, mid_y), 1.8, IVORY, true, -1, true)
		Typography.draw_bounded_text(self, f_cap, Vector2(bar_x0 + bar_w + 8.0, mid_y + 4.0), hi_str, HORIZONTAL_ALIGNMENT_LEFT, 32.0, 12, INK_DARK)

		# Column 4 (x = 474..s.x - 10): Strictly 1 concise high-signal highlight per row
		var bl_txt := String(data.get("blessing_tag", ""))
		var ph_txt := String(data.get("phenom_tag", ""))
		var right_edge := s.x - 10.0
		var max_tag_w := maxf(64.0, right_edge - 474.0)
		var primary_txt := ph_txt if not ph_txt.is_empty() else bl_txt
		if not primary_txt.is_empty():
			var primary_col := FORECAST_INK if not ph_txt.is_empty() else Color("8a551f")
			var draw_txt := primary_txt
			if Typography.text_width(f_cap, draw_txt, 11) > max_tag_w:
				var parts := CopyFormat.split_meta(primary_txt)
				if parts.size() > 1:
					draw_txt = parts[0]
			Typography.draw_bounded_text(self, f_cap, Vector2(474.0, mid_y + 4.0), draw_txt, HORIZONTAL_ALIGNMENT_RIGHT, max_tag_w, 11, primary_col)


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
			var peel_y := lerpf(r.end.y, r.position.y + 4.0, lift)
			var curl_h := sin(PI * lift) * minf(48.0, r.size.y * 0.26)
			var skew_x := sin(PI * lift) * 14.0
			var outer_sh := Rect2(r.position.x + 2.0, maxf(r.position.y + 4.0, peel_y - 2.0), r.size.x - 4.0, minf(34.0, r.end.y - peel_y + 20.0))
			if outer_sh.size.y > 1.0:
				draw_rect(outer_sh, Color(0.16, 0.11, 0.06, 0.09 * fade))
			var inner_sh := Rect2(r.position.x + 2.0, maxf(r.position.y + 4.0, peel_y - 3.0), r.size.x - 4.0, minf(14.0, r.end.y - peel_y + 10.0))
			if inner_sh.size.y > 1.0:
				draw_rect(inner_sh, Color(0.14, 0.09, 0.05, 0.15 * fade))
			var sheet_top := maxf(r.position.y + 4.0, peel_y - curl_h)
			var poly := PackedVector2Array([
				Vector2(r.position.x, sheet_top),
				Vector2(r.end.x, sheet_top),
				Vector2(r.end.x - skew_x, peel_y),
				Vector2(r.position.x + skew_x * 0.35, peel_y),
			])
			var c_top := Color(0.920, 0.878, 0.785, 0.90 * fade)
			var c_bot := Color(0.968, 0.935, 0.858, 0.96 * fade)
			draw_polygon(poly, PackedColorArray([c_top, c_top, c_bot, c_bot]))
			draw_line(Vector2(r.position.x + skew_x * 0.35, peel_y), Vector2(r.end.x - skew_x, peel_y), Color(1.0, 0.99, 0.95, 0.86 * fade), 1.8, true)
			return

		var forward := mode == "month_next"
		var u := ease_t if forward else (1.0 - ease_t)
		var fold_x := lerpf(r.end.x, r.position.x, u)
		var arc := sin(PI * u)
		var fade := 1.0 - smoothstep(0.78, 1.0, t)
		var leaf_w := clampf(arc * r.size.x * 0.38, 18.0, r.size.x * 0.44)
		var corner_lift := arc * 16.0

		var pen_left := fold_x - leaf_w * 0.62 if forward else fold_x
		var pen_w := leaf_w * 0.68 + 26.0
		var clamped_pen_l := clampf(pen_left, r.position.x, r.end.x)
		var pen_box := Rect2(clamped_pen_l, r.position.y + 4.0, minf(pen_w, r.end.x - clamped_pen_l), r.size.y - 8.0)
		if pen_box.size.x > 1.0:
			draw_rect(pen_box, Color(0.14, 0.10, 0.06, 0.10 * fade * (0.35 + 0.65 * arc)))
		var core_left := fold_x - leaf_w * 0.28 if forward else fold_x
		var core_w := leaf_w * 0.30 + 10.0
		var clamped_core_l := clampf(core_left, r.position.x, r.end.x)
		var core_box := Rect2(clamped_core_l, r.position.y + 6.0, minf(core_w, r.end.x - clamped_core_l), r.size.y - 12.0)
		if core_box.size.x > 1.0:
			draw_rect(core_box, Color(0.13, 0.09, 0.05, 0.14 * fade * (0.45 + 0.55 * arc)))

		var edge_x := clampf(fold_x + (leaf_w if forward else -leaf_w), r.position.x, r.end.x)
		var top_y := r.position.y + 18.0
		var bot_y := r.end.y - 20.0
		var top_inner := Vector2(fold_x, top_y)
		var bot_inner := Vector2(fold_x, bot_y)
		var top_outer := Vector2(edge_x, top_y - corner_lift * 0.18)
		var bot_outer := Vector2(edge_x - (8.0 if forward else -8.0) * arc, bot_y - corner_lift * 0.28)
		var page_poly := PackedVector2Array([top_inner, top_outer, bot_outer, bot_inner])
		var col_in := Color(0.935, 0.896, 0.812, 0.94 * fade)
		var col_out := Color(0.968, 0.938, 0.865, 0.96 * fade)
		draw_polygon(page_poly, PackedColorArray([col_in, col_out, col_out, col_in]))
		var mid_x := lerpf(fold_x, edge_x, 0.32)
		var shade_poly := PackedVector2Array([
			top_inner, Vector2(mid_x, lerpf(top_inner.y, top_outer.y, 0.32)),
			Vector2(mid_x, lerpf(bot_inner.y, bot_outer.y, 0.32)), bot_inner,
		])
		draw_colored_polygon(shade_poly, Color(0.48, 0.39, 0.28, 0.17 * fade))
		draw_line(top_inner, bot_inner, Color(1.0, 0.99, 0.95, 0.88 * fade), 2.0, true)
		draw_line(top_outer, bot_outer, Color(0.46, 0.37, 0.26, 0.26 * fade), 1.2, true)


static func apply_craft_button(
	button: Button,
	kind: String,
	pad_l: float,
	pad_r: float,
	col_normal: Color,
	col_hover: Color,
	col_pressed: Color,
	col_disabled: Color
) -> void:
	for st_name in ["normal", "hover", "pressed", "disabled"]:
		var box := AlmanacArt.AlmanacCraftButtonBox.new()
		box.kind = kind
		box.state = st_name
		box.content_margin_left = pad_l
		box.content_margin_right = pad_r
		box.content_margin_top = 3
		box.content_margin_bottom = 4
		button.add_theme_stylebox_override(st_name, box)
	button.add_theme_color_override("font_color", col_normal)
	button.add_theme_color_override("font_hover_color", col_hover)
	button.add_theme_color_override("font_pressed_color", col_pressed)
	button.add_theme_color_override("font_disabled_color", col_disabled)


static func style_nav_button(button: Button) -> void:
	if button.name == "Today":
		apply_craft_button(button, "today_hanko", 10, 10, VERMILION, VERMILION.darkened(0.14), INK_DARK, INK_FAINT)
	else:
		apply_craft_button(button, "wood_step", 8, 8, INK_MUTED, INK_DARK, INK_DARK, INK_FAINT)


static func style_forecast_pill(button: Button) -> void:
	apply_craft_button(button, "forecast_tag", 10, 10, FORECAST_INK, FORECAST_INK.darkened(0.18), INK_DARK, INK_FAINT)


static func style_return_plaque(button: Button) -> void:
	apply_craft_button(button, "return_tag", 10, 10, INK_DARK, VERMILION, INK_DARK, INK_FAINT)


static func draw_book_hardware(canvas: Control, spine_x: float, bookmark_hovered: bool, bookmark_pull: float) -> void:
	if canvas == null:
		return
	var s := canvas.size
	if s.x < 120.0 or s.y < 100.0:
		return
	var cover := Rect2(Vector2(12.0, 10.0), Vector2(s.x - 24.0, s.y - 24.0))
	var paper := Rect2(cover.position + Vector2(12.0, 6.0), cover.size - Vector2(24.0, 15.0))

	var corner_tex := AlmanacArt.brass_corner_texture()
	var cs := 24.0
	canvas.draw_texture_rect(corner_tex, Rect2(cover.position.x, cover.position.y, cs, cs), false)
	canvas.draw_texture_rect(corner_tex, Rect2(cover.end.x, cover.position.y, -cs, cs), false)
	canvas.draw_texture_rect(corner_tex, Rect2(cover.position.x, cover.end.y, cs, -cs), false)
	canvas.draw_texture_rect(corner_tex, Rect2(cover.end.x, cover.end.y, -cs, -cs), false)

	canvas.draw_rect(Rect2(spine_x - 2.0, paper.position.y + 2.0, 4.0, paper.size.y - 2.0), Color(0.58, 0.19, 0.13, 0.28 if bookmark_hovered else 0.22))
	var pull := bookmark_pull
	var rib_top := paper.end.y - 2.0
	var rib_shadow := PackedVector2Array([
		Vector2(spine_x - 4.0, rib_top + 1.5),
		Vector2(spine_x + 5.0, rib_top + 1.5),
		Vector2(spine_x + 5.0, rib_top + 15.5 + pull),
		Vector2(spine_x + 0.5, rib_top + 10.5 + pull),
		Vector2(spine_x - 4.0, rib_top + 15.5 + pull),
	])
	canvas.draw_colored_polygon(rib_shadow, Color(0.08, 0.04, 0.02, 0.38 if bookmark_hovered else 0.34))
	var rib := PackedVector2Array([
		Vector2(spine_x - 4.5, rib_top),
		Vector2(spine_x + 4.5, rib_top),
		Vector2(spine_x + 4.5, rib_top + 14.0 + pull),
		Vector2(spine_x, rib_top + 9.0 + pull),
		Vector2(spine_x - 4.5, rib_top + 14.0 + pull),
	])
	canvas.draw_colored_polygon(rib, VERMILION.lightened(0.08) if bookmark_hovered else VERMILION)
	canvas.draw_line(Vector2(spine_x - 1.5, rib_top + 1.0), Vector2(spine_x - 1.5, rib_top + 10.5 + pull), Color("f5d78e") if bookmark_hovered else Color("e6c278"), 1.0)
	canvas.draw_line(Vector2(spine_x + 1.5, rib_top + 1.0), Vector2(spine_x + 1.5, rib_top + 10.5 + pull), Color("682218"), 1.0)

	var stitch_ys := [0.14, 0.38, 0.62, 0.86]
	for ratio in stitch_ys:
		var sy := paper.position.y + paper.size.y * float(ratio)
		canvas.draw_circle(Vector2(spine_x - 5.5, sy), 1.6, Color(0.18, 0.12, 0.07, 0.52))
		canvas.draw_circle(Vector2(spine_x + 5.5, sy), 1.6, Color(0.18, 0.12, 0.07, 0.52))
		canvas.draw_line(Vector2(spine_x - 5.5, sy + 1.2), Vector2(spine_x + 5.5, sy + 1.2), Color(0.12, 0.08, 0.04, 0.28), 1.6)
		canvas.draw_line(Vector2(spine_x - 5.5, sy), Vector2(spine_x + 5.5, sy), Color("8c7454"), 2.0)
		canvas.draw_line(Vector2(spine_x - 4.5, sy - 0.6), Vector2(spine_x + 4.5, sy - 0.6), Color("cbb58f"), 0.8)


static func draw_right_seal_for(lbl: Label, is_hovered: bool) -> void:
	if lbl == null or lbl.size.x < 96.0 or lbl.text.is_empty():
		return
	var font: Font = Typography.CAPTION
	var fsize := 11
	var tw := Typography.text_width(font, lbl.text, fsize)
	var y_mid := lbl.size.y * 0.5
	var text_x := floorf(lbl.size.x - tw - 7.0)
	var slip_x := maxf(0.0, text_x - 7.0)
	var slip_w := ceilf(lbl.size.x - slip_x)
	var dy := -1.0 if is_hovered else 0.0
	var slip_h := 20.0
	var slip_y := floorf(y_mid - slip_h * 0.5 + dy)
	lbl.draw_rect(Rect2(slip_x + 1.0, slip_y + 1.8, slip_w - 2.0, slip_h), Color(0.18, 0.12, 0.06, 0.14 if is_hovered else 0.09))
	lbl.draw_rect(Rect2(slip_x, slip_y, slip_w, slip_h), Color("faf3e4") if is_hovered else Color("f3ebda"))
	lbl.draw_rect(Rect2(slip_x + 1.0, slip_y, slip_w - 2.0, 1.0), Color(1.0, 0.99, 0.96, 0.86))
	lbl.draw_rect(Rect2(slip_x + 1.0, slip_y + slip_h - 1.2, slip_w - 2.0, 1.2), Color(0.46, 0.36, 0.24, 0.14))
	var baseline := slip_y + (slip_h + font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	Typography.draw_text(lbl, font, Vector2(text_x, baseline), lbl.text, fsize, VERMILION if is_hovered else INK_MUTED)
