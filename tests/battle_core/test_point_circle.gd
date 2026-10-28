extends SceneTree
## W3 independent point_circle_v1 tests.  Oracles are analytic, not battle parity.
## Groups: helper, terrain, config, sim, determinism.  Exit: 0 passed, 1 failed,
## 2 dependency pending, 3 report error.  Run:
##   godot --headless --path . -s res://scripts/battle_core/point_circle/test_point_circle.gd -- --out=... [--smoke=1]

const DIR := "res://scripts/battle_core/point_circle/"
const FIXTURE := "res://tests/fixtures/point_circle/fixture_normal.json"
const CONFIG_PATH := DIR + "config.gd"
const TERRAIN_PATH := DIR + "terrain.gd"
const SIM_PATH := DIR + "sim.gd"
const HURT_PATH := DIR + "hurt_geometry.gd"
const ZERO := Vector2.ZERO
const TOL := 1.0e-6

var _config = null
var _terrain = null
var _sim = null
var _hurt = null
var _out := ""
var _smoke := false
var _pending: Array = []
var _failures: Array = []
var _groups: Dictionary = {}
var _checks := 0
var _report: Dictionary = {}
var _loaded: Dictionary = {}
var _ran := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _ran:
		return
	_ran = true
	var started := Time.get_ticks_msec()
	_parse_args()
	_load_scripts()
	if _pending.is_empty():
		_detect_dependencies()
	if _pending.is_empty():
		_test_hurt()
		_test_terrain()
		_test_config()
		_test_arrow()
		_test_fireball()
		_test_attack_target_lock()
		_test_determinism()
	_write_report(started)


func _parse_args() -> void:
	for raw in OS.get_cmdline_user_args():
		var arg := String(raw)
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--smoke="):
			_smoke = int(arg.substr(8)) != 0
	if _out.is_empty():
		var dir := OS.get_temp_dir().path_join("point_circle_w3")
		DirAccess.make_dir_recursive_absolute(dir)
		_out = dir.path_join("test_point_circle.json")


func _load(path: String):
	if not ResourceLoader.exists(path):
		_pending.append("missing dependency: " + path)
		return null
	var res = load(path)
	if res == null or not (res is Script):
		_pending.append("unloadable dependency: " + path)
		return null
	return res


func _load_scripts() -> void:
	_hurt = _load(HURT_PATH)
	_config = _load(CONFIG_PATH)
	_terrain = _load(TERRAIN_PATH)
	_sim = _load(SIM_PATH)
	for entry in [["hurt_geometry", _hurt], ["config", _config], ["terrain", _terrain], ["sim", _sim]]:
		_loaded[String(entry[0])] = entry[1] != null


## Behavior-level readiness: old W1/W2 files must be reported as pending, never
## as a wall of misleading failures while the root rebuilds the shared code.
func _detect_dependencies() -> void:
	var methods := {
		"hurt_geometry": ["shape_of", "radius_of", "half_of", "attack_reach", "edge_distance",
			"can_attack", "area_hits", "swept_hit_fraction"],
		"config": ["normalize", "load_file", "classes", "default_options", "validate_classes"],
		"terrain": ["configure", "prepare_navigation", "position_clear", "segment_clear",
			"can_attack", "route_to_point", "route_to_attack", "distance_to_attack",
			"distance_to_attack_bounded", "attack_route_upper_bound", "advance",
			"debug_graph", "navigation_stats"],
		"sim": ["start", "step", "snapshot", "drain_events"]}
	var scripts := {"hurt_geometry": _hurt, "config": _config, "terrain": _terrain, "sim": _sim}
	for key in methods:
		var probe = scripts[key].new()
		for name in methods[key]:
			if not probe.has_method(String(name)):
				_pending.append("%s lacks method %s" % [key, name])
	if not _pending.is_empty():
		return
	var noisy = _config.new().normalize(_base_config())
	var errors: Array = noisy.get("errors", [])
	if not errors.is_empty():
		_pending.append("config.normalize rejects the base point-circle config: " + str(errors))
		return
	var data: Dictionary = noisy["data"]
	if String(data.get("format", "")) != "point-circle-battle-v1":
		_pending.append("config format is %s" % String(data.get("format", "")))
		return
	var first: Dictionary = data["placements"][0]
	if not first.has("hurt_radius") or not first.has("hurt_shape"):
		_pending.append("normalized placements lack hurt metadata")
		return
	var t = _terrain.new()
	t.configure(_tmap(_blank(6, 6)))
	t.prepare_navigation([Vector2(2.0, 2.0)])
	var stats: Dictionary = t.navigation_stats()
	if String(stats.get("profile", "")) != "point" or int(stats.get("lazy_prepares", -1)) != 0:
		_pending.append("terrain is not the point profile / already lazy")
		return
	if (stats.get("graphs", []) as Array).size() != 1:
		_pending.append("prepare_navigation did not warm exactly one point graph")
		return
	var graph: Dictionary = stats["graphs"][0]
	if (graph.get("body_size", Vector2.ONE) as Vector2) != ZERO:
		_pending.append("warmed graph is not ZERO")
		return
	var sim = _sim.new()
	var start_errors: Array = sim.start(_sim_map(_blank(6, 6), _dep_base()), data["placements"], data["classes"], data["options"])
	if not start_errors.is_empty():
		_pending.append("sim.start rejects the base config: " + str(start_errors))
		return
	var snap: Dictionary = sim.snapshot()
	if (snap.get("units", []) as Array).is_empty() or not (snap["units"][0] as Dictionary).has("hurt_shape"):
		_pending.append("sim snapshot lacks hurt metadata")
		return
	_check("helper", true, "dependencies ready")


# ---------------------------------------------------------------------------
# Generic construction helpers
# ---------------------------------------------------------------------------

func _blank(w: int, h: int, base: String = ".") -> Array:
	var rows: Array = []
	for _i in range(h):
		rows.append(base.repeat(w))
	return rows


