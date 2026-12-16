extends RefCounted
## Attack-route solver, warm-witness cache validation, candidate heap sorting, and global terminal queries for Terrain.

const TerrainGraph := preload("res://scripts/battle_core/point_circle/terrain_graph.gd")
const GlobalCandidates := preload("res://scripts/battle_core/point_circle/global_v3/global_candidates.gd")
const Geometry := preload("res://scripts/battle_core/point_circle/geometry.gd")
const VisibilityRegion := preload("res://scripts/battle_core/point_circle/precompute_v2/visibility_region.gd")

const EPS := 1e-5
const POINT_BODY := Vector2.ZERO
const INF_FLOAT := 1e300
const TARGET_CACHE_LIMIT := 512
const BOUND_SLACK := 1e-4
const WITNESS_PAD := 1e-4
const WITNESS_CACHE_LIMIT := 512
const UNIT_TOKEN_LIMIT := 4096
const UNIT_TOKEN_MAX := 1048576



static func _unit_token(t: RefCounted, unit: Dictionary) -> int:
	var id := TerrainGraph._stable_id(unit)
	if id.is_empty():
		return 0
	var existing: int = int(t._unit_tokens.get(id, 0))
	if existing > 0:
		return existing
	if t._unit_token_next >= UNIT_TOKEN_MAX:
		t._unit_tokens.clear()
		t._unit_token_order.clear()
		t._unit_token_next = 1
		t._witness_cache.clear()
		t._witness_order.clear()
		t._query_stats["witness_token_resets"] = (
			int(t._query_stats.get("witness_token_resets", 0)) + 1
		)
	var token: int = t._unit_token_next
	t._unit_token_next += 1
	t._unit_tokens[id] = token
	t._unit_token_order.append(id)
	while t._unit_token_order.size() > UNIT_TOKEN_LIMIT:
		t._unit_tokens.erase(t._unit_token_order.pop_front())
	return token


static func _witness_slot(t: RefCounted, unit_token: int, target_token: int) -> Dictionary:
	var by_target = t._witness_cache.get(unit_token, null)
	if typeof(by_target) != TYPE_DICTIONARY:
		return {}
	var entry = (by_target as Dictionary).get(target_token, null)
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


static func _witness_store(t: RefCounted, unit_token: int, target_token: int, entry: Dictionary) -> void:
	var bucket: Dictionary = {}
	var existing = t._witness_cache.get(unit_token, null)
	if typeof(existing) == TYPE_DICTIONARY:
		bucket = existing
	else:
		t._witness_cache[unit_token] = bucket
	bucket[target_token] = entry


static func _witness_drop(t: RefCounted, unit_token: int, target_token: int) -> void:
	var by_target = t._witness_cache.get(unit_token, null)
	if typeof(by_target) != TYPE_DICTIONARY:
		return
	var bucket: Dictionary = by_target
	bucket.erase(target_token)
	if bucket.is_empty():
		t._witness_cache.erase(unit_token)


static func _goal_index_get(t: RefCounted, center: Vector2, half: Vector2, reach: float, shape: String) -> int:
	var by_half = t._goal_index.get(center, null)
	if typeof(by_half) != TYPE_DICTIONARY:
		return 0
	var by_reach = (by_half as Dictionary).get(half, null)
	if typeof(by_reach) != TYPE_DICTIONARY:
		return 0
	var by_shape = (by_reach as Dictionary).get(reach, null)
	if typeof(by_shape) != TYPE_DICTIONARY:
		return 0
	return int((by_shape as Dictionary).get(shape, 0))


static func _goal_index_set(
	t,
	center: Vector2, half: Vector2, reach: float, shape: String, slot: int
) -> void:
	var by_half: Dictionary = {}
	var existing_half = t._goal_index.get(center, null)
	if typeof(existing_half) == TYPE_DICTIONARY:
		by_half = existing_half
	else:
		t._goal_index[center] = by_half
	var by_reach: Dictionary = {}
	var existing_reach = by_half.get(half, null)
	if typeof(existing_reach) == TYPE_DICTIONARY:
		by_reach = existing_reach
	else:
		by_half[half] = by_reach
	var by_shape: Dictionary = {}
	var existing_shape = by_reach.get(reach, null)
	if typeof(existing_shape) == TYPE_DICTIONARY:
		by_shape = existing_shape
	else:
		by_reach[reach] = by_shape
	by_shape[shape] = slot


static func _goal_index_erase(t: RefCounted, center: Vector2, half: Vector2, reach: float, shape: String) -> void:
	var by_half = t._goal_index.get(center, null)
	if typeof(by_half) != TYPE_DICTIONARY:
		return
	var by_reach = (by_half as Dictionary).get(half, null)
	if typeof(by_reach) != TYPE_DICTIONARY:
		return
	var by_shape = (by_reach as Dictionary).get(reach, null)
	if typeof(by_shape) != TYPE_DICTIONARY:
		return
	(by_shape as Dictionary).erase(shape)
	if (by_shape as Dictionary).is_empty():
		(by_reach as Dictionary).erase(reach)
	if (by_reach as Dictionary).is_empty():
		(by_half as Dictionary).erase(half)
	if (by_half as Dictionary).is_empty():
		t._goal_index.erase(center)


static func _warm_upper_bound(t: RefCounted, unit: Dictionary, target: Dictionary) -> float:
	return INF


