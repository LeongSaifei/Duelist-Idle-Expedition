extends RefCounted
## 营历持久字段的时间口径。文件校验与模型恢复分别决定如何处理异常值。
const Data = preload("res://scripts/models/game_data.gd")


static func valid_first_date(value: Variant) -> bool:
	return value is String and Data.is_valid_date_string(value)


static func valid_elapsed(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0


## 旧档没有累计时长时，按建营至上次离开的间隔推算，沿用离线收益上限。
static func elapsed_from_timestamps(created: int, last_seen: int) -> float:
	return Data.STARTING_DAY_SECONDS + float(clampi(last_seen - created, 0, Data.OFFLINE_CAP_SECONDS))


static func restore(state: Dictionary) -> void:
	if not valid_first_date(state.get("first_play_date")):
		var created := int(state.get("created_at", int(Time.get_unix_time_from_system())))
		state["first_play_date"] = Data.date_string_from_unix(created)
	var elapsed: Variant = state.get("game_seconds")
	state["game_seconds"] = float(elapsed) if valid_elapsed(elapsed) else Data.STARTING_DAY_SECONDS
	if not state.get("daily_logs") is Dictionary:
		state["daily_logs"] = {}
