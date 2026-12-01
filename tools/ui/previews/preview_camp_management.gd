extends SceneTree
## Isolated 1120x700 camp-management capture across courtyard and all 5 sub-rooms;
## never reads or overwrites player progress.

const GameScene = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://tests/test_framework.gd").CalendarFixtureModel


func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		quit(1)
		return
	call_deferred("_preview")


func _settle(frames := 14) -> void:
	for _frame in frames:
		await process_frame
	await RenderingServer.frame_post_draw


func _capture(win: Window, folder: String, filename: String) -> void:
	await _settle()
	win.get_texture().get_image().save_png(folder + filename)


func _preview() -> void:
	var game: Control = GameScene.instantiate()
	root.add_child(game)
	await _settle(10)
	game._navigate("camp")
	game.management_window.size = Vector2i(1120, 700)
	var camp: Control = game.pages.camp
	var model := Model.new()
	model.state.camp = 8
	var costs: Dictionary = model.snapshot().camp.upgrade
	model.state.gold = int(costs.gold) + 1250
	model.state.wood = int(costs.wood) + 280
	model.state.iron = int(costs.iron) + 20
	model.execute("npc_welcome_ack", "2")
	for lv in [2, 3, 4, 5, 6, 7, 8]:
		camp._acked_welcome_tiers[lv] = true
	if camp.welcome_ceremony != null:
		camp.welcome_ceremony.visible = false
	var snap: Dictionary = model.snapshot()
	game.render(snap)
	game.update_progress({"fraction": 0.42, "remaining": 17.4})
	camp.set_environment(Vector3(0.06, 0.12, 0.85), 0, 0.0, 0.18, 620.0, 0, 0.0, 0.0, 0.0, 0.0, Vector3.ZERO)

	var folder := "res://.local/artifacts/camp-management/"
	DirAccess.make_dir_recursive_absolute(folder)
	var win: Window = game.management_window
	await _capture(win, folder, "01_courtyard.png")

	camp.open_drawer("store", true)
	await _capture(win, folder, "02_storehouse.png")
	camp.set_ledger_open(true)
	await _capture(win, folder, "03_storehouse_ledger.png")
	camp.set_ledger_open(false)

	camp.open_drawer("expansion", true)
	await _capture(win, folder, "04_main_hall.png")

	camp.open_drawer("visitors", true)
	var lobby: Variant = snap.get("lobby", [])
	if lobby is Array and not lobby.is_empty():
		var first_entry: Variant = lobby[0]
		var hid := String(first_entry.get("id", "")) if first_entry is Dictionary else String(first_entry)
		if not hid.is_empty():
			camp.select_candidate(hid, false)
			camp.set_recruit_drawer_open(true, false)
	await _capture(win, folder, "05_recruit_teahouse.png")

	camp.open_drawer("neighbors", true)
	await _capture(win, folder, "06_neighbors_veranda.png")

	camp.open_drawer("shop", true)
	await _capture(win, folder, "07_embedded_shop.png")

	print("CAMP_MANAGEMENT_PREVIEW_COMPLETE")
	quit(0)
