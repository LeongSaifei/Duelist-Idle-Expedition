extends Node2D
## Independent shader layers behind the host's units, hit markers and UI drawing.
signal actor_light_changed(ambient: Vector3, frost: float, key: Vector3, elevation: float)
const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const ArtFlow=preload("res://scripts/battle_art/board_art_rivers.gd")
const Life=preload("res://scripts/battle_art/board_art_life.gd")
var life: Node2D
const TEXELS:=12
const FIELD_FLOORS:=["spring_shrine","summer_grove","river_sanctuary","moonlit_shrine","frost_forest","basalt_rift","snow_pass","fungal_karst","crystal_depths","mist_valley","winter_shrine","autumn_court","overgrown","ashen_fortress","shrine","crescent_dunes","tide_pools","cinder_caldera","wind_steppe","salt_pan","shingle_inlet","obsidian_flow","hay_meadow","lotus_backwater","fossil_quarry","paper_yard","tea_terraces","glacial_cirque","kiln_yard"]
# Indices are shared with the material motifs in river_water.gdshaderinc.
const WATER_MOTIFS := ["masonry","leaf_drifts","petals","bamboo","ice_shelf","mirror","riffle","reed_shadow","drip","prism","frazil","shoal","sand_ribs","breaker","thermal","wind","brine","glass","pads","fiber","terrace","floes","kiln"]
const SHADERS := {
	"mass":preload("res://assets/battle/shaders/island_mass.gdshader"),
	"backdrop":preload("res://assets/battle/shaders/atmosphere.gdshader"),
	"ground":preload("res://assets/battle/shaders/ground.gdshader"),
	"water":preload("res://assets/battle/shaders/water.gdshader"),
	"solid":preload("res://assets/battle/shaders/surface.gdshader"),
	"foliage":preload("res://assets/battle/shaders/foliage.gdshader"),
	"air":preload("res://assets/battle/shaders/air.gdshader"),
	"glow":preload("res://assets/battle/shaders/glow.gdshader")
}

class EffectLayer:
	extends Node2D
	var controller: Node2D
	var pass_name: String
	func _draw() -> void:
		if controller.map_data.is_empty() or not controller.board_rect.has_area():return
		if pass_name=="backdrop":
			draw_rect(Rect2(Vector2.ZERO,controller.host.size),Color.WHITE)
		elif pass_name in ["air","glow"]:
			var cell: float=controller.board_rect.size.x/int(controller.map_data.width)
			var area: Rect2=controller.board_rect.grow(cell*1.8)
			var art: Dictionary=controller.renderer.cached_settings(controller.map_data)
			if pass_name=="air" and art.perimeter and art.edge_style=="floating":area.size.y+=cell*3.6
			draw_rect(area,Color.WHITE)
		else:
			controller.renderer.draw_pass(self,controller.map_data,controller._geometry_rect,pass_name,controller.clock if pass_name=="solid" else 0.0,pass_name=="foliage",pass_name in ["ground","mass"])

var host: Control
var renderer: RefCounted
var map_data: Dictionary={}
var board_rect:=Rect2()
var layers: Dictionary={}
var materials: Dictionary={}
var clock:=0.0
var motion_override := true:
	set(value):
		motion_override = value
		_sync_playback()
var enabled:=false
var manual_time:=false
var rebuild_count:=0
var _redraw_clock := MotionGuard.RedrawClock.new()
var mask_texture: ImageTexture
var _revision:=-1
var _scene_lights: Dictionary={}
var _moving_landmark:=false
var _landmark_frame:=-1
const TERRAIN_PASSES := ["mass", "ground", "water", "solid", "foliage"]
var _geometry_rect: Rect2
var _view_signature:=""
var _settings_signature: Array = []
var _shadow_signature:=""
var _shadow_image: Image
var _fx_settings: Dictionary={}
var _combat_light_count := 0
var _combat_positions := PackedVector4Array()
var _combat_colors := PackedVector4Array()

