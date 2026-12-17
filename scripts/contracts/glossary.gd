@tool
extends RefCounted
## 全游戏统一术语读取契约。公共配置与业务记录各维护一次正式名。
##
## 命名原则：和风雅称、易懂、字数少（资材/职业/双队/情谊统一 2 字为主，场所全称 ≤ 5 字、短称 2 字）。
## 权威规范文档：docs/development/glossary.md；防漂移静态检查：python3 tools/check_glossary.py --docs。
##
## 【维护铁律（所有开发者与 AI Agent 必读）】
## 凡新增或修改任意游戏正式术语，必须同步完成三处更新：
##   1. 在公共术语数据或对应条目登记正式名，并将被替换的旧称谓加入 RETIRED_TERMS（同步维护 validate_self()）；
##   2. 同步更新权威文档 docs/development/glossary.md 及对应业务文档（通俗说明文案同步收口至 copy_catalog.gd）；
##   3. 提交或同步前必须通过 `python3 tools/check_glossary.py --docs` 与 `tests/test_runner.gd`。
## 禁止在业务模型或视图脚本中硬编码重复词表或私自改名。

static var _public: Dictionary = preload("res://data/terms.json").data


static func _strings(key: String) -> Array[String]:
	var values: Array[String] = []
	values.assign(_public.get(key, _public.buckets.get(key, [])))
	return values


static func _region_names() -> Array[String]:
	var values: Array[String] = []
	for row: Dictionary in preload("res://data/expedition/campaign.json").data.regions:
		values.append(row.name)
	return values


static func _venue_names() -> Dictionary:
	var values := {}
	for venue: String in _public.CAMP_VENUE_NAMES:
		var reference: Array = _public.CAMP_VENUE_NAMES[venue]
		values[venue] = String(_public.buckets[reference[0]][reference[1]]) + String(reference[2])
	return values


const Spacing = preload("res://scripts/contracts/copy_spacing.gd")

static var GAME_TITLE: String = _public.buckets["GAME_TITLE"]

## ── 1. 八大资材（统一 2 字，按展示顺序排列）──────────────────────────────────
static var RESOURCE_ORDER: Array[String] = _strings("RESOURCE_ORDER")

static var MATERIAL_ORDER: Array[String] = _strings("MATERIAL_ORDER")

static var RESOURCES: Dictionary = _public.buckets["RESOURCES"]

## ── 2. 六大可玩职业（角色表以职业 ID 引用）──
static var JOB_ORDER: Array[String] = _strings("JOB_ORDER")

static var JOBS: Dictionary = _public.buckets["JOBS"]

static var JOB_MATERIALS: Dictionary = _public["JOB_MATERIALS"]

## ── 3. 管理页面与营地场所（全称雅致 ≤ 5 字，短称/牌匾 2–3 字）─────────────────
static var PAGE_ORDER: Array[String] = _strings("PAGE_ORDER")

## 页面和建筑共用同一个名称，键名同时用于导航、窗口和营地。
static var PAGE_NAMES: Dictionary = _public.buckets["PAGE_NAMES"]

static var EQUIPMENT_NAME: String = _public.buckets["EQUIPMENT_NAME"]

## 本阵各厅的名称。
static var CAMP_HALLS: Dictionary = _public.buckets["CAMP_HALLS"]

## NPC 作息场所 ID 对应玩家可见的正式页面或厅名。
static var CAMP_VENUE_NAMES: Dictionary = _venue_names()

## 锻造坊和商铺的工位
static var FORGE_STATIONS: Dictionary = _public.buckets["FORGE_STATIONS"]

static var SHOP_STATIONS: Dictionary = _public.buckets["SHOP_STATIONS"]

## 聚落与核心实体名
static var SETTLEMENT_NAME: String = _public.buckets["SETTLEMENT_NAME"]
static var CAMPFIRE_NAME: String = _public.buckets["CAMPFIRE_NAME"]
static var GUILD_NAME: String = _public.buckets["GUILD_NAME"]
static var ROSTER_BOOK_NAME: String = _public.buckets["ROSTER_BOOK_NAME"]

## ── 4. 双队并行编制（统一 2 字和风）──────────────────────────────────────────
static var TEAM_NAMES: Array[String] = _strings("TEAM_NAMES")
static var TEAM_STATUS: Dictionary = _public.buckets["TEAM_STATUS"]
static var RESERVE_LABEL: String = _public.buckets["RESERVE_LABEL"]
static var RESERVE_SEAT: String = _public.buckets["RESERVE_SEAT"]

## ── 5. 邻里情谊六阶（统一称「情谊」，Lv.0–Lv.5）───────────────────────────────
static var BOND_LABEL: String = _public.buckets["BOND_LABEL"]
static var BOND_TITLES: Array[String] = _strings("BOND_TITLES")

