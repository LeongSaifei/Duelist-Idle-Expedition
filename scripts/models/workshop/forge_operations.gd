extends RefCounted
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
## 锻造坊的操作与药油胜场结算。报价和效果计算统一由 ForgeWorkshop 提供。
const Rewards = preload("res://scripts/models/reward_pipeline.gd")
const ForgeWorkshop = preload("res://scripts/models/workshop/forge_workshop.gd")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")
const Data = preload("res://scripts/models/game_data.gd")


static func smelt(model: RefCounted, from_mat: String, to_mat: String, batches := 1) -> bool:
	var state: Dictionary = model.state
	var quote := ForgeWorkshop.smelt_quote(state, from_mat, to_mat, batches)
	if not bool(quote.ok) or quote.busy or not bool(quote.fits_output):
		return false
	var mats := {from_mat: int(quote.input)}
	if not model._spend_workshop_resources(int(quote.gold), mats, GameText.forge_ui("forge_operations.smelt") % [Data.material_name(from_mat), Data.material_name(to_mat), int(quote.output)]):
		return false
	var job: Dictionary = state.forge.get("smelt_job", {})
	if state.has("five_class"):
		ForgeWorkshop.CampResources.add_material(state, to_mat, int(quote.output))
	elif job.is_empty():
		state.forge.smelt_job = {
			"target": to_mat,
			"left": batches,
			"delivered": 0,
			"unit": int(quote.unit_out),
			"progress": 0.0,
			"from": from_mat,
			"cost_in": int(quote.input),
			"cost_gold": int(quote.gold),
			"paid": batches,
		}
	else:
		# Rebase refundable costs on unfinished batches only. Keep partial work intact.
		var remaining := float(job.left) / int(job.paid)
		job.cost_in = roundi(int(job.cost_in) * remaining) + int(quote.input)
		job.cost_gold = floori(float(job.cost_gold) * int(job.left) / int(job.paid)) + int(quote.gold)
		job.left = int(job.left) + batches
		job.paid = job.left
	var block := ForgeWorkshop.ensure_state(state)
	block.stats["smelts"] = int(block.stats.get("smelts", 0)) + 1
	model._check_achievements()
	model.notify_message(GameText.forge_ui("smelt.done" if state.has("five_class") else ("forge_operations.smelt_2" if job.is_empty() else "smelt.appended")) % [int(quote.input), Data.material_name(from_mat), int(quote.output), Data.material_name(to_mat)])
	model.notify_changed()
	return true


static func advance_smelt(model: RefCounted, seconds: float) -> void:
	var state: Dictionary = model.state
	var job: Dictionary = state.forge.get("smelt_job", {})
	if job.is_empty() or seconds <= 0: return
	# Keep whole recipes for pricing. Track individual deliveries inside the first recipe.
	var unit := int(job.unit)
	var delivered := int(job.get("delivered", 0))
	var pending := int(job.left) * unit - delivered
	# Old saves measured work in whole recipes and had no partial deliveries.
	var work := float(job.progress) * (1 if job.has("delivered") else unit)
	work += seconds / ForgeWorkshop.batch_seconds(state)
	var room := ForgeWorkshop.smelt_output_room(model.material_amount(job.target))
	var amount := mini(mini(pending, room), floori(work + 1e-9))
	job.progress = clampf(work - amount, 0.0, 1.0)
	var key := String(job.target)
	var completed := delivered + amount
	job.delivered = completed % unit
	@warning_ignore("integer_division")
	job.left = int(job.left) - completed / unit
	if amount <= 0: return
	if job.left == 0: state.forge.erase("smelt_job")
	Rewards.grant(model, {"materials": {key: amount}}, "workshop",
		{"note": GameText.forge_ui("forge_operations.smelt.note") % [Data.material_name(key), amount], "record_daily": false, "check_achievements": false})
	model.notify_changed()