func setup(owner_view: Control,shared_renderer: RefCounted) -> void:
	host=owner_view;renderer=shared_renderer
	name="BoardEffects"
	show_behind_parent=true
	for pass_name in ["backdrop","mass","ground","water","solid","foliage","air","glow"]:
		var layer:=EffectLayer.new();layer.controller=self;layer.pass_name=pass_name
		layer.name={"backdrop":"Backdrop","mass":"MonolithicStone","ground":"GroundRelief","water":"FlowingWater","solid":"LitStructures","foliage":"WindFoliage","air":"MistAndMotes","glow":"LanternGlows"}[pass_name]
		layer.z_index=0
		layer.light_mask=2 if pass_name=="ground" else 0
		if SHADERS.has(pass_name):
			var mat:=ShaderMaterial.new();mat.shader=SHADERS[pass_name]
			layer.material=mat;materials[pass_name]=mat
		add_child(layer);layers[pass_name]=layer

	life=Life.new();add_child(life)
	MotionGuard.bind(self, _sync_playback)

func set_combat_depth(active: bool, area: Rect2) -> void:
	materials.ground.set_shader_parameter("combat_depth", active)
	var center := area.get_center()
	materials.ground.set_shader_parameter("combat_area", Vector4(center.x, center.y, area.size.x * .5, area.size.y * .5))

func set_combat_lights(count: int, positions: PackedVector4Array, colors: PackedVector4Array) -> void:
	if count == _combat_light_count and (count == 0 or (positions == _combat_positions and colors == _combat_colors)):
		return
	var count_changed := count != _combat_light_count
	_combat_light_count = count
	_combat_positions = positions.duplicate()
	_combat_colors = colors.duplicate()
	for pass_name in ["ground", "water", "solid", "foliage"]:
		var material: ShaderMaterial = materials[pass_name]
		if count_changed:
			material.set_shader_parameter("combat_light_count", count)
		if count > 0:
			material.set_shader_parameter("combat_light_positions", positions)
			material.set_shader_parameter("combat_light_colors", colors)


