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

const PriestBoss := preload("res://tools/battle_lab/pve_v2/priest_boss.gd")
const TankBoss := preload("res://tools/battle_lab/pve_v2/tank_boss.gd")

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
	"priest": "牧",
}

var map_data: Dictionary = {}
var placements: Array = []
var _battle_snapshot: Dictionary = {}
# Public callers receive an independent copy. Drawing reads the private view.
var battle_snapshot: Dictionary:
	get:
		return _battle_snapshot.duplicate(true)
	set(value):
		set_battle_snapshot(value)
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
	set_playback_view(snapshot.duplicate(true))


## Borrow a published, immutable-by-contract frame until the next redraw.
## Never mutate nested arrays or dictionaries here or in draw helpers.
func set_playback_view(snapshot: Dictionary) -> void:
	_battle_snapshot = snapshot
	_update_projectile_directions(_battle_snapshot)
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
		"priest_boss_cross_impact":
			_push_effect({"kind": "priest_boss_cross_impact", "position": event["position"], "angle": event["angle"], "life": 0.5, "max_life": 0.5})
		"tank_boss_impact":
			_push_effect({"kind": "tank_boss_impact", "position": event["position"], "life": 0.65, "max_life": 0.65})
		"tank_boss_poison_area":
			_push_effect({"kind": "tank_boss_poison_area", "position": event["position"],
				"radius": event["radius"], "life": 0.55, "max_life": 0.55})
		"tank_boss_summon":
			_push_effect({"kind": "ring", "position": event["position"], "radius": 0.45,
				"life": 0.6, "max_life": 0.6, "color": TankBoss.COLOR_EDGE})
		"warrior_laser":
			_push_effect({
				"kind": "warrior_laser", "position": event["position"], "destination": event["destination"],
				"life": 1.0, "max_life": 1.0,
			})
		"warrior_cone":
			_push_effect({
				"kind": "warrior_cone", "position": event["position"],
				"angle": event["angle"], "width": event["width"], "life": 0.55, "max_life": 0.55,
			})
		"mage_boss_enrage":
			_push_effect({"kind": "purple_wave", "position": event["position"], "life": 0.65, "max_life": 0.65})
		"mage_boss_minion_death_damage":
			_push_effect({
				"kind": "purple_link", "position": event["position"], "from": event["from"],
				"life": 0.35, "max_life": 0.35, "color": Color("c28bff"),
			})
			_push_effect({
				"kind": "popup", "position": event["position"], "text": "-%d" % int(event["amount"]),
				"life": 0.65, "max_life": 0.65, "color": Color("e1b5ff"),
			})
		"damage", "heal":
			var position := _as_vector(event.get("position", Vector2.ZERO))
			var amount := float(event.get("amount", 0.0))
			var healing := event_type == "heal"
			var color := Color("ffd166")
			if healing:
				color = Color("75efa0")
				if event.get("kind") == "priest_heal":
					_push_effect({"kind": "healing_link", "position": position,
						"from": event["from"], "life": 0.42, "max_life": 0.42, "color": color})
			elif event.get("kind") == TankBoss.POISON:
				color = TankBoss.COLOR_POISON
			elif event.get("kind") == TankBoss.NUKE:
				color = TankBoss.COLOR_BLAST
			elif event.get("kind") == "mage_boss_secondary_blast":
				color = Color("ff9dcf")
			_push_effect({
				"kind": "popup",
				"position": position,
				"text": ("+" if healing else "-") + str(amount).trim_suffix(".0"),
				"life": 0.85,
				"max_life": 0.85,
				"color": color,
			})
		"hit":
			var hit_position: Vector2 = _as_vector(event.get("position", Vector2.ZERO))
			var aoe_radius := float(event.get("aoe_radius", 0.0))
			if aoe_radius > 0.0:
				var ring_color := Color("ff9f43")
				match event.get("kind", ""):
					"warrior_rain":
						ring_color = Color("cbd1d9")
					PriestBoss.BASIC:
						ring_color = PriestBoss.COLOR_BASIC
					PriestBoss.MARK:
						ring_color = PriestBoss.COLOR_MARK
					"mage_boss_shell":
						ring_color = Color("cd92ff")
					"mage_boss_secondary_blast":
						ring_color = Color("ff89c4")
					"mage_boss_minion_death_blast":
						ring_color = Color("ff876e")
					TankBoss.RECOVERY, "mage_boss_heal":
						ring_color = Color("72edb1")
				_push_effect({
					"kind": "ring",
					"position": hit_position,
					"radius": aoe_radius,
					"life": 0.42,
					"max_life": 0.42,
					"color": ring_color,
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
	var status := str(_battle_snapshot.get("status", "idle"))
	if status != "idle" and _battle_snapshot.has("units"):
		var snapshot_units = _battle_snapshot.get("units", [])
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
			"mage_boss": bool(placement.get("mage_boss", false)),
			"tank_boss": bool(placement.get("tank_boss", false)),
			"priest_boss": bool(placement.get("priest_boss", false)),
			"warrior_boss": bool(placement.get("warrior_boss", false)),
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
	_draw_artillery_fields(cell, cluster)
	_draw_warrior_warnings(cell, cluster)
	_draw_tank_boss_aim(units, cell)
	_draw_priest_boss_warnings(units, cell)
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


func _draw_artillery_fields(cell: float, cluster: Dictionary) -> void:
	var fields: Array = _battle_snapshot.get("artillery", [])
	var sim_time := float(_battle_snapshot.get("tick", 0)) / 60.0
	for field in fields:
		var center := _world_to_screen(field["position"])
		var half: Vector2 = field["body_size"] * cell * 0.5
		var radius := float(field["aura_radius"]) * cell
		var points := PackedVector2Array()
		var corners := [Vector2(half.x, -half.y), half, Vector2(-half.x, half.y), -half]
		for corner in corners.size():
			for sample in range(13):
				var angle := (corner - 1.0 + sample / 12.0) * PI * 0.5
				points.append(center + corners[corner] + Vector2.from_angle(angle) * radius)
		draw_colored_polygon(points, Color(0.74, 0.34, 0.14, 0.13))
		points.append(points[0])
		draw_polyline(points, Color(1.0, 0.58, 0.28, 0.55), 1.5, true)

		_draw_artillery_phase(field, center, half, cell, sim_time)
		if field["phase"] == "windup":
			var target: Dictionary = field.get("windup_target", {})
			if not target.is_empty():
				var target_id: String = target["id"]
				var info: Dictionary = cluster.get(target_id, {})
				var target_position: Vector2 = target["position"] + _as_vector(info.get("offset", Vector2.ZERO))
				var aim := _world_to_screen(target_position)
				_draw_artillery_tracking(center, aim, target_id, cell, sim_time)
		elif field["aim"] is Vector2:
			var aim := _world_to_screen(field["aim"])
			draw_line(center, aim, Color(1.0, 0.48, 0.23, 0.40), 1.5, true)
			var marker := maxf(5.0, cell * 0.22)
			draw_arc(aim, marker, 0.0, TAU, 32, Color("ffb277"), 2.0, true)
			draw_line(aim - Vector2(marker, 0), aim + Vector2(marker, 0), Color("ffb277"), 1.5)
			draw_line(aim - Vector2(0, marker), aim + Vector2(0, marker), Color("ffb277"), 1.5)


func _draw_tank_boss_aim(units: Array, cell: float) -> void:
	var bosses: Dictionary = _battle_snapshot.get("tank_bosses", {})
	for state in bosses.values():
		var target_id: String = state["target_id"]
		if target_id.is_empty():
			continue
		var origin := _world_to_screen(state["position"])
		for unit in units:
			if unit["id"] != target_id:
				continue
			var aim := _world_to_screen(unit["position"])
			var color := Color(TankBoss.COLOR_BLAST, 0.65 + 0.3 * sin(float(_battle_snapshot.get("tick", 0)) * 0.30))
			draw_line(origin, aim, color, 2.0, true)
			draw_arc(aim, cell * 0.41, 0.0, TAU, 32, color, 3.0, true)
			break


func _draw_priest_boss_warnings(units: Array, cell: float) -> void:
	var bosses: Dictionary = _battle_snapshot.get("priest_bosses", {})
	var pulse := 0.7 + 0.25 * sin(float(_battle_snapshot.get("tick", 0)) * 0.22)
	for state in bosses.values():
		if state.get("basic") is Vector2:
			_draw_priest_circle(_world_to_screen(state["basic"]), PriestBoss.BASIC_RADIUS * cell, PriestBoss.COLOR_BASIC, pulse)
		if state.get("cross") is Vector2:
			_draw_priest_cross(_world_to_screen(state["cross"]), float(state["cross_angle"]), cell, pulse)
		for unit in units:
			if unit["id"] in state.get("marks", []):
				_draw_priest_circle(_world_to_screen(unit["position"]), PriestBoss.MARK_RADIUS * cell, PriestBoss.COLOR_MARK, pulse)


func _draw_priest_circle(center: Vector2, radius: float, color: Color, opacity: float) -> void:
	draw_circle(center, radius, Color(color, opacity * 0.24))
	draw_arc(center, radius, 0.0, TAU, 48, Color(color, opacity), 2.5, true)


func _draw_priest_cross(center: Vector2, angle: float, cell: float, opacity: float) -> void:
	var board := Rect2(_board_origin(), Vector2(map_data["width"], map_data["height"]) * cell)
	var clip := PackedVector2Array([
		board.position, Vector2(board.end.x, board.position.y),
		board.end, Vector2(board.position.x, board.end.y),
	])
	var reach := board.size.length()
	var width := PriestBoss.CROSS_HALF_WIDTH * cell
	var axis := Vector2.from_angle(angle)
	for direction: Vector2 in [axis, axis.orthogonal()]:
		var span := direction * reach
		var offset := direction.orthogonal() * width
		var strip := PackedVector2Array([
			center - span - offset, center + span - offset,
			center + span + offset, center - span + offset,
		])
		for polygon in Geometry2D.intersect_polygons(strip, clip):
			if polygon.size() < 3:
				continue
			draw_colored_polygon(polygon, Color(PriestBoss.COLOR_CROSS, opacity * 0.38))
			polygon.append(polygon[0])
			draw_polyline(polygon, Color(PriestBoss.COLOR_CROSS, opacity), 2.0, true)


func _draw_nuke_rings(center: Vector2, cell: float, opacity: float) -> void:
	var board := Rect2(_board_origin(), Vector2(map_data["width"], map_data["height"]) * cell)
	draw_rect(board, Color(TankBoss.COLOR_BLAST, opacity * 0.06))
	draw_rect(board, Color(TankBoss.COLOR_BLAST, opacity * 0.30), false, 2.0)
	for i in TankBoss.RADII.size():
		var color := Color(TankBoss.COLOR_BLAST, opacity * lerpf(0.95, 0.32, float(i) / (TankBoss.RADII.size() - 1)))
		draw_arc(center, TankBoss.RADII[i] * cell, 0.0, TAU, 64, color, 2.0, true)


func _draw_artillery_phase(field: Dictionary, center: Vector2, half: Vector2, cell: float, sim_time: float) -> void:
	var color := Color("ffba65")
	var title := "炮击蓄力"
	match field["phase"]:
		"ready":
			title = "蓄力完成 · 待命"
		"firing":
			color = Color("ff5c55")
			title = "炮击发射"
		"cooldown":
			color = Color("65bfff")
			title = "炮击冷却"
	var remaining := float(field["phase_remaining"])
	var progress := 1.0 - clampf(remaining / float(field["phase_duration"]), 0.0, 1.0)
	var pulse := 0.55 + 0.25 * sin(sim_time * lerpf(7.0, 22.0, progress))
	var ring := maxf(half.x, half.y) + cell * 0.25
	draw_arc(center, ring, 0.0, TAU, 48, Color(color, pulse * 0.65), 2.0, true)
	if progress > 0.0:
		draw_arc(center, ring, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, color, 3.0, true)
	var caption := title if field["phase"] == "ready" else "%s %.1fs" % [title, ceilf(remaining * 10.0) * 0.1]
	_draw_centered_text(caption, center + Vector2(0, half.y + 16.0), 13, color)


func _draw_artillery_tracking(center: Vector2, aim: Vector2, target_id: String, cell: float, sim_time: float) -> void:
	var marker := maxf(13.0, cell * 0.48)
	var pulse := 0.5 + 0.5 * sin(sim_time * TAU * 1.5)
	var shadow := Color("20160f")
	var gold := Color("ffd873").lerp(Color("fff4c2"), pulse)
	draw_dashed_line(center, aim, shadow, 6.0, 10.0, true, true)
	draw_dashed_line(center, aim, gold, 3.0, 10.0, true, true)
	draw_arc(aim, marker + lerpf(3.0, 9.0, 1.0 - pulse), 0.0, TAU, 40, Color(gold, 0.2 + pulse * 0.55), 3.0, true)
	draw_arc(aim, marker, 0.0, TAU, 40, shadow, 7.0, true)
	draw_arc(aim, marker, 0.0, TAU, 40, gold, 3.5, true)
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(aim + direction * (marker - 4.0), aim + direction * (marker + 3.0), gold, 3.0, true)
	var label := "瞄准 " + target_id
	var label_position := aim + Vector2(0, marker + 13.0)
	_draw_centered_text(label, label_position + Vector2(1, 1), 15, shadow)
	_draw_centered_text(label, label_position, 15, gold)


func _draw_units(units: Array, cluster: Dictionary, cell: float) -> void:
	var burning := {}
	for field in _battle_snapshot.get("artillery", []):
		var affected: Dictionary = field.get("burning", {})
		for unit_id in affected:
			var prior: Dictionary = burning.get(unit_id, {})
			if int(affected[unit_id]["damage"]) >= int(prior.get("damage", 0)):
				burning[unit_id] = affected[unit_id]
	var bosses: Dictionary = _battle_snapshot.get("mage_bosses", {})
	var warrior_bosses: Dictionary = _battle_snapshot.get("warrior_bosses", {})
	var tank_bosses: Dictionary = _battle_snapshot.get("tank_bosses", {})
	var priest_bosses: Dictionary = _battle_snapshot.get("priest_bosses", {})
	var poisoned := {}
	for state in tank_bosses.values():
		for id in state["poisoned"]:
			poisoned[id] = true
	var totem_ids := {}
	var clone_states := {}
	for state in warrior_bosses.values():
		for clone_id in state.get("clone_ids", []):
			clone_states[clone_id] = state
		for totem_id in state.get("totem_ids", []):
			totem_ids[totem_id] = true
	var tick := int(_battle_snapshot.get("tick", 0))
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
		var mage_boss: Dictionary = bosses.get(unit_id, {})
		var is_mage_boss := not mage_boss.is_empty() or bool(unit.get("mage_boss", false))
		var is_rectangle := String(unit.get("hurt_shape", "")) == "rect"
		if warrior_bosses.has(unit_id) or bool(unit.get("warrior_boss", false)):
			var state: Dictionary = warrior_bosses.get(unit_id, {})
			var shielded: bool = state.get("stage") == "totems"
			draw_circle(center, body_radius, Color("31343d") if shielded else Color("505861"))
			draw_arc(center, body_radius, 0.0, TAU, 40, Color("a6a8cb") if shielded else Color("d0d6df"), 2.5, true)
			draw_circle(center, body_radius * 0.64, Color("353a42"))
			label = "守"
			if not state.is_empty():
				_draw_warrior_timer(center, body_radius, state)
		elif clone_states.has(unit_id):
			var state: Dictionary = clone_states[unit_id]
			var shielded: bool = state.get("stage") == "totems"
			var aiming_laser: bool = state.get("phase") == "windup" and state.get("skill") == "laser"
			draw_circle(center, body_radius, Color("28313e") if shielded else Color("47505d"))
			draw_arc(center, body_radius, 0.0, TAU, 36, Color("dcecff") if aiming_laser else Color("8290a2"), 2.0, true)
			label = "影"
		elif totem_ids.has(unit_id):
			var diamond := PackedVector2Array([center + Vector2.UP * body_radius, center + Vector2.RIGHT * body_radius,
				center + Vector2.DOWN * body_radius, center + Vector2.LEFT * body_radius])
			draw_colored_polygon(diamond, Color("636a78"))
			diamond.append(diamond[0])
			draw_polyline(diamond, Color("d2c5b4"), 2.0, true)
			label = "图"
		elif priest_bosses.has(unit_id) or bool(unit.get("priest_boss", false)):
			var body_size: Vector2 = unit["body_size"] * cell
			var body := Rect2(center - body_size * 0.5, body_size)
			var state: Dictionary = priest_bosses.get(unit_id, {})
			var hardened: bool = state.get("hardened", false)
			draw_rect(body, PriestBoss.COLOR_BODY)
			draw_rect(body, PriestBoss.COLOR_ARMOR if hardened else PriestBoss.COLOR_EDGE, false, 3.5 if hardened else 2.5)
			draw_rect(body.grow(-5.0), Color(PriestBoss.COLOR_EDGE, 0.6), false, 1.5)
			if hardened:
				draw_rect(body.grow(-10.0), Color(PriestBoss.COLOR_ARMOR, 0.25))
			label = "碑"
		elif tank_bosses.has(unit_id) or bool(unit.get("tank_boss", false)):
			var body_size: Vector2 = unit["body_size"] * cell
			var body := Rect2(center - body_size * 0.5, body_size)
			draw_rect(body, TankBoss.COLOR_BODY)
			draw_rect(body, TankBoss.COLOR_EDGE, false, 2.5)
			draw_rect(body.grow(-5.0), Color("3c8a62"), false, 1.5)
			draw_circle(center, cell * 0.34, Color("285c3f"))
			var tank_state: Dictionary = tank_bosses.get(unit_id, {})
			var progress := float(tank_state.get("windup_progress", 0.0))
			if progress > 0.0:
				draw_arc(center, cell * 0.57, -PI * 0.5, -PI * 0.5 + TAU * progress, 40, TankBoss.COLOR_BLAST, 3.0, true)
			label = "垒"
		elif is_mage_boss:
			var body_size: Vector2 = unit["body_size"] * cell
			var body := Rect2(center - body_size * 0.5, body_size)
			body_radius = body_size.y * 0.5
			draw_rect(body, Color("352746"))
			draw_rect(body, Color("c28bff"), false, 2.5)
			draw_rect(body.grow(-5.0), Color("7951a8"), false, 1.5)
			draw_circle(center, cell * 0.27, Color("8d5bbc"))
			label = "法"
			if bool(mage_boss.get("show_enrage", false)):
				_draw_mage_boss_timer(body, mage_boss)
		elif is_rectangle:
			var body_size: Vector2 = unit["body_size"] * cell
			var body := Rect2(center - body_size * 0.5, body_size)
			draw_rect(body, Color("263441"))
			draw_rect(body, Color("ff9c68"), false, 2.5)
			draw_rect(body.grow(-4.0), Color("5f6b77"), false, 1.5)
			for side in [-1, 1]:
				var rail := center + Vector2(side * body_size.x * 0.33, 0)
				draw_line(rail - Vector2(0, body_size.y * 0.35), rail + Vector2(0, body_size.y * 0.35), Color("ad704d"), 3.0)
			_draw_artillery_turret(unit_id, center, cell)
			label = "炮"
		elif bool(unit.get("fixed", false)):
			_draw_fixed_body(center, body_radius, team_color)
		else:
			draw_circle(center, body_radius, team_color)
		if not is_rectangle:
			draw_arc(center, body_radius, 0.0, TAU, 24, Color(0.0, 0.0, 0.0, 0.55), 1.5, true)
		if poisoned.has(unit_id):
			draw_arc(center, body_radius + 4.0, 0.0, TAU, 32, TankBoss.COLOR_POISON, 2.2, true)
			_draw_centered_text("毒", center + Vector2(body_radius + 6.0, body_radius + 3.0), 12, TankBoss.COLOR_POISON)
		if burning.has(unit_id):
			_draw_burning_unit(center, body_radius, burning[unit_id], tick)
		_draw_centered_text(label, center, font_size, Color(1.0, 1.0, 1.0, 0.95))
		var max_hp := float(unit.get("max_hp", 0.0))
		if max_hp > 0.0 and not clone_states.has(unit_id):
			var ratio := clampf(float(unit.get("hp", 0.0)) / max_hp, 0.0, 1.0)
			var bar_rect := unit_hp_bar_rect(center, body_radius, cell)
			draw_rect(bar_rect, Color(0.0, 0.0, 0.0, 0.65))
			var fill_color := Color("6dd36d")
			if ratio < 0.3:
				fill_color = Color("e05d5d")
			elif ratio < 0.6:
				fill_color = Color("e0c04a")
			draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), fill_color)
			if not mage_boss.is_empty():
				var pending := minf(ratio, float(mage_boss["queued_damage"]) / max_hp)
				if pending > 0.0:
					var band := Rect2(bar_rect.position + Vector2(bar_rect.size.x * (ratio - pending), 0), Vector2(bar_rect.size.x * pending, bar_rect.size.y))
					draw_rect(band, Color(0.81, 0.55, 1.0, 0.72))
		if unit_id == selected_unit_id:
			draw_arc(center, body_radius + 5.0, 0.0, TAU, 28, ACCENT_COLOR, 2.5, true)
		if debug_enabled and max_hp > 0.0 and not clone_states.has(unit_id):
			var hp: float = unit.get("hp", 0.0)
			var hp_text := "%s/%s" % [str(hp).trim_suffix(".0"), str(max_hp).trim_suffix(".0")]
			if _battle_snapshot.has("artillery"):
				hp_text = "%.0f/%.0f" % [hp, max_hp]
			_draw_centered_text(hp_text, center + Vector2(0.0, body_radius + 12.0), 10, Color(0.85, 0.9, 0.94, 0.85))


