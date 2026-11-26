extends Control
## A fixed focus/hover target with an independently lifted pentagonal hinoki Ema plaque.
const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const EMA_ROOF_DROP := 5.5

signal card_clicked
signal hover_entered_audio
signal navigate_requested(dir: Vector2i)


class EmaPlaqueStyleBox extends StyleBox:
	var bg_color := Color("efe5cf")
	var roof_drop := 5.5
	var chamfer := 2.5

	func _draw(canvas: RID, rect: Rect2) -> void:
		if rect.size.x < 12.0 or rect.size.y < 12.0 or bg_color.a <= 0.0:
			return
		var x := rect.position.x
		var y := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var cx := x + rect.size.x * 0.5
		var d := minf(roof_drop, rect.size.y * 0.25)
		var c := minf(chamfer, minf(rect.size.x, rect.size.y) * 0.2)
		var pts := PackedVector2Array([
			Vector2(x + 2.0, y + d),
			Vector2(cx, y),
			Vector2(r - 2.0, y + d),
			Vector2(r, y + d + 2.0),
			Vector2(r, b - c),
			Vector2(r - c, b),
			Vector2(x + c, b),
			Vector2(x, b - c),
			Vector2(x, y + d + 2.0),
		])
		RenderingServer.canvas_item_add_polygon(canvas, pts, PackedColorArray([bg_color]))


var surface := Control.new()
var paper := Panel.new()
var ornament := Control.new()
var shadow := ColorRect.new()
var body := HBoxContainer.new()
var stock := ShaderMaterial.new()
var shade := ShaderMaterial.new()
var motion_enabled := true
var earned_state := false
var masked_state := false
var pending_state := false
var claim_blocked_state := false
var secret_state := false
var keyboard_focus_visible := false
var badge_node: Control
var transition: Tween
var hovered := false
var pointer := Vector2.ZERO
var elevation := 0.0:
	set(value):
		elevation = value
		_arrange_surface()

var _pending_pulse := 0.0
var _seal_scale := 1.0
var _seal_ring := 0.0
var _claim_flash := 0.0
var _sway_angle := 0.0
var _shake_x := 0.0
var _press_dip := 0.0
var _reveal_offset := 0.0
var _pressed_inside := false
var _tooltip_mute_until_ms := 0
var _reveal_tween: Tween
var _claim_tween: Tween
var _tap_tween: Tween
var _shake_tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(220, 98)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("ui_custom_feedback", true)
	stock.shader = preload("res://assets/ui/shaders/floating_card_stock.gdshader")
	stock.set_shader_parameter("paper_strength", 0.58)
	stock.set_shader_parameter("shrine_daylight_strength", 1.0)
	shade.shader = preload("res://assets/ui/shaders/floating_card_shadow.gdshader")
	shade.set_shader_parameter("ema_roof_drop", EMA_ROOF_DROP)
	shade.set_shader_parameter("shadow_tint", Vector3(0.055, 0.032, 0.016))
	shade.set_shader_parameter("shadow_strength", 2.15)
	paper.material = stock
	shadow.material = shade
	for decoration in [surface, paper, ornament, shadow, body]:
		decoration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)
	add_child(surface)
	surface.add_child(paper)
	surface.add_child(ornament)
	surface.add_child(body)
	ornament.draw.connect(_draw_ema_ornament)
	body.add_theme_constant_override("separation", 12)
	set_earned(false)
	set_process(false)


func _ready() -> void:
	resized.connect(_arrange_surface)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_set_hovered.bind(false))
	get_window().mouse_exited.connect(_set_hovered.bind(false))
	get_window().visibility_changed.connect(_set_hovered.bind(false))
	visibility_changed.connect(_on_visibility_changed)
	focus_entered.connect(ornament.queue_redraw)
	focus_exited.connect(ornament.queue_redraw)
	_arrange_surface()


func set_earned(earned: bool, masked := false, pending := false, claim_blocked := false, is_secret := false) -> void:
	earned_state = earned
	masked_state = masked
	pending_state = pending
	claim_blocked_state = claim_blocked
	secret_state = is_secret
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (pending and not claim_blocked) else Control.CURSOR_ARROW
	body.alignment = BoxContainer.ALIGNMENT_CENTER if masked else BoxContainer.ALIGNMENT_BEGIN
	var style := EmaPlaqueStyleBox.new()
	style.roof_drop = EMA_ROOF_DROP
	# Borderless hinoki cypress ema wood with clear tonal hierarchy:
	# Pending claim: warm sunlit gold-ivory; Unlocked secret: antique warm gilded washi;
	# Claimed public: settled warm parchment-hinoki; In progress: natural hinoki; Blind secret: quiet recessed cedar.
	if pending and not claim_blocked:
		style.bg_color = Color("fdf0ce") if is_secret else Color("fcf3da")
	elif earned and is_secret:
		style.bg_color = Color("f6ebd0")
	elif earned:
		style.bg_color = Color("f4ead4")
	elif masked:
		style.bg_color = Color("d8ccb4")
	else:
		style.bg_color = Color("efe5cf")
	paper.add_theme_stylebox_override("panel", style)
	ornament.queue_redraw()