## 终止未完成的转料：剩余份数尚未交付，按份退回已扣的原料与金币。
static func cancel_smelt(model: RefCounted) -> bool:
	var state: Dictionary = model.state
	var job: Dictionary = state.forge.get("smelt_job", {})
	if job.is_empty():
		return false
	var unit := int(job.unit)
	var left := int(job.left) * unit - int(job.get("delivered", 0))
	var paid := maxi(1, int(job.get("paid", 0))) * unit
	var from_mat := String(job.get("from", ""))
	var refund_in := int(floor(float(job.get("cost_in", 0)) * float(left) / float(paid)))
	var refund_gold := int(floor(float(job.get("cost_gold", 0)) * float(left) / float(paid)))
	state.forge.erase("smelt_job")
	var refunded: Array[String] = []
	if refund_in > 0 and not from_mat.is_empty():
		refunded.append("%s ×%d" % [Data.material_name(from_mat), refund_in])
	if refund_gold > 0:
		refunded.append("%s ×%d" % [GameText.interface("achievements.resource_name"), refund_gold])
	if not refunded.is_empty():
		var bundle := {"materials": {from_mat: refund_in}}
		if refund_gold > 0:
			bundle["gold"] = refund_gold
		Rewards.grant(model, bundle, "workshop",
			{"note": GameText.forge_ui("forge_operations.cancel_smelt.note"), "record_daily": false, "check_achievements": false})
		model.notify_message(GameText.forge_ui("forge_operations.cancel_smelt") % "、".join(refunded))
	else:
		model.notify_message(GameText.forge_ui("forge_operations.cancel_smelt_2"))
	model.notify_changed()
	return true


static func craft_inscription(model: RefCounted, kind: String) -> bool:
	var state: Dictionary = model.state
	var block := ForgeWorkshop.ensure_state(state)
	var cost := ForgeWorkshop.inscription_cost(state, kind, 1)
	if cost.is_empty() or int(state.camp) < int(cost.camp) or (block.inscriptions as Array).size() >= ForgeWorkshop.MAX_INSCRIPTIONS:
		return false
	var label := ForgeWorkshop.inscription_label({"kind": kind, "tier": 1})
	if not _pay_inscription_cost(model, cost, CopyCatalog.FORGE["craft_inscription_ledger_fmt"] % label):
		return false
	var uid := int(block.get("next_uid", 1))
	block["next_uid"] = uid + 1
	var entry := {"uid": uid, "kind": kind, "tier": 1, "owner": ""}
	(block.inscriptions as Array).append(entry)
	block.stats["inscriptions_forged"] = int(block.stats.get("inscriptions_forged", 0)) + 1
	var cal_ctx := Data.Calendar.context_of(model)
	var quench_mat := ""
	if bool(cal_ctx.get("quench_weather", false)):
		var cost_mats: Dictionary = cost.get("mats", {})
		for mk in cost_mats:
			if int(cost_mats[mk]) >= 1:
				quench_mat = String(mk)
				break
	if not quench_mat.is_empty():
		model._add_material(quench_mat, 1)
	model._check_achievements()
	if not quench_mat.is_empty():
		model.notify_message(GameText.forge_ui("forge_operations.craft_inscription_quench") % [ForgeWorkshop.inscription_label(entry), Data.material_name(quench_mat)])
	else:
		model.notify_message(GameText.forge_ui("forge_operations.craft_inscription") % ForgeWorkshop.inscription_label(entry))
	model.notify_changed()
	return true


static func upgrade_inscription(model: RefCounted, uid: int) -> bool:
	var state: Dictionary = model.state
	var item := ForgeWorkshop.inscription_by_uid(state, uid)
	if item.is_empty():
		return false
	var owner := String(item.get("owner", ""))
	if not owner.is_empty() and model.member_expedition_locked(owner):
		return false
	var cur_tier := int(item.get("tier", 1))
	if cur_tier >= ForgeWorkshop.MAX_INSCRIPTION_TIER:
		return false
	var next_tier := cur_tier + 1
	var cost := ForgeWorkshop.inscription_cost(state, String(item.kind), next_tier)
	if cost.is_empty() or int(state.camp) < int(cost.camp):
		return false
	if not _pay_inscription_cost(model, cost, GameText.forge_ui("forge_operations.upgrade_inscription") % [ForgeWorkshop.inscription_label(item), next_tier]):
		return false
	item["tier"] = next_tier
	model.notify_message(GameText.forge_ui("forge_operations.upgrade_inscription_2") % ForgeWorkshop.inscription_label(item))
	model.notify_changed()
	return true