func sync(value: Dictionary,rect: Rect2,mode: String) -> bool:
	map_data=value;board_rect=rect
	if map_data.is_empty() or not rect.has_area():
		enabled = false
		hide()
		_sync_playback()
		return false
	var settings: Dictionary = renderer.cached_settings(map_data)
	enabled=bool(settings.effects.enabled) and mode!="logic"
	visible=enabled
	if not enabled:
		_sync_playback()
		if not _settings_signature.is_empty():
			_settings_signature = []
			actor_light_changed.emit(Vector3.ONE, 0.0, Vector3.ZERO, 1.0)
		return false
	var commands: Dictionary=renderer.plan(map_data)
	var rebuilt: bool = renderer.build_count != _revision
	if rebuilt:
		_revision=renderer.build_count
		_build_mask(commands)
		var marsh:=Art.is_marsh_island(settings)
		var field: String=commands.field_theme
		var generated:=not field.is_empty()
		var render: Dictionary=Art.Library.recipe(settings.theme).get("render",{})
		var water: Dictionary = render.get("water",{})
		var motif := WATER_MOTIFS.find(water.get("motif","masonry"))
		for pass_name in ["water","mass"]:
			materials[pass_name].set_shader_parameter("water_motif",motif)
			materials[pass_name].set_shader_parameter("river_speed",float(water.get("speed",.32)))
		materials.water.set_shader_parameter("river_scale",float(water.get("scale",1.0)))
		materials.water.set_shader_parameter("shore_width",float(water.get("shore",.35)))
		var flow_image := ArtFlow.texture_data(commands.river,Vector2i(map_data.width,map_data.height))
		materials.water.set_shader_parameter("river_field",ImageTexture.create_from_image(flow_image))
		materials.air.set_shader_parameter("cave_haze",generated and bool(render.get("cave_haze",false)))
		_scene_lights={"lights":commands.lights.duplicate(),"color":Color("ffa400"),"spray_banks":commands.spray_banks}
		_moving_landmark=renderer._assets.has("field/"+field+"/motion_0")
		if generated:
			materials.ground.set_shader_parameter("surface_blend_ready",false)
			materials.ground.set_shader_parameter("biome_code",FIELD_FLOORS.find(field) if commands.field_floor else -1)
			var foot:=Vector2(-100,-100)
			for item in renderer.perimeter_items(map_data) if settings.perimeter else []:
				var entry: Dictionary=renderer._assets[item.id]
				var scale: float=item.rect.size.x/float(entry.size[0])
				if str(item.id).ends_with("/landmark"):
					foot=item.rect.position+Vector2(entry.anchor[0],entry.anchor[1])*scale
				if entry.has("emitter"):
					_scene_lights.lights.append(item.rect.position+Vector2(entry.emitter[0],entry.emitter[1])*scale)
					_scene_lights.color=Color(entry.light_color)
			materials.ground.set_shader_parameter("landmark_foot",foot)
			var strata: Texture2D=renderer._texture("field/"+field+"/cliff")
			materials.water.set_shader_parameter("marsh_strata",strata)
		else:_setup_marsh_surface(marsh)
		for pass_name in ["mass","ground","water"]:
			materials[pass_name].set_shader_parameter("biome_surface",generated)
		materials.mass.set_shader_parameter("marsh_island",marsh)
		materials.mass.set_shader_parameter("quartz",field=="crystal_depths")
		materials.solid.set_shader_parameter("ferry_pigments",marsh or generated)
		if marsh:
			var strata:Texture2D=renderer._texture("ferry/strata")
			for pass_name in ["ground","water"]:
				materials[pass_name].set_shader_parameter("marsh_strata",strata)
			materials.ground.set_shader_parameter("towpath_earth",renderer._texture("ferry/earth_00"))
			var patch:Array=renderer._assets["ferry/earth_00"].region
			materials.ground.set_shader_parameter("earth_rect",Vector4(patch[0],patch[1],patch[2],patch[3]))
			materials.ground.set_shader_parameter("ferry_field",_ferry_field(commands))
			materials.ground.set_shader_parameter("porch_position",commands.ferry.porch)
		for pass_name in ["ground","water"]:
			materials[pass_name].set_shader_parameter("marsh_island",marsh and settings.floor_style=="wet_wood")
			materials[pass_name].set_shader_parameter("marsh_seed",float(posmod(int(settings.seed),251)))
		var vista_id: String=renderer.background_id(map_data)
		materials.backdrop.set_shader_parameter("scroll_backdrop",renderer._texture(vista_id))
		materials.backdrop.set_shader_parameter("painted_landscape",vista_id.begins_with("field/"))
		materials.backdrop.set_shader_parameter("sky_visibility",0.0 if settings.dressing in ["karst","crystal"] else 1.0)
		materials.air.set_shader_parameter("ukiyoe_clouds",renderer._texture("ferry/mist" if marsh or generated else "environment/ukiyoe_clouds"))
		materials.air.set_shader_parameter("island_depth",3.6 if settings.perimeter and settings.edge_style=="floating" else 0.0)
		var leaves:=PackedVector2Array()
		var wet_cells: Array=commands.visual_wet.keys()
		for i in range(3):leaves.append(Vector2(wet_cells[mini(wet_cells.size()-1,int(i*wet_cells.size()/3))])+Vector2(.5,.5) if not wet_cells.is_empty() else Vector2(-100,-100))
		materials.water.set_shader_parameter("floating_leaf_count",mini(3,wet_cells.size()))
		materials.water.set_shader_parameter("floating_leaf_positions",leaves)
		var lights:=PackedVector2Array()
		for i in range(32):lights.append(_scene_lights.lights[i] if i<_scene_lights.lights.size() else Vector2(-10000,-10000))
		for mat in materials.values():
			mat.set_shader_parameter("light_positions",lights)
			var hue: Color=_scene_lights.color
			mat.set_shader_parameter("lamp_color",Vector3(hue.r,hue.g,hue.b))
			mat.set_shader_parameter("light_count",mini(32,_scene_lights.lights.size()))
			mat.set_shader_parameter("terrain_mask",mask_texture)
		# Retain terrain in local pixels until the map changes. Camera motion only transforms it.
		_geometry_rect = Rect2(Vector2.ZERO, rect.size)
		_view_signature = ""
		for pass_name in TERRAIN_PASSES:
			materials[pass_name].set_shader_parameter("geometry_cell", rect.size.x / int(map_data.width))
			layers[pass_name].queue_redraw()
		layers.glow.visible = not _scene_lights.lights.is_empty()
	var view_signature:=str(rect)+str(host.size)+str(map_data.width)+":"+str(map_data.height)
	if view_signature!=_view_signature:
		_view_signature=view_signature
		for mat in materials.values():
			mat.set_shader_parameter("board_origin",rect.position)
			mat.set_shader_parameter("cell_size",rect.size.x/int(map_data.width))
			mat.set_shader_parameter("map_size",Vector2(map_data.width,map_data.height))
		materials.backdrop.set_shader_parameter("view_size",host.size)
		materials.air.set_shader_parameter("view_size",host.size)
		for pass_name in TERRAIN_PASSES:
			var layer: Node2D = layers[pass_name]
			layer.position = rect.position
			layer.scale = Vector2.ONE * (rect.size.x / _geometry_rect.size.x)
		layers.air.queue_redraw()
		layers.glow.queue_redraw()
		layers.backdrop.queue_redraw()
	life.sync(_scene_lights,rect,Vector2i(map_data.width,map_data.height))
	var settings_signature := [settings.theme, settings.effects, settings.ground_cover, settings.weather, settings.seed]
	var settings_changed := settings_signature != _settings_signature
	if settings_changed:
		_settings_signature=settings_signature
		_fx_settings=settings.effects.duplicate(true)
		_apply_settings(settings.effects, settings.theme, settings.ground_cover == "frost")
		materials.ground.set_shader_parameter("frost_edge",settings.ground_cover=="frost")
		var litter := ["none","petals","leaves"].find(settings.ground_cover)
		materials.water.set_shader_parameter("water_litter",maxi(litter,0))
		life.configure_weather(settings)
	_sync_playback()
	if rebuilt or settings_changed:
		_update_clock()
	return true

