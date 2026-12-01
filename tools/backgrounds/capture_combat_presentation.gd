extends SceneTree
const Battle=preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const Data=preload("res://scripts/models/game_data.gd")
const OUT="res://.local/artifacts/combat-polish/"
func _initialize() -> void:run.call_deferred()
func run() -> void:
	Engine.max_fps=60
	root.size=Vector2i(1200,960);root.content_scale_size=root.size
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	var battle:=Battle.new();root.add_child(battle);battle.size=Vector2(root.content_scale_size)
	var model:=Expedition.new()
	var errors:=model.begin(0,["knight","ranger","cleric"],Data.starting_state().roster,7)
	assert(errors.is_empty())
	for i in range(150):
		model.tick(1.0/60.0);battle.set_snapshot(model.snapshot());await process_frame
	var captured:=false
	var first: PackedByteArray
	for frame in range(40):
		for step in range(6):
			model.tick(1.0/60.0);battle.set_snapshot(model.snapshot());await process_frame
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		if frame==0:first=shot.get_data()
		shot.save_png(OUT+"frames/%03d.png"%frame)
		if not captured and not model.snapshot().hits.is_empty():
			captured=true;shot.save_png(OUT+"arena.png")
			var area: Rect2=battle._board_rect()
			var cell: Vector2=battle._cell_size()
			var detail:=Rect2(area.position+Vector2(1.6,.7)*cell,Vector2(6.8,4.5)*cell)
			shot.get_region(Rect2i(detail.grow(20))).save_png(OUT+"detail.png")
	if not captured:push_error("No live hit captured");quit(1);return
	assert(first!=root.get_texture().get_image().get_data())
	print("PASS: 40 frames of real seeded expedition, live attacks and impact feedback, native detail crop")
	battle.clear();battle.queue_free();await process_frame;quit()
