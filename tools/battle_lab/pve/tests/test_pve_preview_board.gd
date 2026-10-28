extends SceneTree
const Board = preload("res://tools/battle_lab/pve/pve_preview_board.gd")
const STEP := 1.0 / 60.0
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS PREVIEW BOARD: " + label)
	else:
		failures += 1
		push_error("FAIL PREVIEW BOARD: " + label)


func near(a: float, b: float, tolerance := 0.01) -> bool:
	return absf(a - b) <= tolerance


func _initialize() -> void:
	call_deferred("run")
	create_timer(45.0).timeout.connect(func(): push_error("Preview board watchdog"); quit(1))


func capture(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(path) == OK, "screenshot " + path)


func board_click(board: Control, position: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func hover(board: Control, position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	root.push_input(event, true)
	await process_frame


## Fixture built from the documented contract dictionaries only; the board is
## not allowed to depend on the (parallel) preview model.
func fixture_map() -> Dictionary:
	var rows: Array[String] = []
	for _row in 6:
		rows.append("11000000")
	return {"width": 8, "height": 6, "deployment": rows}


func fixture_points() -> Array:
	return [
		{
			"id": "A",
			"cell": Vector2i(6, 3),
			"total": 3,
			"events": [
				{"tick": 60, "time": 1.0, "point_id": "A", "template_id": "grunt", "count": 3},
			],
		},
		{
			"id": "B",
			"cell": Vector2i(2, 1),
			"total": 2,
			"events": [
				{"tick": 0, "time": 0.0, "point_id": "B", "template_id": "grunt", "count": 2},
			],
		},
		{
			"id": "C",
			"cell": Vector2i(4, 5),
			"total": 2,
			"events": [
				{"tick": 60, "time": 1.0, "point_id": "C", "template_id": "grunt", "count": 1},
				{"tick": 120, "time": 2.0, "point_id": "C", "template_id": "mage", "count": 1},
			],
		},
	]


func run() -> void:
	root.size = Vector2i(900, 700)
	var board := Board.new()
	root.add_child(board)
	board.position = Vector2(40, 30)
	board.size = Vector2(640, 480)
	await process_frame
	var hits: Array = []
	board.point_selected.connect(func(point_id: String): hits.append(point_id))

	# --- set_preview / data copies -------------------------------------
	var map := fixture_map()
	var points := fixture_points()
	board.set_preview(map, points)
	check(board is Control, "board extends Control")
	check(board.point_ids() == ["A", "B", "C"], "point ids are the fixed model ids")
	check(board.current_time() == 0.0 and board.current_point_id() == "", "new preview starts at cursor 0 without selection")
	check(points.size() == 3 and points[0]["cell"] == Vector2i(6, 3), "set_preview never mutates the caller's points")
	check(map["deployment"][0] == "11000000", "set_preview never mutates the caller's map")

	# --- geometry: fit the available area, no zoom/pan -----------------
	var expected_cell: float = minf((640.0 - 20.0) / 8.0, (480.0 - 20.0) / 6.0)
	check(near(board._cell_size(), expected_cell), "cell size fits the control area")
	var origin: Vector2 = board._board_origin()
	check(near(origin.x, (640.0 - 8.0 * expected_cell) * 0.5) and near(origin.y, (480.0 - 6.0 * expected_cell) * 0.5), "board is centered in the control")
	var center_a: Vector2 = board.point_center("A")
	check(near(center_a.x, origin.x + 6.5 * expected_cell) and near(center_a.y, origin.y + 3.5 * expected_cell), "point center maps its cell center exactly")
	check(board.point_center("unknown") == Vector2(-1, -1), "unknown point has no center")

	board.size = Vector2(900, 900)
	check(near(board._cell_size(), minf((900.0 - 20.0) / 8.0, (900.0 - 20.0) / 6.0)), "resizing refits the map without scaling state")
	board.size = Vector2(640, 480)

	# --- point states: generated / complete / brightness ---------------
	var state_a: Dictionary = board.point_state("A")
	check(state_a == {"generated": 0, "total": 3, "complete": false, "brightness": 0.0}, "before its tick a point has no generated enemy")
	var state_b: Dictionary = board.point_state("B")
	check(state_b["generated"] == 2 and state_b["total"] == 2 and state_b["complete"] and near(state_b["brightness"], 1.0), "0 second event is already generated at cursor 0")
	board.set_cursor(59.0 * STEP)
	check(board.point_state("A")["generated"] == 0, "generation excludes the tick after the cursor")
	board.set_cursor(60.0 * STEP)
	check(board.point_state("A")["generated"] == 3 and board.point_state("A")["complete"], "generation includes the cursor tick")
	board.set_cursor(1.05)
	check(near(board.point_state("A")["brightness"], 0.5), "brightness falls off linearly at 0.10 s")
	board.set_cursor(1.10)
	check(board.point_state("A")["brightness"] == 0.0, "brightness is exactly 0 at the 0.10 s edge")
	board.set_cursor(1.6)
	check(near(board.point_state("C")["brightness"], 0.0) and board.point_state("C")["generated"] == 1, "brightness never accumulates between events")
	board.set_cursor(2.0)
	check(board.point_state("C")["generated"] == 2 and board.point_state("C")["complete"] and near(board.point_state("C")["brightness"], 1.0), "later events complete the same point")
	board.set_cursor(3.0)
	check(board.point_state("C")["generated"] == 2 and board.point_state("C")["complete"] and board.point_state("C")["brightness"] == 0.0, "complete state is not alive count and survives a far cursor")

	# derived tick when the caller omits tick (contract ceil quantization)
	var derived := [
		{"id": "D", "cell": Vector2i(0, 0), "total": 1, "events": [{"time": 0.5, "count": 1}]},
	]
	board.set_preview(fixture_map(), derived)
	board.set_cursor(29.0 * STEP)
	check(board.point_state("D")["generated"] == 0, "derived event tick is not early")
	board.set_cursor(30.0 * STEP)
	check(board.point_state("D")["generated"] == 1 and board.point_state("D")["complete"], "derived event tick is included on its tick")

	# total fallback = sum of event counts
	var summed := [
		{"id": "E", "cell": Vector2i(1, 1), "events": [
			{"tick": 0, "time": 0.0, "count": 2},
			{"tick": 60, "time": 1.0, "count": 3},
		]},
	]
	board.set_preview(fixture_map(), summed)
	board.set_cursor(0.0)
	check(board.point_state("E")["total"] == 5 and board.point_state("E")["generated"] == 2 and not board.point_state("E")["complete"], "total falls back to the summed event counts")

	# --- click hit testing ---------------------------------------------
	board.set_preview(map, points)
	check(hits.is_empty(), "setting a preview never emits a selection")
	await hover(board, board.global_position + board.point_center("A"))
	check(hits.is_empty(), "hovering a point never selects it")
	await board_click(board, board.global_position + board.point_center("A"))
	check(hits == ["A"], "clicking a marker selects its point id")
	check(board.current_point_id() == "A", "board reflects the clicked selection")
	await board_click(board, board.global_position + board.point_center("A"))
	check(hits == ["A", "A"], "clicking the selected point again emits again")
	var a_center: Vector2 = board.global_position + board.point_center("A")
	await board_click(board, a_center + Vector2(expected_cell * 0.45, 0.0))
	check(hits.back() == "A", "click just inside the point cell still hits it")
	await board_click(board, a_center + Vector2(expected_cell * 0.55, 0.0))
	check(hits.size() == 3, "click outside the point cell does not select")
	var empty_center: Vector2 = board.global_position + board._board_origin() + Vector2(0.5, 0.5) * expected_cell
	await board_click(board, empty_center)
	check(hits.size() == 3, "click on an empty cell does not select")
	await board_click(board, board.global_position + board.point_center("B"), MOUSE_BUTTON_RIGHT)
	check(hits.size() == 3, "right click never selects")
	await board_click(board, board.global_position + board.point_center("B"))
	check(hits.back() == "B" and hits.size() == 4, "each point is independently clickable")

	# points stay selectable when the cursor is far away (brightness 0)
	board.set_cursor(100.0)
	await board_click(board, board.global_position + board.point_center("C"))
	check(hits.back() == "C", "points are clickable at zero brightness")

	# --- selection controlled by set_cursor ---------------------------
	board.set_cursor(1.5, "C")
	check(board.current_point_id() == "C" and board.current_time() == 1.5, "set_cursor stores time and selection")
	board.set_cursor(1.5, "missing")
	check(board.current_point_id() == "", "unknown or empty selection clears the highlight")
	board.set_cursor(-4.0)
	check(board.current_time() == -0.2, "negative cursor supports the leading preview gap")

	# --- dual encoding of the completion state ------------------------
	board.set_cursor(0.0)
	var pending: Dictionary = board._point_style("A")
	var complete: Dictionary = board._point_style("B")
	check(pending["color"] != complete["color"], "completion state changes the marker colour")
	check(pending["dashed"] and not complete["dashed"], "completion state changes the marker outline")
	check(pending["alpha"] >= 0.30 and complete["alpha"] >= 0.30, "markers stay visible at zero brightness")
	board.set_cursor(1.0)
	check(board._point_style("A")["alpha"] > pending["alpha"], "brightness raises marker opacity")

	# --- semi-transparent lineup --------------------------------------
	var roster := [
		{"id": "u1", "team": "blue", "class_id": "warrior", "position": Vector2(0.5, 2.5)},
		{"id": "u2", "team": "blue", "class_id": "mage", "cell": Vector2i(1, 2)},
		{"id": "bad", "class_id": "archer"},
	]
	board.set_preview(map, points, roster)
	check(board._placement_markers.size() == 2, "roster positions become read-only markers")
	check(board._placement_markers[0]["cell"] == Vector2i(0, 2) and board._placement_markers[1]["cell"] == Vector2i(1, 2), "roster markers keep their cells")
	check(roster[0]["position"] == Vector2(0.5, 2.5), "roster input is never mutated")
	board.set_preview(map, points)
	check(board._placement_markers.is_empty(), "preview without a lineup draws no markers")

	# --- data independence from the caller ----------------------------
	var copy_map := fixture_map()
	var copy_points := fixture_points()
	board.set_preview(copy_map, copy_points)
	var stored_center: Vector2 = board.point_center("A")
	var stored_cell: float = board._cell_size()
	copy_points[0]["cell"] = Vector2i(0, 5)
	copy_map["width"] = 1
	check(board.point_center("A") == stored_center and near(board._cell_size(), stored_cell), "board keeps its own copy of map and points")

	# --- no self-driven animation -------------------------------------
	check(not board.is_processing(), "board never runs process frames")
	board.set_cursor(0.55)
	var frozen: Dictionary = board.point_state("A")
	var frozen_time: float = board.current_time()
	await process_frame
	await process_frame
	check(board.point_state("A") == frozen and board.current_time() == frozen_time, "frame time never moves the cursor")

	# --- 32x32 adaptation --------------------------------------------
	var big_rows: Array[String] = []
	for row in 32:
		big_rows.append(("1" if row == 0 else "0") + "00000000000000000000000000000000")
	var big_map := {"width": 32, "height": 32, "deployment": big_rows}
	var big_points := [
		{"id": "P1", "cell": Vector2i(31, 31), "total": 1, "events": [{"tick": 0, "time": 0.0, "count": 1}]},
		{"id": "P2", "cell": Vector2i(0, 0), "total": 1, "events": [{"tick": 0, "time": 0.0, "count": 1}]},
	]
	board.size = Vector2(320, 320)
	board.set_preview(big_map, big_points)
	var big_cell: float = board._cell_size()
	check(near(big_cell, (320.0 - 20.0) / 32.0), "32x32 map fits the available area")
	check(big_cell * 32.0 <= 320.0 and board._board_origin().x >= 0.0 and board._board_origin().y >= 0.0, "32x32 board stays inside the control")
	var far_center: Vector2 = board.point_center("P1")
	check(far_center.x < 320.0 and far_center.y < 320.0, "far corner point stays inside the control")
	hits.clear()
	await board_click(board, board.global_position + far_center)
	check(hits == ["P1"], "32x32 corner point is clickable")
	board.size = Vector2(640, 480)

	# --- empty / malformed data --------------------------------------
	board.set_preview({}, [])
	check(board.point_ids().is_empty() and board.current_time() == 0.0 and board.current_point_id() == "", "empty preview clears everything")
	check(board.point_center("A") == Vector2(-1, -1), "empty preview has no point geometry")
	hits.clear()
	await board_click(board, board.global_position + Vector2(100, 100))
	check(hits.is_empty(), "click on an empty preview does nothing")
	board.set_preview(map, [{"id": "X"}, "not a point", 7])
	check(board.point_ids().is_empty(), "points without a cell are skipped")
	board.set_preview(map, [{"cell": Vector2i(3, 3)}, {"cell": Vector2i(5, 4)}])
	check(board.point_ids() == ["A", "B"], "missing ids fall back to A..Z numbering")
	hits.clear()
	await board_click(board, board.global_position + board.point_center("B"))
	check(hits == ["B"], "fallback-labelled point is clickable")

	# --- selection is cleared by the next preview ---------------------
	board.set_preview(map, points)
	board.set_cursor(1.0, "A")
	board.set_preview(map, points)
	check(board.current_time() == 0.0 and board.current_point_id() == "", "wave switch preview resets cursor and filter")

	# --- graphical evidence (real viewport only) ----------------------
	board.set_preview(map, points, [{"id": "u1", "team": "blue", "class_id": "warrior", "cell": Vector2i(0, 2)}])
	board.set_cursor(1.05, "A")
	await capture("res://artifacts/pve_preview_board.png")

	board.queue_free()
	await process_frame
	print("PVE PREVIEW BOARD RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
