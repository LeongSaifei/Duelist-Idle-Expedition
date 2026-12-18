extends RefCounted
## Shared draw-only renderer. It never edits terrain, deployment, or simulation data.
const Layout = preload("res://scripts/battle_art/board_art_layout.gd")
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const BACKGROUND_ALIASES := preload("res://assets/battle/map_themes/backgrounds.json")
const MANIFEST_PATHS := [
	"res://assets/battle/map_themes/marsh_ferry.json",
	"res://assets/battle/map_themes/fieldwork.json",
]
static var _shared_assets: Dictionary = {}
static var _shared_textures: Dictionary = {}
var _assets: Dictionary = {}
var _textures: Dictionary = {}
var _signature := ""
var _plan_input := {}
var _visual_input: Variant
var _visual_settings := {}
var _cached_field_groups: Array=[]
var _plan: Dictionary = {}
var build_count := 0

static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_shared_assets.clear()
	_shared_textures.clear()

func _init() -> void:
	if _shared_assets.is_empty():
		for manifest in MANIFEST_PATHS:
			if FileAccess.file_exists(manifest):
				var catalog=JSON.parse_string(FileAccess.get_file_as_string(manifest))
				if catalog is Dictionary:_shared_assets.merge(catalog.get("assets",{}),true)
		for alias in BACKGROUND_ALIASES.data:
			_shared_assets[alias] = _shared_assets[BACKGROUND_ALIASES.data[alias]]
	_assets = _shared_assets
	_textures = _shared_textures

func background_id(map_data: Dictionary) -> String:
	var art:=cached_settings(map_data)
	if Art.is_marsh_island(art) and art.background=="reed_mist":return "ferry/backwater"
	var field:=Art.field_theme(art)
	if not field.is_empty() and art.background==Art.Library.recipe(field).background:return "field/"+field+"/vista"
	return "environment/washi_sky" if art.background=="washi_fuji" else "environment/"+str(art.background)

func _scene_asset(id: String) -> String:
	if id=="banks/flat_pebble" and not _plan.get("field_theme","").is_empty():return "ferry/pebble"
	if _plan.get("ferry",{}).is_empty():return id
	if id=="banks/flat_pebble":return "ferry/pebble"
	if id.begins_with("ground/"):
		var ferry_id:=id.replace("ground/","ferry/")
		if _assets.has(ferry_id):return ferry_id
	return id

## Internal read-only view shared by the terrain passes and their effects.
func cached_settings(map_data: Dictionary) -> Dictionary:
	var visual: Variant = map_data.get("visual", {})
	if _visual_settings.is_empty() or _visual_input != visual:
		_visual_input = visual.duplicate(true) if visual is Dictionary or visual is Array else visual
		_visual_settings = Art.settings(map_data)
	return _visual_settings


func plan(map_data: Dictionary) -> Dictionary:
	# Editors mutate maps in place. Keep a detached input for comparison.
	if not _plan.is_empty() and _plan_input == map_data:
		return _plan
	_plan_input = map_data.duplicate(true)
	var geometry := _plan_input.duplicate()
	if geometry.get("visual") is Dictionary:
		geometry.visual = geometry.visual.duplicate()
	if geometry.get("visual",{}) is Dictionary and geometry.has("visual"):geometry.visual.erase("effects")
	var signature:=JSON.stringify(geometry)
	if signature!=_signature or _plan.is_empty():
		_signature=signature
		_plan=Layout.build(map_data)
		_cached_field_groups.clear()
		build_count+=1
	return _plan

func _texture(id: String) -> Texture2D:
	if not _assets.has(id):return null
	var path: String=_assets[id].atlas
	if not _textures.has(path):_textures[path]=load("res://"+path)
	return _textures[path] as Texture2D

func image(canvas: CanvasItem,id: String,rect: Rect2,tint: Color=Color.WHITE) -> void:
	id=_scene_asset(id)
	var texture:=_texture(id)
	if texture==null:return
	var r: Array=_assets[id].region
	canvas.draw_texture_rect_region(texture,rect,Rect2(r[0],r[1],r[2],r[3]),tint)

func anchored(canvas: CanvasItem,id: String,at: Vector2,cell: float,tint: Color=Color.WHITE,scale: float=1.0) -> void:
	if not _assets.has(id):return
	var entry: Dictionary=_assets[id]
	var anchor: Array=entry.get("anchor",[0,0])
	var extent: Array=entry.size
	var factor:=cell/64.0*scale
	image(canvas,id,Rect2(at-Vector2(anchor[0],anchor[1])*factor,Vector2(extent[0],extent[1])*factor),tint)

func draw(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,preparing: bool=false,mode: String="play",clock: float=0.0,deploy_opacity: float=-1.0) -> void:
	if not rect.has_area():return
	var width:=int(map_data.get("width",0));var height:=int(map_data.get("height",0))
	if width<=0 or height<=0:return
	var cell:=rect.size.x/width
	var origin:=rect.position
	var _art:=cached_settings(map_data)
	var commands:=plan(map_data)
	if mode=="logic":
		for y in height:
			for x in width:
				var tile:=Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell)
				canvas.draw_rect(tile,Color("5b615e") if Art.terrain(map_data,Vector2i(x,y))=="#" else Color("35443c"))
		_deployment(canvas,map_data,rect,1.0)
		_grid(canvas,rect,width,height,.4)
		return
	if not commands.field_theme.is_empty() and canvas is Control:
		var extent: Vector2=canvas.size
		var cover:=Vector2(1.5,1.0)*maxf(extent.y,extent.x/1.5)
		image(canvas,background_id(map_data),Rect2((extent-cover)*.5,cover))
	draw_pass(canvas,map_data,rect,"mass",clock)
	draw_pass(canvas,map_data,rect,"ground",clock)
	draw_pass(canvas,map_data,rect,"water",clock)
	draw_pass(canvas,map_data,rect,"solid",clock)
	draw_pass(canvas,map_data,rect,"foliage",clock)
	draw_marks(canvas,map_data,rect,preparing,mode,deploy_opacity)

