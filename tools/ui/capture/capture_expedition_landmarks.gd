extends SceneTree
## Native shader frames and live map UI; isolated in-memory progress, no save I/O.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition/expedition_provider.gd")
const Controller=preload("res://scripts/controllers/expedition_controller.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const OUT="res://.local/artifacts/expedition-landmarks/"
func _initialize() -> void:run.call_deferred()
func settle(count: int=5) -> void:
	for i in count:await process_frame
	await RenderingServer.frame_post_draw
func map_image(window: Window,map: Control) -> Image:
	var image:=window.get_texture().get_image()
	var factor:=Vector2(image.get_size())/window.get_visible_rect().size
	var area:=map.get_global_rect()
	return image.get_region(Rect2i(area.position*factor,area.size*factor))
func save_map(window: Window,map: Control,path: String) -> void:
	map_image(window,map).save_png(path)
func run() -> void:
	Engine.max_fps=60;DirAccess.make_dir_recursive_absolute(OUT+"motion/")
	var game:=Game.instantiate();root.add_child(game)
	var model:=Model.new();model.state.camp=23;model.state.region=1;model.state.unlocked=1;model.state.party=["knight","ranger","cleric"]
	for member in model.state.roster:member.level=14
	for i in range(5,9):model.state.cleared.append(Expedition.stage_id_at(i))
	game.render(model.snapshot())
	var provider:=Provider.new(model);var page=game.expedition
	var controller:=Controller.new(page,game.floating_status);controller.bind_provider(provider)
	game._navigate("expedition");provider.request_stage(Expedition.stage_id_at(8))
	var window: Window=game.management_window;window.size=Vector2i(1920,1080)
	await settle(12)
	page.set_motion_enabled(false);var map=page.map_view
	window.get_texture().get_image().save_png(OUT+"preparation.png")
	save_map(window,map,OUT+"map.png")
	# Sample the real Compatibility renderer at deterministic animation times.
	# This produces a reproducible 12-second film without reading a player save.
	for frame in range(72):
		var time:=float(frame)/6.0
		map._clock=time;map._landscape.set_shader_parameter("clock_seconds",time);map._mist.set_shader_parameter("clock_seconds",time)
		await settle(1);save_map(window,map,OUT+"motion/frame-%03d.png"%frame)
	# A frozen shader frame must produce identical pixels across elapsed frames.
	await settle(2);var frozen:=map_image(window,map)
	await settle(6);var stable:=map_image(window,map)
	frozen.save_png(OUT+"frozen-a.png");stable.save_png(OUT+"frozen-b.png")
	if frozen.get_data()!=stable.get_data():
		push_error("Reduced-motion map moved while frozen; clock=%s motion=%s"%[map._clock,map.motion_enabled]);quit(1);return
	window.size=Vector2i(1600,900);await settle(10)
	window.get_texture().get_image().save_png(OUT+"compact.png")
	window.size=window.min_size;await settle(10)
	map.ensure_location_visible(str(map.markers[2].get_meta("location_id")), true);await settle(5)
	window.get_texture().get_image().save_png(OUT+"minimum-route.png")
	assert(window.get_visible_rect().encloses(page.start_button.get_global_rect()))
	controller.unbind_provider();game.free();await process_frame
	print("PASS: illustrated landmarks, native shader motion frames, frozen-frame stability, compact and scrolled minimum UI")
	quit()
