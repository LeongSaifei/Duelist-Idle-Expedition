extends RefCounted
## 邻里“闲趣小物”掉落、转赠反馈与商铺铃子点评引擎（54 件：36 位邻里专属签名小物 + 6 件可陈设稀有珍品 + 12 件节庆限定小物）。
## 纯数据规则模块，零场景树依赖，不循环引用 CampNpcs / BagShop。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Romance = preload("res://scripts/models/camp_npc_romance.gd")

const RARE_TRINKET_IDS: Array[String] = [
	"trinket_rare_windbell",
	"trinket_rare_moonorb",
	"trinket_rare_miniforge",
	"trinket_rare_koicarp",
	"trinket_rare_starjar",
	"trinket_rare_kaleido",
]

static var _by_id: Dictionary = {}
static var _by_giver: Dictionary = {}
static var _by_festival: Dictionary = {}
static var _list: Array[Dictionary] = []
static var _indexed := false


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_indexed = false
	_by_id.clear()
	_by_giver.clear()
	_by_festival.clear()
	_list.clear()


static func _ensure_index() -> void:
	if _indexed:
		return
	_indexed = true
	_by_id.clear()
	_by_giver.clear()
	_by_festival.clear()
	_list.clear()
	for entry: Dictionary in Catalog.table("bag_shop", "items", Catalog.EMPTY_ARRAY):
		if String(entry.get("category", "")) == "trinkets":
			var iid := String(entry.id)
			_by_id[iid] = entry
			_list.append(entry)
			var giver := String(entry.get("giver_npc", ""))
			if not giver.is_empty():
				_by_giver[giver] = iid
			var fest := String(entry.get("festival_id", ""))
			if not fest.is_empty():
				_by_festival[fest] = iid


static func item_def(item_id: String) -> Dictionary:
	_ensure_index()
	return _by_id.get(item_id, {})


static func is_trinket_id(item_id: String) -> bool:
	_ensure_index()
	return _by_id.has(item_id)


static func is_festival_item(item_id: String) -> bool:
	return not String(item_def(item_id).get("festival_id", "")).is_empty()


static func festival_item_for(occasion_id: String) -> String:
	_ensure_index()
	return String(_by_festival.get(occasion_id, ""))


static func festival_item_count() -> int:
	_ensure_index()
	return _by_festival.size()


static func trinket_defs() -> Array[Dictionary]:
	_ensure_index()
	return _list


static func signature_id_for(npc_id: String) -> String:
	_ensure_index()
	return String(_by_giver.get(npc_id, ""))


static func signature_def_for(npc_id: String) -> Dictionary:
	var sid := signature_id_for(npc_id)
	return item_def(sid) if not sid.is_empty() else {}


static func osuzu_note_for(item_id: String) -> String:
	return String(item_def(item_id).get("osuzu_note", ""))


static func _inv_qty(state: Dictionary, item_id: String) -> int:
	var inv: Variant = state.get("inventory", {})
	if inv is Dictionary and (inv as Dictionary).get("items") is Dictionary:
		return maxi(0, int(((inv as Dictionary)["items"] as Dictionary).get(item_id, 0)))
	return 0


static func discovered_count(state: Dictionary) -> int:
	_ensure_index()
	var inv: Dictionary = state.get("inventory", {}) if state.get("inventory") is Dictionary else {}
	var disc: Array = inv.get("discovered", []) if inv.get("discovered") is Array else []
	var count := 0
	for entry: Dictionary in _list:
		var tid := String(entry.id)
		if disc.has(tid) or _inv_qty(state, tid) > 0:
			count += 1
	return count


static func total_count() -> int:
	_ensure_index()
	return _list.size()


