extends RefCounted
## Visual plan for the reed-marsh preset. All anchors are in board-cell coordinates.
const Art=preload("res://scripts/battle_art/board_art_config.gd")

static func usable(map_data: Dictionary, cell: Vector2i, wet: Dictionary) -> bool:
	return Art.terrain(map_data,cell)=="." and not wet.has(cell)

static func plan(map_data: Dictionary, commands: Dictionary, art: Dictionary) -> Dictionary:
	var size:=Vector2i(map_data.width,map_data.height)
	var waterfront: Dictionary=commands.visual_wet
	var result:={"porch":Vector2(-100,-100),"berth":{},"reeds":[],"stations":commands.stations,"banks":[],"rim_reeds":[],"trails":{},"lamps":[]}
	for road:Vector2i in commands.causeways:
		result.trails[road]=1.0
		var axis:=Vector2i.RIGHT if commands.causeways[road] else Vector2i.DOWN
		for direction in [-1,1]:
			for step in range(1,5):
				var at:Vector2i=road+axis*direction*step
				if not usable(map_data,at,commands.visual_wet):break
				result.trails[at]=maxf(result.trails.get(at,0.0),1.0-.07*step)
	var density:=float(art.decor_density)
	# The net rack needs three adjoining dry footings along the back edge.
	var best:=INF
	for x in range(1,size.x-1):
		var cell:=Vector2i(x,0)
		if not usable(map_data,cell,waterfront) or not usable(map_data,cell+Vector2i.LEFT,waterfront) or not usable(map_data,cell+Vector2i.RIGHT,waterfront):continue
		if art.rim_overrides.has("north:%d"%x):continue
		var nearest:=float(size.length_squared())
		for wet: Vector2i in waterfront:
			nearest=minf(nearest,float(cell.distance_squared_to(wet)))
		var score:=nearest+float(x)*.001
		if score<best:
			best=score
			result.porch=Vector2(x+.5,-.13)
	# Moor only at an open water mouth with a neighbouring dry cell for the pier.
	if size.x>=4 and size.y>=3 and density>0:
		for outward in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP]:
			var tangent:=Vector2i(outward.y,-outward.x)
			for wet: Vector2i in waterfront:
				if Rect2i(Vector2i.ZERO,size).has_point(wet+outward):continue
				for sign_value in [1,-1]:
					var bank: Vector2i=wet+tangent*sign_value
					if not usable(map_data,bank,waterfront):continue
					var side:String={Vector2i.DOWN:"south",Vector2i.UP:"north",Vector2i.LEFT:"west",Vector2i.RIGHT:"east"}[outward]
					var offset:=bank.x if outward.y else bank.y
					if art.rim_overrides.has("%s:%d"%[side,offset]):continue
					result.berth={"mouth":Vector2(wet)+Vector2(.5,.5)+Vector2(outward)*.5,"out":Vector2(outward),"bank":Vector2(tangent*sign_value)}
					break
				if not result.berth.is_empty():break
			if not result.berth.is_empty():break
	if density<.1:return result
	if result.porch.x>=0:
		result.lamps.append(result.porch+Vector2(1.12,-.04))
	if not result.berth.is_empty():
		var berth:Dictionary=result.berth
		result.lamps.append(berth.mouth+berth.bank*.98+berth.out*.35)
	# Two shallow foreground shelves. Find clear, dry ground; skip an occupied outlet.
	if size.x>=4 and size.y>=3:
		for side in [-1,1]:
			var best_score:=INF
			var foot:=Vector2.ZERO
			for i in range(size.x):
				if (i+.5-size.x*.5)*side<0:continue
				if not usable(map_data,Vector2i(i,size.y-1),waterfront):continue
				if art.rim_overrides.has("south:%d"%i):continue
				var at:=Vector2(i+.5,size.y+1.18)
				if not result.berth.is_empty() and at.distance_to(result.berth.mouth)<2.35:continue
				var score:=absf(i+.5-size.x*(.14 if side<0 else .84))
				if score<best_score:
					best_score=score
					foot=at
			if best_score<INF:result.banks.append({"foot":foot,"sedges":side<0})
	# Broader reed silhouettes belong on the apron; leave the bridges' playable banks low.
	if not waterfront.is_empty() and size.x>=4 and size.y>=3:
		for side in [-1,1]:
			var best_shore:=INF
			var shelf:=Vector2.ZERO
			for y in range(1,size.y-1):
				var x:=0 if side<0 else size.x-1
				if not usable(map_data,Vector2i(x,y),waterfront):continue
				if art.rim_overrides.has(("west:%d" if side<0 else "east:%d")%y):continue
				var at:=Vector2(-.43 if side<0 else size.x+.43,y+.5)
				if not result.berth.is_empty() and at.distance_to(result.berth.mouth)<1.65:continue
				var distance:=INF
				for wet:Vector2i in waterfront:
					distance=minf(distance,at.distance_squared_to(Vector2(wet)+Vector2(.5,.5)))
				var score:=distance+.25*absf(y-size.y*(.68 if side<0 else .24))
				if score<best_shore:
					best_shore=score
					shelf=at
			if best_shore<INF:
				result.rim_reeds.append({"at":shelf,"seed":int(art.seed)+side*11})
	# Reeds sit in the water at a solid bank and leave bridgeheads and stations open.
	var keep_clear: Array[Vector2]=[]
	for cell in commands.causeways:keep_clear.append(Vector2(cell)+Vector2(.5,.5))
	for bridge in commands.bridges:
		for i in int(bridge.span):
			var axis:=Vector2.RIGHT if bridge.horizontal else Vector2.DOWN
			keep_clear.append(bridge.at+axis*(i-(int(bridge.span)-1)*.5))
	for cell in result.stations:keep_clear.append(Vector2(cell)+Vector2(.5,.5))
	for wet: Vector2i in commands.wet:
		for normal in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if not usable(map_data,wet+normal,waterfront):continue
			var at:=Vector2(wet)+Vector2(.5,.5)+Vector2(normal)*.31
			if keep_clear.any(func(p):return p.distance_squared_to(at)<.79):continue
			var pattern:=absi(hash([wet,normal,int(art.seed)]))
			if pattern%100>int(100*density):continue
			if result.reeds.any(func(r):return r.at.distance_squared_to(at)<1.70):continue
			result.reeds.append({"at":at,"seed":pattern})
	return result

