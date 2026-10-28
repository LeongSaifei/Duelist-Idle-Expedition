extends SceneTree
## Independent grid oracle: collision uses the interior of the wall UNION,
## not the union of individual rectangle interiors. Includes shared edges.

const Terrain = preload("res://scripts/battle_core/point_circle/terrain.gd")
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const TOL := 0.0001
var checks := 0
var failure_count := 0
var failures: Array = []

class TraceSim extends "res://scripts/battle_core/point_circle/sim.gd":
	var moves: Array = []
	func _advance_along_path(position: Vector2, path: Array, distance: float) -> Vector2:
		var result: Vector2 = super._advance_along_path(position, path, distance)
		moves.append([position, path.duplicate(), result])
		return result

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failure_count += 1
		if failures.size() < 20: failures.append(label)

func wall_at(p: Vector2, map: Dictionary) -> bool:
	var x := int(floor(p.x))
	var y := int(floor(p.y))
	if x < 0 or y < 0 or x >= map.width or y >= map.height: return true
	return map.terrain[y][x] == "#"

func blocked(p: Vector2, map: Dictionary) -> bool:
	if p.x < -TOL or p.y < -TOL or p.x > map.width + TOL or p.y > map.height + TOL: return true
	for dx in [-TOL, TOL]:
		for dy in [-TOL, TOL]:
			if not wall_at(p + Vector2(dx, dy), map): return false
	return true

func segment_blocked(a: Vector2, b: Vector2, map: Dictionary) -> bool:
	var cuts: Array = [0.0, 1.0]
	var delta := b - a
	for axis in range(2):
		if abs(delta[axis]) < 1e-12: continue
		var limit := int(map.width if axis == 0 else map.height)
		for grid in range(limit + 1):
			var t: float = (float(grid) - a[axis]) / delta[axis]
			if t > 0.0 and t < 1.0: cuts.append(t)
	cuts.sort()
	for t in cuts:
		if blocked(a + delta * float(t), map): return true
	for i in range(1, cuts.size()):
		if blocked(a + delta * (float(cuts[i - 1]) + float(cuts[i])) * 0.5, map): return true
	return false

func unit(p: Vector2) -> Dictionary:
	return {"position": p, "move_speed": 1.5, "range": 0.15,
		"hurt_shape": "circle", "hurt_radius": 0.3, "body_size": Vector2(0.6, 0.6)}

func turn(p: Vector2, n: int) -> Vector2:
	for i in range(n): p = Vector2(5.0 - p.y, p.x)
	return p

func test_routes() -> void:
	for n in range(4):
		var rows: Array = [".....", ".....", ".....", ".....", "....."]
		for cell in [Vector2(1.5, 2.5), Vector2(2.5, 2.5), Vector2(2.5, 3.5), Vector2(3.5, 3.5)]:
			var c := turn(cell, n)
			var line: String = rows[int(c.y)]
			rows[int(c.y)] = line.substr(0, int(c.x)) + "#" + line.substr(int(c.x) + 1)
		var map := {"width": 5, "height": 5, "terrain": rows}
		var previous_distance := -1.0
		for flags in range(4):
			var terrain = Terrain.new()
			terrain.configure(map)
			terrain.configure_source_visibility(bool(flags & 1), bool(flags & 2))
			terrain.configure_terminal_visibility(bool(flags & 1))
			terrain.configure_point_index(bool(flags & 2))
			terrain.prepare_navigation([Vector2.ZERO])
			var a := turn(Vector2(2, 3), n)
			var b := turn(Vector2(3, 3), n)
			check(not terrain.position_clear(turn(Vector2(2.5, 3), n)), "internal seam point/%d/%d" % [n, flags])
			check(not terrain.segment_clear(a, b), "internal seam sweep/%d/%d" % [n, flags])
			check(terrain.segment_clear(turn(Vector2(1, 2), n), turn(Vector2(3, 2), n)), "outer face remains legal/%d/%d" % [n, flags])
			for repeat in range(2):
				var route: Dictionary = terrain.route_to_point(unit(a), b)
				check(route.reachable and route.distance > 1.5, "route detours/%d/%d/%d" % [n, flags, repeat])
				var p := a
				for next in route.path:
					check(not segment_blocked(p, next, map), "point route safe/%d/%d" % [n, flags])
					p = next
				if previous_distance >= 0.0: check(abs(route.distance - previous_distance) < 0.00001, "cache toggle distance parity")
				previous_distance = route.distance
			var attacker := unit(turn(Vector2(1.5, 3.5), n))
			var target := unit(turn(Vector2(3.5, 2.5), n))
			var attack: Dictionary = terrain.route_to_attack(attacker, target)
			check(attack.reachable, "attack route reachable/%d/%d" % [n, flags])
			check(abs(attack.distance - terrain.distance_to_attack(attacker, target)) < 0.00001, "distance-only parity")
			var p: Vector2 = attacker.position
			for next in attack.path:
				check(not segment_blocked(p, next, map), "attack route safe/%d/%d" % [n, flags])
				p = next

