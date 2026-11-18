extends PanelContainer
## A layered miniature stage; the full character animation stays on its own plane.
const SHRINE := preload("res://assets/backgrounds/frames/far/shrine_island/000.png")
const HILLS := preload("res://assets/backgrounds/frames/far/pine_peak/000.png")
const CEDAR := preload("res://assets/backgrounds/frames/shrine_board/ground/cedar_00.png")
@export var residence_mode := false
@export var ground_ratio := 0.80
var stage_light := ColorRect.new()
var light_material := ShaderMaterial.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	light_material.shader = preload("res://assets/ui/shaders/portrait_stage_light.gdshader")
	stage_light.material = light_material
	stage_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage_light)
	move_child(stage_light,0)
	stage_light.resized.connect(func(): light_material.set_shader_parameter("extent",stage_light.size))
func set_motion_enabled(enabled: bool) -> void:
	light_material.set_shader_parameter("motion_enabled",1.0 if enabled else 0.0)
func _ellipse(center: Vector2, extent: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in 64:
		var angle := TAU * index / 64.0
		points.append(center + Vector2(cos(angle), sin(angle)) * extent)
	draw_colored_polygon(points, color)
func _draw() -> void:
	if size.x < 4 or size.y < 4:
		return
	for y in int(size.y):
		var color := Color("c3cec4").lerp(Color("eee4ce"),float(y)/size.y)
		draw_rect(Rect2(0,y,size.x,1),color)
	var horizon := size.y * 0.69
	var wide := size.x * 1.25
	draw_texture_rect(HILLS,Rect2(Vector2(-size.x*0.08,horizon-wide*0.40),Vector2(wide,wide*0.46)),false,Color(0.72,0.76,0.68,0.18))
	draw_circle(Vector2(size.x*0.73,size.y*0.28),minf(size.x,size.y)*0.14,Color(0.85,0.64,0.45,0.20))
	var shrine_width := size.x * 0.72
	draw_texture_rect(SHRINE,Rect2(Vector2(size.x*0.14,horizon-shrine_width*0.49),Vector2(shrine_width,shrine_width*0.49)),false,Color(0.60,0.63,0.55,0.16))
	var foot := Vector2(size.x*0.5,size.y*ground_ratio)
	if residence_mode:
		# Reuse the published cedar material for a quiet, grounded veranda.
		var floor_top := size.y*0.65
		draw_texture_rect(CEDAR,Rect2(0,floor_top,size.x,size.y-floor_top),true,Color(1.0,0.91,0.77,0.76))
		draw_rect(Rect2(0,floor_top,size.x,2),Color("8b7357"))
		_ellipse(foot+Vector2(0,2),Vector2(size.x*0.13,minf(7,size.y*0.025)),Color(0.15,0.12,0.09,0.28))
		return
	var radius := Vector2(size.x*0.30,minf(size.y*0.07,size.x*0.10))
	_ellipse(foot+Vector2(0,12),radius*Vector2(1.08,1.05),Color(0.20,0.25,0.22,0.11))
	_ellipse(foot+Vector2(0,7),radius,Color("998e76"))
	_ellipse(foot,radius,Color("d8ceb5"))
	_ellipse(foot-Vector2(0,1),radius*Vector2(0.96,0.91),Color("e6ddc5"))
	_ellipse(foot+Vector2(2,1),radius*Vector2(0.36,0.26),Color(0.20,0.23,0.20,0.23))
	for index in 3:
		var x := size.x*(0.26+0.24*index)
		draw_line(Vector2(x,foot.y-radius.y*0.65),Vector2(x,foot.y+radius.y*0.65),Color(0.50,0.46,0.35,0.10))
