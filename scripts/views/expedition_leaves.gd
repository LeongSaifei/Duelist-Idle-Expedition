extends Node2D
const ATLAS=preload("res://assets/backgrounds/frames/expedition/layers/falling_leaves.png")
const NORMAL=preload("res://assets/backgrounds/frames/expedition/layers/falling_leaves_normal.png")
const INK=preload("res://assets/ui/shaders/expedition_prop.gdshader")
var view: Control
func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var ink:=ShaderMaterial.new();ink.shader=INK
	ink.set_shader_parameter("normal_texture",NORMAL);ink.set_shader_parameter("cell_size",Vector2(16,16));ink.set_shader_parameter("wind_strength",0.0)
	material=ink;view.light_rig.register(ink)
func _draw() -> void:
	if view.background!=null or view.locations.is_empty():return
	var time: float=view._clock
	var count:=4 if view.size.y<210 else 10
	for index in count:
		var phase:=float(index)
		var age:=fposmod(time*(.035+fmod(phase,.7)*.03)+phase*.137,1.0)
		var x: float=fposmod(phase*139.3+time*view.light_rig.wind_velocity.x+sin(age*9.0+phase)*21.0-view.scroll_offset*.17,view.size.x+40)-20
		var y:=age*(view.size.y+32)-16
		var region: int=view.biomes.dominant(x+view.scroll_offset)
		var climate: String=view.biomes.region(region).climate
		if climate=="snow":
			draw_rect(Rect2(Vector2(x,y).round(),Vector2(1 if index%3 else 2,1)),Color(.85,.90,.91,.25+age*.25))
			continue
		if climate=="rain":
			draw_line(Vector2(x,y).round(),Vector2(x+1,y+4).round(),Color(.63,.76,.76,.18),1)
			continue
		if climate in ["spores","glints","ash"]:
			var color:=Color(.63,.72,.65,.22) if climate=="spores" else Color(.72,.81,.85,.28) if climate=="glints" else Color(.69,.68,.59,.23)
			var particle_position:=Vector2(x,view.size.y-y if climate=="spores" else y).round()
			draw_rect(Rect2(particle_position,Vector2(1,1)),color*(.7+sin(time+phase)*.25))
			continue
		var forest: float=view.biomes.weights(x+view.scroll_offset).x
		if forest<.05 or index>=5:continue
		var frame:=int(time*5+phase*1.7)%8
		var extent:=8.0 if index%3 else 11.0
		var source:=Rect2((frame%4)*16,(frame/4)*16,16,16)
		draw_texture_rect_region(ATLAS,Rect2(Vector2(x,y).round(),Vector2.ONE*extent),source,Color(.86,.92,.81,(.25+age*.18)*forest))
