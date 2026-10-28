extends Control
## Read-only intel map for the PvE level preview.
##
## The board draws one saved level map (`level.map.deployment`), the merged
## spawn points of one wave and, optionally, the read-only player lineup. It is
## a pure view: it never runs battle or spawn logic, never animates on its own
## (no `_process`, no timers, no accumulated state) and never mutates the data
## handed to it. The cursor time and the selected point are pushed in by the
## preview UI through `set_cursor`; a click only selects, it never spawns.
##
## Completion state ("还有后续生成" / "已全部生成") is encoded twice: the marker
## colour and the marker outline (dashed ring versus solid double ring). Point
## markers stay visible and clickable at every brightness; brightness only
## drives a cursor-locked glow and the fill opacity.

signal point_selected(point_id: String)

const STEP := 1.0 / 60.0
const BRIGHTNESS_WINDOW := 0.10
const PADDING := 10.0
const MARKER_RADIUS_RATIO := 0.42
const MIN_MARKER_RADIUS := 6.0
const MAX_MARKER_RADIUS := 22.0
const HIT_RADIUS_RATIO := 0.50
const MIN_POINT_ALPHA := 0.30
const MAX_POINT_ALPHA := 0.95
const GLOW_RADIUS_RATIO := 1.7

const COLOR_BOARD_BG := Color("101821")
const COLOR_BOARD_FILL := Color("16202a")
const COLOR_CELL_FLOOR := Color(0.145, 0.185, 0.225, 0.95)
const COLOR_CELL_FLOOR_ALT := Color(0.125, 0.162, 0.200, 0.95)
const COLOR_CELL_PLAYER := Color(0.24, 0.42, 0.70, 0.30)
const COLOR_CELL_OBSTACLE := Color(0.050, 0.072, 0.094, 0.98)
const COLOR_GRID := Color(1.0, 1.0, 1.0, 0.08)
const COLOR_BORDER := Color(1.0, 1.0, 1.0, 0.20)
const COLOR_PENDING := Color("f2a33c")
const COLOR_COMPLETE := Color("4fd1a5")
const COLOR_SELECTION := Color("f8fafc")
const COLOR_HOVER := Color(1.0, 1.0, 1.0, 0.55)
const COLOR_PLACEMENT := Color("7fb2ff")
const COLOR_MARKER_BASE := Color(0.03, 0.05, 0.07, 0.60)
const COLOR_LABEL := Color(1.0, 1.0, 1.0, 0.98)
const COLOR_LABEL_SHADOW := Color(0.0, 0.0, 0.0, 0.85)

# Optional `map.terrain` rows (PvE terrain contract). "." ordinary floor,
# "#" static obstacle, "F" fixed ranged spawn on the floor.
const TERRAIN_FLOOR := "."
const TERRAIN_BLOCKED := "#"
const TERRAIN_FIXED := "F"

const COLOR_OBSTACLE_EDGE := Color(0.56, 0.64, 0.72, 0.32)
const COLOR_OBSTACLE_HATCH := Color(0.78, 0.84, 0.90, 0.10)
const COLOR_FIXED_FILL := Color(0.16, 0.86, 0.58, 0.24)
const COLOR_FIXED_EDGE := Color(0.42, 0.88, 0.80, 0.55)
const COLOR_FIXED_GLYPH := Color(0.62, 0.95, 0.88, 0.85)
const COLOR_FIXED_MARKER := Color(0.42, 0.90, 0.82, 0.95)

const CLASS_LABELS := {
	"tank": "坦",
	"warrior": "战",
	"mage": "法",
	"archer": "弓",
}

var _map: Dictionary = {}
var _points: Array = []
var _placement_markers: Array = []
var _cursor_time := 0.0
var _selected_point_id := ""
var _hovered_point_id := ""
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)
	_ensure_font()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if _hovered_point_id != "":
			_hovered_point_id = ""
			queue_redraw()


