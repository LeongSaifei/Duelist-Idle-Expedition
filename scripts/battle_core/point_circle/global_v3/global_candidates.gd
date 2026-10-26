extends RefCounted
## Global goal-candidate geometry (v3 + point-circle-v1).
##
## The attack goal G is one of:
##   * circle target (half == ZERO): the closed DISK center/radius
##     (range + hurt radius) -- one real circle; or
##   * rect target: the target AABB expanded by a disk of attacker range -- a
##     solid, convex rounded rectangle.
## This file is pure static geometry.  It does not read terrain, build paths,
## validate standing positions, or decide visibility; the caller owns those.
##
## The only per-anchor work here is one Euclidean projection onto G per
## contour vertex.  Boundary candidates come from real contour edge segments,
## never from fixed-anchor visibility shadow rays.  For a disk that means the
## TRUE circle/segment intersections (at most two per edge); the four
## degenerate rounded-box sides and quarters are not generated at all.
##
## W1 scheme1 (2026-10-24): the contour edge list is immutable after graph
## preparation, so its static endpoint / AABB / delta / length data is prepared
## ONCE by prepare_edges() in the original physical contour order and reused by
## build_prepared().  build() keeps the original eager contract and stays the
## reference path; both variants return identical fields, values and order.
## No lazy projections and no pruning change: only WHEN a static subexpression
## is evaluated changes, never the expression itself.

const Geometry := preload("res://scripts/battle_core/point_circle/geometry.gd")
const EPS: float = 1.0e-5


## Exact Euclidean projection of `anchor` onto the closed solid goal: the
## closed disk when half == ZERO (circle target), otherwise the closed solid
## rounded rectangle.  Points inside (or within EPS of the boundary) stay put.
static func nearest(
	anchor: Vector2,
	center: Vector2,
	half: Vector2,
	attack_range: float
) -> Vector2:
	if not _finite_vec(anchor) or not _finite_vec(center) or not _finite_vec(half):
		return anchor
	var hx: float = _nonneg(half.x)
	var hy: float = _nonneg(half.y)
	var r: float = _nonneg(attack_range)
	if hx <= 0.0 and hy <= 0.0:
		return _nearest_on_disk(anchor, center, r)

	# Nearest point of the inner AABB.  For a point outside the solid rounded
	# rectangle, the answer is q + r * normalize(anchor - q); for a point
	# inside, the delta is zero and the anchor itself is the projection.
	var q: Vector2 = Vector2(
		clampf(anchor.x, center.x - hx, center.x + hx),
		clampf(anchor.y, center.y - hy, center.y + hy)
	)
	var delta: Vector2 = anchor - q
	var distance: float = delta.length()
	if distance <= r + EPS:
		return anchor
	return q + delta * (r / distance)


