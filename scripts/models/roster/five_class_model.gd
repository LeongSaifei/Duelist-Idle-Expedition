extends "res://scripts/models/game_model.gd"
## 管理职业养成存档、远征奖励与小队经验。
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Rules = preload("res://scripts/models/roster/five_class_rules.gd")
const StockForExchange = preload("res://scripts/models/camp/camp_resources.gd")
const Operations = preload("res://scripts/models/actions/five_class_actions.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")

func _init(registry: ActionRegistry = null) -> void:
	super(registry)
	action_registry.register_actions(Operations.ACTIONS, Operations.offer, Operations.perform, &"roster")
	state = initial_state()
	sync_profiles()

func initial_state() -> Dictionary:
	return Rules.fresh()

func restore_state(value: Dictionary) -> void:
	if not value.has("five_class"):
		super(value)
		return
	begin_change_batch()
	var restored:=value.duplicate(true)
	Rules.migrate(restored)
	Rules.fill_slots(restored)
	super(restored)
	sync_profiles()
	end_change_batch()

func sync_profiles() -> void:
	for m in state.roster:
		m.five = Rules.profile(m, state.five_class)
		if m.id in state.party or m.id in state.party_b:
			state.five_class.training.erase(m.id)

func party_cap() -> int:
	return int(Rules.book.camp_progression.party_slots[int(state.camp) - 1]) if state.has("five_class") else super()

func camp_cap() -> int:
	return Rules.fire_cap(state) if state.has("five_class") else super()

func camp_at_maximum() -> bool:
	return int(state.camp) == Rules.building_max("fire") if state.has("five_class") else super()

func party_budget() -> int:
	return 99 if state.has("five_class") else super()

func availability(action: String, id := "") -> Dictionary:
	if _allowed(action):
		return super(action, id)
	var offer := Operations.fail(GameText.five_class("model.availability.1"))
	if not action.begins_with("five_"):
		var original := super(action, id)
		for key: Variant in original:
			if not offer.has(key): offer[key] = original[key]
	return offer

func execute(action: String, id := "") -> Dictionary:
	if not _allowed(action): return Operations.fail(GameText.five_class("model.availability.1"))
	var result := super(action, id)
	if state.has("five_class") and result.get("ok", false) and action.begins_with("party"):
		sync_profiles()
	return result

func _allowed(action: String) -> bool:
	if not state.has("five_class"):
		return not action.begins_with("five_")
	return action not in ["upgrade", "forge", "breakthrough", "awaken", "spec", "recruit", "talent", "camp", "lobby"]

func five_reward(region: int, stage: int, first: bool, day := -1) -> Dictionary:
	var band := Rules.band(region)
	var wood := Rules.first_clear_wood(region, stage) if first else _repeat_wood_reward(band, _utc_day() if day < 0 else day)
	return {
		"gold": int(Rules.book.income["clear"][band]) if first else 0, "wood": wood, "metals": 1 if first and stage == Data.DUEL_STAGE else 0,
		"xp": int(Rules.book.income.xp[band]), "materials": Rules.stage_materials(region, stage, first),
	}

static func _utc_day() -> int:
	return floori(Time.get_unix_time_from_system() / 86400.0)

func _repeat_wood_reward(band: int, day: int) -> int:
	if band != Rules.band(state.unlocked): return 0
	var f: Dictionary = state.five_class
	var wood: Dictionary = Rules.book.income.expedition_wood
	if day < int(f.repeat_wood_day): return 0
	if day == int(f.repeat_wood_day) and int(f.repeat_wood_wins) >= int(wood.repeat_daily_wins): return 0
	return int(wood.repeat)

func five_victory(region: int, stage: int, team: int, mutual: bool) -> Dictionary:
	var first := not expedition_cleared(Data.stage_id(region, stage))
	var day := _utc_day()
	var payout := five_reward(region, stage, first, day)
	if not first and int(payout.wood) > 0:
		var f: Dictionary = state.five_class
		if day > int(f.repeat_wood_day):
			f.repeat_wood_day = day
			f.repeat_wood_wins = 0
		f.repeat_wood_wins += 1
	# Use the shared settlement once so news, supplies, loot and achievement progress still apply.
	var credited := grant_expedition_reward(int(payout.gold), int(payout.wood), int(payout.metals), region, stage, mutual, payout.materials)
	payout.merge(credited, true)
	if not first and Rules.band(region) == Rules.band(state.unlocked):
		state.five_class.repeats=(int(state.five_class.repeats)+1)%6
		if state.five_class.repeats==0:
			state.five_class.oil+=1
			payout["oil_drop"]=true
	grant_team_xp(team, payout.xp)
	sync_profiles()
	recent_loot = five_reward_text(payout)
	notify_message(recent_loot)
	_check_achievements()
	notify_changed()
	return payout

