extends RefCounted
## 兵装锻坊纯数据与规则模型（无场景树依赖）。
## 负责四大工坊玩法的配方、渐进解锁、源藏情谊折扣、战斗属性汇总与视图快照投影：
## 1. 刀铭铭刻（工坊实体锻件库：跨职业混合料铸造、自由拆装、Ⅰ→Ⅲ 阶精锻、熔毁返料）
## 2. 熔炉转料（六系材料全互通，确定性整比汇率，严禁转出秘银）
## 3. 军械研造（4 条全团技艺 Lv.0→5 + 铁匠源藏情谊金币折扣）
## 4. 战备油膏（4 款油膏入库，双队独立涂抹，按远征胜场计次、失败/撤退不扣）

const Data = preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

const MAX_INSCRIPTIONS := 36
const MAX_INSCRIPTION_TIER := 3
const MAX_DOCTRINE_LEVEL := 5
const OIL_STOCK_CAP := 10
const MAX_TEAM_OIL_CHARGES := 6
const SMELT_BATCH_OPTIONS := [1, 3, 5]
const GENZO_NPC_ID := "blacksmith_genzo"
const GENZO_DISCOUNT_PER_LEVEL := 0.04
const SALVAGE_BASE_RATE := 0.50
const SALVAGE_PER_ENGRAVING_LV := 0.05

## 渐进解锁营火等级门槛
const UNLOCK_CAMP := {
	"smelt": 1,
	"oils_basic": 1,
	"inscriptions": 2,
	"oils_advanced": 2,
	"doctrines": 3,
	"tier2": 5,
	"doctrines_mid": 5,
	"tier3": 8,
	"doctrines_high": 8,
}

## 允许参与熔炉转料的六系材料（绝不含秘银）
const SMELT_MATERIALS := ["wood", "iron", "hide", "dust", "ash", "amber"]
const SMELT_BASE_GOLD := 10

## 6 款实体刀铭定义（跨职业双材料配方，效果 100% 落入 StatMapper 原生字段）
const INSCRIPTIONS := [
	{
		"id": "ironwall",
		"name": Glossary.INSCRIPTIONS["ironwall"],
		"subtitle": "生命护甲",
		"accent": "6f8da6",
		"mats": ["iron", "amber"],
		"desc": CopyCatalog.INSCRIPTION_DESCS["ironwall"],
		"tiers": [
			{"hp_pct": 0.06, "armor": 2.0},
			{"hp_pct": 0.11, "armor": 4.0},
			{"hp_pct": 0.17, "armor": 7.0},
		],
	},
	{
		"id": "gale",
		"name": Glossary.INSCRIPTIONS["gale"],
		"subtitle": "攻速移速",
		"accent": "5b9478",
		"mats": ["hide", "wood"],
		"desc": CopyCatalog.INSCRIPTION_DESCS["gale"],
		"tiers": [
			{"interval_red": 0.04, "move_speed_add": 0.15},
			{"interval_red": 0.08, "move_speed_add": 0.30},
			{"interval_red": 0.12, "move_speed_add": 0.45},
		],
	},
	{
		"id": "farshot",
		"name": Glossary.INSCRIPTIONS["farshot"],
		"subtitle": "射程攻击",
		"accent": "7f92b5",
		"mats": ["wood", "dust"],
		"desc": CopyCatalog.INSCRIPTION_DESCS["farshot"],
		"tiers": [
			{"range_add": 0.3, "atk_pct": 0.04},
			{"range_add": 0.6, "atk_pct": 0.08},
			{"range_add": 0.9, "atk_pct": 0.13},
		],
	},
	{
		"id": "ember",
		"name": Glossary.INSCRIPTIONS["ember"],
		"subtitle": "攻击溅射",
		"accent": "c45638",
		"mats": ["dust", "iron"],
		"desc": CopyCatalog.INSCRIPTION_DESCS["ember"],
		"tiers": [
			{"atk_pct": 0.07, "aoe_radius_add": 0.15, "no_aoe_atk_pct": 0.02},
			{"atk_pct": 0.13, "aoe_radius_add": 0.30, "no_aoe_atk_pct": 0.04},
			{"atk_pct": 0.20, "aoe_radius_add": 0.45, "no_aoe_atk_pct": 0.06},
		],
	},
	{
		"id": "poise",
		"name": Glossary.INSCRIPTIONS["poise"],
		"subtitle": "攻击收招",
		"accent": "a87c4f",
		"mats": ["ash", "hide"],
		"desc": CopyCatalog.INSCRIPTION_DESCS["poise"],
		"tiers": [
			{"backswing_sub": 0.03, "atk_pct": 0.05},
			{"backswing_sub": 0.05, "atk_pct": 0.10},
			{"backswing_sub": 0.08, "atk_pct": 0.16},
		],
	},
	{
		"id": "vow",
		"name": Glossary.INSCRIPTIONS["vow"],
		"subtitle": "攻防均衡",
		"accent": "b5924a",
		"mats": ["amber", "ash"],
		"desc": CopyCatalog.INSCRIPTION_DESCS["vow"],
		"tiers": [
			{"hp_pct": 0.05, "atk_pct": 0.05},
			{"hp_pct": 0.09, "atk_pct": 0.09},
			{"hp_pct": 0.14, "atk_pct": 0.14},
		],
	},
]

