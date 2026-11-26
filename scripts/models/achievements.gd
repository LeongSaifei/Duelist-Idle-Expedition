extends RefCounted
## 计算成就进度和奖励。解锁与领取由 GameModel 分别记录。

const Data = preload("res://scripts/models/game_data.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CampCalendar = preload("res://scripts/views/camp_calendar.gd")
const SEVERE_WEATHERS := [5, 6, 8, 9, 11]
const BOSS_FACTIONS := ["Swamp", "Void", "Undead", "Inferno"]


## 返回全部成就的当前进度，顺序与 Data.ACHIEVEMENTS 一致。
##
## 两种判定口径：
## - 普通条目是"一个数值 vs 一个目标"（`kind` + `goal`），进度条也用这套；
## - 秘闻（`test`）是复合条件，交给 `_condition()` 里的命名判定，进度只有 0/1。
##
## `hidden: true` 且**还没解锁**的条目，这里会把名字和描述换成问号：
## 遮蔽放在判定层而不是界面层，是因为"未解锁的秘闻不能剧透"是数据口径，
## 任何读 `evaluate()` 的地方（成就册、提示、导出）都该自动一致。
static func evaluate(state: Dictionary) -> Array:
	var rows: Array = []
	var unlocked_list: Array = state.get("achievements", [])
	for entry in Data.ACHIEVEMENTS:
		var id := String(entry.id)
		var goal := int(entry.goal)
		var progress := 0
		var done := false
		if entry.has("test"):
			done = _condition(state, String(entry.test))
			progress = goal if done else 0
		else:
			progress = _progress(state, String(entry.kind))
			done = progress >= goal
			progress = mini(progress, goal)
		# 解锁过的条目永不回退：金币花掉了，"攒到 1 万"仍然算达成。
		if not done and unlocked_list.has(id):
			done = true
			progress = goal
		var hidden := bool(entry.get("hidden", false)) and not done
		rows.append({"id": id,
			"name": "？？？" if hidden else String(entry.name),
			"desc": "做到之后才会显现" if hidden else String(entry.desc),
			"stage": int(entry.get("stage", 1)),
			"hidden": bool(entry.get("hidden", false)),
			"reward": entry.get("reward", {}), "reward_text": "" if hidden else reward_text(id),
			"progress": progress, "goal": goal, "done": done})
	return rows


## 一条成就发什么。找不到 id 时返回空字典（发奖侧据此什么都不做）。
static func reward_of(id: String) -> Dictionary:
	for entry in Data.ACHIEVEMENTS:
		if String(entry.id) == id:
			return entry.get("reward", {})
	return {}


## 奖励的可读文案，界面和日志共用一份口径。空奖励返回空串。
static func reward_text(id: String) -> String:
	return reward_label(reward_of(id))


static func reward_label(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for key in ["gold", "wood", "metals"]:
		var amount := int(reward.get(key, 0))
		if amount <= 0:
			continue
		parts.append("%s ×%d" % [_resource_name(key), amount])
	return "、".join(parts)


static func _resource_name(key: String) -> String:
	match key:
		"gold": return "金币"
		"wood": return "木材"
		"metals": return "秘银"
		_: return key


## 阶段表（给界面分节用）。查表逻辑在 Data 那一层，这里只是同名的转发口。
static func stage_info(stage: int) -> Dictionary:
	return Data.achievement_stage(stage)


## 相比 already 新增达成的成就 id。
static func newly_unlocked(state: Dictionary, already: Array) -> Array:
	var fresh: Array = []
	for row in evaluate(state):
		if bool(row.done) and not already.has(row.id):
			fresh.append(row.id)
	return fresh


static func is_known(id: String) -> bool:
	for entry in Data.ACHIEVEMENTS:
		if entry.id == id:
			return true
	return false


static func name_of(id: String) -> String:
	for entry in Data.ACHIEVEMENTS:
		if entry.id == id:
			return String(entry.name)
	return id


## 秘闻的判定。每条都是"几个状态一起成立"，写成一个命名条件而不是数值阈值。
##
## 共同的约束：**只用 state 里已有的量**（party / roster / gear / level / cleared /
## materials / lobby_rolled / awakened），不新开存档字段 —— 秘闻是彩蛋，不该为了它改存档格式。
## 代价是"曾经做过"这类语义做不了（没记录），所以每条都写成"现在正处在这个状态"，
## 这样它反而更像一个称号：你此刻是这样玩的。
static func _condition(state: Dictionary, name: String) -> bool:
	match name:
		"lone_wolf":
			# 一个人上阵，而且已经连赢三关 —— 少一个人的战损是真要自己扛的。
			return (state.get("party", []) as Array).size() == 1 \
				and (state.get("cleared", []) as Array).size() >= 3
		"bare_hands":
			# 全员一件装备都没强化，却已经打穿某个区域的决斗关。
			for member in state.get("roster", []):
				if int(member.get("gear", 0)) > 0:
					return false
			return _cleared_duel(state)
		"even_keel":
			# 四个人以上、等级完全齐平，而且都已经过了 Lv.5 —— 故意压着谁都不升。
			var roster: Array = state.get("roster", [])
			if roster.size() < 4:
				return false
			return _extreme(state, "level", true) == _extreme(state, "level", false) \
				and _extreme(state, "level", false) >= 5
		"carry":
			# 一个人比第二高的人高出整整 10 级：资源全押在一个人身上。
			var levels: Array = []
			for member in state.get("roster", []):
				levels.append(int(member.get("level", 1)))
			if levels.size() < 2:
				return false
			var best := 0
			var second := 0
			for value in levels:
				if value > best:
					second = best
					best = value
				elif value > second:
					second = value
			return best - second >= 10
		"hoarder":
			# 六条材料线都囤到 60。材料只进不出，所以这条等价于"这么久一件都没强化"。
			var materials: Dictionary = state.get("materials", {})
			for entry in Data.MATERIALS:
				var id := String(entry.id)
				# 木材存在 state.wood 里（v1 起的老字段），不在 materials 里。
				var amount: int = int(state.get("wood", 0)) if id == "wood" else int(materials.get(id, 0))
				if amount < 60:
					return false
			return true
		"gambler":
			# 大厅「换一批」累计 25 次：为了一个天赋反复重掷。
			return int(state.get("lobby_rolled", 0)) >= 25
		"awakened":
			for member in state.get("roster", []):
				if bool(member.get("awakened", false)):
					return true
			return false
		"mutual_wipe":
			# 至少有一关是"双方全灭"打下来的。计数由 grant_expedition_reward 写，
			# 判定只看它有没有 —— 那一刀是不是同时把两边都清空，结算时已经定过了。
			return int(state.get("mutual_wins", 0)) > 0
		"all_clear":
			var cleared: Array = state.get("cleared", [])
			for region in 3:
				for slot in range(1, Data.STAGES_PER_REGION + 1):
					if not cleared.has(Data.stage_id(region, slot)): return false
			return true
		"peerless":
			# 旅团中任意成员至少一项天赋落在「绝世」档。
			for member in state.get("roster", []):
				var talent: Dictionary = member.get("talent", {})
				for key in Data.TALENT_KEYS:
					if Data.talent_tier_id(float(talent.get(key, 1.0))) == "peerless":
						return true
			return false
		"minimalist":
			# 保持开局 3 人旅团不扩编，却已打穿任意区域的决斗关。
			return (state.get("roster", []) as Array).size() == 3 and _cleared_duel(state)
		"hearth_keeper":
			# 营火升到 Lv.12（无远征上限），却一关远征也没打过 —— 纯靠营地挂机把灯火养到顶。
			return int(state.get("camp", 1)) >= Data.CAMP_CAP_BASE and (state.get("cleared", []) as Array).is_empty()
		"storm_battle":
			# 在暴雨、雷暴、冰雹、飓风或大雪等恶劣天气日赢得过战斗（读 daily_logs 胜场记录）。
			return _battled_on_matching_day(state, func(cal: RefCounted, day_num: int) -> bool:
				return SEVERE_WEATHERS.has(int(cal.conditions(day_num, false).weather)))
		"moonlit_battle":
			# 在每季十五满月日（望夜）赢得过战斗。
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return int(CampCalendar.moon_phase_at(day_num).id) == 4)
		"codex_factions":
			# 图鉴中已击败沼泽、虚空、亡灵与炼狱四系区域首领（兼容已通关与实时图鉴记录）。
			var cleared: Array = state.get("cleared", [])
			var codex_monsters: Dictionary = state.get("codex", {}).get("monsters", {})
			var factions := {}
			for region in Data.REGIONS.size():
				if region >= Expedition.BOSS_VISUALS.size():
					continue
				var boss_id := String(Expedition.BOSS_VISUALS[region])
				var beat := cleared.has(Data.stage_id(region, Data.DUEL_STAGE)) or bool(codex_monsters.get(boss_id, {}).get("defeated", false))
				if not beat:
					continue
				var faction := boss_id.get_slice("/", 1)
				if BOSS_FACTIONS.has(faction):
					factions[faction] = true
			return factions.size() >= BOSS_FACTIONS.size()
		"all_weathers":
			# 历经营地全部自然天气（含雾霜晴雪等全部 17 种）。
			return _experienced_weather_count(state) >= CampCalendar.WEATHERS.size()
		"holiday_winter_battle":
			# 在圣夜圣诞（冬 25）或除夜岁末（冬 30）赢得战斗。
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return String(CampCalendar.camp_festival_at(day_num).get("id", "")) in ["christmas", "new_years_eve"])
		"solstice_battle":
			# 在夏至或冬至当日赢得战斗。
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return String(CampCalendar.solar_term_at(day_num).get("name", "")) in ["夏至", "冬至"])
		"npc_pet_whisperer":
			# 同时将橘猫「蜜柑」与柴犬「琥珀」情谊提升至 Lv.3 知交。
			return CampNpcs.pets_bond_reached(state, 3)
	return false


