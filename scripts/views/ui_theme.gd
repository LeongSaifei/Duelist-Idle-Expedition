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
	"home": preload("res://assets/ui/icons/source/camp/home.svg"),
	"weapon": preload("res://assets/ui/icons/source/combat/weapon.svg"),
	"member": preload("res://assets/ui/icons/source/camp/member.svg"),
	"party": preload("res://assets/ui/icons/source/camp/party.svg"),
	"recruit": preload("res://assets/ui/icons/source/camp/recruit.svg"),
	"book": preload("res://assets/ui/icons/source/controls/book.svg"),
	"coin": preload("res://assets/ui/icons/source/resources/coin.svg"),
	"wood": preload("res://assets/ui/icons/source/resources/wood.svg"),
	"iron": preload("res://assets/ui/icons/source/resources/iron.svg"),
	"metal": preload("res://assets/ui/icons/source/resources/metal.svg"),
	"hide": preload("res://assets/ui/icons/source/resources/hide.svg"),
	"dust": preload("res://assets/ui/icons/source/resources/dust.svg"),
	"ash": preload("res://assets/ui/icons/source/resources/ash.svg"),
	"amber": preload("res://assets/ui/icons/source/resources/amber.svg"),
	"armor": preload("res://assets/ui/icons/source/combat/armor.svg"),
	"accessory": preload("res://assets/ui/icons/source/combat/accessory.svg"),
	"skill": preload("res://assets/ui/icons/source/combat/skill.svg"),
	"forge": preload("res://assets/ui/icons/source/camp/forge.svg"),
	"camp": preload("res://assets/ui/icons/source/camp/camp.svg"),
	"pvp": preload("res://assets/ui/icons/source/combat/pvp.svg"),
	"settings": preload("res://assets/ui/icons/source/system/settings.svg"),
	"save": preload("res://assets/ui/icons/source/system/save.svg"),
	"move": preload("res://assets/ui/icons/source/system/move.svg"),
	"eye": preload("res://assets/ui/icons/source/system/eye.svg"),
	"exit": preload("res://assets/ui/icons/source/system/exit.svg"),
	"compact": preload("res://assets/ui/icons/source/system/compact.svg"),
	"map": preload("res://assets/ui/icons/source/expedition/map.svg"),
	"start": preload("res://assets/ui/icons/source/expedition/start.svg"),
	"upgrade": preload("res://assets/ui/icons/source/camp/upgrade.svg"),
	"expand": preload("res://assets/ui/icons/source/camp/expand.svg"),
	"reward": preload("res://assets/ui/icons/source/resources/reward.svg"),
	"restore": preload("res://assets/ui/icons/source/system/restore.svg"),
	"reset": preload("res://assets/ui/icons/source/system/reset.svg"),
	"help": preload("res://assets/ui/icons/source/system/help.svg"),
	"close": preload("res://assets/ui/icons/source/controls/close.svg"),
	"confirm": preload("res://assets/ui/icons/source/controls/confirm.svg"),
	"play": preload("res://assets/ui/icons/source/controls/play.svg"),
	"pause": preload("res://assets/ui/icons/source/controls/pause.svg"),
	"previous": preload("res://assets/ui/icons/source/controls/previous.svg"),
	"next": preload("res://assets/ui/icons/source/controls/next.svg"),
	"room": preload("res://assets/ui/icons/source/controls/room.svg"),
	"join": preload("res://assets/ui/icons/source/controls/join.svg"),
	"monster": preload("res://assets/ui/icons/source/combat/monster.svg"),
	"search": preload("res://assets/ui/icons/source/controls/search.svg"),
	"health": preload("res://assets/ui/icons/source/combat/health.svg"),
	"defense": preload("res://assets/ui/icons/source/combat/defense.svg"),
	"speed": preload("res://assets/ui/icons/source/combat/speed.svg"),
	"lock": preload("res://assets/ui/icons/source/system/lock.svg"),
	"refresh": preload("res://assets/ui/icons/source/camp/refresh.svg"),
	"training": preload("res://assets/ui/icons/source/camp/training.svg"),
	"classes": preload("res://assets/ui/icons/source/camp/classes.svg"),
	"history": preload("res://assets/ui/icons/source/system/history.svg"),
	"retry": preload("res://assets/ui/icons/source/expedition/retry.svg"),
	"replay": preload("res://assets/ui/icons/source/controls/replay.svg"),
	"back": preload("res://assets/ui/icons/source/controls/back.svg"),
	"retreat": preload("res://assets/ui/icons/source/expedition/retreat.svg"),
	"display": preload("res://assets/ui/icons/source/system/display.svg"),
	"pin": preload("res://assets/ui/icons/source/system/pin.svg"),
	"motion": preload("res://assets/ui/icons/source/system/motion.svg"),
	"tools": preload("res://assets/ui/icons/source/system/tools.svg"),
	"folder": preload("res://assets/ui/icons/source/system/folder.svg"),
}

static func resource_symbol(key: String) -> String:
	return {"gold":"coin","metals":"metal"}.get(key,key)

static func icon(symbol: String) -> Texture2D:
	if not ICONS.has(symbol):
		push_warning("Unknown UI icon: " + symbol)
	return ICONS.get(symbol, ICONS.member)

static func button_icon(button: Button, symbol: String, width := 20) -> void:
	if button.has_meta("ui_icon_player"):
		button.get_meta("ui_icon_player").set_symbol(symbol)
	else:
		button.icon = icon(symbol)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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

## Ten logical pixels keep overflow discoverable and the thumb usable at any DPI.
## Use flat fills: the ornamental panel renderer skips tracks narrower than 4px.
static func configure_scrollbars(theme: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		for state in ["scroll", "scroll_focus"]:
			theme.set_stylebox(state, type, box("ddd2b9", "c4b393", 3, 5))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var color := "947957" if state == "grabber" else "71583d"
			theme.set_stylebox(state, type, box(color, color, 3, 5))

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