const INSCRIPTION_TIER_COSTS := [
	{"gold": 150, "mat_a": 12, "mat_b": 10, "camp": 2},
	{"gold": 420, "mat_a": 24, "mat_b": 20, "camp": 5},
	{"gold": 1100, "mat_a": 45, "mat_b": 38, "camp": 8},
]

const TIER_NUMERALS := ["", "Ⅰ", "Ⅱ", "Ⅲ"]

## 4 条全团工坊技艺（Lv.0 → Lv.5）
const DOCTRINES := [
	{
		"id": "tempering",
		"name": Glossary.DOCTRINES["tempering"],
		"subtitle": "强化增幅 · 省金",
		"mats": ["iron", "wood"],
		"desc": CopyCatalog.DOCTRINE_DESCS["tempering"],
	},
	{
		"id": "smelting",
		"name": Glossary.DOCTRINES["smelting"],
		"subtitle": "优化汇率 · 产料提速",
		"mats": ["iron", "dust"],
		"desc": CopyCatalog.DOCTRINE_DESCS["smelting"],
	},
	{
		"id": "engraving",
		"name": Glossary.DOCTRINES["engraving"],
		"subtitle": "刀铭增幅 · 拆解增返",
		"mats": ["hide", "ash"],
		"desc": CopyCatalog.DOCTRINE_DESCS["engraving"],
	},
	{
		"id": "provisions",
		"name": Glossary.DOCTRINES["provisions"],
		"subtitle": "药油增效 · 延长场次",
		"mats": ["amber", "wood"],
		"desc": CopyCatalog.DOCTRINE_DESCS["provisions"],
	},
]

const DOCTRINE_LEVEL_COSTS := [
	{"gold": 180, "mat_a": 10, "mat_b": 10, "camp": 3},
	{"gold": 360, "mat_a": 18, "mat_b": 18, "camp": 3},
	{"gold": 720, "mat_a": 30, "mat_b": 28, "camp": 5},
	{"gold": 1300, "mat_a": 48, "mat_b": 44, "camp": 5},
	{"gold": 2400, "mat_a": 75, "mat_b": 68, "camp": 8},
]

## 4 款战备药油（按队伍涂抹，按远征胜场计次，失败/撤退不扣）
const OILS := [
	{
		"id": "whetstone",
		"name": Glossary.OILS["whetstone"],
		"subtitle": "提升攻击",
		"accent": "c25036",
		"camp": 1,
		"gold": 40,
		"mats": {"iron": 3, "wood": 4},
		"effect": {"atk_pct": 0.14},
		"desc": CopyCatalog.OIL_DESCS["whetstone"],
	},
	{
		"id": "ironwax",
		"name": Glossary.OILS["ironwax"],
		"subtitle": "生命护甲",
		"accent": "587c96",
		"camp": 1,
		"gold": 40,
		"mats": {"amber": 3, "wood": 4},
		"effect": {"hp_pct": 0.16, "armor": 4.0},
		"desc": CopyCatalog.OIL_DESCS["ironwax"],
	},
	{
		"id": "windbalm",
		"name": Glossary.OILS["windbalm"],
		"subtitle": "攻速移速",
		"accent": "4e8a6b",
		"camp": 2,
		"gold": 55,
		"mats": {"hide": 3, "dust": 2},
		"effect": {"interval_red": 0.10, "move_speed_add": 0.20},
		"desc": CopyCatalog.OIL_DESCS["windbalm"],
	},
	{
		"id": "vermilion",
		"name": Glossary.OILS["vermilion"],
		"subtitle": "攻防射程",
		"accent": "a83b2c",
		"camp": 2,
		"gold": 75,
		"mats": {"ash": 3, "dust": 3},
		"effect": {"atk_pct": 0.12, "hp_pct": 0.12, "range_add": 0.2},
		"desc": CopyCatalog.OIL_DESCS["vermilion"],
	},
]


