extends RefCounted
## 计算功绩进度，维护已解锁和待领奖励列表。

const Data = preload("res://scripts/models/game_data.gd")
const Contract = preload("res://scripts/contracts/achievement_contract.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampCalendar = preload("res://scripts/models/camp_calendar_model.gd")
const SEVERE_WEATHERS := [5, 6, 8, 9, 11]
const BOSS_FACTIONS := ["Swamp", "Void", "Undead", "Inferno"]
## Pure deterministic caches keyed by scan_days.
static var _weather_count_cache := {}
static var _festival_count_cache := {}
static var _event_count_cache := {}
static var _spell_count_cache := {}


static func catalog() -> Array:
	return Data.ACHIEVEMENTS


static func stages() -> Array:
	return Data.ACHIEVEMENT_STAGES


static func entry_of(id: String) -> Dictionary:
	for entry in Data.ACHIEVEMENTS:
		if String(entry.id) == id:
			return entry
	return {}


static func is_secret(id: String) -> bool:
	return bool(entry_of(id).get("hidden", false))


## 返回全部成就的当前规范化进度行，顺序与 Data.ACHIEVEMENTS 一致。
## 每行字段严格遵守 AchievementContract.ROW_KEYS（包含 unlocked / secret / state / claim_reason）。
static func evaluate(state: Dictionary) -> Array:
	return _evaluate_rows(state, [], Callable())


## 构建完整的功绩阁只读快照，严格符合 AchievementContract.SNAPSHOT_KEYS。
static func build_snapshot(state: Dictionary, pending_ids: Array = [], claim_reason_fn: Callable = Callable()) -> Dictionary:
	var rows := _evaluate_rows(state, pending_ids, claim_reason_fn)
	var pending_count := 0
	for row in rows:
		if bool(row.pending):
			pending_count += 1
	return Contract.make_snapshot(rows, Data.ACHIEVEMENT_STAGES, pending_count)


static func _evaluate_rows(state: Dictionary, pending_ids: Array, claim_reason_fn: Callable) -> Array:
	var rows: Array = []
	var unlocked_list: Array = state.get("achievements", [])
	var ctx := {}
	for entry in Data.ACHIEVEMENTS:
		var id := String(entry.id)
		var goal := int(entry.goal)
		var progress := _entry_progress(state, entry, ctx)
		var unlocked := progress >= goal or unlocked_list.has(id)
		if unlocked:
			progress = goal
		var secret := bool(entry.get("hidden", false))
		var pending := unlocked and pending_ids.has(id)
		var claimed := unlocked and unlocked_list.has(id) and not pending
		var claim_reason := ""
		if pending and claim_reason_fn.is_valid():
			claim_reason = String(claim_reason_fn.call(id))
		var reward: Dictionary = entry.get("reward", {})
		rows.append(Contract.make_row(
			id,
			String(entry.name),
			String(entry.desc),
			int(entry.get("stage", Contract.STAGE_CAMP)),
			secret,
			unlocked,
			progress,
			goal,
			reward,
			reward_label(reward),
			pending,
			claimed,
			claim_reason
		))
	return rows


## 一条成就发什么。找不到 id 时返回空字典（发奖侧据此什么都不做）。
static func reward_of(id: String) -> Dictionary:
	return entry_of(id).get("reward", {})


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
		"gold": return GameText.interface("achievements.resource_name")
		"wood": return GameText.interface("achievements.resource_name_2")
		"metals": return GameText.interface("bag_shop.snapshot_bag.name")
		_: return key


## 阶段表（给界面分节用）。查表逻辑在 Data 那一层，这里只是同名的转发口。
static func stage_info(stage: int) -> Dictionary:
	return Data.achievement_stage(stage)


## 判定与面板共享同一套目标计算。ctx 仅在一次遍历内复用。
static func _entry_progress(state: Dictionary, entry: Dictionary, ctx: Dictionary) -> int:
	if entry.has("test"):
		return int(entry.goal) if _condition(state, String(entry.test), ctx) else 0
	return _progress(state, String(entry.kind), ctx)


## 模型结算只需要新解锁的 ID，顺序与功绩目录一致。
static func newly_unlocked(state: Dictionary, already: Array) -> Array:
	var fresh: Array = []
	var recorded: Array = state.get("achievements", [])
	var ctx := {}
	for entry in Data.ACHIEVEMENTS:
		var id := String(entry.id)
		var progress := _entry_progress(state, entry, ctx)
		if not already.has(id) and (progress >= int(entry.goal) or recorded.has(id)):
			fresh.append(id)
	return fresh


static func record_unlocks(state: Dictionary) -> void:
	var fresh := newly_unlocked(state, state.achievements)
	state.achievements.append_array(fresh)
	state.pending_achievement_rewards.append_array(fresh)


static func rebuild_unlocks(state: Dictionary) -> int:
	var previous: Array = state.get("achievements", []).duplicate()
	state["achievements"] = []
	var keep := newly_unlocked(state, [])
	state["achievements"] = keep
	state.pending_achievement_rewards = keep.filter(func(id): return not previous.has(id) or state.pending_achievement_rewards.has(id))
	var dropped := 0
	for id in previous:
		if not keep.has(id):
			dropped += 1
	return dropped


static func is_known(id: String) -> bool:
	return not entry_of(id).is_empty()


static func name_of(id: String) -> String:
	return String(entry_of(id).get("name", id))


## 秘闻的判定。每条都是"几个状态一起成立"，写成一个命名条件而不是数值阈值。
##
## 共同的约束：**只用 state 里已有的量**（party / roster / gear / level / cleared /
## materials / lobby_rolled / awakened / codex / npc_bonds / daily_logs），不新开存档字段。
static func _condition(state: Dictionary, name: String, ctx: Dictionary = {}) -> bool:
	match name:
		"lone_wolf":
			var deployed := (state.get("party", []) as Array).size() + (state.get("party_b", []) as Array).size()
			return deployed == 1 and (state.get("cleared", []) as Array).size() >= 3
		"bare_hands":
			for member in state.get("roster", []):
				if int(member.get("gear", 0)) > 0:
					return false
			return _cleared_duel(state, ctx)
		"even_keel":
			var roster: Array = state.get("roster", [])
			if roster.size() < 4:
				return false
			return _extreme(state, "level", true) == _extreme(state, "level", false) \
				and _extreme(state, "level", false) >= 5
		"carry":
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
			var materials: Dictionary = state.get("materials", {})
			for entry in Data.MATERIALS:
				var id := String(entry.id)
				var amount: int = int(state.get("wood", 0)) if id == "wood" else int(materials.get(id, 0))
				if amount < 60:
					return false
			return true
		"gambler":
			return int(state.get("lobby_rolled", 0)) >= 25
		"awakened":
			for member in state.get("roster", []):
				if bool(member.get("awakened", false)):
					return true
			return false
		"mutual_wipe":
			return int(state.get("mutual_wins", 0)) > 0
		"all_clear":
			var cleared_set := _cleared_set(state, ctx)
			for region in 3:
				for slot in range(1, Data.STAGES_PER_REGION + 1):
					if not cleared_set.has(Data.stage_id(region, slot)):
						return false
			return true
		"peerless":
			for member in state.get("roster", []):
				var talent: Dictionary = member.get("talent", {})
				for key in Data.TALENT_KEYS:
					if Data.talent_tier_id(float(talent.get(key, 1.0))) == "peerless":
						return true
			return false
		"minimalist":
			return (state.get("roster", []) as Array).size() == 3 and _cleared_duel(state, ctx)
		"hearth_keeper":
			return int(state.get("camp", 1)) >= Data.CAMP_CAP_BASE and (state.get("cleared", []) as Array).is_empty()
		"storm_battle":
			return _battled_on_matching_day(state, func(cal: RefCounted, day_num: int) -> bool:
				return SEVERE_WEATHERS.has(int(cal.conditions(day_num, false).weather)), ctx)
		"moonlit_battle":
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return int(CampCalendar.moon_phase_at(day_num).id) == 4, ctx)
		"codex_factions":
			var cleared_set := _cleared_set(state, ctx)
			var codex_monsters: Dictionary = state.get("codex", {}).get("monsters", {})
			var factions := {}
			for region in Data.REGIONS.size():
				if region >= Expedition.BOSS_VISUALS.size():
					continue
				var boss_id := String(Expedition.BOSS_VISUALS[region])
				var beat := cleared_set.has(Data.stage_id(region, Data.DUEL_STAGE)) or bool(codex_monsters.get(boss_id, {}).get("defeated", false))
				if not beat:
					continue
				var faction := preload("res://scripts/models/character_names.gd").group_id(boss_id)
				if BOSS_FACTIONS.has(faction):
					factions[faction] = true
			return factions.size() >= BOSS_FACTIONS.size()
		"all_weathers":
			return _experienced_weather_count(state, ctx) >= CampCalendar.WEATHERS.size()
		"holiday_winter_battle":
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return String(CampCalendar.camp_festival_at(day_num).get("id", "")) in ["christmas", "new_years_eve"], ctx)
		"solstice_battle":
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return String(CampCalendar.solar_term_at(day_num).get("name", "")) in [GameText.interface("achievements.condition"), GameText.interface("achievements.condition_2")], ctx)
		"spell_battle":
			return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
				return not CampCalendar.synoptic_spell_at(day_num).is_empty(), ctx)
		"npc_pet_whisperer":
			return CampNpcs.pets_bond_reached(state, 3)
	return false