func _mark(rows: Array, marks: Dictionary, ch: String) -> Array:
	var out := rows.duplicate()
	for key in marks:
		var cell: Vector2i = key
		var line := String(out[cell.y])
		out[cell.y] = line.substr(0, cell.x) + ch + line.substr(cell.x + 1)
	return out


func _tmap(rows: Array) -> Dictionary:
	return {"id": "w3", "name": "w3", "width": String(rows[0]).length(), "height": rows.size(), "terrain": rows}


func _sim_map(rows: Array, deployment: Array) -> Dictionary:
	return {"id": "w3", "name": "w3", "width": String(rows[0]).length(), "height": rows.size(),
		"terrain": rows, "deployment": deployment}


func _dep_base() -> Array:
	var dep := _blank(6, 6, "0")
	dep = _mark(dep, {Vector2i(0, 0): "1"}, "1")
	return _mark(dep, {Vector2i(5, 5): "2"}, "2")


func _unit(id: String, team: String, pos: Vector2, reach: float, speed: float,
		body: Vector2 = Vector2(0.6, 0.6), shape: String = "circle", radius: float = 0.3) -> Dictionary:
	return {"id": id, "team": team, "position": pos, "range": reach, "move_speed": speed,
		"body_size": body, "hurt_shape": shape, "hurt_radius": radius}


func _place(id: String, team: String, class_id: String, pos: Vector2) -> Dictionary:
	return {"id": id, "team": team, "class_id": class_id, "position": pos}


func _base_config() -> Dictionary:
	return {"format": "point-circle-battle-v1",
		"map": {"id": "w3", "name": "w3", "width": 6, "height": 6,
			"terrain": _blank(6, 6), "deployment": _dep_base()},
		"classes": _config.classes(),
		"placements": [_place("red_tank", "red", "tank", Vector2(0.5, 0.5)),
			_place("blue_warrior", "blue", "warrior", Vector2(5.5, 5.5))],
		"options": _config.default_options()}


func _options(max_units: int, seed_value: int = 7) -> Dictionary:
	var opts: Dictionary = _config.default_options()
	opts["max_units"] = max_units
	opts["random_seed"] = seed_value
	return opts


func _ap(a: float, b: float, tol: float = TOL) -> bool:
	return is_finite(a) and is_finite(b) and absf(a - b) <= tol


func _plen(src: Vector2, path: Array) -> float:
	var total := 0.0
	var last := src
	for raw in path:
		if typeof(raw) != TYPE_VECTOR2:
			return INF
		var point: Vector2 = raw
		total += last.distance_to(point)
		last = point
	return total


func _check(group: String, ok: bool, name: String, detail: String = "") -> void:
	var g: Dictionary = _groups.get(group, {"checks": 0, "failures": 0})
	g["checks"] = int(g["checks"]) + 1
	if not ok:
		g["failures"] = int(g["failures"]) + 1
		_failures.append("%s/%s %s" % [group, name, detail])
	_groups[group] = g
	_checks += 1


func _same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_DICTIONARY:
			var da: Dictionary = a
			var db: Dictionary = b
			if da.size() != db.size():
				return false
			for key in da:
				if not db.has(key) or not _same(da[key], db[key]):
					return false
			return true
		TYPE_ARRAY:
			var aa: Array = a
			var ab: Array = b
			if aa.size() != ab.size():
				return false
			for i in range(aa.size()):
				if not _same(aa[i], ab[i]):
					return false
			return true
		TYPE_VECTOR2:
			var va: Vector2 = a
			var vb: Vector2 = b
			return va.x == vb.x and va.y == vb.y
		TYPE_FLOAT:
			return float(a) == float(b)
		TYPE_INT:
			return int(a) == int(b)
	return a == b


# ---------------------------------------------------------------------------
# Helper: analytic disks, rects, tangency and swept segments
# ---------------------------------------------------------------------------

func _test_hurt() -> void:
	var h = _hurt.new()
	var circle := {"position": Vector2(5.5, 5.5), "body_size": Vector2(0.6, 0.6), "hurt_shape": "circle", "hurt_radius": 0.3}
	var rect := {"position": Vector2(5.5, 5.5), "body_size": Vector2(0.6, 1.0), "hurt_shape": "rect"}
	var attacker := {"position": Vector2(4.0, 5.5), "range": 1.2}
	_check("helper", _ap(h.attack_reach(attacker, circle), 1.5) and _ap(h.attack_reach(attacker, rect), 1.2), "reach/circle+rect")
	_check("helper", h.half_of(circle) == ZERO and _ap(h.half_of(rect).x, 0.3) and _ap(h.half_of(rect).y, 0.5), "half/zero-vs-box")
	_check("helper", _ap(h.radius_of(circle), 0.3) and _ap(h.radius_of({"body_size": Vector2(2.0, 1.0)}), 0.5), "radius/default=min/2")
	_check("helper", _ap(h.edge_distance(Vector2(4.5, 5.5), circle), 0.7)
		and _ap(h.edge_distance(Vector2(5.5, 5.5), circle), 0.0)
		and _ap(h.edge_distance(Vector2(5.8, 5.5), circle), 0.0), "edge/open-disk==0 inside")
	_check("helper", _ap(h.edge_distance(Vector2(5.8, 6.1), rect), 0.1), "edge/rect")

	var probe := {"position": Vector2(4.0, 5.5), "range": 1.2}
	_check("helper", h.can_attack(probe, circle), "can/tangent-disk")
	probe["position"] = Vector2(4.0 - 2.0e-5, 5.5)
	_check("helper", not h.can_attack(probe, circle), "can/disk-2eps-out")
	var diag := 1.5 / sqrt(2.0)
	probe["position"] = Vector2(5.5 - diag, 5.5 - diag)
	_check("helper", h.can_attack(probe, circle), "can/diagonal-tangent")
	probe["position"] = Vector2(5.5 - diag - 2.0e-5, 5.5 - diag - 2.0e-5)
	_check("helper", not h.can_attack(probe, circle), "can/corner-eps")

	probe["range"] = 1.0
	probe["position"] = Vector2(4.2, 5.5)
	_check("helper", h.can_attack(probe, rect), "can/rect-face")
	probe["position"] = Vector2(4.2 - 2.0e-5, 5.5)
	_check("helper", not h.can_attack(probe, rect), "can/rect-eps")
	probe["position"] = Vector2(4.2, 5.0)
	_check("helper", h.can_attack(probe, rect), "can/rect-corner-tangent")

	_check("helper", h.area_hits(Vector2(4.7, 5.5), 0.5, circle)
		and not h.area_hits(Vector2(4.69998, 5.5), 0.5, circle), "area/disk-tangent")
	_check("helper", h.area_hits(Vector2(4.7, 5.5), 0.5, rect)
		and not h.area_hits(Vector2(4.69998, 5.5), 0.5, rect), "area/rect-tangent")

	var t = h.swept_hit_fraction(Vector2(4.5, 5.5), Vector2(6.5, 5.5), circle)
	_check("helper", _ap(t, 0.35, 1.0e-4), "swept/disk-entry")
	_check("helper", _ap(h.swept_hit_fraction(Vector2(5.4, 5.5), Vector2(6.5, 5.5), circle), 0.0, 1.0e-9), "swept/inside=0")
	var tangent = h.swept_hit_fraction(Vector2(4.5, 5.8), Vector2(6.5, 5.8), circle)
	_check("helper", is_finite(tangent) and tangent > 0.49 and tangent < 0.51, "swept/tangency")
	_check("helper", not is_finite(h.swept_hit_fraction(Vector2(4.5, 5.81), Vector2(6.5, 5.81), circle)), "swept/miss=INF")
	_check("helper", not is_finite(h.swept_hit_fraction(Vector2(4.5, 9.0), Vector2(4.5, 9.0), circle)), "swept/zero-len-outside")
	_check("helper", _ap(h.swept_hit_fraction(Vector2(5.5, 5.5), Vector2(5.5, 5.5), circle), 0.0, 1.0e-9), "swept/zero-len-inside")
	_check("helper", _ap(h.swept_hit_fraction(Vector2(4.0, 5.5), Vector2(6.0, 5.5), rect), 0.6, 1.0e-4), "swept/rect-entry")