static func default_state() -> Dictionary:
	var team_oils: Array = []
	for _i in Data.EXPEDITION_TEAMS:
		team_oils.append({"id": "", "charges": 0})
	return {
		"next_uid": 1,
		"inscriptions": [],
		"doctrines": {"tempering": 0, "smelting": 0, "engraving": 0, "provisions": 0},
		"oils": {"whetstone": 0, "ironwax": 0, "windbalm": 0, "vermilion": 0},
		"team_oils": team_oils,
		"stats": {"smelts": 0, "inscriptions_forged": 0, "oils_brewed": 0, "oil_wins": 0},
	}


static func ensure_state(state: Dictionary) -> Dictionary:
	if not state.get("forge") is Dictionary:
		state["forge"] = default_state()
	var block: Dictionary = state["forge"]
	if not block.get("next_uid") is int or int(block.get("next_uid", 0)) < 1:
		block["next_uid"] = 1
	if not block.get("inscriptions") is Array:
		block["inscriptions"] = []
	if not block.get("doctrines") is Dictionary:
		block["doctrines"] = {"tempering": 0, "smelting": 0, "engraving": 0, "provisions": 0}
	for entry in DOCTRINES:
		var did := String(entry.id)
		if not block.doctrines.has(did):
			block.doctrines[did] = 0
	if not block.get("oils") is Dictionary:
		block["oils"] = {"whetstone": 0, "ironwax": 0, "windbalm": 0, "vermilion": 0}
	for entry in OILS:
		var oid := String(entry.id)
		if not block.oils.has(oid):
			block.oils[oid] = 0
	if not block.get("team_oils") is Array:
		block["team_oils"] = []
	var toils: Array = block["team_oils"]
	while toils.size() < Data.EXPEDITION_TEAMS:
		toils.append({"id": "", "charges": 0})
	if not block.get("stats") is Dictionary:
		block["stats"] = {"smelts": 0, "inscriptions_forged": 0, "oils_brewed": 0, "oil_wins": 0}
	for sk in ["smelts", "inscriptions_forged", "oils_brewed", "oil_wins"]:
		if not block.stats.has(sk):
			block.stats[sk] = 0
	return block


static func inscription_def(kind: String) -> Dictionary:
	for entry in INSCRIPTIONS:
		if String(entry.id) == kind:
			return entry
	return {}


static func is_known_inscription(kind: String) -> bool:
	return not inscription_def(kind).is_empty()


static func doctrine_def(id: String) -> Dictionary:
	for entry in DOCTRINES:
		if String(entry.id) == id:
			return entry
	return {}


static func is_known_doctrine(id: String) -> bool:
	return not doctrine_def(id).is_empty()


static func oil_def(id: String) -> Dictionary:
	for entry in OILS:
		if String(entry.id) == id:
			return entry
	return {}


static func is_known_oil(id: String) -> bool:
	return not oil_def(id).is_empty()


static func is_smelt_material(mat_id: String) -> bool:
	return SMELT_MATERIALS.has(mat_id)


static func doctrine_level(state: Dictionary, doctrine_id: String) -> int:
	var block := ensure_state(state)
	return clampi(int(block.doctrines.get(doctrine_id, 0)), 0, MAX_DOCTRINE_LEVEL)


static func doctrine_total(state: Dictionary) -> int:
	var total := 0
	for entry in DOCTRINES:
		total += doctrine_level(state, String(entry.id))
	return total


static func genzo_bond_level(state: Dictionary) -> int:
	var row := CampNpcs.entry_row(state, GENZO_NPC_ID)
	return CampNpcs.bond_level_for(int(row.get("bond", 0)))


static func genzo_discount(state: Dictionary) -> float:
	return clampf(float(genzo_bond_level(state)) * GENZO_DISCOUNT_PER_LEVEL, 0.0, 0.20)


static func discounted_gold(state: Dictionary, base_gold: int) -> int:
	if base_gold <= 0:
		return 0
	var rate := 1.0 - genzo_discount(state)
	return maxi(1, Data.price(int(round(float(base_gold) * rate))))


static func tempering_gear_bonus(state: Dictionary) -> float:
	return float(doctrine_level(state, "tempering")) * 0.10


static func tempering_gold_discount(state: Dictionary) -> float:
	return float(doctrine_level(state, "tempering")) * 0.04


static func gear_gold_cost_for(state: Dictionary, member: Dictionary) -> int:
	var base := Data.forge_gold_cost(member)
	var disc := tempering_gold_discount(state)
	if disc <= 0.0:
		return base
	return maxi(1, Data.price(int(round(float(base) * (1.0 - disc)))))


static func specialty_material_mult(state: Dictionary) -> float:
	return 1.0 + float(doctrine_level(state, "smelting")) * 0.08