# --------------------------------------------------------------------------
# Public API (frozen by the contract)
# --------------------------------------------------------------------------

## Pushes a whole preview frame: one map, one wave's points, optional lineup.
## Everything is copied, so the caller may drop or mutate its data freely.
## A new preview starts at time 0 with no selected point.
func set_preview(map: Dictionary, points: Array, placements: Array = []) -> void:
	_map = map.duplicate(true)
	_points = _normalize_points(points)
	_placement_markers = _normalize_placements(placements)
	_cursor_time = 0.0
	_selected_point_id = ""
	_hovered_point_id = ""
	queue_redraw()


## Moves the read-only cursor. Time is the continuous preview time; the point
## state and the brightness are derived from it, never from a wall clock.
## An empty or unknown `selected_point_id` clears the selection.
func set_cursor(time: float, selected_point_id: String = "") -> void:
	_cursor_time = maxf(-0.2, time)
	_selected_point_id = selected_point_id
	if _selected_point_id != "" and _point_by_id(_selected_point_id).is_empty():
		_selected_point_id = ""
	queue_redraw()


func current_time() -> float:
	return _cursor_time


func current_point_id() -> String:
	return _selected_point_id


func point_ids() -> Array[String]:
	var ids: Array[String] = []
	for point in _points:
		ids.append(str(point.get("id", "")))
	return ids


## Local center of a point marker, or Vector2(-1, -1) when unknown.
func point_center(point_id: String) -> Vector2:
	var point := _point_by_id(point_id)
	if point.is_empty():
		return Vector2(-1.0, -1.0)
	return _center_of(point)


## View-local preview of the model's point_state for the current cursor:
## {generated, total, complete, brightness}. The board never depends on the
## model script; it recomputes the same contract formula from point.events.
func point_state(point_id: String) -> Dictionary:
	var point := _point_by_id(point_id)
	if point.is_empty():
		return {"generated": 0, "total": 0, "complete": false, "brightness": 0.0}
	return _state_for(point)


# --------------------------------------------------------------------------
# Data normalization (defensive copies of the contract dictionaries)
# --------------------------------------------------------------------------

func _normalize_points(points: Array) -> Array:
	var normalized: Array = []
	if points == null:
		return normalized
	for index in range(points.size()):
		var source = points[index]
		if not (source is Dictionary):
			continue
		var cell := _as_cell(source.get("cell", null))
		if cell.x < 0 or cell.y < 0:
			continue
		var point_id := str(source.get("id", ""))
		if point_id == "":
			point_id = _point_label(index)
		var events: Array = []
		var raw_events = source.get("events", [])
		if raw_events is Array:
			for raw_event in raw_events:
				if not (raw_event is Dictionary):
					continue
				var event_time := _num(raw_event.get("time", null), 0.0)
				var event_tick := _tick_from_time(event_time)
				if raw_event.has("tick") and raw_event["tick"] is int:
					event_tick = int(raw_event["tick"])
				elif raw_event.has("tick") and raw_event["tick"] is float:
					event_tick = int(raw_event["tick"])
				events.append({
					"tick": event_tick,
					"time": event_time,
					"point_id": str(raw_event.get("point_id", point_id)),
					"template_id": str(raw_event.get("template_id", "")),
					"count": int(_num(raw_event.get("count", null), 0.0)),
				})
		var total := -1
		if source.has("total") and (source["total"] is int or source["total"] is float):
			total = int(source["total"])
		if total < 0:
			total = 0
			for event in events:
				total += int(event["count"])
		normalized.append({
			"id": point_id,
			"cell": cell,
			"total": total,
			"events": events,
		})
	return normalized


func _normalize_placements(placements: Array) -> Array:
	var markers: Array = []
	if placements == null:
		return markers
	for entry in placements:
		if not (entry is Dictionary):
			continue
		var cell := _as_cell(entry.get("cell", null))
		if cell.x < 0 or cell.y < 0:
			cell = _as_cell(entry.get("position", null))
		if cell.x < 0 or cell.y < 0:
			continue
		markers.append({
			"cell": cell,
			"class_id": str(entry.get("class_id", "")),
		})
	return markers


