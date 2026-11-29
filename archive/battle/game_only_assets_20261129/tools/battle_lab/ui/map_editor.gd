extends Control
## Local map editor overlay.
##
## The editor owns a detached draft document. It never writes files except through
## an explicit Save As, never mutates the parent lab data, and never calls the
## simulation/playback. The shared map_documents/map_legality helpers remain the
## single source of truth for strict validation and diagonal-gap detection.
##
## Public API:
##   open_document(document) / get_document()
##   paint_cell(cell, brush) / resize_map(width, height)
##   validate_document() / save_document(path) / load_document(path)

signal apply_requested(document: Dictionary)
signal back_requested()

const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Documents = preload("res://tools/battle_lab/scripts/map_documents.gd")
const Legality = preload("res://tools/battle_lab/scripts/map_legality.gd")
const BoardScript = preload("res://tools/battle_lab/ui/board.gd")

const MIN_DIM := 1
const MAX_DIM := 32
const BOARD_MARGIN := 18.0
const BRUSH_ORDER := ["wall", "ground", "fixed", "red", "blue", "neutral"]
const BRUSH_LABELS := {
	"wall": "障碍墙  #",
	"ground": "地面  .",
	"fixed": "固定平台  F",
	"red": "红方部署  1",
	"blue": "蓝方部署  2",
	"neutral": "禁止部署  0",
}
const BRUSH_SHORT := {
	"wall": "障碍墙",
	"ground": "地面",
	"fixed": "固定平台",
	"red": "红方部署",
	"blue": "蓝方部署",
	"neutral": "禁止部署",
}
const BRUSH_COLORS := {
	"wall": Color("8fa0ad"),
	"ground": Color("7fae8b"),
	"fixed": Color("9fb3c8"),
	"red": Color("ec6069"),
	"blue": Color("60a5ef"),
	"neutral": Color("b8c4cc"),
}
const MELEE_CLASSES := ["tank", "warrior"]

const COL_BG := Color("0b1117")
const COL_PANEL := Color("111a22")
const COL_PANEL_DARK := Color("0d141c")
const COL_BORDER := Color("26333f")
const COL_TEXT := Color("d9e2ea")
const COL_MUTED := Color("8fa0ad")
const COL_GOOD := Color("6fcf97")
const COL_WARN := Color("ffb454")
const COL_BAD := Color("ec6069")
const COL_RED := Color("ec6069")
const COL_BLUE := Color("60a5ef")
const COL_NEUTRAL := Color("8fa0ad")
const COL_WALL := Color("566575")
const COL_FIXED := Color("3a4a58")
const COL_GROUND := Color("1c2a34")


## Red outline overlay drawn on top of the read-only board. The overlay computes
## the same fitted grid rectangle as board.gd so it never edits or depends on
## board private state.
class GapOverlay:
	extends Control

	const MARGIN := 18.0
	const BAD := Color("ec6069")

	var gaps: Array = []
	var dims: Vector2i = Vector2i.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_gaps(new_gaps: Array, new_dims: Vector2i) -> void:
		gaps = new_gaps
		dims = new_dims
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if gaps.is_empty() or dims.x <= 0 or dims.y <= 0:
			return
		var available := size - Vector2(MARGIN, MARGIN) * 2.0
		if available.x <= 1.0 or available.y <= 1.0:
			return
		var cell_size := minf(available.x / float(dims.x), available.y / float(dims.y))
		if not is_finite(cell_size) or cell_size <= 0.0:
			return
		var map_px := Vector2(float(dims.x), float(dims.y)) * cell_size
		var origin := (size - map_px) * 0.5
		if get_parent().has_method("grid_geometry"):
			var geometry: Rect2=get_parent().grid_geometry()
			origin=geometry.position
			cell_size=geometry.size.x/dims.x
		for raw in gaps:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var gap: Dictionary = raw
			var top_left_value = gap.get("top_left", null)
			var corner_value = gap.get("corner", null)
			if typeof(top_left_value) != TYPE_VECTOR2I or typeof(corner_value) != TYPE_VECTOR2I:
				continue
			var top_left: Vector2i = top_left_value
			var corner: Vector2i = corner_value
			var rect := Rect2(
				origin + Vector2(top_left) * cell_size,
				Vector2(2.0, 2.0) * cell_size
			)
			draw_rect(rect, Color(BAD, 0.12), true)
			draw_rect(rect, BAD, false, 2.0)
			var cross := origin + Vector2(corner) * cell_size
			var arm := clampf(cell_size * 0.26, 3.0, 11.0)
			draw_line(cross - Vector2(arm, arm), cross + Vector2(arm, arm), BAD, 2.5, true)
			draw_line(cross + Vector2(arm, -arm), cross - Vector2(arm, -arm), BAD, 2.5, true)
			var walls_raw = gap.get("walls", [])
			if typeof(walls_raw) == TYPE_ARRAY:
				for wall in walls_raw:
					if typeof(wall) != TYPE_VECTOR2I:
						continue
					var wall_cell: Vector2i = wall
					var wall_center := origin + (Vector2(wall_cell) + Vector2(0.5, 0.5)) * cell_size
					draw_arc(wall_center, clampf(cell_size * 0.2, 2.5, 7.0), 0.0, TAU, 20, BAD, 1.5, true)


var data: Dictionary = {}

var _brush: String = "wall"
var _active_brush: String = "wall"
var _painting: bool = false
var _last_cell: Vector2i = Vector2i(-1, -1)
var _last_removed: int = 0
var _last_blocked: bool = false

var _status_message: String = "草稿模式：所有修改只在本面板；返回会丢弃草稿。"
var _status_color: Color = COL_MUTED
var _errors: Array[String] = []

