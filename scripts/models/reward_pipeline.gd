extends RefCounted
## Credits a bundle once. The receipt is the source of truth for feedback and
## accounting. Transactions keep ownership of eligibility, payment and flavor.
const Data = preload("res://scripts/models/game_data.gd")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")
const Forge = preload("res://scripts/models/workshop/forge_workshop.gd")
const CampResources = preload("res://scripts/models/camp/camp_resources.gd")
const DailyLog = preload("res://scripts/models/camp/daily_production_log.gd")
const EconomyDeltaScript = preload("res://scripts/contracts/types/economy_delta.gd")


static func to_economy_delta(receipt: Dictionary) -> RefCounted:
	var delta := EconomyDeltaScript.from_dict({
		"gold": int(receipt.get("gold", 0)),
		"wood": int(receipt.get("wood", 0)),
		"metals": int(receipt.get("metals", 0)),
	}, StringName(String(receipt.get("source", "reward"))))
	var mats: Variant = receipt.get("materials", {})
	if mats is Dictionary:
		for mat_id in mats:
			delta.add(StringName(String(mat_id)), int(mats[mat_id]))
	return delta


static func grant_delta(model: RefCounted, delta: RefCounted, accounting := {}) -> Dictionary:
	if delta == null or not ("amounts" in delta):
		return {}
	var bundle := {"gold": 0, "wood": 0, "metals": 0, "materials": {}}
	for k: StringName in delta.amounts:
		var key := String(k)
		var amount := int(delta.amounts[k])
		if amount <= 0:
			continue
		if key in ["gold", "wood", "metals"]:
			bundle[key] = int(bundle[key]) + amount
		else:
			bundle["materials"][key] = int(bundle["materials"].get(key, 0)) + amount
	return grant(model, bundle, String(delta.channel), accounting)


static func grant(model: RefCounted, bundle: Dictionary, source_tag: String, accounting := {}) -> Dictionary:
	var policy: Dictionary = accounting.duplicate()
	if policy.get("record_daily", true) and not policy.has("day") and not policy.has("offline_window"):
		policy["day"] = model.journey_day()
	if policy.get("record_ledger", true) and not policy.has("note"):
		policy["note"] = source_tag
		policy["record_all"] = true
	var receipt := credit(model.state, model.ledger, bundle, source_tag, policy)
	if policy.get("check_achievements", true):
		model._check_achievements()
	return receipt


static func credit(state: Dictionary, ledger: EconomyLedger, bundle: Dictionary, source_tag: String,
		accounting := {}) -> Dictionary:
	var gold := maxi(0, int(bundle.get("gold", 0)))
	var wood := maxi(0, int(bundle.get("wood", 0))) + maxi(0, int(bundle.get("materials", {}).get("wood", 0)))
	var requested_metals := maxi(0, int(bundle.get("metals", 0)))
	var metals := mini(requested_metals, maxi(0, int(Data.METAL_CAP) - int(state.metals)))
	state.gold = int(state.gold) + gold
	state.wood = int(state.wood) + wood
	state.metals = int(state.metals) + metals
	var receipt := {"source": source_tag, "gold": gold, "wood": wood, "metals": metals,
		"metals_overflow": requested_metals - metals, "materials": {}, "items": {}, "oils": {}}
	for id in bundle.get("materials", {}):
		var amount := int(bundle.materials[id])
		if id != "wood" and amount > 0:
			CampResources.add_material(state, String(id), amount)
			receipt.materials[id] = amount
	for id in bundle.get("items", {}):
		var amount := BagShop.add_item(state, String(id), int(bundle.items[id]))
		if amount > 0:
			receipt.items[id] = amount
	for id in bundle.get("oils", {}):
		if Forge.oil_def(String(id)).is_empty():
			continue
		var stock: Dictionary = Forge.ensure_state(state).oils
		var before := int(stock.get(id, 0))
		var amount := mini(maxi(0, int(bundle.oils[id])), maxi(0, Forge.OIL_STOCK_CAP - before))
		if amount > 0:
			stock[id] = before + amount
			receipt.oils[id] = amount
	var any_credit: bool = metals > 0 or not receipt.materials.is_empty() or not receipt.items.is_empty() or not receipt.oils.is_empty()
	if accounting.has("note") and (gold > 0 or wood > 0 or accounting.get("record_empty", false)
			or (accounting.get("record_all", false) and any_credit)):
		ledger.record("in", source_tag, gold, wood, String(accounting.note))
	if not ledger.test_mode and (accounting.has("day") or accounting.has("offline_window")):
		var gains := {"gold": gold, "wood": wood, "metals": metals}
		if accounting.get("record_materials", true):
			gains.merge(receipt.materials)
		gains.merge(accounting.get("extra_daily", {}), true)
		if accounting.has("offline_window"):
			var window: Array = accounting.offline_window
			DailyLog.record_offline(state, float(window[0]), float(window[1]), gains)
		else:
			DailyLog.record(state, int(accounting.day), gains)
	return receipt


static func grant_neighbor(model: RefCounted, reward: Dictionary, ledger_reason: String) -> Array[String]:
	var materials := reward.duplicate()
	materials.erase("gold")
	materials.erase("wood")
	var receipt := grant(model, {"gold": reward.get("gold", 0), "wood": reward.get("wood", 0),
		"materials": materials}, "npc", {"note": ledger_reason, "record_daily": false, "check_achievements": false})
	var parts: Array[String] = []
	for key in reward:
		var amount := int(receipt.get(key, receipt.materials.get(key, 0)))
		if amount > 0:
			var name := GameText.interface("achievements.resource_name") if key == "gold" else Data.material_name(key)
			parts.append("%s ×%d" % [name, amount])
	return parts