## ── 6. 天赋五档与属性名 ──────────────────────────────────────────────────────
static var TALENT_TIERS: Dictionary = _public.buckets["TALENT_TIERS"]

static var STATS: Dictionary = _public.buckets["STATS"]

## ── 7. 统一操作动词（按钮短文案，单动词 ≤ 4 字）───────────────────────────────
static var VERBS: Dictionary = _public.buckets["VERBS"]

## ── 8. 行囊、商铺与锻造坊的物品正式名────
static var CHARACTERS: Dictionary = _character_terms()
static var OCCASIONS: Dictionary = _named_rows(preload("res://data/occasions.json").data, "name")
static var _npc_rows: Dictionary = preload("res://data/camp_npcs.json").data
static var ITEMS: Dictionary = _named_rows(preload("res://data/bag_shop.json").data.items, "name")


static func _character_terms() -> Dictionary:
	var names := {}
	var rows: Dictionary = preload("res://data/characters.json").data
	for id: String in rows:
		names[id] = rows[id].name
	return names


static func _named_rows(rows: Array, field: String) -> Dictionary:
	var names := {}
	for row: Dictionary in rows:
		names[row.id] = row.get(field, "")
	return names

# 刀铭配方基础名。实体刀铭名称由 CopyFormat.inscription_name() 加上阶数。
static var INSCRIPTIONS: Dictionary = _named_rows(preload("res://data/forge_workshop.json").data.inscriptions, "name")

static var OILS: Dictionary = _named_rows(preload("res://data/forge_workshop.json").data.oils, "name")

static var DOCTRINES: Dictionary = _named_rows(preload("res://data/forge_workshop.json").data.doctrines, "name")

## ── 9. 36 件挚友信物正式名（零资材撞词）──────────────────────
static var KEEPSAKES: Dictionary = _named_rows(_npc_rows.keepsakes, "name")

## ── 10. 36 位营地邻里正式姓名与头衔（姓名全局唯一、头衔统一 4 字）──────────────
static var NPC_GROUP_NAMES: Dictionary = _public.buckets.NPC_GROUP_NAMES

static var NPC_NAMES: Dictionary = _named_rows(_npc_rows.neighbors, "name")

static var NPC_TITLES: Dictionary = _named_rows(_npc_rows.neighbors, "title")

## ── 11. 十大远征地域正式名（统一 2 字和风）────────────────────────────────────
static var REGIONS: Array[String] = _region_names()

## ── 12. 淘汰漂移词映射（供静态检查脚本与单测共享，严禁回流至界面文案）─────────
static var RETIRED_TERMS: Dictionary = _public["RETIRED_TERMS"]

## These words are retired as navigation labels. In running prose they can
## still describe a deed or the act of martial practice.
static var RETIRED_STANDALONE_PAGE_NAMES: Array = _public["RETIRED_STANDALONE_PAGE_NAMES"]
static var _retired_page_label_pattern := RegEx.create_from_string("(?<!\\p{Han})(?:功绩|演武)(?!\\p{Han})|(?:功绩|演武)(?=页面|入口|按钮|牌匾|窗口|界面)")


static func has_retired_term(text: String, term: String) -> bool:
	if term in RETIRED_STANDALONE_PAGE_NAMES:
		for hit in _retired_page_label_pattern.search_all(text):
			if hit.get_string() == term:
				return true
		return false
	if term == "万屋":
		return text.replace(NPC_TITLES["innkeeper_osuzu"], "").contains(term)
	return text.contains(term)


## Resolves explicit references before any caller fills positional or named parameters.
static var _term_pattern := RegEx.create_from_string("\\[\\[term:([A-Z_]+)(?:/([a-zA-Z0-9_]+(?:/[a-zA-Z0-9_]+)*))?\\]\\]")
static var _term_sources: Dictionary = _public.buckets.merged({
	"CAMP_VENUE_NAMES": CAMP_VENUE_NAMES,
	"ITEMS": ITEMS, "CHARACTERS": CHARACTERS, "OCCASIONS": OCCASIONS,
	"INSCRIPTIONS": INSCRIPTIONS, "OILS": OILS, "DOCTRINES": DOCTRINES,
	"KEEPSAKES": KEEPSAKES, "NPC_NAMES": NPC_NAMES, "NPC_TITLES": NPC_TITLES,
	"REGIONS": REGIONS,
})


const COPY_ICON_PATTERN := "\\[\\[icon:([a-z0-9_]+(?:/[a-z0-9_]+)*(?::[a-z0-9_]+)?)(?:\\|([^\\[\\]\\r\\n]+))?\\]\\]"
static var _icon_pattern := RegEx.create_from_string(COPY_ICON_PATTERN)


static var RESOURCE_NOTES: Dictionary = resolve_copy_data(preload("res://data/copy/resource_notes.json").data)