func five_reward_text(payout: Dictionary) -> String:
	var bundle: Dictionary = payout.materials.duplicate()
	bundle.gold = int(payout.gold)
	bundle.wood = int(payout.wood)
	bundle.metals = int(payout.get("metals", 0))
	return CopyFormat.meta(GameText.five_class("reward.xp") % int(payout.xp), CopyFormat.resource_bundle(bundle))

func grant_team_xp(team: int, amount: int) -> void:
	var f: Dictionary = state.five_class
	for id in party_of(team):
		Rules.add_xp(member_by_id(id), f.members[id], amount, int(state.camp))
	for id in f.training:
		if int(f.training[id]) == team and id not in state.party and id not in state.party_b:
			var rate := 0.75 if int(f.buildings.training) == 3 else 0.5
			Rules.add_xp(member_by_id(id), f.members[id], floori(amount * rate), int(state.camp))

func combat_mods_for(member_id: String, team := -1) -> Dictionary:
	var mods := super(member_id, team)
	if state.has("five_class"):
		mods["five_oil"] = team in [0, 1] and int(state.five_class.uses[team]) > 0
	return mods

func consume_team_oil(team: int) -> Dictionary:
	var receipt := super(team)
	if not state.has("five_class") or int(state.five_class.uses[team]) <= 0:
		return receipt
	state.five_class.uses[team] -= 1
	if receipt.is_empty():
		return {"remaining": state.five_class.uses[team]}
	receipt["class_remaining"] = state.five_class.uses[team]
	return receipt

func dispatch(team: int, index: int) -> void:
	if int(state.five_class.assignments[team]) != index:
		state.five_class.assignments[team] = index
		notify_changed()

func tick(delta: float) -> void:
	if not state.has("five_class"):
		super(delta)
		return
	if delta <= 0: return
	var f:Dictionary=state.five_class
	if f.get("festival_until",0)>0 and Time.get_unix_time_from_system()>=f.festival_until:
		f.festival_until=0
		notify_changed()
	var totals := _produce(delta)
	if not totals.exchanged.is_empty() or int(totals.gold) + int(totals.wood) + int(totals.gathered) + int(totals.metals) > 0: notify_changed()

func _advance_exchange(seconds: float) -> Dictionary:
	var f: Dictionary = state.five_class
	var queue: Array = f.get("exchange_queue", [])
	var output := {}
	if queue.is_empty(): return output
	var work := float(f.get("exchange_progress", 0)) + seconds / Rules.exchange_seconds(state.camp)
	while work >= 1.0 - 1e-9 and not queue.is_empty():
		var pair: Array = queue[0]
		var key := String(pair[1])
		var amount := int(Rules.book.materials.exchange[pair[0]][key][1])
		if int(state.materials.get(key, 0)) + amount > Rules.BALANCE_CAP:
			work = 1.0
			break
		StockForExchange.add_material(state, key, amount)
		output[key] = int(output.get(key, 0)) + amount
		queue.pop_front()
		work -= 1.0
	f.exchange_progress = 0.0 if queue.is_empty() else maxf(0.0, work)
	return output

func _produce(seconds: float) -> Dictionary:
	var f: Dictionary = state.five_class
	var band := Rules.band(state.unlocked)
	var totals := {"gold":0,"wood":0}
	var perks := CampNpcs.production_perks(state)
	var rates := [roundi(int(Rules.book.income.gold[band]) * (1.0 + perks.resident / 100.0)), roundi(_wood_hourly_income(band, int(state.camp)) * (1.0 + perks.pet / 100.0))]
	state.game_seconds += seconds
	for i in 2:
		var key := "gold" if i == 0 else "wood"
		var batch := int(Rules.book.income.payout[key])
		var balance := float(f.fraction[i]) + seconds * int(rates[i]) / (3600.0 * batch)
		var produced := floori(balance + 1e-10)
		totals[key] = mini(produced * batch, Rules.BALANCE_CAP - int(state[key]))
		f.fraction[i] = maxf(0.0, balance - produced)
	var focus: String = f.gather
	var balance: float = float(f.gather_fraction[focus]) + seconds * int(Rules.book.materials.gather[band]) * int(Rules.book.materials.yield_factor[focus]) * (1.0 + perks.artisan / 100.0) / 3600.0
	# Keep sub-unit progress per material; switching targets never transfers or discards it.
	var gathered := floori(balance + 1e-10)
	f.gather_fraction[focus] = maxf(0.0, balance - gathered)
	totals.metals = CampProduction._advance_metal_clock(state, seconds * (1.0 + perks.elder / 100.0))
	if int(totals.gold) + int(totals.wood) + gathered + int(totals.metals) > 0:
		var receipt := Rewards.grant(self, {"gold": totals.gold, "wood": totals.wood, "metals": totals.metals, "materials": {focus: gathered}}, "camp")
		totals.gold = receipt.gold
		totals.wood = receipt.wood
		gathered = int(receipt.materials.get(focus, 0))
	ForgeOperations.advance_smelt(self, seconds)
	totals.exchanged = _advance_exchange(seconds)
	totals.gathered = gathered
	return totals