static func _validated_witness(t: RefCounted, entry: Dictionary, unit: Dictionary, target: Dictionary) -> float:
	if t.can_attack(unit, target):
		return INF
	var raw_position = unit.get("position", null)
	var raw_target_position = target.get("position", null)
	if typeof(raw_position) != TYPE_VECTOR2 or typeof(raw_target_position) != TYPE_VECTOR2:
		return INF
	var source: Vector2 = raw_position
	var center: Vector2 = raw_target_position
	if not TerrainGraph._finite_vec(source) or not TerrainGraph._finite_vec(center):
		return INF
	if TerrainGraph._fixed_of(unit) or TerrainGraph._move_speed_of(unit) <= 0.0:
		return INF
	var graph: Dictionary = t._graph_for()
	if int(entry.get("profile", 0)) != TerrainGraph._graph_profile(graph):
		return INF
	var half := TerrainGraph._half_of(target)
	var reach := TerrainGraph._reach_of(unit, target)
	var point: Vector2 = entry.get("point", Vector2.ZERO)
	if not TerrainGraph._finite_vec(point):
		return INF
	var last := int(entry.get("last", -1))
	if last < 0:
		# Direct witness: the endpoint itself is the whole route.
		if not _endpoint_feasible(t, point, source, center, half, reach, graph):
			return INF
		return _padded_bound(source.distance_to(point))
	var vertices: Array = graph["vertices"]
	var count := vertices.size()
	var first := int(entry.get("first", -1))
	if first < 0 or first >= count or last >= count:
		return INF
	var anchor: Vector2 = vertices[last]
	var endpoint := point
	if not _endpoint_feasible(t, endpoint, anchor, center, half, reach, graph):
		# The target moved: re-project the cached last corner onto the CURRENT
		# attack goal instead of trusting the old endpoint.
		var projected: Vector2 = TerrainGraph._nearest_goal_point(anchor, center, half, reach)
		if typeof(projected) == TYPE_VECTOR2:
			endpoint = projected
		else:
			# The cached corner is already inside the current attack goal.
			endpoint = anchor
		if not _endpoint_feasible(t, endpoint, anchor, center, half, reach, graph):
			return INF
	# Walk first -> APSP next -> last exactly as stored.  The first chain vertex
	# the current source can legally connect to trims the already-passed
	# corners; every later edge is a validated static graph edge.  Failure to
	# connect anywhere (or a broken next pointer) means "no hint".
	var next: Array = graph["apsp_next"]
	if next.size() < count:
		return INF
	var cursor := first
	var guard := count + 1
	var connected := false
	var walked := 0.0
	var tail := Vector2.ZERO
	while guard > 0:
		var vertex_point: Vector2 = vertices[cursor]
		if not connected and TerrainGraph._segment_clear_in_graph(source, vertex_point, graph):
			connected = true
			walked = source.distance_to(vertex_point)
			tail = vertex_point
		if cursor == last:
			break
		var step := int(next[cursor][last])
		if step < 0:
			return INF
		var step_point: Vector2 = vertices[step]
		if connected:
			walked += vertex_point.distance_to(step_point)
			tail = step_point
		cursor = step
		guard -= 1
	if not connected or cursor != last:
		return INF
	walked += tail.distance_to(endpoint)
	return _padded_bound(walked)


static func _endpoint_feasible(
	t,
	point: Vector2, anchor: Vector2, center: Vector2, half: Vector2, reach: float, graph: Dictionary
) -> bool:
	if not t._point_clear_graph(point, graph):
		return false
	if not TerrainGraph._can_attack_at(point, center, half, reach):
		return false
	return TerrainGraph._segment_clear_in_graph(anchor, point, graph)


static func _store_witness(t: RefCounted, unit: Dictionary, target: Dictionary) -> void:
	pass


static func _track_cap_prunes(t: RefCounted, guard: int, warm_cap: bool) -> void:
	var delta: int = int(t._query_stats["cap_anchor_prunes"]) - guard
	if delta <= 0:
		return
	if warm_cap:
		t._query_stats["warm_anchor_prunes"] = int(t._query_stats["warm_anchor_prunes"]) + delta
	else:
		t._query_stats["bounded_anchor_prunes"] = int(t._query_stats["bounded_anchor_prunes"]) + delta


