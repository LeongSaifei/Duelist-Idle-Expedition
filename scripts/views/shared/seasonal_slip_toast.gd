extends Control
## Skeuomorphic Japanese handmade washi literary slip (岁时风物笺 / 短册) for first-time seasonal,
## festival, major solar-term, and rare phenomenon arrivals.
## Zero outer wireframe borders: warm mulberry washi leaf, stepped pixel corners, multi-layer soft AO shadow,
## vertical mineral accent rule, NEAREST woodblock pixel stamp, gentle fade-in/out, never steals focus.

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal almanac_requested
signal dismissed

const Typography = preload("res://scripts/views/shared/typography.gd")

const INK_DARK := Color("2d261f")
const INK_MUTED := Color("6e6251")
const PAPER_DAY := Color("f6efe0")
const PAPER_NIGHT := Color("ede5d2")
const VERMILION := Color("9c3e2e")

var motion_enabled := true
var compact_mode := false # true when floating inside desktop CampDock sky zone
var daylight := Vector3.ZERO

var _showing := false
var _hovered := false
var _title := ""
var _subtitle := ""
var _stamp_tex: Texture2D
var _accent := VERMILION
var _dwell_remaining := 0.0
var _slide_offset := 0.0
var _tween: Tween


func _init() -> void:
	name = "SeasonalSlipToast"
	visible = false
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(268, 52)
	z_index = 45
	set_process(false)
	mouse_entered.connect(func():
		_hovered = true
		queue_redraw())
	mouse_exited.connect(func():
		_hovered = false
		queue_redraw())


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = null
		_slide_offset = 0.0
		if _showing:
			modulate.a = 1.0
		queue_redraw()


func set_daylight(new_daylight: Vector3) -> void:
	if not daylight.is_equal_approx(new_daylight):
		daylight = new_daylight
		if visible:
			queue_redraw()


func is_showing() -> bool:
	return _showing and visible


func current_title() -> String:
	return _title


