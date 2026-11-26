extends RefCounted
## Unified Design Tokens & Japanese material skin (single source of truth across every page).
const Typography = preload("res://scripts/views/typography.gd")
const DEFAULT_FONT = Typography.BODY

# 5-step warm washi paper elevation ladder
const PAPER_RAISED := Color("faf4e6")
const PAPER_BASE := Color("f2ead7")
const PAPER_WARM := Color("ebe2cc")
const PAPER_RECESS := Color("e2d7be")
const PAPER_DEEP := Color("d5c7aa")

# 3-step Japanese cedar / hinoki timber ladder
const WOOD_LIGHT := Color("8b6b49")
const WOOD_MID := Color("5e4530")
const WOOD_DEEP := Color("3b2b1e")

# Ink & mineral accents
const INK := Color("342b22")
const MUTED := Color("736858")
const FAINT := Color("9a8f7d")
const IVORY := Color("fbf4e4")
const SEAL := Color("9e4232")
const SEAL_HOVER := Color("b44e3c")
const SEAL_PRESSED := Color("823325")
const DANGER_PAPER := Color("f5e7e1")
const DANGER_HOVER := Color("fbeee8")
const GREEN := Color("526d4a")
const GOLD := Color("b8833c")
const ORANGE := SEAL
const BG := PAPER_WARM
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
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", width)
	button.add_theme_constant_override("h_separation", 6)

static func box(background: String, _border := "b6a17c", radius := 3, padding := 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background)
	style.set_border_width_all(0)
	style.set_corner_radius_all(radius)
	style.corner_detail = 2
	style.anti_aliasing = true
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

static func ornament(background: String, border := "b6a17c", padding := 12, kind := "panel", variant := "", sunken := false) -> StyleBox:
	var style := preload("res://scripts/views/samurai_style_box.gd").new()
	style.kind = kind
	style.style_variant = variant
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.sunken = sunken
	style.set_content_margin_all(padding)
	return style

static func padded_ornament(background: String, border := "b6a17c", pad_x := 10.0, pad_y := 4.0, kind := "button", sunken := false, variant := "") -> StyleBox:
	var style := preload("res://scripts/views/samurai_style_box.gd").new()
	style.kind = kind
	style.style_variant = variant
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.sunken = sunken
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y + (2.0 if sunken else 0.0)
	style.content_margin_bottom = maxf(1.0, pad_y - (1.0 if sunken else 0.0))
	return style