## Shared goal candidates for a whole contour.
##
## Returns:
##   boundary_points: Array[Vector2] - G boundary hits on real contour edges
##   overlaps:        Array           - finite collinear side/edge overlaps,
##                                      each [Vector2, Vector2] (unordered)
##   vertex_points:   Array[Vector2] - nearest G point for vertices[i]
##   stats:           Dictionary
static func build(
	vertices: Array,
	edges: Array,
	center: Vector2,
	half: Vector2,
	attack_range: float
) -> Dictionary:
	var hx: float = _nonneg(half.x)
	var hy: float = _nonneg(half.y)
	var r: float = _nonneg(attack_range)
	if hx <= 0.0 and hy <= 0.0:
		# Point hurt: the goal boundary is one real circle, so the candidate
		# set is the exact circle/segment intersection set.
		return _build_circle(vertices, edges, center, r)
	var goal_half: Vector2 = Vector2(hx, hy)

	var vertex_points: Array[Vector2] = []
	var invalid_vertices: int = 0
	for raw_vertex in vertices:
		if typeof(raw_vertex) == TYPE_VECTOR2:
			vertex_points.append(nearest(raw_vertex, center, goal_half, r))
		else:
			# Keep the index contract; non-finite marks an unusable entry.
			invalid_vertices += 1
			vertex_points.append(Vector2(INF, INF))

	var raw_hits: Array = []
	var overlaps: Array = []
	var edge_count: int = edges.size()
	var valid_edges: int = 0
	var invalid_edges: int = 0
	var rejected_edges: int = 0

	for raw_edge in edges:
		var pair: Array = _edge_endpoints(raw_edge)
		if pair.is_empty():
			invalid_edges += 1
			continue
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		if not _finite_vec(a) or not _finite_vec(b):
			invalid_edges += 1
			continue
		valid_edges += 1

		# Cheap conservative reject: a segment cannot meet G when even its
		# AABB is farther than r from the inner AABB.
		if not _edge_may_touch_goal(a, b, center, hx, hy, r):
			rejected_edges += 1
			continue

		Geometry._add_goal_edge_intersections(raw_hits, a, b, center, hx, hy, r)
		_collect_side_overlaps(overlaps, a, b, center, hx, hy, r)

	var boundary_points: Array[Vector2] = []
	for raw_hit in raw_hits:
		if typeof(raw_hit) == TYPE_VECTOR2:
			var hit: Vector2 = raw_hit
			_push_unique(boundary_points, hit)
	# The ends of a collinear overlap are boundary intersections too.  The
	# primitive normally supplies them; this keeps the shared data complete.
	for raw_overlap in overlaps:
		var overlap: Array = raw_overlap
		var first: Vector2 = overlap[0]
		var second: Vector2 = overlap[1]
		_push_unique(boundary_points, first)
		_push_unique(boundary_points, second)

	var stats: Dictionary = {
		"shape": "rect",
		"vertex_count": vertices.size(),
		"invalid_vertices": invalid_vertices,
		"edge_count": edge_count,
		"valid_edges": valid_edges,
		"invalid_edges": invalid_edges,
		"bounds_rejected_edges": rejected_edges,
		"boundary_point_count": boundary_points.size(),
		"overlap_count": overlaps.size(),
		"normalized_half": goal_half,
		"normalized_range": r,
	}

	return {
		"boundary_points": boundary_points,
		"overlaps": overlaps,
		"vertex_points": vertex_points,
		"stats": stats,
	}


## Static, target-independent preparation of the PHYSICAL contour edge list
## (graph["edges"], never the visibility adjacency).  Runs ONCE per graph build,
## in the original contour order, and records for every VALID edge its exact
## endpoints, AABB corners, delta b - a, squared length, sqrt length and the
## parameter tolerance EPS / max(length, EPS).
##
## Invalid raw entries (not an Array, fewer than two entries, non-Vector2 ends,
## non-finite ends) are counted but not stored, so build_prepared() reproduces
## build()'s valid_edges / invalid_edges exactly.  A ZERO-length edge stays
## VALID and is stored (length 0, tol_t 1.0): the disk branch keeps its legacy
## "point on the circle" test for it.  Packed arrays keep the traversal
## allocation-free and preserve the original edge order.
static func prepare_edges(edges: Array) -> Dictionary:
	var edge_a := PackedVector2Array()
	var edge_b := PackedVector2Array()
	var edge_lo := PackedVector2Array()
	var edge_hi := PackedVector2Array()
	var edge_delta := PackedVector2Array()
	var edge_length_sq := PackedFloat64Array()
	var edge_length := PackedFloat64Array()
	var edge_tol_t := PackedFloat64Array()
	var invalid_edges: int = 0

	for raw_edge in edges:
		if typeof(raw_edge) != TYPE_ARRAY:
			invalid_edges += 1
			continue
		var pair: Array = raw_edge
		if pair.size() < 2:
			invalid_edges += 1
			continue
		if typeof(pair[0]) != TYPE_VECTOR2 or typeof(pair[1]) != TYPE_VECTOR2:
			invalid_edges += 1
			continue
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		if not _finite_vec(a) or not _finite_vec(b):
			invalid_edges += 1
			continue

		# Literally the eager path's expressions, evaluated once instead of per
		# goal build.  Packed storage is lossless for these float32 Vector2
		# endpoints and for the float64 scalars derived from them.
		var lo: Vector2 = Vector2(minf(a.x, b.x), minf(a.y, b.y))
		var hi: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
		var delta: Vector2 = b - a
		var length_sq: float = delta.length_squared()
		var length: float = sqrt(length_sq)
		edge_a.append(a)
		edge_b.append(b)
		edge_lo.append(lo)
		edge_hi.append(hi)
		edge_delta.append(delta)
		edge_length_sq.append(length_sq)
		edge_length.append(length)
		edge_tol_t.append(EPS / maxf(length, EPS))

	return {
		"edge_count": edges.size(),
		"valid_edges": edge_a.size(),
		"invalid_edges": invalid_edges,
		"a": edge_a,
		"b": edge_b,
		"lo": edge_lo,
		"hi": edge_hi,
		"delta": edge_delta,
		"length_sq": edge_length_sq,
		"length": edge_length,
		"tol_t": edge_tol_t,
	}