# ---------------------------------------------------------------------------
# Terrain: point clearance, ZERO prewarm, circle goal, walls, sealed room, cache
# ---------------------------------------------------------------------------

func _test_terrain() -> void:
	var t = _terrain.new()
	var rows := _mark(_blank(6, 6), {Vector2i(2, 2): "#"}, "#")
	t.configure(_tmap(rows))
	var big := Vector2(100.0, 100.0)
	var cases := [[Vector2(2.5, 2.0), true, "face"], [Vector2(2.0, 2.5), true, "left-face"],
		[Vector2(2.0, 2.0), true, "corner"], [Vector2(2.5, 2.5), false, "wall-interior"],
		[Vector2(0.0, 0.0), true, "map-corner"], [Vector2(6.0, 3.0), true, "map-edge"],
		[Vector2(-1.0e-4, 3.0), false, "outside"]]
	for c in cases:
		var p: Vector2 = c[0]
		var expected: bool = c[1]
		_check("terrain", t.position_clear(p, big) == expected and t.position_clear(p, ZERO) == t.position_clear(p, big),
			"clear/" + String(c[2]), "p=%s" % str(p))
	_check("terrain", t.segment_clear(Vector2(2.5, 1.5), Vector2(2.5, 3.5), big) == false
		and t.segment_clear(Vector2(2.5, 1.5), Vector2(2.5, 3.5), ZERO) == false, "segment/through-wall")
	_check("terrain", t.segment_clear(Vector2(1.5, 2.0), Vector2(4.5, 2.0), big)
		and t.segment_clear(Vector2(1.5, 2.0), Vector2(4.5, 2.0), ZERO), "segment/touch-face")

	var p = _terrain.new()
	p.configure(_tmap(_blank(8, 8)))
	p.prepare_navigation([Vector2(0.6, 0.6), Vector2(6.0, 6.0)])
	var stats: Dictionary = p.navigation_stats()
	var graphs: Array = stats["graphs"]
	_check("terrain", String(stats["profile"]) == "point" and int(stats["lazy_prepares"]) == 0
		and graphs.size() == 1 and (graphs[0]["body_size"] as Vector2) == ZERO
		and int(stats["prepare_requested_sizes"]) == 2, "prewarm/ZERO-no-lazy")
	p.position_clear(Vector2(4.0, 4.0), Vector2(50.0, 50.0))
	p.segment_clear(Vector2(0.0, 0.0), Vector2(8.0, 8.0), Vector2(50.0, 50.0))
	p.route_to_point(_unit("a", "red", Vector2(0.5, 0.5), 0.5, 1.5), Vector2(4.5, 4.5))
	p.route_to_attack(_unit("a", "red", Vector2(0.5, 0.5), 0.5, 1.5),
		_unit("t", "blue", Vector2(6.5, 6.5), 0.0, 0.0, Vector2(0.6, 0.6), "circle", 0.3))
	stats = p.navigation_stats()
	_check("terrain", int(stats["lazy_prepares"]) == 0 and (stats["graphs"] as Array).size() == 1, "point/no-lazy-after-queries")
	var dg0: Dictionary = p.debug_graph(ZERO)
	var dg1: Dictionary = p.debug_graph(Vector2(9.0, 9.0))
	_check("terrain", dg0["bounds"] == dg1["bounds"] and (dg0["vertices"] as Array).size() == (dg1["vertices"] as Array).size(),
		"debug/ignores-body")

	# Open disk goal: display sizes are irrelevant, radius is added exactly once.
	var o = _terrain.new()
	o.configure(_tmap(_blank(12, 12)))
	var atk := _unit("a", "red", Vector2(1.5, 1.5), 1.0, 1.5, Vector2(3.0, 3.0), "circle", 0.3)
	var tgt := _unit("t", "blue", Vector2(5.5, 5.5), 0.0, 0.0, Vector2(10.0, 10.0), "circle", 0.5)
	var expected := Vector2(4.0, 4.0).length() - 1.5
	var d: float = o.distance_to_attack(atk, tgt)
	_check("terrain", _ap(d, expected), "circle/open-disk-distance", "d=%f expected=%f" % [d, expected])
	var route: Dictionary = o.route_to_attack(atk, tgt)
	var path: Array = route.get("path", [])
	var endpoint: Vector2 = path[path.size() - 1] if not path.is_empty() else ZERO
	_check("terrain", bool(route["reachable"]) and _ap(float(route["distance"]), expected)
		and _ap(_plen(atk["position"], path), float(route["distance"]))
		and _ap(endpoint.distance_to(tgt["position"]), 1.5, 1.0e-4), "circle/route-end-on-disk")
	var edge := _unit("a", "red", endpoint, 1.0, 1.5)
	_check("terrain", o.can_attack(edge, tgt), "circle/end-can-attack")
	edge["position"] = endpoint + (endpoint - tgt["position"]).normalized() * 2.0e-4
	_check("terrain", not o.can_attack(edge, tgt), "circle/end-eps-outside")
	var direct := _unit("a", "red", Vector2(5.5 - 1.5, 5.5), 1.0, 1.5)
	_check("terrain", o.can_attack(direct, tgt), "circle/range-tangent")
	direct["position"] = Vector2(5.5 - 1.50002, 5.5)
	_check("terrain", not o.can_attack(direct, tgt), "circle/range-eps")
	var rp: Dictionary = o.route_to_point(atk, endpoint)
	_check("terrain", bool(rp["reachable"]) and _ap(float(rp["distance"]), _plen(atk["position"], rp["path"])),
		"point/path-dist-agree")

	# Rect target: rounded-rect goal keeps the box half extents.
	var rt := {"id": "r", "position": Vector2(5.5, 3.5), "body_size": Vector2(0.6, 1.0), "hurt_shape": "rect"}
	var ra := _unit("a", "red", Vector2(1.5, 1.5), 1.0, 1.5)
	var box := Vector2(maxf(4.0 - 0.3, 0.0), maxf(2.0 - 0.5, 0.0)).length()
	var rect_expected := box - 1.0
	var rd: float = o.distance_to_attack(ra, rt)
	_check("terrain", _ap(rd, rect_expected), "rect/distance", "d=%f expected=%f" % [rd, rect_expected])
	var rc := _unit("c", "red", Vector2(5.5 - 1.3, 3.5), 1.0, 1.5)
	_check("terrain", o.can_attack(rc, rt), "rect/face-tangent")
	rc["position"] = Vector2(5.5 - 1.30002, 3.5)
	_check("terrain", not o.can_attack(rc, rt), "rect/face-eps")

	# Single wall: analytic geodesic via both bottom corners.
	var wrows := _blank(10, 8)
	for y in range(6):
		wrows = _mark(wrows, {Vector2i(4, y): "#"}, "#")
	var w = _terrain.new()
	w.configure(_tmap(wrows))
	var src := _unit("a", "red", Vector2(1.5, 3.5), 0.5, 1.5)
	var wt := _unit("t", "blue", Vector2(7.5, 3.5), 0.0, 0.0, Vector2(0.6, 0.6), "circle", 0.3)
	var to_corner := Vector2(2.5, 2.5).length()
	var wall_expected := to_corner + 1.0 + (to_corner - 0.8)
	var wd: float = w.distance_to_attack(src, wt)
	_check("terrain", _ap(wd, wall_expected, 5.0e-3), "wall/geodesic-distance", "d=%f expected=%f" % [wd, wall_expected])
	var wr: Dictionary = w.route_to_attack(src, wt)
	var wpath: Array = wr.get("path", [])
	_check("terrain", bool(wr["reachable"]) and _ap(float(wr["distance"]), wd)
		and _ap(_plen(src["position"], wpath), wd), "wall/path-dist-agree")
	var wentry: Dictionary = w.route_to_point(src, wt["position"])
	var center_expected := to_corner + 1.0 + to_corner
	_check("terrain", bool(wentry["reachable"]) and _ap(float(wentry["distance"]), center_expected, 5.0e-3)
		and _ap(_plen(src["position"], wentry["path"]), center_expected, 5.0e-3), "wall/center-route-around")

	# Sealed room: no movement route, no attack route, bounded stays INF.
	var srows := _blank(9, 9)
	for cell in [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4),
			Vector2i(5, 4), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5)]:
		srows = _mark(srows, {cell: "#"}, "#")
	var s = _terrain.new()
	s.configure(_tmap(srows))
	var sa := _unit("a", "red", Vector2(1.5, 1.5), 0.5, 1.5)
	var stg := _unit("t", "blue", Vector2(4.5, 4.5), 0.0, 0.0, Vector2(0.6, 0.6), "circle", 0.3)
	_check("terrain", not is_finite(s.distance_to_attack(sa, stg)), "sealed/exact INF")
	_check("terrain", not bool(s.route_to_attack(sa, stg)["reachable"]), "sealed/route unreachable")
	_check("terrain", not is_finite(s.distance_to_attack_bounded(sa, stg, 100.0)), "sealed/bounded INF")
	_check("terrain", not bool(s.route_to_point(sa, Vector2(4.5, 4.5))["reachable"])
		and bool(s.route_to_point(sa, Vector2(2.5, 2.5))["reachable"]), "sealed/point-route")

	# Radius / shape / boss size invalidate the warm goal and witness.
	var c = _terrain.new()
	c.configure(_tmap(_blank(12, 12)))
	var ca := _unit("a", "red", Vector2(1.5, 1.5), 0.5, 1.5)
	var ct := _unit("t", "blue", Vector2(6.5, 1.5), 0.0, 0.0, Vector2(0.6, 0.6), "circle", 0.1)
	var d1: float = c.distance_to_attack(ca, ct)
	_check("terrain", _ap(d1, 4.4), "cache/radius-before", "d=%f" % d1)
	ct["hurt_radius"] = 1.0
	var d2: float = c.distance_to_attack(ca, ct)
	_check("terrain", _ap(d2, 3.5), "cache/radius-invalidates", "d=%f" % d2)
	ct["hurt_shape"] = "rect"
	var d3: float = c.distance_to_attack(ca, ct)
	_check("terrain", _ap(d3, 4.2), "cache/shape-invalidates", "d=%f" % d3)
	ct["body_size"] = Vector2(2.0, 2.0)
	var d4: float = c.distance_to_attack(ca, ct)
	_check("terrain", _ap(d4, 3.5), "cache/rect-size-invalidates", "d=%f" % d4)
	var ub: float = c.attack_route_upper_bound(ca, ct)
	_check("terrain", not is_finite(ub) or ub >= d4 - 1.0e-4, "cache/upper-bound-valid")

	# Bounded contract: finite values are bit-exact, proven-beyond is INF.
	var b = _terrain.new()
	b.configure(_tmap(_blank(12, 12)))
	var ba := _unit("a", "red", Vector2(1.5, 1.5), 1.0, 1.5)
	var bt := _unit("t", "blue", Vector2(6.5, 1.5), 0.0, 0.0, Vector2(0.6, 0.6), "circle", 0.5)
	var exact: float = b.distance_to_attack(ba, bt)
	_check("terrain", _ap(exact, 3.5), "bounded/exact", "d=%f" % exact)
	var far: float = b.distance_to_attack_bounded(ba, bt, exact + 0.5)
	_check("terrain", is_finite(far) and _ap(far, exact, 1.0e-9), "bounded/finite-equals-exact", "%f vs %f" % [far, exact])
	var near: float = b.distance_to_attack_bounded(ba, bt, exact - 0.01)
	_check("terrain", not is_finite(near), "bounded/proven-beyond INF")
	var openb: float = b.distance_to_attack_bounded(ba, bt, INF)
	_check("terrain", _ap(openb, exact, 1.0e-9), "bounded/INF-unbounded")
	var bub: float = b.attack_route_upper_bound(ba, bt)
	_check("terrain", not is_finite(bub) or bub >= exact - 1.0e-4, "bounded/upper-bound")


