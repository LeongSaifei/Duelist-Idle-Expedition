extends SceneTree
## Rebuild the single-source-of-truth unified samurai Design System theme (game_theme.tres).
## All 5 button tiers, borderless shoji CheckButton, recessed LineEdit, HSlider, OptionButton, ScrollBar, and ProgressBar live here.
const UI = preload("res://scripts/views/shared/ui_theme.gd")

func box(bg: String, border: String, padding := 6, kind := "panel", sunken := false, selected := false, variant := "") -> StyleBox:
	var style := preload("res://scripts/views/shared/samurai_style_box.gd").new()
	style.kind = kind
	style.bg_color = Color(bg)
	style.border_color = Color(border)
	style.accent_color = UI.SEAL
	style.sunken = sunken
	style.selected = selected
	style.style_variant = variant
	style.set_content_margin_all(padding)
	return style

func pad_box(bg: String, border: String, px: float, py: float, kind := "button", sunken := false, selected := false, variant := "") -> StyleBox:
	var style := box(bg, border, 0, kind, sunken, selected, variant)
	style.content_margin_left = px
	style.content_margin_right = px
	style.content_margin_top = py + (1.5 if sunken else 0.0)
	style.content_margin_bottom = maxf(1.0, py - (1.0 if sunken else 0.0))
	return style

func save_resource(style: Resource, path: String) -> void:
	var header := FileAccess.get_file_as_string(path).get_slice("\n", 0)
	var marker := header.find('uid="')
	var uid := ResourceUID.INVALID_ID
	if marker >= 0:
		uid = ResourceUID.text_to_id(header.substr(marker + 5).get_slice('"', 0))
	ResourceSaver.save(style, path)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(path, uid)

