extends Control
## Training uses the expedition route and the same full-size board as ordinary battles.
const UI := preload("res://scripts/views/shared/widgets/ui_theme.gd")
const CopyFormat := preload("res://scripts/contracts/copy_format.gd")
const Route := preload("res://scripts/views/expedition/world/expedition_map.gd")
const Board := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const GROUPS := [0, 10, 16, 21]
const ROLES := ["warrior", "tank", "mage", "priest", "archer"]
signal action(command: String, args: Dictionary)

var route: Route
var board: Board
var _surface: Control
var _groups: HBoxContainer
var _tabs: Array[Button] = []
var _roles := {}
var _waves: Array[Button] = []
var _title: Label
var _hint: Label
var _status: Label
var _count: Label
var _feedback: Label
var _tips: Button
var _paper: PanelContainer
var _back: Button
var _enter: Button
var _deploy: HBoxContainer
var _play: HBoxContainer
var _fixed: Button
var _pause: Button
var _speed: Button
var _next: Button
var _start: Button
var _selected := "warrior"
var _lesson := -1
var _frame := {}
var _locations := []
var _on_route := true
var _motion := true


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
	b.custom_minimum_size = Vector2(108, 48) if primary else Vector2(60, 34)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _text(parent: Control, value: String, heading := false) -> Label:
	var label := Label.new()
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
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.set_spacing(row, 7)
	parent.add_child(row)
	return row


func _strip(parent: Control) -> HBoxContainer:
	var paper := PanelContainer.new()
	UI.set_panel_style(paper, UI.padded_ornament("f4e9d1", "b6a17c", 12, 7, "panel"))
	parent.add_child(paper)
	return _row(paper)


func _bar(bottom: bool) -> HBoxContainer:
	var bar := _row(self)
	bar.z_index = 10
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	bar.offset_left = 18
	bar.offset_right = -18
	if bottom:
		bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		bar.offset_bottom = -18
		bar.offset_top = -18
	else:
		bar.offset_top = 16
		bar.offset_bottom = 16
	UI.set_spacing(bar, 10)
	return bar


func _ready() -> void:
	set_process(false)
	clip_contents = true
	route = Route.new()
	var empty := Label.new()
	empty.name = "EmptyState"
	route.add_child(empty)
	add_child(route)
	route.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	route.set_available(true)
	route.location_requested.connect(_select_map)
	route.quick_launch_requested.connect(_open_location)
	route.blank_clicked.connect(_hide_tips)
	board = Board.new()
	board.hide()
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.set_camera_enabled(false)
	_surface = Control.new()
	_surface.hide()
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.gui_input.connect(_on_board)
	_surface.draw.connect(_draw_marks)
	board.camera_changed.connect(func(_zoom: float) -> void: _surface.queue_redraw())
	var top := _bar(false)
	_back = _button(top, _copy("exit"), _go_back)
	_groups = _row(top)
	for i in 3:
		_tabs.append(_button(_groups, _copy("group%d" % i), _choose.bind(GROUPS[i])))
	top.add_spacer(false)
	_tips = _button(top, _copy("tips"), _toggle_tips)
	var heading := _strip(self)
	var plaque := heading.get_parent() as PanelContainer
	plaque.z_index = 10
	plaque.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	plaque.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plaque.offset_top = 16
	_status = _text(heading, _copy("title"), true)
	_paper = PanelContainer.new()
	_paper.z_index = 11
	_paper.hide()
	UI.set_panel_style(_paper, UI.padded_ornament("f4e9d1", "b6a17c", 18, 14, "panel"))
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_paper.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_paper.offset_top = 68
	_paper.offset_right = -18
	var notes := _column(_paper, 248)
	UI.set_spacing(notes, 10)
	_hint = _text(notes, "", true)
	for label: Label in [_hint, _text(notes, _copy("help")), _text(notes, _copy("notice"))]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bottom := _bar(true)
	_deploy = _row(bottom)
	var roster := _strip(_deploy)
	for role: String in ROLES:
		var pick := _button(roster, _copy(role), _select_role.bind(role))
		pick.custom_minimum_size = Vector2(56, 42)
		_roles[role] = pick
	_fixed = _button(roster, _copy("mobile"), _toggle_fixed)
	_fixed.toggle_mode = true
	_button(roster, _copy("clear"), _send.bind("clear"))
	_count = _text(roster, "", true)
	_play = _row(bottom)
	_pause = _button(_play, _copy("pause"), _send.bind("pause"))
	_speed = _button(_play, _copy("speed") % 1, _send.bind("speed"))
	_button(_play, _copy("retry"), _send.bind("retry"))
	bottom.add_spacer(false)
	_title = _text(_strip(bottom), "", true)
	_enter = _button(bottom, _copy("enter"), _enter_board, true)
	_start = _button(bottom, _copy("begin"), _send.bind("begin"), true)
	_next = _button(bottom, _copy("next"), _next_lesson, true)
	var preview := _row(self)
	preview.z_index = 9
	preview.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	preview.offset_left = 18
	preview.offset_top = -122
	preview.offset_bottom = -82
	var waves := _strip(preview)
	_text(waves, _copy("preview"))
	for wave in 3:
		_waves.append(_button(waves, _copy("wave") % (wave + 1), _preview.bind(wave)))
	_feedback = _text(waves, "")
	_deploy.visibility_changed.connect(func() -> void: preview.visible = _deploy.visible)


