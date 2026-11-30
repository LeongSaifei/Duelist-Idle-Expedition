@tool
extends HBoxContainer
## Shared level badge. The camp dock and floating window share the two-tone crest.

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Spacing = preload("res://scripts/contracts/copy_spacing.gd")
const Typography = UI.Typography

var stamp := Label.new()
var number := Label.new()
var suffix := Label.new()
var text: String:
	get:
		if _target_level >= 0:
			return CopyFormat.level_step(_level, _target_level)
		return CopyFormat.meta(CopyFormat.level(_level), suffix.text)

var _sky_crest := PanelContainer.new()
var _sky_glyph := Control.new()
var _sky_rim_col := Color("d8b882")
var _sky_mode := false
var _row := HBoxContainer.new()
var _suffix_padding := StyleBoxEmpty.new()
var _level := 1
var _target_level := -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_crest.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_sky_crest)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_crest.add_child(_row)
	_sky_glyph.custom_minimum_size = Vector2(10, 10)
	_sky_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sky_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_glyph.draw.connect(_draw_crest_mon)
	_sky_glyph.hide()
	_row.add_child(_sky_glyph)

	for label: Label in [stamp, number, suffix]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(label)
	UI.set_copy(stamp, Spacing.LEVEL_TAG)
	stamp.add_theme_font_override("font", Typography.level_font(true))
	number.add_theme_font_override("font", Typography.level_font())
	Typography.apply(suffix, &"caption")
	suffix.add_theme_stylebox_override("normal", _suffix_padding)
	set_number_size(14)
	set_level(1)


func set_number_size(px: int) -> void:
	_row.add_theme_constant_override("separation", Typography.level_gap(px))
	_suffix_padding.content_margin_left = Typography.field_gap(px) - Typography.inline_gap(px)
	stamp.add_theme_font_size_override("font_size", Typography.level_tag_size(px))
	number.add_theme_font_size_override("font_size", px)
	_refresh_number_width()


## Match a heading's size, ink and shadow while keeping the shared level typefaces and spacing.
func apply_heading_style(heading: Label) -> void:
	var px := heading.get_theme_font_size("font_size")
	set_number_size(px)
	set_ink(heading.get_theme_color("font_color"))
	for label: Label in [stamp, number, suffix]:
		label.add_theme_font_size_override("font_size", px)
		label.add_theme_color_override("font_shadow_color", heading.get_theme_color("font_shadow_color"))
		for key in [&"shadow_offset_x", &"shadow_offset_y", &"shadow_outline_size"]:
			label.add_theme_constant_override(key, heading.get_theme_constant(key))


func set_ink(ink: Color) -> void:
	for label: Label in [stamp, number, suffix]:
		label.add_theme_color_override("font_color", ink)


func set_sky_mode(enabled: bool) -> void:
	if _sky_mode == enabled:
		return
	_sky_mode = enabled
	_sky_glyph.visible = enabled
	set_number_size(16 if enabled else 14)
	if enabled:
		UI.apply_sky_ink(stamp, _sky_rim_col, -1, 0.44, 0.78)
		UI.apply_sky_ink(number, Color("fff9ea"), -1, 0.44, 0.82)
	else:
		for label: Label in [stamp, number]:
			label.remove_theme_color_override("font_color")
			label.remove_theme_color_override("font_outline_color")
			label.remove_theme_color_override("font_shadow_color")
			label.remove_theme_constant_override("outline_size")
			label.remove_theme_constant_override("shadow_offset_x")
			label.remove_theme_constant_override("shadow_offset_y")
	_refresh_level()


## Show an upgrade with a shared typeface, point size and ink for both levels.
func set_transition(current: int, target: int) -> void:
	_level = maxi(0, current)
	_target_level = maxi(0, target)
	UI.set_copy(suffix, "")
	_refresh_level()


func set_level(value: int, detail := "") -> void:
	_level = maxi(0, value)
	_target_level = -1
	UI.set_copy(suffix, detail)
	_refresh_level()


func _refresh_level() -> void:
	var current := str(_level)
	var formatted := CopyFormat.arrow_step(current, str(_target_level)) if _target_level >= 0 and not _sky_mode else current
	UI.set_copy(number, formatted)
	_refresh_number_width()
	suffix.visible = not suffix.text.is_empty() and not _sky_mode
	if _sky_mode:
		_update_crest_level(_level)


func _refresh_number_width() -> void:
	var size := number.get_theme_font_size("font_size")
	number.custom_minimum_size.x = ceilf(Typography.text_width(Typography.level_font(), number.text, size)) if _target_level >= 0 and not _sky_mode else 0.0


func _update_crest_level(value: int) -> void:
	if value >= 30:
		_sky_rim_col = Color("f7dc88")
	elif value >= 20:
		_sky_rim_col = Color("f5c878")
	elif value >= 10:
		_sky_rim_col = Color("f2cb72")
	elif value >= 4:
		_sky_rim_col = Color("b2d9a4")
	else:
		_sky_rim_col = Color("d8b882")
	stamp.add_theme_color_override("font_color", _sky_rim_col)
	number.add_theme_color_override("font_color", Color("fff9ea") if value < 10 else _sky_rim_col.lightened(0.32))
	_sky_glyph.queue_redraw()


func _draw_crest_mon() -> void:
	if _sky_glyph == null:
		return
	var c := _sky_glyph
	# Crisp miniature 10x10 Edo camp gable roof-mon directly on sky (with subtle dark backing shadow for snow/cloud contrast)
	var sh := Color(0.05, 0.03, 0.02, 0.65)
	var rim := _sky_rim_col
	var hi := Color("fff5d6")
	c.draw_rect(Rect2(2, 5, 8, 5), sh)
	c.draw_rect(Rect2(1, 5, 9, 1), sh)
	c.draw_rect(Rect2(4, 1, 2, 1), hi)
	c.draw_rect(Rect2(3, 2, 4, 1), rim)
	c.draw_rect(Rect2(2, 3, 6, 1), rim)
	c.draw_rect(Rect2(1, 4, 8, 1), hi)
	c.draw_rect(Rect2(2, 5, 1, 4), rim)
	c.draw_rect(Rect2(7, 5, 1, 4), rim)
	c.draw_rect(Rect2(4, 6, 2, 3), Color("e68346"))
	c.draw_rect(Rect2(4, 7, 2, 1), hi)
