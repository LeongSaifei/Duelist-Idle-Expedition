extends PanelContainer
## Expedition practice uses the live expedition board, including biome art, animated actors and impacts.
const UI := preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Board := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const GROUPS := [0, 10, 16, 21]
const ROLES := ["warrior", "tank", "mage", "priest", "archer"]
signal action(command: String, args: Dictionary)

var board: Board
var _surface: Control
var _lessons: VBoxContainer
var _tabs: Array[Button] = []
var _roles := {}
var _waves: Array[Button] = []
var _title: Label
var _hint: Label
var _status: Label
var _count: Label
var _feedback: Label
var _deploy: VBoxContainer
var _play: VBoxContainer
var _fixed: Button
var _pause: Button
var _speed: Button
var _next: Button
var _start: Button
var _selected := "warrior"
var _lesson := -1
var _frame := {}


static func _copy(key: String) -> String:
	var id := "training." + key
	return GameText.battle_ui(id)


func _button(parent: Control, caption: String, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.set_copy(b, caption)
	UI.Typography.apply(b, &"caption", 14)
	if primary: UI.style_war_order_button(b, "vermilion", 9, 7)
	else: UI.style_tablet_button(b, 6, 4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _text(parent: Control, value: String, heading := false) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(label, &"heading" if heading else &"body", 17 if heading else 14)
	UI.set_ink(label, Color("7e3925") if heading else Color("48311e"))
	UI.set_copy(label, value)
	parent.add_child(label)
	return label


func _column(parent: Control, width := 0) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	UI.set_spacing(box, 6)
	parent.add_child(box)
	return box


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	UI.set_spacing(row, 5)
	parent.add_child(row)
	return row


func _space(parent: Control) -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)


func _ready() -> void:
	set_process(false)
	UI.set_panel_style(self, UI.padded_ornament("f4e9d1", "b6a17c", 14, 12, "panel"))
	var layout := _row(self)
	UI.set_spacing(layout, 14)
	var left := _column(layout, 182)
	_text(left, _copy("title"), true)
	var groups := _row(left)
	for i in 3:
		var tab := _button(groups, _copy("group%d" % i), _choose.bind(GROUPS[i]))
		_tabs.append(tab)
	_lessons = _column(left)
	UI.set_spacing(_lessons, 3)
	_space(left)
	_button(left, _copy("exit"), _send.bind("exit"))
	var center := _column(layout)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status = _text(center, "", true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var field := Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.clip_contents = true
	center.add_child(field)
	board = Board.new()
	field.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.set_camera_enabled(false)
	_surface = Control.new()
	field.add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.gui_input.connect(_on_board)
	_surface.draw.connect(_draw_marks)
	_feedback = _text(center, _copy("help"))
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := _column(layout, 212)
	_title = _text(right, "", true)
	_hint = _text(right, "")
	_deploy = _column(right)
	_text(_deploy, _copy("preview"))
	var waves := _row(_deploy)
	for wave in 3:
		_waves.append(_button(waves, _copy("wave") % (wave + 1), _preview.bind(wave)))
	_count = _text(_deploy, "", true)
	var grid := GridContainer.new()
	grid.columns = 2
	UI.set_spacing(grid, 5, 5)
	_deploy.add_child(grid)
	for role: String in ROLES:
		_roles[role] = _button(grid, _copy(role), _select_role.bind(role))
	_fixed = _button(grid, _copy("mobile"), _toggle_fixed)
	_fixed.toggle_mode = true
	_button(_deploy, _copy("clear"), _send.bind("clear"))
	_play = _column(right)
	var commands := _row(_play)
	_pause = _button(commands, _copy("pause"), _send.bind("pause"))
	_speed = _button(commands, _copy("speed") % 1, _send.bind("speed"))
	_button(_play, _copy("retry"), _send.bind("retry"))
	_space(right)
	_text(right, _copy("notice"))
	_start = _button(right, _copy("begin"), _send.bind("begin"), true)
	_next = _button(right, _copy("next"), _next_lesson, true)


func _send(command: String) -> void:
	action.emit(command, {})


func _choose(index: int) -> void:
	if index != _lesson: action.emit("lesson", {"index": index})


func _next_lesson() -> void:
	_choose(_lesson + 1)


func _preview(wave: int) -> void:
	action.emit("preview", {"wave": wave})


func _toggle_fixed() -> void:
	UI.set_copy(_fixed, _copy("fixed" if _fixed.button_pressed else "mobile"))


func _select_role(role: String) -> void:
	_selected = role
	for key: String in _roles:
		if key == role: UI.style_seal_button(_roles[key], 6, 4, true)
		else: UI.style_tablet_button(_roles[key], 6, 4)
	_fixed.disabled = role not in ["archer", "mage"]
	if _fixed.disabled: _fixed.set_pressed_no_signal(false)
	_toggle_fixed()
	UI.set_copy(_feedback, _copy("help"))


func _on_board(event: InputEvent) -> void:
	if _frame.get("phase") != "deploy" or not event is InputEventMouseButton: return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	var rect := board._board_rect()
	if not rect.has_point(event.position): return
	var cell := Vector2i((event.position - rect.position) / board._cell_size())
	_surface.accept_event()
	action.emit("place", {"cell": cell, "role": _selected, "fixed": _fixed.button_pressed})


func _list(index: int) -> void:
	var group := 0 if index < GROUPS[1] else (1 if index < GROUPS[2] else 2)
	for child: Node in _lessons.get_children():
		_lessons.remove_child(child)
		child.queue_free()
	for i in range(GROUPS[group], GROUPS[group + 1]):
		var b := _button(_lessons, "%02d  %s" % [i + 1, _copy("name%d" % i)], _choose.bind(i))
		if i == index: UI.style_seal_button(b, 6, 4, true)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("index", i)
	UI.set_copy(_title, _copy("name%d" % index))
	UI.set_copy(_hint, _copy("hint%d" % index))
	_fixed.set_pressed_no_signal(false)
	_select_role("archer" if index in [2, 6, 12] else "warrior")


func present(frame: Dictionary, feedback: String) -> void:
	var fresh: bool = _lesson != frame.lesson
	var deploying: bool = frame.phase == "deploy"
	var finished: bool = frame.finished
	var switching: bool = fresh or _frame.get("phase") != frame.phase or _frame.get("finished") != finished
	var refresh: bool = switching or _frame.get("paused") != frame.paused or _frame.get("speed") != frame.speed
	var progress: bool = refresh or _frame.get("wave") != frame.wave or int(_frame.get("elapsed", 0)) != int(frame.elapsed)
	_frame = frame
	_lesson = frame.lesson
	if fresh: _list(_lesson)
	if switching:
		_start.visible = deploying
		_deploy.visible = deploying
		_play.visible = not deploying
		_next.visible = finished and frame.result == "victory" and _lesson + 1 < GROUPS[-1]
		_pause.visible = not finished
		_speed.visible = not finished
		for i in _tabs.size():
			_tabs[i].disabled = (not deploying and not finished) or (_lesson >= GROUPS[i] and _lesson < GROUPS[i + 1])
		for b: Button in _lessons.get_children():
			b.disabled = not deploying and not finished
		if deploying: board.reset_camera()
	if deploying:
		for w in _waves.size():
			_waves[w].visible = w < frame.waves
			_waves[w].disabled = w == frame.wave
		_start.disabled = frame.used == 0
		UI.set_copy(_status, _copy("mode"))
		UI.set_copy(_count, _copy("deploy") % [frame.used, frame.limit])
		UI.set_copy(_feedback, _copy(feedback if feedback != "" else "help"))
	elif refresh:
		var state := String(frame.result) if finished else ("paused" if frame.paused else "time")
		UI.set_copy(_status, _copy(state))
		UI.set_copy(_pause, _copy("resume" if frame.paused else "pause"))
		UI.set_copy(_speed, _copy("speed") % frame.speed)
	if progress and not deploying:
		UI.set_copy(_feedback, _copy("progress") % [frame.wave + 1, frame.waves, int(frame.elapsed)])
	board.set_snapshot(frame)
	_surface.queue_redraw()
	set_process(not deploying and not finished and not frame.paused and is_visible_in_tree())


func shortcut(key: int) -> bool:
	if not _frame.get("active", false): return false
	var focused := get_viewport().gui_get_focus_owner()
	if key == KEY_SPACE and focused is Button and is_ancestor_of(focused): return false
	if key == KEY_SPACE: _send("pause")
	elif key == KEY_X: _send("speed")
	else: return false
	return true


func _process(delta: float) -> void:
	if is_visible_in_tree(): action.emit("tick", {"delta": delta})


func _draw_marks() -> void:
	if _frame.is_empty(): return
	var scale_cell := board._cell_size()
	var origin := board._board_rect().position
	for actor: Dictionary in _frame.units:
		if actor.get("fixed", false) and actor.team == "red":
			var at: Vector2 = origin + actor.position * scale_cell
			_surface.draw_arc(at, 0.39 * scale_cell.x, 0, TAU, 24, Color("f5c64b"), 2.0)
	for field: Dictionary in _frame.get("artillery", []):
		var center: Vector2 = origin + field.position * scale_cell
		_surface.draw_arc(center, field.aura_radius * scale_cell.x, 0, TAU, 64, Color("e87045bf"), 2.0)
		if field.aim is Vector2: _surface.draw_line(center, origin + field.aim * scale_cell, Color("d54c34"), 2.0)
	for boss: Dictionary in _frame.get("tank_bosses", {}).values():
		for unit: Dictionary in _frame.units:
			if unit.id == boss.target_id:
				_surface.draw_line(origin + boss.position * scale_cell, origin + unit.position * scale_cell, Color("d84537"), 2.0)
			if unit.id in boss.poisoned:
				_surface.draw_arc(origin + unit.position * scale_cell, scale_cell.x * 0.55, 0, TAU, 32, Color("75bd4b"), 2.0)
	for boss: Dictionary in _frame.get("warrior_bosses", {}).values():
		for target: Dictionary in boss.targets:
			var from: Vector2 = target.get("source", boss.position)
			_surface.draw_line(origin + from * scale_cell, origin + target.position * scale_cell, Color("f2583b"), 2.0)
		for unit: Dictionary in _frame.units:
			if unit.id in boss.totem_ids:
				_surface.draw_arc(origin + unit.position * scale_cell, scale_cell.x * 0.56, 0, TAU, 32, Color("fed576"), 3.0)
	for boss: Dictionary in _frame.get("priest_bosses", {}).values():
		if boss.cross is Vector2:
			var point: Vector2 = origin + boss.cross * scale_cell
			for angle: float in [0.0, PI * 0.5]:
				var line := Vector2.from_angle(float(boss.cross_angle) + angle) * _surface.size.length()
				_surface.draw_line(point - line, point + line, Color("d54c34bb"), 2.0)
		for unit: Dictionary in _frame.units:
			if unit.id in boss.get("marks", []):
				_surface.draw_arc(origin + unit.position * scale_cell, scale_cell.x * 0.48, 0, TAU, 32, Color("a64be1"), 2.0)
