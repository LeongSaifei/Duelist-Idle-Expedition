extends Node2D
## Loose native camp details meet each foundation; the ground stays continuous.
const ATLAS=preload("res://assets/backgrounds/frames/expedition/roadside/roadside.png")
const NORMAL=preload("res://assets/backgrounds/frames/expedition/roadside/roadside_normal.png")
const INK=preload("res://assets/ui/shaders/expedition_prop.gdshader")
var view: Control
var front:=false
var ink:=ShaderMaterial.new()
func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	ink.shader=INK;ink.set_shader_parameter("normal_texture",NORMAL)
	ink.set_shader_parameter("cell_size",Vector2(128,128));ink.set_shader_parameter("wind_strength",.5)
	material=ink;view.light_rig.register(ink)
func _detail(index: int,at: Vector2,extent: float) -> void:
	var source:=Rect2((index%3)*128,(index/3)*128,128,128)
	var scale:=extent/128.0
	draw_texture_rect_region(ATLAS,Rect2(at-Vector2(64,116)*scale,Vector2.ONE*extent),source,Color.WHITE)
func _draw() -> void:
	if view.background!=null:return
	for marker in view.markers:
		var scale: float=marker.artwork_scale(marker.size.x)*2.0
		var foot: Vector2=marker.position+marker.foot()
		if front:
			_detail(1,foot+Vector2(34,3)*scale,18*scale)
		else:
			_detail(1,foot+Vector2(-43,1)*scale,16*scale)
