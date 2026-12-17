extends RefCounted
## Bounded world-space lighting for the visible map segment, never global UI state.
const CLOUDS=preload("res://assets/expedition/map/frames/layers/cloud_shadow.png")
const SUN=Vector3(-.55,-.36,1.0)
const SHADOW_VECTOR=Vector2(.55,.36)
var sun_energy:=.32
var local_energy:=1.0
var wind_velocity:=Vector2(8,2)
var materials: Dictionary={}
var clock:=0.0
var camera:=0.0
var map_origin:=Vector2.ZERO
var biome_repeat := Vector2(1.0e8, 0.0)
var biome_edges:=Vector2(968,1948)
var biome_boundaries:=PackedFloat32Array([968,1948,1.0e8,1.0e8,1.0e8,1.0e8,1.0e8,1.0e8,1.0e8])
var biome_origins:=PackedFloat32Array([0,980,1960,2940,3920,4900,5880,6860,7840,8820])
var biome_tones:=PackedColorArray()
var biome_zenith:=PackedVector3Array()
var biome_horizon:=PackedVector3Array()
var biome_ambient:=PackedVector3Array()
var biome_sun:=PackedVector3Array()
var biome_night:=PackedFloat32Array()
var biome_sun_energy:=PackedFloat32Array()
var positions:=PackedVector2Array()
var colors:=PackedColorArray()
var radii:=PackedFloat32Array()
var _biomes_ref: RefCounted

func configure_biomes(biomes: RefCounted) -> void:
	_biomes_ref = biomes
	biome_repeat = biomes.repeat_at
	biome_edges=biomes.edges;biome_boundaries=biomes.boundaries;biome_origins=biomes.origins
	biome_tones.clear();biome_zenith.clear();biome_horizon.clear()
	biome_ambient.clear();biome_sun.clear();biome_night.clear();biome_sun_energy.clear()
	for item in biomes.catalogue():
		biome_tones.append(Color(item.tint[0],item.tint[1],item.tint[2],item.sat))
		var top:=Color(str(item.sky[0]));var bottom:=Color(str(item.sky[1]))
		biome_zenith.append(Vector3(top.r,top.g,top.b))
		biome_horizon.append(Vector3(bottom.r,bottom.g,bottom.b))
		var amb: Array = item.get("ambient", [0.78, 0.82, 0.82])
		var sun_arr: Array = item.get("sun", [1.0, 0.94, 0.80])
		biome_ambient.append(Vector3(float(amb[0]), float(amb[1]), float(amb[2])))
		biome_sun.append(Vector3(float(sun_arr[0]), float(sun_arr[1]), float(sun_arr[2])))
		biome_night.append(float(item.get("night", 0.0)))
		biome_sun_energy.append(float(item.get("sun_energy", 0.34)))

func register(material: ShaderMaterial) -> void:
	var identity:=material.get_instance_id()
	if materials.has(identity):return
	materials[identity]=weakref(material)
	material.set_shader_parameter("cloud_texture",CLOUDS)
	material.set_shader_parameter("sun_direction",SUN)
	material.set_shader_parameter("sun_color",Vector3(1,.94,.82))
	material.set_shader_parameter("ambient_color",Vector3(.76,.81,.84))
	_apply(material)

func _apply(material: ShaderMaterial) -> void:
	material.set_shader_parameter("clock_seconds",clock)
	material.set_shader_parameter("camera_x",camera)
	material.set_shader_parameter("map_origin",map_origin)
	material.set_shader_parameter("biome_edges",biome_edges)
	material.set_shader_parameter("biome_repeat", biome_repeat)
	material.set_shader_parameter("biome_boundaries",biome_boundaries)
	material.set_shader_parameter("biome_origins",biome_origins)
	material.set_shader_parameter("biome_count",10)
	if not biome_tones.is_empty():
		material.set_shader_parameter("biome_tones",biome_tones)
		material.set_shader_parameter("biome_zenith",biome_zenith)
		material.set_shader_parameter("biome_horizon",biome_horizon)
	if not biome_ambient.is_empty():
		material.set_shader_parameter("biome_ambient",biome_ambient)
		material.set_shader_parameter("biome_sun",biome_sun)
		material.set_shader_parameter("biome_night",biome_night)
		material.set_shader_parameter("biome_sun_energy",biome_sun_energy)
		material.set_shader_parameter("has_biome_lighting",1.0)
	material.set_shader_parameter("sun_energy",sun_energy)
	material.set_shader_parameter("local_energy",local_energy)
	material.set_shader_parameter("wind_velocity",wind_velocity)
	material.set_shader_parameter("light_count",positions.size())
	if not positions.is_empty():
		material.set_shader_parameter("light_positions",positions)
		material.set_shader_parameter("light_colors",colors)
		material.set_shader_parameter("light_radii",radii)

func _night_at(world_x: float) -> float:
	if _biomes_ref == null:
		return 0.0
	var idx: int = _biomes_ref.dominant(world_x)
	if idx >= 0 and idx < biome_night.size():
		return biome_night[idx]
	return 0.0

func update(time: float,offset: float,markers: Array,origin:=Vector2.ZERO) -> void:
	clock=time;camera=offset;map_origin=origin
	positions.clear();colors.clear();radii.clear()
	for marker in markers:
		if not marker.selected:continue
		var night := _night_at(marker.world_x)
		positions.append(Vector2(marker.world_x-6,marker.world_y-22))
		colors.append(Color(1.0, 0.80, 0.46, 0.20 + night * 0.22))
		radii.append(120.0 + night * 35.0)
		break
	for marker in markers:
		if positions.size()>=8:break
		if marker.disabled:continue
		var kind: String = marker.landmark_kind()
		var night := _night_at(marker.world_x)
		if kind not in ["camp","outpost","duel"] and night < 0.45:continue
		var scale: float=marker.artwork_scale(marker.size.x)*2.0
		var camp: bool=(kind=="camp")
		var duel: bool=(kind=="duel")
		var offset_v := Vector2(44 if camp else (0 if duel else -28), -26 if duel else -18) * scale
		positions.append(Vector2(marker.world_x,marker.world_y) + offset_v)
		var flicker:=.92+.06*sin(clock*5.1+marker.world_x)+.02*sin(clock*10.7)
		var strength := (0.28 + night * 0.44) * (1.15 if duel else 1.0)
		var col := Color(1.0, 0.68, 0.28, flicker * strength)
		if _biomes_ref != null:
			var r_idx: int = _biomes_ref.dominant(marker.world_x)
			if r_idx == 4:
				col = Color(0.46, 0.94, 0.80, flicker * strength * 0.95)
			elif r_idx == 5:
				col = Color(0.56, 0.84, 1.00, flicker * strength * 0.95)
		colors.append(col)
		radii.append((54.0 if duel else 44.0) * scale * (1.0 + night * 0.65))
	for id in materials.keys():
		var material: ShaderMaterial=materials[id].get_ref()
		if material==null:materials.erase(id)
		else:_apply(material)