func draw_pass(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,pass_name: String,clock: float=0.0,encode_wind: bool=false,blend_shader: bool=false) -> void:
	var width:=int(map_data.get("width",0));var height:=int(map_data.get("height",0))
	if width<=0 or height<=0 or not rect.has_area():return
	var cell:=rect.size.x/width;var origin:=rect.position
	var art:=cached_settings(map_data);var commands:=plan(map_data)
	var field: String=commands.field_theme
	if pass_name=="mass":
		if art.perimeter and art.edge_style=="floating":
			if not commands.edge_sections.is_empty():
				_draw_section(canvas,commands,rect,cell,false,blend_shader)
				_draw_falls(canvas,commands.falls,rect,cell,blend_shader)
			else:
				_island_faces(canvas,commands.island,rect,cell)
		return
	if pass_name=="water":
		for mouth in commands.mouths:
			_polygon_image(canvas,"ferry/water_%02d"%(int(clock*4.0)%4),mouth.points,mouth.uvs,origin,cell,Color.WHITE,mouth.get("lip_colors",PackedColorArray()) if canvas.material is ShaderMaterial else PackedColorArray())
		for wet in commands.visual_wet:
			var points:=PackedVector2Array();var uvs:=PackedVector2Array()
			for i in 5:uvs.append(Vector2(0,float(i)/4.0))
			for i in range(4,-1,-1):uvs.append(Vector2(1,float(i)/4.0))
			for uv in uvs:points.append(Layout.river_point(Vector2(wet)+uv))
			var phase:=int(clock*4.0)%4
			var water_id:="river/river_255_%d"%phase if commands.ferry.is_empty() else "ferry/water_%02d"%phase
			if not field.is_empty():water_id="ferry/water_%02d"%phase
			_polygon_image(canvas,water_id,points,uvs,origin,cell,Color.WHITE)
		return
	if pass_name=="foliage":
		if not commands.ferry.is_empty():
			for fringe in commands.ferry.rim_reeds:
				Layout.Ferry.reeds(canvas,origin+fringe.at*cell,cell*1.32,fringe.seed,encode_wind)
				Layout.Ferry.reeds(canvas,origin+(fringe.at+Vector2(.12,.34))*cell,cell*.83,fringe.seed+31,encode_wind)
			for bed in commands.ferry.reeds:
				Layout.Ferry.reeds(canvas,origin+bed.at*cell,cell,bed.seed,encode_wind)
		for prop in commands.props:
			if _is_foliage(prop.id):
				if encode_wind:_wind_anchored(canvas,prop.id,origin+prop.at*cell,cell,prop.scale)
				else:anchored(canvas,prop.id,origin+prop.at*cell,cell,Color.WHITE,prop.scale)
		if art.perimeter:_perimeter(canvas,map_data,rect,true,encode_wind)
		return
	if pass_name=="solid":
		if not commands.edge_sections.is_empty():_draw_section(canvas,commands,rect,cell,true,false)
		if not commands.ground_scatter.is_empty():
			for mark in commands.ground_scatter:
				var stamp: Texture2D=Layout.Scatter.texture(art.ground_cover,mark.vertical)
				var size:=stamp.get_size()*cell/40.0*float(mark.scale)
				var target:=Rect2(origin+mark.at*cell-size*.5,size)
				if mark.mirror:target.size.x=-size.x
				canvas.draw_texture_rect(stamp,target,false)
		if art.perimeter and art.edge_style=="floating":
			_fortifications(canvas,commands.island,origin,cell)
			if not commands.ferry.is_empty():
				for bank in commands.ferry.banks:
					anchored(canvas,"ferry/rush_shelf" if bank.sedges else "ferry/stone_shelf",origin+bank.foot*cell,cell,Color.WHITE,64.0/48.0)
				if not commands.ferry.berth.is_empty():
					Layout.Ferry.landing(canvas,commands.ferry.berth,origin,cell)
		for detail in commands.margin_details:
			anchored(canvas,"field/%s/margin_%d"%[field,detail.variant],origin+detail.at*cell,cell,Color.WHITE,detail.scale)
		for detail in commands.shore_details:
			anchored(canvas,"field/"+field+"/verge",origin+detail.at*cell,cell,Color.WHITE,detail.scale*64.0/48.0)
		for fixed_cell in commands.stations:
			Layout.Ferry.station(canvas,origin+(Vector2(fixed_cell)+Vector2(.5,.5))*cell,cell)
		var open_shore:=Rect2i(0,0,width,height) if not commands.mouths.is_empty() or (Art.is_marsh_island(art) and art.floor_style=="wet_wood" and art.effects.enabled) else Rect2i()
		if field.is_empty():
			_river_banks(canvas,commands,origin,cell,open_shore)
		else:
			_draw_field_banks(canvas,commands,origin,cell)
		if art.edge_style!="floating":
			for edge in commands.rim:anchored(canvas,edge.id,origin+edge.at*cell,cell,Color(.75,.80,.77,1))
		if field.is_empty() and commands.ferry.is_empty() and art.ground_cover in ["petals","leaves"] and art.weather!="ash":
			for accent in commands.accents:_maple_leaf(canvas,origin+accent.at*cell,cell,accent.at.x+accent.at.y,art.ground_cover)
		if not field.is_empty():
			var prefix := "field/" + field + "/"
			for piece in commands.crossing_art:
				var target := Rect2(origin + (Vector2(piece.at)-Vector2(.5,.5))*cell, Vector2.ONE*cell)
				image(canvas, prefix + str(piece.id), target)
		else:
			_draw_legacy_crossings(canvas, map_data, commands, art, origin, cell)
		if field.is_empty():
			for feature in commands.zen_features:_zen_stones(canvas,origin+feature.at*cell,cell)
		for prop in commands.props:
			if not _is_foliage(prop.id):anchored(canvas,prop.id,origin+prop.at*cell,cell,Color.WHITE,prop.scale)
		if art.perimeter:_perimeter(canvas,map_data,rect,false,false,clock)
		for fixture in commands.fixtures:anchored(canvas,fixture.id,origin+fixture.at*cell,cell,Color.WHITE,fixture.scale)
		return
	if art.perimeter and art.edge_style=="floating":
		for piece in commands.island.apron:
			var uvs:=PackedVector2Array()
			for point in piece.points:uvs.append(point-piece.cell)
			var surface: String=piece.id if field.is_empty() else _field_tile(field,Vector2i(piece.cell),art.seed)
			var tint:=Color(.66,.71,.64) if field.is_empty() else Color.WHITE
			_polygon_image(canvas,surface,piece.points,uvs,origin,cell,tint)
	elif art.perimeter:
		canvas.draw_rect(rect.grow(cell*.48),Color("E8DFC8"))
		for y in range(-1,height+1):
			for x in range(-1,width+1):
				if x>=0 and y>=0 and x<width and y<height:continue
				image(canvas,"ground/moss_%02d"%(Layout.noise(x,y,int(art.seed))%4),Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell),Color(.47,.54,.48,1))
	for tile in commands.floor:
		var tile_id:String=tile.id
		var paint: Dictionary=art.cells.get(Art.key(tile.cell),{})
		if commands.field_floor and not paint.has("material") and not paint.has("variant"):
			tile_id=_field_tile(field,tile.cell,art.seed)
		if not blend_shader and not commands.ferry.is_empty() and tile_id.begins_with("ground/cedar_") and commands.ferry.trails.has(tile.cell):
			tile_id=tile_id.replace("cedar","earth")
		image(canvas,tile_id,Rect2(origin+Vector2(tile.cell)*cell,Vector2.ONE*cell),Color("B9AE96") if tile_id.begins_with("ground/karesansui_") else Color.WHITE)
		if Layout.noise(tile.cell.x,tile.cell.y,int(art.seed))%53==7 and not commands.wet.has(tile.cell):
			var at: Vector2=origin+(Vector2(tile.cell)+Vector2(.4,.55))*cell
			canvas.draw_line(at,at+Vector2(.22,-.12)*cell,Color(.55,.58,.51,.24),maxf(1,cell*.01))

	if field.is_empty():
		if commands.ferry.is_empty():_sand_rakes(canvas,map_data,commands,origin,cell)
		_blend_ground(canvas,commands,origin,cell,blend_shader)
	_contact_shadows(canvas,map_data,commands,origin,cell)