static func _pay_inscription_cost(model: RefCounted, cost: Dictionary, note: String) -> bool:
	if not model._spend_workshop_resources(int(cost.gold), cost.mats, note):
		return false
	if bool(cost.get("tempered", false)):
		var inventory := BagShop.ensure_inventory(model.state)
		inventory.charms["temper_ready"] = maxi(0, int(inventory.charms.get("temper_ready", 0)) - 1)
	return true


static func equip_inscription(model: RefCounted, uid: int, member_id: String) -> bool:
	var state: Dictionary = model.state
	var item := ForgeWorkshop.inscription_by_uid(state, uid)
	if item.is_empty():
		return false
	var prev_owner := String(item.get("owner", ""))
	if not prev_owner.is_empty() and model.member_expedition_locked(prev_owner):
		return false
	if not member_id.is_empty():
		if model.member_by_id(member_id).is_empty() or model.member_expedition_locked(member_id):
			return false
		var existing := ForgeWorkshop.inscription_of_member(state, member_id)
		if not existing.is_empty() and int(existing.uid) != uid:
			existing["owner"] = ""
	item["owner"] = member_id
	if not member_id.is_empty():
		model._check_achievements()
		model.notify_message(GameText.forge_ui("forge_operations.equip_inscription") % [String(model.hero_of(member_id).name), ForgeWorkshop.inscription_label(item)])
	else:
		model.notify_message(GameText.forge_ui("forge_operations.equip_inscription_2") % ForgeWorkshop.inscription_label(item))
	model.notify_changed()
	return true


static func salvage_inscription(model: RefCounted, uid: int) -> bool:
	var state: Dictionary = model.state
	var block := ForgeWorkshop.ensure_state(state)
	var list: Array = block.inscriptions
	for i in list.size():
		if int(list[i].get("uid", 0)) != uid:
			continue
		if not String(list[i].get("owner", "")).is_empty():
			return false
		var item: Dictionary = list[i]
		var label := ForgeWorkshop.inscription_label(item)
		var back := ForgeWorkshop.inscription_salvage_yield(state, item)
		list.remove_at(i)
		Rewards.grant(model, {"materials": back}, "workshop",
			{"note": GameText.forge_ui("forge_operations.salvage_inscription.note") % label, "record_daily": false, "check_achievements": false})
		var parts: Array[String] = []
		for mk in back:
			var amt := int(back[mk])
			if amt > 0:
				parts.append("%s +%d" % [Data.material_name(String(mk)), amt])
		model.notify_message(GameText.forge_ui("forge_operations.salvage_inscription") % [label, "、".join(parts)])
		model.notify_changed()
		return true
	return false


static func research(model: RefCounted, doctrine_id: String) -> bool:
	var state: Dictionary = model.state
	var block := ForgeWorkshop.ensure_state(state)
	var lv := ForgeWorkshop.doctrine_level(state, doctrine_id)
	var cost := ForgeWorkshop.doctrine_cost(state, doctrine_id, lv)
	if cost.is_empty() or int(state.camp) < int(cost.camp):
		return false
	var def := ForgeWorkshop.doctrine_def(doctrine_id)
	if not model._spend_workshop_resources(int(cost.gold), cost.mats, GameText.forge_ui("forge_operations.research") % [String(def.name), lv + 1]):
		return false
	block.doctrines[doctrine_id] = lv + 1
	model._check_achievements()
	model.notify_message(GameText.forge_ui("forge_operations.research_2") % [String(def.name), lv + 1, ForgeWorkshop.doctrine_summary_text(doctrine_id, lv + 1)])
	model.notify_changed()
	return true