static func _solve_attack(
	t,
	unit: Dictionary, target: Dictionary, build_path: bool, cap: float = -1.0
) -> Dictionary:
	t._last_route_witness = {}
	if build_path:
		# Path construction never prunes, so the canonical route stays intact.
		cap = -1.0
	t._last_attack_stats = {
		"candidates": 0,
		"anchors_evaluated": 0,
		"rejected_clearance": 0,
		"rejected_attack": 0,
		"rejected_unreachable": 0,
		"chosen_distance": INF
	}
	if t.can_attack(unit, target):
		if build_path:
			return TerrainGraph._reachable_result(0.0, TerrainGraph._typed_path([]))
		return TerrainGraph._distance_only_result(0.0)

	var raw_position = unit.get("position", null)
	var raw_target_position = target.get("position", null)
	if typeof(raw_position) != TYPE_VECTOR2 or typeof(raw_target_position) != TYPE_VECTOR2:
		if build_path:
			return TerrainGraph._unreachable_result()
		return TerrainGraph._distance_only_result(INF)
	var source: Vector2 = raw_position
	var target_position: Vector2 = raw_target_position
	if not TerrainGraph._finite_vec(source) or not TerrainGraph._finite_vec(target_position):
		if build_path:
			return TerrainGraph._unreachable_result()
		return TerrainGraph._distance_only_result(INF)
	if TerrainGraph._fixed_of(unit) or TerrainGraph._move_speed_of(unit) <= 0.0:
		t._query_stats["unreachable_routes"] = int(t._query_stats["unreachable_routes"]) + 1
		if build_path:
			return TerrainGraph._unreachable_result()
		return TerrainGraph._distance_only_result(INF)

	var graph: Dictionary = t._graph_for()
	if not t._point_clear_graph(source, graph):
		t._query_stats["unreachable_routes"] = int(t._query_stats["unreachable_routes"]) + 1
		if build_path:
			return TerrainGraph._unreachable_result()
		return TerrainGraph._distance_only_result(INF)

	# Hurt geometry: ZERO half for a circle (its goal is the center disk), the
	# box half for a rect.  The reach already includes a circle's hurt radius
	# exactly once and is the SAME value used by the warm-witness key/validation.
	var target_half := TerrainGraph._half_of(target)
	var target_shape := TerrainGraph._hurt_shape_of(target)
	var reach := TerrainGraph._reach_of(unit, target)

	# Cheap source-side bound: the unit must end outside the target's attack
	# goal, so this lower-bounds ANY attack route.  A cap strictly below it
	# proves the query is beyond the limit without clearance work; the bound is
	# never returned as a distance.
	var goal_distance_sq := Geometry.point_box_distance_sq(source, target_position, target_half)
	var global_lower := maxf(0.0, sqrt(goal_distance_sq) - reach)
	var capped := is_finite(cap) and cap >= 0.0
	var cap_limit := INF
	if capped:
		cap_limit = cap + BOUND_SLACK
		if global_lower > cap_limit:
			t._query_stats["cap_source_prunes"] = int(t._query_stats["cap_source_prunes"]) + 1
			if build_path:
				return TerrainGraph._unreachable_result()
			return TerrainGraph._distance_only_result(INF)

	# Exact fast path: the nearest goal-boundary point is a lower bound for any
	# attack route.  If that straight segment is clear, it is globally optimal,
	# so the analytic candidate machinery is not needed.
	var direct_attack: Vector2 = TerrainGraph._nearest_goal_point(source, target_position, target_half, reach)
	if typeof(direct_attack) == TYPE_VECTOR2:
		var direct_point: Vector2 = direct_attack
		if (
			t._point_clear_graph(direct_point, graph)
			and TerrainGraph._can_attack_at(direct_point, target_position, target_half, reach)
			and TerrainGraph._segment_clear_in_graph(source, direct_point, graph)
		):
			var direct_distance := source.distance_to(direct_point)
			t._query_stats["direct_route_hits"] = int(t._query_stats["direct_route_hits"]) + 1
			t._last_route_witness = _witness_entry(-1, -1, direct_point, direct_distance, graph)
			if build_path:
				var direct_path := TerrainGraph._typed_path([])
				direct_path.append(direct_point)
				return TerrainGraph._reachable_result(direct_distance, direct_path)
			return TerrainGraph._distance_only_result(direct_distance)

	# Source is itself an anchor.  Every reachable graph vertex is also an
	# anchor: an optimal route's last turn is one of these, and its terminal
	# contact point must be generated from that anchor, not only from source.
	# Vertex terminals depend only on the target (not the source), so they are
	# shared by all units querying the same target in a tick.
	# Shared GLOBAL candidates: shadows of a fixed anchor need not be solved
	# independently when every possible final contour anchor is considered.
	var goal := _global_goal(t, graph, target_position, target_half, target_shape, reach)
	# The cap is a PRUNING threshold only, never a result.  Handing it to the
	# source terminal drops candidates strictly beyond cap + BOUND_SLACK before
	# their clearance/LOS work; a finite terminal cost is still the exact
	# minimum of the complete candidate set, and the real best stays separate
	# from the cap (the capped answer is proven at the end of the solve).
	var source_terminal := _global_terminal(t, source, graph, goal, INF, -1, cap_limit)
	var best := float(source_terminal["cost"])
	var source_cap_truncated := (
		capped and not is_finite(best) and int(source_terminal.get("cap_skips", 0)) > 0
	)
	var chosen_point: Vector2 = source_terminal["point"]
	var chosen_anchor := -1
	if not is_finite(best):
		best = INF
	if best <= global_lower + 1e-9:
		var optimal_distance := source.distance_to(chosen_point)
		t._query_stats["graph_route_hits"] = int(t._query_stats["graph_route_hits"]) + 1
		t._last_route_witness = _witness_entry(-1, -1, chosen_point, optimal_distance, graph)
		if build_path:
			var optimal_path := TerrainGraph._typed_path([])
			optimal_path.append(chosen_point)
			return TerrainGraph._reachable_result(optimal_distance, optimal_path)
		return TerrainGraph._distance_only_result(optimal_distance)

	var attach: Dictionary = t._attach_source(graph, source)
	var cap_prefiltered := 0
	if bool(attach.get("any", false)):
		var vertices: Array = graph["vertices"]
		var attach_dist = attach["dist"]
		var vertex_lower = goal["vertex_lower"]
		# v9 scheme 2 / v10: surviving candidates are STATIC vertex ids plus one
		# raw lower bound per vertex id.  Same filtering order, same float
		# expressions and the same strict raw-float key comparison as the
		# baseline dictionary list; only the container (and, for unique finite
		# keys, the order in which those keys are consumed) changed.
		var anchor_indices: Array[int] = []
		var lower_by_vertex := PackedFloat64Array()
		lower_by_vertex.resize(vertices.size())
		for index in range(vertices.size()):
			var travel := float(attach_dist[index])
			if not is_finite(travel):
				continue
			var lower := travel + float(vertex_lower[index])
			if lower >= best - 1e-9:
				continue
			if capped and lower > cap_limit:
				# Strictly beyond the cap, so no terminal from this anchor can
				# be competitive.  Drop it BEFORE its lower slot is written
				# and before it costs a sort slot.  Equality stays exact: only
				# a strictly greater lower bound is removed.
				cap_prefiltered += 1
				continue
			lower_by_vertex[index] = lower
			anchor_indices.append(index)
		if cap_prefiltered > 0:
			t._query_stats["cap_anchor_prunes"] = int(t._query_stats["cap_anchor_prunes"]) + cap_prefiltered
			t._query_stats["cap_anchor_prefilter_skips"] = (
				int(t._query_stats["cap_anchor_prefilter_skips"]) + cap_prefiltered
			)
		# Root correctness review: sort_custom is unstable for exactly tied keys.
		# Removing unrelated large keys can reorder tied surviving anchors on
		# larger graphs. In that rare case retain the baseline FULL sort input;
		# the cap is then checked in the loop. Distinct keys keep the cheap path.
		# v10: the cap full-list rebuild rule is untouched.  This one scan now also
		# decides heap eligibility on the FINAL list for EVERY query, using exact
		# raw-float equality (no epsilon) on the same stored lower values.
		var seen_lowers := {}
		var ambiguous_order := false
		var heap_eligible := true
		for index in anchor_indices:
			var value := float(lower_by_vertex[index])
			if not is_finite(value):
				# NaN/INF keys have no proven ascending order here, so this query keeps
				# the original engine index sort and its ascending traversal.
				heap_eligible = false
			if value == 0.0:
				# Exact zero equality: canonicalize -0.0 so both signs collide.
				value = 0.0
			if seen_lowers.has(value):
				ambiguous_order = true
				heap_eligible = false
				break
			seen_lowers[value] = true
		if capped and cap_prefiltered > 0 and ambiguous_order:
			t._query_stats["cap_tie_fallbacks"] += 1
			if source_cap_truncated:
				var original_terminal := _global_terminal(t, source, graph, goal, INF)
				best = float(original_terminal["cost"])
				chosen_point = original_terminal["point"]
			anchor_indices.clear()
			for index in range(vertices.size()):
				var travel := float(attach_dist[index])
				if not is_finite(travel):continue
				var lower := travel + float(vertex_lower[index])
				if lower >= best - 1e-9:continue
				lower_by_vertex[index] = lower
				anchor_indices.append(index)
			# The rebuilt list is the baseline full-sort input; it may still tie.
			heap_eligible = false
		# Comparable metadata: this counter still records N, the FINAL candidate
		# count, even when the unique-key path never performs a total sort.
		t._query_stats["anchor_sort_items"] = int(t._query_stats["anchor_sort_items"]) + anchor_indices.size()
		# Dense per-target terminal arrays.  Godot packed arrays are
		# copy-on-write, so the modified copies are written back into the goal
		# once, after the loop.
		var term_costs: PackedFloat64Array = goal["terminal_cost"]
		var term_ready: PackedByteArray = goal["terminal_ready"]
		var term_points: PackedVector2Array = goal["terminal_point"]
		var term_dirty := false
		# v10 queue: unique finite lowers are consumed from a lazily popped
		# min-heap (linear build, no key dictionary, no per-pop key copy).  Every
		# other case keeps the original engine index sort so its unstable tie
		# placement is unchanged.
		var cursor := 0
		if heap_eligible:
			_heapify_candidate_indices(anchor_indices, lower_by_vertex)
		elif t.has_method("_sort_candidate_indices"):
			# Allow deterministic terrain variants to break equal bounds by vertex ID.
			t._sort_candidate_indices(anchor_indices, lower_by_vertex)
		else:
			_sort_candidate_indices(anchor_indices, lower_by_vertex)
		# ONE processing loop for both queues.  Neither returns on the first
		# feasible terminal: both stop only once the smallest remaining lower
		# proves no terminal can still beat best (or the cap).
		while true:
			var index: int
			var anchor_lower: float
			if heap_eligible:
				if anchor_indices.is_empty():
					break
				index = _heap_pop_candidate_index(anchor_indices, lower_by_vertex)
			else:
				if cursor >= anchor_indices.size():
					break
				index = anchor_indices[cursor]
				cursor += 1
			anchor_lower = float(lower_by_vertex[index])
			if anchor_lower >= best - 1e-9:
				break
			if capped and anchor_lower > cap_limit:
				break
			var terminal_cost_value := INF
			var terminal_point_value := Vector2.ZERO
			if int(term_ready[index]) != 0:
				t._query_stats["global_anchor_cache_hits"] += 1
				t._query_stats["target_terminal_hits"] += 1
				terminal_cost_value = float(term_costs[index])
				terminal_point_value = term_points[index]
			else:
				t._query_stats["global_anchor_builds"] += 1
				t._query_stats["target_terminal_builds"] += 1
				var terminal := _global_terminal(t, vertices[index], graph, goal, INF, index)
				terminal_cost_value = float(terminal["cost"])
				term_ready[index] = 1
				term_dirty = true
				if is_finite(terminal_cost_value):
					term_costs[index] = terminal_cost_value
					terminal_point_value = terminal["point"]
					term_points[index] = terminal_point_value
			if not is_finite(terminal_cost_value):
				continue
			var cost := float(attach_dist[index]) + terminal_cost_value
			if cost >= best - 1e-9:
				continue
			best = cost
			chosen_point = terminal_point_value
			chosen_anchor = index
		if term_dirty:
			goal["terminal_cost"] = term_costs
			goal["terminal_ready"] = term_ready
			goal["terminal_point"] = term_points

	if not is_finite(best):
		if capped and (source_cap_truncated or cap_prefiltered > 0):
			# The cap, not geometry, ended the search: record a proven prune
			# instead of claiming the target is physically unreachable.
			t._query_stats["cap_inf_results"] = int(t._query_stats["cap_inf_results"]) + 1
		else:
			t._query_stats["unreachable_routes"] = int(t._query_stats["unreachable_routes"]) + 1
		if build_path:
			return TerrainGraph._unreachable_result()
		return TerrainGraph._distance_only_result(INF)
	if capped and best > cap_limit:
		# Every candidate is strictly beyond the cap, so the query is proven
		# not competitive: report INF rather than an inexact distance.
		if build_path:
			return TerrainGraph._unreachable_result()
		return TerrainGraph._distance_only_result(INF)
	t._last_attack_stats["chosen_distance"] = best

	if not build_path:
		if chosen_anchor < 0:
			var scalar_distance := source.distance_to(chosen_point)
			t._query_stats["graph_route_hits"] = int(t._query_stats["graph_route_hits"]) + 1
			t._last_route_witness = _witness_entry(-1, -1, chosen_point, scalar_distance, graph)
			return TerrainGraph._distance_only_result(scalar_distance)
		var scalar_length := TerrainGraph._chain_route_length(graph, attach, chosen_anchor, chosen_point, source)
		if not is_finite(scalar_length):
			t._query_stats["unreachable_routes"] = int(t._query_stats["unreachable_routes"]) + 1
			return TerrainGraph._distance_only_result(INF)
		t._query_stats["graph_route_hits"] = int(t._query_stats["graph_route_hits"]) + 1
		t._last_route_witness = _witness_entry(
			int(attach["first"][chosen_anchor]), chosen_anchor, chosen_point, scalar_length, graph
		)
		return TerrainGraph._distance_only_result(scalar_length)

	var path := TerrainGraph._typed_path([])
	if chosen_anchor < 0:
		path.append(chosen_point)
	else:
		path = TerrainGraph._path_to_vertex_route(graph, attach, chosen_anchor, chosen_point, source)
		if path.is_empty():
			t._query_stats["unreachable_routes"] = int(t._query_stats["unreachable_routes"]) + 1
			return TerrainGraph._unreachable_result()
	t._query_stats["graph_route_hits"] = int(t._query_stats["graph_route_hits"]) + 1
	return TerrainGraph._reachable_result(TerrainGraph._polyline_length(source, path), path)


