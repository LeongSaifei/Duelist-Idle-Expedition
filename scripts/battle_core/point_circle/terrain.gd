extends RefCounted

## point-circle-battle-v1 static terrain / navigation (W1).
## GLOBAL v3 (2026-10-21): route_to_attack uses convex-goal projections at
## source/contour vertices plus intersections with REAL free-space boundary.
## Shared goal geometry is cached. Local visibility-shadow solver remains
## below for reference, but is no longer invoked by the global route query.
## v4 (2026-10-21): distance_to_attack shares that search and returns only the
## scalar route length; it never builds a path. route_to_attack keeps its
## reachable/distance/path contract.
## every_tick_shared_v2 (2026-10-21): one begin_query_batch() per targeting
## pass; source attachment snapshots are then shared by every target instead of
## one last_source slot.  Each exact target state (body + position + half +
## range) owns dense terminal cost/point/ready arrays plus per-vertex geometric
## lower bounds, and the target-state cache is bounded FIFO instead of a
## wholesale flush.
## every_tick_chain_v3 (2026-10-21, W1): distance_to_attack keeps its exact
## standalone result but may use a bounded warm witness as a PRUNING CAP only
## (never as an incumbent).  distance_to_attack_bounded() proves
## "> max_distance + slack" instead of fabricating a bound, and
## attack_route_upper_bound() walks the cached first -> APSP next -> last chain
## suffix plus a re-validated endpoint against the current source/target before
## reporting its length (no new source attachment, no path arrays).
## point_circle_v1 (2026-10-21, W1): a moving unit is a mathematical POINT.
## body_size is display/rect-hurt data only; every movement API ignores it and
## uses the single prewarmed ZERO profile.  Hurt shape/radius come from the
## shared hurt_geometry.gd, so a circle target's goal is the center disk of
## radius range + hurt_radius while a rect target keeps the rounded rectangle.
## The same effective reach feeds can_attack, the solve, the warm-witness key
## and its endpoint validation; circle goals use the dedicated circle/segment
## candidate branch instead of four duplicated rounded-box quarters.
## v10 heap_sort (2026-10-24, W4): the final anchor candidate list is consumed
## from a lazily popped min-heap when its raw lower keys are finite and
## unique.  Exact ties, nonfinite keys and the cap full-list rebuild keep the
## original engine index sort and ascending traversal; source/terminal caches,
## stats semantics and every float expression are untouched.
##
## v17_w2 (2026-10-24, W2): the per-vertex terminal final-segment test reuses
## the EXISTING conservative CELL -> VERTEX tri-state table built during
## prepare (_source_cells).  The table entry for the cell that contains the
## candidate point, indexed by the anchor's vertex id, certifies the same
## segment in REVERSE: segment visibility is symmetric and the cell proof
## covers the whole closed cell.  Only unknown cells, and every structural
## guard failure, keep the original _segment_clear_in_graph(anchor, point)
## scan (original endpoint order).  No new table, angular lookup or DDA.

##
## Coordinate model: one map cell is one world unit, x to the right, y down.
## Terrain rows are equal-width strings: '.' ground, '#' wall, 'F' fixed
## ranged platform.  'F' is the only fixed-platform marker (the '+' wording in
## an early contract draft was a typo and is deliberately not accepted).
##
## Moving units are POINTS.  The center must stay inside the closed map rect
## [0, width] x [0, height] and outside the wall UNION interior. Touching an
## exposed wall face/corner or an OPEN map border is legal. A wall touching the
## map edge seals that edge: its outside face is not a zero-width corridor.
## body_size never enters
## movement: clearance and swept clearance are point tests against the merged
## wall rectangles with EPS as the numeric penetration tolerance.  Display and
## hurt extents may therefore overlap walls and the map border.
##
## Hurt geometry is owned by the shared hurt_geometry.gd.  A circle target
## (the default) has half extents ZERO and effective reach range + hurt_radius;
## a rect target keeps half = body_size / 2 and effective reach = range.  The
## attack goal is thus the target CENTER DISK of radius range + hurt_radius for
## a circle and the target box expanded by a disk of radius range (a rounded
## rectangle) for a rect.  The same effective reach is used by can_attack, the
## solve, the warm-witness key and its endpoint re-validation, so a radius,
## shape or body change always invalidates cached work.
##
## Navigation is a static visibility graph over the true union contour of the
## wall cells plus the map border.  The contour is derived with a compressed
## orthogonal cell decomposition, so exposed rectangle overlaps, T-junctions,
## edge intersections and boundary clipping all become real vertices instead of
## only the raw cell corners.  Graph edges are exact visible segments; APSP is
## computed once for the single point profile and fully prewarmed by
## prepare_navigation (a normal tick never builds a graph lazily).  Queries
## only attach the source/destination (and analytic terminal candidates) to
## that graph -- no runtime grid search and no angular sampling.
##
## The attack terminal uses geometry.gd's finite analytic candidates for a rect
## target (goal line projections, quarter-circle projections, contour
## intersections, shadow rays, contour vertices inside the goal,
## anchor-to-contour projections).  A circle target uses the dedicated
## circle/segment branch of global_v3/global_candidates.gd: the goal boundary
## is one real circle, so the candidate set is the true circle/segment
## intersection set instead of four duplicated rounded-box quarters.  Every
## candidate is filtered by position_clear, the exact attack predicate and
## final-approach visibility, and the globally shortest source->candidate
## distance is chosen.
##
## Known numeric limitations (do not read as a universal correctness claim):
##   * coordinate merging below COORD_EPS, EPS penetration tolerance, and
##     float32 Vector2 coordinates can blur features smaller than ~1e-5;
##   * diagonal point-touching free cells are treated as connected (touching is
##     legal) while the underlying geometry has zero-width contact;
##   * the graph is only complete for the exact contract model (point movement,
##     axis-aligned wall cells, continuous unobstructed movement).  Arbitrary
##     curved moving bodies or moving obstacles are outside this file.
##
## cache_p2 (2026-10-21, W2): one resolved POINT graph reference serves every
## query (no per-query ZERO body-key formatting), every static build owns an
## integer geometry-profile id, and the target-goal / source-attachment / warm
## witness caches use exact typed numeric keys instead of %.17f strings.  A
## witness lookup re-validates the CURRENT raw unit/target fields before its
## chain is measured, so direct dictionary mutation can never reuse a stale
## bound.  All caches stay bounded and public APIs/results are unchanged.