static func brew_oil(model: RefCounted, oil_id: String) -> bool:
	var state: Dictionary = model.state
	var block := ForgeWorkshop.ensure_state(state)
	var cost := ForgeWorkshop.oil_cost(state, oil_id)
	if cost.is_empty() or int(state.camp) < int(cost.camp):
		return false
	var stock := int(block.oils.get(oil_id, 0))
	if stock >= ForgeWorkshop.OIL_STOCK_CAP:
		return false
	var def := ForgeWorkshop.oil_def(oil_id)
	if not model._spend_workshop_resources(int(cost.gold), cost.mats, GameText.forge_ui("forge_operations.brew_oil") % String(def.name)):
		return false
	block.oils[oil_id] = stock + 1
	block.stats["oils_brewed"] = int(block.stats.get("oils_brewed", 0)) + 1
	model.notify_message(GameText.forge_ui("forge_operations.brew_oil_2") % [String(def.name), stock + 1, ForgeWorkshop.OIL_STOCK_CAP])
	model.notify_changed()
	return true


static func apply_oil(model: RefCounted, oil_id: String, team: int) -> bool:
	var state: Dictionary = model.state
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	if model.expedition_party_locked(idx) or ForgeWorkshop.team_has_full_oil(state, idx, oil_id):
		return false
	var block := ForgeWorkshop.ensure_state(state)
	var stock := int(block.oils.get(oil_id, 0))
	if stock <= 0 or ForgeWorkshop.oil_def(oil_id).is_empty():
		return false
	block.oils[oil_id] = stock - 1
	var charges := ForgeWorkshop.oil_charges_per_bottle(state)
	block.team_oils[idx] = {"id": oil_id, "charges": charges}
	var def := ForgeWorkshop.oil_def(oil_id)
	model.notify_message(GameText.forge_ui("forge_operations.apply_oil") % [model._team_label(idx), String(def.name), charges])
	model.notify_changed()
	return true


static func brew_and_apply_oil(model: RefCounted, oil_id: String, team: int) -> bool:
	var state: Dictionary = model.state
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	if model.expedition_party_locked(idx) or ForgeWorkshop.team_has_full_oil(state, idx, oil_id):
		return false
	var cost := ForgeWorkshop.oil_cost(state, oil_id)
	var def := ForgeWorkshop.oil_def(oil_id)
	if cost.is_empty() or def.is_empty() or int(state.camp) < int(cost.camp):
		return false
	if not model._spend_workshop_resources(int(cost.gold), cost.mats, GameText.forge_ui("forge_operations.brew_and_apply_oil") % String(def.name)):
		return false
	var block := ForgeWorkshop.ensure_state(state)
	block.stats["oils_brewed"] = int(block.stats.get("oils_brewed", 0)) + 1
	var charges := ForgeWorkshop.oil_charges_per_bottle(state)
	block.team_oils[idx] = {"id": oil_id, "charges": charges}
	model.notify_message(GameText.forge_ui("forge_operations.brew_and_apply_oil_2") % [String(def.name), model._team_label(idx), charges])
	model.notify_changed()
	return true


static func consume_team_oil(model: RefCounted, team: int) -> Dictionary:
	var state: Dictionary = model.state
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	var block := ForgeWorkshop.ensure_state(state)
	var entry: Dictionary = block.team_oils[idx] if idx < block.team_oils.size() and block.team_oils[idx] is Dictionary else {"id": "", "charges": 0}
	var oid := String(entry.get("id", ""))
	var charges := int(entry.get("charges", 0))
	if oid.is_empty() or charges <= 0 or ForgeWorkshop.oil_def(oid).is_empty():
		return {}
	var name := String(ForgeWorkshop.oil_def(oid).name)
	var inv_o := BagShop.ensure_inventory(state)
	var drum_w := int((inv_o.charms as Dictionary).get("drum_wins", 0))
	if drum_w > 0:
		inv_o.charms["drum_wins"] = drum_w - 1
		block.stats["oil_wins"] = int(block.stats.get("oil_wins", 0)) + 1
		model._check_achievements()
		model.notify_changed()
		return {"id": oid, "name": name, "remaining": charges, "drum_protected": true, "drum_remaining": drum_w - 1}
	var remaining := charges - 1
	if remaining <= 0:
		block.team_oils[idx] = {"id": "", "charges": 0}
	else:
		block.team_oils[idx] = {"id": oid, "charges": remaining}
	block.stats["oil_wins"] = int(block.stats.get("oil_wins", 0)) + 1
	model._check_achievements()
	model.notify_changed()
	return {"id": oid, "name": name, "remaining": remaining, "drum_protected": false}
