extends RefCounted
## 四种功能物品的预备与消耗契约。预备只写状态，实际生效点才扣库存。
## 本模块不引用 BagShop / CampHub，避免商行与营地中枢之间的预加载环。

const Expedition = preload("res://scripts/models/expedition.gd")
const CharacterNames = preload("res://scripts/models/character_names.gd")

const SCOUT := "wind_reading_feather"
const MEDKIT := "field_medkit"
const ORDER := "merchant_order_tag"
const BENTO := "hanami_bento"
const SUPPLY_IDS := [SCOUT, MEDKIT, ORDER, BENTO]
const ORDER_CATEGORIES := ["supplies", "gifts"]


static func default_preparations() -> Array:
	return [
		{"stage": "", "scout": false, "medkit": false, "bento": ""},
		{"stage": "", "scout": false, "medkit": false, "bento": ""},
	]


static func ensure_state(state: Dictionary) -> Dictionary:
	if not state.get("inventory") is Dictionary:
		state["inventory"] = {}
	var inv: Dictionary = state.inventory
	if not inv.get("items") is Dictionary:
		inv["items"] = {}
	if not inv.get("stats") is Dictionary:
		inv["stats"] = {"used_total": 0, "curios_found": 0}
	if not inv.get("expedition_prep") is Array:
		inv["expedition_prep"] = default_preparations()
	var rows: Array = inv.expedition_prep
	while rows.size() < 2:
		rows.append({"stage": "", "scout": false, "medkit": false, "bento": ""})
	for i in mini(rows.size(), 2):
		if not rows[i] is Dictionary:
			rows[i] = {"stage": "", "scout": false, "medkit": false, "bento": ""}
		var row: Dictionary = rows[i]
		row["stage"] = String(row.get("stage", ""))
		row["scout"] = bool(row.get("scout", false))
		row["medkit"] = bool(row.get("medkit", false))
		row["bento"] = String(row.get("bento", ""))
	return inv


static func _qty(state: Dictionary, item_id: String) -> int:
	var inv := ensure_state(state)
	return maxi(0, int((inv.items as Dictionary).get(item_id, 0)))


static func _consume(state: Dictionary, item_id: String) -> bool:
	var inv := ensure_state(state)
	var items: Dictionary = inv.items
	if int(items.get(item_id, 0)) <= 0:
		return false
	items[item_id] = int(items[item_id]) - 1
	if int(items[item_id]) <= 0:
		items.erase(item_id)
	var stats: Dictionary = inv.stats
	stats["used_total"] = int(stats.get("used_total", 0)) + 1
	return true


static func prep_for(state: Dictionary, team: int, stage_id: String) -> Dictionary:
	if team < 0 or team >= 2:
		return {}
	var row: Dictionary = ensure_state(state).expedition_prep[team]
	if String(row.get("stage", "")) != stage_id or Expedition.index_of_id(stage_id) < 0:
		return {"stage": stage_id, "scout": false, "medkit": false, "bento": ""}
	return row


static func bind_stage(state: Dictionary, team: int, stage_id: String) -> void:
	if team < 0 or team >= 2:
		return
	var inv := ensure_state(state)
	var row: Dictionary = inv.expedition_prep[team]
	if String(row.get("stage", "")) == stage_id:
		return
	inv.expedition_prep[team] = {"stage": stage_id, "scout": false, "medkit": false, "bento": ""}


static func _context(model: RefCounted) -> Dictionary:
	if model != null and model.has_method("_camp_hub_context"):
		return model._camp_hub_context()
	return {}


static func _parse_team_stage(target: String) -> Dictionary:
	var parts := target.split(":")
	if parts.size() < 2 or not String(parts[0]).is_valid_int():
		return {}
	var team := int(parts[0])
	var stage_id := String(parts[1])
	if team < 0 or team >= 2 or Expedition.index_of_id(stage_id) < 0:
		return {}
	return {"team": team, "stage_id": stage_id, "cancel": parts.size() > 2 and String(parts[2]) == "cancel"}


