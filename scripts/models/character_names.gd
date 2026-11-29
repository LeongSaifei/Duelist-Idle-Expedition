extends RefCounted
## Stable record IDs also identify existing saves. Read classification from the record.

const CATEGORIES := {
	"Humans": "人类",
	"Monsters": "魔物"
}

const Glossary = preload("res://scripts/contracts/glossary.gd")
static var FAMILIES: Dictionary = preload("res://data/terms.json").data.FAMILIES
static var records: Dictionary = preload("res://data/characters.json").data
static var NAMES: Dictionary = {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)
	for id in records:
		NAMES[id] = records[id].name


static func title(id: String) -> String:
	return str(NAMES.get(id, id.get_file()))


static func group_id(id: String) -> String:
	var row: Dictionary = records.get(id, {})
	return str(row.get("job", row.get("family", "")))


static func group_label(key: String) -> String:
	return str(Glossary.JOBS.get(key, FAMILIES.get(key, key)))


static func group_title(id: String) -> String:
	return group_label(group_id(id))


static func recruits_by_job() -> Dictionary:
	var groups := {}
	for id in records:
		var row: Dictionary = records[id]
		if row.has("job"):
			if not groups.has(row.job):
				groups[row.job] = []
			groups[row.job].append(id)
	return groups


static var _profiles: Dictionary = {}


static func profiles() -> Dictionary:
	if _profiles.is_empty():
		for id: String in records:
			_profiles[id] = Glossary.resolve_copy_data(records[id].profile)
	return _profiles


static func lore(id: String) -> String:
	return String(records.get(id, {}).get("lore", ""))


static func clear_cache() -> void:
	_profiles.clear()
