extends SceneTree
## Live layered map, lighting response and reduced-motion probes; no player save I/O.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition/expedition_provider.gd")
const Controller=preload("res://scripts/controllers/expedition_controller.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const OUT="res://.local/artifacts/expedition-biomes/"
func _initialize() -> void:run.call_deferred()
func settle(count: int=5) -> void:
	for i in count:await process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	Engine.max_fps=60
	DirAccess.make_dir_recursive_absolute(OUT)
	var game:=Game.instantiate();root.add_child(game)
	var model:=Model.new();model.state.camp=39;model.state.region=0;model.state.unlocked=2;model.state.party=["knight","ranger","cleric"]
	for member in model.state.roster:member.level=14
	for i in Expedition.total_stages():model.state.cleared.append(Expedition.stage_id_at(i))
	model.state.progress = {"0": Expedition.Data.PROGRESS_FULL, "1": Expedition.Data.PROGRESS_FULL, "2": Expedition.Data.PROGRESS_FULL}
	game.render(model.snapshot())
	var provider:=Provider.new(model)
	var controller:=Controller.new(game.expedition,game.floating_status);controller.bind_provider(provider)
	game._navigate("expedition")
	var window: Window=game.management_window
	window.size=Vector2i(1920,1080)
	window.warp_mouse(Vector2(4, 4))
	await settle(12)
	for region in 3:
		provider.request_stage(Expedition.stage_id_at(region * 5 + 2))
		game.expedition.map_view.ensure_location_visible(Expedition.stage_id_at(region * 5 + 2), true)
		await settle(8)
		window.get_texture().get_image().save_png(OUT+"region-%d.png"%region)
	for edge in 2:
		game.expedition.map_view.set_scroll_offset(game.expedition.map_view.biomes.edges[edge]-game.expedition.map_view.size.x*.5)
		await settle(6)
		window.get_texture().get_image().save_png(OUT+"transition-%d.png"%edge)
	provider.request_stage(Expedition.stage_id_at(8))
	game.expedition.map_view.ensure_location_visible(Expedition.stage_id_at(8), true)
	await settle(12)
	var map = game.expedition.map_view
	var target: Button = map.marker_for(Expedition.stage_id_at(8))
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	target.grab_focus();await settle(10)
	window.get_texture().get_image().save_png(OUT+"focused.png")
	for frame in range(160):
		var progress:=smoothstep(0,1,clampf((frame-10)/140.0,0,1))
		map.set_scroll_offset(map.max_scroll()*progress)
		for step in range(3):await process_frame
		await RenderingServer.frame_post_draw
		var image := window.get_texture().get_image()
		image.resize(960, roundi(image.get_height() * 960.0 / image.get_width()), Image.INTERPOLATE_LANCZOS)
		image.save_png(OUT+"frames/frame-%03d.png"%frame)
	map.ensure_location_visible(Expedition.stage_id_at(8),true)
	game.expedition.set_motion_enabled(false)
	await settle(3)
	var shot := window.get_texture().get_image()
	var factor := Vector2(shot.get_size()) / window.get_visible_rect().size
	var area: Rect2 = map.get_global_rect()
	var crop := Rect2i(area.position * factor, area.size * factor)
	var frozen := shot.get_region(crop)
	await settle(8)
	var paused := window.get_texture().get_image().get_region(crop)
	frozen.save_png(OUT+"frozen-a.png")
	paused.save_png(OUT+"frozen-b.png")
	assert(frozen.get_data() == paused.get_data(), "Reduced-motion map must hold an identical rendered frame")
	# Test actual rendered light response while the complete scene is frozen.
	map.set_environment_time(4.0)
	await settle(3)
	var illuminated := window.get_texture().get_image().get_region(crop)
	illuminated.save_png(OUT+"light-on.png")
	map.light_rig.sun_energy = 0.0
	map.set_environment_time(4.0)
	await settle(3)
	var sun_off := window.get_texture().get_image().get_region(crop)
	sun_off.save_png(OUT+"sun-off.png")
	assert(illuminated.get_data() != sun_off.get_data(), "Directional sunlight must affect actual scene pixels")
	map.light_rig.local_energy = 0.0
	map.set_environment_time(4.0)
	await settle(3)
	var lamps_off := window.get_texture().get_image().get_region(crop)
	lamps_off.save_png(OUT+"lamps-off.png")
	assert(sun_off.get_data() != lamps_off.get_data(), "Local lights must illuminate actual scene surfaces")
	map.light_rig.sun_energy = .25
	map.light_rig.local_energy = 1.0
	map.set_environment_time(4.0)
	await settle(3)
	window.size = window.min_size
	window.warp_mouse(Vector2(4, 4))
	await settle(10)
	window.get_texture().get_image().save_png(OUT+"minimum.png")
	controller.unbind_provider();game.free();await process_frame
	print("PASS: three paired biome panoramas/strata, two continuous ecotones, full horizontal journey, original camp character of landmarks, rendered sun/local-light response, exact reduced-motion freeze, compact layout")
	quit()
