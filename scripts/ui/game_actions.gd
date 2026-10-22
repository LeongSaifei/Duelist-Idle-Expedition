extends RefCounted
## UI commands and validation. The existing model owns all gameplay calculations.
const Data = preload("res://scripts/game_data.gd")
var model: RefCounted

func _init(value: RefCounted) -> void:
	model = value

func availability(action: String, id := "") -> Dictionary:
	var member: Dictionary = model.member_by_id(id)
	var reason := ""
	var cost := 0
	match action:
		"upgrade", "forge":
			if member.is_empty():
				reason = "请先招募这位成员"
			else:
				var level := int(member.level) if action == "upgrade" else int(member.gear)
				var limit := Data.MAX_LEVEL if action == "upgrade" else Data.MAX_GEAR
				cost = Data.level_cost(member) if action == "upgrade" else Data.forge_cost(member)
				var balance := int(model.state.gold) if action == "upgrade" else int(model.state.wood)
				if level >= limit:
					reason = "已达到最高等级" if action == "upgrade" else "装备已达到最高强化等级"
				elif balance < cost:
					reason = "还差 %d %s" % [cost - balance, "金币" if action == "upgrade" else "木材"]
		"recruit":
			cost = Data.recruit_cost(model.state.roster.size())
			if Data.hero(id).is_empty():
				reason = "找不到这位成员"
			elif not member.is_empty():
				reason = "这位成员已经加入旅团"
			elif int(model.state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(model.state.gold))
		"party":
			if member.is_empty():
				reason = "请先招募这位成员"
			elif model.state.party.has(id) and model.state.party.size() == 1:
				reason = "至少保留 1 名出战成员"
			elif not model.state.party.has(id) and model.state.party.size() >= 4:
				reason = "队伍已满，请先撤下一名成员"
		"camp":
			cost = int(model.state.camp) * 120
			if int(model.state.camp) >= Data.MAX_CAMP:
				reason = "营地已达到最高等级"
			elif int(model.state.gold) < cost or int(model.state.wood) < int(model.state.camp) * 20:
				reason = "需要 %d 金币与 %d 木材" % [cost, int(model.state.camp) * 20]
		_:
			reason = "暂不支持此操作"
	return {"ok": reason.is_empty(), "reason": reason, "cost": cost}

func perform(action: String, id := "") -> Dictionary:
	var result := availability(action, id)
	if not result.ok:
		return result
	match action:
		"upgrade": result.ok = model.upgrade(id)
		"forge": result.ok = model.forge(id)
		"recruit": result.ok = model.recruit(id)
		"party": result.ok = model.toggle_party(id)
		"camp": result.ok = model.upgrade_camp()
	if not result.ok:
		result.reason = "状态已变化，请重试"
	return result
