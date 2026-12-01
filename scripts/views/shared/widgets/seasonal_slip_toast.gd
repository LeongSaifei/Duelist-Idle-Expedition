extends Control
## Centered handmade washi Ukiyo-e animated showcase card (和纸浮世绘活态立绘告知卡)
## for rare phenomena, camp festivals/events, multi-day synoptic spells, and major solar terms.
## Mounted inside an independent borderless, transparent, unfocusable Window so it NEVER obscures the camp dock
## and NEVER steals focus from desktop apps. Zero outer wireframe borders: warm mulberry washi leaf,
## multi-layer soft AO shadow, 2x NEAREST live AlmanacVistaWindow, foreground atmospheric particles,
## mineral sheen sweep, woodblock pixel stamp, gentle dwell bar, and hover-to-pause.

const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const AlmanacArt = preload("res://scripts/views/camp/almanac/almanac_art.gd")
const WindowLayout = preload("res://scripts/views/shared/shell/window_layout.gd")
const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")

signal almanac_requested
signal dismissed

const INK_DARK := Color("2d261f")
const INK_BODY := Color("594e40")
const INK_MUTED := Color("6e6251")
const INK_BLESSING := Color("8a551f")
const GOLD_LEAF := Color("c2974d")
const PAPER_DAY := Color("f6efe0")
const PAPER_NIGHT := Color("ede4d0")
const VERMILION := Color("9c3e2e")

const CARD_SIZE := Vector2(WindowLayout.SHOWCASE_SIZE)
const SHADOW_PAD := WindowLayout.SHOWCASE_SHADOW # Vector4i(24, 16, 24, 28)
const ART_MARGIN_X := 24.0
const ART_TOP := 28.0
const ART_W := 340.0 # Exact 2x integer horizontal scale of AlmanacVistaWindow (LW = 170)
const ART_H := 180.0

var motion_enabled := true
var compact_mode := false # Preserved for API compatibility; showcase always renders full-fidelity centered card
var daylight := Vector3.ZERO

var _showing := false
var _hovered := false
var _title := ""
var _subtitle := ""
var _category := ""
var _tag := ""
var _blessing := ""
var _fx_theme := "default"
var _stamp_tex: Texture2D
var _accent := VERMILION
var _duration := 5.5
var _dwell_remaining := 0.0
var _slide_offset := 0.0
var _sheen_progress := 1.0
var _anim_t := 0.0
var _tween: Tween
var _sheen_tween: Tween

var _vista: AlmanacArt.AlmanacVistaWindow
var _art_fx: Control


func _init() -> void:
	name = "SeasonalSlipToast"
	visible = false
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var canvas_sz := Vector2(WindowLayout.showcase_canvas_size())
	custom_minimum_size = canvas_sz
	size = canvas_sz
	pivot_offset = canvas_sz * 0.5
	z_index = 45
	set_process(false)
	mouse_entered.connect(func():
		_hovered = true
		queue_redraw())
	mouse_exited.connect(func():
		_hovered = false
		queue_redraw())


func _ready() -> void:
	_ensure_art_layers()


func _ensure_art_layers() -> void:
	if _vista == null:
		_vista = AlmanacArt.AlmanacVistaWindow.new()
		_vista.name = "ShowcaseVista"
		_vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vista.set_motion(motion_enabled)
		add_child(_vista)
	if _art_fx == null:
		_art_fx = Control.new()
		_art_fx.name = "ShowcaseArtFx"
		_art_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_art_fx.clip_contents = true
		_art_fx.draw.connect(_draw_art_fx)
		add_child(_art_fx)
	_sync_art_bounds()


func _card_rect() -> Rect2:
	return Rect2(
		Vector2(float(SHADOW_PAD.x), float(SHADOW_PAD.y) + _slide_offset + (-1.5 if _hovered else 0.0)),
		CARD_SIZE
	)