# --------------------------------------------------------------------------
# Contract formulas
# --------------------------------------------------------------------------

func _tick_from_time(value: float) -> int:
	if value <= 0.0:
		return 0
	return int(ceil(value / STEP - 1e-6))


func _cursor_tick() -> int:
	return int(floor(_cursor_time / STEP + 1e-6))


func _state_for(point: Dictionary) -> Dictionary:
	var total := int(point.get("total", 0))
	var generated := 0
	var brightness := 0.0
	var cursor_tick := _cursor_tick()
	for event in point.get("events", []):
		if not (event is Dictionary):
			continue
		if int(event.get("tick", 0)) <= cursor_tick:
			generated += int(event.get("count", 0))
		var peak := 1.0 - absf(_cursor_time - float(event.get("time", 0.0))) / BRIGHTNESS_WINDOW
		if peak > brightness:
			brightness = peak
	generated = mini(generated, total)
	return {
		"generated": generated,
		"total": total,
		"complete": generated >= total,
		"brightness": clampf(brightness, 0.0, 1.0),
	}


# --------------------------------------------------------------------------
# Geometry
# --------------------------------------------------------------------------

func _map_width() -> int:
	return maxi(0, int(_num(_map.get("width", null), 0.0)))


func _map_height() -> int:
	return maxi(0, int(_num(_map.get("height", null), 0.0)))


## The map fills the available control area, so every legal map (up to 32x32)
## fits without zooming or panning. No size is hard-capped.
func _cell_size() -> float:
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		return 1.0
	var available_width := maxf(1.0, size.x - PADDING * 2.0)
	var available_height := maxf(1.0, size.y - PADDING * 2.0)
	return maxf(0.001, minf(available_width / float(width), available_height / float(height)))


func _board_origin() -> Vector2:
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		return Vector2.ZERO
	var cell := _cell_size()
	return (size - Vector2(float(width), float(height)) * cell) * 0.5


func _cell_rect(origin: Vector2, cell: float, coord: Vector2i) -> Rect2:
	return Rect2(
		origin + Vector2(float(coord.x), float(coord.y)) * cell,
		Vector2(cell, cell)
	)


func _cell_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _map_width() and cell.y < _map_height()


func _center_of(point: Dictionary) -> Vector2:
	var cell := _cell_size()
	var coord: Vector2i = point.get("cell", Vector2i.ZERO)
	return _board_origin() + (Vector2(coord) + Vector2(0.5, 0.5)) * cell


func _marker_radius(cell: float) -> float:
	return clampf(cell * MARKER_RADIUS_RATIO, MIN_MARKER_RADIUS, MAX_MARKER_RADIUS)


## Exact marker geometry: circles for passing spawn points, squares for fixed
## ones, so a fixed post stays distinguishable when a passing unit overlaps it.
## Both sides keep the same footprint radius; only the shape differs.
func _marker_rect(center: Vector2, radius: float) -> Rect2:
	return Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## Selection brackets sit outside a fixed square's corners so the square never
## hides the selection marker.
func _selection_reach(radius: float, fixed: bool) -> float:
	if fixed:
		return radius * sqrt(2.0) + 3.0
	return radius + 4.0


# --------------------------------------------------------------------------
# Terrain (`map.terrain`, read-only)
#
# Only the raw optional rows are read; a map without terrain keeps the previous
# drawing. "F" is a floor marker, never an obstacle: pins, selection, lineup
# markers and grid lines are all drawn after it.
# --------------------------------------------------------------------------

func terrain_rows() -> Array:
	var rows = _map.get("terrain", null)
	if rows is PackedStringArray:
		return Array(rows)
	if rows is Array:
		return rows
	return []


