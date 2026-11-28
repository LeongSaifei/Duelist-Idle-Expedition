extends "res://tests/ui/test_resource_hover.gd"
## Real popup text across native management, receipt and floating windows.
var capture_dir := ""

func frames() -> void:
	for frame in 8:await process_frame

func hover_label(label: Label, description: String, expects_popup := true) -> void:
	var window := label.get_window()
	var ancestor := label.get_parent()
	while ancestor != window and ancestor != null:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(label)
			await frames()
		ancestor = ancestor.get_parent()
	check(label.is_visible_in_tree(), "tooltip target is visible: " + description)
	window.grab_focus()
	# Hover the actual text, rather than the empty centre of an expanded label.
	var point := label.global_position + Vector2(minf(24,label.size.x*0.5),label.size.y*0.5)
	window.warp_mouse(point)
	await create_timer(.12).timeout
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.window_id = window.get_window_id()
	window.push_input(motion, true)
	await create_timer(.8).timeout
	var popup := tooltip_popup(window)
	var shown := false
	if popup != null:
		for text in popup.find_children("*", "Label", true, false):
			shown = shown or text.text == label.tooltip_text
	if expects_popup and not shown:
		var popup_text: Array[String]=[]
		if popup!=null:
			for text in popup.find_children("*","Label",true,false):popup_text.append(text.text)
		print("TOOLTIP_DETAIL target=%s rect=%s hover=%s expected=%s popup=%s" % [description,str(label.get_global_rect()),str(window.gui_get_hovered_control()),label.tooltip_text,str(popup_text)])
	# The visible native popup is the result being tested; it can clear the source
	# window's hovered-control state when the OS activates its separate window.
	if expects_popup:
		check(shown, "native popup shows the label's full explanation: " + description)
	else:
		check(popup == null and label.tooltip_text.is_empty(), "label has no popup: " + description)
	if not capture_dir.is_empty():
		await RenderingServer.frame_post_draw
		window.get_texture().get_image().save_png(capture_dir + "/" + description + ".png")
	# Close the native tooltip before the next step reparents or resizes a window.
	# Leaving it active can deliver a stale macOS sub-window update after navigation.
	window.warp_mouse(Vector2(4,4))
	var leave := InputEventMouseMotion.new()
	leave.position=Vector2(4,4)
	leave.window_id=window.get_window_id()
	window.push_input(leave,true)
	if is_instance_valid(popup):popup.hide()
	await frames()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: label tooltip checks require native windows")
		quit()
		return
	capture_dir = OS.get_environment("TOOLTIP_CAPTURE_DIR")
	if not capture_dir.is_empty():DirAccess.make_dir_recursive_absolute(capture_dir)
	var previous_mouse := DisplayServer.mouse_get_position()
	var game := Game.instantiate()
	root.add_child(game)
	var model := Model.new()
	model.state.materials.dust = 1
	game.render(model.snapshot())
	game._navigate("camp")
	game.management_window.size = Vector2i(1920, 1080)
	await frames()
	await hover_label(game.pages.camp.overview.get_node("CampTimer"), "camp-income")
	game.pages.camp.open_drawer("store")
	await frames()
	for tile in game.pages.camp.materials.get_children():
		if tile.tooltip_text.begins_with("星尘"):
			await hover_label(tile.get_node("Body/Rate"), "inactive-material")
	game.pages.camp.open_drawer("visitors")
	await frames()
	for label in game.pages.camp.visitors.find_children("*", "Label", true, false):
		if label.tooltip_text.begins_with("体质"):
			await hover_label(label, "candidate-talents")
			break
	game._navigate("roster")
	game._filter_roster(1)
	game._select_hero("knight")
	await frames()
	var browser = game.refs.roster_browser
	await hover_label(game.refs.roster_count, "roster-count")
	await hover_label(game.talent_attempt, "fixed-talent")
	await hover_label(game.talent_rows.get_child(0).get_child(1), "talent-multiplier")
	browser.journal_tabs.current_tab = 0
	await frames()
	await hover_label(browser.stat_rows[0].get_parent(), "stat-slot")
	browser.journal_tabs.current_tab = 1
	await frames()
	await hover_label(browser.equipment_scroll.get_child(0).get_node("Context"), "equipment-context")
	game._navigate("achievements")
	await frames()
	await hover_label(game.achievement_page.summary, "public-achievements", false)
	var provider = preload("res://scripts/models/expedition_provider.gd").new(model)
	var controller = preload("res://scripts/controllers/expedition_controller.gd").new(game.expedition, game.floating_status)
	controller.bind_provider(provider)
	provider.request_stage(preload("res://scripts/models/expedition.gd").stage_id_at(0))
	game._navigate("expedition")
	game.management_window.size = Vector2i(1120, 700)
	await frames()
	await hover_label(game.expedition.stage_name, "departure-summary")
	game.expedition.set_battle({"finished":true,"settlement":{"won":true,"first_clear":true,"gold":8,"wood":4,"metals":0,"metals_overflow":1}})
	await frames()
	await hover_label(game.expedition.battle_layer.settle_note, "settlement-overflow")
	game.offline_reward = {"seconds":60,"gold":10,"wood":4}
	game.show_offline()
	await frames()
	await hover_label(game.refs.offline_receipt.status, "offline-status")
	game._close_modal()
	controller.unbind_provider()
	game._set_compact(true)
	await frames()
	await hover_label(game.floating_status.heading, "floating-heading")
	game.free()
	await process_frame
	DisplayServer.warp_mouse(previous_mouse)
	print("LABEL_TOOLTIP_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