func apply_offline(now: int) -> Dictionary:
	if not state.has("five_class"):
		return super(now)
	var seconds := clampi(now-int(state.last_seen),0,28800)
	var result := _produce(seconds)
	var lines: Array = []
	if result.gathered > 0:
		lines.append(CopyFormat.resource_item(state.five_class.gather, result.gathered, true))
	for key: String in result.exchanged:
		lines.append(CopyFormat.resource_item(key, result.exchanged[key], true))
	result.merge({"seconds":seconds,"materials":lines})
	for team in 2:
		var index := int(state.five_class.assignments[team])
		if index >= 0 and expedition_cleared(Expedition.stage_id_at(index)):
			grant_team_xp(team, floori(seconds/900.0)*int(Rules.book.income.xp[Rules.band(Expedition.region_of(index))]))
		state.five_class.assignments[team] = -1
	state.last_seen = maxi(int(state.last_seen),now)
	sync_profiles()
	return result

func _wood_hourly_income(band: int, fire: int) -> int:
	var bonus := int(Rules.book.camp_progression.wood_bonus_pct[fire - 1])
	return roundi(float(Rules.book.income.wood[band]) * (100 + bonus) / 100.0)

func class_hourly_income(fire := -1) -> Dictionary:
	var bracket := Rules.band(state.unlocked)
	var camp := int(state.camp) if fire < 1 else fire
	var perks := CampNpcs.production_perks(state)
	var rates := {"gold": roundi(int(Rules.book.income.gold[bracket]) * (1.0 + perks.resident / 100.0)), "wood": roundi(_wood_hourly_income(bracket, camp) * (1.0 + perks.pet / 100.0))}
	for raw: String in Rules.RAW:
		rates[raw] = float(Rules.book.materials.gather[bracket]) * int(Rules.book.materials.yield_factor[raw]) * (1.0 + perks.artisan / 100.0) if raw == state.five_class.gather else 0
	return rates

func class_catalog() -> Dictionary:
	return Rules.book.duplicate(true)

func class_snapshot() -> Dictionary:
	var rows:Dictionary={}
	for m in state.roster: rows[m.id]=m.duplicate(true)
	return {"gold":state.gold,"wood":state.wood,"metals":state.metals,"materials":state.materials.duplicate(),"unlocked":state.unlocked,"band":Rules.band(state.unlocked),"roster":rows,
		"party":state.party.duplicate(),"party_b":state.party_b.duplicate(),"cleared":state.cleared.duplicate(),
		"production_perks":CampNpcs.production_perks(state),"rates":class_hourly_income(),"party_cap":party_cap(),
		"exchange_seconds":Rules.exchange_seconds(state.camp),
		"five_class":state.five_class.duplicate(true),"candidates":Rules.candidates(state)}

func class_roster_ids() -> Array:
	return Rules.book.heroes.keys()

func class_hall_entry(id: String) -> Dictionary:
	var hero: Dictionary = Rules.book.heroes[id]
	var unlocked := Rules.unlocked(state, id)
	var hint := "" if unlocked else GameText.five_class("action.resolve.2") % Rules.gate(id)
	return {"job":Data.Names.group_title(class_visual(id)), "role":hero.role, "duty":hero.duty, "gate":{"ok":unlocked, "text":hint, "hint":hint}}


func class_recruit_profile(id: String, next_level := false) -> Dictionary:
	var member := member_by_id(id)
	if member.is_empty():
		member = Rules.member(id, Rules.recruit_level(state.roster))
	if next_level:
		var profile := Rules.profile(member, state.five_class)
		if int(member.level) >= 30 or (int(member.level) >= int(profile.level_cap)
				and int(member.level) < 10 + 10 * int(profile.breaks)): return {}
		member = member.duplicate()
		member.level = int(member.level) + 1
	return Rules.profile(member, state.five_class)


func class_visual(id: String) -> String:
	return Data.visual_of_slot(state.slots, id)

func class_label(id: String) -> String:
	return Data.visual_name(class_visual(id))

func milestone_ready(n: int) -> bool:
	return Data.stage_id(floori((n-1)/5.0),(n-1)%5+1) in state.cleared and not n in state.five_class.claimed

func camp_decor() -> Array:
	var f:Dictionary=state.five_class
	var decor:Dictionary=f.get("decor",{})
	return [decor.get("color",false),decor.get("chime",false),Time.get_unix_time_from_system()<f.get("festival_until",0)]
