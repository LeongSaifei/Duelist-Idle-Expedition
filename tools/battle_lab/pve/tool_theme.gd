extends RefCounted
## Keep standalone tools independent of the game's pixel font and parchment UI.
static func apply(control: Control) -> void:
	var theme := ThemeDB.get_default_theme().duplicate(true) as Theme
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Segoe UI", "Arial"])
	for type_name in theme.get_type_list():
		for font_name in theme.get_font_list(type_name):
			theme.set_font(font_name, type_name, font)
	theme.default_font = font
	theme.default_font_size = 14
	control.theme = theme
