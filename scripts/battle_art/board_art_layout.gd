extends RefCounted
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const Island = preload("res://scripts/battle_art/board_art_island.gd")
const Ferry=preload("res://scripts/battle_art/marsh_ferry.gd")
const Crossings=preload("res://scripts/contracts/map_crossings.gd")
const Scatter=preload("res://scripts/battle_art/board_art_scatter.gd")
const Rivers=preload("res://scripts/battle_art/board_art_rivers.gd")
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

static func bridge_uses_wood(style: String, ferry: bool) -> bool:
	return style != "stone" and (not style.is_empty() or ferry)

static func _material(art: Dictionary,cell: Vector2i,map_data: Dictionary) -> String:
	var item: Dictionary=art.cells.get(Art.key(cell),{})
	if item.has("material"): return item.material
	if art.floor_style in ["cedar","sandstone"]: return art.floor_style
	if art.floor_style=="slate": return "slate"
	if art.floor_style in ["moss","turf"]: return "moss"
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

static func river_point(at: Vector2) -> Vector2:
	var shift:=.12*sin(at.y*.82)+.035*sin(at.y*2.0)
	return at+Vector2(shift+.055*sin(at.y*1.1)*cos(at.x*PI),0)

# Extend only open channels across the non-playable apron. Clip to the real island outline.
static func _mouths(wet: Dictionary,outline: PackedVector2Array,dims: Vector2i) -> Array:
	var result: Array=[]
	if outline.is_empty():return result
	for cell: Vector2i in wet:
		for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if Rect2i(Vector2i.ZERO,dims).has_point(cell+dir):continue
			for step in range(1,3):
				var extension:=Vector2(cell+dir*step)
				var points:=PackedVector2Array()
				for j in 5:points.append(river_point(extension+Vector2(0,j*.25)))
				for j in range(4,-1,-1):points.append(river_point(extension+Vector2(1,j*.25)))
				for clipped in Geometry2D.intersect_polygons(outline,points):
					var uvs:=PackedVector2Array()
					for p in clipped:uvs.append((p-extension).clamp(Vector2.ZERO,Vector2.ONE))
					result.append({"points":clipped,"uvs":uvs,"cell":cell,"dir":dir})
	return result

static func _deck(plan: Dictionary, cells: Array, horizontal: bool, style: String="") -> void:
	for cell in cells:plan.visual_wet[cell]=true
	plan.bridges.append({"cells":cells,"at":Vector2(.5,.5)+(Vector2(cells.front())+Vector2(cells.back()))*.5,
		"horizontal":horizontal,"span":cells.size(),"style":style})

static func _resolve_crossings(map_data: Dictionary, plan: Dictionary) -> void:
	plan.visual_wet=plan.wet.duplicate()
	var visual=map_data.get("visual",{})
	var painted=visual.get("bridges",[]) if visual is Dictionary else []
	var legacy: Array=painted if painted is Array else []
	if map_data.has("crossings"):
		var errors: Array[String]=[]
		for entry in Crossings.decode(map_data,errors):
			if entry.kind=="bridge":
				var style: String=""
				# Historical hand-painted materials may dress an exact source deck.
				for paint in legacy:
					if paint is Dictionary and (paint.get("direction")=="horizontal")==entry.horizontal and Art.bridge_cells(paint)==entry.cells:
						style=paint.get("style","")
						break
				_deck(plan,entry.cells,entry.horizontal,style)
			else:
				for cell in entry.cells:plan.causeways[cell]=entry.horizontal
		return
	# Preserve explicit deck geometry in historical map documents.
	if not legacy.is_empty():
		for bridge in legacy:
			if not bridge is Dictionary:continue
			var cells:=Art.bridge_cells(bridge)
			if cells.is_empty() or not cells.all(func(c):return Art.terrain(map_data,c)=="." and not plan.visual_wet.has(c)):continue
			_deck(plan,cells,bridge.get("direction","horizontal")=="horizontal",bridge.get("style","stone"))
		return
	if plan.wet.is_empty():return
	for tile in plan.floor:
		if Art.terrain(map_data,tile.cell)!=".":continue
		var axis:=Crossings.legacy_axis(map_data,tile.cell)
		if axis!=Vector2i.ZERO:_deck(plan,[tile.cell],axis==Vector2i.RIGHT)

