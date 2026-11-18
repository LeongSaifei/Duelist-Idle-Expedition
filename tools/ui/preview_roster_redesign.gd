extends SceneTree
## Isolated roster screenshot and actual viewport drag/drop regression.
## Godot --path . --script tools/ui/preview_roster_redesign.gd -- --smoke-test [--drag-smoke]
const Smoke = preload("res://tests/ui/ui_smoke.gd")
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
	for index in 6:
		await process_frame
	await RenderingServer.frame_post_draw
func _motion(window: Window, point: Vector2, held := false) -> void:
	window.warp_mouse(point)
	var event := InputEventMouseMotion.new()
	event.window_id = window.get_window_id()
	event.position = point
	event.relative = Vector2(20,20)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	window.push_input(event,true)
func _button(window: Window, point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.window_id = window.get_window_id()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	window.push_input(event,true)
func _drag(window: Window, source: Control, target: Control) -> bool:
	window.grab_focus()
	await create_timer(0.2).timeout
	var from := source.get_global_rect().get_center()
	var to := target.get_global_rect().get_center()
	_motion(window,from)
	await _settle()
	_button(window,from,true)
	await process_frame
	for index in range(1,9):
		_motion(window,from.lerp(to,index/8.0),true)
		await process_frame
	await _settle()
	var dragging := window.gui_is_dragging()
	_button(window,to,false)
	await _settle()
	return dragging
func _preview() -> void:
	previous_mouse = DisplayServer.mouse_get_position()
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.set_script(PreviewShell)
	root.add_child(app)
	app.set_process(false)
	var ui = app.view
	var fixture := Smoke.new()
	fixture.app = app
	fixture.ui = ui
	fixture._install_visual_fixture()
	app.controller.model.state.camp = 12
	app.controller.refresh()
	ui._navigate("roster")
	ui._filter_roster(1)
	ui._select_hero("knight")
	await _settle()
	if ui.refs.hero_role.visible and ui.refs.hero_role.get_visible_line_count() < ui.refs.hero_role.get_line_count():
		push_error("Native information rail clips the level line")
		DisplayServer.warp_mouse(previous_mouse)
		quit(8)
		return
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/roster-redesign")
	ui.management_window.get_texture().get_image().save_png("res://.local/artifacts/roster-redesign/roster.png")
	var initial_window_size: Vector2i = ui.management_window.size
	if OS.get_cmdline_user_args().has("--drag-smoke"):
		if OS.get_cmdline_user_args().has("--compact-drag-smoke"):
			ui.management_window.size = ui.management_window.min_size
			await _settle()
		var cleric = ui.roster_cards["Humans/Knight/Paladin"]
		var lineup = ui.refs.roster_browser.lineup
		var dragged := await _drag(ui.management_window,cleric,lineup.slots.get_child(2))
		if not dragged or ui.modal.visible or not app.controller.model.state.party.has("cleric") or app.controller.model.running:
			push_error("Native deployment drag did not take effect immediately")
			DisplayServer.warp_mouse(previous_mouse)
			quit(1)
			return
		var recalled = lineup.slots.get_child(2)
		dragged = await _drag(ui.management_window,recalled,ui.refs.roster_browser.index_view)
		if not dragged or ui.modal.visible or app.controller.model.state.party.has("cleric") or app.controller.model.running:
			push_error("Native recall drag did not take effect immediately")
			DisplayServer.warp_mouse(previous_mouse)
			quit(2)
			return
		print("NATIVE_ROSTER_DRAG_PASSED immediate deploy/recall; no modal; battle remains idle")
	ui.management_window.size = initial_window_size
	await _settle()
	# The residence keeps idle playback without an action menu.
	var browser = ui.refs.roster_browser
	var stage: Control = browser.portrait_view.stage
	_motion(ui.management_window,stage.get_global_rect().get_center())
	var context := InputEventMouseButton.new()
	context.window_id = ui.management_window.get_window_id()
	context.position = stage.get_global_rect().get_center()
	context.button_index = MOUSE_BUTTON_RIGHT
	context.pressed = true
	ui.management_window.push_input(context,true)
	await _settle()
	if browser.has_node("AnimationMenu") or not browser.portrait_view.idle_only or browser.portrait_view.preview.actor.animation != browser.portrait_view.library.default_action(browser.portrait_view.character_id):
		push_error("Residence right click must keep the idle portrait without an action menu")
		DisplayServer.warp_mouse(previous_mouse)
		quit(6)
		return
	print("NATIVE_RESIDENCE_IDLE_PASSED")
	ui.management_window.size = ui.management_window.min_size
	await _settle()
	ui.management_window.get_texture().get_image().save_png("res://.local/artifacts/roster-redesign/roster-small.png")
	DisplayServer.warp_mouse(previous_mouse)
	print("ROSTER_PREVIEW_COMPLETE")
	quit()