## 每次有效邻里互动检定顺手塞给玩家的小玩意：
## - 首得保底：该邻里专属签名小物尚未获得过时，在 play / favor / venue / moment / toast / lesson / date / spouse_gift 或第 2 次互动起必掉；
## - 常规掉落：约 42% 概率（Lv.4 莫逆起 54%）塞出签名小物，另有 14%（Lv.4 起 18%，伴侣手作 32%）惊喜塞出 6 件稀有珍品之一。
static func roll_interaction_drop(state: Dictionary, npc_id: String, verb: String, day: int,
		bond_level: int, prior_interactions: int) -> String:
	if verb in ["wake", "keepsake", "rumor", "marry", "divorce", "festival"]:
		return ""
	var sig_id := signature_id_for(npc_id)
	if sig_id.is_empty():
		return ""
	var inv: Dictionary = state.get("inventory", {}) if state.get("inventory") is Dictionary else {}
	var disc: Array = inv.get("discovered", []) if inv.get("discovered") is Array else []
	var already_known := disc.has(sig_id) or _inv_qty(state, sig_id) > 0
	if not already_known:
		if verb in ["play", "favor", "venue", "moment", "toast", "lesson", "stroll", "date", "spouse_gift"] or prior_interactions >= 1:
			return sig_id
	var seed_v := absi(npc_id.hash() * 31 + verb.hash() * 17 + day * 53 + prior_interactions * 19 + bond_level * 7)
	var rare_pct := 18 if bond_level >= 4 else 14
	if verb == "spouse_gift":
		rare_pct = 32
	elif verb == "stroll":
		rare_pct += 6
	if posmod(seed_v, 100) < rare_pct:
		return RARE_TRINKET_IDS[posmod(seed_v / 100, RARE_TRINKET_IDS.size())]
	var sig_pct := 54 if bond_level >= 4 else 42
	if verb in ["play", "favor", "stroll", "date", "spouse_gift"]:
		sig_pct += 16
	if posmod(seed_v / 7, 100) < sig_pct:
		return sig_id
	return ""


## 转赠闲趣小物 / 节日专属物品给任意邻里的跨角色个性化反馈：
## - "festival_match"：节庆当期赠送对应节日物品或赠予该节日合拍邻里 → 节庆盛喜（情谊 +42，适龄 Lv.3+ 心动 +18）
## - "self"：还给原作者自己 → 啼笑皆非（情谊 +8）
## - "favorite"：送给最合拍的收礼人 → 专属惊喜吐槽（情谊 +28，适龄且 Lv.3+ 额外暧昧 +12）
## - "regular"：送给其他邻里 → 依性格点评（普通 +14 / 节日 +26，适龄且 Lv.3+ 额外暧昧 +5..10）
static func evaluate_regift(state: Dictionary, item_id: String, target_npc_id: String, active_occasion := "") -> Dictionary:
	var def := item_def(item_id)
	var target := Catalog.neighbor(target_npc_id)
	if def.is_empty() or target.is_empty():
		return {"ok": false}
	var giver_id := String(def.get("giver_npc", ""))
	var fav_id := String(def.get("fav_recipient", ""))
	var fest_id := String(def.get("festival_id", ""))
	var item_name := String(def.get("name", item_id))
	var giver_name := String(Catalog.neighbor(giver_id).get("name", "邻里")) if not giver_id.is_empty() else "佳节"
	var bond_lv := Romance._bond_level_of(state, target_npc_id)
	var can_rom := Romance.is_romanceable(target_npc_id) and bond_lv >= Romance.UNLOCK_BOND_LEVEL

	if not fest_id.is_empty():
		var in_fest := not active_occasion.is_empty() and active_occasion == fest_id
		var is_fav := not fav_id.is_empty() and target_npc_id == fav_id
		if in_fest or is_fav:
			return {
				"ok": true,
				"relation": "festival_match",
				"bond_gain": 42,
				"romance_gain": 18 if can_rom else 0,
				"line": _festival_gift_reaction(target, item_name, in_fest),
			}
		return {
			"ok": true,
			"relation": "festival_regular",
			"bond_gain": 26,
			"romance_gain": 10 if can_rom else 0,
			"line": _festival_gift_reaction(target, item_name, false),
		}

	if not giver_id.is_empty() and target_npc_id == giver_id:
		return {
			"ok": true,
			"relation": "self",
			"bond_gain": 8,
			"romance_gain": 2 if can_rom else 0,
			"line": _self_reaction(target, item_name),
		}
	if not fav_id.is_empty() and target_npc_id == fav_id:
		return {
			"ok": true,
			"relation": "favorite",
			"bond_gain": 28,
			"romance_gain": 12 if can_rom else 0,
			"line": _favorite_reaction(target_npc_id, item_name, giver_name),
		}
	var rare_bonus := 8 if String(def.get("rarity", "common")) in ["rare", "epic"] else 0
	var rom_gain := (8 if rare_bonus > 0 else 5) if can_rom else 0
	return {
		"ok": true,
		"relation": "regular",
		"bond_gain": 14 + rare_bonus,
		"romance_gain": rom_gain,
		"line": _regular_reaction(target, item_name, giver_name),
	}


