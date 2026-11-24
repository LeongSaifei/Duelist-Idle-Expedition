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
		queue_redraw()
var press_amount := 0.0:
	set(value):
		press_amount = value
		for surface in building_materials:
			surface.set_shader_parameter("press_amount", value)
		queue_redraw()
var normal_style: StyleBox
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
	if icon_node!=null:icon_node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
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
	var plaque: Panel = Bindings.collect(self, "facility_ref").get("plaque")
	if plaque != null:
		normal_style = plaque.get_theme_stylebox("panel")
	for event in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		event.connect(_update_highlight)
	toggled.connect(func(_pressed): _update_highlight())
	_update_highlight()

func _update_highlight() -> void:
	var plaque: Panel = Bindings.collect(self, "facility_ref").get("plaque")
	if plaque != null:
		plaque.add_theme_stylebox_override("panel", HIGHLIGHT if not disabled and (is_hovered() or has_focus() or button_pressed) else normal_style)
	var active := not disabled and (is_hovered() or has_focus() or button_pressed)
	if hover_tween != null:
		hover_tween.kill()
	if motion_enabled and is_inside_tree() and not Engine.is_editor_hint():
		hover_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hover_tween.tween_property(self, "hover_amount", 1.0 if active else 0.0, 0.16)
	else:
		hover_amount = 1.0 if active else 0.0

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
