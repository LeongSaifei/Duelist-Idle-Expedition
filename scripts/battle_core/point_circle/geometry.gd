extends RefCounted
## Square battle v1 static geometry.
##
## The attack goal is the target AABB expanded by a disk of radius `range`
## (a rounded rectangle).  Nothing here knows about maps, units, or paths;
## callers pass the obstacle union contour as `vertices`/`edges`.

const EPS: float = 1.0e-5


## Squared Euclidean distance from a point to an axis-aligned box.
static func point_box_distance_sq(point: Vector2, center: Vector2, half: Vector2) -> float:
	var dx: float = maxf(absf(point.x - center.x) - half.x, 0.0)
	var dy: float = maxf(absf(point.y - center.y) - half.y, 0.0)
	return dx * dx + dy * dy


## AABB for a center and half extents.  `body_size` in the contract is the
## full size, so callers normally pass body_size * 0.5 as `half`.
static func box_for(center: Vector2, half: Vector2) -> Rect2:
	return Rect2(center - half, half * 2.0)


## True only when the closed segment enters the strict interior of `rect`.
## Touching an edge or a corner is legal and therefore returns false.
static func segment_hits_open_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var r: Rect2 = rect.abs()
	var lo: Vector2 = r.position
	var hi: Vector2 = r.end
	var delta: Vector2 = b - a
	var t_enter: float = 0.0
	var t_exit: float = 1.0

	if absf(delta.x) <= EPS:
		# A segment on (or outside) the boundary never enters the interior.
		if a.x <= lo.x + EPS or a.x >= hi.x - EPS:
			return false
	else:
		var tx0: float = (lo.x - a.x) / delta.x
		var tx1: float = (hi.x - a.x) / delta.x
		if tx0 > tx1:
			var swap_x: float = tx0
			tx0 = tx1
			tx1 = swap_x
		t_enter = maxf(t_enter, tx0)
		t_exit = minf(t_exit, tx1)
		if t_enter >= t_exit:
			return false

	if absf(delta.y) <= EPS:
		if a.y <= lo.y + EPS or a.y >= hi.y - EPS:
			return false
	else:
		var ty0: float = (lo.y - a.y) / delta.y
		var ty1: float = (hi.y - a.y) / delta.y
		if ty0 > ty1:
			var swap_y: float = ty0
			ty0 = ty1
			ty1 = swap_y
		t_enter = maxf(t_enter, ty0)
		t_exit = minf(t_exit, ty1)
		if t_enter >= t_exit:
			return false

	return t_enter < t_exit


## Finite analytic terminal candidates.  Every returned point is a possible
## attack position; S2 still has to test clearance and the exact predicate.
static func attack_candidates(
	anchor: Vector2,
	center: Vector2,
	half: Vector2,
	attack_range: float,
	vertices: Array,
	edges: Array
) -> Array:
	var out: Array = []
	if not is_finite(anchor.x) or not is_finite(anchor.y):
		return out
	if not is_finite(attack_range) or attack_range < 0.0:
		return out

	var hx: float = maxf(half.x, 0.0)
	var hy: float = maxf(half.y, 0.0)
	var r: float = attack_range

	# If the anchor already satisfies the goal, no boundary detour beats it.
	if _goal_contains(anchor, center, hx, hy, r):
		_push_candidate(out, anchor)

	_add_goal_line_candidates(out, anchor, center, hx, hy, r)
	_add_goal_arc_candidates(out, anchor, center, hx, hy, r)

	for raw_edge in edges:
		var pair: Array = _edge_endpoints(raw_edge)
		if pair.is_empty():
			continue
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		if a.distance_squared_to(b) <= EPS * EPS:
			continue

		_add_goal_edge_intersections(out, a, b, center, hx, hy, r)
		_add_anchor_edge_projection(out, anchor, a, b, center, hx, hy, r)

	for raw_vertex in vertices:
		if typeof(raw_vertex) != TYPE_VECTOR2:
			continue
		var p: Vector2 = raw_vertex
		if _goal_contains(p, center, hx, hy, r):
			_push_candidate(out, p)

		# A ray from the anchor through a contour vertex marks a visibility
		# shadow boundary.  Skip a zero-length ray; there is no direction.
		var direction: Vector2 = p - anchor
		if direction.length_squared() <= EPS * EPS:
			continue
		_add_ray_goal_intersections(out, anchor, direction, center, hx, hy, r)

	return out


