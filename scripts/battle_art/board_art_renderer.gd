extends RefCounted
## Shared draw-only renderer. It never edits terrain, deployment, or simulation data.
const Layout = preload("res://scripts/battle_art/board_art_layout.gd")
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const MANIFEST := "res://assets/backgrounds/metadata/shrine_board/manifest.json"
var _assets: Dictionary = {}
var _textures: Dictionary = {}
var _signature := ""
var _plan: Dictionary = {}
var build_count := 0

func _init() -> void:
	if FileAccess.file_exists(MANIFEST):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
		if parsed is Dictionary: _assets=parsed.get("assets",{})
	var themes := "res://assets/backgrounds/metadata/map_themes/manifest.json"
	if FileAccess.file_exists(themes):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(themes))
		if parsed is Dictionary: _assets.merge(parsed.get("assets",{}),true)
	var expansion:="res://assets/backgrounds/metadata/map_themes/expansion.json"
	if FileAccess.file_exists(expansion):
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(expansion))
		if parsed is Dictionary:_assets.merge(parsed.get("assets",{}),true)

func background_id(map_data: Dictionary) -> String:
	var choice: String = Art.settings(map_data).background
	return "environment/washi_sky" if choice=="washi_fuji" else "environment/"+choice

func plan(map_data: Dictionary) -> Dictionary:
	var geometry:=map_data.duplicate(true)
	if geometry.get("visual",{}) is Dictionary and geometry.has("visual"):geometry.visual.erase("effects")
	var signature:=JSON.stringify(geometry)
	if signature!=_signature or _plan.is_empty():
		_signature=signature
		_plan=Layout.build(map_data)
		build_count+=1
	return _plan

func _texture(id: String) -> Texture2D:
	if not _assets.has(id):return null
	var path: String=_assets[id].atlas
	if not _textures.has(path):_textures[path]=load("res://"+path)
	return _textures[path] as Texture2D

func image(canvas: CanvasItem,id: String,rect: Rect2,tint: Color=Color.WHITE) -> void:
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
	var art:=Art.settings(map_data)
	var commands:=plan(map_data)
	if mode=="logic":
		for y in height:
			for x in width:
				var tile:=Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell)
				canvas.draw_rect(tile,Color("5b615e") if Art.terrain(map_data,Vector2i(x,y))=="#" else Color("35443c"))
		_deployment(canvas,map_data,rect,1.0)
		_grid(canvas,rect,width,height,.4)
		return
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
	var art:=Art.settings(map_data);var commands:=plan(map_data)
	if pass_name=="mass":
		if art.perimeter and art.edge_style=="floating":_island_faces(canvas,commands.island,rect,cell)
		return
	if pass_name=="water":
		for wet in commands.visual_wet:
			var points:=PackedVector2Array();var uvs:=PackedVector2Array()
			for i in 5:uvs.append(Vector2(0,float(i)/4.0))
			for i in range(4,-1,-1):uvs.append(Vector2(1,float(i)/4.0))
			for uv in uvs:points.append(_river_point(Vector2(wet)+uv))
			_polygon_image(canvas,"river/river_255_%d"%(int(clock*4.0)%4),points,uvs,origin,cell,Color.WHITE)
		return
	if pass_name=="foliage":
		for prop in commands.props:
			if _is_foliage(prop.id):
				if encode_wind:_wind_anchored(canvas,prop.id,origin+prop.at*cell,cell,prop.scale)
				else:anchored(canvas,prop.id,origin+prop.at*cell,cell,Color.WHITE,prop.scale)
		if art.perimeter:_perimeter(canvas,map_data,rect,true,encode_wind)
		return
	if pass_name=="solid":
		if art.perimeter and art.edge_style=="floating":
			_fortifications(canvas,commands.island,origin,cell)
		_river_banks(canvas,commands,origin,cell)
		if art.edge_style!="floating":
			for edge in commands.rim:anchored(canvas,edge.id,origin+edge.at*cell,cell,Color(.75,.80,.77,1))
		if art.season!="winter" and art.weather!="ash":
			for accent in commands.accents:_maple_leaf(canvas,origin+accent.at*cell,cell,accent.at.x+accent.at.y,art.season)
		for bridge in commands.bridges:
			var extent:=Vector2((bridge.span+1)*cell,2*cell) if bridge.horizontal else Vector2(2*cell,(bridge.span+1)*cell)
			_bridge(canvas,bridge.id,Rect2(origin+bridge.at*cell-extent*.5,extent),bool(bridge.horizontal),cell)
		for crossing in commands.auto_crossings:_flat_crossing(canvas,crossing,origin,cell)
		for stone in commands.stepping_stones:
			var at: Vector2=origin+stone.at*cell
			image(canvas,"banks/flat_pebble",Rect2(at-Vector2(.15,.09)*cell,Vector2(.30,.18)*cell),Color(.85,.84,.78))
		for feature in commands.zen_features:_zen_stones(canvas,origin+feature.at*cell,cell)
		for prop in commands.props:
			if not _is_foliage(prop.id):anchored(canvas,prop.id,origin+prop.at*cell,cell,Color.WHITE,prop.scale)
		if art.perimeter:_perimeter(canvas,map_data,rect,false)
		for fixture in commands.fixtures:anchored(canvas,fixture.id,origin+fixture.at*cell,cell,Color.WHITE,fixture.scale)
		return
	if art.perimeter and art.edge_style=="floating":
		for piece in commands.island.apron:
			var uvs:=PackedVector2Array()
			for point in piece.points:uvs.append(point-piece.cell)
			_polygon_image(canvas,piece.id,piece.points,uvs,origin,cell,Color(.66,.71,.64))
	elif art.perimeter:
		canvas.draw_rect(rect.grow(cell*.48),Color("E8DFC8"))
		for y in range(-1,height+1):
			for x in range(-1,width+1):
				if x>=0 and y>=0 and x<width and y<height:continue
				image(canvas,"ground/moss_%02d"%(Layout.noise(x,y,int(art.seed))%4),Rect2(origin+Vector2(x,y)*cell,Vector2.ONE*cell),Color(.47,.54,.48,1))
	for tile in commands.floor:
		image(canvas,tile.id,Rect2(origin+Vector2(tile.cell)*cell,Vector2.ONE*cell),Color("B9AE96") if tile.id.begins_with("ground/karesansui_") else Color.WHITE)
		if Layout.noise(tile.cell.x,tile.cell.y,int(art.seed))%53==7 and not commands.wet.has(tile.cell):
			var at: Vector2=origin+(Vector2(tile.cell)+Vector2(.4,.55))*cell
			canvas.draw_line(at,at+Vector2(.22,-.12)*cell,Color(.55,.58,.51,.24),maxf(1,cell*.01))

	_sand_rakes(canvas,map_data,commands,origin,cell)
	_blend_ground(canvas,commands,origin,cell,blend_shader)
	_contact_shadows(canvas,map_data,commands,origin,cell)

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

