@tool
extends HBoxContainer
## Reusable level signature: a small ink LV stamp and a bold, readable numeral.
const UI = preload("res://scripts/views/ui_theme.gd")
var stamp := Label.new()
var number := Label.new()
var suffix := Label.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("786448")
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.corner_radius_top_left = 2
	style.corner_radius_bottom_right = 2
	plate.add_theme_stylebox_override("panel", style)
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
		label.add_theme_color_override("font_color", Color("75644b"))
		label.add_theme_font_size_override("font_size", 12)
	number.add_theme_font_override("font", UI.Typography.HEADING)
	suffix.add_theme_font_override("font", UI.Typography.CAPTION)
	set_level(1)

func set_level(value: int, detail := "") -> void:
	number.text = str(value)
	suffix.text = detail
	suffix.visible = not detail.is_empty()
	tooltip_text = "等级 %d" % value
