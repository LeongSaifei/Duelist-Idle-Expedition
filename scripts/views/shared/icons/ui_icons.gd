class_name UIIcons
extends RefCounted
## Registry for logical-sized pixel art, surface colors and shared controls.

const Spacing = preload("res://scripts/contracts/copy_spacing.gd")
const IconSurface = preload("res://scripts/views/shared/icons/icon_surface.gd")
const ItemIconsRef = preload("res://scripts/views/shared/icons/item_icons.gd")
const AchievementContract = preload("res://scripts/contracts/achievement_contract.gd")

const Index = preload("res://assets/icons/_generated/index.gd")
const Sizes = preload("res://assets/icons/_generated/sizes.gd")
const Stamps = preload("res://scripts/views/camp/almanac/almanac_stamp_textures.gd")
# Introspection can request the whole registry; normal UI resolves one icon at a time.
static var SYMBOLS: Dictionary:
	get:
		var textures := {}
		for key in Index.SYMBOL_PATHS:
			textures[key] = load(Index.SYMBOL_PATHS[key])
		return textures

const RESOURCE_ALIASES := Index.RESOURCE_ALIASES
static var _sized_textures := {}
static var _atlas_images := {}
static var _text_sizes := {}
static var _usage_path := ""
static var _usage := {}

const ACHIEVEMENT_CATEGORY_IDS := {
	AchievementContract.STAGE_ALL: "achievements/achievement_all",
	AchievementContract.STAGE_CAMP: "achievements/achievement_camp",
	AchievementContract.STAGE_TRAINING: "achievements/achievement_training",
	AchievementContract.STAGE_JOURNEY: "achievements/achievement_journey",
	AchievementContract.STAGE_SEASONS: "achievements/achievement_almanac",
	AchievementContract.STAGE_SECRET: "achievements/achievement_secret",
}


static func resource_symbol(key: String) -> String:
	return String(RESOURCE_ALIASES.get(key, key))


static func has_symbol(symbol: String) -> bool:
	return Index.SYMBOL_PATHS.has(symbol)


static func _size_key(size: Vector2i) -> String:
	return str(size.x) if size.x == size.y else "%dx%d" % [size.x, size.y]


static func _extent(size: Variant) -> Vector2i:
	return Vector2i(size, size) if size is int else Vector2i(size)


static func _symbol(id: String) -> String:
	return String(Index.QUALIFIED_SYMBOLS.get(id, resource_symbol(id)))


## Register the exact display size for one text use. On a tie, start from the larger artwork.
static func text_source_size(id: String, font_size: int, variant: StringName = &"default") -> int:
	if font_size <= 0:
		return 0
	var key := _symbol(id)
	var registration := "%s:%s:%d" % [id, variant, font_size]
	if _text_sizes.has(registration):
		return _text_sizes[registration]
	var candidates: Array = []
	if variant != &"inventory" and Sizes.ROWS.has(key):
		candidates = Sizes.GENERAL_SIZES + Sizes.EXTRA.get(key, [])
	elif not _item_id_at(id, variant).is_empty():
		candidates = Sizes.ITEM_SIZES
	elif Sizes.DISPLAY_CELLS.has(id):
		var pack: String = Sizes.DISPLAY_CELLS[id][0]
		for atlas_id: String in Sizes.DISPLAY_ATLASES:
			if atlas_id.begins_with(pack + "/"):
				candidates.append(int(atlas_id.get_slice("/", 1)))
	else:
		candidates = Sizes.TEXT_SOURCE_SIZES.get(id, [])
	var best := 0
	for size: int in candidates:
		if not supports_size(id, size, variant):
			continue
		if best == 0 or absi(size - font_size) < absi(best - font_size) or (
			absi(size - font_size) == absi(best - font_size) and size > best):
			best = size
	_text_sizes[registration] = best
	return best


static func text_texture(id: String, font_size: int, surface: StringName = &"light", variant: StringName = &"default") -> Texture2D:
	var source := text_source_size(id, font_size, variant)
	if source == 0:
		return null
	var extent := Vector2i.ONE * font_size
	var result := _fit_texture(_texture_at(id, Vector2i.ONE * source, surface, variant), extent)
	if not _usage_path.is_empty() and result != null:
		_record_usage(id, extent, surface, variant, source)
	return result


