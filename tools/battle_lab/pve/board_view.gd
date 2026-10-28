extends Control
## Battle lab board view.
##
## Presentation and raw input forwarding only. It keeps copies of the map,
## the placements and the battle snapshot for drawing; it never validates
## deployment rules, never mutates placements and never emits signals while
## `editable` is false. The controller owns all of that.
##
## PvE point-circle snapshot: unit draw radius comes from the snapshot "radius"
## (PveSim compat field) or display body_size; the debug range ring is range
## alone because range already means attacker center -> target hurt edge.

signal cell_clicked(cell: Vector2i, button: int)
signal unit_dragged(unit_id: String, cell: Vector2i)

const PADDING := 8.0
const MAX_EFFECTS := 160
const DRAG_THRESHOLD_RATIO := 0.30
const DEFAULT_BODY_RADIUS := 0.3
const CLUSTER_DISTANCE := 0.05

const TEAM_COLOR_RED := Color(0.851, 0.325, 0.361, 1.0)
const TEAM_COLOR_BLUE := Color(0.290, 0.525, 0.847, 1.0)
const ACCENT_COLOR := Color(1.0, 0.820, 0.400, 1.0)

# Optional `map.terrain` rows (PvE terrain contract). "." is ordinary floor,
# "#" is a static obstacle, "F" is a floor-only fixed spawn marker.
const TERRAIN_FLOOR := "."
const TERRAIN_BLOCKED := "#"
const TERRAIN_FIXED := "F"

const TERRAIN_BLOCKED_FILL := Color(0.045, 0.070, 0.095, 0.94)
const TERRAIN_BLOCKED_EDGE := Color(0.60, 0.68, 0.76, 0.34)
const TERRAIN_BLOCKED_HATCH := Color(0.78, 0.84, 0.90, 0.10)
const TERRAIN_FIXED_FILL := Color(0.16, 0.86, 0.58, 0.22)
const TERRAIN_FIXED_EDGE := Color(0.42, 0.88, 0.80, 0.55)
const TERRAIN_FIXED_GLYPH := Color(0.62, 0.95, 0.88, 0.85)
const FIXED_UNIT_MARKER := Color(0.42, 0.90, 0.82, 0.95)

const CLASS_LABELS := {
	"tank": "坦",
	"warrior": "战",
	"mage": "法",
	"archer": "弓",
}

var map_data: Dictionary = {}
var placements: Array = []
var battle_snapshot: Dictionary = {}
var debug_enabled := true
var editable := false

var hovered_cell := Vector2i(-1, -1)
var selected_cell := Vector2i(-1, -1)
var selected_unit_id := ""

var _effects: Array = []
var _previous_projectile_position: Dictionary = {}
var _projectile_direction: Dictionary = {}

var _press_active := false
var _press_position := Vector2.ZERO
var _press_cell := Vector2i(-1, -1)
var _drag_unit_id := ""
var _drag_cell := Vector2i(-1, -1)
var _drag_position := Vector2.ZERO
var _drag_moved := false

var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)
	_ensure_font()


# Input state belongs to the GUI event stream. Viewport.push_input and embedded
# viewports need not update the global Input singleton. Clear abandoned drags
# on focus loss instead of canceling a valid press in every process frame.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_press_active = false
		_drag_unit_id = ""
		_drag_moved = false


func _process(delta: float) -> void:
	for index in range(_effects.size() - 1, -1, -1):
		var effect: Dictionary = _effects[index]
		var remaining := float(effect.get("life", 0.0)) - delta
		effect["life"] = remaining
		if remaining <= 0.0:
			_effects.remove_at(index)
	queue_redraw()


# --------------------------------------------------------------------------
# Public API (frozen by the contract)
# --------------------------------------------------------------------------

func configure(map: Dictionary) -> void:
	map_data = map.duplicate(true)
	hovered_cell = Vector2i(-1, -1)
	_press_active = false
	_drag_unit_id = ""
	_drag_moved = false
	queue_redraw()


func set_placements(list: Array) -> void:
	placements = list.duplicate(true)
	if selected_unit_id != "" and _placement_by_id(selected_unit_id).is_empty():
		selected_unit_id = ""
	queue_redraw()