static func _shared_calendar(ctx: Dictionary) -> RefCounted:
	if not ctx.has("cal"):
		ctx["cal"] = CampCalendar.new()
	return ctx["cal"]


static func _battle_day_numbers(state: Dictionary, ctx: Dictionary) -> Array[int]:
	if ctx.has("battle_days"):
		return ctx["battle_days"]
	var days: Array[int] = []
	var logs: Variant = state.get("daily_logs", {})
	if logs is Dictionary and not (logs as Dictionary).is_empty():
		for key in (logs as Dictionary).keys():
			var entry: Variant = (logs as Dictionary)[key]
			if not entry is Dictionary or int((entry as Dictionary).get("battles", 0)) <= 0:
				continue
			var day_str := String(key)
			if day_str.is_valid_int():
				days.append(maxi(1, int(day_str)))
			else:
				var parsed := CampCalendar.parse_date(day_str)
				if parsed.is_empty():
					continue
				days.append(CampCalendar.date_number(parsed))
	ctx["battle_days"] = days
	return days


## 某个符合条件的营历日里是否记录了胜场（daily_logs[key].battles > 0）。
## 兼容运行期存档的整数营历日键（"15"）与日期串键（"1-1-15"）。
static func _battled_on_matching_day(state: Dictionary, predicate: Callable, ctx: Dictionary = {}) -> bool:
	var days := _battle_day_numbers(state, ctx)
	if days.is_empty():
		return false
	var cal := _shared_calendar(ctx)
	for day_num in days:
		if bool(predicate.call(cal, day_num)):
			return true
	return false