func present_slip(title: String, subtitle: String, stamp_tex: Texture2D, accent := VERMILION, duration := 4.6) -> void:
	if title.is_empty():
		return
	_title = title
	_subtitle = subtitle
	_stamp_tex = stamp_tex
	_accent = accent
	_dwell_remaining = maxf(1.5, duration)
	_showing = true
	tooltip_text = GameText.tooltips("seasonal_slip_toast.present_slip.tooltip_text") % [title, subtitle]

	var f_head: Font = Typography.HEADING
	var f_cap: Font = Typography.CAPTION
	var t_fs := 12 if compact_mode else 13
	var s_fs := 10 if compact_mode else 11
	var tw := f_head.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, t_fs).x
	var sw := f_cap.get_string_size(_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, s_fs).x
	var stamp_space := 38.0 if _stamp_tex != null else 12.0
	var right_pad := 42.0 if not compact_mode else 24.0
	var target_w := clampf(stamp_space + maxf(tw, sw) + right_pad, 200.0 if compact_mode else 244.0, 304.0 if compact_mode else 360.0)
	var target_h := 38.0 if compact_mode else 52.0
	custom_minimum_size = Vector2(target_w, target_h)
	size = Vector2(target_w, target_h)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null

	visible = true
	set_process(true)
	if motion_enabled and is_visible_in_tree():
		modulate.a = 0.0
		_slide_offset = 8.0
		_tween = TweenSlots.restart_tween(self, &"tween").set_parallel(true)
		_tween.tween_property(self, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_slide_offset, 8.0, 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		modulate.a = 1.0
		_slide_offset = 0.0
	queue_redraw()


func dismiss(animated := true) -> void:
	if not _showing and not visible:
		return
	_showing = false
	_dwell_remaining = 0.0
	set_process(false)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if animated and motion_enabled and is_visible_in_tree():
		_tween = TweenSlots.restart_tween(self, &"tween").set_parallel(true)
		_tween.tween_property(self, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_method(_set_slide_offset, _slide_offset, 6.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.finished.connect(func():
			if not _showing:
				visible = false
				_slide_offset = 0.0
				modulate.a = 1.0
				dismissed.emit())
	else:
		visible = false
		_slide_offset = 0.0
		modulate.a = 1.0
		dismissed.emit()


func _set_slide_offset(val: float) -> void:
	_slide_offset = val
	queue_redraw()


func _process(delta: float) -> void:
	if not _showing:
		set_process(false)
		return
	if _hovered:
		return
	_dwell_remaining -= minf(delta, 0.1)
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
	if size.x < 60.0 or size.y < 24.0:
		return
	var dy := _slide_offset + (-1.0 if _hovered else 0.0)
	var body := Rect2(Vector2(0.0, dy), Vector2(size.x, size.y - 3.0))
	var dark := clampf(daylight.x, 0.0, 1.0)
	var paper := PAPER_DAY.lerp(PAPER_NIGHT, dark * 0.55)
	if _hovered:
		paper = paper.lightened(0.03)

	# 1. Soft multi-layer ambient occlusion cast shadow (zero outer wireframe border)
	_draw_stepped_rect(Rect2(body.position + Vector2(0.0, 3.5), body.size), Color(0.10, 0.07, 0.04, 0.12 if _hovered else 0.09), 2.0)
	_draw_stepped_rect(Rect2(body.position + Vector2(0.0, 1.5), body.size), Color(0.12, 0.08, 0.04, 0.16 if _hovered else 0.12), 2.0)

	# 2. Handmade mulberry washi body + top catch-light + bottom thickness edge
	_draw_stepped_rect(body, paper, 2.0)
	draw_rect(Rect2(body.position.x + 2.0, body.position.y, body.size.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.86))
	draw_rect(Rect2(body.position.x + 2.0, body.end.y - 1.5, body.size.x - 4.0, 1.5), Color(0.42, 0.33, 0.22, 0.20))

	# 3. Delicate left mineral accent margin stripe (echoes Almanac BlessingNoteStyleBox)
	draw_rect(Rect2(body.position.x + 5.0, body.position.y + 7.0, 2.5, body.size.y - 14.0), Color(_accent.r, _accent.g, _accent.b, 0.84))

	# 4. Crisp NEAREST pixel woodblock stamp on the left
	var text_x := body.position.x + 14.0
	if _stamp_tex != null:
		var st_sz := 22.0 if compact_mode else 26.0
		var st_x := floorf(body.position.x + 12.0)
		var st_y := floorf(body.position.y + (body.size.y - st_sz) * 0.5)
		draw_texture_rect(_stamp_tex, Rect2(st_x, st_y, st_sz, st_sz), false)
		text_x = st_x + st_sz + 8.0

	# 5. Two-line poetic typography
	var f_head: Font = Typography.HEADING
	var f_cap: Font = Typography.CAPTION
	var t_fs := 12 if compact_mode else 13
	var s_fs := 10 if compact_mode else 11
	var mid_y := body.position.y + body.size.y * 0.5
	var title_y := mid_y - (2.0 if compact_mode else 3.0)
	var sub_y := mid_y + (11.5 if compact_mode else 13.0)
	var max_tw := maxf(40.0, body.end.x - text_x - (16.0 if compact_mode else 34.0))
	draw_string(f_head, Vector2(text_x, title_y), _title, HORIZONTAL_ALIGNMENT_LEFT, max_tw, t_fs, INK_DARK)
	if not _subtitle.is_empty():
		draw_string(f_cap, Vector2(text_x, sub_y), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, max_tw, s_fs, INK_MUTED)

	# 6. Quiet hover cue on the right edge
	if not compact_mode:
		var cue := GameText.interface("seasonal_slip_toast.draw.cue")
		var cw := f_cap.get_string_size(cue, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var cue_col := VERMILION if _hovered else Color(INK_MUTED.r, INK_MUTED.g, INK_MUTED.b, 0.58)
		draw_string(f_cap, Vector2(body.end.x - cw - 8.0, mid_y + 3.5), cue, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, cue_col)
