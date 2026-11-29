extends RefCounted
## Shared 24×24 stamp textures. The resource stores the atlas regions for each state.

const PACK_PATH := "res://assets/icons/almanac/stamps.tres"

static var _textures: Dictionary = {}
static var _loaded := false


static func texture(id: String, collected: bool, current := false) -> Texture2D:
	var state := "current" if current else ("collected" if collected else "unseen")
	return _get_texture(id + "/" + state)


static func season_texture(season: int) -> Texture2D:
	return _get_texture("season:%d" % clampi(season, 0, 3))


static func has_icon(id: String) -> bool:
	return _get_texture(id + "/unseen") != null or _get_texture(id + "/collected") != null or _get_texture(id) != null


static func resolve(id: String, variant: StringName) -> Texture2D:
	if id.begins_with("season:"):
		return _get_texture(id)
	return texture(id, variant == &"collected", variant == &"current")


static func _get_texture(key: String) -> Texture2D:
	if not _loaded:
		_loaded = true
		var pack := ResourceLoader.load(PACK_PATH)
		if pack != null:
			_textures = pack.get_meta("textures", {})
	return _textures.get(key)


static func clear_cache() -> void:
	_textures = {}
	_loaded = false

static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)