## Prepared-input variant of build().  edge_data must come from
## prepare_edges(); every field of the result -- boundary_points, overlaps,
## vertex_points, stats and their insertion order -- equals build() for the same
## vertices / edges / center / half / range, for valid AND invalid geometry.
static func build_prepared(
	vertices: Array,
	edge_data: Dictionary,
	center: Vector2,
	half: Vector2,
	attack_range: float
) -> Dictionary:
	var hx: float = _nonneg(half.x)
	var hy: float = _nonneg(half.y)
	var r: float = _nonneg(attack_range)
	if hx <= 0.0 and hy <= 0.0:
		# Point hurt: the goal boundary is one real circle (see build()).
		return _build_circle_prepared(vertices, edge_data, center, r)
	var goal_half: Vector2 = Vector2(hx, hy)

	var vertex_points: Array[Vector2] = []
	var invalid_vertices: int = 0
	for raw_vertex in vertices:
		if typeof(raw_vertex) == TYPE_VECTOR2:
			vertex_points.append(nearest(raw_vertex, center, goal_half, r))
		else:
			# Keep the index contract; non-finite marks an unusable entry.
			invalid_vertices += 1
			vertex_points.append(Vector2(INF, INF))

	var edge_a: PackedVector2Array = edge_data["a"]
	var edge_b: PackedVector2Array = edge_data["b"]
	var edge_lo: PackedVector2Array = edge_data["lo"]
	var edge_hi: PackedVector2Array = edge_data["hi"]
	var raw_hits: Array = []
	var overlaps: Array = []
	var rejected_edges: int = 0

	for index in range(edge_a.size()):
		var a: Vector2 = edge_a[index]
		var b: Vector2 = edge_b[index]
		var lo: Vector2 = edge_lo[index]
		var hi: Vector2 = edge_hi[index]
		# Same conservative reject; the AABB is the cached one.
		if not _edge_bounds_may_touch(lo, hi, center, hx, hy, r):
			rejected_edges += 1
			continue
		# The original Geometry primitives are kept unchanged for the rect goal.
		Geometry._add_goal_edge_intersections(raw_hits, a, b, center, hx, hy, r)
		_collect_side_overlaps_bounds(
			overlaps, a, b, lo.x, hi.x, lo.y, hi.y, center, hx, hy, r
		)

	var boundary_points: Array[Vector2] = []
	for raw_hit in raw_hits:
		if typeof(raw_hit) == TYPE_VECTOR2:
			var hit: Vector2 = raw_hit
			_push_unique(boundary_points, hit)
	# The ends of a collinear overlap are boundary intersections too.
	for raw_overlap in overlaps:
		var overlap: Array = raw_overlap
		var first: Vector2 = overlap[0]
		var second: Vector2 = overlap[1]
		_push_unique(boundary_points, first)
		_push_unique(boundary_points, second)

	var stats: Dictionary = {
		"shape": "rect",
		"vertex_count": vertices.size(),
		"invalid_vertices": invalid_vertices,
		"edge_count": int(edge_data["edge_count"]),
		"valid_edges": int(edge_data["valid_edges"]),
		"invalid_edges": int(edge_data["invalid_edges"]),
		"bounds_rejected_edges": rejected_edges,
		"boundary_point_count": boundary_points.size(),
		"overlap_count": overlaps.size(),
		"normalized_half": goal_half,
		"normalized_range": r,
	}

	return {
		"boundary_points": boundary_points,
		"overlaps": overlaps,
		"vertex_points": vertex_points,
		"stats": stats,
	}