static func _anchor_terminal(
	t,
	graph: Dictionary,
	cache_key: String,
	index: int,
	target_position: Vector2,
	target_half: Vector2,
	attack_range: float
) -> Dictionary:
	var bucket: Dictionary = {}
	if t._terminal_cache.has(cache_key):
		bucket = t._terminal_cache[cache_key]
		if bucket.has(index):
			return bucket[index]
	elif t._terminal_cache.size() > 256:
		t._terminal_cache.clear()
	var vertices: Array = graph["vertices"]
	var anchor: Vector2 = vertices[index]
	var terminal: Dictionary
	var regions: Array = graph.get("visibility_regions", [])
	if index < regions.size() and not bool(regions[index].get("incomplete", true)):
		t._query_stats["visibility_region_queries"] += 1
		var answer: Dictionary = VisibilityRegion.closest_attack(
			regions[index], target_position, target_half, attack_range
		)
		terminal = {"cost": float(answer.get("distance", INF)), "point": answer.get("point", Vector2.ZERO)}
	else:
		# Explicit numeric/degenerate fallback, visible in navigation_stats.
		t._query_stats["visibility_region_fallbacks"] += 1
		terminal = _best_terminal_from_anchor(t, 
			anchor, 0.0, graph, target_position, target_half, attack_range, INF
		)

	bucket[index] = terminal
	t._terminal_cache[cache_key] = bucket
	return terminal


