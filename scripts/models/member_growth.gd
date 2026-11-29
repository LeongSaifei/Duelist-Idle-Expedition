extends RefCounted
## 居所成员成长。预览和结算使用同一份报价，执行时才扣费、更新属性和发出通知。
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Modifiers = preload("res://scripts/models/modifier_pipeline.gd")
const Data = preload("res://scripts/models/game_data.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

const ACTIONS := ["upgrade", "forge", "breakthrough", "awaken", "spec"]


static func forge_gold_cost(model: RefCounted, member: Dictionary) -> int:
	var state: Dictionary = model.state
	var base := ForgeWorkshop.gear_gold_cost_for(state, member)
	var factions := CampNpcs.faction_blessings(state)
	var charm := CampNpcs.active_charm(state, model.journey_day())
	var keepsakes := CampNpcs.Keepsakes.total_bonuses(state)
	var modifiers := [
		Modifiers.entry(&"craft_bonds", &"discount", &"add", float(factions.forge_discount)),
		Modifiers.entry(&"sendoff_charm", &"discount", &"add", float(charm.get("forge_discount_extra", 0.0))),
		Modifiers.entry(&"keepsakes", &"discount", &"add", float(keepsakes.forge_discount)),
	]
	var discount := minf(Data.FORGE_BONUS_DISCOUNT_CAP, float(Modifiers.evaluate({}, modifiers).discount))
	return maxi(1, roundi(float(base) * (1.0 - discount))) if discount > 0.0 else base


static func offer(model: RefCounted, action: String, id: String, option: String, member: Dictionary) -> Dictionary:
	var reason := ""
	var code: StringName = &""
	var args := []
	var cost := Data.METAL_PER_MILESTONE if action in ["breakthrough", "awaken"] else 0
	var gold_cost := 0
	if member.is_empty():
		code = &"forge.member_unowned"
	else:
		var state: Dictionary = model.state
		match action:
			"upgrade":
				cost = Data.level_cost(member)
				var cap := Data.level_cap(int(state.camp))
				if int(member.level) >= cap:
					if model.camp_at_maximum() and cap < Data.MAX_LEVEL:
						code = &"growth.camp_complete"
						args = [cap]
					elif cap < Data.MAX_LEVEL:
						code = &"growth.camp_level"
						args = [int(state.camp), cap]
					else:
						code = &"growth.level_cap"
						args = [cap]
				elif int(state.gold) < cost:
					code = &"resource.gold_shortfall"
					args = [(cost - int(state.gold))]
			"forge":
				cost = Data.forge_amount(member)
				gold_cost = forge_gold_cost(model, member)
				if int(member.gear) >= Data.MAX_GEAR:
					code = &"growth.gear_cap"
				else:
					reason = model._missing_workshop_resources(gold_cost, {Data.forge_material(member): cost})
			"breakthrough":
				if member.get("broken", false):
					code = &"growth.breakthrough_done"
				elif int(member.level) < Data.BREAK_LEVEL:
					code = &"growth.breakthrough_level"
					args = [Data.BREAK_LEVEL]
				elif int(state.metals) < cost:
					code = &"resource.mithril_shortfall"
					args = [(cost - int(state.metals))]
			"awaken":
				if not member.get("broken", false):
					code = &"growth.breakthrough_required"
				elif member.get("awakened", false):
					code = &"growth.awakened"
				elif int(member.level) < Data.AWAKEN_LEVEL:
					code = &"growth.awaken_level"
					args = [Data.AWAKEN_LEVEL]
				elif int(state.metals) < cost:
					code = &"resource.mithril_shortfall"
					args = [(cost - int(state.metals))]
			"spec":
				if not member.get("broken", false):
					code = &"growth.breakthrough_required"
				elif not String(member.get("spec", "")).is_empty():
					code = &"growth.spec_committed"
				elif option.is_empty():
					code = &"growth.spec_required"
				elif Data.spec_of(model.archetype_of(id), option).is_empty():
					code = &"growth.spec_missing"
			_:
				code = &"action.unsupported"
	return {"ok": reason.is_empty() and code == &"", "reason": reason, "code": code, "args": args, "cost": cost, "gold_cost": gold_cost}


static func execute(model: RefCounted, action: String, id: String, option := "") -> Dictionary:
	var member: Dictionary = model.member_by_id(id)
	var quote := offer(model, action, id, option, member)
	if not quote.ok:
		return quote
	var state: Dictionary = model.state
	var name := String(model.hero_of(id).name)
	match action:
		"upgrade":
			state.gold -= quote.cost
			member.level += 1
			model._ledger("out", "level", quote.cost, 0, CopyFormat.arrow_step(name, CopyFormat.level(int(member.level))))
			model._refresh_stats(id)
			model._check_achievements()
			var suffix := GameText.interface("member_growth.execute.suffix") if int(member.level) >= Data.level_cap(int(state.camp)) else ""
			model.message.emit(GameText.interface("member_growth.execute") % [name, member.level, suffix])
		"forge":
			var mat_id := Data.forge_material(member)
			if not model._spend_material(mat_id, quote.cost):
				quote.ok = false
				quote.code = &"action.state_changed"
				quote.args = []
				return quote
			state.gold -= quote.gold_cost
			member.gear += 1
			var mat_name := Data.material_name(mat_id)
			model._ledger("out", "forge", quote.gold_cost, quote.cost if mat_id == "wood" else 0,
				GameText.interface("member_growth.execute_2") % [name, member.gear, mat_name, quote.cost])
			model._refresh_stats(id)
			model._check_achievements()
			model.message.emit(GameText.interface("member_growth.execute_3") % [name, member.gear, quote.gold_cost, quote.cost, mat_name])
		"breakthrough":
			state.metals = int(state.metals) - int(quote.cost)
			member.broken = true
			model.message.emit(GameText.interface("member_growth.execute_4") % name)
			model._check_achievements()
		"awaken":
			state.metals = int(state.metals) - int(quote.cost)
			member.awakened = true
			model.message.emit(GameText.interface("member_growth.execute_5") % name)
			model._check_achievements()
		"spec":
			member.spec = option
			model.message.emit(GameText.interface("member_growth.execute_6") % [name, String(Data.spec_of(model.archetype_of(id), option).name)])
			model._check_achievements()
	model.changed.emit()
	return quote
