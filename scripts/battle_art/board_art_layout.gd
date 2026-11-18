extends RefCounted
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const Island = preload("res://scripts/battle_art/board_art_island.gd")
const RIM := 1.8

static func fitted(view_size: Vector2, dims: Vector2i, perimeter: bool=true, zoom: float=1.0, pan: Vector2=Vector2.ZERO, floating: bool=true) -> Rect2:
	if dims.x<=0 or dims.y<=0: return Rect2()
	var margin:=Vector2(4.4,12.4) if perimeter and floating else Vector2.ONE*(RIM*2.0 if perimeter else .5)
	var available:=(view_size-Vector2(12,12)).max(Vector2.ONE)
	var side:=minf(available.x/(dims.x+margin.x),available.y/(dims.y+margin.y))*zoom
	var extent:=Vector2(dims)*side
	return Rect2((view_size-extent)*.5+pan+Vector2(0,side*.8 if perimeter and floating else 0.0),extent)

static func cell_at(rect: Rect2, dims: Vector2i, at: Vector2) -> Vector2i:
	if not rect.has_area() or not rect.has_point(at): return Vector2i(-1,-1)
	var cell := Vector2i(((at-rect.position)/(rect.size.x/dims.x)).floor())
	return cell if cell.x>=0 and cell.y>=0 and cell.x<dims.x and cell.y<dims.y else Vector2i(-1,-1)

static func noise(x: int,y: int,seed: int) -> int:
	var value: int=(x*73856093 ^ y*19349663 ^ seed*83492791)&0x7fffffff
	value=((value^(value>>13))*1274126177)&0x7fffffff
	return value^(value>>16)

static func material(map_data: Dictionary, cell: Vector2i) -> String:
	var art := Art.settings(map_data)
	return _material(art,cell,map_data)

static func _material(art: Dictionary,cell: Vector2i,map_data: Dictionary) -> String:
	var item: Dictionary=art.cells.get(Art.key(cell),{})
	if item.has("material"): return item.material
	if art.floor_style=="cedar": return "cedar"
	if art.floor_style=="slate": return "slate"
	if art.floor_style=="moss": return "moss"
	if art.floor_style=="wet_wood":return "cedar"
	if art.floor_style=="karst":return "moss"
	if art.floor_style=="basalt":return "slate"
	if art.floor_style=="ruins":return "reclaimed"
	var rows: Array=map_data.get("deployment",[])
	var zone:="0"
	if cell.y<rows.size() and cell.x<str(rows[cell.y]).length():zone=str(rows[cell.y])[cell.x]
	if zone=="1":return "cedar"
	if zone=="2":return "slate"
	return "karesansui"