func _sync_art_bounds() -> void:
	if _vista == null or _art_fx == null:
		return
	var card := _card_rect()
	var art_rect := Rect2(card.position + Vector2(ART_MARGIN_X, ART_TOP), Vector2(ART_W, ART_H))
	_vista.position = art_rect.position
	_vista.size = art_rect.size
	_art_fx.position = art_rect.position
	_art_fx.size = art_rect.size


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if _vista != null:
		_vista.set_motion(enabled)
	if not enabled:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = null
		if _sheen_tween != null and _sheen_tween.is_valid():
			_sheen_tween.kill()
		_sheen_tween = null
		_slide_offset = 0.0
		_sheen_progress = 1.0
		scale = Vector2.ONE
		if _showing:
			modulate.a = 1.0
		_sync_art_bounds()
		queue_redraw()
		if _art_fx != null:
			_art_fx.queue_redraw()


func set_daylight(new_daylight: Vector3) -> void:
	if not daylight.is_equal_approx(new_daylight):
		daylight = new_daylight
		if visible:
			queue_redraw()


func is_showing() -> bool:
	return _showing and visible


func current_title() -> String:
	return _title


func vista_window() -> AlmanacArt.AlmanacVistaWindow:
	_ensure_art_layers()
	return _vista


static func stamp_size(_compact := false) -> int:
	return 26


