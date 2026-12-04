@tool
extends RefCounted
## 从 data/copy/ 分用途读取共用说明、操作反馈和物品描述。
## 写作规则与模板维护方式见 docs/development/glossary.md。

const Glossary = preload("res://scripts/contracts/glossary.gd")

## ── 1. 全局帮助、弹窗与设置引导 ────────────────────────────────────────────
const HELP_SOURCE = preload("res://data/copy/help.json")
static var HELP: Dictionary = Glossary.resolve_copy_data(HELP_SOURCE.data)

## ── 2. 行囊说明与空态引导 ──────────────────────────────────────────────
const BAG_SOURCE = preload("res://data/copy/bag.json")
static var BAG: Dictionary = Glossary.resolve_copy_data(BAG_SOURCE.data)

## ── 3. 商铺说明与空态引导 ──────────────────────────────────────────────
static var SHOP: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/shop.json").data)

## ── 4. 锻造坊说明（工位解锁 + 6 刀铭 + 4 工坊技艺 + 4 药油）───────────────
static var FORGE: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/forge.json").data)

static var INSCRIPTION_DESCS: Dictionary = _forge_descriptions("inscriptions")

static var DOCTRINE_DESCS: Dictionary = _forge_descriptions("doctrines")

static var OIL_DESCS: Dictionary = _forge_descriptions("oils")

static func _forge_descriptions(table: String) -> Dictionary:
	var descriptions := {}
	for row: Dictionary in preload("res://data/forge_workshop.json").data[table]:
		descriptions[row.id] = Glossary.resolve_copy(row.desc)
	return descriptions


## ── 5. 本阵、远征与历书界面说明 ────────────────────────────────────────────
const CAMP_SOURCE = preload("res://data/copy/camp.json")
static var CAMP: Dictionary = Glossary.resolve_copy_data(CAMP_SOURCE.data)

static var EXPEDITION: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/expedition.json").data)

static var ALMANAC: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/almanac.json").data)

## ── 6. 玩家操作反馈与拦截说明（GameModel）──────────────────────────────────
## Keys are stable across locales. Chinese templates are the shipped fallback.
static var ACTION_ERRORS: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/action_errors.json").data)


static func action_reason(code: StringName, args: Array = []) -> String:
	if code == &"":
		return ""
	var translated := TranslationServer.translate(code)
	var template := Glossary.resolve_copy(String(translated)) if translated != code else String(ACTION_ERRORS.get(code, ""))
	return template % args if not template.is_empty() and not args.is_empty() else template


const FEEDBACK_SOURCE = preload("res://data/copy/feedback.json")
static var FEEDBACK: Dictionary = Glossary.resolve_copy_data(FEEDBACK_SOURCE.data)


static func feedback_for_rich_text(key: String) -> String:
	return Glossary.resolve_copy(FEEDBACK_SOURCE.data[key], true)

## ── 7. 资材与 92 款物品统一通俗说明（BagShop 与 CodexItemCatalog 唯一共享）──
static var MATERIAL_DESCS: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/material_descs.json").data)

static var _item_desc_source: Dictionary = _item_descriptions()
static var ITEM_DESCS: Dictionary = Glossary.resolve_copy_data(_item_desc_source)


static func _item_descriptions() -> Dictionary:
	var descriptions := {}
	for row: Dictionary in preload("res://data/bag_shop.json").data.items:
		descriptions[row.id] = row.desc
	return descriptions


static func bag_tooltip(key: String) -> String:
	return Glossary.resolve_copy(String(BAG_SOURCE.data[key]), true)


static func camp_tooltip(key: String) -> String:
	return Glossary.resolve_copy(String(CAMP_SOURCE.data[key]), true)


static func help_tooltip(key: String) -> String:
	return Glossary.resolve_copy(String(HELP_SOURCE.data[key]), true)


## Preserve an explicit icon only when the view is displaying the authored description.
static func item_desc_template(item_id: String) -> String:
	return Glossary.resolve_copy(String(_item_desc_source.get(item_id, "")), true)


static func item_desc_for_rich_text(item_id: String, fallback: String) -> String:
	var source := String(_item_desc_source.get(item_id, ""))
	if source.contains("[[icon:") and fallback == item_desc(item_id):
		return Glossary.resolve_copy(source, true)
	return fallback


static func item_desc(item_id: String) -> String:
	return String(ITEM_DESCS.get(item_id, ""))


static func material_desc(mat_id: String, metal_period_text := "") -> String:
	var description := String(MATERIAL_DESCS.get(mat_id, ""))
	return description % metal_period_text if mat_id == "metal" else description


static func inscription_desc(kind_id: String) -> String:
	return String(INSCRIPTION_DESCS.get(kind_id, ""))


static func doctrine_desc(doc_id: String) -> String:
	return String(DOCTRINE_DESCS.get(doc_id, ""))


static func oil_desc(oil_id: String) -> String:
	return String(OIL_DESCS.get(oil_id, ""))


## 契约自检：确认文案表齐全、无空值、单条简洁不啰嗦且零淘汰词。
static func validate_self() -> Array[String]:
	var errors: Array[String] = []
	for iid in Glossary.ITEMS:
		if not ITEM_DESCS.has(iid) or String(ITEM_DESCS[iid]).is_empty():
			errors.append("missing CopyCatalog.ITEM_DESCS: " + iid)
	for kid in Glossary.INSCRIPTIONS:
		if not INSCRIPTION_DESCS.has(kid) or String(INSCRIPTION_DESCS[kid]).is_empty():
			errors.append("missing CopyCatalog.INSCRIPTION_DESCS: " + kid)
	for did in Glossary.DOCTRINES:
		if not DOCTRINE_DESCS.has(did) or String(DOCTRINE_DESCS[did]).is_empty():
			errors.append("missing CopyCatalog.DOCTRINE_DESCS: " + did)
	for oid in Glossary.OILS:
		if not OIL_DESCS.has(oid) or String(OIL_DESCS[oid]).is_empty():
			errors.append("missing CopyCatalog.OIL_DESCS: " + oid)
	for mid in ["wood", "iron", "hide", "dust", "ash", "amber", "metal"]:
		if not MATERIAL_DESCS.has(mid) or String(MATERIAL_DESCS[mid]).is_empty():
			errors.append("missing CopyCatalog.MATERIAL_DESCS: " + mid)
	var tables := [HELP, BAG, SHOP, FORGE, CAMP, EXPEDITION, ALMANAC, FEEDBACK, MATERIAL_DESCS, ITEM_DESCS, INSCRIPTION_DESCS, DOCTRINE_DESCS, OIL_DESCS]
	for tbl in tables:
		for k in (tbl as Dictionary):
			var txt := String(tbl[k])
			if txt.is_empty():
				errors.append("empty copy entry: " + String(k))
			if txt.length() > 75:
				errors.append("copy entry too verbose (>75 chars): %s (%d)" % [String(k), txt.length()])
			for bad in Glossary.RETIRED_TERMS:
				if Glossary.has_retired_term(txt, String(bad)):
					errors.append("copy entry '%s' contains retired term '%s'" % [String(k), String(bad)])
	return errors