static func fitting_size(id: String, available: float) -> int:
	var best := 0
	for size: int in Sizes.TEXT_SOURCE_SIZES.get(id, []):
		if size <= available:
			best = maxi(best, size)
	return best


static func supports_size(id: String, size: Variant, variant: StringName = &"default") -> bool:
	var extent := _extent(size)
	var logical := _size_key(extent)
	if variant == &"inventory":
		var item_id := _item_id_at(id, variant)
		return item_id.begins_with("items/") and Index.ITEM_SLOTS.has(item_id.get_slice("/", 1)) and Sizes.ITEMS.has(logical)
	if _has_general_size(_symbol(id), extent):
		return true
	var item_id := _item_id_at(id, variant)
	if not item_id.is_empty() and Sizes.ITEMS.has(logical):
		return true
	if not has_any(id):
		return false
	if Sizes.DISPLAY_CELLS.has(id):
		return Sizes.DISPLAY_ATLASES.has("%s/%s" % [Sizes.DISPLAY_CELLS[id][0], logical])
	if Index.SIZED_PROVIDER_IDS.has(id):
		var provider: Dictionary = Index.SIZED_PROVIDER_IDS[id]
		return extent.x == extent.y and extent.x in provider["sizes"] and (
			variant == &"default" or String(variant) in provider["variants"])
	for pattern in Sizes.SPECIALTY:
		if id.match(pattern) and (extent.x if extent.x == extent.y else logical) in Sizes.SPECIALTY[pattern]:
			return true
	return false


static func _has_general_size(symbol: String, extent: Vector2i) -> bool:
	return extent.x == extent.y and Sizes.ROWS.has(symbol) and (
		extent.x in Sizes.GENERAL_SIZES or extent.x in Sizes.EXTRA.get(symbol, []))


static func _item_id_at(id: String, variant: StringName) -> String:
	if variant == &"inventory" and id.begins_with("resources/"):
		var symbol := _symbol(id)
		return "items/" + symbol if Index.ITEM_SLOTS.has(symbol) else ""
	if Sizes.ROWS.has(_symbol(id)):
		return ""
	var item_id := ItemIconsRef.id_for(id)
	return item_id if (item_id.begins_with("items/") or item_id.begins_with("keepsakes/")) and ItemIconsRef.has_icon(item_id) else ""


## Resolve the artwork for a logical pixel size before assigning it to a control.
static func texture_at(id: String, size: Variant, surface: StringName = &"light", variant: StringName = &"default") -> Texture2D:
	var extent := _extent(size)
	var result := _texture_at(id, extent, surface, variant)
	if not _usage_path.is_empty() and result != null:
		_record_usage(id, extent, surface, variant)
	return result


