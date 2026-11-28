extends SceneTree

var failures := 0
var checks := 0
var lab: Control

func _initialize() -> void:
	call_deferred("_run")
	create_timer(30.0).timeout.connect(func(): push_error("Lab smoke watchdog timeout"); quit(1))

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	var packed = load("res://tools/battle_lab/legacy/battle_lab.tscn")
	if packed == null:
		push_error("Battle lab scene failed to load")
		quit(1)
		return
	lab = packed.instantiate()
	root.add_child(lab)
	await process_frame
	await process_frame
	lab.set_process(false)
	check(lab.get("_phase") == "prep", "lab starts in preparation")
	var original: Array = lab.get("_placements").duplicate(true)
	check(original.size() == 8, "default demonstration has four units on each team")
	var board = lab.get("_board")
	check(board.size.x > 200 and board.size.y > 200, "board has visible usable area")
	check(board.editable, "board editable during preparation")
	var definitions: Dictionary = lab.get("_defs").duplicate(true)
	check(lab.get("_time_seed_check").button_pressed and not lab.get("_seed_edit").editable, "time seed enabled by default")
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "running", "start button starts model")
	check(not board.editable and not lab.get("_max_spin").editable, "battle locks board and roster controls")
	var sim = lab.get("_sim")
	check(sim != null, "model attached to test lab")
	var first_seed: int = sim.snapshot().random_seed
	check(first_seed > 0 and lab.get("_seed_edit").text == str(first_seed), "generated time seed is displayed and recorded in model")
	check(lab.get("_time_seed_check").disabled and not lab.get("_seed_edit").editable, "running match locks seed controls")
	if sim == null:
		quit(1)
		return
	lab.get("_pause_button").pressed.emit()
	check(lab.get("_phase") == "paused", "pause button pauses")
	var limit_before: int = lab.get("_max_units")
	lab._on_max_units_changed(99.0)
	check(lab.get("_max_units") == limit_before, "paused max-unit callback cannot mutate roster rules")
	lab.set("_pending_map_index", 1)
	lab._on_map_dialog_confirmed()
	check(lab.get("_map_index") == 0 and lab.get("_placements") == original, "stale map confirmation cannot clear a running or paused roster")
	var before_tick: int = sim.snapshot().tick
	lab._process(0.5)
	check(sim.snapshot().tick == before_tick, "paused frame does not advance simulation")
	lab.get("_step_button").pressed.emit()
	check(sim.snapshot().tick == before_tick + 1, "single step advances exactly one fixed tick")
	lab._on_cell_clicked(Vector2i(0, 0), MOUSE_BUTTON_RIGHT)
	lab._on_param_changed(9999.0, "tank", "hp")
	check(lab.get("_placements") == original and lab.get("_defs") == definitions, "pause cannot delete units or mutate class definitions")
	lab.get("_reset_button").pressed.emit()
	check(lab.get("_phase") == "prep" and lab.get("_sim") == null, "reset removes runtime model and returns preparation")
	check(lab.get("_placements") == original, "reset restores prebattle deployment")
	lab._on_cell_clicked(Vector2i(original[0].position), MOUSE_BUTTON_RIGHT)
	lab.get("_reset_button").pressed.emit()
	check(lab.get("_placements") == original, "repeated reset still restores the latest prebattle snapshot after preparation edits")
	check(board.battle_snapshot.is_empty(), "reset clears runtime board snapshot")
	# Restart once in automatic mode to verify a new seed, then reuse it explicitly.
	lab.get("_start_button").pressed.emit()
	var second_seed: int = lab.get("_sim").snapshot().random_seed
	check(second_seed > first_seed, "new automatic battle gets a new time seed")
	lab.get("_reset_button").pressed.emit()
	lab.get("_time_seed_check").button_pressed = false
	check(lab.get("_seed_edit").editable, "disabling time seed enables fixed seed input")
	lab.get("_seed_edit").text = "invalid"
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "prep", "invalid seed blocks battle")
	lab.get("_seed_edit").text = "9223372036854775808"
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "prep", "overflowing seed blocks battle")
	lab.get("_seed_edit").text = "+00012345"
	var speed_results: Array = []
	for speed_index in range(3):
		lab._on_speed_selected(speed_index)
		lab.get("_start_button").pressed.emit()
		var guard := 0
		while lab.get("_phase") == "running" and guard < 18000:
			lab._process(1.0 / 60.0)
			guard += 1
		check(guard < 18000, "simulation ends at playback index %d" % speed_index)
		check(lab.get("_sim").snapshot().random_seed == 12345, "fixed seed is passed exactly to core at speed index %d" % speed_index)
		speed_results.append(lab.get("_sim").snapshot())
		lab.get("_reset_button").pressed.emit()
	check(speed_results[0] == speed_results[1] and speed_results[1] == speed_results[2], "0.5x 1x 2x playback produces identical final model snapshots")
	lab._on_max_units_changed(3)
	check(lab.get("_placements").size() == 8, "lowering roster limit does not silently delete units")
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "prep", "over-limit roster cannot start")
	lab._on_max_units_changed(4)
	lab.get("_param_spins")["tank|hp"].value = -1.0
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "prep", "invalid class values cannot start match")
	lab.get("_param_spins")["tank|hp"].value = 333.0
	lab._on_map_selected(1)
	check(lab.get("_map_index") == 0 and lab.get("_placements").size() == 8, "selecting map waits for confirmation")
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "prep", "pending map confirmation blocks starting another battle")
	lab._on_map_dialog_canceled()
	lab.get("_confirm_dialog").hide()
	check(lab.get("_map_index") == 0, "cancel map switch preserves current map")
	lab._on_map_selected(1)
	lab.get("_confirm_dialog").confirmed.emit()
	lab.get("_confirm_dialog").hide()
	check(lab.get("_map_index") == 1 and lab.get("_placements").is_empty(), "confirmed switch clears both rosters")
	check(lab.get("_defs").tank.hp == 333.0, "map switch preserves tuned class definitions")
	lab._on_team_selected(0)
	lab._on_class_selected(0)
	lab._on_cell_clicked(Vector2i(2, 0), MOUSE_BUTTON_LEFT)
	check(lab.get("_placements").is_empty(), "zero deployment permission rejects placement")
	lab._on_cell_clicked(Vector2i(3, 0), MOUSE_BUTTON_LEFT)
	check(lab.get("_placements").is_empty(), "opponent deployment cell rejects placement")
	lab._on_cell_clicked(Vector2i(0, 0), MOUSE_BUTTON_LEFT)
	lab._on_cell_clicked(Vector2i(1, 0), MOUSE_BUTTON_LEFT)
	check(lab.get("_placements").size() == 2, "repeated class units deploy with separate identities")
	var first_id: String = lab.get("_placements")[0].id
	lab._on_unit_dragged(first_id, Vector2i(0, 1))
	check(lab.get("_placements")[0].position == Vector2(0.5, 1.5), "drag callback moves unit to valid empty cell")
	lab._on_cell_clicked(Vector2i(0, 1), MOUSE_BUTTON_RIGHT)
	check(lab.get("_placements").size() == 1, "right click callback deletes unit")
	lab.get("_clear_button").pressed.emit()
	check(lab.get("_placements").is_empty(), "clear button clears selected roster")
	lab.get("_start_button").pressed.emit()
	check(lab.get("_phase") == "prep", "empty rosters cannot start")
	var fractional := {"type":"damage", "source_id":"r", "target_id":"b", "amount":0.25, "position":Vector2.ZERO, "time":0.0}
	board.add_effect(fractional)
	check(board.get("_effects").back().text == "-0.25", "damage popup preserves fractional damage")
	check(lab._format_event(fractional).contains("-0.25"), "event log preserves fractional damage")
	# Populate the interleaved preset through the same controller actions.
	var cells := [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], [Vector2i(3, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]]
	for team_index in range(2):
		lab._on_team_selected(team_index)
		for class_index in range(4):
			lab._on_class_selected(class_index)
			lab._on_cell_clicked(cells[team_index][class_index], MOUSE_BUTTON_LEFT)
	lab.get("_team_option").select(0)
	lab._on_team_selected(0)
	lab.get("_class_option").select(0)
	lab._on_class_selected(0)
	lab._on_speed_selected(1)
	lab._on_debug_toggled(false)
	lab._clear_log()
	lab._append_log("输入验证完成：交错地图，双方各4人，可开始测试。")
	await process_frame
	await process_frame
	await _capture("res://.local/artifacts/battle_lab_setup.png")
	lab.get("_start_button").pressed.emit()
	for i in range(210):
		lab._process(1.0 / 60.0)
	if lab.get("_phase") == "running":
		lab.get("_pause_button").pressed.emit()
	lab._on_debug_toggled(true)
	await process_frame
	await process_frame
	await _capture("res://.local/artifacts/battle_lab_combat.png")
	print("LAB SMOKE RESULT: %d checks, %d failures" % [checks, failures])
	lab.queue_free()
	await process_frame
	quit(failures)

func _capture(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(path)
	check(error == OK, "saved rendered screenshot " + path)