const CellVisibility := preload("res://scripts/battle_core/point_circle/cell_visibility.gd")
const BlockerVisibility := preload("res://scripts/battle_core/point_circle/blocker_visibility.gd")
const PointIndex := preload("res://scripts/battle_core/point_circle/point_index.gd")
var _point_index_enabled := true
var _point_index: PointIndex = null
var _point_index_profile := -1

var _source_cells_enabled := true
var _source_blocker_enabled := true
var _source_cell_divisions := 1
var _source_cells = null
var _source_blocker = null
var _source_vis_clear := 0
var _source_vis_blocked := 0
var _source_vis_fallback := 0
## W2 terminal certificates.  The EXISTING CellVisibility table is keyed by the
## cell of a query endpoint and the graph vertex it is proven against; the
## terminal segment vertex -> point therefore reuses it with point in the
## source role (visibility is symmetric).  _source_cells_profile records the
## exact graph build the helper was prepared from, so a stale/custom graph can
## never be certified.  Default ON; disabling falls back to the exact scan.
var _terminal_visibility_enabled := true
var _source_cells_profile := 0
var _terminal_vis_queries := 0
var _terminal_vis_clear := 0
var _terminal_vis_blocked := 0
var _terminal_vis_unknown := 0

## Experimental switches; helpers are regenerated from the current immutable graph.


func configure_source_visibility(cells: bool, blocker: bool, divisions: int = 1) -> void:
	_source_cells_enabled = cells
	_source_blocker_enabled = blocker
	_source_cell_divisions = clampi(divisions, 1, 4)
	_source_cache.clear()
	_source_order.clear()
	_source_cells = null
	_source_blocker = null
	_source_cells_profile = 0
	if not _point_graph.is_empty():
		_prepare_source_visibility(_point_graph)


func _prepare_source_visibility(graph: Dictionary) -> void:
	_source_cells = null
	_source_blocker = null
	_source_cells_profile = 0
	_source_vis_clear = 0
	_source_vis_blocked = 0
	_source_vis_fallback = 0
	# The terminal certificate lives in the same table, so its counters restart
	# with the table identity.  Results already cached per goal stay exact.
	_terminal_vis_queries = 0
	_terminal_vis_clear = 0
	_terminal_vis_blocked = 0
	_terminal_vis_unknown = 0
	if _source_cells_enabled:
		_source_cells = CellVisibility.new()
		_source_cells.configure(_width, _height, graph["vertices"], graph["clear_rects"], _source_cell_divisions)
		_source_cells_profile = TerrainGraph._graph_profile(graph)
	if _source_blocker_enabled:
		_source_blocker = BlockerVisibility.new()
		_source_blocker.configure(_width, _height, graph["vertices"], graph["clear_rects"])


func source_visibility_stats() -> Dictionary:
	return {
		"cells_enabled": _source_cells_enabled, "blocker_enabled": _source_blocker_enabled,
		"divisions": _source_cell_divisions,
		"proven_clear_queries": _source_vis_clear, "proven_blocked_queries": _source_vis_blocked,
		"fallback_queries": _source_vis_fallback,
		"cells": _source_cells.stats() if _source_cells != null else {},
		"blocker": _source_blocker.stats() if _source_blocker != null else {}
	}


func configure_terminal_visibility(enabled: bool) -> void:
	_terminal_visibility_enabled = enabled


func terminal_visibility_stats() -> Dictionary:
	var bytes_reused := 0
	if _source_cells != null:
		bytes_reused = _source_cells.states.size()
	return {
		"enabled": _terminal_visibility_enabled,
		"table_available": _source_cells != null,
		"queries": _terminal_vis_queries,
		"certified_clear": _terminal_vis_clear,
		"certified_blocked": _terminal_vis_blocked,
		"unknown_fallback": _terminal_vis_unknown,
		"bytes_reused": bytes_reused
	}


const TerrainGraph := preload("res://scripts/battle_core/point_circle/terrain_graph.gd")
const TerrainSolver := preload("res://scripts/battle_core/point_circle/terrain_solver.gd")
const GlobalCandidates := preload("res://scripts/battle_core/point_circle/global_v3/global_candidates.gd")

const Geometry := preload("res://scripts/battle_core/point_circle/geometry.gd")
## Shared, root-owned hurt-shape helpers.  Terrain never re-implements the
## circle/rect attack reach, edge distance or half extents.
const HurtGeometry := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const VisibilityRegion := preload("res://scripts/battle_core/point_circle/precompute_v2/visibility_region.gd")
const WallMerge := preload("res://scripts/battle_core/point_circle/precompute_v2/wall_merge.gd")
const MapCrossings := preload("res://scripts/contracts/map_crossings.gd")