func _draw_legacy_crossings(canvas: CanvasItem, map_data: Dictionary, commands: Dictionary, art: Dictionary, origin: Vector2, cell: float) -> void:
	for bridge in commands.bridges:
		var stone := not Layout.bridge_uses_wood(bridge.style, not commands.ferry.is_empty())
		if not commands.ferry.is_empty():
			Layout.Ferry.footbridge(canvas,origin+bridge.at*cell,cell,bridge.horizontal,bridge.span,stone)
		else:
			var extent:=Vector2((bridge.span+1)*cell,2*cell) if bridge.horizontal else Vector2(2*cell,(bridge.span+1)*cell)
			var id: String="bridges/"+("" if stone else "wood_")+("horizontal" if bridge.horizontal else "vertical")
			_bridge(canvas,id,Rect2(origin+bridge.at*cell-extent*.5,extent),bridge.horizontal,cell)
	for road in commands.causeways:
		if not commands.ferry.is_empty():
			Layout.Ferry.causeway(canvas, map_data, commands, road, origin, cell, art.cells)
			continue
		var axis:=Vector2.RIGHT if commands.causeways[road] else Vector2.DOWN
		var across:=Vector2(-axis.y,axis.x)
		for i in 5:
			var point:=Vector2(road)+Vector2(.5,.5)+axis*(i-2)*.29+across*(.105 if i%2 else -.082)
			var extent:=Vector2(.32,.19)*cell*(.85+.08*(i%3))
			image(canvas,"banks/flat_pebble",Rect2(origin+point*cell-extent*.5,extent),Color("c2b79c"))
	for stone in commands.stepping_stones:
		var at: Vector2=origin+stone.at*cell
		image(canvas,"banks/flat_pebble",Rect2(at-Vector2(.15,.09)*cell,Vector2(.30,.18)*cell),Color(.85,.84,.78))

func _field_tile(theme: String, cell: Vector2i, seed_value: int) -> String:
	var index:=posmod(cell.x+seed_value,4)+4*posmod(cell.y+(seed_value>>3),4)
	return "field/%s/soil_%d"%[theme,index]

func _sand_rakes(canvas: CanvasItem,map_data: Dictionary,commands: Dictionary,origin: Vector2,cell: float) -> void:
	for wet in commands.visual_wet:
		for direction in [Vector2i.LEFT,Vector2i.RIGHT]:
			var land: Vector2i=wet+direction
			if Art.terrain(map_data,land).is_empty() or commands.visual_wet.has(land):continue
			if Layout.material(map_data,land)!="karesansui":continue
			var at:=Vector2(wet)+Vector2(.5,.5)+Vector2(direction)*.5
			for ring in range(5):
				var radius:=.17+ring*.11;var arc:=PackedVector2Array()
				for i in range(25):
					var angle: float=-PI*.5+PI*i/24.0
					arc.append(origin+(at+Vector2(cos(angle)*direction.x,sin(angle))*radius)*cell)
				canvas.draw_polyline(arc,Color(.7686,.7255,.6392,.17),1.0,true)

func _zen_stones(canvas: CanvasItem,at: Vector2,cell: float) -> void:
	var moss:=PackedVector2Array()
	for i in range(20):
		var angle:=TAU*i/20.0
		var r:=1.0+.1*sin(angle*5)
		moss.append(at+Vector2(cos(angle)*.36,sin(angle)*.22)*cell*r)
	canvas.draw_colored_polygon(moss,Color("5C6B4E"))
	for spec in [[Vector2(-.16,.04),Vector2(.15,.12)],[Vector2(.04,-.03),Vector2(.19,.17)],[Vector2(.21,.08),Vector2(.12,.09)]]:
		var center: Vector2=at+spec[0]*cell;var radius: Vector2=spec[1]*cell
		_shadow(canvas,center+Vector2(0,.05)*cell,radius*Vector2(1.1,.55))
		var outline:=PackedVector2Array()
		for i in range(12):
			var angle:=TAU*i/12.0
			outline.append(center+Vector2(cos(angle),sin(angle))*radius)
		canvas.draw_colored_polygon(outline,Color("2B2E33"))
		var top:=PackedVector2Array()
		for point in outline:top.append(center+(point-center)*.82-Vector2(0,.03)*cell)
		canvas.draw_colored_polygon(top,Color("43484C"))

func _maple_leaf(canvas: CanvasItem,at: Vector2,cell: float,angle: float,cover: String) -> void:
	if cover=="petals":
		for offset in [Vector2(-.02,0),Vector2(.02,-.02),Vector2(0,.02)]:
			canvas.draw_circle(at+offset*cell,cell*.022,Color("C49C9A"))
		return
	var points:=PackedVector2Array()
	for p in [Vector2(-.12,.55),Vector2(-.5,.2),Vector2(-.36,-.02),Vector2(-.7,-.35),Vector2(-.22,-.25),Vector2(0,-.8),Vector2(.2,-.25),Vector2(.68,-.42),Vector2(.43,.03),Vector2(.5,.28),Vector2(.12,.55)]:
		points.append(at+p.rotated(sin(angle)*.5)*cell*.11)
	canvas.draw_colored_polygon(points,Color("8F1D21"))
	canvas.draw_line(at+Vector2(0,.035)*cell,at+Vector2(.018,.09)*cell,Color("5A4535"),1.0,true)

