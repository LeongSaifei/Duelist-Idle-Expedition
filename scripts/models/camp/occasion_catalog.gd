extends RefCounted
## Glossary-resolved read-only catalog of seasonal festivals and camp occasions from data/occasions.json.

static var ROWS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(
	preload("res://data/occasions.json").data
)


static func calendar(kind: String) -> Array:
	return ROWS.filter(func(row: Dictionary) -> bool: return row.kind == kind)


static func by_field(field: String) -> Dictionary:
	var entries := {}
	for row: Dictionary in ROWS:
		if row.has(field):
			entries[row.id] = row[field]
	return entries


static var _art_ids: Dictionary = by_field("art_id")


static func art_id(id: String) -> String:
	return String(_art_ids.get(id, id))