# UVs run continuously along the bank in four-cell strips. Both lips follow
# the same displaced boundary as the water mesh, including on a bend.
static func _bank_band(wet: Vector2i, outward: Vector2i, seed: int) -> Dictionary:
	var normal := Vector2(outward)
	var tangent := Vector2.RIGHT if outward.y!=0 else Vector2.DOWN
	var center := Vector2(wet)+Vector2(.5,.5)+normal*.5
	var offset := posmod((wet.x if outward.y!=0 else wet.y)+seed,4)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for side in 2:
		for step in 5:
			var t := float(step if side==0 else 4-step)/4.0
			var edge := river_point(center+tangent*(t-.5))
			points.append(edge+normal*(-.23 if side==0 else .24))
			uvs.append(Vector2((offset+t)*.25,float(side)))
	return {"points":points,"uvs":uvs}

# Ground stamps are cached in map coordinates. Shore-only materials use the nearest
# exposed cell edge, and the same dry shore supplies launch points for sea spray.
static func _plan_scatter(map_data: Dictionary,art: Dictionary,result: Dictionary) -> void:
	result.ground_scatter=[]
	result.spray_banks=[]
	var cover: String=art.ground_cover
	if not Scatter.COVER.has(cover) and art.weather!="sea_spray":return
	var shore_only:=cover in ["tide_wrack","reed_litter"]
	for tile in result.floor:
		var cell: Vector2i=tile.cell
		if result.visual_wet.has(cell) or result.causeways.has(cell) or Art.terrain(map_data,cell)!=".":continue
		if art.cells.has(Art.key(cell)):continue
		var n:=noise(cell.x,cell.y,int(art.seed)+239)
		var normal:=Vector2i.ZERO
		for i in 4:
			var step: Vector2i=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][(i+n)%4]
			if result.wet.has(cell+step):
				normal=step
				break
		var middle:=Vector2(cell)+Vector2(.5,.5)
		if art.weather=="sea_spray" and normal!=Vector2i.ZERO:
			result.spray_banks.append(middle+Vector2(normal)*.5)
		if not Scatter.COVER.has(cover) or (shore_only and normal==Vector2i.ZERO):continue
		if n%100>=float(art.decor_density)*(72.0 if shore_only else 38.0):continue
		var offset:=Vector2((n>>8)%31-15,(n>>14)%31-15)/100.0
		if shore_only:offset+=Vector2(normal)*.20
		result.ground_scatter.append({"at":middle+offset,"vertical":shore_only and normal.x!=0,"mirror":bool(n&256),"scale":.84+.05*((n>>12)%8)})

# Store centres in map coordinates. Each module occupies a cell at the same pixel
# density, so a long bridge gains bays instead of stretching its first bay.
static func _field_crossings(map_data: Dictionary, plan: Dictionary, art: Dictionary) -> Array:
	var pieces: Array = []
	var ends: Array = []
	for bridge in plan.bridges:
		var axis := Vector2i.RIGHT if bridge.horizontal else Vector2i.DOWN
		var suffix := "h" if bridge.horizontal else "v"
		var material := str(bridge.style) + "_" if bridge.style in ["wood","stone"] else ""
		for i in bridge.cells.size():
			var pos := Vector2(bridge.cells[i]) + Vector2(.5,.5)
			pieces.append({"id": material + "deck_" + suffix + str(i % 2), "at": pos})
		ends.append({"cell":bridge.cells.front(), "out":-axis, "index":0, "bridge":true, "material":material})
		ends.append({"cell":bridge.cells.back(), "out":axis, "index":1, "bridge":true, "material":material})
	for road: Vector2i in plan.causeways:
		var axis := Vector2i.RIGHT if plan.causeways[road] else Vector2i.DOWN
		var suffix := "h" if plan.causeways[road] else "v"
		var variant := posmod(road.x * axis.x + road.y * axis.y + int(art.seed), 2)
		pieces.append({"id":"road_" + suffix + str(variant), "at":Vector2(road)+Vector2(.5,.5)})
		for i in 2:
			var out := axis if i else -axis
			if not plan.causeways.has(road + out):
				ends.append({"cell":road, "out":out, "index":i, "bridge":false})
		# Only the long sides adjacent to actual blocked water receive a wet lip.
		var normal := Vector2i(-axis.y, axis.x)
		for side: Vector2i in [normal, -normal]:
			var wet := road + side
			if plan.wet.has(wet):
				plan.road_banks.append(_bank_band(wet, -side, art.seed))
	for end in ends:
		var land: Vector2i = end.cell + end.out
		if Art.terrain(map_data,land) != "." or plan.visual_wet.has(land) or plan.causeways.has(land) or art.cells.has(Art.key(land)):
			continue
		var suffix := ("h" if end.out.x else "v") + str(end.index)
		pieces.append({"id":"approach_" + suffix, "at":Vector2(land)+Vector2(.5,.5)})
		if end.bridge:
			var seam := Vector2(land)+Vector2(.5,.5)-Vector2(end.out)*.5
			pieces.append({"id":str(end.material)+"foot_"+suffix, "at":seam})
	return pieces

