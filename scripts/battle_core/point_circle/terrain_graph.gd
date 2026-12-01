extends RefCounted
## Static visibility-graph construction, APSP, and low-level segment/rect/unit geometry helpers for Terrain.

const GlobalCandidates := preload("res://scripts/battle_core/point_circle/global_v3/global_candidates.gd")
const Geometry := preload("res://scripts/battle_core/point_circle/geometry.gd")
const HurtGeometry := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const VisibilityRegion := preload("res://scripts/battle_core/point_circle/precompute_v2/visibility_region.gd")

const EPS := 1e-5
const COORD_EPS := 1e-6
const INF_FLOAT := 1e300
const FLOYD_VERTEX_LIMIT := 240



static func _build_graph(t: RefCounted, body_size: Vector2) -> Dictionary:
	var started := Time.get_ticks_usec()
	t._query_stats["point_graph_builds"] = int(t._query_stats.get("point_graph_builds", 0)) + 1
	var half := Vector2(maxf(body_size.x, 0.0) * 0.5, maxf(body_size.y, 0.0) * 0.5)
	var graph: Dictionary = {
		"body_size": body_size,
		"half": half,
		"bounds": Rect2(),
		"inflated_rects": [],
		"clear_rects": [],
		"vertices": _typed_path([]),
		"edges": [],
		# W1 scheme1: prepared static contour-edge data (see global_candidates
		# prepare_edges).  Empty until the real segments are final below; every
		# early-return branch keeps it consistent with an empty edge list.
		"edge_data": GlobalCandidates.prepare_edges([]),
		"adjacency": [],
		"apsp_dist": [],
		"apsp_next": [],
		"components": PackedInt32Array(),
		"visibility_edges": 0,
		"contour_edges": 0,
		"component_count": 0,
		"components_skipped": 0,
		"segment_tests": 0,
		"method": "none",
		"density": 0.0,
		"prep_ms": 0.0,
		"lazy": false,
		"profile_id": t._new_profile_id(),
		"last_source_key": Vector2.ZERO,
		"last_attach": {}
	}
	if t._width <= 0 or t._height <= 0:
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph

	var bounds_width: float = float(t._width) - 2.0 * half.x
	var bounds_height: float = float(t._height) - 2.0 * half.y
	if bounds_width < -EPS or bounds_height < -EPS:
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph
	var bounds := Rect2(half.x, half.y, maxf(bounds_width, 0.0), maxf(bounds_height, 0.0))
	graph["bounds"] = bounds

	# Wall cells grown by the profile half extents (ZERO for the point profile,
	# so these are the raw wall rectangles).  `inflated_rects` keeps the
	# ORIGINAL unclipped rectangles: clipping to the map inset would turn their
	# outside part into a false legal boundary (a corridor across a wall that
	# touches the map edge).  `contour_rects` are the clipped copies used only
	# for the compressed union arrangement; `clear_rects` are the original
	# rectangles shrunk by EPS for exact swept-point tests.
	var inflated: Array[Rect2] = []
	var contour_rects: Array[Rect2] = []
	var clear_rects: Array[Rect2] = []
	for wall in t._wall_rects:
		var rect := Rect2(wall.position - half, wall.size + half * 2.0)
		var clipped: Rect2 = rect.intersection(bounds)
		if clipped.size.x <= COORD_EPS or clipped.size.y <= COORD_EPS:
			continue
		inflated.append(rect)
		contour_rects.append(clipped)
		var shrunk: Rect2 = rect.grow(-EPS)
		if shrunk.size.x > 0.0 and shrunk.size.y > 0.0:
			clear_rects.append(shrunk)
	graph["inflated_rects"] = inflated
	graph["contour_rects"] = contour_rects
	graph["clear_rects"] = clear_rects

	if bounds.size.x <= COORD_EPS or bounds.size.y <= COORD_EPS:
		# Degenerate free space (body exactly fills one dimension).  Direct
		# segment queries still work; there is no 2D visibility graph.
		t._prepare_point_index(graph)
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph

	var xs := _collect_axis(bounds.position.x, bounds.end.x, contour_rects, true)
	var ys := _collect_axis(bounds.position.y, bounds.end.y, contour_rects, false)
	var nx := xs.size() - 1
	var ny := ys.size() - 1
	if nx <= 0 or ny <= 0:
		t._prepare_point_index(graph)
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph

	# Compressed rectangle index ranges.
	var rect_cells: Array[Vector4i] = []
	var row_rects: Array = []
	row_rects.resize(ny)
	for row_index in range(ny):
		row_rects[row_index] = []
	for rect in contour_rects:
		var ix0: int = _axis_index(xs, rect.position.x)
		var ix1: int = _axis_index(xs, rect.end.x)
		var iy0: int = _axis_index(ys, rect.position.y)
		var iy1: int = _axis_index(ys, rect.end.y)
		if ix0 < 0 or ix1 < 0 or iy0 < 0 or iy1 < 0:
			continue
		if ix1 <= ix0 or iy1 <= iy0:
			continue
		var cell_index := rect_cells.size()
		rect_cells.append(Vector4i(ix0, iy0, ix1, iy1))
		for row_index in range(iy0, iy1):
			row_rects[row_index].append(cell_index)

	var blocked := PackedByteArray()
	blocked.resize(nx * ny)
	blocked.fill(0)
	for row_index in range(ny):
		var diff := PackedInt32Array()
		diff.resize(nx + 1)
		diff.fill(0)
		var entries: Array = row_rects[row_index]
		for entry in entries:
			var rect_cell: Vector4i = rect_cells[int(entry)]
			diff[rect_cell.x] += 1
			diff[rect_cell.z] -= 1
		var active := 0
		var base := row_index * nx
		for column in range(nx):
			active += diff[column]
			if active > 0:
				blocked[base + column] = 1

	# 8-connected free cells: touching at a point is legal under the contract.
	var components := PackedInt32Array()
	components.resize(nx * ny)
	components.fill(-1)
	var component_count := 0
	var queue := PackedInt32Array()
	for index in range(nx * ny):
		if blocked[index] != 0 or components[index] >= 0:
			continue
		components[index] = component_count
		queue.clear()
		queue.append(index)
		var head := 0
		while head < queue.size():
			var current_index := queue[head]
			head += 1
			var cx := current_index % nx
			var cy := int(current_index / nx)
			for dy in [-1, 0, 1]:
				var neighbor_y := cy + int(dy)
				if neighbor_y < 0 or neighbor_y >= ny:
					continue
				for dx in [-1, 0, 1]:
					if int(dx) == 0 and int(dy) == 0:
						continue
					var neighbor_x := cx + int(dx)
					if neighbor_x < 0 or neighbor_x >= nx:
						continue
					var neighbor_index := neighbor_y * nx + neighbor_x
					if blocked[neighbor_index] == 0 and components[neighbor_index] < 0:
						components[neighbor_index] = component_count
						queue.append(neighbor_index)
		component_count += 1

	# Union boundary: maximal free/blocked interface runs.  Endpoints are the
	# exact contour vertices (including exposed overlaps and T-junctions).
	var segments: Array = []
	var vertices: Array = []
	var vertex_index: Dictionary = {}
	# Vertical boundary runs (x = xs[i], free side left/right fixed per run).
	for i in range(nx + 1):
		var run_start := -1
		var run_orientation := 0
		for j in range(ny):
			var left_free := _cell_free(blocked, nx, ny, i - 1, j)
			var right_free := _cell_free(blocked, nx, ny, i, j)
			var orientation := 0
			if left_free != right_free:
				orientation = 1 if left_free else -1
			if orientation != run_orientation:
				if run_start >= 0:
					_add_boundary_segment(
						segments, vertices, vertex_index,
						Vector2(xs[i], ys[run_start]), Vector2(xs[i], ys[j])
					)
				run_start = j if orientation != 0 else -1
				run_orientation = orientation
		if run_start >= 0:
			_add_boundary_segment(
				segments, vertices, vertex_index,
				Vector2(xs[i], ys[run_start]), Vector2(xs[i], ys[ny])
			)

	# Horizontal boundary runs (y = ys[j], free side above/below fixed).
	for j in range(ny + 1):
		var run_start := -1
		var run_orientation := 0
		for i in range(nx):
			var above_free := _cell_free(blocked, nx, ny, i, j - 1)
			var below_free := _cell_free(blocked, nx, ny, i, j)
			var orientation := 0
			if above_free != below_free:
				orientation = 1 if above_free else -1
			if orientation != run_orientation:
				if run_start >= 0:
					_add_boundary_segment(
						segments, vertices, vertex_index,
						Vector2(xs[run_start], ys[j]), Vector2(xs[i], ys[j])
					)
				run_start = i if orientation != 0 else -1
				run_orientation = orientation
		if run_start >= 0:
			_add_boundary_segment(
				segments, vertices, vertex_index,
				Vector2(xs[run_start], ys[j]), Vector2(xs[nx], ys[j])
			)

	# Drop contour pieces that exist only because of map-edge clipping.  A wall
	# rectangle that crosses the inset boundary is clipped for the arrangement,
	# but its original part outside the map still blocks movement; vertices or
	# edges on the artificial clip line must not become corridors.  Both
	# endpoints and the whole segment are validated against the ORIGINAL
	# rectangles (touching their boundary stays legal).
	var filtered_segments: Array = []
	var filtered_vertices: Array = []
	var filtered_index: Dictionary = {}
	for raw in segments:
		var pair: Array = raw
		var first_point: Vector2 = pair[0]
		var second_point: Vector2 = pair[1]
		if not _point_clear_inflated(first_point, inflated):
			continue
		if not _point_clear_inflated(second_point, inflated):
			continue
		if not _segment_clear_rects(first_point, second_point, clear_rects):
			continue
		_add_boundary_segment(
			filtered_segments, filtered_vertices, filtered_index, first_point, second_point
		)
	segments = filtered_segments
	vertices = filtered_vertices
	vertex_index = filtered_index

	var vertex_count := vertices.size()
	var vertex_components := PackedInt32Array()
	vertex_components.resize(vertex_count)
	vertex_components.fill(-1)
	for index in range(vertex_count):
		var point: Vector2 = vertices[index]
		var cell_x: int = _axis_index(xs, point.x)
		var cell_y: int = _axis_index(ys, point.y)
		vertex_components[index] = _component_near(components, blocked, nx, ny, cell_x, cell_y)

	# Exact visibility edges between contour vertices.
	var adjacency: Array = []
	for index in range(vertex_count):
		adjacency.append([])
	var visibility_edges := 0
	var components_skipped := 0
	var segment_tests := 0
	for first in range(vertex_count):
		var point_a: Vector2 = vertices[first]
		for second in range(first + 1, vertex_count):
			if vertex_components[first] >= 0 and vertex_components[second] >= 0:
				if vertex_components[first] != vertex_components[second]:
					components_skipped += 1
					continue
			var point_b: Vector2 = vertices[second]
			segment_tests += 1
			if _segment_clear_rects(point_a, point_b, clear_rects):
				adjacency[first].append(second)
				adjacency[second].append(first)
				visibility_edges += 1

	var apsp := _build_apsp(adjacency, vertices, visibility_edges)
	# Scheme3: pack each APSP distance row exactly once, here at load, after the
	# unchanged Floyd/Dijkstra construction.  The outer Array and apsp_next stay
	# as before; PackedFloat64Array keeps the same 64-bit doubles (no float32).
	var raw_apsp_dist: Array = apsp["dist"]
	var packed_apsp_dist: Array = []
	for raw_row in raw_apsp_dist:
		var packed_row: PackedFloat64Array = PackedFloat64Array(raw_row)
		packed_apsp_dist.append(packed_row)
	graph["vertices"] = vertices
	graph["edges"] = segments
	# W1 scheme1: the physical contour order is final here, so its static
	# endpoint/AABB/delta/length data is prepared ONCE per graph build.
	graph["edge_data"] = GlobalCandidates.prepare_edges(segments)
	graph["adjacency"] = adjacency
	graph["apsp_dist"] = packed_apsp_dist
	graph["apsp_next"] = apsp["next"]
	graph["components"] = vertex_components
	graph["visibility_edges"] = visibility_edges
	graph["contour_edges"] = segments.size()
	graph["component_count"] = component_count
	graph["components_skipped"] = components_skipped
	graph["segment_tests"] = segment_tests
	graph["method"] = String(apsp["method"])
	graph["density"] = float(apsp["density"])
	var visibility_started := Time.get_ticks_usec()
	var regions: Array = []
	var incomplete := 0
	var triangles := 0
	var spokes := 0
	for raw_vertex in vertices:
		var anchor: Vector2 = raw_vertex
		var region: Dictionary = VisibilityRegion.build(anchor, bounds, inflated, vertices)
		regions.append(region)
		incomplete += 1 if bool(region.get("incomplete", false)) else 0
		triangles += (region.get("triangles", []) as Array).size()
		spokes += (region.get("spokes", []) as Array).size()
	graph["visibility_regions"] = regions
	graph["visibility_region_stats"] = {"regions": regions.size(), "incomplete": incomplete, "triangles": triangles, "spokes": spokes, "build_us": Time.get_ticks_usec() - visibility_started}
	t._prepare_source_visibility(graph)
	t._prepare_point_index(graph)
	graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
	return graph