func set_battle_snapshot(snapshot: Dictionary) -> void:
	battle_snapshot = snapshot.duplicate(true)
	_update_projectile_directions(battle_snapshot)
	queue_redraw()


func set_debug_enabled(enabled: bool) -> void:
	debug_enabled = enabled
	queue_redraw()


func set_editable(enabled: bool) -> void:
	editable = enabled
	if not editable:
		_press_active = false
		_drag_unit_id = ""
		_drag_moved = false
	queue_redraw()


func add_effect(event: Dictionary) -> void:
	if not (event is Dictionary):
		return
	var event_type := str(event.get("type", ""))
	match event_type:
		"damage":
			var damage_position: Vector2 = _as_vector(event.get("position", Vector2.ZERO))
			var amount := float(event.get("amount", 0.0))
			_push_effect({
				"kind": "popup",
				"position": damage_position,
				"text": "-%s" % str(amount).trim_suffix(".0"),
				"life": 0.85,
				"max_life": 0.85,
				"color": Color("ffd166"),
			})
		"hit":
			var hit_position: Vector2 = _as_vector(event.get("position", Vector2.ZERO))
			var aoe_radius := float(event.get("aoe_radius", 0.0))
			if aoe_radius > 0.0:
				_push_effect({
					"kind": "ring",
					"position": hit_position,
					"radius": aoe_radius,
					"life": 0.42,
					"max_life": 0.42,
					"color": Color("ff9f43"),
				})
			else:
				_push_effect({
					"kind": "spark",
					"position": hit_position,
					"radius": 0.18,
					"life": 0.18,
					"max_life": 0.18,
					"color": Color("ffe8a3"),
				})
		"death":
			if event.has("position"):
				_push_effect({
					"kind": "spark",
					"position": _as_vector(event.get("position", Vector2.ZERO)),
					"radius": 0.30,
					"life": 0.45,
					"max_life": 0.45,
					"color": Color("b8c2cc"),
				})
		_:
			pass


func clear_effects() -> void:
	_effects.clear()
	_previous_projectile_position.clear()
	_projectile_direction.clear()
	queue_redraw()


func set_selected_unit(unit_id: String) -> void:
	selected_unit_id = unit_id
	queue_redraw()


func set_selected_cell(cell: Vector2i) -> void:
	selected_cell = cell
	queue_redraw()


func get_selected_unit() -> String:
	return selected_unit_id


# --------------------------------------------------------------------------
# Input
# --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_update_hover(motion.position)
		_drag_position = motion.position
		_drag_cell = _cell_at(motion.position)
		if _press_active and _drag_unit_id != "" and not _drag_moved:
			if _press_position.distance_to(motion.position) >= _cell_size() * DRAG_THRESHOLD_RATIO:
				_drag_moved = true
		queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var button_event := event as InputEventMouseButton
	_update_hover(button_event.position)
	if button_event.button_index == MOUSE_BUTTON_LEFT:
		if button_event.pressed:
			_begin_press(button_event.position)
		else:
			_end_press(button_event.position)
		accept_event()
	elif button_event.button_index == MOUSE_BUTTON_RIGHT and button_event.pressed:
		if editable:
			var right_cell := _cell_at(button_event.position)
			if _cell_in_bounds(right_cell):
				selected_cell = right_cell
				queue_redraw()
				cell_clicked.emit(right_cell, MOUSE_BUTTON_RIGHT)
		accept_event()


func _begin_press(local_position: Vector2) -> void:
	_press_active = true
	_press_position = local_position
	_drag_position = local_position
	_drag_moved = false
	_press_cell = _cell_at(local_position)
	_drag_cell = _press_cell
	_drag_unit_id = ""
	if not editable or not _cell_in_bounds(_press_cell):
		return
	var unit := _unit_at_cell(_press_cell)
	if not unit.is_empty():
		_drag_unit_id = str(unit.get("id", ""))
		selected_unit_id = _drag_unit_id
		selected_cell = _press_cell
		queue_redraw()


