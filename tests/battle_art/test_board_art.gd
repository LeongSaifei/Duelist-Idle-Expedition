extends SceneTree
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Layout=preload("res://scripts/battle_art/board_art_layout.gd")
const Renderer=preload("res://scripts/battle_art/board_art_renderer.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Documents=preload("res://tools/battle_lab/scripts/map_documents.gd")
const Config=preload("res://scripts/battle_core/point_circle/config.gd")
var failures:=0
var checks:=0

func check(value: bool,message: String) -> void:
	checks+=1
	if not value:failures+=1;push_error("FAIL: "+message)
	else:print("PASS: "+message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var renderer := Renderer.new()
	var sample: Dictionary = Examples.document(15, 10, "bends").map
	renderer.plan(sample)
	var revision := renderer.build_count
	var motion: bool = renderer.cached_settings(sample).effects.motion
	sample.visual.effects.motion = not motion
	renderer.plan(sample)
	check(renderer.cached_settings(sample).effects.motion != motion and renderer.build_count == revision,
		"effect edits invalidate visual settings without rebuilding terrain")
	sample.visual.seed = int(sample.visual.seed) + 1
	renderer.plan(sample)
	check(renderer.build_count == revision + 1, "in-place seed edit invalidates the terrain plan")
	for dims in [Vector2i(1,1),Vector2i(6,24),Vector2i(24,6),Vector2i(15,10),Vector2i(32,32)]:
		for view in [Vector2(960,720),Vector2(1920,1080)]:
			var rect:=Layout.fitted(view,dims)
			check(is_equal_approx(rect.size.x/dims.x,rect.size.y/dims.y),"square cells %s %s"%[dims,view])
			var cell:=Vector2i(dims.x-1,dims.y-1)
			check(Layout.cell_at(rect,dims,rect.position+(Vector2(cell)+Vector2(.5,.5))*rect.size.x/dims.x)==cell,"last cell maps through shared transform")
			check(Layout.cell_at(rect,dims,rect.end)==Vector2i(-1,-1),"half-open map border rejects out-of-bounds point")
	for spec in [[15,10,"bends"],[10,8,"segments"],[6,5,"none"],[24,6,"bends"],[6,24,"segments"],[16,12,"pool"]]:
		var document:=Examples.document(spec[0],spec[1],spec[2])
		check(Documents.validate_document(document).is_empty(),"example obeys core and diagonal topology: %s"%[spec])
		var original:=document.duplicate(true)
		var plan:=Layout.build(document.map)
		check(original==document,"render plan never mutates gameplay data")
		var wet:=0
		for row in document.map.terrain:wet+=row.count("#")
		check(plan.wet.size()==wet,"river respects exact blocked cells, preserving gaps")
		check(plan==Layout.build(document.map),"same seed and map generate identical art")
	for id in ["camp_road","pass"]:
		var actual:=Examples.expedition_map(id)
		check(Documents.validate_document(actual).is_empty(),"actual expedition map loads: "+id)
		var actual_plan:=Layout.build(actual.map)
		check(not actual_plan.wet.has(Vector2i(4,2)) and not actual_plan.wet.has(Vector2i(4,5)),"actual passage gaps remain land: "+id)
		var raw: Dictionary=actual.map.duplicate(true);raw.erase("visual")
		check(raw==preload("res://scripts/models/expedition/expedition.gd").MAPS[id],"loading actual map never edits expedition definitions")
	var original:=Examples.document(10,8,"segments")
	var battle=preload("res://scripts/views/expedition/battle/expedition_battle.gd").new()
	root.add_child(battle);battle.size=Vector2(1200,700)
	battle.set_snapshot({"map":original.map,"units":[]})
	check(is_equal_approx(battle._cell_size().x,battle._cell_size().y),"official expedition uses the same square grid layout")
	var boss_bar: Rect2=battle._place_bar({"position":Vector2.ONE,"boss":true},Vector2.ONE*20,[])
	var mob_bar: Rect2=battle._place_bar({"position":Vector2.ONE,"boss":false},Vector2.ONE*20,[])
	check(boss_bar.size.y>mob_bar.size.y and boss_bar.size.x>mob_bar.size.x,"boss health bar remains larger on small square cells")
	var plain: Dictionary=original.map.duplicate(true);plain.erase("visual")
	var placements: Array=[{"id":"r","team":"red","class_id":"warrior","position":Vector2(1.5,1.5)}, {"id":"b","team":"blue","class_id":"warrior","position":Vector2(8.5,6.5)}]
	var sim_a=preload("res://scripts/battle_core/point_circle/sim.gd").new()
	var sim_b=preload("res://scripts/battle_core/point_circle/sim.gd").new()
	var start_a: Array=sim_a.start(plain,placements,Config.classes(),Config.default_options())
	var start_b: Array=sim_b.start(original.map,placements,Config.classes(),Config.default_options())
	check(start_a.is_empty() and start_b.is_empty(),"plain and decorated maps both start under the existing core")
	for _i in range(30):sim_a.step();sim_b.step()
	check(sim_a.snapshot().units==sim_b.snapshot().units,"visual metadata cannot change movement or combat results")
	battle.queue_free()
	await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
