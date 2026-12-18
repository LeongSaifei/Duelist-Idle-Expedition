extends Control
## Shape mixed inline copy while the native control keeps its text, layout and interaction.
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const META := &"_level_copy"
const LABEL_INKS := [&"font_color", &"font_outline_color", &"font_shadow_color"]
const BUTTON_INKS := [&"font_color", &"font_hover_color", &"font_pressed_color",
	&"font_hover_pressed_color", &"font_disabled_color", &"font_focus_color", &"font_outline_color"]

var _host: Control
var _inks := {}
var _layout := Typography.CopyLayout.new()
var _source := ""
var _surface: StringName
var _value := ""
var _font: Font
var _font_size := 0
var _updating_ink := false
var _authored_minimum := Vector2.ZERO
var _applied_minimum := Vector2(-1, -1)


static func set_text(host: Control, value: String, formatted := "") -> void:
	var current := host.get_meta(META) as Control if host.has_meta(META) else null
	var source := formatted if not formatted.is_empty() else value
	if current != null and current._source == source and host.text == value:
		return
	host.text = value
	if not (host is Label or host is Button):
		return
	var copy: Control = current
	var hidden_native: bool = bool(host.get_meta(&"ui_hide_native_copy", false)) \
		or (copy == null and host.has_theme_color_override(&"font_color") and host.get_theme_color(&"font_color").a <= 0.0)
	if hidden_native or not Typography.needs_copy_layout(source) or (host is Label and host.label_settings != null):
		if copy != null:
			copy._restore_ink()
			host.remove_meta(META)
			host.remove_child(copy)
			copy.queue_free()
		return
	if copy == null:
		copy = new()
		copy._host = host
		copy._source = source
		copy._authored_minimum = host.custom_minimum_size
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.set_meta(META, copy)
		host.add_child(copy, false, Node.INTERNAL_MODE_BACK)
		host.draw.connect(copy.queue_redraw)
		host.resized.connect(copy._sync_layout, CONNECT_DEFERRED)
		host.minimum_size_changed.connect(copy._sync_layout, CONNECT_DEFERRED)
		host.theme_changed.connect(copy._on_theme_changed)
	copy._source = source
	copy._on_theme_changed()
	copy._sync_layout()


static func display_ink(host: Control, key: StringName) -> Color:
	var copy := host.get_meta(META) as Control if host.has_meta(META) else null
	return copy._ink(key) if copy != null else host.get_theme_color(key)


func _hide_native_ink() -> void:
	if _updating_ink:
		return
	_updating_ink = true
	var keys := LABEL_INKS if _host is Label else BUTTON_INKS
	for key: StringName in keys:
		if _host.has_theme_color_override(key) and _host.get_theme_color(key) != Color.TRANSPARENT:
			_inks[key] = _host.get_theme_color(key)
		if not _host.has_theme_color_override(key) or _host.get_theme_color(key) != Color.TRANSPARENT:
			_host.add_theme_color_override(key, Color.TRANSPARENT)
	_updating_ink = false


func _on_theme_changed() -> void:
	if _updating_ink:
		return
	_hide_native_ink()
	_sync_layout.call_deferred()


func _restore_ink() -> void:
	_host.draw.disconnect(queue_redraw)
	_host.resized.disconnect(_sync_layout)
	_host.minimum_size_changed.disconnect(_sync_layout)
	_host.theme_changed.disconnect(_on_theme_changed)
	_remember_authored_minimum()
	_host.custom_minimum_size = _authored_minimum
	for key: StringName in LABEL_INKS if _host is Label else BUTTON_INKS:
		if _host.get_theme_color(key) != Color.TRANSPARENT:
			continue
		if _inks.has(key):
			_host.add_theme_color_override(key, _inks[key])
		else:
			_host.remove_theme_color_override(key)


func _ink(key: StringName) -> Color:
	if _host.get_theme_color(key) != Color.TRANSPARENT:
		return _host.get_theme_color(key)
	if _inks.has(key):
		return _inks[key]
	var kind := _host.theme_type_variation
	if kind.is_empty() or not has_theme_color(key, kind):
		kind = &"Label" if _host is Label else &"Button"
	return get_theme_color(key, kind)


func _sync_layout() -> void:
	if not is_instance_valid(_host) or not _host.has_meta(META) or _host.get_meta(META) != self:
		return
	var paragraph := _layout.paragraph
	var font := _host.get_theme_font("font")
	var font_size := _host.get_theme_font_size("font_size")
	var surface := StringName(_host.get_meta("ui_icon_surface", &"light"))
	if _value != _source or _font != font or _font_size != font_size or _surface != surface:
		_font = font
		_font_size = font_size
		_value = _source
		_surface = surface
		_layout.rebuild(Typography.copy_runs(_source, font, font_size, surface))
	mouse_filter = MOUSE_FILTER_IGNORE if _layout.names.is_empty() else MOUSE_FILTER_PASS
	if not _layout.names.is_empty():
		size = _host.size
	paragraph.line_spacing = _host.get_theme_constant("line_spacing")
	paragraph.break_flags = TextServer.BREAK_MANDATORY | _host.autowrap_trim_flags
	match _host.autowrap_mode:
		TextServer.AUTOWRAP_ARBITRARY: paragraph.break_flags |= TextServer.BREAK_GRAPHEME_BOUND
		TextServer.AUTOWRAP_WORD: paragraph.break_flags |= TextServer.BREAK_WORD_BOUND
		TextServer.AUTOWRAP_WORD_SMART: paragraph.break_flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.text_overrun_behavior = _host.text_overrun_behavior
	var bounds := _content_bounds()
	if _host is Button:
		paragraph.alignment = _host.alignment
	else:
		paragraph.alignment = _host.horizontal_alignment
		paragraph.max_lines_visible = _host.max_lines_visible
	paragraph.width = maxf(1.0, bounds.size.x)
	_reserve_content_size(bounds)
	queue_redraw()


