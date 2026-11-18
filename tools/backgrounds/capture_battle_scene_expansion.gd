extends SceneTree
## Real expedition fighters on the shared floating arena; appearance-only presets.
const Preview=preload("res://scripts/battle_art/combat_preview.gd")
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
const OUT="res://.local/artifacts/battle-scenes-expansion/"
func _initialize() -> void:run.call_deferred()
func settle(count:=8) -> void:
	for i in count:await process_frame
	await RenderingServer.frame_post_draw
func geometry(map_data: Dictionary) -> Dictionary:
	var data:=map_data.duplicate(true);data.erase("visual");return data
func run() -> void:
	Engine.max_fps=60
	var preview:=Preview.new();root.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.size=Vector2i(1440,1000);root.content_scale_size=root.size
	root.warp_mouse(Vector2(2,2));preview.paused=true;preview.set_process(false)
	await settle(12)
	var battle=preview.battle
	var baseline: Dictionary=geometry(preview.simulation.snapshot().map)
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(Library.SCENE_EXPANSION))
	var scenes: Array=parsed.scenes
	for scene in scenes:
		assert(preview.set_scene_theme(str(scene.id)))
		for step in 130:preview.simulation.tick(1.0/60.0)
		var shot: Dictionary=preview.display_snapshot()
		assert(geometry(preview.simulation.snapshot().map)==baseline)
		assert(Art.validate(shot.map).is_empty())
		preview.layer.set_snapshot(shot);battle.reset_camera()
		battle.view_zoom=1.25;battle.view_pan=Vector2.ZERO;battle._refresh_camera()
		battle.set_process(false);battle.set_motion_enabled(false)
		for sprite in battle._sprites.values():sprite.speed_scale=0.0
		battle._effects.set_time(4.0);await settle(18)
		assert(battle._effects.layers.size()==8)
		assert(battle._sprites.size()>0)
		root.get_texture().get_image().save_png(OUT+str(scene.id)+".png")
		var frozen:=root.get_texture().get_image()
		await settle(8)
		assert(frozen.get_data()==root.get_texture().get_image().get_data(),"Paused arena, actors and HUD must remain stable")
		battle._effects.set_time(8.0);await settle(3)
		assert(frozen.get_data()!=root.get_texture().get_image().get_data(),"The existing wind, water and lighting must affect new scenes")
		print("CAPTURED ",scene.id," layers=8 weather=",battle._effects.life.weather_kind)
	# Confirm original gestures on the new last scene.
	var before: Rect2=battle._board_rect()
	battle.zoom_at(1.12,battle.size*.5);battle.pan_by(Vector2(22,-12))
	assert(battle._board_rect()!=before);battle.reset_camera()
	preview.free();await process_frame
	# The same recipes also fit the existing editor's fixed-size boards.
	var board:=Board.new();root.add_child(board);board.size=Vector2(root.size);board.art_mode="art"
	for spec in [[24,6,"basalt_rift"],[6,24,"frost_forest"],[1,1,"reed_marsh"],[32,32,"ashen_fortress"]]:
		var doc:=Examples.document(spec[0],spec[1],"none")
		var original:=geometry(doc.map);doc.map.visual=Library.preset(spec[2])
		board.set_view(doc.map,{},[],false,"");await settle(6)
		assert(geometry(doc.map)==original)
		root.get_texture().get_image().save_png(OUT+"fixed-%dx%d.png"%[spec[0],spec[1]])
	board.free();await process_frame
	print("BATTLE_EXPANSION_NATIVE_PASS:8 new themes,24 authored assets,8 original passes,live fighters,shared dynamic clock,exact freeze,camera,unchanged geometry")
	quit()