static func build(map_data: Dictionary) -> Dictionary:
	var result := {"floor":[],"wet":{},"banks":[],"bridges":[],"props":[],"rim":[],"fixtures":[],"lights":[],"island":Island.build(map_data),"accents":[],"visual_wet":{},"causeways":{},"ferry":{},"transitions":[],"zen_features":[],"stepping_stones":[]}
	var art := Art.settings(map_data)
	var marsh:=Art.is_marsh_island(art)
	result.field_theme=Art.field_theme(art)
	result.stations=[]
	result.shore_details=[]
	result.shore_bands=[]
	result.road_banks=[]
	result.crossing_art=[]
	result.margin_details=[]
	result.field_floor=not result.field_theme.is_empty() and art.floor_style==Art.Library.recipe(art.theme).get("floor_style")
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

			if Art.terrain(map_data,cell)=="F":result.stations.append(cell)
			if Art.terrain(map_data,cell)=="#": result.wet[cell]=true
			var item: Dictionary=art.cells.get(Art.key(cell),{})
			var decoration: String=item.get("decoration","none")
			if decoration!="none" and Art.terrain(map_data,cell)!="#": result.props.append({"id":"props/"+decoration,"at":Vector2(cell)+Vector2(.5,.72),"scale":.7})

	_resolve_crossings(map_data,result)
	result.edge_sections = []
	result.edge_texture = ""
	if not result.island.faces.is_empty() and (marsh or not result.field_theme.is_empty()):
		result.edge_texture = "ferry/escarpment" if marsh else "field/%s/escarpment" % result.field_theme
		result.edge_sections = Island.edge_sections(result.island,result.visual_wet,Vector2i(width,height),seed,marsh)
	_plan_scatter(map_data,art,result)
	var dimensions := Vector2i(width,height)
	result.river = Rivers.build(result.visual_wet,dimensions)
	result.mouths = _mouths(result.visual_wet,result.island.outline,dimensions) if marsh or not result.field_theme.is_empty() else []
	result.falls = Rivers.falls(result.mouths,result.island.faces,result.river.outlets)
	if not result.field_theme.is_empty():
		result.crossing_art = _field_crossings(map_data, result, art)
		var bounds:=Rect2i(0,0,width,height)
		var reserved: Dictionary=result.causeways.duplicate()
		for bridge in result.bridges:
			for c in bridge.cells:reserved[c]=true
		for cell: Vector2i in result.wet:
			if reserved.has(cell):continue
			for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var land:=cell+dir
				if not bounds.has_point(land) or result.visual_wet.has(land) or reserved.has(land):continue
				if Art.terrain(map_data,land)=="F" or art.cells.has(Art.key(land)):continue
				result.shore_bands.append(_bank_band(cell,dir,seed))
				if art.decor_density<=0 or not Ferry.usable(map_data,land,result.visual_wet):continue
				var sample:=noise(land.x,land.y,seed+dir.x-dir.y)
				if sample%7>=roundi(2.0*float(art.decor_density)):continue
				var edge:=river_point(Vector2(cell)+Vector2(.5,.5)+Vector2(dir)*.53)
				result.shore_details.append({"at":edge,"scale":.32+.06*(sample%4)})
		# Low ground details stay outside authored positions. A single candidate per
		# 3x3 patch leaves the open fighting floor quiet even on a large map.
		for y in range(0,height,3):
			for x in range(0,width,3):
				var n:=noise(x,y,seed)
				var site:=Vector2i(x+n%3,y+(n/7)%3)
				if not bounds.has_point(site) or art.cells.has(Art.key(site)) or reserved.has(site):continue
				if Art.terrain(map_data,site)!=".":continue
				var fringe:=site.x<2 or site.y<2 or site.x>=width-2 or site.y>=height-2
				for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					if result.wet.has(site+step):fringe=true
				if n%101>=art.decor_density*(88. if fringe else 24.):continue
				result.margin_details.append({"at":Vector2(site)+Vector2(.5,.55),"variant":(n/19)%2,"scale":.9+(n%7)*.035})
	if marsh:result.ferry=Ferry.plan(map_data,result,art)
	var anchors: Array[Vector2]=[]
	for crossing in result.bridges:
		var center: Vector2=crossing.at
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
				if not tile.id.begins_with("ground/karesansui_") or result.visual_wet.has(tile.cell) or chosen.has(tile.cell) or result.stations.has(tile.cell) or result.causeways.has(tile.cell):continue
				var d: float=(Vector2(tile.cell)+Vector2(.5,.5)).distance_squared_to(target)
				if d<distance:best=tile.cell;distance=d
			if best.x>=0:
				chosen[best]=true;result.zen_features.append({"cell":best,"at":Vector2(best)+Vector2(.5,.5)})
	for crossing in result.bridges:
		var center: Vector2=crossing.at
		var along:=Vector2.RIGHT if crossing.horizontal else Vector2.DOWN
		var across:=Vector2.DOWN if crossing.horizontal else Vector2.RIGHT
		for sign_value in [-1.0,1.0]:
			for i in range(3):
				var point: Vector2=center+along*sign_value*(.40+crossing.span*.5+i*.25)+across*(.035 if i%2==0 else -.025)
				var cell:=Vector2i(point.floor())
				if Art.terrain(map_data,cell)=="." and not result.visual_wet.has(cell):result.stepping_stones.append({"at":point,"variant":i})

	for cell in result.visual_wet:
		for spec in [[Vector2i.LEFT,"east",Vector2(0,.5)],[Vector2i.RIGHT,"west",Vector2(1,.5)],[Vector2i.UP,"south",Vector2(.5,0)],[Vector2i.DOWN,"north",Vector2(.5,1)]]:
			if not result.visual_wet.has(cell+spec[0]):result.banks.append({"id":"banks/"+spec[1],"at":Vector2(cell)+spec[2]})
	for y in range(1,height):
		for x in range(1,width):
			var adjacent: Array=[Vector2i(x-1,y-1),Vector2i(x,y-1),Vector2i(x-1,y),Vector2i(x,y)]
			var count:=0;var single_wet:=0;var single_land:=0
			for i in range(4):
				if result.visual_wet.has(adjacent[i]):count+=1;single_wet=i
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
		if marsh:points.assign(result.ferry.lamps)
		elif not result.field_theme.is_empty():points.clear()
		for point in points:
			if float(art.decor_density)<.1:continue
			if seen.has(point):continue
			seen[point]=true
			result.fixtures.append({"id":"ferry/lamp" if marsh else "props/stone_lantern","at":point,"scale":64.0/48.0 if marsh else .55})
			result.lights.append(point-Vector2(0,.50))
	for prop in result.props:
		if prop.id=="props/stone_lantern":result.lights.push_front(prop.at-Vector2(0,.64))
	return result


