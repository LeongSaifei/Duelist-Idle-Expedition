class_name ForgeCloseupBase
extends Control
## 锻造坊四大近景器物互动台面的统一抽象基类与共享器物绘制契约。
## 所有近景台面（熔炉 / 铁砧 / 技艺卷轴 / 药油铜釜）均继承本类并实现统一公开接口：
##   - present_state(data: Dictionary)
##   - get_primary_control() -> Button
##   - get_cost_row() -> HBoxContainer
##   - get_output_label() -> ResourceText
##   - get_salvage_control() -> Button
##   - set_daylight(dl: Vector3)
##   - set_motion_enabled(enabled: bool)
##   - handle_escape() -> bool
##   - reset_transient_state()

signal sound_requested(kind: String)

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const InteriorArt = preload("res://scripts/views/forge/forge_interior_art.gd")
const CLOSEUP_SHADER: Shader = preload("res://assets/forge/shaders/forge_closeup.gdshader")

const COST_SHORTAGE_COLOR := Color("ff8a77")
const COST_TEXT_COLOR := Color("f3e5cb")
const COST_INK_COLOR := Color("2b1e14")

var station_key := "smelt"
var shader_mode := 0
var motion_enabled := true:
	set(value):
		motion_enabled = value
		_sync_motion()
		queue_redraw()

var _backdrop: TextureRect
var _shader_mat: ShaderMaterial
var _fx_layer: Control
var _clock := 0.0
var _action_flare := 0.0
var _heat_level := 0.35
var _danger_flare := 0.0
var _oil_tint := Color("cf4a32")
var _daylight := Vector3.ZERO
var _shake_t := 0.0
var _shake_amp := 0.0
var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _pointer_uv := Vector2(-1.0, -1.0)
var _pointer_active := 0.0
var _rng := RandomNumberGenerator.new()


## ── 共享静态器物构建辅助 ───────────────────────────────────────────────────────
static func prep_hit_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.flat = true
	btn.set_meta("ui_custom_audio", true)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(s, empty)


static func make_focus_slip_panel(dark := true) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var st := UI.flat_box({
		"bg_color": Color("1e130ce0") if dark else Color("f6eedcf0"),
		"corner_radius": 3,
		"shadow_size": 10,
		"shadow_offset": Vector2(0, 4),
		"shadow_color": Color(0.04, 0.02, 0.01, 0.45),
		"content_margin_left": 14.0,
		"content_margin_right": 14.0,
		"content_margin_top": 8.0,
		"content_margin_bottom": 8.0,
	})
	panel.add_theme_stylebox_override("panel", st)
	return panel


static func fill_cost_row(row: HBoxContainer, costs: Dictionary, stock: Dictionary, dark := true, amount_first := false) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for id: String in costs:
		var amount := int(costs[id])
		if amount <= 0:
			continue
		var cost := ResourceText.new()
		cost.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cost.autowrap_mode = TextServer.AUTOWRAP_OFF
		cost.set_icon_surface(&"dark" if dark else &"light")
		cost.add_theme_color_override("default_color", COST_TEXT_COLOR if dark else COST_INK_COLOR)
		row.add_child(cost)
		cost.add_theme_font_size_override("normal_font_size", 12)
		cost.set_costs({id: costs[id]}, stock, COST_SHORTAGE_COLOR, amount_first)
	row.visible = row.get_child_count() > 0


static func make_index_chip(label_text: String) -> Button:
	var b := Button.new()
	UI.set_copy(b, label_text)
	b.custom_minimum_size = Vector2(54, 24)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prep_hit_button(b)
	Typography.apply(b, &"caption")
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Color("d8c096"))
	b.add_theme_color_override("font_hover_color", Color("fff4d6"))
	b.add_theme_color_override("font_disabled_color", Color("705d49"))
	return b


static func style_index_chip(b: Button, active: bool, accent_brass := false) -> void:
	var bg := Color("593c26") if active else (Color("3a2618") if accent_brass else Color("2b1b11"))
	var box := UI.flat_box({
		"bg_color": bg,
		"corner_radius": 2,
		"content_margin_left": 8.0,
		"content_margin_right": 8.0,
		"content_margin_top": 2.0,
		"content_margin_bottom": 2.0,
	})
	var hov := box.duplicate()
	hov.bg_color = Color("6b492e") if active else Color("4a311f")
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", hov)
	b.add_theme_color_override("font_color", Color("fff4d6") if (active or accent_brass) else Color("c9b087"))


## ── 统一公共接口（子类按需覆写）──────────────────────────────────────────────
func present_state(_data: Dictionary) -> void:
	pass


func get_primary_control() -> Button:
	return null


func get_cost_row() -> HBoxContainer:
	return null


func get_output_label() -> ResourceText:
	return null


func get_salvage_control() -> Button:
	return null


func handle_escape() -> bool:
	return false


func reset_transient_state() -> void:
	pass


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled


func set_daylight(dl: Vector3) -> void:
	_daylight = dl
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("night_amt", clampf(dl.x, 0.0, 1.0))
		_shader_mat.set_shader_parameter("twilight_amt", clampf(dl.y, 0.0, 1.0))


## ── 共享舞台底图、光影与粒子震动管线 ────────────────────────────────────────────
func _setup_stage(p_station: String, p_mode: int) -> void:
	station_key = p_station
	shader_mode = p_mode
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.seed = 20261201 + p_mode * 97

	_backdrop = TextureRect.new()
	_backdrop.name = "CloseupBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.texture = InteriorArt.closeup_texture(p_station)
	_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = CLOSEUP_SHADER
	_shader_mat.set_shader_parameter("mode", p_mode)
	_backdrop.material = _shader_mat
	add_child(_backdrop)

	_fx_layer = Control.new()
	_fx_layer.name = "CloseupFxLayer"
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx_layer.z_index = 20
	_fx_layer.draw.connect(_draw_fx)
	add_child(_fx_layer)

	MotionGuard.bind(self, _sync_motion, false)
	_sync_motion()


