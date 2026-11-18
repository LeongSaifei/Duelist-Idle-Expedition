extends SceneTree
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const Layout=preload("res://scripts/battle_art/board_art_layout.gd")
const Renderer=preload("res://scripts/battle_art/board_art_renderer.gd")
const Editor=preload("res://tools/battle_lab/ui/map_theme_editor.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
const Sim=preload("res://scripts/battle_core/point_circle/sim.gd")
var checks:=0
var failures:=0
func check(condition: bool,message: String) -> void:
	checks+=1
	if condition:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:run.call_deferred()
func geometry(map_data: Dictionary) -> Dictionary:
	var result:=map_data.duplicate(true);result.erase("visual");return result
func run() -> void:
	var renderer:=Renderer.new()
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
	var editor:=Editor.new();root.add_child(editor)
	editor.assignment_path="user://map_theme_test_assignments.json"
	var map_data: Dictionary=Examples.document(10,8,"segments").map
	editor.open_document({"format":editor.Config.FORMAT,"map":map_data,"placements":[],"classes":editor.Config.classes(),"options":editor.Config.default_options()})
	var original:=geometry(editor.data.map)
	for theme in Art.THEMES:editor._option_changed(theme,"theme")
	editor._option_changed("winter","season");editor._option_changed("night","profile")
	editor.paint_cell(Vector2i(2,2),"material:cedar")
	editor.paint_cell(Vector2i(2,2),"wall")
	editor.paint_cell(Vector2i(2,2),"red")
	editor.paint_cell(Vector2i(5,0),"bridge:horizontal:wood:1")
	check(not editor.resize_map(3,3).is_empty(),"art workspace rejects source map resizing")
	check(editor.validate_document().is_empty() and geometry(editor.data.map)==original,"all appearance operations leave terrain/deployment/specification unchanged")
	check(editor._width_spin==null and editor._bridge_span==null,"art UI exposes no dimension or traversal tools")
	editor.undo_edit();editor.redo_edit()
	check(geometry(editor.data.map)==original,"undo and redo preserve source geometry")
	check(editor.save_to_level().is_empty(),"appearance can be saved separately by stable level ID")
	var saved:=Library.assignments(editor.assignment_path)
	check(saved.has(editor.level_id) and not saved[editor.level_id].has("terrain") and not saved[editor.level_id].has("width"),"assignment stores art only and cannot redefine geometry")
	check(not Library.save_assignment("bad",{"width":99},editor.assignment_path).is_empty() and Library.assignments(editor.assignment_path)==saved,"storage rejects geometry fields without changing existing assignments")
	check(editor.save_document("user://map_theme_test_export.json").is_empty(),"portable appearance export saves")
	var retained:=Art.normalized(editor.data.map)
	editor._option_changed("spring","season")
	check(editor.load_document("user://map_theme_test_export.json").is_empty() and Art.normalized(editor.data.map)==retained,"appearance JSON round trip retains all settings and overrides")
	var bad=FileAccess.open("user://map_theme_test_bad.json",FileAccess.WRITE);bad.store_string('{"level_id":"wrong_level","visual":{"theme":"shrine"}}');bad.close()
	var before:=editor.get_document()
	check(not editor.load_document("user://map_theme_test_bad.json").is_empty() and before==editor.get_document(),"wrong-level appearance import preserves draft")
	var resolved:=Library.apply_to_map(map_data,editor.level_id,editor.assignment_path)
	resolved.visual.cells.clear()
	check(not Library.assignments(editor.assignment_path)[editor.level_id].cells.is_empty(),"editing a resolved map cannot mutate the cached saved appearance")
	editor.data.map.width=9
	check(not editor.save_to_level().is_empty(),"save rejects accidental geometry mutation")
	for i in Expedition.total_stages():
		var map_for_level:=Expedition.map_of(i)
		check(geometry(map_for_level)==Expedition.MAPS[Expedition.template_of(i).map],"runtime stage uses unchanged geometry: "+Expedition.stage_id_at(i))
		check(Art.validate(map_for_level).is_empty() and map_for_level.has("visual"),"every stage resolves a configured theme")
	var bare: Dictionary=Expedition.MAPS.pass.duplicate(true)
	var dressed:=Library.apply_to_map(bare,"r1_s2")
	var placements: Array=[{"id":"a","team":"red","class_id":"warrior","position":Vector2(1.5,1.5)},{"id":"b","team":"blue","class_id":"warrior","position":Vector2(8.5,6.5)}]
	var sim_a:=Sim.new();var sim_b:=Sim.new()
	sim_a.start(bare,placements,editor.Config.classes(),editor.Config.default_options());sim_b.start(dressed,placements,editor.Config.classes(),editor.Config.default_options())
	for i in range(30):sim_a.step();sim_b.step()
	check(sim_a.snapshot().units==sim_b.snapshot().units,"per-level theme never changes combat outcomes")
	var source_path:="user://map_theme_test_source.json"
	var large_map: Dictionary=Examples.document(48,10,"none").map
	var file:=FileAccess.open(source_path,FileAccess.WRITE);file.store_string(JSON.stringify(large_map));file.close()
	var source_hash:=FileAccess.get_sha256(source_path)
	check(editor.load_document(source_path).is_empty() and editor.data.map.width==48,"external fixed-size map loads without the legacy editor's 32-cell clamp")
	editor._option_changed("winter_shrine","theme");editor.save_to_level()
	check(FileAccess.get_sha256(source_path)==source_hash,"saving external map art leaves the actual source file byte-for-byte intact")
	DirAccess.remove_absolute(source_path)
	for path in [editor.assignment_path,"user://map_theme_test_export.json","user://map_theme_test_bad.json"]:DirAccess.remove_absolute(path)
	editor.queue_free();await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
