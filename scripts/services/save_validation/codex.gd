extends RefCounted
## Codex entries and milestone claims.
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Format = preload("res://scripts/services/save_format.gd")


static func register(registry: Dictionary) -> void:
	registry[&"codex"] = {"validate": validate_slice, "after": [&"roster", &"expedition", &"neighbors"]}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	# 异闻图鉴（v9/v10）：旧档或省略字段时从 cleared/roster/npc_bonds 补齐；存在时按白名单校验形状。
	if source.has("codex"):
		var codex_data := _codex_block(source.get("codex", null))
		if codex_data.is_empty():
			return false
		result.codex = codex_data
	else:
		result.codex = Codex.default_state()
	Codex.sync_from_progress(result, false)
	return true


static func _codex_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	var monsters_raw: Variant = source.get("monsters", {})
	var humans_raw: Variant = source.get("humans", {})
	var neighbors_raw: Variant = source.get("neighbors", {})
	var claimed_raw: Variant = source.get("claimed_milestones", [])
	if not monsters_raw is Dictionary or not humans_raw is Dictionary or not neighbors_raw is Dictionary or not claimed_raw is Array:
		return {}
	if monsters_raw.size() > 256 or humans_raw.size() > 256 or neighbors_raw.size() > 64 or claimed_raw.size() > 64:
		return {}
	var monsters := {}
	for key in monsters_raw:
		if not key is String or key.is_empty() or not monsters_raw[key] is Dictionary:
			return {}
		var row: Dictionary = monsters_raw[key]
		if not row.get("seen", false) is bool or not row.get("defeated", false) is bool or not row.get("unread", false) is bool:
			return {}
		if not Format.whole(row.get("kills", 0), 0, 1000000000):
			return {}
		var defeated := bool(row.get("defeated", false))
		monsters[key] = {
			"seen": bool(row.get("seen", false)) or defeated,
			"defeated": defeated,
			"kills": int(row.get("kills", 0)),
			"unread": bool(row.get("unread", false)),
		}
	var humans := {}
	for key in humans_raw:
		if not key is String or key.is_empty() or not humans_raw[key] is Dictionary:
			return {}
		var row: Dictionary = humans_raw[key]
		if not row.get("recruited", false) is bool or not row.get("unread", false) is bool:
			return {}
		humans[key] = {
			"recruited": bool(row.get("recruited", false)),
			"unread": bool(row.get("unread", false)),
		}
	var neighbors := {}
	for key in neighbors_raw:
		if not key is String or not CampNpcs.is_known(String(key)) or not neighbors_raw[key] is Dictionary:
			return {}
		var row: Dictionary = neighbors_raw[key]
		if not row.get("met", false) is bool or not row.get("unread", false) is bool:
			return {}
		neighbors[String(key)] = {
			"met": bool(row.get("met", false)),
			"unread": bool(row.get("unread", false)),
		}
	var claimed: Array = []
	for id in claimed_raw:
		if not id is String or not Codex.is_known_milestone(id) or claimed.has(id):
			return {}
		claimed.append(id)
	return {"monsters": monsters, "humans": humans, "neighbors": neighbors, "claimed_milestones": claimed}
