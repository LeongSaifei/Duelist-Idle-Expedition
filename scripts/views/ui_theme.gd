extends RefCounted
## Shared paper, ink and vermilion skin for every game surface.
const Typography = preload("res://scripts/views/typography.gd")
const DEFAULT_FONT = Typography.BODY
const INK := Color("353b34")
const MUTED := Color("746c5c")
const GREEN := Color("526448")
const ORANGE := Color("934e3c")
const BG := Color("e5decb")
static var pixel_textures := {}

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

const ICONS := {
	"home": preload("res://assets/ui/icons/source/home.svg"),
	"weapon": preload("res://assets/ui/icons/source/weapon.svg"),
	"member": preload("res://assets/ui/icons/source/member.svg"),
	"party": preload("res://assets/ui/icons/source/party.svg"),
	"recruit": preload("res://assets/ui/icons/source/recruit.svg"),
	"book": preload("res://assets/ui/icons/source/book.svg"),
	"coin": preload("res://assets/ui/icons/source/coin.svg"),
	"wood": preload("res://assets/ui/icons/source/wood.svg"),
	"iron": preload("res://assets/ui/icons/source/iron.svg"),
	"metal": preload("res://assets/ui/icons/source/metal.svg"),
	"armor": preload("res://assets/ui/icons/source/armor.svg"),
	"accessory": preload("res://assets/ui/icons/source/accessory.svg"),
	"skill": preload("res://assets/ui/icons/source/skill.svg"),
	"forge": preload("res://assets/ui/icons/source/forge.svg"),
	"camp": preload("res://assets/ui/icons/source/camp.svg"),
	"pvp": preload("res://assets/ui/icons/source/pvp.svg"),
	"settings": preload("res://assets/ui/icons/source/settings.svg"),
	"save": preload("res://assets/ui/icons/source/save.svg"),
	"move": preload("res://assets/ui/icons/source/move.svg"),
	"eye": preload("res://assets/ui/icons/source/eye.svg"),
	"exit": preload("res://assets/ui/icons/source/exit.svg"),
	"compact": preload("res://assets/ui/icons/source/compact.svg"),
	"map": preload("res://assets/ui/icons/source/map.svg"),
	"start": preload("res://assets/ui/icons/source/start.svg"),
	"upgrade": preload("res://assets/ui/icons/source/upgrade.svg"),
	"expand": preload("res://assets/ui/icons/source/expand.svg"),
	"reward": preload("res://assets/ui/icons/source/reward.svg"),
	"restore": preload("res://assets/ui/icons/source/restore.svg"),
	"reset": preload("res://assets/ui/icons/source/reset.svg"),
	"help": preload("res://assets/ui/icons/source/help.svg"),
	"close": preload("res://assets/ui/icons/source/close.svg"),
	"confirm": preload("res://assets/ui/icons/source/confirm.svg"),
	"play": preload("res://assets/ui/icons/source/play.svg"),
	"pause": preload("res://assets/ui/icons/source/pause.svg"),
	"previous": preload("res://assets/ui/icons/source/previous.svg"),
	"next": preload("res://assets/ui/icons/source/next.svg"),
	"room": preload("res://assets/ui/icons/source/room.svg"),
	"join": preload("res://assets/ui/icons/source/join.svg"),
	"monster": preload("res://assets/ui/icons/source/monster.svg"),
	"familiar": preload("res://assets/ui/icons/source/familiar.svg"),
	"search": preload("res://assets/ui/icons/source/search.svg"),
	"health": preload("res://assets/ui/icons/source/health.svg"),
	"defense": preload("res://assets/ui/icons/source/defense.svg"),
	"speed": preload("res://assets/ui/icons/source/speed.svg"),
	"lock": preload("res://assets/ui/icons/source/lock.svg"),
}

static func icon(symbol: String) -> Texture2D:
	if not ICONS.has(symbol):
		push_warning("Unknown UI icon: " + symbol)
	return ICONS.get(symbol, ICONS.member)

static func button_icon(button: Button, symbol: String, width := 20) -> void:
	if button.has_meta("ui_icon_player"):
		button.get_meta("ui_icon_player").set_symbol(symbol)
	else:
		button.icon = icon(symbol)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", width)
	button.add_theme_constant_override("h_separation", 6)

static func box(background: String, border := "b6a17c", radius := 3, padding := 12) -> StyleBoxFlat:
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

static func ornament(background: String, border := "b6a17c", padding := 12, kind := "panel") -> StyleBox:
	var style := preload("res://scripts/views/samurai_style_box.gd").new()
	style.kind = kind
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.set_content_margin_all(padding)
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
	button_icon(button, symbol)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.text = caption
	button.custom_minimum_size = Vector2(extent, extent)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.theme_type_variation = "UtilityButton"
	return button
