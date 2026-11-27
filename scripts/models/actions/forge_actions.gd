class_name ForgeActions
extends RefCounted
## Domain ActionRegistry handlers for Forge Workshop actions (smelting, inscriptions, doctrines, oils).

const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")

const DOMAIN := &"forge"
const ACTIONS: Array[String] = [
	"forge_smelt",
	"forge_craft_inscription",
	"forge_upgrade_inscription",
	"forge_equip_inscription",
	"forge_salvage_inscription",
	"forge_research",
	"forge_brew_oil",
	"forge_apply_oil",
	"forge_brew_and_apply_oil",
]


static func register(registry: ActionRegistry) -> void:
	registry.register_actions(ACTIONS, Callable(ForgeActions, "availability"), Callable(ForgeActions, "execute"), DOMAIN)


static func availability(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	var state: Dictionary = model.state
	var reason := ""
	var cost := 0
	var gold_cost := 0
	match action:
		"forge_smelt":
			var to_mat := option
			var batches := int(parts[2]) if parts.size() > 2 and String(parts[2]).is_valid_int() else 1
			var quote := ForgeWorkshop.smelt_quote(state, id, to_mat, batches)
			if not bool(quote.ok):
				reason = "请选择两种不同的六系材料（秘银不可熔炼）"
			else:
				cost = int(quote.input)
				gold_cost = int(quote.gold)
				reason = model._missing_workshop_resources(gold_cost, {id: cost})
		"forge_craft_inscription":
			var block := ForgeWorkshop.ensure_state(state)
			var c_info := ForgeWorkshop.inscription_cost(state, id, 1)
			if c_info.is_empty():
				reason = "找不到这款刀铭"
			elif int(state.camp) < int(c_info.camp):
				reason = "营火 Lv.%d 开放刀铭打造" % int(c_info.camp)
			elif (block.inscriptions as Array).size() >= ForgeWorkshop.MAX_INSCRIPTIONS:
				reason = "刀铭数量已满（%d/%d）" % [ForgeWorkshop.MAX_INSCRIPTIONS, ForgeWorkshop.MAX_INSCRIPTIONS]
			else:
				gold_cost = int(c_info.gold)
				reason = model._missing_workshop_resources(gold_cost, c_info.mats)
		"forge_upgrade_inscription":
			var uid := int(id) if id.is_valid_int() else -1
			var item := ForgeWorkshop.inscription_by_uid(state, uid)
			if item.is_empty():
				reason = "找不到这枚刀铭"
			elif not String(item.get("owner", "")).is_empty() and model.member_expedition_locked(String(item.owner)):
				reason = "装备者正在远征，结束后可升阶"
			elif int(item.get("tier", 1)) >= ForgeWorkshop.MAX_INSCRIPTION_TIER:
				reason = "已满阶"
			else:
				var next_t := int(item.get("tier", 1)) + 1
				var u_info := ForgeWorkshop.inscription_cost(state, String(item.kind), next_t)
				if int(state.camp) < int(u_info.camp):
					reason = "营火 Lv.%d 解锁 %s 阶" % [int(u_info.camp), String(ForgeWorkshop.TIER_NUMERALS[next_t])]
				else:
					gold_cost = int(u_info.gold)
					reason = model._missing_workshop_resources(gold_cost, u_info.mats)
		"forge_equip_inscription":
			var uid := int(id) if id.is_valid_int() else -1
			var item := ForgeWorkshop.inscription_by_uid(state, uid)
			if item.is_empty():
				reason = "找不到这枚刀铭"
			elif not String(item.get("owner", "")).is_empty() and model.member_expedition_locked(String(item.owner)):
				reason = "当前装备者正在远征"
			elif not option.is_empty():
				if model.member_by_id(option).is_empty():
					reason = "请先招募这位成员"
				elif model.member_expedition_locked(option):
					reason = "目标成员正在远征"
		"forge_salvage_inscription":
			var uid := int(id) if id.is_valid_int() else -1
			var item := ForgeWorkshop.inscription_by_uid(state, uid)
			if item.is_empty():
				reason = "找不到这枚刀铭"
			elif not String(item.get("owner", "")).is_empty():
				reason = "请先卸下再拆解"
		"forge_research":
			var lv := ForgeWorkshop.doctrine_level(state, id)
			var r_info := ForgeWorkshop.doctrine_cost(state, id, lv)
			if ForgeWorkshop.doctrine_def(id).is_empty():
				reason = "找不到这项技艺"
			elif lv >= ForgeWorkshop.MAX_DOCTRINE_LEVEL:
				reason = "已满级"
			elif int(state.camp) < int(r_info.camp):
				reason = "营火 Lv.%d 解锁下一级" % int(r_info.camp)
			else:
				gold_cost = int(r_info.gold)
				reason = model._missing_workshop_resources(gold_cost, r_info.mats)
		"forge_brew_oil":
			var block := ForgeWorkshop.ensure_state(state)
			var o_info := ForgeWorkshop.oil_cost(state, id)
			if o_info.is_empty():
				reason = "找不到这款药油"
			elif int(state.camp) < int(o_info.camp):
				reason = "营火 Lv.%d 解锁" % int(o_info.camp)
			elif int(block.oils.get(id, 0)) >= ForgeWorkshop.OIL_STOCK_CAP:
				reason = "库存已满（%d/%d）" % [ForgeWorkshop.OIL_STOCK_CAP, ForgeWorkshop.OIL_STOCK_CAP]
			else:
				gold_cost = int(o_info.gold)
				reason = model._missing_workshop_resources(gold_cost, o_info.mats)
		"forge_apply_oil":
			var block := ForgeWorkshop.ensure_state(state)
			var team: int = model._team_from_parts(parts, 1)
			if ForgeWorkshop.oil_def(id).is_empty():
				reason = "找不到这款药油"
			elif model.expedition_party_locked(team):
				reason = "%s正在远征，返营后可涂抹" % model._team_label(team)
			elif int(block.oils.get(id, 0)) <= 0:
				reason = "暂无库存"
		"forge_brew_and_apply_oil":
			var o_info2 := ForgeWorkshop.oil_cost(state, id)
			var team: int = model._team_from_parts(parts, 1)
			if o_info2.is_empty():
				reason = "找不到这款药油"
			elif model.expedition_party_locked(team):
				reason = "%s正在远征，返营后可涂抹" % model._team_label(team)
			elif int(state.camp) < int(o_info2.camp):
				reason = "营火 Lv.%d 解锁" % int(o_info2.camp)
			else:
				gold_cost = int(o_info2.gold)
				reason = model._missing_workshop_resources(gold_cost, o_info2.mats)
	return {"ok": reason.is_empty(), "reason": reason, "cost": cost, "gold_cost": gold_cost}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"forge_smelt":
			var batches := int(parts[2]) if parts.size() > 2 and String(parts[2]).is_valid_int() else 1
			result.ok = model.forge_smelt(id, option, batches)
		"forge_craft_inscription":
			result.ok = model.forge_craft_inscription(id)
		"forge_upgrade_inscription":
			result.ok = model.forge_upgrade_inscription(int(id))
		"forge_equip_inscription":
			result.ok = model.forge_equip_inscription(int(id), option)
		"forge_salvage_inscription":
			result.ok = model.forge_salvage_inscription(int(id))
		"forge_research":
			result.ok = model.forge_research(id)
		"forge_brew_oil":
			result.ok = model.forge_brew_oil(id)
		"forge_apply_oil":
			var team: int = model._team_from_parts(parts, 1)
			result.ok = model.forge_apply_oil(id, team)
		"forge_brew_and_apply_oil":
			var team: int = model._team_from_parts(parts, 1)
			result.ok = model.forge_brew_and_apply_oil(id, team)
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		model._check_achievements()
	return result