## 截至当前营历日共历经了多少种不同的自然天气（1..WEATHERS.size()）。
static func _experienced_weather_count(state: Dictionary, ctx: Dictionary = {}) -> int:
	if ctx.has("weather_count"):
		return int(ctx["weather_count"])
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR * 3)
	if _weather_count_cache.has(scan_days):
		var cached := int(_weather_count_cache[scan_days])
		ctx["weather_count"] = cached
		return cached
	var cal := _shared_calendar(ctx)
	var seen := {}
	for day_num in range(1, scan_days + 1):
		seen[int(cal.conditions(day_num, false).weather)] = true
		if seen.size() >= CampCalendar.WEATHERS.size():
			break
	var count := seen.size()
	_weather_count_cache[scan_days] = count
	ctx["weather_count"] = count
	return count


## 截至当前营历日共历经了几个季节（1..4：春/夏/秋/冬）。
static func _experienced_seasons(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	return clampi(1 + (maxi(1, current_day) - 1) / CampCalendar.DAYS_PER_SEASON, 1, CampCalendar.SEASONS_PER_YEAR)


## 截至当前营历日共历经了多少个二十四节气（每 5 营历日一节气，1..24）。
static func _experienced_solar_terms(state: Dictionary) -> int:
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	return clampi(1 + (maxi(1, current_day) - 1) / 5, 1, CampCalendar.SOLAR_TERMS.size())


## 截至当前营历日共历经了多少个营地大节假日（1..8）。
static func _experienced_festival_count(state: Dictionary, ctx: Dictionary = {}) -> int:
	if ctx.has("festival_count"):
		return int(ctx["festival_count"])
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR)
	if _festival_count_cache.has(scan_days):
		var cached := int(_festival_count_cache[scan_days])
		ctx["festival_count"] = cached
		return cached
	var seen := {}
	for day_num in range(1, scan_days + 1):
		var fid := String(CampCalendar.camp_festival_at(day_num).get("id", ""))
		if not fid.is_empty():
			seen[fid] = true
			if seen.size() >= CampCalendar.FESTIVALS.size():
				break
	var count := seen.size()
	_festival_count_cache[scan_days] = count
	ctx["festival_count"] = count
	return count