func _apply_settings(fx: Dictionary, theme: String, frost: bool) -> void:
	var profiles: Dictionary=Art.Library.recipe(theme).get("render",{}).get("lighting",{})
	var lighting: Dictionary=profiles.get(fx.profile,{})
	if lighting.is_empty():
		lighting=Art.Library.recipe("art_shrine").render.lighting.get(fx.profile,{})
	var fill:=Color.html(lighting.get("ambient","#f0f2ea"))
	life.set_ambient(fill)
	var direct:=Color.html(lighting.get("key","#fff3d9"))
	var ambient:=Vector3(fill.r,fill.g,fill.b)
	var strength := clampf(float(fx.strength), 0.0, 1.0)
	var key:=Vector3(direct.r,direct.g,direct.b)
	var amount:=float(lighting.get("strength",.18))
	var elevation: float={"morning":.55,"day":1.45,"dusk":.36,"night":.72}.get(fx.profile,.8)
	actor_light_changed.emit(Vector3.ONE.lerp(ambient,strength),strength if frost else 0.0,key*amount*strength,elevation)
	for mat in materials.values():
		mat.set_shader_parameter("effect_strength",float(fx.strength))
		mat.set_shader_parameter("ambient_color",ambient)
		mat.set_shader_parameter("key_color",key)
		mat.set_shader_parameter("key_strength",amount)
		mat.set_shader_parameter("key_elevation",elevation)
		mat.set_shader_parameter("night_mix",1.0 if fx.profile=="night" else 0.0)
		mat.set_shader_parameter("dusk_mix",1.0 if fx.profile=="dusk" else 0.0)
	materials.foliage.set_shader_parameter("wind_strength",float(fx.wind))
	materials.ground.set_shader_parameter("meadow_wind",float(fx.wind))
	materials.air.set_shader_parameter("fog_strength",float(fx.fog))