static func _texture_at(id: String, extent: Vector2i, surface: StringName, variant: StringName) -> Texture2D:
	var logical := _size_key(extent)
	var key := _symbol(id)
	var general := variant != &"inventory" and _has_general_size(key, extent)
	var cache_key := "%s:%s:%s:%s" % [key if general else id, logical,
		IconSurface.resolve_surface(key, surface) if general else surface, variant]
	if _sized_textures.has(cache_key):
		return _sized_textures[cache_key]
	if not supports_size(id, extent, variant):
		push_error("Unregistered display size for icon %s: %s" % [id, logical])
		return null
	var result: Texture2D
	if general:
		result = _atlas_cell(Sizes.GENERAL[logical], Vector2i(0, Sizes.ROWS[key]), extent.x, key)
	elif Sizes.DISPLAY_CELLS.has(id):
		var cell: Array = Sizes.DISPLAY_CELLS[id]
		result = _atlas_cell(Sizes.DISPLAY_ATLASES["%s/%s" % [cell[0], logical]], cell[1], extent.x)
	elif id.begins_with("expedition/team_banner_") and variant == &"default" and extent.x <= 24:
		var art_id := "expedition/team_a" if id.ends_with("_0") else "expedition/team_b"
		var atlas := _texture_at(art_id, extent, surface, variant)
		# The atlas cell also has independent callers. Retain its metadata.
		result = atlas.duplicate() as Texture2D
		_sized_textures[cache_key] = _tag_icon(result, id, variant, extent)
		return result
	elif Index.SIZED_PROVIDER_IDS.has(id):
		var provider = Index.PROVIDERS[Index.PROVIDER_IDS[id]]
		result = provider.icon_texture_at(id.get_slice("/", 1), extent.x, surface, variant)
		if id.begins_with("expedition/team_banner_") and variant == &"default":
			result = IconSurface.get_icon(id, result, surface)
		_sized_textures[cache_key] = _tag_icon(result, id, variant, extent)
		return result
	else:
		var item_id := _item_id_at(id, variant)
		var item_key := item_id.get_slice("/", 1)
		if item_id.begins_with("keepsakes/"):
			var keepsake: Texture2D = Index.PROVIDERS.keepsakes.small_texture(item_key, extent.x, surface)
			if keepsake != null:
				return _tag_icon(keepsake, id, variant, extent)
		if id.begins_with("almanac/") and id.contains(":") and extent.x == 14:
			return _tag_icon(Stamps.small_texture(id.get_slice("/", 1), variant), id, variant, extent)
		if item_id.begins_with("items/") and Index.ITEM_SLOTS.has(item_key) and Sizes.ITEMS.has(logical):
			result = _atlas_cell(Sizes.ITEMS[logical], Index.ITEM_SLOTS[item_key], extent.x)
		else:
			var base := item(item_id, surface) if not item_id.is_empty() else texture(id, surface, variant)
			result = adapt_procedural(id, base, extent)
			return _tag_icon(result, id, variant, extent)
	if Sizes.DISPLAY_CELLS.has(id) and Sizes.DISPLAY_CELLS[id][0] == "landmarks":
		_sized_textures[cache_key] = result
		return result
	if IconSurface.resolve_surface(key, surface) != &"light":
		result = _adapt_cell(result as AtlasTexture, key, surface)
	_sized_textures[cache_key] = _tag_icon(result, id, variant, extent)
	return result


static func _tag_icon(texture: Texture2D, id: String, variant: StringName, extent: Vector2i) -> Texture2D:
	if texture != null:
		texture.set_meta("ui_icon_id", id)
		texture.set_meta("ui_icon_variant", variant)
		texture.set_meta("ui_icon_size", extent.x if extent.x == extent.y else extent)
	return texture


static func frame_at(symbol: String, size: int, index: int, surface: StringName, text_sized := false) -> Texture2D:
	var key := _symbol(symbol)
	var source := text_source_size(symbol, size) if text_sized else size
	if not _has_general_size(key, Vector2i.ONE * source):
		return null
	var region := _atlas_cell(Sizes.GENERAL[str(source)], Vector2i(index + 1, Sizes.ROWS[key]), source, key)
	return _fit_texture(_adapt_cell(region, key, surface), Vector2i.ONE * size)


static func _adapt_cell(region: AtlasTexture, key: String, surface: StringName) -> Texture2D:
	var atlas_id := region.atlas.get_instance_id()
	if not _atlas_images.has(atlas_id):
		_atlas_images[atlas_id] = region.atlas.get_image()
	var image: Image = _atlas_images[atlas_id].get_region(Rect2i(region.region))
	var frame := ImageTexture.create_from_image(image)
	frame.set_meta("samurai_symbol", key)
	frame.set_meta("ui_icon_size", int(region.region.size.x))
	return IconSurface.transform_texture(key, frame, surface)


static func item_at(id: String, size: int, surface: StringName = &"light") -> Texture2D:
	return texture_at(ItemIconsRef.id_for(id), size, surface)


static func team_banner(team: int, size: int, active := true, surface: StringName = &"light") -> Texture2D:
	return texture_at("expedition/team_banner_%d" % team, size, surface, &"default" if active else &"inactive")


