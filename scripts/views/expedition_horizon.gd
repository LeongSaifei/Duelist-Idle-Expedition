extends Control
## Continuous atmospheric ridges, with slower travel than the walking surface.
var view: Control

func _draw() -> void:
	for layer in range(3):
		var parallax:=.12+layer*.15
		var profile:=PackedVector2Array();var colors:=PackedColorArray()
		for x in range(-8,ceili(view.size.x)+12,6):
			var world_x: float=x+view.scroll_offset*parallax
			var biome: Vector3=view.biomes.weights(x+view.scroll_offset)
			var rolling:=sin(world_x*.008+layer*1.7)*.65+sin(world_x*.017+layer)*.25+sin(world_x*.031)*.10
			var crag:=absf(sin(world_x*.013+layer))*.5+sin(world_x*.026+layer)*.2
			var relief:=lerpf(rolling,crag,biome.y*.85)
			var y:=view.size.y*(.42+layer*.075)-relief*(16+layer*5)
			profile.append(Vector2(x,roundf(y)))
			var color: Color=view.biomes.color_at(x+view.scroll_offset,"palette",0)
			var haze: Color=view.biomes.color_at(x+view.scroll_offset,"sky",1)
			colors.append(color.lerp(haze,.48-layer*.15))
		profile.append(Vector2(view.size.x+12,view.size.y+8));profile.append(Vector2(-8,view.size.y+8))
		colors.append(colors[colors.size()-1]);colors.append(colors[0])
		draw_polygon(profile,colors)
