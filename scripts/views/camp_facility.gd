@tool
extends Button
## Only interaction changes here. All art, captions and positions live in the scene.
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const TextureMotion = preload("res://scripts/views/camp_texture_motion.gd")
const BUILDING_SHADER = preload("res://assets/ui/shaders/camp_building.gdshader")
const ROOF_ATLAS = preload("res://assets/backgrounds/frames/camp_lighting/roofs.png")
const WINDOW_ATLAS = preload("res://assets/backgrounds/frames/camp_lighting/windows.png")
var building_materials: Array[ShaderMaterial] = []
var motion_enabled := true
var hover_tween: Tween
var press_tween: Tween
var hover_amount := 0.0:
	set(value):
		hover_amount = value
		for surface in building_materials:
			surface.set_shader_parameter("hover_amount", value)
		_apply_plaque_lighting()
		queue_redraw()
var press_amount := 0.0:
	set(value):
		press_amount = value
		for surface in building_materials:
			surface.set_shader_parameter("press_amount", value)
		queue_redraw()
var env_darkness := 0.0
var env_twilight := 0.0
var env_overcast := 0.0
var env_window_lit := 0.0
var env_plaque_lamp := 0.0
var env_hearth_lit := 1.0
var plaque_node: Panel
var plaque_glow_layer: Control
var normal_style: StyleBox
var plaque_base_top := -19.0
var plaque_base_bottom := -1.0
const HIGHLIGHT = preload("res://assets/ui/samurai/camp_plaque_highlight.tres")
var caption: String:
	get:
		var label: Label = Bindings.collect(self, "facility_ref").get("caption")
		return label.text if label != null else ""
	set(value):
		var label: Label = Bindings.collect(self, "facility_ref").get("caption")
		if label != null:
			label.text = value
var plaque_icon: Texture2D:
	get:
		var icon_node: TextureRect = Bindings.collect(self, "facility_ref").get("icon")
		return icon_node.texture if icon_node != null else null
	set(value):
		var icon_node: TextureRect = Bindings.collect(self, "facility_ref").get("icon")
		if icon_node != null:
			icon_node.texture = value

func _ready() -> void:
	var icon_node: TextureRect=Bindings.collect(self,"facility_ref").get("icon")
	if icon_node!=null:icon_node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for art in art_nodes():
		var surface := ShaderMaterial.new()
		surface.shader = BUILDING_SHADER
		surface.set_shader_parameter("preserve_base_color",art.get_meta("preserve_base_color",false))
		surface.set_shader_parameter("roof_atlas", ROOF_ATLAS)
		surface.set_shader_parameter("roof_tile", art.get_meta("roof_tile", art.get_meta("window_tile", -1)))
		surface.set_shader_parameter("window_atlas", WINDOW_ATLAS)
		surface.set_shader_parameter("window_tile", art.get_meta("window_tile", -1))
		art.material = surface
		building_materials.append(surface)
	if tooltip_text.is_empty():
		tooltip_text = caption + " · 点击进入"
	button_down.connect(_press_flash)
	plaque_node = Bindings.collect(self, "facility_ref").get("plaque")
	if plaque_node != null:
		normal_style = plaque_node.get_theme_stylebox("panel")
		plaque_base_top = plaque_node.offset_top
		plaque_base_bottom = plaque_node.offset_bottom
		plaque_glow_layer = Control.new()
		plaque_glow_layer.name = "NightInnerGlow"
		plaque_glow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque_glow_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plaque_glow_layer.draw.connect(_draw_plaque_inner_glow)
		plaque_node.add_child(plaque_glow_layer)
		plaque_node.move_child(plaque_glow_layer, 0)
	for event in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		event.connect(_update_highlight)
	toggled.connect(func(_pressed): _update_highlight())
	_update_highlight()

func set_environment_light(daylight: Vector3, overcast := 0.0, window_lit := -1.0, plaque_lamp := -1.0, hearth_lit := -1.0) -> void:
	env_darkness = clampf(daylight.x, 0.0, 1.0)
	env_twilight = clampf(daylight.y, 0.0, 1.0)
	env_overcast = clampf(overcast, 0.0, 1.0)
	if window_lit >= 0.0:
		env_window_lit = clampf(window_lit, 0.0, 1.0)
	else:
		env_window_lit = smoothstep(0.34, 0.83, env_darkness)
	if plaque_lamp >= 0.0:
		env_plaque_lamp = clampf(plaque_lamp, 0.0, 1.0)
	else:
		env_plaque_lamp = smoothstep(0.34, 0.83, env_darkness)
	if hearth_lit >= 0.0:
		env_hearth_lit = clampf(hearth_lit, 0.0, 1.0)
	for surface in building_materials:
		surface.set_shader_parameter("window_lit", env_window_lit)
		surface.set_shader_parameter("plaque_lit", env_plaque_lamp)
		surface.set_shader_parameter("hearth_lit", env_hearth_lit)
	_apply_plaque_lighting()
	queue_redraw()