func _draw_warrior_timer(center: Vector2, radius: float, state: Dictionary) -> void:
	var phases := {"windup": "前摇", "firing": "释放", "cooldown": "冷却", "stunned": "瘫痪 · 易伤"}
	var colors := {"windup": Color("ddc197"), "firing": Color("f7f7fa"),
		"cooldown": Color("94a9c2"), "stunned": Color("c7a6f3")}
	var phase: String = state["phase"]
	var color: Color = colors.get(phase, Color.WHITE)
	var ratio := clampf(float(state["remaining_ticks"]) / float(state["duration_ticks"]), 0.0, 1.0)
	draw_arc(center, radius + 5.0, 0.0, TAU, 48, Color("292c34"), 4.0, true)
	draw_arc(center, radius + 5.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, color, 3.0, true)
	_draw_centered_text("%s %.1fs" % [phases.get(phase, ""), float(state["remaining_ticks"]) / 60.0],
		center + Vector2(0.0, radius + 26.0), 12, color)


func _draw_warrior_warnings(cell: float, cluster: Dictionary) -> void:
	var states: Dictionary = _battle_snapshot.get("warrior_bosses", {})
	var sim_time := float(_battle_snapshot.get("tick", 0)) / 60.0
	for state in states.values():
		if not bool(state.get("alive", false)) or state.get("phase") != "windup":
			continue
		var skill: String = state["skill"]
		if skill == "laser":
			var duration := int(state["duration_ticks"])
			var elapsed := duration - int(state["remaining_ticks"])
			_draw_warrior_laser_warnings(state["targets"], int(state["laser_slots"]), elapsed, cell, cluster)
		elif skill == "rain":
			var start := _board_origin()
			var extent := cell * Vector2(float(map_data["width"]), float(map_data["height"]))
			draw_rect(Rect2(start, extent).grow(-1.0), Color(0.9, 0.85, 0.72, 0.65), false, 1.5)
			_draw_centered_text("全图弹幕", _world_to_screen(state["position"]) - Vector2(0.0, cell * 1.05), 13, Color("e0c2a0"))
		elif skill == "cone":
			for target in state["targets"]:
				var origin: Vector2 = target["source"]
				var position: Vector2 = target["position"]
				var target_id: String = target["id"]
				var info: Dictionary = cluster.get(target_id, {})
				var source := _world_to_screen(origin)
				var aim := _world_to_screen(position + _as_vector(info.get("offset", Vector2.ZERO)))
				var angle := (position - origin).angle()
				draw_colored_polygon(_warrior_cone_polygon(origin, angle, float(state["cone_angle"])),
					Color(0.82, 0.83, 0.88, 0.08))
				_draw_artillery_tracking(source, aim, target_id, cell, sim_time)
				_draw_centered_text(str(target["order"]), source - Vector2(0.0, cell * 0.95), 15, Color("e0c2a0"))

