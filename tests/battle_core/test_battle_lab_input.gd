extends SceneTree
var lab: Control
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")
	create_timer(25.0).timeout.connect(func(): push_error("Input test watchdog"); quit(1))

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS INPUT: " + label)
	else:
		failures += 1
		push_error("FAIL INPUT: " + label)

func _mouse(position: Vector2, button: int, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button
	event.pressed = down
	root.push_input(event, true)
	await process_frame

func _click(position: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	await _mouse(position, button, true)
	await _mouse(position, button, false)

func _cell_position(cell: Vector2i) -> Vector2:
	var board = lab.get("_board")
	var map: Dictionary = lab.get("_map")
	var cells := Vector2(float(map.width), float(map.height))
	var scale_value: float = minf((board.size.x - 16.0) / cells.x, (board.size.y - 16.0) / cells.y)
	return board.global_position + (board.size - cells * scale_value) * 0.5 + (Vector2(cell) + Vector2(0.5, 0.5)) * scale_value

func _run() -> void:
	lab = load("res://tools/battle_lab/legacy/battle_lab.tscn").instantiate()
	root.add_child(lab)
	await process_frame
	await process_frame
	var placements: Array = lab.get("_placements")
	var first: Dictionary = placements[0].duplicate(true)
	var source := Vector2i(first.position)
	var source_screen := _cell_position(source)
	await _click(source_screen, MOUSE_BUTTON_RIGHT)
	check(lab.get("_placements").size() == 7, "right mouse event routes through viewport and deletes unit")
	await _click(source_screen)
	check(lab.get("_placements").size() == 8, "left mouse event routes through viewport and deploys unit")
	var moving: Dictionary = lab._unit_at_cell(source)
	var moved_id: String = moving.id
	var destination := Vector2i(0, 0)
	check(lab._unit_at_cell(destination).is_empty(), "drag destination is initially empty")
	await _mouse(source_screen, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = _cell_position(destination)
	motion.global_position = motion.position
	motion.relative = motion.position - source_screen
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	await process_frame
	await _mouse(motion.position, MOUSE_BUTTON_LEFT, false)
	check(lab._placement_by_id(moved_id).position == Vector2(0.5, 0.5), "mouse press/motion/release performs drag and snap")
	var blue: Dictionary = {}
	for placement in lab.get("_placements"):
		if placement.team == "blue":
			blue = placement
			break
	await _click(_cell_position(Vector2i(blue.position)))
	check(lab.get("_selected_team") == "blue" and lab.get("_team_option").selected == 1, "clicking blue unit automatically selects blue editing team")
	await _click(lab.get("_start_button").get_global_rect().get_center())
	check(lab.get("_phase") == "running", "mouse click on start button begins match")
	await _click(lab.get("_pause_button").get_global_rect().get_center())
	check(lab.get("_phase") == "paused", "mouse click on pause freezes match")
	var sim = lab.get("_sim")
	if sim == null:
		quit(1)
		return
	var tick_before: int = sim.snapshot().tick
	await _click(lab.get("_step_button").get_global_rect().get_center())
	check(sim.snapshot().tick == tick_before + 1, "mouse click on step advances exactly one tick")
	await _click(source_screen, MOUSE_BUTTON_RIGHT)
	check(lab.get("_placements").size() == 8, "paused board ignores mouse deletion")
	await _click(lab.get("_reset_button").get_global_rect().get_center())
	check(lab.get("_phase") == "prep" and lab.get("_placements").size() == 8, "mouse reset returns to editable prebattle roster")
	# Verify rescaled input mapping after changing window size.
	root.size = Vector2i(1440, 900)
	await process_frame
	await process_frame
	await _click(_cell_position(Vector2i(0, 0)), MOUSE_BUTTON_RIGHT)
	check(lab.get("_placements").size() == 7, "viewport resize preserves input-to-cell mapping")
	print("INPUT RESULT: %d checks, %d failures" % [checks, failures])
	lab.queue_free()
	await process_frame
	quit(failures)
