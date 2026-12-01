extends Control
## Battle lab controller for the 2D battle core.
##
## Builds the whole test-bed UI in code, owns the roster and the editable class
## definitions, and drives BattleSim with a fixed-step accumulator. Playback
## speed only changes how many fixed steps run per frame, never the simulation.
## Nothing here reads or writes files or player saves.

const Config = preload("res://scripts/battle_core/battle_config.gd")
const BattleSim = preload("res://scripts/battle_core/battle_sim.gd")
const BoardViewScript = preload("res://tools/battle_lab/legacy/board_view.gd")

const PHASE_PREP := "prep"
const PHASE_RUNNING := "running"
const PHASE_PAUSED := "paused"
const PHASE_FINISHED := "finished"

const CLASS_ORDER := ["tank", "warrior", "mage", "archer"]
const CLASS_NAMES := {"tank": "坦克", "warrior": "战士", "mage": "法师", "archer": "射手"}
const TEAM_NAMES := {"red": "红方", "blue": "蓝方"}
const TEAM_OPTION_ORDER := ["red", "blue"]

const MAX_LOG_LINES := 300
const MAX_STEPS_PER_FRAME := 12
const DEFAULT_MAX_UNITS := 4
const SPEED_VALUES := [0.5, 1.0, 2.0]

## UI hints only: the core is the authority on what is valid. `allow_greater`
## and `allow_lesser` stay on so out-of-range text reaches the core validation
## instead of being silently clamped here.
const PARAM_SPECS := [
	{"key": "hp", "label": "生命 hp", "hint": ">0", "min": 1.0, "max": 9999.0, "step": 1.0},
	{"key": "damage", "label": "伤害 damage", "hint": ">=0", "min": 0.0, "max": 9999.0, "step": 1.0},
	{"key": "attack_interval", "label": "攻击间隔 interval", "hint": ">0 且 >=前摇+后摇", "min": 0.05, "max": 20.0, "step": 0.05},
	{"key": "range", "label": "射程 range", "hint": ">=0", "min": 0.0, "max": 20.0, "step": 0.05},
	{"key": "windup", "label": "前摇 windup", "hint": ">=0 近战 0", "min": 0.0, "max": 20.0, "step": 0.05},
	{"key": "backswing", "label": "后摇 backswing", "hint": ">=0", "min": 0.0, "max": 20.0, "step": 0.05},
	{"key": "move_speed", "label": "移速 move_speed", "hint": ">0", "min": 0.05, "max": 10.0, "step": 0.05},
	{"key": "radius", "label": "半径 radius", "hint": ">0 且 <=0.5", "min": 0.05, "max": 0.5, "step": 0.01},
	{"key": "projectile_speed", "label": "弹速 projectile_speed", "hint": "远程 >0", "min": 0.0, "max": 50.0, "step": 0.1},
	{"key": "aoe_radius", "label": "AOE 半径 aoe_radius", "hint": ">=0", "min": 0.0, "max": 20.0, "step": 0.05},
]

var _map: Dictionary = {}
var _maps: Array = []
var _map_index := 0
var _defs: Dictionary = {}

var _placements: Array = []
var _prebattle_placements: Array = []

var _selected_team := "red"
var _selected_class := "tank"
var _selected_unit_id := ""
var _max_units := DEFAULT_MAX_UNITS

var _phase := PHASE_PREP
var _speed := 1.0
var _debug_enabled := true
var _accumulator := 0.0

## Model handle stays untyped on purpose: BattleSim is a plain RefCounted without
## a class_name, so a dynamic handle is how this controller calls it.
var _sim = null
var _id_counters := {"red": 0, "blue": 0}

var _log_lines: Array = []
var _last_snapshot: Dictionary = {}

var _pending_map_index := -1
var _confirm_dialog: ConfirmationDialog = null

var _board = null

var _map_option: OptionButton = null
var _team_option: OptionButton = null
var _class_option: OptionButton = null
var _max_spin: SpinBox = null
var _speed_option: OptionButton = null
var _debug_check: CheckButton = null
var _time_seed_check: CheckButton = null
var _seed_edit: LineEdit = null
var _last_time_seed := 0

var _start_button: Button = null
var _pause_button: Button = null
var _step_button: Button = null
var _reset_button: Button = null
var _clear_button: Button = null

var _hint_label: Label = null
var _map_hint_label: Label = null
var _result_label: Label = null
var _time_label: Label = null
var _alive_label: Label = null
var _log_label: RichTextLabel = null

var _param_spins: Dictionary = {}


func _enter_tree() -> void:
	preload("res://scripts/views/shared/shell/tool_window.gd").configure(self, Vector2i(1600, 900))


func _ready() -> void:
	get_window().title = "[已废弃] 二维战斗核心测试台 · Battle Lab"
	get_window().min_size = Vector2i(1000, 720)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_config()
	_build_ui()
	_apply_map(0, false)
	_populate_default_placements()
	_refresh_board()
	_board.set_debug_enabled(_debug_enabled)
	_update_status_labels(null)
	_update_controls()
	_append_log("[已废弃] 旧红蓝对打调试工具；新玩法请使用PvE关卡测试器。")
	_set_hint("准备阶段：左键在带颜色的格子部署，拖动换位，右键删除。")


