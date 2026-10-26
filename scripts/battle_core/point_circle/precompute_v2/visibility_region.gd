extends RefCounted
## Full fixed-anchor visibility region (precompute v2, V1).
##
## The legal center region is `bounds` minus the strict interior of every
## inflated obstacle rectangle (rectangles are the ORIGINAL unclipped ones;
## `bounds` clips visibility, never the obstacles).  `build` produces an exact
## analytic union of angular event sectors: event directions are all contour
## vertices, all inflated-rectangle corners and all inset-bounds corners.
## Between two consecutive events the first-blocking supporting line is fixed,
## so intersecting both event rays with that line yields an exact closed
## triangle (or a zero-area one).  Exact event rays are additionally stored as
## radial spokes, which keeps wall-tangent / corner-grazing visibility that a
## triangle alone would miss.
##
## `closest_attack` intersects the target rounded-rectangle goal with the
## region boundary and minimizes the anchor distance.  It never scans walls:
## every point on a region edge is visible by construction.

const Geometry := preload("res://scripts/battle_core/point_circle/geometry.gd")

const EPS := 1e-5
const TINY := 1e-12
const DIR_EPS := 1e-7
const ANGLE_EPS := 1e-9
const TAU_F := TAU


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

static func build(
	anchor: Vector2,
	bounds: Rect2,
	inflated_rects: Array,
	contour_vertices: Array
) -> Dictionary:
	var region: Dictionary = {
		"anchor": anchor,
		"bounds": bounds,
		"triangles": [],
		"spokes": [],
		"incomplete": false,
		"reason": "",
		"stats": {
			"events": 0,
			"sectors": 0,
			"triangles": 0,
			"spokes": 0,
			"rects": 0,
			"clipped": 0,
			"degenerate_sectors": 0
		}
	}
	var stats: Dictionary = region["stats"]
	if not _finite_vec(anchor) or not _finite_rect(bounds):
		region["incomplete"] = true
		region["reason"] = "invalid_input"
		return region
	var bnd: Rect2 = bounds.abs()
	if not _point_in_rect(anchor, bnd, EPS):
		region["incomplete"] = true
		region["reason"] = "anchor_outside_bounds"
		return region

	var clear: Array[Rect2] = []
	for raw in inflated_rects:
		if typeof(raw) != TYPE_RECT2:
			continue
		var rect: Rect2 = raw
		if not _finite_rect(rect):
			region["incomplete"] = true
			region["reason"] = "non_finite_rect"
			continue
		var usable: Rect2 = rect.abs()
		if usable.size.x <= 0.0 or usable.size.y <= 0.0:
			continue
		# Original geometry: EPS is a comparison tolerance only.  Shrinking
		# here would invent a fake face offset and move legal tangent points.
		clear.append(usable)
	stats["rects"] = clear.size()

	for rect in clear:
		if _inside_open(anchor, rect):
			# The anchor itself is not a legal center: nothing is visible.
			region["incomplete"] = true
			region["reason"] = "anchor_inside_obstacle"
			return region

	var angles: Array = []
	for rect in clear:
		_add_corner_angle(angles, anchor, rect.position)
		_add_corner_angle(angles, anchor, Vector2(rect.end.x, rect.position.y))
		_add_corner_angle(angles, anchor, rect.end)
		_add_corner_angle(angles, anchor, Vector2(rect.position.x, rect.end.y))
	_add_corner_angle(angles, anchor, bnd.position)
	_add_corner_angle(angles, anchor, Vector2(bnd.end.x, bnd.position.y))
	_add_corner_angle(angles, anchor, bnd.end)
	_add_corner_angle(angles, anchor, Vector2(bnd.position.x, bnd.end.y))
	for raw in contour_vertices:
		if typeof(raw) == TYPE_VECTOR2:
			_add_corner_angle(angles, anchor, raw)

	var unique: Array = _unique_angles(angles)
	stats["events"] = unique.size()
	var spokes: Array = region["spokes"]
	var event_points: Array = []
	for raw_angle in unique:
		var direction: Vector2 = Vector2.from_angle(float(raw_angle))
		var cast: Dictionary = _cast(anchor, direction, clear, bnd)
		var endpoint: Vector2 = cast["point"]
		if endpoint.distance_to(anchor) <= EPS:
			endpoint = anchor
		spokes.append([anchor, endpoint])
		event_points.append(endpoint)

	var triangles: Array = region["triangles"]
	if unique.size() >= 2:
		for index in range(unique.size()):
			var angle_a: float = float(unique[index])
			var angle_b: float
			if index + 1 < unique.size():
				angle_b = float(unique[index + 1])
			else:
				angle_b = float(unique[0]) + TAU_F
			stats["sectors"] = int(stats["sectors"]) + 1
			var mid_angle: float = (angle_a + angle_b) * 0.5
			var dir_mid: Vector2 = Vector2.from_angle(mid_angle)
			var cast: Dictionary = _cast(anchor, dir_mid, clear, bnd)
			var hit: float = float(cast["t"])
			if hit <= TINY:
				# Open sector with no positive visibility; exact event rays are
				# still covered by the spokes.
				stats["degenerate_sectors"] = int(stats["degenerate_sectors"]) + 1
				continue
			var support: Dictionary = _support(cast, clear, bnd)
			var dir_a: Vector2 = Vector2.from_angle(angle_a)
			var dir_b: Vector2 = Vector2.from_angle(angle_b)
			var fallback_a: Vector2 = event_points[index]
			var fallback_b: Vector2 = event_points[0] if index + 1 >= unique.size() else event_points[index + 1]
			var endpoint_a: Vector2 = _support_point(anchor, dir_a, support, fallback_a, region)
			var endpoint_b: Vector2 = _support_point(anchor, dir_b, support, fallback_b, region)
			if endpoint_a.distance_to(anchor) <= EPS and endpoint_b.distance_to(anchor) <= EPS:
				stats["degenerate_sectors"] = int(stats["degenerate_sectors"]) + 1
				continue
			triangles.append([anchor, endpoint_a, endpoint_b])

	stats["triangles"] = triangles.size()
	stats["spokes"] = spokes.size()
	region["triangles"] = triangles
	region["spokes"] = spokes
	region["terminal_edges"] = _terminal_edges_from_triangles(region)
	stats["terminal_edges"] = (region["terminal_edges"] as Array).size()
	return region