func _sync_playback() -> void:
	var playing := enabled and MotionGuard.visible(self) and not manual_time and motion_override and bool(_fx_settings.get("motion", true))
	if not playing:
		_redraw_clock.reset()
	if is_processing() != playing:
		set_process(playing)
		if is_instance_valid(life):
			life.update_time(clock, playing)


func _process(delta: float) -> void:
	if not is_processing():
		return
	var step := minf(delta, 0.1)
	clock += step
	if _redraw_clock.step(step):
		_update_clock()


func set_time(value: float) -> void:
	manual_time = true
	clock = value
	_sync_playback()
	_update_clock()


func _update_clock() -> void:
	if _moving_landmark and enabled:
		var frame:=posmod(floori(clock*5.0),8)
		if frame!=_landmark_frame:
			_landmark_frame=frame
			layers.solid.queue_redraw()
	for mat in materials.values():mat.set_shader_parameter("clock_seconds",clock)
	if is_instance_valid(life):life.update_time(clock, is_processing())

func _build_mask(commands: Dictionary) -> void:
	var dims:=Vector2i(int(map_data.width)+4,int(map_data.height)+4)*TEXELS
	var items: Array=renderer.perimeter_items(map_data) if Art.settings(map_data).perimeter else []
	var signature:=JSON.stringify([dims,commands.props,commands.fixtures,items])
	if _shadow_image==null or signature!=_shadow_signature:
		_shadow_signature=signature
		_shadow_image=Image.create(dims.x,dims.y,false,Image.FORMAT_RGBA8)
		_shadow_image.fill(Color(0,0,0,1))
		for prop in commands.props+commands.fixtures:
			_stamp(_shadow_image,prop.at+Vector2(.12,.08),Vector2(.35,.18),.85)
		for item in items:
			if str(item.id).begins_with("ferry/") or str(item.id).begins_with("field/"):continue
			var at: Vector2=item.rect.position+Vector2(item.rect.size.x*.5,item.rect.size.y*.94)
			if renderer._is_foliage(item.id):
				_stamp(_shadow_image,at+Vector2(.38,.50),Vector2(.55,1.05),.65)
			elif renderer._is_architecture(item.id):
				_stamp(_shadow_image,at+Vector2(.25,.48),Vector2(item.rect.size.x*.30,.68),.55)
			else:_stamp(_shadow_image,at+Vector2(.25,.35),Vector2(.55,.35),.6)
	var image:=_shadow_image.duplicate() as Image
	for cell in commands.visual_wet:
		for y in range((cell.y+2)*TEXELS,(cell.y+3)*TEXELS):
			for x in range((cell.x+2)*TEXELS,(cell.x+3)*TEXELS):
				var color:=image.get_pixel(x,y);color.r=1.0;image.set_pixel(x,y,color)
	_material_mask(commands,image)
	if mask_texture==null:mask_texture=ImageTexture.create_from_image(image)
	else:mask_texture.set_image(image)
	rebuild_count+=1

# Distance to the real water, including the undersides of bridges. One cached texel per
# cell lets the shader run the boardwalk along either bank without searching a river per pixel.
func _ferry_field(commands: Dictionary) -> ImageTexture:
	var w:=int(map_data.width)
	var h:=int(map_data.height)
	var field:=Image.create(w+4,h+4,false,Image.FORMAT_RGBA8)
	for y in field.get_height():
		for x in field.get_width():
			var cell:=Vector2i(x-2,y-2)
			var nearest:=Vector2i.ZERO
			var distance_sq:=36
			for wet: Vector2i in commands.visual_wet:
				var d:=cell.distance_squared_to(wet)
				if d<distance_sq:
					distance_sq=d
					nearest=cell-wet
			var path_strength:float=commands.ferry.trails.get(cell,0.0)
			field.set_pixel(x,y,Color(sqrt(float(distance_sq))/6.0,clampf(.5+nearest.x*.16,0,1),clampf(.5+nearest.y*.16,0,1),path_strength))
	return ImageTexture.create_from_image(field)