static func station(canvas: CanvasItem, center: Vector2, cell: float) -> void:
	canvas.draw_set_transform(center,0,Vector2.ONE*cell/48.0)
	canvas.draw_rect(Rect2(-20,-15,40,32),Color("453f34"))
	canvas.draw_rect(Rect2(-19,-15,38,28),Color("887e68"))
	for y in [-13,-4,5]:
		canvas.draw_rect(Rect2(-17,y,34,7),Color("a39678"))
	for x in [-18,13]:
		for y in [-14,8]:
			canvas.draw_rect(Rect2(x,y,5,5),Color("5f5c50"))
			canvas.draw_rect(Rect2(x+1,y,2,1),Color("d3bf96"))
	canvas.draw_polyline(PackedVector2Array([Vector2(-5,1),Vector2(0,-4),Vector2(5,1)]),Color("5a5546"),2)
	canvas.draw_rect(Rect2(-1,-5,2,2),Color("e7cb8a"))
	canvas.draw_set_transform(Vector2.ZERO)

static func reeds(canvas: CanvasItem, at: Vector2, cell: float, seed_value: int, wind: bool) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var scale:=cell/48.0
	for i in 17:
		var x:=rng.randi_range(-8,8)
		var root:=Vector2(x,rng.randi_range(-1,2))
		var tip:=root+Vector2(roundf(x*.92)+rng.randi_range(-5,4),-rng.randi_range(8,22))
		var elbow:=Vector2(roundf(lerpf(root.x,tip.x,.30)),roundf(lerpf(root.y,tip.y,.62)))
		var ink:=Color("626845").lerp(Color("bbb183"),rng.randf()*.86)
		var base:=Color(ink,0.0 if wind else 1.0)
		var half:=Color(ink,.46 if wind else 1.0)
		# Two triangles keep the blade curved while the foliage shader pins its root.
		var points:=PackedVector2Array([at+root*scale,at+(elbow+Vector2(1,-1))*scale,at+tip*scale,at+(elbow-Vector2(1,-1))*scale])
		canvas.draw_primitive(PackedVector2Array([points[0],points[1],points[3]]),PackedColorArray([base,half,half]),PackedVector2Array())
		canvas.draw_primitive(PackedVector2Array([points[3],points[1],points[2]]),PackedColorArray([half,half,ink]),PackedVector2Array())
		if i%4==0:
			var plume:=PackedVector2Array([at+(tip+Vector2(-1,0))*scale,at+(tip+Vector2(0,-5))*scale,at+(tip+Vector2(2,-3))*scale,at+(tip+Vector2(1,0))*scale])
			var straw:=Color("ac976d")
			canvas.draw_polygon(plume,PackedColorArray([ink,straw,straw,ink]))