func _draw_warrior_laser_warnings(targets: Array, slots: int, elapsed: int, cell: float, cluster: Dictionary) -> void:
	const SLOT_TICKS := 30
	var cycle := posmod(elapsed, (slots + 1) * SLOT_TICKS)
	var order := cycle / float(SLOT_TICKS)
	var opacity := sin(fposmod(order, 1.0) * PI)
	for target in targets:
		if int(floor(order)) + 1 != int(target["order"]):
			continue
		var info: Dictionary = cluster.get(target["id"], {})
		var aim := _world_to_screen(target["position"] + _as_vector(info.get("offset", Vector2.ZERO)))
		var radius := maxf(12.0, cell * 0.46)
		var color := Color(0.83, 0.9, 1.0, opacity)
		draw_arc(aim, radius, 0.0, TAU, 36, Color(0.12, 0.15, 0.2, opacity), 5.0, true)
		draw_arc(aim, radius, 0.0, TAU, 36, color, 2.5, true)
		_draw_centered_text("激光 %d" % target["order"], aim - Vector2(0.0, radius + 10.0), 13, color)


func _warrior_cone_polygon(origin: Vector2, angle: float, width: float) -> PackedVector2Array:
	var vertices := PackedVector2Array([_world_to_screen(origin)])
	for i in range(33):
		var direction := Vector2.from_angle(angle - width * 0.5 + width * float(i) / 32.0)
		var border := INF
		if absf(direction.x) > 0.00001:
			border = minf(border, ((float(map_data["width"]) if direction.x > 0.0 else 0.0) - origin.x) / direction.x)
		if absf(direction.y) > 0.00001:
			border = minf(border, ((float(map_data["height"]) if direction.y > 0.0 else 0.0) - origin.y) / direction.y)
		vertices.append(_world_to_screen(origin + direction * border))
	return vertices


