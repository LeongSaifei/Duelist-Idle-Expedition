extends Node
## Paper materials shade only panel draw commands. Labels, portraits and icons
## are separate CanvasItems and retain their original pixels and colors.
const PAPER = preload("res://assets/ui/materials/paper_surface.gdshader")
var enabled := true
var surfaces: Array[WeakRef] = []
var host: Control

func configure(root: Control) -> void:
	host = root
	_scan(root)
	get_tree().node_added.connect(_node_added)

func _scan(node: Node) -> void:
	if node is PanelContainer:
		_bind(node)
	for child in node.get_children():
		_scan(child)

func _node_added(node: Node) -> void:
	if node is PanelContainer and is_instance_valid(host) and host.is_ancestor_of(node):
		call_deferred("_bind_by_id", node.get_instance_id())


func _bind_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if is_instance_valid(obj) and obj is PanelContainer:
		_bind(obj as PanelContainer)

func _bind(panel: PanelContainer) -> void:
	if not is_instance_valid(panel) or panel.material != null:
		return
	var paper := ShaderMaterial.new()
	paper.shader = PAPER
	paper.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
	panel.material = paper
	panel.resized.connect(_resize.bind(weakref(panel)))
	surfaces = surfaces.filter(func(reference: WeakRef): return is_instance_valid(reference.get_ref()))
	surfaces.append(weakref(panel))
	_resize(weakref(panel))

func _resize(reference: WeakRef) -> void:
	var panel = reference.get_ref()
	if is_instance_valid(panel):
		panel.material.set_shader_parameter("surface_size", panel.size)

func set_enabled(value: bool) -> void:
	enabled = value
	for reference in surfaces:
		var panel = reference.get_ref()
		if is_instance_valid(panel):
			panel.material.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
