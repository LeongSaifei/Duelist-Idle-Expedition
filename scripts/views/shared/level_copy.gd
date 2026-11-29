extends Control
## Shape inline levels while the native control keeps its text, layout and interaction.
const Typography = preload("res://scripts/views/shared/typography.gd")
const META := &"_level_copy"
const LABEL_INKS := [&"font_color", &"font_outline_color", &"font_shadow_color"]
const BUTTON_INKS := [&"font_color", &"font_hover_color", &"font_pressed_color",
	&"font_hover_pressed_color", &"font_disabled_color", &"font_focus_color", &"font_outline_color"]

var _host: Control
var _inks := {}
var _paragraph := TextParagraph.new()
var _value := ""
var _font: Font
var _font_size := 0
var _updating_ink := false


static func set_text(host: Control, value: String) -> void:
	host.text = value
	if not (host is Label or host is Button):
		return
	var copy: Control = host.get_meta(META, null) if host.has_meta(META) else null
	if not Typography.has_levels(value):
		if copy != null:
			copy._restore_ink()
			host.remove_meta(META)
			host.remove_child(copy)
			copy.queue_free()
		return
	if copy == null:
		copy = new()
		copy._host = host
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.set_meta(META, copy)
		host.add_child(copy)
		host.draw.connect(copy.queue_redraw)
		host.theme_changed.connect(copy._hide_native_ink)
	copy._hide_native_ink()
	copy.queue_redraw()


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


func _restore_ink() -> void:
	_host.draw.disconnect(queue_redraw)
	_host.theme_changed.disconnect(_hide_native_ink)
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
	var kind := _host.theme_type_variation
	if kind.is_empty():
		kind = &"Label" if _host is Label else &"Button"
	return _inks.get(key, get_theme_color(key, kind))


func _draw() -> void:
	var font := _host.get_theme_font("font")
	var font_size := _host.get_theme_font_size("font_size")
	var value: String = _host.text
	if _value != value or _font != font or _font_size != font_size:
		_font = font
		_font_size = font_size
		_value = value
		_paragraph.clear()
		Typography.shape_level_copy(_paragraph, value, font, font_size)
	_paragraph.line_spacing = _host.get_theme_constant("line_spacing")
	_paragraph.break_flags = TextServer.BREAK_MANDATORY | _host.autowrap_trim_flags
	match _host.autowrap_mode:
		TextServer.AUTOWRAP_ARBITRARY: _paragraph.break_flags |= TextServer.BREAK_GRAPHEME_BOUND
		TextServer.AUTOWRAP_WORD: _paragraph.break_flags |= TextServer.BREAK_WORD_BOUND
		TextServer.AUTOWRAP_WORD_SMART: _paragraph.break_flags |= TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	_paragraph.text_overrun_behavior = _host.text_overrun_behavior
	var bounds := Rect2(Vector2.ZERO, _host.size)
	var color := _ink(&"font_color")
	var vertical := VERTICAL_ALIGNMENT_CENTER
	if _host is Button:
		bounds = _button_bounds(bounds)
		_paragraph.alignment = _host.alignment
		color = _button_ink()
	else:
		var style := _host.get_theme_stylebox("normal")
		bounds.position = style.get_offset()
		bounds.size -= style.get_minimum_size()
		_paragraph.alignment = _host.horizontal_alignment
		_paragraph.max_lines_visible = _host.max_lines_visible
		vertical = _host.vertical_alignment
	_paragraph.width = maxf(1.0, bounds.size.x)
	var origin := bounds.position
	if vertical == VERTICAL_ALIGNMENT_CENTER:
		origin.y += (bounds.size.y - _paragraph.get_size().y) * 0.5
	elif vertical == VERTICAL_ALIGNMENT_BOTTOM:
		origin.y += bounds.size.y - _paragraph.get_size().y
	var outline := _host.get_theme_constant("outline_size")
	if outline > 0:
		_paragraph.draw_outline(get_canvas_item(), origin, outline, _ink(&"font_outline_color"))
	if _host is Label and _ink(&"font_shadow_color").a > 0.0:
		var shadow_offset := Vector2(_host.get_theme_constant("shadow_offset_x"), _host.get_theme_constant("shadow_offset_y"))
		_paragraph.draw(get_canvas_item(), origin + shadow_offset, _ink(&"font_shadow_color"))
	_paragraph.draw(get_canvas_item(), origin, color)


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


func _button_bounds(bounds: Rect2) -> Rect2:
	var button := _host as Button
	var style := button.get_theme_stylebox(_button_style())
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
		var occupied := icon_size.y
		if button.vertical_icon_alignment == VERTICAL_ALIGNMENT_TOP:
			bounds.position.y += occupied
		bounds.size.y -= occupied
	if button.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		var occupied := icon_size.x + separation
		if button.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
			bounds.position.x += occupied
		bounds.size.x -= occupied
	return bounds
