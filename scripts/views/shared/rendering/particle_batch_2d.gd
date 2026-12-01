class_name ParticleBatch2D
extends MultiMeshInstance2D
## GPU-instanced 2D pixel-quad batcher built on Godot's MultiMeshInstance2D.
## Renders up to `capacity` colored/scaled/rotated quads in a single draw call.

var capacity: int = 256
var _cursor: int = 0


func _init(max_instances: int = 256) -> void:
	capacity = maxi(1, max_instances)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	multimesh = mm


func begin() -> void:
	_cursor = 0


func push_quad(center: Vector2, size_px: Vector2, color: Color, rotation_rad: float = 0.0) -> void:
	if multimesh == null or _cursor >= capacity:
		return
	var xform := Transform2D(rotation_rad, size_px, 0.0, center)
	multimesh.set_instance_transform_2d(_cursor, xform)
	multimesh.set_instance_color(_cursor, color)
	_cursor += 1


func commit() -> void:
	if multimesh != null:
		multimesh.visible_instance_count = _cursor


func clear_instances() -> void:
	_cursor = 0
	if multimesh != null:
		multimesh.visible_instance_count = 0


func active_count() -> int:
	return _cursor
