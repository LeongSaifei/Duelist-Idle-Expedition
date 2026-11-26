@tool
extends HBoxContainer
## Reusable tiered level signature: a mineral-ink LV seal plate (evolves by camp tier) and crisp numeral.
const UI = preload("res://scripts/views/ui_theme.gd")
var stamp := Label.new()
var number := Label.new()
var suffix := Label.new()
var _plate_style := StyleBoxFlat.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_style.bg_color = Color("7c6548")
	_plate_style.content_margin_left = 3.5
	_plate_style.content_margin_right = 3.5
	_plate_style.content_margin_top = 0.5
	_plate_style.content_margin_bottom = 0.5
	_plate_style.corner_radius_top_left = 2
	_plate_style.corner_radius_top_right = 1
	_plate_style.corner_radius_bottom_left = 1
	_plate_style.corner_radius_bottom_right = 2
	plate.add_theme_stylebox_override("panel", _plate_style)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(plate)
	plate.add_child(stamp)
	stamp.text = "LV"
	stamp.add_theme_font_override("font", UI.Typography.ACTION)
	stamp.add_theme_font_size_override("font_size", 8)
	stamp.add_theme_color_override("font_color", Color("faf1dc"))
	add_child(number)
	add_child(suffix)
	for label in [number, suffix]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color", Color("3e3328"))
		label.add_theme_font_size_override("font_size", 12)
	number.add_theme_font_override("font", UI.Typography.HEADING)
	suffix.add_theme_font_override("font", UI.Typography.CAPTION)
	set_level(1)

func set_level(value: int, detail := "") -> void:
	number.text = str(value)
	suffix.text = detail
	suffix.visible = not detail.is_empty()
	tooltip_text = "等级 %d" % value
	# Evolve the mineral seal plate pigment cleanly across camp eras
	if value >= 30:
		_plate_style.bg_color = Color("38506b")
		stamp.add_theme_color_override("font_color", Color("f5d888"))
	elif value >= 20:
		_plate_style.bg_color = Color("9e3f2e")
		stamp.add_theme_color_override("font_color", Color("fbf2e2"))
	elif value >= 10:
		_plate_style.bg_color = Color("8f6736")
		stamp.add_theme_color_override("font_color", Color("fbf2d6"))
	elif value >= 4:
		_plate_style.bg_color = Color("526d4a")
		stamp.add_theme_color_override("font_color", Color("f6f4e6"))
	else:
		_plate_style.bg_color = Color("7c6548")
		stamp.add_theme_color_override("font_color", Color("faf1dc"))
