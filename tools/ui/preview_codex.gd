extends SceneTree
## 异闻图鉴 3.0「博物标本木匣 × 贴裱图版」原生 1120×700 实窗截图巡检脚本（隔离内存模型，绝不读写玩家存档）。
const Game = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
const Provider = preload("res://scripts/models/expedition_provider.gd")
const Controller = preload("res://scripts/controllers/expedition_controller.gd")
const Expedition = preload("res://scripts/models/expedition.gd")

const OUT_DIR := "res://.local/artifacts/codex-preview"

func _initialize() -> void:
	call_deferred("_run")


func _settle(frames := 8) -> void:
	for i in frames:
		await process_frame


func _capture_window(window: Window, filename: String) -> void:
	await _settle(6)
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(OUT_DIR.path_join(filename))
		print("SAVED: ", OUT_DIR.path_join(filename), " ", image.get_size())


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var game := Game.instantiate()
	root.add_child(game)
	var model := Model.new()
	model.record_codex_defeat([
		"Monsters/Swamp/Infiltrator",
		"Monsters/Undead/Scout",
		"Monsters/Void/Colossus",
		"Monsters/Swamp/FungalGiant",
	])
	model.record_codex_defeat(["Monsters/Swamp/Infiltrator", "Monsters/Swamp/Infiltrator", "Monsters/Swamp/FungalGiant"])
	model.record_codex_encounter(["Monsters/Void/VoidMage", "Monsters/Swamp/Basilisk"])
	model.mark_codex_read("monsters", "Monsters/Swamp/Infiltrator")
	model.mark_codex_read("monsters", "Monsters/Undead/Scout")
	model.state.cleared = [Expedition.stage_id_at(0), Expedition.stage_id_at(1)]
	game.render(model.snapshot())
	game.refs.motion.set_pressed(true)
	await _settle(10)

	await _capture_window(game.get_window(), "01-camp-dock-three-tabs.png")
	var standard_size := Vector2i(2240, 1400)

	game._navigate("codex")
	game.management_window.size = standard_size
	await _capture_window(game.management_window, "02-codex-monsters-gallery.png")

	game.codex_page.open_entry("monsters", "Monsters/Swamp/FungalGiant", false, "expedition")
	await _capture_window(game.management_window, "03-codex-monster-drawer-boss.png")

	game.codex_page.clear_return_origin()
	game.codex_page.open_entry("monsters", "Monsters/Undead/Banshee")
	await _capture_window(game.management_window, "04-codex-monster-drawer-unseen.png")

	game.codex_page.close_detail()
	game.codex_page._select_volume("humans", true)
	await _capture_window(game.management_window, "05-codex-humans-gallery.png")

	game.codex_page.open_entry("humans", "Humans/Knight/Bulwark", false, "roster")
	await _capture_window(game.management_window, "06-codex-human-drawer.png")

	game.codex_page.set_climate_chronicle({
		"phenomena": ["rainbow", "full_moon", "morning_mist"],
		"occasions": ["spring_new_year", "mid_autumn"],
		"terms": ["立春", "雨水", "惊蛰", "春分"],
	})
	game.codex_page.open_almanac_chronicle("", "")
	await _capture_window(game.management_window, "08-codex-almanac-chronicle.png")

	var provider := Provider.new(model)
	var controller := Controller.new(game.expedition, game.floating_status)
	controller.bind_provider(provider)
	game._navigate("expedition")
	game.management_window.size = standard_size
	provider.request_stage(Expedition.stage_id_at(4))
	await _capture_window(game.management_window, "07-expedition-war-letter-codex.png")
	controller.unbind_provider()

	game.queue_free()
	await _settle(2)
	quit(0)