func _maple_leaf(canvas: CanvasItem,at: Vector2,cell: float,angle: float,season: String="autumn") -> void:
	if season=="spring":
		for offset in [Vector2(-.02,0),Vector2(.02,-.02),Vector2(0,.02)]:
			canvas.draw_circle(at+offset*cell,cell*.022,Color("C49C9A"))
		return
	if season=="summer":return
	var points:=PackedVector2Array()
	for p in [Vector2(-.12,.55),Vector2(-.5,.2),Vector2(-.36,-.02),Vector2(-.7,-.35),Vector2(-.22,-.25),Vector2(0,-.8),Vector2(.2,-.25),Vector2(.68,-.42),Vector2(.43,.03),Vector2(.5,.28),Vector2(.12,.55)]:
		points.append(at+p.rotated(sin(angle)*.5)*cell*.11)
	canvas.draw_colored_polygon(points,Color("8F1D21"))
	canvas.draw_line(at+Vector2(0,.035)*cell,at+Vector2(.018,.09)*cell,Color("5A4535"),1.0,true)

func _flat_crossing(canvas: CanvasItem,crossing: Dictionary,origin: Vector2,cell: float) -> void:
	var center: Vector2=origin+(Vector2(crossing.cell)+Vector2(.5,.5))*cell
	var along:=Vector2.RIGHT if crossing.horizontal else Vector2.DOWN
	var across:=Vector2.DOWN if crossing.horizontal else Vector2.RIGHT
	var asset: String="bridges/ishi_horizontal" if crossing.horizontal else "bridges/ishi_vertical"
	if _assets.has(asset):
		var extent:=Vector2(1.65,.98)*cell if crossing.horizontal else Vector2(.98,1.65)*cell
		image(canvas,asset,Rect2(center-extent*.5,extent))
		return
	# Low stone slabs, with an open water channel visible on both sides.
	for i in range(3):
		var at: Vector2=center+across*(float(i)-1.0)*cell*.18
		var half: Vector2=(along*.68+across*.075)*cell
		var points:=PackedVector2Array([at-half,at+along*.68*cell-across*.075*cell,at+half,at-along*.68*cell+across*.075*cell])
		var shadow:=PackedVector2Array()
		for point in points:shadow.append(point+Vector2(.03,.055)*cell)
		canvas.draw_colored_polygon(shadow,Color(.12,.10,.10,.28))
		canvas.draw_colored_polygon(points,Color("A99C83"))
		canvas.draw_line(points[0],points[1],Color("D8CEB9"),maxf(1,cell*.018),true)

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

