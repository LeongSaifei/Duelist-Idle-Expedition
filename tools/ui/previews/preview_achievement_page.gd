extends SceneTree
## Native dense-grid and hover capture using isolated smoke-test saves.
const Smoke = preload("res://tests/ui/shared/ui_smoke.gd")
const Data = preload("res://scripts/models/game_data.gd")
class PreviewShell extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass
var previous_mouse := Vector2i.ZERO
func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		quit(1)
		return
	call_deferred("_preview")
func _settle() -> void:
	for frame in 16:
		await process_frame
	await RenderingServer.frame_post_draw
func _preview() -> void:
	previous_mouse = DisplayServer.mouse_get_position()
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.set_script(PreviewShell)
	root.add_child(app)
	app.set_process(false)
	var fixture := Smoke.new()
	fixture.app = app
	fixture.ui = app.view
	fixture._install_visual_fixture()
	var public_ids: Array = []
	for entry in Data.ACHIEVEMENTS:
		if not bool(entry.get("hidden",false)):
			public_ids.append(str(entry.id))
	app.controller.model.state.achievements = public_ids.slice(0,9)
	app.controller.model.state.camp = 10
	app.controller.refresh()
	var ui = app.view
	ui._navigate("achievements")
	ui.management_window.warp_mouse(Vector2(12,8))
	await _settle()
	var book = ui.achievement_page
	var folder := "res://.local/artifacts/achievements-redesign/"
	DirAccess.make_dir_recursive_absolute(folder)
	ui.management_window.get_texture().get_image().save_png(folder+"achievements.png")
	var fully_visible := 0
	for card in book.cards.values():
		if book.scroll.get_global_rect().encloses(card.panel.get_global_rect()):
			fully_visible += 1
	print("ACHIEVEMENT_GRID columns=%d fully_visible=%d" % [book.sections.columns,fully_visible])
	var card = book.cards.first_party.panel
	var before: Rect2 = card.get_global_rect()
	var event := InputEventMouseMotion.new()
	event.position = before.get_center()
	event.window_id = ui.management_window.get_window_id()
	await fixture.click(card)
	await _settle()
	if card.elevation < 0.95 or card.get_global_rect()!=before:
		push_error("Native achievement hover did not lift a stable card")
		DisplayServer.warp_mouse(previous_mouse)
		quit(2)
		return
	ui.management_window.get_texture().get_image().save_png(folder+"hover.png")
	event.position = Vector2(12,8)
	ui.management_window.warp_mouse(event.position)
	ui.management_window.push_input(event,true)
	await _settle()
	if card.elevation > 0.01 or card.is_processing():
		push_error("Clicked achievement stayed raised after the pointer left")
		DisplayServer.warp_mouse(previous_mouse)
		quit(3)
		return
	ui.management_window.size = ui.management_window.min_size
	await _settle()
	ui.management_window.get_texture().get_image().save_png(folder+"small.png")
	DisplayServer.warp_mouse(previous_mouse)
	print("ACHIEVEMENT_PREVIEW_COMPLETE native hover and stable geometry passed")
	quit()