## Contract characters: "." ordinary, "#" static obstacle, "F" fixed spawn.
## Out-of-board cells report "#", matching the terrain contract for G1.
func terrain_kind_at(cell: Vector2i) -> String:
	if not _cell_in_bounds(cell):
		return TERRAIN_BLOCKED
	var rows := terrain_rows()
	if cell.y < 0 or cell.y >= rows.size():
		return TERRAIN_FLOOR
	var kind := _terrain_symbol(rows[cell.y], cell.x)
	if kind == TERRAIN_BLOCKED or kind == TERRAIN_FIXED:
		return kind
	return TERRAIN_FLOOR


func terrain_style(kind: String) -> Dictionary:
	match kind:
		TERRAIN_BLOCKED:
			return {
				"kind": TERRAIN_BLOCKED,
				"walkable": false,
				"fixed": false,
				"fill": COLOR_CELL_OBSTACLE,
				"edge": COLOR_OBSTACLE_EDGE,
				"inset": 0.055,
				"hatch": true,
				"dashed": false,
				"glyph": "",
			}
		TERRAIN_FIXED:
			return {
				"kind": TERRAIN_FIXED,
				"walkable": true,
				"fixed": true,
				"fill": COLOR_FIXED_FILL,
				"edge": COLOR_FIXED_EDGE,
				"inset": 0.02,
				"hatch": false,
				"dashed": true,
				"glyph": "F",
			}
	return {
		"kind": TERRAIN_FLOOR,
		"walkable": true,
		"fixed": false,
		"fill": Color(0.0, 0.0, 0.0, 0.0),
		"edge": Color(0.0, 0.0, 0.0, 0.0),
		"inset": 0.0,
		"hatch": false,
		"dashed": false,
		"glyph": "",
	}


func point_terrain_kind(point_id: String) -> String:
	var point := _point_by_id(point_id)
	if point.is_empty():
		return TERRAIN_FLOOR
	return terrain_kind_at(point.get("cell", Vector2i.ZERO))


## A point on an "F" cell is a fixed spawn post; adding units may walk over it.
func point_is_fixed(point_id: String) -> bool:
	return point_terrain_kind(point_id) == TERRAIN_FIXED


func _marker_is_fixed(marker: Dictionary) -> bool:
	if bool(marker.get("fixed", false)):
		return true
	return terrain_kind_at(marker.get("cell", Vector2i.ZERO)) == TERRAIN_FIXED


## One terrain character. Tolerates row arrays (single characters or 0/1) so a
## malformed or legacy-shaped field degrades to ordinary floor, never an error.
func _terrain_symbol(row, column: int) -> String:
	var symbol := ""
	if row is String or row is StringName:
		var line := String(row)
		if column < 0 or column >= line.length():
			return TERRAIN_FLOOR
		symbol = line.substr(column, 1)
	elif row is PackedStringArray:
		var parts: PackedStringArray = row
		if column < 0 or column >= parts.size():
			return TERRAIN_FLOOR
		symbol = parts[column]
	elif row is Array:
		var entries: Array = row
		if column < 0 or column >= entries.size():
			return TERRAIN_FLOOR
		var entry = entries[column]
		if entry is int:
			return TERRAIN_BLOCKED if int(entry) != 0 else TERRAIN_FLOOR
		if entry is float:
			return TERRAIN_BLOCKED if not is_zero_approx(float(entry)) else TERRAIN_FLOOR
		symbol = str(entry)
	else:
		return TERRAIN_FLOOR
	symbol = symbol.strip_edges()
	if symbol.is_empty():
		return TERRAIN_FLOOR
	symbol = symbol.substr(0, 1).to_upper()
	if symbol == TERRAIN_BLOCKED or symbol == TERRAIN_FIXED:
		return symbol
	return TERRAIN_FLOOR


