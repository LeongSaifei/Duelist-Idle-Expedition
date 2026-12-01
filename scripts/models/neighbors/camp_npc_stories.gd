extends RefCounted
## 营地邻里 36 人营历生辰日、12 位核心邻里三幕个人羁绊小传与跨系统“活人记忆”引擎（NPC 6.0）。
## 所有文案与配置统一由 data/camp_npc_stories.json 经 GameplayCatalog 只读加载，零循环依赖。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const CalendarModel = preload("res://scripts/models/camp/camp_calendar_model.gd")
const Keepsakes = preload("res://scripts/models/neighbors/camp_npc_keepsakes.gd")

const BIRTHDAY_BOND_BASE := 30
const BIRTHDAY_ROMANCE_GAIN := 12
const STORY_BOND_BASE := 24
const STORY_ROMANCE_GAIN := 8

static var BIRTHDAYS: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "birthdays", Catalog.EMPTY_DICTIONARY)

static var STORY_ARCS: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "story_arcs", Catalog.EMPTY_DICTIONARY)

static var LIVING_MEMORY: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "living_memory", Catalog.EMPTY_DICTIONARY)


## ── 1. 36 位邻里营历生辰日（120 日营历，四季各 9 位，严避 8 大固定节假日）──────────
static func birthday_of(npc_id: String) -> Dictionary:
	var row: Variant = BIRTHDAYS.get(npc_id, {})
	return (row as Dictionary).duplicate(true) if row is Dictionary else {}


static func birthday_label(npc_id: String) -> String:
	var b := birthday_of(npc_id)
	if b.is_empty():
		return ""
	var s := clampi(int(b.get("season", 0)), 0, CalendarModel.SEASONS.size() - 1)
	var d := maxi(1, int(b.get("day", 1)))
	return "%s %d 日" % [String(CalendarModel.SEASONS[s]), d]


static func is_birthday(npc_id: String, camp_day: int) -> bool:
	var b := birthday_of(npc_id)
	if b.is_empty():
		return false
	var dt := CalendarModel.date_dict(maxi(1, camp_day))
	return int(dt.get("season", -1)) == int(b.get("season", -2)) and int(dt.get("day", -1)) == int(b.get("day", -2))


static func birthday_npcs_on(camp_day: int, camp_level := 30) -> Array[String]:
	var dt := CalendarModel.date_dict(maxi(1, camp_day))
	var s := int(dt.get("season", 0))
	var d := int(dt.get("day", 1))
	var out: Array[String] = []
	for entry: Dictionary in Catalog.table("camp_npcs", "neighbors", Catalog.EMPTY_ARRAY):
		var nid := String(entry.id)
		if camp_level < int(entry.get("unlock_camp", 1)):
			continue
		var b: Dictionary = BIRTHDAYS.get(nid, {})
		if not b.is_empty() and int(b.get("season", -1)) == s and int(b.get("day", -1)) == d:
			out.append(nid)
	return out


static func birthday_on_season_day(season_idx: int, day_of_season: int, camp_level := 30) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in Catalog.table("camp_npcs", "neighbors", Catalog.EMPTY_ARRAY):
		var nid := String(entry.id)
		if camp_level < int(entry.get("unlock_camp", 1)):
			continue
		var b: Dictionary = BIRTHDAYS.get(nid, {})
		if not b.is_empty() and int(b.get("season", -1)) == season_idx and int(b.get("day", -1)) == day_of_season:
			out.append({
				"id": nid,
				"name": String(entry.get("name", nid)),
				"title": String(entry.get("title", "")),
			})
	return out


static func birthday_wish_line(npc_id: String) -> String:
	return String((BIRTHDAYS.get(npc_id, {}) as Dictionary).get("wish_line", "今日生辰，多谢你抽空来看我！"))


static func birthday_gift_line(npc_id: String) -> String:
	return String((BIRTHDAYS.get(npc_id, {}) as Dictionary).get("gift_line", "谢谢你的生辰贺礼，心里暖洋洋的！"))


## ── 2. 12 位核心邻里三幕个人羁绊小传（Lv.2 引子 / Lv.4 转折 / Lv.5 终章）─────────
static func has_story_arc(npc_id: String) -> bool:
	return STORY_ARCS.has(npc_id)


static func story_arc_of(npc_id: String) -> Dictionary:
	var row: Variant = STORY_ARCS.get(npc_id, {})
	return (row as Dictionary).duplicate(true) if row is Dictionary else {}


static func story_act_count(npc_id: String) -> int:
	var arc: Dictionary = STORY_ARCS.get(npc_id, {})
	var acts: Variant = arc.get("acts", [])
	return (acts as Array).size() if acts is Array else 0


static func _entry_row(state: Dictionary, npc_id: String) -> Dictionary:
	var entries: Variant = (state.get("npc_bonds", {}) as Dictionary).get("entries", {})
	if entries is Dictionary and (entries as Dictionary).get(npc_id) is Dictionary:
		return (entries as Dictionary)[npc_id]
	return {}


static func current_story_stage(state: Dictionary, npc_id: String) -> int:
	var total := story_act_count(npc_id)
	if total <= 0:
		return 0
	return clampi(int(_entry_row(state, npc_id).get("story_stage", 0)), 0, total)


