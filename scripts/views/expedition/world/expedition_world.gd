extends Node2D
## Unified ukiyo-e pixel-scroll world: distant atmospheric horizon + native 768x384 vista & strata atlases.
## Legacy high-res painterly creek/clouds/trees/fringe overlays have been retired so all 10 chapters
## share one consistent nearest-neighbor pixel art language.
const GROUND=preload("res://assets/expedition/shaders/expedition_camp_ground.gdshader")
const PANORAMA=preload("res://assets/expedition/shaders/expedition_panorama.gdshader")
const BIOME_ROOT="res://assets/expedition/map/frames/biomes/"
const Terrain=preload("res://scripts/views/expedition/world/expedition_terrain.gd")
const Horizon=preload("res://scripts/views/expedition/world/expedition_horizon.gd")
var view: Control
var layers: Dictionary={}
var materials: Dictionary={}
var far_nodes: Array[TextureRect]=[]

func _container(id: String) -> Control:
	var node:=Control.new();node.name=id.to_pascal_case();node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(node);layers[id]=node;return node

func _texture(parent: Control) -> TextureRect:
	var node:=TextureRect.new();node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	parent.add_child(node);return node

func _ready() -> void:
	var far:=_container("distant_ridges")
	var ridges:=Horizon.new();ridges.view=view;ridges.mouse_filter=Control.MOUSE_FILTER_IGNORE;far.add_child(ridges)
	var panorama:=_texture(far);panorama.texture=load(BIOME_ROOT+"vista_atlas.png")
	var panorama_ink:=ShaderMaterial.new();panorama_ink.shader=PANORAMA
	panorama_ink.set_shader_parameter("normal_texture",load(BIOME_ROOT+"vista_atlas_normal.png"))
	panorama.material=panorama_ink;view.light_rig.register(panorama_ink);far_nodes.append(panorama)
	for index in range(10):materials["vista_%d"%index]=panorama_ink
	materials.distant_ridges=panorama_ink
	var terrain:=_container("valley_terrain")
	var ground:=Terrain.new();ground.view=view;ground.name="TrailTerrain";ground.mouse_filter=Control.MOUSE_FILTER_IGNORE;terrain.add_child(ground)
	var ground_ink:=ShaderMaterial.new();ground_ink.shader=GROUND;ground.material=ground_ink
	ground_ink.set_shader_parameter("strata_atlas",load(BIOME_ROOT+"strata_atlas.png"))
	ground_ink.set_shader_parameter("strata_normals",load(BIOME_ROOT+"strata_atlas_normal.png"))
	materials.valley_terrain=ground_ink;view.light_rig.register(ground_ink)
	arrange()

func update_animation(_clock: float) -> void:
	pass

func arrange() -> void:
	if not is_node_ready():return
	visible=view.background==null and not view.locations.is_empty()
	var size: Vector2=view.size
	layers.distant_ridges.get_child(0).queue_redraw()
	for index in far_nodes.size():
		far_nodes[index].position=Vector2(0,-size.y*.24)
		far_nodes[index].size=Vector2(size.x,roundf(size.y*1.12))
	var ground: Control=layers.valley_terrain.get_node("TrailTerrain")
	ground.size=size;ground.queue_redraw()