static func landing(canvas: CanvasItem, berth: Dictionary, origin: Vector2, cell: float) -> void:
	var mouth: Vector2=berth.mouth
	var outward: Vector2=berth.out
	var bank: Vector2=berth.bank
	# Everything is drawn in a local frame: x towards the dry bank, y downstream.
	canvas.draw_set_transform_matrix(Transform2D(bank*cell/48.0,outward*cell/48.0,origin+mouth*cell))
	var hull:=PackedVector2Array([Vector2(-7,8),Vector2(-1,2),Vector2(4,6),Vector2(8,17),Vector2(8,36),Vector2(4,47),Vector2(0,52),Vector2(-6,46),Vector2(-10,34),Vector2(-10,20)])
	canvas.draw_colored_polygon(hull,Color("403b32"))
	var inside:=PackedVector2Array([Vector2(-5,12),Vector2(-1,6),Vector2(3,11),Vector2(6,21),Vector2(5,36),Vector2(0,47),Vector2(-5,39),Vector2(-7,29),Vector2(-7,19)])
	canvas.draw_colored_polygon(inside,Color("8e7659"))
	canvas.draw_polyline(PackedVector2Array([Vector2(-1,5),Vector2(-7,15),Vector2(-8,31),Vector2(-5,42),Vector2(0,49)]),Color("c6b18c"),1.8)
	for y in [17,33]:
		canvas.draw_rect(Rect2(-7,y,13,4),Color("574939"))
		canvas.draw_rect(Rect2(-7,y,13,2),Color("c3a783"))
	canvas.draw_line(Vector2(-5,34),Vector2(7,9),Color("534634"),1.7)
	canvas.draw_line(Vector2(6,12),Vector2(9,6),Color("bea17b"),2.8)
	for x in [17,40]:
		canvas.draw_rect(Rect2(x,31,4,6),Color("504937"))
	for i in 5:
		var board:=Rect2(14+(i%2),i*6,31-(i%2),6)
		canvas.draw_rect(board,Color("947c5b") if i%3 else Color("ac9775"))
		canvas.draw_line(board.position+Vector2(0,5),board.end-Vector2(0,1),Color("594b3b"),1)
	canvas.draw_rect(Rect2(14,30,32,3),Color("665640"))
	canvas.draw_polyline(PackedVector2Array([Vector2(0,7),Vector2(8,11),Vector2(18,8)]),Color("ceb994"),1.3)
	canvas.draw_rect(Rect2(17,4,4,7),Color("584734"))
	canvas.draw_rect(Rect2(17,4,4,2),Color("d2ba8b"))
	canvas.draw_set_transform(Vector2.ZERO)

static func footbridge(canvas: CanvasItem, center: Vector2, cell: float, horizontal: bool, span:=1, stone:=false) -> void:
	canvas.draw_set_transform(center,0 if horizontal else PI*.5,Vector2.ONE*cell/48.0)
	var half_length:=24*span+9
	if stone:
		canvas.draw_rect(Rect2(-half_length,-15,half_length*2,32),Color("645e4e"))
		for i in span+2:
			var length:=float(half_length*2)/(span+2)
			var slab:=Rect2(-half_length+i*length,-15,length-1,28)
			canvas.draw_rect(slab,Color("a49d85") if i%2 else Color("958f79"))
			canvas.draw_line(slab.position,slab.position+Vector2(slab.size.x,0),Color("c2baa0"),1.6)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	canvas.draw_rect(Rect2(-half_length,-14,half_length*2,31),Color("514b40"))
	var boards := ceili(half_length / 3.0)
	for i in boards:
		var x := -half_length + i * 6
		var length := mini(6, half_length - x)
		var lift := roundi(2 * sin(PI * i / (boards - 1)))
		var end_board := i < 2 or i >= boards - 2
		var top := -14 - lift + (1 if i % 5 == 2 else 0)
		var wood := Color("a18b68") if end_board else Color("82745e").lerp(Color("706657"), (i * 7 % 5) * .17)
		canvas.draw_rect(Rect2(x,top,length,28), wood.darkened(.11))
		canvas.draw_rect(Rect2(x,top,length-1,26 + i % 2), wood)
		canvas.draw_rect(Rect2(x,top,length-1,1), wood.lightened(.16))
		if end_board:
			canvas.draw_rect(Rect2(x+1,top+3,2,2),Color("564f42"))
			canvas.draw_rect(Rect2(x+1,top+23,2,1), Color("c4af85"))
		elif i % 3 == 1:
			canvas.draw_rect(Rect2(x+2,top+6+i%5,1,7),wood.darkened(.10))
	var rail := half_length - 3
	var posts: Array = [-rail, rail] if span == 1 else [-rail, 0, rail]
	for i in posts.size()-1:
		var left: float = posts[i]
		var right: float = posts[i+1]
		canvas.draw_polyline(PackedVector2Array([Vector2(left,-20),Vector2((left+right)*.5,-17),Vector2(right,-20)]),Color("968469"),1.5)
	for x in posts:
		canvas.draw_rect(Rect2(x,-23,3,13),Color("574b3b"))
		canvas.draw_rect(Rect2(x,-23,3,2),Color("beaa86"))
	canvas.draw_set_transform(Vector2.ZERO)

