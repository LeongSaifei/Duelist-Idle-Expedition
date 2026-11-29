extends RefCounted
## Stable record IDs also identify existing saves. Read classification from the record.

const CATEGORIES := {
	"Humans": "人类",
	"Monsters": "魔物"
}

const Glossary = preload("res://scripts/contracts/glossary.gd")
const FAMILIES := {
	"Swamp": "沼泽",
	"Undead": "亡灵",
	"Void": "虚空",
	"Clockwork": "机巧",
	"Abyssal": "深海",
	"Inferno": "炼狱"
}
static var records: Dictionary = preload("res://data/characters.json").data
static var NAMES: Dictionary = {}


static func _static_init() -> void:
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