func _blend_ground(canvas: CanvasItem,commands: Dictionary,origin: Vector2,cell: float,blend_shader: bool=false) -> void:
	for seam in commands.transitions:
		var center: Vector2=origin+seam.at*cell
		var normal: Vector2=seam.normal;var tangent:=Vector2(-normal.y,normal.x)
		var n:=Layout.noise(roundi(seam.at.x*11),roundi(seam.at.y*13),771)
		if not blend_shader:
			# Soft, broad washes also connect the surfaces when effects are disabled.
			for side in [-1.0,1.0]:
				for band in range(2):
					var wash:=PackedVector2Array()
					for edge in [band,band+1]:
						for step in range(13):
							var t:=float(step)/12.0-.5
							if edge==band+1:t=-t
							var along: float=(seam.at+tangent*t).dot(tangent)
							var curve:=.12*sin(along*1.1)+.045*sin(along*2.9)
							wash.append(center+(tangent*t+normal*(curve+side*edge*.025))*cell)
					var tint:=Color("B3A58C") if side>0.0 else Color("6B5842")
					tint.a=.18*(1.0-float(band)/2.0)
					canvas.draw_colored_polygon(wash,tint)
		# A few irregular pebble groups, never a dashed straight boundary.
		if n%5!=0:continue
		for i in range(2):
			var shift: float=.14*sin(seam.at.y*1.1+seam.at.x*.9)
			var at: Vector2=center+(tangent*(i*.17-.09+float(n%9)/100.0)+normal*shift)*cell
			image(canvas,"banks/flat_pebble",Rect2(at-Vector2(.075,.043)*cell,Vector2(.15,.086)*cell),Color(.84,.81,.74,.55))

func _polygon_image(canvas: CanvasItem,id: String,points: PackedVector2Array,uvs: PackedVector2Array,origin: Vector2,cell: float,tint: Color,vertex_colors: PackedColorArray=PackedColorArray()) -> void:
	id=_scene_asset(id)
	var texture:=_texture(id)
	if texture==null:return
	var entry: Dictionary=_assets[id]
	var source: Array=entry.region
	var vertices:=PackedVector2Array();var coordinates:=PackedVector2Array()
	for i in range(points.size()):
		vertices.append(origin+points[i]*cell)
		var sample_uv:=uvs[i]
		coordinates.append((Vector2(source[0],source[1])+sample_uv*Vector2(source[2],source[3]))/texture.get_size())
	var material_tint:=tint
	if id.begins_with("island/") and vertices.size()==4:
		for indices in [[0,1,2],[0,2,3]]:
			var triangle:=PackedVector2Array([vertices[indices[0]],vertices[indices[1]],vertices[indices[2]]])
			if absf((triangle[1]-triangle[0]).cross(triangle[2]-triangle[0]))<.001:continue
			canvas.draw_primitive(triangle,PackedColorArray([material_tint,material_tint,material_tint]),PackedVector2Array([coordinates[indices[0]],coordinates[indices[1]],coordinates[indices[2]]]),texture)
	else:
		# Clipped aprons may contain subpixel slivers on very small boards.
		# Triangulate in cell coordinates, then skip invisible degenerate triangles.
		var triangles:=Geometry2D.triangulate_polygon(points)
		for offset in range(0,triangles.size(),3):
			var indices: Array=[triangles[offset],triangles[offset+1],triangles[offset+2]]
			var triangle:=PackedVector2Array([vertices[indices[0]],vertices[indices[1]],vertices[indices[2]]])
			if absf((triangle[1]-triangle[0]).cross(triangle[2]-triangle[0]))<.001:continue
			var colors:=PackedColorArray([material_tint,material_tint,material_tint])
			if not vertex_colors.is_empty():
				for j in 3:colors[j]=vertex_colors[indices[j]]
			canvas.draw_primitive(triangle,colors,PackedVector2Array([coordinates[indices[0]],coordinates[indices[1]],coordinates[indices[2]]]),texture)

## In the section atlas the first fifth folds onto the top of the island.
## Its last row and the first wall row meet at identical perimeter coordinates.
func _draw_section(canvas: CanvasItem, commands: Dictionary, rect: Rect2, cell: float, cap: bool, shader_depth: bool) -> void:
	var texture := _texture(commands.edge_texture)
	if texture == null:return
	var half_y := .5 / texture.get_height()
	var top := half_y if cap else .2 + half_y
	var base := .2 - half_y if cap else 1.0-half_y
	var project := Transform2D(0,Vector2.ONE*cell,0,rect.position)
	for piece in commands.edge_sections:
		var points: PackedVector2Array = piece.cap if cap else piece.wall
		if points.is_empty():continue
		var u := Vector2(piece.u0,piece.u1)
		var uv := PackedVector2Array([Vector2(u.x,top),Vector2(u.y,top),Vector2(u.y,base),Vector2(u.x,base)])
		var tint: Color = Color.WHITE if cap else piece.tint
		var foot := tint
		if not cap:foot.a = 0.0 if shader_depth else .28
		var colors := PackedColorArray([tint,tint,foot,foot])
		var vertices := project * points
		# Projected side faces can approach zero area at the bevel. Submit
		# triangles directly so a concave projection cannot drop the entire wall.
		for end in [2,3]:
			var prev: int = end-1
			if absf((vertices[prev]-vertices[0]).cross(vertices[end]-vertices[0])) < .001:continue
			canvas.draw_primitive(PackedVector2Array([vertices[0],vertices[prev],vertices[end]]),
				PackedColorArray([colors[0],colors[prev],colors[end]]),PackedVector2Array([uv[0],uv[prev],uv[end]]),texture)

## The mass shader reads waterfall UVs as continuous lip distance and vertical drop.
func _draw_falls(canvas: CanvasItem, falls: Array, rect: Rect2, cell: float, shader: bool) -> void:
	var project := Transform2D(0,Vector2.ONE*cell,0,rect.position)
	var head := Color(1,0,0,1) if shader else Color(.50,.63,.62,.84)
	var tail := head if shader else Color(.62,.70,.67,.14)
	for strip in falls:
		var points: PackedVector2Array = project * strip.points
		var u: Vector2 = strip.u
		var shoulder: PackedVector2Array = project * strip.shoulder
		canvas.draw_primitive(PackedVector2Array([points[0],points[1],shoulder[1],shoulder[0]]),
			PackedColorArray([head,head,head,head]),
			PackedVector2Array([Vector2(u.x,0),Vector2(u.y,0),Vector2(u.y,.3),Vector2(u.x,.3)]),null)
		canvas.draw_primitive(PackedVector2Array([shoulder[0],shoulder[1],points[2],points[3]]),
			PackedColorArray([head,head,tail,tail]),
			PackedVector2Array([Vector2(u.x,.3),Vector2(u.y,.3),Vector2(u.y,1),Vector2(u.x,1)]),null)

func _island_faces(canvas: CanvasItem,island: Dictionary,rect: Rect2,cell: float) -> void:
	for i in range(island.faces.size()):
		var face: Dictionary=island.faces[i]
		var points:=PackedVector2Array()
		for point in face.points:points.append(rect.position+point*cell)
		var shade:=float(Layout.noise(i/3,face.side,771)%4)/3.0
		var stone:=Color("2B2E33").lerp(Color("43484C"),.35+shade*.65)
		var bottom:=stone.darkened(.12);bottom.a=0.0
		for indices in [[0,1,2],[0,2,3]]:
			var tri:=PackedVector2Array([points[indices[0]],points[indices[1]],points[indices[2]]])
			if absf((tri[1]-tri[0]).cross(tri[2]-tri[0]))<.001:continue
			var colors:=PackedColorArray()
			for index in indices:colors.append(stone if index<2 else bottom)
			canvas.draw_polygon(tri,colors)

