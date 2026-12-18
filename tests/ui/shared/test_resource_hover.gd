extends SceneTree
## Native pointer delivery and rendered tooltips; never opens a player save.
const Game = preload("res://scenes/ui/game_view.tscn")
const Model = preload("res://scripts/models/game_model.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if value:print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

func tooltip_popup(node: Node) -> PopupPanel:
	for child in node.get_children(true):
		if child is PopupPanel and child.visible:return child
		var found := tooltip_popup(child)
		if found != null:return found
	return null

func expect_name(point: Vector2, expected: String) -> void:
	root.warp_mouse(point)
	await create_timer(.12).timeout
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.window_id = root.get_window_id()
	root.push_input(motion, true)
	await create_timer(.85).timeout
	var popup := tooltip_popup(root)
	var labels := []
	if popup != null:
		for label in popup.find_children("*", "Label", true, false):
			labels.append(label.text)
	check(labels.has(expected), "native icon name %s in %s" % [expected, labels])


func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: resource hover requires native pointer and tooltip windows")
		quit()
		return
	var previous_mouse := DisplayServer.mouse_get_position()
	var game := Game.instantiate()
	root.add_child(game)
	var model := Model.new()
	model.state.gold = 999951234
	model.state.wood = 10000000000
	game.render(model.snapshot())
	game._return_to_camp()
	for frame in 12:await process_frame
	root.grab_focus()
	await create_timer(.2).timeout
	for entry in game.camp_dock.RESOURCES:
		var label: Label = game.refs[entry.key]
		if not label.visible:continue
		var point := label.get_global_rect().get_center()
		root.warp_mouse(point)
		# Let the platform's warp event settle before delivering viewport input.
		await create_timer(.12).timeout
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.window_id = root.get_window_id()
		root.push_input(motion, true)
		await create_timer(.8).timeout
		check(root.gui_get_hovered_control() == label, "amount receives pointer hover: " + str(entry.key))
		check(tooltip_popup(root) == null and label.tooltip_text.is_empty(),
			"stock has no tooltip: " + str(entry.key))
	await expect_name(game.refs.gold_icon.get_global_rect().get_center(), "金币")
	root.warp_mouse(Vector2(4, 4))
	await create_timer(.3).timeout
	game.free()
	var ui = preload("res://scripts/views/shared/widgets/ui_theme.gd")
	var row := preload("res://scripts/views/shared/widgets/resource_text.gd").new()
	root.add_child(row)
	row.position = Vector2(100, 100)
	row.size = Vector2(400, 36)
	row.set_description("[[icon:metals]] 2")
	var button := Button.new()
	root.add_child(button)
	button.position = Vector2(100, 24)
	button.size = Vector2(300, 48)
	ui.set_copy(button, "[[icon:wood]] 5   [[icon:iron]] 3")
	for frame in 8: await process_frame
	await expect_name(row.position + Vector2(7, 8), "秘银")
	var copy: Control = button.get_meta(&"_level_copy")
	check(copy._layout.icon_bounds.size() == 2, "both button icons have hit regions")
	for id: int in copy._layout.icon_bounds:
		var point: Vector2 = copy.global_position + copy._layout.icon_bounds[id].get_center()
		await expect_name(point, ["木材", "铁锭"][id])
		button.toggle_mode = true
		button.button_pressed = false
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = point
			click.window_id = root.get_window_id()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			root.push_input(click, true)
		check(button.button_pressed, "click passes through resource icon")
	button.free()
	row.free()
	await process_frame
	DisplayServer.warp_mouse(previous_mouse)
	print("RESOURCE_HOVER_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