static func build(map_data: Dictionary) -> Dictionary:
	var result := {"floor":[],"wet":{},"banks":[],"bridges":[],"props":[],"rim":[],"fixtures":[],"lights":[],"island":Island.build(map_data),"accents":[],"visual_wet":{},"auto_crossings":[],"transitions":[],"zen_features":[],"stepping_stones":[]}
	var art := Art.settings(map_data)
	result.season=art.season
	var seed := int(art.seed)
	var width := int(map_data.get("width",0));var height := int(map_data.get("height",0))
	for y in height:
		for x in width:
			var cell:=Vector2i(x,y)
			var kind:=_material(art,cell,map_data)
			var variation:=noise(x,y,seed)%(8 if kind=="stone" else 4)
			var override: Dictionary=art.cells.get(Art.key(cell),{})
			if override.has("variant"):variation=int(override.variant)
			result.floor.append({"id":"ground/%s_%02d"%[kind,variation],"cell":cell})

			if Art.terrain(map_data,cell)=="#": result.wet[cell]=true
			var item: Dictionary=art.cells.get(Art.key(cell),{})
			var decoration: String=item.get("decoration","none")
			if decoration!="none" and Art.terrain(map_data,cell)!="#": result.props.append({"id":"props/"+decoration,"at":Vector2(cell)+Vector2(.5,.72),"scale":.7})

	for bridge in art.bridges:
		if not bridge is Dictionary: continue
		var cells:=Art.bridge_cells(bridge)
		if cells.is_empty():continue
		var valid := true
		for cell in cells:
			if Art.terrain(map_data,cell)!=".":valid=false
		if not valid:continue
		for cell in cells:result.wet[cell]=true
		var horizontal: bool=bridge.get("direction","horizontal")=="horizontal"
		var id: String="bridges/"+("wood_" if bridge.get("style","stone")=="wood" else "")+("horizontal" if horizontal else "vertical")
		result.bridges.append({"id":id,"at":(Vector2(cells[0])+Vector2(cells[-1]))*.5+Vector2(.5,.5),"horizontal":horizontal,"span":cells.size()})
	result.visual_wet=result.wet.duplicate()
	# Only cover short, already-walkable gaps with art. Never edit terrain or navigation.
	for y in height:
		for x in width:
			var start:=Vector2i(x,y)
			if result.visual_wet.has(start) or Art.terrain(map_data,start)!=".":continue
			for axis in [Vector2i.DOWN,Vector2i.RIGHT]:
				if not result.wet.has(start-axis):continue
				var gap: Array[Vector2i]=[]
				var probe:=start
				while gap.size()<2 and Art.terrain(map_data,probe)=="." and not result.visual_wet.has(probe):
					gap.append(probe);probe+=axis
				if gap.is_empty() or not result.wet.has(probe):continue
				for cell in gap:
					result.visual_wet[cell]=true
					result.auto_crossings.append({"cell":cell,"horizontal":axis==Vector2i.DOWN})
				break
	var anchors: Array[Vector2]=[]
	for crossing in result.auto_crossings:
		var center:=Vector2(crossing.cell)+Vector2(.5,.5)
		anchors.append(center+Vector2(-.78,.32) if crossing.horizontal else center+Vector2(.32,-.78))
		anchors.append(center+Vector2(.78,-.2) if crossing.horizontal else center+Vector2(-.2,.78))
	var near_bank:=anchors.duplicate()
	anchors=[Vector2(.65,.45),Vector2(width-.6,height-.6)]
	if not near_bank.is_empty():anchors.insert(1,near_bank[0]);anchors.append(near_bank[mini(2,near_bank.size()-1)])
	var leaf_count:=mini(width*height-result.wet.size(),clampi(roundi(width*height*.16),12,18))
	var cluster_count:=mini(anchors.size(),maxi(1,ceili(leaf_count/4.0)))
	for i in range(leaf_count):
		var group:=i%cluster_count
		var within:=i/cluster_count
		var anchor: Vector2=anchors[group]
		var at:=anchor+Vector2(float(within)*.11-.16,float((within*3)%4)*.07-.1)
		at=at.clamp(Vector2(.2,.2),Vector2(width-.2,height-.2))
		if result.visual_wet.has(Vector2i(at.floor())):continue
		result.accents.append({"id":"props/maple_leaves","at":at,"scale":.27,"cluster":group})
	for tile in result.floor:
		if not tile.id.begins_with("ground/karesansui_") or result.visual_wet.has(tile.cell):continue
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var neighbor: Vector2i=tile.cell+direction
			var outside:=Art.terrain(map_data,neighbor).is_empty()
			if (outside and not art.perimeter) or result.visual_wet.has(neighbor):continue
			var material: String="cedar" if outside else _material(art,neighbor,map_data)
			if material=="karesansui":continue
			result.transitions.append({"at":Vector2(tile.cell)+Vector2(.5,.5)+Vector2(direction)*.5,"normal":Vector2(direction),"neighbor_material":material})

	if width>=6 and height>=5:
		var chosen:={}
		for target in [Vector2(width*.35,height*.22),Vector2(width*.60,height*.72)]:
			var best:=Vector2i(-1,-1);var distance:=INF
			for tile in result.floor:
				if not tile.id.begins_with("ground/karesansui_") or result.visual_wet.has(tile.cell) or chosen.has(tile.cell):continue
				var near_crossing:=false
				for crossing in result.auto_crossings:
					if Vector2(tile.cell-crossing.cell).length()<1.5:near_crossing=true
				if near_crossing:continue
				var d: float=(Vector2(tile.cell)+Vector2(.5,.5)).distance_squared_to(target)
				if d<distance:best=tile.cell;distance=d
			if best.x>=0:
				chosen[best]=true;result.zen_features.append({"cell":best,"at":Vector2(best)+Vector2(.5,.5)})
	for crossing in result.auto_crossings:
		var center:=Vector2(crossing.cell)+Vector2(.5,.5)
		var along:=Vector2.RIGHT if crossing.horizontal else Vector2.DOWN
		var across:=Vector2.DOWN if crossing.horizontal else Vector2.RIGHT
		for sign_value in [-1.0,1.0]:
			for i in range(3):
				var point: Vector2=center+along*sign_value*(.90+i*.25)+across*(.035 if i%2==0 else -.025)
				var cell:=Vector2i(point.floor())
				if not Art.terrain(map_data,cell).is_empty() and not result.visual_wet.has(cell):result.stepping_stones.append({"at":point,"variant":i})

	for cell in result.wet:
		for spec in [[Vector2i.LEFT,"east",Vector2(0,.5)],[Vector2i.RIGHT,"west",Vector2(1,.5)],[Vector2i.UP,"south",Vector2(.5,0)],[Vector2i.DOWN,"north",Vector2(.5,1)]]:
			if not result.wet.has(cell+spec[0]):result.banks.append({"id":"banks/"+spec[1],"at":Vector2(cell)+spec[2]})
	for y in range(1,height):
		for x in range(1,width):
			var adjacent: Array=[Vector2i(x-1,y-1),Vector2i(x,y-1),Vector2i(x-1,y),Vector2i(x,y)]
			var count:=0;var single_wet:=0;var single_land:=0
			for i in range(4):
				if result.wet.has(adjacent[i]):count+=1;single_wet=i
				else:single_land=i
			if count==1:result.banks.append({"id":"banks/concave_"+["se","sw","ne","nw"][single_wet],"at":Vector2(x,y)})
			elif count==3:result.banks.append({"id":"banks/convex_"+["nw","ne","sw","se"][single_land],"at":Vector2(x,y)})
	if art.perimeter:
		for x in width:
			result.rim.append({"id":"banks/north","at":Vector2(x+.5,0)})
			result.rim.append({"id":"banks/south","at":Vector2(x+.5,height)})
		for y in height:
			result.rim.append({"id":"banks/west","at":Vector2(0,y+.5)})
			result.rim.append({"id":"banks/east","at":Vector2(width,y+.5)})
		for spec in [["se",Vector2.ZERO],["sw",Vector2(width,0)],["ne",Vector2(0,height)],["nw",Vector2(width,height)]]:
			result.rim.append({"id":"banks/convex_"+spec[0],"at":spec[1]})
		var center:=width*.5
		var spread:=minf(1.15,width*.3)
		var points: Array[Vector2]=[Vector2(center-spread,-.10),Vector2(center+spread,-.10),Vector2(.65,height+1.22),Vector2(width-.65,height+.95)]
		if width<5 or height<4:points=[Vector2(center,-.10)]
		var seen:={}
		for point in points:
			if float(art.decor_density)<.1:continue
			if seen.has(point):continue
			seen[point]=true
			result.fixtures.append({"id":"props/stone_lantern","at":point,"scale":.55})
			result.lights.append(point-Vector2(0,.50))
	for prop in result.props:
		if prop.id=="props/stone_lantern":result.lights.push_front(prop.at-Vector2(0,.64))
	return result
