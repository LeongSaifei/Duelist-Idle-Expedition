extends Control

const PriestBoss := preload("res://tools/battle_lab/pve_v2/priest_boss.gd")
const TankBoss := preload("res://tools/battle_lab/pve_v2/tank_boss.gd")

## PvE v2 静态预览棋盘（worker D）。
##
## 只画一个已选波次的完整敌阵 + 当前准备阵容 + 一次 probe_unit 的结果：
## 双方射程圈、初始路线折线、追击目标。纯视图：无 _process、无计时器、无累积状态，
## 不会模拟移动/攻击/未来。所有数据由调用方通过 set_preview/set_selection 推入。
##
## 契约见 .local/tasks/pve_v2_20261028/API.md §4。

signal unit_selected(unit_id: String)

const PADDING := 10.0
const MARKER_RADIUS_RATIO := 0.34
const MIN_MARKER_RADIUS := 6.0
const MAX_MARKER_RADIUS := 24.0

const COLOR_BOARD_BG := Color("101821")
const COLOR_BOARD_FILL := Color("16202a")
const COLOR_CELL_FLOOR := Color(0.145, 0.185, 0.225, 0.95)
const COLOR_CELL_FLOOR_ALT := Color(0.125, 0.162, 0.200, 0.95)
const COLOR_CELL_DEPLOY := Color(0.24, 0.42, 0.70, 0.30)
const COLOR_CELL_OBSTACLE := Color(0.050, 0.072, 0.094, 0.98)
const COLOR_GRID := Color(1.0, 1.0, 1.0, 0.08)
const COLOR_BORDER := Color(1.0, 1.0, 1.0, 0.20)

const COLOR_RED := Color("ff7a6b")
const COLOR_BLUE := Color("6fb4ff")
const COLOR_RED_FILL := Color(0.65, 0.24, 0.20, 0.92)
const COLOR_BLUE_FILL := Color(0.20, 0.38, 0.66, 0.92)
const COLOR_SELECTION := Color("ffffff")
const COLOR_TARGET := Color("ffd166")
const COLOR_ROUTE := Color("4fd1a5")
const COLOR_RANGE := Color(0.55, 0.82, 1.0, 0.55)
const COLOR_RANGE_TARGET := Color(1.0, 0.82, 0.40, 0.55)
const COLOR_LABEL := Color(1.0, 1.0, 1.0, 0.98)
const COLOR_LABEL_SHADOW := Color(0.0, 0.0, 0.0, 0.85)
const COLOR_MUTED := Color(0.72, 0.80, 0.88, 0.78)
const COLOR_OBSTACLE_EDGE := Color(0.56, 0.64, 0.72, 0.32)

const TERRAIN_FLOOR := "."
const TERRAIN_BLOCKED := "#"

const CLASS_LABELS := {
	"tank": "坦",
	"warrior": "战",
	"mage": "法",
	"archer": "弓",
	"priest": "牧",
}

var _map: Dictionary = {}
var _units: Array = []
var _placements: Array = []
var _selected_unit_id := ""
var _probe: Dictionary = {}
var _hovered_unit_id := ""
var _font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)
	_ensure_font()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not _hovered_unit_id.is_empty():
		_hovered_unit_id = ""
		queue_redraw()


# --------------------------------------------------------------------------
# 固定公开 API
# --------------------------------------------------------------------------

## 推入一整帧静态预览：地图 + 当前波全部单位（敌我）+ 准备阵容标记。
## 全部深拷贝；新预览清除选中与 hover。placements 可为空（单位已含玩家时）。
func set_preview(map: Dictionary, units: Array, placements: Array = []) -> void:
	_map = map.duplicate(true)
	_units = _normalize_units(units)
	_placements = _normalize_placements(placements)
	_selected_unit_id = ""
	_probe = {}
	_hovered_unit_id = ""
	queue_redraw()