const EPS := 1e-5
## The ONLY navigation profile.  body_size is display/hurt data, never clearance.
const POINT_BODY := Vector2.ZERO
## Axis coordinates closer than this are merged in the compressed arrangement.
const COORD_EPS := 1e-6
const ON_PATH_EPSILON := 1e-4
const INF_FLOAT := 1e300
## Floyd is exact but O(V^3); larger graphs use repeated dense Dijkstra.
const FLOYD_VERTEX_LIMIT := 240
## Bounded source snapshot cache (exact source position, point profile).
## Cleared by begin_query_batch(); the bound only matters for callers without
## batches.
const SOURCE_CACHE_LIMIT := 128
## Bounded target-state cache (exact target geometry + effective reach).
## Insertion-order FIFO eviction; entries are kept across frames.
const TARGET_CACHE_LIMIT := 512
## Conservative numeric margin for every bound/cap comparison.  A cap only
## ever prunes a candidate whose exact lower bound is STRICTLY beyond
## cap + BOUND_SLACK, so epsilon/tangent boundary cases stay exact.
const BOUND_SLACK := 1e-4
## Upward pad applied to a validated warm witness length.  Chain measurement
## and geometry tolerances must never make the hint an under-estimate, so the
## stored bound is only ever relaxed.
const WITNESS_PAD := 1e-4
## Bounded warm witness cache (stable unit+target ids, point body, effective
## reach, target shape + hurt radius -> first/last graph vertex + endpoint).
## Never stores path arrays.
const WITNESS_CACHE_LIMIT := 512
## cache_p2: bounded stable-id -> int token registry for the witness cache.
## UNIT_TOKEN_LIMIT caps live ids (FIFO); UNIT_TOKEN_MAX caps total assignments.
## Reaching it drops the registry AND the witness cache together, so a fresh
## token can never alias an entry that survived a reset.
const UNIT_TOKEN_LIMIT := 4096
const UNIT_TOKEN_MAX := 1048576

var _width := 0
var _height := 0
var _terrain: Array[String] = []
var _wall_cells: Array[Vector2i] = []
var _has_walls := false
var _wall_rects: Array[Rect2] = []

## body-size key -> prepared graph dictionary
var _graphs: Dictionary = {}
var _prepared_keys: Dictionary = {}
var _lazy_prepare_count := 0
var _prepare_calls := 0
var _last_prepare_ms := 0.0
## Sizes the caller asked for in prepare_navigation; recorded only to make the
## deliberate point-profile substitution visible in navigation_stats.
var _last_prepare_requested := 0

var _query_stats: Dictionary = {}
var _last_attack_stats: Dictionary = {}
## target-state -> per-vertex best terminal distance/point.  Terminal geometry
## does not depend on the attacker, so all units querying one target in a tick
## share it.
var _terminal_cache: Dictionary = {}
## Global goal geometry, keyed by exact target state (position, half, shape,
## effective reach) and the point profile.
var _global_goals: Dictionary = {}
## FIFO insertion order for _global_goals; keeps the target-state cache bounded
## without the burst churn of a wholesale flush.
var _goal_order: Array = []
## Multi-source attachment snapshots (exact position + body) shared by every
## target queried in the current batch.
var _source_cache: Dictionary = {}
var _source_order: Array = []
## Warm witness cache and its FIFO order.  Keyed by stable unit+target ids and
## the exact body/range/target-shape profile; the target POSITION is validated
## at use time, never trusted from the key.
var _witness_cache: Dictionary = {}
var _witness_order: Array = []
## Static-graph profile generation; bumped by configure() so a witness from an
## older map can never validate.
var _map_generation := 0
## Witness of the most recent attack solve.  Empty when that solve was pruned,
## unreachable or not a distance solve; only exact solves store a witness.
var _last_route_witness: Dictionary = {}
## cache_p2: the single resolved POINT graph reference.  Queries used to format
## a %.17f ZERO body key and probe _graphs on every call; the reference is
## resolved once per build and returned directly afterwards.  _graphs keeps its
## single entry for navigation_stats/debug compatibility.
var _point_graph: Dictionary = {}
## cache_p2: monotonic geometry-profile serial.  Every static build stores its
## id in the graph and every witness stores the id it was measured on, so a
## rebuilt/reconfigured map can never validate an old witness.  It is an int,
## never a per-query formatted string.
var _profile_serial := 0
## cache_p2: typed target-goal cache.  _global_goals is keyed by an integer slot
## (so .size() is still the number of cached target states), _goal_index maps
## the exact typed state (center Vector2 -> half Vector2 -> reach float ->
## shape String) to that slot, and _goal_order is the FIFO eviction order.
var _goal_index: Dictionary = {}
var _goal_next_id := 0
## cache_p2: bounded stable-id -> int token registry for the witness cache.
## Tokens are never reused while the registry lives, so an evicted id can never
## alias an old witness; token 0 means "no usable id" (standalone fallback).
var _unit_tokens: Dictionary = {}
var _unit_token_order: Array = []
var _unit_token_next := 1


# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------