static func _nearest_terminal_from_anchor(
	t,
	anchor: Vector2,
	anchor_distance: float,
	graph: Dictionary,
	target_position: Vector2,
	target_half: Vector2,
	attack_range: float
) -> Dictionary:
	var result: Dictionary = {"cost": INF, "point": Vector2.ZERO}
	if not t._point_clear_graph(anchor, graph):
		return result
	var goal_distance := sqrt(Geometry.point_box_distance_sq(anchor, target_position, target_half))
	if goal_distance <= attack_range + EPS:
		result["cost"] = anchor_distance
		result["point"] = anchor
		return result
	var nearest: Vector2 = TerrainGraph._nearest_goal_point(anchor, target_position, target_half, attack_range)
	if typeof(nearest) != TYPE_VECTOR2:
		return result
	var point: Vector2 = nearest
	if not t._point_clear_graph(point, graph):
		return result
	if not TerrainGraph._can_attack_at(point, target_position, target_half, attack_range):
		return result
	if not TerrainGraph._segment_clear_in_graph(anchor, point, graph):
		return result
	result["cost"] = anchor_distance + anchor.distance_to(point)
	result["point"] = point
	return result


static func _best_terminal_from_anchor(
	t,
	anchor: Vector2,
	anchor_distance: float,
	graph: Dictionary,
	target_position: Vector2,
	target_half: Vector2,
	attack_range: float,
	current_best: float
) -> Dictionary:
	var result: Dictionary = {"cost": INF, "point": Vector2.ZERO}
	var goal_distance_sq := Geometry.point_box_distance_sq(anchor, target_position, target_half)
	var lower := anchor_distance + maxf(0.0, sqrt(goal_distance_sq) - attack_range)
	if lower >= current_best - 1e-9:
		return result
	var nearest := _nearest_terminal_from_anchor(t, 
		anchor, anchor_distance, graph, target_position, target_half, attack_range
	)
	if is_finite(float(nearest["cost"])):
		return nearest
	var candidates: Array = Geometry.attack_candidates(
		anchor,
		target_position,
		target_half,
		attack_range,
		graph["vertices"],
		graph["edges"]
	)
	t._last_attack_stats["candidates"] = int(t._last_attack_stats["candidates"]) + candidates.size()
	t._last_attack_stats["anchors_evaluated"] = int(t._last_attack_stats.get("anchors_evaluated", 0)) + 1
	t._query_stats["candidates_generated"] = int(t._query_stats["candidates_generated"]) + candidates.size()

	for raw in candidates:
		if typeof(raw) != TYPE_VECTOR2:
			continue
		var point: Vector2 = raw
		if not TerrainGraph._finite_vec(point):
			continue
		if not t._point_clear_graph(point, graph):
			t._last_attack_stats["rejected_clearance"] = int(t._last_attack_stats["rejected_clearance"]) + 1
			t._query_stats["candidates_rejected_clearance"] = int(t._query_stats["candidates_rejected_clearance"]) + 1
			continue
		if not TerrainGraph._can_attack_at(point, target_position, target_half, attack_range):
			t._last_attack_stats["rejected_attack"] = int(t._last_attack_stats["rejected_attack"]) + 1
			t._query_stats["candidates_rejected_attack"] = int(t._query_stats["candidates_rejected_attack"]) + 1
			continue
		var cost := anchor_distance + anchor.distance_to(point)
		if cost >= current_best - 1e-9:
			continue
		if cost >= float(result["cost"]) - 1e-9:
			continue
		t._query_stats["candidate_visibility_tests"] = int(t._query_stats["candidate_visibility_tests"]) + 1
		if not TerrainGraph._segment_clear_in_graph(anchor, point, graph):
			t._last_attack_stats["rejected_unreachable"] = int(t._last_attack_stats["rejected_unreachable"]) + 1
			t._query_stats["candidates_rejected_unreachable"] = int(t._query_stats["candidates_rejected_unreachable"]) + 1
			continue
		result["cost"] = cost
		result["point"] = point
	return result


