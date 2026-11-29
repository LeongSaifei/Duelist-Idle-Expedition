class_name UIIcons
extends RefCounted
## Unified UI Icon Registry, Dual-Surface Resolver & Widget Factory (single source of truth).
## Consolidates:
##   1) 76 canonical 24×24/48×48 SVG UI icons (`SYMBOLS`)
##   2) Resource key aliasing (`gold -> coin`, `metals -> metal`)
##   3) 32×32 item & neighbor keepsake icons (`ItemIcons` + dark-surface caching)
##   4) 6 achievement category icons (`ACHIEVEMENT_CATEGORIES`)
##   5) One-line pixel-crisp `TextureRect` / `Button` binding & canonical `symbol_of()` lookup.

const IconSurface = preload("res://scripts/views/shared/icon_surface.gd")
const ItemIconsRef = preload("res://scripts/views/shared/item_icons.gd")
const AchievementContract = preload("res://scripts/contracts/achievement_contract.gd")

const Index = preload("res://assets/icons/_generated/index.gd")
const Stamps = preload("res://scripts/views/camp/almanac_stamp_textures.gd")
const SYMBOLS := Index.SYMBOLS

const RESOURCE_ALIASES := Index.RESOURCE_ALIASES

const ACHIEVEMENT_CATEGORIES := {
	AchievementContract.STAGE_ALL: Index.PACK_TEXTURES["achievements/achievement_all"],
	AchievementContract.STAGE_CAMP: Index.PACK_TEXTURES["achievements/achievement_camp"],
	AchievementContract.STAGE_TRAINING: Index.PACK_TEXTURES["achievements/achievement_training"],
	AchievementContract.STAGE_JOURNEY: Index.PACK_TEXTURES["achievements/achievement_journey"],
	AchievementContract.STAGE_SEASONS: Index.PACK_TEXTURES["achievements/achievement_almanac"],
	AchievementContract.STAGE_SECRET: Index.PACK_TEXTURES["achievements/achievement_secret"],
}


static func resource_symbol(key: String) -> String:
	return String(RESOURCE_ALIASES.get(key, key))


static func has_symbol(symbol: String) -> bool:
	return SYMBOLS.has(symbol)


static func has_any(id: String) -> bool:
	if Index.QUALIFIED_SYMBOLS.has(id) or Index.PACK_TEXTURES.has(id):
		return true
	if Index.REGIONS.has(id):
		return true
	if id.begins_with("almanac/") and id.contains(":"):
		return Stamps.has_icon(id.trim_prefix("almanac/"))
	var provider = Index.PROVIDERS.get(Index.PROVIDER_IDS.get(id, ""))
	if provider and provider.has_icon(id.get_slice("/", 1)):
		return true
	if id.contains("/"):
		return false
	if SYMBOLS.has(id) or SYMBOLS.has(resource_symbol(id)):
		return true
	return ItemIconsRef.has_icon(id)


## Fetch a canonical UI icon adapted for the requested surface (&"light", &"dark", &"dark_color", &"dark_ivory").
static func get_texture(symbol: String, surface: StringName = &"light") -> Texture2D:
	if symbol.contains("/"):
		return texture(symbol, surface)
	if not SYMBOLS.has(symbol):
		push_warning("Unknown UI icon: " + symbol)
	var base: Texture2D = SYMBOLS.get(symbol, SYMBOLS.member)
	if surface == &"" or surface == &"light":
		return base
	return IconSurface.get_icon(symbol, base, surface)


## Fetch the canonical icon for a resource key ("gold", "wood", "iron", "hide", "dust", "ash", "amber", "metals").
static func resource(resource_key: String, surface: StringName = &"light") -> Texture2D:
	return get_texture(resource_symbol(resource_key), surface)