static func gate(model: RefCounted, item_id: String, target: String) -> Dictionary:
	var state: Dictionary = model.state if model != null else {}
	if item_id == ORDER:
		if target == "cancel":
			return {}
		if not ORDER_CATEGORIES.has(target):
			return {"reason": GameText.interface("expedition_supplies.order_target")}
		if order_for(state).is_empty() and available_qty(state, ORDER) <= 0:
			return {"reason": GameText.interface("expedition_supplies.already_reserved")}
		return {}
	var parsed := _parse_team_stage(target)
	if parsed.is_empty():
		return {"reason": GameText.interface("expedition_supplies.stage_target")}
	if bool(parsed.cancel):
		return {}
	if not SUPPLY_IDS.has(item_id):
		return {"reason": GameText.interface("expedition_supplies.stage_target")}
	if item_id == BENTO:
		var ctx := _context(model)
		if String(ctx.get("occasion_kind", "")) != "festival" or String(ctx.get("occasion_id", "")).is_empty():
			return {"reason": GameText.interface("expedition_supplies.festival_required")}
	if available_qty(state, item_id, int(parsed.team)) <= 0:
		return {"reason": GameText.interface("expedition_supplies.already_reserved")}
	return {}


static func apply(model: RefCounted, item_id: String, target: String) -> Dictionary:
	var state: Dictionary = model.state
	if item_id == ORDER:
		var shop: Dictionary = state.shop
		if target == "cancel":
			shop["order"] = {}
			return {"ok": true, "used": 0, "note": GameText.interface("expedition_supplies.order_cancelled")}
		shop["order"] = {"category": target}
		var order_note := GameText.interface("expedition_supplies.order_note_supplies") if target == "supplies" else GameText.interface("expedition_supplies.order_note_gifts")
		return {"ok": true, "used": 0, "note": order_note}
	var parsed := _parse_team_stage(target)
	var team := int(parsed.team)
	var stage_id := String(parsed.stage_id)
	var inv := ensure_state(state)
	if String((inv.expedition_prep[team] as Dictionary).get("stage", "")) != stage_id:
		bind_stage(state, team, stage_id)
	var row: Dictionary = inv.expedition_prep[team]
	if bool(parsed.cancel):
		match item_id:
			SCOUT: row["scout"] = false
			MEDKIT: row["medkit"] = false
			BENTO: row["bento"] = ""
		return {"ok": true, "used": 0, "note": GameText.interface("expedition_supplies.cancelled")}
	row["stage"] = String(parsed.stage_id)
	var note := ""
	match item_id:
		SCOUT:
			row["scout"] = true
			note = GameText.interface("expedition_supplies.prepared_wind_reading_feather")
		MEDKIT:
			row["medkit"] = true
			note = GameText.interface("expedition_supplies.prepared_field_medkit")
		BENTO:
			row["bento"] = String(_context(model).get("occasion_id", ""))
			note = GameText.interface("expedition_supplies.prepared_hanami_bento")
	return {"ok": true, "used": 0, "note": note}


static func consume_scout(state: Dictionary, team: int, stage_id: String) -> bool:
	var row := prep_for(state, team, stage_id)
	if not bool(row.get("scout", false)):
		return false
	if not _consume(state, SCOUT):
		row["scout"] = false
		return false
	row["scout"] = false
	return true


static func medkit_options(state: Dictionary, team: int, stage_id: String) -> Dictionary:
	var row := prep_for(state, team, stage_id)
	if not bool(row.get("medkit", false)) or _qty(state, MEDKIT) <= 0:
		return {}
	return {"rescue_red": true, "rescue_fraction": 0.30}


static func consume_medkit(state: Dictionary, team: int, stage_id: String, revives: Array) -> Dictionary:
	if revives.is_empty():
		return {}
	var row := prep_for(state, team, stage_id)
	if not bool(row.get("medkit", false)) or not _consume(state, MEDKIT):
		return {}
	row["medkit"] = false
	return {"unit_id": String(revives[0].get("unit_id", "")), "wave": int(revives[0].get("wave", 0)) + 1}


static func bento_occasion(state: Dictionary, team: int, stage_id: String) -> String:
	var row := prep_for(state, team, stage_id)
	return String(row.get("bento", ""))


