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
		var popup := tooltip_popup(root)
		var shown := false
		if popup != null:
			for text in popup.find_children("*", "Label", true, false):
				shown = shown or text.text == label.tooltip_text
		check(shown, "native tooltip displays exact stock and resource purpose: " + str(entry.key))
	game.free()
	await process_frame
	DisplayServer.warp_mouse(previous_mouse)
	print("RESOURCE_HOVER_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
