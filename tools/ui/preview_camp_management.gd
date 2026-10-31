extends SceneTree
## Isolated camp-management capture; never reads or overwrites player progress.
const Smoke = preload("res://tests/ui/ui_smoke.gd")
class PreviewShell extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass
func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		quit(1)
		return
	call_deferred("_preview")
func _settle() -> void:
	for frame in 8:
		await process_frame
	await RenderingServer.frame_post_draw
func _preview() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.set_script(PreviewShell)
	root.add_child(app)
	app.set_process(false)
	var fixture := Smoke.new()
	fixture.app = app
	fixture.ui = app.view
	fixture._install_visual_fixture()
	app.controller.model.state.camp = 8
	var costs: Dictionary = app.controller.model.snapshot().camp.upgrade
	app.controller.model.state.gold = int(costs.gold)+1250
	app.controller.model.state.wood = int(costs.wood)+280
	app.controller.model.state.materials["iron"] = int(costs.iron)+20
	app.controller.refresh()
	var ui = app.view
	ui._navigate("camp")
	ui.update_progress({"fraction":0.42,"remaining":17.4})
	await _settle()
	var folder := "res://.local/artifacts/camp-management/"
	DirAccess.make_dir_recursive_absolute(folder)
	ui.management_window.get_texture().get_image().save_png(folder+"camp.png")
	ui.management_window.size = ui.management_window.min_size
	await _settle()
	ui.management_window.get_texture().get_image().save_png(folder+"camp-small.png")
	ui.pages.camp.get_node("Scroll").scroll_vertical = 10000
	await _settle()
	ui.management_window.get_texture().get_image().save_png(folder+"camp-small-bottom.png")
	print("CAMP_MANAGEMENT_PREVIEW_COMPLETE")
	quit()