## 某个符合条件的营历日里是否记录了胜场（daily_logs[key].battles > 0）。
## 兼容运行期存档的整数营历日键（"15"）与日期串键（"1-1-15"）。
static func _battled_on_matching_day(state: Dictionary, predicate: Callable) -> bool:
	var logs: Variant = state.get("daily_logs", {})
	if not logs is Dictionary or (logs as Dictionary).is_empty():
		return false
	var cal := CampCalendar.new()
	for key in (logs as Dictionary).keys():
		var entry: Variant = (logs as Dictionary)[key]
		if not entry is Dictionary or int((entry as Dictionary).get("battles", 0)) <= 0:
			continue
		var day_str := String(key)
		var day_num := 0
		if day_str.is_valid_int():
			day_num = maxi(1, int(day_str))
		else:
			var parsed := CampCalendar.parse_date(day_str)
			if parsed.is_empty():
				continue
			day_num = CampCalendar.date_number(parsed)
		if bool(predicate.call(cal, day_num)):
			return true
	return false


## 截至当前营历日共历经了多少种不同的自然天气（1..WEATHERS.size()）。
static func _experienced_weather_count(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR * 3)
	var cal := CampCalendar.new()
	var seen := {}
	for day_num in range(1, scan_days + 1):
		seen[int(cal.conditions(day_num, false).weather)] = true
		if seen.size() >= CampCalendar.WEATHERS.size():
			break
	return seen.size()


