extends Control
## A fixed focus/hover target with an independently lifted paper sheet.
const UI = preload("res://scripts/views/ui_theme.gd")
var surface := Control.new()
var paper := Panel.new()
var shadow := ColorRect.new()
var body := HBoxContainer.new()
var stock := ShaderMaterial.new()
var shade := ShaderMaterial.new()
var motion_enabled := true
var transition: Tween
var hovered := false
var pointer := Vector2.ZERO
var elevation := 0.0:
	set(value):
		elevation = value
		_arrange_surface()

func _init() -> void:
	custom_minimum_size = Vector2(220,92)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("ui_custom_feedback",true)
	stock.shader = preload("res://assets/ui/shaders/floating_card_stock.gdshader")
	stock.set_shader_parameter("paper_strength",0.65)
	shade.shader = preload("res://assets/ui/shaders/floating_card_shadow.gdshader")
	paper.material = stock
	shadow.material = shade
	for decoration in [surface,paper,shadow,body]:
		decoration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)
	add_child(surface)
	surface.add_child(paper)
	surface.add_child(body)
	body.add_theme_constant_override("separation",8)
	set_earned(false)
	set_process(false)

func _ready() -> void:
	resized.connect(_arrange_surface)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	get_window().mouse_exited.connect(_set_hovered.bind(false))
	get_window().visibility_changed.connect(_set_hovered.bind(false))
	visibility_changed.connect(_set_hovered.bind(false))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_arrange_surface()

func set_earned(earned: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("eee9dc" if earned else "f4eddd")
	style.border_color=Color("c5ad83",.25 if earned else .7)
	style.set_border_width_all(0 if earned else 1)
	style.set_corner_radius_all(3)
	style.anti_aliasing = true
	paper.add_theme_stylebox_override("panel",style)

func _set_hovered(value: bool) -> void:
	if hovered == value:
		return
	hovered = value
	_sync_hover()

func _sync_hover() -> void:
	var active := is_visible_in_tree() and get_window().visible and hovered
	if transition != null:
		transition.kill()
	set_process(active and motion_enabled)
	var target := 1.0 if active else 0.0
	if motion_enabled and is_visible_in_tree():
		transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		transition.tween_property(self,"elevation",target,0.16)
	else:
		elevation = target
	if not active or not motion_enabled:
		pointer = Vector2.ZERO
	_arrange_surface()

func _process(delta: float) -> void:
	var target := (get_local_mouse_position()/size.max(Vector2.ONE)-Vector2(0.5,0.5))*2.0
	pointer = pointer.lerp(target.clamp(Vector2(-1,-1),Vector2.ONE),1.0-exp(-delta*16.0))
	_arrange_surface()

func _draw() -> void:
	if has_focus(true):
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), UI.ORANGE, false, 2)

func _arrange_surface() -> void:
	surface.size = size
	surface.position = Vector2(0,-4.0*elevation)
	paper.position = Vector2(3,4)
	paper.size = (size-Vector2(6,8)).max(Vector2.ONE)
	paper.pivot_offset = paper.size*0.5
	# Only the backing sheet foreshortens; type and badge pixels stay undistorted.
	paper.scale = Vector2(1.0+elevation*0.005-absf(pointer.x)*0.003,1.0-absf(pointer.y)*0.002)
	body.position = Vector2(12,11)
	body.size = (size-Vector2(24,22)).max(Vector2.ONE)
	shadow.position = paper.position-Vector2(12,12)
	shadow.size = paper.size+Vector2(24,24)
	stock.set_shader_parameter("extent",paper.size)
	stock.set_shader_parameter("elevation",elevation)
	stock.set_shader_parameter("light_pointer",pointer)
	shade.set_shader_parameter("card_size",paper.size)
	shade.set_shader_parameter("elevation",elevation)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	stock.set_shader_parameter("motion_enabled",1.0 if enabled else 0.0)
	_sync_hover()