# ---------------------------------------------------------------------------
# Candidate collection helpers
# ---------------------------------------------------------------------------

static func _push_candidate(out: Array, p: Vector2) -> void:
	if not is_finite(p.x) or not is_finite(p.y):
		return
	for existing in out:
		var q: Vector2 = existing
		if q.distance_squared_to(p) <= EPS * EPS:
			return
	out.append(p)


static func _edge_endpoints(raw: Variant) -> Array:
	if typeof(raw) != TYPE_ARRAY:
		return []
	var pair: Array = raw
	if pair.size() < 2:
		return []
	if typeof(pair[0]) != TYPE_VECTOR2 or typeof(pair[1]) != TYPE_VECTOR2:
		return []
	return [pair[0], pair[1]]


static func _goal_contains(p: Vector2, center: Vector2, hx: float, hy: float, r: float) -> bool:
	var dx: float = maxf(absf(p.x - center.x) - hx, 0.0)
	var dy: float = maxf(absf(p.y - center.y) - hy, 0.0)
	var limit: float = r + EPS
	return dx * dx + dy * dy <= limit * limit


static func _corner_center(center: Vector2, hx: float, hy: float, sx: int, sy: int) -> Vector2:
	return center + Vector2(float(sx) * hx, float(sy) * hy)


# ---------------------------------------------------------------------------
# Goal boundary: four line components and four quarter-circle components
# ---------------------------------------------------------------------------

