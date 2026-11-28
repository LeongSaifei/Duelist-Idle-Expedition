extends RefCounted
## Camp level, resource balances and production clock.
const Data = preload("res://scripts/models/game_data.gd")
const Format = preload("res://scripts/services/save_format.gd")


const MAX_CAMP_SAVED := 200


static func register(registry: Dictionary) -> void:
	registry[&"camp_economy"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	var bounds := {"gold": [0, 1000000000000], "wood": [0, 1000000000000],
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
		if not Format.whole(stored.get(mat_id, 0), 0, 1000000000000):
			return false
		mats[mat_id] = int(stored.get(mat_id, 0))
	result.materials = mats
	return true
