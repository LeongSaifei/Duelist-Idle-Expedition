extends RefCounted
## Reusable pixel UI skin. Artwork can replace the nine-patch textures independently.
const INK := Color("34443e")
const MUTED := Color("7b8273")
const GREEN := Color("3c7865")
const ORANGE := Color("a56632")
const BG := Color("e4ede6")
static var pixel_textures := {}
static var icon_textures := {}

static func pixel_box(background: String, border := "78685e", padding := 8) -> StyleBoxTexture:
	var key := background + border
	if not pixel_textures.has(key):
		var bitmap := Image.create(24, 24, false, Image.FORMAT_RGBA8)
		bitmap.fill(Color.TRANSPARENT)
		var base := Color(background)
		var edge := Color(border)
		# Nested stepped silhouettes keep corners crisp when the center is stretched.
		for inset in range(5):
			var color: Color = [edge.darkened(0.22), edge, base.lightened(0.32), base.darkened(0.18), base][inset]
			var cut := maxi(0, 4 - inset)
			for y in range(inset, 24 - inset):
				for x in range(inset, 24 - inset):
					var corner_distance := mini(x - inset, 23 - inset - x) + mini(y - inset, 23 - inset - y)
					if corner_distance >= cut:
						bitmap.set_pixel(x, y, color)
		pixel_textures[key] = ImageTexture.create_from_image(bitmap)
	var style := StyleBoxTexture.new()
	style.texture = pixel_textures[key]
	style.set_texture_margin_all(8)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

static func icon(symbol: String) -> Texture2D:
	if icon_textures.has(symbol):
		return icon_textures[symbol]
	var patterns := {
		"settings": ["......####......", "..##..#++#..##..", ".#++###++###++#.", ".#++++++++++++#.", "..#+++####+++#..", "###++#....#++###", "#++++#....#++++#", "#++++#....#++++#", "###++#....#++###", "..#+++####+++#..", ".#++++++++++++#.", ".#++###++###++#.", "..##..#++#..##..", "......####......"],
		"save": [".############...", ".#++#.....#++#..", ".#++#..##.#+++#.", ".#++#..##.#+++#.", ".#++#.....#+++#.", ".#++#######+++#.", ".#++++++++++++#.", ".#++#######+++#.", ".#+#.......#++#.", ".#+#.#####.#++#.", ".#+#.......#++#.", ".#+#.#####.#++#.", ".#+#.......#++#.", ".##############."],
		"move": [".......#........", "......###.......", ".....#####......", ".......#........", "...#...#...#....", "..##...#...##...", ".#############..", "..##...#...##...", "...#...#...#....", ".......#........", ".....#####......", "......###.......", ".......#........"],
		"eye": ["................", "................", ".....######.....", "...##......##...", "..#...####...#..", ".#...#++###...#.", "#....#++###....#", ".#...######...#.", "..#...####...#..", "...##......##...", ".....######....."],
		"exit": [".......##.......", ".......##.......", "...##..##..##...", "..##...##...##..", ".##....##....##.", ".##....##....##.", ".##....##....##.", ".##..........##.", ".##..........##.", "..##........##..", "...##......##...", "....########....", "......####......"],
		"compact": [".##############.", ".#++++++++++++#.", ".##############.", ".#............#.", ".#............#.", ".#....#########.", ".#....#+++++++#.", ".#....#########.", ".#....#.......#.", ".#....#.......#.", ".##############."],
		"book": [".######.######..", ".#++++###++++#..", ".#++++#.#++++#..", ".#++++#.#++++#..", ".#++++#.#++++#..", ".#++++#.#++++#..", ".#++++#.#++++#..", ".#++++#.#++++#..", ".######.######..", "......###......."],
		"coin": [".....#####......", "...##+++++##....", "..#+++++++++#...", "..#+++###+++#...", ".#++++#+#++++#..", ".#++++#+#++++#..", ".#++++###++++#..", "..#+++++++++#...", "..#+++++++++#...", "...##+++++##....", ".....#####......"],
		"wood": [".........####...", ".......##+++#...", ".....##++++##...", "...##++++##+#...", "..#++++##++#....", ".##++##+++#.....", ".#+##+++##......", ".#++#+##........", "..####.........."],
		"iron": ["................", "....########....", "...#++++++++#...", "..#++++++++++#..", ".#++++++++++++#.", ".#++++++++++++#.", ".#++++++++++++#.", ".##############.", "................"],
		"metal": [".......##.......", "......#++#......", ".....#++++#.....", "....#++++++#....", "...#++++++++#...", "..#++++++++++#..", "..#++++++++++#..", "...#++++++++#...", "....#++++++#....", ".....#++++#.....", "......#++#......", ".......##......."],
		"home": [".......#........", "......#+#.......", ".....#+++#......", "....#+++++#.....", "...#+++++++#....", "..#+++++++++#...", ".#############..", "...#+++++++#....", "...#++###++#....", "...#++#+#++#....", "...#++#+#++#....", "...#########...."],
		"member": [".....####.......", "....######......", "...##++++##.....", "...#++++++#.....", "...#..##..#.....", "...###..###.....", "....#++++#......", "....##++##......", ".....####.......", "...###++###.....", "..#++++++++#....", ".##++####++##...", ".#+++####+++#...", ".############..."],
		"party": ["...###...###....", "..#+++#.#+++#...", "..#+++#.#+++#...", "...###...###....", ".####.###.####..", ".#+++#+++#+++#..", ".#+++#+++#+++#..", ".#####+++#####..", "......###.......", "....#######.....", "...#+++++++#....", "...#########...."],
		"recruit": ["...#............", "...##########...", "...#++++++++#...", "...#+++##++#....", "...#++####+#....", "...#+++##+++#...", "...#++++++++#...", "...##########...", "...#............", "...#............", "...#............", "..###...........", ".#####.........."],
		"bag": [".....#####......", "....#+++++#.....", "....#######.....", "...#+++++++#....", "..#+++++++++#...", "..###########...", "..#++++#++++#...", "..#+++###+++#...", "..#++++#++++#...", "..#+++++++++#...", "..#+++++++++#...", "...#########...."],
		"weapon": ["..........###...", ".........#++#...", "........#++#....", ".......#++#.....", "......#++#......", ".....#++#.......", "..#.#++#........", "..#####+........", "...###..........", "...####.........", "..##..#.........", ".##.............", ".#.............."],
		"armor": ["...###...###....", "..#+++###+++#...", ".#+++++++++++#..", ".###+++++++###..", "...#+++++++#....", "...#+++++++#....", "...#+++++++#....", "...#+++++++#....", "...#+++++++#....", "...#########....", "...#+++++++#....", "...#########...."],
		"accessory": [".....#####......", "....#.....#.....", "...#.......#....", "...#.......#....", "...#.......#....", "....#.....#.....", ".....##.##......", "......###.......", ".....#+++#......", "....#+++++#.....", ".....#+++#......", "......###......."],
		"skill": [".......##.......", "......#+#.......", ".....#++#.......", "....#++#........", "...#+++#####....", "...####+++#.....", "......#++#......", ".....#++#.......", ".....#+#........", ".....##........."],
	}
	var rows: Array = patterns.get(symbol, patterns.member)
	var bitmap := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	bitmap.fill(Color.TRANSPARENT)
	for y in rows.size():
		for x in str(rows[y]).length():
			var mark: String = str(rows[y])[x]
			if mark != ".":
				bitmap.set_pixel(x, y + 1, Color("62554f") if mark == "#" else Color("c8a96c"))
	icon_textures[symbol] = ImageTexture.create_from_image(bitmap)
	return icon_textures[symbol]