func _draw_mage_boss_timer(body: Rect2, state: Dictionary) -> void:
	var ratio := 1.0 - clampf(float(state["remaining_ticks"]) / float(state["duration_ticks"]), 0.0, 1.0)
	var bar := Rect2(Vector2(body.position.x, body.end.y + 5.0), Vector2(body.size.x, 5.0))
	var color := Color("d9a0ff") if state["enraged"] else Color("b689ed")
	draw_rect(bar, Color("211831"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), color)
	_draw_centered_text("震荡波 %.1fs" % (float(state["remaining_ticks"]) / 60.0), bar.get_center() + Vector2(0, 13), 12, color)


func _draw_burning_unit(center: Vector2, radius: float, burn: Dictionary, tick: int) -> void:
	var intensity := clampf((float(burn["damage"]) - 2.0) / 6.0, 0.0, 1.0)
	var pulse := float(burn["pulse"])
	var foot := center + Vector2(0, radius * 0.62)
	var color := Color("ffb353").lerp(Color("ff6031"), intensity)
	draw_circle(foot, radius * lerpf(0.83, 1.35, intensity), Color(color, 0.15 + intensity * 0.12 + pulse * 0.15))
	var count := 2 + floori(intensity * 2.0)
	for index in count:
		var side := -1.0 if index % 2 == 0 else 1.0
		var spread := 0.80 + floorf(index / 2.0) * 0.37
		var base := foot + Vector2(side * radius * spread, radius * 0.24)
		var sway := sin(tick * 0.23 + index * 2.1)
		var height := radius * (0.52 + intensity * 0.60 + pulse * 0.20 + sway * 0.10)
		var width := radius * lerpf(0.22, 0.31, intensity)
		var tip := base + Vector2(sway * width * 0.7, -height)
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-width, 0), base + Vector2(-width * 0.6, -height * 0.56),
			tip, base + Vector2(width, -height * 0.25), base + Vector2(width * 0.6, 0),
		]), color)
		draw_line(base + Vector2(0, -1), base.lerp(tip, 0.52), Color("ffe4a2"), maxf(1.0, width * 0.5), true)
		var ember_age := float((tick + index * 9) % 24) / 24.0
		draw_circle(tip + Vector2(sway * width, -height * ember_age), maxf(1.0, width * 0.34), Color(color, 1.0 - ember_age))