func _apply_plaque_lighting() -> void:
	if plaque_node == null:
		return
	var hover_lift := roundf(-1.5 * clampf(hover_amount, 0.0, 1.0)) if not disabled else 0.0
	plaque_node.offset_top = plaque_base_top + hover_lift
	plaque_node.offset_bottom = plaque_base_bottom + hover_lift
	var rest := Color(1.0, 1.0, 1.0, 0.94)
	rest = rest.lerp(Color(0.97, 0.91, 0.83, 0.94), env_twilight * 0.45)
	rest = rest.lerp(Color(0.92, 0.92, 0.90, 0.92), env_overcast * 0.35)
	# At night, keep the wooden signboard warm-grounded instead of a glowing yellow neon box.
	var night_warm := Color(0.88, 0.80, 0.66, 0.95)
	var night_dim := Color(0.68, 0.66, 0.64, 0.88)
	var night_col := night_dim.lerp(night_warm, clampf(env_plaque_lamp, 0.0, 1.0))
	rest = rest.lerp(night_col, env_darkness)
	if disabled:
		rest = rest * Color(0.90, 0.88, 0.85, 0.72)
	plaque_node.modulate = rest.lerp(Color.WHITE, clampf(hover_amount, 0.0, 1.0))
	if is_instance_valid(plaque_glow_layer):
		plaque_glow_layer.queue_redraw()

func _draw_plaque_inner_glow() -> void:
	if not is_instance_valid(plaque_glow_layer):
		return
	var sz := plaque_glow_layer.size
	if sz.x < 8.0 or sz.y < 6.0:
		return
	# Subtle light Japanese wood-tag / signboard polish (top 1px catch-light + faint lower wood warmth, zero outer border).
	var day_vis := 1.0 - env_darkness * 0.65
	plaque_glow_layer.draw_rect(Rect2(2.0, 1.0, sz.x - 4.0, 1.0), Color(1.0, 0.98, 0.92, (0.34 + hover_amount * 0.22) * day_vis))
	plaque_glow_layer.draw_rect(Rect2(2.0, sz.y - 2.0, sz.x - 4.0, 1.5), Color(0.28, 0.20, 0.12, 0.14))
	var glow := env_plaque_lamp * smoothstep(0.24, 0.75, env_darkness)
	if glow <= 0.01:
		return
	# Soft downward overhead-lamp gradient at night (bright top bevel, gentle warm center, zero neon block).
	plaque_glow_layer.draw_rect(Rect2(3.0, 1.0, sz.x - 6.0, 1.5), Color(1.0, 0.90, 0.62, glow * 0.34))
	plaque_glow_layer.draw_rect(Rect2(3.0, 2.5, sz.x - 6.0, (sz.y - 4.5) * 0.55), Color(1.0, 0.82, 0.44, glow * 0.14))
	plaque_glow_layer.draw_rect(Rect2(6.0, 2.5, sz.x - 12.0, sz.y - 5.5), Color(1.0, 0.88, 0.56, glow * 0.09))

func _update_highlight() -> void:
	var plaque: Panel = plaque_node if plaque_node != null else Bindings.collect(self, "facility_ref").get("plaque")
	if plaque != null:
		plaque.add_theme_stylebox_override("panel", HIGHLIGHT if not disabled and (is_hovered() or has_focus() or button_pressed) else normal_style)
	var active := not disabled and (is_hovered() or has_focus() or button_pressed)
	if hover_tween != null:
		hover_tween.kill()
	if motion_enabled and is_inside_tree() and not Engine.is_editor_hint():
		hover_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hover_tween.tween_property(self, "hover_amount", 1.0 if active else 0.0, 0.075)
	else:
		hover_amount = 1.0 if active else 0.0
	_apply_plaque_lighting()

func art_nodes() -> Array[TextureRect]:
	var result: Array[TextureRect] = []
	for node in find_children("*", "TextureRect", true, false):
		if node.get_meta("camp_artwork", false):
			result.append(node)
	return result

## Visible architecture bounds; transparent sprite margins are not entrance content.
func piece_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for node in art_nodes():
		if not node.visible:
			continue
		var bounds: Rect2 = node.get_meta("camp_visible_rect",Rect2(Vector2.ZERO, node.size))
		result.append(get_global_transform().affine_inverse() * node.get_global_transform() * bounds)
	return result

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	TextureMotion.apply(self, enabled)
	for surface in building_materials:
		surface.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
	if not enabled:
		if press_tween != null:
			press_tween.kill()
		press_amount = 0.0
	_update_highlight()

func _press_flash() -> void:
	if disabled or not motion_enabled or Engine.is_editor_hint():
		return
	if press_tween != null:
		press_tween.kill()
	press_amount = 1.0
	press_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	press_tween.tween_property(self, "press_amount", 0.0, 0.24)

func _draw() -> void:
	# Soft warm night ambient glow behind the bottom UI plaque (stays lit evening & late night, zero border).
	var plaque_glow := env_plaque_lamp * smoothstep(0.24, 0.75, env_darkness)
	if plaque_glow > 0.01 and plaque_node != null:
		var pr := plaque_node.get_rect()
		var pc := pr.get_center()
		for ring in range(3, 0, -1):
			var points := PackedVector2Array()
			var rx := (pr.size.x * 0.56) * (0.72 + float(ring) * 0.20)
			var ry := (pr.size.y * 0.65) * (0.68 + float(ring) * 0.24)
			for step in 24:
				var angle := TAU * step / 24.0
				points.append(pc + Vector2(cos(angle) * rx, sin(angle) * ry))
			draw_colored_polygon(points, Color(1.0, 0.78, 0.34, plaque_glow * 0.055))
	if hover_amount < 0.01:
		return
	# Light on the ground belongs behind the art, without changing its transform.
	var center := Vector2(size.x * 0.5, size.y - 22)
	var radius := minf(size.x * 0.42, 72.0)
	for ring in range(6, 0, -1):
		var points := PackedVector2Array()
		var r := radius * ring / 6.0
		for step in 32:
			var angle := TAU * step / 32.0
			points.append(center + Vector2(cos(angle) * r, sin(angle) * r * 0.13))
		draw_colored_polygon(points, Color(1.0, 0.81, 0.36, hover_amount * 0.032))