func _process(delta: float) -> void:
	if _phase != PHASE_RUNNING or _sim == null:
		return
	var step_size := _step_size()
	_accumulator += delta * _speed
	var steps := 0
	while _accumulator >= step_size and steps < MAX_STEPS_PER_FRAME:
		_accumulator -= step_size
		steps += 1
		_sim.step()
	if steps >= MAX_STEPS_PER_FRAME:
		_accumulator = 0.0
	if steps > 0:
		_refresh_from_sim()


func _step_size() -> float:
	var declared = BattleSim.STEP
	if declared is float:
		var value := float(declared)
		if value > 0.0:
			return value
	return 1.0 / 60.0


# --------------------------------------------------------------------------
# Setup
# --------------------------------------------------------------------------

func _load_config() -> void:
	var classes_value = Config.classes()
	if classes_value is Dictionary:
		_defs = classes_value.duplicate(true)
	else:
		_defs = {}
	var maps_value = Config.maps()
	if maps_value is Array:
		_maps = maps_value.duplicate(true)
	else:
		_maps = []
	var class_ids := _class_ids()
	if not class_ids.is_empty():
		_selected_class = str(class_ids[0])


func _class_ids() -> Array:
	var ids: Array = []
	for class_id in CLASS_ORDER:
		if _defs.has(class_id):
			ids.append(class_id)
	for key in _defs.keys():
		var key_text := str(key)
		if not ids.has(key_text):
			ids.append(key_text)
	if ids.is_empty():
		ids = CLASS_ORDER.duplicate()
	return ids


