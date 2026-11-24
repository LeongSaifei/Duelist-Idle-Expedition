extends Node2D
## GPU foliage motes and real lantern lights; visual-only, with shared pause control.
const Scatter=preload("res://scripts/battle_art/board_art_scatter.gd")
var _board:=Rect2()
var _dims:=Vector2i.ZERO
var _banks: Array=[]
var _motes: Array=[]
var _weather_seed:=0
var _wind:=0.0
var _tint:=Color.WHITE
var _frame:=-1
var leaves: GPUParticles2D
var lights: Array[PointLight2D]=[]
var _lamp_texture: GradientTexture2D
var _view_signature:=""
var weather_kind := "leaves"
var _night := false

func configure_weather(settings: Dictionary) -> void:
	_night = settings.effects.profile=="night"
	var kind: String = settings.weather
	if kind=="night_fireflies":kind="fireflies" if _night else "none"
	weather_kind=kind
	_weather_seed=int(settings.seed)
	_wind=float(settings.effects.wind)
	_build_motes()
	queue_redraw()
	if not is_instance_valid(leaves):return
	leaves.visible=not Scatter.AIR.has(kind) and kind!="none"
	if not leaves.visible:
		leaves.emitting=false
		return
	leaves.emitting=true
	leaves.amount=18 if kind=="snow" else 12 if kind=="rain" else 6 if kind in ["petals","spores"] else 4
	leaves.texture=_weather_texture(kind)
	var mat: ParticleProcessMaterial=leaves.process_material
	mat.direction=Vector3(.3,1,0) if kind=="snow" else Vector3(.7,1,0)
	mat.initial_velocity_min=.18 if kind=="fireflies" else .35
	mat.initial_velocity_max=.34 if kind=="fireflies" else .65
	mat.gravity=Vector3(0,.06,0)
	mat.angular_velocity_min=-28;mat.angular_velocity_max=28
	mat.spread=18.0;mat.angle_min=0;mat.angle_max=360
	if kind=="rain":
		mat.direction=Vector3(.15,1,0);mat.spread=4.0
		mat.initial_velocity_min=1.2;mat.initial_velocity_max=1.7
		mat.angular_velocity_min=0;mat.angular_velocity_max=0;mat.angle_min=0;mat.angle_max=0
	elif kind=="spores":
		mat.direction=Vector3(.3,-.4,0);mat.gravity=Vector3(0,-.015,0)
		mat.initial_velocity_min=.12;mat.initial_velocity_max=.23
	elif kind=="ash":
		mat.direction=Vector3(.55,.3,0);mat.initial_velocity_min=.16;mat.initial_velocity_max=.30
	mat.color=Color(1,1,1,.65)
	leaves.restart()
	leaves.emitting=kind!="none"

func _ready() -> void:
	name="ArenaLife"
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	leaves=GPUParticles2D.new();leaves.name="FallingMomiji"
	leaves.amount=4;leaves.lifetime=12.0;leaves.preprocess=12.0
	leaves.use_fixed_seed=true;leaves.seed=20261105
	leaves.texture=_leaf_texture();leaves.local_coords=true
	var material:=ParticleProcessMaterial.new()
	material.particle_flag_disable_z=true
	material.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.direction=Vector3(.7,1,0);material.spread=18.0
	material.gravity=Vector3(0,.06,0)
	material.initial_velocity_min=.48;material.initial_velocity_max=.72
	material.angular_velocity_min=-28;material.angular_velocity_max=28
	material.angle_min=0;material.angle_max=360
	material.scale_min=.006;material.scale_max=.009
	material.color=Color(.9,.77,.63,.55)
	leaves.process_material=material;add_child(leaves)
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	_lamp_texture=GradientTexture2D.new();_lamp_texture.gradient=gradient
	_lamp_texture.width=128;_lamp_texture.height=128
	_lamp_texture.fill=GradientTexture2D.FILL_RADIAL
	_lamp_texture.fill_from=Vector2(.5,.5);_lamp_texture.fill_to=Vector2(1,.5)

func sync(commands: Dictionary,rect: Rect2,dims: Vector2i) -> void:
	var new_banks: Array=commands.get("spray_banks",[])
	if _dims!=dims or not is_same(new_banks,_banks):
		_dims=dims
		_banks=new_banks
		_build_motes()
	_board=rect
	var cell:=rect.size.x/maxi(1,dims.x)
	var count:=mini(32,commands.lights.size())
	while lights.size()>count:
		var obsolete=lights.pop_back();obsolete.queue_free()
	while lights.size()<count:
		var lamp:=PointLight2D.new();lamp.name="Lantern_%d"%lights.size()
		lamp.texture=_lamp_texture;lamp.color=Color("FFA400")
		lamp.range_item_cull_mask=2;lamp.blend_mode=Light2D.BLEND_MODE_ADD
		add_child(lamp);lights.append(lamp)
	for i in range(count):
		lights[i].color=commands.get("color",Color("ffa400"))
		lights[i].position=rect.position+commands.lights[i]*cell
		lights[i].texture_scale=cell*3.0/128.0
		lights[i].height=cell*.9
	var signature:=str(rect)+str(dims)
	if signature!=_view_signature:
		_view_signature=signature
		queue_redraw()
		leaves.position=rect.position+Vector2(rect.size.x*.2,-cell*.4)
		leaves.scale=Vector2.ONE*cell
		leaves.visibility_rect=Rect2(-Vector2(dims)*.5,Vector2(dims)*2.0)
		var material: ParticleProcessMaterial=leaves.process_material
		material.emission_box_extents=Vector3(dims.x*.25,.3,0)

