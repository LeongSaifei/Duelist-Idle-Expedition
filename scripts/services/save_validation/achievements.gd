extends RefCounted
## Unlocked achievements and pending rewards.
const Achievements = preload("res://scripts/models/achievements.gd")


static func register(registry: Dictionary) -> void:
	registry[&"achievements"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	# 成就字段是后加的：旧存档没有它，按"未达成任何成就"处理，不判损坏。
	var unlocked: Array = []
	if source.has("achievements"):
		if not source.get("achievements") is Array:
			return false
		for id in source.achievements:
			if not id is String or not Achievements.is_known(id) or unlocked.has(id):
				return false
			unlocked.append(id)
	result.achievements = unlocked
	result.pending_achievement_rewards = []
	if not source.get("pending_achievement_rewards") is Array:
		return false
	for id in source.pending_achievement_rewards:
		if not unlocked.has(id) or result.pending_achievement_rewards.has(id):
			return false
		result.pending_achievement_rewards.append(id)
	return true