func _build_ui() -> void:
	var root := HBoxContainer.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 8.0
	root.offset_top = 8.0
	root.offset_right = -8.0
	root.offset_bottom = -8.0
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var board_frame := PanelContainer.new()
	board_frame.name = "BoardFrame"
	board_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(board_frame)

	_board = BoardViewScript.new()
	_board.name = "BoardView"
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_frame.add_child(_board)
	_board.cell_clicked.connect(_on_cell_clicked)
	_board.unit_dragged.connect(_on_unit_dragged)

	var sidebar := PanelContainer.new()
	sidebar.name = "Sidebar"
	sidebar.custom_minimum_size = Vector2(430.0, 0.0)
	root.add_child(sidebar)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	sidebar.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	_add_label(column, "[已废弃] 红蓝对打测试台", 18, Color("e8eef5"))

	var map_row := _add_row(column)
	_add_label(map_row, "地图", 12, Color("c9d6e2"))
	_map_option = OptionButton.new()
	_map_option.name = "MapOption"
	_map_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in range(_maps.size()):
		var entry: Dictionary = _maps[index]
		var title := str(entry.get("name", entry.get("id", "地图")))
		_map_option.add_item("%s（%dx%d）" % [title, int(entry.get("width", 0)), int(entry.get("height", 0))], index)
	if _maps.is_empty():
		_map_option.add_item("无地图配置", 0)
	_map_option.item_selected.connect(_on_map_selected)
	map_row.add_child(_map_option)

	_map_hint_label = _add_label(column, "", 11, Color("8fa3b8"))
	_map_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var select_row := _add_row(column)
	_add_label(select_row, "阵营", 12, Color("c9d6e2"))
	_team_option = OptionButton.new()
	_team_option.name = "TeamOption"
	for index in range(TEAM_OPTION_ORDER.size()):
		_team_option.add_item(str(TEAM_NAMES.get(TEAM_OPTION_ORDER[index], TEAM_OPTION_ORDER[index])), index)
	_team_option.selected = 0
	_team_option.item_selected.connect(_on_team_selected)
	select_row.add_child(_team_option)
	_add_label(select_row, "职业", 12, Color("c9d6e2"))
	_class_option = OptionButton.new()
	_class_option.name = "ClassOption"
	var class_ids := _class_ids()
	for index in range(class_ids.size()):
		var class_id := str(class_ids[index])
		_class_option.add_item(str(CLASS_NAMES.get(class_id, class_id)), index)
	_class_option.selected = 0
	_class_option.item_selected.connect(_on_class_selected)
	select_row.add_child(_class_option)

	var instruction := _add_label(
		column,
		"左键：在所选阵营可部署的格子放一个单位；点己方单位选中；按住拖动到其他合法空格换位。右键：删除该格单位。",
		11,
		Color("9fb0c2")
	)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var max_row := _add_row(column)
	_add_label(max_row, "人数上限（每队）", 12, Color("c9d6e2"))
	_max_spin = SpinBox.new()
	_max_spin.name = "MaxUnitsSpin"
	_max_spin.min_value = 1.0
	_max_spin.max_value = 12.0
	_max_spin.step = 1.0
	_max_spin.value = float(DEFAULT_MAX_UNITS)
	_max_spin.value_changed.connect(_on_max_units_changed)
	max_row.add_child(_max_spin)

	var seed_row := _add_row(column)
	_time_seed_check = CheckButton.new()
	_time_seed_check.name = "TimeSeedCheck"
	_time_seed_check.text = "时间种子"
	_time_seed_check.button_pressed = true
	_time_seed_check.tooltip_text = "每次开战生成时间种子；关闭后用右侧种子重现相同阵容与参数的对局。"
	seed_row.add_child(_time_seed_check)
	_seed_edit = LineEdit.new()
	_seed_edit.name = "RandomSeedEdit"
	_seed_edit.text = "0"
	_seed_edit.editable = false
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.tooltip_text = "本局随机种子（整数）；相同种子、布阵、参数与规则版本可以复现。"
	seed_row.add_child(_seed_edit)
	_time_seed_check.toggled.connect(func(_pressed: bool): _update_controls())

	var action_row := _add_row(column)
	_start_button = _make_button(action_row, "开始", _on_start_pressed)
	_start_button.name = "StartButton"
	_pause_button = _make_button(action_row, "暂停", _on_pause_pressed)
	_pause_button.name = "PauseButton"
	_reset_button = _make_button(action_row, "重置", _on_reset_pressed)
	_reset_button.name = "ResetButton"

	var action_row_two := _add_row(column)
	_step_button = _make_button(action_row_two, "单步", _on_step_pressed)
	_step_button.name = "StepButton"
	_clear_button = _make_button(action_row_two, "清空红方阵容", _on_clear_pressed)
	_clear_button.name = "ClearButton"

	var playback_row := _add_row(column)
	_add_label(playback_row, "倍率", 12, Color("c9d6e2"))
	_speed_option = OptionButton.new()
	_speed_option.name = "SpeedOption"
	_speed_option.add_item("0.5x", 0)
	_speed_option.add_item("1x", 1)
	_speed_option.add_item("2x", 2)
	_speed_option.selected = 1
	_speed_option.item_selected.connect(_on_speed_selected)
	playback_row.add_child(_speed_option)
	_debug_check = CheckButton.new()
	_debug_check.name = "DebugCheck"
	_debug_check.text = "调试显示"
	_debug_check.button_pressed = true
	_debug_check.toggled.connect(_on_debug_toggled)
	playback_row.add_child(_debug_check)

	_hint_label = _add_label(column, "", 12, Color("ffd166"))
	_hint_label.name = "HintLabel"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var status_row := _add_row(column)
	_result_label = _add_label(status_row, "结果：准备阶段", 12, Color("c9d6e2"))
	_result_label.name = "ResultLabel"
	_result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_label = _add_label(status_row, "时长：0.00s", 12, Color("c9d6e2"))
	_time_label.name = "TimeLabel"
	_time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var alive_row := _add_row(column)
	_alive_label = _add_label(alive_row, "存活：红 0 / 蓝 0", 12, Color("c9d6e2"))
	_alive_label.name = "AliveLabel"
	_alive_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	column.add_child(HSeparator.new())

	_add_label(column, "职业参数（红蓝共用，仅准备阶段可改，下一场生效）", 12, Color("e8eef5"))
	var param_scroll := ScrollContainer.new()
	param_scroll.name = "ParamScroll"
	param_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	param_scroll.size_flags_stretch_ratio = 1.7
	param_scroll.custom_minimum_size = Vector2(0.0, 150.0)
	param_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(param_scroll)
	var param_box := VBoxContainer.new()
	param_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	param_scroll.add_child(param_box)
	for class_id in class_ids:
		_add_label(param_box, str(CLASS_NAMES.get(str(class_id), str(class_id))), 12, Color("ffd166"))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		param_box.add_child(grid)
		for spec in PARAM_SPECS:
			var key := str(spec["key"])
			var name_label := _add_label(
				grid,
				"%s %s~%s %s" % [
					str(spec["label"]),
					_format_number(float(spec["min"])),
					_format_number(float(spec["max"])),
					str(spec["hint"]),
				],
				11,
				Color("9fb0c2")
			)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var spin := SpinBox.new()
			spin.name = "Param_%s_%s" % [str(class_id), key]
			spin.min_value = float(spec["min"])
			spin.max_value = float(spec["max"])
			spin.step = float(spec["step"])
			spin.allow_greater = true
			spin.allow_lesser = true
			spin.custom_minimum_size = Vector2(104.0, 0.0)
			spin.value = _definition_value(str(class_id), key)
			spin.value_changed.connect(_on_param_changed.bind(str(class_id), key))
			grid.add_child(spin)
			_param_spins["%s|%s" % [str(class_id), key]] = spin
		param_box.add_child(HSeparator.new())

	column.add_child(HSeparator.new())
	_add_label(column, "事件日志（最多保留最近 %d 条）" % MAX_LOG_LINES, 12, Color("e8eef5"))
	_log_label = RichTextLabel.new()
	_log_label.name = "LogLabel"
	_log_label.bbcode_enabled = false
	_log_label.scroll_following = true
	_log_label.fit_content = false
	_log_label.custom_minimum_size = Vector2(0.0, 130.0)
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.size_flags_stretch_ratio = 1.0
	column.add_child(_log_label)


func _add_label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _format_number(value: float) -> String:
	if absf(value - round(value)) < 0.001:
		return str(int(round(value)))
	return "%.2f" % value


# --------------------------------------------------------------------------
# Map and roster
# --------------------------------------------------------------------------

