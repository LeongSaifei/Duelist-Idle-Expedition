extends RefCounted
## Neighbor bonds, interactions and keepsake state.
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const Format = preload("res://scripts/services/save_format.gd")


static func register(registry: Dictionary) -> void:
	registry[&"neighbors"] = {"validate": validate_slice, "after": [&"camp_economy"]}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	# 营地邻里情谊（v10）：旧档省略时初始化为空记录，存在时按白名单校验形状。
	if source.has("npc_bonds"):
		var bonds_data := validate_bonds(source.get("npc_bonds", null), int(result.camp))
		if bonds_data.is_empty():
			return false
		result["npc_bonds"] = bonds_data
	else:
		var def_bonds := CampNpcs.default_state()
		var seeded_wt: Array = []
		for t in CampNpcs.UNLOCK_TIERS:
			if int(t) <= int(result.camp):
				seeded_wt.append(int(t))
		def_bonds["welcomed_tiers"] = seeded_wt
		result["npc_bonds"] = def_bonds
	return true


static func validate_bonds(source: Variant, camp_lvl := 1) -> Dictionary:
	if not source is Dictionary:
		return {}
	var entries_raw: Variant = source.get("entries", {})
	if not entries_raw is Dictionary or (entries_raw as Dictionary).size() > 64:
		return {}
	if not Format.whole(source.get("daily_tokens_day", 1), 1, 10000000):
		return {}
	if not Format.whole(source.get("daily_tokens_used", 0), 0, 100):
		return {}
	if not Format.whole(source.get("tea_spirit_day", 1), 1, 10000000):
		return {}
	if not Format.whole(source.get("tea_spirit_used", 0), 0, 100):
		return {}
	if not Format.whole(source.get("rumor_day", 1), 1, 10000000):
		return {}
	if not Format.whole(source.get("rumor_used", 0), 0, 100):
		return {}
	var entries := {}
	for key in entries_raw:
		if not key is String or not CampNpcs.is_known(String(key)) or not entries_raw[key] is Dictionary:
			return {}
		var row: Dictionary = entries_raw[key]
		if not row.get("met", false) is bool:
			return {}
		if not Format.whole(row.get("bond", 0), 0, 999999):
			return {}
		if not Format.whole(row.get("talks", 0), 0, 1000000) or not Format.whole(row.get("gifts", 0), 0, 1000000) or not Format.whole(row.get("stories", 0), 0, 1000000):
			return {}
		if not Format.whole(row.get("spoil_day", 0), 0, 10000000): return {}
		if not Format.whole(row.get("greet_day", 0), 0, 10000000) or not Format.whole(row.get("gift_day", 0), 0, 10000000) or not Format.whole(row.get("moment_day", 0), 0, 10000000):
			return {}
		if not Format.whole(row.get("play_day", 0), 0, 10000000) or not Format.whole(row.get("favor_day", 0), 0, 10000000):
			return {}
		if not Format.whole(row.get("venue_day", 0), 0, 10000000) or not Format.whole(row.get("wake_day", 0), 0, 10000000):
			return {}
		if not Format.whole(row.get("toast_day", 0), 0, 10000000) or not Format.whole(row.get("lesson_day", 0), 0, 10000000) or not Format.whole(row.get("rumor_day", 0), 0, 10000000):
			return {}
		if not Format.whole(row.get("romance", 0), 0, CampNpcs.Romance.MAX_ROMANCE):
			return {}
		if not Format.whole(row.get("date_day", 0), 0, 10000000) or not Format.whole(row.get("spouse_gift_day", 0), 0, 10000000) or not Format.whole(row.get("trinkets_given", 0), 0, 1000000):
			return {}
		if not Format.whole(row.get("stroll_day", 0), 0, 10000000) or not Format.whole(row.get("festival_day", 0), 0, 10000000):
			return {}
		if not Format.whole(row.get("birthday_day", 0), 0, 10000000):
			return {}
		if not Format.whole(row.get("story_stage", 0), 0, maxi(0, CampNpcs.Stories.story_act_count(String(key)))):
			return {}
		var flast: Variant = row.get("festival_last", "")
		if not flast is String or String(flast).length() > 24 or (not String(flast).is_empty() and not CampNpcs.Festivals.is_known_festival(String(flast))):
			return {}
		var mtag: Variant = row.get("moment_tag", "")
		if not mtag is String or String(mtag).length() > 32:
			return {}
		var vlast: Variant = row.get("venue_last", "")
		if not vlast is String or String(vlast).length() > 24:
			return {}
		var bond := int(row.get("bond", 0))
		entries[String(key)] = {
			"met": bool(row.get("met", false)) or bond > 0,
			"bond": bond,
			"talks": int(row.get("talks", 0)),
			"gifts": int(row.get("gifts", 0)),
			"stories": int(row.get("stories", 0)),
			"greet_day": int(row.get("greet_day", 0)),
			"spoil_day": int(row.get("spoil_day", 0)),
			"gift_day": int(row.get("gift_day", 0)),
			"moment_day": int(row.get("moment_day", 0)),
			"moment_tag": String(mtag),
			"play_day": int(row.get("play_day", 0)),
			"favor_day": int(row.get("favor_day", 0)),
			"venue_day": int(row.get("venue_day", 0)),
			"venue_last": String(vlast),
			"wake_day": int(row.get("wake_day", 0)),
			"toast_day": int(row.get("toast_day", 0)),
			"lesson_day": int(row.get("lesson_day", 0)),
			"rumor_day": int(row.get("rumor_day", 0)),
			"romance": int(row.get("romance", 0)) if CampNpcs.Romance.is_romanceable(String(key)) else 0,
			"date_day": int(row.get("date_day", 0)),
			"spouse_gift_day": int(row.get("spouse_gift_day", 0)),
			"trinkets_given": int(row.get("trinkets_given", 0)),
			"stroll_day": int(row.get("stroll_day", 0)),
			"festival_day": int(row.get("festival_day", 0)),
			"festival_last": String(flast),
			"birthday_day": int(row.get("birthday_day", 0)),
			"story_stage": int(row.get("story_stage", 0)),
		}
	if not Format.whole(source.get("tea_party_day", 0), 0, 10000000) or not Format.whole(source.get("tea_parties", 0), 0, 1000000) or not Format.whole(source.get("favors_done", 0), 0, 1000000) or not Format.whole(source.get("venue_visits", 0), 0, 1000000):
		return {}
	if not Format.whole(source.get("dilemma_day", 1), 1, 10000000) or not Format.whole(source.get("charm_day", 0), 0, 10000000):
		return {}
	var charm_npc_raw: Variant = source.get("charm_npc_id", "")
	if not charm_npc_raw is String:
		return {}
	var charm_npc := String(charm_npc_raw)
	if not charm_npc.is_empty() and not CampNpcs.is_known(charm_npc):
		return {}
	var dd_clean: Array = []
	var dd_raw: Variant = source.get("dilemmas_done", [])
	if not dd_raw is Array or (dd_raw as Array).size() > 16:
		return {}
	for pid in dd_raw:
		if not pid is String or not CampNpcs.is_known_pair(String(pid)):
			return {}
		if not dd_clean.has(String(pid)):
			dd_clean.append(String(pid))
	var sp_clean: Array = []
	var sp_raw: Variant = source.get("seen_pairs", [])
	if not sp_raw is Array or (sp_raw as Array).size() > 32:
		return {}
	for pid in sp_raw:
		if not pid is String or not CampNpcs.is_known_pair(String(pid)):
			return {}
		if not sp_clean.has(String(pid)):
			sp_clean.append(String(pid))
	var wt_clean: Array = []
	if source.has("welcomed_tiers"):
		var wt_raw: Variant = source.get("welcomed_tiers", [1])
		if not wt_raw is Array or (wt_raw as Array).size() > 8:
			return {}
		for tv in wt_raw:
			if not Format.whole(tv, 1, 100) or not (int(tv) in CampNpcs.UNLOCK_TIERS):
				return {}
			if not wt_clean.has(int(tv)):
				wt_clean.append(int(tv))
	else:
		for tv in CampNpcs.UNLOCK_TIERS:
			if int(tv) <= camp_lvl:
				wt_clean.append(int(tv))
	if not wt_clean.has(1):
		wt_clean.append(1)
	var ks_clean: Array = []
	var ks_raw: Variant = source.get("keepsakes", [])
	if not ks_raw is Array or (ks_raw as Array).size() > 64:
		return {}
	for kid in ks_raw:
		if not kid is String or not CampNpcs.Keepsakes.is_known(String(kid)):
			return {}
		if not ks_clean.has(String(kid)):
			ks_clean.append(String(kid))
	var eq_clean: Array = []
	var eq_raw: Variant = source.get("equipped_keepsakes", [])
	if not eq_raw is Array or (eq_raw as Array).size() > CampNpcs.Keepsakes.MAX_EQUIPPED:
		return {}
	for kid in eq_raw:
		if not kid is String or not ks_clean.has(String(kid)):
			return {}
		if not eq_clean.has(String(kid)):
			eq_clean.append(String(kid))
	if not Format.whole(source.get("news_day", 0), 0, 10000000):
		return {}
	var news_raw: Variant = source.get("news_kind", "")
	if not news_raw is String or (not String(news_raw).is_empty() and not CampNpcs.Lines.is_valid_news(String(news_raw))):
		return {}
	var sp_raw_id: Variant = source.get("spouse_id", "")
	if not sp_raw_id is String:
		return {}
	var sp_id := String(sp_raw_id)
	if not sp_id.is_empty() and not CampNpcs.Romance.is_romanceable(sp_id):
		return {}
	if not Format.whole(source.get("married_day", 0), 0, 10000000) or not Format.whole(source.get("divorce_day", 0), 0, 10000000):
		return {}
	if not Format.whole(source.get("romance_dates", 0), 0, 1000000) or not Format.whole(source.get("trinkets_received", 0), 0, 1000000):
		return {}
	if not Format.whole(source.get("festival_item_day", 0), 0, 10000000):
		return {}
	var fcel_clean: Array = []
	var fcel_raw: Variant = source.get("festivals_celebrated", [])
	if not fcel_raw is Array or (fcel_raw as Array).size() > 32:
		return {}
	for fid in fcel_raw:
		if not fid is String or not CampNpcs.Festivals.is_known_festival(String(fid)):
			return {}
		if not fcel_clean.has(String(fid)):
			fcel_clean.append(String(fid))
	var st_clean: Array = []
	var st_raw: Variant = source.get("strolled_npcs", [])
	if not st_raw is Array or (st_raw as Array).size() > 64:
		return {}
	for sid in st_raw:
		if not sid is String or not CampNpcs.is_known(String(sid)):
			return {}
		if not st_clean.has(String(sid)):
			st_clean.append(String(sid))
	return {
		"entries": entries,
		"daily_tokens_day": int(source.get("daily_tokens_day", 1)),
		"daily_tokens_used": int(source.get("daily_tokens_used", 0)),
		"tea_spirit_day": int(source.get("tea_spirit_day", 1)),
		"tea_spirit_used": int(source.get("tea_spirit_used", 0)),
		"rumor_day": int(source.get("rumor_day", 1)),
		"rumor_used": int(source.get("rumor_used", 0)),
		"dilemma_day": int(source.get("dilemma_day", 1)),
		"dilemmas_done": dd_clean,
		"seen_pairs": sp_clean,
		"charm_day": int(source.get("charm_day", 0)),
		"charm_npc_id": charm_npc,
		"tea_party_day": int(source.get("tea_party_day", 0)),
		"tea_parties": int(source.get("tea_parties", 0)),
		"favors_done": int(source.get("favors_done", 0)),
		"venue_visits": int(source.get("venue_visits", 0)),
		"welcomed_tiers": wt_clean,
		"keepsakes": ks_clean,
		"equipped_keepsakes": eq_clean,
		"news_day": int(source.get("news_day", 0)),
		"news_kind": String(news_raw),
		"spouse_id": sp_id,
		"married_day": int(source.get("married_day", 0)),
		"divorce_day": int(source.get("divorce_day", 0)),
		"romance_dates": int(source.get("romance_dates", 0)),
		"trinkets_received": int(source.get("trinkets_received", 0)),
		"festival_item_day": int(source.get("festival_item_day", 0)),
		"festivals_celebrated": fcel_clean,
		"strolled_npcs": st_clean,
	}