func _end_press(local_position: Vector2) -> void:
	if not _press_active:
		return
	_press_active = false
	var release_cell := _cell_at(local_position)
	var dragged_unit := _drag_unit_id
	var moved := _drag_moved
	_drag_unit_id = ""
	_drag_moved = false
	queue_redraw()
	if not editable:
		return
	if dragged_unit != "" and moved and _cell_in_bounds(release_cell) and release_cell != _press_cell:
		unit_dragged.emit(dragged_unit, release_cell)
		return
	var click_cell := release_cell
	if not _cell_in_bounds(click_cell):
		click_cell = _press_cell
	if not _cell_in_bounds(click_cell):
		return
	selected_cell = click_cell
	if _unit_at_cell(click_cell).is_empty():
		selected_unit_id = ""
	queue_redraw()
	cell_clicked.emit(click_cell, MOUSE_BUTTON_LEFT)


func _update_hover(local_position: Vector2) -> void:
	hovered_cell = _cell_at(local_position)


# --------------------------------------------------------------------------
# Geometry helpers (recomputed from the current size, so resizing stays exact)
# --------------------------------------------------------------------------

func _cell_size() -> float:
	var map_width := int(map_data.get("width", 0))
	var map_height := int(map_data.get("height", 0))
	if map_width <= 0 or map_height <= 0:
		return 1.0
	var available_width := maxf(1.0, size.x - PADDING * 2.0)
	var available_height := maxf(1.0, size.y - PADDING * 2.0)
	return maxf(1.0, minf(available_width / float(map_width), available_height / float(map_height)))


func _board_origin() -> Vector2:
	var map_width := int(map_data.get("width", 0))
	var map_height := int(map_data.get("height", 0))
	if map_width <= 0 or map_height <= 0:
		return Vector2.ZERO
	var cell := _cell_size()
	var board_size := Vector2(float(map_width), float(map_height)) * cell
	return (size - board_size) * 0.5


func _world_to_screen(world_position: Vector2) -> Vector2:
	return _board_origin() + world_position * _cell_size()


func _screen_to_world(local_position: Vector2) -> Vector2:
	var cell := _cell_size()
	if cell <= 0.0:
		return Vector2.ZERO
	return (local_position - _board_origin()) / cell


func _cell_at(local_position: Vector2) -> Vector2i:
	var world := _screen_to_world(local_position)
	return Vector2i(int(floor(world.x)), int(floor(world.y)))


func _cell_in_bounds(cell: Vector2i) -> bool:
	var map_width := int(map_data.get("width", 0))
	var map_height := int(map_data.get("height", 0))
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_width and cell.y < map_height


func _cell_rect(origin: Vector2, cell_size_value: float, coord: Vector2i) -> Rect2:
	return Rect2(
		origin + Vector2(float(coord.x), float(coord.y)) * cell_size_value,
		Vector2(cell_size_value, cell_size_value)
	)


func _permission_at(cell: Vector2i) -> int:
	if not _cell_in_bounds(cell):
		return 0
	var rows = map_data.get("deployment", [])
	if rows == null or not (rows is Array or rows is PackedStringArray):
		return 0
	if rows.size() <= cell.y:
		return 0
	var row = rows[cell.y]
	if row is Array or row is PackedStringArray or row is PackedInt32Array:
		if cell.x >= row.size():
			return 0
		return int(str(row[cell.x]))
	var text := str(row)
	if cell.x >= text.length():
		return 0
	var symbol := text.substr(cell.x, 1)
	if not symbol.is_valid_int():
		return 0
	return int(symbol)


func _as_vector(value) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return Vector2.ZERO


## Draw radius from the point-circle data: PveSim supplies "radius" for legacy UI
## compatibility; without it derive from display body_size, then hurt_radius.
func _unit_draw_radius(unit: Dictionary) -> float:
	var raw_radius = unit.get("radius", null)
	if raw_radius is float or raw_radius is int:
		var direct := float(raw_radius)
		if is_finite(direct) and direct > 0.0:
			return direct
	var body_size := _as_vector(unit.get("body_size", Vector2.ZERO))
	var derived := maxf(body_size.x, body_size.y) * 0.5
	if is_finite(derived) and derived > 0.0:
		return derived
	var hurt := float(unit.get("hurt_radius", 0.0))
	if is_finite(hurt) and hurt > 0.0:
		return hurt
	return DEFAULT_BODY_RADIUS


# --------------------------------------------------------------------------
# Terrain (`map.terrain`, read-only)
#
# The board only reads the raw optional rows; it never normalizes, validates or
# saves them. A map without `terrain` (every legacy map) keeps the previous
# drawing exactly. "F" is a floor marker only: it changes no geometry, no input
# and no unit state, so passing units are never blocked by it.
# --------------------------------------------------------------------------

