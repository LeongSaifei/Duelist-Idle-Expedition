extends SceneTree
## Rebuild the shared samurai theme; all pages use game_theme.tres.

func box(bg: String, border: String, padding := 6) -> StyleBox:
	var style := preload("res://scripts/views/samurai_style_box.gd").new()
	style.bg_color = Color(bg)
	style.border_color = Color(border)
	style.set_content_margin_all(padding)
	return style

func _initialize() -> void:
	var theme: Theme = load("res://assets/ui/game_theme.tres").duplicate(true)
	var ink := Color("43382d")
	var muted := Color("806e57")
	for type in theme.get_type_list():
		for name in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color", "font_placeholder_color", "font_disabled_color"]:
			theme.set_color(name, type, muted if name in ["font_disabled_color", "font_placeholder_color"] else ink)
	for type in ["Button", "QuietButton", "CaptionQuietButton", "PrimaryButton", "TabButton", "OptionButton"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var style: StyleBox
			if state in ["pressed", "hover_pressed"]:
				style = box("914b3c", "783e32")
			elif state == "hover":
				style = box("f5ead0", "b5a080")
			elif state == "focus":
				style = box("00000000", "a34e39")
			else:
				style = box("e5d9bb", "bdac8d")
			style.kind = "focus" if state == "focus" else ("primary" if state in ["pressed", "hover_pressed"] else "button")
			theme.set_stylebox(state, type, style)
		for color in ["font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(color, type, Color("fff0d3"))
		theme.set_color("arrow_color", type, ink)
	# Primary commands share the codex seal color; disabled actions remain paper gray.
	theme.set_stylebox("normal", "PrimaryButton", box("914b3c", "783e32"))
	theme.set_stylebox("hover", "PrimaryButton", box("a95742", "783e32"))
	for color in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(color, "PrimaryButton", Color("fff0d3"))
	for state in ["normal", "focus", "read_only"]:
		theme.set_stylebox(state, "LineEdit", box("f3ead4", "b5a080"))
	theme.set_color("caret_color", "LineEdit", ink)
	theme.set_icon("arrow", "OptionButton", load("res://assets/ui/codex/chevron.svg"))
	theme.set_stylebox("panel", "PopupMenu", box("f0e4c9", "a58b68", 8))
	theme.set_stylebox("hover", "PopupMenu", box("d4bca0", "d4bca0", 3))
	theme.set_stylebox("panel", "PanelContainer", box("ede2c7", "b5a080", 10))
	theme.set_stylebox("panel", "TooltipPanel", box("f4e8ce", "9c805e", 8))
	theme.set_color("font_color", "TooltipLabel", ink)
	for state in ["scroll", "scroll_focus"]:
		theme.set_stylebox(state, "VScrollBar", box("dbceb1", "dbceb1", 1))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", box("aa9271", "aa9271", 3))
	theme.set_stylebox("separator", "HSeparator", box("b7a487", "b7a487", 0))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.get_stylebox(state, "PrimaryButton").kind = "primary"
	ResourceSaver.save(theme, "res://assets/ui/game_theme.tres")
	var frame := box("ded0af", "927653", 20)
	frame.kind = "window"
	ResourceSaver.save(frame, "res://assets/ui/samurai/frame.tres")
	ResourceSaver.save(box("e5d8b9", "b6a17c", 8), "res://assets/ui/codex/index.tres")
	ResourceSaver.save(box("eee4cc", "b6a17c", 12), "res://assets/ui/codex/paper.tres")
	ResourceSaver.save(box("e7dcc1", "b6a17c", 8), "res://assets/ui/codex/stage.tres")
	quit()