func _draw_artillery_turret(unit_id: String, center: Vector2, cell: float) -> void:
	for field in _battle_snapshot.get("artillery", []):
		if field["id"] != unit_id:
			continue
		var direction := Vector2.DOWN
		if field["aim"] is Vector2:
			direction = (_world_to_screen(field["aim"]) - center).normalized()
		var recoil := float(field["recoil"])
		var turret := center + direction * cell * (0.37 - recoil * 0.14)
		var muzzle := turret + direction * cell * 0.55
		draw_line(turret, muzzle, Color("151d26"), maxf(5.0, cell * 0.23), true)
		draw_line(turret, muzzle, Color("a27b60"), maxf(3.0, cell * 0.13), true)
		if recoil > 0.0:
			draw_circle(muzzle, cell * (0.14 + recoil * 0.12), Color(1.0, 0.68, 0.28, recoil))
		return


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
	var projectiles = _battle_snapshot.get("projectiles", [])
	if not (projectiles is Array):
		return
	for projectile in projectiles:
		if not (projectile is Dictionary):
			continue
		var screen_position: Vector2 = _world_to_screen(_as_vector(projectile.get("position", Vector2.ZERO)))
		var kind := str(projectile.get("kind", "arrow"))
		if kind == TankBoss.NUKE:
			var landing := _world_to_screen(projectile["destination"])
			_draw_nuke_rings(landing, cell, 0.78)
			var direction := (landing - screen_position).normalized()
			draw_line(screen_position - direction * cell * 0.46, screen_position, TankBoss.COLOR_EDGE, 4.0, true)
			draw_circle(screen_position, maxf(4.0, cell * 0.14), TankBoss.COLOR_BLAST)
		elif kind == "boss_shell":
			var landing := _world_to_screen(projectile["destination"])
			var blast := float(projectile["aoe_radius"]) * cell
			var direction := (landing - screen_position).normalized()
			draw_circle(landing, blast, Color(1.0, 0.28, 0.12, 0.10))
			draw_arc(landing, blast, 0.0, TAU, 36, Color(1.0, 0.42, 0.25, 0.78), 1.5, true)
			draw_line(screen_position - direction * cell * 0.34, screen_position, Color("f17435"), 3.0, true)
			draw_circle(screen_position, maxf(3.0, cell * 0.12), Color("ff9a48"))
			draw_circle(screen_position, maxf(2.0, cell * 0.06), Color("fff0cf"))
		elif kind == "warrior_rain":
			var landing := _world_to_screen(projectile["destination"])
			draw_arc(landing, float(projectile["aoe_radius"]) * cell, 0.0, TAU, 30, Color(0.78, 0.82, 0.87, 0.48), 1.5, true)
			draw_line(screen_position - Vector2(0.0, cell * 0.5), screen_position, Color("b7c1cd"), 2.0, true)
			draw_circle(screen_position, maxf(2.0, cell * 0.07), Color("ecedf2"))
		elif kind == "mage_boss_shell":
			draw_circle(screen_position, maxf(4.0, cell * 0.13), Color("9056dc"))
			draw_circle(screen_position, maxf(2.0, cell * 0.065), Color("f0c7ff"))
		elif kind == "fireball":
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
			"priest_boss_cross_impact":
				_draw_priest_cross(screen_position, float(effect["angle"]), cell, leftover)
			"tank_boss_impact":
				_draw_nuke_rings(screen_position, cell, leftover)
			"tank_boss_poison_area":
				var radius := float(effect["radius"]) * cell
				draw_circle(screen_position, radius, Color(TankBoss.COLOR_POISON, leftover * 0.23))
				draw_arc(screen_position, radius, 0.0, TAU, 48, Color(TankBoss.COLOR_POISON, leftover), 2.0, true)
			"warrior_cone":
				draw_colored_polygon(_warrior_cone_polygon(effect["position"], effect["angle"], effect["width"]),
					Color(0.83, 0.85, 0.9, leftover * 0.40))
			"warrior_laser":
				var target := _world_to_screen(effect["destination"])
				draw_line(screen_position, target, Color(0.62, 0.69, 0.79, leftover * 0.38), 10.0, true)
				draw_line(screen_position, target, Color(0.92, 0.95, 1.0, leftover), 2.0, true)
			"purple_wave":
				var board := Rect2(_board_origin(), Vector2(float(map_data["width"]), float(map_data["height"])) * cell)
				draw_rect(board, Color(0.65, 0.30, 0.94, leftover * 0.25))
				var border := Rect2(screen_position, Vector2.ZERO).grow(board.size.length() * (1.0 - leftover))
				draw_rect(board.intersection(border), Color(0.78, 0.43, 1.0, leftover * 0.55), false, 3.0)
			"healing_link", "purple_link":
				var start := _world_to_screen(_as_vector(effect["from"]))
				draw_line(start, screen_position, Color(color, leftover), 1.5, true)
				if effect.get("kind") == "healing_link":
					draw_arc(screen_position, cell * 0.30, 0.0, TAU, 30, Color(color, leftover), 2.0, true)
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
