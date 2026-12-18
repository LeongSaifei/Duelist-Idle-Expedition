extends RefCounted
## 营地邻里动作规格、消耗与交互面板投影目录（从 camp_npcs.gd 拆分，零场景树依赖）。
## 统一承载动作解锁、回礼倍率、场所/对酌/请教/趣闻/天时共赏规格、悬停消耗筹码、按钮文案与行囊赠礼排序。

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const Limits = preload("res://scripts/models/neighbors/camp_npc_daily_limits.gd")
const Ext = preload("res://scripts/models/neighbors/camp_npc_roster_ext.gd")
const Keepsakes = preload("res://scripts/models/neighbors/camp_npc_keepsakes.gd")
const Romance = preload("res://scripts/models/neighbors/camp_npc_romance.gd")
const Trinkets = preload("res://scripts/models/neighbors/camp_npc_trinkets.gd")
const Festivals = preload("res://scripts/models/neighbors/camp_npc_festivals.gd")
const Stories = preload("res://scripts/models/neighbors/camp_npc_stories.gd")

const TOAST_MIN_LEVEL := 1
const LESSON_MIN_LEVEL := 2
const CHARM_BOND_LEVEL := 3
const GENEROUS_LEVEL := 4
const GENEROUS_REWARD_MULT := 2
const GENEROUS_VERBS := ["venue", "play", "toast", "lesson", "moment", "stroll", "festival"]
const VENUE_BOND := 14
const RUMOR_GOLD_COST := 16
const TEA_PARTY_SPIRIT_COST := 2
const PLAY_DEFAULT_REWARD := {"gold": 10}
const TOAST_DEFAULT_REWARD := {"wood": 12}
const LESSON_DEFAULT_REWARD := {"gold": 18}
const PHENOMENON_MOMENT_REWARDS := {
	"aurora": {"iron": 1, "gold": 22},
	"afterglow": {"gold": 18, "wood": 12},
	"double_rainbow": {"gold": 22, "amber": 1},
}

static var VENUES: Dictionary = Catalog.table("camp_npcs", "venues", Catalog.EMPTY_DICTIONARY)
static var _toast_profiles: Dictionary = Catalog.table("camp_npcs", "toast_profiles", Catalog.EMPTY_DICTIONARY)
static var _lesson_profiles: Dictionary = Catalog.table("camp_npcs", "lesson_profiles", Catalog.EMPTY_DICTIONARY)
static var _venue_defaults: Dictionary = Catalog.table("camp_npcs", "venue_defaults", Catalog.EMPTY_DICTIONARY)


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


static func reward_mult_for(verb: String, bond_level: int) -> int:
	if bond_level >= GENEROUS_LEVEL and GENEROUS_VERBS.has(verb):
		return GENEROUS_REWARD_MULT
	return 1


static func scale_reward(reward: Dictionary, mult: int) -> Dictionary:
	var out := {}
	for k in reward:
		out[k] = int(reward[k]) * maxi(1, mult)
	return out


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
	return Catalog.neighbor(id).get("play", {})


static func favor_spec_of(id: String) -> Dictionary:
	return Catalog.neighbor(id).get("favor", {})


static func toast_spec_of(id: String) -> Dictionary:
	var entry := Catalog.neighbor(id)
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


static func lesson_spec_of(id: String) -> Dictionary:
	var entry := Catalog.neighbor(id)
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


static func rumor_spec_of(id: String) -> Dictionary:
	var entry := Catalog.neighbor(id)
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


static func venue_interaction_spec(id: String, venue_id: String) -> Dictionary:
	var v_meta: Dictionary = VENUES.get(venue_id, VENUES["courtyard"])
	var entry := Catalog.neighbor(id)
	var v_acts: Dictionary = entry.get("venue_acts", {})
	var spec: Dictionary = v_acts.get(venue_id, _venue_defaults.get(venue_id, {}))
	var bond_amt := int(v_meta.get("bond", VENUE_BOND))
	return {
		"venue_id": venue_id,
		"venue_label": Glossary.camp_venue_name(venue_id),
		"verb": String(spec.get("verb", v_meta.get("action", GameText.npc_interactions("camp_npcs.venue_interaction_spec")))),
		"badge": String(v_meta.get("badge", GameText.npc_interactions("camp_npcs.venue_interaction_spec_2"))),
		"bond": bond_amt,
		"line": String(spec.get("line", GameText.npc_dialogue("camp_npcs.venue_interaction_spec_3"))),
		"repeat": String(spec.get("repeat", GameText.npc_dialogue("camp_npcs.venue_interaction_spec_4"))),
		"reward": (spec.get("reward", {"gold": 16}) as Dictionary).duplicate(true),
	}


static func charm_spec_of(id: String) -> Dictionary:
	var entry := Catalog.neighbor(id)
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