func test_grid_patterns() -> void:
	# All 512 3x3 wall patterns include T junctions, 2x2/plus intersections,
	# stepped horizontal/vertical seams, sealed borders and open corridors.
	for pattern in range(512):
		var rows: Array = []
		for y in range(3):
			var line := ""
			for x in range(3): line += "#" if pattern & (1 << (y * 3 + x)) else "."
			rows.append(line)
		var map := {"width": 3, "height": 3, "terrain": rows}
		var terrain = Terrain.new()
		terrain.configure(map)
		for y in range(7):
			for x in range(7):
				var p := Vector2(x * 0.5, y * 0.5)
				check(terrain.position_clear(p) == not blocked(p, map), "grid point/%d/%s" % [pattern, str(p)])
		for i in range(7):
			for pair in [[Vector2(0, i * 0.5), Vector2(3, i * 0.5)], [Vector2(i * 0.5, 0), Vector2(i * 0.5, 3)]]:
				check(terrain.segment_clear(pair[0], pair[1]) == not segment_blocked(pair[0], pair[1], map), "grid segment/%d/%s" % [pattern, str(pair)])
		for pair in [[Vector2.ZERO, Vector2(3, 3)], [Vector2(0, 3), Vector2(3, 0)], [Vector2(0, 0.5), Vector2(3, 2.5)]]:
			check(terrain.segment_clear(pair[0], pair[1]) == not segment_blocked(pair[0], pair[1], map), "diagonal segment/%d" % pattern)

func test_fixture() -> void:
	var cfg: Dictionary = Config.load_file("res://tools/battle_lab/fixtures/normal_7x10_6v10.json")
	check(cfg.errors.is_empty(), "reported fixture loads")
	var plain = Sim.new()
	var trace = TraceSim.new()
	for sim in [plain, trace]: check(sim.start(cfg.data.map, cfg.data.placements, cfg.data.classes, cfg.data.options).is_empty(), "fixture starts")
	var plain_hash := HashingContext.new()
	var trace_hash := HashingContext.new()
	plain_hash.start(HashingContext.HASH_SHA256)
	trace_hash.start(HashingContext.HASH_SHA256)
	for tick in range(600):
		plain.step()
		trace.step()
		var snapshot: Dictionary = trace.snapshot()
		for u in snapshot.units: check(not blocked(u.position, cfg.data.map), "fixture center/%d/%s" % [tick + 1, u.id])
		for move in trace.moves:
			var current: Vector2 = move[0]
			var end: Vector2 = move[2]
			if current.distance_to(end) < 1e-8: continue
			var located := false
			for waypoint in move[1]:
				var delta: Vector2 = waypoint - current
				var length_sq: float = delta.length_squared()
				var f := (end - current).dot(delta) / length_sq if length_sq > 1e-16 else 0.0
				var on_segment := f >= -TOL and f <= 1.0 + TOL and (current + delta * clampf(f, 0.0, 1.0)).distance_to(end) < TOL
				var next: Vector2 = end if on_segment else waypoint
				check(not segment_blocked(current, next, cfg.data.map), "fixture movement subsegment/%d" % [tick + 1])
				current = next
				if on_segment: located = true; break
			check(located, "movement endpoint lies on supplied path")
		trace.moves.clear()
		plain_hash.update(var_to_bytes([plain.snapshot(), plain.drain_events()]))
		trace_hash.update(var_to_bytes([snapshot, trace.drain_events()]))
	check(plain_hash.finish() == trace_hash.finish(), "600-tick trace/plain snapshot-event parity")

func _initialize() -> void:
	test_routes()
	test_grid_patterns()
	test_fixture()
	var report := {"checks": checks, "failure_count": failure_count, "failures": failures}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): FileAccess.open(arg.substr(6), FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	print(JSON.stringify(report))
	quit(0 if failure_count == 0 else 1)