## 推入一次 probe_unit 结果：绘制双方射程、路线与目标。未知/空 unit_id 视为清除。
func set_selection(unit_id: String, probe: Dictionary) -> void:
	_selected_unit_id = unit_id
	_probe = probe.duplicate(true) if typeof(probe) == TYPE_DICTIONARY else {}
	queue_redraw()


func clear_selection() -> void:
	_selected_unit_id = ""
	_probe = {}
	queue_redraw()


## 当前地图地形行（只读副本）；地图无 terrain 时返回空数组。
func terrain_rows() -> Array:
	var rows = _map.get("terrain", null)
	if rows is Array:
		return (rows as Array).duplicate()
	if rows is PackedStringArray:
		return Array(rows)
	return []


## 契约地形字符："." / "#"；越界按 "#"（与地图合法性一致）。
func terrain_kind_at(cell: Vector2i) -> String:
	if not _cell_in_bounds(cell):
		return TERRAIN_BLOCKED
	var rows := terrain_rows()
	if cell.y < 0 or cell.y >= rows.size():
		return TERRAIN_FLOOR
	var row = rows[cell.y]
	if row is String or row is StringName:
		var line := String(row)
		if cell.x < 0 or cell.x >= line.length():
			return TERRAIN_FLOOR
		var symbol := line.substr(cell.x, 1)
		if symbol == TERRAIN_BLOCKED:
			return symbol
	return TERRAIN_FLOOR


func selected_unit_id() -> String:
	return _selected_unit_id


func unit_ids() -> Array[String]:
	var ids: Array[String] = []
	for unit in _units:
		ids.append(String(unit.get("unit_id", "")))
	return ids


## 单位格中心在本控件内的坐标；未知单位返回 (-1,-1)。
func unit_center(unit_id: String) -> Vector2:
	var unit := _unit_by_id(unit_id)
	if unit.is_empty():
		return Vector2(-1.0, -1.0)
	return _world_to_local(unit["position"])


# --------------------------------------------------------------------------
# 数据规范化（防御性副本）
# --------------------------------------------------------------------------

func _normalize_units(units: Array) -> Array:
	var output: Array = []
	if typeof(units) != TYPE_ARRAY:
		return output
	for raw_unit in units:
		if typeof(raw_unit) != TYPE_DICTIONARY:
			continue
		var unit: Dictionary = raw_unit
		var unit_id := String(unit.get("unit_id", unit.get("id", "")))
		if unit_id.is_empty():
			continue
		var cell := _as_cell(unit.get("cell", null))
		if cell.x < 0 or cell.y < 0:
			cell = _as_cell(unit.get("position", null))
		if cell.x < 0 or cell.y < 0:
			continue
		var body: Vector2 = unit.get("body_size", Vector2.ZERO)
		var mage_boss: bool = unit.get("mage_boss", false)
		var square: bool = mage_boss or unit.get("tank_boss", false) or unit.get("priest_boss", false)
		output.append({
			"unit_id": unit_id,
			"team": String(unit.get("team", "")),
			"class_id": String(unit.get("class_id", "")),
			"cell": cell,
			"position": Vector2(cell) + (body * 0.5 if square else Vector2(0.5, 0.5)),
			"range": float(unit.get("range", 0.0)),
			"body_size": body,
			"mage_boss": mage_boss,
			"tank_boss": unit.get("tank_boss", false),
			"priest_boss": unit.get("priest_boss", false),
			"square": square,
			"fixed": bool(unit.get("fixed", false)),
			"warrior_boss": unit.get("warrior_boss", false),
			"warrior_clone": unit.get("warrior_clone", false),
		})
	return output


func _normalize_placements(placements: Array) -> Array:
	var output: Array = []
	if typeof(placements) != TYPE_ARRAY:
		return output
	for raw_placement in placements:
		if typeof(raw_placement) != TYPE_DICTIONARY:
			continue
		var placement: Dictionary = raw_placement
		var cell := _as_cell(placement.get("cell", null))
		if cell.x < 0 or cell.y < 0:
			cell = _as_cell(placement.get("position", null))
		if cell.x < 0 or cell.y < 0:
			continue
		output.append({
			"class_id": String(placement.get("class_id", "")),
			"cell": cell,
		})
	return output