func trigger_impact(amp := 3.5, flare := 1.0) -> void:
	if not motion_enabled:
		return
	_action_flare = maxf(_action_flare, flare)
	_shake_t = 0.16
	_shake_amp = amp
	set_process(true)


func spawn_burst(origin: Vector2, count: int, cols: Array[Color], grav := 220.0, spd_min := 65.0, spd_max := 210.0, ang_min := -PI * 0.92, ang_max := -PI * 0.08, sz := 4.0) -> void:
	if not motion_enabled:
		return
	for i in count:
		var ang := _rng.randf_range(ang_min, ang_max)
		var spd := _rng.randf_range(spd_min, spd_max)
		_particles.append({
			"x": origin.x + _rng.randf_range(-10.0, 10.0),
			"y": origin.y + _rng.randf_range(-8.0, 8.0),
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd,
			"g": grav,
			"life": 0.0,
			"max_life": _rng.randf_range(0.32, 0.72),
			"size": sz * _rng.randf_range(0.75, 1.35),
			"color": cols[i % cols.size()],
		})
	set_process(true)


func spawn_ring(center: Vector2, max_radius: float, col: Color, duration := 0.36) -> void:
	if not motion_enabled:
		return
	_rings.append({
		"x": center.x,
		"y": center.y,
		"max_r": max_radius,
		"color": col,
		"life": 0.0,
		"max_life": duration,
	})
	set_process(true)


func _sync_motion() -> void:
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
		if not motion_enabled:
			_shader_mat.set_shader_parameter("pointer_active", 0.0)
	if not motion_enabled:
		_action_flare = 0.0
		_shake_t = 0.0
		_pointer_active = 0.0
		_particles.clear()
		_rings.clear()
		if _backdrop != null:
			_backdrop.position = Vector2.ZERO
	var active := MotionGuard.visible(self) and (motion_enabled or not _particles.is_empty() or not _rings.is_empty())
	set_process(active)


func _process(delta: float) -> void:
	if not MotionGuard.visible(self):
		return
	var dt := minf(delta, 0.08)
	if motion_enabled:
		_clock += dt
		var mp := get_local_mouse_position()
		var inside := size.x > 10.0 and size.y > 10.0 and Rect2(Vector2.ZERO, size).has_point(mp)
		if inside:
			var target_uv := Vector2(clampf(mp.x / size.x, 0.0, 1.0), clampf(mp.y / size.y, 0.0, 1.0))
			_pointer_uv = target_uv if _pointer_active < 0.05 else _pointer_uv.lerp(target_uv, minf(1.0, dt * 14.0))
			_pointer_active = move_toward(_pointer_active, 1.0, dt * 5.0)
		else:
			_pointer_active = move_toward(_pointer_active, 0.0, dt * 4.0)
	if _action_flare > 0.0:
		_action_flare = maxf(0.0, _action_flare - dt * 1.45)
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - dt)
		if _backdrop != null:
			var f := _shake_t / 0.16
			_backdrop.position = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * (_shake_amp * f)
	elif _backdrop != null and _backdrop.position != Vector2.ZERO:
		_backdrop.position = Vector2.ZERO
	if not _particles.is_empty():
		var alive: Array[Dictionary] = []
		for p in _particles:
			p.life = float(p.life) + dt
			if float(p.life) < float(p.max_life):
				p.vy = float(p.vy) + float(p.g) * dt
				p.x = float(p.x) + float(p.vx) * dt
				p.y = float(p.y) + float(p.vy) * dt
				alive.append(p)
		_particles = alive
	if not _rings.is_empty():
		var alive_r: Array[Dictionary] = []
		for r in _rings:
			r.life = float(r.life) + dt
			if float(r.life) < float(r.max_life):
				alive_r.append(r)
		_rings = alive_r
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("elapsed", _clock)
		_shader_mat.set_shader_parameter("action_flare", _action_flare)
		_shader_mat.set_shader_parameter("heat_level", _heat_level)
		_shader_mat.set_shader_parameter("danger_flare", _danger_flare)
		_shader_mat.set_shader_parameter("oil_tint", _oil_tint)
		_shader_mat.set_shader_parameter("pointer_uv", _pointer_uv)
		_shader_mat.set_shader_parameter("pointer_active", _pointer_active if motion_enabled else 0.0)
	_tick_table(dt)
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func _tick_table(_dt: float) -> void:
	pass


func _draw_fx() -> void:
	for r in _rings:
		var rf := clampf(float(r.life) / maxf(0.01, float(r.max_life)), 0.0, 1.0)
		var ease_f := 1.0 - pow(1.0 - rf, 2.5)
		var rad := lerpf(6.0, float(r.max_r), ease_f)
		var rc: Color = r.color
		rc.a *= (1.0 - rf)
		_fx_layer.draw_arc(Vector2(float(r.x), float(r.y)), rad, 0.0, TAU, 24, rc, maxf(1.2, 3.0 * (1.0 - rf)), true)
	for p in _particles:
		var frac := clampf(float(p.life) / maxf(0.01, float(p.max_life)), 0.0, 1.0)
		var c: Color = p.color
		c.a *= (1.0 - frac * frac)
		var s := maxf(2.0, float(p.size) * (1.0 - frac * 0.35))
		_fx_layer.draw_rect(Rect2(floorf(float(p.x) - s * 0.5), floorf(float(p.y) - s * 0.5), s, s), c)
	_draw_table_fx(_fx_layer)


func _draw_table_fx(_canvas: Control) -> void:
	pass
