extends "res://scripts/views/shared/widgets/resource_text.gd"
## In-place caption for room plaques that reveal a cost or stock on hover.

const Motion = preload("res://scripts/views/shared/rendering/ui_motion.gd")

var motion_enabled := true:
	set(value):
		motion_enabled = value
		if not value and is_node_ready():
			_refresh(false)

var _button: Button
var _native_ink := {}
var _detail := ""
var _target := ""
var _hovered := false


func _ready() -> void:
	_button = get_parent() as Button
	_font_size_px = _button.get_theme_font_size("font_size")
	super._ready()
	add_theme_font_override("normal_font", _button.get_theme_font("font"))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	fit_content = false
	autowrap_mode = TextServer.AUTOWRAP_OFF
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	set_icon_surface(&"dark")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := _button.get_theme_stylebox("normal")
	offset_left = style.get_margin(SIDE_LEFT)
	offset_top = style.get_margin(SIDE_TOP) + _button.icon.get_height()
	offset_right = -style.get_margin(SIDE_RIGHT)
	offset_bottom = 0
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		_native_ink[state] = _button.get_theme_color(state)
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
	var show_detail := _hovered and not _detail.is_empty()
	self_modulate.a = float(show_detail)
	for state: String in _native_ink:
		var color: Color = Color.TRANSPARENT if show_detail else _native_ink[state]
		if _button.get_theme_color(state) != color:
			_button.add_theme_color_override(state, color)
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