func _fortifications(canvas: CanvasItem,island: Dictionary,origin: Vector2,cell: float) -> void:
	for index in range(island.ropes.size()):
		var edge: Dictionary=island.ropes[index]
		var a: Vector2=origin+edge.a*cell;var b: Vector2=origin+edge.b*cell
		if index%3==1:
			for foot in [a,b]:
				canvas.draw_line(foot,foot-Vector2(0,.30)*cell,Color("463224"),maxf(2.0,cell*.055),true)
			canvas.draw_line(a-Vector2(0,.24)*cell,b-Vector2(0,.24)*cell,Color("5A4535"),maxf(2.0,cell*.045),true)
			canvas.draw_line(a-Vector2(0,.12)*cell,b-Vector2(0,.12)*cell,Color("A8967A"),maxf(1.0,cell*.025),true)
		else:
			var raised:=Vector2(0,-.16)*cell
			var face:=PackedVector2Array([a,b,b+raised,a+raised])
			canvas.draw_colored_polygon(face,Color("43484C"))
			canvas.draw_line(a+raised,b+raised,Color("A8967A"),maxf(1.0,cell*.045),true)
			var middle: Vector2=(a+b)*.5+raised*.5
			canvas.draw_line(middle-Vector2(0,.055)*cell,middle+Vector2(0,.065)*cell,Color("23211E"),1.0,true)

func _shadow(canvas: CanvasItem,at: Vector2,radius: Vector2) -> void:
	if minf(radius.x,radius.y)<.25:return
	for layer in range(10):
		var factor:=1.0-float(layer)*.07
		var points:=PackedVector2Array()
		for i in range(32):
			var angle:=TAU*i/32.0
			points.append(at+Vector2(cos(angle),sin(angle))*radius*factor)
		canvas.draw_colored_polygon(points,Color(.12,.10,.10,1.0-pow(.45,.1)))

func _contact_shadows(canvas: CanvasItem,map_data: Dictionary,commands: Dictionary,origin: Vector2,cell: float) -> void:
	for prop in commands.props+commands.fixtures:
		_shadow(canvas,origin+prop.at*cell,Vector2(.32,.12)*cell*float(prop.scale))
	if cached_settings(map_data).perimeter:
		for item in perimeter_items(map_data):
			if str(item.id).begins_with("ferry/") or str(item.id).begins_with("field/"):continue # Projected from the same geometry as the gear.
			var foot: Vector2=item.rect.position+Vector2(item.rect.size.x*.5,item.rect.size.y*.94)
			_shadow(canvas,origin+foot*cell,Vector2(item.rect.size.x*.38,.12)*cell)

func _draw_field_banks(canvas: CanvasItem,commands: Dictionary,origin: Vector2,cell: float) -> void:
	if commands.shore_bands.is_empty() and commands.road_banks.is_empty():return
	var id: String="field/"+commands.field_theme+"/bank"
	var texture:=_texture(id)
	if texture==null:return
	var region: Array=_assets[id].region
	var atlas_size:=texture.get_size()
	var uv_transform:=Transform2D(0,Vector2(region[2]-1,region[3]-1)/atlas_size,0,Vector2(region[0]+.5,region[1]+.5)/atlas_size)
	var projection:=Transform2D(0,Vector2.ONE*cell,0,origin)
	for band in commands.shore_bands + commands.road_banks:
		canvas.draw_polygon(projection*band.points,PackedColorArray([Color.WHITE]),uv_transform*band.uvs,texture)

func _river_banks(canvas: CanvasItem,commands: Dictionary,origin: Vector2,cell: float,open_shore: Rect2i) -> void:
	for wet in commands.visual_wet:
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if commands.visual_wet.has(wet+offset):continue
			if open_shore.has_area() and not open_shore.has_point(wet+offset):continue
			var edge:=Vector2(wet)+Vector2(.5,.5)+Vector2(offset)*.5
			var tangent:=Vector2(-offset.y,offset.x)
			var boundary:=PackedVector2Array()
			var shade:=PackedVector2Array()
			for i in 9:
				var point:=origin+Layout.river_point(edge+tangent*(float(i)/8.0-.5))*cell
				boundary.append(point)
				shade.append(point-Vector2(offset)*cell*.035+Vector2(0,.025)*cell)
			canvas.draw_polyline(shade,Color(.08,.20,.22,.26),maxf(1.0,cell*.09),true)
			canvas.draw_polyline(boundary,Color(.43,.48,.35,.65),maxf(1.0,cell*.035),true)
			var n:=Layout.noise(wet.x,wet.y,42+offset.x*3+offset.y)
			if n%3==0:continue
			for i in range(1+n%2):
				var along: float=float(n%71)/100.0-.35+i*.19
				var at:=origin+Layout.river_point(edge+tangent*along)*cell
				var extent:=Vector2(.19+float(n%11)/100.0,.12+float(n%5)/100.0)*cell
				canvas.draw_set_transform(at,sin(float(n+i))*.36)
				image(canvas,"banks/flat_pebble",Rect2(-extent*.5,extent),Color(.94,.96,.89))
				canvas.draw_set_transform(Vector2.ZERO)

func draw_marks(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,preparing: bool,mode: String,deploy_opacity: float=-1.0) -> void:
	var width:=int(map_data.get("width",0));var height:=int(map_data.get("height",0))
	if width<=0 or height<=0:return
	var cell:=rect.size.x/width;var origin:=rect.position
	var art:=cached_settings(map_data)
	var mark_fixed:=mode=="logic" or (Art.field_theme(art).is_empty() and not Art.is_marsh_island(art))
	for y in height:
		for x in width:
			if mark_fixed and Art.terrain(map_data,Vector2i(x,y))=="F":
				var tile:=Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell).grow(-cell*.13)
				canvas.draw_rect(tile,Color(.87,.72,.34,.6),false,maxf(1.0,cell*.025))
	# Deployment colors belong to explicit debug views; never frame factions in play.
	if mode=="overlay":_grid(canvas,rect,width,height,.07)

static func placement_marks(canvas: CanvasItem,tile: Rect2,allowed: bool) -> void:
	var color:=Color("8F1D21") if allowed else Color("A8967A")
	color.a=.62
	var length:=minf(tile.size.x*.20,12.0)
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var at: Vector2=tile.position+corner*tile.size
		var sign_x:=1.0 if corner.x<.5 else -1.0
		var sign_y:=1.0 if corner.y<.5 else -1.0
		var halo:=color;halo.a=.10
		canvas.draw_line(at,at+Vector2(length*sign_x,0),halo,4.0,true)
		canvas.draw_line(at,at+Vector2(0,length*sign_y),halo,4.0,true)
		canvas.draw_line(at,at+Vector2(length*sign_x,0),color,1.5,true)
		canvas.draw_line(at,at+Vector2(0,length*sign_y),color,1.5,true)