static func consume_bento(state: Dictionary, team: int, stage_id: String, occasion_id: String) -> bool:
	var row := prep_for(state, team, stage_id)
	if occasion_id.is_empty() or String(row.get("bento", "")) != occasion_id:
		return false
	if not _consume(state, BENTO):
		return false
	row["bento"] = ""
	return true


static func reserved_qty(state: Dictionary, item_id: String, ignore_team := -1) -> int:
	var inv := ensure_state(state)
	var reserved := 0
	for i in inv.expedition_prep.size():
		if i == ignore_team:
			continue
		var raw: Variant = inv.expedition_prep[i]
		if not raw is Dictionary:
			continue
		if item_id == SCOUT and bool(raw.get("scout", false)):
			reserved += 1
		elif item_id == MEDKIT and bool(raw.get("medkit", false)):
			reserved += 1
		elif item_id == BENTO and not String(raw.get("bento", "")).is_empty():
			reserved += 1
	if item_id == ORDER and not order_for(state).is_empty():
		reserved += 1
	return reserved


static func available_qty(state: Dictionary, item_id: String, ignore_team := -1) -> int:
	return maxi(0, _qty(state, item_id) - reserved_qty(state, item_id, ignore_team))


static func order_for(state: Dictionary) -> Dictionary:
	var shop: Dictionary = state.get("shop", {})
	var order: Variant = shop.get("order", {})
	if not order is Dictionary:
		return {}
	var category := String(order.get("category", ""))
	return {"category": category} if ORDER_CATEGORIES.has(category) else {}


static func consume_order(state: Dictionary) -> String:
	var shop: Dictionary = state.get("shop", {})
	var order := order_for(state)
	if order.is_empty():
		shop["order"] = {}
		return ""
	shop["order"] = {}
	var category := String(order.category)
	return category if _consume(state, ORDER) else ""


static func scout_preview(stage_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var index := Expedition.index_of_id(stage_id)
	var template := Expedition.template_of(index)
	for wave_i in template.get("waves", []).size():
		var wave: Dictionary = template.waves[wave_i]
		var groups := {}
		var order: Array[String] = []
		for enemy in wave.get("enemies", []):
			var boss := bool(enemy.get("boss", false))
			var visual := Expedition.enemy_visual(index, String(enemy.get("class_id", "")), boss)
			var key := visual + ("#boss" if boss else "")
			if not groups.has(key):
				groups[key] = {"name": CharacterNames.title(visual), "quantity": 0, "cells": [], "boss": boss}
				order.append(key)
			groups[key]["quantity"] = int(groups[key].quantity) + 1
			var cell: Array = enemy.get("cell", [0, 0])
			groups[key].cells.append(Vector2i(int(cell[0]), int(cell[1])))
		var enemies: Array[Dictionary] = []
		for key in order:
			enemies.append(groups[key])
		out.append({"wave": wave_i + 1, "enemies": enemies})
	return out


static func preparation_snapshot(model: RefCounted, team: int, stage_id: String, scouted_stage := "") -> Dictionary:
	var state: Dictionary = model.state
	var row := prep_for(state, team, stage_id)
	var scout := bool(row.get("scout", false))
	var scouted := not stage_id.is_empty() and scouted_stage == stage_id
	var ctx := _context(model)
	var festival := String(ctx.get("occasion_kind", "")) == "festival" and not String(ctx.get("occasion_id", "")).is_empty()
	return {
		"team": team, "stage_id": stage_id,
		"scout": scout, "scouted": scouted, "medkit": bool(row.get("medkit", false)),
		"bento": not String(row.get("bento", "")).is_empty(),
		"bento_occasion": String(row.get("bento", "")),
		"festival": festival, "occasion_name": String(ctx.get("occasion_name", "")),
		"scout_waves": scout_preview(stage_id) if scouted else [],
		"owned": {SCOUT: _qty(state, SCOUT), MEDKIT: _qty(state, MEDKIT), BENTO: _qty(state, BENTO)},
		"available": {
			SCOUT: available_qty(state, SCOUT, team),
			MEDKIT: available_qty(state, MEDKIT, team),
			BENTO: available_qty(state, BENTO, team),
		},
	}
