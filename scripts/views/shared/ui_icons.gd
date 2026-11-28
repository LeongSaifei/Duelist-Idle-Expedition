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

const SOURCE_PREFIX := "res://assets/ui/icons/source/"

const SYMBOLS := {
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
	"skill": preload("res://assets/ui/icons/source/combat/skill.svg"),
	"forge": preload("res://assets/ui/icons/source/camp/forge.svg"),
	"bag": preload("res://assets/ui/icons/source/camp/bag.svg"),
	"shop": preload("res://assets/ui/icons/source/camp/shop.svg"),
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
	"inscription": preload("res://assets/ui/icons/source/combat/inscription.svg"),
	"smelt": preload("res://assets/ui/icons/source/camp/smelt.svg"),
	"doctrine": preload("res://assets/ui/icons/source/camp/doctrine.svg"),
	"oil": preload("res://assets/ui/icons/source/combat/oil.svg"),
	"almanac": preload("res://assets/ui/icons/source/camp/almanac.svg"),
	"ema": preload("res://assets/ui/icons/source/camp/ema.svg"),
	"tea": preload("res://assets/ui/icons/source/camp/tea.svg"),
	"gift": preload("res://assets/ui/icons/source/camp/gift.svg"),
	"bond": preload("res://assets/ui/icons/source/camp/bond.svg"),
	"audio": preload("res://assets/ui/icons/source/system/audio.svg"),
	"mute": preload("res://assets/ui/icons/source/system/mute.svg"),
	"export": preload("res://assets/ui/icons/source/system/export.svg"),
	"import": preload("res://assets/ui/icons/source/system/import.svg"),
	"fast_forward": preload("res://assets/ui/icons/source/controls/fast_forward.svg"),
}

const RESOURCE_ALIASES := {
	"gold": "coin",
	"metals": "metal",
}

const ACHIEVEMENT_CATEGORIES := {
	AchievementContract.STAGE_ALL: preload("res://assets/ui/icons/frames/achievement_categories/achievement_all.png"),
	AchievementContract.STAGE_CAMP: preload("res://assets/ui/icons/frames/achievement_categories/achievement_camp.png"),
	AchievementContract.STAGE_TRAINING: preload("res://assets/ui/icons/frames/achievement_categories/achievement_training.png"),
	AchievementContract.STAGE_JOURNEY: preload("res://assets/ui/icons/frames/achievement_categories/achievement_journey.png"),
	AchievementContract.STAGE_SEASONS: preload("res://assets/ui/icons/frames/achievement_categories/achievement_almanac.png"),
	AchievementContract.STAGE_SECRET: preload("res://assets/ui/icons/frames/achievement_categories/achievement_secret.png"),
}


static func resource_symbol(key: String) -> String:
	return String(RESOURCE_ALIASES.get(key, key))


static func has_symbol(symbol: String) -> bool:
	return SYMBOLS.has(symbol)


static func has_any(id: String) -> bool:
	if SYMBOLS.has(id) or SYMBOLS.has(resource_symbol(id)):
		return true
	return ItemIconsRef.has_icon(id)


## Fetch a canonical UI SVG icon adapted for the requested surface (&"light", &"dark", &"dark_color", &"dark_ivory").
static func get_texture(symbol: String, surface: StringName = &"light") -> Texture2D:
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
	var path := tex.resource_path
	if path.begins_with(SOURCE_PREFIX) and path.ends_with(".svg"):
		var key := path.get_file().get_basename()
		return key if SYMBOLS.has(key) else ""
	return ""


## Apply dual-surface adaptation cleanly to any Button, TextureRect, or LineEdit (including animated IconAnimationPlayer).
static func set_surface(control: Control, surface: StringName) -> void:
	if control == null:
		return
	var normalized: StringName = surface if surface != &"" else &"light"
	control.set_meta("ui_icon_surface", normalized)
	if control.has_meta("ui_icon_player"):
		var player = control.get_meta("ui_icon_player")
		if player != null and player.has_method("set_surface"):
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
			var sym := symbol_of(current)
			if not sym.is_empty():
				control.set(prop, get_texture(sym, normalized))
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
	if button.has_meta("ui_icon_player"):
		button.get_meta("ui_icon_player").set_symbol(symbol, effective)
	else:
		button.icon = get_texture(symbol, effective)
	if effective != &"light":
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
	if surface != &"" and surface != &"light":
		rect.set_meta("ui_icon_surface", surface)
	return rect


## Convenience factory for resource icons using canonical resource keys ("gold", "wood", "iron", "metals", etc.).
static func make_resource_rect(resource_key: String, extent := 16, surface: StringName = &"light", ignore_mouse := true) -> TextureRect:
	return make_rect(resource_symbol(resource_key), extent, surface, ignore_mouse)