func terrain_rows() -> Array:
	var rows = map_data.get("terrain", null)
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
	if cell.y >= rows.size():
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
				"fill": TERRAIN_BLOCKED_FILL,
				"edge": TERRAIN_BLOCKED_EDGE,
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
				"fill": TERRAIN_FIXED_FILL,
				"edge": TERRAIN_FIXED_EDGE,
				"inset": 0.045,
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


# --------------------------------------------------------------------------
# Unit data
# --------------------------------------------------------------------------

func _placement_by_id(unit_id: String) -> Dictionary:
	for placement in placements:
		if placement is Dictionary and str(placement.get("id", "")) == unit_id:
			return placement
	return {}


func _unit_at_cell(cell: Vector2i) -> Dictionary:
	var fallback: Dictionary = {}
	for placement in placements:
		if not (placement is Dictionary):
			continue
		if _cell_of_position(_as_vector(placement.get("position", Vector2.ZERO))) != cell:
			continue
		if str(placement.get("id", "")) == selected_unit_id:
			return placement
		if fallback.is_empty():
			fallback = placement
	return fallback


func _cell_of_position(world_position: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_position.x)), int(floor(world_position.y)))


func _render_units() -> Array:
	var units: Array = []
	var status := str(battle_snapshot.get("status", "idle"))
	if status != "idle" and battle_snapshot.has("units"):
		var snapshot_units = battle_snapshot.get("units", [])
		if snapshot_units is Array:
			for unit in snapshot_units:
				if not (unit is Dictionary):
					continue
				# The model keeps corpses in its snapshot (hp 0, phase "dead");
				# they leave the board immediately, as the rules require.
				if float(unit.get("hp", 0.0)) <= 0.0:
					continue
				units.append({
					"id": str(unit.get("id", "")),
					"team": str(unit.get("team", "")),
					"class_id": str(unit.get("class_id", "")),
					"position": _as_vector(unit.get("position", Vector2.ZERO)),
					"radius": _unit_draw_radius(unit),
					"body_size": _as_vector(unit.get("body_size", Vector2.ZERO)),
					"hurt_shape": str(unit.get("hurt_shape", "circle")),
					"hp": float(unit.get("hp", 0.0)),
					"max_hp": float(unit.get("max_hp", 0.0)),
					"range": float(unit.get("range", 0.0)),
					"target_id": str(unit.get("target_id", "")),
					"phase": str(unit.get("phase", "")),
					"fixed": bool(unit.get("fixed", false)),
				})
		return units
	for placement in placements:
		if not (placement is Dictionary):
			continue
		units.append({
			"id": str(placement.get("id", "")),
			"team": str(placement.get("team", "")),
			"class_id": str(placement.get("class_id", "")),
			"position": _as_vector(placement.get("position", Vector2.ZERO)),
			"radius": _unit_draw_radius(placement),
			"body_size": _as_vector(placement.get("body_size", Vector2.ZERO)),
			"hurt_shape": str(placement.get("hurt_shape", "circle")),
			"hp": 0.0,
			"max_hp": 0.0,
			"range": 0.0,
			"target_id": "",
			"phase": "",
			"fixed": bool(placement.get("fixed", false)),
		})
	return units


## Units may legally overlap. Group identical positions and spread the members
## on a small ring in stable ID order so they stay visually distinguishable
## without introducing any collision or push logic.
func _cluster_info(units: Array) -> Dictionary:
	var sorted_units: Array = units.duplicate()
	sorted_units.sort_custom(func(a, b): return str(a.get("id", "")) < str(b.get("id", "")))
	var clusters: Array = []
	for unit in sorted_units:
		var unit_position: Vector2 = _as_vector(unit.get("position", Vector2.ZERO))
		var attached := false
		for cluster in clusters:
			var anchor: Vector2 = _as_vector(cluster[0].get("position", Vector2.ZERO))
			if anchor.distance_to(unit_position) <= CLUSTER_DISTANCE:
				cluster.append(unit)
				attached = true
				break
		if not attached:
			clusters.append([unit])
	var info := {}
	for cluster in clusters:
		var count: int = int(cluster.size())
		var ring_radius := 0.16
		if count > 4:
			ring_radius = 0.20
		for index in range(count):
			var member: Dictionary = cluster[index]
			var offset := Vector2.ZERO
			if count > 1:
				var angle := TAU * float(index) / float(count) - PI * 0.5
				offset = Vector2(cos(angle), sin(angle)) * ring_radius
			info[str(member.get("id", ""))] = {
				"offset": offset,
				"index": index + 1,
				"count": count,
			}
	return info