func _content_bounds() -> Rect2:
	var bounds := Rect2(Vector2.ZERO, _host.size)
	if _host is Button:
		return _button_bounds(bounds)
	var style := _host.get_theme_stylebox("normal")
	bounds.position = style.get_offset()
	bounds.size -= style.get_minimum_size()
	return bounds


func _has_point(point: Vector2) -> bool:
	return not _icon_name(point).is_empty()


func _get_tooltip(point: Vector2) -> String:
	return _icon_name(point)


func _icon_name(point: Vector2) -> String:
	for id: int in _layout.icon_bounds:
		if _layout.icon_bounds[id].has_point(point):
			return _layout.names[id]
	return ""


func _draw() -> void:
	_layout.icon_bounds.clear()
	var paragraph := _layout.paragraph
	var bounds := _content_bounds()
	var origin := bounds.position
	var vertical: int = _host.vertical_alignment if _host is Label else VERTICAL_ALIGNMENT_CENTER
	if vertical == VERTICAL_ALIGNMENT_CENTER:
		origin.y += (bounds.size.y - paragraph.get_size().y) * 0.5
	elif vertical == VERTICAL_ALIGNMENT_BOTTOM:
		origin.y += bounds.size.y - paragraph.get_size().y
	var outline := _host.get_theme_constant("outline_size")
	if outline > 0:
		paragraph.draw_outline(get_canvas_item(), origin, outline, _ink(&"font_outline_color"))
	if _host is Label and _ink(&"font_shadow_color").a > 0.0:
		var shadow_offset := Vector2(_host.get_theme_constant("shadow_offset_x"), _host.get_theme_constant("shadow_offset_y"))
		paragraph.draw(get_canvas_item(), origin + shadow_offset, _ink(&"font_shadow_color"))
	_layout.draw(self, origin, _button_ink() if _host is Button else _ink(&"font_color"))


func _button_style() -> StringName:
	match _host.get_draw_mode():
		BaseButton.DRAW_HOVER: return &"hover"
		BaseButton.DRAW_PRESSED: return &"pressed"
		BaseButton.DRAW_HOVER_PRESSED: return &"hover_pressed"
		BaseButton.DRAW_DISABLED: return &"disabled"
	return &"normal"


func _button_ink() -> Color:
	var state := _button_style()
	if state == &"normal":
		return _ink(&"font_focus_color") if _host.has_focus() else _ink(&"font_color")
	return _ink(StringName("font_" + state + "_color"))


func _remember_authored_minimum() -> void:
	for axis in 2:
		if not is_equal_approx(_host.custom_minimum_size[axis], _applied_minimum[axis]):
			_authored_minimum[axis] = _host.custom_minimum_size[axis]


func _reserve_content_size(bounds: Rect2) -> void:
	_remember_authored_minimum()
	var required := _authored_minimum
	var padding := _host.size - bounds.size
	var paragraph := _layout.paragraph
	if not _host.clip_text and _host.autowrap_mode == TextServer.AUTOWRAP_OFF \
			and _host.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		required.x = maxf(required.x, ceilf(paragraph.get_non_wrapped_size().x + padding.x))
	if bounds.size.x > 1.0:
		required.y = maxf(required.y, ceilf(paragraph.get_size().y + padding.y))
	_applied_minimum = required
	if not _host.custom_minimum_size.is_equal_approx(required):
		_host.custom_minimum_size = required


func _button_bounds(bounds: Rect2) -> Rect2:
	var button := _host as Button
	# Match the rest layout so a hover or press style cannot narrow the shaped text.
	var style := button.get_theme_stylebox("normal")
	bounds.position = style.get_offset()
	bounds.size -= style.get_minimum_size()
	if button.icon == null:
		return bounds
	var icon_size := button.icon.get_size()
	var limit := button.get_theme_constant("icon_max_width")
	if limit > 0 and icon_size.x > limit:
		icon_size *= float(limit) / icon_size.x
	var separation := button.get_theme_constant("h_separation")
	if button.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER:
		var occupied := icon_size.y + button.get_theme_constant("v_separation")
		if button.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP:
			bounds.position.y += occupied
		bounds.size.y -= occupied
	elif button.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		var occupied := icon_size.x + separation
		if button.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
			bounds.position.x += occupied
		bounds.size.x -= occupied
	return bounds