## 截至当前营历日共历经了多少类营地周期特殊事件（0..4）。
static func _experienced_event_count(state: Dictionary, ctx: Dictionary = {}) -> int:
	if ctx.has("event_count"):
		return int(ctx["event_count"])
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR)
	if _event_count_cache.has(scan_days):
		var cached := int(_event_count_cache[scan_days])
		ctx["event_count"] = cached
		return cached
	var seen := {}
	for day_num in range(1, scan_days + 1):
		var eid := String(CampCalendar.camp_special_event_at(day_num, -1, 0).get("id", ""))
		if not eid.is_empty():
			seen[eid] = true
			if seen.size() >= CampCalendar.SPECIAL_EVENTS.size():
				break
	var count := seen.size()
	_event_count_cache[scan_days] = count
	ctx["event_count"] = count
	return count


## 截至当前营历日共历经了多少段多日锋面季候期（0..5）。
static func _experienced_synoptic_spell_count(state: Dictionary, ctx: Dictionary = {}) -> int:
	if ctx.has("spell_count"):
		return int(ctx["spell_count"])
	var current_day := CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	var scan_days := mini(maxi(1, current_day), CampCalendar.DAYS_PER_YEAR)
	if _spell_count_cache.has(scan_days):
		var cached := int(_spell_count_cache[scan_days])
		ctx["spell_count"] = cached
		return cached
	var seen := {}
	for day_num in range(1, scan_days + 1):
		var sid := String(CampCalendar.synoptic_spell_at(day_num).get("id", ""))
		if not sid.is_empty():
			seen[sid] = true
			if seen.size() >= CampCalendar.SYNOPTIC_SPELLS.size():
				break
	var count := seen.size()
	_spell_count_cache[scan_days] = count
	ctx["spell_count"] = count
	return count


## 是否在任意节假日或特殊事件当日赢得过战斗。
static func _battled_on_occasion_day(state: Dictionary, ctx: Dictionary = {}) -> bool:
	return _battled_on_matching_day(state, func(_cal: RefCounted, day_num: int) -> bool:
		return not CampCalendar.camp_festival_at(day_num).is_empty() \
			or not CampCalendar.camp_special_event_at(day_num, -1, 0).is_empty(), ctx)


