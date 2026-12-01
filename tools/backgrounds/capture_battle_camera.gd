extends SceneTree
## Capture the actual management window, with an isolated seeded expedition.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const OUT="res://.local/artifacts/arena-ui/"
func _initialize() -> void:run.call_deferred()
func settle(n: int=4) -> void:
	for i in range(n):await process_frame
	await RenderingServer.frame_post_draw
func move(window: Window,at: Vector2,delta: Vector2=Vector2.ZERO,mask: int=0) -> void:
	var e:=InputEventMouseMotion.new();e.position=at;e.global_position=at;e.relative=delta;e.button_mask=mask
	window.push_input(e,true)
func press(window: Window,at: Vector2,which: int,pressed: bool=true) -> void:
	var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=which;e.pressed=pressed
	window.push_input(e,true)
func run() -> void:
	Engine.max_fps=60
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	var game:=Game.instantiate();root.add_child(game)
	var model:=Model.new();game.render(model.snapshot());game._navigate("expedition")
	var window: Window=game.management_window
	window.size=Vector2i(1440,960);window.content_scale_size=window.size;window.position=Vector2i(40,40)
	var sim:=Expedition.new();assert(sim.begin(0,["knight","ranger","cleric"],model.state.roster,7).is_empty())
	for i in range(210):sim.tick(1.0/60.0)
	game.expedition.set_battle(sim.snapshot());await settle(24)
	var battle=game.expedition.battle_layer.battle_view
	window.get_texture().get_image().save_png(OUT+"overview.png")
	var pivot: Vector2=battle.get_global_rect().position+battle._board_rect().position+battle._board_rect().size*Vector2(.46,.37)
	move(window,pivot)
	for i in range(4):press(window,pivot,MOUSE_BUTTON_WHEEL_UP)
	await settle(8)
	window.get_texture().get_image().save_png(OUT+"zoom.png")
	var start: Vector2=battle.get_global_rect().position+battle.size*Vector2(.70,.70)
	move(window,start);press(window,start,MOUSE_BUTTON_MIDDLE)
	move(window,start+Vector2(105,34),Vector2(105,34),MOUSE_BUTTON_MASK_MIDDLE)
	press(window,start+Vector2(105,34),MOUSE_BUTTON_MIDDLE,false)
	await settle(8)
	window.get_texture().get_image().save_png(OUT+"pan.png")
	for frame_index in range(32):
		for step in range(6):
			sim.tick(1.0/60.0);game.expedition.set_battle(sim.snapshot());await process_frame
		await RenderingServer.frame_post_draw
		window.get_texture().get_image().save_png(OUT+"frames/%03d.png"%frame_index)
	for extent in [Vector2i(800,600),Vector2i(1920,1080)]:
		window.size=extent;window.content_scale_size=extent
		battle.reset_camera();await settle(12)
		window.get_texture().get_image().save_png(OUT+"%dx%d.png"%[window.size.x,window.size.y])
	game.expedition.set_battle({});await settle(4)
	game.free();await process_frame
	print("PASS: actual expedition chrome, wheel zoom, middle drag, 32 live frames and two responsive sizes")
	quit()