func configure(map: Dictionary) -> void:
	_point_index = null
	_point_index_profile = -1
	_source_cells = null
	_source_blocker = null
	_source_cells_profile = 0
	_source_vis_clear = 0
	_source_vis_blocked = 0
	_source_vis_fallback = 0
	_terminal_vis_queries = 0
	_terminal_vis_clear = 0
	_terminal_vis_blocked = 0
	_terminal_vis_unknown = 0
	_width = maxi(0, int(map.get("width", 0)))
	_height = maxi(0, int(map.get("height", 0)))
	_terrain.clear()
	var raw = map.get("terrain", null)
	if typeof(raw) == TYPE_ARRAY:
		var rows: Array = raw
		for row in rows:
			if typeof(row) == TYPE_STRING:
				_terrain.append(String(row))
			else:
				_terrain.append("")
	_wall_cells.clear()
	for y in range(mini(_terrain.size(), _height)):
		var line := _terrain[y]
		for x in range(mini(line.length(), _width)):
			if line[x] == "#":
				_wall_cells.append(Vector2i(x, y))
	# Overlapping cover seals INTERNAL seams without changing the blocked cell
	# union. Use the same rectangles for public clearance, graph construction,
	# point broadphase and source/terminal visibility cache proofs.
	_wall_rects = WallMerge.collision_cover(_terrain, _width, _height)
	# Explicit map.crossings bridges narrow their walkable deck corridor so
	# simulated paths stay on the painted planks rather than grazing railings.
	var bridge_rails := MapCrossings.bridge_guardrail_rects(map)
	if not bridge_rails.is_empty():
		_wall_rects.append_array(bridge_rails)
	_has_walls = not _wall_rects.is_empty()
	# Extend edge-touching walls OUTWARD only.  Strict-interior collision tests
	# otherwise mistake the shared wall/map face for a legal zero-width path.
	# Keep the un-clipped rectangles for all clearance tests and cache builds;
	# _build_graph clips only the contour arrangement to the map bounds.
	# Interior wall faces/corners and genuinely open map borders stay legal.
	for index in range(_wall_rects.size()):
		var wall: Rect2 = _wall_rects[index]
		var lo := wall.position
		var hi := wall.end
		if lo.x == 0.0: lo.x -= 1.0
		if lo.y == 0.0: lo.y -= 1.0
		if hi.x == float(_width): hi.x += 1.0
		if hi.y == float(_height): hi.y += 1.0
		_wall_rects[index] = Rect2(lo, hi - lo)
	_graphs.clear()
	_prepared_keys.clear()
	_lazy_prepare_count = 0
	_prepare_calls = 0
	_last_prepare_ms = 0.0
	_last_prepare_requested = 0
	_terminal_cache.clear()
	_global_goals.clear()
	_goal_index.clear()
	_goal_order.clear()
	_goal_next_id = 0
	_source_cache.clear()
	_source_order.clear()
	_map_generation += 1
	_point_graph = {}
	_witness_cache.clear()
	_witness_order.clear()
	_unit_tokens.clear()
	_unit_token_order.clear()
	_unit_token_next = 1
	_last_route_witness = {}
	_reset_query_stats()


func begin_query_batch() -> void:
	_source_cache.clear()
	_source_order.clear()


func _reset_query_stats() -> void:
	_query_stats = {
		"route_point_calls": 0,
		"route_attack_calls": 0,
		"distance_attack_calls": 0,
		"attack_path_builds": 0,
		"direct_route_hits": 0,
		"graph_route_hits": 0,
		"unreachable_routes": 0,
		"source_attach_cache_hits": 0,
		"source_array_builds": 0,
		"source_array_hits": 0,
		"target_array_builds": 0,
		"target_array_hits": 0,
		"target_terminal_builds": 0,
		"target_terminal_hits": 0,
		"candidates_generated": 0,
		"candidates_rejected_clearance": 0,
		"candidates_rejected_attack": 0,
		"candidates_rejected_unreachable": 0,
		"candidate_visibility_tests": 0,
		"visibility_region_queries": 0,
		"visibility_region_fallbacks": 0,
		"global_goal_builds": 0,
		"global_goal_cache_hits": 0,
		"global_anchor_cache_hits": 0,
		"global_anchor_builds": 0,
		"global_boundary_points": 0,
		"global_terminal_tests": 0,
		"global_segment_tests": 0,
		# v3 scheme-1 diagnostics: candidates whose already-proven common
		# clearance/attack predicates were skipped, and virtual batches built.
		"terminal_common_validation_skips": 0,
		"terminal_virtual_batches": 0,
		"upper_bound_calls": 0,
		"warm_hint_attempts": 0,
		"warm_hits": 0,
		"warm_rejects": 0,
		"warm_cache_writes": 0,
		"warm_unbounded_fallbacks": 0,
		"warm_anchor_prunes": 0,
		"bounded_attack_calls": 0,
		"bounded_prunes": 0,
		"bounded_anchor_prunes": 0,
		"cap_anchor_prunes": 0,
		"cap_source_prunes": 0,
		"cap_source_terminal_skips": 0,
		"cap_tie_fallbacks": 0,
		"cap_anchor_prefilter_skips": 0,
		"anchor_sort_items": 0,
		"cap_inf_results": 0
	}
	_last_attack_stats = {}
	# cache_p2 optimization counters (all pre-existing stats fields are kept).
	_query_stats["point_graph_ref_hits"] = 0
	_query_stats["point_graph_builds"] = 0
	_query_stats["goal_index_hits"] = 0
	_query_stats["goal_index_evictions"] = 0
	_query_stats["witness_state_rejects"] = 0
	_query_stats["witness_idless"] = 0
	_query_stats["witness_token_resets"] = 0


func prepare_navigation(body_sizes: Array) -> void:
	var started := Time.get_ticks_usec()
	_prepare_calls += 1
	_last_prepare_requested = body_sizes.size()
	var key := _body_key(POINT_BODY)
	if not _graphs.has(key):
		_graphs[key] = TerrainGraph._build_graph(self, POINT_BODY)
	if _point_graph.is_empty():
		_point_graph = _graphs[key]
	_prepared_keys[key] = true
	_last_prepare_ms = float(Time.get_ticks_usec() - started) / 1000.0