func _apply_map(index: int, clear_roster: bool) -> void:
	if _maps.is_empty() or index < 0:
		_map = {}
		_board.configure(_map)
		_update_map_hint()
		return
	if index >= _maps.size():
		index = 0
	_map_index = index
	var entry = _maps[index]
	if entry is Dictionary:
		_map = entry.duplicate(true)
	else:
		_map = {}
	if _map_option != null and index < _map_option.item_count:
		_map_option.selected = index
	_board.configure(_map)
	if clear_roster:
		_placements.clear()
		_prebattle_placements.clear()
		_selected_unit_id = ""
		_board.set_selected_unit("")
		_board.set_selected_cell(Vector2i(-1, -1))
		_board.set_placements(_placements)
	_update_map_hint()
	_update_status_labels(null)
	_update_controls()


func _update_map_hint() -> void:
	if _map_hint_label == null:
		return
	var map_width := int(_map.get("width", 0))
	var map_height := int(_map.get("height", 0))
	if map_width <= 0 or map_height <= 0:
		_map_hint_label.text = "没有可用的地图配置。"
		return
	var red_cells := 0
	var blue_cells := 0
	var blocked_cells := 0
	for row in range(map_height):
		for column in range(map_width):
			var permission := _permission_at(Vector2i(column, row))
			if permission == 1:
				red_cells += 1
			elif permission == 2:
				blue_cells += 1
			else:
				blocked_cells += 1
	_map_hint_label.text = "部署格：红 %d / 蓝 %d / 不可部署 %d，一格最多一个单位。" % [red_cells, blue_cells, blocked_cells]


func _populate_default_placements() -> void:
	_placements.clear()
	_id_counters = {"red": 0, "blue": 0}
	var class_ids := _class_ids()
	if class_ids.is_empty():
		return
	if _map.is_empty():
		return
	var per_team: int = mini(_max_units, class_ids.size())
	if per_team <= 0:
		return
	for team in TEAM_OPTION_ORDER:
		var cells := _default_cells(str(team), per_team)
		for index in range(cells.size()):
			var cell: Vector2i = cells[index]
			var class_id := str(class_ids[index % class_ids.size()])
			_placements.append({
				"id": _next_id(str(team)),
				"team": str(team),
				"class_id": class_id,
				"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
			})


## Deterministic, spread-out default cells: start near the team's home edge and
## then pick farthest-point samples so a demo lineup is not one crowded column.
func _default_cells(team: String, count: int) -> Array:
	var cells: Array = []
	var map_width := int(_map.get("width", 0))
	var map_height := int(_map.get("height", 0))
	for row in range(map_height):
		for column in range(map_width):
			var cell := Vector2i(column, row)
			if _permission_at(cell) == _team_value(team):
				cells.append(cell)
	if cells.is_empty() or count <= 0:
		return []
	var middle_row := float(map_height) * 0.5 - 0.5
	var home := Vector2(-1.0, middle_row) if team == "red" else Vector2(float(map_width), middle_row)
	var picked: Array = []
	var seed_cell: Vector2i = cells[0]
	var best_distance := INF
	for cell in cells:
		var distance := home.distance_to(Vector2(cell) + Vector2(0.5, 0.5))
		if distance < best_distance:
			best_distance = distance
			seed_cell = cell
	picked.append(seed_cell)
	while picked.size() < count:
		var next_cell := Vector2i(-1, -1)
		var next_distance := -1.0
		for cell in cells:
			if picked.has(cell):
				continue
			var nearest := INF
			for chosen in picked:
				var distance := Vector2(cell).distance_to(Vector2(chosen))
				if distance < nearest:
					nearest = distance
			if nearest > next_distance:
				next_distance = nearest
				next_cell = cell
		if next_cell.x < 0:
			break
		picked.append(next_cell)
	return picked


func _team_value(team: String) -> int:
	if team == "red":
		return 1
	if team == "blue":
		return 2
	return 0


func _other_team(team: String) -> String:
	return "blue" if team == "red" else "red"


func _permission_at(cell: Vector2i) -> int:
	if not _cell_in_map(cell):
		return 0
	var rows = _map.get("deployment", [])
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


func _cell_in_map(cell: Vector2i) -> bool:
	var map_width := int(_map.get("width", 0))
	var map_height := int(_map.get("height", 0))
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_width and cell.y < map_height


func _cell_of_placement(placement: Dictionary) -> Vector2i:
	var value = placement.get("position", Vector2.ZERO)
	var world_position := Vector2.ZERO
	if value is Vector2:
		world_position = value
	elif value is Vector2i:
		world_position = Vector2(value)
	return Vector2i(int(floor(world_position.x)), int(floor(world_position.y)))


func _placement_by_id(unit_id: String) -> Dictionary:
	for placement in _placements:
		if placement is Dictionary and str(placement.get("id", "")) == unit_id:
			return placement
	return {}


func _unit_at_cell(cell: Vector2i) -> Dictionary:
	var fallback: Dictionary = {}
	for placement in _placements:
		if not (placement is Dictionary):
			continue
		if _cell_of_placement(placement) != cell:
			continue
		if str(placement.get("id", "")) == _selected_unit_id:
			return placement
		if fallback.is_empty():
			fallback = placement
	return fallback


func _team_count(team: String) -> int:
	var total := 0
	for placement in _placements:
		if placement is Dictionary and str(placement.get("team", "")) == team:
			total += 1
	return total


