extends RefCounted
## Caravan purchases and seasonal camp rituals.
const CampHub = preload("res://scripts/models/camp_hub.gd")
const Format = preload("res://scripts/services/save_format.gd")


static func register(registry: Dictionary) -> void:
	registry[&"camp_hub"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	# 本阵跨系统中枢（v13）：集市限购与岁时庭院礼仪每日防刷记录，旧档缺省初始化为空块。
	if source.has("camp_hub"):
		var hub_data := _camp_hub_block(source.get("camp_hub", null))
		if hub_data.is_empty():
			return false
		result["camp_hub"] = hub_data
	else:
		result["camp_hub"] = CampHub.default_state()
	return true


static func _camp_hub_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	if not Format.whole(source.get("caravan_day", 0), 0, 10000000):
		return {}
	if not Format.whole(source.get("ritual_day", 0), 0, 10000000):
		return {}
	var bought_raw: Variant = source.get("caravan_bought", [])
	if not bought_raw is Array or (bought_raw as Array).size() > CampHub.CARAVAN_SLOTS.size():
		return {}
	var bought: Array = []
	for item in bought_raw:
		if not item is String or not CampHub.CARAVAN_SLOTS.has(String(item)) or bought.has(String(item)):
			return {}
		bought.append(String(item))
	var rid_raw: Variant = source.get("ritual_id", "")
	if not rid_raw is String:
		return {}
	var rid := String(rid_raw)
	if not rid.is_empty() and not CampHub.RITUAL_DEFS.has(rid):
		return {}
	var dec_raw: Variant = source.get("decree", CampHub.DEFAULT_DECREE)
	if not dec_raw is String or not CampHub.is_valid_decree(String(dec_raw)):
		return {}
	return {
		"caravan_day": int(source.get("caravan_day", 0)),
		"caravan_bought": bought,
		"ritual_day": int(source.get("ritual_day", 0)),
		"ritual_id": rid,
		"decree": String(dec_raw),
	}
