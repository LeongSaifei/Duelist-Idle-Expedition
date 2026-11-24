extends SceneTree
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Editor=preload("res://tools/battle_lab/ui/map_theme_editor.gd")
const OUT="res://.local/artifacts/map-themes-20261109/"
func _initialize() -> void:run.call_deferred()
func settle() -> void:
	for i in range(8):await process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	root.size=Vector2i(1440,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.transparent=false;root.transparent_bg=false;root.borderless=false;root.unfocusable=false
	DirAccess.make_dir_recursive_absolute(OUT)
	var editor:=Editor.new();root.add_child(editor);editor.open_level("stage_001")
	editor._board.zoom=1.15
	await settle();root.get_texture().get_image().save_png(OUT+"editor.png")
	editor.hide()
	var viewport:=SubViewport.new();viewport.size=Vector2i(1200,900);viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(viewport)
	var board:=Board.new();viewport.add_child(board);board.size=Vector2(1200,900);board.art_mode="art";board.zoom=1.22
	var document:=Examples.expedition_map("pass")
	for id in ["spring_shrine","summer_grove","autumn_court","winter_shrine","moonlit_shrine","mist_valley"]:
		document.map.visual=Library.preset(id)
		board.set_view(document.map,{},[],false,"");await settle();board._effects.set_time(4);await settle()
		viewport.get_texture().get_image().save_png(OUT+id+".png")
		print("CAPTURED ",id," weather=",board._effects.life.weather_kind)
	document.map.visual=Library.preset("spring_shrine");document.map.visual.effects.profile="night"
	board.set_view(document.map,{},[],false,"");await settle();board._effects.set_time(4);await settle()
	viewport.get_texture().get_image().save_png(OUT+"spring_night.png")
	var before:=viewport.get_texture().get_image()
	board._effects.set_time(8);await settle()
	var after:=viewport.get_texture().get_image()
	assert(before.get_data()!=after.get_data(),"Dynamic shaders must change rendered pixels")
	board.zoom=1.0
	for spec in [[24,6,"summer_grove"],[6,24,"winter_shrine"],[32,32,"moonlit_shrine"],[1,1,"mist_valley"]]:
		var fixed:=Examples.document(spec[0],spec[1],"none")
		fixed.map.visual=Library.preset(spec[2])
		board.set_view(fixed.map,{},[],false,"");await settle();board._effects.set_time(4);await settle()
		viewport.get_texture().get_image().save_png(OUT+"fixed_%dx%d.png"%[spec[0],spec[1]])
	print("THEME_NATIVE_CAPTURE_PASSED: editor + 7 views; explicit time changes pixels")
	quit()
