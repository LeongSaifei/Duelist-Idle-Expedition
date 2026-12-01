extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## 营地邻里的数据模型，涵盖居民、工匠、长者与宠物。
## 管理结识状态、情谊等级（Lv.0..5）、营历日限次节律、每日心愿、每日小托付、雅玩小戏、
## 围炉煮茶雅集、知交暖意加成、天时共赏彩蛋与精简情境对白。
## 不依赖场景树；所有状态写入统一经 GameModel.execute("npc_interact", "<id>@<verb>")。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")

const Glossary = preload("res://scripts/contracts/glossary.gd")
const Limits = preload("res://scripts/models/camp_npc_daily_limits.gd")
const Ext = preload("res://scripts/models/camp_npc_roster_ext.gd")
const Keepsakes = preload("res://scripts/models/camp_npc_keepsakes.gd")
const Lines = preload("res://scripts/models/camp_npc_lines.gd")
const Romance = preload("res://scripts/models/camp_npc_romance.gd")
const Trinkets = preload("res://scripts/models/camp_npc_trinkets.gd")
const Festivals = preload("res://scripts/models/camp_npc_festivals.gd")

const BOND_THRESHOLDS := [0, 20, 50, 100, 180, 300]
static var BOND_TITLES: Array[String] = Glossary.BOND_TITLES
const GROUPS = preload("res://scripts/contracts/camp_npc_contract.gd").VALID_GROUPS
const UNLOCK_TIERS := [1, 6, 12, 21, 30]

## 营历日（20 分钟/日）情谊节律：防连点刷满，保持跨日跨季的温和陪伴感。
const GREET_BOND := 10
const GIFT_BOND := 20
const WISH_GIFT_BOND := 35
const MOMENT_BOND := 18
const PLAY_BOND_BASE := 12
const PLAY_BOND_GREAT := 16
const FAVOR_BOND := 22
const VENUE_BOND := 14
const WAKE_BOND_PENALTY := 5
const TEA_PARTY_BOND := 6
const TEA_PARTY_WOOD_COST := Limits.TEA_PARTY_WOOD_COST
const TEA_SPIRIT_MAX := Limits.TEA_SPIRIT_MAX
const TEA_PARTY_SPIRIT_COST := 2
const TOAST_BOND_BASE := 16
const TOAST_BOND_GREAT := 24
const LESSON_BOND_BASE := 15
const LESSON_BOND_GREAT := 25
const RUMOR_GOLD_COST := 16
const RUMOR_BOND := 8
const RUMOR_DAILY_CAP := Limits.RUMOR_DAILY_CAP
const DILEMMA_WIN_BOND := 22
const DILEMMA_POUT_PENALTY := 3
const DILEMMA_DAILY_CAP := Limits.DILEMMA_DAILY_CAP
const CHARM_BOND_LEVEL := 3
const CHARM_BOND_BONUS := 6
const DAILY_TOKEN_CAP := 3

## 营地七大可漫游建筑场所元数据（每个场所拥有独立的主题互动名称与默认回礼风格）
static var VENUES: Dictionary = Catalog.table("camp_npcs", "venues", Catalog.EMPTY_DICTIONARY)
static var _toast_profiles: Dictionary = Catalog.table("camp_npcs", "toast_profiles", Catalog.EMPTY_DICTIONARY)
static var _lesson_profiles: Dictionary = Catalog.table("camp_npcs", "lesson_profiles", Catalog.EMPTY_DICTIONARY)
static var _rumor_fallbacks: Array = Catalog.table("camp_npcs", "rumor_fallbacks", Catalog.EMPTY_ARRAY)
static var _venue_defaults: Dictionary = Catalog.table("camp_npcs", "venue_defaults", Catalog.EMPTY_DICTIONARY)

## 每位达到 Lv.3「知交」的邻里带来 +2% 营地基础金币/木材产出暖意加成（上限 +20%，纯正向）。
const BOND_BLESSING_PER_FRIEND := 0.02
const BOND_BLESSING_CAP := 0.20

## 情谊分级功能解锁：Lv.1「初识」开放对酌、Lv.2「熟络」开放请教、Lv.4「莫逆」耗茶兴互动回礼翻倍。
const TOAST_MIN_LEVEL := 1
const LESSON_MIN_LEVEL := 2
const GENEROUS_LEVEL := 4
const GENEROUS_REWARD_MULT := 2
const GENEROUS_VERBS := ["venue", "play", "toast", "lesson", "moment", "stroll", "festival"]

static var NPCS: Array:
	get:
		return Catalog.table("camp_npcs", "neighbors", Catalog.EMPTY_ARRAY)


static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in NPCS:
		ids.append(String(entry.id))
	return ids


static func npc_of(id: String) -> Dictionary:
	return Catalog.neighbor(id)


static func is_known(id: String) -> bool:
	return not npc_of(id).is_empty()


## 情谊分级功能解锁判定（未解锁的动作在茶案/小茶托中静默隐藏，模型层同样拒绝执行）。
static func is_verb_unlocked(verb: String, bond_level: int) -> bool:
	match verb:
		"toast":
			return bond_level >= TOAST_MIN_LEVEL
		"stroll":
			return bond_level >= Festivals.STROLL_MIN_LEVEL
		"lesson":
			return bond_level >= LESSON_MIN_LEVEL
		"charm":
			return bond_level >= CHARM_BOND_LEVEL
		"keepsake":
			return bond_level >= Keepsakes.REQUIRED_BOND_LEVEL
	return true


## Lv.4「莫逆」起，耗茶兴的场所互动 / 雅玩 / 对酌 / 请教 / 共赏回礼翻倍（不含心愿、托付与问候小礼）。
static func reward_mult_for(verb: String, bond_level: int) -> int:
	if bond_level >= GENEROUS_LEVEL and GENEROUS_VERBS.has(verb):
		return GENEROUS_REWARD_MULT
	return 1


static func scale_reward(reward: Dictionary, mult: int) -> Dictionary:
	var out := {}
	for k in reward:
		out[k] = int(reward[k]) * maxi(1, mult)
	return out


## 营中大事（远征凯旋 / 决斗首胜 / 新人入团 / 营地扩建）记入当日标记；同日多件保留更醒目者。
static func record_news(state: Dictionary, kind: String, current_day: int) -> void:
	if not Lines.is_valid_news(kind):
		return
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	var cur_kind := String(block.get("news_kind", ""))
	if int(block.get("news_day", 0)) == day_n and not cur_kind.is_empty():
		if int(Lines.NEWS_PRIORITY.get(kind, 0)) < int(Lines.NEWS_PRIORITY.get(cur_kind, 0)):
			return
	block["news_day"] = day_n
	block["news_kind"] = kind


static func news_today(state: Dictionary, current_day: int) -> String:
	var block := ensure_state(state)
	if int(block.get("news_day", 0)) != maxi(1, current_day):
		return ""
	var kind := String(block.get("news_kind", ""))
	return kind if Lines.is_valid_news(kind) else ""


static func role_to_npc_id(role_name: String) -> String:
	for entry in NPCS:
		if String(entry.villager_role) == role_name:
			return String(entry.id)
	return ""


static func is_unlocked(id: String, camp_level: int) -> bool:
	var entry := npc_of(id)
	if entry.is_empty():
		return false
	return camp_level >= int(entry.get("unlock_camp", 1))


static func bond_level_for(points: int) -> int:
	var lvl := 0
	for i in range(1, BOND_THRESHOLDS.size()):
		if points >= int(BOND_THRESHOLDS[i]):
			lvl = i
	return lvl


static func bond_title(level: int) -> String:
	return String(BOND_TITLES[clampi(level, 0, BOND_TITLES.size() - 1)])


static func next_threshold(level: int) -> int:
	var next_i := clampi(level + 1, 0, BOND_THRESHOLDS.size() - 1)
	return int(BOND_THRESHOLDS[next_i])


static func default_state() -> Dictionary:
	return {
		"entries": {},
		"daily_tokens_day": 1,
		"daily_tokens_used": 0,
		"tea_spirit_day": 1,
		"tea_spirit_used": 0,
		"rumor_day": 1,
		"rumor_used": 0,
		"dilemma_day": 1,
		"dilemmas_done": [],
		"seen_pairs": [],
		"charm_day": 0,
		"charm_npc_id": "",
		"tea_party_day": 0,
		"tea_parties": 0,
		"favors_done": 0,
		"venue_visits": 0,
		"welcomed_tiers": [1],
		"keepsakes": [],
		"equipped_keepsakes": [],
		"news_day": 0,
		"news_kind": "",
		"spouse_id": "",
		"married_day": 0,
		"divorce_day": 0,
		"romance_dates": 0,
		"trinkets_received": 0,
		"festival_item_day": 0,
	}


static func ensure_state(state: Dictionary) -> Dictionary:
	if not state.get("npc_bonds", null) is Dictionary:
		state["npc_bonds"] = default_state()
	var block: Dictionary = state["npc_bonds"]
	if not block.get("entries", null) is Dictionary:
		block["entries"] = {}
	if not (block.get("daily_tokens_day", 1) is int or block.get("daily_tokens_day", 1) is float):
		block["daily_tokens_day"] = 1
	if not (block.get("daily_tokens_used", 0) is int or block.get("daily_tokens_used", 0) is float):
		block["daily_tokens_used"] = 0
	if not (block.get("tea_spirit_day", 1) is int or block.get("tea_spirit_day", 1) is float):
		block["tea_spirit_day"] = 1
	if not (block.get("tea_spirit_used", 0) is int or block.get("tea_spirit_used", 0) is float):
		block["tea_spirit_used"] = 0
	if not (block.get("rumor_day", 1) is int or block.get("rumor_day", 1) is float):
		block["rumor_day"] = 1
	if not (block.get("rumor_used", 0) is int or block.get("rumor_used", 0) is float):
		block["rumor_used"] = 0
	if not (block.get("dilemma_day", 1) is int or block.get("dilemma_day", 1) is float):
		block["dilemma_day"] = 1
	if not block.get("dilemmas_done", null) is Array:
		block["dilemmas_done"] = []
	if not block.get("seen_pairs", null) is Array:
		block["seen_pairs"] = []
	if not (block.get("charm_day", 0) is int or block.get("charm_day", 0) is float):
		block["charm_day"] = 0
	if not block.get("charm_npc_id", "") is String:
		block["charm_npc_id"] = ""
	if not (block.get("tea_party_day", 0) is int or block.get("tea_party_day", 0) is float):
		block["tea_party_day"] = 0
	if not (block.get("tea_parties", 0) is int or block.get("tea_parties", 0) is float):
		block["tea_parties"] = 0
	if not (block.get("favors_done", 0) is int or block.get("favors_done", 0) is float):
		block["favors_done"] = 0
	if not (block.get("venue_visits", 0) is int or block.get("venue_visits", 0) is float):
		block["venue_visits"] = 0
	if not block.get("welcomed_tiers", null) is Array:
		block["welcomed_tiers"] = [1]
	if not block.get("keepsakes", null) is Array:
		block["keepsakes"] = []
	if not block.get("equipped_keepsakes", null) is Array:
		block["equipped_keepsakes"] = []
	if not (block.get("news_day", 0) is int or block.get("news_day", 0) is float):
		block["news_day"] = 0
	if not block.get("news_kind", "") is String:
		block["news_kind"] = ""
	if not block.get("spouse_id", "") is String:
		block["spouse_id"] = ""
	if not (block.get("married_day", 0) is int or block.get("married_day", 0) is float):
		block["married_day"] = 0
	if not (block.get("divorce_day", 0) is int or block.get("divorce_day", 0) is float):
		block["divorce_day"] = 0
	if not (block.get("romance_dates", 0) is int or block.get("romance_dates", 0) is float):
		block["romance_dates"] = 0
	if not (block.get("trinkets_received", 0) is int or block.get("trinkets_received", 0) is float):
		block["trinkets_received"] = 0
	if not (block.get("festival_item_day", 0) is int or block.get("festival_item_day", 0) is float):
		block["festival_item_day"] = 0
	return block