func _body_key(body_size: Vector2) -> String:
	return "%.17f,%.17f" % [body_size.x, body_size.y]


func _graph_for(_body_size: Vector2 = POINT_BODY) -> Dictionary:
	# cache_p2: return the resolved reference; the old path formatted a %.17f
	# ZERO body key and probed _graphs on every query.
	if not _point_graph.is_empty():
		_query_stats["point_graph_ref_hits"] = (
			int(_query_stats.get("point_graph_ref_hits", 0)) + 1
		)
		return _point_graph
	var key := _body_key(POINT_BODY)
	if _graphs.has(key):
		_point_graph = _graphs[key]
		_query_stats["point_graph_ref_hits"] = (
			int(_query_stats.get("point_graph_ref_hits", 0)) + 1
		)
		return _point_graph
	_lazy_prepare_count += 1
	var graph := TerrainGraph._build_graph(self, POINT_BODY)
	graph["lazy"] = true
	_graphs[key] = graph
	_point_graph = graph
	return graph


# ---------------------------------------------------------------------------
# Basic map queries


func kind_at(cell: Vector2i) -> String:
	if cell.x < 0 or cell.y < 0 or cell.x >= _width or cell.y >= _height:
		return "#"
	if cell.y >= _terrain.size():
		return "."
	var line := _terrain[cell.y]
	if cell.x >= line.length():
		return "."
	var kind: String = line[cell.x]
	return kind


func is_fixed(position: Vector2) -> bool:
	if not TerrainGraph._finite_vec(position) or _width <= 0 or _height <= 0:
		return false
	return kind_at(TerrainGraph._cell_of(position)) == "F"


func position_clear(position: Vector2, _body_size: Vector2 = POINT_BODY) -> bool:
	if not TerrainGraph._finite_vec(position) or _width <= 0 or _height <= 0:
		return false
	if not _inside_inset(position, POINT_BODY):
		return false
	if not _has_walls:
		return true
	for wall in _wall_rects:
		if TerrainGraph._point_inside_rect_strict(position, wall, EPS):
			return false
	return true


func segment_clear(a: Vector2, b: Vector2, _body_size: Vector2 = POINT_BODY) -> bool:
	if not TerrainGraph._finite_vec(a) or not TerrainGraph._finite_vec(b):
		return false
	if _width <= 0 or _height <= 0:
		return false
	if not _inside_inset(a, POINT_BODY) or not _inside_inset(b, POINT_BODY):
		return false
	if not _has_walls:
		return true
	for wall in _wall_rects:
		if TerrainGraph._segment_hits_rect_tolerance(a, b, wall):
			return false
	return true


# ---------------------------------------------------------------------------
# Attack predicate


func can_attack(unit: Dictionary, target: Dictionary) -> bool:
	var unit_position = unit.get("position", null)
	var target_position = target.get("position", null)
	if typeof(unit_position) != TYPE_VECTOR2 or typeof(target_position) != TYPE_VECTOR2:
		return false
	if not TerrainGraph._finite_vec(unit_position) or not TerrainGraph._finite_vec(target_position):
		return false
	return HurtGeometry.can_attack(unit, target)


func route_to_point(unit: Dictionary, destination: Vector2) -> Dictionary:
	_query_stats["route_point_calls"] = int(_query_stats["route_point_calls"]) + 1
	var raw_position = unit.get("position", null)
	if typeof(raw_position) != TYPE_VECTOR2 or not TerrainGraph._finite_vec(destination):
		return TerrainGraph._unreachable_result()
	var source: Vector2 = raw_position
	var graph := _graph_for()
	if not _point_clear_graph(source, graph) or not _point_clear_graph(destination, graph):
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return TerrainGraph._unreachable_result()
	if source.distance_to(destination) <= EPS:
		return TerrainGraph._reachable_result(0.0, TerrainGraph._typed_path([]))
	if TerrainGraph._fixed_of(unit) or TerrainGraph._move_speed_of(unit) <= 0.0:
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return TerrainGraph._unreachable_result()
	if TerrainGraph._segment_clear_in_graph(source, destination, graph):
		var direct_path := TerrainGraph._typed_path([])
		direct_path.append(destination)
		_query_stats["direct_route_hits"] = int(_query_stats["direct_route_hits"]) + 1
		return TerrainGraph._reachable_result(source.distance_to(destination), direct_path)

	var attach := _attach_source(graph, source)
	var best := INF
	var best_vertex := -1
	if bool(attach.get("any", false)):
		var vertices: Array = graph["vertices"]
		var attach_dist = attach["dist"]
		for index in range(vertices.size()):
			var travel := float(attach_dist[index])
			if not is_finite(travel):
				continue
			var vertex: Vector2 = vertices[index]
			var cost := travel + vertex.distance_to(destination)
			if cost >= best - 1e-9:
				continue
			if TerrainGraph._segment_clear_in_graph(vertex, destination, graph):
				best = cost
				best_vertex = index
	if best_vertex < 0:
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return TerrainGraph._unreachable_result()
	var path := TerrainGraph._path_to_vertex_route(graph, attach, best_vertex, destination, source)
	if path.is_empty():
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return TerrainGraph._unreachable_result()
	_query_stats["graph_route_hits"] = int(_query_stats["graph_route_hits"]) + 1
	return TerrainGraph._reachable_result(TerrainGraph._polyline_length(source, path), path)


## Shortest path to any position from which the exact attack predicate is true.
##


func route_to_attack(unit: Dictionary, target: Dictionary) -> Dictionary:
	_query_stats["route_attack_calls"] = int(_query_stats["route_attack_calls"]) + 1
	var result := TerrainSolver._solve_attack(self, unit, target, true)
	var result_path: Array = result.get("path", [])
	if not result_path.is_empty():
		_query_stats["attack_path_builds"] = int(_query_stats["attack_path_builds"]) + 1
	return result