static var RESOURCE_SHORT_TIPS: Dictionary = resolve_copy_data(preload("res://data/copy/resource_tooltips.json").data)



static func resolve_copy(text: String, keep_icons := false) -> String:
	var resolved := Spacing.resolve_levels(Spacing.replace_legacy(_resolve_copy_terms(text)))
	if not keep_icons and resolved.contains("[[icon:"):
		for token in _icon_pattern.search_all(resolved):
			var id := token.get_string(1)
			resolved = resolved.replace(token.get_string(), icon_alt(id, token.get_string(2)))
	return resolved


static func icon_alt(id: String, supplied := "") -> String:
	if not supplied.is_empty():
		return supplied
	return String(RESOURCES.get(id.trim_prefix("resources/"), ""))


static func _resolve_copy_terms(text: String) -> String:
	if not text.contains("[[term:"):
		return text
	var output := ""
	var index := 0
	for reference in _term_pattern.search_all(text):
		var key := reference.get_string(2)
		var source: Variant = _term_sources.get(reference.get_string(1))
		var value: Variant = null
		if source is Dictionary:
			value = source.get(key)
		elif source is Array and key.is_valid_int() and key == str(key.to_int()) and key.to_int() < source.size():
			value = source[key.to_int()]
		elif source is String and key.is_empty():
			value = source
		output += text.substr(index, reference.get_start() - index)
		if value == null:
			push_error("Unknown copy term " + reference.get_string())
		output += reference.get_string() if value == null else String(value)
		index = reference.get_end()
	return output + text.substr(index)


static func resolve_copy_data(data: Variant) -> Variant:
	if data is String:
		return resolve_copy(data)
	if data is Dictionary:
		var resolved := {}
		for key in data:
			resolved[key] = resolve_copy_data(data[key])
		return resolved
	if data is Array:
		return data.map(resolve_copy_data)
	return data


static func is_known_resource(id: String) -> bool:
	return RESOURCES.has(id)


static func resource_name(id: String) -> String:
	return String(RESOURCES.get(id, id))


static func resource_note(id: String) -> String:
	return String(RESOURCE_NOTES.get(id, ""))


static func resource_tip(id: String) -> String:
	return String(RESOURCE_SHORT_TIPS.get(id, resource_name(id)))


## 供 ResourceText 内联图标匹配使用的正则：排除「琥珀挂坠」「琥珀石像」「琥珀清酒」与旧称「柴犬琥珀」误匹配。
static func resource_regex_pattern() -> String:
	return "(?<!柴犬)(金币|木材|铁锭|兽皮|星尘|灵灰|琥珀|秘银)(?!挂坠|根付|石像|清酒)"


static func is_known_job(id: String) -> bool:
	return JOBS.has(id)


static func job_name(id: String) -> String:
	return String(JOBS.get(id, id))


static func job_material(id: String) -> String:
	return String(JOB_MATERIALS.get(id, ""))


static func page_name(key: String) -> String:
	return String(PAGE_NAMES.get(key, key))


static func page_names_map() -> Dictionary:
	return PAGE_NAMES.duplicate()


static func window_title(page_key: String) -> String:
	return Spacing.join_parts([GAME_TITLE, page_name(page_key)])


static func camp_hall_name(room_key: String) -> String:
	if room_key == "shop":
		return page_name("shop")
	return String(CAMP_HALLS.get(room_key, room_key))


static func camp_venue_name(venue_id: String) -> String:
	return String(CAMP_VENUE_NAMES.get(venue_id, SETTLEMENT_NAME))


static func forge_station_name(station_key: String) -> String:
	return String(FORGE_STATIONS.get(station_key, station_key))


static func shop_station_name(station_key: String) -> String:
	return String(SHOP_STATIONS.get(station_key, station_key))


static func team_name(index: int) -> String:
	if index >= 0 and index < TEAM_NAMES.size():
		return TEAM_NAMES[index]
	return "第 %d 队" % (index + 1)


static func team_lineup_caption(index: int) -> String:
	return "%s出阵" % team_name(index)


static func team_member_taken_reason(index: int) -> String:
	return "该成员已在%s" % team_name(index)


static func team_stage_busy_reason(index: int) -> String:
	return "%s正在此关交战" % team_name(index)


static func bond_title(level: int) -> String:
	return BOND_TITLES[clampi(level, 0, BOND_TITLES.size() - 1)]


static func team_status(id: String) -> String:
	return String(TEAM_STATUS.get(id, ""))


static func talent_tier_name(tier_id: String) -> String:
	return String(TALENT_TIERS.get(tier_id, tier_id))


static func stat_name(stat_id: String) -> String:
	return String(STATS.get(stat_id, stat_id))


static func verb(action_key: String) -> String:
	return String(VERBS.get(action_key, action_key))


static func item_name(item_id: String) -> String:
	return String(ITEMS.get(item_id, item_id))