static func active_moment_for(id: String, env := {}) -> Dictionary:
	var entry := Catalog.neighbor(id)
	if entry.is_empty():
		return {}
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
	var moments: Dictionary = entry.get("moments", {})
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
			"aurora":
				return {"key": "aurora", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_aurora"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_aurora"), "ema_variant": "meteors", "reward": (PHENOMENON_MOMENT_REWARDS["aurora"] as Dictionary).duplicate(true)}
			"afterglow":
				return {"key": "afterglow", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_afterglow"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_afterglow"), "ema_variant": "rainbow", "reward": (PHENOMENON_MOMENT_REWARDS["afterglow"] as Dictionary).duplicate(true)}
			"double_rainbow":
				return {"key": "double_rainbow", "label": GameText.npc_interactions("camp_npcs.active_moment_for.label_double_rainbow"), "line": GameText.npc_dialogue("camp_npcs.active_moment_for.line_double_rainbow"), "ema_variant": "rainbow", "reward": (PHENOMENON_MOMENT_REWARDS["double_rainbow"] as Dictionary).duplicate(true)}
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
	elif PHENOMENON_MOMENT_REWARDS.has(moment_tag):
		return (PHENOMENON_MOMENT_REWARDS[moment_tag] as Dictionary).duplicate(true)
	return (Catalog.neighbor(id).get("moment_reward", {"gold": 14}) as Dictionary).duplicate(true)


static func curated_extra_verbs(id: String, has_favor: bool, has_moment: bool, max_extras := 2, bond_level := 5) -> Array[String]:
	var out: Array[String] = []
	if has_moment and out.size() < max_extras:
		out.append("moment")
	if has_favor and out.size() < max_extras:
		out.append("favor")
	var entry := Catalog.neighbor(id)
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