func update_time(clock: float,moving: bool) -> void:
	if not is_instance_valid(leaves):return
	var frame:=floori(clock*18.0)
	if frame!=_frame and not _motes.is_empty():queue_redraw()
	_frame=frame
	leaves.speed_scale=1.0 if moving else 0.0
	for i in range(lights.size()):
		lights[i].energy=(.24 if _night else .13)*(.94+.035*sin(clock*5.7+i*2.4)+.025*sin(clock*11.3+i))

func set_ambient(color: Color) -> void:
	_tint=color
	queue_redraw()

func _build_motes() -> void:
	_motes.clear()
	if not Scatter.AIR.has(weather_kind) or _dims.x<=0:return
	if weather_kind=="sea_spray" and _banks.is_empty():return
	var rng:=RandomNumberGenerator.new()
	rng.seed=_weather_seed ^ weather_kind.hash()
	var count:=clampi(roundi(_dims.x*_dims.y*.22),3,52)
	if weather_kind=="sea_spray":count=mini(count,_banks.size()*2)
	for i in count:
		var home:=Vector2(rng.randf()*_dims.x,rng.randf()*_dims.y)
		if weather_kind=="sea_spray":home=_banks[rng.randi_range(0,_banks.size()-1)]
		_motes.append({"home":home,"phase":rng.randf(),"rate":rng.randf_range(.82,1.24),"size":rng.randf_range(.78,1.22)})

func _draw() -> void:
	if _motes.is_empty() or not _board.has_area():return
	var stamp:=Scatter.texture(weather_kind)
	var cell:=_board.size.x/_dims.x
	var seconds:=maxi(_frame,0)/18.0
	for mote in _motes:
		var speed: float=mote.rate
		var t:=fposmod(seconds*speed*(.60 if weather_kind=="sea_spray" else .18)+float(mote.phase),1.0)
		var wave:=sin(TAU*(t+float(mote.phase)))
		var at: Vector2=mote.home
		var squash:=1.0
		match weather_kind:
			"sea_spray":at+=Vector2((t-.28)*(.18+.18*_wind),-.04-.52*sin(PI*t)+.06*t)
			"wind_sand":at+=Vector2((t-.5)*(1.9+3.3*_wind),wave*.055)
			"cinders":at+=Vector2(wave*.15+t*.50*_wind,(.5-t)*1.95)
			"chaff":at+=Vector2((t-.5)*(1.3+1.9*_wind),t*.64+wave*.15)
			"paper_slips":
				at+=Vector2((t-.5)*(1.0+1.8*_wind)+wave*.22,t*1.15+.12*sin(TAU*t*2.0))
				squash=.25+.75*absf(wave)
			"catkins":at+=Vector2((t-.5)*(.9+1.7*_wind),wave*.24+.35*t)
		var alpha:=smoothstep(0,.16,t)*(1.0-smoothstep(.68,1.0,t))
		var tint:=_tint
		if weather_kind=="paper_slips" and wave<0.0:tint=tint.darkened(.23)
		tint.a=alpha*(.86 if weather_kind=="cinders" else .76)
		var size:=stamp.get_size()*cell/37.0*float(mote.size)*Vector2(squash,1)
		var center:=_board.position+(at*48.0).round()*cell/48.0
		draw_texture_rect(stamp,Rect2(center-size*.5,size),false,tint)

func _weather_texture(kind: String) -> ImageTexture:
	if kind=="leaves" or kind=="none":return _leaf_texture()
	var image:=Image.create(24,24,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(24):
		for x in range(24):
			var at:=Vector2(x-12,y-12)
			var radius:=at.length()
			if kind=="petals":
				if pow(at.x/6.0,2)+pow(at.y/9.0,2)<1:image.set_pixel(x,y,Color("D9A5AC"))
			elif kind=="snow":
				if radius<5:image.set_pixel(x,y,Color(.90,.94,.95,smoothstep(5.0,2.0,radius)))
			elif kind=="fireflies":
				if radius<10:image.set_pixel(x,y,Color(.88,.91,.60,exp(-radius*radius*.06)))
			elif kind=="rain":
				if absf(at.x)<1.2 and absf(at.y)<9:image.set_pixel(x,y,Color(.64,.77,.79,.48))
			elif kind=="spores":
				if radius<5:image.set_pixel(x,y,Color(.65,.78,.67,(1.0-radius/5.0)*.60))
			elif kind=="ash":
				if absf(at.x)<3 and absf(at.y)<2:image.set_pixel(x,y,Color(.60,.59,.54,.55))
	return ImageTexture.create_from_image(image)

func _leaf_texture() -> ImageTexture:
	var points:=PackedVector2Array()
	for p in [Vector2(-.12,.55),Vector2(-.5,.2),Vector2(-.36,-.02),Vector2(-.7,-.35),Vector2(-.22,-.25),Vector2(0,-.8),Vector2(.2,-.25),Vector2(.68,-.42),Vector2(.43,.03),Vector2(.5,.28),Vector2(.12,.55)]:points.append(Vector2(12,12)+p*12.0)
	var image:=Image.create(24,24,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(24):
		for x in range(24):
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),points):image.set_pixel(x,y,Color("8F1D21"))
	return ImageTexture.create_from_image(image)