func set_keyboard_focus_visible(visible_ring: bool) -> void:
	if keyboard_focus_visible != visible_ring:
		keyboard_focus_visible = visible_ring
		ornament.queue_redraw()


func set_pending_pulse(value: float) -> void:
	if not is_equal_approx(_pending_pulse, value):
		_pending_pulse = value
		ornament.queue_redraw()


func _draw_ema_ornament() -> void:
	var s := ornament.size
	if s.x < 40.0 or s.y < 30.0:
		return
	var cx := s.x * 0.5
	var d := minf(EMA_ROOF_DROP, s.y * 0.25)

	# Sunlit pitched temple-eave rim catch-light along upper bevel & soft lower wood thickness shade.
	var rim_alpha := 0.84 if (pending_state and not claim_blocked_state) else (0.76 if (earned_state and secret_state) else (0.66 if earned_state else (0.28 if masked_state else 0.52)))
	var rim_col := Color(1.0, 0.94, 0.74, rim_alpha) if (secret_state and (earned_state or pending_state)) else Color(1.0, 0.99, 0.94, rim_alpha)
	ornament.draw_line(Vector2(2.0, d), Vector2(cx, 0.5), rim_col, 1.2, true)
	ornament.draw_line(Vector2(cx, 0.5), Vector2(s.x - 2.0, d), rim_col, 1.2, true)
	ornament.draw_rect(Rect2(2.5, s.y - 2.0, maxf(0.0, s.x - 5.0), 2.0), Color(0.30, 0.20, 0.11, 0.17 if earned_state else 0.12))

	# Subtle edge woodgrain wisps (no lines crossing behind typography).
	var grain := Color(0.54, 0.39, 0.22, 0.032 if earned_state else 0.022)
	ornament.draw_line(Vector2(14.0, s.y - 6.0), Vector2(minf(s.x - 14.0, 74.0), s.y - 6.0), grain, 1.0)
	ornament.draw_line(Vector2(maxf(14.0, s.x - 76.0), s.y - 8.5), Vector2(s.x - 14.0, s.y - 8.5), grain, 1.0)

	# Quiet horizontal carved wood flutes flanking the centered "?" seal on blind secret plaques.
	if masked_state:
		var mid_y := s.y * 0.5 + 2.0
		var notch_col := Color(0.36, 0.28, 0.19, 0.16)
		var notch_hi := Color(1.0, 0.98, 0.92, 0.24)
		var gap := 32.0
		if cx - gap > 22.0:
			ornament.draw_line(Vector2(22.0, mid_y), Vector2(cx - gap, mid_y), notch_col, 1.0)
			ornament.draw_line(Vector2(22.0, mid_y + 1.0), Vector2(cx - gap, mid_y + 1.0), notch_hi, 1.0)
			ornament.draw_line(Vector2(cx + gap, mid_y), Vector2(s.x - 22.0, mid_y), notch_col, 1.0)
			ornament.draw_line(Vector2(cx + gap, mid_y + 1.0), Vector2(s.x - 22.0, mid_y + 1.0), notch_hi, 1.0)

	# Subtle warm lantern glow along the pitched eaves for actionable pending Ema plaques.
	if pending_state and not claim_blocked_state:
		var glow := (0.45 + 0.55 * _pending_pulse) if motion_enabled else 0.65
		var wash_pts := PackedVector2Array([
			Vector2(3.0, d + 0.5),
			Vector2(cx, 1.0),
			Vector2(s.x - 3.0, d + 0.5),
			Vector2(s.x - 3.0, d + 12.0),
			Vector2(3.0, d + 12.0),
		])
		var wash_top := Color(0.98, 0.82, 0.44, 0.085 * glow)
		var wash_bot := Color(0.98, 0.82, 0.44, 0.0)
		ornament.draw_polygon(wash_pts, PackedColorArray([wash_top, wash_top, wash_top, wash_bot, wash_bot]))
		ornament.draw_line(Vector2(3.0, d + 0.5), Vector2(cx, 1.0), Color(0.98, 0.78, 0.34, 0.42 * glow), 2.2, true)
		ornament.draw_line(Vector2(cx, 1.0), Vector2(s.x - 3.0, d + 0.5), Color(0.98, 0.78, 0.34, 0.42 * glow), 2.2, true)

	# Warm claim light sweep across the plaque right when rewarded.
	if _claim_flash > 0.005:
		ornament.draw_rect(Rect2(3.0, d, maxf(0.0, s.x - 6.0), maxf(0.0, s.y - d - 2.0)), Color(1.0, 0.91, 0.64, 0.34 * _claim_flash))
		var sweep_x := lerpf(-24.0, s.x + 24.0, 1.0 - _claim_flash)
		var band_w := 34.0
		var x0 := clampf(sweep_x - band_w * 0.5, 3.0, s.x - 3.0)
		var x1 := clampf(sweep_x + band_w * 0.5, 3.0, s.x - 3.0)
		if x1 > x0:
			ornament.draw_rect(Rect2(x0, d, x1 - x0, maxf(0.0, s.y - d - 2.0)), Color(1.0, 0.97, 0.84, 0.28 * _claim_flash))

	# Braided shrine cord anchored from the rail brass peg above down into the peak eyelet.
	var eyelet_y := 6.8
	var top_y := -5.5 - surface.position.y
	var knot_col := Color("c69745") if (secret_state and (earned_state or pending_state)) else (Color("b64430") if (earned_state or pending_state) else (Color("786955") if masked_state else Color("987a58")))
	var cord_shadow := Color(0.06, 0.04, 0.02, 0.28)
	ornament.draw_line(Vector2(cx - 0.8, top_y + 1.0), Vector2(cx - 3.0, eyelet_y), cord_shadow, 2.0, true)
	ornament.draw_line(Vector2(cx + 0.8, top_y + 1.0), Vector2(cx + 3.0, eyelet_y), cord_shadow, 2.0, true)
	ornament.draw_line(Vector2(cx, top_y), Vector2(cx - 2.1, eyelet_y - 0.3), knot_col, 1.6, true)
	ornament.draw_line(Vector2(cx, top_y), Vector2(cx + 2.1, eyelet_y - 0.3), knot_col, 1.6, true)
	# Carved hanging eyelet hole right below the roof peak.
	ornament.draw_circle(Vector2(cx, eyelet_y), 2.1, Color("3c2d20"))
	ornament.draw_circle(Vector2(cx, eyelet_y - 0.3), 0.85, Color("6b523c"))

	# Carved vermilion hanko seal stamp in the top-right corner once claimed ("秘" in gilded vermilion for secrets, "成" for public).
	# Right edge sits at s.x - 12.0, flush with the card body, footer status, claim button, and progress bar.
	if earned_state and not pending_state:
		var seal_center := Vector2(s.x - 19.0, 16.0)
		var seal_half := 7.0 * _seal_scale
		var seal_rect := Rect2(seal_center - Vector2.ONE * seal_half, Vector2.ONE * (seal_half * 2.0))
		if _seal_ring > 0.005:
			var ring_col := Color("c89844", 0.62 * _seal_ring) if secret_state else Color(0.74, 0.26, 0.18, 0.55 * _seal_ring)
			ornament.draw_arc(seal_center, 8.0 + (1.0 - _seal_ring) * 14.0, 0.0, TAU, 24, ring_col, 1.6, true)
		var seal_col := Color(0.74, 0.24, 0.16, 0.94) if secret_state else Color(0.72, 0.24, 0.17, 0.90)
		var seal_fill := Color(0.78, 0.58, 0.24, 0.16) if secret_state else Color(0.72, 0.24, 0.17, 0.12)
		var seal_edge := Color("c4923e", 0.82) if secret_state else Color(0.72, 0.24, 0.17, 0.58)
		ornament.draw_rect(seal_rect, seal_fill, true)
		ornament.draw_rect(seal_rect, seal_edge, false, 1.0)
		var font: Font = Typography.SECTION
		var glyph := "秘" if secret_state else "成"
		var fsize := maxi(7, roundi(9.5 * _seal_scale))
		var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		ornament.draw_string(font, Vector2(seal_center.x - tw * 0.5, seal_center.y + fsize * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, seal_col)

	if has_focus(true) and keyboard_focus_visible:
		var m := 0.8
		var c := 2.4
		var focus_pts := PackedVector2Array([
			Vector2(m + 1.6, d + m * 0.5),
			Vector2(cx, m),
			Vector2(s.x - m - 1.6, d + m * 0.5),
			Vector2(s.x - m, d + 2.0),
			Vector2(s.x - m, s.y - c),
			Vector2(s.x - c, s.y - m),
			Vector2(c, s.y - m),
			Vector2(m, s.y - c),
			Vector2(m, d + 2.0),
			Vector2(m + 1.6, d + m * 0.5),
		])
		ornament.draw_polyline(focus_pts, Color("d49a48"), 1.6, true)


func _on_mouse_entered() -> void:
	_set_hovered(true)
	if is_visible_in_tree() and get_window().visible:
		hover_entered_audio.emit()


func _on_visibility_changed() -> void:
	_set_hovered(false)
	if not is_visible_in_tree():
		_reset_transient_motion()


func _get_tooltip(_at_position: Vector2) -> String:
	if Time.get_ticks_msec() < _tooltip_mute_until_ms:
		return ""
	return tooltip_text


func _set_hovered(value: bool) -> void:
	if not value:
		_tooltip_mute_until_ms = 0
	if hovered == value:
		return
	hovered = value
	_sync_hover()


func _sync_hover() -> void:
	var active := is_visible_in_tree() and get_window().visible and hovered
	if transition != null:
		transition.kill()
		transition = null
	set_process(active and motion_enabled)
	if is_instance_valid(badge_node) and badge_node.has_method("set_hovered"):
		badge_node.set_hovered(active)
	var target := 1.0 if active else 0.0
	if motion_enabled and is_visible_in_tree():
		transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		transition.tween_property(self, "elevation", target, 0.15)
	else:
		elevation = target
	if not active or not motion_enabled:
		pointer = Vector2.ZERO
	_arrange_surface()


func _process(delta: float) -> void:
	var target := (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)) * 2.0
	pointer = pointer.lerp(target.clamp(Vector2(-1, -1), Vector2.ONE), 1.0 - exp(-delta * 16.0))
	_arrange_surface()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_inside = true
			if motion_enabled and is_visible_in_tree():
				_animate_press_dip(1.6)
		else:
			var was_pressed := _pressed_inside
			_pressed_inside = false
			if motion_enabled and is_visible_in_tree():
				_animate_press_dip(0.0)
			if was_pressed and Rect2(Vector2.ZERO, size).has_point(event.position):
				card_clicked.emit()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			card_clicked.emit()
			accept_event()
		elif event.keycode == KEY_LEFT:
			navigate_requested.emit(Vector2i(-1, 0))
			accept_event()
		elif event.keycode == KEY_RIGHT:
			navigate_requested.emit(Vector2i(1, 0))
			accept_event()
		elif event.keycode == KEY_UP:
			navigate_requested.emit(Vector2i(0, -1))
			accept_event()
		elif event.keycode == KEY_DOWN:
			navigate_requested.emit(Vector2i(0, 1))
			accept_event()
		elif event.keycode == KEY_HOME:
			navigate_requested.emit(Vector2i(-999, -999))
			accept_event()
		elif event.keycode == KEY_END:
			navigate_requested.emit(Vector2i(999, 999))
			accept_event()


