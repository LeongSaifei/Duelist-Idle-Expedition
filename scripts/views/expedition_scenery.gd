extends Node2D
## Small world props and air share the route's clock and never receive input.
const ATLAS = preload("res://assets/backgrounds/frames/expedition/roadside/roadside.png")
const OLD_ATLAS = preload("res://assets/backgrounds/frames/expedition/scenery.png")
const NAMES = ["reed_clump", "moss_boulders", "road_shrine", "rope_fence", "supply_stack", "flower_bank"]
const OLD_NAMES = ["pine", "rocks", "grass", "cairn", "lantern", "campfire"]
const INK=preload("res://assets/ui/shaders/expedition_prop.gdshader")
const NORMAL=preload("res://assets/backgrounds/frames/expedition/roadside/roadside_normal.png")
const OLD_NORMAL=preload("res://assets/backgrounds/frames/expedition/layers/scenery_normal.png")
var view: Control
var foreground := false

func _ready() -> void:
	var ink:=ShaderMaterial.new();ink.shader=INK
	ink.set_shader_parameter("normal_texture",OLD_NORMAL if foreground else NORMAL)
	ink.set_shader_parameter("cell_size",Vector2.ONE * (64 if foreground else 128))
	ink.set_shader_parameter("wind_strength",1.3)
	material=ink;view.light_rig.register(ink)

func _draw_prop(kind: String, at: Vector2, extent: float, tint: Color, shadow := true) -> void:
	var names: Array = OLD_NAMES if foreground else NAMES
	var atlas: Texture2D = OLD_ATLAS if foreground else ATLAS
	var cell := 64.0 if foreground else 128.0
	var foot := Vector2(32,58) if foreground else Vector2(64,116)
	var index := names.find(kind)
	var source := Rect2((index%3)*cell,(index/3)*cell,cell,cell)
	var scale := extent/cell
	if shadow:
		var x_axis := Vector2(scale,0)
		var y_axis: Vector2 = -view.light_rig.SHADOW_VECTOR*scale
		draw_set_transform_matrix(Transform2D(x_axis,y_axis,at-x_axis*foot.x-y_axis*foot.y))
		draw_texture_rect_region(atlas,Rect2(Vector2.ZERO,Vector2.ONE*cell),source,Color(.17,.23,.20,.12*tint.a))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_texture_rect_region(atlas,Rect2(at-foot*scale,Vector2.ONE*extent),source,tint)

func _draw_ground() -> void:
	for marker in view.markers:
		var index := int(marker.get_meta("route_index",0))
		var at: Vector2 = marker.position+marker.foot()
		var scale: float = marker.artwork_scale(marker.size.x)*2.0
		var forest: float=view.biomes.weights(marker.world_x).x
		if forest>.2 and index%2==0:_draw_prop("reed_clump",at+Vector2(55,5)*scale,26*scale,Color(1,1,1,forest*.75))
		if index%3!=1:_draw_prop("moss_boulders",at+Vector2(-58,3)*scale,25*scale,Color.WHITE)
		if marker.landmark_kind()=="supply":
			_draw_prop("supply_stack",at+Vector2(56,3)*scale,23*scale,Color(.88,.91,.90))

func _draw_air() -> void:
	var time: float = view._clock
	for marker in view.markers:
		if marker.landmark_kind() != "camp" or not bool(marker.entry.get("available", false)):continue
		var scale: float = marker.artwork_scale(marker.size.x)*2.0
		var at: Vector2 = marker.position + marker.foot() + Vector2(63, -2) * scale
		var flame := at - Vector2(0, 9) * scale
		_draw_prop("campfire", at, 21 * scale, Color(.98, .94, .85, .94))
		draw_rect(Rect2(flame.round(), Vector2(1, 2) * scale), Color(1.0, .87, .58, .75 + sin(time * 7.3) * .15))
		for puff in range(4):
			var age := fmod(time * .23 + puff * .25, 1.0)
			var drift := Vector2(sin(age * 3.2 + puff) * 3 + age * 6, -age * 27) * scale
			draw_circle(flame + drift, (1.4 + age * 2.8) * scale, Color(.42, .43, .37, (1.0 - age) * .13))
	var count := 5 if view.size.y < 210 else 11
	for mote in count:
		var phase := float(mote)
		var x := fposmod(phase * 113.7 + time * (3.0 + fmod(phase, 3.0)) - view.scroll_offset * .07, view.size.x + 20) - 10
		var y := view.size.y * (.24 + fmod(phase * .193, .65)) + sin(time * .39 + phase) * 7
		var alpha := .09 + .05 * sin(time * .7 + phase)
		draw_rect(Rect2(Vector2(x, y).round(), Vector2(2, 1)), Color(.46, .44, .32, alpha))

func _draw() -> void:
	if not is_instance_valid(view) or view.locations.is_empty() or view.background != null:return
	if foreground:_draw_air()
	else:_draw_ground()
