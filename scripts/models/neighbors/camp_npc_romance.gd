extends RefCounted
## 营地邻里暧昧值（心动 0..100）、多选约会分支小事件、营地和风祝言成婚与伴侣双人羁绊引擎。
## 严格限定成年适龄邻里（自动排除孩童、宠物、长者与出家僧侣）；单伴侣制，支持随时和平解除。
## 对白与情境文案统一外置至 data/camp_npc_stories.json，纯数据规则模块，零场景树依赖。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Limits = preload("res://scripts/models/neighbors/camp_npc_daily_limits.gd")
const Keepsakes = preload("res://scripts/models/neighbors/camp_npc_keepsakes.gd")

const BOND_THRESHOLDS := [0, 20, 50, 100, 180, 300]
const UNLOCK_BOND_LEVEL := 3
const MARRY_BOND_LEVEL := 4
const MAX_ROMANCE := 100
const MARRY_ITEM_ID := "red_string_knot"
const DIVORCE_ROMANCE_RESET := 45

const ROMANCE_THRESHOLDS := [0, 25, 55, 90]
const ROMANCE_TITLES := ["微澜", "倾心", "眷恋", "意定"]

## 21 位成年适龄可结缘邻里（按伴侣羁绊流派分组：craft 工匠武艺 / merchant 商旅居民 / grace 风雅茶药）
const ROMANCE_ARCHETYPES := {
	"innkeeper_osuzu": "merchant",
	"watchman_tetsuzo": "merchant",
	"steward_kurobe": "merchant",
	"well_goro": "merchant",
	"neighbor_oharu": "merchant",
	"snow_worker_yohei": "merchant",
	"leaf_woman_akine": "merchant",
	"market_woman_kayo": "merchant",
	"blacksmith_genzo": "craft",
	"drummer_raizo": "craft",
	"carpenter_tatsukichi": "craft",
	"forge_hand_shinta": "craft",
	"sparrer_kenji": "craft",
	"taiko_master_jin": "craft",
	"guard_toranosuke": "craft",
	"banner_man_kage": "craft",
	"shrine_kaede": "grace",
	"tea_maiden_hotaru": "grace",
	"herbalist_chizuru": "grace",
	"lantern_ayane": "grace",
	"noble_lady_fuji": "grace",
}

const ARCHETYPE_BONUSES := {
	"merchant": {
		"title": "烟火同心",
		"camp_prod": 0.12,
		"shop_buy_disc": 0.05,
		"shop_sell_bonus": 0.06,
		"expedition_loot": 0.10,
	},
	"craft": {
		"title": "淬火并肩",
		"forge_discount": 0.08,
		"mat_prod": 0.12,
		"combat_atk": 0.06,
		"combat_def": 0.06,
	},
	"grace": {
		"title": "风雅长伴",
		"expedition_loot": 0.12,
		"curio_drop": 0.18,
		"metal_speed": 0.12,
		"combat_hp": 0.06,
		"combat_spd": 0.05,
	},
}

static var DATE_SCENARIOS: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "romance_dates", Catalog.EMPTY_DICTIONARY)

static var WEDDING_VOWS: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "wedding_vows", Catalog.EMPTY_DICTIONARY)

static var SPOUSE_WHISPERS_BY_ID: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "spouse_whispers_by_id", Catalog.EMPTY_DICTIONARY)

static var SPOUSE_WHISPERS: Array:
	get:
		return Catalog.table("camp_npc_stories", "spouse_whispers_default", Catalog.EMPTY_ARRAY)

const DEFAULT_DATE_TEMPLATES := {
	"merchant": {
		"title": "灯下小叙",
		"prompt": "收摊后的廊灯暖黄，对方递来一杯热甜茶，笑着问今晚想聊聊什么。",
		"choices": ["聊营地未来的烟火愿景", "夸对方今天格外精神", "只谈明日物资账目"],
		"best": 0, "warm": 1,
		"replies": [
			"听你描绘未来的营地，我觉得每一天都有奔头啦。",
			"哎呀，被你这样夸，脸都有点发烫了。",
			"哈哈，真是个操心的团长，先喝口热茶歇会儿吧。",
		],
	},
	"craft": {
		"title": "收工对坐",
		"prompt": "忙碌一日后靠在檐柱旁吹晚风，对方递来一碗清凉麦茶，神色难得放松。",
		"choices": ["赞叹对方的匠艺与担当", "静静并肩吹晚风不说话", "催问明天的活计进度"],
		"best": 0, "warm": 1,
		"replies": [
			"哈哈，能被你记在心上，这身本事便没白练！",
			"……这样安安静静歇会儿，挺舒服的。",
			"放宽心，明天误不了事，今晚先歇着。",
		],
	},
	"grace": {
		"title": "花荫煮茶",
		"prompt": "清风送来淡淡茶香与花影，对方执盏微笑，邀你共赏今夜月色。",
		"choices": ["轻声道有你相伴月色更美", "细品茶香称赞手艺清雅", "问起明天营地行程安排"],
		"best": 0, "warm": 1,
		"replies": [
			"此言动人……愿这清辉常照你我眉间。",
			"能遇懂茶知味之人，实在难得。",
			"明日之事明日再议，且先饮尽这一盏清茶吧。",
		],
	},
}


