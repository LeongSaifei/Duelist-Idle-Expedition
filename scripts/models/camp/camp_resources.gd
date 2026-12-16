extends RefCounted
## 库存和资材收支。金币与木材保留顶层存储，账簿按原业务渠道记账。
const Data = preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const MAX_SAVED_BALANCE := 1_000_000_000_000


static func material_amount(state: Dictionary, mat_id: String) -> int:
	if mat_id == "metals": return int(state.metals)
	if mat_id == "wood":
		return int(state.wood)
	return int(state.get("materials", {}).get(mat_id, 0))


static func add_material(state: Dictionary, mat_id: String, amount: int) -> void:
	if amount <= 0:
		return
	if mat_id == "wood":
		state.wood = int(state.wood) + amount
		return
	if not state.has("materials"):
		state["materials"] = {}
	state.materials[mat_id] = material_amount(state, mat_id) + amount


static func spend_material(state: Dictionary, mat_id: String, amount: int) -> bool:
	if material_amount(state, mat_id) < amount:
		return false
	if mat_id == "metals":
		state.metals = int(state.metals) - amount
	elif mat_id == "wood":
		state.wood = int(state.wood) - amount
	else:
		state.materials[mat_id] = material_amount(state, mat_id) - amount
	return true


static func workshop_shortfall(state: Dictionary, gold_need: int, mats: Dictionary) -> String:
	var missing: Array[String] = []
	if gold_need > 0 and int(state.gold) < gold_need:
		missing.append(GameText.camp_ui("camp_resources.workshop_shortfall") % (gold_need - int(state.gold)))
	for key in mats:
		_append_material_shortfall(missing, state, String(key), int(mats[key]))
	return _shortfall_reason(missing)


static func pay_workshop(state: Dictionary, ledger: EconomyLedger, gold_need: int, mats: Dictionary, note: String) -> bool:
	if int(state.gold) < gold_need:
		return false
	for mat_key in mats:
		if material_amount(state, String(mat_key)) < int(mats[mat_key]):
			return false
	var wood_spent := int(mats.get("wood", 0))
	for mat_key in mats:
		var need := int(mats[mat_key])
		if need > 0:
			spend_material(state, String(mat_key), need)
	state.gold -= gold_need
	if gold_need > 0 or wood_spent > 0:
		ledger.record("out", "workshop", gold_need, wood_spent, note)
	return true


static func bundle_shortfall(state: Dictionary, cost: Dictionary) -> String:
	var missing: Array[String] = []
	for key in cost:
		var need := int(cost[key])
		if key == "gold":
			if need > 0 and int(state.gold) < need:
				missing.append(GameText.camp_ui("camp_resources.workshop_shortfall") % (need - int(state.gold)))
		else:
			_append_material_shortfall(missing, state, String(key), need)
	return _shortfall_reason(missing)


static func pay_neighbor(state: Dictionary, ledger: EconomyLedger, cost: Dictionary, ledger_reason: String) -> void:
	var spent_gold := 0
	var spent_wood := 0
	for res_key in cost:
		var need := int(cost[res_key])
		if need <= 0:
			continue
		if res_key == "gold":
			state.gold -= need
			spent_gold += need
		elif res_key == "wood":
			state.wood -= need
			spent_wood += need
		else:
			state.materials[res_key] = maxi(0, material_amount(state, String(res_key)) - need)
	if spent_gold > 0 or spent_wood > 0:
		ledger.record("out", "npc", spent_gold, spent_wood, ledger_reason)


static func _append_material_shortfall(missing: Array[String], state: Dictionary, id: String, need: int) -> void:
	if need <= 0:
		return
	var have := material_amount(state, id)
	if have < need:
		missing.append("%s %d" % [Glossary.resource_name(id) if id == "metals" else Data.material_name(id), need - have])


static func _shortfall_reason(missing: Array[String]) -> String:
	return (GameText.camp_ui("camp_resources.shortfall_reason") + " / ".join(missing)) if not missing.is_empty() else ""