func present_slip(title: String, subtitle: String, stamp_tex: Texture2D, accent := VERMILION, duration := 5.5, context: Dictionary = {}) -> void:
	if title.is_empty():
		return
	_ensure_art_layers()
	_title = title
	_subtitle = subtitle
	_stamp_tex = stamp_tex
	_accent = accent
	_duration = maxf(2.0, duration)
	_dwell_remaining = _duration
	_category = String(context.get("category", ""))
	_tag = String(context.get("tag", ""))
	_blessing = String(context.get("blessing", ""))
	_fx_theme = String(context.get("fx_theme", "default"))
	_showing = true
	_anim_t = 0.0

	var canvas_sz := Vector2(WindowLayout.showcase_canvas_size())
	custom_minimum_size = canvas_sz
	size = canvas_sz
	pivot_offset = canvas_sz * 0.5

	_apply_scene_state(context.get("scene_state", {}))
	if _vista != null:
		_vista.set_motion(motion_enabled)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _sheen_tween != null and _sheen_tween.is_valid():
		_sheen_tween.kill()
	_sheen_tween = null

	visible = true
	set_process(true)
	if motion_enabled and is_visible_in_tree():
		modulate.a = 0.0
		scale = Vector2(0.94, 0.94)
		_slide_offset = 14.0
		_sheen_progress = 0.0
		_sync_art_bounds()
		_tween = TweenSlots.restart_tween(self, &"tween").set_parallel(true)
		_tween.tween_property(self, "modulate:a", 1.0, 0.34).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_slide_offset, 14.0, 0.0, 0.38).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		_sheen_tween = TweenSlots.restart_tween(self, &"sheen")
		_sheen_tween.tween_method(_set_sheen_progress, 0.0, 1.0, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		modulate.a = 1.0
		scale = Vector2.ONE
		_slide_offset = 0.0
		_sheen_progress = 1.0
		_sync_art_bounds()
	queue_redraw()
	if _art_fx != null:
		_art_fx.queue_redraw()


func _apply_scene_state(scene_state: Variant) -> void:
	if _vista == null:
		return
	var st: Dictionary = scene_state if scene_state is Dictionary else {}
	var season := clampi(int(st.get("season", 0)), 0, 3)
	var weather := clampi(int(st.get("weather", 0)), 0, Calendar.WEATHERS.size() - 1)
	var day_num := maxi(1, int(st.get("day_num", 1)))
	var minute := float(st.get("minute", 720.0))
	var sun := Calendar.sun_window_at(day_num, season)
	var dl: Vector3 = st.get("daylight", Calendar.daylight_at_minute(minute, float(sun.sunrise), float(sun.sunset)))
	var atmo := Calendar.vista_atmosphere(weather)
	var mist := float(st.get("mist", float(atmo.mist)))
	var wind := float(st.get("wind", 0.14))
	var rain := float(st.get("rain", float(atmo.rain)))
	var snow := float(st.get("snow", float(atmo.snow)))
	var hail := float(st.get("hail", float(atmo.hail)))
	var frost := float(st.get("frost", float(atmo.frost)))
	var cel: Dictionary = st.get("celestial", Calendar.celestial_at(day_num, season, minute))
	var phen: Dictionary = st.get("phenomena", Calendar.phenomena_at(day_num, season, weather, minute, wind, 16.0, dl.x))
	var fest_id := String(st.get("festival_id", ""))
	var ev_id := String(st.get("event_id", ""))
	var decor := String(st.get("term_decor", ""))
	daylight = dl
	_vista.set_state(season, weather, dl, mist, wind, rain, snow, hail, frost, day_num, minute, cel, phen, fest_id, ev_id, decor)


func dismiss(animated := true) -> void:
	if not _showing and not visible:
		return
	_showing = false
	_dwell_remaining = 0.0
	set_process(false)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _sheen_tween != null and _sheen_tween.is_valid():
		_sheen_tween.kill()
	_sheen_tween = null
	if animated and motion_enabled and is_visible_in_tree():
		_tween = TweenSlots.restart_tween(self, &"tween").set_parallel(true)
		_tween.tween_property(self, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_property(self, "scale", Vector2(0.97, 0.97), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_method(_set_slide_offset, _slide_offset, -8.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.finished.connect(func():
			if not _showing:
				visible = false
				if _vista != null:
					_vista.set_motion(false)
				_slide_offset = 0.0
				scale = Vector2.ONE
				modulate.a = 1.0
				_sync_art_bounds()
				dismissed.emit())
	else:
		visible = false
		if _vista != null:
			_vista.set_motion(false)
		_slide_offset = 0.0
		scale = Vector2.ONE
		modulate.a = 1.0
		_sync_art_bounds()
		dismissed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		set_process(false)
		if _vista != null:
			_vista.set_motion(false)


func _set_slide_offset(val: float) -> void:
	_slide_offset = val
	_sync_art_bounds()
	queue_redraw()


func _set_sheen_progress(val: float) -> void:
	_sheen_progress = val
	if _art_fx != null:
		_art_fx.queue_redraw()


func _process(delta: float) -> void:
	if not _showing:
		set_process(false)
		return
	var step := minf(delta, 0.1)
	if motion_enabled:
		_anim_t += step
		if _art_fx != null:
			_art_fx.queue_redraw()
	if not _hovered:
		_dwell_remaining -= step
		queue_redraw()
		if _dwell_remaining <= 0.0:
			dismiss(true)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_LEFT:
		almanac_requested.emit()
		dismiss(true)
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		dismiss(true)
		accept_event()


func _draw_stepped_rect(r: Rect2, col: Color, step := 2.0) -> void:
	if r.size.x <= step * 2.0 or r.size.y <= step * 2.0:
		draw_rect(r, col)
		return
	draw_rect(Rect2(r.position.x + step, r.position.y, r.size.x - step * 2.0, r.size.y), col)
	draw_rect(Rect2(r.position.x, r.position.y + step, r.size.x, r.size.y - step * 2.0), col)


func _draw() -> void:
	if size.x < 120.0 or size.y < 120.0:
		return
	_sync_art_bounds()
	var card := _card_rect()
	var dark := clampf(daylight.x, 0.0, 1.0)
	var paper := PAPER_DAY.lerp(PAPER_NIGHT, dark * 0.42)
	if _hovered:
		paper = paper.lightened(0.025)

	# 1. Soft multi-layer ambient occlusion cast shadows (strictly zero outer wireframe border)
	_draw_stepped_rect(Rect2(card.position + Vector2(-3.0, 10.0), card.size + Vector2(6.0, 4.0)), Color(0.06, 0.04, 0.02, 0.07), 3.0)
	_draw_stepped_rect(Rect2(card.position + Vector2(-1.0, 6.0), card.size + Vector2(2.0, 2.0)), Color(0.08, 0.05, 0.03, 0.12 if _hovered else 0.10), 2.5)
	_draw_stepped_rect(Rect2(card.position + Vector2(0.0, 2.5), card.size), Color(0.10, 0.07, 0.04, 0.16 if _hovered else 0.13), 2.0)

	# 2. Handmade mulberry washi mount body + top catch-light + bottom deckle thickness edge
	_draw_stepped_rect(card, paper, 2.0)
	# Subtle laid-paper horizontal grain whisper
	var grain_col := Color(0.45, 0.36, 0.24, 0.032)
	var gy := card.position.y + 12.0
	while gy < card.end.y - 8.0:
		draw_line(Vector2(card.position.x + 8.0, gy), Vector2(card.end.x - 8.0, gy), grain_col, 1.0)
		gy += 14.0
	draw_rect(Rect2(card.position.x + 2.0, card.position.y, card.size.x - 4.0, 1.0), Color(1.0, 0.99, 0.96, 0.88))
	draw_rect(Rect2(card.position.x + 2.0, card.end.y - 2.0, card.size.x - 4.0, 2.0), Color(0.38, 0.29, 0.19, 0.22))

	# 3. Top museum-print header ornament: mineral accent bar + hairline rules + category label
	var f_cap: Font = Typography.CAPTION
	var top_mid_x := card.position.x + card.size.x * 0.5
	var top_bar_y := card.position.y + 14.0
	if not _category.is_empty():
		var cat_w := Typography.text_width(f_cap, _category, 11)
		var gap := 10.0
		var rule_col := Color(_accent.r, _accent.g, _accent.b, 0.28)
		draw_line(Vector2(card.position.x + ART_MARGIN_X, top_bar_y), Vector2(top_mid_x - cat_w * 0.5 - gap, top_bar_y), rule_col, 1.0)
		draw_line(Vector2(top_mid_x + cat_w * 0.5 + gap, top_bar_y), Vector2(card.end.x - ART_MARGIN_X, top_bar_y), rule_col, 1.0)
		Typography.draw_text(self, f_cap, Vector2(floorf(top_mid_x - cat_w * 0.5), top_bar_y + 4.0), _category, 11, _accent)
	else:
		draw_rect(Rect2(top_mid_x - 16.0, card.position.y + 12.0, 32.0, 2.0), Color(_accent.r, _accent.g, _accent.b, 0.72))

	# 4. Recessed physical paper-mat bevel around the live Ukiyo-e art window
	var art_rect := Rect2(card.position + Vector2(ART_MARGIN_X, ART_TOP), Vector2(ART_W, ART_H))
	draw_rect(Rect2(art_rect.position.x - 1.0, art_rect.position.y - 1.0, art_rect.size.x + 2.0, 1.0), Color(0.28, 0.22, 0.14, 0.24))
	draw_rect(Rect2(art_rect.position.x - 1.0, art_rect.position.y, 1.0, art_rect.size.y), Color(0.28, 0.22, 0.14, 0.15))
	draw_rect(Rect2(art_rect.end.x, art_rect.position.y, 1.0, art_rect.size.y), Color(0.28, 0.22, 0.14, 0.15))
	draw_rect(Rect2(art_rect.position.x - 1.0, art_rect.end.y, art_rect.size.x + 2.0, 1.0), Color(1.0, 0.99, 0.95, 0.85))

	# 5. Bottom washi folio plate (stamp + serif title + poetic description + blessing + cue)
	var plate_top := art_rect.end.y + 12.0
	var text_x := card.position.x + ART_MARGIN_X
	if _stamp_tex != null:
		var st_sz := float(stamp_size(false))
		var well_sz := st_sz + 8.0
		var well_pos := Vector2(card.position.x + ART_MARGIN_X, plate_top + 4.0)
		_draw_stepped_rect(Rect2(well_pos, Vector2(well_sz, well_sz)), Color(0.45, 0.36, 0.24, 0.08), 1.5)
		draw_texture_rect(_stamp_tex, Rect2(well_pos + Vector2(4.0, 4.0), Vector2(st_sz, st_sz)), false)
		text_x = well_pos.x + well_sz + 12.0

	var right_lim := card.end.x - ART_MARGIN_X
	var f_disp: Font = Typography.DISPLAY
	var f_body: Font = Typography.BODY

	# Optional compact mineral tag on the right of the title row
	var tag_reserve := 0.0
	if not _tag.is_empty():
		var tw_tag := Typography.text_width(f_cap, _tag, 11)
		var tx := floorf(right_lim - tw_tag)
		Typography.draw_text(self, f_cap, Vector2(tx, plate_top + 15.5), _tag, 11, Color(_accent.r, _accent.g, _accent.b, 0.88))
		tag_reserve = tw_tag + 10.0

	var title_max_w := maxf(80.0, right_lim - text_x - tag_reserve)
	Typography.draw_bounded_text(self, f_disp, Vector2(text_x, plate_top + 17.0), _title, HORIZONTAL_ALIGNMENT_LEFT, title_max_w, 18, INK_DARK)

	var sub_max_w := maxf(80.0, right_lim - text_x)
	if not _subtitle.is_empty():
		Typography.draw_bounded_text(self, f_body, Vector2(text_x, plate_top + 38.0), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, sub_max_w, 12, INK_BODY)

	if not _blessing.is_empty():
		draw_rect(Rect2(text_x, plate_top + 48.0, 2.0, 11.0), Color(GOLD_LEAF.r, GOLD_LEAF.g, GOLD_LEAF.b, 0.82))
		Typography.draw_bounded_text(self, f_cap, Vector2(text_x + 7.0, plate_top + 57.5), _blessing, HORIZONTAL_ALIGNMENT_LEFT, maxf(60.0, sub_max_w - 7.0), 11, INK_BLESSING)

	# Quiet bottom-right interaction cue (>= 11px readable Chinese caption per design-principles.md)
	var cue := GameText.interface("seasonal_slip_toast.draw.cue")
	var cue_w := Typography.text_width(f_cap, cue, 11)
	var cue_col := VERMILION if _hovered else Color(INK_MUTED.r, INK_MUTED.g, INK_MUTED.b, 0.78)
	Typography.draw_text(self, f_cap, Vector2(floorf(right_lim - cue_w), card.end.y - 12.0), cue, 11, cue_col)

	# 6. Whisper-thin mineral dwell progress hairline along card bottom edge
	var ratio := clampf(_dwell_remaining / maxf(0.1, _duration), 0.0, 1.0)
	var bar_x := card.position.x + ART_MARGIN_X
	var bar_w := CARD_SIZE.x - ART_MARGIN_X * 2.0
	var bar_y := card.end.y - 4.5
	draw_rect(Rect2(bar_x, bar_y, bar_w, 1.5), Color(0.42, 0.34, 0.24, 0.12))
	if ratio > 0.005:
		draw_rect(Rect2(bar_x, bar_y, bar_w * ratio, 1.5), Color(_accent.r, _accent.g, _accent.b, 0.62 if _hovered else 0.48))


func _draw_art_fx() -> void:
	if _art_fx == null:
		return
	var s := _art_fx.size
	if s.x < 40.0 or s.y < 40.0:
		return

	# 1. Soft atmospheric bottom vignette inside the art frame for depth
	var vig_h := 26.0
	var vig_pts := PackedVector2Array([
		Vector2(0.0, s.y - vig_h), Vector2(s.x, s.y - vig_h),
		Vector2(s.x, s.y), Vector2(0.0, s.y),
	])
	_art_fx.draw_polygon(vig_pts, PackedColorArray([
		Color(0.05, 0.04, 0.06, 0.0), Color(0.05, 0.04, 0.06, 0.0),
		Color(0.05, 0.04, 0.06, 0.28), Color(0.05, 0.04, 0.06, 0.28),
	]))

	# 2. Delicate gold-leaf corner mount ticks inside the Ukiyo-e frame
	var tick_col := Color(GOLD_LEAF.r, GOLD_LEAF.g, GOLD_LEAF.b, 0.42)
	var pad := 6.0
	var arm := 6.0
	_art_fx.draw_line(Vector2(pad, pad), Vector2(pad + arm, pad), tick_col, 1.0)
	_art_fx.draw_line(Vector2(pad, pad), Vector2(pad, pad + arm), tick_col, 1.0)
	_art_fx.draw_line(Vector2(s.x - pad - arm, pad), Vector2(s.x - pad, pad), tick_col, 1.0)
	_art_fx.draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad, pad + arm), tick_col, 1.0)
	_art_fx.draw_line(Vector2(pad, s.y - pad), Vector2(pad + arm, s.y - pad), tick_col, 1.0)
	_art_fx.draw_line(Vector2(pad, s.y - pad - arm), Vector2(pad, s.y - pad), tick_col, 1.0)
	_art_fx.draw_line(Vector2(s.x - pad - arm, s.y - pad), Vector2(s.x - pad, s.y - pad), tick_col, 1.0)
	_art_fx.draw_line(Vector2(s.x - pad, s.y - pad - arm), Vector2(s.x - pad, s.y - pad), tick_col, 1.0)

	# 3. Event-tailored foreground atmospheric sparkle & depth motes
	var t := _anim_t if motion_enabled else 0.55
	match _fx_theme:
		"meteors":
			# Twinkling starlight diamond glints + sweeping crisp golden foreground meteor
			for i in 7:
				var fi := float(i)
				var sx := floorf(fposmod(34.0 + fi * 49.0, s.x - 28.0) + 14.0)
				var sy := floorf(16.0 + fposmod(fi * 29.0, s.y * 0.48))
				var tw := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * (2.2 + fi * 0.4) + fi * 1.7), 2.0)
				var sc := Color(0.98, 0.96, 0.88, 0.72 * tw)
				_art_fx.draw_rect(Rect2(sx - 2.0, sy, 5.0, 1.0), Color(sc.r, sc.g, sc.b, sc.a * 0.55))
				_art_fx.draw_rect(Rect2(sx, sy - 2.0, 1.0, 5.0), Color(sc.r, sc.g, sc.b, sc.a * 0.55))
				_art_fx.draw_rect(Rect2(sx, sy, 1.5, 1.5), sc)
			var cycle := fposmod(t * 0.42, 1.0)
			if cycle < 0.52:
				var u := cycle / 0.52
				var head := Vector2(lerpf(s.x * 0.84, s.x * 0.24, u), lerpf(16.0, s.y * 0.54, u))
				var tail := head + Vector2(36.0, -14.0) * (1.0 - u * 0.35)
				var fade := sin(u * PI)
				_art_fx.draw_line(tail, head, Color(0.99, 0.94, 0.78, 0.58 * fade), 1.5)
				_art_fx.draw_rect(Rect2(floorf(head.x - 1.5), floorf(head.y - 1.5), 3.0, 3.0), Color(1.0, 0.99, 0.92, 0.94 * fade))
		"blood_moon":
			var pulse := 0.5 + 0.5 * sin(t * 1.9)
			var top_a := 0.10 + 0.05 * pulse
			_art_fx.draw_polygon(
				PackedVector2Array([Vector2(0.0, 0.0), Vector2(s.x, 0.0), Vector2(s.x, s.y * 0.42), Vector2(0.0, s.y * 0.42)]),
				PackedColorArray([
					Color(0.76, 0.20, 0.14, top_a), Color(0.76, 0.20, 0.14, top_a),
					Color(0.76, 0.20, 0.14, 0.0), Color(0.76, 0.20, 0.14, 0.0),
				])
			)
			for i in 8:
				var fi := float(i)
				var ex := floorf(fposmod(22.0 + fi * 43.0 + t * (6.0 + fi * 1.2), s.x - 12.0))
				var ey := floorf(fposmod(s.y - 18.0 - t * (10.0 + fi * 1.5) - fi * 23.0, s.y - 24.0) + 12.0)
				var ea := 0.28 + 0.40 * (0.5 + 0.5 * sin(t * 2.4 + fi))
				_art_fx.draw_rect(Rect2(ex, ey, 2.0, 2.0), Color(0.96, 0.52, 0.36, ea))
		"fireflies":
			for i in 10:
				var fi := float(i)
				var fx := floorf(24.0 + fposmod(fi * 33.0 + sin(t * 0.7 + fi) * 18.0, s.x - 48.0))
				var fy := floorf(s.y * 0.46 + fposmod(fi * 19.0 + cos(t * 0.9 + fi * 1.3) * 14.0, s.y * 0.44))
				var glow := 0.25 + 0.75 * pow(0.5 + 0.5 * sin(t * (2.0 + fi * 0.25) + fi * 2.1), 2.0)
				_art_fx.draw_circle(Vector2(fx + 1.0, fy + 1.0), 4.5, Color(0.84, 0.96, 0.48, 0.20 * glow))
				_art_fx.draw_rect(Rect2(fx, fy, 2.0, 2.0), Color(0.96, 1.0, 0.72, 0.92 * glow))
		"rainbow":
			var shimmer := 0.5 + 0.5 * sin(t * 2.1)
			for i in 8:
				var fi := float(i)
				var rx := floorf(fposmod(26.0 + fi * 42.0 + t * 14.0, s.x - 20.0))
				var ry := floorf(fposmod(18.0 + fi * 27.0 + t * 28.0, s.y - 24.0))
				_art_fx.draw_line(Vector2(rx, ry), Vector2(rx - 4.0, ry + 7.0), Color(1.0, 0.96, 0.84, 0.28 + 0.16 * shimmer), 1.0)
		"snow":
			for i in 12:
				var fi := float(i)
				var sx := floorf(fposmod(16.0 + fi * 29.0 + sin(t * 1.1 + fi) * 10.0 + t * 8.0, s.x - 8.0))
				var sy := floorf(fposmod(fi * 17.0 + t * (16.0 + fposmod(fi * 3.7, 10.0)), s.y - 6.0))
				_art_fx.draw_rect(Rect2(sx, sy, 2.0, 2.0), Color(0.98, 0.99, 1.0, 0.62))
		"blossom":
			for i in 9:
				var fi := float(i)
				var bx := floorf(fposmod(18.0 + fi * 38.0 + t * (14.0 + fi * 1.1), s.x - 10.0))
				var by := floorf(fposmod(fi * 21.0 + t * (12.0 + fposmod(fi * 2.9, 8.0)) + sin(t * 2.0 + fi) * 4.0, s.y - 10.0))
				_art_fx.draw_rect(Rect2(bx, by, 3.0, 2.0), Color(0.98, 0.78, 0.83, 0.74))
		"aurora":
			# Undulating translucent emerald-cyan-violet winter aurora curtains + crisp starlight glints
			for band in 3:
				var fb := float(band)
				var base_y := 18.0 + fb * 11.0
				var cols := [Color(0.24, 0.90, 0.66, 0.16), Color(0.32, 0.76, 0.92, 0.13), Color(0.56, 0.44, 0.88, 0.11)]
				var bc: Color = cols[band]
				var pts := PackedVector2Array()
				var pcols := PackedColorArray()
				var segs := 14
				for si in range(segs + 1):
					var u := float(si) / float(segs)
					var x := u * s.x
					var wy := base_y + sin(u * 5.2 + t * (0.7 + fb * 0.2) + fb * 1.6) * 7.5
					pts.append(Vector2(x, wy))
					pcols.append(bc)
				for si in range(segs, -1, -1):
					var u := float(si) / float(segs)
					var x := u * s.x
					var wy := base_y + 22.0 + sin(u * 5.2 + t * (0.7 + fb * 0.2) + fb * 1.6) * 7.5
					pts.append(Vector2(x, wy))
					pcols.append(Color(bc.r, bc.g, bc.b, 0.0))
				_art_fx.draw_polygon(pts, pcols)
			for i in 7:
				var fi := float(i)
				var sx := floorf(fposmod(28.0 + fi * 47.0, s.x - 24.0) + 12.0)
				var sy := floorf(12.0 + fposmod(fi * 23.0, s.y * 0.42))
				var tw := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * (2.0 + fi * 0.35) + fi * 1.9), 2.0)
				_art_fx.draw_rect(Rect2(sx, sy, 2.0, 2.0), Color(0.76, 0.98, 0.90, 0.82 * tw))
		_:
			for i in 6:
				var fi := float(i)
				var gx := floorf(24.0 + fposmod(fi * 56.0 + sin(t * 0.6 + fi) * 12.0, s.x - 48.0))
				var gy := floorf(fposmod(s.y - 16.0 - t * (7.0 + fi * 0.8) - fi * 24.0, s.y - 28.0) + 14.0)
				var ga := 0.22 + 0.34 * (0.5 + 0.5 * sin(t * 1.8 + fi * 1.4))
				_art_fx.draw_rect(Rect2(gx, gy, 2.0, 2.0), Color(1.0, 0.93, 0.72, ga))

	# 4. Entrance luminous mineral sheen sweep across the art frame
	if _sheen_progress < 0.999 and motion_enabled:
		var sx := lerpf(-80.0, s.x + 80.0, _sheen_progress)
		var alpha := sin(_sheen_progress * PI) * 0.22
		var band := PackedVector2Array([
			Vector2(sx - 28.0, 0.0), Vector2(sx + 18.0, 0.0),
			Vector2(sx - 18.0, s.y), Vector2(sx - 64.0, s.y),
		])
		_art_fx.draw_polygon(band, PackedColorArray([
			Color(1.0, 0.97, 0.88, 0.0), Color(1.0, 0.97, 0.88, alpha),
			Color(1.0, 0.97, 0.88, alpha * 0.75), Color(1.0, 0.97, 0.88, 0.0),
		]))