func _next_id(team: String) -> String:
	var prefix := "r" if team == "red" else "b"
	var counter := int(_id_counters.get(team, 0))
	var candidate := ""
	while candidate == "" or not _placement_by_id(candidate).is_empty():
		counter += 1
		candidate = "%s%d" % [prefix, counter]
	_id_counters[team] = counter
	return candidate


func _definition_value(class_id: String, key: String) -> float:
	if _defs.has(class_id) and _defs[class_id] is Dictionary:
		var definition: Dictionary = _defs[class_id]
		if definition.has(key):
			var value = definition[key]
			if value is float or value is int:
				return float(value)
	return 0.0


func _refresh_board() -> void:
	_board.set_placements(_placements)
	_board.set_selected_unit(_selected_unit_id)


func _select_unit(unit_id: String, cell: Vector2i) -> void:
	_selected_unit_id = unit_id
	var selected := _placement_by_id(unit_id)
	if not selected.is_empty():
		_selected_team = str(selected.get("team", _selected_team))
		_team_option.select(0 if _selected_team == "red" else 1)
		_update_controls()
	_board.set_selected_unit(unit_id)
	_board.set_selected_cell(cell)


# --------------------------------------------------------------------------
# Board input (controller owns every rule)
# --------------------------------------------------------------------------

func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	if _phase != PHASE_PREP:
		return
	if button == MOUSE_BUTTON_RIGHT:
		var existing := _unit_at_cell(cell)
		if existing.is_empty():
			_set_hint("该格没有单位可删除。")
			return
		var removed_team := str(existing.get("team", ""))
		var removed_class := str(existing.get("class_id", ""))
		var removed_id := str(existing.get("id", ""))
		var kept: Array = []
		for placement in _placements:
			if placement is Dictionary and str(placement.get("id", "")) == removed_id:
				continue
			kept.append(placement)
		_placements = kept
		if _selected_unit_id == removed_id:
			_selected_unit_id = ""
			_board.set_selected_unit("")
		_refresh_board()
		_update_status_labels(null)
		_set_hint("已删除%s%s（%s）。" % [str(TEAM_NAMES.get(removed_team, removed_team)), str(CLASS_NAMES.get(removed_class, removed_class)), removed_id])
		return
	var occupant := _unit_at_cell(cell)
	if not occupant.is_empty():
		var team := str(occupant.get("team", ""))
		_select_unit(str(occupant.get("id", "")), cell)
		_set_hint("已选中%s%s（%s），已切换对应阵营，可拖到合法空格。" % [str(TEAM_NAMES.get(team, team)), str(CLASS_NAMES.get(str(occupant.get("class_id", "")), "")), str(occupant.get("id", ""))])
		return
	_deploy(cell)


func _deploy(cell: Vector2i) -> void:
	if not _cell_in_map(cell):
		return
	var team := _selected_team
	var permission := _permission_at(cell)
	if permission != _team_value(team):
		if permission == 0:
			_set_hint("(%d,%d) 不可部署：该格部署权限为 0。" % [cell.x, cell.y])
		else:
			_set_hint("(%d,%d) 只允许%s部署。" % [cell.x, cell.y, str(TEAM_NAMES.get("red" if permission == 1 else "blue", ""))])
		return
	if not _unit_at_cell(cell).is_empty():
		_set_hint("(%d,%d) 已有单位：一格最多一个。" % [cell.x, cell.y])
		return
	if _team_count(team) >= _max_units:
		_set_hint("%s已到人数上限 %d：请右键删除多余单位或提高上限（不会自动删人）。" % [str(TEAM_NAMES.get(team, team)), _max_units])
		return
	if not _defs.has(_selected_class):
		_set_hint("未知职业：%s。" % _selected_class)
		return
	var placement := {
		"id": _next_id(team),
		"team": team,
		"class_id": _selected_class,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
	}
	_placements.append(placement)
	_select_unit(str(placement.get("id", "")), cell)
	_refresh_board()
	_update_status_labels(null)
	_set_hint("已在 (%d,%d) 部署%s%s。" % [cell.x, cell.y, str(TEAM_NAMES.get(team, team)), str(CLASS_NAMES.get(_selected_class, _selected_class))])


func _on_unit_dragged(unit_id: String, cell: Vector2i) -> void:
	if _phase != PHASE_PREP:
		return
	var placement := _placement_by_id(unit_id)
	if placement.is_empty():
		return
	if not _cell_in_map(cell):
		_set_hint("目标格在地图外。")
		return
	var team := str(placement.get("team", ""))
	if _permission_at(cell) != _team_value(team):
		_set_hint("目标格不允许%s部署。" % str(TEAM_NAMES.get(team, team)))
		return
	var occupant := _unit_at_cell(cell)
	if not occupant.is_empty() and str(occupant.get("id", "")) != unit_id:
		_set_hint("目标格已有单位：一格最多一个。")
		return
	placement["position"] = Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	_select_unit(unit_id, cell)
	_refresh_board()
	_set_hint("%s 已移动到 (%d,%d)。" % [unit_id, cell.x, cell.y])


# --------------------------------------------------------------------------
# Controls
# --------------------------------------------------------------------------

