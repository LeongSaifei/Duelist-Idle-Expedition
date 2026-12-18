extends RefCounted
## Unified Design Tokens & Japanese material skin (single source of truth across every page).
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const IconSurface = preload("res://scripts/views/shared/icons/icon_surface.gd")
const Icons = preload("res://scripts/views/shared/icons/ui_icons.gd")
const ResourceHint = preload("res://scripts/views/shared/widgets/resource_tooltip.gd")
const Resources = preload("res://scripts/views/shared/widgets/ui_resources.gd")
const SamuraiStyleBox = preload("res://scripts/views/shared/rendering/samurai_style_box.gd")
const DEFAULT_FONT = Typography.BODY
const WASHI_TEX: Texture2D = preload("res://assets/ui/textures/washi_paper.png")
const SKY_INK := Color("f6efe0")
const SKY_INK_HOVER := Color("fffaf0")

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
const MAX_FLAT_BOXES := 256
static var _flat_boxes: Dictionary = {}
static var pixel_textures := {}

static func set_copy(control: Control, value: String) -> void:
	if control is RichTextLabel:
		if control.has_method("set_description"):
			control.set_description(value)
		else:
			Typography.set_rich_copy(control, value)
		return
	var formatted := Glossary.resolve_copy(value, true) if value.contains("[[icon:") else ""
	preload("res://scripts/views/shared/widgets/level_copy.gd").set_text(control, Glossary.resolve_copy(value), formatted)


static func copy_ink(control: Control, key := &"font_color") -> Color:
	return preload("res://scripts/views/shared/widgets/level_copy.gd").display_ink(control, key)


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

static var ICONS: Dictionary:
	get: return Icons.SYMBOLS

static func resource_symbol(key: String) -> String:
	return Icons.resource_symbol(key)

static func icon(symbol: String, surface: StringName = &"light") -> Texture2D:
	return Icons.texture(symbol, surface)

static func resource_icon(resource_key: String, surface: StringName = &"light") -> Texture2D:
	return Icons.resource(resource_key, surface)

static func icon_rect(id: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect:
	var rect := Icons.make_rect(id, extent, surface, ignore_mouse)
	var key := id.trim_prefix("resources/")
	if not Glossary.is_known_resource(key):
		key = str(Icons.RESOURCE_ALIASES.find_key(key))
	ResourceHint.identify(rect, key)
	return rect

static func texture_rect(tex: Texture2D, extent := 16, ignore_mouse := true) -> TextureRect:
	return Icons.make_texture_rect(tex, extent, ignore_mouse)

static func _symbol_of_texture(tex: Texture2D) -> String:
	return Icons.symbol_of(tex)

static func set_icon_surface(control: Control, surface: StringName) -> void:
	Icons.set_surface(control, surface)
	if control is RichTextLabel and control.has_meta("ui_rich_copy"):
		Typography.set_rich_copy(control, control.get_meta("ui_rich_copy"))

static func button_icon(button: Button, symbol: String, width := 20, surface: StringName = &"") -> void:
	Icons.apply_button(button, symbol, width, surface)

## Draw canonical handmade washi fiber grain over any light-paper CanvasItem surface.
static func draw_washi_grain(target: CanvasItem, rect: Rect2, alpha := 0.24, tint := Color(0.95, 0.90, 0.78, 1.0)) -> void:
	if target != null and rect.size.x > 0.0 and rect.size.y > 0.0 and alpha > 0.0:
		target.draw_texture_rect(WASHI_TEX, rect, true, Color(tint.r, tint.g, tint.b, alpha))

## Apply canonical floating sky-ink legibility (warm ivory + 1px dark outline + 1px drop shadow) to any Label or Button.
static func apply_sky_ink(control: Control, font_color := SKY_INK, font_size := -1, outline_alpha := 0.38, shadow_alpha := 0.74) -> void:
	if control == null:
		return
	control.add_theme_color_override("font_color", font_color)
	control.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, outline_alpha))
	control.add_theme_constant_override("outline_size", 1)
	control.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.02, shadow_alpha))
	control.add_theme_constant_override("shadow_offset_x", 0)
	control.add_theme_constant_override("shadow_offset_y", 1)
	if font_size > 0:
		control.add_theme_font_size_override("font_size", font_size)