# ---------------------------------------------------------------------------
# Config: optional hurt schema, defaults, rect boss immobility, display bounds
# ---------------------------------------------------------------------------

func _errors_of(raw: Dictionary) -> Array:
	var res: Dictionary = _config.new().normalize(raw)
	return res.get("errors", [])


func _has_token(errors: Array, token: String) -> bool:
	for entry in errors:
		if String(entry).contains(token):
			return true
	return false


func _test_config() -> void:
	var cfg = _config.new()
	var base := _base_config()
	var res: Dictionary = cfg.normalize(base)
	var data: Dictionary = res["data"]
	var first: Dictionary = data["placements"][0]
	_check("config", (res["errors"] as Array).is_empty() and String(data["format"]) == "point-circle-battle-v1"
		and String(first["hurt_shape"]) == "circle" and _ap(float(first["hurt_radius"]), 0.3), "schema/default circle radius")

	var raw := _base_config()
	raw["classes"]["tank"]["hurt_shape"] = "square"
	var errs := _errors_of(raw)
	_check("config", not errs.is_empty() and _has_token(errs, "hurt_shape"), "invalid shape", str(errs))

	raw = _base_config()
	raw["classes"]["tank"]["hurt_radius"] = 0.0
	errs = _errors_of(raw)
	_check("config", not errs.is_empty() and _has_token(errs, "hurt_radius"), "invalid zero radius", str(errs))
	raw["classes"]["tank"]["hurt_radius"] = "0.3"
	_check("config", not _errors_of(raw).is_empty(), "invalid string radius")

	raw = _base_config()
	raw["classes"]["tank"]["hurt_shape"] = "rect"
	raw["classes"]["tank"]["move_speed"] = 1.5
	errs = _errors_of(raw)
	_check("config", not errs.is_empty() and _has_token(errs, "move_speed"), "rect must be immobile", str(errs))
	raw["classes"]["tank"]["move_speed"] = 0.0
	res = cfg.normalize(raw)
	_check("config", (res["errors"] as Array).is_empty()
		and String(res["data"]["classes"]["tank"]["hurt_shape"]) == "rect"
		and String(res["data"]["placements"][0]["hurt_shape"]) == "rect"
		and not (res["data"]["placements"][0] as Dictionary).has("hurt_radius"), "rect boss accepted")
	raw["classes"]["tank"]["hurt_radius"] = 0.4
	errs = _errors_of(raw)
	_check("config", not errs.is_empty() and _has_token(errs, "hurt_radius"), "rect rejects radius", str(errs))

	raw = _base_config()
	raw["classes"]["tank"]["hurt_radius"] = 0.4
	res = cfg.normalize(raw)
	_check("config", _ap(float(res["data"]["placements"][0]["hurt_radius"]), 0.4), "class radius inherited")
	raw["placements"][0]["hurt_radius"] = 0.7
	res = cfg.normalize(raw)
	_check("config", _ap(float(res["data"]["placements"][0]["hurt_radius"]), 0.7), "placement radius wins")
	raw["placements"][0]["hurt_shape"] = "blob"
	_check("config", not _errors_of(raw).is_empty(), "invalid placement shape")

	# Display bounds may exceed the map; only the center is validated.
	raw = _base_config()
	raw["placements"][0]["body_size"] = [5.0, 5.0]
	res = cfg.normalize(raw)
	_check("config", (res["errors"] as Array).is_empty()
		and (res["data"]["placements"][0]["body_size"] as Vector2) == Vector2(5.0, 5.0)
		and _ap(float(res["data"]["placements"][0]["hurt_radius"]), 2.5), "oversized display accepted")

	# Sim direct-call definitions validate the same rules.
	var sim = _sim.new()
	var defs: Dictionary = _config.classes()
	defs["tank"]["hurt_shape"] = "blob"
	var direct_errors: Array = sim.start(_sim_map(_blank(6, 6), _dep_base()),
		[_place("r", "red", "tank", Vector2(0.5, 0.5)), _place("b", "blue", "warrior", Vector2(5.5, 5.5))],
		defs, _options(4))
	_check("config", not direct_errors.is_empty(), "sim/definitions invalid shape")
	defs = _config.classes()
	defs["tank"]["hurt_shape"] = "rect"
	defs["tank"]["move_speed"] = 1.5
	direct_errors = sim.start(_sim_map(_blank(6, 6), _dep_base()),
		[_place("r", "red", "tank", Vector2(0.5, 0.5)), _place("b", "blue", "warrior", Vector2(5.5, 5.5))],
		defs, _options(4))
	_check("config", not direct_errors.is_empty() and _has_token(direct_errors, "move_speed"), "sim/rect moving rejected")
	defs["tank"]["move_speed"] = 0.0
	direct_errors = sim.start(_sim_map(_blank(6, 6), _dep_base()),
		[_place("r", "red", "tank", Vector2(0.5, 0.5)), _place("b", "blue", "warrior", Vector2(5.5, 5.5))],
		defs, _options(4))
	var snap: Dictionary = sim.snapshot()
	var rect_unit: Dictionary = {}
	for u in snap["units"]:
		if String(u["id"]) == "r":
			rect_unit = u
	_check("config", direct_errors.is_empty() and String(rect_unit.get("hurt_shape", "")) == "rect", "sim/rect boss accepted", str(direct_errors))