func _on_map_selected(index: int) -> void:
	if _phase != PHASE_PREP:
		if _map_option != null and _map_index < _map_option.item_count:
			_map_option.selected = _map_index
		return
	if index == _map_index or _maps.is_empty():
		return
	_pending_map_index = index
	if _confirm_dialog == null:
		_confirm_dialog = ConfirmationDialog.new()
		_confirm_dialog.exclusive = true
		_confirm_dialog.title = "切换地图"
		_confirm_dialog.dialog_text = "切换地图会清空红蓝双方阵容，职业参数会保留。确认切换？"
		_confirm_dialog.ok_button_text = "切换并清空阵容"
		_confirm_dialog.cancel_button_text = "取消"
		_confirm_dialog.confirmed.connect(_on_map_dialog_confirmed)
		_confirm_dialog.close_requested.connect(_on_map_dialog_canceled)
		var cancel_button := _confirm_dialog.get_cancel_button()
		if cancel_button != null:
			cancel_button.pressed.connect(_on_map_dialog_canceled)
		add_child(_confirm_dialog)
	_confirm_dialog.popup_centered()


func _on_map_dialog_confirmed() -> void:
	if _phase != PHASE_PREP:
		_on_map_dialog_canceled()
		return
	var target := _pending_map_index
	_pending_map_index = -1
	if target < 0:
		return
	_apply_map(target, true)
	_append_log("切换地图：%s，双方阵容已清空，职业参数保留。" % str(_map.get("name", _map.get("id", ""))))
	_set_hint("地图已切换，双方阵容已清空，请重新布阵。")


func _on_map_dialog_canceled() -> void:
	_pending_map_index = -1
	if _map_option != null and _map_index < _map_option.item_count:
		_map_option.selected = _map_index


func _on_team_selected(index: int) -> void:
	if index < 0 or index >= TEAM_OPTION_ORDER.size():
		return
	_selected_team = str(TEAM_OPTION_ORDER[index])
	_update_controls()
	_set_hint("当前部署阵营：%s（清空按钮只清这个阵营）。" % str(TEAM_NAMES.get(_selected_team, _selected_team)))


func _on_class_selected(index: int) -> void:
	var class_ids := _class_ids()
	if index < 0 or index >= class_ids.size():
		return
	_selected_class = str(class_ids[index])


func _on_max_units_changed(value: float) -> void:
	if _phase != PHASE_PREP:
		_max_spin.set_value_no_signal(_max_units)
		return
	if not is_finite(value) or value < 1.0:
		_max_spin.set_value_no_signal(_max_units)
		_set_hint("人数上限必须是正整数。")
		return
	_max_units = int(round(value))
	var red_count := _team_count("red")
	var blue_count := _team_count("blue")
	if red_count > _max_units or blue_count > _max_units:
		_set_hint("上限 %d 低于当前人数（红 %d / 蓝 %d）：请手动删除多余单位，不会自动删人。" % [_max_units, red_count, blue_count])
	else:
		_set_hint("每队人数上限：%d。" % _max_units)


func _on_speed_selected(index: int) -> void:
	_speed = float(SPEED_VALUES[clampi(index, 0, SPEED_VALUES.size() - 1)])
	_set_hint("播放倍率 %.1fx（只改变每帧推进的固定步数量，不改变模拟结果）。" % _speed)


func _on_debug_toggled(pressed: bool) -> void:
	_debug_enabled = pressed
	_board.set_debug_enabled(pressed)


func _on_param_changed(value: float, class_id: String, key: String) -> void:
	if _phase != PHASE_PREP:
		return
	if not _defs.has(class_id):
		return
	var definition = _defs[class_id]
	if not (definition is Dictionary):
		return
	definition[key] = value
	_set_hint("%s 的 %s 设为 %s，下一场生效。" % [str(CLASS_NAMES.get(class_id, class_id)), key, _format_number(value)])


# --------------------------------------------------------------------------
# Match lifecycle
# --------------------------------------------------------------------------

func _on_start_pressed() -> void:
	if _pending_map_index >= 0:
		_set_hint("请先确认或取消地图切换。")
		return
	if _phase == PHASE_RUNNING or _phase == PHASE_PAUSED:
		return
	if _phase == PHASE_FINISHED:
		_set_hint("战斗已结束：请先点“重置”回到准备阶段。")
		return
	_start_battle()