## 战前排兵布阵专属红区柔光与角标（零刺眼线框；拖动远程时鎏金高台柔光呼应，悬停目标格呈现落位/互换示意）。
static func draw_deployment_zone(canvas: CanvasItem, map_data: Dictionary, rect: Rect2, clock: float, dragging: bool, can_fixed: bool, hover_cell: Vector2i, hover_valid: bool, hover_swap: bool, occupied_cells: Dictionary) -> void:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if width <= 0 or height <= 0 or not rect.has_area():
		return
	var cell := rect.size.x / float(width)
	var origin := rect.position
	var pulse := 0.5 + 0.5 * sin(clock * 3.2)
	var pad := maxf(2.0, roundf(cell * 0.08))
	var tick := clampf(roundf(cell * 0.16), 4.0, 9.0)
	var px := maxf(1.0, roundf(cell / 36.0))
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			var code := deployment(map_data, c)
			if code != "1":
				continue
			var terrain := Art.terrain(map_data, c)
			var is_fixed := terrain == "F"
			var tile := Rect2(origin + Vector2(c) * cell, Vector2.ONE * cell)
			var inner := tile.grow(-pad)
			var is_hover := dragging and c == hover_cell
			var is_occ := occupied_cells.has(c)
			if is_fixed:
				# 远程专属高台：静止时以柔和鎏金点纹提示；拖起弓手/法师时呼吸金光呼应；拖近战时静默降饱和。
				var gold_a := (0.28 + 0.14 * pulse) if (dragging and can_fixed) else (0.06 if dragging else 0.16)
				canvas.draw_rect(inner, Color("e6b85c", gold_a))
				var rim_col := Color("f7d98b", 0.90 if (dragging and can_fixed) else (0.25 if dragging else 0.62))
				_draw_corner_ticks(canvas, inner, tick, px, rim_col)
				# 中心微型菱形高台矢标
				var ctr := tile.get_center().round()
				canvas.draw_rect(Rect2(ctr - Vector2(px * 2.0, px * 0.5), Vector2(px * 4.0, px)), rim_col)
				canvas.draw_rect(Rect2(ctr - Vector2(px * 0.5, px * 2.0), Vector2(px, px * 4.0)), rim_col)
			else:
				var base_a := (0.14 + 0.05 * pulse) if dragging else 0.09
				if is_occ:
					base_a += 0.04
				canvas.draw_rect(inner, Color("c4543d", base_a))
				var mark_col := Color("e4876e", 0.52 if dragging else 0.34)
				_draw_corner_ticks(canvas, inner, tick * 0.8, px, mark_col)
			if is_hover:
				if hover_valid:
					var hi_fill := Color("f7d683", 0.32) if hover_swap else Color("f3c974", 0.28)
					var hi_rim := Color("fff0be", 0.96)
					canvas.draw_rect(inner, hi_fill)
					_draw_corner_ticks(canvas, inner, tick * 1.15, px + 1.0, hi_rim)
					if hover_swap:
						# 互换双向轻矢指示
						var ctr := tile.get_center().round()
						canvas.draw_rect(Rect2(ctr + Vector2(-7, -3), Vector2(14, 2)), hi_rim)
						canvas.draw_rect(Rect2(ctr + Vector2(-7, 2), Vector2(14, 2)), hi_rim)
				else:
					canvas.draw_rect(inner, Color("a83628", 0.30))
					_draw_corner_ticks(canvas, inner, tick, px + 1.0, Color("f08c78", 0.86))


static func _draw_corner_ticks(canvas: CanvasItem, r: Rect2, length: float, width: float, color: Color) -> void:
	var p0 := r.position.round()
	var p1 := r.end.round()
	canvas.draw_rect(Rect2(p0, Vector2(length, width)), color)
	canvas.draw_rect(Rect2(p0, Vector2(width, length)), color)
	canvas.draw_rect(Rect2(Vector2(p1.x - length, p0.y), Vector2(length, width)), color)
	canvas.draw_rect(Rect2(Vector2(p1.x - width, p0.y), Vector2(width, length)), color)
	canvas.draw_rect(Rect2(Vector2(p0.x, p1.y - width), Vector2(length, width)), color)
	canvas.draw_rect(Rect2(Vector2(p0.x, p1.y - length), Vector2(width, length)), color)
	canvas.draw_rect(Rect2(Vector2(p1.x - length, p1.y - width), Vector2(length, width)), color)
	canvas.draw_rect(Rect2(Vector2(p1.x - width, p1.y - length), Vector2(width, length)), color)

func _bridge(canvas: CanvasItem,id: String,target: Rect2,horizontal: bool,cell: float) -> void:
	var texture:=_texture(id)
	if texture==null:return
	var source: Array=_assets[id].region
	var source_origin:=Vector2(source[0],source[1])
	var scale:=cell/64.0
	var axis:=Vector2.RIGHT if horizontal else Vector2.DOWN
	var across:=Vector2.DOWN if horizontal else Vector2.RIGHT
	var length:=target.size.x if horizontal else target.size.y
	# Abutments retain their pixel density; extend the bridge by repeating deck pixels.
	for end in [false,true]:
		var position:=target.position+axis*(length-48*scale if end else 0.0)
		var region_origin:=source_origin+axis*(144 if end else 0)
		canvas.draw_texture_rect_region(texture,Rect2(position,axis*48*scale+across*128*scale),Rect2(region_origin,axis*48+across*128))
	var cursor:=48*scale
	while cursor<length-48*scale-.001:
		var amount:=minf(96*scale,length-48*scale-cursor)
		canvas.draw_texture_rect_region(texture,Rect2(target.position+axis*cursor,axis*amount+across*128*scale),Rect2(source_origin+axis*48,axis*(amount/scale)+across*128))
		cursor+=amount