## Circle-goal variant (half == ZERO).  The goal boundary is ONE circle, so:
##   * boundary_points are the true circle/segment intersections with real
##     contour edges (0..2 per edge), never four duplicated rounded-box
##     quarters or degenerate side/center points;
##   * there are no collinear side overlaps: a straight segment cannot lie
##     along a circle, so the overlap set is empty by construction;
##   * each vertex projects onto the closed disk (already inside stays put).
static func _build_circle(
	vertices: Array, edges: Array, center: Vector2, r: float
) -> Dictionary:
	var vertex_points: Array[Vector2] = []
	var invalid_vertices: int = 0
	for raw_vertex in vertices:
		if typeof(raw_vertex) == TYPE_VECTOR2:
			var vertex: Vector2 = raw_vertex
			vertex_points.append(_nearest_on_disk(vertex, center, r))
		else:
			invalid_vertices += 1
			# Keep the index contract; non-finite marks an unusable entry.
			vertex_points.append(Vector2(INF, INF))

	var boundary_points: Array[Vector2] = []
	var edge_count: int = edges.size()
	var valid_edges: int = 0
	var invalid_edges: int = 0
	var rejected_edges: int = 0

	for raw_edge in edges:
		var pair: Array = _edge_endpoints(raw_edge)
		if pair.is_empty():
			invalid_edges += 1
			continue
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		if not _finite_vec(a) or not _finite_vec(b):
			invalid_edges += 1
			continue
		valid_edges += 1

		# Same cheap conservative reject as the rect branch: a segment whose
		# AABB is farther than r + EPS from the center cannot meet the disk.
		if not _edge_may_touch_goal(a, b, center, 0.0, 0.0, r):
			rejected_edges += 1
			continue

		_add_disk_segment_hits(boundary_points, a, b, center, r)

	var stats: Dictionary = {
		"shape": "circle",
		"vertex_count": vertices.size(),
		"invalid_vertices": invalid_vertices,
		"edge_count": edge_count,
		"valid_edges": valid_edges,
		"invalid_edges": invalid_edges,
		"bounds_rejected_edges": rejected_edges,
		"boundary_point_count": boundary_points.size(),
		"overlap_count": 0,
		"normalized_half": Vector2.ZERO,
		"normalized_range": r,
	}

	return {
		"boundary_points": boundary_points,
		"overlaps": [],
		"vertex_points": vertex_points,
		"stats": stats,
	}


## Prepared-input variant of _build_circle().  The disk goal is the hot branch of
## this scheme: it walks the cached endpoints/AABB/delta/length and never builds
## a per-edge endpoint pair or a temporary roots Array.  Candidate order and the
## statistics dictionary are identical to _build_circle().
static func _build_circle_prepared(
	vertices: Array, edge_data: Dictionary, center: Vector2, r: float
) -> Dictionary:
	var vertex_points: Array[Vector2] = []
	var invalid_vertices: int = 0
	for raw_vertex in vertices:
		if typeof(raw_vertex) == TYPE_VECTOR2:
			var vertex: Vector2 = raw_vertex
			vertex_points.append(_nearest_on_disk(vertex, center, r))
		else:
			invalid_vertices += 1
			# Keep the index contract; non-finite marks an unusable entry.
			vertex_points.append(Vector2(INF, INF))

	var edge_a: PackedVector2Array = edge_data["a"]
	var edge_lo: PackedVector2Array = edge_data["lo"]
	var edge_hi: PackedVector2Array = edge_data["hi"]
	var edge_delta: PackedVector2Array = edge_data["delta"]
	var edge_length_sq: PackedFloat64Array = edge_data["length_sq"]
	var edge_length: PackedFloat64Array = edge_data["length"]
	var edge_tol_t: PackedFloat64Array = edge_data["tol_t"]
	var boundary_points: Array[Vector2] = []
	var rejected_edges: int = 0

	for index in range(edge_a.size()):
		var a: Vector2 = edge_a[index]
		var lo: Vector2 = edge_lo[index]
		var hi: Vector2 = edge_hi[index]
		# Same cheap conservative reject as the rect branch: a segment whose
		# AABB is farther than r + EPS from the center cannot meet the disk.
		if not _edge_bounds_may_touch(lo, hi, center, 0.0, 0.0, r):
			rejected_edges += 1
			continue
		var delta: Vector2 = edge_delta[index]
		var length_sq: float = edge_length_sq[index]
		var length: float = edge_length[index]
		var tol_t: float = edge_tol_t[index]
		_add_disk_segment_hits_cached(
			boundary_points, a, center, r, delta, length_sq, length, tol_t
		)

	var stats: Dictionary = {
		"shape": "circle",
		"vertex_count": vertices.size(),
		"invalid_vertices": invalid_vertices,
		"edge_count": int(edge_data["edge_count"]),
		"valid_edges": int(edge_data["valid_edges"]),
		"invalid_edges": int(edge_data["invalid_edges"]),
		"bounds_rejected_edges": rejected_edges,
		"boundary_point_count": boundary_points.size(),
		"overlap_count": 0,
		"normalized_half": Vector2.ZERO,
		"normalized_range": r,
	}

	return {
		"boundary_points": boundary_points,
		"overlaps": [],
		"vertex_points": vertex_points,
		"stats": stats,
	}


