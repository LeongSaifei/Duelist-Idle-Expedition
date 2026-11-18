extends RefCounted
## Bounded world-space lighting for the visible map segment, never global UI state.
const CLOUDS=preload("res://assets/backgrounds/frames/expedition/layers/cloud_shadow.png")
const SUN=Vector3(-.55,-.36,1.0)
const SHADOW_VECTOR=Vector2(.55,.36)
var sun_energy:=.25
var local_energy:=1.0
var wind_velocity:=Vector2(8,2)
var materials: Dictionary={}
var clock:=0.0
var camera:=0.0
var map_origin:=Vector2.ZERO
var biome_edges:=Vector2(968,1948)
var biome_boundaries:=PackedFloat32Array([968,1948,1.0e8,1.0e8,1.0e8,1.0e8,1.0e8,1.0e8,1.0e8])
var biome_origins:=PackedFloat32Array([0,980,1960,2940,3920,4900,5880,6860,7840,8820])
var biome_tones:=PackedColorArray()
var biome_zenith:=PackedVector3Array()
var biome_horizon:=PackedVector3Array()
var positions:=PackedVector2Array()
var colors:=PackedColorArray()
var radii:=PackedFloat32Array()

func configure_biomes(biomes: RefCounted) -> void:
	biome_edges=biomes.edges;biome_boundaries=biomes.boundaries;biome_origins=biomes.origins
	biome_tones.clear();biome_zenith.clear();biome_horizon.clear()
	for item in biomes.catalogue():
		biome_tones.append(Color(item.tint[0],item.tint[1],item.tint[2],item.sat))
		var top:=Color(str(item.sky[0]));var bottom:=Color(str(item.sky[1]))
		biome_zenith.append(Vector3(top.r,top.g,top.b))
		biome_horizon.append(Vector3(bottom.r,bottom.g,bottom.b))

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
	material.set_shader_parameter("biome_boundaries",biome_boundaries)
	material.set_shader_parameter("biome_origins",biome_origins)
	material.set_shader_parameter("biome_count",10)
	if not biome_tones.is_empty():
		material.set_shader_parameter("biome_tones",biome_tones)
		material.set_shader_parameter("biome_zenith",biome_zenith)
		material.set_shader_parameter("biome_horizon",biome_horizon)
	material.set_shader_parameter("sun_energy",sun_energy)
	material.set_shader_parameter("local_energy",local_energy)
	material.set_shader_parameter("wind_velocity",wind_velocity)
	material.set_shader_parameter("light_count",positions.size())
	if not positions.is_empty():
		material.set_shader_parameter("light_positions",positions)
		material.set_shader_parameter("light_colors",colors)
		material.set_shader_parameter("light_radii",radii)

func update(time: float,offset: float,markers: Array,origin:=Vector2.ZERO) -> void:
	clock=time;camera=offset;map_origin=origin
	positions.clear();colors.clear();radii.clear()
	for marker in markers:
		if not marker.selected:continue
		positions.append(Vector2(marker.world_x-14,marker.world_y-14))
		colors.append(Color(1,.79,.42,.32));radii.append(118.0)
		break
	for marker in markers:
		if positions.size()>=8:break
		if marker.disabled or marker.landmark_kind() not in ["camp","outpost"]:continue
		var scale: float=marker.artwork_scale(marker.size.x)*2.0
		var camp: bool=marker.landmark_kind()=="camp"
		positions.append(Vector2(marker.world_x,marker.world_y)+Vector2(63 if camp else -58,-9)*scale)
		var flicker:=.90+.07*sin(clock*5.7+marker.world_x)+.03*sin(clock*11.3)
		colors.append(Color(1,.61,.24,flicker*.24));radii.append(36*scale)
	for id in materials.keys():
		var material: ShaderMaterial=materials[id].get_ref()
		if material==null:materials.erase(id)
		else:_apply(material)