## A raised strip of trampled silt. Local +Y always points to the right of the crossing axis.
static func causeway(canvas: CanvasItem, map_data: Dictionary, commands: Dictionary, road: Vector2i, origin: Vector2, cell: float, paint: Dictionary) -> void:
	var horizontal: bool = commands.causeways[road]
	var axis := Vector2i.RIGHT if horizontal else Vector2i.DOWN
	var across := Vector2i(-axis.y, axis.x)
	var center := origin + (Vector2(road) + Vector2(.5,.5)) * cell
	canvas.draw_set_transform(center, 0 if horizontal else PI*.5, Vector2.ONE * cell/48.0)
	for side: int in [-1, 1]:
		var next := road + axis * side
		var approach: bool = usable(map_data, next, commands.visual_wet) and not commands.causeways.has(next) and not commands.stations.has(next) and not paint.has(Art.key(next))
		var end := 40 if approach else 24
		# Shared cell boundaries have identical widths. A bank approach feathers out.
		var lip := 5 if approach else 11
		var points := PackedVector2Array([Vector2(0,-12),Vector2(side*17,-11),Vector2(side*end,-lip),Vector2(side*end,lip),Vector2(side*15,12),Vector2(0,11)])
		canvas.draw_colored_polygon(points, Color("8e7a57",.43))
		# Short broken marks let the underlying earth grain run through the path.
		var grain := posmod(road.x * 13 + road.y * 7 + side, 5)
		for i in 5:
			var x := 2 + i * (end-8) / 5
			var y := posmod(i * 7 + grain, 13) - 6
			var start := Vector2(side*x, y)
			canvas.draw_rect(Rect2(start, Vector2(3 + (i+grain)%4, 1)), Color("665b48", .48))
			if i % 2 == 0:
				canvas.draw_rect(Rect2(start+Vector2(1,-1), Vector2(3,1)), Color("c4ae89", .50))
		if approach:
			canvas.draw_line(Vector2(side*23,-8),Vector2(side*28,-9),Color("c1a778",.68),1.3)
		if commands.visual_wet.has(road + across * side):
			canvas.draw_polyline(PackedVector2Array([Vector2(-23,side*19),Vector2(-12,side*20),Vector2(-8,side*19),Vector2(8,side*21),Vector2(22,side*20)]),Color("485347",.83),2.5)
			canvas.draw_line(Vector2(-13,side*19),Vector2(-6,side*18),Color("a9af86",.70),1)
			canvas.draw_line(Vector2(8,side*19),Vector2(12,side*15),Color("968a64",.84),1.2)
	canvas.draw_set_transform(Vector2.ZERO)


## Near railing belongs in front of the feet at a horizontal crossing.
static func near_rail(canvas: CanvasItem, center: Vector2, cell: float, span: int, opacity: float, light := Color.BLACK) -> void:
	var scale := cell / 48.0
	var end := (24.0 * span + 6.0) * scale
	var left := center + Vector2(-end, 11.0 * scale)
	var right := center + Vector2(end, 11.0 * scale)
	canvas.draw_line(left, right, Color(Color("#56473a") + light * .42, opacity), 3.0 * scale)
	canvas.draw_line(left - Vector2(0,scale), right - Vector2(0,scale), Color(Color("#a99270") + light * .42, opacity), scale)
	for post: Vector2 in [left,right]:
		canvas.draw_rect(Rect2(post - Vector2(1.0,4.0)*scale,Vector2(3.0,10.0)*scale),Color(Color("#655344") + light * .42, opacity))


static func near_reeds(canvas: CanvasItem, foot: Vector2, cell: float, seed_value: int, opacity: float, light := Color.BLACK) -> void:
	var scale := cell / 48.0
	for i in 5:
		var stem := foot + Vector2(i * 3 - 6, 0) * scale
		var height := (7 + posmod(seed_value + i * 7, 7)) * scale
		var tip := stem + Vector2((i - 2.0) * 2.0 * scale,-height)
		var pigment := Color("#677152") if i % 2 else Color("#989376")
		canvas.draw_line(stem, tip, Color(pigment + light * .42, opacity), maxf(1.0,1.4*scale))
		if i % 2 == 0:
			canvas.draw_rect(Rect2(tip-Vector2(scale,2.0*scale),Vector2(2.0,3.0)*scale),Color(Color("#b5a074") + light * .42, opacity))
