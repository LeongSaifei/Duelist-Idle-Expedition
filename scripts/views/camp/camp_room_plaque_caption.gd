extends "res://scripts/views/shared/resource_text.gd"
## In-place caption for room plaques that reveal a cost or stock on hover.

const Motion = preload("res://scripts/views/shared/ui_motion.gd")

var motion_enabled := true:
	set(value):
		motion_enabled = value
		if not value and is_node_ready():
			_refresh(false)

var _button: Button
var _detail := ""
var _target := ""
var _hovered := false


func _ready() -> void:
	super._ready()
	_button = get_parent() as Button
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fit_content = false
	autowrap_mode = TextServer.AUTOWRAP_OFF
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_extent = 14
	set_icon_surface(&"dark")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := _button.get_theme_stylebox("normal")
	offset_left = style.get_margin(SIDE_LEFT)
	offset_top = style.get_margin(SIDE_TOP) + _button.get_theme_constant("icon_max_width")
	offset_right = -style.get_margin(SIDE_RIGHT)
	offset_bottom = -style.get_margin(SIDE_BOTTOM)
	_button.mouse_entered.connect(_set_hover.bind(true))
	_button.mouse_exited.connect(_set_hover.bind(false))
	visibility_changed.connect(_on_visibility_changed)
	_refresh(false)


func set_detail(value: String) -> void:
	_detail = value
	_button.accessibility_name = CopyFormat.meta(_button.text, Glossary.resolve_copy(value))
	_refresh(false)


func _set_hover(value: bool) -> void:
	_hovered = value
	_refresh(true)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_hovered = false
		_refresh(false)


func _refresh(animate: bool) -> void:
	var ink := Color("c5b7a2") if _button.disabled else Color("f5ede0")
	if get_theme_color("default_color") != ink:
		add_theme_color_override("default_color", ink)
	var next := _detail if _hovered and not _detail.is_empty() else _button.text
	if next == _target and motion_enabled and is_visible_in_tree():
		return
	_target = next
	if animate and motion_enabled and is_visible_in_tree():
		var tween := Motion.restart_tween(self)
		if source_text != next:
			tween.tween_property(self, "modulate:a", 0.0, 0.045)
			tween.tween_callback(set_description.bind(next))
		tween.tween_property(self, "modulate:a", 1.0, 0.075)
	else:
		Motion.kill_tween(self)
		if source_text != next:
			set_description(next)
		modulate.a = 1.0