static func _festival_gift_reaction(target: Dictionary, item_name: String, in_festival: bool) -> String:
	var tid := String(target.get("id", ""))
	var arch := String(target.get("archetype", "man"))
	var grp := String(target.get("group", "resident"))
	if arch == "pet_cat":
		return "喵呜！围着节日礼物“%s”蹭个不停，尾巴高高翘起打起大呼噜！" % item_name
	if arch == "pet_dog":
		return "汪汪！收到“%s”兴奋得原地打转，湿漉漉的鼻尖一个劲儿顶你掌心！" % item_name
	if tid in ["monk_genkai", "wandering_monk_ku"]:
		return "善哉！良辰佳节得赠“%s”，贫僧铭记这份诚心福缘。" % item_name
	if tid in ["blacksmith_genzo", "sparrer_kenji", "watchman_tetsuzo", "guard_toranosuke"]:
		return "……佳节还惦记着我？这“%s”极好，我收下了。" % item_name
	if tid == "noble_lady_fuji":
		return "哎呀，这件节庆珍礼“%s”甚合心意，今夜佳节因君更添光彩呢。" % item_name
	if arch == "child":
		return "哇塞！过节竟然能收到“%s”！团长是全天下最棒的大好人！" % item_name
	if grp == "elder":
		return "哈哈，逢节得此“%s”雅礼，老夫今儿心里比喝了陈酿还暖和！" % item_name
	if in_festival:
		return "正逢佳节收到“%s”，太应景啦！今天这节过得真叫人难忘！" % item_name
	return "居然把限定的“%s”送给我？太珍贵啦，我要好好珍藏在案头！" % item_name


static func _self_reaction(target: Dictionary, item_name: String) -> String:
	var tid := String(target.get("id", ""))
	var arch := String(target.get("archetype", "man"))
	var grp := String(target.get("group", "resident"))
	if arch == "pet_cat":
		return "喵？把“%s”闻了两下，又拿爪子推回你靴边，歪头直瞅你！" % item_name
	if arch == "pet_dog":
		return "汪呜？叼起自己的“%s”绕脚转一圈，欢快地放回你掌心！" % item_name
	if tid in ["monk_genkai", "wandering_monk_ku"]:
		return "阿弥陀佛，这“%s”绕了一圈又归贫僧掌中，倒真是有缘。" % item_name
	if tid in ["blacksmith_genzo", "sparrer_kenji", "watchman_tetsuzo", "guard_toranosuke"]:
		return "……这“%s”不是我给你的？行，替你收着。" % item_name
	if tid == "noble_lady_fuji":
		return "呵呵，这枚“%s”原是妾身相赠，物归原主倒添了一桩雅谈。" % item_name
	if arch == "child":
		return "咦！“%s”怎么又飞回我手里啦？团长是想跟我换着玩嘛！" % item_name
	if grp == "elder":
		return "哈哈，这“%s”转了一圈又回到老夫手里，真是兜兜转转皆成趣！" % item_name
	return "咦，这“%s”不是我前阵子塞给你的嘛？绕一圈又回我手里啦！" % item_name