# --------------------------------------------------------------------------
# 几何
# --------------------------------------------------------------------------

func _map_width() -> int:
	return maxi(0, int(_map.get("width", 0)))


func _map_height() -> int:
	return maxi(0, int(_map.get("height", 0)))


## 棋盘铺满可用区域；32x32 也无需缩放。
func _cell_size() -> float:
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		return 1.0
	var available := size - Vector2(PADDING, PADDING) * 2.0
	available.x = maxf(1.0, available.x)
	available.y = maxf(1.0, available.y)
	return maxf(0.001, minf(available.x / float(width), available.y / float(height)))


func _board_origin() -> Vector2:
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		return Vector2.ZERO
	var cell := _cell_size()
	return (size - Vector2(float(width), float(height)) * cell) * 0.5


func _cell_rect(coord: Vector2i, origin: Vector2, cell: float) -> Rect2:
	return Rect2(origin + Vector2(float(coord.x), float(coord.y)) * cell, Vector2(cell, cell))


func _center_of_cell(coord: Vector2i) -> Vector2:
	var cell := _cell_size()
	return _board_origin() + (Vector2(float(coord.x) + 0.5, float(coord.y) + 0.5)) * cell


func _world_to_local(world: Vector2) -> Vector2:
	return _board_origin() + world * _cell_size()


func _cell_in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.y >= 0 and coord.x < _map_width() and coord.y < _map_height()


func _marker_radius(cell: float) -> float:
	return clampf(cell * MARKER_RADIUS_RATIO, MIN_MARKER_RADIUS, MAX_MARKER_RADIUS)


func _is_deployment_cell(coord: Vector2i) -> bool:
	if not _cell_in_bounds(coord):
		return false
	var rows = _map.get("deployment", null)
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


## 普通单位按所在格选择，方形首领可点击整个占地。
func _unit_at(local_position: Vector2) -> String:
	var cell := _cell_size()
	var origin := _board_origin()
	if cell <= 0.0:
		return ""
	var coord := Vector2i(
		int(floor((local_position.x - origin.x) / cell)),
		int(floor((local_position.y - origin.y) / cell))
	)
	return String(_unit_at_cell(coord).get("unit_id", ""))


func _unit_by_id(unit_id: String) -> Dictionary:
	if unit_id.is_empty():
		return {}
	for unit in _units:
		if String(unit.get("unit_id", "")) == unit_id:
			return unit
	return {}


func _unit_at_cell(coord: Vector2i) -> Dictionary:
	for unit in _units:
		var anchor: Vector2i = unit["cell"]
		var footprint := Vector2i(unit["body_size"]) if unit["square"] else Vector2i.ONE
		if Rect2i(anchor, footprint).has_point(coord):
			return unit
	return {}


# --------------------------------------------------------------------------
# 输入
# --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var hovered := _unit_at(motion.position)
		if hovered != _hovered_unit_id:
			_hovered_unit_id = hovered
			queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	var unit_id := _unit_at(button.position)
	if unit_id.is_empty():
		return
	_hovered_unit_id = unit_id
	queue_redraw()
	unit_selected.emit(unit_id)
	accept_event()


# --------------------------------------------------------------------------
# 绘制
# --------------------------------------------------------------------------

func _draw() -> void:
	_ensure_font()
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BOARD_BG)
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		_draw_centered_text("未配置地图", size * 0.5, 14, COLOR_MUTED)
		return
	var cell := _cell_size()
	var origin := _board_origin()
	draw_rect(Rect2(origin, Vector2(float(width), float(height)) * cell), COLOR_BOARD_FILL)
	_draw_cells(origin, cell, width, height)
	_draw_grid(origin, cell, width, height)
	_draw_ranges(cell)
	_draw_route(cell)
	_draw_placements(cell)
	for unit in _units:
		_draw_unit(unit, cell)
	_draw_selection(cell)
	_draw_target(cell)
	_draw_hint()