static func engraving_power_mult(state: Dictionary) -> float:
	return 1.0 + float(doctrine_level(state, "engraving")) * 0.10


static func salvage_rate(state: Dictionary) -> float:
	return clampf(SALVAGE_BASE_RATE + float(doctrine_level(state, "engraving")) * SALVAGE_PER_ENGRAVING_LV, 0.50, 0.75)


static func provisions_power_mult(state: Dictionary) -> float:
	return 1.0 + float(doctrine_level(state, "provisions")) * 0.08


static func oil_charges_per_bottle(state: Dictionary) -> int:
	var lv := doctrine_level(state, "provisions")
	if lv >= 5:
		return 5
	if lv >= 2:
		return 4
	return 3


## ── 熔炉转料汇率（确定性整比）─────────────────────────────────────────────────
static func smelt_quote(state: Dictionary, from_mat: String, to_mat: String, batches := 1) -> Dictionary:
	if not is_smelt_material(from_mat) or not is_smelt_material(to_mat) or from_mat == to_mat:
		return {"ok": false, "input": 0, "output": 0, "gold": 0, "ratio_text": ""}
	var b := clampi(batches, 1, 10)
	var lv := doctrine_level(state, "smelting")
	var unit_in := 2
	var unit_out := 1
	if from_mat == "wood":
		if lv >= 4:
			unit_in = 5
			unit_out = 2
		elif lv >= 2:
			unit_in = 3
			unit_out = 1
		else:
			unit_in = 4
			unit_out = 1
	elif to_mat == "wood":
		if lv >= 4:
			unit_in = 1
			unit_out = 3
		elif lv >= 2:
			unit_in = 2
			unit_out = 5
		else:
			unit_in = 1
			unit_out = 2
	else:
		if lv >= 4:
			unit_in = 4
			unit_out = 3
		elif lv >= 2:
			unit_in = 3
			unit_out = 2
		else:
			unit_in = 2
			unit_out = 1
	var total_gold := discounted_gold(state, SMELT_BASE_GOLD * b)
	return {
		"ok": true,
		"from": from_mat,
		"to": to_mat,
		"batches": b,
		"unit_in": unit_in,
		"unit_out": unit_out,
		"input": unit_in * b,
		"output": unit_out * b,
		"gold": total_gold,
		"ratio_text": "%d %s → %d %s" % [unit_in, Data.material_name(from_mat), unit_out, Data.material_name(to_mat)],
	}


## ── 刀铭费用、查询、熔毁返料与战斗效果 ─────────────────────────────────────────
static func inscription_cost(state: Dictionary, kind: String, target_tier: int) -> Dictionary:
	var def := inscription_def(kind)
	if def.is_empty() or target_tier < 1 or target_tier > MAX_INSCRIPTION_TIER:
		return {}
	var spec: Dictionary = INSCRIPTION_TIER_COSTS[target_tier - 1]
	var mats: Array = def.mats
	var inv_raw: Variant = state.get("inventory", {})
	var charms_raw: Variant = inv_raw.get("charms", {}) if inv_raw is Dictionary else {}
	var tempered := charms_raw is Dictionary and int(charms_raw.get("temper_ready", 0)) > 0
	var ma := int(ceil(float(int(spec.mat_a)) * 0.5)) if tempered else int(spec.mat_a)
	var mb := int(ceil(float(int(spec.mat_b)) * 0.5)) if tempered else int(spec.mat_b)
	return {
		"gold": discounted_gold(state, int(spec.gold)),
		"camp": int(spec.camp),
		"tempered": tempered,
		"mats": {
			String(mats[0]): ma,
			String(mats[1]): mb,
		},
	}


static func inscription_salvage_yield(state: Dictionary, item: Dictionary) -> Dictionary:
	var def := inscription_def(String(item.get("kind", "")))
	if def.is_empty():
		return {}
	var tier := clampi(int(item.get("tier", 1)), 1, MAX_INSCRIPTION_TIER)
	var rate := salvage_rate(state)
	var total_a := 0
	var total_b := 0
	for t in range(tier):
		var spec: Dictionary = INSCRIPTION_TIER_COSTS[t]
		total_a += int(spec.mat_a)
		total_b += int(spec.mat_b)
	var mats: Array = def.mats
	return {
		String(mats[0]): maxi(1, int(floor(float(total_a) * rate))),
		String(mats[1]): maxi(1, int(floor(float(total_b) * rate))),
	}


static func inscription_by_uid(state: Dictionary, uid: int) -> Dictionary:
	var block := ensure_state(state)
	for entry in block.inscriptions:
		if int(entry.get("uid", 0)) == uid:
			return entry
	return {}