static func stats(region: Dictionary) -> Dictionary:
	var raw = region.get("stats", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return (raw as Dictionary).duplicate(true)


# ---------------------------------------------------------------------------
# Membership
# ---------------------------------------------------------------------------

static func contains(region: Dictionary, point: Vector2) -> bool:
	if not _finite_vec(point):
		return false
	var anchor_raw = region.get("anchor", null)
	if typeof(anchor_raw) != TYPE_VECTOR2:
		return false
	var anchor: Vector2 = anchor_raw
	if point.distance_to(anchor) <= EPS:
		return true
	var bounds_raw = region.get("bounds", null)
	if typeof(bounds_raw) != TYPE_RECT2:
		return false
	var bounds: Rect2 = bounds_raw
	if not _point_in_rect(point, bounds, EPS):
		return false
	var spokes: Array = region.get("spokes", [])
	for raw in spokes:
		var pair: Array = raw
		if pair.size() >= 2:
			var a: Vector2 = pair[0]
			var b: Vector2 = pair[1]
			if _point_on_segment(point, a, b):
				return true
	var triangles: Array = region.get("triangles", [])
	for raw in triangles:
		var tri: Array = raw
		if tri.size() < 3:
			continue
		var a: Vector2 = tri[0]
		var b: Vector2 = tri[1]
		var c: Vector2 = tri[2]
		if maxf(a.x, maxf(b.x, c.x)) + EPS < point.x:
			continue
		if minf(a.x, minf(b.x, c.x)) - EPS > point.x:
			continue
		if maxf(a.y, maxf(b.y, c.y)) + EPS < point.y:
			continue
		if minf(a.y, minf(b.y, c.y)) - EPS > point.y:
			continue
		if _point_in_triangle(point, a, b, c):
			return true
	return false


# ---------------------------------------------------------------------------
# Closest attack terminal
# ---------------------------------------------------------------------------

static func closest_attack(
	region: Dictionary,
	target_position: Vector2,
	target_half: Vector2,
	attack_range: float
) -> Dictionary:
	var result: Dictionary = {
		"reachable": false,
		"distance": INF,
		"point": Vector2.ZERO,
		"incomplete": bool(region.get("incomplete", false))
	}
	var anchor_raw = region.get("anchor", null)
	if typeof(anchor_raw) != TYPE_VECTOR2:
		return result
	var anchor: Vector2 = anchor_raw
	if not _finite_vec(anchor) or not _finite_vec(target_position):
		return result
	if not is_finite(target_half.x) or not is_finite(target_half.y) or not is_finite(attack_range):
		return result
	var hx: float = maxf(target_half.x, 0.0)
	var hy: float = maxf(target_half.y, 0.0)
	var attack: float = maxf(attack_range, 0.0)

	if _goal_contains(anchor, target_position, hx, hy, attack):
		return {
			"reachable": true,
			"distance": 0.0,
			"point": anchor,
			"incomplete": bool(region.get("incomplete", false))
		}

	# Unconstrained nearest rounded-rectangle point.  If it is visible it is
	# the global optimum, so no boundary candidate work is needed.
	var box_point: Vector2 = Vector2(
		clampf(anchor.x, target_position.x - hx, target_position.x + hx),
		clampf(anchor.y, target_position.y - hy, target_position.y + hy)
	)
	var box_delta: Vector2 = box_point - anchor
	var box_distance: float = box_delta.length()
	if box_distance > TINY:
		var nearest: Vector2 = anchor + box_delta / box_distance * maxf(box_distance - attack, 0.0)
		if contains(region, nearest):
			return {
				"reachable": true,
				"distance": anchor.distance_to(nearest),
				"point": nearest,
				"incomplete": bool(region.get("incomplete", false))
			}

	var reach: float = hx + attack
	var reach_y: float = hy + attack
	var goal_bounds: Rect2 = Rect2(
		target_position - Vector2(reach, reach_y), Vector2(2.0 * reach, 2.0 * reach_y)
	).grow(EPS)
	var state: Array = [INF, Vector2.ZERO]

	# Prepared union boundary, excluding radial edges internal to the fan.
	# Exposed radial shadows and 1D tangent spokes are preserved.
	var terminal_edges: Array = region.get("terminal_edges", [])
	for raw in terminal_edges:
		var edge: Array = raw
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		_consider_point(state, a, anchor, target_position, hx, hy, attack)
		_consider_point(state, b, anchor, target_position, hx, hy, attack)
		_consider_edge(state, a, b, goal_bounds, anchor, target_position, hx, hy, attack)

	var best: float = float(state[0])
	if not is_finite(best):
		return result
	result["reachable"] = true
	result["distance"] = best
	result["point"] = state[1]
	return result


static func _consider_point(
	state: Array,
	point: Vector2,
	anchor: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	attack: float
) -> void:
	if not _finite_vec(point):
		return
	if not _goal_contains(point, center, hx, hy, attack):
		return
	var distance: float = anchor.distance_to(point)
	if distance < float(state[0]) - TINY:
		state[0] = distance
		state[1] = point


static func _consider_edge(
	state: Array,
	a: Vector2,
	b: Vector2,
	goal_bounds: Rect2,
	anchor: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	attack: float
) -> void:
	if maxf(a.x, b.x) < goal_bounds.position.x or minf(a.x, b.x) > goal_bounds.end.x:
		return
	if maxf(a.y, b.y) < goal_bounds.position.y or minf(a.y, b.y) > goal_bounds.end.y:
		return
	var local: Array = []
	Geometry._add_goal_edge_intersections(local, a, b, center, hx, hy, attack)
	Geometry._add_anchor_edge_projection(local, anchor, a, b, center, hx, hy, attack)
	for raw in local:
		if typeof(raw) == TYPE_VECTOR2:
			_consider_point(state, raw, anchor, center, hx, hy, attack)


# ---------------------------------------------------------------------------
# Ray casting against the legal center region
# ---------------------------------------------------------------------------
# The blocked set is the OPEN interior of each inflated rectangle shrunk by
# EPS (the same predicate as terrain.position_clear).  Touching a face is
# legal, so a corner-grazing ray and a face-collinear ray pass through.

static func _cast(origin: Vector2, direction: Vector2, rects: Array, bounds: Rect2) -> Dictionary:
	var best: float = _bounds_exit(origin, direction, bounds)
	var best_index: int = -1
	for index in range(rects.size()):
		var entry: float = _ray_rect_entry(origin, direction, rects[index])
		if entry < best - TINY:
			best = entry
			best_index = index
	return {"t": best, "index": best_index, "point": origin + direction * best}


static func _ray_rect_entry(origin: Vector2, direction: Vector2, rect: Rect2) -> float:
	# Vertex coordinates and Rect2.end use different float32 arithmetic paths.
	# Classify a face within terrain's EPS as touching; do not move that face.
	var t_enter: float = -INF
	var t_exit: float = INF
	for axis in [0, 1]:
		var low: float = float(rect.position[axis]) - float(origin[axis])
		var high: float = float(rect.end[axis]) - float(origin[axis])
		if absf(low) <= EPS:
			low = 0.0
		if absf(high) <= EPS:
			high = 0.0
		var d: float = direction[axis]
		if absf(d) <= DIR_EPS:
			if low >= 0.0 or high <= 0.0:
				return INF
			continue
		var t0: float = low / d
		var t1: float = high / d
		t_enter = maxf(t_enter, minf(t0, t1))
		t_exit = minf(t_exit, maxf(t0, t1))
	if t_exit <= maxf(t_enter, 0.0) + TINY:
		return INF
	return maxf(t_enter, 0.0)


static func _bounds_exit(origin: Vector2, direction: Vector2, bounds: Rect2) -> float:
	var lo: Vector2 = bounds.position
	var hi: Vector2 = bounds.end
	var t_exit: float = INF

	if absf(direction.x) <= TINY:
		if origin.x < lo.x - TINY or origin.x > hi.x + TINY:
			return 0.0
	else:
		var tx0: float = (lo.x - origin.x) / direction.x
		var tx1: float = (hi.x - origin.x) / direction.x
		t_exit = minf(t_exit, maxf(tx0, tx1))

	if absf(direction.y) <= TINY:
		if origin.y < lo.y - TINY or origin.y > hi.y + TINY:
			return 0.0
	else:
		var ty0: float = (lo.y - origin.y) / direction.y
		var ty1: float = (hi.y - origin.y) / direction.y
		t_exit = minf(t_exit, maxf(ty0, ty1))

	if not is_finite(t_exit) or t_exit <= 0.0:
		return 0.0
	return t_exit


static func _support(cast: Dictionary, rects: Array, bounds: Rect2) -> Dictionary:
	var point: Vector2 = cast["point"]
	var index: int = int(cast["index"])
	var rect: Rect2 = bounds
	if index >= 0 and index < rects.size():
		rect = rects[index]
	var dl: float = absf(point.x - rect.position.x)
	var dr: float = absf(point.x - rect.end.x)
	var dt: float = absf(point.y - rect.position.y)
	var db: float = absf(point.y - rect.end.y)
	var best: float = dl
	var axis: int = 0
	var coord: float = rect.position.x
	if dr < best:
		best = dr
		coord = rect.end.x
	if dt < best:
		best = dt
		axis = 1
		coord = rect.position.y
	if db < best:
		axis = 1
		coord = rect.end.y
	return {"axis": axis, "coord": coord, "index": index}


static func _support_point(
	anchor: Vector2,
	direction: Vector2,
	support: Dictionary,
	fallback: Vector2,
	region: Dictionary
) -> Vector2:
	var axis: int = int(support["axis"])
	var coord: float = float(support["coord"])
	var origin_axis: float = anchor.x if axis == 0 else anchor.y
	var dir_axis: float = direction.x if axis == 0 else direction.y
	var delta: float = coord - origin_axis
	if absf(delta) <= EPS:
		delta = 0.0
	if absf(dir_axis) <= TINY:
		if absf(delta) <= EPS:
			# Supporting line passes through the anchor; the sector boundary
			# is degenerate there (zero-width), so the anchor is exact.
			return anchor
		region["incomplete"] = true
		region["reason"] = "parallel_support_fallback"
		return fallback
	var t: float = delta / dir_axis
	if not is_finite(t) or t < -TINY:
		region["incomplete"] = true
		region["reason"] = "negative_support_fallback"
		return fallback
	return anchor + direction * maxf(t, 0.0)


# ---------------------------------------------------------------------------
# Small geometry helpers
# ---------------------------------------------------------------------------

static func _add_corner_angle(out: Array, anchor: Vector2, corner: Vector2) -> void:
	var delta: Vector2 = corner - anchor
	if delta.length_squared() <= TINY * TINY:
		return
	out.append(fposmod(atan2(delta.y, delta.x), TAU_F))


static func _unique_angles(raw: Array) -> Array:
	raw.sort()
	var out: Array = []
	for value in raw:
		var angle: float = float(value)
		if out.is_empty() or angle - float(out[out.size() - 1]) > ANGLE_EPS:
			out.append(angle)
	if out.size() >= 2:
		var first: float = float(out[0])
		var last: float = float(out[out.size() - 1])
		if first + TAU_F - last <= ANGLE_EPS:
			out.pop_back()
	return out


static func _inside_open(point: Vector2, rect: Rect2) -> bool:
	return point.x > rect.position.x + EPS and point.x < rect.end.x - EPS and point.y > rect.position.y + EPS and point.y < rect.end.y - EPS



static func _point_in_rect(point: Vector2, rect: Rect2, tolerance: float) -> bool:
	return (
		point.x >= rect.position.x - tolerance
		and point.x <= rect.end.x + tolerance
		and point.y >= rect.position.y - tolerance
		and point.y <= rect.end.y + tolerance
	)


static func _finite_rect(rect: Rect2) -> bool:
	return (
		is_finite(rect.position.x)
		and is_finite(rect.position.y)
		and is_finite(rect.size.x)
		and is_finite(rect.size.y)
	)


static func _finite_vec(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


static func _point_on_segment(point: Vector2, a: Vector2, b: Vector2) -> bool:
	var ab: Vector2 = b - a
	var length_sq: float = ab.length_squared()
	if length_sq <= TINY * TINY:
		return point.distance_to(a) <= EPS
	var t: float = (point - a).dot(ab) / length_sq
	if t < -EPS or t > 1.0 + EPS:
		return false
	var projected: Vector2 = a + ab * clampf(t, 0.0, 1.0)
	return point.distance_to(projected) <= EPS


static func _point_in_triangle(point: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var scale: float = maxf(1.0, maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))))
	var tolerance: float = EPS * scale
	var d1: float = (b - a).cross(point - a)
	var d2: float = (c - b).cross(point - b)
	var d3: float = (a - c).cross(point - c)
	var has_negative: bool = d1 < -tolerance or d2 < -tolerance or d3 < -tolerance
	var has_positive: bool = d1 > tolerance or d2 > tolerance or d3 > tolerance
	return not (has_negative and has_positive)