# ---------------------------------------------------------------------------
# Sim: swept target-only arrow, fixed fireball detonation
# ---------------------------------------------------------------------------

func _unit_pos(snap: Dictionary, id: String) -> Vector2:
	for u in snap["units"]:
		if String(u["id"]) == id:
			return u["position"]
	return Vector2(-9999.0, -9999.0)


func _circle_at(pos: Vector2, radius: float) -> Dictionary:
	return {"position": pos, "body_size": Vector2(0.6, 0.6), "hurt_shape": "circle", "hurt_radius": radius}


func _test_arrow() -> void:
	var rows := _mark(_blank(16, 10), {Vector2i(1, 5): "F", Vector2i(7, 5): "F"}, "F")
	var dep := _blank(16, 10, "0")
	dep = _mark(dep, {Vector2i(1, 5): "1", Vector2i(7, 5): "1", Vector2i(12, 4): "1"}, "1")
	dep = _mark(dep, {Vector2i(13, 5): "2", Vector2i(13, 6): "2"}, "2")
	var defs: Dictionary = _config.classes()
	defs["archer"]["range"] = 12.5
	defs["archer"]["projectile_speed"] = 30.0
	defs["archer"]["damage"] = 5.0
	defs["mage"]["hp"] = 10000.0
	defs["mage"]["damage"] = 1.0
	defs["mage"]["range"] = 1.2
	defs["mage"]["projectile_speed"] = 1.0
	defs["warrior"]["hp"] = 10000.0
	defs["warrior"]["damage"] = 1.0
	defs["warrior"]["move_speed"] = 8.0
	defs["tank"]["hp"] = 10000.0
	defs["tank"]["damage"] = 1.0
	defs["tank"]["move_speed"] = 0.5
	defs["tank"]["hurt_radius"] = 0.6
	var placements := [
		_place("red_archer", "red", "archer", Vector2(1.5, 5.5)),
		_place("red_friend", "red", "mage", Vector2(7.5, 5.5)),
		_place("red_bait", "red", "tank", Vector2(12.5, 4.5)),
		_place("blue_a", "blue", "mage", Vector2(13.5, 5.5)),
		_place("blue_b", "blue", "warrior", Vector2(13.5, 6.5))]
	var sim = _sim.new()
	var errs: Array = sim.start(_sim_map(rows, dep), placements, defs, _options(10))
	_check("sim", errs.is_empty(), "arrow/start", str(errs))
	if not errs.is_empty():
		return
	var h = _hurt.new()
	var spawn: Dictionary = {}
	var hit_events: Array = []
	var damage_events: Array = []
	var hp0: Dictionary = {}
	for u in sim.snapshot()["units"]:
		hp0[String(u["id"])] = float(u["hp"])
	var arrow_id := ""
	var last_arrow = null
	var cross_friend := false
	var cross_b := false
	for tick in range(70):
		sim.step()
		var snap: Dictionary = sim.snapshot()
		for e in sim.drain_events():
			var kind := String(e["type"])
			if kind == "projectile_spawn" and String(e.get("source_id", "")) == "red_archer":
				spawn = e
				arrow_id = String(e["projectile_id"])
			elif kind == "hit" and String(e.get("kind", "")) == "arrow":
				hit_events.append(e)
			elif kind == "damage":
				damage_events.append(e)
		var arrow_pos = null
		for p in snap["projectiles"]:
			if String(p["id"]) == arrow_id:
				arrow_pos = p["position"]
		if arrow_pos != null:
			if last_arrow != null:
				var fpos := _unit_pos(snap, "red_friend")
				var bpos := _unit_pos(snap, "blue_b")
				if is_finite(h.swept_hit_fraction(last_arrow, arrow_pos, _circle_at(fpos, 0.3))):
					cross_friend = true
				if is_finite(h.swept_hit_fraction(last_arrow, arrow_pos, _circle_at(bpos, 0.3))):
					cross_b = true
			last_arrow = arrow_pos
	var final_snap: Dictionary = sim.snapshot()
	var apos := _unit_pos(final_snap, "blue_a")
	var a_hits: Array = []
	for e in hit_events:
		if String(e["target_id"]) == "blue_a":
			a_hits.append(e)
	_check("sim", not spawn.is_empty() and String(spawn["target_id"]) == "blue_a", "arrow/spawn locked to blue_a")
	_check("sim", a_hits.size() == 1 and hit_events.size() == 1, "arrow/single target-only hit", "hits=%d" % hit_events.size())
	if a_hits.size() == 1:
		var contact: Vector2 = a_hits[0]["position"]
		_check("sim", _ap(contact.distance_to(apos), 0.3, 1.0e-3), "arrow/contact-on-hurt-circle",
			"d=%f" % contact.distance_to(apos))
		_check("sim", contact.x < apos.x - 0.05, "arrow/actual-contact-not-center", str(contact))
		_check("sim", int(a_hits[0]["tick"]) > int(spawn["tick"]), "arrow/flight time")
	_check("sim", cross_friend, "arrow/passes friendly swept segment")
	_check("sim", cross_b, "arrow/passes non-target enemy swept segment")
	var friend_hp := 0.0
	for u in final_snap["units"]:
		if String(u["id"]) == "red_friend":
			friend_hp = float(u["hp"])
	_check("sim", _ap(friend_hp, float(hp0["red_friend"])), "arrow/friendly hp untouched",
		"%f vs %f" % [friend_hp, float(hp0["red_friend"])])
	var bad_damage := false
	for e in damage_events:
		if String(e.get("kind", "")) == "arrow" and String(e["target_id"]) != "blue_a":
			bad_damage = true
	_check("sim", not bad_damage, "arrow/damage target-only")