static func next_story_act(state: Dictionary, npc_id: String, bond_level: int) -> Dictionary:
	return next_story_act_for_stage(npc_id, current_story_stage(state, npc_id), bond_level)


static func next_story_act_for_stage(npc_id: String, stage: int, bond_level: int) -> Dictionary:
	if not has_story_arc(npc_id):
		return {}
	var arc: Dictionary = STORY_ARCS[npc_id]
	var acts: Array = arc.get("acts", [])
	if stage < 0 or stage >= acts.size():
		return {}
	var act: Dictionary = (acts[stage] as Dictionary).duplicate(true)
	if bond_level < int(act.get("unlock_bond_level", 2)):
		return {}
	act["stage"] = stage
	act["total_stages"] = acts.size()
	act["arc_title"] = String(arc.get("arc_title", ""))
	act["epilogue_title"] = String(arc.get("epilogue_title", ""))
	return act


static func can_advance_story(state: Dictionary, npc_id: String, bond_level: int) -> bool:
	return not next_story_act(state, npc_id, bond_level).is_empty()


static func resolve_story_choice(npc_id: String, stage: int, choice_idx: int) -> Dictionary:
	if not has_story_arc(npc_id):
		return {"ok": false}
	var arc: Dictionary = STORY_ARCS[npc_id]
	var acts: Array = arc.get("acts", [])
	if stage < 0 or stage >= acts.size():
		return {"ok": false}
	var act: Dictionary = acts[stage]
	var choices: Array = act.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false}
	var replies: Array = act.get("replies", [])
	var line := String(replies[choice_idx]) if choice_idx < replies.size() else "这段心事能与你分担，心里敞亮多了。"
	var is_finale := (stage + 1 >= acts.size())
	return {
		"ok": true,
		"stage": stage,
		"next_stage": stage + 1,
		"is_finale": is_finale,
		"arc_title": String(arc.get("arc_title", "")),
		"act_title": String(act.get("title", "")),
		"epilogue_title": String(arc.get("epilogue_title", "")) if is_finale else "",
		"line": line,
		"chronicle": String(act.get("chronicle", "")),
		"reward": (act.get("reward", {}) as Dictionary).duplicate(true),
		"bond_gain": STORY_BOND_BASE + (12 if is_finale else 0),
		"romance_gain": STORY_ROMANCE_GAIN,
	}


static func unlocked_chronicles(state: Dictionary, npc_id: String) -> Array[String]:
	var out: Array[String] = []
	if not has_story_arc(npc_id):
		return out
	var stage := current_story_stage(state, npc_id)
	var acts: Array = (STORY_ARCS[npc_id] as Dictionary).get("acts", [])
	for i in mini(stage, acts.size()):
		var ch := String((acts[i] as Dictionary).get("chronicle", ""))
		if not ch.is_empty():
			out.append(ch)
	return out


static func epilogue_title_of(state: Dictionary, npc_id: String) -> String:
	var total := story_act_count(npc_id)
	if total <= 0:
		return ""
	if current_story_stage(state, npc_id) < total:
		return ""
	return String((STORY_ARCS[npc_id] as Dictionary).get("epilogue_title", ""))


static func completed_arc_count(state: Dictionary) -> int:
	var count := 0
	for nid: String in STORY_ARCS:
		var total := story_act_count(nid)
		if total > 0 and current_story_stage(state, nid) >= total:
			count += 1
	return count


## ── 3. 跨系统“活人记忆”与全营新婚贺词 ──────────────────────────────────────────
static func wedding_news_line(group: String) -> String:
	var tbl: Dictionary = LIVING_MEMORY.get("wedding_news", {})
	return String(tbl.get(group, tbl.get("resident", "新婚大喜！愿你们红线永结同暖！")))


static func living_memory_line(state: Dictionary, npc_id: String, day: int) -> String:
	var npc := Catalog.neighbor(npc_id)
	if npc.is_empty():
		return ""
	var grp := String(npc.get("group", "resident"))
	var roll := posmod(absi(npc_id.hash() * 19 + day * 11), 4)
	# 1. Wearing this neighbor's Lv.5 keepsake (50% gentle chance on greeting)
	var ks := Keepsakes.keepsake_of_npc(npc_id)
	var ks_id := String(ks.get("id", ""))
	if not ks_id.is_empty() and Keepsakes.is_equipped(state, ks_id) and roll < 2:
		var tbl: Dictionary = LIVING_MEMORY.get("keepsake_equipped", {})
		var ln := String(tbl.get(grp, ""))
		if not ln.is_empty():
			return ln
	# 2. Displaying a Tokonoma trinket/festival treasure
	var inv: Variant = state.get("inventory", {})
	var disp: Array = (inv as Dictionary).get("displayed_curios", []) if inv is Dictionary and (inv as Dictionary).get("displayed_curios") is Array else []
	if not disp.is_empty() and roll == 2:
		for did in disp:
			if String(did).begins_with("trinket_"):
				var tbl2: Dictionary = LIVING_MEMORY.get("trinket_displayed", {})
				var ln2 := String(tbl2.get(grp, ""))
				if not ln2.is_empty():
					return ln2
	return ""
