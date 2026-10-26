extends RefCounted
## Reusable pixel UI skin. Artwork can replace the nine-patch textures independently.
const Typography = preload("res://scripts/views/typography.gd")
const DEFAULT_FONT = Typography.BODY
const INK := Color("e8dfcc")
const MUTED := Color("a59c8d")
const GREEN := Color("c5aa76")
const ORANGE := Color("d48e71")
const BG := Color("141619")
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
	return preload("res://assets/ui/game_theme.tres").duplicate()

static func primary(button: Button) -> void:
	button.theme_type_variation = "PrimaryButton"
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.remove_theme_stylebox_override(state)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("f5e8cf"))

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