static func moon_phase(phase: float, size: int, on_dark := false) -> Texture2D:
	var phase_index := posmod(roundi(fposmod(phase, 1.0) * 30.0), 30)
	return texture_at("almanac/moon_phase_%d" % phase_index, size, &"dark" if on_dark else &"light")


static func teru_bozu(mode: String, size: int) -> Texture2D:
	var variant := StringName(mode) if mode in ["sunny", "rainy"] else &"default"
	return texture_at("almanac/teru_bozu_0", size, &"light", variant)


static func landmark_normals(size: int) -> Texture2D:
	return Sizes.LANDMARK_NORMALS.get(str(size))


static func region_crest(region: int, size: int, active := true) -> Texture2D:
	return texture_at("expedition/region_crest_%d" % region, size, &"light", &"default" if active else &"inactive")


static func frontier_flag(active := true) -> Texture2D:
	return texture_at("expedition/frontier_flag_0", 12, &"light", &"default" if active else &"inactive")


static func _atlas_cell(atlas: Texture2D, cell: Vector2i, size: int, symbol := "") -> AtlasTexture:
	var region := AtlasTexture.new()
	region.atlas = atlas
	region.region = Rect2(Vector2(cell * (size + 2) + Vector2i.ONE), Vector2.ONE * size)
	region.filter_clip = true
	if not symbol.is_empty():
		region.set_meta("samurai_symbol", symbol)
		region.set_meta("ui_icon_size", size)
	return region


## Use the declared grid for artwork produced by a scene or icon provider.
static func adapt_procedural(id: String, base: Texture2D, size: Variant) -> Texture2D:
	if base == null:
		return null
	var extent := _extent(size)
	if not supports_size(id, extent):
		push_error("Unregistered display size for icon %s: %s" % [id, _size_key(extent)])
		return null
	return _fit_texture(base, extent)


static func _fit_texture(base: Texture2D, extent: Vector2i) -> Texture2D:
	if base == null:
		return null
	if Vector2i(base.get_size()) == extent:
		return base
	var key := "%s:%s" % [base.get_instance_id(), extent]
	if not _sized_textures.has(key):
		var source := base.get_image()
		if source == null or source.is_empty():
			return null
		var image := source.duplicate() as Image
		var ratio := minf(float(extent.x) / image.get_width(), float(extent.y) / image.get_height())
		var fitted := Vector2i((Vector2(image.get_size()) * ratio).round()).max(Vector2i.ONE)
		image.resize(fitted.x, fitted.y, Image.INTERPOLATE_NEAREST)
		if fitted != extent:
			var canvas := Image.create_empty(extent.x, extent.y, false, Image.FORMAT_RGBA8)
			image.convert(Image.FORMAT_RGBA8)
			canvas.blit_rect(image, Rect2i(Vector2i.ZERO, fitted), (extent - fitted) / 2)
			image = canvas
		var texture := ImageTexture.create_from_image(image)
		var symbol := symbol_of(base)
		if not symbol.is_empty():
			texture.set_meta("samurai_symbol", symbol)
		texture.set_meta("ui_icon_size", extent.x if extent.x == extent.y else extent)
		if base.has_meta("icon_surface"):
			texture.set_meta("icon_surface", base.get_meta("icon_surface"))
		for tag in ["ui_icon_id", "ui_icon_variant"]:
			if base.has_meta(tag):
				texture.set_meta(tag, base.get_meta(tag))
		_sized_textures[key] = texture
	return _sized_textures[key]


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--icon-size-audit="):
			_usage_path = argument.trim_prefix("--icon-size-audit=")


static func _record_usage(id: String, extent: Vector2i, surface: StringName, variant: StringName, source := 0) -> void:
	if not id.contains("/"):
		var qualified = Index.QUALIFIED_SYMBOLS.find_key(_symbol(id))
		if qualified != null:
			id = qualified
		else:
			var item_id := _item_id_at(id, variant)
			if not item_id.is_empty():
				id = item_id
	var key := "%s|%s|%s|%s|%s" % [id, _size_key(extent), variant, surface, source]
	if not _usage.has(key):
		_usage[key] = {"id": id, "size": _size_key(extent), "variant": String(variant),
			"surface": String(surface), "text_source": source, "requests": 0}
	_usage[key]["requests"] += 1


