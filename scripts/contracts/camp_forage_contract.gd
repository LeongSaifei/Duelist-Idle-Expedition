class_name CampForageContract
extends RefCounted
## Read-only view contract for CampForage catalog data (keeps scripts/views/ decoupled from scripts/models/).

static var _table_cache: Dictionary = {}


static func _table() -> Dictionary:
	if _table_cache.is_empty():
		var res: Resource = load("res://data/camp_forage.json")
		if res != null and res.get("data") is Dictionary:
			_table_cache = res.data
	return _table_cache


static func limits() -> Dictionary:
	var raw: Variant = _table().get("daily_limits", {})
	return raw if raw is Dictionary else {}


static func fish_pool() -> Array:
	var raw: Variant = _table().get("fish_pool", [])
	return raw if raw is Array else []


static func fish_def(fish_id: String) -> Dictionary:
	for row_raw in fish_pool():
		if row_raw is Dictionary and String(row_raw.get("id", "")) == fish_id:
			return row_raw
	return {}


static func wood_finds() -> Array:
	var raw: Variant = _table().get("wood_finds", [])
	return raw if raw is Array else []