func _animate_press_dip(target: float) -> void:
	if _tap_tween != null:
		_tap_tween.kill()
	_tap_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tap_tween.tween_method(func(v: float):
		_press_dip = v
		_arrange_surface(), _press_dip, target, 0.08 if target > 0.0 else 0.14)


func play_reveal(delay := 0.0) -> void:
	if _reveal_tween != null:
		_reveal_tween.kill()
		_reveal_tween = null
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		surface.modulate.a = 1.0
		_reveal_offset = 0.0
		_arrange_surface()
		return
	surface.modulate.a = 0.0
	_reveal_offset = -7.0
	_arrange_surface()
	_reveal_tween = create_tween().set_parallel(true)
	_reveal_tween.tween_property(surface, "modulate:a", 1.0, 0.16).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reveal_tween.tween_method(func(v: float):
		_reveal_offset = v
		_arrange_surface(), -7.0, 0.0, 0.20).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reveal_tween.chain().tween_callback(func(): _reveal_tween = null)


func play_claim_animation() -> void:
	_tooltip_mute_until_ms = Time.get_ticks_msec() + 1200
	if _claim_tween != null:
		_claim_tween.kill()
		_claim_tween = null
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		_seal_scale = 1.0
		_seal_ring = 0.0
		_claim_flash = 0.0
		_sway_angle = 0.0
		body.modulate = Color.WHITE
		_arrange_surface()
		return
	_seal_scale = 2.2
	_seal_ring = 1.0
	_claim_flash = 1.0
	body.modulate.a = 0.55
	_claim_tween = create_tween().set_parallel(true)
	_claim_tween.tween_property(body, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(v: float):
		_seal_scale = v
		ornament.queue_redraw(), 2.2, 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(v: float):
		_seal_ring = v
		ornament.queue_redraw(), 1.0, 0.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(v: float):
		_claim_flash = v
		ornament.queue_redraw(), 1.0, 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(t: float):
		_sway_angle = sin(t * TAU * 2.2) * exp(-t * 4.5) * 0.030
		_arrange_surface(), 0.0, 1.0, 0.58)
	_claim_tween.chain().tween_callback(func():
		_sway_angle = 0.0
		_claim_tween = null
		_arrange_surface())


