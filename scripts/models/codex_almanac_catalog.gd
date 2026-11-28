extends RefCounted
## 「岁时卷」纯净四目观天岁时数据目录（Codex 8.0）
## 严格收录 53 枚纯气候与岁时印录，与「器物卷」（物品）及「营地历书」（预报/祈天工具）职责彻底分离：
##   1. phenomena — 12 罕见天象奇观
##   2. spells    — 5 多日季候锋面
##   3. terms     — 24 节气物候（四季各 6 气）
##   4. occasions — 12 岁时节庆与营地事件（8 传统节庆 + 4 周期事件）

const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")

const CAT_PHENOMENA := "phenomena"
const CAT_SPELLS := "spells"
const CAT_TERMS := "terms"
const CAT_OCCASIONS := "occasions"

const CATEGORY_ORDER := [CAT_PHENOMENA, CAT_SPELLS, CAT_TERMS, CAT_OCCASIONS]
const CATEGORY_LABELS := {
	CAT_PHENOMENA: "天象",
	CAT_SPELLS: "季候天气",
	CAT_TERMS: "节气",
	CAT_OCCASIONS: "节庆",
}
const CATEGORY_TITLES := {
	CAT_PHENOMENA: "天象奇观",
	CAT_SPELLS: "季候天气",
	CAT_TERMS: "二十四节气",
	CAT_OCCASIONS: "岁时节庆",
}
const SEASON_NAMES := ["春季", "夏季", "秋季", "冬季"]
const SEASON_SHORT := ["春", "夏", "秋", "冬"]

## 12 天象奇观精准触发条件与天时加成（与 camp_calendar_model.gd 评估规则严格一致）
const PHENOMENA_META := {
	"rainbow": {
		"season_idx": 0, "season_text": "春夏秋", "window_text": "下午雨后",
		"trigger": "阵雨刚停的下午（15:40–18:30），或太阳雨的白天出现。",
		"blessing_title": "虹桥映霁", "blessing_short": "雨后放晴 · 晴光相伴",
		"mood": "rainbow",
	},
	"fireflies": {
		"season_idx": 1, "season_text": "夏季", "window_text": "静风夏夜",
		"trigger": "夏季晴朗、多云或薄雾，且微风安静的夜晚出现在庭院草间。",
		"blessing_title": "夏夜流萤", "blessing_short": "夜色清幽 · 萤火绕庭",
		"mood": "fireflies",
	},
	"meteors": {
		"season_idx": 3, "season_text": "四季", "window_text": "新月深夜",
		"trigger": "每季初一新月或月末残月（月光较暗）的晴朗、寒霜深夜出现。",
		"blessing_title": "星流碧落", "blessing_short": "朗夜高空 · 流星掠过",
		"mood": "meteors",
	},
	"blood_moon": {
		"season_idx": 2, "season_text": "每两季一次", "window_text": "十五满月夜",
		"trigger": "每两季一次的十五满月夜，天气为晴朗、多云、薄雾或寒霜时出现。",
		"blessing_title": "赤月映星", "blessing_short": "秘银 +25% · 金币 +10%",
		"mood": "blood_moon",
	},
	"full_moon": {
		"season_idx": 2, "season_text": "四季", "window_text": "每季十五夜",
		"trigger": "每季十五满月之夜，天气为晴朗、多云、薄雾或寒霜时可见。",
		"blessing_title": "月华映星", "blessing_short": "秘银 +15% · 金币 +8%",
		"mood": "full_moon",
	},
	"first_snow": {
		"season_idx": 3, "season_text": "冬季", "window_text": "冬季降雪",
		"trigger": "冬季出现小雪或大雪天气时收录，立冬至大寒最常见。",
		"blessing_title": "瑞雪映炉", "blessing_short": "材料产出 +15%",
		"mood": "snow",
	},
	"thunderstorm": {
		"season_idx": 1, "season_text": "春夏秋", "window_text": "雷阵雨 / 闪电",
		"trigger": "营地出现雷阵雨或闪电天气时收录，惊蛰、小暑、大暑最常见。",
		"blessing_title": "雷鸣淬铁", "blessing_short": "材料 +12% · 秘银 +8%",
		"mood": "thunder",
	},
	"morning_mist": {
		"season_idx": 0, "season_text": "春秋冬季", "window_text": "清晨薄雾",
		"trigger": "薄雾日全天，或春秋冬季晴朗、多云日的清晨 04:30–09:30 出现。",
		"blessing_title": "山岚润林", "blessing_short": "清晨薄雾 · 临近中午散去",
		"mood": "mist",
	},
	"dense_fog": {
		"season_idx": 2, "season_text": "四季", "window_text": "浓雾天气",
		"trigger": "营地出现浓雾天气时收录，白露、寒露、霜降最容易遇见。",
		"blessing_title": "雾锁林幽", "blessing_short": "木材 +10% · 秘银 +8%",
		"mood": "dense_fog",
	},
	"hoarfrost": {
		"season_idx": 3, "season_text": "春秋冬季", "window_text": "寒霜 / 霜夜",
		"trigger": "寒霜天气，或深秋与冬季晴阴日夜间气温降至 2°C 以下时出现。",
		"blessing_title": "霜华凝露", "blessing_short": "材料 +12% · 秘银 +10%",
		"mood": "frost",
	},
	"sunshower": {
		"season_idx": 0, "season_text": "春夏秋", "window_text": "白天太阳雨",
		"trigger": "太阳雨的白天出现；在营地历书挂起晴天娃娃也容易遇见。",
		"blessing_title": "晴雨相伴", "blessing_short": "金币 +12% · 木材 +10%",
		"mood": "sunshower",
	},
	"sleet": {
		"season_idx": 3, "season_text": "秋冬春", "window_text": "雨夹雪日",
		"trigger": "秋冬交替或初春降温，出现雨夹雪天气时收录。",
		"blessing_title": "雨雪暖炉", "blessing_short": "材料 +14% · 木材 +8%",
		"mood": "sleet",
	},
}

