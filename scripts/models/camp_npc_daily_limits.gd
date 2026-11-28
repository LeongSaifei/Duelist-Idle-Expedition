extends RefCounted
## 邻里互动的每日额度。信物加成由调用方按本次查询或操作的状态提供。
const TEA_PARTY_WOOD_COST := 10
const TEA_SPIRIT_MAX := 6
const RUMOR_DAILY_CAP := 3
const DILEMMA_DAILY_CAP := 2


static func tea_max(bonuses: Dictionary) -> int:
	return TEA_SPIRIT_MAX + int(bonuses.get("tea_spirit_max", 0.0))


static func rumor_cap(bonuses: Dictionary) -> int:
	return RUMOR_DAILY_CAP + int(bonuses.get("rumor_cap", 0.0))


static func dilemma_cap(bonuses: Dictionary) -> int:
	return DILEMMA_DAILY_CAP + int(bonuses.get("dilemma_cap", 0.0))


static func tea_party_wood(bonuses: Dictionary) -> int:
	return maxi(2, TEA_PARTY_WOOD_COST - int(bonuses.get("tea_party_wood_disc", 0.0)))


static func tea_used(block: Dictionary, day: int, limit: int) -> int:
	if int(block.get("tea_spirit_day", 1)) != maxi(1, day):
		return 0
	return clampi(int(block.get("tea_spirit_used", 0)), 0, limit)


static func rumors_used(block: Dictionary, day: int, limit: int) -> int:
	if int(block.get("rumor_day", 1)) != maxi(1, day):
		return 0
	return clampi(int(block.get("rumor_used", 0)), 0, limit)


static func spend_tea(block: Dictionary, day: int, amount: int, limit: int) -> void:
	var used := int(block.get("tea_spirit_used", 0))
	if int(block.get("tea_spirit_day", 1)) != day:
		block["tea_spirit_day"] = day
		used = 0
	block["tea_spirit_used"] = clampi(used + amount, 0, limit)