static func _write_usage() -> void:
	if _usage_path.is_empty() or _usage.is_empty():
		return
	var file := FileAccess.open(_usage_path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write icon size audit: " + _usage_path)
		return
	file.store_string(JSON.stringify(_usage.values(), "\t") + "\n")


static func clear_cache() -> void:
	_write_usage()
	_sized_textures.clear()
	_atlas_images.clear()
	_text_sizes.clear()


static func has_any(id: String) -> bool:
	if Index.QUALIFIED_SYMBOLS.has(id) or Index.PACK_PATHS.has(id):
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
	if Index.SYMBOL_PATHS.has(id) or Index.SYMBOL_PATHS.has(resource_symbol(id)):
		return true
	return ItemIconsRef.has_icon(id)


## Fetch a canonical UI icon adapted for the requested surface (&"light", &"dark", &"dark_color", &"dark_ivory").
static func get_texture(symbol: String, surface: StringName = &"light") -> Texture2D:
	if symbol.contains("/"):
		return texture(symbol, surface)
	if not Index.SYMBOL_PATHS.has(symbol):
		push_warning("Unknown UI icon: " + symbol)
	var base: Texture2D = load(Index.SYMBOL_PATHS.get(symbol, Index.SYMBOL_PATHS.member))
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
static func achievement_category(stage_id: int, size: int, surface: StringName = &"light") -> Texture2D:
	var id: String = ACHIEVEMENT_CATEGORY_IDS.get(stage_id, ACHIEVEMENT_CATEGORY_IDS[AchievementContract.STAGE_ALL])
	return texture_at(id, size, surface)


## Universal resolver: accepts any UI symbol, resource key ("gold"/"metals"), item ID, or keepsake ID ("ks_*").
static func resolve(id: String, surface: StringName = &"light") -> Texture2D:
	if id.contains("/"):
		return texture(id, surface)
	if Index.SYMBOL_PATHS.has(id):
		return get_texture(id, surface)
	var res_sym := resource_symbol(id)
	if res_sym != id and Index.SYMBOL_PATHS.has(res_sym):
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
		return tagged if Index.SYMBOL_PATHS.has(tagged) else ""
	var key = Index.SYMBOL_PATHS.find_key(tex.resource_path)
	return str(key) if key != null else ""


static func id_of(tex: Texture2D) -> String:
	if tex is RegisteredIcon:
		return tex.icon_id
	return str(tex.get_meta("ui_icon_id", symbol_of(tex))) if tex != null else ""


static func variant_of(tex: Texture2D) -> StringName:
	if tex is RegisteredIcon:
		return tex.variant
	return StringName(tex.get_meta("ui_icon_variant", &"default")) if tex != null else &"default"


## Apply dual-surface adaptation cleanly to any Button, TextureRect, or LineEdit (including animated IconAnimationPlayer).
static func set_surface(control: Control, surface: StringName) -> void:
	if control == null:
		return
	var normalized: StringName = surface if surface != &"" else &"light"
	control.set_meta("ui_icon_surface", normalized)
	if control is RichTextLabel and control.has_method("set_icon_surface"):
		control.set_icon_surface(normalized)
		return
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
			var extent: Variant = control.get_meta("ui_icon_size", 0)
			if current is RegisteredIcon:
				id = current.icon_id
				variant = current.variant
				extent = current.logical_size()
				control.set_meta("ui_icon_id", id)
				control.set_meta("ui_icon_variant", variant)
				control.set_meta("ui_icon_size", extent)
			elif current != null and _extent(extent).x <= 0:
				extent = current.get_meta("ui_icon_size", 0)
			if id.is_empty():
				id = symbol_of(current)
			if not id.is_empty():
				if control.get_meta("ui_icon_text_sized", false):
					control.set(prop, text_texture(id, int(extent), normalized, variant))
				else:
					control.set(prop, texture_at(id, extent, normalized, variant) if _extent(extent).x > 0 else texture(id, normalized, variant))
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
static func apply_button(button: Button, symbol: String, width := 20, surface: StringName = &"", variant: StringName = &"default") -> void:
	if button == null:
		return
	var effective: StringName = surface if surface != &"" else StringName(button.get_meta("ui_icon_surface", &"light"))
	if surface != &"":
		button.set_meta("ui_icon_surface", surface)
	button.set_meta("ui_icon_base_size", width)
	if not button.has_meta("ui_icon_font_bound"):
		button.set_meta("ui_icon_font_bound", true)
		button.theme_changed.connect(sync_button_font_size.bind(button), CONNECT_DEFERRED)
	_set_button_icon(button, symbol, variant, effective, width, button_uses_text_size(button))
	if surface != &"" or effective != &"light":
		set_surface(button, effective)


static func button_uses_text_size(button: Button) -> bool:
	return not button.text.is_empty() and button.vertical_icon_alignment == VERTICAL_ALIGNMENT_CENTER


static func button_font_size_pending(button: Button) -> bool:
	var current := button.icon
	if current == null or id_of(current).is_empty():
		return false
	var text_sized := button_uses_text_size(button)
	if not text_sized:
		return bool(button.get_meta("ui_icon_text_sized", false))
	var font_size := button.get_theme_font_size("font_size")
	return (not button.get_meta("ui_icon_text_sized", false)
		or Vector2i(current.get_size()) != Vector2i.ONE * font_size
		or _symbol(id_of(current)) != _symbol(str(button.get_meta("ui_icon_id", "")))
		or variant_of(current) != button.get_meta("ui_icon_variant", &"default")
		or button.get_theme_constant("icon_max_width") != font_size)


static func sync_button_font_size(button: Variant) -> void:
	if not is_instance_valid(button) or not button_font_size_pending(button):
		return
	var current: Texture2D = button.icon
	var id := id_of(current)
	var base_size := int(button.get_meta("ui_icon_base_size", current.get_width()))
	button.set_meta("ui_icon_base_size", base_size)
	_set_button_icon(button, id, variant_of(current),
		StringName(button.get_meta("ui_icon_surface", current.get_meta("icon_surface", &"light"))),
		base_size, button_uses_text_size(button))


static func _set_button_icon(button: Button, symbol: String, variant: StringName, surface: StringName, width: int, text_sized: bool) -> void:
	var extent := button.get_theme_font_size("font_size") if text_sized else width
	var artwork := text_texture(symbol, extent, surface, variant) if text_sized else texture_at(symbol, extent, surface, variant)
	if artwork == null:
		return
	button.set_meta("ui_icon_id", symbol)
	button.set_meta("ui_icon_variant", variant)
	button.set_meta("ui_icon_size", extent)
	button.set_meta("ui_icon_text_sized", text_sized)
	var key := _symbol(symbol)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if button.icon != artwork:
		button.icon = artwork
	button.expand_icon = not text_sized
	button.add_theme_constant_override("icon_max_width", extent)
	button.add_theme_constant_override("h_separation", Spacing.inline_gap(extent) if text_sized else (8 if extent >= 18 else 6))
	if not button.has_meta("ui_icon_player") and button.has_meta("ui_motion_icon_bind"):
		var bind_icon: Callable = button.get_meta("ui_motion_icon_bind")
		if bind_icon.is_valid():
			bind_icon.call(button)
	if button.has_meta("ui_icon_player"):
		var player = button.get_meta("ui_icon_player")
		player.set_symbol(key, surface, extent, text_sized)
		if button.icon != artwork and player.symbol.is_empty():
			button.icon = artwork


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
	var tex: Texture2D = texture_at(id, extent, surface) if not id.is_empty() else null
	var rect := make_texture_rect(tex, extent, ignore_mouse)
	rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	rect.set_meta("ui_icon_id", id)
	rect.set_meta("ui_icon_size", extent)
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
	if Index.PACK_PATHS.has(id):
		var base: Texture2D = load(Index.PACK_PATHS[id])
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
	return load(Index.SYMBOL_PATHS.member)


static func bind_button(button: Button, id: String, width := 20, surface: StringName = &"light") -> void:
	if button == null:
		return
	apply_button(button, id, width, surface)
