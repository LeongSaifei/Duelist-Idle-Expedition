extends SceneTree
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const Layout=preload("res://scripts/battle_art/board_art_layout.gd")
const Renderer=preload("res://scripts/battle_art/board_art_renderer.gd")
const Editor=preload("res://tools/battle_lab/ui/map_theme_editor.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
const Sim=preload("res://scripts/battle_core/point_circle/sim.gd")
const Config=preload("res://scripts/battle_core/point_circle/config.gd")
var checks:=0
var failures:=0
func check(condition: bool,message: String) -> void:
	checks+=1
	if condition:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:run.call_deferred()
func geometry(map_data: Dictionary) -> Dictionary:
	var result:=map_data.duplicate(true);result.erase("visual");return result
func _river_checks() -> void:
	var maps: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/point_circle/crossing_maps.json"))
	var dims := Vector2i(5,5)
	var pool := {Vector2i(2,2):true, Vector2i(2,3):true}
	var river := Layout.Rivers.build(pool,dims)
	check(river.outlets.is_empty() and river.vectors[Vector2i(2,2)]==Vector2.ZERO,"enclosed pool has no transport or spill")
	var dry := Layout.build(Library.with_appearance(maps.dry,{"theme":"art_snow_pass"}))
	check(dry.river.vectors.is_empty() and dry.mouths.is_empty() and dry.falls.is_empty(),"dry layout has no residual river geometry")
	var joined: Dictionary = maps.bend.duplicate(true)
	joined.crossings[1].kind = "bridge"
	var bent := Layout.build(Library.with_appearance(joined,{"theme":"art_summer_grove"}))
	check(bent.river.vectors[Vector2i(3,2)].y>.8 and bent.river.vectors[Vector2i(5,4)].x>.8 and bent.river.vectors[Vector2i(8,7)].y>.8,"water flows south, east around an elbow and south under the second bridge")
	check(bent.river.outlets.size()==2 and not bent.falls.is_empty(),"both cells of the lower opening feed the cliff")
	check(bent.falls.all(func(f):return f.cell.y==joined.height-1 and f.dir==Vector2i.DOWN),"the upstream opening receives no falls")
	var divided := Layout.build(Library.with_appearance(maps.bend,{"theme":"art_summer_grove"}))
	check(not divided.river.vectors.has(Vector2i(7,7)) and divided.river.vectors[Vector2i(3,2)].y>.8,"a causeway divides the water, north inlet still runs inward")
	var complex := Layout.build(Library.with_appearance(maps.complex,{"theme":"art_reed_marsh"}))
	var directions := {}
	for strip in complex.falls:
		directions[strip.dir]=true
		var on_cliff := false
		for face in complex.island.faces:
			if strip.points[0].distance_to(Geometry2D.get_closest_point_to_segment(strip.points[0],face.points[0],face.points[1]))<.001:
				on_cliff = true
				break
		check(on_cliff,"spill starts on the actual clipped island lip")
	check(directions.has(Vector2i.RIGHT) and directions.has(Vector2i.DOWN) and directions.size()==2,"disconnected tributaries spill at real side and front outlets")
	var returning := {}
	for cell in [Vector2i(1,4),Vector2i(1,3),Vector2i(2,3),Vector2i(3,3),Vector2i(3,4)]:returning[cell]=true
	river = Layout.Rivers.build(returning,dims)
	check(river.outlets.size()==1 and river.outlets.has(Vector2i(3,4)) and river.vectors[Vector2i(1,4)].y<-.9,"U-shaped channel distinguishes openings on the same side")

func run() -> void:
	for recipe in Library.theme_ids():
		for source in Expedition.MAPS.values():
			var dressed := Library.with_appearance(source,{"theme":recipe})
			check(Art.settings(dressed).theme==recipe and geometry(dressed)==source,"recipe adapts to "+str(source.id))
	check(Library.recipe("art_tide_pools").render.water.motif=="breaker","coastal water is owned by the recipe")
	_river_checks()
	check(Library.recipe("art_crystal_depths").render.cave_haze,"crystal cave retains its haze")
	var assignments := Library.assignments()
	for id in assignments:
		var entry: Dictionary=assignments[id]
		check(entry.has("theme") and entry.theme in Library.theme_ids() and not entry.has("biome"),"explicit recipe for "+id)
	check(not Art.validate({"visual":{"theme":"unknown"}}).is_empty(),"invalid recipe rejected")
	check(Library.appearance_only({"biome":"biome_wetland"})=={"theme":"art_reed_marsh"},"legacy default migrates on read")
	var wetland := Library.with_appearance({"visual":Library.preset("crystal_depths")},{"theme":"art_reed_marsh","effects":{"wind":0.1}})
	var resolved_wet := Art.settings(wetland)
	check(resolved_wet.theme=="art_reed_marsh" and resolved_wet.effects.profile==Library.recipe("art_reed_marsh").effects.profile and resolved_wet.effects.fog==Library.recipe("art_reed_marsh").effects.fog,"replacing a recipe inherits its light and only overrides wind")
	check(Art.assignment(wetland)=={"theme":"art_reed_marsh","effects":{"wind":0.1}},"default recipe stored by reference")
	check(Art.assignment({"visual":{"theme":"river_sanctuary"}})=={"theme":"art_river_sanctuary"},"legacy recipe-only maps retain their choice")
	var saved_layouts: Dictionary = Expedition._layouts
	Expedition._layouts = saved_layouts.duplicate(true)
	var expected_s4_theme := str(Library.assignments()["stage_004"].theme)
	Expedition._layouts.by_stage.stage_004 = "camp_road"
	var alternate := Expedition.map_of(3)
	check(alternate.id=="camp_road" and Art.settings(alternate).theme==expected_s4_theme,"a single stage can switch layout while retaining its recipe")
	Expedition._layouts = saved_layouts
	# Every campaign stage's battle-art theme must belong to its expedition region's biome pool.
	var region_theme_pools := {
		0: ["art_spring_shrine", "art_summer_grove", "art_tea_terraces", "art_paper_yard", "art_overgrown"],
		1: ["art_hay_meadow", "art_wind_steppe", "art_crescent_dunes", "art_salt_pan", "art_fossil_quarry"],
		2: ["art_shrine", "art_overgrown", "art_autumn_court", "art_mist_valley", "art_moonlit_shrine"],
		3: ["art_river_sanctuary", "art_lotus_backwater", "art_tide_pools", "art_shingle_inlet", "art_reed_marsh"],
		4: ["art_fungal_karst", "art_fossil_quarry"],
		5: ["art_crystal_depths"],
		6: ["art_frost_forest", "art_winter_shrine"],
		7: ["art_glacial_cirque", "art_snow_pass", "art_winter_shrine"],
		8: ["art_basalt_rift", "art_obsidian_flow", "art_cinder_caldera"],
		9: ["art_ashen_fortress", "art_kiln_yard"],
	}
	for stage_idx in Expedition.total_stages():
		var region_idx := stage_idx / 5
		var sid := Expedition.stage_id_at(stage_idx)
		var assigned_theme := str(Library.assignments().get(sid, {}).get("theme", ""))
		var allowed: Array = region_theme_pools.get(region_idx, [])
		check(allowed.has(assigned_theme), "stage %s (region %d) matches biome theme pool: %s" % [sid, region_idx, assigned_theme])
	var renderer:=Renderer.new()
	var rim_fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/point_circle/crossing_maps.json")).complex
	var section_atlases := {}
	for recipe in Library.theme_ids():
		var rim_map := Library.with_appearance(rim_fixture, {"theme":recipe}, true)
		var rim := renderer.plan(rim_map)
		var water: Dictionary = Library.recipe(recipe).render.water
		check(water.motif in preload("res://scripts/battle_art/board_art_effects.gd").WATER_MOTIFS and water.speed>0 and water.scale>0 and water.shore>0,"water material resolves: "+recipe)
		check(not rim.falls.is_empty() and rim.river.vectors.size()==rim.visual_wet.size(),"real outlets and wet field for "+recipe)
		var atlas: Texture2D = renderer._texture(rim.edge_texture)
		check(atlas != null and atlas.get_size()==Vector2(384,120) and not section_atlases.has(atlas.resource_path), "dedicated lip and wall art: "+recipe)
		section_atlases[atlas.resource_path] = true
		var closed: bool = not rim.edge_sections.is_empty()
		var outlet := false
		for i in rim.edge_sections.size():
			var piece: Dictionary = rim.edge_sections[i]
			var neighbor: Dictionary = rim.edge_sections[(i+1)%rim.edge_sections.size()]
			closed = closed and piece.wall[1].is_equal_approx(neighbor.wall[0]) and is_equal_approx(piece.u1,neighbor.u0)
			var mid: Vector2 = (piece.wall[0]+piece.wall[1])*.5
			if mid.y > rim_map.height+1 and mid.x>=4 and mid.x<6:
				outlet = true
				closed = closed and piece.cap.is_empty()
			for point in piece.cap:
				closed = closed and not Rect2(Vector2.ZERO,Vector2(rim_map.width,rim_map.height)).has_point(point)
		check(closed and outlet,"continuous wall coordinates, dry cap outside board, open southern outlet: "+recipe)
	for recipe in ["art_crescent_dunes","art_tide_pools","art_cinder_caldera","art_wind_steppe"]:
		var dressed:=Library.with_appearance(Expedition.MAPS["pass"], {"theme":recipe})
		var art:=Art.settings(dressed)
		var prefix:="field/"+Art.field_theme(art)+"/"
		check(renderer.background_id(dressed)==prefix+"vista", "own horizon for "+recipe)
		for asset in ["cliff","soil_15","bank","margin_0","margin_1","landmark","detail"]:
			check(renderer._texture(prefix+asset)!=null, recipe+" resolves "+asset)
		check(renderer._texture("environment/"+art.background)!=null, "standalone horizon for "+recipe)
	for theme in Art.THEMES:
		for dims in [Vector2i(1,1),Vector2i(6,24),Vector2i(24,6),Vector2i(10,8),Vector2i(32,32)]:
			var map_data: Dictionary=Examples.document(dims.x,dims.y,"none").map
			var before:=geometry(map_data)
			map_data.visual=Library.preset(theme)
			check(Art.validate(map_data).is_empty(),"theme validates on %s: %s"%[dims,theme])
			var plan:=renderer.plan(map_data)
			check(plan.floor.size()==dims.x*dims.y and geometry(map_data)==before,"theme rendering preserves all source geometry")
			check(renderer._texture(renderer.background_id(map_data))!=null,"selected backdrop exists")
			for item in renderer.perimeter_items(map_data):check(renderer._assets.has(item.id),"all theme props resolve: "+item.id)
	var life := preload("res://scripts/battle_art/board_art_life.gd").new()
	var grove := Art.settings({"visual":{"theme":"art_summer_grove"}})
	life.configure_weather(grove)
	check(life.weather_kind=="none","bamboo grove has no daytime particles")
	grove.effects.profile="night"
	life.configure_weather(grove)
	check(life.weather_kind=="fireflies","bamboo grove retains its fireflies at night")
	var old_marsh := {"visual":{"theme":"art_reed_marsh","season":"winter"}}
	var converted := Art.settings(old_marsh)
	check(converted.ground_cover=="frost" and converted.rim_tree=="snow_pine" and converted.weather=="rain","legacy winter marsh retains frost and explicit recipe rain")
	var export_skin := Art.assignment(old_marsh)
	check(not export_skin.has("season") and Art.settings({"visual":export_skin})==converted,"legacy overrides round trip without a season field")
	old_marsh.visual.weather="auto"
	check(Art.settings(old_marsh).weather=="snow","legacy automatic winter weather is decoded independently of recipe rain")
	life.free()
	var coast:=Library.with_appearance(Expedition.MAPS.layout_moated_islet,{"theme":"art_shingle_inlet","decor_density":1.0})
	var coast_plan:=renderer.plan(coast)
	check(not coast_plan.spray_banks.is_empty() and not coast_plan.ground_scatter.is_empty(),"water edges seed both spray and wrack")
	for mark in coast_plan.ground_scatter:
		var cell:=Vector2i(Vector2(mark.at).floor())
		check(not coast_plan.visual_wet.has(cell) and not coast_plan.causeways.has(cell) and not coast_plan.stations.has(cell),"shore litter keeps crossings and fixed cells clear")
		check([Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN].any(func(d):return coast_plan.wet.has(cell+d)),"wrack lies on a real bank")
	var dry_coast:=Library.with_appearance(Expedition.MAPS.layout_watch_lines,{"theme":"art_shingle_inlet"})
	var dry_plan:=renderer.plan(dry_coast)
	check(dry_plan.spray_banks.is_empty() and dry_plan.ground_scatter.is_empty(),"a dry coastal layout has neither spray nor stranded tide lines")
	check(renderer.plan(coast).ground_scatter==coast_plan.ground_scatter,"ground scatter repeats exactly on returning to the same map")
	check(Art.settings({"visual":{"theme":"art_salt_pan","weather":"auto"}}).weather=="night_fireflies","legacy automatic summer weather works with revised recipe covers")
	var editor:=Editor.new()
	editor.assignment_path="user://map_theme_test_assignments.json"
	if FileAccess.file_exists(editor.assignment_path):DirAccess.remove_absolute(editor.assignment_path)
	root.add_child(editor)
	check(editor._level_picker.item_count==Expedition.total_stages(),"stage picker contains only the formal campaign")
	check(editor._recipe_picker.item_count==Library.theme_ids().size() and editor._light_picker.item_count==4,"live recipes and four lights are available")
	check(editor.find_children("*","OptionButton",true,false).size()==3,"stage, recipe and light are the only pickers")
	for stage in Expedition.stage_list():
		check(editor.open_level(stage.id) and editor.preview_map()==Expedition.map_of(stage.index),"editor loads the exact runtime stage: "+stage.id)
	var legacy:={"theme":"art_reed_marsh","seed":135.0,"cells":{"0,0":{"material":"cedar"}},"effects":{"wind":.25}}
	var old_other:={"biome":"biome_woodland","season":"winter"}
	var initial_file:=FileAccess.open(editor.assignment_path,FileAccess.WRITE)
	initial_file.store_string(JSON.stringify({"version":1,"levels":{"r1_s2":old_other}}))
	initial_file.close()
	Library.save_assignment("stage_004",legacy,editor.assignment_path)
	editor.open_level("stage_004")
	var original:=geometry(editor.preview_map())
	for recipe in Art.THEMES:
		editor.select_recipe(recipe)
		check(geometry(editor.preview_map())==original,"selecting a recipe preserves the stage layout")
	editor.select_recipe("art_reed_marsh")
	check(not editor.has_unsaved_changes() and editor.preview_map().visual==legacy,"returning to saved recipe restores authored details")
	editor.select_light("night")
	check(editor.preview_map().visual.cells==legacy.cells and editor.preview_map().visual.effects.wind==.25,"light-only edits retain authored details")
	check(editor.save_to_level().is_empty() and not editor.has_unsaved_changes(),"save is scoped to the selected stage")
	var saved_style:=legacy.duplicate(true)
	saved_style.effects.profile="night"
	check(Library.assignments(editor.assignment_path).stage_004==saved_style,"only the intended lighting field changed")
	var stored: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(editor.assignment_path))
	check(stored.levels.size()==2 and stored.levels.get("r1_s2")==old_other,"saving preserves other stages including their original legacy key and overrides")
	editor.select_recipe("art_paper_yard")
	check(editor.preview_map().visual=={"theme":"art_paper_yard","seed":135.0},"new recipe supplies the scenery and keeps the stage seed")
	editor.restore_saved()
	check(not editor.has_unsaved_changes() and editor.preview_map().visual==saved_style,"restore recovers the entire saved look")
	check(not editor.open_level("stage_demo_001") and editor.level_id=="stage_004","unknown stage cannot replace a draft")
	check(not Library.save_assignment("bad",{"width":99},editor.assignment_path).is_empty(),"storage rejects geometry fields")
	for i in Expedition.total_stages():
		var map_for_level:=Expedition.map_of(i)
		check(geometry(map_for_level)==Expedition.MAPS[Expedition.template_of(i).map],"runtime stage uses unchanged geometry: "+Expedition.stage_id_at(i))
		check(Art.validate(map_for_level).is_empty() and map_for_level.has("visual"),"every stage resolves a configured theme")
		var theme: String=map_for_level.visual.theme
		check(theme==Library.assignments()[Expedition.stage_id_at(i)].theme,"stage uses the assigned recipe")
		if theme=="art_reed_marsh":continue
		var stage_plan:=renderer.plan(map_for_level)
		var prefix: String="field/"+stage_plan.field_theme+"/"
		check(stage_plan.field_floor and renderer.background_id(map_for_level)==prefix+"vista","generated scenery is active through the expedition entry point")
		check(renderer._texture(prefix+"cliff")!=null and renderer._texture(renderer._field_tile(stage_plan.field_theme,Vector2i(-1,2),17))!=null,"cliff and wrapped apron cuts resolve")
		var scenery:=renderer.perimeter_items(map_for_level)
		check(not scenery.is_empty() and scenery.all(func(item):return str(item.id).begins_with(prefix)),"default perimeter only uses the active recipe’s generated objects")
	var sample: Dictionary=Examples.document(7,5,"none").map
	sample.visual=Library.preset("summer_grove")
	sample.terrain=[".......",".......","##.####",".......","F......"]
	var plan:=renderer.plan(sample)
	check(plan.stations==[Vector2i(0,4)] and Art.station_hint(sample,Vector2i(0,4)).contains("驻守"),"fixed artwork follows the sole F cell")
	check(plan.bridges.size()==1 and not plan.bridges[0].horizontal and plan.bridges[0].cells[0]==Vector2i(2,2),"crossing turns with a horizontal river")
	check(not plan.mouths.is_empty(),"open river extends over adjacent island apron")
	sample.terrain=[".......","..###..","..###..",".......","......."]
	plan=renderer.plan(sample)
	check(plan.mouths.is_empty() and plan.stations.is_empty() and plan.bridges.is_empty(),"enclosed pond has no rim outlet, bridge or fixed marker")
	sample.terrain=[".......",".......",".......",".......","......."]
	sample.visual.bridges=[{"cell":[1,1],"direction":"horizontal","style":"stone","span":3}]
	plan=renderer.plan(sample)
	check(plan.bridges.size()==1 and plan.bridges[0].span==3 and plan.visual_wet.size()==3,"authored three-cell crossing retains its axis, span and landings")
	var bare: Dictionary=Expedition.MAPS.pass.duplicate(true)
	var dressed:=Library.apply_to_map(bare,"stage_002")
	var placements: Array=[{"id":"a","team":"red","class_id":"warrior","position":Vector2(1.5,1.5)},{"id":"b","team":"blue","class_id":"warrior","position":Vector2(8.5,6.5)}]
	var sim_a:=Sim.new();var sim_b:=Sim.new()
	sim_a.start(bare,placements,Config.classes(),Config.default_options());sim_b.start(dressed,placements,Config.classes(),Config.default_options())
	for i in range(30):sim_a.step();sim_b.step()
	check(sim_a.snapshot().units==sim_b.snapshot().units,"per-level theme never changes combat outcomes")
	DirAccess.remove_absolute(editor.assignment_path)
	_test_map_crossings()
	var preview = preload("res://scripts/battle_art/combat_preview.gd").new()
	root.add_child(preview)
	preview.paused = true
	preview.theme_selector.item_selected.emit(Library.theme_ids().find("art_reed_marsh"))
	var initial: Dictionary = preview.display_snapshot()
	preview.layout_selector.item_selected.emit(1)
	var alternate_shot: Dictionary = preview.display_snapshot()
	check(initial.map.id=="camp_road" and alternate_shot.map.id=="pass" and not alternate_shot.units.is_empty(),"preview runs a battle on the selected source layout")
	check(Art.settings(initial.map)==Art.settings(alternate_shot.map) and initial.map.visual.theme=="art_reed_marsh","layout switch retains the wetland appearance and seed")
	preview.theme_selector.item_selected.emit(Library.theme_ids().find("art_river_sanctuary"))
	check(geometry(preview.display_snapshot().map)==geometry(alternate_shot.map) and preview.theme_id=="art_river_sanctuary","switching preview recipes retains all layout fields")
	for recipe in Library.theme_ids():
		preview.set_scene_theme(recipe)
		var lighting: Dictionary=Library.recipe(recipe).render.lighting
		check(lighting.size()==4 and preview.light_profile==Library.recipe(recipe).effects.profile,"four lighting choices and correct starting light: "+recipe)
		var before_lighting: Dictionary=preview.display_snapshot()
		for i in preview.light_selector.item_count:
			preview.light_selector.item_selected.emit(i)
			var shot: Dictionary=preview.display_snapshot()
			var profile: String=preview.light_selector.get_item_metadata(i)
			var art := Art.settings(shot.map)
			check(lighting.has(profile) and art.effects.profile==profile and art.theme==recipe and geometry(shot.map)==geometry(before_lighting.map) and shot.units==before_lighting.units,"light switch preserves the battle: "+recipe+"/"+profile)
			var fx=preview.battle._effects
			fx.sync(shot.map,Rect2(0,0,600,420),"art")
			var expected:=Color.html(lighting[profile].ambient)
			var actual: Vector3=fx.materials.ground.get_shader_parameter("ambient_color")
			check(actual.is_equal_approx(Vector3(expected.r,expected.g,expected.b)),"renderer uses recipe lighting: "+recipe+"/"+profile)
	preview.free()
	editor.queue_free();await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)

