extends SceneTree
## Reapply semantic font roles while preserving the theme's colors and styles.
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const THEME_PATH := "res://assets/ui/game_theme.tres"

func _initialize() -> void:
	var theme: Theme = load(THEME_PATH)
	theme.default_font = Typography.BODY
	theme.default_font_size = 14
	for role in Typography.ROLES:
		var type: String = str(role).capitalize() + "Label"
		theme.set_type_variation(type, &"Label")
		_set_font(theme, type, role)
		theme.set_constant(&"line_spacing", type, Typography.ROLES[role].line_spacing)
	theme.set_type_variation(&"ValueLabel", &"Label")
	_set_font(theme, &"ValueLabel", &"section")
	theme.set_constant(&"line_spacing", &"ValueLabel", Typography.ROLES[&"section"].line_spacing)
	for type in [&"Button", &"OptionButton", &"PrimaryButton", &"QuietButton", &"TabButton"]:
		_set_font(theme, type, &"action")
	for type in [&"Label", &"LineEdit", &"CheckButton", &"CheckBox", &"PopupMenu"]:
		_set_font(theme, type, &"body")
	for type in [&"TooltipLabel", &"ProgressBar"]:
		_set_font(theme, type, &"caption")
	for pair in [[&"CaptionButton", &"Button"], [&"CaptionQuietButton", &"QuietButton"], [&"CaptionOption", &"OptionButton"]]:
		theme.set_type_variation(pair[0], pair[1])
		_set_font(theme, pair[0], &"caption")
	for key in [&"normal_font", &"bold_font", &"italics_font", &"bold_italics_font", &"mono_font"]:
		theme.set_font(key, &"RichTextLabel", Typography.BODY)
	for key in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size", &"mono_font_size"]:
		theme.set_font_size(key, &"RichTextLabel", 14)
	theme.set_constant(&"line_spacing", &"Label", Typography.ROLES[&"body"].line_spacing)
	theme.set_constant(&"line_separation", &"RichTextLabel", Typography.ROLES[&"body"].line_spacing)
	var error := ResourceSaver.save(theme, THEME_PATH)
	if error != OK:
		push_error("Cannot save typography theme: " + error_string(error))
	quit(0 if error == OK else 1)

func _set_font(theme: Theme, type: StringName, role: StringName) -> void:
	var spec: Dictionary = Typography.ROLES[role]
	theme.set_font(&"font", type, spec.font)
	theme.set_font_size(&"font_size", type, spec.size)
