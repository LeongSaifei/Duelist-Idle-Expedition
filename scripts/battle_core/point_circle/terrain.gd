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
		_source_cells_profile = _graph_profile(graph)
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


## W2 switch.  When false every per-vertex terminal final-segment test runs the
## original _segment_clear_in_graph(anchor, point, graph) scan.  The switch does
## NOT invalidate cached per-goal terminal results: the certified result is the
## same value, so only the diagnostics counters can miss an already-cached
## terminal (tests must use fresh state or drop goal caches themselves).
func configure_terminal_visibility(enabled: bool) -> void:
	_terminal_visibility_enabled = enabled


## W2 counters, separate from every navigation query field.  "queries" counts
## candidate final-segment lookups that actually reached the tri-state table
## (all structural guards passed).  certified_clear/blocked are table hits 1/2;
## unknown_fallback is a 0 (unknown) entry that ran the original geometric
## scan.  bytes_reused is the byte size of the EXISTING table reused in place
## (0 when the helper is absent); no table is allocated.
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


## Start a new targeting batch (called once per _update_targets_and_movement).
## Source attachment snapshots from the previous tick are dropped; the exact
## target-state cache persists across frames.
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


## Warm the single POINT navigation profile.  `body_sizes` is accepted for
## API compatibility and DELIBERATELY ignored: display/hurt extents never
## inflate movement clearance, so one graph serves every unit.  Always called
## before the first step; a normal tick never reaches _graph_for's lazy branch.
func prepare_navigation(body_sizes: Array) -> void:
	var started := Time.get_ticks_usec()
	_prepare_calls += 1
	_last_prepare_requested = body_sizes.size()
	var key := _body_key(POINT_BODY)
	if not _graphs.has(key):
		_graphs[key] = _build_graph(POINT_BODY)
	if _point_graph.is_empty():
		_point_graph = _graphs[key]
	_prepared_keys[key] = true
	_last_prepare_ms = float(Time.get_ticks_usec() - started) / 1000.0


func _body_key(body_size: Vector2) -> String:
	return "%.17f,%.17f" % [body_size.x, body_size.y]


## The point graph.  The old body-size argument is kept only so internal call
## sites stay explicit; it is never used as movement clearance.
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
	var graph := _build_graph(POINT_BODY)
	graph["lazy"] = true
	_graphs[key] = graph
	_point_graph = graph
	return graph


# ---------------------------------------------------------------------------
# Basic map queries
# ---------------------------------------------------------------------------

## Cell kind; out of bounds is "#", a missing/short terrain row is ".".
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


## Fixed ranged station.  'F' is the only fixed-platform marker; CONTRACT.md
## corrected the earlier '+' wording as a typo, so no alias is accepted here.
func is_fixed(position: Vector2) -> bool:
	if not _finite_vec(position) or _width <= 0 or _height <= 0:
		return false
	return kind_at(_cell_of(position)) == "F"


## The moving CENTER can stand exactly at `position`: inside the closed map
## rect and outside every effective wall interior. Open border touching is legal.
## `body_size` is accepted for API compatibility and IGNORED -- display and
## hurt extents may overlap walls (point_circle_v1 contract).
func position_clear(position: Vector2, _body_size: Vector2 = POINT_BODY) -> bool:
	if not _finite_vec(position) or _width <= 0 or _height <= 0:
		return false
	if not _inside_inset(position, POINT_BODY):
		return false
	if not _has_walls:
		return true
	for wall in _wall_rects:
		if _point_inside_rect_strict(position, wall, EPS):
			return false
	return true


## Swept point clearance: exposed wall faces/corners and OPEN map borders
## stay touchable; internal wall seams are blocked.  `body_size` is accepted for API compatibility and IGNORED.
func segment_clear(a: Vector2, b: Vector2, _body_size: Vector2 = POINT_BODY) -> bool:
	if not _finite_vec(a) or not _finite_vec(b):
		return false
	if _width <= 0 or _height <= 0:
		return false
	if not _inside_inset(a, POINT_BODY) or not _inside_inset(b, POINT_BODY):
		return false
	if not _has_walls:
		return true
	for wall in _wall_rects:
		if _segment_hits_rect_tolerance(a, b, wall):
			return false
	return true


# ---------------------------------------------------------------------------
# Attack predicate
# ---------------------------------------------------------------------------

## Exact hurt-shape predicate, delegated to the shared helper so terrain and
## simulation can never disagree.  Circle target: center distance <= range +
## hurt_radius (radius added exactly once).  Rect target: center-to-box
## distance <= range.  Terrain never blocks LOS, for melee or ranged.
func can_attack(unit: Dictionary, target: Dictionary) -> bool:
	var unit_position = unit.get("position", null)
	var target_position = target.get("position", null)
	if typeof(unit_position) != TYPE_VECTOR2 or typeof(target_position) != TYPE_VECTOR2:
		return false
	if not _finite_vec(unit_position) or not _finite_vec(target_position):
		return false
	return HurtGeometry.can_attack(unit, target)


## Positional twin of can_attack.  `attack_range` is the EFFECTIVE reach
## (already including a circle target's hurt radius) and `target_half` is ZERO
## for a circle, so the box distance degenerates to the center distance.
func _can_attack_at(point: Vector2, target_position: Vector2, target_half: Vector2, attack_range: float) -> bool:
	if not _finite_vec(point):
		return false
	var limit := maxf(attack_range, 0.0) + EPS
	return Geometry.point_box_distance_sq(point, target_position, target_half) <= limit * limit