# ---------------------------------------------------------------------------
# Continuous advance along a path


static func _global_goal(
	t,
	graph: Dictionary, center: Vector2, half: Vector2, shape: String, reach: float
) -> Dictionary:
	var reach_value := float(reach)
	# cache_p2: a non-finite key (defensive NaN/INF state) cannot be looked up
	# reliably, so it is built but never stored; the typed index therefore stays
	# bounded for every input.
	var cacheable := TerrainGraph._finite_vec(center) and TerrainGraph._finite_vec(half) and is_finite(reach_value)
	var slot := 0
	if cacheable:
		slot = _goal_index_get(t, center, half, reach_value, shape)
	if slot > 0 and t._global_goals.has(slot):
		t._query_stats["global_goal_cache_hits"] += 1
		t._query_stats["target_array_hits"] += 1
		t._query_stats["goal_index_hits"] += 1
		return t._global_goals[slot]
	if cacheable:
		while t._global_goals.size() >= TARGET_CACHE_LIMIT and not t._goal_order.is_empty():
			var evicted: int = int(t._goal_order.pop_front())
			var stale = t._global_goals.get(evicted, null)
			if typeof(stale) == TYPE_DICTIONARY:
				var stale_goal: Dictionary = stale
				_goal_index_erase(t, 
					stale_goal["center"],
					stale_goal["half"],
					float(stale_goal["reach"]),
					String(stale_goal["shape"])
				)
			t._global_goals.erase(evicted)
			t._query_stats["goal_index_evictions"] += 1
	# W1 scheme1: consume the cached static contour-edge data instead of
	# re-deriving endpoints/bounds/lengths for every target state.  The eager
	# GlobalCandidates.build stays available and is the reference contract.
	var raw := GlobalCandidates.build_prepared(
		[], graph["edge_data"], center, half, reach_value
	)
	var points: Array = []
	for candidate in raw["boundary_points"]:
		var point: Vector2 = candidate
		if t._point_clear_graph(point, graph) and TerrainGraph._can_attack_at(point, center, half, reach_value):
			points.append(point)
	var vertices: Array = graph["vertices"]
	var count := vertices.size()
	# Lower bound per vertex: same expression the per-pair loop used to
	# recompute (sqrt of the vertex->goal distance minus the effective reach).
	# For a circle target half is ZERO, so this is |vertex-center| - reach.
	var vertex_lower := PackedFloat64Array()
	vertex_lower.resize(count)
	for index in range(count):
		var vertex: Vector2 = vertices[index]
		vertex_lower[index] = maxf(
			0.0, sqrt(Geometry.point_box_distance_sq(vertex, center, half)) - reach_value
		)
	var terminal_cost := PackedFloat64Array()
	terminal_cost.resize(count)
	terminal_cost.fill(INF)
	var terminal_ready := PackedByteArray()
	terminal_ready.resize(count)
	terminal_ready.fill(0)
	var terminal_point := PackedVector2Array()
	terminal_point.resize(count)
	var goal := {
		"center": center, "half": half, "shape": shape, "reach": reach_value,
		"points": points, "overlaps": raw["overlaps"],
		"vertex_points": raw["vertex_points"],
		"vertex_lower": vertex_lower,
		"terminal_cost": terminal_cost,
		"terminal_ready": terminal_ready,
		"terminal_point": terminal_point
	}
	t._query_stats["global_goal_builds"] += 1
	t._query_stats["target_array_builds"] += 1
	t._query_stats["global_boundary_points"] += points.size()
	if cacheable:
		t._goal_next_id += 1
		t._global_goals[t._goal_next_id] = goal
		_goal_index_set(t, center, half, reach_value, shape, t._goal_next_id)
		t._goal_order.append(t._goal_next_id)
	return goal


## Minimise only the reduced GLOBAL candidate set from this anchor. It may
## omit a local shadow-boundary optimum; another final anchor represents the
## needed global shortest route. Never advertise this as local closest_attack.
##
## `cap_limit` is a PRUNING threshold for the uncached SOURCE terminal only
## (the caller passes cap + BOUND_SLACK): a candidate whose exact cost is
## STRICTLY beyond it is dropped before any clearance/LOS test, so equality is
## preserved and a finite returned cost is still the exact minimum over the
## complete candidate set.  It is deliberately ignored for a per-vertex
## terminal (vertex_index >= 0) because that result is written into the
## target-state cache: a threshold failure is NOT an exact terminal and must
## never be cached.
##


