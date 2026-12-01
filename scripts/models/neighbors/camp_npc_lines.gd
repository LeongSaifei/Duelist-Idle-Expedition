extends RefCounted
## 营地邻里分档对白库（纯数据，无场景树依赖）：
## - 个人问候：36 位邻里按情谊三档（生疏 Lv.0–1 / 熟络 Lv.2–3 / 挚友 Lv.4–5）各 1 句专属问候 + 2 句复聊轻逗轮换
##   （数组顺序：[生疏, 熟络, 挚友, 轻逗一, 轻逗二]，全部 ≤16 字精炼和风短句、零括号旁白）
## - NEWS_LINES：营中大事当日首句问候（远征凯旋 / 决斗首胜 / 新人入团 / 营地扩建）× 四大派系贺词

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Stories = preload("res://scripts/models/neighbors/camp_npc_stories.gd")

const TIER_STRANGER := 0
const TIER_FAMILIAR := 1
const TIER_FRIEND := 2

const NEWS_KINDS := ["expedition", "recruit", "camp", "duel", "wedding"]
## 同一营历日多件大事时保留更醒目者（数值越大越优先）
const NEWS_PRIORITY := {"expedition": 1, "recruit": 2, "camp": 3, "duel": 4, "wedding": 5}

static var NEWS_LINES: Dictionary:
	get:
		return Catalog.table("camp_npcs", "news_lines", Catalog.EMPTY_DICTIONARY)


static func tier_of(bond_level: int) -> int:
	if bond_level >= 4:
		return TIER_FRIEND
	if bond_level >= 2:
		return TIER_FAMILIAR
	return TIER_STRANGER


static func tier_line(npc_id: String, bond_level: int) -> String:
	var row: Array = Catalog.neighbor(npc_id).get("bond_lines", [])
	if row.size() < 3:
		return ""
	return String(row[tier_of(bond_level)])


static func poke_lines(npc_id: String) -> Array[String]:
	var out: Array[String] = []
	var row: Array = Catalog.neighbor(npc_id).get("bond_lines", [])
	for i in range(3, row.size()):
		out.append(String(row[i]))
	return out


static func news_line(kind: String, group: String) -> String:
	if kind == "wedding":
		return Stories.wedding_news_line(group)
	var block: Dictionary = NEWS_LINES.get(kind, {})
	return String(block.get(group, block.get("resident", "")))


static func is_valid_news(kind: String) -> bool:
	return NEWS_KINDS.has(kind)
