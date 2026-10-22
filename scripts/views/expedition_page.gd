extends VBoxContainer
## UI-only preparation surface. The PvE owner supplies selections and validates start.
const UI = preload("res://scripts/views/ui_theme.gd")
signal stage_selection_requested
signal team_selection_requested
signal start_requested
signal expand_requested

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

func _ready() -> void:
	full_view = VBoxContainer.new()
	add_child(full_view)
	full_view.add_child(_label("选择关卡和队伍后，由你决定何时出发。", 14))
	var row := HBoxContainer.new()
	full_view.add_child(row)
	var stage := _panel(row)
	stage.add_child(_label("关卡", 20))
	stage_summary = _label("尚未选择关卡", 14)
	stage.add_child(stage_summary)
	stage_button = _button("选择关卡", func(): stage_selection_requested.emit())
	stage.add_child(stage_button)
	var team := _panel(row)
	team.add_child(_label("队伍", 20))
	team_summary = _label("尚未选择队伍", 14)
	team.add_child(team_summary)
	team_button = _button("选择队伍", func(): team_selection_requested.emit())
	team.add_child(team_button)
	var confirmation := _panel(full_view)
	status = _label("远征功能暂未开放。", 14)
	confirmation.add_child(status)
	start_button = _button("开始远征", _request_start)
	start_button.custom_minimum_size.x = 180
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	UI.primary(start_button)
	confirmation.add_child(start_button)
	compact_view = VBoxContainer.new()
	compact_view.visible = false
	add_child(compact_view)
	compact_view.add_child(_label("远征尚未开始", 22))
	compact_view.add_child(_label("准备关卡和队伍后再出发。营地照常产出。", 14))
	compact_view.add_child(_button("展开远征准备", func(): expand_requested.emit()))
	_refresh_buttons()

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
	button.custom_minimum_size.y = 40
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button

func set_provider_available(available: bool) -> void:
	provider_available = available
	if not available:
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