func _team_color(team: String) -> Color:
	if team == "red":
		return TEAM_COLOR_RED
	if team == "blue":
		return TEAM_COLOR_BLUE
	return Color(0.62, 0.67, 0.72, 1.0)


func _class_label(class_id: String) -> String:
	var label := str(CLASS_LABELS.get(class_id, ""))
	if label != "":
		return label
	if class_id == "":
		return "?"
	return class_id.substr(0, 1).to_upper()


func _update_projectile_directions(snapshot: Dictionary) -> void:
	var directions := {}
	var next_positions := {}
	var projectiles = snapshot.get("projectiles", [])
	if not (projectiles is Array):
		return
	for projectile in projectiles:
		if not (projectile is Dictionary):
			continue
		var projectile_id := str(projectile.get("id", ""))
		var projectile_position: Vector2 = _as_vector(projectile.get("position", Vector2.ZERO))
		var destination: Vector2 = _as_vector(projectile.get("destination", projectile_position))
		next_positions[projectile_id] = projectile_position
		var direction := destination - projectile_position
		if _previous_projectile_position.has(projectile_id):
			var delta_position: Vector2 = projectile_position - _as_vector(_previous_projectile_position[projectile_id])
			if delta_position.length() > 0.0001:
				direction = delta_position
		if direction.length() > 0.0001:
			directions[projectile_id] = direction.normalized()
		else:
			directions[projectile_id] = Vector2.RIGHT
	_previous_projectile_position = next_positions
	_projectile_direction = directions


func _push_effect(effect: Dictionary) -> void:
	_effects.append(effect)
	while _effects.size() > MAX_EFFECTS:
		_effects.remove_at(0)


# --------------------------------------------------------------------------
# Drawing
# --------------------------------------------------------------------------

func _draw() -> void:
	_ensure_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color("121a22"))
	var map_width := int(map_data.get("width", 0))
	var map_height := int(map_data.get("height", 0))
	if map_width <= 0 or map_height <= 0:
		_draw_centered_text("未配置地图", size * 0.5, 16, Color("8fa3b8"))
		return
	var cell := _cell_size()
	var origin := _board_origin()
	draw_rect(Rect2(origin, Vector2(float(map_width), float(map_height)) * cell), Color("1a232d"))
	_draw_deployment(origin, cell, map_width, map_height)
	# Terrain is a floor layer: pins, selection, range rings, bodies and health
	# bars are all drawn after it, so it can never hide them.
	_draw_terrain(origin, cell, map_width, map_height)
	_draw_grid(origin, cell, map_width, map_height)
	_draw_hover_and_selection(origin, cell)
	var units := _render_units()
	var cluster := _cluster_info(units)
	_draw_unit_overlays(units, cluster, cell)
	_draw_units(units, cluster, cell)
	_draw_projectiles(cell)
	_draw_effects(cell)
	_draw_drag_preview(origin, cell)


func _draw_deployment(origin: Vector2, cell: float, map_width: int, map_height: int) -> void:
	for row in range(map_height):
		for column in range(map_width):
			var coord := Vector2i(column, row)
			var permission := _permission_at(coord)
			var fill := Color(0.16, 0.20, 0.25, 0.55)
			if permission == 1:
				fill = Color(TEAM_COLOR_RED.r, TEAM_COLOR_RED.g, TEAM_COLOR_RED.b, 0.20)
			elif permission == 2:
				fill = Color(TEAM_COLOR_BLUE.r, TEAM_COLOR_BLUE.g, TEAM_COLOR_BLUE.b, 0.20)
			draw_rect(_cell_rect(origin, cell, coord), fill)


