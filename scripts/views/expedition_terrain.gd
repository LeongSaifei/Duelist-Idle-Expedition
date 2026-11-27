extends Control
## A bounded mesh of continuous walkable ground, anchored to the route itself.
## No image tiles or per-stage islands: the strata continue through chapter edges.
var view: Control
var ground_mesh: ArrayMesh

func surface_y(world_x: float) -> float:
	if view.locations.is_empty():return view.size.y*.58
	if not view.scrolling_route:return view.size.y*.60
	var route_x:=clampf((world_x-view.MARGIN)/view.STEP,0,view.locations.size()-1)
	var first:=floori(route_x)
	var next:=mini(first+1,view.locations.size()-1)
	var t:=smoothstep(0,1,route_x-first)
	return lerpf(view.route_point(first).y,view.route_point(next).y,t)

func _color(x: float,slot: int) -> Color:
	return view.biomes.color_at(x,"palette",slot)

func _band(profile: PackedVector2Array,top: float,bottom: float) -> void:
	var points:=PackedVector3Array();var colors:=PackedColorArray();var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for point in profile:
		points.append(Vector3(point.x,point.y+top,0))
		colors.append(_color(point.x+view.scroll_offset,1))
		uvs.append(Vector2(point.x+view.scroll_offset,top))
		var lower_y: float=maxf(point.y+top+1,view.size.y+8) if bottom>500 else point.y+bottom
		points.append(Vector3(point.x,lower_y,0))
		colors.append(_color(point.x+view.scroll_offset,2))
		uvs.append(Vector2(point.x+view.scroll_offset,lower_y-point.y))
	# Explicit strip triangles prevent concave polygon ears from stretching a
	# single surface row down the cliff. UV depth stays local to each ground column.
	for index in range(profile.size()-1):
		var first:=index*2
		indices.append_array(PackedInt32Array([first,first+2,first+1,first+2,first+3,first+1]))
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
	ground_mesh=ArrayMesh.new();ground_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	draw_mesh(ground_mesh,null)

func _draw() -> void:
	if view.locations.is_empty():return
	var profile:=PackedVector2Array()
	var start:=floori((view.scroll_offset-8)/4.0)*4
	var finish:=ceili((view.scroll_offset+view.size.x+12)/4.0)*4
	for world_x in range(start,finish+1,4):
		profile.append(Vector2(world_x-view.scroll_offset,roundf(surface_y(world_x))))
	_band(profile,0,1000)
	var first:=floori((view.scroll_offset-20)/32.0)
	var last:=ceili((view.scroll_offset+view.size.x+20)/32.0)
	for index in range(first,last+1):
		var world_x:=index*32.0
		var x: float=world_x-view.scroll_offset
		var y:=roundf(surface_y(world_x))
		if index%3==0:
			draw_line(Vector2(x,y+2),Vector2(x+7,y+2),_color(world_x,1).lightened(.16)*Color(1,1,1,.46),1.0)
