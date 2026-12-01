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
##   - has_blocking_overlay() -> bool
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
const COST_SHORTAGE_INK := Color("9e2418")
const COST_TEXT_COLOR := Color("f3e5cb")
const COST_INK_COLOR := Color("2b1e14")
const BACKDROP_OVERSCAN := 6.0


static func inscription_icon_id(recipe_id: String) -> String:
	var key := "ins_" + recipe_id
	if ItemIcons.has_icon(key):
		return key
	return "ins_ironwall"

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
var _callouts: Array[Dictionary] = []
var _seals: Array[Dictionary] = []
var _pointer_uv := Vector2(-1.0, -1.0)
var _pointer_active := 0.0
var _rng := RandomNumberGenerator.new()


## ── 共享静态器物构建辅助 ───────────────────────────────────────────────────────
static func clamp_text_width(font: Font, text: String, font_size: int, max_width: float) -> String:
	if font == null or text.is_empty() or max_width <= 8.0:
		return text
	if Typography.text_size(font, text, font_size).x <= max_width:
		return text
	var ell := "…"
	var ell_w := Typography.text_size(font, ell, font_size).x
	var out := text
	while out.length() > 1 and Typography.text_size(font, out, font_size).x + ell_w > max_width:
		out = out.left(out.length() - 1)
	return out + ell


func step_hover_map(map: Dictionary, key: Variant, target_on: bool, dt: float, speed := 14.0) -> bool:
	var target := 1.0 if target_on else 0.0
	var cur := float(map.get(key, 0.0))
	var nxt := target if not motion_enabled else move_toward(cur, target, dt * speed)
	if absf(nxt - cur) > 0.001:
		map[key] = nxt
		return true
	if not map.has(key):
		map[key] = target
	return false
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
		cost.set_costs({id: costs[id]}, stock, COST_SHORTAGE_COLOR if dark else COST_SHORTAGE_INK, amount_first)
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


func has_blocking_overlay() -> bool:
	return false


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
	_backdrop.offset_left = -BACKDROP_OVERSCAN
	_backdrop.offset_top = -BACKDROP_OVERSCAN
	_backdrop.offset_right = BACKDROP_OVERSCAN
	_backdrop.offset_bottom = BACKDROP_OVERSCAN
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


func spawn_callout(origin: Vector2, text: String, col := Color("fff2c4"), duration := 0.88) -> void:
	if not motion_enabled or text.is_empty():
		return
	_callouts.append({
		"x": origin.x,
		"y": origin.y,
		"text": text,
		"color": col,
		"life": 0.0,
		"max_life": duration,
	})
	set_process(true)


func spawn_seal_bloom(center: Vector2, glyph: String, tint := Color("c43b28"), duration := 0.62) -> void:
	if not motion_enabled or glyph.is_empty():
		return
	_seals.append({
		"x": center.x,
		"y": center.y,
		"glyph": glyph,
		"color": tint,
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
		_callouts.clear()
		_seals.clear()
		if _backdrop != null:
			_backdrop.position = Vector2(-BACKDROP_OVERSCAN, -BACKDROP_OVERSCAN)
	var active := MotionGuard.visible(self) and (motion_enabled or not _particles.is_empty() or not _rings.is_empty() or not _callouts.is_empty() or not _seals.is_empty())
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
	var rest_pos := Vector2(-BACKDROP_OVERSCAN, -BACKDROP_OVERSCAN)
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - dt)
		if _backdrop != null:
			var f := _shake_t / 0.16
			var amp := minf(_shake_amp * f, BACKDROP_OVERSCAN)
			_backdrop.position = rest_pos + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * amp
	elif _backdrop != null and _backdrop.position != rest_pos:
		_backdrop.position = rest_pos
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
	if not _callouts.is_empty():
		var alive_c: Array[Dictionary] = []
		for c in _callouts:
			c.life = float(c.life) + dt
			if float(c.life) < float(c.max_life):
				alive_c.append(c)
		_callouts = alive_c
	if not _seals.is_empty():
		var alive_s: Array[Dictionary] = []
		for s in _seals:
			s.life = float(s.life) + dt
			if float(s.life) < float(s.max_life):
				alive_s.append(s)
		_seals = alive_s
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
	var fh := Typography.HEADING
	if fh != null:
		for s in _seals:
			var sf := clampf(float(s.life) / maxf(0.01, float(s.max_life)), 0.0, 1.0)
			var alpha := minf(1.0, (1.0 - sf) * 2.2) * minf(1.0, sf * 12.0 + 0.35)
			var sc := 1.0 + maxf(0.0, (0.24 - sf) * 1.65)
			var rad := 20.0 * sc
			var pos := Vector2(float(s.x), float(s.y))
			var col: Color = s.color
			_fx_layer.draw_circle(pos, rad * 1.32, Color(col.r, col.g, col.b, 0.14 * alpha))
			_fx_layer.draw_circle(pos, rad, Color(col.r, col.g, col.b, 0.86 * alpha))
			var g := String(s.glyph)
			var fsz := int(roundf(16.0 * sc))
			var gsz := Typography.text_size(fh, g, fsz)
			Typography.draw_text(_fx_layer, fh, Vector2(roundf(pos.x - gsz.x * 0.5), roundf(pos.y + float(fsz) * 0.36)), g, fsz, Color(1.0, 0.96, 0.86, 0.96 * alpha))
		for c in _callouts:
			var cf := clampf(float(c.life) / maxf(0.01, float(c.max_life)), 0.0, 1.0)
			var alpha := minf(1.0, (1.0 - cf) * 2.4) * minf(1.0, cf * 10.0 + 0.25)
			var rise := (1.0 - pow(1.0 - cf, 2.2)) * 28.0
			var txt := String(c.text)
			var tsz := Typography.text_size(fh, txt, 14)
			var pt := Vector2(roundf(float(c.x) - tsz.x * 0.5), roundf(float(c.y) - rise))
			var col: Color = c.color
			col.a *= alpha
			Typography.draw_text(_fx_layer, fh, pt + Vector2(1.0, 1.5), txt, 14, Color(0.06, 0.03, 0.02, 0.78 * alpha))
			Typography.draw_text(_fx_layer, fh, pt, txt, 14, col)


func _draw_table_fx(_canvas: Control) -> void:
	pass