static func is_romanceable(npc_id: String) -> bool:
	return ROMANCE_ARCHETYPES.has(npc_id)


static func archetype_of(npc_id: String) -> String:
	return String(ROMANCE_ARCHETYPES.get(npc_id, ""))


static func _bond_level_of(state: Dictionary, npc_id: String) -> int:
	var raw: Variant = (state.get("npc_bonds", {}) as Dictionary).get("entries", {}).get(npc_id, {})
	var pts := int((raw as Dictionary).get("bond", 0)) if raw is Dictionary else 0
	var lvl := 0
	for i in range(1, BOND_THRESHOLDS.size()):
		if pts >= int(BOND_THRESHOLDS[i]):
			lvl = i
	return lvl


static func _row_of(state: Dictionary, npc_id: String) -> Dictionary:
	var entries: Variant = (state.get("npc_bonds", {}) as Dictionary).get("entries", {})
	if entries is Dictionary and (entries as Dictionary).get(npc_id) is Dictionary:
		return (entries as Dictionary)[npc_id]
	return {}


static func _tea_remaining(state: Dictionary, day: int) -> int:
	var block: Dictionary = state.get("npc_bonds", {}) if state.get("npc_bonds") is Dictionary else {}
	var tmax := Limits.tea_max(Keepsakes.total_bonuses(state))
	var tused := Limits.tea_used(block, maxi(1, day), tmax)
	return maxi(0, tmax - tused)


static func _inv_qty(state: Dictionary, item_id: String) -> int:
	var inv: Variant = state.get("inventory", {})
	if inv is Dictionary and (inv as Dictionary).get("items") is Dictionary:
		return maxi(0, int(((inv as Dictionary)["items"] as Dictionary).get(item_id, 0)))
	return 0


static func romance_value(state: Dictionary, npc_id: String) -> int:
	if not is_romanceable(npc_id):
		return 0
	return clampi(int(_row_of(state, npc_id).get("romance", 0)), 0, MAX_ROMANCE)


static func romance_tier(val: int) -> int:
	var tier := 0
	for i in range(1, ROMANCE_THRESHOLDS.size()):
		if val >= int(ROMANCE_THRESHOLDS[i]):
			tier = i
	return tier


static func romance_title(val: int, is_spouse := false) -> String:
	if is_spouse:
		return "伴侣"
	return String(ROMANCE_TITLES[clampi(romance_tier(val), 0, ROMANCE_TITLES.size() - 1)])


static func spouse_id(state: Dictionary) -> String:
	var block: Dictionary = state.get("npc_bonds", {}) if state.get("npc_bonds") is Dictionary else {}
	var sid := String(block.get("spouse_id", ""))
	return sid if is_romanceable(sid) else ""


static func is_spouse(state: Dictionary, npc_id: String) -> bool:
	return not npc_id.is_empty() and spouse_id(state) == npc_id


static func can_date(state: Dictionary, npc_id: String, day: int) -> Dictionary:
	if not is_romanceable(npc_id):
		return {"ok": false, "code": &"npc.romance_ineligible"}
	if _bond_level_of(state, npc_id) < UNLOCK_BOND_LEVEL:
		return {"ok": false, "code": &"npc.romance_bond"}
	if int(_row_of(state, npc_id).get("date_day", 0)) == day:
		return {"ok": false, "code": &"npc.date_used"}
	if _tea_remaining(state, day) < 1:
		return {"ok": false, "code": &"npc.tea_exhausted"}
	return {"ok": true}


static func can_marry(state: Dictionary, npc_id: String) -> Dictionary:
	if not is_romanceable(npc_id):
		return {"ok": false, "code": &"npc.romance_ineligible"}
	var cur_spouse := spouse_id(state)
	if not cur_spouse.is_empty():
		return {"ok": false, "code": &"npc.marry_already_married"}
	if _bond_level_of(state, npc_id) < MARRY_BOND_LEVEL:
		return {"ok": false, "code": &"npc.marry_bond"}
	if romance_value(state, npc_id) < MAX_ROMANCE:
		return {"ok": false, "code": &"npc.marry_romance"}
	if _inv_qty(state, MARRY_ITEM_ID) < 1:
		return {"ok": false, "code": &"npc.marry_knot_missing"}
	return {"ok": true}


static func can_claim_spouse_gift(state: Dictionary, npc_id: String, day: int) -> Dictionary:
	if not is_spouse(state, npc_id):
		return {"ok": false, "code": &"npc.spouse_gift_not_spouse"}
	if int(_row_of(state, npc_id).get("spouse_gift_day", 0)) == day:
		return {"ok": false, "code": &"npc.spouse_gift_used"}
	return {"ok": true}