static func _goal_contains(
	point: Vector2, center: Vector2, hx: float, hy: float, attack: float
) -> bool:
	var dx: float = maxf(absf(point.x - center.x) - hx, 0.0)
	var dy: float = maxf(absf(point.y - center.y) - hy, 0.0)
	var limit: float = attack + EPS
	return dx * dx + dy * dy <= limit * limit


## Load-time extraction of the boundary of the closed triangle/spoke union.
## Each sector base is outer boundary. At each event ray, the common radial
## prefix visible on BOTH angular sides is internal; only the interval after
## min(left_limit,right_limit), plus any longer exact tangent spoke, remains.
## No angular sampling, obstacle scan or approximate hull is introduced.
static func _terminal_edges_from_triangles(region: Dictionary) -> Array:
	var out: Array = []
	var anchor: Vector2 = region["anchor"]
	var triangles: Array = region.get("triangles", [])
	for raw in triangles:
		var tri: Array = raw
		var first: Vector2 = tri[1]
		var second: Vector2 = tri[2]
		if first.distance_to(second) > EPS:
			out.append([first, second])
	for raw in region.get("spokes", []):
		var spoke: Array = raw
		var endpoint: Vector2 = spoke[1]
		var delta := endpoint - anchor
		var length := delta.length()
		if length <= EPS:
			continue
		var direction := delta / length
		var left := 0.0
		var right := 0.0
		for tri_raw in triangles:
			var tri: Array = tri_raw
			for index in [1, 2]:
				var point: Vector2 = tri[index]
				var radial := point - anchor
				var reach := direction.dot(radial)
				if reach <= EPS or absf(direction.cross(radial)) > EPS:
					continue
				var other: Vector2 = tri[3 - index]
				var side := direction.cross(other - anchor)
				if side > TINY:
					left = maxf(left, reach)
				elif side < -TINY:
					right = maxf(right, reach)
		var low := minf(left, right)
		var high := maxf(length, maxf(left, right))
		if high - low > EPS:
			out.append([anchor + direction * low, anchor + direction * high])
	return out
