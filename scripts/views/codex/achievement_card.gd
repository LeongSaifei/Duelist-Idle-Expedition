extends Control
## A fixed focus/hover target with an independently lifted pentagonal hinoki Ema plaque.
const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const Contract = preload("res://scripts/contracts/achievement_contract.gd")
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
var _plaque_style := EmaPlaqueStyleBox.new()
var _style_initialized := false
var motion_enabled := true
var plaque_state: int = Contract.PlaqueState.IN_PROGRESS
var secret_state := false
var grain_variant := 0
var keyboard_focus_visible := false
var badge_node: Control
var transition: Tween
var hovered := false
var _panel_hovered := false
var _nested_hovered := false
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
var _hover_impulse := 0.0
var _shake_x := 0.0
var _press_dip := 0.0
var _reveal_offset := 0.0
var _pressed_inside := false
var _tooltip_mute_until_ms := 0
var _reveal_tween: Tween
var _claim_tween: Tween
var _tap_tween: Tween
var _shake_tween: Tween
var _impulse_tween: Tween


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
	_plaque_style.roof_drop = EMA_ROOF_DROP
	paper.add_theme_stylebox_override("panel", _plaque_style)
	shadow.material = shade
	for decoration in [surface, paper, ornament, shadow, body]:
		decoration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)
	add_child(surface)
	surface.add_child(paper)
	surface.add_child(ornament)
	surface.add_child(body)
	ornament.draw.connect(_draw_ema_ornament)
	body.add_theme_constant_override("separation", 10)
	apply_state(Contract.PlaqueState.IN_PROGRESS, false)
	set_process(false)


func _ready() -> void:
	resized.connect(_arrange_surface)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	get_window().mouse_exited.connect(_clear_all_hover)
	get_window().visibility_changed.connect(_clear_all_hover)
	visibility_changed.connect(_on_visibility_changed)
	focus_entered.connect(ornament.queue_redraw)
	focus_exited.connect(ornament.queue_redraw)
	_arrange_surface()


func is_unlocked() -> bool:
	return Contract.is_state_unlocked(plaque_state)


func is_masked() -> bool:
	return plaque_state == Contract.PlaqueState.MASKED


func is_pending() -> bool:
	return plaque_state == Contract.PlaqueState.PENDING or plaque_state == Contract.PlaqueState.BLOCKED


func is_claim_blocked() -> bool:
	return plaque_state == Contract.PlaqueState.BLOCKED


func is_claimed() -> bool:
	return plaque_state == Contract.PlaqueState.CLAIMED


func is_actionable() -> bool:
	return Contract.is_state_actionable(plaque_state)


func set_grain_variant(variant: int) -> void:
	var next_variant := posmod(variant, 12)
	if grain_variant == next_variant and _style_initialized:
		return
	grain_variant = next_variant
	_update_plaque_tint()
	ornament.queue_redraw()


func _plaque_tone_shift() -> float:
	# Subtle natural hinoki/cedar board variation (±2.2%) keyed strictly by rack slot order (zero secret leakage).
	const SHIFTS := [-0.022, 0.014, -0.008, 0.020, -0.016, 0.006, 0.018, -0.014, 0.010, -0.020, 0.004, -0.006]
	return float(SHIFTS[posmod(grain_variant, SHIFTS.size())])


func _update_plaque_tint() -> void:
	# Borderless hinoki cypress ema wood with clear tonal hierarchy:
	# Pending claim: warm sunlit gold-ivory; Unlocked secret: antique warm gilded washi;
	# Claimed public: settled warm parchment-hinoki; In progress: natural hinoki; Blind secret: quiet recessed cedar.
	var base: Color
	match plaque_state:
		Contract.PlaqueState.PENDING:
			base = Color("fdf0ce") if secret_state else Color("fcf3da")
		Contract.PlaqueState.CLAIMED, Contract.PlaqueState.BLOCKED:
			base = Color("f6ebd0") if secret_state else Color("f4ead4")
		Contract.PlaqueState.MASKED:
			base = Color("d8ccb4")
		_:
			base = Color("efe5cf")
	var shift := _plaque_tone_shift() * (1.15 if plaque_state == Contract.PlaqueState.MASKED else 0.72)
	var tinted := base.lightened(shift) if shift > 0.0 else base.darkened(-shift)
	# Faint warm/cool wood-heart drift so neighboring cedar slats feel hand-cut rather than stamped.
	var warmth := ((grain_variant % 3) - 1) * 0.008
	tinted.r = clampf(tinted.r + warmth, 0.0, 1.0)
	tinted.b = clampf(tinted.b - warmth * 0.8, 0.0, 1.0)
	if _plaque_style.bg_color != tinted:
		_plaque_style.bg_color = tinted
		paper.queue_redraw()


