extends SceneTree
const Editor=preload("res://tools/battle_lab/ui/map_art_editor.gd")
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const OUT:="res://.local/artifacts/floating-island/"
func _initialize() -> void:_run.call_deferred()
func settle() -> void:
	for i in range(5):await process_frame
	await RenderingServer.frame_post_draw
func _run() -> void:
	root.size=Vector2i(1440,1080);root.content_scale_size=root.size
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(OUT)
	var editor:=Editor.new();root.add_child(editor)
	editor.open_document(Examples.expedition_map("pass"));await settle()
	editor.get("_board").get("_effects").set_time(3.0);await settle()
	assert(root.get_texture().get_image().save_png(OUT+"editor.png")==OK)
	editor.visible=false
	var board:=Board.new();root.add_child(board);board.size=Vector2(1440,1080);board.art_mode="art"
	var document:=editor.get_document()
	board.set_view(document.map,{},[],false,"");await settle()
	board.get("_effects").set_time(3.0);await settle()
	assert(root.get_texture().get_image().save_png(OUT+"island.png")==OK)
	for spec in [[24,6,"wide"],[6,24,"tall"],[1,1,"tiny"]]:
		var example:=Examples.document(spec[0],spec[1],"none")
		board.set_view(example.map,{},[],false,"");await settle()
		board.get("_effects").set_time(3.0);await settle()
		assert(root.get_texture().get_image().save_png(OUT+spec[2]+".png")==OK)
	print("PASS: floating island, editor, wide, tall and 1x1 native rendering")
	board.queue_free();editor.queue_free();await process_frame
	quit()