static func action_cost_items(id: String, verb: String, snap: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var tea_rem := int(npcs_data.get("tea_spirit_remaining", Limits.TEA_SPIRIT_MAX))
	var by_id: Dictionary = npcs_data.get("by_id", {})
	var info: Dictionary = by_id.get(id, {})
	var entry := Catalog.neighbor(id)
	match verb:
		"codex", "keepsake", "wake", "festival", "marry", "spouse_gift", "divorce", "birthday", "story":
			return out
		"tea_party":
			if bool(npcs_data.get("tea_party_done", false)):
				return out
			var tp_wood := int(npcs_data.get("tea_party_cost", Limits.TEA_PARTY_WOOD_COST))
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
			if bool(info.get("rumor_done_today", false)) or int(npcs_data.get("rumors_remaining", Limits.RUMOR_DAILY_CAP)) <= 0:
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
	return out


static func _personalized_toast_caption(id: String, is_pet: bool, arch: String, grp: String) -> String:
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


static func _personalized_rumor_caption(id: String, is_pet: bool, arch: String, grp: String) -> String:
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


static func action_plain_ui(id: String, verb: String, snap: Dictionary, venue_id := "veranda", env := {}) -> Dictionary:
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var info: Dictionary = (npcs_data.get("by_id", {}) as Dictionary).get(id, {})
	var entry := Catalog.neighbor(id)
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
			return {"caption": "送礼小物", "detail": GameText.npc_interactions("spoil.menu")}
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
			var cap := _personalized_toast_caption(id, is_pet, arch, grp)
			return _roll_reward_preview(cap, cap, toast_spec_of(id), "toast", int(info.get("bond_level", 0)), TOAST_DEFAULT_REWARD)
		"lesson":
			var lspec := lesson_spec_of(id)
			var lname := String(info.get("lesson_label", lspec.get("label", GameText.npc_interactions("camp_npcs.action_plain_ui.lesson.lname"))))
			if bool(info.get("lesson_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.lesson.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.lesson.detail")}
			return _roll_reward_preview(lname, lname, lspec, "lesson", int(info.get("bond_level", 0)), LESSON_DEFAULT_REWARD)
		"rumor":
			var rem := int(npcs_data.get("rumors_remaining", Limits.RUMOR_DAILY_CAP))
			if rem <= 0:
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.detail")}
			if bool(info.get("rumor_done_today", false)):
				return {"caption": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.caption"), "detail": GameText.npc_interactions("camp_npcs.action_plain_ui.rumor.detail_2")}
			var rcap := _personalized_rumor_caption(id, is_pet, arch, grp)
			return {
				"caption": rcap,
				"detail": GameText.npc_interactions("rumor.remaining.detail", {"remaining": rem}),
			}
		"date":
			var sc := Romance.date_scenario_for(id)
			var dtitle := String(sc.get("title", "相约小叙"))
			if bool(info.get("date_done_today", false)):
				return {"caption": "今日已叙", "detail": "今日已相约小叙，明日再来共叙心意"}
			return {"caption": dtitle, "detail": "与%s相约小叙，三选一回应拉近距离" % String(entry.get("name", ""))}
		"marry":
			return {"caption": "系红线成婚", "detail": "消耗 1 枚同心红线结，举办营地祝言结为伴侣"}
		"spouse_gift":
			if not bool(info.get("spouse_gift_ready", false)):
				return {"caption": "今日已领", "detail": "今日伴侣手作已收下，明日再来"}
			return {"caption": "领伴侣手作", "detail": "免费领取伴侣清晨备好的暖心手作与小物"}
		"divorce":
			return {"caption": "和平解缘", "detail": "归还红线解除伴侣关系，情谊保留无惩罚"}
		"birthday":
			if bool(info.get("birthday_done_today", false)):
				return {"caption": "已祝生辰", "detail": "今日已向%s道过生辰贺喜" % String(entry.get("name", ""))}
			return {
				"caption": "祝生辰安康",
				"detail": CopyFormat.join_meta(["生辰专属", "0茶兴", "必得邻里小物与贺礼"]),
				"reward_amounts": {"gold": 48},
			}
		"story":
			var stage := int(info.get("story_stage", 0))
			var total := int(info.get("story_total", 0))
			var arc_title := String(info.get("story_arc_title", "心事小传"))
			if total > 0 and stage >= total:
				return {"caption": "小传已毕", "detail": "%s全部章节已载入营地志" % CopyFormat.quote(arc_title)}
			return {
				"caption": "小传第%d幕" % (stage + 1),
				"detail": CopyFormat.join_meta([arc_title, "0茶兴", "倾听往事抉择心意"]),
			}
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


static func spoil_value(id: String, group: String) -> Dictionary:
	var kind := id.get_slice("_", 0)
	var preferred := "resident"
	var points := 6
	match kind:
		"trace":
			preferred = "pet"
			points = 2
		"spoil": preferred = "artisan"
		"relic", "rumor", "treasure":
			preferred = "elder"
			points = 16 if kind == "treasure" else 10
		"souvenir": points = 10
	return {"favorite": group == preferred, "gain": points * (2 if group == preferred else 1)}

static func owned_bag_gifts(snap: Dictionary, npc_id: String, env := {}) -> Array[Dictionary]:
	var fest_hits: Array[Dictionary] = []
	var favs: Array[Dictionary] = []
	var fest_others: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var bag: Dictionary = snap.get("bag", {})
	var occ_now := active_festival_id(env, snap)
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var cur_day := int(npcs_data.get("day", 1))
	var forage_data: Dictionary = snap.get("camp_forage", {}) if snap.get("camp_forage") is Dictionary else {}
	var gifted_map: Dictionary = forage_data.get("fish_gifted_day", {}) if forage_data.get("fish_gifted_day") is Dictionary else {}
	var fish_gifted_today := int(gifted_map.get(npc_id, 0)) == cur_day
	var is_bday := Stories.is_birthday(npc_id, cur_day)
	for s_raw in bag.get("slots", []):
		if not (s_raw is Dictionary):
			continue
		var skind := String(s_raw.get("kind", ""))
		var qty := int(s_raw.get("qty", 0))
		if qty <= 0:
			continue
		if skind == "fish":
			if fish_gifted_today or bool(s_raw.get("locked", false)) or bool(s_raw.get("is_coffer", false)):
				continue
			var frar := String(s_raw.get("rarity", "common"))
			var ftag := "★珍鱼" if frar in ["rare", "epic", "legendary"] else "鲜鱼"
			var frow := (s_raw as Dictionary).duplicate()
			frow["id"] = "fish:" + String(s_raw.get("id", ""))
			var fbase := "%s ×%d" % [String(frow.get("name", "")), qty]
			frow["gift_tag"] = ftag
			frow["menu_label"] = CopyFormat.meta(fbase, ftag)
			if frar in ["rare", "epic", "legendary"]:
				favs.append(frow)
			else:
				others.append(frow)
			continue
		if skind != "item":
			continue
		var uk := String(s_raw.get("use_kind", ""))
		if s_raw.get("category") == "spoils":
			var info: Dictionary = npcs_data.get("by_id", {}).get(npc_id, {})
			if qty <= 1 or s_raw.get("locked", false) or s_raw.get("displayed", false): continue
			if info.get("spoil_today", false) or info.get("bond_max", false) or not info.get("unlocked", false): continue
			var value := spoil_value(s_raw.id, info.get("group", ""))
			var label := GameText.npc_interactions("spoil.favorite") % mini(value.gain, 300 - int(info.get("bond", 0))) if value.favorite else GameText.npc_interactions("spoil.normal")
			var spoil: Dictionary = s_raw.duplicate()
			spoil.menu_label = CopyFormat.meta("%s ×%d" % [spoil.name, qty], label)
			spoil.gift_tag = label
			if value.favorite: favs.append(spoil)
			else: others.append(spoil)
			continue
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
		elif is_bday:
			tag = "★生辰"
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