func _draw_cells(origin: Vector2, cell: float, width: int, height: int) -> void:
	for y in height:
		for x in width:
			var coord := Vector2i(x, y)
			var rect := _cell_rect(coord, origin, cell)
			var alternate := (x + y) % 2 == 1
			draw_rect(rect, COLOR_CELL_FLOOR_ALT if alternate else COLOR_CELL_FLOOR)
			if _is_deployment_cell(coord):
				draw_rect(rect, COLOR_CELL_DEPLOY)
			var kind := terrain_kind_at(coord)
			if kind == TERRAIN_BLOCKED:
				var inner := rect.grow(-cell * 0.06)
				draw_rect(inner, COLOR_CELL_OBSTACLE)
				draw_rect(inner, COLOR_OBSTACLE_EDGE, false, maxf(1.0, cell * 0.03))


func _draw_grid(origin: Vector2, cell: float, width: int, height: int) -> void:
	var board_size := Vector2(float(width), float(height)) * cell
	for x in width + 1:
		var px := origin.x + float(x) * cell
		draw_line(Vector2(px, origin.y), Vector2(px, origin.y + board_size.y), COLOR_GRID, 1.0)
	for y in height + 1:
		var py := origin.y + float(y) * cell
		draw_line(Vector2(origin.x, py), Vector2(origin.x + board_size.x, py), COLOR_GRID, 1.0)
	draw_rect(Rect2(origin, board_size), COLOR_BORDER, false, 1.0)


func _draw_ranges(cell: float) -> void:
	if _probe.is_empty():
		return
	var selected := _unit_by_id(_selected_unit_id)
	var target := _unit_by_id(String(_probe.get("target_id", "")))
	if not selected.is_empty():
		# 双方圈各用各单位自己的射程；调用方在 units[].range 里给出。
		# 未提供时被选单位退回 probe.range（probe 一定带被选单位的射程）。
		var selected_range := float(selected.get("range", 0.0))
		if selected_range <= 0.0:
			selected_range = float(_probe.get("range", 0.0))
		_draw_range_circle(selected, cell, selected_range, COLOR_RANGE)
	if not target.is_empty():
		_draw_range_circle(target, cell, float(target.get("range", 0.0)), COLOR_RANGE_TARGET)


func _draw_range_circle(unit: Dictionary, cell: float, range_value: float, color: Color) -> void:
	var radius := range_value * cell
	if radius <= 0.0:
		return
	var center := _world_to_local(unit["position"])
	draw_circle(center, radius, Color(color.r, color.g, color.b, 0.06))
	draw_arc(center, radius, 0.0, TAU, 64, Color(color.r, color.g, color.b, 0.72), 1.5, true)


func _draw_route(cell: float) -> void:
	if _probe.is_empty() or bool(_probe.get("in_range", false)):
		return
	var path := _probe_path().duplicate()
	# 核心路径不包含起点；绘制时补齐选中单位到第一个拐点/终点的线段。
	var selected := _unit_by_id(_selected_unit_id)
	var origin = _probe.get("position", selected.get("position", null))
	if origin is Vector2 and not path.is_empty() and (origin as Vector2).distance_to(path[0]) > 0.00001:
		path.push_front(origin)
	if path.is_empty():
		return
	var route_color := COLOR_ROUTE
	if path.size() == 1:
		draw_circle(_world_to_local(path[0]), maxf(2.0, cell * 0.08), route_color)
		return
	for index in path.size() - 1:
		var from := _world_to_local(path[index])
		var to := _world_to_local(path[index + 1])
		draw_line(from, to, Color(route_color.r, route_color.g, route_color.b, 0.38), maxf(2.0, cell * 0.10), true)
		draw_line(from, to, route_color, maxf(1.0, cell * 0.04), true)
	_draw_arrow(path[path.size() - 2], path[path.size() - 1], cell, route_color)


