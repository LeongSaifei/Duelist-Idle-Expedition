extends SceneTree
## Verifies bridge corridor alignment across BOTH battle_core navigation and
## presentation footing across all official bridge maps and visual styles.

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Terrain := preload("res://scripts/battle_core/point_circle/terrain.gd")
const Sim := preload("res://scripts/battle_core/point_circle/sim.gd")
const BattleConfig := preload("res://scripts/battle_core/point_circle/config.gd")
const MapCrossings := preload("res://scripts/contracts/map_crossings.gd")
const BoardLayout := preload("res://scripts/battle_art/board_art_layout.gd")
const ArtLibrary := preload("res://scripts/battle_art/board_art_library.gd")

var checks := 0
var failures := 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var raw_layouts: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/expedition/layouts.json"))
	check(raw_layouts is Dictionary and raw_layouts.has("maps"), "layouts.json loads cleanly")
	var maps_dict: Dictionary = raw_layouts.get("maps", {})
	var bridge_maps: Array[Dictionary] = []
	for map_id: String in maps_dict.keys():
		var m: Dictionary = maps_dict[map_id].duplicate(true)
		m["id"] = map_id
		if not m.has("name"):
			m["name"] = map_id
		m["width"] = int(m.get("width", 0))
		m["height"] = int(m.get("height", 0))
		var crossings: Array = m.get("crossings", [])
		if crossings.any(func(c): return c is Dictionary and c.get("kind") == "bridge"):
			bridge_maps.append(m)
	check(bridge_maps.size() >= 10, "all 10 official expedition bridge maps found (got %d)" % bridge_maps.size())

	_test_core_corridors(bridge_maps)
	await _test_view_grounding_and_continuity(bridge_maps)
	await _test_marsh_ferry_arch_and_step_audio(bridge_maps[0])
	_test_live_sim_bridge_crossing(bridge_maps)

	print("BRIDGE_FOOTING_TEST_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_core_corridors(bridge_maps: Array[Dictionary]) -> void:
	for map_data: Dictionary in bridge_maps:
		var id := str(map_data.get("id", ""))
		var t := Terrain.new()
		t.configure(map_data)
		t.prepare_navigation([Vector2.ZERO])
		var errors: Array[String] = []
		var entries := MapCrossings.decode(map_data, errors)
		check(errors.is_empty(), "crossings decode cleanly: " + id)
		for entry: Dictionary in entries:
			if entry.kind != "bridge":
				continue
			var horiz: bool = entry.horizontal
			var cells: Array[Vector2i] = entry.cells
			for c: Vector2i in cells:
				# Center must ALWAYS be clear (supports deployment on bridge cells like layout_delta_fan).
				var center := Vector2(c) + Vector2(0.5, 0.5)
				check(t.position_clear(center), "bridge center clear in core: %s %s" % [id, str(c)])
				# Railings & bottom drop-skirt bands must be blocked in core.
				var top_rail := Vector2(c) + (Vector2(0.5, 0.12) if horiz else Vector2(0.12, 0.5))
				var bot_skirt := Vector2(c) + (Vector2(0.5, 0.84) if horiz else Vector2(0.84, 0.5))
				check(not t.position_clear(top_rail), "bridge top/left rail blocked in core: %s %s" % [id, str(c)])
				check(not t.position_clear(bot_skirt), "bridge bottom/right skirt blocked in core: %s %s" % [id, str(c)])
				# Water seam at cell boundary y=c.y / y=c.y+1 must NOT leak a zero-width squeeze path.
				var seam_a := Vector2(c) + (Vector2(0.1, 0.0) if horiz else Vector2(0.0, 0.1))
				var seam_b := Vector2(c) + (Vector2(0.9, 0.0) if horiz else Vector2(0.0, 0.9))
				check(not t.segment_clear(seam_a, seam_b), "bridge-water seam sealed: %s %s" % [id, str(c)])
			# Straight run through the deck center across the entire bridge span + bridgeheads must be clear.
			var axis := Vector2.RIGHT if horiz else Vector2.DOWN
			var p_start := Vector2(cells.front()) + Vector2(0.5, 0.5) - axis * 0.6
			var p_end := Vector2(cells.back()) + Vector2(0.5, 0.5) + axis * 0.6
			if t.position_clear(p_start) and t.position_clear(p_end):
				check(t.segment_clear(p_start, p_end), "full span deck traversal clear: %s" % id)


func _test_view_grounding_and_continuity(bridge_maps: Array[Dictionary]) -> void:
	var battle := Battle.new()
	battle.size = Vector2(960, 620)
	root.add_child(battle)
	await process_frame

	for map_data: Dictionary in bridge_maps:
		var id := str(map_data.get("id", ""))
		var styled := ArtLibrary.with_appearance(map_data, ArtLibrary.preset("art_spring_shrine"), true)
		var state := {
			"map": styled,
			"stage_id": "test_" + id,
			"wave": 1,
			"phase": "combat",
			"finished": false,
			"units": [
				{"id": "u1", "team": "red", "visual": "Humans/Knight/Guardian", "phase": "moving", "hp": 100.0, "max_hp": 100.0, "position": Vector2(1.5, 2.5)},
			],
		}
		battle.set_snapshot(state)
		var plan := battle._art.plan(styled)
		var footing: Dictionary = battle._grounding_plan
		var bridge_cells: Dictionary = footing.get("cells", {})

		# 1. _water_cells MUST NOT contain any bridge cells (regression check for the P0 eject bug!).
		for bcell: Vector2i in bridge_cells:
			check(not battle._water_cells.has(bcell), "_water_cells excludes bridge cell: %s %s" % [id, str(bcell)])
			check(battle._bridge_surfaces.has(bcell), "step audio surface indexed for crossing bridge: %s %s" % [id, str(bcell)])

		# 2. Every point inside a bridge cell stays ON that bridge cell inside [deck_min, deck_max] (never kicked to shore!).
		for bcell: Vector2i in bridge_cells:
			var entry: Dictionary = bridge_cells[bcell]
			var horiz: bool = entry.horizontal
			var dmin: float = entry.deck_min
			var dmax: float = entry.deck_max
			var prev_across := -1.0
			for step_i in range(5):
				var u := lerpf(MapCrossings.BRIDGE_CORRIDOR_MIN, MapCrossings.BRIDGE_CORRIDOR_MAX, float(step_i) / 4.0)
				var raw := Vector2(bcell) + (Vector2(0.5, u) if horiz else Vector2(u, 0.5))
				var g := battle._grounded_position(raw, raw)
				var g_cell := Vector2i(g.floor())
				check(g_cell == bcell, "unit stays ON bridge cell (not ejected to shore): %s %s -> %s" % [id, str(bcell), str(g)])
				var across := (g.y - float(bcell.y)) if horiz else (g.x - float(bcell.x))
				check(across >= dmin - 1e-4 and across <= dmax + 1e-4,
					"grounded foot inside painted deck [%0.2f,%0.2f]: %s got %.3f" % [dmin, dmax, id, across])
				if prev_across >= 0.0:
					check(across >= prev_across - 1e-4, "monotone ordering preserved on bridge: %s" % id)
				prev_across = across

		# 3. Continuity check: walking from left/top approach across the entire bridge span onto far shore has NO pop.
		for bridge: Dictionary in plan.bridges:
			var horiz: bool = bridge.horizontal
			var _axis := Vector2.RIGHT if horiz else Vector2.DOWN
			var first: Vector2i = bridge.cells.front()
			var last: Vector2i = bridge.cells.back()
			var start_p := Vector2(first) + (Vector2(-0.8, 0.30) if horiz else Vector2(0.30, -0.8))
			var end_p := Vector2(last) + (Vector2(1.8, 0.30) if horiz else Vector2(0.30, 1.8))
			var max_step := 0.0
			var prev := battle._grounded_position(start_p, start_p)
			var steps := 120
			for i in range(1, steps + 1):
				var p := start_p.lerp(end_p, float(i) / float(steps))
				var cur := battle._grounded_position(p, p)
				max_step = maxf(max_step, cur.distance_to(prev))
				prev = cur
			check(max_step < 0.09, "smooth bridgehead + span traversal with no pop: %s (max_step=%.4f)" % [id, max_step])

	# 4. No double-compression regression during _process interpolation!
	var pass_map := ArtLibrary.with_appearance(bridge_maps[0], ArtLibrary.preset("art_ashen_fortress"), true)
	var b0: Vector2i = pass_map.crossings[0].cell.reduce(func(_a, _b): return _a) if false else Vector2i(int(pass_map.crossings[0].cell[0]), int(pass_map.crossings[0].cell[1]))
	var target_pos := Vector2(b0) + Vector2(0.5, 0.30)
	battle.set_snapshot({
		"map": pass_map,
		"stage_id": "test_no_double_compress",
		"wave": 2,
		"phase": "combat",
		"finished": false,
		"units": [
			{"id": "u_dc", "team": "red", "visual": "Humans/Knight/Guardian", "phase": "moving", "hp": 100.0, "max_hp": 100.0, "position": Vector2(b0) + Vector2(-0.5, 0.30)},
		],
	})
	battle.set_snapshot({
		"map": pass_map,
		"stage_id": "test_no_double_compress",
		"wave": 2,
		"phase": "combat",
		"finished": false,
		"units": [
			{"id": "u_dc", "team": "red", "visual": "Humans/Knight/Guardian", "phase": "moving", "hp": 100.0, "max_hp": 100.0, "position": target_pos},
		],
	})
	for _f in range(90):
		battle._process(1.0 / 60.0)
	var sprite: AnimatedSprite2D = battle._sprites["u_dc"]
	var expected_screen := battle._board_rect().position + battle._grounded_position(target_pos, target_pos) * battle._cell_size()
	check(sprite.position.distance_to(expected_screen) < 0.25,
		"60+ _process frames converge cleanly without double-compression (err=%.4f)" % sprite.position.distance_to(expected_screen))

	battle.clear()
	battle.queue_free()
	await process_frame


func _test_marsh_ferry_arch_and_step_audio(pass_map: Dictionary) -> void:
	var battle := Battle.new()
	battle.size = Vector2(960, 620)
	root.add_child(battle)
	await process_frame

	var marsh := ArtLibrary.with_appearance(pass_map, ArtLibrary.preset("art_reed_marsh"), true)
	battle.set_snapshot({
		"map": marsh,
		"stage_id": "test_marsh_arch",
		"wave": 1,
		"phase": "combat",
		"finished": false,
		"units": [],
	})
	var bcell := Vector2i(int(marsh.crossings[0].cell[0]), int(marsh.crossings[0].cell[1]))
	check(battle._bridge_surfaces.get(bcell, "") == "step_bridge_wood", "marsh ferry bridge plays step_bridge_wood")
	var edge_g := battle._grounded_position(Vector2(bcell) + Vector2(0.02, 0.50), Vector2(bcell) + Vector2(0.02, 0.50))
	var mid_g := battle._grounded_position(Vector2(bcell) + Vector2(0.50, 0.50), Vector2(bcell) + Vector2(0.50, 0.50))
	check(mid_g.y < edge_g.y - 0.02, "marsh ferry arched wood footbridge lifts mid-span smoothly (mid=%.3f < edge=%.3f)" % [mid_g.y, edge_g.y])

	battle.clear()
	battle.queue_free()
	await process_frame


func _test_live_sim_bridge_crossing(bridge_maps: Array[Dictionary]) -> void:
	# Run real battles on pass (1-cell horizontal), layout_tidal_inlet (4-cell horizontal),
	# and layout_diagonal_reach (1-cell vertical), verifying every simulated unit position
	# that enters any bridge cell stays strictly inside [BRIDGE_CORRIDOR_MIN, BRIDGE_CORRIDOR_MAX].
	var classes := BattleConfig.classes()
	for target_id in ["pass", "layout_tidal_inlet", "layout_diagonal_reach"]:
		var found: Dictionary = {}
		for m in bridge_maps:
			if str(m.get("id", "")) == target_id:
				found = m
				break
		if found.is_empty():
			continue
		var sim := Sim.new()
		var errors: Array[String] = []
		var entries := MapCrossings.decode(found, errors)
		var bridge_lookup: Dictionary = {}
		for e in entries:
			if e.kind == "bridge":
				for c: Vector2i in e.cells:
					bridge_lookup[c] = e.horizontal
		# Pick valid red and blue deployment cells from map.deployment
		var red_pos := Vector2(1.5, 2.5)
		var blue_pos := Vector2(float(found.width) - 1.5, float(found.height) - 2.5)
		for y in range(int(found.height)):
			for x in range(int(found.width)):
				var ch: String = found.deployment[y][x]
				if ch == "1" and found.terrain[y][x] == ".":
					red_pos = Vector2(x + 0.5, y + 0.5)
				elif ch == "2" and found.terrain[y][x] == ".":
					blue_pos = Vector2(x + 0.5, y + 0.5)
		var placements := [
			{"id": "r1", "team": "red", "class_id": "warrior", "position": red_pos},
			{"id": "b1", "team": "blue", "class_id": "warrior", "position": blue_pos},
		]
		var start_errs := sim.start(found, placements, classes, {"random_seed": 42})
		check(start_errs.is_empty(), "live sim starts cleanly on %s: %s" % [target_id, str(start_errs)])
		var entered_bridge := false
		var corridor_ok := true
		for _tick in range(420):
			sim.step()
			for u: Dictionary in sim.snapshot().units:
				var p: Vector2 = u.position
				var c := Vector2i(p.floor())
				if bridge_lookup.has(c):
					entered_bridge = true
					var horiz: bool = bridge_lookup[c]
					var across := (p.y - float(c.y)) if horiz else (p.x - float(c.x))
					if across < MapCrossings.BRIDGE_CORRIDOR_MIN - 1e-3 or across > MapCrossings.BRIDGE_CORRIDOR_MAX + 1e-3:
						corridor_ok = false
			if not str(sim.get_result()).is_empty():
				break
		check(corridor_ok, "live sim units on bridge stay strictly in corridor [%0.2f,%0.2f]: %s" % [MapCrossings.BRIDGE_CORRIDOR_MIN, MapCrossings.BRIDGE_CORRIDOR_MAX, target_id])
		if target_id == "layout_tidal_inlet":
			check(entered_bridge, "live sim units actually walk across the 4-cell bridge in layout_tidal_inlet")