## Exact shortest route distance to a position from which the attack predicate
## is true.  Returns 0 when the unit can already attack, INF when no attack
## route exists, and the finite shortest route length otherwise.  This shares
## the complete global attack search with route_to_attack but never allocates
## or reconstructs a path.
##


func distance_to_attack(unit: Dictionary, target: Dictionary) -> float:
	_query_stats["distance_attack_calls"] = int(_query_stats["distance_attack_calls"]) + 1
	_last_route_witness = {}
	var hint := TerrainSolver._warm_upper_bound(self, unit, target)
	var prune_guard := int(_query_stats["cap_anchor_prunes"])
	var distance := float(TerrainSolver._solve_attack(self, unit, target, false, hint).get("distance", INF))
	TerrainSolver._track_cap_prunes(self, prune_guard, is_finite(hint))
	if is_finite(hint) and not is_finite(distance):
		# The warm cap could not prove an exact answer: fall back to the
		# unbounded solve so the standalone contract is preserved.
		_query_stats["warm_unbounded_fallbacks"] = int(_query_stats["warm_unbounded_fallbacks"]) + 1
		prune_guard = int(_query_stats["cap_anchor_prunes"])
		distance = float(TerrainSolver._solve_attack(self, unit, target, false, -1.0).get("distance", INF))
		TerrainSolver._track_cap_prunes(self, prune_guard, false)
	if is_finite(distance):
		TerrainSolver._store_witness(self, unit, target)
	return distance


func distance_to_attack_bounded(
	unit: Dictionary, target: Dictionary, max_distance: float
) -> float:
	_query_stats["bounded_attack_calls"] = int(_query_stats["bounded_attack_calls"]) + 1
	_last_route_witness = {}
	var limit := INF
	if is_finite(max_distance):
		limit = maxf(max_distance, 0.0)
	var hint := TerrainSolver._warm_upper_bound(self, unit, target)
	var cap := limit
	var warm_cap := false
	if is_finite(hint) and (not is_finite(limit) or hint < limit):
		cap = hint
		warm_cap = true
	var prune_guard := int(_query_stats["cap_anchor_prunes"])
	var distance := float(TerrainSolver._solve_attack(self, unit, target, false, cap).get("distance", INF))
	TerrainSolver._track_cap_prunes(self, prune_guard, warm_cap)
	if not is_finite(distance) and warm_cap and is_finite(limit):
		# The hint cap only proves "beyond the hint"; ask again with the
		# caller's limit so a competitive route is never lost.
		prune_guard = int(_query_stats["cap_anchor_prunes"])
		distance = float(TerrainSolver._solve_attack(self, unit, target, false, limit).get("distance", INF))
		TerrainSolver._track_cap_prunes(self, prune_guard, false)
	if is_finite(distance):
		TerrainSolver._store_witness(self, unit, target)
		return distance
	if is_finite(limit):
		_query_stats["bounded_prunes"] = int(_query_stats["bounded_prunes"]) + 1
		return INF
	if warm_cap:
		# No external limit: behave exactly like the unbounded query.
		_query_stats["warm_unbounded_fallbacks"] = int(_query_stats["warm_unbounded_fallbacks"]) + 1
		distance = float(TerrainSolver._solve_attack(self, unit, target, false, -1.0).get("distance", INF))
		if is_finite(distance):
			TerrainSolver._store_witness(self, unit, target)
	return distance


func attack_route_upper_bound(unit: Dictionary, target: Dictionary) -> float:
	_query_stats["upper_bound_calls"] = int(_query_stats["upper_bound_calls"]) + 1
	if can_attack(unit, target):
		return 0.0
	return TerrainSolver._warm_upper_bound(self, unit, target)


func _new_profile_id() -> int:
	_profile_serial += 1
	return _profile_serial


func advance(position: Vector2, path: Array, distance: float) -> Vector2:
	if path.is_empty() or not TerrainGraph._finite_vec(position):
		return position
	if not is_finite(distance) or distance <= 0.0:
		return position
	var start := 0
	for index in range(path.size() - 1):
		if typeof(path[index]) != TYPE_VECTOR2 or typeof(path[index + 1]) != TYPE_VECTOR2:
			continue
		var segment_start: Vector2 = path[index]
		var segment_end: Vector2 = path[index + 1]
		if _point_on_segment(position, segment_start, segment_end):
			start = index + 1
			break
	var current := position
	var remaining := distance
	for index in range(start, path.size()):
		var raw = path[index]
		if typeof(raw) != TYPE_VECTOR2:
			continue
		var point: Vector2 = raw
		if not TerrainGraph._finite_vec(point):
			continue
		var delta := point - current
		var segment_length := delta.length()
		if segment_length <= EPS:
			current = point
			continue
		if remaining >= segment_length - EPS:
			remaining -= segment_length
			current = point
			if remaining <= EPS:
				return current
		else:
			return current + delta / segment_length * remaining
	return current


func _point_on_segment(point: Vector2, a: Vector2, b: Vector2) -> bool:
	var delta := b - a
	var length_sq := delta.length_squared()
	if length_sq <= EPS * EPS:
		return point.distance_to(a) <= ON_PATH_EPSILON
	var t := (point - a).dot(delta) / length_sq
	if t < -ON_PATH_EPSILON or t > 1.0 + ON_PATH_EPSILON:
		return false
	var closest := a + delta * clampf(t, 0.0, 1.0)
	return point.distance_to(closest) <= ON_PATH_EPSILON


