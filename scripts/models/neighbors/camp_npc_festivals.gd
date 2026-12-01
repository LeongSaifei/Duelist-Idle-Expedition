extends RefCounted
## 营地邻里 12 大节庆专属互动引擎 & 全 36 位邻里「结伴同游」个性互动库（NPC 5.0 / 6.0）。
## 节庆与同游文案统一外置至 data/camp_npc_stories.json，节庆名称实时读自 Glossary.OCCASIONS，零循环依赖。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Occasions = preload("res://scripts/models/camp/occasion_catalog.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")

const FESTIVAL_BOND_BASE := 24
const FESTIVAL_SPOUSE_BONUS := 10
const FESTIVAL_ROMANCE_GAIN := 8
const FESTIVAL_EXTRA_DROP_PCT := 35

const STROLL_MIN_LEVEL := 1
const STROLL_BOND_BASE := 18
const STROLL_ROMANCE_GAIN := 6

static var FESTIVAL_SPECS: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "festival_specs", Catalog.EMPTY_DICTIONARY)

static var STROLL_SPECS: Dictionary:
	get:
		return Catalog.table("camp_npc_stories", "stroll_specs", Catalog.EMPTY_DICTIONARY)


static func is_known_festival(occasion_id: String) -> bool:
	return FESTIVAL_SPECS.has(occasion_id)


static func festival_spec(occasion_id: String) -> Dictionary:
	var raw: Dictionary = FESTIVAL_SPECS.get(occasion_id, {})
	if raw.is_empty():
		return {}
	var out := raw.duplicate(true)
	out["name"] = festival_name(occasion_id)
	out["party_caption"] = festival_party_caption(occasion_id)
	return out


static func festival_name(occasion_id: String) -> String:
	if not FESTIVAL_SPECS.has(occasion_id):
		return ""
	var live := String(Glossary.OCCASIONS.get(occasion_id, ""))
	return live if not live.is_empty() else occasion_id


static func festival_item_id(occasion_id: String) -> String:
	return String((FESTIVAL_SPECS.get(occasion_id, {}) as Dictionary).get("item_id", ""))


static func festival_party_caption(occasion_id: String) -> String:
	var nm := festival_name(occasion_id)
	return ("%s茶宴" % nm) if not nm.is_empty() else ""


static func festival_line_for(npc_id: String, occasion_id: String, is_spouse := false) -> String:
	var spec: Dictionary = FESTIVAL_SPECS.get(occasion_id, {})
	if spec.is_empty():
		return ""
	if is_spouse and not String(spec.get("spouse_line", "")).is_empty():
		return String(spec.spouse_line)
	var npc := Catalog.neighbor(npc_id)
	var arch := String(npc.get("archetype", "man"))
	var grp := String(npc.get("group", "resident"))
	if npc_id in ["monk_genkai", "wandering_monk_ku"] and not String(spec.get("monk_line", "")).is_empty():
		return String(spec.monk_line)
	if npc_id == "noble_lady_fuji" and not String(spec.get("noble_line", "")).is_empty():
		return String(spec.noble_line)
	if arch == "child" and not String(spec.get("child_line", "")).is_empty():
		return String(spec.child_line)
	var occ_dlg: Dictionary = Occasions.by_field("dialogue").get(occasion_id, {})
	var lines: Dictionary = occ_dlg.get("lines", {})
	var base := String(lines.get(grp, lines.get("resident", "")))
	if not base.is_empty():
		return base
	return "佳节同庆，愿旅团岁岁安康！"


static func stroll_spec_of(npc_id: String) -> Dictionary:
	if STROLL_SPECS.has(npc_id):
		return (STROLL_SPECS[npc_id] as Dictionary).duplicate(true)
	return {
		"verb": "结伴同游",
		"tag": "漫步尽兴",
		"line": "陪着你沿着营地慢走一圈，心里格外敞亮！",
		"reward": {"gold": 18},
	}
