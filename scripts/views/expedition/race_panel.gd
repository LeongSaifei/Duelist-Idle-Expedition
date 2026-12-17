extends VBoxContainer
## Two-player race lobby. The controller owns the roster and match, this view only edits a proposed plan.
signal action(key: String, args: Dictionary)
signal back

const Glossary = preload("res://scripts/contracts/glossary.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Battle = preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Library = preload("res://scripts/views/shared/characters/character_library.gd")
const Actor = preload("res://scripts/views/shared/characters/pixel_actor.gd")
const SLOTS := ["weapon", "armor", "trinket"]
const INK := Color("342820")
const MUTED := Color("725738")
const RED := Color("983c26")
const GREEN := Color("31604c")

var _data := {}
var _cat := {}
var _room := {}
var _lib := Library.new(true)
var _body: VBoxContainer
var _status: Label
var _title: Label
var _refresh: Button
var _screen := ""
var _stage := 0
var _picked := ""
var _source := -1
var _slot := ""
var _board: Battle
var _detail: Label
var _motion := true
var _entries := {}
var _buttons := {}
var _watch_caption: Label
var _watched_wave := -1

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	UI.set_spacing(self, 9)
	var top := _row(self)
	_button(top, _t("back"), back.emit)
	_title = _label(top, "", 20, RED)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh = _button(top, _t("refresh"), _emit.bind("info"), false, "Refresh")
	_body = _stack(self)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_status = _label(self, "", 14, RED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 24

func _t(key: String) -> String:
	var path := "race." + key
	return GameText.battle_ui(path)

func _row(parent: Control, gap := 10) -> HBoxContainer:
	var box := HBoxContainer.new()
	UI.set_spacing(box, gap)
	parent.add_child(box)
	return box

func _stack(parent: Control, gap := 10) -> VBoxContainer:
	var box := VBoxContainer.new()
	UI.set_spacing(box, gap)
	parent.add_child(box)
	return box

func _paper(parent: Control, ratio := 1.0, tint := "f6eedb") -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.size_flags_vertical = SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = ratio
	UI.set_panel_style(card, UI.box(tint, tint, 6, 18))
	parent.add_child(card)
	var inside := _stack(card, 12)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	return inside

func _label(parent: Control, caption: String, px := 15, color := INK, wrap := false) -> Label:
	var label := Label.new()
	UI.Typography.apply(label, &"heading" if px >= 18 else &"body", px)
	UI.set_ink(label, color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.set_copy(label, caption)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, callback: Callable, primary := false, key := "") -> Button:
	var btn := Button.new()
	if not key.is_empty():
		btn.name = key
	UI.set_copy(btn, caption)
	if primary:
		UI.style_war_order_button(btn, "vermilion", 12, 6)
	else:
		UI.style_cedar_slip_button(btn, 10, 5)
	btn.custom_minimum_size.y = 35
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

func _field(parent: Control, key: String, length: int, secret := false) -> LineEdit:
	var field := LineEdit.new()
	field.name = key
	field.placeholder_text = _t(key)
	field.max_length = length
	field.secret = secret
	field.custom_minimum_size.y = 42
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.context_menu_enabled = not secret
	parent.add_child(field)
	_entries[key] = field
	return field

func _emit(key: String, args: Dictionary = {}) -> void:
	action.emit(key, args)

func _portrait(parent: Control, id: String, extent := 48) -> void:
	var actor := Actor.new()
	actor.custom_minimum_size = Vector2(extent, extent)
	actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actor.max_display_size = Vector2(extent - 4, extent - 4)
	actor.preserve_relative_size = false
	actor.focus_idle_camera = true
	actor.ground_ratio = 0.96
	actor.scale_step = 0.25
	actor.set_visual(_lib, _cat.heroes[id].visual, Actor.VisualMode.IDLE)
	actor.set_motion_enabled(_motion)
	parent.add_child(actor)

func set_motion_enabled(value: bool) -> void:
	_motion = value
	if is_instance_valid(_board):
		_board.set_motion_enabled(value)
	for child in find_children("*", "Control", true, false):
		if child is Actor:
			child.set_motion_enabled(value)

func present(data: Dictionary) -> void:
	_data = data
	_cat = data.catalog
	_room = data.room
	var phase := str(_room.get("phase", "login" if data.user.is_empty() else "lobby"))
	if int(data.watch) >= 0:
		phase = "watch"
	var heading := _t("title")
	if not _room.is_empty():
		heading = CopyFormat.join_meta([_t("number") % _room.code, _cat.maps[str(int(_room.stage))], _t(phase)])
	elif not data.user.is_empty():
		heading = CopyFormat.meta(heading, data.user)
	UI.set_copy(_title, heading)
	UI.set_copy(_status, _t(data.message) if not data.message.is_empty() else "")
	_refresh.visible = not data.user.is_empty()
	var screen := str([phase, data.user, _room.get("code", ""), _room.get("bans", []), data.watch,
		_room.get("locked", []), data.revision, data.stamp])
	if _screen == screen:
		if phase == "plan":
			_update_plan()
		return
	_screen = screen
	_entries.clear()
	_buttons.clear()
	_picked = ""
	_slot = ""
	_source = -1
	_board = null
	_watched_wave = -1
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match phase:
		"login": _login()
		"lobby": _lobby()
		"wait": _wait()
		"ban": _ban()
		"plan": _planning()
		"watch": _watch()
		"done": _results()
		"closed", "error", "running":
			var card := _paper(_body)
			_label(card, _t(phase + "_body"), 18, MUTED)
			if phase != "running":
				_button(card, _t("return"), _emit.bind("leave"), true)

func _login() -> void:
	var row := _row(_body, 16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _paper(row, 1.25, "efe1c3")
	_label(left, _t("title"), 26, RED)
	var party := _row(left, 8)
	for job: String in _cat.jobs:
		_portrait(party, _cat.jobs[job][0], 68)
	for key in ["step_1", "step_2", "step_3"]:
		_label(left, _t(key), 16, INK, true)
	var right := _paper(row)
	_label(right, _t("account"), 20)
	_field(right, "username", 24)
	var password := _field(right, "password", 128, true)
	password.text_submitted.connect(func(_value: String): _auth("login"))
	_label(right, _t("session"), 13, MUTED, true)
	var actions := _row(right)
	_button(actions, _t("login"), _auth.bind("login"), true, "Login").size_flags_horizontal = SIZE_EXPAND_FILL
	_button(actions, _t("register"), _auth.bind("register"), false, "Register").size_flags_horizontal = SIZE_EXPAND_FILL

func _auth(key: String) -> void:
	var user := String(_entries.username.text).strip_edges()
	var password := String(_entries.password.text)
	if user.length() < 3 or password.length() < 10:
		UI.set_copy(_status, _t("invalid_user"))
		return
	_entries.password.clear()
	_emit(key, {"username": user, "password": password})

func _lobby() -> void:
	var row := _row(_body, 16)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	var left := _paper(row, 1.45)
	_label(left, _t("choose"), 19)
	var grid := GridContainer.new()
	grid.columns = 3
	left.add_child(grid)
	for key: String in _cat.maps:
		var n := int(key)
		var button := _button(grid, _cat.maps[key], _select_map.bind(n), false, "Stage%d" % n)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48
		_buttons[n] = button
	var create := _row(left)
	_buttons[0] = _button(create, _t("random"), _select_map.bind(0))
	_button(create, _t("create"), _create, true, "Create").size_flags_horizontal = SIZE_EXPAND_FILL
	_select_map(_stage)
	var enter := _row(left)
	var code := _field(enter, "invite", 6)
	code.text_submitted.connect(func(_input_text: String): _join())
	_button(enter, _t("join"), _join, true, "Join")
	_label(left, _t("step_2"), 14, MUTED, true)
	var right := _paper(row, 1.0, "efe1c3")
	_label(right, _t("cloud"), 19, RED)
	if not _data.cloud:
		_label(right, _t("disabled"), 15, MUTED, true)
	elif int(_data.revision) < 0:
		_label(right, _t("refresh_cloud"), 15, MUTED, true)
	else:
		var stamp := Time.get_datetime_string_from_unix_time(int(_data.stamp), true)
		_label(right, _t("cloud_version") % [int(_data.revision), stamp] if int(_data.revision) > 0 else _t("empty"), 14, INK, true)
		_button(right, _t("upload"), _emit.bind("upload"), false, "Upload")
		if int(_data.revision) > 0:
			_button(right, _t("download"), _emit.bind("download"), false, "Download")
		_label(right, _t("manual"), 13, MUTED, true)
	_button(right, _t("logout"), _emit.bind("logout"), false, "Logout")

func _select_map(n: int) -> void:
	_stage = n
	for key: int in _buttons:
		UI.style_war_order_button(_buttons[key], "vermilion" if n == key else "cedar", 10, 5)

func _create() -> void:
	_emit("create", {"stage": _stage})

func _join() -> void:
	var code := String(_entries.invite.text).strip_edges().to_upper()
	if code.length() != 6:
		UI.set_copy(_status, _t("invite"))
		return
	_emit("join", {"code": code})

func _wait() -> void:
	var card := _paper(_body)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(card, _t("share"), 18, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(card, _room.code, 38, RED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := _row(card)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_button(row, _t("copy"), _copy, true)
	_button(row, _t("cancel"), _emit.bind("leave"))

func _copy() -> void:
	DisplayServer.clipboard_set(_room.code)
	UI.set_copy(_status, _t("copied"))

func _ban() -> void:
	var turn: bool = int(_room.seat) == _room.bans.size()
	var row := _row(_body)
	_label(row, _t("your_ban" if turn else "their_ban"), 18, RED).size_flags_horizontal = SIZE_EXPAND_FILL
	if not _room.bans.is_empty():
		_label(row, _t("banned") % _cat.heroes[_room.bans[0]].name, 15, MUTED)
	_button(row, _t("leave"), _emit.bind("leave"))
	var columns := _row(_body, 8)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	for key: String in _cat.jobs:
		var column := _stack(columns, 5)
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		_label(column, Glossary.job_name(key), 16, GREEN).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for id: String in _cat.jobs[key]:
			var hero: Dictionary = _cat.heroes[id]
			var tile := _row(column, 3)
			tile.size_flags_vertical = SIZE_EXPAND_FILL
			_portrait(tile, id, 44)
			var btn := _button(tile, hero.name, _pick.bind(id), false, "Ban_" + id)
			btn.size_flags_horizontal = SIZE_EXPAND_FILL
			btn.clip_text = true
			btn.disabled = id in _room.bans
			_buttons[id] = btn
	var rail := _row(_body)
	_detail = _label(rail, _t("ban_help"), 14, INK, true)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	if turn:
		_button(rail, _t("confirm_ban"), _confirm_ban, true, "Ban")

func _pick(id: String) -> void:
	if not _picked.is_empty():
		UI.style_cedar_slip_button(_buttons[_picked], 10, 5)
	_picked = id
	UI.style_war_order_button(_buttons[id], "vermilion", 10, 5)
	var hero: Dictionary = _cat.heroes[id]
	UI.set_copy(_detail, CopyFormat.join_meta([hero.name, hero.duty, hero.role]))

func _confirm_ban() -> void:
	if _picked.is_empty():
		UI.set_copy(_status, _t("ban_help"))
		return
	_emit("ban", {"hero": _picked})

func _new_board(parent: Control) -> void:
	_board = Battle.new()
	_board.name = "RaceBoard"
	_board.size_flags_horizontal = SIZE_EXPAND_FILL
	_board.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(_board)
	_board.set_motion_enabled(_motion)

func _planning() -> void:
	var rules: Dictionary = _cat.rules
	_label(_body, _t("normalized") % [CopyFormat.level(int(rules.level)), int(rules.enhance), int(rules.tech), int(rules.ult)], 15, GREEN)
	var row := _row(_body, 12)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	_new_board(row)
	_board.deployment_drop_requested.connect(_move)
	var right := _stack(row, 8)
	right.custom_minimum_size.x = 416
	var grid := GridContainer.new()
	grid.columns = 4
	right.add_child(grid)
	for k in ["hero", "weapon", "armor", "trinket"]:
		_label(grid, _t(k), 14, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 5:
		var hero: Dictionary = _cat.heroes[_room.heroes[i]]
		var unit := _label(grid, hero.name, 14)
		unit.custom_minimum_size.x = 98
		unit.clip_text = true
		for key: String in SLOTS:
			var btn := _button(grid, "", _select_gear.bind(key, i), false, key + str(i))
			btn.custom_minimum_size = Vector2(92, 40)
			btn.disabled = _room.has("mine")
			_buttons[key + str(i)] = btn
	_detail = _label(right, _t("swap_help"), 14, MUTED, true)
	_detail.custom_minimum_size.y = 62
	var actions := _row(right)
	_button(actions, _t("leave"), _emit.bind("leave"))
	if _room.has("mine"):
		_label(actions, _t("locked"), 14, GREEN)
		_board.mouse_filter = MOUSE_FILTER_IGNORE
	else:
		_button(actions, _t("lock"), _emit.bind("lock"), true, "Lock").size_flags_horizontal = SIZE_EXPAND_FILL
	_label(right, _t("other_ready" if _room.locked[1-int(_room.seat)] else "other_plan"), 13, MUTED)
	_update_plan()

func _move(hero: String, cell: Vector2i) -> void:
	_emit("move", {"hero": hero, "x": cell.x, "y": cell.y})

func _update_plan() -> void:
	_board.set_snapshot(_data.preview)
	for i in 5:
		for key: String in SLOTS:
			var btn: Button = _buttons[key + str(i)]
			var style := int(_cat.rules.gear[key][int(_data.plan.gear[key][i])])
			UI.set_copy(btn, _t(key + str(style)))
			if _source == i and _slot == key:
				UI.style_war_order_button(btn, "vermilion", 8, 5)
			else:
				UI.style_cedar_slip_button(btn, 8, 5)

func _select_gear(key: String, i: int) -> void:
	if _slot == key and _source >= 0:
		var prior := _source
		_source = -1
		_slot = ""
		UI.set_copy(_detail, _t("swap_help"))
		_emit("swap", {"slot": key, "a": prior, "b": i})
		return
	_slot = key
	_source = i
	var style := int(_cat.rules.gear[key][int(_data.plan.gear[key][i])])
	var hero: Dictionary = _cat.heroes[_room.heroes[i]]
	var description_key := "panel.styles." + str(style + (1 if key == "armor" else 4))
	var desc: String = hero.weapons[style] if key == "weapon" else GameText.five_class(description_key)
	UI.set_copy(_detail, CopyFormat.meta(hero.name, desc))
	_update_plan()

func _watch() -> void:
	var bar := _row(_body)
	_watch_caption = _label(bar, _room.names[int(_data.watch)], 17, RED)
	_watch_caption.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(bar, _t("scoreboard"), _emit.bind("stop"), true)
	_new_board(_body)

func present_frame(snapshot: Dictionary) -> void:
	if _board == null or _data.get("watch", -1) < 0:
		return
	_board.set_snapshot(snapshot)
	if _watched_wave != int(snapshot.wave):
		_watched_wave = int(snapshot.wave)
		UI.set_copy(_watch_caption, _t("wave") % [_room.names[int(_data.watch)], _watched_wave + 1, int(snapshot.waves)])

func _results() -> void:
	var winner := int(_room.winner)
	var msg := _t("neither" if winner == -2 else "draw") if winner < 0 else _t("winner") % _room.names[winner]
	_label(_body, msg, 24, RED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := _row(_body, 14)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	for i in 2:
		var side := _paper(row, 1.0, "f2e5c8" if i == winner else "f6eedb")
		var score: Dictionary = _room.scores[i]
		_label(side, _room.names[i], 20)
		_label(side, _t("time") % (float(score.ticks) / 60.0) if score.clear else _t("failed"), 24, GREEN)
		for w in score.splits.size():
			_label(side, _t("split") % [w+1, float(score.splits[w])/60.0], 14, MUTED)
		_button(side, _t("replay"), _emit.bind("replay", {"seat": i}), false, "Replay" + str(i))
	_label(_body, _t("timing"), 14, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(_body, _t("return"), _emit.bind("leave"), true, "Return")