func apply_state(next_state: int, is_secret := false) -> void:
	if _style_initialized and plaque_state == next_state and secret_state == is_secret:
		return
	_style_initialized = true
	plaque_state = next_state
	secret_state = is_secret
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_actionable() else Control.CURSOR_ARROW
	body.alignment = BoxContainer.ALIGNMENT_CENTER if is_masked() else BoxContainer.ALIGNMENT_BEGIN
	_update_plaque_tint()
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

	var unlocked_now := is_unlocked()
	var masked_now := is_masked()
	var actionable_now := is_actionable()
	# Sunlit pitched temple-eave rim catch-light along upper bevel & soft lower wood thickness shade.
	var rim_alpha := 0.84 if actionable_now else (0.76 if (unlocked_now and secret_state) else (0.66 if unlocked_now else (0.28 if masked_now else 0.52)))
	var rim_col := Color(1.0, 0.94, 0.74, rim_alpha) if (secret_state and unlocked_now) else Color(1.0, 0.99, 0.94, rim_alpha)
	ornament.draw_line(Vector2(2.0, d), Vector2(cx, 0.5), rim_col, 1.2, true)
	ornament.draw_line(Vector2(cx, 0.5), Vector2(s.x - 2.0, d), rim_col, 1.2, true)
	ornament.draw_rect(Rect2(2.5, s.y - 2.0, maxf(0.0, s.x - 5.0), 2.0), Color(0.30, 0.20, 0.11, 0.17 if unlocked_now else 0.12))

	# Subtle organic edge woodgrain wisps (strictly outside typography; gently varied per slat).
	var grain := Color(0.54, 0.39, 0.22, 0.036 if unlocked_now else (0.042 if masked_now else 0.024))
	var g1_x := 12.0 + float((grain_variant * 7) % 18)
	var g1_len := 44.0 + float((grain_variant * 13) % 34)
	var g2_x := maxf(14.0, s.x - 56.0 - float((grain_variant * 11) % 32))
	var g2_len := 36.0 + float((grain_variant * 5) % 28)
	ornament.draw_line(Vector2(g1_x, s.y - 6.0), Vector2(minf(s.x - 14.0, g1_x + g1_len), s.y - 6.0), grain, 1.0)
	ornament.draw_line(Vector2(g2_x, s.y - 8.5), Vector2(minf(s.x - 14.0, g2_x + g2_len), s.y - 8.5), grain, 1.0)

	# Quiet horizontal carved wood flutes + faint natural grain streaks flanking the centered "?" seal on blind secret plaques.
	if masked_now:
		var mid_y := s.y * 0.5 + 2.0
		var notch_col := Color(0.36, 0.28, 0.19, 0.16)
		var notch_hi := Color(1.0, 0.98, 0.92, 0.24)
		var inset_l := 20.0 + float((grain_variant * 5) % 10)
		var inset_r := 20.0 + float(((grain_variant + 3) * 7) % 10)
		var gap := 32.0
		if cx - gap > inset_l:
			ornament.draw_line(Vector2(inset_l, mid_y), Vector2(cx - gap, mid_y), notch_col, 1.0)
			ornament.draw_line(Vector2(inset_l, mid_y + 1.0), Vector2(cx - gap, mid_y + 1.0), notch_hi, 1.0)
		if cx + gap < s.x - inset_r:
			ornament.draw_line(Vector2(cx + gap, mid_y), Vector2(s.x - inset_r, mid_y), notch_col, 1.0)
			ornament.draw_line(Vector2(cx + gap, mid_y + 1.0), Vector2(s.x - inset_r, mid_y + 1.0), notch_hi, 1.0)
		var upper_y := d + 11.0 + float((grain_variant * 3) % 7)
		var upper_x0 := 16.0 + float((grain_variant * 11) % 24)
		var upper_x1 := minf(cx - 26.0, upper_x0 + 30.0 + float((grain_variant * 7) % 24))
		if upper_x1 > upper_x0 + 8.0:
			ornament.draw_line(Vector2(upper_x0, upper_y), Vector2(upper_x1, upper_y), Color(0.46, 0.34, 0.21, 0.048), 1.0)
		var lower_y := s.y - 16.0 - float((grain_variant * 5) % 6)
		var lower_x0 := maxf(cx + 26.0, s.x - 68.0 - float((grain_variant * 9) % 18))
		var lower_x1 := minf(s.x - 16.0, lower_x0 + 34.0 + float((grain_variant * 5) % 20))
		if lower_x1 > lower_x0 + 8.0:
			ornament.draw_line(Vector2(lower_x0, lower_y), Vector2(lower_x1, lower_y), Color(0.46, 0.34, 0.21, 0.044), 1.0)

	# Subtle warm lantern glow along the pitched eaves for actionable pending Ema plaques.
	if actionable_now:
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
	var knot_col := Color("c69745") if (secret_state and unlocked_now) else (Color("b64430") if unlocked_now else (Color("786955") if masked_now else Color("987a58")))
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
	if is_claimed():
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
		var glyph := GameText.codex_ui("achievement_card.draw_ema_ornament.glyph") if secret_state else GameText.codex_ui("achievement_card.draw_ema_ornament.glyph_2")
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
	var was_hovered := hovered
	_panel_hovered = true
	_set_hovered(true)
	if not was_hovered and is_visible_in_tree() and get_window().visible:
		if motion_enabled:
			var entry_x := clampf((get_local_mouse_position().x / maxf(1.0, size.x) - 0.5) * 2.0, -1.0, 1.0)
			var dir := -1.0 if entry_x >= 0.0 else 1.0
			_play_hover_impulse(dir)
		hover_entered_audio.emit()