func perimeter_items(map_data: Dictionary) -> Array:
	var width:=int(map_data.width);var height:=int(map_data.height)
	var result:=[]
	var settings:=cached_settings(map_data)
	var scene: Dictionary=Art.Library.dressing_recipe(str(settings.dressing))
	var _seed:=int(settings.seed)
	# Compose a few named groups; manual segment overrides always take precedence.
	var groups:=[]
	var field:=Art.field_theme(settings)
	if not field.is_empty():
		var commands:=plan(map_data)
		if _cached_field_groups.is_empty():
			_cached_field_groups=_field_groups(map_data,settings,field,commands.visual_wet)
		groups=_cached_field_groups
	elif width>=5 and height>=4:
		groups=[
			["north",int(width*.5),"shrine_precinct",Vector2(6.95,-3.75),Vector2(1.7,3.6)],
			["north",0,"jinmaku_camp",Vector2(-1.18,-2.7),Vector2(3.4,2.55)],
			["north",width-1,"yagura_gate",Vector2(8.5,-4.15),Vector2(2.8,4.0)],
			["north",int(width*.5),"gate",Vector2(2.8,-4.6),Vector2(4.4,4.4)],
			["south",0,"maple",Vector2(-.85,height+.02),Vector2(1.8,1.65)],
			["south",width-1,"pine",Vector2(width-.5,height-.05),Vector2(1.6,1.8)],
			["north",1,"flag",Vector2(1.65,-1.7),Vector2(.8,1.55)],
			["north",width-2,"flag",Vector2(9.28,-1.7),Vector2(.8,1.55)]
		]
		# Keep the four architectural silhouettes in separate lateral slots.
		# Scale the complete precinct together on narrow boards, preserving gaps.
		var precinct_scale:=minf(1.0,(width+2.4)/12.4)
		for i in [0,1,2,3,6,7]:
			var position: Vector2=groups[i][3]
			groups[i][3]=Vector2(width*.5+(position.x-5.0)*precinct_scale,-.15+(position.y+.15)*precinct_scale)
			groups[i][4]*=precinct_scale
		if settings.dressing=="woodland":
			groups=[
				["north",0,"bamboo",Vector2(-.9,-2.65),Vector2(2.1,2.7)],
				["north",width-1,"pine",Vector2(width-1.25,-2.6),Vector2(2.0,2.65)],
				["south",0,"maple",Vector2(-1.0,height-.05),Vector2(1.65,2.15)],
				["south",width-1,"stone_basin",Vector2(width-.7,height+.1),Vector2(1.6,1.8)]]
		elif settings.dressing=="zen":
			groups=[
				["north",int(width*.5),"gate",Vector2(width*.5-1.55,-3.2),Vector2(3.1,3.1)],
				["north",0,"pine",Vector2(-.9,-2.5),Vector2(1.8,2.4)],
				["south",width-1,"stone_basin",Vector2(width-.7,height+.05),Vector2(1.6,1.75)],
				["south",0,"pine",Vector2(-1.05,height-.1),Vector2(1.65,2.2)]]
		elif settings.dressing=="fortress":
			groups = [groups[1], groups[4], groups[5], groups[6]]
		elif settings.dressing=="minimal":
			groups=[
				["north",0,"maple",Vector2(-1,-2.2),Vector2(1.6,2.15)],
				["south",width-1,"stone_basin",Vector2(width-.6,height+.1),Vector2(1.5,1.7)]]
		elif not scene.is_empty():
			var architecture: String=scene.props[0].id
			var nature: String=scene.props[1].id
			groups=[
				["north",0,architecture,Vector2(width*.18-1.4,-3.5),Vector2(2.8,3.5)],
				["north",width-1,nature,Vector2(width*.82-1.1,-2.75),Vector2(2.2,2.75)],
				["south",0,nature,Vector2(-1.05,height-.35),Vector2(1.7,2.125)],
				["south",width-1,"boulder",Vector2(width-.55,height-.25),Vector2(1.3,1.625)]]
	elif width>=2 and height>=2:
		var natural: String=scene.props[1].id if not scene.is_empty() else "pine"
		groups=[["north",0,natural,Vector2(-.8,-1.5),Vector2(1.0,1.25)]]

	if Art.is_marsh_island(settings):
		groups=[]
		var porch:Vector2=plan(map_data).ferry.porch
		if porch.x>=0:
			groups.append(_ferry_group("net_rack",porch))
			var best:=INF
			var trap_foot:=Vector2.ZERO
			var wet:Dictionary=plan(map_data).visual_wet
			for x in width:
				var cell:=Vector2i(x,0)
				if absf(x+.5-porch.x)<2.6 or not Layout.Ferry.usable(map_data,cell,wet):continue
				if settings.rim_overrides.has("north:%d"%x):continue
				var distance:=float(width*width+height*height)
				for channel:Vector2i in wet:distance=minf(distance,cell.distance_squared_to(channel))
				if distance<best:
					best=distance
					trap_foot=Vector2(x+.5,-.38)
			if best<INF:groups.append(_ferry_group("wicker_traps",trap_foot))
	var limit:=ceili(groups.size()*float(settings.decor_density))
	for group_index in range(limit):
		var group: Array=groups[group_index]
		var key: String=group[0]+":"+str(group[1])
		if settings.rim_overrides.has(key):continue
		var prop: String=group[2]
		if prop=="maple":prop=settings.rim_tree
		elif prop=="pine" and settings.rim_tree=="snow_pine":prop="snow_pine"
		var area:=Rect2(group[3],group[4])
		if prop in ["sakura","bamboo","snow_pine"]:
			var foot:=area.position+Vector2(area.size.x*.5,area.size.y)
			area.size=Vector2(area.size.x,area.size.x*1.25)
			area.position=foot-Vector2(area.size.x*.5,area.size.y)
		var id:="props/war_banner" if prop=="flag" else "perimeter/"+prop
		if prop.begins_with("ferry/") or prop.begins_with("field/"):id=prop
		if _assets.has(id):result.append({"id":id,"rect":area})
	for side in range(4):
		var length:=width if side<2 else height
		for offset in range(length):
			var name: String=["north","south","west","east"][side]+":"+str(offset)
			var override: String=settings.rim_overrides.get(name,"")
			if override.is_empty() or override=="none":continue
			var size:=Vector2(1.05,1.55)
			if override in ["sakura","bamboo","snow_pine","stone_basin"]:size=Vector2(1.6,2.0)
			var base:=Vector2(offset+.5-size.x*.5,-1.7)
			if side==1:base=Vector2(offset+.5-size.x*.5,height+.15)
			elif side==2:base=Vector2(-1.45,offset+.5-size.y*.5)
			elif side==3:base=Vector2(width+.35,offset+.5-size.y*.5)
			if _assets.has("perimeter/"+override):result.append({"id":"perimeter/"+override,"rect":Rect2(base,size)})
	return result

