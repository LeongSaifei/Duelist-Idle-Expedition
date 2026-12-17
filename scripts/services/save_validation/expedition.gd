extends RefCounted
## Campaign progression and stable stage IDs.
const Data = preload("res://scripts/models/game_data.gd")
const Format = preload("res://scripts/services/save_format.gd")


## Leave space for retired stage IDs that older archives may still contain.
const LEGACY_CLEAR_LIMIT := 64
const MAX_PROGRESS := 64


static func register(registry: Dictionary) -> void:
	registry[&"expedition"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	var bounds := {"region": [0, Data.REGIONS.size() - 1], "unlocked": [0, Data.REGIONS.size() - 1],
		"stage": [1, Data.STAGES_PER_REGION], "wins": [0, 1000000000]}
	for key in bounds:
		if not Format.whole(source.get(key), bounds[key][0], bounds[key][1]):
			return false
		result[key] = int(source[key])
	if result.region > result.unlocked or not source.get("auto_advance") is bool:
		return false
	result.auto_advance = source.auto_advance
	# 远征「已通关」记录同样是后加的：旧存档没有它，按"一关都没打过"处理。
	# 只校验形状（字符串数组 / 去重 / 上限），**不校验关卡 id 是否还在当前关卡表里**：
	# 以后加关卡、改关卡 id 时，旧存档里那个过期的 id 不该让整份存档报废。
	var cleared: Array = []
	if source.has("cleared"):
		if not source.get("cleared") is Array or source.cleared.size() > LEGACY_CLEAR_LIMIT + Data.REGIONS.size() * Data.STAGES_PER_REGION:
			return false
		var seen := {}
		for id in source.cleared:
			if not id is String or id.is_empty() or seen.has(id):
				return false
			seen[id]=true
			var key:=Data.canonical_stage_id(id)
			if not cleared.has(key):cleared.append(key)
	result.cleared = cleared
	# Old finales did not have a next chapter. Never replay their rewards.
	if result.unlocked < Data.REGIONS.size() - 1 and cleared.has(Data.stage_id(result.unlocked, Data.DUEL_STAGE)):
		result.unlocked += 1
	# 区域进度：key 必须是区域下标，值不能超过 PROGRESS_FULL。
	# 这是 v4 加的字段，旧档没有就按"一关都没打过"处理。
	var progress: Dictionary = {}
	if source.has("progress"):
		if not source.get("progress") is Dictionary or source.progress.size() > MAX_PROGRESS:
			return false
		for key in source.progress:
			if not key is String or not key.is_valid_int():
				return false
			if not Format.whole(source.progress[key], 0, Data.PROGRESS_FULL):
				return false
			progress[key] = int(source.progress[key])
	result.progress = progress
	# 同归于尽的通关次数：后加的字段，旧档没有就当没打过。
	# 只是计数，不参与任何数值计算，所以允许缺省、也不需要迁移。
	result.mutual_wins = 0
	if source.has("mutual_wins"):
		if not Format.whole(source.get("mutual_wins"), 0, 1000000):
			return false
		result.mutual_wins = int(source.mutual_wins)
	return true