func _initialize() -> void:
	var theme: Theme = load("res://assets/ui/game_theme.tres").duplicate(true)
	var ink := UI.INK
	var muted := UI.MUTED
	var faint := UI.FAINT
	var ivory := UI.IVORY

	for type in theme.get_type_list():
		for name in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color", "font_placeholder_color", "font_disabled_color"]:
			theme.set_color(name, type, muted if name in ["font_disabled_color", "font_placeholder_color"] else ink)

	# 1. Secondary Washi Tablet Button (Button / OptionButton / CaptionButton)
	for type in ["Button", "OptionButton", "CaptionButton"]:
		theme.set_stylebox("normal", type, pad_box("f2ead7", "8b6b49", 10.0, 5.0, "button", false))
		theme.set_stylebox("hover", type, pad_box("faf4e6", "8b6b49", 10.0, 5.0, "button", false))
		theme.set_stylebox("pressed", type, pad_box("e2d7be", "5e4530", 10.0, 5.0, "button", true))
		theme.set_stylebox("hover_pressed", type, pad_box("e2d7be", "5e4530", 10.0, 5.0, "button", true))
		theme.set_stylebox("disabled", type, pad_box("e2d7be", "c5b99f", 10.0, 5.0, "panel", false, false, "disabled"))
		theme.set_stylebox("focus", type, box("00000000", "9e4232", 6, "focus"))
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(c, type, ink)
		theme.set_color("font_disabled_color", type, faint)
		theme.set_color("arrow_color", type, ink)

	# 2. Primary Vermilion Seal Button (PrimaryButton)
	theme.set_stylebox("normal", "PrimaryButton", pad_box("9e4232", "823325", 14.0, 5.0, "primary", false))
	theme.set_stylebox("hover", "PrimaryButton", pad_box("b44e3c", "823325", 14.0, 5.0, "primary", false))
	theme.set_stylebox("pressed", "PrimaryButton", pad_box("823325", "5e2218", 14.0, 5.0, "primary", true))
	theme.set_stylebox("hover_pressed", "PrimaryButton", pad_box("823325", "5e2218", 14.0, 5.0, "primary", true))
	theme.set_stylebox("disabled", "PrimaryButton", pad_box("e2d7be", "c5b99f", 14.0, 5.0, "panel", false, false, "disabled"))
	theme.set_stylebox("focus", "PrimaryButton", box("00000000", "9e4232", 6, "focus"))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(c, "PrimaryButton", ivory)
	theme.set_color("font_disabled_color", "PrimaryButton", faint)

	# 3. Quiet & Utility Icon Buttons (transparent at rest, soft washi lift on hover)
	var clear := StyleBoxEmpty.new()
	for type in ["QuietButton", "CaptionQuietButton", "UtilityButton"]:
		theme.set_stylebox("normal", type, clear)
		theme.set_stylebox("disabled", type, clear)
		theme.set_stylebox("hover", type, pad_box("faf4e6", "8b6b49", 6.0, 4.0, "button", false))
		theme.set_stylebox("pressed", type, pad_box("e2d7be", "5e4530", 6.0, 4.0, "button", true))
		theme.set_stylebox("hover_pressed", type, pad_box("e2d7be", "5e4530", 6.0, 4.0, "button", true))
		theme.set_stylebox("focus", type, box("00000000", "9e4232", 4, "focus"))
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(c, type, ink)
		theme.set_color("font_disabled_color", type, faint)

	# 4. TabButton (Zhu-pen bookmark underline — zero bulky raised chrome)
	theme.set_stylebox("normal", "TabButton", pad_box("00000000", "00000000", 10.0, 5.0, "tab", false, false))
	theme.set_stylebox("hover", "TabButton", pad_box("f2ead780", "8b6b49", 10.0, 5.0, "tab", false, false))
	theme.set_stylebox("pressed", "TabButton", pad_box("faf4e6", "9e4232", 10.0, 5.0, "tab", false, true))
	theme.set_stylebox("hover_pressed", "TabButton", pad_box("faf4e6", "9e4232", 10.0, 5.0, "tab", false, true))
	theme.set_stylebox("disabled", "TabButton", pad_box("00000000", "00000000", 10.0, 5.0, "tab", false, false))
	theme.set_stylebox("focus", "TabButton", box("00000000", "9e4232", 4, "focus"))
	theme.set_color("font_color", "TabButton", muted)
	theme.set_color("font_hover_color", "TabButton", ink)
	theme.set_color("font_focus_color", "TabButton", ink)
	theme.set_color("font_pressed_color", "TabButton", UI.SEAL)
	theme.set_color("font_hover_pressed_color", "TabButton", UI.SEAL)
	theme.set_color("font_disabled_color", "TabButton", faint)

	# 5. DangerButton (Soft rose-washi at rest, vermilion seal on press)
	theme.set_type_variation("DangerButton", "Button")
	theme.set_font("font", "DangerButton", UI.Typography.ACTION)
	theme.set_font_size("font_size", "DangerButton", 15)
	theme.set_stylebox("normal", "DangerButton", pad_box("f5e7e1", "9e4232", 12.0, 5.0, "button", false))
	theme.set_stylebox("hover", "DangerButton", pad_box("fbeee8", "9e4232", 12.0, 5.0, "button", false))
	theme.set_stylebox("pressed", "DangerButton", pad_box("9e4232", "823325", 12.0, 5.0, "primary", true))
	theme.set_stylebox("hover_pressed", "DangerButton", pad_box("9e4232", "823325", 12.0, 5.0, "primary", true))
	theme.set_stylebox("disabled", "DangerButton", pad_box("e2d7be", "c5b99f", 12.0, 5.0, "panel", false, false, "disabled"))
	theme.set_stylebox("focus", "DangerButton", box("00000000", "9e4232", 6, "focus"))
	theme.set_color("font_color", "DangerButton", UI.SEAL)
	theme.set_color("font_hover_color", "DangerButton", UI.SEAL_PRESSED)
	theme.set_color("font_focus_color", "DangerButton", UI.SEAL)
	theme.set_color("font_pressed_color", "DangerButton", ivory)
	theme.set_color("font_hover_pressed_color", "DangerButton", ivory)
	theme.set_color("font_disabled_color", "DangerButton", faint)

	# 6. Recessed LineEdit (clearly distinct from raised buttons!)
	theme.set_stylebox("normal", "LineEdit", pad_box("e2d7be", "8b6b49", 8.0, 5.0, "field", false, false))
	theme.set_stylebox("focus", "LineEdit", pad_box("e8dec7", "9e4232", 8.0, 5.0, "field", false, true))
	theme.set_stylebox("read_only", "LineEdit", pad_box("ebe2cc", "8b6b49", 8.0, 5.0, "field", false, false))
	theme.set_color("caret_color", "LineEdit", UI.SEAL)
	theme.set_color("font_placeholder_color", "LineEdit", muted)

	# 7. Global Borderless Wooden Shoji CheckButton
	var sw_on: Texture2D = load("res://assets/ui/samurai/switch_on.svg")
	var sw_off: Texture2D = load("res://assets/ui/samurai/switch_off.svg")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", clear)
	theme.set_stylebox("focus", "CheckButton", box("00000000", "9e4232", 4, "focus"))
	for key in ["checked", "checked_disabled", "checked_mirrored", "checked_disabled_mirrored"]:
		theme.set_icon(key, "CheckButton", sw_on)
	for key in ["unchecked", "unchecked_disabled", "unchecked_mirrored", "unchecked_disabled_mirrored"]:
		theme.set_icon(key, "CheckButton", sw_off)
	theme.set_constant("h_separation", "CheckButton", 8)

	# 8. Global Borderless HSlider (recessed sand-wood track + sculpted bead grabber)
	var slider_track := UI.box("d5c7aa", "d5c7aa", 3, 0)
	slider_track.content_margin_top = 3
	slider_track.content_margin_bottom = 3
	var slider_fill := UI.box("9e4232", "9e4232", 3, 0)
	slider_fill.content_margin_top = 3
	slider_fill.content_margin_bottom = 3
	theme.set_stylebox("slider", "HSlider", slider_track)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	theme.set_icon("grabber", "HSlider", load("res://assets/ui/samurai/slider_grabber.svg"))
	theme.set_icon("grabber_highlight", "HSlider", load("res://assets/ui/samurai/slider_grabber_hover.svg"))

	# 9. OptionButton, PopupMenu, PanelContainer, TooltipPanel, ScrollBars, Separators
	theme.set_icon("arrow", "OptionButton", load("res://assets/ui/codex/chevron.svg"))
	theme.set_stylebox("panel", "PopupMenu", box("f6efde", "8b6b49", 6, "panel", false, false, "folio"))
	theme.set_stylebox("hover", "PopupMenu", pad_box("e4d8be", "8b6b49", 8.0, 4.0, "panel", false, false, "cubby"))
	theme.set_color("font_hover_color", "PopupMenu", UI.SEAL)
	theme.set_constant("v_separation", "PopupMenu", 5)
	theme.set_stylebox("panel", "PanelContainer", box("f2ead7", "8b6b49", 10, "panel"))
	# Shared smoked-lacquer tooltip with warm ivory text.
	var tooltip_panel := pad_box("1d1814", "8b6b49", 12.0, 7.0, "panel", false, false, "tooltip")
	tooltip_panel.bg_color = Color(0.115, 0.095, 0.08, 0.96)
	tooltip_panel.content_margin_left = 13.0
	theme.set_stylebox("panel", "TooltipPanel", tooltip_panel)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_hover_pressed_color", "font_pressed_color"]:
		theme.set_color(state, "TooltipLabel", Color("f6efe0"))
	for state in ["font_disabled_color", "font_placeholder_color"]:
		theme.set_color(state, "TooltipLabel", Color(0.75, 0.71, 0.64))
	theme.set_color("font_shadow_color", "TooltipLabel", Color(0.03, 0.02, 0.01, 0.72))
	theme.set_constant("shadow_offset_x", "TooltipLabel", 0)
	theme.set_constant("shadow_offset_y", "TooltipLabel", 1)
	theme.set_font("font", "TooltipLabel", UI.Typography.BODY)
	theme.set_font_size("font_size", "TooltipLabel", 12)
	theme.set_constant("line_spacing", "TooltipLabel", 4)
	UI.configure_scrollbars(theme)

	var divider := StyleBoxLine.new()
	divider.color = Color("d5c7aa")
	divider.thickness = 1
	theme.set_stylebox("separator", "HSeparator", divider)

	save_resource(theme, "res://assets/ui/game_theme.tres")
	var frame := box("ebe2cc", "8b6b49", 16, "window")
	save_resource(frame, "res://assets/ui/samurai/frame.tres")
	save_resource(box("e5dcc6", "8b6b49", 8, "panel", false, false, "spine"), "res://assets/ui/codex/index.tres")
	save_resource(box("f4ecda", "8b6b49", 12, "panel", false, false, "folio"), "res://assets/ui/codex/paper.tres")
	save_resource(box("e8e0cc", "8b6b49", 8, "panel", false, false, "cubby"), "res://assets/ui/codex/stage.tres")
	for padding in [8, 12]:
		save_resource(box("f2ead7", "8b6b49", padding, "panel"), "res://assets/ui/samurai/paper_%d.tres" % padding)
	print("Rebuilt unified samurai Design System theme (game_theme.tres)")
	quit()