func _test_fireball() -> void:
	var rows := _mark(_blank(10, 10), {Vector2i(1, 5): "F", Vector2i(3, 5): "F"}, "F")
	var dep := _blank(10, 10, "0")
	dep = _mark(dep, {Vector2i(1, 5): "1", Vector2i(3, 5): "1"}, "1")
	dep = _mark(dep, {Vector2i(4, 5): "2"}, "2")
	var defs: Dictionary = _config.classes()
	defs["mage"]["hp"] = 10000.0
	defs["mage"]["damage"] = 7.0
	defs["mage"]["range"] = 3.0
	defs["mage"]["projectile_speed"] = 5.0
	defs["archer"]["hp"] = 10000.0
	defs["archer"]["damage"] = 0.0
	defs["archer"]["range"] = 0.1
	defs["tank"]["hp"] = 10000.0
	defs["tank"]["damage"] = 1.0
	var placements := [
		_place("red_mage", "red", "mage", Vector2(1.5, 5.5)),
		_place("red_friend", "red", "archer", Vector2(3.5, 5.5)),
		_place("blue_target", "blue", "tank", Vector2(4.5, 5.5))]
	var sim = _sim.new()
	var errs: Array = sim.start(_sim_map(rows, dep), placements, defs, _options(10))
	_check("sim", errs.is_empty(), "fireball/start", str(errs))
	if not errs.is_empty():
		return
	var h = _hurt.new()
	var spawn: Dictionary = {}
	var explosions: Array = []
	var friend_fireball_damage := false
	var fireball_id := ""
	var last_ball = null
	var cross_friend := false
	var target_damage := false
	for tick in range(80):
		sim.step()
		var snap: Dictionary = sim.snapshot()
		for e in sim.drain_events():
			var kind := String(e["type"])
			if kind == "projectile_spawn" and String(e.get("source_id", "")) == "red_mage":
				spawn = e
				fireball_id = String(e["projectile_id"])
			elif kind == "hit" and String(e.get("kind", "")) == "fireball" and String(e["target_id"]) == "":
				explosions.append(e)
			elif kind == "damage" and String(e.get("kind", "")) == "fireball":
				if String(e["target_id"]) == "blue_target":
					target_damage = true
				if String(e["target_id"]) == "red_friend":
					friend_fireball_damage = true
		var ball_pos = null
		for p in snap["projectiles"]:
			if String(p["id"]) == fireball_id:
				ball_pos = p["position"]
		if ball_pos != null:
			if last_ball != null:
				var fpos := _unit_pos(snap, "red_friend")
				if is_finite(h.swept_hit_fraction(last_ball, ball_pos, _circle_at(fpos, 0.3))):
					cross_friend = true
			last_ball = ball_pos
	_check("sim", not spawn.is_empty(), "fireball/spawn")
	if spawn.is_empty():
		return
	var destination: Vector2 = spawn["destination"]
	_check("sim", explosions.size() == 1, "fireball/single explosion", "n=%d" % explosions.size())
	if explosions.size() == 1:
		var hit: Dictionary = explosions[0]
		var position: Vector2 = hit["position"]
		var travel: float = defs["mage"]["projectile_speed"] / 60.0
		var expected_tick := int(spawn["tick"]) + int(ceil(destination.distance_to(spawn["position"]) / travel))
		_check("sim", position.distance_to(destination) <= 1.0e-9, "fireball/detonates at fixed destination",
			"%s vs %s" % [str(position), str(destination)])
		_check("sim", absi(int(hit["tick"]) - expected_tick) <= 1, "fireball/full travel time",
			"%d vs %d" % [int(hit["tick"]), expected_tick])
	_check("sim", cross_friend, "fireball/passes friendly")
	_check("sim", target_damage, "fireball/AOE damages target at destination")
	_check("sim", not friend_fireball_damage, "fireball/no early hurt on friendly")


