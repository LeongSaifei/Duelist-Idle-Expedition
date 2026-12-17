extends RefCounted
## Art catalogue is independent of encounters. Boundaries come from visible data.
const TRANSITION:=180.0
const CATALOG="res://assets/expedition/map/regions.json"
static var _catalogue: Array=[]
## The second act starts another pass through the same ten atlas rows.
var repeat_at := Vector2(1.0e8, 0.0)
var edges:=Vector2(968,1948)
var boundaries:=PackedFloat32Array()
var origins:=PackedFloat32Array()

static func catalogue() -> Array:
	if _catalogue.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if parsed is Dictionary:_catalogue=parsed.get("regions",[])
	return _catalogue

func _init() -> void:
	boundaries.resize(maxi(0,catalogue().size()-1));boundaries.fill(1.0e8)
	origins.resize(catalogue().size());origins.fill(0.0)

func configure(entries: Array,margin: float,step: float) -> void:
	boundaries.fill(1.0e8)
	repeat_at = Vector2(1.0e8, 0.0)
	for index in entries.size():
		if int(entries[index].get("region_index", 0)) == catalogue().size():
			repeat_at = Vector2(margin + (index - 0.5) * step, index * step)
			break
	for boundary in boundaries.size():
		if not entries.is_empty() and int(entries[0].get("region_index",0))>boundary:
			boundaries[boundary]=-1.0e8
			continue
		for index in entries.size():
			if int(entries[index].get("region_index",0))>boundary:
				boundaries[boundary]=margin+(index-.5)*step
				break
	edges=Vector2(boundaries[0],boundaries[1])
	for region_index in range(1,origins.size()):
		var edge:=boundaries[region_index-1]
		origins[region_index]=maxf(0,edge+step*.5-margin) if absf(edge)<9.0e7 else 0.0

func pair(world_x: float) -> Vector3:
	if world_x >= repeat_at.x - TRANSITION:
		if world_x < repeat_at.x + TRANSITION:
			return Vector3(catalogue().size() - 1, 0, smoothstep(repeat_at.x - TRANSITION, repeat_at.x + TRANSITION, world_x))
		world_x -= repeat_at.y
	for index in boundaries.size():
		var edge:=boundaries[index]
		if world_x<edge-TRANSITION:return Vector3(index,index,0)
		if world_x<edge+TRANSITION:return Vector3(index,index+1,smoothstep(edge-TRANSITION,edge+TRANSITION,world_x))
	var last:=catalogue().size()-1
	return Vector3(last,last,0)

func weight(region: int,world_x: float) -> float:
	var blend:=pair(world_x)
	return (1.0-blend.z if int(blend.x)==region else 0.0)+(blend.z if int(blend.y)==region else 0.0)

func weights(world_x: float) -> Vector3:
	return Vector3(weight(0,world_x),weight(1,world_x),weight(2,world_x))

func color_at(world_x: float,field: String,slot: int) -> Color:
	var blend:=pair(world_x)
	var left:=Color(str(catalogue()[int(blend.x)][field][slot]))
	var right:=Color(str(catalogue()[int(blend.y)][field][slot]))
	return left.lerp(right,blend.z)

func tint(world_x: float,forest: Color,highland: Color,ruins: Color) -> Color:
	var w:=weights(world_x)
	return forest*w.x+highland*w.y+ruins*w.z

func dominant(world_x: float) -> int:
	var blend:=pair(world_x)
	return int(blend.x if blend.z<=.5 else blend.y)

func region(index: int) -> Dictionary:
	return catalogue()[clampi(index,0,catalogue().size()-1)]


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_catalogue.clear()
