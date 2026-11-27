class_name RosterActions
extends RefCounted
## Domain ActionRegistry handlers for roster growth, recruitment, specialization, and party formation.

const Data = preload("res://scripts/models/game_data.gd")

const DOMAIN := &"roster"
const ACTIONS: Array[String] = [
	"upgrade",
	"forge",
	"breakthrough",
	"awaken",
	"spec",
	"recruit",
	"talent",
	"party_slot",
	"party",
	"party_assign",
	"party_swap_teams",
]


static func register(registry: ActionRegistry) -> void:
	registry.register_actions(ACTIONS, Callable(RosterActions, "availability"), Callable(RosterActions, "execute"), DOMAIN)


static func availability(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	var state: Dictionary = model.state
	var member: Dictionary = model.member_by_id(id)
	var reason := ""
	var cost := 0
	var gold_cost := 0
	var team := 0
	match action:
		"upgrade", "forge":
			if member.is_empty():
				reason = "请先招募这位成员"
			else:
				var camp_cap := Data.level_cap(int(state.camp))
				var level := int(member.level) if action == "upgrade" else int(member.gear)
				var limit := camp_cap if action == "upgrade" else Data.MAX_GEAR
				if action == "upgrade":
					cost = Data.level_cost(member)
					if level >= limit:
						if model.camp_at_maximum() and camp_cap < Data.MAX_LEVEL:
							reason = "当前营地已完成全部扩建，修习上限为 Lv.%d" % camp_cap
						elif camp_cap < Data.MAX_LEVEL:
							reason = "营火 Lv.%d 只能练到 Lv.%d，扩建营火后继续" % [int(state.camp), camp_cap]
						else:
							reason = "已达到最高等级 Lv.%d" % limit
					elif int(state.gold) < cost:
						reason = "还差 %d 金币" % (cost - int(state.gold))
				else:
					cost = Data.forge_amount(member)
					gold_cost = int(model._effective_forge_gold_cost(member))
					var mat_id := Data.forge_material(member)
					if level >= limit:
						reason = "装备已达到最高强化等级"
					else:
						var missing: Array[String] = []
						if int(state.gold) < gold_cost:
							missing.append("金币 %d" % (gold_cost - int(state.gold)))
						if model.material_amount(mat_id) < cost:
							missing.append("%s %d" % [Data.material_name(mat_id), cost - model.material_amount(mat_id)])
						if not missing.is_empty():
							reason = "还差 " + " / ".join(missing)
		"breakthrough":
			cost = Data.METAL_PER_MILESTONE
			if member.is_empty():
				reason = "请先招募这位成员"
			elif bool(member.get("broken", false)):
				reason = "已经完成突破"
			elif int(member.level) < Data.BREAK_LEVEL:
				reason = "需要 Lv.%d 才能突破" % Data.BREAK_LEVEL
			elif int(state.metals) < cost:
				reason = "还差 %d 秘银" % (cost - int(state.metals))
		"awaken":
			cost = Data.METAL_PER_MILESTONE
			if member.is_empty():
				reason = "请先招募这位成员"
			elif not bool(member.get("broken", false)):
				reason = "需要先完成突破"
			elif bool(member.get("awakened", false)):
				reason = "已经完成觉醒"
			elif int(member.level) < Data.AWAKEN_LEVEL:
				reason = "需要 Lv.%d 才能觉醒" % Data.AWAKEN_LEVEL
			elif int(state.metals) < cost:
				reason = "还差 %d 秘银" % (cost - int(state.metals))
		"spec":
			if member.is_empty():
				reason = "请先招募这位成员"
			elif not bool(member.get("broken", false)):
				reason = "需要先完成突破"
			elif not String(member.get("spec", "")).is_empty():
				reason = "已经选定专精"
			elif option.is_empty():
				reason = "请选择一条专精"
			elif Data.spec_of(model.archetype_of(id), option).is_empty():
				reason = "找不到这条专精"
		"recruit":
			cost = int(model.effective_recruit_cost())
			if model.hero_of(id).is_empty():
				reason = "找不到这位成员"
			elif not member.is_empty():
				reason = "这位成员已经加入旅团"
			elif model.hero_locked(id):
				var gate: Dictionary = Data.unlock_state(model.archetype_of(id), state.roster, int(state.camp))
				reason = "%s（%s）" % [String(gate.text), String(gate.hint)]
			elif state.roster.size() >= model.roster_cap():
				var next_camp := Data.next_tier_camp(int(state.camp), model.roster_cap(), Data.ROSTER_LIMIT, Data.ROSTER_STEP)
				reason = "旅团已满 %d 人%s" % [model.roster_cap(),
					("，营火 Lv.%d 后可再招" % next_camp) if next_camp > 0 else ""]
			elif model.job_count(id) > model.job_cap():
				var next_camp := Data.next_tier_camp(int(state.camp), model.job_cap(), Data.JOB_LIMIT, 4)
				reason = "营火 Lv.%d 时最多只能拥有 %d 种职业%s" % [int(state.camp), model.job_cap(),
					("，升到 Lv.%d 后可招第 %d 种" % [next_camp, model.job_cap() + 1]) if next_camp > 0 else ""]
			elif int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"talent":
			cost = 0 if model.talent_free_ready() else Data.TALENT_REFRESH_COST
			if model.hero_of(id).is_empty():
				reason = "找不到这位成员"
			elif not member.is_empty():
				reason = "%s 已入队，天赋从此固定" % String(model.hero_of(id).name)
			elif cost > 0 and int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"party_slot":
			team = int(model._team_from_parts(parts, 2))
			if model.expedition_party_locked(team):
				reason = String(PartyRosterRules.lock_reason(team))
			elif member.is_empty():
				reason = "请先招募这位成员"
			elif not option.is_valid_int() or int(option) < 0 or int(option) >= model.party_cap():
				reason = "该出征位尚未开放"
			else:
				reason = String(model.can_join(team, id, int(option)).reason)
		"party":
			team = int(model._team_from_parts(parts, 1))
			var mine: Array = model.party_of(team)
			if model.expedition_party_locked(team):
				reason = String(PartyRosterRules.lock_reason(team))
			elif member.is_empty():
				reason = "请先招募这位成员"
			elif mine.has(id) and team == 0 and mine.size() == 1:
				reason = "至少保留 1 名出战成员"
			elif not mine.has(id):
				reason = String(PartyRosterRules.can_join(model, team, id).reason)
		"party_assign":
			var dst_team := int(option) if option.is_valid_int() else -1
			var dst_slot := int(parts[2]) if parts.size() > 2 and String(parts[2]).is_valid_int() else -1
			reason = String(PartyRosterRules.can_assign_member(model, id, dst_team, dst_slot).reason)
		"party_swap_teams":
			reason = String(PartyRosterRules.can_swap_teams(model).reason)
	return {"ok": reason.is_empty(), "reason": reason, "cost": cost, "gold_cost": gold_cost}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var parts := raw_id.split("@")
	var hero_id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	var team := 0
	match action:
		"upgrade": result.ok = model.upgrade(hero_id)
		"forge": result.ok = model.forge(hero_id)
		"recruit": result.ok = model.recruit(hero_id)
		"party_slot":
			team = int(model._team_from_parts(parts, 2))
			var next: Array = PartyRosterRules.party_at_slot(model.state, hero_id, int(option), team)
			var key: String = PartyRosterRules.party_key(team)
			if next != PartyRosterRules.party_of(model.state, team):
				model.state[key] = next
				model._notify_party_changed(team)
		"party":
			team = int(model._team_from_parts(parts, 1))
			result.ok = model.toggle_party(hero_id, team)
		"party_assign":
			var dst_team := int(option) if option.is_valid_int() else -1
			var dst_slot := int(parts[2]) if parts.size() > 2 and String(parts[2]).is_valid_int() else -1
			result.ok = PartyRosterRules.assign_member(model, hero_id, dst_team, dst_slot)
		"party_swap_teams":
			result.ok = PartyRosterRules.swap_teams(model)
		"breakthrough": result.ok = model.breakthrough(hero_id)
		"awaken": result.ok = model.awaken(hero_id)
		"talent": result.ok = model.refresh_talent(hero_id)
		"spec": result.ok = model.specialize(hero_id, option)
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		model._check_achievements()
	return result