## Builds per-cell bridge deck footing bands and adjacent bridgehead approach
## funnels matching the actual painted bridge deck pixels for each render mode
## (fieldwork stone/wood, marsh ferry arched wood/stone, or legacy fallback).
static func bridge_footing(plan: Dictionary, map_data: Dictionary = {}) -> Dictionary:
	var bridge_cells: Dictionary = {}
	var approaches: Dictionary = {}
	var bridges: Array = plan.get("bridges", [])
	if bridges.is_empty():
		return {"cells": bridge_cells, "approaches": approaches}
	var wet: Dictionary = plan.get("wet", {})
	var ferry_data: Dictionary = plan.get("ferry", {})
	var is_ferry := not ferry_data.is_empty()
	var is_field := not str(plan.get("field_theme", "")).is_empty()
	var core_bridge_cells: Dictionary = {}
	if map_data.has("crossings"):
		var errors: Array[String] = []
		for entry in Crossings.decode(map_data, errors):
			if entry.kind == "bridge":
				for c: Vector2i in entry.cells:
					core_bridge_cells[c] = true
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	var bounds := Rect2i(0, 0, width, height)

	for bridge: Dictionary in bridges:
		var cells: Array = bridge.get("cells", [])
		if cells.is_empty():
			continue
		var horizontal := bool(bridge.get("horizontal", true))
		var style := str(bridge.get("style", ""))
		var uses_wood := bridge_uses_wood(style, is_ferry)
		var deck_min := Crossings.BRIDGE_CORRIDOR_MIN
		var deck_max := Crossings.BRIDGE_CORRIDOR_MAX
		var arch_x := 0.0
		var arch_y := 0.0
		if is_ferry:
			if uses_wood:
				if horizontal:
					deck_min = 0.30
					deck_max = 0.64
					arch_y = -2.0 / 48.0
				else:
					deck_min = 0.44
					deck_max = 0.56
					arch_x = 2.0 / 48.0
			else:
				if horizontal:
					deck_min = 0.30
					deck_max = 0.66
				else:
					deck_min = 0.44
					deck_max = 0.56
		elif is_field:
			if horizontal:
				deck_min = 0.31
				deck_max = 0.62 if uses_wood else 0.60
			else:
				# Vertical bridges are crossed along Y while sprite stance spans X;
				# keep the pivot tightly centered on the painted vertical deck [0.25..0.68]
				# so both left and right boots stay planted on the planks.
				deck_min = 0.40
				deck_max = 0.52
		var first: Vector2i = cells.front()
		var _last: Vector2i = cells.back()
		var start_along := float(first.x if horizontal else first.y)
		var span := float(cells.size())
		var core_corridor := core_bridge_cells.has(first)
		for c: Vector2i in cells:
			bridge_cells[c] = {
				"horizontal": horizontal,
				"start_along": start_along,
				"span": span,
				"deck_min": deck_min,
				"deck_max": deck_max,
				"arch_x": arch_x,
				"arch_y": arch_y,
				"core_corridor": core_corridor,
			}

	for bridge: Dictionary in bridges:
		var cells: Array = bridge.get("cells", [])
		if cells.is_empty():
			continue
		var horizontal := bool(bridge.get("horizontal", true))
		var axis := Vector2i.RIGHT if horizontal else Vector2i.DOWN
		var first: Vector2i = cells.front()
		var last: Vector2i = cells.back()
		var sample: Dictionary = bridge_cells[first]
		for end_spec in [[first - axis, axis], [last + axis, -axis]]:
			var land: Vector2i = end_spec[0]
			var dir: Vector2i = end_spec[1]
			if bounds.has_area() and not bounds.has_point(land):
				continue
			if wet.has(land) or bridge_cells.has(land):
				continue
			if not map_data.is_empty() and Art.terrain(map_data, land) != ".":
				continue
			if not approaches.has(land):
				approaches[land] = []
			approaches[land].append({
				"dir": dir,
				"horizontal": horizontal,
				"deck_min": sample.deck_min,
				"deck_max": sample.deck_max,
				"core_corridor": sample.core_corridor,
			})
	return {"cells": bridge_cells, "approaches": approaches}
