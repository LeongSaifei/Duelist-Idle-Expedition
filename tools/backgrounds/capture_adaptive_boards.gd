extends SceneTree
const Editor=preload("res://tools/battle_lab/ui/map_art_editor.gd")
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const OUT:="res://.local/artifacts/adaptive-board/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size=Vector2i(1440,960)
	root.content_scale_size=Vector2i(1440,960)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.transparent=false;root.transparent_bg=false;root.borderless=false;root.unfocusable=false
	root.title="地图美术编辑器 · 渲染检查"
	DirAccess.make_dir_recursive_absolute(OUT)
	var editor:=Editor.new();root.add_child(editor)
	editor.open_document(Examples.expedition_map("pass"))
	editor.paint_cell(Vector2i(4,3),"bridge:horizontal:stone:1")
	editor.paint_cell(Vector2i(2,2),"material:slate")
	editor.paint_cell(Vector2i(3,6),"decoration:stone_lantern")
	for _i in range(4):await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OUT+"editor.png")==OK)
	for spec in [[15,10,"bends"],[10,8,"segments"],[6,5,"none"],[24,6,"bends"],[6,24,"segments"],[16,12,"pool"]]:
		var viewport:=SubViewport.new();viewport.size=Vector2i(1200,800)
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var board:=Board.new();viewport.add_child(board);board.size=Vector2(1200,800)
		var document:=Examples.document(spec[0],spec[1],spec[2])
		board.set_view(document.map,{},[],true,"")
		for _i in range(3):await process_frame
		await RenderingServer.frame_post_draw
		var name:="%dx%d_%s.png"%[spec[0],spec[1],spec[2]]
		assert(viewport.get_texture().get_image().save_png(OUT+name)==OK)
		viewport.queue_free();await process_frame
	var actual_viewport:=SubViewport.new();actual_viewport.size=Vector2i(1200,800)
	actual_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(actual_viewport)
	var battle=preload("res://scripts/views/expedition/expedition_battle.gd").new()
	actual_viewport.add_child(battle);battle.size=Vector2(1200,800)
	var actual:=Examples.expedition_map("pass")
	battle.set_snapshot({"map":actual.map,"units":[
		{"id":"r1","visual":"Humans/Knight/Bulwark","team":"red","position":Vector2(3.3,2.6),"hp":75.0,"max_hp":100.0},
		{"id":"r2","visual":"Humans/Ranger/Marksman","team":"red","position":Vector2(2.8,4.5),"hp":95.0,"max_hp":100.0},
		{"id":"b1","visual":"Monsters/Swamp/Basilisk","team":"blue","position":Vector2(6.4,4.5),"hp":60.0,"max_hp":100.0}]})
	for _i in range(4):await process_frame
	await RenderingServer.frame_post_draw
	assert(actual_viewport.get_texture().get_image().save_png(OUT+"expedition.png")==OK)
	actual_viewport.queue_free();await process_frame
	print("PASS: editor, six variable maps and actual expedition scene rendered to "+OUT)
	editor.queue_free();await process_frame
	quit()