static func inscription_name(kind_id: String) -> String:
	return String(INSCRIPTIONS.get(kind_id, kind_id))


static func oil_name(oil_id: String) -> String:
	return String(OILS.get(oil_id, oil_id))


static func doctrine_name(doc_id: String) -> String:
	return String(DOCTRINES.get(doc_id, doc_id))


static func keepsake_name(ks_id: String) -> String:
	return String(KEEPSAKES.get(ks_id, ks_id))


static func npc_name(npc_id: String) -> String:
	return String(NPC_NAMES.get(npc_id, npc_id))


static func npc_title(npc_id: String) -> String:
	return String(NPC_TITLES.get(npc_id, ""))


static func npc_display(npc_id: String) -> String:
	var n := npc_name(npc_id)
	var t := npc_title(npc_id)
	return Spacing.join_parts([n, t]) if not t.is_empty() else n


static func region_name(index: int) -> String:
	if index >= 0 and index < REGIONS.size():
		return REGIONS[index]
	return "第 %d 域" % (index + 1)


## 契约自检：确保词典完整、无空值、无重名且正式词不落入淘汰词清单。
static func validate_self() -> Array[String]:
	var errors: Array[String] = []
	for rid in RESOURCE_ORDER:
		if not RESOURCES.has(rid) or String(RESOURCES[rid]).is_empty():
			errors.append("missing resource term: " + rid)
		if not RESOURCE_NOTES.has(rid) or not RESOURCE_SHORT_TIPS.has(rid):
			errors.append("missing resource note/tip: " + rid)
	for jid in JOB_ORDER:
		if not JOBS.has(jid) or String(JOBS[jid]).is_empty():
			errors.append("missing job term: " + jid)
		if not RESOURCES.has(String(JOB_MATERIALS.get(jid, ""))):
			errors.append("invalid job material mapping: " + jid)
	for pid in PAGE_ORDER:
		if not PAGE_NAMES.has(pid) or page_name(pid).is_empty():
			errors.append("missing page term: " + pid)
	if TEAM_NAMES.size() < 2:
		errors.append("TEAM_NAMES must define at least 2 teams")
	if BOND_TITLES.size() != 6:
		errors.append("BOND_TITLES must define 6 tiers (0..5)")
	if REGIONS.size() != 20:
		errors.append("REGIONS must define 20 expedition regions")
	if ITEMS.is_empty():
		errors.append("ITEMS is empty")
	if NPC_NAMES.is_empty() or NPC_TITLES.size() != NPC_NAMES.size():
		errors.append("NPC names and titles must match")
	var res_set := {}
	for rv in RESOURCES.values():
		res_set[String(rv)] = true
	var seen_npc := {}
	for nid in NPC_NAMES:
		var nm := String(NPC_NAMES[nid])
		if nm.is_empty() or seen_npc.has(nm):
			errors.append("duplicate/empty NPC name: " + nm)
		seen_npc[nm] = true
		if res_set.has(nm):
			errors.append("NPC name collides with resource: " + nm)
		var nt := String(NPC_TITLES.get(nid, ""))
		if nt.length() != 4:
			errors.append("NPC title must be 4 chars: %s -> %s" % [nid, nt])
	var seen_item := {}
	for iid in ITEMS:
		var inm := String(ITEMS[iid])
		if inm.strip_edges().is_empty() or seen_item.has(inm):
			errors.append("item name must be nonempty and unique: %s -> %s" % [iid, inm])
		seen_item[inm] = true
	var seen_ks := {}
	for kid in KEEPSAKES:
		var knm := String(KEEPSAKES[kid])
		if knm.strip_edges().is_empty() or seen_ks.has(knm):
			errors.append("keepsake name must be nonempty and unique: %s -> %s" % [kid, knm])
		seen_ks[knm] = true
		for rv in res_set:
			if knm.contains(String(rv)):
				errors.append("keepsake name contains resource word '%s': %s" % [String(rv), knm])
	# Verify no canonical value collides with a retired term.
	var canonical_values: Array[String] = []
	for d in [RESOURCES, JOBS, PAGE_NAMES, CAMP_HALLS, CAMP_VENUE_NAMES, FORGE_STATIONS, SHOP_STATIONS, TALENT_TIERS, STATS, VERBS, ITEMS, INSCRIPTIONS, OILS, DOCTRINES, KEEPSAKES, NPC_NAMES, NPC_TITLES]:
		for v in (d as Dictionary).values():
			canonical_values.append(String(v))
	for v in TEAM_NAMES:
		canonical_values.append(v)
	for v in BOND_TITLES:
		canonical_values.append(v)
	for v in REGIONS:
		canonical_values.append(v)
	for cv in canonical_values:
		if RETIRED_TERMS.has(cv):
			errors.append("canonical term collides with RETIRED_TERMS: " + cv)
	return errors