## Point on the attack-goal boundary nearest to `source`, or null when the
## source is already inside the goal (can_attack would already be true).
## The goal is the target box expanded by a disk of radius `attack_range`; a
## circle target has half ZERO, so this is exactly the projection onto the
## closed disk of radius range + hurt_radius.
func _nearest_goal_point(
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
# ---------------------------------------------------------------------------

## Shortest clear path to an arbitrary standable point.
## Returns {reachable, distance, path}; path excludes the source and includes
## the destination.  Unreachable is {false, INF, []}.
func route_to_point(unit: Dictionary, destination: Vector2) -> Dictionary:
	_query_stats["route_point_calls"] = int(_query_stats["route_point_calls"]) + 1
	var raw_position = unit.get("position", null)
	if typeof(raw_position) != TYPE_VECTOR2 or not _finite_vec(destination):
		return _unreachable_result()
	var source: Vector2 = raw_position
	var graph := _graph_for()
	if not _point_clear_graph(source, graph) or not _point_clear_graph(destination, graph):
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return _unreachable_result()
	if source.distance_to(destination) <= EPS:
		return _reachable_result(0.0, _typed_path([]))
	if _fixed_of(unit) or _move_speed_of(unit) <= 0.0:
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return _unreachable_result()
	if _segment_clear_in_graph(source, destination, graph):
		var direct_path := _typed_path([])
		direct_path.append(destination)
		_query_stats["direct_route_hits"] = int(_query_stats["direct_route_hits"]) + 1
		return _reachable_result(source.distance_to(destination), direct_path)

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
			if _segment_clear_in_graph(vertex, destination, graph):
				best = cost
				best_vertex = index
	if best_vertex < 0:
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return _unreachable_result()
	var path := _path_to_vertex_route(graph, attach, best_vertex, destination, source)
	if path.is_empty():
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		return _unreachable_result()
	_query_stats["graph_route_hits"] = int(_query_stats["graph_route_hits"]) + 1
	return _reachable_result(_polyline_length(source, path), path)


## Shortest path to any position from which the exact attack predicate is true.
##
## The terminal candidates come from geometry.gd's finite analytic set.  S2
## then filters clearance, the exact center->target-AABB predicate, and
## final-approach visibility, and minimizes the real path length.  If the unit
## already attacks, the answer is distance 0 and an empty path.  Fixed /
## zero-speed units only get that zero-distance answer.
func route_to_attack(unit: Dictionary, target: Dictionary) -> Dictionary:
	_query_stats["route_attack_calls"] = int(_query_stats["route_attack_calls"]) + 1
	var result := _solve_attack(unit, target, true)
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
## The warm witness (when the caller supplies stable ids) is ONLY a pruning
## cap: a solve the cap cannot prove exact is re-run without it, so the answer
## is bit-identical to the standalone baseline query.
func distance_to_attack(unit: Dictionary, target: Dictionary) -> float:
	_query_stats["distance_attack_calls"] = int(_query_stats["distance_attack_calls"]) + 1
	_last_route_witness = {}
	var hint := _warm_upper_bound(unit, target)
	var prune_guard := int(_query_stats["cap_anchor_prunes"])
	var distance := float(_solve_attack(unit, target, false, hint).get("distance", INF))
	_track_cap_prunes(prune_guard, is_finite(hint))
	if is_finite(hint) and not is_finite(distance):
		# The warm cap could not prove an exact answer: fall back to the
		# unbounded solve so the standalone contract is preserved.
		_query_stats["warm_unbounded_fallbacks"] = int(_query_stats["warm_unbounded_fallbacks"]) + 1
		prune_guard = int(_query_stats["cap_anchor_prunes"])
		distance = float(_solve_attack(unit, target, false, -1.0).get("distance", INF))
		_track_cap_prunes(prune_guard, false)
	if is_finite(distance):
		_store_witness(unit, target)
	return distance


## Bounded exact query.  A finite answer is the EXACT unchanged baseline
## distance (never the warm upper bound).  INF is returned only for an
## unreachable target or when the solve proves every attack route is further
## than max_distance + BOUND_SLACK; max_distance == INF behaves unbounded.
func distance_to_attack_bounded(
	unit: Dictionary, target: Dictionary, max_distance: float
) -> float:
	_query_stats["bounded_attack_calls"] = int(_query_stats["bounded_attack_calls"]) + 1
	_last_route_witness = {}
	var limit := INF
	if is_finite(max_distance):
		limit = maxf(max_distance, 0.0)
	var hint := _warm_upper_bound(unit, target)
	var cap := limit
	var warm_cap := false
	if is_finite(hint) and (not is_finite(limit) or hint < limit):
		cap = hint
		warm_cap = true
	var prune_guard := int(_query_stats["cap_anchor_prunes"])
	var distance := float(_solve_attack(unit, target, false, cap).get("distance", INF))
	_track_cap_prunes(prune_guard, warm_cap)
	if not is_finite(distance) and warm_cap and is_finite(limit):
		# The hint cap only proves "beyond the hint"; ask again with the
		# caller's limit so a competitive route is never lost.
		prune_guard = int(_query_stats["cap_anchor_prunes"])
		distance = float(_solve_attack(unit, target, false, limit).get("distance", INF))
		_track_cap_prunes(prune_guard, false)
	if is_finite(distance):
		_store_witness(unit, target)
		return distance
	if is_finite(limit):
		_query_stats["bounded_prunes"] = int(_query_stats["bounded_prunes"]) + 1
		return INF
	if warm_cap:
		# No external limit: behave exactly like the unbounded query.
		_query_stats["warm_unbounded_fallbacks"] = int(_query_stats["warm_unbounded_fallbacks"]) + 1
		distance = float(_solve_attack(unit, target, false, -1.0).get("distance", INF))
		if is_finite(distance):
			_store_witness(unit, target)
	return distance


## Validated CURRENT feasible route length through the cached witness chain, or
## INF when no witness is available.  The endpoint is re-validated against the
## current source/target geometry (the enemy may have moved across a wall since
## the witness was stored); a failed validation yields no hint, never a guess.
func attack_route_upper_bound(unit: Dictionary, target: Dictionary) -> float:
	_query_stats["upper_bound_calls"] = int(_query_stats["upper_bound_calls"]) + 1
	if can_attack(unit, target):
		return 0.0
	return _warm_upper_bound(unit, target)


## ---------------------------------------------------------------------------
## Warm witness cache (validated feasible upper bound; pruning cap only)
## ---------------------------------------------------------------------------

## cache_p2: typed witness slot [unit_token, target_token], empty when either
## side has no usable id (which keeps the plain standalone fallback).  Ids are
## canonicalised exactly like _stable_id did, but through a BOUNDED int-token
## registry instead of a per-query "%.17f"-formatted key string.  The key is
## deliberately NOT trusted as evidence of geometry freshness: every lookup
## compares the stored state snapshot (_witness_state_matches) and re-measures
## the cached chain against the live dictionaries, so moved units, direct
## dictionary mutation, reused ids and reconfigured maps can never reuse a
## stale bound.
func _witness_key(unit: Dictionary, target: Dictionary) -> Array:
	var unit_token := _unit_token(unit)
	if unit_token <= 0:
		return []
	var target_token := _unit_token(target)
	if target_token <= 0:
		return []
	return [unit_token, target_token]


## cache_p2: bounded stable-id token.  The same id keeps the same token until it
## is FIFO-evicted or the registry is reset; a reset drops the witness cache
## first, so tokens are never reused against live entries.
func _unit_token(unit: Dictionary) -> int:
	var id := _stable_id(unit)
	if id.is_empty():
		return 0
	var existing := int(_unit_tokens.get(id, 0))
	if existing > 0:
		return existing
	if _unit_token_next >= UNIT_TOKEN_MAX:
		_unit_tokens.clear()
		_unit_token_order.clear()
		_unit_token_next = 1
		_witness_cache.clear()
		_witness_order.clear()
		_query_stats["witness_token_resets"] = (
			int(_query_stats.get("witness_token_resets", 0)) + 1
		)
	var token := _unit_token_next
	_unit_token_next += 1
	_unit_tokens[id] = token
	_unit_token_order.append(id)
	while _unit_token_order.size() > UNIT_TOKEN_LIMIT:
		_unit_tokens.erase(_unit_token_order.pop_front())
	return token


func _witness_slot(unit_token: int, target_token: int) -> Dictionary:
	var by_target = _witness_cache.get(unit_token, null)
	if typeof(by_target) != TYPE_DICTIONARY:
		return {}
	var entry = (by_target as Dictionary).get(target_token, null)
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


func _witness_store(unit_token: int, target_token: int, entry: Dictionary) -> void:
	var bucket: Dictionary = {}
	var existing = _witness_cache.get(unit_token, null)
	if typeof(existing) == TYPE_DICTIONARY:
		bucket = existing
	else:
		_witness_cache[unit_token] = bucket
	bucket[target_token] = entry


func _witness_drop(unit_token: int, target_token: int) -> void:
	var by_target = _witness_cache.get(unit_token, null)
	if typeof(by_target) != TYPE_DICTIONARY:
		return
	var bucket: Dictionary = by_target
	bucket.erase(target_token)
	if bucket.is_empty():
		_witness_cache.erase(unit_token)


## Exact comparison of the geometry snapshot stored with a witness against the
## CURRENT raw dictionaries.  Anything that can change the attack goal or the
## effective reach invalidates the witness: target half extents (rect size),
## hurt shape, hurt radius (also the body-size fallback of radius_of) and the
## effective reach (attacker range + a circle target's radius).  Position is
## intentionally absent: _validated_witness re-projects and re-measures the
## endpoint against the live positions instead of trusting a frame revision.
func _witness_state_matches(entry: Dictionary, unit: Dictionary, target: Dictionary) -> bool:
	if not entry.has("half") or typeof(entry["half"]) != TYPE_VECTOR2:
		return false
	if (entry["half"] as Vector2) != _half_of(target):
		return false
	if not entry.has("shape") or String(entry["shape"]) != _hurt_shape_of(target):
		return false
	if not entry.has("radius"):
		return false
	var stored_radius = entry["radius"]
	if typeof(stored_radius) != TYPE_FLOAT and typeof(stored_radius) != TYPE_INT:
		return false
	if float(stored_radius) != _hurt_radius_of(target):
		return false
	if not entry.has("reach"):
		return false
	var stored_reach = entry["reach"]
	if typeof(stored_reach) != TYPE_FLOAT and typeof(stored_reach) != TYPE_INT:
		return false
	return float(stored_reach) == _reach_of(unit, target)


## cache_p2: exact TYPED target-state key.  The old _terminal_key formatted the
## position, half extents and reach with %.17f on every query; the typed index
## below compares the same values exactly (Vector2 components are already the
## raw float32 data, doubles stay TYPE_FLOAT) and can therefore never alias a
## different state.  The state still contains the hurt SHAPE and the effective
## REACH: a radius change changes a circle's reach, and a shape change may keep
## the same reach while changing the goal.  The map/body profile is implicit:
## configure() clears this cache and only one point graph exists per map.
func _goal_index_get(center: Vector2, half: Vector2, reach: float, shape: String) -> int:
	var by_half = _goal_index.get(center, null)
	if typeof(by_half) != TYPE_DICTIONARY:
		return 0
	var by_reach = (by_half as Dictionary).get(half, null)
	if typeof(by_reach) != TYPE_DICTIONARY:
		return 0
	var by_shape = (by_reach as Dictionary).get(reach, null)
	if typeof(by_shape) != TYPE_DICTIONARY:
		return 0
	return int((by_shape as Dictionary).get(shape, 0))


func _goal_index_set(
	center: Vector2, half: Vector2, reach: float, shape: String, slot: int
) -> void:
	var by_half: Dictionary = {}
	var existing_half = _goal_index.get(center, null)
	if typeof(existing_half) == TYPE_DICTIONARY:
		by_half = existing_half
	else:
		_goal_index[center] = by_half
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


func _goal_index_erase(center: Vector2, half: Vector2, reach: float, shape: String) -> void:
	var by_half = _goal_index.get(center, null)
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
		_goal_index.erase(center)


func _stable_id(unit: Dictionary) -> String:
	if not unit.has("id"):
		return ""
	var raw = unit["id"]
	if typeof(raw) == TYPE_STRING:
		return String(raw)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return String(raw)
	return ""


## cache_p2: the geometry profile is an integer id computed ONCE when the
## static graph is built (see _build_graph).  It replaced a per-lookup
## "%.17f|map|vertices" string build; every rebuild gets a fresh id and
## configure() drops every witness, so this id IS the exact profile.
func _graph_profile(graph: Dictionary) -> int:
	return int(graph.get("profile_id", 0))


func _new_profile_id() -> int:
	_profile_serial += 1
	return _profile_serial


## Look up and validate the warm witness.  Counters: attempts for a lookup with
## ids, hits for a validated bound, rejects for a stored but stale entry.  A
## lookup whose CURRENT raw geometry differs from the stored snapshot is
## rejected before any chain walking (cache_p2 witness_state_rejects).
func _warm_upper_bound(unit: Dictionary, target: Dictionary) -> float:
	return INF


func _validated_witness(entry: Dictionary, unit: Dictionary, target: Dictionary) -> float:
	if can_attack(unit, target):
		return INF
	var raw_position = unit.get("position", null)
	var raw_target_position = target.get("position", null)
	if typeof(raw_position) != TYPE_VECTOR2 or typeof(raw_target_position) != TYPE_VECTOR2:
		return INF
	var source: Vector2 = raw_position
	var center: Vector2 = raw_target_position
	if not _finite_vec(source) or not _finite_vec(center):
		return INF
	if _fixed_of(unit) or _move_speed_of(unit) <= 0.0:
		return INF
	var graph := _graph_for()
	if int(entry.get("profile", 0)) != _graph_profile(graph):
		return INF
	var half := _half_of(target)
	var reach := _reach_of(unit, target)
	var point: Vector2 = entry.get("point", Vector2.ZERO)
	if not _finite_vec(point):
		return INF
	var last := int(entry.get("last", -1))
	if last < 0:
		# Direct witness: the endpoint itself is the whole route.
		if not _endpoint_feasible(point, source, center, half, reach, graph):
			return INF
		return _padded_bound(source.distance_to(point))
	var vertices: Array = graph["vertices"]
	var count := vertices.size()
	var first := int(entry.get("first", -1))
	if first < 0 or first >= count or last >= count:
		return INF
	var anchor: Vector2 = vertices[last]
	var endpoint := point
	if not _endpoint_feasible(endpoint, anchor, center, half, reach, graph):
		# The target moved: re-project the cached last corner onto the CURRENT
		# attack goal instead of trusting the old endpoint.
		var projected = _nearest_goal_point(anchor, center, half, reach)
		if typeof(projected) == TYPE_VECTOR2:
			endpoint = projected
		else:
			# The cached corner is already inside the current attack goal.
			endpoint = anchor
		if not _endpoint_feasible(endpoint, anchor, center, half, reach, graph):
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
		if not connected and _segment_clear_in_graph(source, vertex_point, graph):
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


func _endpoint_feasible(
	point: Vector2, anchor: Vector2, center: Vector2, half: Vector2, reach: float, graph: Dictionary
) -> bool:
	if not _point_clear_graph(point, graph):
		return false
	if not _can_attack_at(point, center, half, reach):
		return false
	return _segment_clear_in_graph(anchor, point, graph)


## Pad a measured feasible length upwards so float/geometry tolerance can never
## make the hint an under-estimate of the route it represents.
func _padded_bound(length: float) -> float:
	if not is_finite(length):
		return INF
	if length <= 0.0:
		return 0.0
	return length + WITNESS_PAD + length * 1.0e-12


func _witness_entry(
	first: int, last: int, point: Vector2, length: float, graph: Dictionary
) -> Dictionary:
	return {}


func _store_witness(unit: Dictionary, target: Dictionary) -> void:
	pass


func _track_cap_prunes(guard: int, warm_cap: bool) -> void:
	var delta := int(_query_stats["cap_anchor_prunes"]) - guard
	if delta <= 0:
		return
	if warm_cap:
		_query_stats["warm_anchor_prunes"] = int(_query_stats["warm_anchor_prunes"]) + delta
	else:
		_query_stats["bounded_anchor_prunes"] = int(_query_stats["bounded_anchor_prunes"]) + delta


## Shared attack search.  build_path preserves the v3 route_to_attack contract;
## when false, every early return yields a distance-only result (no path array)
## and the final chain length is measured by walking the APSP next pointers.
func _solve_attack(
	unit: Dictionary, target: Dictionary, build_path: bool, cap: float = -1.0
) -> Dictionary:
	_last_route_witness = {}
	if build_path:
		# Path construction never prunes, so the canonical route stays intact.
		cap = -1.0
	_last_attack_stats = {
		"candidates": 0,
		"anchors_evaluated": 0,
		"rejected_clearance": 0,
		"rejected_attack": 0,
		"rejected_unreachable": 0,
		"chosen_distance": INF
	}
	if can_attack(unit, target):
		if build_path:
			return _reachable_result(0.0, _typed_path([]))
		return _distance_only_result(0.0)

	var raw_position = unit.get("position", null)
	var raw_target_position = target.get("position", null)
	if typeof(raw_position) != TYPE_VECTOR2 or typeof(raw_target_position) != TYPE_VECTOR2:
		if build_path:
			return _unreachable_result()
		return _distance_only_result(INF)
	var source: Vector2 = raw_position
	var target_position: Vector2 = raw_target_position
	if not _finite_vec(source) or not _finite_vec(target_position):
		if build_path:
			return _unreachable_result()
		return _distance_only_result(INF)
	if _fixed_of(unit) or _move_speed_of(unit) <= 0.0:
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		if build_path:
			return _unreachable_result()
		return _distance_only_result(INF)

	var graph := _graph_for()
	if not _point_clear_graph(source, graph):
		_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		if build_path:
			return _unreachable_result()
		return _distance_only_result(INF)

	# Hurt geometry: ZERO half for a circle (its goal is the center disk), the
	# box half for a rect.  The reach already includes a circle's hurt radius
	# exactly once and is the SAME value used by the warm-witness key/validation.
	var target_half := _half_of(target)
	var target_shape := _hurt_shape_of(target)
	var reach := _reach_of(unit, target)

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
			_query_stats["cap_source_prunes"] = int(_query_stats["cap_source_prunes"]) + 1
			if build_path:
				return _unreachable_result()
			return _distance_only_result(INF)

	# Exact fast path: the nearest goal-boundary point is a lower bound for any
	# attack route.  If that straight segment is clear, it is globally optimal,
	# so the analytic candidate machinery is not needed.
	var direct_attack = _nearest_goal_point(source, target_position, target_half, reach)
	if typeof(direct_attack) == TYPE_VECTOR2:
		var direct_point: Vector2 = direct_attack
		if (
			_point_clear_graph(direct_point, graph)
			and _can_attack_at(direct_point, target_position, target_half, reach)
			and _segment_clear_in_graph(source, direct_point, graph)
		):
			var direct_distance := source.distance_to(direct_point)
			_query_stats["direct_route_hits"] = int(_query_stats["direct_route_hits"]) + 1
			_last_route_witness = _witness_entry(-1, -1, direct_point, direct_distance, graph)
			if build_path:
				var direct_path := _typed_path([])
				direct_path.append(direct_point)
				return _reachable_result(direct_distance, direct_path)
			return _distance_only_result(direct_distance)

	# Source is itself an anchor.  Every reachable graph vertex is also an
	# anchor: an optimal route's last turn is one of these, and its terminal
	# contact point must be generated from that anchor, not only from source.
	# Vertex terminals depend only on the target (not the source), so they are
	# shared by all units querying the same target in a tick.
	# Shared GLOBAL candidates: shadows of a fixed anchor need not be solved
	# independently when every possible final contour anchor is considered.
	var goal := _global_goal(graph, target_position, target_half, target_shape, reach)
	# The cap is a PRUNING threshold only, never a result.  Handing it to the
	# source terminal drops candidates strictly beyond cap + BOUND_SLACK before
	# their clearance/LOS work; a finite terminal cost is still the exact
	# minimum of the complete candidate set, and the real best stays separate
	# from the cap (the capped answer is proven at the end of the solve).
	var source_terminal := _global_terminal(source, graph, goal, INF, -1, cap_limit)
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
		_query_stats["graph_route_hits"] = int(_query_stats["graph_route_hits"]) + 1
		_last_route_witness = _witness_entry(-1, -1, chosen_point, optimal_distance, graph)
		if build_path:
			var optimal_path := _typed_path([])
			optimal_path.append(chosen_point)
			return _reachable_result(optimal_distance, optimal_path)
		return _distance_only_result(optimal_distance)

	var attach := _attach_source(graph, source)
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
			_query_stats["cap_anchor_prunes"] = int(_query_stats["cap_anchor_prunes"]) + cap_prefiltered
			_query_stats["cap_anchor_prefilter_skips"] = (
				int(_query_stats["cap_anchor_prefilter_skips"]) + cap_prefiltered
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
			_query_stats["cap_tie_fallbacks"] += 1
			if source_cap_truncated:
				var original_terminal := _global_terminal(source, graph, goal, INF)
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
		_query_stats["anchor_sort_items"] = int(_query_stats["anchor_sort_items"]) + anchor_indices.size()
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
				_query_stats["global_anchor_cache_hits"] += 1
				_query_stats["target_terminal_hits"] += 1
				terminal_cost_value = float(term_costs[index])
				terminal_point_value = term_points[index]
			else:
				_query_stats["global_anchor_builds"] += 1
				_query_stats["target_terminal_builds"] += 1
				var terminal := _global_terminal(vertices[index], graph, goal, INF, index)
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
			_query_stats["cap_inf_results"] = int(_query_stats["cap_inf_results"]) + 1
		else:
			_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
		if build_path:
			return _unreachable_result()
		return _distance_only_result(INF)
	if capped and best > cap_limit:
		# Every candidate is strictly beyond the cap, so the query is proven
		# not competitive: report INF rather than an inexact distance.
		if build_path:
			return _unreachable_result()
		return _distance_only_result(INF)
	_last_attack_stats["chosen_distance"] = best

	if not build_path:
		if chosen_anchor < 0:
			var scalar_distance := source.distance_to(chosen_point)
			_query_stats["graph_route_hits"] = int(_query_stats["graph_route_hits"]) + 1
			_last_route_witness = _witness_entry(-1, -1, chosen_point, scalar_distance, graph)
			return _distance_only_result(scalar_distance)
		var scalar_length := _chain_route_length(graph, attach, chosen_anchor, chosen_point, source)
		if not is_finite(scalar_length):
			_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
			return _distance_only_result(INF)
		_query_stats["graph_route_hits"] = int(_query_stats["graph_route_hits"]) + 1
		_last_route_witness = _witness_entry(
			int(attach["first"][chosen_anchor]), chosen_anchor, chosen_point, scalar_length, graph
		)
		return _distance_only_result(scalar_length)

	var path := _typed_path([])
	if chosen_anchor < 0:
		path.append(chosen_point)
	else:
		path = _path_to_vertex_route(graph, attach, chosen_anchor, chosen_point, source)
		if path.is_empty():
			_query_stats["unreachable_routes"] = int(_query_stats["unreachable_routes"]) + 1
			return _unreachable_result()
	_query_stats["graph_route_hits"] = int(_query_stats["graph_route_hits"]) + 1
	return _reachable_result(_polyline_length(source, path), path)


## v10: linear-build min-heap over the SAME static vertex ids, keyed by the
## SAME packed raw lower array.  Nothing is copied per pop: every comparison
## reads the caller's key slot, and the comparator is the strict raw-float
## `keys[a] < keys[b]` used by _sort_candidate_indices.  Heapify/pop run only
## on a finite, duplicate-free key set, where the popped order is exactly the
## ascending order that sort would produce.  Exact ties keep the engine index
## sort fallback because their unstable placement cannot be reproduced here.
func _heap_sift_down(indices: Array[int], keys: PackedFloat64Array, start: int, size: int) -> void:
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


## Bottom-up heap build: O(n) sifts, no total sort, no temporary key array.
func _heapify_candidate_indices(indices: Array[int], keys: PackedFloat64Array) -> void:
	var size := indices.size()
	var start := (size >> 1) - 1
	while start >= 0:
		_heap_sift_down(indices, keys, start, size)
		start -= 1


## Lazily remove and return the minimum slot id.  Callers prove the heap is
## non-empty first (the runtime loop breaks on the same lower proofs).
func _heap_pop_candidate_index(indices: Array[int], keys: PackedFloat64Array) -> int:
	var top := indices[0]
	var size := indices.size() - 1
	if size > 0:
		indices[0] = indices[size]
		indices.resize(size)
		_heap_sift_down(indices, keys, 0, size)
	else:
		indices.clear()
	return top


## v9 scheme 2: order the surviving static vertex ids by their stored raw
## lower bound.  This is the SAME engine sort_custom and the SAME strict
## `a < b` key comparison as the baseline dictionary list; the key sequence
## and every pairwise comparison result are unchanged, so sort_custom's
## (unstable) placement of EXACTLY tied keys is identical too.
func _sort_candidate_indices(indices: Array[int], lower_by_vertex: PackedFloat64Array) -> void:
	indices.sort_custom(func(a, b): return lower_by_vertex[a] < lower_by_vertex[b])


## Independent-test entry point (CONTRACT.md); never used by the hot loop.
## Builds the SAME index/lower representation from caller rows
## {index:int, distance:float, lower:float}, prepares the SAME queue decision
## as the runtime (min-heap on finite unique keys, original engine index sort
## on exact ties) and then DRAINS it completely, so the returned order is the
## exact ascending order the hot path would consume.  The input array and its
## rows are never mutated and no keys are added.  Nonfinite lowers and ids that
## cannot address a static slot (non-int, negative, duplicate) take the exact
## original dictionary sort fallback; malformed rows (non-Dictionary / missing
## numeric lower) are returned unsorted instead of guessing.
func debug_sort_candidates(infos: Array) -> Array:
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


## cache_p2: the old _terminal_key string builder (%.17f position/half/reach)
## is gone.  Target goals are keyed by the exact typed _goal_index_get/_set/
## _erase helpers defined in the witness/key section above, so no cache key is
## formatted per query any more.


## REFERENCE ONLY -- rect geometry, no longer invoked by the global route
## query (v3 switched to _global_goal/_global_terminal).  It is kept as the
## documented local visibility solver and must NOT be wired back in for a
## circle target: VisibilityRegion and the candidates below assume a box goal.
## Exact terminal for one graph-vertex anchor, cached per target state.  The
## terminal does not depend on the attacker, so units querying the same target
## share the expensive analytic candidate generation.
func _anchor_terminal(
	graph: Dictionary,
	cache_key: String,
	index: int,
	target_position: Vector2,
	target_half: Vector2,
	attack_range: float
) -> Dictionary:
	var bucket: Dictionary = {}
	if _terminal_cache.has(cache_key):
		bucket = _terminal_cache[cache_key]
		if bucket.has(index):
			return bucket[index]
	elif _terminal_cache.size() > 256:
		_terminal_cache.clear()
	var vertices: Array = graph["vertices"]
	var anchor: Vector2 = vertices[index]
	var terminal: Dictionary
	var regions: Array = graph.get("visibility_regions", [])
	if index < regions.size() and not bool(regions[index].get("incomplete", true)):
		_query_stats["visibility_region_queries"] += 1
		var answer: Dictionary = VisibilityRegion.closest_attack(
			regions[index], target_position, target_half, attack_range
		)
		terminal = {"cost": float(answer.get("distance", INF)), "point": answer.get("point", Vector2.ZERO)}
	else:
		# Explicit numeric/degenerate fallback, visible in navigation_stats.
		_query_stats["visibility_region_fallbacks"] += 1
		terminal = _best_terminal_from_anchor(
			anchor, 0.0, graph, target_position, target_half, attack_range, INF
		)

	bucket[index] = terminal
	_terminal_cache[cache_key] = bucket
	return terminal


## Cheap terminal: nearest goal-boundary projection from one anchor.  If it is
## legal and directly visible, it attains the anchor's lower bound and no
## analytic candidate set is needed.
func _nearest_terminal_from_anchor(
	anchor: Vector2,
	anchor_distance: float,
	graph: Dictionary,
	target_position: Vector2,
	target_half: Vector2,
	attack_range: float
) -> Dictionary:
	var result: Dictionary = {"cost": INF, "point": Vector2.ZERO}
	if not _point_clear_graph(anchor, graph):
		return result
	var goal_distance := sqrt(Geometry.point_box_distance_sq(anchor, target_position, target_half))
	if goal_distance <= attack_range + EPS:
		result["cost"] = anchor_distance
		result["point"] = anchor
		return result
	var nearest = _nearest_goal_point(anchor, target_position, target_half, attack_range)
	if typeof(nearest) != TYPE_VECTOR2:
		return result
	var point: Vector2 = nearest
	if not _point_clear_graph(point, graph):
		return result
	if not _can_attack_at(point, target_position, target_half, attack_range):
		return result
	if not _segment_clear_in_graph(anchor, point, graph):
		return result
	result["cost"] = anchor_distance + anchor.distance_to(point)
	result["point"] = point
	return result


## Best terminal candidate generated at one anchor.  `anchor_distance` is the
## exact shortest source->anchor length (0 for the source itself).  Candidates
## are analytic (geometry.gd); S2 filters clearance, the exact attack predicate
## and the anchor->candidate terminal segment, then returns the cheapest.
func _best_terminal_from_anchor(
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
	var nearest := _nearest_terminal_from_anchor(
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
	_last_attack_stats["candidates"] = int(_last_attack_stats["candidates"]) + candidates.size()
	_last_attack_stats["anchors_evaluated"] = int(_last_attack_stats.get("anchors_evaluated", 0)) + 1
	_query_stats["candidates_generated"] = int(_query_stats["candidates_generated"]) + candidates.size()

	for raw in candidates:
		if typeof(raw) != TYPE_VECTOR2:
			continue
		var point: Vector2 = raw
		if not _finite_vec(point):
			continue
		if not _point_clear_graph(point, graph):
			_last_attack_stats["rejected_clearance"] = int(_last_attack_stats["rejected_clearance"]) + 1
			_query_stats["candidates_rejected_clearance"] = int(_query_stats["candidates_rejected_clearance"]) + 1
			continue
		if not _can_attack_at(point, target_position, target_half, attack_range):
			_last_attack_stats["rejected_attack"] = int(_last_attack_stats["rejected_attack"]) + 1
			_query_stats["candidates_rejected_attack"] = int(_query_stats["candidates_rejected_attack"]) + 1
			continue
		var cost := anchor_distance + anchor.distance_to(point)
		if cost >= current_best - 1e-9:
			continue
		if cost >= float(result["cost"]) - 1e-9:
			continue
		_query_stats["candidate_visibility_tests"] = int(_query_stats["candidate_visibility_tests"]) + 1
		if not _segment_clear_in_graph(anchor, point, graph):
			_last_attack_stats["rejected_unreachable"] = int(_last_attack_stats["rejected_unreachable"]) + 1
			_query_stats["candidates_rejected_unreachable"] = int(_query_stats["candidates_rejected_unreachable"]) + 1
			continue
		result["cost"] = cost
		result["point"] = point
	return result


# ---------------------------------------------------------------------------
# Continuous advance along a path
# ---------------------------------------------------------------------------

## Advance `distance` along a polyline; returns the exact point on the line.
## Reusing the same path is safe: when the current position is already on a
## segment, that segment is skipped instead of walked backwards.
func advance(position: Vector2, path: Array, distance: float) -> Vector2:
	if path.is_empty() or not _finite_vec(position):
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
		if not _finite_vec(point):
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
# ---------------------------------------------------------------------------

## Build the static visibility graph.  Called with POINT_BODY only; the
## parameter is kept because the wall/inset machinery is written in terms of
## half extents (ZERO here means the raw wall rectangles and the full map).
func _build_graph(body_size: Vector2) -> Dictionary:
	var started := Time.get_ticks_usec()
	_query_stats["point_graph_builds"] = int(_query_stats.get("point_graph_builds", 0)) + 1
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
		"profile_id": _new_profile_id(),
		"last_source_key": Vector2.ZERO,
		"last_attach": {}
	}
	if _width <= 0 or _height <= 0:
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph

	var bounds_width := float(_width) - 2.0 * half.x
	var bounds_height := float(_height) - 2.0 * half.y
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
	for wall in _wall_rects:
		var rect := Rect2(wall.position - half, wall.size + half * 2.0)
		var clipped := rect.intersection(bounds)
		if clipped.size.x <= COORD_EPS or clipped.size.y <= COORD_EPS:
			continue
		inflated.append(rect)
		contour_rects.append(clipped)
		var shrunk := rect.grow(-EPS)
		if shrunk.size.x > 0.0 and shrunk.size.y > 0.0:
			clear_rects.append(shrunk)
	graph["inflated_rects"] = inflated
	graph["contour_rects"] = contour_rects
	graph["clear_rects"] = clear_rects

	if bounds.size.x <= COORD_EPS or bounds.size.y <= COORD_EPS:
		# Degenerate free space (body exactly fills one dimension).  Direct
		# segment queries still work; there is no 2D visibility graph.
		_prepare_point_index(graph)
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph

	var xs := _collect_axis(bounds.position.x, bounds.end.x, contour_rects, true)
	var ys := _collect_axis(bounds.position.y, bounds.end.y, contour_rects, false)
	var nx := xs.size() - 1
	var ny := ys.size() - 1
	if nx <= 0 or ny <= 0:
		_prepare_point_index(graph)
		graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		return graph

	# Compressed rectangle index ranges.
	var rect_cells: Array[Vector4i] = []
	var row_rects: Array = []
	row_rects.resize(ny)
	for row_index in range(ny):
		row_rects[row_index] = []
	for rect in contour_rects:
		var ix0 := _axis_index(xs, rect.position.x)
		var ix1 := _axis_index(xs, rect.end.x)
		var iy0 := _axis_index(ys, rect.position.y)
		var iy1 := _axis_index(ys, rect.end.y)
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
		var cell_x := _axis_index(xs, point.x)
		var cell_y := _axis_index(ys, point.y)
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
	_prepare_source_visibility(graph)
	_prepare_point_index(graph)
	graph["prep_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
	return graph


func _inflated_cell_rect(cell: Vector2i, half: Vector2) -> Rect2:
	return Rect2(
		float(cell.x) - half.x,
		float(cell.y) - half.y,
		1.0 + 2.0 * half.x,
		1.0 + 2.0 * half.y
	)


func _collect_axis(low: float, high: float, rects: Array[Rect2], horizontal: bool) -> PackedFloat64Array:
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


## Index of an axis coordinate that must have come from that axis.  The
## tolerance is intentionally looser than COORD_EPS because the axis was merged.
func _axis_index(axis: PackedFloat64Array, value: float) -> int:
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


func _cell_free(blocked: PackedByteArray, nx: int, ny: int, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= nx or y >= ny:
		return false
	return blocked[y * nx + x] == 0


func _component_near(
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


func _add_boundary_segment(
	segments: Array, vertices: Array, vertex_index: Dictionary, a: Vector2, b: Vector2
) -> void:
	if a.distance_squared_to(b) <= COORD_EPS * COORD_EPS:
		return
	segments.append([a, b])
	_add_vertex(vertices, vertex_index, a)
	_add_vertex(vertices, vertex_index, b)


func _add_vertex(vertices: Array, vertex_index: Dictionary, point: Vector2) -> void:
	var key := "%.6f,%.6f" % [point.x, point.y]
	if vertex_index.has(key):
		return
	vertex_index[key] = vertices.size()
	vertices.append(point)


# ---------------------------------------------------------------------------
# APSP
# ---------------------------------------------------------------------------

func _build_apsp(adjacency: Array, vertices: Array, visibility_edges: int) -> Dictionary:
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


func _apsp_floyd(adjacency: Array, vertices: Array) -> Dictionary:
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
			var weight := source_point.distance_to(target_point)
			if weight < float(dist[source][target]):
				dist[source][target] = weight
				next[source][target] = target
	for middle in range(count):
		var dist_middle: Array = dist[middle]
		var next_middle: Array = next[middle]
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


func _apsp_dijkstra(adjacency: Array, vertices: Array) -> Dictionary:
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
				var alternative := best + current_point.distance_to(target_point)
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
# ---------------------------------------------------------------------------

## Exact source->vertex attachment snapshot, shared by every target queried
## from this source (only the single point graph exists).  Cached by exact
## source position + point profile key; begin_query_batch() drops the whole
## cache, and a 128-entry FIFO bound keeps standalone callers from growing it
## forever.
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
				visible = _source_blocker.clear(source, index, blocker_row) if blocker_row >= 0 else _segment_clear_in_graph(source, vertex, graph)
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


## Path from the source, through the attachment's first visible vertex, along
## the APSP path to `last_vertex`, then finally to `destination`.  The returned
## path excludes the source and includes the destination.
func _path_to_vertex_route(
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


func _vertex_sequence(graph: Dictionary, first: int, last: int) -> Array:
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


## Scalar twin of `_path_to_vertex_route` + `_simplify_path` +
## `_polyline_length`.  Walks the APSP `next` chain twice (count, then
## accumulate) so the returned length is bit-identical to the route's
## _polyline_length without constructing path arrays.  Returns INF whenever the
## array version would have returned an empty path (route_to_attack treats that
## as unreachable).
func _chain_route_length(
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


## Remove duplicate points and collinear intermediate points.  No visibility
## shortcut is taken, so the returned polyline has the selected length.
func _simplify_path(points: Array) -> Array:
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


func _is_collinear(a: Vector2, b: Vector2, c: Vector2) -> bool:
	var first := b - a
	var second := c - b
	if first.length_squared() <= EPS * EPS or second.length_squared() <= EPS * EPS:
		return true
	if first.dot(second) <= 0.0:
		return false
	return absf(first.cross(second)) <= EPS * maxf(first.length(), EPS)


func _polyline_length(source: Vector2, path: Array) -> float:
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
# ---------------------------------------------------------------------------

func _point_clear_graph(point: Vector2, graph: Dictionary) -> bool:
	if not _finite_vec(point):
		return false
	var bounds: Rect2 = graph["bounds"]
	if not _inside_rect_tolerance(point, bounds):
		return false
	# W1: the index is a pure broadphase.  A missing/mismatched index, or a
	# point outside the indexed map (including the EPS border), uses the
	# original full scan below.  Every candidate is still tested by the original
	# exact predicate, in the original rectangle order.
	if (
		_point_index_enabled
		and _point_index != null
		and is_same(graph, _point_graph)
		and _point_index_profile == _graph_profile(graph)
	):
		var rects: Array = graph["inflated_rects"]
		var span: Vector2i = _point_index.cell_span(point)
		if span.x >= 0:
			var cursor: int = span.x
			while cursor < span.y:
				var rect: Rect2 = rects[_point_index.item_index(cursor)]
				if _point_inside_rect_strict(point, rect, EPS):
					return false
				cursor += 1
			return true
	return _point_clear_inflated(point, graph["inflated_rects"])


func _point_clear_inflated(point: Vector2, rects: Array) -> bool:
	for raw in rects:
		var rect: Rect2 = raw
		if _point_inside_rect_strict(point, rect, EPS):
			return false
	return true


func _segment_clear_in_graph(a: Vector2, b: Vector2, graph: Dictionary) -> bool:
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
## Every structural precondition, and every out-of-map / stale-graph case,
## falls back to the ORIGINAL scan with the ORIGINAL endpoint order:
##   * switch disabled, helper missing (cells disabled / not prepared),
##   * graph profile differs from the one the helper was prepared from,
##   * vertex_index out of range or anchor != graph.vertices[vertex_index],
##   * either endpoint non-finite or outside bounds + EPS tolerance,
##   * point outside [0,width]x[0,height] (the row_offset EPS strip) or a
##     table offset outside the byte array.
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
	return _finite_vec(anchor) and _inside_rect_tolerance(anchor, graph["bounds"])


## General private entry keeps all guards for independent/fallback callers.
func _terminal_segment_clear(
	anchor: Vector2, point: Vector2, graph: Dictionary, vertex_index: int
) -> bool:
	if not _terminal_anchor_ready(anchor, graph, vertex_index):
		return _segment_clear_in_graph(anchor, point, graph)
	if not _finite_vec(point) or not _inside_rect_tolerance(point, graph["bounds"]):
		return _segment_clear_in_graph(anchor, point, graph)
	return _terminal_ready_point_clear(anchor, point, graph, vertex_index)


## Hot entry: caller has certified the SAME anchor/graph once and point has
## already passed _point_clear_graph (or the exact shared-goal equivalent).
## No mutable query geometry changes within a terminal candidate loop.
func _terminal_ready_point_clear(
	anchor: Vector2, point: Vector2, graph: Dictionary, vertex_index: int
) -> bool:
	var row: int = _source_cells.row_offset(point)
	if row < 0:
		return _segment_clear_in_graph(anchor, point, graph)
	var states: PackedByteArray = _source_cells.states
	var offset := row + vertex_index
	if offset >= states.size():
		return _segment_clear_in_graph(anchor, point, graph)
	_terminal_vis_queries += 1
	var state := int(states[offset])
	if state == 1:
		_terminal_vis_clear += 1
		return true
	if state == 2:
		_terminal_vis_blocked += 1
		return false
	_terminal_vis_unknown += 1
	return _segment_clear_in_graph(anchor, point, graph)


## Exact swept-point test against pre-shrunk wall rectangles.
## The rectangles are already shrunk by EPS, so touching remains legal.
func _segment_clear_rects(a: Vector2, b: Vector2, rects: Array) -> bool:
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


func _segment_hits_rect_tolerance(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var shrunk := rect.grow(-EPS)
	if shrunk.size.x <= 0.0 or shrunk.size.y <= 0.0:
		return false
	if maxf(a.x, b.x) <= shrunk.position.x or minf(a.x, b.x) >= shrunk.end.x:
		return false
	if maxf(a.y, b.y) <= shrunk.position.y or minf(a.y, b.y) >= shrunk.end.y:
		return false
	return Geometry.segment_hits_open_rect(a, b, shrunk)


func _point_inside_rect_strict(point: Vector2, rect: Rect2, tolerance: float) -> bool:
	return (
		point.x > rect.position.x + tolerance
		and point.x < rect.end.x - tolerance
		and point.y > rect.position.y + tolerance
		and point.y < rect.end.y - tolerance
	)


func _inside_rect_tolerance(point: Vector2, rect: Rect2) -> bool:
	return (
		point.x >= rect.position.x - EPS
		and point.x <= rect.end.x + EPS
		and point.y >= rect.position.y - EPS
		and point.y <= rect.end.y + EPS
	)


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
# ---------------------------------------------------------------------------

func _cell_of(position: Vector2) -> Vector2i:
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


## Hurt half extents: ZERO for a circle, body_size / 2 for a rect.  This is
## the ONLY place body_size still matters, and it is hurt geometry -- never
## navigation clearance (which is the point profile, POINT_BODY).
func _half_of(unit: Dictionary) -> Vector2:
	return HurtGeometry.half_of(unit)


func _hurt_shape_of(unit: Dictionary) -> String:
	return HurtGeometry.shape_of(unit)


func _hurt_radius_of(unit: Dictionary) -> float:
	return HurtGeometry.radius_of(unit)


## Effective attack reach: range (+ hurt radius for a circle target, exactly
## once).  Shared by can_attack, the solve, the witness key and validation.
func _reach_of(unit: Dictionary, target: Dictionary) -> float:
	return HurtGeometry.attack_reach(unit, target)


func _move_speed_of(unit: Dictionary) -> float:
	var raw = unit.get("move_speed", 0.0)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		var value := float(raw)
		if is_finite(value):
			return value
	return 0.0


func _fixed_of(unit: Dictionary) -> bool:
	return bool(unit.get("fixed", false))


func _finite_vec(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)


func _typed_path(values: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for raw in values:
		if typeof(raw) == TYPE_VECTOR2:
			out.append(raw)
	return out


func _reachable_result(distance: float, path: Array) -> Dictionary:
	return {"reachable": true, "distance": distance, "path": path}


## Distance-only result: no path array is allocated.  INF means unreachable.
func _distance_only_result(distance: float) -> Dictionary:
	return {"reachable": is_finite(distance), "distance": distance}


func _unreachable_result() -> Dictionary:
	return {"reachable": false, "distance": INF, "path": _typed_path([])}


# ---------------------------------------------------------------------------
# Debug / stats
# ---------------------------------------------------------------------------

## Visibility/debug data for the POINT profile: exact union contour vertices,
## contour edges as [Vector2, Vector2], wall rectangles and the map inset.
## `body_size` is accepted for API compatibility and IGNORED (movement is a
## mathematical point), so debug output always describes the real graph.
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


## Goal boundary intersections are independent of the source. They are a
## shared finite GLOBAL candidate set, not a complete local visibility solve.
## One exact target state owns the candidate points, the per-vertex geometric
## lower bounds and the dense lazy terminal cost/point/ready arrays shared by
## every attacker with this point body and effective reach.  A circle target
## arrives with half == ZERO, so the whole goal is the center disk.
## INVARIANT (v3 scheme-1): every entry of goal["points"] has already passed
## _point_clear_graph and _can_attack_at for this exact goal state, so
## _global_terminal may skip those two predicates for that slice ONLY; it must
## still run them for the source nearest and every overlap projection, and it
## must still prove every candidate's final segment.
func _global_goal(
	graph: Dictionary, center: Vector2, half: Vector2, shape: String, reach: float
) -> Dictionary:
	var reach_value := float(reach)
	# cache_p2: a non-finite key (defensive NaN/INF state) cannot be looked up
	# reliably, so it is built but never stored; the typed index therefore stays
	# bounded for every input.
	var cacheable := _finite_vec(center) and _finite_vec(half) and is_finite(reach_value)
	var slot := 0
	if cacheable:
		slot = _goal_index_get(center, half, reach_value, shape)
	if slot > 0 and _global_goals.has(slot):
		_query_stats["global_goal_cache_hits"] += 1
		_query_stats["target_array_hits"] += 1
		_query_stats["goal_index_hits"] += 1
		return _global_goals[slot]
	if cacheable:
		while _global_goals.size() >= TARGET_CACHE_LIMIT and not _goal_order.is_empty():
			var evicted := int(_goal_order.pop_front())
			var stale = _global_goals.get(evicted, null)
			if typeof(stale) == TYPE_DICTIONARY:
				var stale_goal: Dictionary = stale
				_goal_index_erase(
					stale_goal["center"],
					stale_goal["half"],
					float(stale_goal["reach"]),
					String(stale_goal["shape"])
				)
			_global_goals.erase(evicted)
			_query_stats["goal_index_evictions"] += 1
	# W1 scheme1: consume the cached static contour-edge data instead of
	# re-deriving endpoints/bounds/lengths for every target state.  The eager
	# GlobalCandidates.build stays available and is the reference contract.
	var raw := GlobalCandidates.build_prepared(
		[], graph["edge_data"], center, half, reach_value
	)
	var points: Array = []
	for candidate in raw["boundary_points"]:
		var point: Vector2 = candidate
		if _point_clear_graph(point, graph) and _can_attack_at(point, center, half, reach_value):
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
	_query_stats["global_goal_builds"] += 1
	_query_stats["target_array_builds"] += 1
	_query_stats["global_boundary_points"] += points.size()
	if cacheable:
		_goal_next_id += 1
		_global_goals[_goal_next_id] = goal
		_goal_index_set(center, half, reach_value, shape, _goal_next_id)
		_goal_order.append(_goal_next_id)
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
## v3 scheme-1: the candidate batch is a VIRTUAL sequence (0 = nearest,
## 1..P = goal["points"], then the overlap projections in their original order)
## instead of a freshly allocated Array.  The shared goal points were already
## proven clear and attackable when _global_goal built them, so only their
## segment check runs here; the nearest/overlap projections keep the complete
## legality checks because they are anchor-dependent.  Counters
## candidates_generated / global_terminal_tests / global_segment_tests keep
## their original meaning.
func _global_terminal(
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
	_query_stats["candidates_generated"] += total_candidates
	_query_stats["terminal_virtual_batches"] = (
		int(_query_stats.get("terminal_virtual_batches", 0)) + 1
	)
	# One anchor/graph proof per terminal, not once per surviving point.
	var terminal_anchor_ready := _terminal_anchor_ready(anchor, graph, vertex_index)
	var terminal_states: PackedByteArray
	var terminal_nx := 0
	var terminal_ny := 0
	var terminal_vertices := 0
	if terminal_anchor_ready:
		terminal_states = _source_cells.states
		terminal_nx = _width * _source_cell_divisions
		terminal_ny = _height * _source_cell_divisions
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
		_query_stats["global_terminal_tests"] += 1
		var cost := anchor.distance_to(point)
		if cost >= best - 1e-9:
			continue
		if capped and cost > cap_limit + 1.0e-9:
			# Strictly beyond the cap, so this candidate can never improve the
			# real best.  Skip it BEFORE the clearance/attack/LOS work.
			cap_skips += 1
			_query_stats["cap_source_terminal_skips"] = (
				int(_query_stats["cap_source_terminal_skips"]) + 1
			)
			continue
		if common_valid:
			_query_stats["terminal_common_validation_skips"] = (
				int(_query_stats["terminal_common_validation_skips"]) + 1
			)
		else:
			if not _point_clear_graph(point, graph):
				continue
			if not _can_attack_at(point, center, half, reach):
				continue
		_query_stats["global_segment_tests"] += 1
		# W2: a per-vertex terminal has anchor == graph.vertices[vertex_index], so
		# its final segment can reuse the existing cell/vertex tri-state table.
		# The source terminal (vertex_index < 0) keeps the original scan exactly;
		# unknown cells and every guard failure also keep the original direction.
		var segment_clear := false
		if (
			terminal_anchor_ready
			and point.x >= 0.0 and point.x <= _width
			and point.y >= 0.0 and point.y <= _height
		):
			# The point already passed the original finite/bounds clearance above.
			# With nonnegative coordinates int(x) == floor(x), preserving the
			# exact existing closed-cell mapping, including clamped map borders.
			var cell_x := mini(int(point.x * _source_cell_divisions), terminal_nx - 1)
			var cell_y := mini(int(point.y * _source_cell_divisions), terminal_ny - 1)
			var slot := (cell_y * terminal_nx + cell_x) * terminal_vertices + vertex_index
			_terminal_vis_queries += 1
			var state := int(terminal_states[slot])
			if state == 1:
				_terminal_vis_clear += 1
				segment_clear = true
			elif state == 2:
				_terminal_vis_blocked += 1
				segment_clear = false
			else:
				_terminal_vis_unknown += 1
				# Unknown keeps EXACT wall scan and anchor -> point direction.
				# Original endpoint guards are already proven: anchor once above,
				# point by the original point_clear/shared-goal validation above.
				segment_clear = _segment_clear_rects(anchor, point, graph["clear_rects"])
		else:
			# Source / foreign graph / missing helper / EPS strip: original entry.
			segment_clear = _segment_clear_in_graph(anchor, point, graph)
		if not segment_clear:
			continue
		best = cost
		best_point = point
		found = true
	return {"cost": best if found else INF, "point": best_point, "cap_skips": cap_skips}


func configure_point_index(enabled: bool) -> void:
	_point_index_enabled = enabled


## Start a new targeting batch (called once per _update_targets_and_movement).
## Source attachment snapshots from the previous tick are dropped; the exact
## target-state cache persists across frames.

func _prepare_point_index(graph: Dictionary) -> void:
	var index := PointIndex.new()
	index.build(graph["inflated_rects"], graph["bounds"], EPS)
	_point_index = index
	_point_index_profile = _graph_profile(graph)


## Build the static visibility graph.  Called with POINT_BODY only; the
## parameter is kept because the wall/inset machinery is written in terms of
## half extents (ZERO here means the raw wall rectangles and the full map).

func point_index_stats() -> Dictionary:
	var stats: Dictionary = {}
	if _point_index != null:
		stats = _point_index.stats()
	stats["enabled"] = _point_index_enabled
	stats["available"] = (
		_point_index != null
		and not _point_graph.is_empty()
		and _point_index_profile == _graph_profile(_point_graph)
	)
	return stats


## Goal boundary intersections are independent of the source. They are a
## shared finite GLOBAL candidate set, not a complete local visibility solve.
## One exact target state owns the candidate points, the per-vertex geometric
## lower bounds and the dense lazy terminal cost/point/ready arrays shared by
## every attacker with this point body and effective reach.  A circle target
## arrives with half == ZERO, so the whole goal is the center disk.
## INVARIANT (v3 scheme-1): every entry of goal["points"] has already passed
## _point_clear_graph and _can_attack_at for this exact goal state, so
## _global_terminal may skip those two predicates for that slice ONLY; it must
## still run them for the source nearest and every overlap projection, and it
## must still prove every candidate's final segment.
