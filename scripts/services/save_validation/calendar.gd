extends RefCounted
## Camp dates, elapsed time and daily production history.
const DailyProductionLog = preload("res://scripts/models/camp/daily_production_log.gd")
const CampTime = preload("res://scripts/models/camp/camp_time.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Format = preload("res://scripts/services/save_format.gd")


const MAX_DAILY_LOGS := 400
const DAILY_LOG_KEYS := DailyProductionLog.FIELDS


static func register(registry: Dictionary) -> void:
	registry[&"calendar"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	var bounds := {"last_seen": [0, 4102444800], "created_at": [1, 4102444800]}
	for key in bounds:
		if not Format.whole(source.get(key), bounds[key][0], bounds[key][1]):
			return false
		result[key] = int(source[key])
	# 建营首日日期（YYYY-MM-DD）：记录玩家第一天玩的真实日期。缺省时由 created_at 推算。
	var first_date_raw: Variant = source.get("first_play_date", "")
	if CampTime.valid_first_date(first_date_raw):
		result["first_play_date"] = String(first_date_raw)
	elif source.has("first_play_date") and not (first_date_raw is String and String(first_date_raw).is_empty()):
		return false
	else:
		result["first_play_date"] = Data.date_string_from_unix(int(result.created_at))
	# 营历累计有效时长（在线 + 有收益挂机秒数）：驱动游戏年/季/日与昼夜时刻。
	if source.has("game_seconds"):
		var raw_gs: Variant = source.get("game_seconds")
		if not CampTime.valid_elapsed(raw_gs) or float(raw_gs) > 1000000000000.0:
			return false
		result["game_seconds"] = float(raw_gs)
	else:
		result["game_seconds"] = CampTime.elapsed_from_timestamps(int(result.created_at), int(result.last_seen))
	# 营历每日产出记录（按建营第 N 天索引）：挂机与在线产出均按营历日（20 分钟/天）累计。
	var daily_logs: Dictionary = {}
	if source.has("daily_logs"):
		var raw_logs: Variant = source.get("daily_logs")
		if not raw_logs is Dictionary or raw_logs.size() > MAX_DAILY_LOGS:
			return false
		for day_key in raw_logs:
			if not day_key is String or not String(day_key).is_valid_int() or int(day_key) < 1 or int(day_key) > 10000000:
				return false
			var entry: Variant = raw_logs[day_key]
			if not entry is Dictionary:
				return false
			var cleaned := {}
			for field in DAILY_LOG_KEYS:
				if entry.has(field):
					if not Format.whole(entry[field], 0, 1000000000000):
						return false
					var amount := int(entry[field])
					if amount > 0:
						cleaned[field] = amount
			if not cleaned.is_empty():
				daily_logs[String(day_key)] = cleaned
	result["daily_logs"] = daily_logs
	return true