## Canonical translucent smoked-ink hover/active veil for frameless sky-bar controls.
static func sky_slip(bg := Color(0.07, 0.065, 0.06, 0.38), top_sheen := Color(1.0, 0.96, 0.88, 0.22), radius := 4, pad_x := 0.0, pad_y := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_border_width_all(0)
	sb.border_width_top = 1
	sb.border_color = top_sheen
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 4
	sb.anti_aliasing = true
	if pad_x > 0.0:
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
	if pad_y > 0.0:
		sb.content_margin_top = pad_y
		sb.content_margin_bottom = pad_y
	return sb

## Canonical 1px whisper ivory hairline divider for floating sky-ink bars and ribbons.
static func sky_hairline(height := 10, container_height := 24, color := Color(0.96, 0.92, 0.84, 0.26)) -> Control:
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.custom_minimum_size = Vector2(1, container_height)
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size = Vector2(1, height)
	line.color = color
	wrap.add_child(line)
	return wrap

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
	var style := preload("res://scripts/views/shared/rendering/samurai_style_box.gd").new()
	style.kind = kind
	style.style_variant = variant
	style.bg_color = Color(background)
	style.border_color = Color(border)
	style.sunken = sunken
	style.set_content_margin_all(padding)
	return style

static func padded_ornament(background: String, border := "b6a17c", pad_x := 10.0, pad_y := 4.0, kind := "button", sunken := false, variant := "") -> StyleBox:
	var style := preload("res://scripts/views/shared/rendering/samurai_style_box.gd").new()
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
	set_icon_surface(button, &"dark")


## Chamfered samurai war-order wooden tally button (战令木札) with semantic tones:
## "vermilion" (出征/下一关), "bronze" (再战/再战本关), "cedar" (整备旅团/管理阵容).
static func style_war_order_button(button: Button, tone := "vermilion", pad_x := 22.0, pad_y := 7.0) -> void:
	# 与本阵朱泥手雕印、暖杉木同源的清雅和风色板（温和透亮，告别发闷焦黑）
	var palettes := {
		"vermilion": ["a24231", "b74e3b", "833325", "e8cc8c", "f7e2aa"],
		"bronze": ["8d5b36", "a26b41", "704628", "e6cb8e", "f5dfa8"],
		"cedar": ["6c523b", "806247", "543f2d", "dec692", "f0dbb0"],
	}
	var p: Array = palettes.get(tone, palettes["vermilion"])
	style_war_order_button_custom(button, p, "e4d9c2", "9c8b70", Color("8a7c66"), pad_x, pad_y)


static func style_war_order_button_custom(
	button: Button,
	p: Array,
	disabled_bg := "e4d9c2",
	disabled_trim := "9c8b70",
	disabled_font := Color("8a7c66"),
	pad_x := 22.0,
	pad_y := 7.0,
	disabled_bottom_inset := 2.0
) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament(String(p[0]), String(p[3]), pad_x, pad_y, "panel", false, "war_order"))
	button.add_theme_stylebox_override("hover", padded_ornament(String(p[1]), String(p[4]), pad_x, pad_y, "panel", false, "war_order_hover"))
	button.add_theme_stylebox_override("focus", padded_ornament(String(p[1]), String(p[4]), pad_x, pad_y, "panel", false, "war_order_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament(String(p[2]), String(p[3]), pad_x, pad_y, "panel", true, "war_order_pressed"))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament(String(p[2]), String(p[3]), pad_x, pad_y, "panel", true, "war_order_pressed"))
	var disabled_style := padded_ornament(disabled_bg, disabled_trim, pad_x, pad_y, "panel", false, "war_order_disabled")
	disabled_style.set("war_order_disabled_bottom_inset", disabled_bottom_inset)
	button.add_theme_stylebox_override("disabled", disabled_style)
	Typography.apply(button, &"heading")
	for state in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("faf0d9"))
	button.add_theme_color_override("font_hover_color", Color("fff7e6"))
	button.add_theme_color_override("font_disabled_color", disabled_font)
	button.add_theme_color_override("font_shadow_color", Color(0.12, 0.05, 0.02, 0.68))
	button.add_theme_constant_override("shadow_offset_x", 0)
	button.add_theme_constant_override("shadow_offset_y", 1)
	set_icon_surface(button, &"dark")
	button.add_theme_color_override("icon_disabled_color", Color(disabled_font.r, disabled_font.g, disabled_font.b, 0.72))


## Asymmetric hinoki/bamboo wooden slip button (浅桧木牍签) for secondary settlement actions.
static func style_cedar_slip_button(button: Button, pad_x := 16.0, pad_y := 5.0) -> void:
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
	set_icon_surface(button, &"light")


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
	set_icon_surface(button, &"light")

static func style_tablet_button(button: Button, pad_x := 10.0, pad_y := 4.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("f2ead7", "8b6b49", pad_x, pad_y, "button", false))
	button.add_theme_stylebox_override("hover", padded_ornament("faf4e6", "9e7950", pad_x, pad_y, "button", false, "button_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament("e2d7be", "5e4530", pad_x, pad_y, "button", true))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("e2d7be", "5e4530", pad_x, pad_y, "button", true))
	button.add_theme_stylebox_override("disabled", padded_ornament("e2d7be", "c5b99f", pad_x, pad_y, "panel", false, "disabled"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_disabled_color", FAINT)
	set_icon_surface(button, &"light")

static func style_seal_button(button: Button, pad_x := 16.0, pad_y := 6.0, seal := false) -> void:
	var kind := "seal" if seal else "primary"
	button.add_theme_stylebox_override("normal", padded_ornament("9e4232", "823325", pad_x, pad_y, kind, false))
	button.add_theme_stylebox_override("hover", padded_ornament("b44e3c", "823325", pad_x, pad_y, kind, false, "button_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament("823325", "5e2218", pad_x, pad_y, kind, true))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("823325", "5e2218", pad_x, pad_y, kind, true))
	button.add_theme_stylebox_override("disabled", padded_ornament("e2d7be", "c5b99f", pad_x, pad_y, "panel", false, "disabled"))
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, IVORY)
	button.add_theme_color_override("font_disabled_color", FAINT)
	set_icon_surface(button, &"dark")
	button.add_theme_color_override("icon_disabled_color", Color(0.54, 0.48, 0.40, 0.62))

static func style_danger_button(button: Button, pad_x := 12.0, pad_y := 5.0) -> void:
	button.add_theme_stylebox_override("normal", padded_ornament("f5e7e1", "9e4232", pad_x, pad_y, "button", false))
	button.add_theme_stylebox_override("hover", padded_ornament("fbeee8", "9e4232", pad_x, pad_y, "button", false, "button_hover"))
	button.add_theme_stylebox_override("pressed", padded_ornament("9e4232", "823325", pad_x, pad_y, "primary", true))
	button.add_theme_stylebox_override("hover_pressed", padded_ornament("9e4232", "823325", pad_x, pad_y, "primary", true))
	button.add_theme_stylebox_override("disabled", padded_ornament("e2d7be", "c5b99f", pad_x, pad_y, "panel", false, "disabled"))
	button.add_theme_color_override("font_color", SEAL)
	button.add_theme_color_override("font_hover_color", SEAL_PRESSED)
	button.add_theme_color_override("font_focus_color", SEAL)
	button.add_theme_color_override("font_pressed_color", IVORY)
	button.add_theme_color_override("font_hover_pressed_color", IVORY)
	button.add_theme_color_override("font_disabled_color", FAINT)
	set_icon_surface(button, &"light")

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
	set_icon_surface(button, &"dark")
	button.add_theme_color_override("icon_disabled_color", Color(0.54, 0.48, 0.40, 0.62))

static func utility_button(symbol: String, caption := "", extent := 32) -> Button:
	var button := Button.new()
	button.name = symbol.capitalize() + "Button"
	button_icon(button, symbol)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_copy(button, caption)
	button.custom_minimum_size = Vector2(extent, extent)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.theme_type_variation = "UtilityButton"
	return button

## Borderless solid carved Hanko seal badge (vermilion / moss / gold / walnut).
static func hanko_seal(bg_hex := "a63626", pad_x := 8.0, pad_y := 2.0, rim_hex := "e07a6270") -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg_hex)
	sb.set_border_width_all(0)
	sb.border_width_top = 1
	sb.border_color = Color(rim_hex)
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0.06, 0.03, 0.02, 0.30)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 1)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

## Shared flat style. Duplicate the returned resource before applying local mutations.
static func make_box(
	bg: Color,
	border := Color.TRANSPARENT,
	radius := 3,
	border_w := 0,
	pad_x := 0.0,
	pad_y := 0.0
) -> StyleBoxFlat:
	var properties := {
		"bg_color": bg,
		"border_width_left": border_w, "border_width_top": border_w,
		"border_width_right": border_w, "border_width_bottom": border_w,
		"corner_radius_top_left": radius, "corner_radius_top_right": radius,
		"corner_radius_bottom_left": radius, "corner_radius_bottom_right": radius,
	}
	if border_w > 0:
		properties["border_color"] = border
	if pad_x > 0.0:
		properties["content_margin_left"] = pad_x
		properties["content_margin_right"] = pad_x
	if pad_y > 0.0:
		properties["content_margin_top"] = pad_y
		properties["content_margin_bottom"] = pad_y
	return flat_box(properties)


## Shared flat style with explicit asymmetric margins, shadows, or corner values.
static func flat_box(properties: Dictionary) -> StyleBoxFlat:
	var names := properties.keys()
	names.sort()
	var key: Array = []
	for name in names:
		key.append(name)
		key.append(properties[name])
	if _flat_boxes.has(key):
		return _flat_boxes[key]
	var box := StyleBoxFlat.new()
	for name in names:
		box.set(name, properties[name])
	if _flat_boxes.size() >= MAX_FLAT_BOXES:
		_flat_boxes.clear()
	_flat_boxes[key] = box
	return box


## Borderless elevated handmade-washi floating slip for Toasts, Tooltips & transient banners.
static func floating_slip(pad_l := 16.0, pad_r := 14.0, pad_y := 7.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("faf4e6f6")
	sb.set_border_width_all(0)
	sb.border_width_top = 1
	sb.border_color = Color(1.0, 0.99, 0.96, 0.92)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.10, 0.06, 0.03, 0.28)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = pad_l
	sb.content_margin_right = pad_r
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

static func is_keyboard_focus_visible() -> bool:
	return SamuraiStyleBox.keyboard_focus_visible

static func set_keyboard_focus_visible(visible: bool) -> void:
	SamuraiStyleBox.keyboard_focus_visible = visible

## Canonical accessible keyboard focus ring (visible only on keyboard navigation, never after mouse clicks).
static func focus_ring(_radius := 3, color := SEAL) -> StyleBox:
	var sb := SamuraiStyleBox.new()
	sb.kind = "focus"
	sb.bg_color = Color.TRANSPARENT
	sb.border_color = color
	sb.accent_color = color
	sb.set_content_margin_all(2.0)
	return sb

## Unified Edo walnut & aged-brass corner wood-peg close button ("木榫小钮") for dark/full-bleed frames.
static func style_walnut_peg_close(btn: Button) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 15)
	var norm := StyleBoxFlat.new()
	norm.bg_color = Color("3a291de0")
	norm.set_border_width_all(0)
	norm.border_width_top = 1
	norm.border_color = Color("cfa96c7a")
	norm.set_corner_radius_all(2)
	norm.shadow_color = Color(0.05, 0.03, 0.02, 0.36)
	norm.shadow_size = 3
	norm.shadow_offset = Vector2(0, 1)
	var hov := norm.duplicate()
	hov.bg_color = Color("5a3b27f2")
	hov.border_color = Color("f0cf88b8")
	var prs := norm.duplicate()
	prs.bg_color = Color("281b12f6")
	prs.border_width_top = 0
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color("e8d2a6"))
	btn.add_theme_color_override("font_hover_color", Color("fff2cc"))
	btn.add_theme_color_override("font_pressed_color", Color("d4b47c"))


static func set_spacing(container: Control, separation: int, v_separation := -1) -> void:
	if container is HFlowContainer or container is VFlowContainer or container is GridContainer:
		container.add_theme_constant_override(&"h_separation", separation)
		container.add_theme_constant_override(&"v_separation", v_separation if v_separation >= 0 else separation)
	else:
		container.add_theme_constant_override(&"separation", separation)


static func set_margins(container: MarginContainer, left := 0, top := 0, right := 0, bottom := 0) -> void:
	var keys := [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]
	var vals := [left, top, right, bottom]
	for i in 4:
		if vals[i] > 0:
			container.add_theme_constant_override(keys[i], vals[i])


static func set_panel_style(panel: Control, style: StyleBox) -> void:
	panel.add_theme_stylebox_override(&"panel", style)


static func set_ink(control: Control, color: Color) -> void:
	control.add_theme_color_override(&"font_color", color)


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	pixel_textures.clear()
	_flat_boxes.clear()