func play_wake_sway() -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	if _claim_tween != null and _claim_tween.is_running():
		return
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_method(func(t: float):
		_sway_angle = sin(t * TAU * 1.5) * exp(-t * 3.8) * 0.020
		_arrange_surface(), 0.0, 1.0, 0.38)
	_shake_tween.tween_callback(func():
		_sway_angle = 0.0
		_shake_tween = null
		_arrange_surface())


func play_tap_sway() -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	if _claim_tween != null and _claim_tween.is_running():
		return
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_method(func(t: float):
		_sway_angle = sin(t * TAU * 1.4) * exp(-t * 5.0) * 0.015
		_arrange_surface(), 0.0, 1.0, 0.24)
	_shake_tween.tween_callback(func():
		_sway_angle = 0.0
		_shake_tween = null
		_arrange_surface())


func play_locked_shake() -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = create_tween()
	_shake_tween.tween_method(func(t: float):
		_shake_x = sin(t * TAU * 2.5) * exp(-t * 5.0) * 3.0
		_arrange_surface(), 0.0, 1.0, 0.20)
	_shake_tween.tween_callback(func():
		_shake_x = 0.0
		_shake_tween = null
		_arrange_surface())


func _arrange_surface() -> void:
	surface.size = size
	surface.position = Vector2(_shake_x, -4.0 * elevation + _press_dip + _reveal_offset)
	# Pivot from the top hanging cord eyelet so hovering/claiming swings the Ema plaque naturally.
	surface.pivot_offset = Vector2(size.x * 0.5, 4.0)
	surface.rotation = (-pointer.x * elevation * 0.022 + _sway_angle) if motion_enabled else 0.0
	paper.position = Vector2(2, 4)
	paper.size = (size - Vector2(4, 5)).max(Vector2.ONE)
	paper.pivot_offset = paper.size * 0.5
	ornament.position = paper.position
	ornament.size = paper.size
	ornament.queue_redraw()
	# Only the backing sheet foreshortens; type and badge pixels stay undistorted.
	paper.scale = Vector2(1.0 + elevation * 0.005 - absf(pointer.x) * 0.003, 1.0 - absf(pointer.y) * 0.002)
	body.position = Vector2(14, 12)
	body.size = (size - Vector2(28, 19)).max(Vector2.ONE)
	shadow.position = paper.position - Vector2(12, 12)
	shadow.size = paper.size + Vector2(24, 24)
	shadow.pivot_offset = Vector2(shadow.size.x * 0.5, 16.0)
	shadow.rotation = surface.rotation * 0.85
	stock.set_shader_parameter("extent", paper.size)
	stock.set_shader_parameter("elevation", elevation)
	stock.set_shader_parameter("light_pointer", pointer)
	shade.set_shader_parameter("card_size", paper.size)
	shade.set_shader_parameter("elevation", elevation)
	shade.set_shader_parameter("shadow_drift", Vector2(_shake_x * 0.6 - surface.rotation * 24.0, _press_dip * 0.5))


func _reset_transient_motion() -> void:
	for tw in [_reveal_tween, _claim_tween, _tap_tween, _shake_tween]:
		if tw != null:
			tw.kill()
	_reveal_tween = null
	_claim_tween = null
	_tap_tween = null
	_shake_tween = null
	_seal_scale = 1.0
	_seal_ring = 0.0
	_claim_flash = 0.0
	_sway_angle = 0.0
	_shake_x = 0.0
	_press_dip = 0.0
	_reveal_offset = 0.0
	surface.modulate = Color.WHITE
	body.modulate = Color.WHITE
	_arrange_surface()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	stock.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
	if not enabled:
		_reset_transient_motion()
	_sync_hover()