## Fetch a 32×32 item or neighbor keepsake icon, optionally adapted for dark surfaces.
static func item(icon_id: String, surface: StringName = &"light") -> Texture2D:
	var base: Texture2D = ItemIconsRef.texture(icon_id)
	if base == null or surface == &"" or surface == &"light":
		return base
	var resolved_surface: StringName = &"dark_color" if surface == &"dark" else surface
	return IconSurface.get_icon("item::" + icon_id, base, resolved_surface)


## Fetch an achievement category emblem by stage enum (`AchievementContract.STAGE_*`).
static func achievement_category(stage_id: int) -> Texture2D:
	return ACHIEVEMENT_CATEGORIES.get(stage_id, ACHIEVEMENT_CATEGORIES[AchievementContract.STAGE_ALL])


## Universal resolver: accepts any UI symbol, resource key ("gold"/"metals"), item ID, or keepsake ID ("ks_*").
static func resolve(id: String, surface: StringName = &"light") -> Texture2D:
	if id.contains("/"):
		return texture(id, surface)
	if SYMBOLS.has(id):
		return get_texture(id, surface)
	var res_sym := resource_symbol(id)
	if res_sym != id and SYMBOLS.has(res_sym):
		return get_texture(res_sym, surface)
	if ItemIconsRef.has_icon(id):
		return item(id, surface)
	return get_texture(id, surface)


## Canonical reverse lookup from any icon Texture2D (raw SVG or cached dark-surface ImageTexture) to its symbol ID.
static func symbol_of(tex: Texture2D) -> String:
	if tex == null:
		return ""
	if tex.has_meta("samurai_symbol"):
		var tagged := str(tex.get_meta("samurai_symbol"))
		return tagged if SYMBOLS.has(tagged) else ""
	var key = SYMBOLS.find_key(tex)
	return str(key) if key != null else ""


## Apply dual-surface adaptation cleanly to any Button, TextureRect, or LineEdit (including animated IconAnimationPlayer).
static func set_surface(control: Control, surface: StringName) -> void:
	if control == null:
		return
	var normalized: StringName = surface if surface != &"" else &"light"
	control.set_meta("ui_icon_surface", normalized)
	var player = control.get_meta("ui_icon_player", null) if control.has_meta("ui_icon_player") else null
	if player != null and not player.symbol.is_empty():
		player.set_surface(normalized)
	else:
		var prop := ""
		if control is Button:
			prop = "icon"
		elif control is TextureRect:
			prop = "texture"
		elif control is LineEdit:
			prop = "right_icon"
		if not prop.is_empty():
			var current: Texture2D = control.get(prop)
			var id := str(control.get_meta("ui_icon_id", ""))
			var variant := StringName(control.get_meta("ui_icon_variant", &"default"))
			if current is RegisteredIcon:
				id = current.icon_id
				variant = current.variant
				control.set_meta("ui_icon_id", id)
				control.set_meta("ui_icon_variant", variant)
			if id.is_empty():
				id = symbol_of(current)
			if not id.is_empty():
				control.set(prop, texture(id, normalized, variant))
	if control is Button:
		var btn := control as Button
		if normalized != &"light":
			btn.add_theme_color_override("icon_normal_color", Color.WHITE)
			btn.add_theme_color_override("icon_hover_color", Color(1.06, 1.03, 0.96, 1.0))
			btn.add_theme_color_override("icon_focus_color", Color(1.06, 1.03, 0.96, 1.0))
			btn.add_theme_color_override("icon_pressed_color", Color(0.95, 0.92, 0.86, 1.0))
			btn.add_theme_color_override("icon_hover_pressed_color", Color(0.95, 0.92, 0.86, 1.0))
			btn.add_theme_color_override("icon_disabled_color", Color(0.82, 0.78, 0.72, 0.45))
		else:
			for state in ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_disabled_color"]:
				if btn.has_theme_color_override(state):
					btn.remove_theme_color_override(state)