func _on_mouse_exited() -> void:
	_panel_hovered = false
	_set_hovered(_nested_hovered)


func set_nested_hovered(value: bool) -> void:
	if _nested_hovered == value:
		return
	var was_hovered := hovered
	_nested_hovered = value
	_set_hovered(_panel_hovered or _nested_hovered)
	if value and not was_hovered and is_visible_in_tree() and get_window().visible:
		hover_entered_audio.emit()


func _clear_all_hover() -> void:
	_panel_hovered = false
	_nested_hovered = false
	_pressed_inside = false
	if _press_dip > 0.0:
		if motion_enabled and is_visible_in_tree():
			_animate_press_dip(0.0)
		else:
			_press_dip = 0.0
	_set_hovered(false)


func _play_hover_impulse(direction: float) -> void:
	if _impulse_tween != null:
		_impulse_tween.kill()
	_impulse_tween = TweenSlots.restart_tween(self, &"impulse_tween")
	_impulse_tween.tween_method(func(t: float):
		_hover_impulse = sin(t * TAU * 1.15) * exp(-t * 6.0) * 0.016 * direction
		_arrange_surface(), 0.0, 1.0, 0.22)
	_impulse_tween.tween_callback(func():
		_hover_impulse = 0.0
		_impulse_tween = null
		_arrange_surface())


