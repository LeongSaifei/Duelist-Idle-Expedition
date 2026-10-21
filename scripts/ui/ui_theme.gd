extends RefCounted
## Temporary light theme for the functional UI scaffold, not final art direction.
const INK := Color("34443e")
const MUTED := Color("7b8273")
const GREEN := Color("3c7865")
const ORANGE := Color("a56632")
const BG := Color("e4ede6")

static func box(background: String, border := "b7b6a0", radius := 3, padding := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

static func create() -> Theme:
	var result := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC", "sans-serif"])
	result.default_font = font
	result.default_font_size = 14
	for kind in ["Label", "Button", "CheckButton", "OptionButton", "LineEdit"]:
		result.set_color("font_color", kind, INK)
		result.set_color("font_focus_color", kind, INK)
	result.set_color("default_color", "RichTextLabel", MUTED)
	result.set_color("font_placeholder_color", "LineEdit", MUTED)
	result.set_color("font_disabled_color", "Button", Color("78847b"))
	result.set_color("font_hover_color", "Button", GREEN)
	result.set_color("font_pressed_color", "Button", GREEN)
	result.set_color("font_hover_pressed_color", "Button", GREEN)
	result.set_stylebox("panel", "PanelContainer", box("f6f2e3"))
	for kind in ["Button", "OptionButton"]:
		result.set_stylebox("normal", kind, box("eee8d4", "aca991", 3, 7))
		result.set_stylebox("hover", kind, box("fff4d8", "b19055", 3, 7))
		result.set_stylebox("pressed", kind, box("d5e6cc", "64896e", 3, 7))
		result.set_stylebox("disabled", kind, box("e4e3d8", "c3c3b6", 3, 7))
		var focus := box("ffffff00", "c58a3a", 3, 0)
		focus.set_border_width_all(2)
		result.set_stylebox("focus", kind, focus)
	result.set_stylebox("normal", "LineEdit", box("fffcf1", "bab8a0", 2, 7))
	result.set_stylebox("focus", "LineEdit", box("fffcf1", "64896e", 2, 7))
	result.set_stylebox("panel", "PopupMenu", box("ffffff"))
	result.set_stylebox("panel", "TooltipPanel", box("263e40", "263e40", 7, 10))
	result.set_color("font_color", "TooltipLabel", Color("ffffff"))
	result.set_constant("separation", "VBoxContainer", 8)
	result.set_constant("separation", "HBoxContainer", 8)
	return result

static func primary(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box("54866c", "3c6752", 3, 8))
	button.add_theme_stylebox_override("hover", box("649b7d", "3c6752", 3, 8))
	button.add_theme_stylebox_override("pressed", box("39654f", "2b4f3f", 3, 8))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)

static func utility_button(symbol: String, caption := "", extent := 32) -> Button:
	var button := Button.new()
	button.name = symbol.capitalize() + "Button"
	button.icon = load("res://assets/ui/" + symbol + ".svg")
	button.text = caption
	button.custom_minimum_size = Vector2(extent, extent)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", box("eee8d4", "aca991", 3, 4))
	button.add_theme_stylebox_override("hover", box("fff4d8", "b19055", 3, 4))
	button.add_theme_stylebox_override("pressed", box("d5e6cc", "64896e", 3, 4))
	return button