# One hit zone equals the marker's cell: a click inside the point cell selects
# the nearest point whose center is within half a cell. Clicks elsewhere in the
# map never create a selection and never emit.
func _point_at(local_position: Vector2) -> String:
	var cell := _cell_size()
	var radius := maxf(_marker_radius(cell), cell * HIT_RADIUS_RATIO)
	var best_id := ""
	var best_distance := INF
	for point in _points:
		var center := _center_of(point)
		var distance := center.distance_to(local_position)
		if distance <= radius and distance < best_distance:
			best_distance = distance
			best_id = str(point.get("id", ""))
	return best_id


# --------------------------------------------------------------------------
# State helpers
# --------------------------------------------------------------------------

func _point_by_id(point_id: String) -> Dictionary:
	if point_id == "":
		return {}
	for point in _points:
		if str(point.get("id", "")) == point_id:
			return point
	return {}


func _point_style(point_id: String) -> Dictionary:
	var point := _point_by_id(point_id)
	if point.is_empty():
		var empty_style := _style_for_state({"complete": false, "brightness": 0.0})
		empty_style["fixed"] = false
		empty_style["shape"] = "circle"
		return empty_style
	var style := _style_for_state(_state_for(point))
	style["fixed"] = terrain_kind_at(point.get("cell", Vector2i.ZERO)) == TERRAIN_FIXED
	style["shape"] = "square" if bool(style["fixed"]) else "circle"
	return style


func _style_for_state(state: Dictionary) -> Dictionary:
	var complete: bool = bool(state.get("complete", false))
	var brightness: float = float(state.get("brightness", 0.0))
	return {
		"color": COLOR_COMPLETE if complete else COLOR_PENDING,
		"complete": complete,
		"dashed": not complete,
		"brightness": brightness,
		"alpha": lerpf(MIN_POINT_ALPHA, MAX_POINT_ALPHA, brightness),
	}


func _cell_is_player(coord: Vector2i) -> bool:
	if not _cell_in_bounds(coord):
		return false
	var rows = _map.get("deployment", [])
	if not (rows is Array or rows is PackedStringArray):
		return false
	if coord.y >= rows.size():
		return false
	var row = rows[coord.y]
	if row is Array or row is PackedStringArray:
		if coord.x >= row.size():
			return false
		return str(row[coord.x]) == "1"
	var line := str(row)
	if coord.x >= line.length():
		return false
	return line.substr(coord.x, 1) == "1"


func _class_label(class_id: String) -> String:
	var label := str(CLASS_LABELS.get(class_id, ""))
	if label != "":
		return label
	if class_id == "":
		return "?"
	return class_id.substr(0, 1).to_upper()


func _point_label(index: int) -> String:
	var label := ""
	var value := index
	while value >= 0:
		label = String.chr(65 + value % 26) + label
		value = value / 26 - 1
	return label


# --------------------------------------------------------------------------
# Input
# --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var hovered := _point_at(motion.position)
		if hovered != _hovered_point_id:
			_hovered_point_id = hovered
			queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	var point_id := _point_at(button.position)
	if point_id == "":
		return
	_selected_point_id = point_id
	_hovered_point_id = point_id
	queue_redraw()
	point_selected.emit(point_id)
	accept_event()


# --------------------------------------------------------------------------
# Drawing
# --------------------------------------------------------------------------

func _draw() -> void:
	_ensure_font()
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BOARD_BG)
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		_draw_centered_text("未配置地图", size * 0.5, 14, Color("8fa3b8"))
		return
	var cell := _cell_size()
	var origin := _board_origin()
	draw_rect(Rect2(origin, Vector2(float(width), float(height)) * cell), COLOR_BOARD_FILL)
	_draw_cells(origin, cell, width, height)
	_draw_grid(origin, cell, width, height)
	# Pins, lineup markers, hover and selection are drawn after the terrain, so
	# an obstacle or fixed floor marker can never hide them.
	_draw_placements(origin, cell)
	for point in _points:
		_draw_point(point, cell)
	_draw_hover(cell)
	_draw_selection(cell)