func _start_battle() -> void:
	var red_count := _team_count("red")
	var blue_count := _team_count("blue")
	if red_count == 0 or blue_count == 0:
		var message: String = "双方各至少需要 1 个单位（当前红 %d / 蓝 %d）。" % [red_count, blue_count]
		_set_hint(message)
		_append_log("开始被阻止：" + message)
		return
	if red_count > _max_units or blue_count > _max_units:
		var over_message: String = "人数超员（红 %d / 蓝 %d，上限 %d）：请手动删除多余单位后再开始，不会自动删人。" % [red_count, blue_count, _max_units]
		_set_hint(over_message)
		_append_log("开始被阻止：" + over_message)
		return
	if _map.is_empty():
		_set_hint("没有地图配置，无法开始。")
		return
	var match_seed: int
	if _time_seed_check.button_pressed:
		# 时钟只在开战时读取一次。严格递增避免同一微秒连续开战重用种子。
		match_seed = maxi(int(Time.get_unix_time_from_system() * 1000000.0), _last_time_seed + 1)
	else:
		if not _seed_edit.text.is_valid_int():
			_set_hint("随机种子必须是整数。")
			return
		match_seed = _seed_edit.text.to_int()
		# 拒绝整数溢出，允许正负号和前导零。
		var normalized := _seed_edit.text.trim_prefix("+")
		var negative := normalized.begins_with("-")
		normalized = normalized.trim_prefix("-").lstrip("0")
		if normalized.is_empty(): normalized = "0"
		if negative and normalized != "0": normalized = "-" + normalized
		if str(match_seed) != normalized:
			_set_hint("随机种子超出 64 位整数范围。")
			return
	var sim = BattleSim.new()
	var result = sim.start(
		_map.duplicate(true),
		_placements.duplicate(true),
		_defs.duplicate(true),
		{"max_units": _max_units, "random_seed": match_seed}
	)
	var errors: Array = []
	if result is Array:
		errors = result
	else:
		var message := "核心 start() 返回值异常（不是错误数组），未进入战斗。"
		_set_hint(message)
		_append_log(message)
		_sim = null
		_phase = PHASE_PREP
		_update_controls()
		return
	if errors.size() > 0:
		for entry in errors:
			_append_log("开始失败：" + str(entry))
		_set_hint("开始失败：" + str(errors[0]))
		_sim = null
		_phase = PHASE_PREP
		_update_controls()
		return
	_sim = sim
	if _time_seed_check.button_pressed:
		_last_time_seed = match_seed
	_seed_edit.text = str(match_seed)
	_accumulator = 0.0
	_phase = PHASE_RUNNING
	_prebattle_placements = _placements.duplicate(true)
	_selected_unit_id = ""
	_board.set_selected_unit("")
	_board.set_selected_cell(Vector2i(-1, -1))
	_board.clear_effects()
	_clear_log()
	_append_log("开始：%s，红 %d / 蓝 %d，每队上限 %d，倍率 %.1fx。" % [str(_map.get("name", _map.get("id", "地图"))), red_count, blue_count, _max_units, _speed])
	_append_log("随机种子：%d；等距 epsilon：%s 格（关闭时间种子可复现）。" % [match_seed, str(BattleSim.DEFAULT_TARGET_EPSILON)])
	_refresh_from_sim()
	_update_controls()
	if _phase == PHASE_RUNNING:
		_set_hint("战斗进行中：暂停/继续、单步、倍率可用；阵容与参数已锁定。")


func _on_pause_pressed() -> void:
	if _phase == PHASE_RUNNING:
		_phase = PHASE_PAUSED
		_accumulator = 0.0
		_refresh_from_sim()
		_set_hint("已暂停：点“单步”精确推进一个固定模拟步，或点“继续”。")
	elif _phase == PHASE_PAUSED:
		_phase = PHASE_RUNNING
		_accumulator = 0.0
		_set_hint("继续战斗。")
	_update_controls()


func _on_step_pressed() -> void:
	if _phase != PHASE_PAUSED or _sim == null:
		return
	_sim.step()
	_accumulator = 0.0
	_refresh_from_sim()
	_update_controls()


func _on_reset_pressed() -> void:
	_sim = null
	_accumulator = 0.0
	_phase = PHASE_PREP
	if not _prebattle_placements.is_empty():
		_placements = _prebattle_placements.duplicate(true)
	_selected_unit_id = ""
	_last_snapshot = {}
	_board.set_battle_snapshot({})
	_board.clear_effects()
	_board.set_selected_unit("")
	_board.set_selected_cell(Vector2i(-1, -1))
	_refresh_board()
	_clear_log()
	_append_log("已重置：回到准备阶段，恢复上次开战前的阵容与位置；职业参数保留。")
	_update_status_labels(null)
	_update_controls()
	_set_hint("准备阶段：可调整阵容、地点与职业参数。")


func _on_clear_pressed() -> void:
	if _phase != PHASE_PREP:
		return
	var team := _selected_team
	var kept: Array = []
	var removed := 0
	for placement in _placements:
		if placement is Dictionary and str(placement.get("team", "")) == team:
			removed += 1
			continue
		kept.append(placement)
	_placements = kept
	if _selected_unit_id != "" and _placement_by_id(_selected_unit_id).is_empty():
		_selected_unit_id = ""
	_board.set_selected_unit(_selected_unit_id)
	_refresh_board()
	_update_status_labels(null)
	_set_hint("已清空%s阵容（%d 个单位），%s保留。" % [str(TEAM_NAMES.get(team, team)), removed, str(TEAM_NAMES.get(_other_team(team), ""))])


func _update_controls() -> void:
	var preparing := _phase == PHASE_PREP
	if _start_button != null:
		_start_button.disabled = not preparing
	if _pause_button != null:
		_pause_button.disabled = not (_phase == PHASE_RUNNING or _phase == PHASE_PAUSED)
		_pause_button.text = "继续" if _phase == PHASE_PAUSED else "暂停"
	if _step_button != null:
		_step_button.disabled = _phase != PHASE_PAUSED
	if _clear_button != null:
		_clear_button.disabled = not preparing
		_clear_button.text = "清空%s阵容" % str(TEAM_NAMES.get(_selected_team, _selected_team))
	if _reset_button != null:
		_reset_button.disabled = false
	if _map_option != null:
		_map_option.disabled = not preparing
	if _team_option != null:
		_team_option.disabled = not preparing
	if _class_option != null:
		_class_option.disabled = not preparing
	if _max_spin != null:
		_max_spin.editable = preparing
	_time_seed_check.disabled = not preparing
	_seed_edit.editable = preparing and not _time_seed_check.button_pressed
	for key in _param_spins.keys():
		var spin: SpinBox = _param_spins[key]
		if spin != null:
			spin.editable = preparing
	_board.set_editable(preparing)