static func inscription_of_member(state: Dictionary, member_id: String) -> Dictionary:
	if member_id.is_empty():
		return {}
	var block := ensure_state(state)
	for entry in block.inscriptions:
		if String(entry.get("owner", "")) == member_id:
			return entry
	return {}


static func equipped_inscription_count(state: Dictionary) -> int:
	var block := ensure_state(state)
	var count := 0
	for entry in block.inscriptions:
		if not String(entry.get("owner", "")).is_empty():
			count += 1
	return count


static func inscription_label(item: Dictionary) -> String:
	var def := inscription_def(String(item.get("kind", "")))
	if def.is_empty():
		return ""
	var tier := clampi(int(item.get("tier", 1)), 1, MAX_INSCRIPTION_TIER)
	return "%s·%s" % [String(def.name), String(TIER_NUMERALS[tier])]


static func inscription_effect_text(state: Dictionary, kind: String, tier: int, archetype := "") -> String:
	var def := inscription_def(kind)
	if def.is_empty():
		return ""
	var t := clampi(tier, 1, MAX_INSCRIPTION_TIER)
	var row: Dictionary = def.tiers[t - 1]
	var mult := engraving_power_mult(state)
	var parts: Array[String] = []
	if row.has("hp_pct"):
		parts.append("生命 +%d%%" % int(round(float(row.hp_pct) * mult * 100.0)))
	if row.has("atk_pct"):
		var atk_val := float(row.atk_pct)
		if row.has("no_aoe_atk_pct") and not archetype.is_empty() and not (archetype in ["mage", "cleric"]):
			atk_val += float(row.no_aoe_atk_pct)
		parts.append("攻击 +%d%%" % int(round(atk_val * mult * 100.0)))
	if row.has("armor"):
		parts.append("护甲 +%.1f" % snappedf(float(row.armor) * mult, 0.1))
	if row.has("interval_red"):
		parts.append("攻速 +%d%%" % int(round(float(row.interval_red) * mult * 100.0)))
	if row.has("move_speed_add"):
		parts.append("移速 +%.2f" % snappedf(float(row.move_speed_add) * mult, 0.01))
	if row.has("range_add"):
		parts.append("射程 +%.1f" % snappedf(float(row.range_add) * mult, 0.1))
	if row.has("aoe_radius_add"):
		if archetype.is_empty() or archetype in ["mage", "cleric"]:
			parts.append("溅射 +%.2f" % snappedf(float(row.aoe_radius_add) * mult, 0.01))
	if row.has("backswing_sub"):
		parts.append("收招 −%.2f秒" % snappedf(float(row.backswing_sub) * mult, 0.01))
	return " · ".join(parts)


## ── 工坊技艺费用与效果文案 ─────────────────────────────────────────────────────
static func doctrine_cost(state: Dictionary, doctrine_id: String, current_level: int) -> Dictionary:
	var def := doctrine_def(doctrine_id)
	if def.is_empty() or current_level < 0 or current_level >= MAX_DOCTRINE_LEVEL:
		return {}
	var spec: Dictionary = DOCTRINE_LEVEL_COSTS[current_level]
	var mats: Array = def.mats
	return {
		"gold": discounted_gold(state, int(spec.gold)),
		"camp": int(spec.camp),
		"mats": {
			String(mats[0]): int(spec.mat_a),
			String(mats[1]): int(spec.mat_b),
		},
	}


static func doctrine_summary_text(doctrine_id: String, level: int) -> String:
	match doctrine_id:
		"tempering":
			return "强化属性 +%d%% · 强化金币 −%d%%" % [level * 10, level * 4]
		"smelting":
			var tier_tag := "高级汇率" if level >= 4 else ("中级汇率" if level >= 2 else "基础汇率")
			return "熔炉%s · 专属材料产出 +%d%%" % [tier_tag, level * 8]
		"engraving":
			return "刀铭属性 +%d%% · 拆解返料 %d%%" % [level * 10, 50 + level * 5]
		"provisions":
			var charges := 5 if level >= 5 else (4 if level >= 2 else 3)
			return "药油效果 +%d%% · 每瓶 %d 胜场" % [level * 8, charges]
	return ""


## ── 战备油膏费用、状态与文案 ───────────────────────────────────────────────────
static func oil_cost(state: Dictionary, oil_id: String) -> Dictionary:
	var def := oil_def(oil_id)
	if def.is_empty():
		return {}
	return {
		"gold": discounted_gold(state, int(def.gold)),
		"camp": int(def.camp),
		"mats": (def.mats as Dictionary).duplicate(true),
	}