static func _inflated_cell_rect(cell: Vector2i, half: Vector2) -> Rect2:
	return Rect2(
		float(cell.x) - half.x,
		float(cell.y) - half.y,
		1.0 + 2.0 * half.x,
		1.0 + 2.0 * half.y
	)


static func _collect_axis(low: float, high: float, rects: Array[Rect2], horizontal: bool) -> PackedFloat64Array:
	var values: Array[float] = [low, high]
	for rect in rects:
		values.append(rect.position.x if horizontal else rect.position.y)
		values.append(rect.end.x if horizontal else rect.end.y)
	values.sort()
	var axis := PackedFloat64Array()
	for raw in values:
		var value: float = raw
		if axis.is_empty() or absf(value - axis[axis.size() - 1]) > COORD_EPS:
			axis.append(value)
	return axis


static func _axis_index(axis: PackedFloat64Array, value: float) -> int:
	if axis.is_empty():
		return -1
	var low := 0
	var high := axis.size() - 1
	while low <= high:
		var mid := int((low + high) / 2)
		var current := axis[mid]
		if absf(current - value) <= 1e-4:
			return mid
		if current < value:
			low = mid + 1
		else:
			high = mid - 1
	# The nearest entry is still authoritative after COORD_EPS merging.
	var nearest := clampi(low, 0, axis.size() - 1)
	if absf(axis[nearest] - value) <= 1e-4:
		return nearest
	if nearest > 0 and absf(axis[nearest - 1] - value) <= 1e-4:
		return nearest - 1
	return -1


