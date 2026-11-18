extends Node2D
## Independent shader layers behind the host's units, hit markers and UI drawing.
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Life=preload("res://scripts/battle_art/board_art_life.gd")
var life: Node2D
const TEXELS:=12
const SHADERS := {
	"mass":preload("res://assets/shaders/battle/island_mass.gdshader"),
	"backdrop":preload("res://assets/shaders/battle/atmosphere.gdshader"),
	"ground":preload("res://assets/shaders/battle/ground.gdshader"),
	"water":preload("res://assets/shaders/battle/water.gdshader"),
	"solid":preload("res://assets/shaders/battle/surface.gdshader"),
	"foliage":preload("res://assets/shaders/battle/foliage.gdshader"),
	"air":preload("res://assets/shaders/battle/air.gdshader"),
	"glow":preload("res://assets/shaders/battle/glow.gdshader")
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
			var art: Dictionary=controller.Art.settings(controller.map_data)
			if pass_name=="air" and art.perimeter and art.edge_style=="floating":area.size.y+=cell*3.6
			draw_rect(area,Color.WHITE)
		else:
			controller.renderer.draw_pass(self,controller.map_data,controller.board_rect,pass_name,0.0,pass_name=="foliage",pass_name=="ground")

var host: Control
var renderer: RefCounted
var map_data: Dictionary={}
var board_rect:=Rect2()
var layers: Dictionary={}
var materials: Dictionary={}
var clock:=0.0
var motion_override:=true
var enabled:=false
var manual_time:=false
var rebuild_count:=0
var mask_texture: ImageTexture
var _revision:=-1
var _view_signature:=""
var _settings_signature:=""
var _shadow_signature:=""
var _shadow_image: Image
var _fx_settings: Dictionary={}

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

func sync(value: Dictionary,rect: Rect2,mode: String) -> bool:
	map_data=value;board_rect=rect
	if map_data.is_empty() or not rect.has_area():visible=false;enabled=false;return false
	var settings:=Art.settings(map_data)
	_fx_settings=settings.effects.duplicate(true)
	enabled=bool(settings.effects.enabled) and mode!="logic"
	visible=enabled
	if not enabled:return false
	var commands: Dictionary=renderer.plan(map_data)
	if renderer.build_count!=_revision:
		_revision=renderer.build_count
		_build_mask(commands)
		_setup_surface_blend()
		materials.backdrop.set_shader_parameter("scroll_backdrop",renderer._texture(renderer.background_id(map_data)))
		materials.backdrop.set_shader_parameter("sky_visibility",0.0 if settings.dressing in ["karst","crystal"] else 1.0)
		materials.air.set_shader_parameter("ukiyoe_clouds",renderer._texture("environment/ukiyoe_clouds"))
		materials.air.set_shader_parameter("island_depth",3.6 if settings.perimeter and settings.edge_style=="floating" else 0.0)
		var leaves:=PackedVector2Array()
		var wet_cells: Array=commands.visual_wet.keys()
		for i in range(3):leaves.append(Vector2(wet_cells[mini(wet_cells.size()-1,int(i*wet_cells.size()/3))])+Vector2(.5,.5) if not wet_cells.is_empty() else Vector2(-100,-100))
		materials.water.set_shader_parameter("floating_leaf_count",mini(3,wet_cells.size()))
		materials.water.set_shader_parameter("floating_leaf_positions",leaves)
		var lights:=PackedVector2Array()
		for i in range(32):lights.append(commands.lights[i] if i<commands.lights.size() else Vector2(-10000,-10000))
		for mat in materials.values():
			mat.set_shader_parameter("light_positions",lights)
			mat.set_shader_parameter("light_count",mini(32,commands.lights.size()))
			mat.set_shader_parameter("terrain_mask",mask_texture)
		for layer in layers.values():layer.queue_redraw()
	var view_signature:=str(rect)+str(host.size)+str(map_data.width)+":"+str(map_data.height)
	if view_signature!=_view_signature:
		_view_signature=view_signature
		for mat in materials.values():
			mat.set_shader_parameter("board_origin",rect.position)
			mat.set_shader_parameter("cell_size",rect.size.x/int(map_data.width))
			mat.set_shader_parameter("map_size",Vector2(map_data.width,map_data.height))
		materials.backdrop.set_shader_parameter("view_size",host.size)
		materials.air.set_shader_parameter("view_size",host.size)
		for layer in layers.values():layer.queue_redraw()
	life.sync(commands,rect,Vector2i(map_data.width,map_data.height))
	var settings_signature:=JSON.stringify([settings.effects,settings.season,settings.weather])
	if settings_signature!=_settings_signature:
		_settings_signature=settings_signature
		_fx_settings=settings.effects.duplicate(true)
		_apply_settings(settings.effects)
		var season:=Art.SEASONS.find(settings.season)
		for mat in materials.values():mat.set_shader_parameter("season_code",float(season))
		life.configure_weather(settings)
	return true

func _apply_settings(fx: Dictionary) -> void:
	var ambient:=Vector3(.94,.90,.82);var key:=Vector3(1.0,.91,.75);var amount:=.18
	if fx.profile=="morning":ambient=Vector3(1.0,.97,.90);key=Vector3(1.0,.94,.81);amount=.15
	elif fx.profile=="day":ambient=Vector3(.98,1.0,.95);key=Vector3(1.0,.98,.90);amount=.18
	elif fx.profile=="dusk":ambient=Vector3(.88,.79,.75);key=Vector3(1.0,.72,.45);amount=.22
	elif fx.profile=="night":ambient=Vector3(.61,.70,.83);key=Vector3(.70,.81,1.0);amount=.12
	for mat in materials.values():
		mat.set_shader_parameter("effect_strength",float(fx.strength))
		mat.set_shader_parameter("ambient_color",ambient)
		mat.set_shader_parameter("key_color",key)
		mat.set_shader_parameter("key_strength",amount)
		mat.set_shader_parameter("night_mix",1.0 if fx.profile=="night" else 0.0)
		mat.set_shader_parameter("dusk_mix",1.0 if fx.profile=="dusk" else 0.0)
	materials.foliage.set_shader_parameter("wind_strength",float(fx.wind))
	materials.air.set_shader_parameter("fog_strength",float(fx.fog))

func _process(delta: float) -> void:
	if map_data.is_empty() or not is_instance_valid(host) or not host.is_visible_in_tree():
		if is_instance_valid(life):life.update_time(clock,false)
		return
	if not manual_time and motion_override and _fx_settings.get("motion",true):
		clock+=minf(delta,.1)
	if enabled:_update_clock()
	elif is_instance_valid(life):life.update_time(clock,false)

func set_time(value: float) -> void:
	manual_time=true;clock=value;_update_clock()

func _update_clock() -> void:
	for mat in materials.values():mat.set_shader_parameter("clock_seconds",clock)
	if is_instance_valid(life):life.update_time(clock,enabled and not manual_time and motion_override and _fx_settings.get("motion",true))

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

func _setup_surface_blend() -> void:
	var texture: Texture2D=renderer._texture("ground/cedar_00")
	if texture==null:return
	materials.ground.set_shader_parameter("ground_atlas",texture)
	for kind in ["cedar","slate","karesansui"]:
		var atlas: Texture2D=renderer._texture("ground/%s_00"%kind)
		if kind!="cedar":materials.ground.set_shader_parameter(kind+"_atlas",atlas)
		var regions:=PackedVector4Array()
		for i in range(4):
			var source: Array=renderer._assets["ground/%s_%02d"%[kind,i]].region
			regions.append(Vector4(float(source[0])/atlas.get_width(),float(source[1])/atlas.get_height(),float(source[2])/atlas.get_width(),float(source[3])/atlas.get_height()))
		materials.ground.set_shader_parameter(kind+"_regions",regions)
	materials.ground.set_shader_parameter("surface_blend_ready",true)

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