static func entry_row(state: Dictionary, id: String) -> Dictionary:
	var block := ensure_state(state)
	var raw: Variant = block.entries.get(id, null)
	if raw is Dictionary:
		return {
			"met": bool(raw.get("met", false)),
			"bond": int(raw.get("bond", 0)),
			"talks": int(raw.get("talks", 0)),
			"gifts": int(raw.get("gifts", 0)),
			"stories": int(raw.get("stories", 0)),
			"greet_day": int(raw.get("greet_day", 0)),
			"gift_day": int(raw.get("gift_day", 0)),
			"moment_day": int(raw.get("moment_day", 0)),
			"moment_tag": String(raw.get("moment_tag", "")),
			"play_day": int(raw.get("play_day", 0)),
			"favor_day": int(raw.get("favor_day", 0)),
			"venue_day": int(raw.get("venue_day", 0)),
			"venue_last": String(raw.get("venue_last", "")),
			"wake_day": int(raw.get("wake_day", 0)),
			"toast_day": int(raw.get("toast_day", 0)),
			"lesson_day": int(raw.get("lesson_day", 0)),
			"rumor_day": int(raw.get("rumor_day", 0)),
			"romance": clampi(int(raw.get("romance", 0)), 0, Romance.MAX_ROMANCE),
			"date_day": int(raw.get("date_day", 0)),
			"spouse_gift_day": int(raw.get("spouse_gift_day", 0)),
			"trinkets_given": int(raw.get("trinkets_given", 0)),
			"stroll_day": int(raw.get("stroll_day", 0)),
			"festival_day": int(raw.get("festival_day", 0)),
			"festival_last": String(raw.get("festival_last", "")),
		}
	return {
		"met": false,
		"bond": 0,
		"talks": 0,
		"gifts": 0,
		"stories": 0,
		"greet_day": 0,
		"gift_day": 0,
		"moment_day": 0,
		"moment_tag": "",
		"play_day": 0,
		"favor_day": 0,
		"venue_day": 0,
		"venue_last": "",
		"wake_day": 0,
		"toast_day": 0,
		"lesson_day": 0,
		"rumor_day": 0,
		"romance": 0,
		"date_day": 0,
		"spouse_gift_day": 0,
		"trinkets_given": 0,
		"stroll_day": 0,
		"festival_day": 0,
		"festival_last": "",
	}


static func tea_spirit_max(state: Dictionary) -> int:
	return Limits.tea_max(Keepsakes.total_bonuses(state))


static func rumor_daily_cap(state: Dictionary) -> int:
	return Limits.rumor_cap(Keepsakes.total_bonuses(state))


static func dilemma_daily_cap(state: Dictionary) -> int:
	return Limits.dilemma_cap(Keepsakes.total_bonuses(state))


static func tea_party_wood_cost(state: Dictionary) -> int:
	return Limits.tea_party_wood(Keepsakes.total_bonuses(state))


static func tea_spirit_used_today(state: Dictionary, current_day: int) -> int:
	return Limits.tea_used(ensure_state(state), current_day, tea_spirit_max(state))


static func tea_spirit_remaining(state: Dictionary, current_day: int) -> int:
	var limit := tea_spirit_max(state)
	return limit - Limits.tea_used(ensure_state(state), current_day, limit)


static func spend_tea_spirit(state: Dictionary, day: int, amount: int) -> void:
	if amount > 0:
		Limits.spend_tea(ensure_state(state), day, amount, tea_spirit_max(state))


static func rumors_used_today(state: Dictionary, current_day: int) -> int:
	return Limits.rumors_used(ensure_state(state), current_day, rumor_daily_cap(state))


static func rumors_remaining(state: Dictionary, current_day: int) -> int:
	var limit := rumor_daily_cap(state)
	return limit - Limits.rumors_used(ensure_state(state), current_day, limit)