func _draw_cells(origin: Vector2, cell: float, width: int, height: int) -> void:
	for row in range(height):
		for column in range(width):
			var coord := Vector2i(column, row)
			var rect := _cell_rect(origin, cell, coord)
			var alternate := (coord.x + coord.y) % 2 == 1
			draw_rect(rect, COLOR_CELL_FLOOR_ALT if alternate else COLOR_CELL_FLOOR)
			var kind := terrain_kind_at(coord)
			if _cell_is_player(coord) and kind != TERRAIN_BLOCKED:
				draw_rect(rect, COLOR_CELL_PLAYER)
			if kind == TERRAIN_FLOOR:
				continue
			var style := terrain_style(kind)
			var inset := float(style.get("inset", 0.0)) * cell
			var inner := rect.grow(-inset)
			draw_rect(inner, style["fill"])
			if bool(style.get("hatch", false)):
				_draw_terrain_hatch(inner, COLOR_OBSTACLE_HATCH, maxf(1.0, cell * 0.03))
			var edge: Color = style["edge"]
			var edge_width := maxf(1.0, cell * 0.03)
			if bool(style.get("dashed", false)):
				_draw_dashed_rect(inner, edge, edge_width, maxf(2.0, cell * 0.14))
			else:
				draw_rect(inner, edge, false, edge_width)
			var glyph := str(style.get("glyph", ""))
			if glyph != "":
				# Corner glyph survives a pin or lineup marker over the cell.
				var font_size := int(clampf(cell * 0.26, 7.0, 13.0))
				var glyph_center := rect.position + Vector2(float(font_size) * 0.55 + 1.0, float(font_size) * 0.55 + 1.0)
				_draw_centered_text(glyph, glyph_center, font_size, COLOR_FIXED_GLYPH)


func _draw_terrain_hatch(rect: Rect2, color: Color, width: float) -> void:
	var low := rect.position.x + rect.position.y
	var high := rect.end.x + rect.end.y
	for index in range(1, 4):
		var offset := low + (high - low) * float(index) / 4.0
		var segment := _diagonal_segment(rect, offset)
		if segment.size() == 2:
			draw_line(segment[0], segment[1], color, width, true)