static func oil_effect_text(state: Dictionary, oil_id: String) -> String:
	var def := oil_def(oil_id)
	if def.is_empty():
		return ""
	var eff: Dictionary = def.effect
	var mult := provisions_power_mult(state)
	var parts: Array[String] = []
	if eff.has("atk_pct"):
		parts.append("攻击 +%d%%" % int(round(float(eff.atk_pct) * mult * 100.0)))
	if eff.has("hp_pct"):
		parts.append("生命 +%d%%" % int(round(float(eff.hp_pct) * mult * 100.0)))
	if eff.has("armor"):
		parts.append("护甲 +%.1f" % snappedf(float(eff.armor) * mult, 0.1))
	if eff.has("interval_red"):
		parts.append("攻速 +%d%%" % int(round(float(eff.interval_red) * mult * 100.0)))
	if eff.has("move_speed_add"):
		parts.append("移速 +%.2f" % snappedf(float(eff.move_speed_add) * mult, 0.01))
	if eff.has("range_add"):
		parts.append("射程 +%.2f" % snappedf(float(eff.range_add) * mult, 0.02))
	return " · ".join(parts)


static func team_oil_state(state: Dictionary, team: int) -> Dictionary:
	var block := ensure_state(state)
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	var entry: Dictionary = block.team_oils[idx] if idx < block.team_oils.size() and block.team_oils[idx] is Dictionary else {"id": "", "charges": 0}
	var oid := String(entry.get("id", ""))
	var charges := int(entry.get("charges", 0))
	if oid.is_empty() or charges <= 0 or oil_def(oid).is_empty():
		return {"id": "", "charges": 0, "name": "", "effect_text": ""}
	return {
		"id": oid,
		"charges": charges,
		"name": String(oil_def(oid).name),
		"effect_text": oil_effect_text(state, oid),
	}


## ── 战斗属性汇总（零侵入战斗内核，输出给 Data.stats_precise & StatMapper）──────
static func combat_mods_for(state: Dictionary, member_id: String, archetype: String, team := -1) -> Dictionary:
	var mods := {
		"tempering_bonus": tempering_gear_bonus(state),
		"hp_mult": 1.0,
		"atk_mult": 1.0,
		"interval_mult": 1.0,
		"armor": 0.0,
		"range_add": 0.0,
		"move_speed_add": 0.0,
		"backswing_sub": 0.0,
		"aoe_radius_add": 0.0,
	}
	# 1. 成员装配的刀铭（经「名匠铭艺」放大）
	var item := inscription_of_member(state, member_id)
	if not item.is_empty():
		var def := inscription_def(String(item.get("kind", "")))
		if not def.is_empty():
			var t := clampi(int(item.get("tier", 1)), 1, MAX_INSCRIPTION_TIER)
			var row: Dictionary = def.tiers[t - 1]
			var mult := engraving_power_mult(state)
			if row.has("hp_pct"):
				mods.hp_mult = float(mods.hp_mult) * (1.0 + float(row.hp_pct) * mult)
			if row.has("atk_pct"):
				mods.atk_mult = float(mods.atk_mult) * (1.0 + float(row.atk_pct) * mult)
			if row.has("armor"):
				mods.armor = float(mods.armor) + float(row.armor) * mult
			if row.has("interval_red"):
				mods.interval_mult = float(mods.interval_mult) * maxf(0.65, 1.0 - float(row.interval_red) * mult)
			if row.has("move_speed_add"):
				mods.move_speed_add = float(mods.move_speed_add) + float(row.move_speed_add) * mult
			if row.has("range_add"):
				mods.range_add = float(mods.range_add) + float(row.range_add) * mult
			if row.has("backswing_sub"):
				mods.backswing_sub = float(mods.backswing_sub) + float(row.backswing_sub) * mult
			if row.has("aoe_radius_add"):
				if archetype in ["mage", "cleric"]:
					mods.aoe_radius_add = float(mods.aoe_radius_add) + float(row.aoe_radius_add) * mult
				elif row.has("no_aoe_atk_pct"):
					mods.atk_mult = float(mods.atk_mult) * (1.0 + float(row.no_aoe_atk_pct) * mult)
	# 2. 队伍生效的战备油膏（仅出征战斗 team >= 0 时计入）
	if team >= 0:
		var active_oil := team_oil_state(state, team)
		var oid := String(active_oil.get("id", ""))
		if not oid.is_empty():
			var odef := oil_def(oid)
			if not odef.is_empty():
				var eff: Dictionary = odef.effect
				var omult := provisions_power_mult(state)
				if eff.has("hp_pct"):
					mods.hp_mult = float(mods.hp_mult) * (1.0 + float(eff.hp_pct) * omult)
				if eff.has("atk_pct"):
					mods.atk_mult = float(mods.atk_mult) * (1.0 + float(eff.atk_pct) * omult)
				if eff.has("armor"):
					mods.armor = float(mods.armor) + float(eff.armor) * omult
				if eff.has("interval_red"):
					mods.interval_mult = float(mods.interval_mult) * maxf(0.65, 1.0 - float(eff.interval_red) * omult)
				if eff.has("move_speed_add"):
					mods.move_speed_add = float(mods.move_speed_add) + float(eff.move_speed_add) * omult
				if eff.has("range_add"):
					mods.range_add = float(mods.range_add) + float(eff.range_add) * omult
	return mods