## Bind a crisp nearest-neighbor pixel icon to a Button with automatic IconAnimationPlayer + surface sync.
static func apply_button(button: Button, symbol: String, width := 20, surface: StringName = &"") -> void:
	if button == null:
		return
	var effective: StringName = surface if surface != &"" else StringName(button.get_meta("ui_icon_surface", &"light"))
	if surface != &"":
		button.set_meta("ui_icon_surface", surface)
	button.set_meta("ui_icon_id", symbol)
	button.set_meta("ui_icon_variant", &"default")
	var key: String = Index.QUALIFIED_SYMBOLS.get(symbol, resource_symbol(symbol))
	button.icon = texture(key, effective)
	if not button.has_meta("ui_icon_player") and button.has_meta("ui_motion_icon_bind"):
		var bind_icon: Callable = button.get_meta("ui_motion_icon_bind")
		if bind_icon.is_valid():
			bind_icon.call(button)
	if button.has_meta("ui_icon_player"):
		var player = button.get_meta("ui_icon_player")
		player.set_symbol(key, effective)
		if player.symbol.is_empty():
			button.icon = texture(key, effective)
	if surface != &"" or effective != &"light":
		set_surface(button, effective)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", width)
	button.add_theme_constant_override("h_separation", 8 if width >= 18 else 6)


## One-line factory for a crisp nearest-neighbor pixel TextureRect from any pre-resolved Texture2D (stamps, banners, crests).
static func make_texture_rect(tex: Texture2D, extent := 16, ignore_mouse := true) -> TextureRect:
	var rect := TextureRect.new()
	rect.custom_minimum_size = Vector2(extent, extent)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE if ignore_mouse else Control.MOUSE_FILTER_STOP
	if tex != null:
		rect.texture = tex
	return rect


## One-line factory for a crisp pixel-art icon TextureRect (supports UI symbols, resource keys, items, keepsakes).
static func make_rect(id: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect:
	var tex: Texture2D = resolve(id, surface) if not id.is_empty() else null
	var rect := make_texture_rect(tex, extent, ignore_mouse)
	rect.set_meta("ui_icon_id", id)
	if surface != &"" and surface != &"light":
		rect.set_meta("ui_icon_surface", surface)
	return rect


## Convenience factory for resource icons using canonical resource keys ("gold", "wood", "iron", "metals", etc.).
static func make_resource_rect(resource_key: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect:
	return make_rect(resource_symbol(resource_key), extent, surface, ignore_mouse)

## Stable purpose/name ID. Inventory uses the 32px rendition of a resource.
static func texture(id: String, surface: StringName = &"light", variant: StringName = &"default") -> Texture2D:
	if Index.QUALIFIED_SYMBOLS.has(id):
		var symbol: String = Index.QUALIFIED_SYMBOLS[id]
		if variant == &"inventory" and id.begins_with("resources/") and ItemIconsRef.has_icon("items/" + symbol):
			return item("items/" + symbol, surface)
		return get_texture(symbol, surface)
	if Index.PACK_TEXTURES.has(id):
		var base: Texture2D = Index.PACK_TEXTURES[id]
		return base if surface == &"light" or surface == &"" else IconSurface.get_icon(id, base, surface)
	var key := id.get_slice("/", 1)
	if Index.REGIONS.has(id):
		if id.begins_with("items/"):
			return item(id, surface)
		var region: Texture2D = Index.REGIONS[id]
		return region if surface in [&"", &"light"] else IconSurface.get_icon(id, region, surface)
	var provider = Index.PROVIDERS.get(Index.PROVIDER_IDS.get(id, ""))
	if provider and provider.has_icon(key):
		return provider.icon_texture(key, surface, variant)
	if id.begins_with("almanac/") and Stamps.has_icon(key):
		return Stamps.resolve(key, variant)
	if not id.contains("/"):
		return resolve(id, surface)
	push_warning("Unknown icon ID: " + id)
	return SYMBOLS.member


static func bind_button(button: Button, id: String, width := 20, surface: StringName = &"light") -> void:
	if button == null:
		return
	apply_button(button, id, width, surface)