static func _favorite_reaction(target_id: String, item_name: String, giver_name: String) -> String:
	match target_id:
		"innkeeper_osuzu":
			return "好家伙！%s藏着的“%s”居然被你找回来了，今儿记你一大功！" % [giver_name, item_name]
		"blacksmith_genzo":
			return "嗯……%s这件“%s”倒有几分意思。放炉边了。" % [giver_name, item_name]
		"pet_mikan":
			return "喵呜！一把抱住“%s”蹭个不停，呼噜声震天响！" % item_name
		"pet_kohaku":
			return "汪汪！叼着“%s”绕院子狂奔三圈，尾巴摇成小风车！" % item_name
		"forge_hand_shinta", "bellows_boy_toru":
			return "哇！是%s的“%s”！我一直想收藏一件呢，太谢你啦！" % [giver_name, item_name]
		"shrine_kaede", "lantern_ayane":
			return "竟是%s的“%s”……雅致极了，我要好好摆在廊下窗台边！" % [giver_name, item_name]
		"tea_maiden_hotaru":
			return "呀，这“%s”配我新焙的花茶正相得益彰，谢谢你想着我！" % item_name
		"monk_genkai", "wandering_monk_ku":
			return "善哉，%s这件“%s”颇具禅意，贫僧欢喜收下了。" % [giver_name, item_name]
		"noble_lady_fuji":
			return "真雅致呀，%s的“%s”最合我案头景致，有劳君挂心呢。" % [giver_name, item_name]
		"storyteller_soan", "tea_elder_moku", "arena_master_gan":
			return "妙哉！%s这件“%s”极合老夫心意，今日定要好好赏玩一番！" % [giver_name, item_name]
		"sparrer_kenji", "watchman_tetsuzo", "guard_toranosuke", "banner_man_kage":
			return "好物。%s的“%s”正合用，多谢团长。" % [giver_name, item_name]
		"herb_grandma_sae", "herbalist_chizuru":
			return "哎呀，%s做的“%s”气味真妙，我可得收进药箱细细瞧瞧！" % [giver_name, item_name]
		"neighbor_oharu", "leaf_woman_akine", "market_woman_kayo":
			return "哎呀太巧啦，%s这件“%s”我一眼就相中了，多谢团长疼人！" % [giver_name, item_name]
		"child_komame", "child_koume", "story_child_kanta", "snow_child_yuki", "arena_kid_ryota", "festival_child_maru":
			return "哇塞！%s的“%s”居然归我啦！这是今天最棒的宝藏！" % [giver_name, item_name]
		_:
			return "哈哈，正合我心意！%s这件“%s”比金子还逗趣，我好好收着！" % [giver_name, item_name]


static func _regular_reaction(target: Dictionary, item_name: String, giver_name: String) -> String:
	var tid := String(target.get("id", ""))
	var arch := String(target.get("archetype", "man"))
	var grp := String(target.get("group", "resident"))
	if arch == "pet_cat":
		return "喵呜～拿肉垫拨弄两下“%s”，心满意足地收进暖窝里！" % item_name
	if arch == "pet_dog":
		return "汪！嗅了嗅“%s”，歪头舔舔你的手背，摇着尾巴藏进窝边！" % item_name
	if tid in ["monk_genkai", "wandering_monk_ku"]:
		return "阿弥陀佛，%s这件“%s”颇见人间烟火气，贫僧收下了。" % [giver_name, item_name]
	if tid in ["blacksmith_genzo", "sparrer_kenji", "watchman_tetsuzo", "guard_toranosuke"]:
		return "……“%s”？倒也顺眼。谢了。" % item_name
	if tid == "noble_lady_fuji":
		return "呵呵，“%s”小巧别致，贵营风物果然处处有趣呢。" % item_name
	if arch == "child":
		return "嘿嘿，“%s”看着真好玩！我要摆在床头当宝贝！" % item_name
	if grp == "elder":
		return "呵呵，%s的小玩意“%s”颇有生活气，老夫收下添个雅趣。" % [giver_name, item_name]
	if grp == "artisan":
		return "这“%s”虽小，做工倒挺逗趣，搁案头看个乐子不错！" % item_name
	return "居然送我“%s”？这小玩意真有意思，谢谢你记挂着我！" % item_name
