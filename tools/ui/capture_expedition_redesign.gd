extends SceneTree
## Isolated real preparation -> resource loading -> combat, without a player save.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition/expedition_provider.gd")
const Controller=preload("res://scripts/controllers/expedition_controller.gd")
const Expedition=preload("res://scripts/models/expedition/expedition.gd")
const OUT="res://.local/artifacts/expedition-redesign/"
func _initialize() -> void:run.call_deferred()
func settle(count: int=5) -> void:
	for i in count:await process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	Engine.max_fps=60
	DirAccess.make_dir_recursive_absolute(OUT)
	var game:=Game.instantiate();root.add_child(game)
	var model:=Model.new();model.state.camp=23;model.state.region=1;model.state.unlocked=1;model.state.party=["knight","ranger"]
	for member in model.state.roster:member.level=14
	for i in range(4):model.state.cleared.append(Expedition.stage_id_at(5+i))
	game.render(model.snapshot())
	var provider:=Provider.new(model)
	var controller:=Controller.new(game.expedition,game.floating_status);controller.bind_provider(provider)
	game._navigate("expedition")
	var window: Window=game.management_window
	window.size=Vector2i(1920,1080)
	await settle(12)
	window.get_texture().get_image().save_png(OUT+"entry.png")
	provider.request_stage(Expedition.stage_id_at(8));await settle(8)
	window.get_texture().get_image().save_png(OUT+"preparation.png")
	game.expedition.team_button.pressed.emit();await settle()
	window.get_texture().get_image().save_png(OUT+"formation.png")
	game.expedition.close_formation()
	game.expedition.start_button.pressed.emit()
	var guard:=0
	while not game.expedition.battle_running and guard<600:
		await process_frame;guard+=1
	assert(provider.team_phase() == Provider.TeamPhase.DEPLOYMENT, "Departure did not reach deployment")
	window.get_texture().get_image().save_png(OUT+"deployment.png")
	provider.confirm_deployment()
	assert(provider.run.active(), "Deployment did not start combat")
	for i in range(210):provider.tick(1.0/60.0)
	await settle(8)
	window.get_texture().get_image().save_png(OUT+"battle.png")
	provider.abort_run();await settle(6)
	window.size=window.min_size;await settle(10)
	window.get_texture().get_image().save_png(OUT+"minimum.png")
	game.expedition.team_button.pressed.emit();await settle()
	window.get_texture().get_image().save_png(OUT+"formation-minimum.png")
	controller.unbind_provider();game.free();await process_frame
	print("PASS: native formation shelf and preparation, selected stage, deployment, live battle, minimum layout")
	quit()