var _board: Control = null
var _overlay: Control = null
var _header_label: Label = null
var _name_edit: LineEdit = null
var _width_spin: SpinBox = null
var _height_spin: SpinBox = null
var _messages: RichTextLabel = null
var _error_count_label: Label = null
var _save_dialog: FileDialog = null
var _load_dialog: FileDialog = null
var _brush_buttons: Dictionary = {}

var _syncing_ui: bool = false


func _ready() -> void:
	set_process_input(true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build_ui()
	if data.is_empty():
		data = _sanitize_draft({})
	_sync_controls()
	_refresh_board()
	_refresh_validation()


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Replace the draft with a deep copy. Invalid in-memory documents are accepted so
## the author can repair them; a malformed map skeleton is normalized only enough
## to keep the canvas editable.
func open_document(document: Dictionary) -> void:
	data = _sanitize_draft(document)
	_painting = false
	_last_cell = Vector2i(-1, -1)
	_sync_controls()
	var errors := validate_document()
	var map_data: Dictionary = data.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if errors.is_empty():
		_set_status(
			"草稿已载入（%d×%d）。修改仅在本面板，应用或另存前不会触碰原文件。" % [width, height],
			COL_GOOD
		)
	else:
		_set_status(
			"草稿已载入（%d×%d），存在 %d 项校验问题；可继续修复，应用/保存会被拒绝。" % [width, height, errors.size()],
			COL_WARN
		)
	_refresh_board()
	_report_validation(errors)
	_painting = false


## Deep-copy isolation: callers may keep or modify the returned document freely.
func get_document() -> Dictionary:
	return data.duplicate(true)


## Paint one grid cell with a named brush. Out-of-board cells are a no-op.
func paint_cell(cell: Vector2i, brush: String) -> void:
	_paint_cells([cell], brush, false)


## Resize the draft grid. Overlapping cells are preserved; new cells are ground
## with deployment 0. Shrinking clips out-of-bounds placements and reports counts.
func resize_map(width: int, height: int) -> Array[String]:
	var errors: Array[String] = []
	if data.is_empty():
		data = _sanitize_draft({})
	if width < MIN_DIM or width > MAX_DIM:
		errors.append("宽度必须在 %d 到 %d 之间。" % [MIN_DIM, MAX_DIM])
	if height < MIN_DIM or height > MAX_DIM:
		errors.append("高度必须在 %d 到 %d 之间。" % [MIN_DIM, MAX_DIM])
	if not errors.is_empty():
		_set_status("尺寸调整被拒绝：" + errors[0], COL_WARN)
		_show_issue_errors(errors)
		return errors

	var map_data: Dictionary = data.get("map", {})
	var old_width := int(map_data.get("width", 0))
	var old_height := int(map_data.get("height", 0))
	if width == old_width and height == old_height:
		_set_status("地图尺寸未变化。", COL_MUTED)
		return errors

	var old_terrain: Array = []
	if typeof(map_data.get("terrain", null)) == TYPE_ARRAY:
		old_terrain = map_data["terrain"]
	var old_deployment: Array = []
	if typeof(map_data.get("deployment", null)) == TYPE_ARRAY:
		old_deployment = map_data["deployment"]

	var terrain: Array[String] = []
	var deployment: Array[String] = []
	for y in range(height):
		var terrain_line := ""
		var deployment_line := ""
		for x in range(width):
			terrain_line += _row_char(old_terrain, x, y, ".")
			deployment_line += _row_char(old_deployment, x, y, "0")
		terrain.append(terrain_line)
		deployment.append(deployment_line)

	map_data["width"] = width
	map_data["height"] = height
	map_data["terrain"] = terrain
	map_data["deployment"] = deployment
	data["map"] = map_data
	var removed := _clip_placements(width, height)
	_sync_size_controls()
	_last_cell = Vector2i(-1, -1)
	if removed > 0:
		_set_status(
			"尺寸已调整为 %d×%d（草稿），裁剪了 %d 个超出新边界的部署。" % [width, height, removed],
			COL_WARN
		)
	else:
		_set_status(
			"尺寸已调整为 %d×%d（草稿），原有地形与部署区已保留。" % [width, height],
			COL_GOOD
		)
	_refresh_board()
	_refresh_validation()
	return errors


## Strict validation through the shared helper. Empty placements are allowed.
func validate_document() -> Array[String]:
	if data.is_empty():
		var empty: Array[String] = ["地图草稿为空"]
		return empty
	var errors: Array[String] = Documents.validate_document(data)
	var map_data: Dictionary = data.get("map", {})
	for message in Legality.validate_map(map_data):
		if not errors.has(message):
			errors.append(message)
	return errors


## Strict save. Invalid drafts are rejected before the helper touches the target.
func save_document(path: String) -> Array[String]:
	var errors := validate_document()
	if not errors.is_empty():
		_set_status(
			"保存被拒绝：草稿存在 %d 项校验问题，目标文件未被改动。" % errors.size(),
			COL_BAD
		)
		_report_validation(errors)
		return errors
	var write_errors: Array[String] = Documents.save_file(path, data)
	if not write_errors.is_empty():
		_set_status("保存失败：%s" % write_errors[0], COL_BAD)
		_show_issue_errors(write_errors)
		return write_errors
	_set_status("已保存 JSON：%s（编辑器草稿仍保留）。" % path, COL_GOOD)
	_report_validation(errors)
	return errors


## Strict load. Any failure leaves the previous draft, name and preview untouched.
func load_document(path: String) -> Array[String]:
	var loaded: Dictionary = Documents.load_file(path)
	var errors: Array[String] = []
	for message in loaded.get("errors", []):
		errors.append(String(message))
	if not errors.is_empty():
		_set_status("加载被拒绝：当前草稿保持不变。", COL_BAD)
		_show_issue_errors(errors)
		return errors

	var document = loaded.get("data", null)
	if typeof(document) != TYPE_DICTIONARY:
		errors.append("加载结果不是地图文档。")
		_set_status("加载被拒绝：当前草稿保持不变。", COL_BAD)
		_show_issue_errors(errors)
		return errors

	var source_map: Dictionary = document.get("map", {})
	if int(source_map.get("width", 0)) > MAX_DIM or int(source_map.get("height", 0)) > MAX_DIM:
		errors.append("编辑器支持1–32格地图；加载已拒绝，当前草稿未改变，不会自动裁剪文件。")
		_set_status(errors[0], COL_BAD)
		_show_issue_errors(errors)
		return errors

	data = _sanitize_draft(document)
	_painting = false
	_last_cell = Vector2i(-1, -1)
	_sync_controls()
	var map_data: Dictionary = data.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	var remaining := validate_document()
	if remaining.is_empty():
		_set_status("已加载 JSON：%s（%d×%d）。" % [path, width, height], COL_GOOD)
	else:
		_set_status(
			"已加载 JSON：%s（%d×%d），仍有 %d 项问题。" % [path, width, height, remaining.size()],
			COL_WARN
		)
	_refresh_board()
	_report_validation(remaining)
	return errors


# ---------------------------------------------------------------------------
# Draft editing
# ---------------------------------------------------------------------------

func _apply_brush(cell: Vector2i, brush: String) -> bool:
	_last_removed = 0
	_last_blocked = false
	if not BRUSH_ORDER.has(brush):
		_set_status("未知笔刷：%s" % brush, COL_WARN)
		_last_blocked = true
		return false
	if data.is_empty():
		return false

	var map_data: Dictionary = data.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return false

	var terrain: Array = map_data.get("terrain", [])
	var deployment: Array = map_data.get("deployment", [])
	if cell.y >= terrain.size() or cell.y >= deployment.size():
		return false
	if typeof(terrain[cell.y]) != TYPE_STRING or typeof(deployment[cell.y]) != TYPE_STRING:
		return false
	var old_terrain_line := String(terrain[cell.y])
	var old_deployment_line := String(deployment[cell.y])
	if cell.x >= old_terrain_line.length() or cell.x >= old_deployment_line.length():
		return false

	var terrain_line := old_terrain_line
	var deployment_line := old_deployment_line
	var terrain_kind := terrain_line[cell.x]
	var removed := 0

	match brush:
		"wall":
			terrain_line = _set_char(terrain_line, cell.x, "#")
			deployment_line = _set_char(deployment_line, cell.x, "0")
			removed = _remove_placements_at(cell, "all")
		"ground":
			terrain_line = _set_char(terrain_line, cell.x, ".")
		"fixed":
			terrain_line = _set_char(terrain_line, cell.x, "F")
			removed = _remove_placements_at(cell, "melee")
		"red", "blue":
			var code := "1" if brush == "red" else "2"
			var team := "red" if brush == "red" else "blue"
			deployment_line = _set_char(deployment_line, cell.x, code)
			if terrain_kind == "F":
				removed = _remove_placements_at(cell, "enemy_melee", team)
			else:
				removed = _remove_placements_at(cell, "enemy", team)
		"neutral":
			deployment_line = _set_char(deployment_line, cell.x, "0")
			removed = _remove_placements_at(cell, "all")
		_:
			_set_status("未知笔刷：%s" % brush, COL_WARN)
			_last_blocked = true
			return false

	if (
		terrain_line == old_terrain_line
		and deployment_line == old_deployment_line
		and removed == 0
	):
		return false

	terrain[cell.y] = terrain_line
	deployment[cell.y] = deployment_line
	map_data["terrain"] = terrain
	map_data["deployment"] = deployment
	data["map"] = map_data
	_last_removed = removed
	return true


func _paint_cells(cells: Array, brush: String, dragging: bool) -> void:
	var changed := 0
	var removed := 0
	var blocked := false
	for raw_cell in cells:
		if typeof(raw_cell) != TYPE_VECTOR2I:
			continue
		var cell: Vector2i = raw_cell
		_last_removed = 0
		_last_blocked = false
		if _apply_brush(cell, brush):
			changed += 1
			removed += _last_removed
		elif _last_blocked:
			blocked = true
	if changed == 0:
		if not blocked:
			_set_status("该格无需修改。", COL_MUTED)
		return
	var prefix := "拖动绘制：" if dragging else "草稿已更新："
	var message := "%s%d 格（%s）" % [prefix, changed, String(BRUSH_SHORT.get(brush, brush))]
	if removed > 0:
		message += "，移除 %d 个部署" % removed
	_set_status(message + "。", COL_GOOD)
	_refresh_board()
	_refresh_validation()


func _remove_placements_at(cell: Vector2i, mode: String, team: String = "") -> int:
	var placements: Array = data.get("placements", [])
	var kept: Array = []
	var removed := 0
	for raw in placements:
		if typeof(raw) != TYPE_DICTIONARY:
			kept.append(raw)
			continue
		var placement: Dictionary = raw
		var cell_value = _placement_cell(placement.get("position", null))
		if cell_value == null:
			kept.append(placement)
			continue
		var placement_cell: Vector2i = cell_value
		if placement_cell != cell:
			kept.append(placement)
			continue
		var remove := false
		match mode:
			"all":
				remove = true
			"enemy":
				remove = String(placement.get("team", "")) != team
			"melee":
				remove = MELEE_CLASSES.has(String(placement.get("class_id", "")))
			"enemy_melee":
				remove = (
					String(placement.get("team", "")) != team
					or MELEE_CLASSES.has(String(placement.get("class_id", "")))
				)
		if remove:
			removed += 1
		else:
			kept.append(placement)
	if removed > 0:
		data["placements"] = kept
	return removed


func _clip_placements(width: int, height: int) -> int:
	var placements: Array = data.get("placements", [])
	var kept: Array = []
	var removed := 0
	for raw in placements:
		if typeof(raw) != TYPE_DICTIONARY:
			kept.append(raw)
			continue
		var placement: Dictionary = raw
		var cell_value = _placement_cell(placement.get("position", null))
		if cell_value == null:
			kept.append(placement)
			continue
		var cell: Vector2i = cell_value
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			removed += 1
		else:
			kept.append(placement)
	if removed > 0:
		data["placements"] = kept
	return removed


func _placement_cell(raw_position: Variant) -> Variant:
	var value = _vec2_or_null(raw_position)
	if value == null:
		return null
	var position: Vector2 = value
	if not is_finite(position.x) or not is_finite(position.y):
		return null
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


func _new_blank_map() -> void:
	if data.is_empty():
		data = _sanitize_draft({})
	var map_data: Dictionary = data.get("map", {})
	var width := int(map_data.get("width", 10))
	var height := int(map_data.get("height", 8))
	width = clampi(width, MIN_DIM, MAX_DIM)
	height = clampi(height, MIN_DIM, MAX_DIM)
	var map_id_raw = map_data.get("id", "")
	var map_id := String(map_id_raw) if typeof(map_id_raw) == TYPE_STRING else ""
	if map_id.strip_edges().is_empty():
		map_id = "editor_map"
	var terrain: Array[String] = []
	var deployment: Array[String] = []
	for _y in range(height):
		terrain.append(".".repeat(width))
		deployment.append("0".repeat(width))
	data["format"] = Config.FORMAT
	data["map"] = {
		"id": map_id,
		"name": "新地图",
		"width": width,
		"height": height,
		"deployment": deployment,
		"terrain": terrain,
	}
	data["placements"] = []
	_painting = false
	_last_cell = Vector2i(-1, -1)
	_sync_controls()
	_set_status(
		"已新建空白地图（%d×%d）：全部地面、全部禁止部署、部署为空；职业与选项沿用当前草稿。" % [width, height],
		COL_GOOD
	)
	_refresh_board()
	_refresh_validation()


# ---------------------------------------------------------------------------
# Input: pin-point click + interpolated drag
# ---------------------------------------------------------------------------

func _on_board_cell_clicked(cell: Vector2i, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT:
		_active_brush = _brush
	elif button == MOUSE_BUTTON_RIGHT:
		_active_brush = "ground"
	else:
		return
	_painting = true
	_last_cell = cell
	_paint_cells([cell], _active_brush, false)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT and mouse.button_index != MOUSE_BUTTON_RIGHT:
			return
		if not mouse.pressed:
			_painting = false
			_last_cell = Vector2i(-1, -1)
		elif _board != null:
			var press_local := _local_pointer(event)
			if not Rect2(Vector2.ZERO, _board.size).has_point(press_local):
				_painting = false
				_last_cell = Vector2i(-1, -1)
		return
	if event is InputEventMouseMotion and _painting:
		if _board == null or data.is_empty():
			return
		var local := _local_pointer(event)
		if not Rect2(Vector2.ZERO, _board.size).has_point(local):
			_last_cell = Vector2i(-1, -1)
			return
		var cell := _cell_at_local(local)
		if cell.x < 0 or cell.y < 0:
			_last_cell = Vector2i(-1, -1)
			return
		if _last_cell.x < 0 or _last_cell.y < 0:
			_paint_cells([cell], _active_brush, true)
		elif cell != _last_cell:
			_paint_cells(_line_cells(_last_cell, cell), _active_brush, true)
		_last_cell = cell


## Transform an input event into board-local coordinates. Using the event rather
## than the OS pointer keeps synthetic/headless drag input accurate.
func _local_pointer(event: InputEvent) -> Vector2:
	if _board == null:
		return Vector2(-1.0, -1.0)
	var local_event := _board.make_input_local(event)
	if local_event is InputEventMouse:
		return (local_event as InputEventMouse).position
	return Vector2(-1.0, -1.0)


## Same fitted grid geometry as board.gd; used only for pointer-to-cell mapping.
func _cell_at_local(local: Vector2) -> Vector2i:
	if _board == null:
		return Vector2i(-1, -1)
	if _board.has_method("cell_at_local"):
		return _board.cell_at_local(local)
	var map_data: Dictionary = data.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if width <= 0 or height <= 0:
		return Vector2i(-1, -1)
	var available := _board.size - Vector2(BOARD_MARGIN, BOARD_MARGIN) * 2.0
	if available.x <= 1.0 or available.y <= 1.0:
		return Vector2i(-1, -1)
	var cell_size := minf(available.x / float(width), available.y / float(height))
	if not is_finite(cell_size) or cell_size <= 0.0:
		return Vector2i(-1, -1)
	var map_px := Vector2(float(width), float(height)) * cell_size
	var origin := (_board.size - map_px) * 0.5
	var grid := (local - origin) / cell_size
	var cell := Vector2i(int(floor(grid.x)), int(floor(grid.y)))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return Vector2i(-1, -1)
	return cell


## Bresenham cells between two mouse samples. Repainting the start cell is
## harmless, and every crossed cell is touched so a fast drag leaves no holes.
func _line_cells(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var x0 := from_cell.x
	var y0 := from_cell.y
	var x1 := to_cell.x
	var y1 := to_cell.y
	var dx := absi(x1 - x0)
	var sx := 1 if x0 < x1 else -1
	var dy := -absi(y1 - y0)
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while true:
		cells.append(Vector2i(x0, y0))
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return cells


# ---------------------------------------------------------------------------
# Document shape helpers
# ---------------------------------------------------------------------------

func _sanitize_draft(source: Dictionary) -> Dictionary:
	var draft: Dictionary = source.duplicate(true) if not source.is_empty() else {}
	if not draft.has("format"):
		draft["format"] = Config.FORMAT

	var map_raw = draft.get("map", null)
	var map_data: Dictionary = {}
	if typeof(map_raw) == TYPE_DICTIONARY:
		map_data = (map_raw as Dictionary).duplicate(true)

	var width := _dimension_or(map_data.get("width", 10), 10)
	var height := _dimension_or(map_data.get("height", 8), 8)
	var id_raw = map_data.get("id", "")
	var map_id := String(id_raw) if typeof(id_raw) == TYPE_STRING else ""
	if map_id.strip_edges().is_empty():
		map_id = "editor_map"
	var name_raw = map_data.get("name", "")
	var map_name := String(name_raw) if typeof(name_raw) == TYPE_STRING else "未命名地图"

	var deployment_rows: Array = []
	if typeof(map_data.get("deployment", null)) == TYPE_ARRAY:
		deployment_rows = map_data["deployment"]
	var terrain_rows: Array = []
	if typeof(map_data.get("terrain", null)) == TYPE_ARRAY:
		terrain_rows = map_data["terrain"]

	var deployment: Array[String] = []
	var terrain: Array[String] = []
	for y in range(height):
		var deployment_source := ""
		var terrain_source := ""
		if y < deployment_rows.size() and typeof(deployment_rows[y]) == TYPE_STRING:
			deployment_source = String(deployment_rows[y])
		if y < terrain_rows.size() and typeof(terrain_rows[y]) == TYPE_STRING:
			terrain_source = String(terrain_rows[y])
		deployment.append(_fit_line(deployment_source, width, "0", "012"))
		terrain.append(_fit_line(terrain_source, width, ".", ".#F"))

	map_data["id"] = map_id
	map_data["name"] = map_name
	map_data["width"] = width
	map_data["height"] = height
	map_data["deployment"] = deployment
	map_data["terrain"] = terrain
	draft["map"] = map_data

	var classes_raw = draft.get("classes", null)
	if typeof(classes_raw) != TYPE_DICTIONARY or (classes_raw as Dictionary).is_empty():
		draft["classes"] = Config.classes()
	var options_raw = draft.get("options", null)
	if typeof(options_raw) != TYPE_DICTIONARY:
		draft["options"] = Config.default_options()

	var placements: Array = []
	var placements_raw = draft.get("placements", [])
	if typeof(placements_raw) == TYPE_ARRAY:
		for item in placements_raw:
			if typeof(item) != TYPE_DICTIONARY:
				placements.append(item)
				continue
			var placement: Dictionary = (item as Dictionary).duplicate(true)
			var position_vec = _vec2_or_null(placement.get("position", null))
			if position_vec != null:
				placement["position"] = position_vec
			var body_vec = _vec2_or_null(placement.get("body_size", null))
			if body_vec != null:
				placement["body_size"] = body_vec
			placements.append(placement)
	draft["placements"] = placements
	return draft


func _dimension_or(raw: Variant, fallback: int) -> int:
	var value := fallback
	if typeof(raw) == TYPE_INT:
		value = int(raw)
	elif typeof(raw) == TYPE_FLOAT:
		var as_float := float(raw)
		if is_finite(as_float):
			value = int(round(as_float))
	return clampi(value, MIN_DIM, MAX_DIM)


func _fit_line(line: String, width: int, fill: String, allowed: String) -> String:
	var output := ""
	for x in range(width):
		var code := fill
		if x < line.length():
			var candidate := line[x]
			if allowed.contains(candidate):
				code = candidate
		output += code
	return output


func _set_char(line: String, index: int, code: String) -> String:
	if index < 0 or index >= line.length():
		return line
	return line.substr(0, index) + code + line.substr(index + 1)


func _row_char(rows: Array, x: int, y: int, fallback: String) -> String:
	if y < 0 or y >= rows.size() or typeof(rows[y]) != TYPE_STRING:
		return fallback
	var line := String(rows[y])
	if x < 0 or x >= line.length():
		return fallback
	return line[x]


func _vec2_or_null(raw: Variant) -> Variant:
	if typeof(raw) == TYPE_VECTOR2:
		return raw
	if typeof(raw) == TYPE_VECTOR2I:
		var integer_value: Vector2i = raw
		return Vector2(float(integer_value.x), float(integer_value.y))
	if typeof(raw) == TYPE_ARRAY:
		var values: Array = raw
		if values.size() >= 2 and _is_number(values[0]) and _is_number(values[1]):
			return Vector2(float(values[0]), float(values[1]))
	return null


func _is_number(raw: Variant) -> bool:
	return typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT


# ---------------------------------------------------------------------------
# View refresh
# ---------------------------------------------------------------------------

func _refresh_board() -> void:
	var map_data: Dictionary = data.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if _board != null:
		_board.call("set_classes", data.get("classes", {}))
		_board.call("set_view", map_data, {}, data.get("placements", []), true, "")
	if _overlay != null:
		_overlay.call("set_gaps", Legality.find_diagonal_gaps(map_data), Vector2i(width, height))


func _refresh_validation() -> void:
	_report_validation(validate_document())


func _report_validation(errors: Array[String]) -> void:
	_errors = errors
	if _error_count_label != null:
		if errors.is_empty():
			_error_count_label.text = "校验通过"
			_error_count_label.add_theme_color_override("font_color", COL_GOOD)
		else:
			_error_count_label.text = "问题 %d 项" % errors.size()
			_error_count_label.add_theme_color_override("font_color", COL_BAD)
	_render_messages(errors)


func _show_issue_errors(errors: Array[String]) -> void:
	if _error_count_label != null:
		_error_count_label.text = "问题 %d 项" % errors.size()
		_error_count_label.add_theme_color_override("font_color", COL_BAD)
	_render_messages(errors)


func _render_messages(errors: Array[String]) -> void:
	if _messages == null:
		return
	_messages.clear()
	_messages.push_color(_status_color)
	_messages.add_text("状态：" + _status_message)
	_messages.pop()
	_messages.add_text("\n")
	if errors.is_empty():
		_messages.push_color(COL_GOOD)
		_messages.add_text("校验通过：当前草稿可以应用或另存为 JSON。")
		_messages.pop()
		return
	_messages.push_color(COL_BAD)
	_messages.add_text("校验未通过（%d 项）：应用与保存会被拒绝；仍可继续修改草稿。" % errors.size())
	_messages.pop()
	for message in errors:
		_messages.add_text("\n")
		_messages.push_color(COL_BAD)
		_messages.add_text(" - " + message)
		_messages.pop()


func _set_status(message: String, color: Color = COL_MUTED) -> void:
	_status_message = message
	_status_color = color
	if _messages != null:
		_render_messages(_errors)


func _sync_controls() -> void:
	if _name_edit == null:
		return
	_syncing_ui = true
	var map_data: Dictionary = data.get("map", {})
	_name_edit.text = String(map_data.get("name", "未命名地图"))
	_width_spin.set_value_no_signal(float(int(map_data.get("width", 10))))
	_height_spin.set_value_no_signal(float(int(map_data.get("height", 8))))
	_syncing_ui = false
	_update_header()


func _sync_size_controls() -> void:
	if _width_spin == null:
		return
	_syncing_ui = true
	var map_data: Dictionary = data.get("map", {})
	_width_spin.set_value_no_signal(float(int(map_data.get("width", 10))))
	_height_spin.set_value_no_signal(float(int(map_data.get("height", 8))))
	_syncing_ui = false
	_update_header()


func _update_header() -> void:
	if _header_label == null:
		return
	var map_data: Dictionary = data.get("map", {})
	_header_label.text = "地图：%s   ·   %d × %d 格   ·   左键拖动绘制 / 右键擦除地面" % [
		String(map_data.get("name", "未命名地图")),
		int(map_data.get("width", 0)),
		int(map_data.get("height", 0)),
	]


# ---------------------------------------------------------------------------
# Signals from controls
# ---------------------------------------------------------------------------

func _on_brush_selected(key: String) -> void:
	if not BRUSH_ORDER.has(key):
		return
	_brush = key
	_set_status(
		"当前笔刷：%s。左键拖动绘制，右键为地面橡皮；保存/应用前会严格校验。" % String(BRUSH_LABELS.get(key, key)),
		COL_MUTED
	)


func _on_name_changed(new_text: String) -> void:
	if _syncing_ui or data.is_empty():
		return
	var map_data: Dictionary = data.get("map", {})
	map_data["name"] = new_text
	data["map"] = map_data
	_update_header()
	_set_status("地图名称已更新（草稿，尚未写文件）。", COL_GOOD)
	_refresh_validation()


func _on_resize_pressed() -> void:
	if _width_spin == null:
		return
	var width := int(round(_width_spin.value))
	var height := int(round(_height_spin.value))
	resize_map(width, height)


func _on_new_pressed() -> void:
	_new_blank_map()


func _on_save_pressed() -> void:
	if _save_dialog != null:
		_save_dialog.popup_centered_ratio(0.7)


func _on_load_pressed() -> void:
	if _load_dialog != null:
		_load_dialog.popup_centered_ratio(0.7)


func _on_save_selected(path: String) -> void:
	save_document(path)


func _on_load_selected(path: String) -> void:
	load_document(path)


func _on_apply_pressed() -> void:
	var errors := validate_document()
	_report_validation(errors)
	if not errors.is_empty():
		_set_status(
			"应用被拒绝：草稿存在 %d 项校验问题（非法对角缝已用红框标出）。" % errors.size(),
			COL_BAD
		)
		return
	_set_status("校验通过：正在把深拷贝草稿交给测试台应用。", COL_GOOD)
	apply_requested.emit(get_document())


func _on_back_pressed() -> void:
	_set_status("返回：当前草稿将被丢弃，未写入任何文件。", COL_WARN)
	back_requested.emit()


# ---------------------------------------------------------------------------
# UI construction
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var theme := Theme.new()
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", COL_TEXT)
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_color", "LineEdit", COL_TEXT)
	theme.set_color("font_color", "SpinBox", COL_TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", COL_MUTED)
	self.theme = theme

	var background := ColorRect.new()
	background.color = COL_BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 14)
	outer.add_theme_constant_override("margin_top", 14)
	outer.add_theme_constant_override("margin_right", 14)
	outer.add_theme_constant_override("margin_bottom", 14)
	add_child(outer)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	outer.add_child(columns)

	_build_sidebar(columns)
	_build_workspace(columns)
	_build_dialogs()


func _build_sidebar(columns: HBoxContainer) -> void:
	var panel := _make_panel(COL_PANEL, COL_BORDER)
	panel.custom_minimum_size = Vector2(372, 0)
	columns.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)

	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 8)
	scroll.add_child(sidebar)

	sidebar.add_child(_label("本地地图编辑器", 24, COL_TEXT))
	sidebar.add_child(_label("草稿编辑 · 不改动原配置文件", 13, COL_WARN))

	var draft_box := PanelContainer.new()
	var draft_style := StyleBoxFlat.new()
	draft_style.bg_color = Color("2a2114")
	draft_style.border_color = Color("6b5226")
	draft_style.set_border_width_all(1)
	draft_style.set_corner_radius_all(6)
	draft_style.content_margin_left = 9.0
	draft_style.content_margin_top = 8.0
	draft_style.content_margin_right = 9.0
	draft_style.content_margin_bottom = 8.0
	draft_box.add_theme_stylebox_override("panel", draft_style)
	sidebar.add_child(draft_box)
	var draft_text := _label(
		"草稿模式：所有画笔、尺寸与名称修改只保存在本面板。\n"
		+ "返回会丢弃草稿；只有“另存为 JSON”会写文件，“应用”会把校验通过的深拷贝交给测试台。\n"
		+ "应用或保存前会严格校验；非法草稿会被拒绝，草稿中的非法对角缝会用红框标出。",
		12,
		Color("f0d7a6"),
		true
	)
	draft_box.add_child(draft_text)

	sidebar.add_child(_section_label("笔刷（左键拖动连续绘制）"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	sidebar.add_child(grid)
	var group := ButtonGroup.new()
	for key in BRUSH_ORDER:
		var button := Button.new()
		button.text = String(BRUSH_LABELS.get(key, key))
		button.toggle_mode = true
		button.button_group = group
		button.tooltip_text = "选择%s笔刷；左键拖动绘制，右键始终为地面橡皮；非法草稿会被校验拦截。" % String(BRUSH_SHORT.get(key, key))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(button, false, true)
		button.add_theme_color_override("font_color", BRUSH_COLORS.get(key, COL_TEXT))
		button.pressed.connect(_on_brush_selected.bind(key))
		grid.add_child(button)
		_brush_buttons[key] = button
	if _brush_buttons.has(_brush):
		_brush_buttons[_brush].button_pressed = true
	sidebar.add_child(_label("右键：地面橡皮（只擦地形，不改部署区；部署画笔可覆盖障碍格，应用/保存会校验）", 12, COL_MUTED, true))

	sidebar.add_child(_section_label("图例"))
	_legend_row(sidebar, COL_GROUND, "地面  .    可通行，保持当前部署区")
	_legend_row(sidebar, COL_WALL, "障碍墙  #    阻挡移动；墙笔刷会把部署重置为 0")
	_legend_row(sidebar, COL_FIXED, "固定平台  F    仅法师/射手可出生")
	_legend_row(sidebar, COL_RED, "红方部署  1")
	_legend_row(sidebar, COL_BLUE, "蓝方部署  2")
	_legend_row(sidebar, COL_NEUTRAL, "禁止部署  0    不可部署")
	_legend_row(sidebar, COL_BAD, "红色框/角标 = 非法对角缝（两种朝向）")

	sidebar.add_child(_section_label("地图尺寸（1–32）"))
	var dimension_row := HBoxContainer.new()
	dimension_row.add_theme_constant_override("separation", 6)
	sidebar.add_child(dimension_row)
	_width_spin = SpinBox.new()
	_width_spin.min_value = MIN_DIM
	_width_spin.max_value = MAX_DIM
	_width_spin.step = 1
	_width_spin.value = 10
	_width_spin.custom_minimum_size = Vector2(78, 0)
	_width_spin.tooltip_text = "地图宽度（列数），1–32"
	dimension_row.add_child(_width_spin)
	dimension_row.add_child(_label("×", 14, COL_MUTED))
	_height_spin = SpinBox.new()
	_height_spin.min_value = MIN_DIM
	_height_spin.max_value = MAX_DIM
	_height_spin.step = 1
	_height_spin.value = 8
	_height_spin.custom_minimum_size = Vector2(78, 0)
	_height_spin.tooltip_text = "地图高度（行数），1–32"
	dimension_row.add_child(_height_spin)
	var resize_button := Button.new()
	resize_button.text = "应用尺寸"
	resize_button.tooltip_text = "按当前宽高调整草稿；缩小会裁剪界外部署，并显示裁剪数量。"
	resize_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(resize_button)
	resize_button.pressed.connect(_on_resize_pressed)
	dimension_row.add_child(resize_button)

	sidebar.add_child(_section_label("地图名称"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "地图名称"
	_name_edit.text = "未命名地图"
	_name_edit.tooltip_text = "只修改草稿中的 map.name，不写入文件。"
	_style_line_edit(_name_edit)
	_name_edit.text_changed.connect(_on_name_changed)
	sidebar.add_child(_name_edit)

	sidebar.add_child(_section_label("文件与草稿"))
	var new_button := Button.new()
	new_button.text = "新建空白地图"
	new_button.tooltip_text = "当前尺寸下全部地面、全部禁止部署、部署为空；职业与选项沿用当前草稿。"
	_style_button(new_button)
	new_button.pressed.connect(_on_new_pressed)
	sidebar.add_child(new_button)

	var file_row := HBoxContainer.new()
	file_row.add_theme_constant_override("separation", 6)
	sidebar.add_child(file_row)
	var load_button := Button.new()
	load_button.text = "加载 JSON"
	load_button.tooltip_text = "严格加载地图文档；失败时保留当前草稿并显示错误。"
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(load_button)
	load_button.pressed.connect(_on_load_pressed)
	file_row.add_child(load_button)
	var save_button := Button.new()
	save_button.text = "另存为 JSON"
	save_button.tooltip_text = "严格校验后写出新文件；非法草稿不会写入目标。"
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(save_button)
	save_button.pressed.connect(_on_save_pressed)
	file_row.add_child(save_button)

	sidebar.add_child(_label(
		"加载非法文件会保留当前草稿；保存非法草稿不会写入目标文件。",
		12,
		COL_MUTED,
		true
	))


func _build_workspace(columns: HBoxContainer) -> void:
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)

	_header_label = _label("", 14, COL_MUTED)
	_header_label.clip_text = true
	right.add_child(_header_label)

	var board_panel := _make_panel(COL_PANEL_DARK, COL_BORDER)
	board_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(board_panel)

	var board_margin := MarginContainer.new()
	board_margin.add_theme_constant_override("margin_left", 4)
	board_margin.add_theme_constant_override("margin_top", 4)
	board_margin.add_theme_constant_override("margin_right", 4)
	board_margin.add_theme_constant_override("margin_bottom", 4)
	board_panel.add_child(board_margin)

	_board = BoardScript.new()
	_board.name = "Board"
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_margin.add_child(_board)
	_board.connect("cell_clicked", Callable(self, "_on_board_cell_clicked"))

	_overlay = GapOverlay.new()
	_overlay.name = "GapOverlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var message_panel := _make_panel(COL_PANEL, COL_BORDER)
	message_panel.custom_minimum_size = Vector2(0, 160)
	right.add_child(message_panel)
	var message_box := VBoxContainer.new()
	message_box.add_theme_constant_override("separation", 4)
	message_panel.add_child(message_box)

	var message_head := HBoxContainer.new()
	message_box.add_child(message_head)
	var message_title := _label("校验与消息", 14, COL_TEXT)
	message_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_head.add_child(message_title)
	_error_count_label = _label("校验通过", 13, COL_GOOD)
	message_head.add_child(_error_count_label)

	_messages = RichTextLabel.new()
	_messages.fit_content = false
	_messages.scroll_active = true
	_messages.scroll_following = false
	_messages.custom_minimum_size = Vector2(0, 104)
	_messages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_messages.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_messages.add_theme_font_size_override("normal_font_size", 13)
	_messages.add_theme_color_override("default_color", COL_TEXT)
	message_box.add_child(_messages)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	right.add_child(actions)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)

	var back_button := Button.new()
	back_button.text = "返回"
	back_button.tooltip_text = "丢弃当前草稿并返回测试台；不会写入文件或修改父数据。"
	back_button.custom_minimum_size = Vector2(112, 38)
	_style_button(back_button)
	back_button.pressed.connect(_on_back_pressed)
	actions.add_child(back_button)

	var apply_button := Button.new()
	apply_button.text = "应用"
	apply_button.tooltip_text = "严格校验后把深拷贝草稿交给测试台；非法草稿会被拒绝。"
	apply_button.custom_minimum_size = Vector2(130, 38)
	_style_button(apply_button, true)
	apply_button.pressed.connect(_on_apply_pressed)
	actions.add_child(apply_button)


func _build_dialogs() -> void:
	_save_dialog = FileDialog.new()
	_save_dialog.title = "另存为地图 JSON"
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.filters = PackedStringArray(["*.json ; JSON 地图文档"])
	_save_dialog.current_dir = ProjectSettings.globalize_path("res://")
	_save_dialog.current_file = "map.json"
	_save_dialog.file_selected.connect(_on_save_selected)
	add_child(_save_dialog)

	_load_dialog = FileDialog.new()
	_load_dialog.title = "加载地图 JSON"
	_load_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_load_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_load_dialog.filters = PackedStringArray(["*.json ; JSON 地图文档"])
	_load_dialog.current_dir = ProjectSettings.globalize_path("res://")
	_load_dialog.file_selected.connect(_on_load_selected)
	add_child(_load_dialog)


func _label(text: String, font_size: int = 14, color: Color = COL_TEXT, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _section_label(text: String) -> Label:
	var label := _label(text, 13, COL_MUTED)
	label.add_theme_constant_override("outline_size", 0)
	return label


func _legend_row(parent: VBoxContainer, color: Color, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var swatch := ColorRect.new()
	swatch.color = color
	swatch.custom_minimum_size = Vector2(14, 14)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)
	var label := _label(text, 12, COL_MUTED, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)


func _make_panel(background: Color, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_top = 12.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _style_button(button: Button, accent: bool = false, compact: bool = false) -> void:
	var base := Color("245a43") if accent else Color("1a2630")
	var border := Color("52b788") if accent else Color("34434f")
	var normal := StyleBoxFlat.new()
	normal.bg_color = base
	normal.border_color = border
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 9.0
	normal.content_margin_top = 5.0
	normal.content_margin_right = 9.0
	normal.content_margin_bottom = 5.0
	button.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = base.lightened(0.10)
	hover.border_color = border.lightened(0.15)
	button.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base.darkened(0.12)
	pressed.border_color = COL_GOOD if accent else Color("52b788")
	button.add_theme_stylebox_override("pressed", pressed)
	var focus: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	focus.border_color = COL_GOOD
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", COL_TEXT)
	button.add_theme_color_override("font_hover_color", Color("ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("ffffff"))
	if compact:
		button.add_theme_font_size_override("font_size", 12)
		button.custom_minimum_size = Vector2(0, 30)


func _style_line_edit(edit: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("0c141b")
	normal.border_color = Color("34434f")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 8.0
	normal.content_margin_top = 5.0
	normal.content_margin_right = 8.0
	normal.content_margin_bottom = 5.0
	edit.add_theme_stylebox_override("normal", normal)
	var focus: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	focus.border_color = COL_GOOD
	edit.add_theme_stylebox_override("focus", focus)
	edit.add_theme_color_override("font_color", COL_TEXT)
	edit.add_theme_color_override("font_placeholder_color", COL_MUTED)
	edit.custom_minimum_size = Vector2(0, 32)
