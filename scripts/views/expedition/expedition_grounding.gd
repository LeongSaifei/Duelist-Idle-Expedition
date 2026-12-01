extends RefCounted
## Projects theoretical board positions onto visually walkable ground & bridge
## deck surfaces while keeping real '#' water walls impassable.

const MapCrossings = preload("res://scripts/contracts/map_crossings.gd")

const SHORE_MARGIN := 0.20
const APPROACH_START := 0.55
const CORRIDOR_MIN := MapCrossings.BRIDGE_CORRIDOR_MIN
const CORRIDOR_MAX := MapCrossings.BRIDGE_CORRIDOR_MAX


static func resolve(
	point: Vector2,
	fallback: Vector2,
	cols: int,
	rows: int,
	water_cells: Dictionary,
	footing: Dictionary = {}
) -> Vector2:
	var bridge_cells: Dictionary = footing.get("cells", {})
	if water_cells.is_empty() and bridge_cells.is_empty():
		return point
	var cell := Vector2i(point.floor())
	if bridge_cells.has(cell):
		return _project_on_bridge(point, cell, bridge_cells[cell])
	if water_cells.has(cell):
		# Interpolation can cut across a wet corner between two legal poses.
		if point != fallback:
			return _resolve_wet_fallback(fallback, cols, rows, water_cells, footing)
		# A point on a tile boundary can round into the adjacent water cell.
		var nearest := point
		var best := INF
		var bounds := Rect2i(0, 0, cols, rows)
		for neighbor: Vector2i in [cell + Vector2i.LEFT, cell + Vector2i.RIGHT, cell + Vector2i.UP, cell + Vector2i.DOWN]:
			if not bounds.has_point(neighbor) or water_cells.has(neighbor):
				continue
			var candidate: Vector2
			if bridge_cells.has(neighbor):
				var clamped := point.clamp(Vector2(neighbor), Vector2(neighbor) + Vector2.ONE)
				candidate = _project_on_bridge(clamped, neighbor, bridge_cells[neighbor])
			else:
				var corner := Vector2(neighbor)
				candidate = point.clamp(corner + Vector2.ONE * SHORE_MARGIN, corner + Vector2.ONE * (1.0 - SHORE_MARGIN))
			var distance := point.distance_squared_to(candidate)
			if distance < best:
				nearest = candidate
				best = distance
		return nearest

	var top_left := Vector2(cell)
	var min_point := top_left + Vector2(
		SHORE_MARGIN if water_cells.has(cell + Vector2i.LEFT) else 0.0,
		SHORE_MARGIN if water_cells.has(cell + Vector2i.UP) else 0.0)
	var max_point := top_left + Vector2(
		1.0 - SHORE_MARGIN if water_cells.has(cell + Vector2i.RIGHT) else 1.0,
		1.0 - SHORE_MARGIN if water_cells.has(cell + Vector2i.DOWN) else 1.0)
	var grounded := point.clamp(min_point, max_point)

	var approaches: Dictionary = footing.get("approaches", {})
	if approaches.has(cell):
		grounded = _apply_approach_funnel(point, grounded, cell, approaches[cell])
	return grounded


static func _resolve_wet_fallback(
	fallback: Vector2,
	cols: int,
	rows: int,
	water_cells: Dictionary,
	footing: Dictionary
) -> Vector2:
	var fb_cell := Vector2i(fallback.floor())
	var bridge_cells: Dictionary = footing.get("cells", {})
	if bridge_cells.has(fb_cell):
		return _project_on_bridge(fallback, fb_cell, bridge_cells[fb_cell])
	if water_cells.has(fb_cell) or bridge_cells.is_empty():
		return fallback
	return resolve(fallback, fallback, cols, rows, water_cells, footing)


static func _map_across(u: float, entry: Dictionary) -> float:
	var deck_min := float(entry.get("deck_min", CORRIDOR_MIN))
	var deck_max := float(entry.get("deck_max", CORRIDOR_MAX))
	var core_corridor := bool(entry.get("core_corridor", false))
	var t := 0.0
	if core_corridor:
		t = clampf((u - CORRIDOR_MIN) / maxf(0.01, CORRIDOR_MAX - CORRIDOR_MIN), 0.0, 1.0)
	else:
		t = clampf(u, 0.0, 1.0)
	return lerpf(deck_min, deck_max, t)


static func _project_on_bridge(point: Vector2, cell: Vector2i, entry: Dictionary) -> Vector2:
	var horizontal := bool(entry.get("horizontal", true))
	var start_along := float(entry.get("start_along", cell.x if horizontal else cell.y))
	var span := maxf(1.0, float(entry.get("span", 1)))
	var arch := Vector2(float(entry.get("arch_x", 0.0)), float(entry.get("arch_y", 0.0)))
	if horizontal:
		var along := clampf(point.x, float(cell.x), float(cell.x + 1))
		var across := float(cell.y) + _map_across(point.y - float(cell.y), entry)
		var progress := clampf((along - start_along) / span, 0.0, 1.0)
		return Vector2(along, across) + arch * sin(PI * progress)
	var along := clampf(point.y, float(cell.y), float(cell.y + 1))
	var across := float(cell.x) + _map_across(point.x - float(cell.x), entry)
	var progress := clampf((along - start_along) / span, 0.0, 1.0)
	return Vector2(across, along) + arch * sin(PI * progress)


static func _apply_approach_funnel(
	raw_point: Vector2,
	grounded: Vector2,
	cell: Vector2i,
	entries: Array
) -> Vector2:
	var result := grounded
	var frac := raw_point - Vector2(cell)
	for entry: Dictionary in entries:
		var dir: Vector2i = entry.dir
		var s := 0.0
		if dir == Vector2i.RIGHT:
			s = frac.x
		elif dir == Vector2i.LEFT:
			s = 1.0 - frac.x
		elif dir == Vector2i.DOWN:
			s = frac.y
		elif dir == Vector2i.UP:
			s = 1.0 - frac.y
		if s <= APPROACH_START:
			continue
		var w := smoothstep(APPROACH_START, 1.0, clampf(s, 0.0, 1.0))
		if bool(entry.horizontal):
			var target_y := float(cell.y) + _map_across(frac.y, entry)
			result.y = lerpf(result.y, target_y, w)
		else:
			var target_x := float(cell.x) + _map_across(frac.x, entry)
			result.x = lerpf(result.x, target_x, w)
	return result