static func _add_goal_line_candidates(
	out: Array,
	anchor: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	for sx_value in [-1, 1]:
		var sx: int = int(sx_value)
		var x: float = center.x + float(sx) * (hx + r)
		var y0: float = center.y - hy
		var y1: float = center.y + hy
		_push_candidate(out, Vector2(x, clampf(anchor.y, y0, y1)))
		_push_candidate(out, Vector2(x, y0))
		_push_candidate(out, Vector2(x, y1))

	for sy_value in [-1, 1]:
		var sy: int = int(sy_value)
		var y: float = center.y + float(sy) * (hy + r)
		var x0: float = center.x - hx
		var x1: float = center.x + hx
		_push_candidate(out, Vector2(clampf(anchor.x, x0, x1), y))
		_push_candidate(out, Vector2(x0, y))
		_push_candidate(out, Vector2(x1, y))


static func _add_goal_arc_candidates(
	out: Array,
	anchor: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	if r <= 0.0:
		return
	for sx_value in [-1, 1]:
		var sx: int = int(sx_value)
		for sy_value in [-1, 1]:
			var sy: int = int(sy_value)
			var cc: Vector2 = _corner_center(center, hx, hy, sx, sy)
			var v: Vector2 = anchor - cc
			var v_len: float = v.length()
			if v_len <= EPS:
				# Degenerate direction: all arc points are equally near.
				var diagonal: Vector2 = Vector2(float(sx), float(sy)) * (r / sqrt(2.0))
				_push_candidate(out, cc + diagonal)
				continue
			if float(sx) * v.x < -EPS or float(sy) * v.y < -EPS:
				# Projection lies outside this quarter circle; its endpoints
				# were already supplied by the line components.
				continue
			var p: Vector2 = cc + (v / v_len) * r
			if float(sx) * (p.x - cc.x) < -EPS or float(sy) * (p.y - cc.y) < -EPS:
				continue
			_push_candidate(out, p)


# ---------------------------------------------------------------------------
# Goal boundary intersections
# ---------------------------------------------------------------------------

static func _add_goal_edge_intersections(
	out: Array,
	a: Vector2,
	b: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	for sx_value in [-1, 1]:
		var sx: int = int(sx_value)
		var x: float = center.x + float(sx) * (hx + r)
		_add_segment_segment_hits(out, a, b, Vector2(x, center.y - hy), Vector2(x, center.y + hy))

	for sy_value in [-1, 1]:
		var sy: int = int(sy_value)
		var y: float = center.y + float(sy) * (hy + r)
		_add_segment_segment_hits(out, a, b, Vector2(center.x - hx, y), Vector2(center.x + hx, y))

	if r <= 0.0:
		return
	for sx_value in [-1, 1]:
		var sx: int = int(sx_value)
		for sy_value in [-1, 1]:
			var sy: int = int(sy_value)
			var cc: Vector2 = _corner_center(center, hx, hy, sx, sy)
			_add_line_arc_hits(out, a, b - a, 1.0, cc, sx, sy, r)


static func _add_ray_goal_intersections(
	out: Array,
	anchor: Vector2,
	direction: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	for sx_value in [-1, 1]:
		var sx: int = int(sx_value)
		var x: float = center.x + float(sx) * (hx + r)
		_add_ray_segment_hits(out, anchor, direction, Vector2(x, center.y - hy), Vector2(x, center.y + hy))

	for sy_value in [-1, 1]:
		var sy: int = int(sy_value)
		var y: float = center.y + float(sy) * (hy + r)
		_add_ray_segment_hits(out, anchor, direction, Vector2(center.x - hx, y), Vector2(center.x + hx, y))

	if r <= 0.0:
		return
	for sx_value in [-1, 1]:
		var sx: int = int(sx_value)
		for sy_value in [-1, 1]:
			var sy: int = int(sy_value)
			var cc: Vector2 = _corner_center(center, hx, hy, sx, sy)
			_add_line_arc_hits(out, anchor, direction, INF, cc, sx, sy, r)


# ---------------------------------------------------------------------------
# Primitive intersections
# ---------------------------------------------------------------------------

static func _cross(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x


static func _add_segment_segment_hits(out: Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	var ab: Vector2 = b - a
	var cd: Vector2 = d - c
	var ab_len: float = ab.length()
	var cd_len: float = cd.length()

	if ab_len <= EPS:
		if _point_on_segment(a, c, d):
			_push_candidate(out, a)
		return
	if cd_len <= EPS:
		if _point_on_segment(c, a, b):
			_push_candidate(out, c)
		return

	var denom: float = _cross(ab, cd)
	if absf(denom) <= EPS * maxf(1.0, ab_len * cd_len):
		# Parallel.  If collinear, the finite overlap endpoints are candidates.
		if absf(_cross(ab, c - a)) <= EPS * maxf(ab_len, EPS):
			for p in [a, b]:
				if _point_on_segment(p, c, d):
					_push_candidate(out, p)
			for p in [c, d]:
				if _point_on_segment(p, a, b):
					_push_candidate(out, p)
		return

	var ca: Vector2 = c - a
	var t: float = _cross(ca, cd) / denom
	var u: float = _cross(ca, ab) / denom
	var tol_t: float = EPS / maxf(ab_len, EPS)
	var tol_u: float = EPS / maxf(cd_len, EPS)
	if t < -tol_t or t > 1.0 + tol_t or u < -tol_u or u > 1.0 + tol_u:
		return
	_push_candidate(out, a + ab * clampf(t, 0.0, 1.0))


static func _add_ray_segment_hits(
	out: Array,
	origin: Vector2,
	direction: Vector2,
	c: Vector2,
	d: Vector2
) -> void:
	var dir_len: float = direction.length()
	if dir_len <= EPS:
		return
	var cd: Vector2 = d - c
	var cd_len: float = cd.length()
	if cd_len <= EPS:
		if _point_on_ray(c, origin, direction):
			_push_candidate(out, c)
		return

	var denom: float = _cross(direction, cd)
	if absf(denom) <= EPS * maxf(1.0, dir_len * cd_len):
		# Collinear or parallel.  For a collinear overlap the segment endpoints
		# that lie ahead of the anchor are the only finite choices.
		if absf(_cross(direction, c - origin)) <= EPS * maxf(dir_len, EPS):
			if _point_on_ray(c, origin, direction):
				_push_candidate(out, c)
			if _point_on_ray(d, origin, direction):
				_push_candidate(out, d)
		return

	var ca: Vector2 = c - origin
	var t: float = _cross(ca, cd) / denom
	var u: float = _cross(ca, direction) / denom
	var tol_t: float = EPS / maxf(dir_len, EPS)
	var tol_u: float = EPS / maxf(cd_len, EPS)
	if t < -tol_t or u < -tol_u or u > 1.0 + tol_u:
		return
	_push_candidate(out, origin + direction * maxf(t, 0.0))


static func _add_line_arc_hits(
	out: Array,
	origin: Vector2,
	direction: Vector2,
	max_t: float,
	cc: Vector2,
	sx: int,
	sy: int,
	r: float
) -> void:
	if r <= 0.0:
		return

	var dir_len_sq: float = direction.length_squared()
	var dir_len: float = sqrt(dir_len_sq)
	var tol_t: float = EPS / maxf(dir_len, EPS)
	if dir_len_sq <= EPS * EPS:
		if absf(origin.distance_to(cc) - r) <= EPS:
			if _arc_quadrant(origin, cc, sx, sy):
				_push_candidate(out, origin)
		return

	# Use the closest-approach parameter instead of the raw quadratic
	# discriminant: the latter suffers catastrophic cancellation for a large
	# origin and a small radius, which can invent a tangent that does not exist.
	var rel: Vector2 = cc - origin
	var t_closest: float = rel.dot(direction) / dir_len_sq
	var closest: Vector2 = origin + direction * t_closest
	var closest_sq: float = closest.distance_squared_to(cc)
	var outer: float = r + EPS
	if closest_sq > outer * outer:
		return
	var inner: float = maxf(r - EPS, 0.0)

	var roots: Array = []
	if closest_sq >= inner * inner:
		# Tangent, or within numerical tolerance of it.
		roots.append(t_closest)
	else:
		var offset: float = sqrt(maxf(r * r - closest_sq, 0.0)) / dir_len
		roots.append(t_closest - offset)
		roots.append(t_closest + offset)

	for raw_t in roots:
		var t: float = float(raw_t)
		if t < -tol_t or t > max_t + tol_t:
			continue
		t = clampf(t, 0.0, max_t)
		var p: Vector2 = origin + direction * t
		if not _arc_quadrant(p, cc, sx, sy):
			continue
		_push_candidate(out, p)


static func _arc_quadrant(p: Vector2, cc: Vector2, sx: int, sy: int) -> bool:
	return float(sx) * (p.x - cc.x) >= -EPS and float(sy) * (p.y - cc.y) >= -EPS


static func _point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> bool:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= EPS * EPS:
		return p.distance_squared_to(a) <= EPS * EPS
	var len: float = sqrt(len_sq)
	var tol: float = EPS / maxf(len, EPS)
	var t: float = (p - a).dot(ab) / len_sq
	if t < -tol or t > 1.0 + tol:
		return false
	var q: Vector2 = a + ab * clampf(t, 0.0, 1.0)
	return q.distance_squared_to(p) <= EPS * EPS


static func _point_on_ray(p: Vector2, origin: Vector2, direction: Vector2) -> bool:
	var dir_len_sq: float = direction.length_squared()
	if dir_len_sq <= EPS * EPS:
		return p.distance_squared_to(origin) <= EPS * EPS
	var dir_len: float = sqrt(dir_len_sq)
	var tol: float = EPS / maxf(dir_len, EPS)
	var t: float = (p - origin).dot(direction) / dir_len_sq
	if t < -tol:
		return false
	var q: Vector2 = origin + direction * maxf(t, 0.0)
	return q.distance_squared_to(p) <= EPS * EPS


# ---------------------------------------------------------------------------
# Anchor -> contour projection
# ---------------------------------------------------------------------------

static func _add_anchor_edge_projection(
	out: Array,
	anchor: Vector2,
	a: Vector2,
	b: Vector2,
	center: Vector2,
	hx: float,
	hy: float,
	r: float
) -> void:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= EPS * EPS:
		return
	var len: float = sqrt(len_sq)
	var tol: float = EPS / maxf(len, EPS)
	var t: float = (anchor - a).dot(ab) / len_sq
	if t < -tol or t > 1.0 + tol:
		return
	var p: Vector2 = a + ab * clampf(t, 0.0, 1.0)
	if _goal_contains(p, center, hx, hy, r):
		_push_candidate(out, p)
