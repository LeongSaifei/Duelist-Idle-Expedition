extends Node2D
## A traversable panorama: muted woodland, shale ridges and misted ruins.
const INK=preload("res://assets/ui/shaders/expedition_world_layer.gdshader")
const CAMP_INK=preload("res://assets/ui/shaders/expedition_camp_scenery.gdshader")
const GROUND=preload("res://assets/ui/shaders/expedition_camp_ground.gdshader")
const PANORAMA=preload("res://assets/ui/shaders/expedition_panorama.gdshader")
const ROOT="res://assets/backgrounds/frames/expedition/layers/"
const CAMP="res://assets/animations/backgrounds/textures/"
const BIOME_ROOT="res://assets/backgrounds/frames/expedition/biomes/"
const Terrain=preload("res://scripts/views/expedition_terrain.gd")
const Horizon=preload("res://scripts/views/expedition_horizon.gd")
const TREES=["mid/maple_tree","mid/boulder","mid/stone_pagoda"]
var view: Control
var layers: Dictionary={}
var materials: Dictionary={}
var animations: Dictionary={}
var far_nodes: Array[TextureRect]=[]
var tree_nodes: Array[TextureRect]=[]
var near_nodes: Array[TextureRect]=[]

func _container(id: String) -> Control:
	var node:=Control.new();node.name=id.to_pascal_case();node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(node);layers[id]=node;return node

func _texture(parent: Control) -> TextureRect:
	var node:=TextureRect.new();node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	parent.add_child(node);return node

func _camp_material(haze: float) -> ShaderMaterial:
	var ink:=ShaderMaterial.new();ink.shader=CAMP_INK;ink.set_shader_parameter("atmosphere",haze)
	view.light_rig.register(ink);return ink

func _load_animation(id: String) -> Dictionary:
	if animations.has(id):return animations[id]
	var source: AnimatedTexture=load(CAMP+id+".tres")
	var frames: Array[Texture2D]=[];var durations: Array[float]=[]
	var length:=0.0
	for index in source.frames:
		frames.append(source.get_frame_texture(index))
		var duration:=maxf(.001,source.get_frame_duration(index)/maxf(.001,absf(source.speed_scale)))
		durations.append(duration);length+=duration
	var result: Dictionary={"frames":frames,"durations":durations,"length":length}
	animations[id]=result;return result

func _set_animation(node: TextureRect,id: String,phase: float) -> void:
	var changed:=str(node.get_meta("source_animation",""))!=id
	node.set_meta("source_animation",id);node.set_meta("phase",phase)
	if changed or node.texture==null:node.texture=_load_animation(id).frames[0]

func _fit(node: TextureRect,foot: Vector2,width: float,height: float) -> void:
	var animated:=node.has_meta("source_animation")
	var native: Vector2=_load_animation(str(node.get_meta("source_animation"))).frames[0].get_size() if animated else node.texture.get_size()
	var scale:=minf(width/native.x,height/native.y)
	node.size=(native*scale).round()
	var anchor:=Vector2(native.x*.5,native.y) if animated else Vector2(96,176)
	node.position=(foot-anchor*scale).round()

func _set_scenery(node: TextureRect,region: int,phase: float) -> void:
	var data: Dictionary=view.biomes.region(region)
	if not str(data.scenery).is_empty():
		_set_animation(node,str(data.scenery),phase)
	else:
		var was_animated:=node.has_meta("source_animation")
		if was_animated:node.remove_meta("source_animation")
		var path: String=BIOME_ROOT+str(data.id)+"_fringe.png"
		if was_animated or str(node.get_meta("static_source",""))!=path:
			node.texture=load(path);node.set_meta("static_source",path)