static func box(background: String, border := "b7b6a0", radius := 3, padding := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.corner_detail = 1
	style.anti_aliasing = false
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
	result.set_stylebox("panel", "PanelContainer", pixel_box("f2ead4"))
	for kind in ["Button", "OptionButton"]:
		result.set_stylebox("normal", kind, pixel_box("e4d8b8", "8b7765", 7))
		result.set_stylebox("hover", kind, pixel_box("fff0c9", "a27a40", 7))
		result.set_stylebox("pressed", kind, pixel_box("cbdcb5", "59775b", 7))
		result.set_stylebox("hover_pressed", kind, pixel_box("dcebc9", "59775b", 7))
		result.set_stylebox("disabled", kind, pixel_box("ddd9c9", "a7a393", 7))
		var focus := box("ffffff00", "c58a3a", 3, 0)
		focus.set_border_width_all(2)
		result.set_stylebox("focus", kind, focus)
	result.set_stylebox("normal", "LineEdit", box("fffcf1", "bab8a0", 2, 7))
	result.set_stylebox("focus", "LineEdit", box("fffcf1", "64896e", 2, 7))
	result.set_stylebox("panel", "PopupMenu", box("ffffff"))
	result.set_color("font_color", "PopupMenu", INK)
	result.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	result.set_stylebox("panel", "TooltipPanel", box("263e40", "263e40", 7, 10))
	result.set_color("font_color", "TooltipLabel", Color("ffffff"))
	result.set_constant("separation", "VBoxContainer", 6)
	result.set_constant("separation", "HBoxContainer", 6)
	return result

static func primary(button: Button) -> void:
	button.add_theme_stylebox_override("normal", pixel_box("54866c", "3c6752", 8))
	button.add_theme_stylebox_override("hover", pixel_box("649b7d", "3c6752", 8))
	button.add_theme_stylebox_override("pressed", pixel_box("39654f", "2b4f3f", 8))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)

static func utility_button(symbol: String, caption := "", extent := 32) -> Button:
	var button := Button.new()
	button.name = symbol.capitalize() + "Button"
	button.icon = icon(symbol)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.text = caption
	button.custom_minimum_size = Vector2(extent, extent)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", pixel_box("ddc699", "8c7359", 4))
	button.add_theme_stylebox_override("hover", pixel_box("fff0c9", "a27a40", 4))
	button.add_theme_stylebox_override("pressed", pixel_box("bfb58c", "695d47", 4))
	button.add_theme_stylebox_override("hover_pressed", pixel_box("d7cb9d", "695d47", 4))
	return button