# ---------------------------------------------------------------------------
# Static graph construction


func _attach_source(graph: Dictionary, source: Vector2) -> Dictionary:
	# cache_p2: exact typed key (Vector2 is the raw float32 source position).
	# The old key formatted the body and both coordinates with %.17f per call.
	var key: Vector2 = source
	if _source_cache.has(key):
		_query_stats["source_attach_cache_hits"] = int(_query_stats["source_attach_cache_hits"]) + 1
		_query_stats["source_array_hits"] = int(_query_stats["source_array_hits"]) + 1
		return _source_cache[key]
	var vertices: Array = graph["vertices"]
	var count := vertices.size()
	var direct_dist: PackedFloat64Array
	var direct_first: PackedInt32Array
	var any := false
	# v26: visible starts recorded in ascending vertex-index order during the
	# visibility pass, so the APSP outer loop never scans blocked vertices.
	var starts: Array[int] = []
	var cell_row: int = _source_cells.row_offset(source) if _source_cells != null else -1
	var blocker_row: int = _source_blocker.row_offset(source) if _source_blocker != null else -1
	var cell_states: PackedByteArray = _source_cells.states if cell_row >= 0 else PackedByteArray()
	var result: Dictionary
	if blocker_row >= 0 and is_same(graph, _point_graph):
		var batch: Dictionary = _source_blocker.attach_batch(source, blocker_row, cell_states, cell_row)
		direct_dist = batch["dist"]
		direct_first = batch["first"]
		any = batch["any"]
		starts = batch["starts"]
		_source_vis_clear += int(batch["proven_clear"])
		_source_vis_blocked += int(batch["proven_blocked"])
		_source_vis_fallback += int(batch["fallback"])
		result = {"dist":direct_dist,"first":direct_first,"any":any}
	else:
		var legacy_dist := PackedFloat64Array()
		legacy_dist.resize(count)
		legacy_dist.fill(INF)
		var legacy_first := PackedInt32Array()
		legacy_first.resize(count)
		legacy_first.fill(-1)
		var legacy_any := false
		var legacy_starts: Array[int] = []
		var proven_clear := 0
		var proven_blocked := 0
		var fallback := 0
		for index in range(count):
			var vertex: Vector2 = vertices[index]
			var state := int(cell_states[cell_row + index]) if cell_row >= 0 else 0
			if state == 2:
				proven_blocked += 1
				continue
			var visible := state == 1
			if visible:
				proven_clear += 1
			else:
				fallback += 1
				visible = _source_blocker.clear(source, index, blocker_row) if blocker_row >= 0 else TerrainGraph._segment_clear_in_graph(source, vertex, graph)
			if visible:
				legacy_dist[index] = source.distance_to(vertex)
				legacy_first[index] = index
				legacy_any = true
				legacy_starts.append(index)
		starts = legacy_starts
		_source_vis_clear += proven_clear
		_source_vis_blocked += proven_blocked
		_source_vis_fallback += fallback
		result = {"dist": legacy_dist, "first": legacy_first, "any": legacy_any}
		direct_dist = legacy_dist
		direct_first = legacy_first
		any = legacy_any
	if any:
		var apsp: Array = graph["apsp_dist"]
		var final_dist := PackedFloat64Array()
		final_dist.resize(count)
		final_dist.fill(INF)
		var final_first := PackedInt32Array()
		final_first.resize(count)
		final_first.fill(-1)
		for start in starts:
			var start_distance: float = direct_dist[start]
			if not is_finite(start_distance):
				continue
			var row: PackedFloat64Array = apsp[start]
			for target in range(count):
				var candidate := start_distance + row[target]
				if candidate < final_dist[target] - 1e-12:
					final_dist[target] = candidate
					final_first[target] = start
		result["dist"] = final_dist
		result["first"] = final_first
	graph["last_source_key"] = key
	graph["last_attach"] = result
	_source_cache[key] = result
	_source_order.append(key)
	while _source_order.size() > SOURCE_CACHE_LIMIT:
		var oldest = _source_order.pop_front()
		_source_cache.erase(oldest)
	_query_stats["source_array_builds"] = int(_query_stats["source_array_builds"]) + 1
	return result


func _point_clear_graph(point: Vector2, graph: Dictionary) -> bool:
	if not TerrainGraph._finite_vec(point):
		return false
	var bounds: Rect2 = graph["bounds"]
	if not TerrainGraph._inside_rect_tolerance(point, bounds):
		return false
	# W1: the index is a pure broadphase.  A missing/mismatched index, or a
	# point outside the indexed map (including the EPS border), uses the
	# original full scan below.  Every candidate is still tested by the original
	# exact predicate, in the original rectangle order.
	if (
		_point_index_enabled
		and _point_index != null
		and is_same(graph, _point_graph)
		and _point_index_profile == TerrainGraph._graph_profile(graph)
	):
		var rects: Array = graph["inflated_rects"]
		var span: Vector2i = _point_index.cell_span(point)
		if span.x >= 0:
			var cursor: int = span.x
			while cursor < span.y:
				var rect: Rect2 = rects[_point_index.item_index(cursor)]
				if TerrainGraph._point_inside_rect_strict(point, rect, EPS):
					return false
				cursor += 1
			return true
	return TerrainGraph._point_clear_inflated(point, graph["inflated_rects"])