## 截至当前营历日共历经了几个季节（1..4：春/夏/秋/冬）。
static func _experienced_seasons(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	return clampi(1 + (maxi(1, current_day) - 1) / CampCalendar.DAYS_PER_SEASON, 1, CampCalendar.SEASONS_PER_YEAR)


## 截至当前营历日共历经了多少个二十四节气（每 5 营历日一节气，1..24）。
static func _experienced_solar_terms(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	return clampi(1 + (maxi(1, current_day) - 1) / 5, 1, CampCalendar.SOLAR_TERMS.size())


## 截至当前营历日共历经了多少个营地大节假日（1..8）。
static func _experienced_festival_count(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR)
	var seen := {}
	for day_num in range(1, scan_days + 1):
		var fid := String(CampCalendar.camp_festival_at(day_num).get("id", ""))
		if not fid.is_empty():
			seen[fid] = true
			if seen.size() >= CampCalendar.FESTIVALS.size():
				break
	return seen.size()


## 截至当前营历日共历经了多少类营地周期特殊事件（0..4）。
static func _experienced_event_count(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR)
	var seen := {}
	for day_num in range(1, scan_days + 1):
		var eid := String(CampCalendar.camp_special_event_at(day_num, -1, 0).get("id", ""))
		if not eid.is_empty():
			seen[eid] = true
			if seen.size() >= CampCalendar.SPECIAL_EVENTS.size():
				break
	return seen.size()


## 是否在任意节假日或特殊事件当日赢得过战斗。
static func _battled_on_occasion_day(state: Dictionary) -> bool:
	return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
		return not CampCalendar.camp_festival_at(day_num).is_empty() \
			or not CampCalendar.camp_special_event_at(day_num, -1, 0).is_empty())


## 根据已首通的远征关卡与实时图鉴记录，统计敌兵图鉴中已击败的独特敌兵种数（最多 14 种）。
static func _codex_monster_count(state: Dictionary) -> int:
	var monsters := {}
	var cleared: Array = state.get("cleared", [])
	var cleared_set := {}
	for mark in cleared:
		cleared_set[Data.canonical_stage_id(String(mark))] = true
	for stage_idx in Expedition.total_stages():
		if not cleared_set.has(Expedition.stage_id_at(stage_idx)):
			continue
		var waves: Array = Expedition.template_of(stage_idx).waves
		for wave in waves:
			for enemy in wave.enemies:
				var id := Expedition.boss_visual(stage_idx) if bool(enemy.get("boss", false)) else String(Expedition.ENEMY_VISUALS.get(enemy.class_id, ""))
				if not id.is_empty():
					monsters[id] = true
	var codex_monsters: Dictionary = state.get("codex", {}).get("monsters", {})
	for id in Codex.playable_monster_ids():
		if bool(codex_monsters.get(id, {}).get("defeated", false)):
			monsters[id] = true
	return monsters.size()


## 是否打通过任意一个区域的决斗关（`stage_005` / `stage_010` 等）。
static func _cleared_duel(state: Dictionary) -> bool:
	return _cleared_duel_count(state) > 0


## 首通了多少处区域决斗关。
static func _cleared_duel_count(state: Dictionary) -> int:
	var cleared: Array = state.get("cleared", [])
	var count := 0
	for region in Data.REGIONS.size():
		if cleared.has(Data.stage_id(region, Data.DUEL_STAGE)):
			count += 1
	return count


static func _progress(state: Dictionary, kind: String) -> int:
	match kind:
		"roster":
			return state.roster.size()
		"party":
			return (state.get("party", []) as Array).size()
		"cleared":
			return (state.get("cleared", []) as Array).size()
		"duels":
			return _cleared_duel_count(state)
		"weather_types":
			return _experienced_weather_count(state)
		"seasons":
			return _experienced_seasons(state)
		"solar_terms":
			return _experienced_solar_terms(state)
		"camp_days":
			return maxi(1, CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))))
		"festivals":
			return _experienced_festival_count(state)
		"special_events":
			return _experienced_event_count(state)
		"festival_battles":
			return 1 if _battled_on_occasion_day(state) else 0
		"codex_monsters":
			return _codex_monster_count(state)
		"npc_met":
			return CampNpcs.met_count(state)
		"npc_max_bond":
			return CampNpcs.max_bond_level(state)
		"any_level":
			return _extreme(state, "level", true)
		"any_gear":
			return _extreme(state, "gear", true)
		"all_level":
			# 没有成员时不算达成，避免空旅团意外解锁。
			if state.roster.is_empty():
				return 0
			return _extreme(state, "level", false)
		"camp":
			return int(state.camp)
		"gold":
			return int(state.gold)
		"broken":
			var count := 0
			for member in state.roster:
				if bool(member.get("broken", false)):
					count += 1
			return count
		"spec":
			var picked: Array = []
			for member in state.roster:
				var spec := String(member.get("spec", ""))
				if not spec.is_empty() and not picked.has(spec):
					picked.append(spec)
			return picked.size()
		_:
			return 0


static func _extreme(state: Dictionary, field: String, want_max: bool) -> int:
	var best := 0 if want_max else Data.MAX_LEVEL
	var first := true
	for member in state.roster:
		var value := int(member.get(field, 0))
		if first:
			best = value
			first = false
		elif want_max:
			best = maxi(best, value)
		else:
			best = mini(best, value)
	return best