static func _global_terminal(
	t,
	anchor: Vector2,
	graph: Dictionary,
	goal: Dictionary,
	upper: float,
	vertex_index: int = -1,
	cap_limit: float = -1.0
) -> Dictionary:
	var center: Vector2 = goal["center"]
	var half: Vector2 = goal["half"]
	var reach: float = goal["reach"]
	# -1.0 (default) and INF both mean "no cap"; only a finite, non-negative
	# threshold can prune, and only for the uncached source terminal.
	var capped := is_finite(cap_limit) and cap_limit >= 0.0 and vertex_index < 0
	var cap_skips := 0
	var nearest: Vector2
	if vertex_index >= 0:
		# v12 scheme2 (lazy projection): _global_goal no longer precomputes
		# vertex_points for every contour vertex, so project THIS vertex now with
		# the exact same math the eager build applied (same center/half/reach and
		# the same GlobalCandidates.nearest used by the circle and rect builds).
		# The caller's per-goal terminal_ready array already guarantees this runs
		# at most once per used vertex, so there is no second cache.
		var vertices: Array = graph["vertices"]
		var raw_vertex = vertices[vertex_index]
		if typeof(raw_vertex) == TYPE_VECTOR2:
			var vertex: Vector2 = raw_vertex
			nearest = GlobalCandidates.nearest(vertex, center, half, reach)
		else:
			# Eager build's index contract for an unusable vertex entry.
			nearest = Vector2(INF, INF)
	else:
		nearest = GlobalCandidates.nearest(anchor, center, half, reach)
	var best := upper
	var best_point := Vector2.ZERO
	var found := false
	# v3 scheme-1: one virtual candidate batch replaces the per-terminal
	# [nearest] + points + overlap-projection Array.  The virtual order is
	# exactly the old concatenation order:
	#   0          -> nearest (normalised projection for THIS anchor)
	#   1..P       -> goal["points"], the shared boundary points, in old order
	#   P+1..P+O   -> the collinear overlap projections, in old order
	# So candidate count, first-improvement order and every float expression
	# stay bit-identical.
	var points: Array = goal["points"]
	var overlaps: Array = goal["overlaps"]
	var point_count := points.size()
	var overlap_count := overlaps.size()
	var total_candidates := 1 + point_count + overlap_count
	t._query_stats["candidates_generated"] += total_candidates
	t._query_stats["terminal_virtual_batches"] = (
		int(t._query_stats.get("terminal_virtual_batches", 0)) + 1
	)
	# One anchor/graph proof per terminal, not once per surviving point.
	var terminal_anchor_ready: bool = t._terminal_anchor_ready(anchor, graph, vertex_index)
	var terminal_states: PackedByteArray
	var terminal_nx := 0
	var terminal_ny := 0
	var terminal_vertices := 0
	if terminal_anchor_ready:
		terminal_states = t._source_cells.states
		terminal_nx = t._width * t._source_cell_divisions
		terminal_ny = t._height * t._source_cell_divisions
		terminal_vertices = graph["vertices"].size()
	for virtual_index in range(total_candidates):
		var point: Vector2 = Vector2.ZERO
		# goal["points"] already passed _point_clear_graph + _can_attack_at in
		# _global_goal for this EXACT goal state (same graph, center, half and
		# effective reach), so only their final segment needs proof here.  The
		# source nearest projection and every per-anchor overlap projection are
		# NOT pre-validated and still get the full legality checks.
		var common_valid := false
		if virtual_index == 0:
			point = nearest
		elif virtual_index <= point_count:
			point = points[virtual_index - 1]
			common_valid = true
		else:
			# Collinear goal/physical-boundary intervals are not reduced to ends
			# only; keep the original per-anchor projection formula.
			var raw: Array = overlaps[virtual_index - 1 - point_count]
			var first: Vector2 = raw[0]
			var delta: Vector2 = raw[1] - first
			var length_sq := delta.length_squared()
			if length_sq <= EPS * EPS:
				point = first
			else:
				point = first + delta * clampf((anchor - first).dot(delta) / length_sq, 0.0, 1.0)
		t._query_stats["global_terminal_tests"] += 1
		var cost := anchor.distance_to(point)
		if cost >= best - 1e-9:
			continue
		if capped and cost > cap_limit + 1.0e-9:
			# Strictly beyond the cap, so this candidate can never improve the
			# real best.  Skip it BEFORE the clearance/attack/LOS work.
			cap_skips += 1
			t._query_stats["cap_source_terminal_skips"] = (
				int(t._query_stats["cap_source_terminal_skips"]) + 1
			)
			continue
		if common_valid:
			t._query_stats["terminal_common_validation_skips"] = (
				int(t._query_stats["terminal_common_validation_skips"]) + 1
			)
		else:
			if not t._point_clear_graph(point, graph):
				continue
			if not TerrainGraph._can_attack_at(point, center, half, reach):
				continue
		t._query_stats["global_segment_tests"] += 1
		# W2: a per-vertex terminal has anchor == graph.vertices[vertex_index], so
		# its final segment can reuse the existing cell/vertex tri-state table.
		# The source terminal (vertex_index < 0) keeps the original scan exactly;
		# unknown cells and every guard failure also keep the original direction.
		var segment_clear := false
		if (
			terminal_anchor_ready
			and point.x >= 0.0 and point.x <= t._width
			and point.y >= 0.0 and point.y <= t._height
		):
			# The point already passed the original finite/bounds clearance above.
			# With nonnegative coordinates int(x) == floor(x), preserving the
			# exact existing closed-cell mapping, including clamped map borders.
			var cell_x: int = mini(int(point.x * t._source_cell_divisions), terminal_nx - 1)
			var cell_y: int = mini(int(point.y * t._source_cell_divisions), terminal_ny - 1)
			var slot: int = (cell_y * terminal_nx + cell_x) * terminal_vertices + vertex_index
			t._terminal_vis_queries += 1
			var state := int(terminal_states[slot])
			if state == 1:
				t._terminal_vis_clear += 1
				segment_clear = true
			elif state == 2:
				t._terminal_vis_blocked += 1
				segment_clear = false
			else:
				t._terminal_vis_unknown += 1
				# Unknown keeps EXACT wall scan and anchor -> point direction.
				# Original endpoint guards are already proven: anchor once above,
				# point by the original point_clear/shared-goal validation above.
				segment_clear = TerrainGraph._segment_clear_rects(anchor, point, graph["clear_rects"])
		else:
			# Source / foreign graph / missing helper / EPS strip: original entry.
			segment_clear = TerrainGraph._segment_clear_in_graph(anchor, point, graph)
		if not segment_clear:
			continue
		best = cost
		best_point = point
		found = true
	return {"cost": best if found else INF, "point": best_point, "cap_skips": cap_skips}