static func tier_unlocked_npcs(tier_level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in NPCS:
		if int(entry.get("unlock_camp", 1)) == tier_level:
			out.append(entry)
	return out


static func pending_welcome_tier(state: Dictionary, camp_level: int) -> int:
	var block := ensure_state(state)
	var welcomed: Array = block.get("welcomed_tiers", [1])
	for t in UNLOCK_TIERS:
		if int(t) > 1 and camp_level >= int(t) and not welcomed.has(int(t)):
			return int(t)
	return 0


static func ack_welcome_tier(state: Dictionary, tier_level: int) -> void:
	var block := ensure_state(state)
	var welcomed: Array = block.get("welcomed_tiers", [1])
	if not welcomed.has(1):
		welcomed.append(1)
	if UNLOCK_TIERS.has(tier_level) and not welcomed.has(tier_level):
		welcomed.append(tier_level)
	block["welcomed_tiers"] = welcomed


static func group_label(group_id: String) -> String:
	return String(Glossary.NPC_GROUP_NAMES.get(group_id, ""))


static func is_nocturnal(id: String) -> bool:
	if id == "watchman_tetsuzo":
		return true
	var entry := npc_of(id)
	return bool(entry.get("nocturnal", false))


static func is_sleeping(id: String, env := {}, daylight := Vector3.ZERO) -> bool:
	var entry := npc_of(id)
	if entry.is_empty():
		return false
	if is_nocturnal(id):
		return false
	var phase := String(env.get("phase", ""))
	if env.has("minute") and float(env.get("minute", -1.0)) >= 0.0:
		var m := fposmod(float(env.get("minute", 660.0)), 1440.0)
		var hr := m / 60.0
		var sleep_hr := float(entry.get("sleep_hour", 21.0 if String(entry.get("archetype", "")) == "child" else 22.0))
		if hr >= sleep_hr or hr < 5.5:
			return true
		return false
	if phase == "late_night" or daylight.x >= 0.56:
		return true
	return false


static func sleep_grumble_line(id: String) -> String:
	var entry := npc_of(id)
	var arch := String(entry.get("archetype", ""))
	if arch == "pet_cat":
		return "喵嗷？！炸毛瞪眼转身！"
	if arch == "pet_dog":
		return "呜汪……耷耳埋进爪子里。"
	var grp := String(entry.get("group", "resident"))
	var pool: Array = Ext.WAKE_GRUMBLES.get(grp, Ext.WAKE_GRUMBLES["resident"])
	if pool.is_empty():
		return GameText.npc_dialogue("camp_npcs.sleep_grumble_line")
	return String(pool[posmod(absi(id.hash()), pool.size())])


static func home_venue_of(id: String) -> String:
	var entry := npc_of(id)
	if entry.has("home_venue"):
		return String(entry.home_venue)
	var routine := _routine_of(id)
	for slot_k in ["morning", "evening", "midday"]:
		var v := String(routine.get(slot_k, {}).get("venue", ""))
		if not v.is_empty() and v != "veranda":
			return v
	match String(entry.get("facility", "camp")):
		"roster":
			return "residence"
		"forge":
			return "storehouse"
		"achievements":
			return "shrine"
		"pvp":
			return "dojo"
		_:
			return "courtyard"


static func _routine_of(id: String) -> Dictionary:
	return npc_of(id).get("routine", {})


static func is_valid_venue(venue_id: String) -> bool:
	return VENUES.has(venue_id)


static func venue_label(venue_id: String) -> String:
	return Glossary.camp_venue_name(venue_id)


static func time_slot_for(env := {}, daylight := Vector3.ZERO) -> String:
	if env.has("minute") and float(env.get("minute", -1.0)) >= 0.0:
		var m := fposmod(float(env.get("minute", 660.0)), 1440.0)
		if m >= 330.0 and m < 630.0:
			return "morning"
		if m >= 630.0 and m < 990.0:
			return "midday"
		if m >= 990.0 and m < 1260.0:
			return "evening"
		return "night"
	var phase := String(env.get("phase", ""))
	if phase == "late_night" or daylight.x >= 0.54:
		return "night"
	if phase == "evening" or daylight.y >= 0.28:
		return "evening"
	if phase == "dawn":
		return "morning"
	if phase == "morning":
		return "morning"
	return "midday"


static func _indoor_shelter_for(id: String) -> Dictionary:
	match id:
		"blacksmith_genzo", "carpenter_tatsukichi", "watchman_tetsuzo":
			return {"venue": "storehouse", "activity": GameText.npc_interactions("camp_npcs.indoor_shelter_for.activity")}
		"storyteller_soan", "tea_maiden_hotaru", "monk_genkai":
			return {"venue": "teahouse", "activity": GameText.npc_interactions("camp_npcs.indoor_shelter_for.activity_2")}
		_:
			return {"venue": "residence", "activity": GameText.npc_interactions("camp_npcs.indoor_shelter_for.activity_3")}


static func current_schedule_for(id: String, env := {}, daylight := Vector3.ZERO) -> Dictionary:
	var routine := _routine_of(id)
	if routine.is_empty():
		return {"slot": "midday", "venue": home_venue_of(id), "venue_label": venue_label(home_venue_of(id)), "activity": GameText.npc_interactions("camp_npcs.current_schedule_for.activity"), "sleeping": is_sleeping(id, env, daylight)}
	var slot := time_slot_for(env, daylight)
	var stop: Dictionary = routine.get(slot, routine.get("midday", {"venue": home_venue_of(id), "activity": GameText.npc_interactions("camp_npcs.current_schedule_for.activity")}))
	var v_id := String(stop.get("venue", home_venue_of(id)))
	var act := String(stop.get("activity", GameText.npc_interactions("camp_npcs.current_schedule_for.activity")))
	var asleep := is_sleeping(id, env, daylight)
	if asleep:
		act = GameText.npc_interactions("camp_npcs.current_schedule_for.act")
	else:
		# Weather-aware indoor shelter: storms & rain send outdoor walkers indoors cleanly!
		var wmode := String(env.get("weather_mode", "clear"))
		if wmode in ["severe", "lightning", "hurricane", "hail"] and v_id == "courtyard" and not is_nocturnal(id):
			var sh := _indoor_shelter_for(id)
			v_id = String(sh.venue)
			act = String(sh.activity)
		elif wmode in ["rain", "moderate_rain", "sleet"] and v_id == "courtyard" and (id.begins_with("pet_") or id.begins_with("child_") or id.begins_with("story_child") or id.begins_with("snow_child")):
			var sh := _indoor_shelter_for(id)
			v_id = String(sh.venue)
			act = String(sh.activity)
	return {
		"slot": slot,
		"venue": v_id,
		"venue_label": venue_label(v_id),
		"activity": act,
		"sleeping": asleep,
	}


static func schedule_summary_for(id: String) -> String:
	var routine := _routine_of(id)
	if routine.is_empty():
		return ""
	var labels := [["morning", GameText.npc_interactions("camp_npcs.schedule_summary_for.labels")], ["midday", GameText.npc_interactions("camp_npcs.schedule_summary_for.labels_2")], ["evening", GameText.npc_interactions("camp_npcs.schedule_summary_for.labels_3")], ["night", GameText.npc_interactions("camp_npcs.schedule_summary_for.labels_4")]]
	var parts: Array[String] = []
	for pair in labels:
		var stop: Dictionary = routine.get(pair[0], {})
		var v_id := String(stop.get("venue", "veranda"))
		parts.append(CopyFormat.meta(String(pair[1]), venue_label(v_id)))
	return " → ".join(parts)


static func venue_interaction_spec(id: String, venue_id: String) -> Dictionary:
	var v_meta: Dictionary = VENUES.get(venue_id, VENUES["courtyard"])
	var entry := npc_of(id)
	var v_acts: Dictionary = entry.get("venue_acts", {})
	var spec: Dictionary = v_acts.get(venue_id, _venue_defaults.get(venue_id, {}))
	var bond_amt := int(v_meta.get("bond", VENUE_BOND))
	return {
		"venue_id": venue_id,
		"venue_label": venue_label(venue_id),
		"verb": String(spec.get("verb", v_meta.get("action", GameText.npc_interactions("camp_npcs.venue_interaction_spec")))),
		"badge": String(v_meta.get("badge", GameText.npc_interactions("camp_npcs.venue_interaction_spec_2"))),
		"bond": bond_amt,
		"line": String(spec.get("line", GameText.npc_dialogue("camp_npcs.venue_interaction_spec_3"))),
		"repeat": String(spec.get("repeat", GameText.npc_dialogue("camp_npcs.venue_interaction_spec_4"))),
		"reward": (spec.get("reward", {"gold": 16}) as Dictionary).duplicate(true),
	}


## Returns unlocked NPCs strictly scheduled at `venue_id` right now (zero cross-venue cloning!).
static func venue_cast(venue_id: String, camp_level: int, env := {}, daylight := Vector3.ZERO, max_count := 4) -> Array[Dictionary]:
	if not VENUES.has(venue_id):
		return []
	var out: Array[Dictionary] = []
	var slot := time_slot_for(env, daylight)
	for entry in NPCS:
		if out.size() >= max_count:
			break
		var id := String(entry.id)
		if camp_level < int(entry.get("unlock_camp", 1)):
			continue
		var cur := current_schedule_for(id, env, daylight)
		if String(cur.venue) == venue_id:
			var ispec := venue_interaction_spec(id, venue_id)
			out.append({
				"id": id,
				"name": String(entry.name),
				"title": String(entry.title),
				"activity": String(cur.activity),
				"action_label": String(ispec.verb),
				"venue_id": venue_id,
				"slot": slot,
				"sleeping": bool(cur.get("sleeping", false)),
			})
	return out


## Deterministic per-camp-day Daily Favor selection (2 unlocked neighbors distinct from Daily Wishes when possible).
static func daily_favor_ids(current_day: int, camp_level: int) -> Array[String]:
	var pool: Array[String] = []
	for entry in NPCS:
		if camp_level >= int(entry.get("unlock_camp", 1)):
			pool.append(String(entry.id))
	if pool.is_empty():
		return []
	var wishes := daily_wish_ids(current_day, camp_level)
	var preferred: Array[String] = []
	for pid in pool:
		if not wishes.has(pid):
			preferred.append(pid)
	var src: Array[String] = preferred if preferred.size() >= 2 else pool
	var day_n := maxi(1, current_day)
	var out: Array[String] = []
	var first_idx := posmod(day_n * 5 + 2, src.size())
	out.append(src[first_idx])
	if src.size() >= 3:
		var second_idx := posmod(first_idx + 1 + posmod(day_n, src.size() - 1), src.size())
		if second_idx == first_idx:
			second_idx = posmod(first_idx + 1, src.size())
		out.append(src[second_idx])
	return out


static func has_daily_favor(id: String, current_day: int, camp_level: int) -> bool:
	return daily_favor_ids(current_day, camp_level).has(id)


const PLAY_DEFAULT_REWARD := {"gold": 10}
const TOAST_DEFAULT_REWARD := {"wood": 12}
const LESSON_DEFAULT_REWARD := {"gold": 18}


static func _outcome_reward(spec: Dictionary, great: bool, fallback: Dictionary) -> Dictionary:
	return (spec.get("great_reward" if great else "good_reward", fallback) as Dictionary).duplicate(true)


static func _roll_reward_preview(caption: String, detail: String, spec: Dictionary, verb: String, level: int, fallback: Dictionary) -> Dictionary:
	var multiplier := reward_mult_for(verb, level)
	var good := scale_reward(_outcome_reward(spec, false, fallback), multiplier)
	var great := scale_reward(_outcome_reward(spec, true, fallback), multiplier)
	if good == great:
		return {"caption": caption, "detail": detail, "reward_amounts": good}
	return {"caption": caption, "detail": detail, "reward_options": {"good": good, "great": great}}


static func play_spec_of(id: String) -> Dictionary:
	return npc_of(id).get("play", {})


static func favor_spec_of(id: String) -> Dictionary:
	return npc_of(id).get("favor", {})


## Deterministic-fair micro-game roll (pure-positive: ~40% great +16 / ~60% good +12, zero save-scum drift).
static func roll_play_outcome(id: String, current_day: int, prior_count: int) -> Dictionary:
	var spec := play_spec_of(id)
	if spec.is_empty():
		return {"great": false, "bond": PLAY_BOND_BASE, "tag": GameText.npc_interactions("camp_npcs.roll_play_outcome.tag"), "line": GameText.npc_dialogue("camp_npcs.roll_play_outcome.line"), "reward": PLAY_DEFAULT_REWARD.duplicate(true)}
	var h := absi(id.hash() + current_day * 37 + prior_count * 13) % 10
	var is_great := h < 4
	return {
		"great": is_great,
		"bond": PLAY_BOND_GREAT if is_great else PLAY_BOND_BASE,
		"tag": String(spec.get("great_tag" if is_great else "good_tag", GameText.npc_interactions("camp_npcs.roll_play_outcome.tag"))),
		"line": String(spec.get("great_line" if is_great else "good_line", GameText.npc_dialogue("camp_npcs.roll_play_outcome.line"))),
		"reward": _outcome_reward(spec, is_great, PLAY_DEFAULT_REWARD),
	}


static func toast_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	var arch := String(entry.get("archetype", "man"))
	var group := String(entry.get("group", "resident"))
	var profile := "default"
	if arch == "child":
		profile = "child"
	elif group == "pet" or arch in ["pet_cat", "pet_dog"]:
		profile = "companion"
	elif group == "elder":
		profile = "elder"
	elif group == "artisan":
		profile = "artisan"
	return _toast_profiles.get(profile, {}).duplicate(true)


static func roll_toast_outcome(id: String, current_day: int, prior_count: int) -> Dictionary:
	var spec := toast_spec_of(id)
	var h := absi(id.hash() + current_day * 53 + prior_count * 17) % 10
	var is_great := h < 4
	return {
		"great": is_great,
		"bond": TOAST_BOND_GREAT if is_great else TOAST_BOND_BASE,
		"tag": String(spec.get("great_tag" if is_great else "good_tag", GameText.npc_interactions("camp_npcs.roll_toast_outcome"))),
		"line": String(spec.get("great_line" if is_great else "good_line", GameText.npc_dialogue("camp_npcs.roll_toast_outcome_2"))),
		"reward": _outcome_reward(spec, is_great, TOAST_DEFAULT_REWARD),
	}


static func lesson_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	if entry.has("lesson"):
		return entry.lesson.duplicate(true)
	var group := String(entry.get("group", "resident"))
	var arch := String(entry.get("archetype", "man"))
	var profile := "default"
	if group == "pet" or arch in ["pet_cat", "pet_dog"]:
		profile = "companion"
	elif group == "artisan":
		profile = "artisan"
	elif group == "elder":
		profile = "elder"
	elif arch == "child":
		profile = "child"
	return _lesson_profiles.get(profile, {}).duplicate(true)


static func roll_lesson_outcome(id: String, current_day: int, prior_count: int) -> Dictionary:
	var spec := lesson_spec_of(id)
	var h := absi(id.hash() + current_day * 71 + prior_count * 19) % 10
	var is_great := h < 4
	return {
		"great": is_great,
		"bond": LESSON_BOND_GREAT if is_great else LESSON_BOND_BASE,
		"tag": String(spec.get("great_tag" if is_great else "good_tag", GameText.npc_interactions("camp_npcs.roll_lesson_outcome"))),
		"line": String(spec.get("great_line" if is_great else "good_line", GameText.npc_dialogue("camp_npcs.roll_lesson_outcome_2"))),
		"reward": _outcome_reward(spec, is_great, LESSON_DEFAULT_REWARD),
	}


static func rumor_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	var grp := String(entry.get("group", "resident"))
	var arch := String(entry.get("archetype", "man"))
	var lbl := GameText.npc_interactions("camp_npcs.rumor_spec_of.lbl")
	if grp == "pet" or arch in ["pet_cat", "pet_dog"]:
		lbl = GameText.npc_interactions("camp_npcs.rumor_spec_of.lbl_2")
	elif arch == "child":
		lbl = GameText.npc_interactions("camp_npcs.rumor_spec_of.lbl_3")
	return {
		"label": lbl,
		"cost": {"gold": RUMOR_GOLD_COST},
		"tea_cost": 0,
	}


static func generate_rumor_line(state: Dictionary, camp_level: int, current_day: int, speaker_id: String, _env := {}) -> Dictionary:
	var day_n := maxi(1, current_day)
	# 1. Reveal an unfulfilled Daily Wish holder!
	for wid in daily_wish_ids(day_n, camp_level):
		if wid == speaker_id:
			continue
		var wrow := entry_row(state, wid)
		if int(wrow.get("gift_day", 0)) != day_n:
			var wnpc := npc_of(wid)
			if not wnpc.is_empty():
				return {
					"tag": GameText.npc_interactions("camp_npcs.generate_rumor_line.tag"),
					"line": GameText.npc_dialogue("rumor.wish", {"neighbor": wnpc.name, "gift": wnpc.get("gift_name", GameText.npc_interactions("camp_npcs.generate_rumor_line"))}),
				}
	# 2. Reveal an unfulfilled Daily Favor holder!
	for fid in daily_favor_ids(day_n, camp_level):
		if fid == speaker_id:
			continue
		var frow := entry_row(state, fid)
		if int(frow.get("favor_day", 0)) != day_n:
			var fnpc := npc_of(fid)
			var fspec := favor_spec_of(fid)
			if not fnpc.is_empty() and not fspec.is_empty():
				return {
					"tag": GameText.npc_interactions("camp_npcs.generate_rumor_line.tag_2"),
					"line": GameText.npc_dialogue("rumor.favor", {"neighbor": fnpc.name, "favor": fspec.get("label", GameText.npc_interactions("camp_npcs.generate_rumor_line_2"))}),
				}
	# 3. Reveal next upcoming Camp Unlock Tier!
	for t in UNLOCK_TIERS:
		if int(t) > camp_level:
			var newcomers := tier_unlocked_npcs(int(t))
			var sample_name := String(newcomers[0].name) if not newcomers.is_empty() else GameText.npc_interactions("camp_npcs.generate_rumor_line.sample_name")
			return {
				"tag": GameText.npc_interactions("camp_npcs.generate_rumor_line.tag_3"),
				"line": GameText.npc_dialogue("rumor.new_neighbors", {"level": int(t), "neighbor": sample_name}),
			}
	# 4. Rich atmospheric fallback rumor
	var pool := _rumor_fallbacks
	if pool.is_empty():
		return {}
	return {
		"tag": GameText.npc_interactions("camp_npcs.generate_rumor_line.tag_4"),
		"line": String(pool[posmod(absi(speaker_id.hash() + day_n * 11), pool.size())]),
	}


## Curates 2-3 rich extra verbs tailored to the NPC so menus stay rich yet uncluttered (max 5-6 total artifacts).
static func curated_extra_verbs(id: String, has_favor: bool, has_moment: bool, max_extras := 2, bond_level := 5) -> Array[String]:
	var out: Array[String] = []
	if has_moment and out.size() < max_extras:
		out.append("moment")
	if has_favor and out.size() < max_extras:
		out.append("favor")
	var entry := npc_of(id)
	var grp := String(entry.get("group", "resident"))
	var order: Array[String]
	match grp:
		"artisan", "pet":
			order = ["stroll", "lesson", "toast", "rumor"]
		"elder":
			order = ["stroll", "rumor", "toast", "lesson"]
		_:
			order = ["stroll", "toast", "lesson", "rumor"]
	for v in order:
		if out.size() >= max_extras:
			break
		if not out.has(v) and is_verb_unlocked(v, bond_level):
			out.append(v)
	return out


static func _snap_resource_amount(snap: Dictionary, res_key: String) -> int:
	if res_key == "gold":
		return int(snap.get("gold", 0))
	if res_key == "wood":
		return int(snap.get("wood", 0))
	var mats: Dictionary = snap.get("materials", {})
	for mrow in snap.get("material_rows", []):
		if mrow is Dictionary and String(mrow.get("id", "")) == res_key:
			return int(mrow.get("amount", 0))
	return int(mats.get(res_key, 0))


## Single source of truth for minimalist Cost Chip hover slips: returns ONLY [{kind, amount, affordable}].
## Returns empty Array for 0-cost or already-completed actions so zero unnecessary tooltip is ever shown!
static func action_cost_items(id: String, verb: String, snap: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var tea_rem := int(npcs_data.get("tea_spirit_remaining", TEA_SPIRIT_MAX))
	var by_id: Dictionary = npcs_data.get("by_id", {})
	var info: Dictionary = by_id.get(id, {})
	var entry := npc_of(id)
	match verb:
		"codex", "keepsake", "wake":
			return out
		"tea_party":
			if bool(npcs_data.get("tea_party_done", false)):
				return out
			var tp_wood := int(npcs_data.get("tea_party_cost", TEA_PARTY_WOOD_COST))
			out.append({"kind": "tea", "amount": TEA_PARTY_SPIRIT_COST, "affordable": tea_rem >= TEA_PARTY_SPIRIT_COST})
			out.append({"kind": "wood", "amount": tp_wood, "affordable": _snap_resource_amount(snap, "wood") >= tp_wood})
			return out
		"greet":
			if bool(info.get("greeted_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"venue":
			if bool(info.get("venue_done_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"play":
			if bool(info.get("played_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"moment":
			if bool(info.get("moment_done_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"gift":
			if bool(info.get("gifted_today", false)):
				return out
			var gcost: Dictionary = info.get("gift_cost", entry.get("gift_cost", {}))
			for k in gcost:
				var amt := int(gcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"favor":
			if bool(info.get("favor_done_today", false)):
				return out
			var fcost: Dictionary = info.get("favor_cost", favor_spec_of(id).get("cost", {}))
			for k in fcost:
				var amt := int(fcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"toast":
			if bool(info.get("toasted_today", false)) or not is_verb_unlocked("toast", int(info.get("bond_level", 0))):
				return out
			var tspec := toast_spec_of(id)
			out.append({"kind": "tea", "amount": int(tspec.get("tea_cost", 1)), "affordable": tea_rem >= int(tspec.get("tea_cost", 1))})
			var tcost: Dictionary = tspec.get("cost", {})
			for k in tcost:
				var amt := int(tcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"lesson":
			if bool(info.get("lesson_done_today", false)) or not is_verb_unlocked("lesson", int(info.get("bond_level", 0))):
				return out
			var lspec := lesson_spec_of(id)
			out.append({"kind": "tea", "amount": int(lspec.get("tea_cost", 1)), "affordable": tea_rem >= int(lspec.get("tea_cost", 1))})
			var lcost: Dictionary = lspec.get("cost", {})
			for k in lcost:
				var amt := int(lcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"rumor":
			if bool(info.get("rumor_done_today", false)) or int(npcs_data.get("rumors_remaining", RUMOR_DAILY_CAP)) <= 0:
				return out
			var rspec := rumor_spec_of(id)
			var rcost: Dictionary = rspec.get("cost", {})
			for k in rcost:
				var amt := int(rcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"charm":
			if bool(npcs_data.get("charm_claimed_today", false)) or int(info.get("bond_level", 0)) < CHARM_BOND_LEVEL:
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"dilemma":
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"date":
			if bool(info.get("date_done_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"stroll":
			if bool(info.get("stroll_done_today", false)) or not is_verb_unlocked("stroll", int(info.get("bond_level", 0))):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"festival", "marry", "spouse_gift", "divorce":
			return out
	return out


static func _personalized_toast_caption(id: String, _entry: Dictionary, is_pet: bool, arch: String, grp: String) -> String:
	if is_pet:
		return "喂小鱼干" if arch == "pet_cat" else "啃肉干棒"
	if arch == "child":
		return "分蜜糖果"
	match id:
		"bellows_boy_toru":
			return "围炉甜茶"
		"blacksmith_genzo", "forge_hand_shinta":
			return "炙铁小酌"
		"carpenter_tatsukichi":
			return "歇刨饮茶"
		"shrine_kaede", "lantern_ayane":
			return "甜酒祈福"
		"tea_maiden_hotaru", "tea_elder_moku", "noble_lady_fuji":
			return "斗茶品茗"
		"herbalist_chizuru", "herb_grandma_sae":
			return "尝花草茶"
		"monk_genkai", "wandering_monk_ku":
			return "对饮清泉"
		"innkeeper_osuzu", "market_woman_kayo":
			return "温酒算账"
		"steward_kurobe":
			return "对账品茗"
		"watchman_tetsuzo":
			return "夜巡温酒"
		"well_goro", "snow_worker_yohei":
			return "畅饮麦茶"
		"neighbor_oharu", "leaf_woman_akine":
			return "廊下花茶"
		"drummer_raizo", "taiko_master_jin", "sparrer_kenji", "guard_toranosuke", "banner_man_kage":
			return "豪饮一碗"
	if grp == "elder":
		return "慢品清茗"
	return "围炉小酌"


static func _personalized_rumor_caption(id: String, _entry: Dictionary, is_pet: bool, arch: String, grp: String) -> String:
	if is_pet:
		return "看它嗅闻"
	if arch == "child":
		return "听小秘密"
	match id:
		"innkeeper_osuzu", "market_woman_kayo", "steward_kurobe":
			return "问市集风声"
		"blacksmith_genzo", "carpenter_tatsukichi", "forge_hand_shinta", "bellows_boy_toru":
			return "聊工坊趣闻"
		"storyteller_soan", "tea_elder_moku", "noble_lady_fuji", "tea_maiden_hotaru":
			return "听茶客奇谈"
		"sparrer_kenji", "drummer_raizo", "taiko_master_jin", "arena_master_gan", "guard_toranosuke", "banner_man_kage":
			return "探道场近况"
		"herbalist_chizuru", "herb_grandma_sae":
			return "问草药轶事"
		"shrine_kaede", "lantern_ayane", "monk_genkai", "wandering_monk_ku":
			return "问节气吉兆"
		"watchman_tetsuzo":
			return "听长街夜闻"
		"well_goro", "neighbor_oharu", "snow_worker_yohei", "leaf_woman_akine":
			return "聊町街闲话"
	return "聊营地闲话" if grp == "resident" else "听邻里趣闻"


## 兼具个性化与可读性的邻里互动按钮短称与悬停说明（主标签直显每人专属动作，供小茶托与茶案共用，零视图依赖）。
static func action_plain_ui(id: String, verb: String, snap: Dictionary, venue_id := "veranda", env := {}) -> Dictionary:
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var info: Dictionary = (npcs_data.get("by_id", {}) as Dictionary).get(id, {})
	var entry := npc_of(id)
	var arch := String(entry.get("archetype", "man"))
	var grp := String(entry.get("group", "resident"))
	var is_pet := (grp == "pet" or arch in ["pet_cat", "pet_dog"])
	match verb:
		"greet":
			var gverb := String(entry.get("greet_verb", GameText.npc_interactions("camp_npcs.action_plain_ui.greet.caption_2")))
			if bool(info.get("greeted_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.greet.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.greet.detail")}
			var reward: Dictionary = entry.get("token_reward", {}) if int(npcs_data.get("daily_tokens_remaining", 0)) > 0 else {}
			return {"caption": gverb, "detail": CopyFormat.meta(gverb, "可能获赠邻里小物"), "reward_amounts": reward}
		"venue":
			var vspec := venue_interaction_spec(id, venue_id)
			var vverb := String(vspec.get("verb", GameText.npc_interactions("camp_npcs.action_plain_ui.greet.caption_2")))
			if bool(info.get("venue_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.greet.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.greet.detail")}
			var mult := reward_mult_for("venue", int(info.get("bond_level", 0)))
			var reward := scale_reward(vspec.get("reward", {}), mult)
			return {"caption": vverb, "detail": CopyFormat.meta(vverb, "可能获赠邻里小物"), "reward_amounts": reward}
		"play":
			var pspec := play_spec_of(id)
			var pname := String(info.get("play_label", pspec.get("label", GameText.npc_interactions("camp_npcs.action_plain_ui.play.pname"))))
			if bool(info.get("played_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.play.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.play.detail")}
			return _roll_reward_preview(pname, CopyFormat.meta(pname, "可能获赠邻里小物"), pspec, "play", int(info.get("bond_level", 0)), PLAY_DEFAULT_REWARD)
		"gift":
			if bool(info.get("gifted_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.gift.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.gift.detail")}
			var gname := String(entry.get("gift_name", GameText.npc_interactions("camp_npcs.action_plain_ui.gift.gname")))
			var wish_p := bool(info.get("wish_pending", false))
			if wish_p:
				return {
					"caption": "赠" + gname if gname.length() <= 3 else GameText.npc_interactions("camp_npcs.action_plain_ui.gift.caption_2"),
					"detail": GameText.npc_interactions("gift.wish.detail", {"gift": gname}),
					"reward_amounts": entry.get("wish_reward", {}),
				}
			return {
				"caption": "赠" + gname if gname.length() <= 3 else GameText.npc_interactions("camp_npcs.action_plain_ui.gift.caption_3"),
				"detail": GameText.npc_interactions("gift.offer.detail", {"gift": gname}),
			}
		"bag_gift":
			return {"caption": "送礼小物", "detail": "赠送行囊礼盒或转赠闲趣小物，不占每日送礼次数"}
		"favor":
			var fspec := favor_spec_of(id)
			var fname := String(info.get("favor_label", fspec.get("label", GameText.npc_interactions("camp_npcs.action_plain_ui.favor.fname"))))
			if bool(info.get("favor_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.favor.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.favor.detail")}
			return {"caption": fname, "detail": CopyFormat.meta(fname, "可能获赠邻里小物"), "reward_amounts": fspec.get("reward", {})}
		"moment":
			var moment := active_moment_for(id, env)
			var mlabel := String(moment.get("label", GameText.npc_interactions("camp_npcs.action_plain_ui.moment.mlabel")))
			if bool(info.get("moment_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.moment.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.moment.detail")}
			var reward: Dictionary = {}
			if not moment.is_empty():
				reward = scale_reward(moment_reward_for(id, String(moment.key)), reward_mult_for("moment", int(info.get("bond_level", 0))))
			return {"caption": mlabel, "detail": mlabel, "reward_amounts": reward}
		"toast":
			if bool(info.get("toasted_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.toast.caption") if is_pet else GameText.npc_interactions("camp_npcs.action_plain_ui.toast"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.toast.detail")}
			var cap := _personalized_toast_caption(id, entry, is_pet, arch, grp)
			return _roll_reward_preview(cap, cap, toast_spec_of(id), "toast", int(info.get("bond_level", 0)), TOAST_DEFAULT_REWARD)
		"lesson":
			var lspec := lesson_spec_of(id)
			var lname := String(info.get("lesson_label", lspec.get("label", GameText.npc_interactions("camp_npcs.action_plain_ui.lesson.lname"))))
			if bool(info.get("lesson_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.lesson.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.lesson.detail")}
			return _roll_reward_preview(lname, lname, lspec, "lesson", int(info.get("bond_level", 0)), LESSON_DEFAULT_REWARD)
		"rumor":
			var rem := int(npcs_data.get("rumors_remaining", RUMOR_DAILY_CAP))
			if rem <= 0:
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.detail")}
			if bool(info.get("rumor_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.detail_2")}
			var rcap := _personalized_rumor_caption(id, entry, is_pet, arch, grp)
			return {
				"caption": rcap,
				"detail": GameText.npc_interactions("rumor.remaining.detail", {"remaining": rem}),
			}
		"date":
			var sc := Romance.date_scenario_for(id)
			var dtitle := String(sc.get("title", "相约小叙"))
			if bool(info.get("date_done_today", false)):
				return {"caption": "今日已叙", "detail": "今日已相约小叙，明日再来升温心动"}
			return {"caption": dtitle, "detail": "与%s相约小叙，三选一回应提升心动值" % String(entry.get("name", ""))}
		"marry":
			return {"caption": "系红线成婚", "detail": "消耗 1 枚同心红线结，举办营地祝言结为伴侣"}
		"spouse_gift":
			if not bool(info.get("spouse_gift_ready", false)):
				return {"caption": "今日已领", "detail": "今日伴侣手作已收下，明日再来"}
			return {"caption": "领伴侣手作", "detail": "免费领取伴侣清晨备好的暖心手作与小物"}
		"divorce":
			return {"caption": "和平解缘", "detail": "归还红线解除伴侣关系，情谊保留无惩罚"}
		"stroll":
			var st_spec := Festivals.stroll_spec_of(id)
			var st_verb := String(st_spec.get("verb", "结伴同游"))
			if bool(info.get("stroll_done_today", false)):
				return {"caption": "今日已游", "detail": "今日已结伴同游，明日再约"}
			var st_rew := scale_reward(st_spec.get("reward", {}), reward_mult_for("stroll", int(info.get("bond_level", 0))))
			return {"caption": st_verb, "detail": CopyFormat.meta(st_verb, "更易获赠邻里小物"), "reward_amounts": st_rew}
		"festival":
			var occ_id := active_festival_id(env, snap)
			var fspec := Festivals.festival_spec(occ_id)
			if fspec.is_empty():
				return {"caption": "共庆佳节", "detail": "今日暂无进行中的节庆"}
			var fverb := String(fspec.get("verb", "共庆佳节"))
			if bool(info.get("festival_done_today", false)):
				return {"caption": "今日已庆", "detail": "今日已与%s共庆%s" % [String(entry.get("name", "")), String(fspec.get("name", "佳节"))]}
			var fitem_id := String(fspec.get("item_id", ""))
			var fitem_name := String(Trinkets.item_def(fitem_id).get("name", ""))
			var frew := scale_reward(fspec.get("reward", {}), reward_mult_for("festival", int(info.get("bond_level", 0))))
			return {
				"caption": fverb,
				"detail": CopyFormat.join_meta(["%s专属" % String(fspec.get("name", "佳节")), "0茶兴", "赠%s" % CopyFormat.quote(fitem_name)]),
				"reward_amounts": frew,
			}
		"charm":
			var cspec := charm_spec_of(id)
			var csum := String(cspec.get("summary", GameText.npc_interactions("camp_npcs.action_plain_ui.charm.csum")))
			return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.charm.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.charm.detail"), "reward": csum}
		"keepsake":
			var ks := Keepsakes.keepsake_of_npc(id)
			var kname := String(ks.get("name", GameText.npc_interactions("camp_npcs.action_plain_ui.keepsake.kname")))
			return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.keepsake.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.keepsake.detail"), "reward": kname}
		"wake":
			return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.wake.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.wake.detail")}
		"codex":
			return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.codex.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.codex.detail")}
		"tea_party":
			var tp_occ := active_festival_id(env, snap)
			if bool(npcs_data.get("tea_party_done", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.tea_party.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.tea_party.detail")}
			if not tp_occ.is_empty():
				var tp_cap := Festivals.festival_party_caption(tp_occ)
				var fitem := String(Trinkets.item_def(Festivals.festival_item_id(tp_occ)).get("name", "节日小物"))
				return {
					"caption": tp_cap if not tp_cap.is_empty() else "节庆茶宴",
					"detail": CopyFormat.join_meta(["全营情谊更暖", "必得%s" % CopyFormat.quote(fitem)]),
				}
			return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.tea_party.caption_2"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.tea_party.detail_2")}
	return {"caption": "", "detail": ""}


static func active_festival_id(env := {}, snap := {}) -> String:
	var occ := ""
	if env.has("occasion"):
		occ = String(env.get("occasion", ""))
	elif snap.get("camp_hub") is Dictionary:
		occ = String((snap["camp_hub"] as Dictionary).get("occasion_id", ""))
	return occ if Festivals.is_known_festival(occ) else ""


## 统一检索并排序可向指定邻里赠送的行囊礼盒与闲趣小物（供茶案与庭院小茶托共用，零视图依赖）。
## 自动按「当令佳节 > 合拍小物 > 其余节庆 > 常规礼盒/小物」排序，并保护已锁定或独件陈设中的藏品。
static func owned_bag_gifts(snap: Dictionary, npc_id: String, env := {}) -> Array[Dictionary]:
	var fest_hits: Array[Dictionary] = []
	var favs: Array[Dictionary] = []
	var fest_others: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var bag: Dictionary = snap.get("bag", {})
	var occ_now := active_festival_id(env, snap)
	for s_raw in bag.get("slots", []):
		if not (s_raw is Dictionary):
			continue
		if String(s_raw.get("kind", "")) != "item":
			continue
		var qty := int(s_raw.get("qty", 0))
		if qty <= 0:
			continue
		var uk := String(s_raw.get("use_kind", ""))
		if uk != "gift_npc" and uk != "trinket":
			continue
		if (bool(s_raw.get("locked", false)) or bool(s_raw.get("displayed", false))) and qty <= 1:
			continue
		var fid := String(s_raw.get("festival_id", ""))
		var is_fav := uk == "trinket" and String(s_raw.get("fav_recipient", "")) == npc_id
		var tag := ""
		if not fid.is_empty() and fid == occ_now:
			tag = "★佳节"
		elif is_fav:
			tag = "★合拍"
		elif not fid.is_empty():
			tag = "节庆"
		var row := (s_raw as Dictionary).duplicate()
		var base_label := "%s ×%d" % [String(row.get("name", row.get("id", ""))), qty]
		row["gift_tag"] = tag
		row["menu_label"] = CopyFormat.meta(base_label, tag) if not tag.is_empty() else base_label
		if tag == "★佳节":
			fest_hits.append(row)
		elif is_fav:
			favs.append(row)
		elif not fid.is_empty():
			fest_others.append(row)
		else:
			others.append(row)
	fest_hits.append_array(favs)
	fest_hits.append_array(fest_others)
	fest_hits.append_array(others)
	return fest_hits


static func close_friend_count(state: Dictionary, factions := {}) -> int:
	var count := 0
	var groups: Dictionary = (faction_blessings(state) if factions.is_empty() else factions).counts
	for group in groups:
		count += int(groups[group])
	return count


## 4-Faction Differentiated Passive Warmth (Lv.3+ 知交 by group: 居民/工匠/长者/宠物).
static func faction_blessings(state: Dictionary) -> Dictionary:
	var counts := {"resident": 0, "artisan": 0, "elder": 0, "pet": 0}
	for entry in NPCS:
		var id := String(entry.id)
		if bond_level_for(int(entry_row(state, id).get("bond", 0))) >= 3:
			var grp := String(entry.get("group", "resident"))
			counts[grp] = int(counts.get(grp, 0)) + 1
	var town_n := int(counts["resident"])
	var craft_n := int(counts["artisan"])
	var elder_n := int(counts["elder"])
	var pet_n := int(counts["pet"])
	return {
		"counts": counts,
		"gold_wood_bonus": minf(0.16, float(town_n) * 0.02),
		"mat_bonus": minf(0.18, float(craft_n) * 0.03),
		"forge_discount": minf(0.12, float(craft_n) * 0.02),
		"metal_bonus": minf(0.16, float(elder_n) * 0.04),
		"expedition_gold_bonus": minf(0.12, float(elder_n) * 0.03),
		"scavenge_chance": minf(0.40, float(pet_n) * 0.20),
	}


## Pure-positive camp warmth blessing (preserves legacy callers while reflecting 4-faction warmth).
static func bond_blessing_bonus(state: Dictionary, factions := {}) -> float:
	var fb := faction_blessings(state) if factions.is_empty() else factions
	var base := minf(BOND_BLESSING_CAP, float(close_friend_count(state, fb)) * BOND_BLESSING_PER_FRIEND)
	return maxf(float(fb.get("gold_wood_bonus", 0.0)), base * 0.5)


static func bond_blessing_mult(state: Dictionary, factions := {}) -> float:
	return 1.0 + bond_blessing_bonus(state, factions)


static func social_pair_of(pair_id: String) -> Dictionary:
	for pair in Ext.SOCIAL_PAIRS:
		if String(pair.id) == pair_id:
			return pair
	return {}


static func is_known_pair(pair_id: String) -> bool:
	return not social_pair_of(pair_id).is_empty()


static func pairs_for_npc(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pair in Ext.SOCIAL_PAIRS:
		if String(pair.a) == id or String(pair.b) == id:
			out.append(pair)
	return out


static func seen_pairs_for_npc(state: Dictionary, id: String) -> Array[Dictionary]:
	var block := ensure_state(state)
	var seen: Array = block.get("seen_pairs", [])
	var out: Array[Dictionary] = []
	for pair in Ext.SOCIAL_PAIRS:
		var pid := String(pair.id)
		if seen.has(pid) and (String(pair.a) == id or String(pair.b) == id):
			out.append(pair)
	return out


static func dilemmas_done_today(state: Dictionary, current_day: int) -> Array[String]:
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	if int(block.get("dilemma_day", 1)) != day_n:
		return []
	var out: Array[String] = []
	for pid in block.get("dilemmas_done", []):
		out.append(String(pid))
	return out


static func dilemmas_remaining(state: Dictionary, current_day: int) -> int:
	return maxi(0, dilemma_daily_cap(state) - dilemmas_done_today(state, current_day).size())


## Returns all social pairs currently awake together inside `venue_id` (for silent ambient banter).
static func ambient_pairs_in_venue(venue_id: String, camp_level: int, env := {}, daylight := Vector3.ZERO) -> Array[Dictionary]:
	var cast := venue_cast(venue_id, camp_level, env, daylight, 8)
	var awake_ids := {}
	for row in cast:
		if not bool(row.get("sleeping", false)):
			awake_ids[String(row.id)] = true
	var out: Array[Dictionary] = []
	for pair in Ext.SOCIAL_PAIRS:
		if awake_ids.has(String(pair.a)) and awake_ids.has(String(pair.b)):
			out.append(pair)
	return out


## Returns unresolved social dilemmas currently available in `venue_id` (respects daily cap).
static func active_dilemmas_in_venue(state: Dictionary, venue_id: String, camp_level: int, current_day: int, env := {}, daylight := Vector3.ZERO) -> Array[Dictionary]:
	var done := dilemmas_done_today(state, current_day)
	if done.size() >= dilemma_daily_cap(state):
		return []
	var out: Array[Dictionary] = []
	for pair in ambient_pairs_in_venue(venue_id, camp_level, env, daylight):
		if not done.has(String(pair.id)):
			out.append(pair)
	return out


static func charm_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	if entry.is_empty():
		return {}
	var grp := String(entry.get("group", "resident"))
	var base: Dictionary = (Ext.CHARM_PROFILES.get(grp, Ext.CHARM_PROFILES["resident"]) as Dictionary).duplicate(true)
	base["npc_id"] = id
	base["npc_name"] = String(entry.name)
	base["group"] = grp
	base["palette_main"] = String(entry.get("tunic", base.get("palette_main", "b53e2e")))
	base["palette_trim"] = String(entry.get("accent", base.get("palette_trim", "f4d47c")))
	return base


static func active_charm(state: Dictionary, current_day: int) -> Dictionary:
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	var cid := String(block.get("charm_npc_id", ""))
	if int(block.get("charm_day", 0)) != day_n or cid.is_empty() or not is_known(cid):
		return {"active": false}
	var spec := charm_spec_of(cid)
	spec["active"] = true
	return spec


static func tea_party_count(state: Dictionary) -> int:
	return int(ensure_state(state).get("tea_parties", 0))


static func favors_completed_count(state: Dictionary) -> int:
	return int(ensure_state(state).get("favors_done", 0))


## Deterministic per-camp-day wish selection (1-2 unlocked neighbors, zero save RNG drift).
static func daily_wish_ids(current_day: int, camp_level: int) -> Array[String]:
	var pool: Array[String] = []
	for entry in NPCS:
		if camp_level >= int(entry.get("unlock_camp", 1)):
			pool.append(String(entry.id))
	if pool.is_empty():
		return []
	var day_n := maxi(1, current_day)
	var out: Array[String] = []
	# 公平轮转：步长与池大小互质，保证每位已解锁邻里都会轮到「今日心愿」（旧公式 day*3 在 36 人池中只覆盖 12 人）。
	var n := pool.size()
	var stride := 1
	for s in [7, 5, 11, 13, 17, 19, 23]:
		if n > int(s) and _gcd(int(s), n) == 1:
			stride = int(s)
			break
	var first_idx := posmod((day_n - 1) * stride, n)
	out.append(pool[first_idx])
	if n >= 4:
		var second_idx := posmod(first_idx + n / 2, n)
		if second_idx == first_idx:
			second_idx = posmod(first_idx + 1, n)
		out.append(pool[second_idx])
	return out


static func _gcd(a: int, b: int) -> int:
	var x := absi(a)
	var y := absi(b)
	while y != 0:
		var t := x % y
		x = y
		y = t
	return x


static func has_daily_wish(id: String, current_day: int, camp_level: int) -> bool:
	return daily_wish_ids(current_day, camp_level).has(id)


## 个人天时共赏由邻里记录提供。
static func personal_moments_of(id: String) -> Dictionary:
	return npc_of(id).get("moments", {})


## Resolves whether a special festival, weather, or phenomenon shared moment is currently available for this NPC.
static func active_moment_for(id: String, env := {}) -> Dictionary:
	var entry := npc_of(id)
	if entry.is_empty():
		return {}
	# 1. Bespoke 12 Festivals & Special Events (every festival gets its own painted Ema, dialogue & reward!)
	var occ := String(env.get("occasion", ""))
	if not occ.is_empty() and Ext.FESTIVAL_MOMENTS.has(occ):
		var fspec: Dictionary = Ext.FESTIVAL_MOMENTS[occ]
		var grp := String(entry.get("group", "resident"))
		var lines: Dictionary = fspec.get("lines", {})
		return {
			"key": "occasion:" + occ,
			"label": String(fspec.get("label", GameText.npc_interactions("camp_npcs.active_moment_for"))),
			"line": String(lines.get(grp, GameText.npc_dialogue("camp_npcs.active_moment_for_2"))),
			"ema_variant": String(fspec.get("ema_variant", occ)),
			"reward": (fspec.get("reward", {"gold": 20}) as Dictionary).duplicate(true),
		}
	var moments: Dictionary = personal_moments_of(id)
	# 2. Sky phenomena (rainbow, blood_moon, fireflies, meteors, full_moon)
	var phenom := String(env.get("phenomenon", ""))
	if not phenom.is_empty():
		if moments.has(phenom):
			var m: Dictionary = moments[phenom]
			return {"key": phenom, "label": String(m.get("label", GameText.npc_interactions("camp_npcs.active_moment_for_3"))), "line": String(m.get("line", "")), "ema_variant": phenom}
		match phenom:
			"rainbow":
				return {"key": "rainbow", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line"), "ema_variant": "rainbow"}
			"fireflies":
				return {"key": "fireflies", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_2"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_2"), "ema_variant": "fireflies"}
			"full_moon":
				return {"key": "full_moon", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_3"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_3"), "ema_variant": "full_moon"}
			"blood_moon":
				return {"key": "blood_moon", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_4"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_4"), "ema_variant": "blood_moon"}
			"meteors":
				return {"key": "meteors", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_5"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_5"), "ema_variant": "meteors"}
	# 3. Granular Weather Moments (sunshower, hoarfrost, sleet, thunderstorm, dense_fog, hail, hurricane, snow, rain, summer_sun)
	var wkey := String(env.get("weather_key", ""))
	if not wkey.is_empty() and Ext.WEATHER_MOMENTS.has(wkey):
		var wm: Dictionary = Ext.WEATHER_MOMENTS[wkey]
		return {
			"key": "weather:" + wkey,
			"label": String(wm.get("label", GameText.npc_interactions("camp_npcs.active_moment_for_3"))),
			"line": String(wm.get("line", "")),
			"ema_variant": String(wm.get("ema_variant", "rain")),
			"reward": (wm.get("reward", {"gold": 16}) as Dictionary).duplicate(true),
		}
	var wmode := String(env.get("weather_mode", "clear"))
	if wmode in ["rain", "moderate_rain", "severe", "lightning"] and moments.has("rain"):
		var m: Dictionary = moments["rain"]
		return {"key": "rain", "label": String(m.get("label", GameText.npc_interactions("camp_npcs.active_moment_for_4"))), "line": String(m.get("line", "")), "ema_variant": "rain"}
	if wmode == "fog" and moments.has("fog"):
		var m: Dictionary = moments["fog"]
		return {"key": "fog", "label": String(m.get("label", GameText.npc_interactions("camp_npcs.active_moment_for_5"))), "line": String(m.get("line", "")), "ema_variant": "fog"}
	if wmode == "light_snow" and moments.has("light_snow"):
		var m: Dictionary = moments["light_snow"]
		return {"key": "light_snow", "label": String(m.get("label", GameText.npc_interactions("camp_npcs.active_moment_for_6"))), "line": String(m.get("line", "")), "ema_variant": "light_snow"}
	if bool(env.get("summer_sun", false)) and moments.has("summer_sun"):
		var m: Dictionary = moments["summer_sun"]
		return {"key": "summer_sun", "label": String(m.get("label", GameText.npc_interactions("camp_npcs.active_moment_for_7"))), "line": String(m.get("line", "")), "ema_variant": "summer_sun"}
	return {}


static func moment_reward_for(id: String, moment_tag: String) -> Dictionary:
	if moment_tag.begins_with("occasion:"):
		var occ := moment_tag.trim_prefix("occasion:")
		if Ext.FESTIVAL_MOMENTS.has(occ):
			return (Ext.FESTIVAL_MOMENTS[occ].get("reward", {"gold": 20}) as Dictionary).duplicate(true)
	elif moment_tag.begins_with("weather:"):
		var wk := moment_tag.trim_prefix("weather:")
		if Ext.WEATHER_MOMENTS.has(wk):
			return (Ext.WEATHER_MOMENTS[wk].get("reward", {"gold": 16}) as Dictionary).duplicate(true)
	var entry := npc_of(id)
	return (entry.get("moment_reward", {"gold": 14}) as Dictionary).duplicate(true)


static func met_count(state: Dictionary) -> int:
	var block := ensure_state(state)
	var count := 0
	for id in all_ids():
		if bool(block.entries.get(id, {}).get("met", false)):
			count += 1
	return count


static func total_interactions(state: Dictionary) -> int:
	var block := ensure_state(state)
	var total := 0
	for id in all_ids():
		var row: Dictionary = block.entries.get(id, {})
		total += int(row.get("talks", 0)) + int(row.get("gifts", 0)) + int(row.get("stories", 0))
	return total


static func max_bond_level(state: Dictionary) -> int:
	var best := 0
	for id in all_ids():
		var pts := int(entry_row(state, id).get("bond", 0))
		best = maxi(best, bond_level_for(pts))
	return best


static func pets_bond_reached(state: Dictionary, min_level: int) -> bool:
	var cat_lvl := bond_level_for(int(entry_row(state, "pet_mikan").get("bond", 0)))
	var dog_lvl := bond_level_for(int(entry_row(state, "pet_kohaku").get("bond", 0)))
	return cat_lvl >= min_level and dog_lvl >= min_level


static func cost_label(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for key in cost:
		var amt := int(cost[key])
		if amt > 0:
			parts.append("%s ×%d" % [Glossary.resource_name(key), amt])
	return "、".join(parts)


static func short_cost_label(cost: Dictionary) -> String:
	var names := {
		"gold": GameText.npc_interactions("camp_npcs.short_cost_label.gold"),
		"wood": GameText.npc_interactions("camp_npcs.short_cost_label.wood"),
		"iron": GameText.npc_interactions("camp_npcs.short_cost_label.iron"),
		"hide": GameText.npc_interactions("camp_npcs.short_cost_label.hide"),
		"dust": GameText.npc_interactions("camp_npcs.short_cost_label.dust"),
		"ash": GameText.npc_interactions("camp_npcs.short_cost_label.ash"),
		"amber": Glossary.resource_name("amber"),
	}
	var parts: Array[String] = []
	for key in cost:
		var amt := int(cost[key])
		if amt > 0:
			parts.append("%d%s" % [amt, String(names.get(key, key))])
	return "/".join(parts)


## 情境对白择句。bond_level < 0 时保持旧版纯情境行为（兼容旧调用）；
## bond_level >= 0 时启用情谊三档语气、营中大事贺词与复聊轻逗轮换（按营历日 / 互动序号确定性择句，零存档随机漂移）。
static func contextual_line(id: String, env := {}, verb := "greet", story_index := 0, bond_level := -1, day := 0, news_kind := "") -> String:
	var entry := npc_of(id)
	if entry.is_empty():
		return ""
	if verb == "wish_gift":
		return String(entry.get("wish_reply", entry.get("gift_reply", GameText.npc_dialogue("camp_npcs.contextual_line"))))
	if verb == "gift":
		return String(entry.get("gift_reply", GameText.npc_dialogue("camp_npcs.contextual_line_2")))
	if verb == "favor":
		var fspec := favor_spec_of(id)
		if not fspec.is_empty():
			return String(fspec.get("reply", GameText.npc_dialogue("camp_npcs.contextual_line_3")))
	if verb == "moment":
		var m := active_moment_for(id, env)
		if not m.is_empty() and not String(m.get("line", "")).is_empty():
			return String(m.line)
	if verb == "repeat":
		var g_rep: Dictionary = entry.get("greetings", {})
		if bond_level >= 0:
			var pool: Array[String] = []
			if g_rep.has("repeat"):
				pool.append(String(g_rep["repeat"]))
			pool.append_array(Lines.poke_lines(id))
			if not pool.is_empty():
				return pool[posmod(story_index, pool.size())]
		if g_rep.has("repeat"):
			return String(g_rep["repeat"])
	var greetings: Dictionary = entry.get("greetings", {})
	if bond_level >= 0 and verb == "greet" and Lines.is_valid_news(news_kind):
		var nl := Lines.news_line(news_kind, String(entry.get("group", "resident")))
		if not nl.is_empty():
			return nl
	var phenom := String(env.get("phenomenon", ""))
	if not phenom.is_empty() and greetings.has(phenom):
		return String(greetings[phenom])
	var phase := String(env.get("phase", "day"))
	if phase == "late_night" and greetings.has("late_night"):
		return String(greetings["late_night"])
	var mode := String(env.get("weather_mode", "clear"))
	if mode in ["rain", "moderate_rain", "severe", "lightning"] and greetings.has("rain"):
		return String(greetings["rain"])
	if mode == "light_snow" and greetings.has("snow"):
		return String(greetings["snow"])
	if mode == "fog" and greetings.has("fog"):
		return String(greetings["fog"])
	if bool(env.get("summer_sun", false)) and greetings.has("summer_sun"):
		return String(greetings["summer_sun"])
	var plain := String(greetings.get("evening", "")) if (phase == "evening" and greetings.has("evening")) else String(greetings.get("clear", GameText.npc_dialogue("camp_npcs.contextual_line_4")))
	if bond_level >= 0:
		var tl := Lines.tier_line(id, bond_level)
		# 平常天时：按营历日交替「情谊专属问候 / 应时问候」，挚友档更常说体己话。
		var tier_bias := 2 if Lines.tier_of(bond_level) == Lines.TIER_FRIEND else 1
		if not tl.is_empty() and posmod(day + absi(id.hash()) % 5, tier_bias + 1) < tier_bias:
			return tl
	return plain


## 视图层统一反馈择句：优先模型回传的 custom_line，否则按回传的情谊等级 / 营历日 / 序号 / 大事标记择句。
static func feedback_line(result: Dictionary, env := {}) -> String:
	var custom := String(result.get("custom_line", ""))
	if not custom.is_empty():
		return custom
	return contextual_line(
		String(result.get("npc_id", "")),
		env,
		String(result.get("verb", "greet")),
		int(result.get("line_index", 0)),
		int(result.get("bond_level", -1)),
		int(result.get("line_day", 0)),
		String(result.get("news_kind", ""))
	)


static func snapshot(state: Dictionary, camp_level: int, current_day: int, env := {}) -> Dictionary:
	# Read-only projection: normalize on a detached npc_bonds copy so snapshot() never mutates live state.
	var raw_bonds: Variant = state.get("npc_bonds", null)
	var raw_inv: Variant = state.get("inventory", null)
	var read_state := {
		"npc_bonds": (raw_bonds as Dictionary).duplicate(true) if raw_bonds is Dictionary else default_state(),
		"inventory": (raw_inv as Dictionary).duplicate(true) if raw_inv is Dictionary else {},
	}
	var block := ensure_state(read_state)
	var cur_spouse_id := Romance.spouse_id(read_state)
	var has_red_knot := Romance._inv_qty(read_state, Romance.MARRY_ITEM_ID) > 0
	var day_n := maxi(1, current_day)
	var used_today := int(block.get("daily_tokens_used", 0)) if int(block.get("daily_tokens_day", 1)) == day_n else 0
	var ks_bonuses := Keepsakes.total_bonuses(read_state)
	var tea_max := Limits.tea_max(ks_bonuses)
	var tea_used := Limits.tea_used(block, day_n, tea_max)
	var tea_rem := maxi(0, tea_max - tea_used)
	var rumor_cap := Limits.rumor_cap(ks_bonuses)
	var rumor_used := Limits.rumors_used(block, day_n, rumor_cap)
	var rumor_rem := maxi(0, rumor_cap - rumor_used)
	var dil_cap := Limits.dilemma_cap(ks_bonuses)
	var tp_wood := Limits.tea_party_wood(ks_bonuses)
	var ks_owned := Keepsakes.owned_ids(read_state)
	var ks_equipped := Keepsakes.equipped_ids(read_state)
	var wishes := daily_wish_ids(day_n, camp_level)
	var favors := daily_favor_ids(day_n, camp_level)
	var tea_party_done := int(block.get("tea_party_day", 0)) == day_n
	var items: Array = []
	var by_id := {}
	var has_attention := not tea_party_done
	for entry in NPCS:
		var id := String(entry.id)
		var row := entry_row(read_state, id)
		var pts := int(row.get("bond", 0))
		var lvl := bond_level_for(pts)
		var unlocked := camp_level >= int(entry.unlock_camp)
		var cur_floor := int(BOND_THRESHOLDS[lvl])
		var nxt := next_threshold(lvl)
		var greeted_today := int(row.get("greet_day", 0)) == day_n
		var gifted_today := int(row.get("gift_day", 0)) == day_n
		var moment_done_today := int(row.get("moment_day", 0)) == day_n
		var played_today := int(row.get("play_day", 0)) == day_n
		var favor_done_today := int(row.get("favor_day", 0)) == day_n
		var venue_done_today := int(row.get("venue_day", 0)) == day_n
		var toasted_today := int(row.get("toast_day", 0)) == day_n
		var lesson_done_today := int(row.get("lesson_day", 0)) == day_n
		var rumor_done_today := int(row.get("rumor_day", 0)) == day_n
		var cur_sched := current_schedule_for(id, env)
		var has_wish := unlocked and wishes.has(id)
		var wish_pending := has_wish and not gifted_today
		var has_favor := unlocked and favors.has(id)
		var favor_pending := has_favor and not favor_done_today
		var fspec := favor_spec_of(id)
		var pspec := play_spec_of(id)
		var tspec := toast_spec_of(id)
		var lspec := lesson_spec_of(id)
		var rspec := rumor_spec_of(id)
		var ks := Keepsakes.keepsake_of_npc(id)
		var ks_id := String(ks.get("id", ""))
		var ks_claimed := not ks_id.is_empty() and ks_owned.has(ks_id)
		var ks_claimable := unlocked and not ks_id.is_empty() and lvl >= Keepsakes.REQUIRED_BOND_LEVEL and not ks_claimed
		var moment_info := active_moment_for(id, env) if unlocked else {}
		var moment_pending := not moment_info.is_empty() and not moment_done_today
		var is_sp_row := cur_spouse_id == id
		var sp_gift_rdy := unlocked and is_sp_row and int(row.get("spouse_gift_day", 0)) != day_n
		var fest_id_now := active_festival_id(env)
		var fest_pending := unlocked and not fest_id_now.is_empty() and int(row.get("festival_day", 0)) != day_n
		if unlocked and (not bool(row.get("met", false)) or wish_pending or favor_pending or moment_pending or ks_claimable or sp_gift_rdy or fest_pending):
			has_attention = true
		var fcost: Dictionary = (fspec.get("cost", {}) as Dictionary).duplicate(true)
		var frew: Dictionary = (fspec.get("reward", {}) as Dictionary).duplicate(true)
		var data := {
			"id": id,
			"name": String(entry.name),
			"title": String(entry.title),
			"group": String(entry.group),
			"facility": String(entry.facility),
			"facility_label": String(entry.facility_label),
			"archetype": String(entry.archetype),
			"garment": String(entry.garment),
			"tunic": String(entry.tunic),
			"accent": String(entry.accent),
			"hat": String(entry.hat),
			"habitat": String(entry.habitat),
			"unlock_camp": int(entry.unlock_camp),
			"unlocked": unlocked,
			"met": bool(row.get("met", false)),
			"bond": pts,
			"bond_level": lvl,
			"bond_title": bond_title(lvl),
			"bond_floor": cur_floor,
			"bond_next": nxt,
			"bond_max": lvl >= BOND_THRESHOLDS.size() - 1,
			"keepsake_id": ks_id,
			"keepsake_name": String(ks.get("name", "")),
			"keepsake_claimed": ks_claimed,
			"keepsake_claimable": ks_claimable,
			"keepsake_equipped": not ks_id.is_empty() and ks_equipped.has(ks_id),
			"talks": int(row.get("talks", 0)),
			"gifts": int(row.get("gifts", 0)),
			"stories": int(row.get("stories", 0)),
			"greet_day": int(row.get("greet_day", 0)),
			"gift_day": int(row.get("gift_day", 0)),
			"moment_day": int(row.get("moment_day", 0)),
			"play_day": int(row.get("play_day", 0)),
			"favor_day": int(row.get("favor_day", 0)),
			"venue_day": int(row.get("venue_day", 0)),
			"venue_last": String(row.get("venue_last", "")),
			"venue_done_today": venue_done_today,
			"wake_day": int(row.get("wake_day", 0)),
			"woken_today": int(row.get("wake_day", 0)) == day_n,
			"toast_day": int(row.get("toast_day", 0)),
			"toasted_today": toasted_today,
			"toast_label": String(tspec.get("label", GameText.npc_interactions("camp_npcs.snapshot"))),
			"toast_cost": (tspec.get("cost", {}) as Dictionary).duplicate(true),
			"toast_unlocked": is_verb_unlocked("toast", lvl),
			"lesson_day": int(row.get("lesson_day", 0)),
			"lesson_done_today": lesson_done_today,
			"lesson_label": String(lspec.get("label", GameText.npc_interactions("camp_npcs.snapshot_2"))),
			"lesson_cost": (lspec.get("cost", {}) as Dictionary).duplicate(true),
			"lesson_unlocked": is_verb_unlocked("lesson", lvl),
			"generous": lvl >= GENEROUS_LEVEL,
			"rumor_day": int(row.get("rumor_day", 0)),
			"rumor_done_today": rumor_done_today,
			"rumor_label": String(rspec.get("label", GameText.npc_interactions("camp_npcs.rumor_spec_of.lbl"))),
			"rumor_cost": (rspec.get("cost", {}) as Dictionary).duplicate(true),
			"sleeping": bool(cur_sched.get("sleeping", false)),
			"home_venue": home_venue_of(id),
			"home_venue_label": venue_label(home_venue_of(id)),
			"current_venue": String(cur_sched.get("venue", "veranda")),
			"current_venue_label": String(cur_sched.get("venue_label", venue_label("veranda"))),
			"current_activity": String(cur_sched.get("activity", GameText.npc_interactions("camp_npcs.current_schedule_for.activity"))),
			"schedule_summary": schedule_summary_for(id),
			"greeted_today": greeted_today,
			"gifted_today": gifted_today,
			"moment_done_today": moment_done_today,
			"played_today": played_today,
			"play_label": String(pspec.get("label", GameText.npc_interactions("camp_npcs.snapshot_3"))),
			"play_kind": String(pspec.get("kind", "tea_guess")),
			"has_wish": has_wish,
			"wish_pending": wish_pending,
			"wish_icon": String(entry.get("wish_icon", "coin")),
			"has_favor": has_favor,
			"favor_pending": favor_pending,
			"favor_done_today": favor_done_today,
			"favor_label": String(fspec.get("label", GameText.npc_interactions("camp_npcs.snapshot_4"))),
			"favor_cost": fcost,
			"favor_short_cost": short_cost_label(fcost),
			"favor_cost_text": cost_label(fcost),
			"favor_reward": frew,
			"favor_short_reward": short_cost_label(frew),
			"favor_reward_text": cost_label(frew),
			"moment": moment_info,
			"moment_pending": moment_pending,
			"greet_verb": String(entry.get("greet_verb", GameText.npc_interactions("camp_npcs.snapshot_5"))),
			"anim_kind": String(entry.get("anim_kind", "tea_pour")),
			"gift_label": String(entry.gift_label),
			"gift_name": String(entry.gift_name),
			"gift_cost": (entry.gift_cost as Dictionary).duplicate(true),
			"gift_cost_text": cost_label(entry.gift_cost),
			"gift_short_cost": short_cost_label(entry.gift_cost),
			"bond_note_unlocked": lvl >= 3,
			"clue": String(entry.clue),
			"bio": String(entry.bio),
			"bond_note": String(entry.bond_note),
			"habit": String(entry.habit),
			"romanceable": Romance.is_romanceable(id),
			"romance": int(row.get("romance", 0)) if Romance.is_romanceable(id) else 0,
			"romance_tier": Romance.romance_tier(int(row.get("romance", 0))) if Romance.is_romanceable(id) else 0,
			"romance_title": Romance.romance_title(int(row.get("romance", 0)), cur_spouse_id == id) if Romance.is_romanceable(id) else "",
			"romance_unlocked": Romance.is_romanceable(id) and lvl >= Romance.UNLOCK_BOND_LEVEL,
			"is_spouse": cur_spouse_id == id,
			"date_done_today": int(row.get("date_day", 0)) == day_n,
			"can_date": unlocked and Romance.is_romanceable(id) and lvl >= Romance.UNLOCK_BOND_LEVEL and int(row.get("date_day", 0)) != day_n and tea_rem >= 1,
			"can_marry": unlocked and cur_spouse_id.is_empty() and Romance.is_romanceable(id) and lvl >= Romance.MARRY_BOND_LEVEL and int(row.get("romance", 0)) >= Romance.MAX_ROMANCE and has_red_knot,
			"spouse_gift_ready": unlocked and cur_spouse_id == id and int(row.get("spouse_gift_day", 0)) != day_n,
			"signature_trinket_id": Trinkets.signature_id_for(id),
			"signature_trinket_name": String(Trinkets.signature_def_for(id).get("name", "")),
			"signature_trinket_owned": ((read_state.inventory as Dictionary).get("discovered", []) as Array).has(Trinkets.signature_id_for(id)),
			"stroll_day": int(row.get("stroll_day", 0)),
			"stroll_done_today": int(row.get("stroll_day", 0)) == day_n,
			"stroll_unlocked": is_verb_unlocked("stroll", lvl),
			"stroll_label": String(Festivals.stroll_spec_of(id).get("verb", "结伴同游")),
			"festival_day": int(row.get("festival_day", 0)),
			"festival_done_today": int(row.get("festival_day", 0)) == day_n,
			"festival_last": String(row.get("festival_last", "")),
		}
		items.append(data)
		by_id[id] = data
	var close_friends := close_friend_count(read_state)
	var fbless := faction_blessings(read_state)
	var blessing_pct := int(round(bond_blessing_bonus(read_state) * 100.0))
	var charm_now := active_charm(read_state, day_n)
	var dil_done := dilemmas_done_today(read_state, day_n)
	var seen_p: Array = (block.get("seen_pairs", []) as Array).duplicate()
	var p_tier := pending_welcome_tier(read_state, camp_level)
	var p_npcs: Array[String] = []
	if p_tier > 1:
		for ne in tier_unlocked_npcs(p_tier):
			p_npcs.append(String(ne.id))
	return {
		"day": day_n,
		"items": items,
		"by_id": by_id,
		"wish_ids": wishes,
		"favor_ids": favors,
		"tea_party_done": tea_party_done,
		"tea_party_cost": tp_wood,
		"tea_party_spirit_cost": TEA_PARTY_SPIRIT_COST,
		"tea_spirit_max": tea_max,
		"tea_spirit_used": tea_used,
		"tea_spirit_remaining": tea_rem,
		"rumor_daily_cap": rumor_cap,
		"rumors_remaining": rumor_rem,
		"dilemmas_done": dil_done,
		"dilemmas_remaining": maxi(0, dil_cap - dil_done.size()),
		"seen_pairs": seen_p,
		"active_charm": charm_now,
		"charm_claimed_today": bool(charm_now.get("active", false)),
		"faction_blessings": fbless,
		"keepsakes": ks_owned.duplicate(),
		"equipped_keepsakes": ks_equipped.duplicate(),
		"keepsake_bonuses": ks_bonuses,
		"spouse_id": cur_spouse_id,
		"spouse_name": String(npc_of(cur_spouse_id).get("name", "")) if not cur_spouse_id.is_empty() else "",
		"spouse_bonuses": Romance.spouse_bonuses(read_state),
		"spouse_bonus_summary": Romance.spouse_bonus_summary(read_state),
		"trinkets_discovered": Trinkets.discovered_count(read_state),
		"trinkets_total": Trinkets.total_count(),
		"has_red_knot": has_red_knot,
		"news_kind": news_today(read_state, day_n),
		"tea_parties": int(block.get("tea_parties", 0)),
		"favors_done": int(block.get("favors_done", 0)),
		"venue_visits": int(block.get("venue_visits", 0)),
		"pending_welcome_tier": p_tier,
		"pending_welcome_npcs": p_npcs,
		"close_friends": close_friends,
		"bond_blessing_pct": blessing_pct,
		"has_attention": has_attention,
		"met_count": met_count(read_state),
		"total": NPCS.size(),
		"max_bond_level": max_bond_level(read_state),
		"total_interactions": total_interactions(read_state),
		"daily_tokens_remaining": maxi(0, DAILY_TOKEN_CAP - used_today),
	}