static func _cell_free(blocked: PackedByteArray, nx: int, ny: int, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= nx or y >= ny:
		return false
	return blocked[y * nx + x] == 0


static func _component_near(
	components: PackedInt32Array, blocked: PackedByteArray, nx: int, ny: int, x: int, y: int
) -> int:
	if x < 0 or y < 0:
		return -1
	var best := -1
	for dy in [-1, 0]:
		for dx in [-1, 0]:
			var cx := x + int(dx)
			var cy := y + int(dy)
			if cx < 0 or cy < 0 or cx >= nx or cy >= ny:
				continue
			var index := cy * nx + cx
			if blocked[index] != 0:
				continue
			var value := components[index]
			if value < 0:
				continue
			if best < 0 or value < best:
				best = value
	return best


static func _add_boundary_segment(
	segments: Array, vertices: Array, vertex_index: Dictionary, a: Vector2, b: Vector2
) -> void:
	if a.distance_squared_to(b) <= COORD_EPS * COORD_EPS:
		return
	segments.append([a, b])
	_add_vertex(vertices, vertex_index, a)
	_add_vertex(vertices, vertex_index, b)


static func _add_vertex(vertices: Array, vertex_index: Dictionary, point: Vector2) -> void:
	var key: String = "%.6f,%.6f" % [point.x, point.y]
	if vertex_index.has(key):
		return
	vertex_index[key] = vertices.size()
	vertices.append(point)


# ---------------------------------------------------------------------------
# APSP


static func _build_apsp(adjacency: Array, vertices: Array, visibility_edges: int) -> Dictionary:
	var count := vertices.size()
	var max_edges := count * (count - 1) / 2
	var density := 0.0
	if max_edges > 0:
		density = float(visibility_edges) / float(max_edges)
	if count <= 0:
		return {"dist": [], "next": [], "method": "none", "density": 0.0}
	if count <= FLOYD_VERTEX_LIMIT:
		var floyd := _apsp_floyd(adjacency, vertices)
		floyd["density"] = density
		return floyd
	var dijkstra := _apsp_dijkstra(adjacency, vertices)
	dijkstra["density"] = density
	return dijkstra


static func _apsp_floyd(adjacency: Array, vertices: Array) -> Dictionary:
	var count := vertices.size()
	var dist: Array = []
	var next: Array = []
	for index in range(count):
		var row: Array = []
		row.resize(count)
		row.fill(INF)
		var next_row: Array = []
		next_row.resize(count)
		next_row.fill(-1)
		row[index] = 0.0
		next_row[index] = index
		dist.append(row)
		next.append(next_row)
	for source in range(count):
		var source_point: Vector2 = vertices[source]
		for neighbor in adjacency[source]:
			var target := int(neighbor)
			var target_point: Vector2 = vertices[target]
			var weight: float = source_point.distance_to(target_point)
			if weight < float(dist[source][target]):
				dist[source][target] = weight
				next[source][target] = target
	for middle in range(count):
		var dist_middle: Array = dist[middle]
		var _next_middle: Array = next[middle]
		for source in range(count):
			var via_middle := float(dist[source][middle])
			if via_middle >= INF * 0.5:
				continue
			var first_hop := int(next[source][middle])
			if first_hop < 0:
				continue
			var dist_source: Array = dist[source]
			var next_source: Array = next[source]
			for target in range(count):
				var alternative := via_middle + float(dist_middle[target])
				if alternative < float(dist_source[target]) - 1e-12:
					dist_source[target] = alternative
					next_source[target] = first_hop
	return {"dist": dist, "next": next, "method": "floyd"}


static func _apsp_dijkstra(adjacency: Array, vertices: Array) -> Dictionary:
	var count := vertices.size()
	var dist: Array = []
	var next: Array = []
	for source in range(count):
		var source_dist: Array = []
		source_dist.resize(count)
		source_dist.fill(INF)
		var previous: Array = []
		previous.resize(count)
		previous.fill(-1)
		var used := PackedByteArray()
		used.resize(count)
		used.fill(0)
		var order: Array[int] = []
		source_dist[source] = 0.0
		for _step in range(count):
			var current := -1
			var best := INF
			for candidate in range(count):
				if used[candidate] == 0 and float(source_dist[candidate]) < best:
					best = float(source_dist[candidate])
					current = candidate
			if current < 0:
				break
			used[current] = 1
			order.append(current)
			var current_point: Vector2 = vertices[current]
			for neighbor in adjacency[current]:
				var target := int(neighbor)
				var target_point: Vector2 = vertices[target]
				var alternative: float = best + current_point.distance_to(target_point)
				if alternative < float(source_dist[target]) - 1e-12:
					source_dist[target] = alternative
					previous[target] = current
		var next_row: Array = []
		next_row.resize(count)
		next_row.fill(-1)
		next_row[source] = source
		for current in order:
			if current == source:
				continue
			var parent := int(previous[current])
			if parent < 0:
				continue
			if parent == source:
				next_row[current] = current
			elif int(next_row[parent]) >= 0:
				next_row[current] = int(next_row[parent])
		dist.append(source_dist)
		next.append(next_row)
	return {"dist": dist, "next": next, "method": "dijkstra"}


# ---------------------------------------------------------------------------
# Query helpers


static func _path_to_vertex_route(
	graph: Dictionary, attach: Dictionary, last_vertex: int, destination: Vector2, source: Vector2
) -> Array:
	var first = attach.get("first", [])
	if last_vertex < 0 or last_vertex >= first.size():
		return _typed_path([])
	var first_vertex := int(first[last_vertex])
	if first_vertex < 0:
		return _typed_path([])
	var sequence := _vertex_sequence(graph, first_vertex, last_vertex)
	if sequence.is_empty():
		return _typed_path([])
	var points: Array = [source]
	for raw in sequence:
		points.append(raw)
	points.append(destination)
	# Remove collinear intermediate points without shortcutting non-edges.
	return _simplify_path(points)


static func _vertex_sequence(graph: Dictionary, first: int, last: int) -> Array:
	var vertices: Array = graph["vertices"]
	var next: Array = graph["apsp_next"]
	var path := _typed_path([])
	if first < 0 or last < 0 or first >= vertices.size() or last >= vertices.size():
		return path
	path.append(vertices[first])
	if first == last:
		return path
	var current := first
	var guard := vertices.size() + 1
	while current != last and guard > 0:
		var step := int(next[current][last])
		if step < 0:
			return _typed_path([])
		current = step
		path.append(vertices[current])
		guard -= 1
	if current != last:
		return _typed_path([])
	return path


static func _chain_route_length(
	graph: Dictionary, attach: Dictionary, last_vertex: int, destination: Vector2, source: Vector2
) -> float:
	var first = attach.get("first", [])
	if last_vertex < 0 or last_vertex >= first.size():
		return INF
	var first_vertex := int(first[last_vertex])
	if first_vertex < 0:
		return INF
	var vertices: Array = graph["vertices"]
	var vertex_count := vertices.size()
	if first_vertex >= vertex_count or last_vertex >= vertex_count:
		return INF
	var next: Array = graph["apsp_next"]
	var cursor := first_vertex

	# Pass 1: chain length (number of vertices in _vertex_sequence).
	var chain_length := 1
	if first_vertex != last_vertex:
		var guard := vertex_count + 1
		while cursor != last_vertex and guard > 0:
			var step := int(next[cursor][last_vertex])
			if step < 0:
				return INF
			cursor = step
			chain_length += 1
			guard -= 1
		if cursor != last_vertex:
			return INF

	# Pass 2: feed source, the chain vertices and the destination through the
	# same dedupe / collinearity / running-length rules as the array helpers.
	var clean_count := 0
	var previous_clean := Vector2.ZERO
	var has_pending := false
	var pending := Vector2.ZERO
	var kept_last := Vector2.ZERO
	var path_last := source
	var total := 0.0
	cursor = first_vertex
	for raw_index in range(chain_length + 2):
		var point: Vector2
		if raw_index == 0:
			point = source
		elif raw_index <= chain_length:
			if raw_index > 1:
				cursor = int(next[cursor][last_vertex])
			point = vertices[cursor]
		else:
			point = destination
		if clean_count == 0:
			previous_clean = point
			kept_last = point
			clean_count = 1
			continue
		if previous_clean.distance_to(point) <= EPS:
			continue
		previous_clean = point
		clean_count += 1
		if not has_pending:
			pending = point
			has_pending = true
			continue
		if not _is_collinear(kept_last, pending, point):
			total += path_last.distance_to(pending)
			path_last = pending
			kept_last = pending
		pending = point
	if not has_pending:
		return INF
	total += path_last.distance_to(pending)
	return total


static func _simplify_path(points: Array) -> Array:
	var clean: Array = []
	for raw in points:
		if typeof(raw) != TYPE_VECTOR2:
			continue
		var point: Vector2 = raw
		if clean.is_empty():
			clean.append(point)
		else:
			var previous_clean: Vector2 = clean[clean.size() - 1]
			if previous_clean.distance_to(point) > EPS:
				clean.append(point)
	var path := _typed_path([])
	if clean.size() <= 2:
		for index in range(1, clean.size()):
			path.append(clean[index])
		return path
	var kept: Array = [clean[0]]
	for index in range(1, clean.size() - 1):
		var previous: Vector2 = kept[kept.size() - 1]
		var current: Vector2 = clean[index]
		var following: Vector2 = clean[index + 1]
		if _is_collinear(previous, current, following):
			continue
		kept.append(current)
	kept.append(clean[clean.size() - 1])
	for index in range(1, kept.size()):
		path.append(kept[index])
	return path


static func _is_collinear(a: Vector2, b: Vector2, c: Vector2) -> bool:
	var first := b - a
	var second := c - b
	if first.length_squared() <= EPS * EPS or second.length_squared() <= EPS * EPS:
		return true
	if first.dot(second) <= 0.0:
		return false
	return absf(first.cross(second)) <= EPS * maxf(first.length(), EPS)


static func _polyline_length(source: Vector2, path: Array) -> float:
	var total := 0.0
	var previous := source
	for raw in path:
		if typeof(raw) != TYPE_VECTOR2:
			continue
		var point: Vector2 = raw
		total += previous.distance_to(point)
		previous = point
	return total


# ---------------------------------------------------------------------------
# Clearance helpers


static func _point_clear_inflated(point: Vector2, rects: Array) -> bool:
	for raw in rects:
		var rect: Rect2 = raw
		if _point_inside_rect_strict(point, rect, EPS):
			return false
	return true


static func _segment_clear_in_graph(a: Vector2, b: Vector2, graph: Dictionary) -> bool:
	if not _finite_vec(a) or not _finite_vec(b):
		return false
	var bounds: Rect2 = graph["bounds"]
	if not _inside_rect_tolerance(a, bounds) or not _inside_rect_tolerance(b, bounds):
		return false
	return _segment_clear_rects(a, b, graph["clear_rects"])


## W2: final terminal segment (anchor -> point) answered from the EXISTING
## conservative CellVisibility table when the anchor IS graph.vertices[index].
##
## The table entry (cell containing the query endpoint, graph vertex id) was
## built for endpoint -> vertex.  Here the endpoint is the candidate point, so
## the entry proves point -> anchor, which is the same undirected segment as
## anchor -> point: the cell proof is a geometric statement about the whole
## closed cell (state 1 separates the hull of cell + vertex from every
## EPS-shrunk wall enlarged by the helper guard; state 2 exhibits one common
## strict interior cross-section that every segment from the vertex to that
## cell must cross).  Neither proof depends on argument order, so the reverse
## query holds.  The table is conservative: state 0 is unknown.
##


static func _segment_clear_rects(a: Vector2, b: Vector2, rects: Array) -> bool:
	var min_x := minf(a.x, b.x)
	var max_x := maxf(a.x, b.x)
	var min_y := minf(a.y, b.y)
	var max_y := maxf(a.y, b.y)
	for raw in rects:
		var rect: Rect2 = raw
		if max_x <= rect.position.x or min_x >= rect.end.x:
			continue
		if max_y <= rect.position.y or min_y >= rect.end.y:
			continue
		if Geometry.segment_hits_open_rect(a, b, rect):
			return false
	return true


static func _segment_hits_rect_tolerance(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var shrunk: Rect2 = rect.grow(-EPS)
	if shrunk.size.x <= 0.0 or shrunk.size.y <= 0.0:
		return false
	if maxf(a.x, b.x) <= shrunk.position.x or minf(a.x, b.x) >= shrunk.end.x:
		return false
	if maxf(a.y, b.y) <= shrunk.position.y or minf(a.y, b.y) >= shrunk.end.y:
		return false
	return Geometry.segment_hits_open_rect(a, b, shrunk)


static func _point_inside_rect_strict(point: Vector2, rect: Rect2, tolerance: float) -> bool:
	return (
		point.x > rect.position.x + tolerance
		and point.x < rect.end.x - tolerance
		and point.y > rect.position.y + tolerance
		and point.y < rect.end.y - tolerance
	)


static func _inside_rect_tolerance(point: Vector2, rect: Rect2) -> bool:
	return (
		point.x >= rect.position.x - EPS
		and point.x <= rect.end.x + EPS
		and point.y >= rect.position.y - EPS
		and point.y <= rect.end.y + EPS
	)


static func _cell_of(position: Vector2) -> Vector2i:
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


static func _half_of(unit: Dictionary) -> Vector2:
	return HurtGeometry.half_of(unit)


static func _hurt_shape_of(unit: Dictionary) -> String:
	return HurtGeometry.shape_of(unit)


static func _hurt_radius_of(unit: Dictionary) -> float:
	return HurtGeometry.radius_of(unit)


static func _reach_of(unit: Dictionary, target: Dictionary) -> float:
	return HurtGeometry.attack_reach(unit, target)


static func _move_speed_of(unit: Dictionary) -> float:
	var raw = unit.get("move_speed", 0.0)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		var value := float(raw)
		if is_finite(value):
			return value
	return 0.0


static func _fixed_of(unit: Dictionary) -> bool:
	return bool(unit.get("fixed", false))


static func _finite_vec(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


static func _typed_path(values: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for raw in values:
		if typeof(raw) == TYPE_VECTOR2:
			out.append(raw)
	return out


static func _reachable_result(distance: float, path: Array) -> Dictionary:
	return {"reachable": true, "distance": distance, "path": path}


static func _distance_only_result(distance: float) -> Dictionary:
	return {"reachable": is_finite(distance), "distance": distance}


static func _unreachable_result() -> Dictionary:
	return {"reachable": false, "distance": INF, "path": _typed_path([])}


# ---------------------------------------------------------------------------
# Debug / stats


static func _stable_id(unit: Dictionary) -> String:
	if not unit.has("id"):
		return ""
	var raw = unit["id"]
	if typeof(raw) == TYPE_STRING:
		return String(raw)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return String(raw)
	return ""


static func _graph_profile(graph: Dictionary) -> int:
	return int(graph.get("profile_id", 0))


static func _can_attack_at(point: Vector2, target_position: Vector2, target_half: Vector2, attack_range: float) -> bool:
	if not _finite_vec(point):
		return false
	var limit := maxf(attack_range, 0.0) + EPS
	return Geometry.point_box_distance_sq(point, target_position, target_half) <= limit * limit


static func _nearest_goal_point(
	source: Vector2, target_position: Vector2, target_half: Vector2, attack_range: float
) -> Variant:
	var half := Vector2(maxf(target_half.x, 0.0), maxf(target_half.y, 0.0))
	var closest := Vector2(
		clampf(source.x, target_position.x - half.x, target_position.x + half.x),
		clampf(source.y, target_position.y - half.y, target_position.y + half.y)
	)
	var delta := closest - source
	var distance := delta.length()
	var attack_range_value := maxf(attack_range, 0.0)
	if distance <= attack_range_value + EPS:
		return null
	return source + delta / distance * (distance - attack_range_value)


# ---------------------------------------------------------------------------
# Routes