func _setup_marsh_surface(enabled: bool) -> void:
	var atlas: Texture2D = renderer._texture("ferry/cedar_00") if enabled else null
	materials.ground.set_shader_parameter("surface_blend_ready", atlas != null)
	if atlas == null:
		return
	materials.ground.set_shader_parameter("ground_atlas", atlas)
	var regions := PackedVector4Array()
	for i in range(4):
		var region: Array = renderer._assets["ferry/cedar_%02d" % i].region
		regions.append(Vector4(region[0], region[1], region[2], region[3]) / Vector4(atlas.get_width(), atlas.get_height(), atlas.get_width(), atlas.get_height()))
	materials.ground.set_shader_parameter("cedar_regions", regions)

func _material_mask(commands: Dictionary,image: Image) -> void:
	# R/G retain water and lighting. B stores a smooth signed boundary field;
	# A packs material kind + authored variant, sampled only at cell centers.
	var distances:=PackedFloat32Array();distances.resize(image.get_width()*image.get_height());distances.fill(INF)
	var reach:=.42
	for seam in commands.transitions:
		if seam.get("neighbor_material","") not in ["cedar","slate"]:continue
		var normal: Vector2=seam.normal;var tangent:=Vector2(-normal.y,normal.x)
		var a: Vector2=seam.at-tangent*.5;var b: Vector2=seam.at+tangent*.5
		var start:=Vector2i(((a.min(b)-Vector2.ONE*reach+Vector2(2,2))*TEXELS).floor()).max(Vector2i.ZERO)
		var end:=Vector2i(((a.max(b)+Vector2.ONE*reach+Vector2(2,2))*TEXELS).ceil()).min(image.get_size())
		for y in range(start.y,end.y):
			for x in range(start.x,end.x):
				var at: Vector2=Vector2(x+.5,y+.5)/TEXELS-Vector2(2,2)
				var closest: Vector2=a+tangent*clampf((at-a).dot(tangent),0.0,1.0)
				var index:=y*image.get_width()+x
				distances[index]=minf(distances[index],at.distance_to(closest))
	var codes: Dictionary={}
	for tile in commands.floor:
		var kind:=0
		if tile.id.begins_with("ground/cedar_"):kind=1
		elif tile.id.begins_with("ground/slate_"):kind=2
		elif tile.id.begins_with("ground/karesansui_"):kind=3
		codes[tile.cell]=kind+4*(int(tile.id.get_slice("_",1))%4) if kind>0 else 0
	for y in image.get_height():
		for x in image.get_width():
			var cell:=Vector2i(floori(float(x)/TEXELS)-2,floori(float(y)/TEXELS)-2)
			var code: int=codes.get(cell,0)
			var sand:=code%4==3
			var distance:=distances[y*image.get_width()+x]
			var color:=image.get_pixel(x,y)
			color.b=1.0 if sand else 0.0
			if is_finite(distance):color.b=smoothstep(-reach,reach,distance if sand else -distance)
			color.a=float(code)/255.0;image.set_pixel(x,y,color)

func _stamp(image: Image,at: Vector2,radius: Vector2,strength: float) -> void:
	var center: Vector2=(at+Vector2(2,2))*TEXELS
	var reach:=maxf(radius.x,radius.y)*TEXELS*1.6
	for y in range(maxi(0,floori(center.y-reach)),mini(image.get_height(),ceili(center.y+reach))):
		for x in range(maxi(0,floori(center.x-reach)),mini(image.get_width(),ceili(center.x+reach))):
			var p: Vector2=(Vector2(x+.5,y+.5)-center)/TEXELS
			var axis:=Vector2(p.x*.82-p.y*.57,p.x*.57+p.y*.82)/radius
			var shadow:=exp(-axis.length_squared()*2.5)*strength
			var color:=image.get_pixel(x,y)
			if shadow>color.g:color.g=shadow;image.set_pixel(x,y,color)
