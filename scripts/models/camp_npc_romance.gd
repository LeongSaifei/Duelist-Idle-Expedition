extends RefCounted
## 营地邻里暧昧值（心动 0..100）、多选约会分支小事件、营地和风祝言成婚与伴侣双人羁绊引擎。
## 严格限定成年适龄邻里（自动排除孩童、宠物、长者与出家僧侣）；单伴侣制，支持随时和平解除。
## 全部剧情文本与称号外置至 data/copy/npc_romance.json，纯数据规则模块，零场景树依赖。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Limits = preload("res://scripts/models/camp_npc_daily_limits.gd")
const Keepsakes = preload("res://scripts/models/camp_npc_keepsakes.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const COPY_SOURCE = preload("res://data/copy/npc_romance.json")

const BOND_THRESHOLDS := [0, 20, 50, 100, 180, 300]
const UNLOCK_BOND_LEVEL := 3
const MARRY_BOND_LEVEL := 4
const MAX_ROMANCE := 100
const MARRY_ITEM_ID := "red_string_knot"
const DIVORCE_ROMANCE_RESET := 45

const ROMANCE_THRESHOLDS := [0, 25, 55, 90]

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

const ARCHETYPE_STAT_VALUES := {
	"merchant": {
		"camp_prod": 0.12,
		"shop_buy_disc": 0.05,
		"shop_sell_bonus": 0.06,
		"expedition_loot": 0.10,
	},
	"craft": {
		"forge_discount": 0.08,
		"mat_prod": 0.12,
		"combat_atk": 0.06,
		"combat_def": 0.06,
	},
	"grace": {
		"expedition_loot": 0.12,
		"curio_drop": 0.18,
		"metal_speed": 0.12,
		"combat_hp": 0.06,
		"combat_spd": 0.05,
	},
}

static var _COPY: Dictionary = Glossary.resolve_copy_data(COPY_SOURCE.data)
static var ROMANCE_TITLES: Array = _COPY.get("romance_titles", [])
static var ARCHETYPE_BONUSES: Dictionary = _build_archetype_bonuses()
static var DATE_SCENARIOS: Dictionary = _COPY.get("date_scenarios", {})
static var DEFAULT_DATE_TEMPLATES: Dictionary = _COPY.get("default_date_templates", {})
static var WEDDING_VOWS: Dictionary = _COPY.get("wedding_vows", {})
static var SPOUSE_WHISPERS_BY_ID: Dictionary = _COPY.get("spouse_whispers_by_id", {})
static var SPOUSE_WHISPERS: Array = _COPY.get("spouse_whispers", [])


static func _build_archetype_bonuses() -> Dictionary:
	var titles: Dictionary = _COPY.get("archetype_titles", {})
	var out := {}
	for arch in ARCHETYPE_STAT_VALUES:
		var row: Dictionary = (ARCHETYPE_STAT_VALUES[arch] as Dictionary).duplicate()
		row["title"] = String(titles.get(arch, ""))
		out[arch] = row
	return out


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
		return String(_COPY.get("spouse_label", ""))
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
	var tags: Dictionary = _COPY.get("date_tags", {})
	var line := String(replies[choice_idx]) if choice_idx < replies.size() else String(_COPY.get("date_fallback_line", ""))
	if choice_idx == best_i:
		return {"ok": true, "grade": "best", "romance_gain": 22, "bond_gain": 12, "tag": String(tags.get("best", "")), "line": line}
	if choice_idx == warm_i:
		return {"ok": true, "grade": "warm", "romance_gain": 12, "bond_gain": 8, "tag": String(tags.get("warm", "")), "line": line}
	return {"ok": true, "grade": "shy", "romance_gain": 3, "bond_gain": 4, "tag": String(tags.get("shy", "")), "line": line}


static func wedding_vow_for(npc_id: String) -> String:
	if WEDDING_VOWS.has(npc_id):
		return String(WEDDING_VOWS[npc_id])
	var npc := Catalog.neighbor(npc_id)
	var fallback_name := String(_COPY.get("wedding_name_fallback", ""))
	return String(_COPY.get("wedding_vow_fallback", "%s")) % String(npc.get("name", fallback_name))


static func spouse_whisper(npc_id: String, day: int) -> String:
	var pool: Array = SPOUSE_WHISPERS_BY_ID.get(npc_id, SPOUSE_WHISPERS)
	if pool.is_empty():
		pool = SPOUSE_WHISPERS
	var idx := posmod(absi(npc_id.hash() + day * 13), pool.size())
	return String(pool[idx])


## 读取当前伴侣的差异化双人羁绊加成（未成婚返回全 0 字典）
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
	var labels: Dictionary = _COPY.get("bonus_labels", {})
	var parts: Array[String] = []
	for key in [
		"camp_prod", "mat_prod", "forge_discount", "shop_buy_disc",
		"shop_sell_bonus", "expedition_loot", "curio_drop", "metal_speed",
		"combat_atk", "combat_hp", "combat_spd",
	]:
		var v := float(b.get(key, 0.0))
		if v > 0.0 and labels.has(key):
			parts.append(String(labels[key]) % int(round(v * 100.0)))
	var title := String(b.get("title", String(_COPY.get("bonus_title_fallback", ""))))
	return String(_COPY.get("bonus_summary_fmt", "%s（%s）")) % [title, CopyFormat.join_meta(parts)]
