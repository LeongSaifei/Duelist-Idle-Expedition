extends PanelContainer
## Read-only status projection. The PvE module supplies activity, never this view.
const UI = preload("res://scripts/views/ui_theme.gd")
signal drag_requested
signal expand_requested
signal expedition_requested
signal settings_requested
signal quit_requested
var drag_handle: Button
var heading: Label
var detail: Label
var progress: ProgressBar
var progress_label: Label
var resources: Label
var expand_button: Button
var expedition_button: Button
var settings_button: Button
var quit_button: Button
var activity := {}
var camp := {}

func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box("f7f2e2", "7c8a75", 4, 12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var titlebar := HBoxContainer.new()
	column.add_child(titlebar)
	titlebar.add_theme_constant_override("separation", 4)
	var title := _label("远征旅团", 13, UI.GREEN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titlebar.add_child(title)
	drag_handle = UI.utility_button("move", "", 28)
	drag_handle.mouse_default_cursor_shape = Control.CURSOR_MOVE
	drag_handle.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			drag_requested.emit())
	titlebar.add_child(drag_handle)
	settings_button = UI.utility_button("settings", "", 28)
	settings_button.tooltip_text = "设置"
	settings_button.pressed.connect(func(): settings_requested.emit())
	titlebar.add_child(settings_button)
	quit_button = UI.utility_button("exit", "", 28)
	quit_button.tooltip_text = "退出游戏"
	quit_button.pressed.connect(func(): quit_requested.emit())
	titlebar.add_child(quit_button)
	heading = _label("营地休整", 19, UI.INK)
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(heading)
	detail = _label("", 13, UI.MUTED)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 2
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(detail)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size.y = 7
	progress.add_theme_stylebox_override("background", UI.box("d7e5d4", "d7e5d4", 2, 0))
	progress.add_theme_stylebox_override("fill", UI.box("57a78b", "57a78b", 2, 0))
	column.add_child(progress)
	var summary := HBoxContainer.new()
	column.add_child(summary)
	progress_label = _label("", 12, UI.GREEN)
	progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.add_child(progress_label)
	resources = _label("", 12, UI.MUTED)
	summary.add_child(resources)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	expand_button = _button("展开营地", func(): expand_requested.emit())
	expand_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(expand_button)
	expedition_button = _button("远征", func(): expedition_requested.emit())
	expedition_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(expedition_button)
	_render()

func _label(text: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

func _button(text: String, callback: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 32
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.pressed.connect(callback)
	return node

func set_camp_status(description: String, resource_text: String, fraction: float, caption: String) -> void:
	camp = {"title": "营地休整", "detail": description, "progress": clampf(fraction, 0.0, 1.0), "caption": caption}
	resources.text = resource_text
	_render()

func set_activity(title: String, description: String, fraction := -1.0) -> void:
	# -1 means the provider has no measured progress; do not fabricate a percentage.
	activity = {"title": title, "detail": description, "progress": clampf(fraction, 0.0, 1.0) if is_finite(fraction) and fraction >= 0.0 else -1.0}
	_render()

func clear_activity() -> void:
	activity.clear()
	_render()

func _render() -> void:
	if heading == null:
		return
	var status := camp if activity.is_empty() else activity
	heading.text = str(status.get("title", "营地休整"))
	heading.tooltip_text = heading.text
	detail.text = str(status.get("detail", ""))
	detail.tooltip_text = detail.text
	var fraction := float(status.get("progress", -1.0))
	progress.visible = fraction >= 0.0
	progress.value = fraction * 100.0
	progress_label.text = str(status.get("caption", "%d%%" % roundi(fraction * 100.0) if fraction >= 0.0 else "进行中"))
