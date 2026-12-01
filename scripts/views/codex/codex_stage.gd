extends PanelContainer
## The character and its procedural landscape occupy the same panel content rect.
const FrameShadow = preload("res://scripts/views/camp/dock/camp_frame_shadow.gd")

@export_range(0.0, 1.0) var ground_ratio := 0.80:
	set(value):
		ground_ratio = value
		if is_node_ready():
			light_material.set_shader_parameter("ground_ratio", value)

var light_material := ShaderMaterial.new()
var inset_shadow: Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	light_material.shader = preload("res://assets/ui/materials/portrait_stage_light.gdshader")
	light_material.set_shader_parameter("ground_ratio", ground_ratio)
	var backdrop := ColorRect.new()
	backdrop.name = "Landscape"
	backdrop.material = light_material
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	move_child(backdrop, 0)
	backdrop.resized.connect(func(): light_material.set_shader_parameter("extent", backdrop.size))
	inset_shadow = FrameShadow.new()
	inset_shadow.name = "InsetShadow"
	inset_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inset_shadow)

func set_motion_enabled(enabled: bool) -> void:
	preload("res://scripts/views/shared/rendering/ui_motion.gd").set_global_motion(enabled)
