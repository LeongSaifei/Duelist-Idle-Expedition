extends VBoxContainer
## UI-only preparation surface. The PvE owner supplies selections and validates start.
const UI = preload("res://scripts/views/ui_theme.gd")
const Map = preload("res://scripts/views/expedition_map.gd")
signal stage_selection_requested
signal team_selection_requested
signal start_requested
signal expand_requested
signal codex_requested
signal stage_location_requested(id: String)

var stage_button: Button
var team_button: Button
var start_button: Button
var stage_summary: Label
var team_summary: Label
var status: Label
var full_view: VBoxContainer
var compact_view: VBoxContainer
var provider_available := false
var selection_valid := false
var map_view: Control
var codex_button: Button
var preparation_row: BoxContainer

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	full_view = VBoxContainer.new()
	full_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(full_view)
	var map_host := Control.new()
	map_host.custom_minimum_size.y = 96
	map_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	full_view.add_child(map_host)
	map_view = Map.new()
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.location_requested.connect(func(id): stage_location_requested.emit(id))
	map_host.add_child(map_view)
	codex_button = _button("敌人图鉴", func(): codex_requested.emit())
	codex_button.icon = UI.icon("book")
	codex_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	codex_button.offset_left = -132
	codex_button.offset_right = -10
	codex_button.offset_top = 10
	codex_button.offset_bottom = 44
	map_host.add_child(codex_button)
	preparation_row = BoxContainer.new()
	full_view.add_child(preparation_row)
	var stage := _panel(preparation_row)
	var stage_row := HBoxContainer.new()
	stage.add_child(stage_row)
	stage_summary = _label("尚未选择关卡", 13)
	stage_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.add_child(stage_summary)
	stage_button = _button("选择关卡", func(): stage_selection_requested.emit())
	stage_row.add_child(stage_button)
	var team := _panel(preparation_row)
	var team_row := HBoxContainer.new()
	team.add_child(team_row)
	team_summary = _label("尚未选择队伍", 13)
	team_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_row.add_child(team_summary)
	team_button = _button("选择队伍", func(): team_selection_requested.emit())
	team_row.add_child(team_button)
	start_button = _button("出发", _request_start)
	start_button.custom_minimum_size.x = 88
	UI.primary(start_button)
	preparation_row.add_child(start_button)
	status = _label("远征功能暂未开放。", 12)
	status.add_theme_color_override("font_color", UI.MUTED)
	full_view.add_child(status)
	compact_view = VBoxContainer.new()
	compact_view.visible = false
	add_child(compact_view)
	compact_view.add_child(_label("远征尚未开始", 22))
	compact_view.add_child(_button("展开地图", func(): expand_requested.emit()))
	resized.connect(_arrange)
	_arrange()
	_refresh_buttons()

func _arrange() -> void:
	preparation_row.vertical = size.x < 700

func set_map(texture: Texture2D, locations: Array, selected_id := "") -> void:
	map_view.set_map(texture, locations, selected_id)

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _panel(parent: Node) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button

func set_provider_available(available: bool) -> void:
	provider_available = available
	map_view.set_available(available)
	if not available:
		set_map(null, [])
		reset_preparation()
	_refresh_buttons()

func set_preparation(stage_text: String, team_text: String, valid: bool, reason: String) -> void:
	# Only display the module's projection; this view does not choose IDs or rules.
	stage_summary.text = stage_text
	team_summary.text = team_text
	selection_valid = valid
	status.text = reason
	_refresh_buttons()

func reset_preparation() -> void:
	set_preparation("尚未选择关卡", "尚未选择队伍", false, "请选择关卡和队伍。" if provider_available else "远征功能暂未开放。")

func set_compact(enabled: bool) -> void:
	full_view.visible = not enabled
	compact_view.visible = enabled

func _refresh_buttons() -> void:
	stage_button.disabled = not provider_available
	team_button.disabled = not provider_available
	start_button.disabled = not provider_available or not selection_valid
	stage_button.tooltip_text = "" if provider_available else "关卡选择暂未开放"
	team_button.tooltip_text = "" if provider_available else "队伍选择暂未开放"
	start_button.tooltip_text = "" if not start_button.disabled else status.text

func _request_start() -> void:
	if not provider_available or not selection_valid:
		return
	# One request per validation. The module decides whether/when to allow retry.
	selection_valid = false
	_refresh_buttons()
	start_requested.emit()