func _draw_terrain(origin: Vector2, cell: float, map_width: int, map_height: int) -> void:
	for row in range(map_height):
		for column in range(map_width):
			var coord := Vector2i(column, row)
			var kind := terrain_kind_at(coord)
			if kind == TERRAIN_FLOOR:
				continue
			var style := terrain_style(kind)
			var rect := _cell_rect(origin, cell, coord)
			var inset := float(style.get("inset", 0.0)) * cell
			var inner := rect.grow(-inset)
			draw_rect(inner, style["fill"])
			if bool(style.get("hatch", false)):
				_draw_terrain_hatch(inner, TERRAIN_BLOCKED_HATCH, maxf(1.0, cell * 0.03))
			var edge: Color = style["edge"]
			var edge_width := maxf(1.0, cell * 0.035)
			if bool(style.get("dashed", false)):
				_draw_dashed_rect(inner, edge, edge_width, maxf(2.0, cell * 0.16))
			else:
				draw_rect(inner, edge, false, edge_width)
			var glyph := str(style.get("glyph", ""))
			if glyph != "":
				# Corner glyph: stays readable while a passing unit covers the
				# middle of the fixed floor marker.
				var font_size := int(clampf(cell * 0.22, 7.0, 13.0))
				var glyph_center := rect.position + Vector2(float(font_size) * 0.55 + inset * 0.5, float(font_size) * 0.55 + inset * 0.5)
				_draw_centered_text(glyph, glyph_center, font_size, TERRAIN_FIXED_GLYPH)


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


func _draw_grid(origin: Vector2, cell: float, map_width: int, map_height: int) -> void:
	var grid_color := Color(1.0, 1.0, 1.0, 0.10)
	var board_width := float(map_width) * cell
	var board_height := float(map_height) * cell
	for column in range(map_width + 1):
		var x := origin.x + float(column) * cell
		draw_line(Vector2(x, origin.y), Vector2(x, origin.y + board_height), grid_color, 1.0)
	for row in range(map_height + 1):
		var y := origin.y + float(row) * cell
		draw_line(Vector2(origin.x, y), Vector2(origin.x + board_width, y), grid_color, 1.0)
	draw_rect(Rect2(origin, Vector2(board_width, board_height)), Color(1.0, 1.0, 1.0, 0.18), false, 1.0)


func _draw_hover_and_selection(origin: Vector2, cell: float) -> void:
	if _cell_in_bounds(hovered_cell):
		var hover_rect := _cell_rect(origin, cell, hovered_cell)
		draw_rect(hover_rect, Color(1.0, 1.0, 1.0, 0.07))
		if editable:
			draw_rect(hover_rect, Color(1.0, 1.0, 1.0, 0.35), false, 1.0)
	if _cell_in_bounds(selected_cell):
		draw_rect(
			_cell_rect(origin, cell, selected_cell),
			Color(ACCENT_COLOR.r, ACCENT_COLOR.g, ACCENT_COLOR.b, 0.85),
			false,
			2.0
		)


func _draw_unit_overlays(units: Array, cluster: Dictionary, cell: float) -> void:
	var centers := {}
	for unit in units:
		var unit_id := str(unit.get("id", ""))
		var info: Dictionary = cluster.get(unit_id, {})
		var offset: Vector2 = _as_vector(info.get("offset", Vector2.ZERO))
		centers[unit_id] = _world_to_screen(_as_vector(unit.get("position", Vector2.ZERO)) + offset)
	for unit in units:
		var unit_id := str(unit.get("id", ""))
		var center: Vector2 = centers.get(unit_id, Vector2.ZERO)
		var target_id := str(unit.get("target_id", ""))
		if target_id != "" and centers.has(target_id):
			var target_center: Vector2 = centers[target_id]
			draw_dashed_line(center, target_center, Color(1.0, 1.0, 1.0, 0.18), 1.2, 6.0)
		if not debug_enabled:
			continue
		var team_color: Color = _team_color(str(unit.get("team", "")))
		var body_radius := maxf(6.0, float(unit.get("radius", DEFAULT_BODY_RADIUS)) * cell)
		var attack_range := float(unit.get("range", 0.0))
		if attack_range > 0.0:
			# 新语义：range = 攻击者中心到目标受击边缘的距离，所以调试环半径就是 range，
			# 绝不再加自身 radius（旧圆形模型才这么做）。
			var range_pixels: float = attack_range * cell
			draw_arc(center, range_pixels, 0.0, TAU, 56, Color(team_color.r, team_color.g, team_color.b, 0.22), 1.0, true)
		draw_arc(center, body_radius, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.30), 1.0, true)