static func _cleared_set(state: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	if ctx.has("cleared_set"):
		return ctx["cleared_set"]
	var out := {}
	for mark in state.get("cleared", []):
		out[Data.canonical_stage_id(String(mark))] = true
	ctx["cleared_set"] = out
	return out


## 根据已首通的远征关卡与实时图鉴记录，统计敌兵图鉴中已击败的独特敌兵种数（最多 50 种）。
static func _codex_monster_count(state: Dictionary, ctx: Dictionary = {}) -> int:
	if ctx.has("codex_monsters"):
		return int(ctx["codex_monsters"])
	var monsters := {}
	var cleared_set := _cleared_set(state, ctx)
	for stage_idx in Expedition.total_stages():
		if not cleared_set.has(Expedition.stage_id_at(stage_idx)):
			continue
		var waves: Array = Expedition.template_of(stage_idx).waves
		for wave in waves:
			for enemy in wave.enemies:
				var id := Expedition.enemy_visual(stage_idx, String(enemy.class_id), bool(enemy.get("boss", false)))
				if not id.is_empty():
					monsters[id] = true
	var codex_monsters: Dictionary = state.get("codex", {}).get("monsters", {})
	for id in Codex.playable_monster_ids():
		if bool(codex_monsters.get(id, {}).get("defeated", false)):
			monsters[id] = true
	var count := monsters.size()
	ctx["codex_monsters"] = count
	return count


## 是否打通过任意一个区域的决斗关（`stage_005` / `stage_010` 等）。
static func _cleared_duel(state: Dictionary, ctx: Dictionary = {}) -> bool:
	return _cleared_duel_count(state, ctx) > 0


## 首通了多少处区域决斗关。
static func _cleared_duel_count(state: Dictionary, ctx: Dictionary = {}) -> int:
	if ctx.has("duels"):
		return int(ctx["duels"])
	var cleared_set := _cleared_set(state, ctx)
	var count := 0
	for region in Data.REGIONS.size():
		if cleared_set.has(Data.stage_id(region, Data.DUEL_STAGE)):
			count += 1
	ctx["duels"] = count
	return count


static func _progress(state: Dictionary, kind: String, ctx: Dictionary = {}) -> int:
	match kind:
		"roster":
			return state.roster.size()
		"party":
			return maxi((state.get("party", []) as Array).size(), (state.get("party_b", []) as Array).size())
		"cleared":
			return (state.get("cleared", []) as Array).size()
		"duels":
			return _cleared_duel_count(state, ctx)
		"weather_types":
			return _experienced_weather_count(state, ctx)
		"seasons":
			return _experienced_seasons(state)
		"solar_terms":
			return _experienced_solar_terms(state)
		"camp_days":
			return maxi(1, CampCalendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))))
		"festivals":
			return _experienced_festival_count(state, ctx)
		"special_events":
			return _experienced_event_count(state, ctx)
		"festival_battles":
			return 1 if _battled_on_occasion_day(state, ctx) else 0
		"synoptic_spells":
			return _experienced_synoptic_spell_count(state, ctx)
		"seasonal_items":
			return BagShop.seasonal_discovered_count(state)
		"codex_monsters":
			return _codex_monster_count(state, ctx)
		"npc_met":
			return CampNpcs.met_count(state)
		"npc_max_bond":
			return CampNpcs.max_bond_level(state)
		"forge_smelts":
			return int(state.get("forge", {}).get("stats", {}).get("smelts", 0))
		"forge_inscriptions_equipped":
			return ForgeWorkshop.equipped_inscription_count(state)
		"forge_doctrine_total":
			return ForgeWorkshop.doctrine_total(state)
		"forge_oil_wins":
			return int(state.get("forge", {}).get("stats", {}).get("oil_wins", 0))
		"npc_tea_parties":
			return CampNpcs.tea_party_count(state)
		"npc_favors_done":
			return CampNpcs.favors_completed_count(state)
		"any_level":
			return _extreme(state, "level", true)
		"any_gear":
			return _extreme(state, "gear", true)
		"all_level":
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


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_weather_count_cache.clear()
	_festival_count_cache.clear()
	_event_count_cache.clear()
	_spell_count_cache.clear()