func _draw_arrow(from_world: Vector2, to_world: Vector2, cell: float, color: Color) -> void:
	var from := _world_to_local(from_world)
	var to := _world_to_local(to_world)
	var direction := (to - from)
	if direction.length() <= 0.001:
		return
	direction = direction.normalized()
	var size := maxf(5.0, cell * 0.16)
	var left := to - direction * size + Vector2(-direction.y, direction.x) * size * 0.55
	var right := to - direction * size + Vector2(direction.y, -direction.x) * size * 0.55
	draw_line(to, left, color, maxf(1.5, cell * 0.05), true)
	draw_line(to, right, color, maxf(1.5, cell * 0.05), true)


func _draw_placements(cell: float) -> void:
	var radius := maxf(3.0, cell * 0.30)
	for placement in _placements:
		var coord: Vector2i = placement.get("cell", Vector2i(-1, -1))
		if not _cell_in_bounds(coord):
			continue
		var center := _center_of_cell(coord)
		if not _unit_at_cell(coord).is_empty():
			continue
		draw_circle(center, radius, Color(COLOR_BLUE.r, COLOR_BLUE.g, COLOR_BLUE.b, 0.20))
		draw_arc(center, radius, 0.0, TAU, 24, Color(COLOR_BLUE.r, COLOR_BLUE.g, COLOR_BLUE.b, 0.62), 1.5, true)


func _draw_unit(unit: Dictionary, cell: float) -> void:
	var center := _center_of_cell(unit.get("cell", Vector2i(-1, -1)))
	var is_red := String(unit.get("team", "")) == "red"
	var radius := _marker_radius(cell)
	var fill := COLOR_RED_FILL if is_red else COLOR_BLUE_FILL
	var edge := COLOR_RED if is_red else COLOR_BLUE
	var body: Vector2 = unit.get("body_size", Vector2.ZERO) * cell
	if unit.get("warrior_boss", false):
		draw_circle(center, body.x * 0.5, Color("505861"))
		draw_arc(center, body.x * 0.5, 0.0, TAU, 36, Color("d0d6df"), 2.0, true)
		_draw_centered_text_shadow("影" if unit.get("warrior_clone", false) else "守", center, int(clampf(cell * 0.34, 9.0, 18.0)), COLOR_LABEL, COLOR_LABEL_SHADOW)
		return
	if body != Vector2.ZERO:
		var mage_boss: bool = unit.get("mage_boss", false)
		center = _world_to_local(unit["position"])
		var rect := Rect2(center - body * 0.5, body)
		var tank_boss: bool = unit.get("tank_boss", false)
		var fill_color := TankBoss.COLOR_BODY if tank_boss else (Color("352746") if mage_boss else Color("263441"))
		var edge_color := TankBoss.COLOR_EDGE if tank_boss else (Color("c28bff") if mage_boss else Color("ff9c68"))
		var label := "垒" if tank_boss else ("法" if mage_boss else "炮")
		if unit.get("priest_boss", false):
			fill_color = PriestBoss.COLOR_BODY
			edge_color = PriestBoss.COLOR_EDGE
			label = "碑"
		draw_rect(rect, fill_color)
		draw_rect(rect, edge_color, false, 2.0)
		_draw_centered_text_shadow(label, center, int(clampf(cell * 0.34, 9.0, 18.0)), COLOR_LABEL, COLOR_LABEL_SHADOW)
		return
	var hovered := String(unit.get("unit_id", "")) == _hovered_unit_id
	if hovered:
		draw_circle(center, radius + 3.0, Color(1.0, 1.0, 1.0, 0.18))
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 32, edge, 2.0, true)
	if unit.get("fixed", false):
		draw_rect(Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), Color(edge.r, edge.g, edge.b, 0.55), false, 1.0)
	var class_label := String(CLASS_LABELS.get(String(unit.get("class_id", "")), ""))
	if class_label.is_empty():
		class_label = "?"
	var font_size := int(clampf(cell * 0.34, 9.0, 18.0))
	_draw_centered_text_shadow(class_label, center, font_size, COLOR_LABEL, COLOR_LABEL_SHADOW)
	var id_size := int(clampf(cell * 0.20, 7.0, 12.0))
	_draw_centered_text_shadow(
		String(unit.get("unit_id", "")),
		center + Vector2(0.0, radius + float(id_size) * 0.8),
		id_size,
		COLOR_MUTED,
		COLOR_LABEL_SHADOW
	)