# ---------------------------------------------------------------------------
# Determinism: same seed on the normal fixture, full snapshots and events
# ---------------------------------------------------------------------------

func _test_determinism() -> void:
	var loaded: Dictionary = _config.new().load_file(FIXTURE)
	var errors: Array = loaded.get("errors", [])
	_check("determinism", errors.is_empty(), "fixture/load", str(errors))
	if not errors.is_empty():
		return
	var data: Dictionary = loaded["data"]
	var ticks := 120 if _smoke else 360
	var s1 = _sim.new()
	var s2 = _sim.new()
	var e1: Array = s1.start(data["map"], data["placements"], data["classes"], data["options"])
	var e2: Array = s2.start(data["map"], data["placements"], data["classes"], data["options"])
	_check("determinism", e1.is_empty() and e2.is_empty(), "fixture/start", "%s %s" % [str(e1), str(e2)])
	if not e1.is_empty() or not e2.is_empty():
		return
	var snapshot_equal := true
	var events_equal := true
	var events: Array = []
	for tick in range(ticks):
		s1.step()
		s2.step()
		var a: Dictionary = s1.snapshot()
		var b: Dictionary = s2.snapshot()
		var ea: Array = s1.drain_events()
		var eb: Array = s2.drain_events()
		events.append_array(ea)
		if snapshot_equal and not _same(a, b):
			snapshot_equal = false
			_check("determinism", false, "snapshot/diverged", "tick=%d" % tick)
		if events_equal and not _same(ea, eb):
			events_equal = false
			_check("determinism", false, "events/diverged", "tick=%d" % tick)
	_check("determinism", snapshot_equal and events_equal, "same seed full snapshot+event stream")
	var final_snap: Dictionary = s1.snapshot()
	_check("determinism", int(final_snap["tick"]) == ticks and int(final_snap["random_seed"]) == int(data["options"]["random_seed"]),
		"fixture/tick+seed")
	_check("determinism", String(final_snap["status"]) == "running" and String(s1.get_status()) == "running", "fixture/still running")
	var metadata_ok := true
	var metadata_detail := ""
	var expected_radius := 0.0
	for u in final_snap["units"]:
		var radius := float(u.get("hurt_radius", 0.0))
		var shape := String(u.get("hurt_shape", ""))
		var body: Vector2 = u["body_size"]
		expected_radius = minf(body.x, body.y) * 0.5
		if shape != "circle" and shape != "rect":
			metadata_ok = false
			metadata_detail = "%s shape=%s" % [String(u["id"]), shape]
		elif radius <= 0.0 or not is_finite(radius):
			metadata_ok = false
			metadata_detail = "%s radius=%f" % [String(u["id"]), radius]
		elif shape == "circle" and not _ap(radius, expected_radius, 1.0e-6):
			metadata_ok = false
			metadata_detail = "%s radius=%.17f expected=%.17f" % [String(u["id"]), radius, expected_radius]
	_check("determinism", metadata_ok and not (final_snap["units"] as Array).is_empty(), "snapshot/hurt metadata", metadata_detail)
	var schema_ok := true
	for e in events:
		var kind := String(e.get("type", ""))
		if not ["attack", "hit", "projectile_spawn", "damage", "death", "result"].has(kind):
			schema_ok = false
		for key in ["tick", "time", "type"]:
			if not e.has(key):
				schema_ok = false
		if kind in ["attack", "hit", "damage"]:
			var pos = e.get("position", null)
			if typeof(pos) != TYPE_VECTOR2 or not is_finite(pos.x) or not is_finite(pos.y):
				schema_ok = false
	_check("determinism", schema_ok and not events.is_empty(), "events/schema")


# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------

func _write_report(started: int) -> void:
	var status := "passed"
	var code := 0
	if not _pending.is_empty():
		status = "pending_dependency"
		code = 2
	elif not _failures.is_empty():
		status = "failed"
		code = 1
	_report = {
		"schema": "point_circle_w3_tests",
		"generated_at": Time.get_datetime_string_from_system(true),
		"godot_version": String(Engine.get_version_info().get("string", "")),
		"status": status,
		"arguments": {"smoke": _smoke, "out": _out},
		"dependencies": _loaded,
		"pending": _pending,
		"checks": _checks,
		"groups": _groups,
		"failures": _failures,
		"metrics": {"elapsed_ms": Time.get_ticks_msec() - started,
			"determinism_ticks": 120 if _smoke else 360}}
	var file := FileAccess.open(_out, FileAccess.WRITE)
	if file == null:
		push_error("cannot write report: " + _out)
		quit(3)
		return
	file.store_string(JSON.stringify(_report, "  "))
	file.close()
	quit(code)

func _test_attack_target_lock() -> void:
	for class_id in ["archer", "mage"]:
		var defs: Dictionary = _config.classes()
		for key in defs:
			defs[key]["hp"] = 10000.0
			defs[key]["damage"] = 0.0
			defs[key]["move_speed"] = 0.01
		defs[class_id]["range"] = 3.2
		var dep := _blank(10, 4, "0")
		dep = _mark(dep, {Vector2i(1, 1): "1"}, "1")
		dep = _mark(dep, {Vector2i(4, 1): "2", Vector2i(5, 1): "2"}, "2")
		var sim = _sim.new()
		var errors: Array = sim.start(_sim_map(_blank(10, 4), dep), [
			_place("red", "red", class_id, Vector2(1.5, 1.5)),
			_place("blue_a", "blue", "warrior", Vector2(4.5, 1.5)),
			_place("blue_b", "blue", "warrior", Vector2(5.5, 1.5))], defs, _options(4))
		_check("target_lock", errors.is_empty(), class_id + "/start", str(errors))
		if not errors.is_empty(): continue
		sim.step()
		var red: Dictionary = sim._units_by_id["red"]
		var a: Dictionary = sim._units_by_id["blue_a"]
		var b: Dictionary = sim._units_by_id["blue_b"]
		_check("target_lock", red.target_id == "blue_a" and red.get("attack_target_locked", false), class_id + "/lock_on_windup")
		b.position = Vector2(2.5, 1.5)
		for tick in range(35): sim.step()
		_check("target_lock", red.target_id == "blue_a", class_id + "/keep_through_windup_backswing_cooldown")
		a.position = Vector2(8.5, 1.5)
		sim.step()
		_check("target_lock", red.target_id == "blue_b", class_id + "/release_out_of_range")
		# Force the next attack window open, then remove its living target.
		red.next_release_tick = 0
		sim.step()
		a.position = Vector2(3.5, 1.5)
		b.hp = 0.0
		sim.step()
		_check("target_lock", red.target_id == "blue_a", class_id + "/release_on_death")
		# A merely selected target while waiting for the first attack is not locked.
		red.phase = "cooldown"
		red.attack_target_locked = false
		red.next_release_tick = 10000
		b.hp = 10000.0
		b.dead = false
		b.position = Vector2(2.5, 1.5)
		sim.step()
		_check("target_lock", red.target_id == "blue_b" and not red.attack_target_locked, class_id + "/no_lock_before_attack")
		# Chase decisions still refresh each tick.
		red.range = 0.1
		red.move_speed = 1.5
		a.position = Vector2(6.5, 1.5)
		b.position = Vector2(8.5, 1.5)
		sim.step()
		var first: String = red.target_id
		b.position = Vector2(3.5, 1.5)
		sim.step()
		_check("target_lock", first == "blue_a" and red.target_id == "blue_b", class_id + "/chase_reselect_each_tick")
