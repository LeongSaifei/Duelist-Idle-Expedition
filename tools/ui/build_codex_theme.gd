extends SceneTree
## Rebuild the shared samurai theme; all pages use game_theme.tres.

func box(bg: String, border: String, padding := 6) -> StyleBox:
	var style := preload("res://scripts/views/samurai_style_box.gd").new()
	style.bg_color = Color(bg)
	style.border_color = Color(border)
	style.set_content_margin_all(padding)
	return style

func save_resource(style: Resource, path: String) -> void:
	# Regeneration must preserve scene references through the existing resource UID.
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
	var ink := Color("353b34")
	var muted := Color("746c5c")
	for type in theme.get_type_list():
		for name in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color", "font_placeholder_color", "font_disabled_color"]:
			theme.set_color(name, type, muted if name in ["font_disabled_color", "font_placeholder_color"] else ink)
	for type in ["Button", "QuietButton", "CaptionQuietButton", "PrimaryButton", "TabButton", "OptionButton"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var style: StyleBox
			if state in ["pressed", "hover_pressed"]:
				style = box("914b3c", "783e32")
			elif state == "hover":
				style = box("fbf5e5", "b9ac91")
			elif state == "focus":
				style = box("00000000", "a34e39")
			else:
				style = box("e9e2d0", "b8ad94")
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
		theme.set_stylebox(state, "LineEdit", box("f3ead4", "b9ac91"))
	theme.set_color("caret_color", "LineEdit", ink)
	theme.set_icon("arrow", "OptionButton", load("res://assets/ui/codex/chevron.svg"))
	theme.set_stylebox("panel", "PopupMenu", box("f0e4c9", "a58b68", 8))
	theme.set_stylebox("hover", "PopupMenu", box("d4bca0", "d4bca0", 3))
	theme.set_stylebox("panel", "PanelContainer", box("f3eddc", "b9ac91", 10))
	theme.set_stylebox("panel", "TooltipPanel", box("f4e8ce", "9c805e", 8))
	theme.set_color("font_color", "TooltipLabel", ink)
	for state in ["scroll", "scroll_focus"]:
		theme.set_stylebox(state, "VScrollBar", box("dbceb1", "dbceb1", 1))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", box("aa9271", "aa9271", 3))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.get_stylebox(state, "PrimaryButton").kind = "primary"
	# Quiet commands stay visually secondary; focus and pressed states remain explicit.
	for type in ["QuietButton", "CaptionQuietButton"]:
		var quiet := box("00000000", "00000000")
		theme.set_stylebox("normal", type, quiet)
		theme.set_stylebox("disabled", type, quiet)
	for type in ["Button", "OptionButton", "TabButton", "PrimaryButton"]:
		theme.set_stylebox("disabled", type, box("e2ded2", "c4bead"))
		theme.set_color("font_disabled_color", type, Color("807d70"))
	# Separators should not acquire panel ornamentation.
	var divider := StyleBoxLine.new()
	divider.color = Color("c5baa2")
	divider.thickness = 1
	theme.set_stylebox("separator", "HSeparator", divider)
	save_resource(theme, "res://assets/ui/game_theme.tres")
	var frame := box("e5decb", "927653", 20)
	frame.kind = "window"
	save_resource(frame, "res://assets/ui/samurai/frame.tres")
	save_resource(box("e4ddca", "b6a17c", 8), "res://assets/ui/codex/index.tres")
	save_resource(box("f5efdf", "b6a17c", 12), "res://assets/ui/codex/paper.tres")
	save_resource(box("e8e4d5", "b6a17c", 8), "res://assets/ui/codex/stage.tres")
	for padding in [8, 12]:
		save_resource(box("f3eddc", "c0b69f", padding), "res://assets/ui/samurai/paper_%d.tres" % padding)
	quit()