# Search real edge cells for support. Larger objects need dry neighbours too.
func _field_groups(map_data: Dictionary, settings: Dictionary, theme: String, wet: Dictionary) -> Array:
	var groups: Array=[]
	var width:=int(map_data.width)
	var height:=int(map_data.height)
	var used: Array[Vector2]=[]
	var mirrored:=Layout.noise(2,4,settings.seed)%2==1
	for spec in [["north","landmark",.24,1.45],["north","detail",.80,1.02],["south","verge",.21,1.12],["south","detail",.77,.92],["north","verge",.54,.93]]:
		var back: bool=spec[0]=="north"
		var row:=0 if back else height-1
		var target: float=width*(1.0-spec[2] if mirrored else spec[2])
		var best:=-1
		var score:=INF
		for x in width:
			var support:=Vector2i(x,row)
			if not Layout.Ferry.usable(map_data,support,wet) or settings.rim_overrides.has("%s:%d"%[spec[0],x]):continue
			if spec[1]=="landmark" and (width<3 or not Layout.Ferry.usable(map_data,support+Vector2i.LEFT,wet) or not Layout.Ferry.usable(map_data,support+Vector2i.RIGHT,wet)):continue
			var at:=Vector2(x+.5,-.43 if back else height+.88)
			var clear:=true
			for previous in used:
				if at.distance_to(previous)<(1.80 if spec[1]=="verge" else 2.6):clear=false
			var distance:=absf(x+.5-target)
			if back and spec[1]=="landmark" and theme in ["summer_grove","river_sanctuary"]:
				var to_bank:=INF
				for channel: Vector2i in wet:to_bank=minf(to_bank,support.distance_squared_to(channel))
				if theme=="summer_grove" and to_bank>4.0:continue
				if is_finite(to_bank):distance+=to_bank*3.0
			if clear and distance<score:
				score=distance
				best=x
		if best<0:continue
		var foot:=Vector2(best+.5,-.43 if back else height+.88)
		var id:="field/%s/%s"%[theme,spec[1]]
		var entry: Dictionary=_assets[id]
		var factor: float=spec[3]/48.0
		var anchor:=Vector2(entry.anchor[0],entry.anchor[1])*factor
		var extent:=Vector2(entry.size[0],entry.size[1])*factor
		groups.append([spec[0],best,id,foot-anchor,extent])
		used.append(foot)
	return groups

func _ferry_group(name_id: String, foot: Vector2) -> Array:
	var id:="ferry/"+name_id
	var entry:Dictionary=_assets[id]
	var anchor:=Vector2(entry.anchor[0],entry.anchor[1])/48.0
	var extent:=Vector2(entry.size[0],entry.size[1])/48.0
	return ["north",floori(foot.x),id,foot-anchor,extent]

func _perimeter(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,foliage: bool,encode_wind: bool=false,clock: float=0.0) -> void:
	var cell:=rect.size.x/int(map_data.width)
	for item in perimeter_items(map_data):
		if _is_foliage(item.id)!=foliage:continue
		var target:=Rect2(rect.position+item.rect.position*cell,item.rect.size*cell)
		if foliage and encode_wind:wind_image(canvas,item.id,target)
		else:
			var id: String=item.id
			if id.ends_with("/landmark"):
				var motion:=id.trim_suffix("landmark")+"motion_%d"%posmod(floori(clock*5.0),8)
				if _assets.has(motion):id=motion
			image(canvas,id,target)

static func _is_foliage(id: String) -> bool:
	return id in ["perimeter/pine","perimeter/maple","perimeter/sakura","perimeter/bamboo","perimeter/snow_pine","perimeter/shrub","props/reeds","props/shrub","props/war_banner","perimeter/reed_willow","perimeter/fungal_stone","perimeter/frost_cypress","perimeter/dead_cypress"]

static func _is_architecture(id: String) -> bool:
	return id in ["perimeter/gate","perimeter/shrine_precinct","perimeter/yagura_gate","perimeter/jinmaku_camp","perimeter/marsh_pavilion","perimeter/cave_watchhouse","perimeter/quartz_gate","perimeter/frost_guardhouse","perimeter/snow_pass_gate","perimeter/basalt_shrine","perimeter/ash_bastion","perimeter/river_pavilion"]

func _wind_anchored(canvas: CanvasItem,id: String,at: Vector2,cell: float,scale: float) -> void:
	if not _assets.has(id):return
	var entry: Dictionary=_assets[id]
	var anchor: Array=entry.get("anchor",[0,0]);var extent: Array=entry["size"]
	var factor:=cell/64.0*scale
	wind_image(canvas,id,Rect2(at-Vector2(anchor[0],anchor[1])*factor,Vector2(extent[0],extent[1])*factor))

func wind_image(canvas: CanvasItem,id: String,rect: Rect2) -> void:
	var texture:=_texture(id)
	if texture==null:return
	var r: Array=_assets[id].region
	var uv:=Rect2(Vector2(r[0],r[1])/texture.get_size(),Vector2(r[2],r[3])/texture.get_size())
	canvas.draw_polygon(PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]),
		PackedColorArray([Color(1,1,1,1),Color(1,1,1,1),Color(1,1,1,0),Color(1,1,1,0)]),
		PackedVector2Array([uv.position,uv.position+Vector2(uv.size.x,0),uv.end,uv.position+Vector2(0,uv.size.y)]),texture)

func _deployment(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,opacity: float) -> void:
	var width:=int(map_data.width);var height:=int(map_data.height)
	var cell:=rect.size.x/width
	for y in height:
		for x in width:
			var c:=Vector2i(x,y)
			var code:=deployment(map_data,c)
			if code!="1" and code!="2":continue
			var color:=Color("c76546") if code=="1" else Color("65a8cb")
			var tile:=Rect2(rect.position+Vector2(c)*cell,Vector2.ONE*cell)
			canvas.draw_rect(tile,Color(color,.12*opacity))
			if cell>12:
				var corner:=tile.position+Vector2(.18,.18)*cell
				if code=="1":
					canvas.draw_line(corner,corner+Vector2(cell*.12,0),color,1.0)
					canvas.draw_line(corner,corner+Vector2(0,cell*.12),color,1.0)
				else:
					canvas.draw_line(corner,corner+Vector2(cell*.06,cell*.1),color,1.0)
					canvas.draw_line(corner+Vector2(cell*.06,cell*.1),corner+Vector2(cell*.12,0),color,1.0)

static func deployment(map_data: Dictionary,cell: Vector2i) -> String:
	if Art.terrain(map_data,cell).is_empty() or Art.terrain(map_data,cell)=="#":return "0"
	var rows=map_data.get("deployment",[])
	if rows is Array and cell.y<rows.size() and rows[cell.y] is String and cell.x<rows[cell.y].length():return rows[cell.y][cell.x]
	return "0"

func _grid(canvas: CanvasItem,rect: Rect2,width: int,height: int,opacity: float) -> void:
	var cell:=rect.size.x/width
	# Preparation-only micro crosses, no continuous bright wireframe.
	for y in range(height+1):
		for x in range(width+1):
			var at:=rect.position+Vector2(x,y)*cell
			var ink:=Color(.24,.176,.133,minf(opacity,.25))
			canvas.draw_line(at-Vector2(2,0),at+Vector2(2,0),ink,1.0,true)
			canvas.draw_line(at-Vector2(0,2),at+Vector2(0,2),ink,1.0,true)
