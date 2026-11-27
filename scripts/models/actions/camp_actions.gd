class_name CampActions
extends RefCounted
## Domain ActionRegistry handlers for camp headquarters expansion and visitor lobby refresh.

const Data = preload("res://scripts/models/game_data.gd")

const DOMAIN := &"camp"
const ACTIONS: Array[String] = [
	"camp",
	"lobby",
]


static func register(registry: ActionRegistry) -> void:
	registry.register_actions(ACTIONS, Callable(CampActions, "availability"), Callable(CampActions, "execute"), DOMAIN)


static func availability(model: RefCounted, action: String, _raw_id: String) -> Dictionary:
	var state: Dictionary = model.state
	var reason := ""
	var cost := 0
	match action:
		"lobby":
			cost = Data.LOBBY_REFRESH_COST
			if model.lobby().is_empty():
				reason = "大厅里已经没有待招募的人"
			elif not model.talent_free_ready() and int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"camp":
			cost = Data.camp_upgrade_gold(int(state.camp))
			var need_wood := Data.camp_upgrade_wood(int(state.camp))
			var need_iron := Data.camp_upgrade_iron(int(state.camp))
			if model.camp_at_maximum():
				reason = "当前营地已完成全部扩建（Lv.%d）" % int(state.camp)
			elif model.camp_at_cap():
				reason = "营火已到「%s」的扩建上限 Lv.%d，通关该区域决斗后再扩建" % [model.camp_frontier().name, model.camp_cap()]
			elif int(state.gold) < cost or int(state.wood) < need_wood or model.material_amount("iron") < need_iron:
				var missing: Array[String] = []
				if int(state.gold) < cost:
					missing.append("金币 %d" % (cost - int(state.gold)))
				if int(state.wood) < need_wood:
					missing.append("木材 %d" % (need_wood - int(state.wood)))
				if model.material_amount("iron") < need_iron:
					missing.append("铁锭 %d" % (need_iron - model.material_amount("iron")))
				reason = "还差 " + " / ".join(missing)
	return {"ok": reason.is_empty(), "reason": reason, "cost": cost, "gold_cost": 0}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	match action:
		"camp": result.ok = model.upgrade_camp()
		"lobby": result.ok = model.refresh_lobby()
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		model._check_achievements()
	return result
