extends SceneTree
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Editor=preload("res://tools/battle_lab/ui/map_art_editor.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const OUT:="res://.local/artifacts/board-shaders/"

func _initialize() -> void:_run.call_deferred()

func _settle() -> void:
	await process_frame;await process_frame;await RenderingServer.frame_post_draw

func _run() -> void:
	root.size=Vector2i(1440,1000);root.content_scale_size=root.size
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.transparent=false;root.transparent_bg=false;root.borderless=false;root.unfocusable=false
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	var editor:=Editor.new();root.add_child(editor)
	editor.open_document(Examples.expedition_map("pass"))
	editor.paint_cell(Vector2i(3,5),"decoration:stone_lantern")
	editor.paint_cell(Vector2i(5,6),"decoration:reeds")
	editor.paint_cell(Vector2i(4,3),"bridge:horizontal:stone:1")
	await _settle()
	editor.get("_board").get("_effects").set_time(3.0)
	await _settle()
	assert(root.get_texture().get_image().save_png(OUT+"editor.png")==OK)
	editor.visible=false
	var viewport:=SubViewport.new();viewport.size=Vector2i(1200,800)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(viewport)
	var board:=Board.new();viewport.add_child(board);board.size=Vector2(1200,800);board.art_mode="art"
	var document:=editor.get_document()
	for profile in ["morning","dusk","night"]:
		document.map.visual.effects.profile=profile
		board.set_view(document.map,{},[],false,"");await _settle()
		board.get("_effects").set_time(3.0);await _settle()
		assert(viewport.get_texture().get_image().save_png(OUT+profile+".png")==OK)
	document.map.visual.effects.enabled=false
	board.set_view(document.map,{},[],false,"");await _settle()
	assert(viewport.get_texture().get_image().save_png(OUT+"flat.png")==OK)
	document.map.visual.effects.enabled=true;document.map.visual.effects.profile="dusk"
	board.set_view(document.map,{},[],false,"");await _settle()
	board.get("_effects").set_time(3.0);await _settle()
	var frozen:=viewport.get_texture().get_image().get_data()
	for _i in range(5):await process_frame
	await RenderingServer.frame_post_draw
	assert(viewport.get_texture().get_image().get_data()==frozen,"All passes must freeze with the shared clock")
	for frame in range(36):
		board.get("_effects").set_time(float(frame)/12.0)
		await _settle()
		assert(viewport.get_texture().get_image().save_png(OUT+"frames/%03d.png"%frame)==OK)
	board.get("_effects").manual_time=false
	for _i in range(15):await process_frame
	var started:=Time.get_ticks_usec()
	for _i in range(90):await process_frame
	var elapsed: float=float(Time.get_ticks_usec()-started)/1000000.0
	var metrics:={"viewport":[1200,800],"frames":90,"elapsed_seconds":elapsed,"observed_fps":90.0/maxf(elapsed,.00001),"renderer":RenderingServer.get_video_adapter_name()}
	var file:=FileAccess.open(OUT+"metrics.json",FileAccess.WRITE);file.store_string(JSON.stringify(metrics,"  "));file.close()
	print("PASS: six shader passes, profiles, editor and 36 animation frames rendered. "+JSON.stringify(metrics))
	viewport.queue_free();editor.queue_free();await process_frame
	quit()
