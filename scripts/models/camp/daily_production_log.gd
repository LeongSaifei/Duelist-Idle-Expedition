extends RefCounted
## Online and offline production recorded by camp day. Owns only state.daily_logs.
const Calendar = preload("res://scripts/models/camp/camp_calendar_model.gd")
const RETAINED_DAYS := 365
const FIELDS := ["gold", "wood", "iron", "hide", "dust", "ash", "amber", "metals", "offline_s", "battles"]


static func record(state: Dictionary, day: int, gains: Dictionary) -> void:
	if _add_to_day(state, day, gains):
		_prune_daily_logs(state.daily_logs)


static func _add_to_day(state: Dictionary, day: int, gains: Dictionary) -> bool:
	if day < 1 or gains.is_empty():
		return false
	var any_positive := false
	for key in FIELDS:
		if int(gains.get(key, 0)) > 0:
			any_positive = true
			break
	if not any_positive:
		return false
	if not state.get("daily_logs") is Dictionary:
		state["daily_logs"] = {}
	var logs: Dictionary = state["daily_logs"]
	var day_key := str(day)
	var entry: Dictionary = logs.get(day_key, {}) if logs.get(day_key) is Dictionary else {}
	for key in FIELDS:
		var delta := int(gains.get(key, 0))
		if delta > 0:
			entry[key] = int(entry.get(key, 0)) + delta
	logs[day_key] = entry
	return true


## 将离线挂机期间（至多 8 小时 / 24 日）产生的资源按每个 20 分钟营历日覆盖时长精准分摊入账。
static func record_offline(state: Dictionary, start_game_s: float, end_game_s: float, totals: Dictionary) -> void:
	if end_game_s <= start_game_s:
		return
	var start_day := Calendar.game_day(start_game_s)
	var end_day := Calendar.game_day(end_game_s - 0.0001)
	var spans: Array[Dictionary] = []
	var total_span := 0.0
	for day in range(start_day, end_day + 1):
		var seg_start := maxf(start_game_s, float((day - 1) * Calendar.CYCLE))
		var seg_end := minf(end_game_s, float(day * Calendar.CYCLE))
		var overlap := maxf(0.0, seg_end - seg_start)
		if overlap > 0.0001:
			spans.append({"day": day, "seconds": overlap})
			total_span += overlap
	if spans.is_empty() or total_span <= 0.0:
		return
	var per_day: Array[Dictionary] = []
	for span in spans:
		per_day.append({"offline_s": maxi(1, roundi(float(span.seconds)))})
	for key in totals:
		var total_amount := int(totals[key])
		if total_amount <= 0 or not FIELDS.has(String(key)):
			continue
		var assigned := 0
		var remainders: Array[Dictionary] = []
		for i in spans.size():
			var exact := float(total_amount) * float(spans[i].seconds) / total_span
			var whole := floori(exact)
			if whole > 0:
				per_day[i][key] = whole
				assigned += whole
			remainders.append({"index": i, "frac": exact - float(whole)})
		var leftover := total_amount - assigned
		if leftover > 0:
			remainders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if not is_equal_approx(float(a.frac), float(b.frac)):
					return float(a.frac) > float(b.frac)
				return int(a.index) > int(b.index))
			for j in mini(leftover, remainders.size()):
				var idx := int(remainders[j].index)
				per_day[idx][key] = int(per_day[idx].get(key, 0)) + 1
	for i in spans.size():
		_add_to_day(state, int(spans[i].day), per_day[i])
	_prune_daily_logs(state.daily_logs)


static func _prune_daily_logs(logs: Dictionary) -> void:
	if logs.size() <= RETAINED_DAYS:
		return
	var days: Array[int] = []
	for key in logs:
		if String(key).is_valid_int():
			days.append(int(key))
	days.sort()
	var remove_count := days.size() - RETAINED_DAYS
	for i in range(maxi(0, remove_count)):
		logs.erase(str(days[i]))