static func member_inscription_snapshot(state: Dictionary, member_id: String, archetype: String) -> Dictionary:
	var item := inscription_of_member(state, member_id)
	if item.is_empty():
		return {}
	var kind := String(item.get("kind", ""))
	var tier := clampi(int(item.get("tier", 1)), 1, MAX_INSCRIPTION_TIER)
	var def := inscription_def(kind)
	return {
		"uid": int(item.get("uid", 0)),
		"kind": kind,
		"name": String(def.get("name", kind)),
		"label": inscription_label(item),
		"tier": tier,
		"accent": String(def.get("accent", "a87c4f")),
		"effect_text": inscription_effect_text(state, kind, tier, archetype),
	}


## ── 完整锻坊视图快照投影（纯只读副本）────────────────────────────────────────
static func _read_block(state: Dictionary) -> Dictionary:
	var raw: Variant = state.get("forge", null)
	var probe := {"forge": (raw as Dictionary).duplicate(true) if raw is Dictionary else default_state()}
	return ensure_state(probe)


static func snapshot(model: RefCounted) -> Dictionary:
	var state: Dictionary = model.state
	var block := _read_block(state)
	var camp := int(state.get("camp", 1))
	var bond_lv := genzo_bond_level(state)
	var disc_pct := int(round(genzo_discount(state) * 100.0))

	# 1. 刃架已铸实体刀铭列表
	var rack: Array = []
	for raw in block.inscriptions:
		var uid := int(raw.get("uid", 0))
		var kind := String(raw.get("kind", ""))
		var tier := clampi(int(raw.get("tier", 1)), 1, MAX_INSCRIPTION_TIER)
		var owner := String(raw.get("owner", ""))
		var def := inscription_def(kind)
		var owner_name := ""
		var owner_arch := ""
		var owner_locked := false
		if not owner.is_empty():
			var h: Dictionary = model.hero_of(owner)
			owner_name = String(h.get("name", owner))
			owner_arch = String(h.get("archetype", ""))
			owner_locked = model.member_expedition_locked(owner)
		var upgrade_offer: Dictionary = model.availability("forge_upgrade_inscription", str(uid))
		var salvage_offer: Dictionary = model.availability("forge_salvage_inscription", str(uid))
		var next_cost := inscription_cost(state, kind, tier + 1) if tier < MAX_INSCRIPTION_TIER else {}
		rack.append({
			"uid": uid,
			"kind": kind,
			"name": String(def.get("name", kind)),
			"label": inscription_label(raw),
			"subtitle": String(def.get("subtitle", "")),
			"accent": String(def.get("accent", "a87c4f")),
			"tier": tier,
			"max_tier": MAX_INSCRIPTION_TIER,
			"owner": owner,
			"owner_name": owner_name,
			"owner_locked": owner_locked,
			"effect_text": inscription_effect_text(state, kind, tier, owner_arch),
			"next_effect_text": inscription_effect_text(state, kind, tier + 1, owner_arch) if tier < MAX_INSCRIPTION_TIER else "",
			"next_cost": next_cost,
			"upgrade_action": upgrade_offer,
			"salvage_yield": inscription_salvage_yield(state, raw),
			"salvage_action": salvage_offer,
		})

	# 2. 刀铭铸造图谱
	var recipes: Array = []
	for def in INSCRIPTIONS:
		var kind := String(def.id)
		var cost := inscription_cost(state, kind, 1)
		var offer: Dictionary = model.availability("forge_craft_inscription", kind)
		recipes.append({
			"id": kind,
			"name": String(def.name),
			"subtitle": String(def.subtitle),
			"accent": String(def.accent),
			"desc": String(def.desc),
			"effect_text": inscription_effect_text(state, kind, 1),
			"cost": cost,
			"action": offer,
		})

	# 3. 军械研造列表
	var doctrines: Array = []
	for def in DOCTRINES:
		var did := String(def.id)
		var lv := doctrine_level(state, did)
		var cost := doctrine_cost(state, did, lv) if lv < MAX_DOCTRINE_LEVEL else {}
		var offer: Dictionary = model.availability("forge_research", did)
		doctrines.append({
			"id": did,
			"name": String(def.name),
			"subtitle": String(def.subtitle),
			"desc": String(def.desc),
			"level": lv,
			"max_level": MAX_DOCTRINE_LEVEL,
			"summary": doctrine_summary_text(did, lv),
			"next_summary": doctrine_summary_text(did, lv + 1) if lv < MAX_DOCTRINE_LEVEL else "",
			"cost": cost,
			"action": offer,
		})

	# 4. 战备油膏库存与双队状态
	var oils: Array = []
	var charges_per := oil_charges_per_bottle(state)
	for def in OILS:
		var oid := String(def.id)
		var stock := int(block.oils.get(oid, 0))
		var cost := oil_cost(state, oid)
		var brew_offer: Dictionary = model.availability("forge_brew_oil", oid)
		var apply_offers: Array = []
		for t in Data.EXPEDITION_TEAMS:
			apply_offers.append(model.availability("forge_apply_oil", "%s@%d" % [oid, t]))
		oils.append({
			"id": oid,
			"name": String(def.name),
			"subtitle": String(def.subtitle),
			"accent": String(def.accent),
			"desc": String(def.desc),
			"camp": int(def.camp),
			"unlocked": camp >= int(def.camp),
			"stock": stock,
			"cap": OIL_STOCK_CAP,
			"charges": charges_per,
			"effect_text": oil_effect_text(state, oid),
			"cost": cost,
			"brew_action": brew_offer,
			"apply_actions": apply_offers,
		})

	var team_oils: Array = []
	for t in Data.EXPEDITION_TEAMS:
		var entry := team_oil_state(state, t)
		entry["team"] = t
		entry["label"] = "甲队" if t == 0 else "乙队"
		entry["locked"] = model.expedition_party_locked(t)
		team_oils.append(entry)

	# 5. 六系材料库存速览（熔炉与檐廊条共用）
	var stock_map := {}
	var stock_list: Array = []
	for mat_id in SMELT_MATERIALS:
		var amt: int = model.material_amount(mat_id)
		stock_map[mat_id] = amt
		stock_list.append({"id": mat_id, "name": Data.material_name(mat_id), "amount": amt})

	# 6. 可操作成员清单（刀铭装配下拉/选项用）
	var equip_targets: Array = []
	for member in state.roster:
		var mid := String(member.id)
		var h: Dictionary = model.hero_of(mid)
		var cur_inscr := inscription_of_member(state, mid)
		equip_targets.append({
			"id": mid,
			"name": String(h.get("name", mid)),
			"job": String(h.get("job", "")),
			"archetype": String(h.get("archetype", "")),
			"level": int(member.level),
			"gear": int(member.gear),
			"locked": model.member_expedition_locked(mid),
			"inscription_uid": int(cur_inscr.get("uid", 0)),
			"inscription_label": inscription_label(cur_inscr) if not cur_inscr.is_empty() else "",
		})

	return {
		"camp": camp,
		"unlocks": {
			"smelt": camp >= int(UNLOCK_CAMP.smelt),
			"inscriptions": camp >= int(UNLOCK_CAMP.inscriptions),
			"doctrines": camp >= int(UNLOCK_CAMP.doctrines),
			"oils": camp >= int(UNLOCK_CAMP.oils_basic),
			"tier2": camp >= int(UNLOCK_CAMP.tier2),
			"tier3": camp >= int(UNLOCK_CAMP.tier3),
			"inscriptions_camp": int(UNLOCK_CAMP.inscriptions),
			"doctrines_camp": int(UNLOCK_CAMP.doctrines),
		},
		"genzo": {
			"id": GENZO_NPC_ID,
			"bond_level": bond_lv,
			"bond_title": CampNpcs.bond_title(bond_lv),
			"discount_pct": disc_pct,
		},
		"smelt_level": doctrine_level(state, "smelting"),
		"smelt_gold": discounted_gold(state, SMELT_BASE_GOLD),
		"smelt_ratios": {
			"spec_to_spec": smelt_quote(state, "iron", "hide", 1),
			"wood_to_spec": smelt_quote(state, "wood", "iron", 1),
			"spec_to_wood": smelt_quote(state, "iron", "wood", 1),
		},
		"rack": rack,
		"rack_cap": MAX_INSCRIPTIONS,
		"recipes": recipes,
		"doctrines": doctrines,
		"doctrine_total": doctrine_total(state),
		"oils": oils,
		"team_oils": team_oils,
		"oil_charges": charges_per,
		"materials": stock_map,
		"material_list": stock_list,
		"equip_targets": equip_targets,
		"stats": (block.stats as Dictionary).duplicate(true),
	}