## Environment-integrated urushi-walnut seal plaque button embedded inside dark wood ledges.
static func style_ledge_seal_button(button: Button, pad_x := 18.0, pad_y := 6.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("663024", "e0b868", pad_x, pad_y, "panel", false, "wood_seal_ledge"))
	button.add_theme_stylebox_override("hover", padded_ornament("7b3a2b", "f4d88c", pad_x, pad_y, "panel", false, "wood_seal_ledge"))
	button.add_theme_stylebox_override("pressed", padded_ornament("52231a", "d4ab5c", pad_x, pad_y, "panel", true, "wood_seal_pressed"))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("52231a", "d4ab5c", pad_x, pad_y, "panel", true, "wood_seal_pressed"))
	button.add_theme_stylebox_override("disabled", padded_ornament("312217", "594330", pad_x, pad_y, "panel", false, "wood_seal_disabled"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("faf0da"))
	button.add_theme_color_override("font_hover_color", Color("fce9b8"))
	button.add_theme_color_override("font_disabled_color", Color("8f7b65"))
	button.add_theme_color_override("icon_normal_color", Color("f4d88c"))
	button.add_theme_color_override("icon_hover_color", Color("ffe7a8"))
	button.add_theme_color_override("icon_disabled_color", Color("7a6855"))


## Chamfered samurai war-order wooden tally button (战令木札) with semantic tones:
## "vermilion" (出征/下一关), "bronze" (再战/再战本关), "cedar" (整备旅团/管理阵容).
static func style_war_order_button(button: Button, tone := "vermilion", pad_x := 22.0, pad_y := 7.0) -> void:
	var palettes := {
		"vermilion": ["983727", "ae4230", "7a291c", "f0cd7c", "ffe6a6"],
		"bronze": ["6e3b27", "834830", "572d1d", "e2b96c", "f7d894"],
		"cedar": ["4e3927", "624933", "3d2c1e", "e6c47c", "fae1a3"],
	}
	var p: Array = palettes.get(tone, palettes["vermilion"])
	button.add_theme_stylebox_override("normal", padded_ornament(p[0], p[3], pad_x, pad_y, "panel", false, "war_order"))
	button.add_theme_stylebox_override("hover", padded_ornament(p[1], p[4], pad_x, pad_y, "panel", false, "war_order_hover"))
	button.add_theme_stylebox_override("focus", padded_ornament(p[1], p[4], pad_x, pad_y, "panel", false, "war_order_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament(p[2], p[3], pad_x, pad_y, "panel", true, "war_order_pressed"))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament(p[2], p[3], pad_x, pad_y, "panel", true, "war_order_pressed"))
	button.add_theme_stylebox_override("disabled", padded_ornament("e8dec7", "a49276", pad_x, pad_y, "panel", false, "war_order_disabled"))
	Typography.apply(button, &"heading")
	for state in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("fbf3e0"))
	button.add_theme_color_override("font_hover_color", Color("fff8e6"))
	button.add_theme_color_override("font_disabled_color", Color("8a7c66"))
	button.add_theme_color_override("icon_normal_color", Color(p[3]))
	button.add_theme_color_override("icon_hover_color", Color(p[4]))
	button.add_theme_color_override("icon_disabled_color", Color("9a8c76"))


## Asymmetric hinoki/bamboo wooden slip button (浅桧木牍签) for secondary settlement actions.
static func style_cedar_slip_button(button: Button, pad_x := 14.0, pad_y := 5.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("ede2ca", "8b6b49", pad_x, pad_y, "panel", false, "cedar_slip"))
	button.add_theme_stylebox_override("hover", padded_ornament("f6eedc", "8b6b49", pad_x, pad_y, "panel", false, "cedar_slip_hover"))
	button.add_theme_stylebox_override("focus", padded_ornament("f6eedc", "8b6b49", pad_x, pad_y, "panel", false, "cedar_slip_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament("dfd2b6", "5e4530", pad_x, pad_y, "panel", true, "cedar_slip_pressed"))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("dfd2b6", "5e4530", pad_x, pad_y, "panel", true, "cedar_slip_pressed"))
	button.add_theme_stylebox_override("disabled", padded_ornament("e4dac4", "b8ac94", pad_x, pad_y, "panel", false, "cedar_slip_disabled"))
	Typography.apply(button, &"body")
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_disabled_color", FAINT)


## Light antique-hinoki chest clasp with forged brass pull-ring (浅桧黄铜拉环匣扣).
## Pressed/open state recedes gently into warm cedar-sand instead of turning red, so it never competes with 出征.
static func style_chest_clasp_button(button: Button, pad_x := 14.0, pad_y := 9.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("eae0c8", "b58f49", pad_x, pad_y, "panel", false, "brass_clasp"))
	button.add_theme_stylebox_override("hover", padded_ornament("f3ead6", "c89c4d", pad_x, pad_y, "panel", false, "brass_clasp_hover"))
	button.add_theme_stylebox_override("focus", padded_ornament("f3ead6", "c89c4d", pad_x, pad_y, "panel", false, "brass_clasp_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament("d9cab0", "a4793c", pad_x, pad_y, "panel", true, "cedar_slip_pressed"))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("e0d2ba", "b48844", pad_x, pad_y, "panel", true, "cedar_slip_pressed"))
	button.add_theme_stylebox_override("disabled", padded_ornament("e5dac2", "b0a088", pad_x, pad_y, "panel", false, "brass_clasp"))
	Typography.apply(button, &"heading")
	button.add_theme_color_override("font_color", Color("3a2b1d"))
	button.add_theme_color_override("font_hover_color", Color("261a10"))
	button.add_theme_color_override("font_focus_color", Color("261a10"))
	button.add_theme_color_override("font_pressed_color", Color("2b1d12"))
	button.add_theme_color_override("font_hover_pressed_color", Color("2b1d12"))
	button.add_theme_color_override("font_disabled_color", Color("968773"))

static func style_tablet_button(button: Button, pad_x := 10.0, pad_y := 4.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("f2ead7", "8b6b49", pad_x, pad_y, "button", false))
	button.add_theme_stylebox_override("hover", padded_ornament("faf4e6", "8b6b49", pad_x, pad_y, "button", false))
	button.add_theme_stylebox_override("pressed", padded_ornament("e2d7be", "5e4530", pad_x, pad_y, "button", true))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("e2d7be", "5e4530", pad_x, pad_y, "button", true))
	button.add_theme_stylebox_override("disabled", padded_ornament("e2d7be", "c5b99f", pad_x, pad_y, "panel", false, "disabled"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_disabled_color", FAINT)

static func style_seal_button(button: Button, pad_x := 16.0, pad_y := 6.0, seal := false) -> void:
	var kind := "seal" if seal else "primary"
	button.add_theme_stylebox_override("normal", padded_ornament("9e4232", "823325", pad_x, pad_y, kind, false))
	button.add_theme_stylebox_override("hover", padded_ornament("b44e3c", "823325", pad_x, pad_y, kind, false))
	button.add_theme_stylebox_override("pressed", padded_ornament("823325", "5e2218", pad_x, pad_y, kind, true))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("823325", "5e2218", pad_x, pad_y, kind, true))
	button.add_theme_stylebox_override("disabled", padded_ornament("e2d7be", "c5b99f", pad_x, pad_y, "panel", false, "disabled"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, IVORY)
	button.add_theme_color_override("font_disabled_color", FAINT)

static func style_danger_button(button: Button, pad_x := 12.0, pad_y := 5.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("f5e7e1", "9e4232", pad_x, pad_y, "button", false))
	button.add_theme_stylebox_override("hover", padded_ornament("fbeee8", "9e4232", pad_x, pad_y, "button", false))
	button.add_theme_stylebox_override("pressed", padded_ornament("9e4232", "823325", pad_x, pad_y, "primary", true))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("9e4232", "823325", pad_x, pad_y, "primary", true))
	button.add_theme_stylebox_override("disabled", padded_ornament("e2d7be", "c5b99f", pad_x, pad_y, "panel", false, "disabled"))
	button.add_theme_color_override("font_color", SEAL)
	button.add_theme_color_override("font_hover_color", SEAL_PRESSED)
	button.add_theme_color_override("font_focus_color", SEAL)
	button.add_theme_color_override("font_pressed_color", IVORY)
	button.add_theme_color_override("font_hover_pressed_color", IVORY)
	button.add_theme_color_override("font_disabled_color", FAINT)

static func style_estate_button(button: Button, pad_x := 10.0, pad_y := 4.0) -> void:
	style_tablet_button(button, pad_x, pad_y)

static func style_estate_seal_button(button: Button, pad_x := 16.0, pad_y := 5.0, seal := false) -> void:
	style_seal_button(button, pad_x, pad_y, seal)

## Ten logical pixels keep overflow discoverable and the thumb usable at any DPI.
## Borderless anti-aliased recessed sand track + warm cedar thumb.
static func configure_scrollbars(theme: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		for state in ["scroll", "scroll_focus"]:
			theme.set_stylebox(state, type, box("d5c7aa", "d5c7aa", 3, 5))
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var color := "8b6b49" if state == "grabber" else "5e4530"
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