static func date_scenario_for(npc_id: String) -> Dictionary:
	if DATE_SCENARIOS.has(npc_id):
		return DATE_SCENARIOS[npc_id]
	var arch := archetype_of(npc_id)
	return DEFAULT_DATE_TEMPLATES.get(arch, DEFAULT_DATE_TEMPLATES["merchant"])


static func resolve_date_choice(npc_id: String, choice_idx: int) -> Dictionary:
	var sc := date_scenario_for(npc_id)
	var choices: Array = sc.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false}
	var best_i := int(sc.get("best", 0))
	var warm_i := int(sc.get("warm", 1))
	var replies: Array = sc.get("replies", [])
	var line := String(replies[choice_idx]) if choice_idx < replies.size() else "今夜月色真美。"
	if choice_idx == best_i:
		return {"ok": true, "grade": "best", "romance_gain": 22, "bond_gain": 12, "tag": "怦然心动", "line": line}
	if choice_idx == warm_i:
		return {"ok": true, "grade": "warm", "romance_gain": 12, "bond_gain": 8, "tag": "情意渐浓", "line": line}
	return {"ok": true, "grade": "shy", "romance_gain": 3, "bond_gain": 4, "tag": "微微羞赧", "line": line}


static func wedding_vow_for(npc_id: String) -> String:
	if WEDDING_VOWS.has(npc_id):
		return String(WEDDING_VOWS[npc_id])
	var npc := Catalog.neighbor(npc_id)
	return "“红绳为凭，此心不移。%s愿与你共度营地四时寒暑！”" % String(npc.get("name", "我"))


static func spouse_whisper(npc_id: String, day: int) -> String:
	var pool: Array = SPOUSE_WHISPERS_BY_ID.get(npc_id, SPOUSE_WHISPERS)
	if pool.is_empty():
		pool = SPOUSE_WHISPERS
	if pool.is_empty():
		return "早安！今日也请万事小心，我在营地等你回来。"
	var idx := posmod(absi(npc_id.hash() + day * 13), pool.size())
	return String(pool[idx])


## 读取当前伴侣的差异化双人羁绊加成（未成婚返回空字典）
static func spouse_bonuses(state: Dictionary) -> Dictionary:
	var sid := spouse_id(state)
	if sid.is_empty():
		return {}
	var arch := archetype_of(sid)
	var spec: Dictionary = ARCHETYPE_BONUSES.get(arch, {})
	if spec.is_empty():
		return {}
	var out := spec.duplicate()
	out["spouse_id"] = sid
	out["spouse_name"] = String(Catalog.neighbor(sid).get("name", sid))
	out["archetype"] = arch
	return out


static func spouse_bonus_summary(state: Dictionary) -> String:
	var b := spouse_bonuses(state)
	if b.is_empty():
		return ""
	var parts: Array[String] = []
	if float(b.get("camp_prod", 0.0)) > 0.0:
		parts.append("营地产出 +%d%%" % int(round(float(b.camp_prod) * 100.0)))
	if float(b.get("mat_prod", 0.0)) > 0.0:
		parts.append("专属产材 +%d%%" % int(round(float(b.mat_prod) * 100.0)))
	if float(b.get("forge_discount", 0.0)) > 0.0:
		parts.append("锻造 −%d%%" % int(round(float(b.forge_discount) * 100.0)))
	if float(b.get("shop_buy_disc", 0.0)) > 0.0:
		parts.append("购入 −%d%%" % int(round(float(b.shop_buy_disc) * 100.0)))
	if float(b.get("shop_sell_bonus", 0.0)) > 0.0:
		parts.append("寄售 +%d%%" % int(round(float(b.shop_sell_bonus) * 100.0)))
	if float(b.get("expedition_loot", 0.0)) > 0.0:
		parts.append("远征战利 +%d%%" % int(round(float(b.expedition_loot) * 100.0)))
	if float(b.get("curio_drop", 0.0)) > 0.0:
		parts.append("珍玩掉率 +%d%%" % int(round(float(b.curio_drop) * 100.0)))
	if float(b.get("metal_speed", 0.0)) > 0.0:
		parts.append("秘银凝练 +%d%%" % int(round(float(b.metal_speed) * 100.0)))
	if float(b.get("combat_atk", 0.0)) > 0.0:
		parts.append("士气攻防 +%d%%" % int(round(float(b.combat_atk) * 100.0)))
	if float(b.get("combat_hp", 0.0)) > 0.0:
		parts.append("士气生命 +%d%%" % int(round(float(b.combat_hp) * 100.0)))
	if float(b.get("combat_spd", 0.0)) > 0.0:
		parts.append("士气攻速 +%d%%" % int(round(float(b.combat_spd) * 100.0)))
	return "%s（%s）" % [String(b.get("title", "同心羁绊")), CopyFormat.join_meta(parts)]
