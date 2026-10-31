@tool
extends Control
## Existing camp artwork, presented as a quiet vignette rather than another text box.
const HILLS = preload("res://assets/backgrounds/frames/far/pine_peak/000.png")
func _ready() -> void:
	resized.connect(queue_redraw)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/ui/shaders/camp_building.gdshader")
	material.set_shader_parameter("lighting_strength",0.0)
	$House.material = material
func _draw() -> void:
	var floor_y := size.y * 0.82
	draw_circle(Vector2(size.x*0.66,size.y*0.30),size.y*0.24,Color(0.93,0.81,0.54,0.20))
	draw_texture_rect(HILLS,Rect2(Vector2(0,floor_y-size.x*0.42),Vector2(size.x,size.x*0.46)),false,Color(0.48,0.60,0.49,0.20))
	var points := PackedVector2Array()
	for i in 48:
		var angle := TAU*i/48.0
		points.append(Vector2(size.x*0.5,floor_y+4)+Vector2(cos(angle)*size.x*0.40,sin(angle)*7))
	draw_colored_polygon(points,Color(0.25,0.34,0.26,0.16))