## Endpoints of the 45 degree line `x + y = offset` clipped to `rect`.
func _diagonal_segment(rect: Rect2, offset: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var top_x := offset - rect.position.y
	if top_x >= rect.position.x and top_x <= rect.end.x:
		points.append(Vector2(top_x, rect.position.y))
	var bottom_x := offset - rect.end.y
	if bottom_x >= rect.position.x and bottom_x <= rect.end.x:
		points.append(Vector2(bottom_x, rect.end.y))
	var left_y := offset - rect.position.x
	if left_y >= rect.position.y and left_y <= rect.end.y:
		points.append(Vector2(rect.position.x, left_y))
	var right_y := offset - rect.end.x
	if right_y >= rect.position.y and right_y <= rect.end.y:
		points.append(Vector2(rect.end.x, right_y))
	if points.size() > 2:
		var unique := PackedVector2Array()
		for point in points:
			var duplicate := false
			for kept in unique:
				if kept.distance_to(point) < 0.01:
					duplicate = true
					break
			if not duplicate:
				unique.append(point)
		return unique
	return points


func _draw_dashed_rect(rect: Rect2, color: Color, width: float, dash: float) -> void:
	var dash_length := maxf(1.0, dash)
	var top_left := rect.position
	var top_right := Vector2(rect.end.x, rect.position.y)
	var bottom_right := rect.end
	var bottom_left := Vector2(rect.position.x, rect.end.y)
	draw_dashed_line(top_left, top_right, color, width, dash_length, true, true)
	draw_dashed_line(top_right, bottom_right, color, width, dash_length, true, true)
	draw_dashed_line(bottom_right, bottom_left, color, width, dash_length, true, true)
	draw_dashed_line(bottom_left, top_left, color, width, dash_length, true, true)


func _draw_grid(origin: Vector2, cell: float, width: int, height: int) -> void:
	var board_width := float(width) * cell
	var board_height := float(height) * cell
	for column in range(width + 1):
		var x := origin.x + float(column) * cell
		draw_line(Vector2(x, origin.y), Vector2(x, origin.y + board_height), COLOR_GRID, 1.0)
	for row in range(height + 1):
		var y := origin.y + float(row) * cell
		draw_line(Vector2(origin.x, y), Vector2(origin.x + board_width, y), COLOR_GRID, 1.0)
	draw_rect(Rect2(origin, Vector2(board_width, board_height)), COLOR_BORDER, false, 1.0)


func _draw_placements(origin: Vector2, cell: float) -> void:
	var radius := maxf(3.0, cell * 0.30)
	for marker in _placement_markers:
		var coord: Vector2i = marker.get("cell", Vector2i.ZERO)
		if not _cell_in_bounds(coord):
			continue
		var center := _cell_rect(origin, cell, coord).get_center()
		var fixed := _marker_is_fixed(marker)
		if fixed:
			# Square = stationary (fixed) deployment; the round markers stay
			# passing units.
			var plate := _marker_rect(center, radius)
			draw_rect(plate, Color(COLOR_PLACEMENT.r, COLOR_PLACEMENT.g, COLOR_PLACEMENT.b, 0.28))
			draw_rect(plate, Color(COLOR_PLACEMENT.r, COLOR_PLACEMENT.g, COLOR_PLACEMENT.b, 0.62), false, 1.5)
		else:
			draw_circle(center, radius, Color(COLOR_PLACEMENT.r, COLOR_PLACEMENT.g, COLOR_PLACEMENT.b, 0.28))
			draw_arc(center, radius, 0.0, TAU, 24, Color(COLOR_PLACEMENT.r, COLOR_PLACEMENT.g, COLOR_PLACEMENT.b, 0.55), 1.5, true)
		var font_size := int(clampf(cell * 0.28, 8.0, 14.0))
		_draw_centered_text(_class_label(str(marker.get("class_id", ""))), center, font_size, Color(1.0, 1.0, 1.0, 0.55))


func _draw_point(point: Dictionary, cell: float) -> void:
	var center := _center_of(point)
	var point_id := str(point.get("id", ""))
	var style := _point_style(point_id)
	var color: Color = style["color"]
	var brightness: float = style["brightness"]
	var alpha: float = style["alpha"]
	var fixed := bool(style.get("fixed", false))
	var radius := _marker_radius(cell)
	var shape := _marker_rect(center, radius)
	if brightness > 0.001:
		if fixed:
			draw_rect(shape.grow(radius * 0.28), Color(color.r, color.g, color.b, 0.18 * brightness))
			draw_rect(shape.grow(radius * 0.14), Color(color.r, color.g, color.b, 0.24 * brightness))
		else:
			draw_circle(center, radius * GLOW_RADIUS_RATIO, Color(color.r, color.g, color.b, 0.18 * brightness))
			draw_circle(center, radius * 1.28, Color(color.r, color.g, color.b, 0.24 * brightness))
	if fixed:
		draw_rect(shape, COLOR_MARKER_BASE)
		draw_rect(shape, Color(color.r, color.g, color.b, alpha))
	else:
		draw_circle(center, radius, COLOR_MARKER_BASE)
		draw_circle(center, radius, Color(color.r, color.g, color.b, alpha))
	# Colour + outline dual encoding of the completion state (square outlines on
	# fixed posts, rings on passing spawn points).
	if style["complete"]:
		if fixed:
			draw_rect(shape, Color(color.r, color.g, color.b, 1.0), false, 2.5)
			draw_rect(shape.grow(-3.0), Color(color.r, color.g, color.b, 0.55), false, 1.0)
		else:
			draw_arc(center, radius, 0.0, TAU, 32, Color(color.r, color.g, color.b, 1.0), 2.5, true)
			draw_arc(center, radius - 3.0, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.55), 1.0, true)
	elif fixed:
		_draw_dashed_rect(shape, Color(color.r, color.g, color.b, 0.95), 2.0, maxf(3.0, radius * 0.45))
	else:
		_draw_dashed_ring(center, radius, color, 2.0, 16)
	var font_size := int(clampf(cell * 0.34, 9.0, 16.0))
	_draw_centered_text_shadow(str(point.get("id", "")), center, font_size, COLOR_LABEL, COLOR_LABEL_SHADOW)