func _on_visibility_changed() -> void:
	_clear_all_hover()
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
		# Snappy asymmetric response: rapid tactile lift on enter (95ms Expo), gentle settle on exit (130ms Quad).
		transition = TweenSlots.restart_tween(self, &"transition").set_trans(Tween.TRANS_EXPO if active else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		transition.tween_property(self, "elevation", target, 0.095 if active else 0.13)
	else:
		elevation = target
	if not active or not motion_enabled:
		pointer = Vector2.ZERO
	_arrange_surface()


func _process(delta: float) -> void:
	var target := (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)) * 2.0
	pointer = pointer.lerp(target.clamp(Vector2(-1, -1), Vector2.ONE), 1.0 - exp(-delta * 26.0))
	_arrange_surface()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_inside = true
			if motion_enabled and is_visible_in_tree():
				_animate_press_dip(2.2)
		else:
			var was_pressed := _pressed_inside
			_pressed_inside = false
			if motion_enabled and is_visible_in_tree():
				_animate_press_dip(0.0)
			if was_pressed and Rect2(Vector2.ZERO, size).has_point(event.position):
				card_clicked.emit()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if motion_enabled and is_visible_in_tree():
				_play_key_press_pulse()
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
	var pressing := target > 0.0
	_tap_tween = TweenSlots.restart_tween(self, &"tap_tween").set_trans(Tween.TRANS_QUAD if pressing else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tap_tween.tween_method(func(v: float):
		_press_dip = v
		_arrange_surface(), _press_dip, target, 0.042 if pressing else 0.11)
	_tap_tween.tween_callback(func(): _tap_tween = null)


func _play_key_press_pulse() -> void:
	if _tap_tween != null:
		_tap_tween.kill()
	_tap_tween = TweenSlots.restart_tween(self, &"tap_tween")
	_tap_tween.tween_method(func(v: float):
		_press_dip = v
		_arrange_surface(), _press_dip, 2.0, 0.038).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tap_tween.tween_method(func(v: float):
		_press_dip = v
		_arrange_surface(), 2.0, 0.0, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tap_tween.tween_callback(func(): _tap_tween = null)


func play_reveal(delay := 0.0) -> void:
	if _reveal_tween != null:
		_reveal_tween.kill()
		_reveal_tween = null
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		surface.modulate.a = 1.0
		_reveal_offset = 0.0
		_arrange_surface()
		return
	surface.modulate.a = 0.25
	_reveal_offset = -5.0
	_arrange_surface()
	_reveal_tween = TweenSlots.restart_tween(self, &"reveal_tween").set_parallel(true)
	_reveal_tween.tween_property(surface, "modulate:a", 1.0, 0.12).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reveal_tween.tween_method(func(v: float):
		_reveal_offset = v
		_arrange_surface(), -5.0, 0.0, 0.14).set_delay(delay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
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
		_press_dip = 0.0
		body.modulate = Color.WHITE
		_arrange_surface()
		return
	_seal_scale = 2.05
	_seal_ring = 1.0
	_claim_flash = 1.0
	_press_dip = 1.8
	body.modulate = Color.WHITE
	_claim_tween = TweenSlots.restart_tween(self, &"claim_tween").set_parallel(true)
	_claim_tween.tween_method(func(v: float):
		_press_dip = v
		_arrange_surface(), 1.8, 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(v: float):
		_seal_scale = v
		ornament.queue_redraw(), 2.05, 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(v: float):
		_seal_ring = v
		ornament.queue_redraw(), 1.0, 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(v: float):
		_claim_flash = v
		ornament.queue_redraw(), 1.0, 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_claim_tween.tween_method(func(t: float):
		_sway_angle = sin(t * TAU * 2.1) * exp(-t * 5.2) * 0.028
		_arrange_surface(), 0.0, 1.0, 0.44)
	_claim_tween.chain().tween_callback(func():
		_sway_angle = 0.0
		_press_dip = 0.0
		_claim_tween = null
		_arrange_surface())


func play_focus_nudge(dir_x := 1) -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	if _claim_tween != null and _claim_tween.is_running():
		return
	if _shake_tween != null:
		_shake_tween.kill()
	var sign_dir := -1.0 if dir_x < 0 else 1.0
	_shake_tween = TweenSlots.restart_tween(self, &"shake_tween")
	_shake_tween.tween_method(func(t: float):
		_sway_angle = sin(t * PI) * exp(-t * 2.6) * 0.009 * sign_dir
		_arrange_surface(), 0.0, 1.0, 0.16)
	_shake_tween.tween_callback(func():
		_sway_angle = 0.0
		_shake_tween = null
		_arrange_surface())


func play_wake_sway() -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	if _claim_tween != null and _claim_tween.is_running():
		return
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = TweenSlots.restart_tween(self, &"shake_tween")
	_shake_tween.tween_method(func(t: float):
		_sway_angle = sin(t * TAU * 1.6) * exp(-t * 4.4) * 0.022
		_arrange_surface(), 0.0, 1.0, 0.30)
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
	_shake_tween = TweenSlots.restart_tween(self, &"shake_tween")
	_shake_tween.tween_method(func(t: float):
		_sway_angle = sin(t * TAU * 1.5) * exp(-t * 5.6) * 0.017
		_arrange_surface(), 0.0, 1.0, 0.20)
	_shake_tween.tween_callback(func():
		_sway_angle = 0.0
		_shake_tween = null
		_arrange_surface())


func play_locked_shake() -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	if _shake_tween != null:
		_shake_tween.kill()
	_shake_tween = TweenSlots.restart_tween(self, &"shake_tween")
	_shake_tween.tween_method(func(t: float):
		_shake_x = sin(t * TAU * 2.6) * exp(-t * 5.8) * 3.2
		_arrange_surface(), 0.0, 1.0, 0.17)
	_shake_tween.tween_callback(func():
		_shake_x = 0.0
		_shake_tween = null
		_arrange_surface())


func _arrange_surface() -> void:
	surface.size = size
	surface.position = Vector2(_shake_x, -4.0 * elevation + _press_dip + _reveal_offset)
	# Pivot from the top hanging cord eyelet so hovering/claiming swings the Ema plaque naturally.
	surface.pivot_offset = Vector2(size.x * 0.5, 4.0)
	surface.rotation = (-pointer.x * elevation * 0.024 + _sway_angle + _hover_impulse) if motion_enabled else 0.0
	paper.position = Vector2(2, 4)
	paper.size = (size - Vector2(4, 5)).max(Vector2.ONE)
	paper.pivot_offset = paper.size * 0.5
	ornament.position = paper.position
	ornament.size = paper.size
	ornament.queue_redraw()
	# Only the backing sheet foreshortens slightly on hover/press; type and badge pixels stay undistorted.
	var press_compress := clampf(_press_dip / 2.2, 0.0, 1.0) * 0.006
	paper.scale = Vector2(1.0 + elevation * 0.005 - absf(pointer.x) * 0.003 - press_compress, 1.0 - absf(pointer.y) * 0.002 - press_compress)
	body.position = Vector2(12, 11)
	body.size = (size - Vector2(24, 18)).max(Vector2.ONE)
	shadow.position = paper.position - Vector2(12, 12)
	shadow.size = paper.size + Vector2(24, 24)
	shadow.pivot_offset = Vector2(shadow.size.x * 0.5, 16.0)
	shadow.rotation = surface.rotation * 0.85
	var eff_elev := clampf(elevation - clampf(_press_dip / 2.6, 0.0, 0.65), 0.0, 1.0)
	stock.set_shader_parameter("extent", paper.size)
	stock.set_shader_parameter("elevation", eff_elev)
	stock.set_shader_parameter("light_pointer", pointer)
	shade.set_shader_parameter("card_size", paper.size)
	shade.set_shader_parameter("elevation", eff_elev)
	shade.set_shader_parameter("shadow_drift", Vector2(_shake_x * 0.6 - surface.rotation * 24.0, _press_dip * 0.5))


func _reset_transient_motion() -> void:
	for tw in [_reveal_tween, _claim_tween, _tap_tween, _shake_tween, _impulse_tween]:
		if tw != null:
			tw.kill()
	_reveal_tween = null
	_claim_tween = null
	_tap_tween = null
	_shake_tween = null
	_impulse_tween = null
	_seal_scale = 1.0
	_seal_ring = 0.0
	_claim_flash = 0.0
	_sway_angle = 0.0
	_hover_impulse = 0.0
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


func _make_custom_tooltip(for_text: String) -> Control:
	return ResourceTooltip.for_owner(self, for_text)