func _draw_units(units: Array, cluster: Dictionary, cell: float) -> void:
	var font_size := int(clampf(cell * 0.34, 9.0, 22.0))
	for unit in units:
		var unit_id := str(unit.get("id", ""))
		var info: Dictionary = cluster.get(unit_id, {})
		var offset: Vector2 = _as_vector(info.get("offset", Vector2.ZERO))
		var world_position: Vector2 = _as_vector(unit.get("position", Vector2.ZERO)) + offset
		var center: Vector2 = _world_to_screen(world_position)
		var body_radius := maxf(6.0, float(unit.get("radius", DEFAULT_BODY_RADIUS)) * cell)
		var team_color: Color = _team_color(str(unit.get("team", "")))
		var label: String = _class_label(str(unit.get("class_id", "")))
		var cluster_count := int(info.get("count", 1))
		if cluster_count > 1:
			label = label + str(int(info.get("index", 1)))
		var phase := str(unit.get("phase", ""))
		if phase == "windup":
			draw_arc(center, body_radius + 3.0, 0.0, TAU, 24, Color("ffe066"), 1.5, true)
		elif phase == "backswing":
			draw_arc(center, body_radius + 3.0, 0.0, TAU, 24, Color("8fa3b8"), 1.0, true)
		if bool(unit.get("fixed", false)):
			_draw_fixed_body(center, body_radius, team_color)
		else:
			draw_circle(center, body_radius, team_color)
			draw_arc(center, body_radius, 0.0, TAU, 24, Color(0.0, 0.0, 0.0, 0.55), 1.5, true)
		_draw_centered_text(label, center, font_size, Color(1.0, 1.0, 1.0, 0.95))
		var max_hp := float(unit.get("max_hp", 0.0))
		if max_hp > 0.0:
			var ratio := clampf(float(unit.get("hp", 0.0)) / max_hp, 0.0, 1.0)
			var bar_rect := unit_hp_bar_rect(center, body_radius, cell)
			draw_rect(bar_rect, Color(0.0, 0.0, 0.0, 0.65))
			var fill_color := Color("6dd36d")
			if ratio < 0.3:
				fill_color = Color("e05d5d")
			elif ratio < 0.6:
				fill_color = Color("e0c04a")
			draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), fill_color)
		if unit_id == selected_unit_id:
			draw_arc(center, body_radius + 5.0, 0.0, TAU, 28, ACCENT_COLOR, 2.5, true)
		if debug_enabled and max_hp > 0.0:
			var hp_text: String = "%s/%s" % [str(float(unit.get("hp", 0.0))).trim_suffix(".0"), str(max_hp).trim_suffix(".0")]
			_draw_centered_text(hp_text, center + Vector2(0.0, body_radius + 12.0), 10, Color(0.85, 0.9, 0.94, 0.85))


## Exact marker geometry of a fixed unit, shared by drawing and regression
## checks: a square body plus a short floor anchor below it.
func fixed_unit_marker(center: Vector2, body_radius: float) -> Dictionary:
	return {
		"rect": Rect2(center - Vector2(body_radius, body_radius), Vector2(body_radius, body_radius) * 2.0),
		"anchor": [
			center + Vector2(0.0, body_radius),
			center + Vector2(0.0, body_radius + maxf(2.0, body_radius * 0.30)),
		],
	}


## Shared health bar geometry; the fixed marker must never reach into it.
func unit_hp_bar_rect(center: Vector2, body_radius: float, cell: float) -> Rect2:
	var bar_width := maxf(18.0, body_radius * 2.2)
	var bar_height := maxf(3.0, cell * 0.06)
	return Rect2(
		center + Vector2(-bar_width * 0.5, -body_radius - bar_height - 6.0),
		Vector2(bar_width, bar_height)
	)