## 5 大多日季候锋面兜底目录（与主线 CampCalendarModel.SYNOPTIC_SPELLS 保持 100% 字节级一致）
const FALLBACK_SPELLS := [
	{
		"id": "sakura_blizzard", "name": "樱吹雪", "short": "樱吹雪", "season": 0, "start_day": 17,
		"weathers": [0, 0, 1], "phases": ["花信初风", "满蹊樱吹雪", "晴光余芳"],
		"color": "c96c82",
		"desc": "三日暖风拂过春林，樱瓣如雪漫天飘散。",
		"blessing": {"title": "落樱缤纷", "short": "金币 +12% · 木材 +8%"},
	},
	{
		"id": "plum_rain", "name": "梅雨连绵", "short": "梅雨", "season": 1, "start_day": 11,
		"weathers": [3, 2, 7, 15], "phases": ["山岚入梅", "细雨润竹", "梅雨正盛", "出梅见虹"],
		"color": "4a7d6c",
		"desc": "芒种时节四日细雨连绵，青苔润竹，出梅晴雨常伴长虹。",
		"blessing": {"title": "梅雨润竹", "short": "木材 +15% · 材料 +8%"},
	},
	{
		"id": "typhoon_transit", "name": "台风过境", "short": "台风", "season": 1, "start_day": 25,
		"weathers": [12, 9, 0], "phases": ["低压起风", "台风过境", "风霁长空"],
		"color": "45668c",
		"desc": "盛夏低压锋面过境：首日起风阴沉，次日骤风急雨，三日风霁天澄。",
		"blessing": {"title": "风霁长空", "short": "秘银 +15% · 金币 +12%"},
	},
	{
		"id": "autumn_chill", "name": "霜降寒潮", "short": "寒潮", "season": 2, "start_day": 24,
		"weathers": [1, 14, 0], "phases": ["秋风骤起", "初霜凝晶", "秋高气爽"],
		"color": "b36830",
		"desc": "深秋寒潮南下，瓦脊凝霜后天宇澄明如洗。",
		"blessing": {"title": "霜天清冽", "short": "材料 +14% · 秘银 +10%"},
	},
	{
		"id": "winter_blizzard", "name": "飞雪封山", "short": "封雪", "season": 3, "start_day": 11,
		"weathers": [12, 4, 11, 0], "phases": ["彤云压檐", "初雪纷飞", "大雪盈尺", "雪霁暖阳"],
		"color": "4a6e8a",
		"desc": "大雪时节四日冷锋过山，雪霁初晴炉火格外温煦。",
		"blessing": {"title": "瑞雪丰年", "short": "材料 +16% · 木材 +10%"},
	},
]


static func _synoptic_spells_source() -> Array:
	var scr: Script = Calendar
	while scr != null:
		var cmap := scr.get_script_constant_map()
		if cmap.has("SYNOPTIC_SPELLS"):
			var val: Variant = cmap["SYNOPTIC_SPELLS"]
			if val is Array and not (val as Array).is_empty():
				return val
		scr = scr.get_base_script()
	return FALLBACK_SPELLS


static func _format_real_dates(pairs: Array) -> String:
	if pairs.is_empty():
		return ""
	var first: Array = pairs[0]
	var last: Array = pairs[pairs.size() - 1]
	if first.size() < 2 or last.size() < 2:
		return ""
	var m0 := int(first[0])
	var d0 := int(first[1])
	var m1 := int(last[0])
	var d1 := int(last[1])
	if pairs.size() == 1:
		return "%d 月 %d 日" % [m0, d0]
	if m0 == m1:
		return "%d 月 %d–%d 日" % [m0, d0, d1]
	return "%d 月 %d 日–%d 月 %d 日" % [m0, d0, m1, d1]