func _draw_hover(cell: float) -> void:
	if _hovered_point_id == "":
		return
	var point := _point_by_id(_hovered_point_id)
	if point.is_empty():
		return
	var center := _center_of(point)
	var radius := _marker_radius(cell)
	if point_is_fixed(_hovered_point_id):
		draw_rect(_marker_rect(center, radius).grow(4.0), COLOR_HOVER, false, 1.5)
	else:
		draw_arc(center, radius + 4.0, 0.0, TAU, 28, COLOR_HOVER, 1.5, true)


func _draw_selection(cell: float) -> void:
	if _selected_point_id == "":
		return
	var point := _point_by_id(_selected_point_id)
	if point.is_empty():
		return
	var center := _center_of(point)
	var radius := _marker_radius(cell)
	var reach := _selection_reach(radius, point_is_fixed(_selected_point_id))
	var arm := maxf(4.0, radius * 0.55)
	for corner in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
		var tip: Vector2 = center + corner * reach
		draw_line(tip, tip + Vector2(-corner.x * arm, 0.0), COLOR_SELECTION, 2.5, true)
		draw_line(tip, tip + Vector2(0.0, -corner.y * arm), COLOR_SELECTION, 2.5, true)


func _draw_dashed_ring(center: Vector2, radius: float, color: Color, width: float, segments: int) -> void:
	var ring_color := Color(color.r, color.g, color.b, 0.95)
	for index in range(segments):
		if index % 2 == 1:
			continue
		var start_angle := TAU * float(index) / float(segments)
		var end_angle := TAU * float(index + 1) / float(segments)
		draw_arc(center, radius, start_angle, end_angle, 5, ring_color, width, true)


# --------------------------------------------------------------------------
# Text helpers
# --------------------------------------------------------------------------

func _ensure_font() -> void:
	if _font != null:
		return
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray([
		"Microsoft YaHei",
		"Noto Sans CJK SC",
		"Segoe UI",
		"sans-serif",
	])
	_font = system_font


func _draw_centered_text(text: String, center: Vector2, font_size: int, color: Color) -> void:
	if text.is_empty() or _font == null:
		return
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, float(font_size) * 0.34)
	draw_string(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_centered_text_shadow(text: String, center: Vector2, font_size: int, color: Color, shadow: Color) -> void:
	_draw_centered_text(text, center + Vector2(1.0, 1.0), font_size, shadow)
	_draw_centered_text(text, center, font_size, color)


# --------------------------------------------------------------------------
# Value helpers
# --------------------------------------------------------------------------

func _num(value, fallback: float) -> float:
	if value is int or value is float:
		return float(value)
	return fallback


func _as_cell(value) -> Vector2i:
	if value is Vector2i:
		return value if value.x >= 0 and value.y >= 0 else Vector2i(-1, -1)
	if value is Vector2:
		if value.x < 0.0 or value.y < 0.0:
			return Vector2i(-1, -1)
		return Vector2i(int(floor(value.x)), int(floor(value.y)))
	if value is Array and value.size() >= 2:
		var x := _num(value[0], -1.0)
		var y := _num(value[1], -1.0)
		if x < 0.0 or y < 0.0:
			return Vector2i(-1, -1)
		return Vector2i(int(floor(x)), int(floor(y)))
	return Vector2i(-1, -1)