func _polygon_image(canvas: CanvasItem,id: String,points: PackedVector2Array,uvs: PackedVector2Array,origin: Vector2,cell: float,tint: Color) -> void:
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
			canvas.draw_primitive(triangle,PackedColorArray([material_tint,material_tint,material_tint]),PackedVector2Array([coordinates[indices[0]],coordinates[indices[1]],coordinates[indices[2]]]),texture)

func _island_faces(canvas: CanvasItem,island: Dictionary,rect: Rect2,cell: float) -> void:
	# Broad adjoining facets share vertices; no granular cliff textures or hanging tips.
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
	if Art.settings(map_data).perimeter:
		for item in perimeter_items(map_data):
			var foot: Vector2=item.rect.position+Vector2(item.rect.size.x*.5,item.rect.size.y*.94)
			_shadow(canvas,origin+foot*cell,Vector2(item.rect.size.x*.38,.12)*cell)

static func _stream_shift(y: float) -> float:
	return .12*sin(y*.82)+.035*sin(y*2.0)

static func _river_point(at: Vector2) -> Vector2:
	return at+Vector2(_stream_shift(at.y)+.055*sin(at.y*1.1)*cos(at.x*PI),0)

func _river_banks(canvas: CanvasItem,commands: Dictionary,origin: Vector2,cell: float) -> void:
	for wet in commands.visual_wet:
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if commands.visual_wet.has(wet+offset):continue
			var edge:=Vector2(wet)+Vector2(.5,.5)+Vector2(offset)*.5
			var tangent:=Vector2(-offset.y,offset.x)
			var boundary:=PackedVector2Array()
			var shade:=PackedVector2Array()
			for i in 9:
				var point:=origin+_river_point(edge+tangent*(float(i)/8.0-.5))*cell
				boundary.append(point)
				shade.append(point-Vector2(offset)*cell*.035+Vector2(0,.025)*cell)
			canvas.draw_polyline(shade,Color(.08,.20,.22,.26),maxf(1.0,cell*.09),true)
			canvas.draw_polyline(boundary,Color(.43,.48,.35,.65),maxf(1.0,cell*.035),true)
			var n:=Layout.noise(wet.x,wet.y,42+offset.x*3+offset.y)
			if n%3==0:continue
			for i in range(1+n%2):
				var along: float=float(n%71)/100.0-.35+i*.19
				var at:=origin+_river_point(edge+tangent*along)*cell
				var extent:=Vector2(.19+float(n%11)/100.0,.12+float(n%5)/100.0)*cell
				canvas.draw_set_transform(at,sin(float(n+i))*.36)
				image(canvas,"banks/flat_pebble",Rect2(-extent*.5,extent),Color(.94,.96,.89))
				canvas.draw_set_transform(Vector2.ZERO)

func draw_marks(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,preparing: bool,mode: String,deploy_opacity: float=-1.0) -> void:
	var width:=int(map_data.get("width",0));var height:=int(map_data.get("height",0))
	if width<=0 or height<=0:return
	var cell:=rect.size.x/width;var origin:=rect.position
	for y in height:
		for x in width:
			if Art.terrain(map_data,Vector2i(x,y))=="F":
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
	var settings:=Art.settings(map_data)
	var scene: Dictionary=Art.Library.dressing_recipe(str(settings.dressing))
	var seed:=int(settings.seed)
	# Compose a few named groups; manual segment overrides always take precedence.
	var groups:=[]
	if width>=5 and height>=4:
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

	var limit:=ceili(groups.size()*float(settings.decor_density))
	for group_index in range(limit):
		var group: Array=groups[group_index]
		var key: String=group[0]+":"+str(group[1])
		if settings.rim_overrides.has(key):continue
		var prop: String=group[2]
		if prop=="maple":prop={"spring":"sakura","summer":"bamboo","autumn":"maple","winter":"snow_pine"}[settings.season]
		elif prop=="pine" and settings.season=="winter":prop="snow_pine"
		var area:=Rect2(group[3],group[4])
		if prop in ["sakura","bamboo","snow_pine"]:
			var foot:=area.position+Vector2(area.size.x*.5,area.size.y)
			area.size=Vector2(area.size.x,area.size.x*1.25)
			area.position=foot-Vector2(area.size.x*.5,area.size.y)
		result.append({"id":"props/war_banner" if prop=="flag" else "perimeter/"+prop,"rect":area})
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
			result.append({"id":"perimeter/"+override,"rect":Rect2(base,size)})
	return result

func _perimeter(canvas: CanvasItem,map_data: Dictionary,rect: Rect2,foliage: bool,encode_wind: bool=false) -> void:
	var cell:=rect.size.x/int(map_data.width)
	for item in perimeter_items(map_data):
		if _is_foliage(item.id)!=foliage:continue
		var target:=Rect2(rect.position+item.rect.position*cell,item.rect.size*cell)
		if foliage and encode_wind:wind_image(canvas,item.id,target)
		else:image(canvas,item.id,target)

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