static func total_count() -> int:
	return Calendar.PHENOMENA_CATALOG.size() + _synoptic_spells_source().size() + Calendar.SOLAR_TERMS.size() + Calendar.OCCASIONS_CATALOG.size()


static func resolve_entries(chronicle: Dictionary, live_context := {}) -> Array[Dictionary]:
	var seen_ph: Array = chronicle.get("phenomena", [])
	var seen_sp: Array = chronicle.get("spells", [])
	var seen_tm: Array = chronicle.get("terms", [])
	var seen_occ: Array = chronicle.get("occasions", [])

	var active_term := String(live_context.get("solar_term_name", ""))
	var active_spell := String(live_context.get("spell_id", ""))
	var active_occ := String(live_context.get("occasion_id", ""))
	var active_ph: Array = live_context.get("active_phenomena", [])

	var out: Array[Dictionary] = []

	# 1. 天象奇观 (12)
	for i in Calendar.PHENOMENA_CATALOG.size():
		var spec: Dictionary = Calendar.PHENOMENA_CATALOG[i]
		var pid := String(spec.id)
		var meta: Dictionary = PHENOMENA_META.get(pid, {})
		var is_active := active_ph.has(pid)
		var is_collected := seen_ph.has(pid) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		out.append({
			"key": "phenomena:" + pid,
			"id": pid,
			"category": CAT_PHENOMENA,
			"index": i,
			"name": String(spec.name),
			"subtitle": "天象奇观 · %s" % String(meta.get("season_text", "四季")),
			"season_idx": int(meta.get("season_idx", 0)),
			"mood": String(meta.get("mood", pid)),
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": "季节",
			"fact_1_val": String(meta.get("season_text", "四季")),
			"fact_2_key": "出现时段",
			"fact_2_val": String(meta.get("window_text", "随天气出现")),
			"fact_3_key": "状态",
			"fact_3_val": "正在发生" if is_active else ("已收录" if is_collected else "未遇见"),
			"trigger_label": "出现条件",
			"trigger_text": String(meta.get("trigger", spec.hint)),
			"blessing_title": String(meta.get("blessing_title", "")),
			"blessing_short": String(meta.get("blessing_short", "")),
			"lore": String(spec.hint),
		})

	# 2. 季候天气 (5)
	var spells_src := _synoptic_spells_source()
	for i in spells_src.size():
		var spec: Dictionary = spells_src[i]
		var sid := String(spec.id)
		var s_idx := clampi(int(spec.get("season", 0)), 0, 3)
		var start_d := int(spec.get("start_day", 1))
		var phases: Array = spec.get("phases", [])
		var dur := maxi(1, (spec.get("weathers", []) as Array).size())
		var end_d := start_d + dur - 1
		var bl: Dictionary = spec.get("blessing", {})
		var is_active := (not active_spell.is_empty() and active_spell == sid)
		var is_collected := seen_sp.has(sid) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		var phase_chain := " → ".join(PackedStringArray(phases))
		out.append({
			"key": "spells:" + sid,
			"id": sid,
			"category": CAT_SPELLS,
			"index": i,
			"name": String(spec.name),
			"subtitle": "季候天气 · %s第 %d–%d 天 · 持续 %d 天" % [SEASON_NAMES[s_idx], start_d, end_d, dur],
			"season_idx": s_idx,
			"mood": sid,
			"accent_hex": String(spec.get("color", "5c7a8a")),
			"phases": phases,
			"duration": dur,
			"start_day": start_d,
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": "季节",
			"fact_1_val": SEASON_NAMES[s_idx],
			"fact_2_key": "时间",
			"fact_2_val": "%s %d–%d 日" % [SEASON_SHORT[s_idx], start_d, end_d],
			"fact_3_key": "持续",
			"fact_3_val": "持续 %d 天" % dur,
			"trigger_label": "天气变化",
			"trigger_text": "%s（每年%s第 %d 天起出现，营地历书七日预报中可见）" % [phase_chain, SEASON_NAMES[s_idx], start_d],
			"blessing_title": String(bl.get("title", "")),
			"blessing_short": String(bl.get("short", "")),
			"lore": String(spec.get("desc", "")),
		})

	# 3. 二十四节气 (24)
	for i in Calendar.SOLAR_TERMS.size():
		var spec: Dictionary = Calendar.SOLAR_TERMS[i]
		var tname := String(spec.name)
		var s_idx := clampi(int(spec.get("season", i / 6)), 0, 3)
		var local_slot := i % 6
		var d0 := local_slot * 5 + 1
		var d1 := d0 + 4
		var is_major := bool(spec.get("major", false))
		var phen := String(spec.get("phenology", spec.get("hint", "")))
		var custom := String(spec.get("custom", ""))
		var is_active := (not active_term.is_empty() and active_term == tname)
		var is_collected := seen_tm.has(tname) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		out.append({
			"key": "terms:" + str(i),
			"id": tname,
			"category": CAT_TERMS,
			"index": i,
			"name": tname,
			"subtitle": "二十四节气 · %s第 %d–%d 天%s" % [SEASON_NAMES[s_idx], d0, d1, " · 八大主节气" if is_major else ""],
			"season_idx": s_idx,
			"mood": "season_%d" % s_idx,
			"major": is_major,
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": "季节",
			"fact_1_val": SEASON_NAMES[s_idx],
			"fact_2_key": "时间",
			"fact_2_val": "%s %d–%d 日" % [SEASON_SHORT[s_idx], d0, d1],
			"fact_3_key": "习俗",
			"fact_3_val": custom if not custom.is_empty() else String(spec.get("hint", "")),
			"trigger_label": "节气时间",
			"trigger_text": "每年%s第 %d 天进入该节气，持续 5 天；第一天会触发节气加成。" % [SEASON_NAMES[s_idx], d0],
			"blessing_title": "%s节气加成" % tname,
			"blessing_short": "首日生效 · 金币 +10% · 木材 +10%",
			"lore": "%s · %s" % [phen, custom] if not custom.is_empty() else phen,
		})

	# 4. 岁时节庆与营地事件 (12: 8 传统节庆 + 4 营地事件)
	for i in Calendar.OCCASIONS_CATALOG.size():
		var spec: Dictionary = Calendar.OCCASIONS_CATALOG[i]
		var oid := String(spec.id)
		var kind := String(spec.get("kind", "festival"))
		var is_fest := kind == "festival"
		var full: Dictionary = Calendar.festival_by_id(oid) if is_fest else Calendar.special_event_by_id(oid)
		var s_idx := clampi(int(full.get("season", i % 4)), 0, 3) if is_fest else (i % 4)
		var bl: Dictionary = full.get("blessing", {})
		var is_active := (not active_occ.is_empty() and active_occ == oid)
		var is_collected := seen_occ.has(oid) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		var sched_short := ""
		var trigger_txt := ""
		if is_fest:
			var fday := int(full.get("day", 1))
			sched_short = "%s %d 日" % [SEASON_SHORT[s_idx], fday]
			var real_str := _format_real_dates(full.get("real_dates", []))
			trigger_txt = "每年营地历法%s第 %d 天开启" % [SEASON_NAMES[s_idx], fday]
			if not real_str.is_empty():
				trigger_txt += "；现实公历 %s 也会同步开启。" % real_str
			else:
				trigger_txt += "。"
		else:
			sched_short = "四季轮换"
			if oid in ["lantern_night", "starlight_watch"]:
				trigger_txt = "每季避开传统节庆轮换开启（每季两场）；遇雷暴或大雪会顺延。"
			else:
				trigger_txt = "每季避开传统节庆轮换开启（每季两场）；遇极端暴风雪会顺延。"
		out.append({
			"key": "occasions:" + oid,
			"id": oid,
			"category": CAT_OCCASIONS,
			"index": i,
			"kind": kind,
			"name": String(spec.name),
			"subtitle": ("%s · %s" % ["传统节庆" if is_fest else "营地事件", sched_short]),
			"season_idx": s_idx,
			"mood": oid,
			"accent_hex": String(full.get("color", "9e4232")),
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": "类型",
			"fact_1_val": "传统节庆" if is_fest else "营地事件",
			"fact_2_key": "时间",
			"fact_2_val": sched_short,
			"fact_3_key": "状态",
			"fact_3_val": "正在进行" if is_active else ("已收录" if is_collected else "未遇见"),
			"trigger_label": "开启时间",
			"trigger_text": trigger_txt,
			"blessing_title": String(bl.get("title", "")),
			"blessing_short": String(bl.get("short", "")),
			"lore": String(full.get("desc", spec.hint)),
		})

	return out


static func summary_counts(entries: Array[Dictionary]) -> Dictionary:
	var by_cat := {}
	for c in CATEGORY_ORDER:
		by_cat[c] = {"collected": 0, "total": 0, "has_active": false}
	var total_col := 0
	for ent in entries:
		var cat := String(ent.get("category", ""))
		if not by_cat.has(cat):
			continue
		by_cat[cat]["total"] = int(by_cat[cat]["total"]) + 1
		if bool(ent.get("collected", false)):
			by_cat[cat]["collected"] = int(by_cat[cat]["collected"]) + 1
			total_col += 1
		if bool(ent.get("active", false)):
			by_cat[cat]["has_active"] = true
	return {
		"collected": total_col,
		"total": entries.size(),
		"by_category": by_cat,
	}
