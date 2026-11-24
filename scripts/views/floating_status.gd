extends PanelContainer
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## Read-only status projection. The PvE module supplies activity, never this view.
signal drag_requested
signal expand_requested
signal expedition_requested
signal settings_requested
signal quit_requested
var drag_handle: Button
var heading: Label
var detail: RichTextLabel
var progress: ProgressBar
var progress_label: Label
var yield_amounts: RichTextLabel
var resources: RichTextLabel
var expand_button: Button
var expedition_button: Button
var settings_button: Button
var quit_button: Button
var activity := {}
var camp := {}

func _ready() -> void:
	var nodes := Bindings.collect(self, "floating_ref")
	for key in nodes:
		set(key, nodes[key])
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	drag_handle.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			drag_requested.emit())
	settings_button.pressed.connect(func(): settings_requested.emit())
	quit_button.pressed.connect(func(): quit_requested.emit())
	expand_button.pressed.connect(func(): expand_requested.emit())
	expedition_button.pressed.connect(func(): expedition_requested.emit())
	_render()

func set_camp_status(description: String, resource_text: String, fraction: float, caption: String, resource_hint: String = "", yield_text: String = "") -> void:
	camp = {"title": "营地休整", "detail": description, "progress": clampf(fraction, 0.0, 1.0), "caption": caption}
	if yield_amounts.source_text != yield_text:
		yield_amounts.set_value(yield_text)
	if resources.source_text != resource_text:
		resources.set_value(resource_text)
	resources.tooltip_text = resource_hint if not resource_hint.is_empty() else resource_text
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
	var description := str(status.get("detail", ""))
	if detail.source_text != description:
		detail.set_value(description)
	yield_amounts.visible = activity.is_empty() and not yield_amounts.source_text.is_empty()
	var fraction := float(status.get("progress", -1.0))
	progress.visible = fraction >= 0.0
	progress.value = fraction * 100.0
	progress_label.text = str(status.get("caption", "%d%%" % roundi(fraction * 100.0) if fraction >= 0.0 else "进行中"))