func _terminal_anchor_ready(anchor: Vector2, graph: Dictionary, vertex_index: int) -> bool:
	if not _terminal_visibility_enabled or _source_cells == null or vertex_index < 0:
		return false
	if not is_same(graph, _point_graph) or int(graph.get("profile_id", 0)) != _source_cells_profile:
		return false
	var raw_vertices = graph.get("vertices", null)
	if typeof(raw_vertices) != TYPE_ARRAY:
		return false
	var vertices: Array = raw_vertices
	if vertex_index >= vertices.size():
		return false
	var raw_anchor = vertices[vertex_index]
	if typeof(raw_anchor) != TYPE_VECTOR2 or anchor != raw_anchor:
		return false
	return TerrainGraph._finite_vec(anchor) and TerrainGraph._inside_rect_tolerance(anchor, graph["bounds"])


func _terminal_segment_clear(
	anchor: Vector2, point: Vector2, graph: Dictionary, vertex_index: int
) -> bool:
	if not _terminal_anchor_ready(anchor, graph, vertex_index):
		return TerrainGraph._segment_clear_in_graph(anchor, point, graph)
	if not TerrainGraph._finite_vec(point) or not TerrainGraph._inside_rect_tolerance(point, graph["bounds"]):
		return TerrainGraph._segment_clear_in_graph(anchor, point, graph)
	return _terminal_ready_point_clear(anchor, point, graph, vertex_index)


func _terminal_ready_point_clear(
	anchor: Vector2, point: Vector2, graph: Dictionary, vertex_index: int
) -> bool:
	var row: int = _source_cells.row_offset(point)
	if row < 0:
		return TerrainGraph._segment_clear_in_graph(anchor, point, graph)
	var states: PackedByteArray = _source_cells.states
	var offset := row + vertex_index
	if offset >= states.size():
		return TerrainGraph._segment_clear_in_graph(anchor, point, graph)
	_terminal_vis_queries += 1
	var state := int(states[offset])
	if state == 1:
		_terminal_vis_clear += 1
		return true
	if state == 2:
		_terminal_vis_blocked += 1
		return false
	_terminal_vis_unknown += 1
	return TerrainGraph._segment_clear_in_graph(anchor, point, graph)


func _inside_inset(point: Vector2, half: Vector2) -> bool:
	if point.x < half.x - EPS or point.y < half.y - EPS:
		return false
	if point.x > float(_width) - half.x + EPS:
		return false
	if point.y > float(_height) - half.y + EPS:
		return false
	return true


# ---------------------------------------------------------------------------
# Unit dictionary helpers


func debug_graph(_body_size: Vector2 = POINT_BODY) -> Dictionary:
	var graph := _graph_for()
	var vertices: Array = []
	for raw in graph["vertices"]:
		vertices.append(raw)
	var edges: Array = []
	for raw in graph["edges"]:
		var pair: Array = raw
		if pair.size() >= 2:
			edges.append([pair[0], pair[1]])
	var inflated: Array = []
	for raw in graph["inflated_rects"]:
		inflated.append(raw)
	var bounds: Rect2 = graph["bounds"]
	return {
		"vertices": vertices,
		"edges": edges,
		"inflated_rects": inflated,
		"bounds": bounds
	}


func navigation_stats() -> Dictionary:
	var bodies: Array = []
	for key in _graphs:
		var graph: Dictionary = _graphs[key]
		bodies.append({
			"body_size": graph["body_size"],
			"bounds": graph["bounds"],
			"vertices": (graph["vertices"] as Array).size(),
			"contour_edges": int(graph["contour_edges"]),
			"visibility_edges": int(graph["visibility_edges"]),
			"components": int(graph["component_count"]),
			"components_skipped": int(graph["components_skipped"]),
			"segment_tests": int(graph["segment_tests"]),
			"apsp_method": String(graph["method"]),
			"edge_density": float(graph["density"]),
			"prep_ms": float(graph["prep_ms"]),
			"lazy": bool(graph["lazy"]),
			"prepared": _prepared_keys.has(key),
			"visibility_regions": graph.get("visibility_region_stats", {})
		})
	return {
		"map": {
			"width": _width,
			"height": _height,
			"walls": _wall_cells.size(),
			"wall_rectangles": _wall_rects.size()
		},
		"profile": "point",
		"prepare_calls": _prepare_calls,
		"last_prepare_ms": _last_prepare_ms,
		"lazy_prepares": _lazy_prepare_count,
		"prepare_requested_sizes": _last_prepare_requested,
		"graphs": bodies,
		"queries": _query_stats.duplicate(true),
		"last_attack": _last_attack_stats.duplicate(true),
		"caches": {
			"source_snapshots": _source_cache.size(),
			"source_limit": SOURCE_CACHE_LIMIT,
			"target_states": _global_goals.size(),
			"target_limit": TARGET_CACHE_LIMIT,
			"witness_states": _witness_order.size(),
			"witness_limit": WITNESS_CACHE_LIMIT,
			"map_generation": _map_generation
		},
		"eps": EPS,
		"coord_eps": COORD_EPS
	}


func configure_point_index(enabled: bool) -> void:
	_point_index_enabled = enabled


func _prepare_point_index(graph: Dictionary) -> void:
	var index := PointIndex.new()
	index.build(graph["inflated_rects"], graph["bounds"], EPS)
	_point_index = index
	_point_index_profile = TerrainGraph._graph_profile(graph)


func point_index_stats() -> Dictionary:
	var stats: Dictionary = {}
	if _point_index != null:
		stats = _point_index.stats()
	stats["enabled"] = _point_index_enabled
	stats["available"] = (
		_point_index != null
		and not _point_graph.is_empty()
		and _point_index_profile == TerrainGraph._graph_profile(_point_graph)
	)
	return stats


func debug_sort_candidates(infos: Array) -> Array:
	return TerrainSolver.debug_sort_candidates(infos)