# ---------------------------------------------------------------------------
# Build helpers
# ---------------------------------------------------------------------------

static func _nonneg(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return maxf(value, 0.0)


static func _finite_vec(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


## Exact Euclidean projection of `anchor` onto the closed disk.  Points inside
## (or within EPS of the boundary) stay put.
static func _nearest_on_disk(anchor: Vector2, center: Vector2, radius: float) -> Vector2:
	if not _finite_vec(anchor) or not _finite_vec(center):
		return anchor
	var delta: Vector2 = anchor - center
	var distance: float = delta.length()
	if distance <= radius + EPS:
		return anchor
	return center + delta * (radius / distance)


static func _edge_endpoints(raw: Variant) -> Array:
	if typeof(raw) != TYPE_ARRAY:
		return []
	var pair: Array = raw
	if pair.size() < 2:
		return []
	if typeof(pair[0]) != TYPE_VECTOR2 or typeof(pair[1]) != TYPE_VECTOR2:
		return []
	return [pair[0], pair[1]]


static func _edge_may_touch_goal(
	a: Vector2,
	b: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> bool:
	var lo: Vector2 = Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var hi: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	return _edge_bounds_may_touch(lo, hi, center, hx, hy, r)


## AABB form of the conservative reject above; edge preparation caches lo/hi so
## the prepared build evaluates exactly these expressions on exactly these
## values, without rebuilding the bounds per goal state.
static func _edge_bounds_may_touch(
	lo: Vector2,
	hi: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> bool:
	var dx: float = maxf(maxf(lo.x - (center.x + hx), (center.x - hx) - hi.x), 0.0)
	var dy: float = maxf(maxf(lo.y - (center.y + hy), (center.y - hy) - hi.y), 0.0)
	var limit: float = r + EPS
	return dx * dx + dy * dy <= limit * limit


## True circle/segment intersection: at most two boundary points of the disk.
## Uses the closest-approach parameter instead of the raw quadratic
## discriminant, which suffers catastrophic cancellation for a far origin and a
## small radius.  Tangency inside the EPS tolerance counts as a hit, mirroring
## geometry.gd's arc primitive.
static func _add_disk_segment_hits(
	out: Array[Vector2], a: Vector2, b: Vector2, center: Vector2, radius: float
) -> void:
	var delta: Vector2 = b - a
	var length_sq: float = delta.length_squared()
	if length_sq <= EPS * EPS:
		if absf(a.distance_to(center) - radius) <= EPS:
			_push_unique(out, a)
		return
	var length: float = sqrt(length_sq)
	var tol_t: float = EPS / maxf(length, EPS)
	_add_disk_segment_hits_cached(out, a, center, radius, delta, length_sq, length, tol_t)


## Shared disk/segment intersection core.  The eager path derives delta, length
## and the parameter tolerance here; the prepared path hands them over from
## prepare_edges().  Same expressions, same two-root order (minus then plus),
## same tolerance test: no per-edge temporary root list either way.
static func _add_disk_segment_hits_cached(
	out: Array[Vector2],
	a: Vector2,
	center: Vector2,
	radius: float,
	delta: Vector2,
	length_sq: float,
	length: float,
	tol_t: float
) -> void:
	if length_sq <= EPS * EPS:
		# ZERO-length edge: the legacy point-on-the-circle test.
		if absf(a.distance_to(center) - radius) <= EPS:
			_push_unique(out, a)
		return
	var rel: Vector2 = center - a
	var t_closest: float = rel.dot(delta) / length_sq
	var closest: Vector2 = a + delta * t_closest
	var closest_sq: float = closest.distance_squared_to(center)
	var outer: float = radius + EPS
	if closest_sq > outer * outer:
		return
	var inner: float = maxf(radius - EPS, 0.0)
	if closest_sq >= inner * inner:
		# Tangent, or within numerical tolerance of it: one contact point.
		_push_disk_hit(out, a, delta, t_closest, tol_t)
		return
	var offset: float = sqrt(maxf(radius * radius - closest_sq, 0.0)) / length
	_push_disk_hit(out, a, delta, t_closest - offset, tol_t)
	_push_disk_hit(out, a, delta, t_closest + offset, tol_t)


static func _push_disk_hit(
	out: Array[Vector2], a: Vector2, delta: Vector2, t: float, tol_t: float
) -> void:
	if t < -tol_t or t > 1.0 + tol_t:
		return
	_push_unique(out, a + delta * clampf(t, 0.0, 1.0))


## Record finite overlaps between a contour edge and the four straight goal
## sides.  A side overlap is a 1D set of equally valid last-contact points, so
## the caller must consider the projection of each anchor onto the segment,
## not only its two endpoints.
static func _collect_side_overlaps(
	overlaps: Array,
	a: Vector2,
	b: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	_collect_side_overlaps_bounds(
		overlaps, a, b, minf(a.x, b.x), maxf(a.x, b.x), minf(a.y, b.y), maxf(a.y, b.y),
		center, hx, hy, r
	)


## AABB form of the side-overlap scan; edge preparation caches the four bounds.
static func _collect_side_overlaps_bounds(
	overlaps: Array,
	a: Vector2,
	b: Vector2,
	x_lo: float,
	x_hi: float,
	y_lo: float,
	y_hi: float,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	for sx_value in [-1, 1]:
		var sx: float = float(sx_value)
		var x: float = center.x + sx * (hx + r)
		if absf(a.x - x) <= EPS and absf(b.x - x) <= EPS:
			var lo: float = maxf(y_lo, center.y - hy)
			var hi: float = minf(y_hi, center.y + hy)
			if hi - lo > EPS:
				_push_overlap(overlaps, Vector2(x, lo), Vector2(x, hi))

	for sy_value in [-1, 1]:
		var sy: float = float(sy_value)
		var y: float = center.y + sy * (hy + r)
		if absf(a.y - y) <= EPS and absf(b.y - y) <= EPS:
			var lo: float = maxf(x_lo, center.x - hx)
			var hi: float = minf(x_hi, center.x + hx)
			if hi - lo > EPS:
				_push_overlap(overlaps, Vector2(lo, y), Vector2(hi, y))


static func _push_unique(points: Array[Vector2], p: Vector2) -> void:
	if not _finite_vec(p):
		return
	for existing in points:
		if existing.distance_squared_to(p) <= EPS * EPS:
			return
	points.append(p)


static func _push_overlap(overlaps: Array, a: Vector2, b: Vector2) -> void:
	if a.distance_squared_to(b) <= EPS * EPS:
		return
	for raw_overlap in overlaps:
		var other: Array = raw_overlap
		var c: Vector2 = other[0]
		var d: Vector2 = other[1]
		var same: bool = (
			a.distance_squared_to(c) <= EPS * EPS
			and b.distance_squared_to(d) <= EPS * EPS
		)
		var reversed: bool = (
			a.distance_squared_to(d) <= EPS * EPS
			and b.distance_squared_to(c) <= EPS * EPS
		)
		if same or reversed:
			return
	overlaps.append([a, b])