func set_motion_enabled(value: bool) -> void:
	_motion = value
	route.set_motion_enabled(value and _on_route)
	board.set_motion_enabled(value and not _on_route)


func _toggle_tips() -> void:
	_paper.visible = not _paper.visible


func _hide_tips() -> void:
	_paper.hide()


func _select_map(id: String) -> void:
	for row: Dictionary in _locations:
		if row.id == id:
			_choose(row.route_index)
			return


func _open_location(id: String) -> void:
	_select_map(id)
	if id == _frame.stage_id: _enter_board()


func _enter_board() -> void:
	if not _on_route: return
	_hide_tips()
	_on_route = false
	route.hide()
	board.show()
	_surface.show()
	set_motion_enabled(_motion)
	present(_frame, "", true)


func _go_back() -> void:
	_hide_tips()
	if _on_route:
		_send("exit")
		return
	_on_route = true
	set_process(false)
	board.hide()
	_surface.hide()
	route.show()
	set_motion_enabled(_motion)
	if _frame.phase != "deploy": _send("retry")
	else: present(_frame, "", true)
	route.ensure_location_visible(_frame.stage_id, true)


func handle_back() -> void:
	if _paper.visible: _hide_tips()
	else: _go_back()


func _send(command: String) -> void:
	action.emit(command, {})


func _choose(index: int) -> void:
	if index != _lesson: action.emit("lesson", {"index": index})
	elif _on_route: route.ensure_location_visible(_frame.stage_id, true, true)


func _next_lesson() -> void:
	_hide_tips()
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
	UI.set_copy(_feedback, "")


func _on_board(event: InputEvent) -> void:
	if _on_route or _frame.get("phase") != "deploy" or not event is InputEventMouseButton: return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	var rect := board._board_rect()
	if not rect.has_point(event.position): return
	var cell := Vector2i((event.position - rect.position) / board._cell_size())
	_surface.accept_event()
	action.emit("place", {"cell": cell, "role": _selected, "fixed": _fixed.button_pressed})


func _show_lesson() -> void:
	UI.set_copy(_title, _copy("stage") % [_lesson + 1, _copy("name%d" % _lesson)])
	UI.set_copy(_hint, _copy("hint%d" % _lesson))
	_fixed.set_pressed_no_signal(false)
	_select_role("archer" if _lesson in [2, 6, 12] else "warrior")
	for i in _tabs.size():
		if _lesson >= GROUPS[i] and _lesson < GROUPS[i + 1]:
			UI.style_seal_button(_tabs[i], 6, 4, true)
		else:
			UI.style_tablet_button(_tabs[i], 6, 4)


func present(frame: Dictionary, feedback: String, force := false) -> void:
	if frame.has("locations"): _locations = frame.locations
	var fresh: bool = _lesson != frame.lesson
	var deploying: bool = frame.phase == "deploy"
	var finished: bool = frame.finished
	var switching: bool = force or fresh or _frame.get("phase") != frame.phase or _frame.get("finished") != finished
	var refresh: bool = switching or _frame.get("paused") != frame.paused or _frame.get("speed") != frame.speed
	var progress: bool = refresh or _frame.get("wave") != frame.wave or int(_frame.get("elapsed", 0)) != int(frame.elapsed)
	_frame = frame
	_lesson = frame.lesson
	if fresh: _show_lesson()
	if switching:
		UI.set_copy(_back, _copy("exit" if _on_route else "map"))
		_groups.visible = _on_route
		_enter.visible = _on_route
		_start.visible = not _on_route and deploying
		_deploy.visible = _start.visible
		_play.visible = not _on_route and not deploying
		_next.visible = _play.visible and finished and frame.result == "victory" and _lesson + 1 < GROUPS[-1]
		_pause.visible = not finished
		_speed.visible = not finished
	if _on_route:
		UI.set_copy(_status, _copy("title"))
		route.set_map(null, _locations, frame.stage_id)
		return
	if switching:
		board.set_camera_enabled(not deploying)
		_surface.mouse_filter = Control.MOUSE_FILTER_STOP if deploying else Control.MOUSE_FILTER_IGNORE
	if deploying:
		if switching: board.reset_camera()
		for w in _waves.size():
			_waves[w].visible = w < frame.waves
			_waves[w].disabled = w == frame.wave
		_start.disabled = frame.used == 0
		UI.set_copy(_status, _copy("mode"))
		UI.set_copy(_count, _copy("deploy") % [frame.used, frame.limit])
		UI.set_copy(_feedback, _copy(feedback) if not feedback.is_empty() else "")
	elif refresh:
		UI.set_copy(_pause, _copy("resume" if frame.paused else "pause"))
		UI.set_copy(_speed, _copy("speed") % frame.speed)
	if progress and not deploying:
		var state := String(frame.result) if finished else ("paused" if frame.paused else "time")
		var timing := _copy("progress") % [frame.wave + 1, frame.waves, int(frame.elapsed)]
		UI.set_copy(_status, CopyFormat.meta(_copy(state), timing))
	board.set_snapshot(frame)
	_surface.queue_redraw()
	set_process(not deploying and not finished and not frame.paused and is_visible_in_tree())


func shortcut(key: int) -> bool:
	if _on_route or not _frame.get("active", false): return false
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