func _test_map_crossings() -> void:
	var renderer := Renderer.new()
	var maps: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/point_circle/crossing_maps.json"))
	for id in maps:
		var doc: Dictionary=Examples.document(5,5,"none")
		doc.map=maps[id].duplicate(true)
		var imported:=Config.normalize(doc)
		check(imported.errors.is_empty(),"crossing fixture imports through the map document format: "+id)
		var source: Dictionary=imported.data.map
		var blocked: Dictionary={}
		var expected_water: Dictionary={}
		var expected_decks: Array=[]
		var expected_roads: Dictionary={}
		var expected_stations: Array=[]
		for y in source.height:
			for x in source.width:
				if source.terrain[y][x]=="#":blocked[Vector2i(x,y)]=true
				if source.terrain[y][x]=="F":expected_stations.append(Vector2i(x,y))
		expected_water=blocked.duplicate()
		for item in maps[id].get("crossings",[]):
			var start:=Vector2i(item.cell[0],item.cell[1])
			var horizontal: bool=item.direction=="horizontal"
			var cells: Array=[]
			for i in int(item.span):
				var c:=start+(Vector2i.RIGHT if horizontal else Vector2i.DOWN)*i
				if item.kind=="land":expected_roads[c]=horizontal
				else:
					expected_water[c]=true
					cells.append(c)
			if item.kind=="bridge":expected_decks.append([horizontal,cells])
		var shore_count:=0
		for cell: Vector2i in blocked:
			for offset: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var adjacent:=cell+offset
				if Art.terrain(source,adjacent)=="." and not expected_water.has(adjacent) and not expected_roads.has(adjacent):
					shore_count+=1
		for theme in Art.THEMES:
			var map:=Library.with_appearance(source,Library.preset(theme),true)
			var plan:=Layout.build(map)
			if not plan.field_theme.is_empty():
				check(plan.shore_bands.size()==shore_count,"exposed shoreline excludes roads, fixed stations, decks and outlets: %s / %s"%[id,theme])
				var seen_deck := {}
				var seen_road := {}
				var valid_tiles := true
				for piece in plan.crossing_art:
					var tile := Vector2i(Vector2(piece.at).floor())
					var name := str(piece.id)
					valid_tiles = valid_tiles and renderer._assets.has("field/%s/%s" % [plan.field_theme, name])
					if name.begins_with("deck_"):seen_deck[tile] = name.begins_with("deck_h")
					if name.begins_with("road_"):seen_road[tile] = name.begins_with("road_h")
					if name.begins_with("approach_"):
						valid_tiles = valid_tiles and Art.terrain(source,tile)=="." and not expected_water.has(tile) and not expected_roads.has(tile)
				var target_deck := {}
				for deck in expected_decks:
					for c in deck[1]:target_deck[c] = deck[0]
				check(valid_tiles and seen_deck==target_deck and seen_road==expected_roads,
					"oriented pixels cover exactly the source crossings: %s / %s" % [id,theme])
				var wet_sides := 0
				for road in expected_roads:
					var normal := Vector2i.DOWN if expected_roads[road] else Vector2i.RIGHT
					for side in [normal,-normal]:
						if blocked.has(road+side):wet_sides += 1
				check(plan.road_banks.size()==wet_sides,"a raised road only gets wet sides adjacent to water")
			var decks: Array=plan.bridges.map(func(b):return [b.horizontal,b.cells])
			check(plan.wet==blocked and plan.visual_wet==expected_water and decks==expected_decks and plan.causeways==expected_roads and plan.stations==expected_stations,"exact terrain, deck spans, roads and fixed cells: %s / %s"%[id,theme])
		var bare:=source.duplicate(true)
		bare.erase("crossings")
		var plain_sim:=Sim.new()
		var dressed_sim:=Sim.new()
		var y:=6 if id=="bend" else 4
		var fighters: Array=[{"id":"fixed","team":"red","class_id":"archer","position":Vector2(2.5,y+.5)},
			{"id":"enemy","team":"blue","class_id":"warrior","position":Vector2(source.width-1.5,1.5)}]
		check(plain_sim.start(bare,fighters).is_empty() and dressed_sim.start(Library.with_appearance(source,Library.preset("art_reed_marsh")),fighters).is_empty(),"both simulation inputs are legal: "+id)
		for step in 90:
			plain_sim.step()
			dressed_sim.step()
		var shot:=dressed_sim.snapshot()
		var sentries: Array=shot.units.filter(func(unit):return unit.id=="fixed")
		check(plain_sim.snapshot()==shot and sentries.size()==1 and sentries[0].fixed and sentries[0].position==fighters[0].position,"same tick, movement, projectiles and fixed unit with or without art metadata: "+id)
	# A handpainted legacy material changes construction, even for recipes whose
	# default is a third material (ice, metal). A fixed landing stays uncovered.
	var authored: Dictionary = maps.complex.duplicate(true)
	var authored_rows: Array = authored.terrain.duplicate()
	authored_rows[2] = str(authored_rows[2]).substr(0,3) + "F" + str(authored_rows[2]).substr(4)
	authored.terrain = authored_rows
	for theme in Library.theme_ids():
		if theme == "art_reed_marsh":continue
		var prefix := "field/" + str(theme).trim_prefix("art_") + "/"
		for style in ["wood","stone"]:
			var map := Library.with_appearance(authored, {"theme":theme}, true)
			map.visual.bridges = [{"cell":[4,2],"direction":"horizontal","span":2,"style":style}]
			var pieces: Array = Layout.build(map).crossing_art
			check(pieces.any(func(piece):return piece.id==style+"_deck_h0") and
				not pieces.any(func(piece):return piece.at==Vector2(3.5,2.5)), "authored deck and fixed landing: " + theme + "/" + style)
		var timber: Array = renderer._assets[prefix+"wood_deck_v0"].region
		var masonry: Array = renderer._assets[prefix+"stone_deck_v0"].region
		check(timber != masonry, "wood and stone resolve to distinct construction on " + theme)
	var legacy:=Examples.document(7,5,"none").map as Dictionary
	legacy.terrain=[".......",".......","###.###",".......","......."]
	check(Layout.build(legacy).bridges.size()==1,"unmarked single straight through-channel with two dry landings")
	legacy.crossings=[]
	check(Layout.build(legacy).bridges.is_empty(),"explicitly all-land gaps override inference")
	legacy.erase("crossings")
	for rows in [
		[".......",".......",".##.##.",".......","......."],
		[".......","..#....","###.###",".......","......."],
		[".......",".......","##..###",".......","......."],
		[".......","...F...","###.###",".......","......."],
		[".......",".......","..#.#..",".......","......."]]:
		legacy.terrain=rows
		check(Layout.build(legacy).visual_wet==Layout.build(legacy).wet,"ambiguous cut remains dry: "+str(rows))
	legacy.visual.bridges=[{"cell":[0,0],"direction":"horizontal","style":"wood","span":2}]
	var skin:=Library.preset("snow_pass")
	skin.bridges=[{"cell":[4,4],"direction":"vertical","style":"stone","span":1}]
	check(Layout.build(Library.with_appearance(legacy,skin,true)).bridges[0].cells==[Vector2i.ZERO,Vector2i.RIGHT],"imported skin cannot move a historical source bridge")
	var clean:=maps.dry.duplicate(true) as Dictionary
	check(Layout.build(Library.with_appearance(clean,skin)).bridges.is_empty(),"portable appearance cannot introduce a bridge on dry land")
	for invalid in [
		[{"kind":"bridge","cell":[2,4],"direction":"vertical"}],
		[{"kind":"bridge","cell":[10,4],"direction":"horizontal","span":2}],
		[{"kind":"land","cell":[1,1],"direction":"horizontal"},{"kind":"bridge","cell":[1,1],"direction":"vertical"}],
		[{"kind":"bridge","cell":[0,.5],"direction":"vertical"}]]:
		clean.crossings=invalid
		var doc:=Examples.document(5,5,"none")
		doc.map=clean
		check(not Config.normalize(doc).errors.is_empty() and Layout.build(clean).bridges.is_empty(),"invalid or conflicting annotations rejected without a partial bridge")
