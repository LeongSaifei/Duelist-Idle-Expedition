extends RefCounted
## Camp level, resource balances and production clock.
const Data = preload("res://scripts/models/game_data.gd")
const CampResources = preload("res://scripts/models/camp/camp_resources.gd")
const Format = preload("res://scripts/services/save_format.gd")


const MAX_CAMP_SAVED := 200


static func register(registry: Dictionary) -> void:
	registry[&"camp_economy"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	var bounds := {"gold": [0, CampResources.MAX_SAVED_BALANCE], "wood": [0, CampResources.MAX_SAVED_BALANCE],
		"metals": [0, Data.METAL_CAP], "camp": [1, MAX_CAMP_SAVED]}
	for key in bounds:
		if not Format.whole(source.get(key), bounds[key][0], bounds[key][1]):
			return false
		result[key] = int(source[key])
	# 星台计时是小数秒，不能用整数校验。
	var clock: Variant = source.get("metal_clock", 0.0)
	if not (clock is int or clock is float) or not is_finite(float(clock)):
		return false
	if float(clock) < 0.0 or float(clock) >= float(Data.METAL_PERIOD):
		return false
	result.metal_clock = float(clock)
	# 职业专属材料同样是后加的：旧存档没有 materials 字段，按"一份都没有"处理；
	# 只认 MATERIALS 表里存在的 id，多出来的键直接忽略（不像天赋那样会决定数值，不必判损坏）。
	var mats: Dictionary = {}
	var stored: Variant = source.get("materials", {})
	if not stored is Dictionary:
		return false
	for entry in Data.MATERIALS:
		var mat_id := String(entry.id)
		if mat_id == "wood":
			continue
		if not Format.whole(stored.get(mat_id, 0), 0, CampResources.MAX_SAVED_BALANCE):
			return false
		mats[mat_id] = int(stored.get(mat_id, 0))
	result.materials = mats
	return _validate_production(source.get("camp_production"), result)


static func _validate_production(value: Variant, result: Dictionary) -> bool:
	if not value is Dictionary or not Format.whole(value.get("material_cycles"), 0, Data.MATERIAL_EVERY_N_CAMP_TICKS - 1):
		return false
	var production := {"material_cycles": int(value.material_cycles)}
	for field in ["camp", "gold_bonus", "wood_bonus", "material_bonus"]:
		var amount: Variant = value.get(field)
		var limit := Data.CAMP_PERIOD if field == "camp" else 1.0
		if not (amount is float or amount is int) or not is_finite(float(amount)) or amount < 0.0 or amount >= limit:
			return false
		production[field] = float(amount)
	result.camp_production = production
	return true
