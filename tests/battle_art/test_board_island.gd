extends SceneTree
const Island=preload("res://scripts/battle_art/board_art_island.gd")
const Layout=preload("res://scripts/battle_art/board_art_layout.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Documents=preload("res://tools/battle_lab/scripts/map_documents.gd")
var checks:=0
var failures:=0
func check(value: bool,message: String) -> void:
	checks+=1
	if value:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:_run.call_deferred()
func _run() -> void:
	_test_preview_camera()
	for dims in [Vector2i(1,1),Vector2i(10,8),Vector2i(24,6),Vector2i(6,24),Vector2i(32,32)]:
		var document:=Examples.document(dims.x,dims.y,"none")
		var original:=document.duplicate(true)
		var island:=Island.build(document.map)
		check(island.roots.is_empty(),"clean stone mass has no hanging root clutter: "+str(dims))
		var taper:=true
		for face in island.faces:
			if face.side==4:
				taper=taper and absf(face.points[2].x-face.points[3].x)<absf(face.points[1].x-face.points[0].x)
		check(taper,"monolithic front facets taper inward without teeth: "+str(dims))
		check(document==original,"island preserves map data: "+str(dims))
		check(island==Island.build(document.map),"stable seed reproduces island: "+str(dims))
		check(not island.apron.is_empty() and island.faces.size()==island.outline.size(),"complete apron and closed edge ring: "+str(dims))
		var continuous:=true;var outside:=true;var area:=0.0
		for i in range(island.faces.size()):
			var a: PackedVector2Array=island.faces[i].points
			var b: PackedVector2Array=island.faces[(i+1)%island.faces.size()].points
			continuous=continuous and a[1].is_equal_approx(b[0]) and a[2].is_equal_approx(b[3])
		for piece in island.apron:
			outside=outside and (piece.cell.x<0 or piece.cell.x>=dims.x or piece.cell.y<0 or piece.cell.y>=dims.y)
			var polygon: PackedVector2Array=piece.points
			for j in range(polygon.size()):area+=polygon[j].cross(polygon[(j+1)%polygon.size()])*.5
		check(continuous,"adjacent faces share both attachment and depth endpoints: "+str(dims))
		check(outside and absf(area)>1,"clipped apron never replaces battle tiles: "+str(dims))
		var view:=Vector2(960,720);var rect:=Layout.fitted(view,dims)
		var cell: float=rect.size.x/dims.x;var fits:=true
		for face in island.faces:
			for point in face.points:
				var pixel: Vector2=rect.position+point*cell
				fits=fits and Rect2(Vector2.ZERO,view).has_point(pixel)
		check(fits,"auto fit reserves the entire cliff underside: "+str(dims))
		var changed:=document.duplicate(true);changed.map.visual.seed+=1
		check(Island.build(changed.map)!=island,"seed changes silhouette or rock variants: "+str(dims))
	var document:=Examples.expedition_map("pass")
	var before:=Layout.build(document.map)
	check(before.island.fragments.is_empty() and not before.island.ropes.is_empty(),"paper perimeter stays free of floating debris while sacred boundary remains")
	check(before.accents.size()>=12 and before.accents.size()<=18,"normal battle map carries twelve to eighteen maple accents")
	var zoned:=Examples.document(9,8,"none")
	check(Layout.material(zoned.map,Vector2i(0,2))=="cedar","player zone uses Hinoki wood")
	check(Layout.material(zoned.map,Vector2i(4,2))=="karesansui","neutral zone uses raked sand")
	check(Layout.material(zoned.map,Vector2i(8,2))=="slate","enemy zone uses scorched warm slate")
	check(before.bridges.size()==1 and before.causeways.size()==1,"both map-authored gaps keep their roles in the default dressing")
	check(before.visual_wet.has(Vector2i(4,2)) and not before.visual_wet.has(Vector2i(4,5)),"stream shading continues under the bridge, the causeway stays dry")
	check(not before.wet.has(Vector2i(4,2)) and document.map.terrain[2][4]==".","art-only water never turns a passable bridge into blocked terrain")
	var cluster_sizes: Dictionary={}
	for accent in before.accents:cluster_sizes[accent.cluster]=int(cluster_sizes.get(accent.cluster,0))+1
	var grouped:=true
	for amount in cluster_sizes.values():grouped=grouped and amount>=3 and amount<=4
	check(grouped,"maple leaves form groups of three or four")
	check(not before.transitions.is_empty(),"sand borders carry pebbles and rake-spill transition commands")
	var long_gap:=Examples.document(6,8,"none")
	long_gap.map.terrain[0]="...#..";long_gap.map.terrain[4]="...#.."
	check(Layout.build(long_gap.map).bridges.is_empty(),"unrelated river sections across long land gaps stay separate")
	check(before.zen_features.size()>=1 and before.zen_features.size()<=2,"sand contains one or two restrained Zen stone clusters")
	check(before.stepping_stones.size()>0,"bridgeheads extend into natural stepping stones")
	for feature in before.zen_features:check(not before.visual_wet.has(feature.cell),"Zen stones stay on dry sand")
	var clean:=true
	for floor_piece in before.floor:
		clean=clean and (floor_piece.id.begins_with("ground/slate_") or floor_piece.id.begins_with("ground/cedar_") or floor_piece.id.begins_with("ground/karesansui_"))
	check(clean,"automatic combat floor uses quiet Japanese zone materials")
	check(float(before.accents.size())/before.floor.size()<.2,"central decoration density stays below twenty percent")
	var cedar:=document.duplicate(true)
	cedar.map.visual.cells["0,0"]={"material":"cedar","variant":2,"locked":true}
	check(Art.validate(cedar.map).is_empty() and Layout.build(cedar.map).floor[0].id=="ground/cedar_02","locked cedar selection validates and retains its exact variant")
	var renderer=preload("res://scripts/battle_art/board_art_renderer.gd").new()
	var _groups: Array=renderer.perimeter_items(document.map)
	document.map.visual.edge_style="garden"
	check(Island.build(document.map).faces.is_empty(),"garden style omits cliff modules")
	check(Layout.build(document.map).wet==before.wet,"style switch preserves exact river topology")
	document.map.visual.edge_style="floating";document.map.visual.perimeter=false
	check(Island.build(document.map).faces.is_empty(),"perimeter switch hides the island shell")
	document.map.visual.perimeter=true;document.map.visual.edge_style="bad"
	check(not Art.validate(document.map).is_empty(),"unknown edge styles are rejected")
	document.map.visual.edge_style="floating"
	var path:="user://board_island_test.json"
	check(Documents.save_file(path,document).is_empty(),"save island style in map JSON")
	check(Documents.load_file(path).data.map.visual.edge_style=="floating","island style survives JSON round trip")
	DirAccess.remove_absolute(path)
	_test_ferry()
	print("RESULT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func _test_preview_camera() -> void:
	var board:=preload("res://tools/battle_lab/ui/board.gd").new()
	root.add_child(board)
	for dims: Vector2i in [Vector2i(6,5),Vector2i(10,8),Vector2i(24,24),Vector2i(32,6),Vector2i(6,32)]:
		var map: Dictionary=Examples.document(dims.x,dims.y,"bends").map
		map.visual={"theme":"art_shingle_inlet"}
		board.set_view(map,{},[],false,"")
		for view: Vector2 in [Vector2(1068,619),Vector2(600,800)]:
			board.size=view
			board.fit_art_camera()
			var grid:=board.grid_geometry()
			var side:=grid.size.x/dims.x
			var world:=Rect2(-grid.position/side,view/side)
			var complete:=true
			for face in board._art.plan(map).island.faces:
				for point in face.points:complete=complete and world.has_point(point)
			for item in board._art.perimeter_items(map):
				complete=complete and world.encloses(item.rect)
			check(complete,"full-island camera fits cliffs and scenery: %s in %s"%[dims,view])
			check(is_equal_approx(side,grid.size.y/dims.y) and board.cell_at_local(grid.end-Vector2.ONE*side*.5)==dims-Vector2i.ONE,"fitted map keeps square cells and correct picking")
	board.free()

func _test_ferry() -> void:
	var doc:=Examples.expedition_map("pass")
	doc.map.visual=Art.Library.preset("reed_marsh")
	var renderer:=preload("res://scripts/battle_art/board_art_renderer.gd").new()
	var gear:=renderer.perimeter_items(doc.map)
	var ids:=gear.map(func(item):return item.id)
	check(ids==["ferry/net_rack","ferry/wicker_traps"],"fourth-stage banks use projected fishing gear")
	check(renderer.background_id(doc.map)=="ferry/backwater","reed ferry uses its generated tidal flats")
	for id in ids:
		check(renderer._texture(id)!=null,"generated gear atlas resolves for "+id)
	renderer.plan(doc.map)
	check(renderer._scene_asset("ground/cedar_03")=="ferry/cedar_03" and renderer._scene_asset("banks/flat_pebble")=="ferry/pebble","wet timber and bank stones use the ferry palette")
	var shrine:Dictionary=doc.map.duplicate(true)
	shrine.visual=Art.Library.preset("spring_shrine")
	renderer.plan(shrine)
	check(renderer._scene_asset("ground/cedar_03")=="ground/cedar_03","switching themes restores the authored shrine materials")
	var original:Dictionary=doc.map.duplicate(true)
	var plan:=Layout.build(doc.map)
	check(plan.bridges.size()==1 and plan.bridges[0].cells[0]==Vector2i(4,2) and plan.bridges[0].horizontal,"actual pass has a transverse timber crossing at its upper cut")
	check(plan.causeways.has(Vector2i(4,5)) and not plan.visual_wet.has(Vector2i(4,5)),"lower cut is a dry causeway")
	check(plan.ferry.stations.is_empty() and original==doc.map,"stage four art adds no fixed cells and leaves map data untouched")
	for rows in [
		["........","........","########","........","........"],
		["....F...","........","##.#####","........","........"],
		["........","..###...","..#.#...","..###...","........"],
		["........","...#....","..###...","...#....","...#...."],
		["........","........","..#.#...","........","........"],
		["........","........","........","........","........"],
		["F"]]:
		var map_data:Dictionary=Examples.document(rows[0].length(),rows.size(),"none").map
		map_data.terrain=rows.duplicate()
		map_data.visual=Art.Library.preset("reed_marsh")
		var copy:Dictionary=map_data.duplicate(true)
		var actual:=Layout.build(map_data)
		check(map_data==copy and actual==Layout.build(map_data),"layout and seed are stable for "+str(rows))
		for y in rows.size():
			for x in rows[y].length():
				var at:=Vector2i(x,y)
				check(actual.wet.has(at)==(rows[y][x]=="#") and actual.ferry.stations.has(at)==(rows[y][x]=="F"),"water and emplacements follow the input cell "+str(at))
		if rows[0]=="....F...":
			check(actual.bridges.size()==1 and not actual.bridges[0].horizontal,"a horizontal stream produces a vertical crossing")
			check(not Art.station_hint(map_data,Vector2i(4,0)).is_empty(),"fixed emplacement explains its real deployment rule")
		if rows.size()>2 and rows[2] in ["..#.#...","........"]:
			check(actual.ferry.berth.is_empty() and actual.bridges.is_empty(),"dry board, isolated obstacles and enclosed pool do not acquire a ferry or a bridge")
	var explicit_map:Dictionary=Examples.document(6,5,"none").map
	explicit_map.visual=Art.Library.preset("reed_marsh")
	explicit_map.visual.bridges=[{"cell":[2,1],"span":2,"direction":"vertical","style":"stone"}]
	var authored:=Layout.build(explicit_map)
	check(authored.bridges.size()==1 and authored.bridges[0].span==2 and not authored.bridges[0].horizontal,"authored bridge span, direction and material take precedence")
	check(authored.bridges[0].style=="stone" and authored.bridges.size()==1,"manual stone bridge renders once")