func _draw_selection(cell: float) -> void:
	var unit := _unit_by_id(_selected_unit_id)
	if unit.is_empty():
		return
	var center := _world_to_local(unit["position"])
	var radius := _marker_radius(cell)
	var reach := radius + maxf(4.0, cell * 0.10)
	var arm := maxf(4.0, radius * 0.55)
	for corner in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
		var tip: Vector2 = center + corner * reach
		draw_line(tip, tip + Vector2(-corner.x * arm, 0.0), COLOR_SELECTION, 2.5, true)
		draw_line(tip, tip + Vector2(0.0, -corner.y * arm), COLOR_SELECTION, 2.5, true)


func _draw_target(cell: float) -> void:
	var target_id := String(_probe.get("target_id", ""))
	if target_id.is_empty():
		return
	var target := _unit_by_id(target_id)
	if target.is_empty():
		return
	var center := _world_to_local(target["position"])
	var radius := _marker_radius(cell)
	var in_range := bool(_probe.get("in_range", false))
	var color := COLOR_TARGET if not in_range else Color("7dffb2")
	draw_arc(center, radius + maxf(4.0, cell * 0.10), 0.0, TAU, 40, color, 2.5, true)
	var font_size := int(clampf(cell * 0.20, 8.0, 12.0))
	var label_position := center + Vector2(0.0, -radius - float(font_size) * 1.3)
	_draw_centered_text_shadow("支援目标" if _probe.get("support", false) else "追击目标", label_position, font_size, color, COLOR_LABEL_SHADOW)


func _draw_hint() -> void:
	var font_size := 11
	var top := _board_origin() + Vector2(0.0, -_cell_size() * 0.02)
	if top.y < float(font_size) + 2.0:
		top.y = float(font_size) + 2.0
	_draw_text_shadow("点击任意单位：初始追击目标 / 初始路线 / 射程", Vector2(8.0, top.y), font_size, COLOR_MUTED)
	var bottom := _board_origin() + Vector2(0.0, float(_map_height()) * _cell_size() + float(font_size) + 4.0)
	if bottom.y > size.y - 4.0:
		bottom.y = size.y - 4.0
	_draw_text_shadow("红=己方 · 蓝=敌方 · 青线=实际初始路线", Vector2(8.0, bottom.y), font_size, COLOR_MUTED)


# --------------------------------------------------------------------------
# 工具
# --------------------------------------------------------------------------

func _probe_path() -> Array:
	var path = _probe.get("path", null)
	if path is Array and not (path as Array).is_empty():
		return path
	var route = _probe.get("route", null)
	if route is Dictionary:
		var route_path = (route as Dictionary).get("path", null)
		if route_path is Array:
			return route_path
	return []


func _as_cell(value) -> Vector2i:
	if value is Vector2i:
		return value if value.x >= 0 and value.y >= 0 else Vector2i(-1, -1)
	if value is Vector2:
		if value.x < 0.0 or value.y < 0.0:
			return Vector2i(-1, -1)
		return Vector2i(int(floor(value.x)), int(floor(value.y)))
	if value is Array and value.size() >= 2:
		var x = value[0]
		var y = value[1]
		if (x is int or x is float) and (y is int or y is float):
			if float(x) < 0.0 or float(y) < 0.0:
				return Vector2i(-1, -1)
			return Vector2i(int(floor(float(x))), int(floor(float(y))))
	return Vector2i(-1, -1)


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


func _draw_text_shadow(text: String, position: Vector2, font_size: int, color: Color) -> void:
	if text.is_empty() or _font == null:
		return
	draw_string(_font, position + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_LABEL_SHADOW)
	draw_string(_font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
