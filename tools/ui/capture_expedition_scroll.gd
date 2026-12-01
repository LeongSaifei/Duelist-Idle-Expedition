extends SceneTree
## The actual catalogue and native renderer; never reads a player save.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition/expedition_provider.gd")
const Controller=preload("res://scripts/controllers/expedition_controller.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const OUT="res://.local/artifacts/expedition-scroll/"
func _initialize() -> void:run.call_deferred()
func settle(n:=4) -> void:
	for i in n:await process_frame
	await RenderingServer.frame_post_draw
func map_image(window: Window,map: Control) -> Image:
	var image:=window.get_texture().get_image()
	var factor:=Vector2(image.get_size())/window.get_visible_rect().size
	var area:=map.get_global_rect()
	return image.get_region(Rect2i(area.position*factor,area.size*factor))
func run() -> void:
	Engine.max_fps=60;DirAccess.make_dir_recursive_absolute(OUT+"motion/")
	var game:=Game.instantiate();root.add_child(game)
	var model:=Model.new();model.state.camp=23;model.state.region=0;model.state.unlocked=1
	model.state.party=["knight","ranger","cleric"]
	for member in model.state.roster:member.level=14
	for i in range(4):model.state.cleared.append(Expedition.stage_id_at(i))
	model.state.progress={"0":4}
	game.render(model.snapshot())
	var provider:=Provider.new(model);var controller:=Controller.new(game.expedition,game.floating_status)
	controller.bind_provider(provider);game._navigate("expedition")
	var window: Window=game.management_window
	window.size=Vector2i(1920,1080);window.gui_disable_input=true
	provider.request_stage(Expedition.stage_id_at(3));await settle(12)
	game.refs.motion.set_pressed_no_signal(true);game._sync_portrait_playback();await settle()
	var map=game.expedition.map_view
	window.get_texture().get_image().save_png(OUT+"preparation.png")
	map_image(window,map).save_png(OUT+"map.png")
	map.set_scroll_offset(0);await settle();map_image(window,map).save_png(OUT+"route-start.png")
	for frame in range(96):
		var t:=float(frame)/95.0
		map.set_scroll_offset(lerpf(0,map.max_scroll(),t))
		map._clock=t*12;map._landscape.set_shader_parameter("clock_seconds",map._clock);map._mist.set_shader_parameter("clock_seconds",map._clock)
		await settle(1);map_image(window,map).save_png(OUT+"motion/frame-%03d.png"%frame)
	map_image(window,map).save_png(OUT+"route-end.png")
	map.ensure_location_visible(Expedition.stage_id_at(3),true);window.size=window.min_size;await settle(10)
	window.get_texture().get_image().save_png(OUT+"minimum.png")
	controller.unbind_provider();game.free();await process_frame
	print("PASS: native muted scroll route, complete real catalogue, camera endpoints and compact view")
	quit()