static func _witness_key(t: RefCounted, unit: Dictionary, target: Dictionary) -> Array:
	var unit_token := _unit_token(t, unit)
	if unit_token <= 0:
		return []
	var target_token := _unit_token(t, target)
	if target_token <= 0:
		return []
	return [unit_token, target_token]


static func _witness_state_matches(entry: Dictionary, unit: Dictionary, target: Dictionary) -> bool:
	if not entry.has("half") or typeof(entry["half"]) != TYPE_VECTOR2:
		return false
	if (entry["half"] as Vector2) != TerrainGraph._half_of(target):
		return false
	if not entry.has("shape") or String(entry["shape"]) != TerrainGraph._hurt_shape_of(target):
		return false
	if not entry.has("radius"):
		return false
	var stored_radius = entry["radius"]
	if typeof(stored_radius) != TYPE_FLOAT and typeof(stored_radius) != TYPE_INT:
		return false
	if float(stored_radius) != TerrainGraph._hurt_radius_of(target):
		return false
	if not entry.has("reach"):
		return false
	var stored_reach = entry["reach"]
	if typeof(stored_reach) != TYPE_FLOAT and typeof(stored_reach) != TYPE_INT:
		return false
	return float(stored_reach) == TerrainGraph._reach_of(unit, target)


static func _padded_bound(length: float) -> float:
	if not is_finite(length):
		return INF
	if length <= 0.0:
		return 0.0
	return length + WITNESS_PAD + length * 1.0e-12


static func _witness_entry(
	first: int, last: int, point: Vector2, length: float, graph: Dictionary
) -> Dictionary:
	return {}


static func _heap_sift_down(indices: Array[int], keys: PackedFloat64Array, start: int, size: int) -> void:
	var root := start
	while true:
		var child := root * 2 + 1
		if child >= size:
			return
		var right := child + 1
		if right < size and keys[indices[right]] < keys[indices[child]]:
			child = right
		if keys[indices[child]] < keys[indices[root]]:
			var swap_id := indices[root]
			indices[root] = indices[child]
			indices[child] = swap_id
			root = child
		else:
			return


static func _heapify_candidate_indices(indices: Array[int], keys: PackedFloat64Array) -> void:
	var size := indices.size()
	var start := (size >> 1) - 1
	while start >= 0:
		_heap_sift_down(indices, keys, start, size)
		start -= 1


static func _heap_pop_candidate_index(indices: Array[int], keys: PackedFloat64Array) -> int:
	var top := indices[0]
	var size := indices.size() - 1
	if size > 0:
		indices[0] = indices[size]
		indices.resize(size)
		_heap_sift_down(indices, keys, 0, size)
	else:
		indices.clear()
	return top


static func _sort_candidate_indices(indices: Array[int], lower_by_vertex: PackedFloat64Array) -> void:
	indices.sort_custom(func(a, b): return lower_by_vertex[a] < lower_by_vertex[b])


static func debug_sort_candidates(infos: Array) -> Array:
	var copied := infos.duplicate()
	if infos.is_empty():
		return copied
	var position_by_index := {}
	var index_sortable := true
	var max_index := -1
	var seen_lowers := {}
	var duplicate_lowers := false
	for position in range(infos.size()):
		var raw = infos[position]
		if typeof(raw) != TYPE_DICTIONARY:
			return copied
		var row: Dictionary = raw
		if not row.has("index") or not row.has("lower"):
			return copied
		var raw_lower = row["lower"]
		if typeof(raw_lower) != TYPE_FLOAT and typeof(raw_lower) != TYPE_INT:
			return copied
		if not is_finite(float(raw_lower)):
			index_sortable = false
		else:
			var lower_value := float(raw_lower)
			if lower_value == 0.0:
				# Exact zero equality: canonicalize -0.0 so both signs collide.
				lower_value = 0.0
			if seen_lowers.has(lower_value):
				duplicate_lowers = true
			else:
				seen_lowers[lower_value] = true
		var raw_index = row["index"]
		if typeof(raw_index) != TYPE_INT:
			index_sortable = false
		else:
			var vertex_index := int(raw_index)
			if vertex_index < 0 or position_by_index.has(vertex_index):
				index_sortable = false
			else:
				position_by_index[vertex_index] = position
				if vertex_index > max_index:
					max_index = vertex_index
	if not index_sortable:
		# Exact baseline fallback: sort the same rows with the original dictionary
		# comparator (raw float keys, no epsilon).
		copied.sort_custom(func(a, b): return float(a["lower"]) < float(b["lower"]))
		return copied
	var lower_by_vertex := PackedFloat64Array()
	lower_by_vertex.resize(max_index + 1)
	var indices: Array[int] = []
	for position in range(infos.size()):
		var row: Dictionary = infos[position]
		var vertex_index := int(row["index"])
		lower_by_vertex[vertex_index] = float(row["lower"])
		indices.append(vertex_index)
	# Same queue decision as the runtime: duplicate raw lowers keep the
	# original engine index sort (the runtime fallback); unique finite keys
	# drain the SAME min-heap the hot path uses.
	if duplicate_lowers:
		_sort_candidate_indices(indices, lower_by_vertex)
		var sorted_result: Array = []
		sorted_result.resize(indices.size())
		for position in range(indices.size()):
			sorted_result[position] = infos[int(position_by_index[indices[position]])]
		return sorted_result
	_heapify_candidate_indices(indices, lower_by_vertex)
	var result: Array = []
	while not indices.is_empty():
		var vertex_index := _heap_pop_candidate_index(indices, lower_by_vertex)
		result.append(infos[int(position_by_index[vertex_index])])
	return result