func _ready() -> void:
	var far:=_container("distant_ridges")
	var ridges:=Horizon.new();ridges.view=view;ridges.mouse_filter=Control.MOUSE_FILTER_IGNORE;far.add_child(ridges)
	var panorama:=_texture(far);panorama.texture=load(BIOME_ROOT+"vista_atlas.png")
	var panorama_ink:=ShaderMaterial.new();panorama_ink.shader=PANORAMA
	panorama_ink.set_shader_parameter("normal_texture",load(BIOME_ROOT+"vista_atlas_normal.png"))
	panorama.material=panorama_ink;view.light_rig.register(panorama_ink);far_nodes.append(panorama)
	for index in range(10):materials["vista_%d"%index]=panorama_ink
	materials.distant_ridges=panorama_ink
	var clouds:=_texture(_container("cloud_banks"))
	clouds.texture=load(ROOT+"cloud_banks.png")
	var cloud_ink:=ShaderMaterial.new();cloud_ink.shader=INK
	cloud_ink.set_shader_parameter("normal_texture",load(ROOT+"cloud_banks_normal.png"));cloud_ink.set_shader_parameter("layer_role",3.0)
	clouds.material=cloud_ink;materials.cloud_banks=cloud_ink;view.light_rig.register(cloud_ink)
	var terrain:=_container("valley_terrain")
	var ground:=Terrain.new();ground.view=view;ground.name="TrailTerrain";ground.mouse_filter=Control.MOUSE_FILTER_IGNORE;terrain.add_child(ground)
	var ground_ink:=ShaderMaterial.new();ground_ink.shader=GROUND;ground.material=ground_ink
	ground_ink.set_shader_parameter("strata_atlas",load(BIOME_ROOT+"strata_atlas.png"))
	ground_ink.set_shader_parameter("strata_normals",load(BIOME_ROOT+"strata_atlas_normal.png"))
	materials.valley_terrain=ground_ink;view.light_rig.register(ground_ink)
	materials.woodland=_camp_material(.08);materials.woodland.set_shader_parameter("foliage",1.0)
	for index in range(12):
		var node:=_texture(terrain);node.material=materials.woodland;tree_nodes.append(node)
	var creek:=_texture(_container("creek"));creek.texture=load(ROOT+"creek.png")
	var water:=ShaderMaterial.new();water.shader=INK;water.set_shader_parameter("layer_role",4.0)
	water.set_shader_parameter("normal_texture",load(ROOT+"creek_normal.png"));water.set_shader_parameter("water_mask",load(ROOT+"creek_water_mask.png"))
	creek.material=water;materials.creek=water;view.light_rig.register(water)
	move_child(layers.creek,2)
	var near:=_container("near_canopy");near.z_index=4
	for index in range(2):
		var node:=_texture(near);node.material=materials.woodland
		_set_animation(node,TREES[index],index*.63);near_nodes.append(node)
	arrange();update_animation(0.0)

func update_animation(clock: float) -> void:
	for node in far_nodes+tree_nodes+near_nodes:
		if not node.visible or not node.has_meta("source_animation"):continue
		var entry: Dictionary=_load_animation(str(node.get_meta("source_animation")))
		var time:=fposmod(clock+float(node.get_meta("phase",0.0)),float(entry.length))
		var frame:=0
		while frame<entry.durations.size()-1 and time>=float(entry.durations[frame]):
			time-=float(entry.durations[frame]);frame+=1
		if node.texture!=entry.frames[frame]:node.texture=entry.frames[frame]

func arrange() -> void:
	if not is_node_ready():return
	visible=view.background==null and not view.locations.is_empty()
	var size: Vector2=view.size
	var compact:=size.y<210.0
	layers.distant_ridges.get_child(0).queue_redraw()
	for index in far_nodes.size():
		far_nodes[index].position=Vector2(0,-size.y*.24)
		far_nodes[index].size=Vector2(size.x,roundf(size.y*1.12))
	var clouds: TextureRect=layers.cloud_banks.get_child(0)
	clouds.position=Vector2(0,-35);clouds.size=Vector2(size.x,70);clouds.modulate=Color(.78,.84,.85,.30)
	materials.cloud_banks.set_shader_parameter("repeat_x",size.x/1200.0)
	var ground: Control=layers.valley_terrain.get_node("TrailTerrain")
	ground.size=size;ground.queue_redraw()
	for index in tree_nodes.size():tree_nodes[index].hide()
	if not compact:
		var slot:=0
		for marker in view.markers:
			if slot>=tree_nodes.size():break
			var index:=int(marker.get_meta("route_index",0))
			if index%2==0:continue
			var region: int=view.biomes.dominant(marker.world_x)
			var node:=tree_nodes[slot];_set_scenery(node,region,index*.41);node.show()
			var foot: Vector2=marker.position+marker.foot()+Vector2(67,-1)
			foot.y=ground.surface_y(foot.x+view.scroll_offset)
			_fit(node,foot,72 if region==0 else 47,76 if region==0 else 48);slot+=1
	var creek: TextureRect=layers.creek.get_child(0)
	var river_scale:=minf(440.0/creek.texture.get_width(),size.y*.35/creek.texture.get_height())
	creek.size=(creek.texture.get_size()*river_scale).round()
	creek.position=Vector2(110-view.scroll_offset,size.y*.38).round()
	creek.modulate=Color(.83,.89,.90,.72);creek.visible=not compact and creek.position.x+creek.size.x>0 and creek.position.x<size.x
	var first_near:=floori(view.scroll_offset*1.12/540.0)
	for index in near_nodes.size():
		var anchor: float=(first_near+index)*540.0
		var x: float=anchor-view.scroll_offset*1.12
		var region: int=view.biomes.dominant(anchor/1.12)
		_set_scenery(near_nodes[index],region,(first_near+index)*.63)
		near_nodes[index].modulate=Color(.62,.69,.68,.88)
		_fit(near_nodes[index],Vector2(x,size.y+25),128.0,clampf(size.y*.33,42,110))
	update_animation(view._clock)