func _refresh_from_sim() -> void:
	if _sim == null:
		return
	var snapshot: Dictionary = {}
	var snapshot_value = _sim.snapshot()
	if snapshot_value is Dictionary:
		snapshot = snapshot_value
	var events: Array = []
	var events_value = _sim.drain_events()
	if events_value is Array:
		events = events_value
	_last_snapshot = snapshot
	_board.set_battle_snapshot(snapshot)
	for event in events:
		if event is Dictionary:
			_handle_event(event)
	_update_status_labels(snapshot)
	if _phase == PHASE_RUNNING or _phase == PHASE_PAUSED:
		if str(snapshot.get("status", "")) == "finished":
			_phase = PHASE_FINISHED
			_accumulator = 0.0
			_update_controls()
			_set_hint("战斗结束：%s。点“重置”回到准备阶段。" % _result_text(str(snapshot.get("result", ""))))


func _handle_event(event: Dictionary) -> void:
	_board.add_effect(event)
	var line := _format_event(event)
	if line != "":
		_append_log(line)


func _format_event(event: Dictionary) -> String:
	var event_type := str(event.get("type", ""))
	var prefix: String = "[%7.2fs] " % float(event.get("time", 0.0))
	match event_type:
		"attack":
			return prefix + "攻击 %s → %s" % [str(event.get("source_id", "")), str(event.get("target_id", ""))]
		"projectile_spawn":
			return prefix + "发射 %s → %s" % [str(event.get("kind", "")), str(event.get("target_id", ""))]
		"hit":
			return prefix + "命中 %s @%s" % [str(event.get("kind", "")), _format_position(event)]
		"damage":
			return prefix + "伤害 %s → %s -%s @%s" % [
				str(event.get("source_id", "")),
				str(event.get("target_id", "")),
				str(float(event.get("amount", 0.0))).trim_suffix(".0"),
				_format_position(event),
			]
		"death":
			var victim := str(event.get("unit_id", event.get("id", event.get("target_id", ""))))
			return prefix + "阵亡 %s" % victim
		"result":
			return prefix + "结果：" + _result_text(str(event.get("result", "")))
		_:
			return prefix + (event_type if event_type != "" else "事件")


func _format_position(event: Dictionary) -> String:
	var value = event.get("position", null)
	if value is Vector2:
		var world_position: Vector2 = value
		return "(%.2f,%.2f)" % [world_position.x, world_position.y]
	if value is Vector2i:
		var cell_position: Vector2i = value
		return "(%d,%d)" % [cell_position.x, cell_position.y]
	return ""


func _result_text(result: String) -> String:
	match result:
		"red":
			return "红方胜利"
		"blue":
			return "蓝方胜利"
		"draw":
			return "平局"
		_:
			return "准备阶段" if _phase == PHASE_PREP else "进行中"


func _update_status_labels(snapshot) -> void:
	var red_alive := 0
	var blue_alive := 0
	var battle_time := 0.0
	var result := ""
	var has_snapshot := false
	if snapshot is Dictionary and not snapshot.is_empty():
		has_snapshot = true
		battle_time = float(snapshot.get("time", 0.0))
		result = str(snapshot.get("result", ""))
		var units = snapshot.get("units", [])
		if units is Array:
			for unit in units:
				if not (unit is Dictionary):
					continue
				if float(unit.get("hp", 0.0)) <= 0.0:
					continue
				var team := str(unit.get("team", ""))
				if team == "red":
					red_alive += 1
				elif team == "blue":
					blue_alive += 1
	if not has_snapshot:
		red_alive = _team_count("red")
		blue_alive = _team_count("blue")
	if _result_label != null:
		_result_label.text = "结果：" + _result_text(result)
	if _time_label != null:
		_time_label.text = "时长：%.2fs" % battle_time
	if _alive_label != null:
		_alive_label.text = "存活：红 %d / 蓝 %d" % [red_alive, blue_alive]


# --------------------------------------------------------------------------
# Read-only accessors for scripted checks (no mutation, no side effects)
# --------------------------------------------------------------------------

func current_phase() -> String:
	return _phase


func current_snapshot() -> Dictionary:
	return _last_snapshot.duplicate(true)


func current_placements() -> Array:
	return _placements.duplicate(true)


func current_map() -> Dictionary:
	return _map.duplicate(true)


func current_max_units() -> int:
	return _max_units


# --------------------------------------------------------------------------
# Log and hint helpers
# --------------------------------------------------------------------------

func _set_hint(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


func _append_log(line: String) -> void:
	_log_lines.append(line)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.remove_at(0)
	if _log_label == null:
		return
	var text := ""
	for index in range(_log_lines.size()):
		if index > 0:
			text += "\n"
		text += str(_log_lines[index])
	_log_label.text = text


func _clear_log() -> void:
	_log_lines.clear()
	if _log_label != null:
		_log_label.text = ""