## Fixed units use a square body (passing units stay round) so a fixed post and
## a passing unit on the same cell remain distinguishable when they overlap.
func _draw_fixed_body(center: Vector2, body_radius: float, color: Color) -> void:
	var marker := fixed_unit_marker(center, body_radius)
	var body_rect: Rect2 = marker["rect"]
	var outline_width := maxf(1.0, body_radius * 0.10)
	draw_rect(body_rect, color)
	draw_rect(body_rect, Color(0.0, 0.0, 0.0, 0.55), false, outline_width)
	draw_rect(body_rect.grow(1.5), FIXED_UNIT_MARKER, false, 1.5)
	var anchor: Array = marker["anchor"]
	draw_line(anchor[0], anchor[1], FIXED_UNIT_MARKER, outline_width, true)


func _draw_projectiles(cell: float) -> void:
	var projectiles = battle_snapshot.get("projectiles", [])
	if not (projectiles is Array):
		return
	for projectile in projectiles:
		if not (projectile is Dictionary):
			continue
		var screen_position: Vector2 = _world_to_screen(_as_vector(projectile.get("position", Vector2.ZERO)))
		var kind := str(projectile.get("kind", "arrow"))
		if kind == "fireball":
			draw_circle(screen_position, maxf(3.0, cell * 0.11), Color("ff8a3d"))
			draw_circle(screen_position, maxf(1.5, cell * 0.05), Color("ffe6b0"))
			if debug_enabled:
				var aoe := float(projectile.get("aoe_radius", 0.0))
				if aoe > 0.0:
					var destination: Vector2 = _world_to_screen(_as_vector(projectile.get("destination", Vector2.ZERO)))
					draw_arc(destination, aoe * cell, 0.0, TAU, 32, Color(1.0, 0.62, 0.20, 0.40), 1.0, true)
		else:
			var direction: Vector2 = _as_vector(_projectile_direction.get(str(projectile.get("id", "")), Vector2.RIGHT))
			if direction.length() < 0.001:
				direction = Vector2.RIGHT
			var half_length := maxf(4.0, cell * 0.14)
			draw_line(
				screen_position - direction * half_length,
				screen_position + direction * half_length,
				Color("f2f2f2"),
				maxf(1.5, cell * 0.035)
			)


func _draw_effects(cell: float) -> void:
	for effect in _effects:
		if not (effect is Dictionary):
			continue
		var screen_position: Vector2 = _world_to_screen(_as_vector(effect.get("position", Vector2.ZERO)))
		var max_life := maxf(0.001, float(effect.get("max_life", 1.0)))
		var leftover := clampf(float(effect.get("life", 0.0)) / max_life, 0.0, 1.0)
		var color: Color = effect.get("color", Color(1.0, 1.0, 1.0, 1.0))
		match str(effect.get("kind", "")):
			"popup":
				var rise := (1.0 - leftover) * 0.7 * cell
				_draw_centered_text(
					str(effect.get("text", "")),
					screen_position + Vector2(0.0, -rise),
					int(clampf(cell * 0.30, 10.0, 18.0)),
					Color(color.r, color.g, color.b, leftover)
				)
			"ring":
				var ring_radius := float(effect.get("radius", 0.5)) * cell * (1.0 + (1.0 - leftover) * 0.20)
				draw_arc(screen_position, ring_radius, 0.0, TAU, 40, Color(color.r, color.g, color.b, leftover * 0.9), 2.0, true)
			"spark":
				var spark_radius := float(effect.get("radius", 0.2)) * cell * (1.0 - leftover * 0.5)
				draw_circle(screen_position, spark_radius, Color(color.r, color.g, color.b, leftover * 0.8))


func _draw_drag_preview(origin: Vector2, cell: float) -> void:
	if not _press_active or _drag_unit_id == "" or not _drag_moved:
		return
	if _cell_in_bounds(_drag_cell):
		var rect := _cell_rect(origin, cell, _drag_cell)
		draw_rect(rect, Color(ACCENT_COLOR.r, ACCENT_COLOR.g, ACCENT_COLOR.b, 0.12))
		draw_rect(rect, Color(ACCENT_COLOR.r, ACCENT_COLOR.g, ACCENT_COLOR.b, 0.85), false, 2.0)
	draw_circle(_drag_position, maxf(6.0, cell * DEFAULT_BODY_RADIUS), Color(1.0, 1.0, 1.0, 0.25))
	draw_line(_press_position, _drag_position, Color(1.0, 1.0, 1.0, 0.30), 1.0)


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
