extends RefCounted
## 营地在线产出与离线补发。所有状态均由调用方提供。
const Modifiers = preload("res://scripts/models/modifier_pipeline.gd")
const Rewards = preload("res://scripts/models/reward_pipeline.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const CampHub = preload("res://scripts/models/camp/camp_hub.gd")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")
const ForgeWorkshop = preload("res://scripts/models/workshop/forge_workshop.gd")
const Achievements = preload("res://scripts/models/achievements.gd")

class Clock:
	var camp := 0.0
	var material_cycles := 0
	var gold_bonus := 0.0
	var wood_bonus := 0.0
	var material_bonus := 0.0

	var production_inputs: Array = []
	var metal_multiplier := 1.0
	var factions := {}
	var charm := {}
	var keepsakes := {}

	func progress_data() -> Dictionary:
		return {"camp": camp, "material_cycles": material_cycles, "gold_bonus": gold_bonus,
			"wood_bonus": wood_bonus, "material_bonus": material_bonus}

	func restore_progress(data: Dictionary) -> void:
		camp = float(data.get("camp", 0.0))
		material_cycles = int(data.get("material_cycles", 0))
		gold_bonus = float(data.get("gold_bonus", 0.0))
		wood_bonus = float(data.get("wood_bonus", 0.0))
		material_bonus = float(data.get("material_bonus", 0.0))
		production_inputs.clear()

	func take_periods() -> int:
		var complete := floori(camp / Data.CAMP_PERIOD)
		camp -= complete * Data.CAMP_PERIOD
		return complete

	func take_material_steps(periods: int, multiplier: float) -> int:
		material_bonus += float(periods) * multiplier
		var effective_periods := floori(material_bonus)
		material_bonus -= effective_periods
		material_cycles += effective_periods
		var steps := int(material_cycles / Data.MATERIAL_EVERY_N_CAMP_TICKS)
		material_cycles -= steps * Data.MATERIAL_EVERY_N_CAMP_TICKS
		return steps

	func update_modifiers(state: Dictionary, climate: Dictionary, day: int, calendar_ctx: Dictionary = {}) -> void:
		var bonds: Dictionary = state.get("npc_bonds", {})
		var inv: Dictionary = state.get("inventory", {}) if state.get("inventory") is Dictionary else {}
		var inputs := [bonds.get("entries"), bonds.get("keepsakes"), bonds.get("equipped_keepsakes"),
			bonds.get("charm_day"), bonds.get("charm_npc_id"), bonds.get("spouse_id"),
			inv.get("displayed_curios"), CampHub.active_decree(state),
			climate.get("metal_mult", 1.0), calendar_ctx.get("weather_id", -1), day]
		if inputs == production_inputs:
			return
		factions = CampNpcs.faction_blessings(state)
		charm = CampNpcs.active_charm(state, day)
		keepsakes = CampNpcs.Keepsakes.total_bonuses(state)
		var spouse := CampNpcs.Romance.spouse_bonuses(state)
		var curios_m: Dictionary = BagShop.curio_display_bonuses(state, calendar_ctx).bonuses
		production_inputs = inputs.duplicate(true)
		var factors := Modifiers.evaluate({"metal": 1.0, "warmth": 1.0}, [
			Modifiers.entry(&"climate", &"metal", &"mul", maxf(1.0, float(climate.get("metal_mult", 1.0)))),
			Modifiers.entry(&"elder_bonds", &"warmth", &"add", float(factions.get("metal_bonus", 0.0))),
			Modifiers.entry(&"sendoff_charm", &"warmth", &"add", float(charm.get("metal_speed_bonus", 0.0))),
			Modifiers.entry(&"keepsakes", &"warmth", &"add", float(keepsakes.get("metal_speed", 0.0))),
			Modifiers.entry(&"displayed_curios", &"warmth", &"add", float(curios_m.get("metal_speed", 0.0))),
			Modifiers.entry(&"spouse", &"warmth", &"add", float(spouse.get("metal_speed", 0.0))),
		])
		metal_multiplier = float(factors.metal) * float(factors.warmth)


## A long update can span several camp days with different production bonuses.
static func progress(state: Dictionary, camp_clock: float) -> Dictionary:
	var result := {"fraction": clampf(camp_clock / Data.CAMP_PERIOD, 0.0, 1.0), "remaining": maxf(0.0, Data.CAMP_PERIOD - camp_clock)}
	var job: Dictionary = state.get("forge", {}).get("smelt_job", {})
	if not job.is_empty():
		result.smelt_progress = float(job.progress)
		result.smelt_left = int(job.left) * int(job.unit) - int(job.get("delivered", 0))
	return result


static func advance_online(state: Dictionary, clock: Clock, calendar: Data.Calendar,
		ledger: EconomyLedger, message: Signal, changed: Signal, elapsed: float) -> void:
	while elapsed > 0.0:
		var seconds := float(state.game_seconds)
		var phase := fposmod(seconds + calendar.clock_offset_seconds, Data.Calendar.CYCLE)
		var step := minf(elapsed, Data.Calendar.CYCLE - phase)
		var cal_ctx := calendar.gameplay_at(seconds)
		var blessing: Dictionary = cal_ctx.get("blessing", {})
		var metal_elapsed := advance_camp(state, clock, blessing, ledger, changed, step, cal_ctx)
		advance_metals(state, ledger, message, changed, metal_elapsed)
		elapsed -= step


## Returns elapsed mithril time, including the modifiers at the start of this tick.
static func advance_camp(state: Dictionary, clock: Clock, climate_blessing: Dictionary,
		ledger: EconomyLedger, changed: Signal, delta: float, calendar_ctx: Dictionary = {}) -> float:
	var previous_seconds := float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var current_seconds := previous_seconds + delta
	state["game_seconds"] = current_seconds
	var day := Data.Calendar.game_day(current_seconds)
	# Camp production follows real elapsed time, independent of battle speed.
	clock.camp += delta
	var periods := clock.take_periods()
	var metal_mult := 1.0
	if periods > 0 or int(state.metals) < Data.METAL_CAP:
		clock.update_modifiers(state, climate_blessing, day, calendar_ctx)
		if int(state.metals) < Data.METAL_CAP:
			metal_mult = clock.metal_multiplier
	if periods > 0:
		var factors := production_factors(state, climate_blessing, clock.factions, clock.charm, clock.keepsakes, calendar_ctx)
		var base_gold := periods * Data.camp_gold(int(state.camp))
		var base_wood := periods * Data.camp_wood(int(state.camp))
		clock.gold_bonus += float(base_gold) * (float(factors.gold) - 1.0)
		clock.wood_bonus += float(base_wood) * (float(factors.wood) - 1.0)
		var bonus_gold := floori(clock.gold_bonus)
		var bonus_wood := floori(clock.wood_bonus)
		clock.gold_bonus -= float(bonus_gold)
		clock.wood_bonus -= float(bonus_wood)
		var tick_gold := base_gold + bonus_gold
		var tick_wood := base_wood + bonus_wood
		# 专属料：招到谁才产谁那条线。周期比金币/木材慢（每 3 个周期结算一次），
		# 余数留在 clock.material_cycles 里，所以长时间挂机不会因为取整丢产量。
		# 木材已经在上面加过了，这里跳过。
		var mat_steps := clock.take_material_steps(periods, float(factors.material))
		Rewards.credit(state, ledger, {"gold": tick_gold, "wood": tick_wood, "materials": _material_yields(state, mat_steps)},
			"camp", {"note": GameText.camp_ui("camp_production.advance_camp.note") % periods, "record_empty": true, "day": day})
	if periods > 0 or day != Data.Calendar.game_day(previous_seconds):
		Achievements.record_unlocks(state)
		changed.emit()
	return delta * metal_mult


static func production_factors(state: Dictionary, climate: Dictionary, factions: Dictionary, charm: Dictionary,
		keepsakes: Dictionary, calendar_ctx: Dictionary = {}) -> Dictionary:
	var curios: Dictionary = BagShop.curio_display_bonuses(state, calendar_ctx).bonuses
	var spouse := CampNpcs.Romance.spouse_bonuses(state)
	var decree := CampHub.decree_bonuses(state)
	var factors := Modifiers.evaluate({"coins": 1.0, "specialty": 1.0, "material": 1.0}, [
		Modifiers.entry(&"neighbor_bonds", &"coins", &"add", CampNpcs.bond_blessing_bonus(state, factions)),
		Modifiers.entry(&"sendoff_charm", &"coins", &"add", float(charm.get("camp_prod_bonus", 0.0))),
		Modifiers.entry(&"keepsakes", &"coins", &"add", float(keepsakes.get("camp_prod", 0.0))),
		Modifiers.entry(&"displayed_curios", &"coins", &"add", float(curios.get("camp_prod", 0.0))),
		Modifiers.entry(&"spouse", &"coins", &"add", float(spouse.get("camp_prod", 0.0))),
		Modifiers.entry(&"camp_decree", &"coins", &"add", float(decree.get("camp_prod", 0.0))),
		Modifiers.entry(&"released_kings", &"coins", &"add", CampForage.king_prod_bonus(state)),
		Modifiers.entry(&"climate", &"material", &"mul", maxf(1.0, float(climate.get("material_mult", 1.0)))),
		ForgeWorkshop.specialty_material_modifier(state),
		Modifiers.entry(&"craft_bonds", &"specialty", &"add", float(factions.get("mat_bonus", 0.0))),
		Modifiers.entry(&"keepsakes", &"specialty", &"add", float(keepsakes.get("mat_prod", 0.0))),
		Modifiers.entry(&"displayed_curios", &"specialty", &"add", float(curios.get("mat_prod", 0.0))),
		Modifiers.entry(&"spouse", &"specialty", &"add", float(spouse.get("mat_prod", 0.0))),
		Modifiers.entry(&"camp_decree", &"specialty", &"add", float(decree.get("mat_prod", 0.0))),
	])
	return {
		"gold": maxf(1.0, float(climate.get("gold_mult", 1.0))) * float(factors.coins),
		"wood": maxf(1.0, float(climate.get("wood_mult", 1.0))) * float(factors.coins),
		"material": float(factors.material) * float(factors.specialty),
	}


## Consume effective time once, keeping the remainder until storage fills.
static func _advance_metal_clock(state: Dictionary, seconds: float) -> int:
	var space := maxi(0, Data.METAL_CAP - int(state.metals))
	var elapsed := float(state.metal_clock) + maxf(seconds, 0.0)
	var produced := mini(space, floori(elapsed / Data.METAL_PERIOD))
	state.metal_clock = 0.0 if produced == space else elapsed - produced * Data.METAL_PERIOD
	return produced


static func advance_metals(state: Dictionary, ledger: EconomyLedger, message: Signal, changed: Signal, delta: float) -> void:
	for unit in _advance_metal_clock(state, delta):
		Rewards.credit(state, ledger, {"metals": 1}, "metal_clock",
			{"day": Data.Calendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))})
		message.emit(GameText.camp_ui("camp_production.advance_metals") % [int(state.metals), Data.METAL_CAP])
		Achievements.record_unlocks(state)
		changed.emit()


static func apply_offline(state: Dictionary, clock: Clock, ledger: EconomyLedger, now: int) -> Dictionary:
	var previous_seen := int(state.last_seen)
	# 挂机有收益时长上限 8 小时（28,800 秒 = 营历 24 日），游戏时刻仅随有收益时长推进。
	var seconds := clampi(now - previous_seen, 0, Data.OFFLINE_CAP_SECONDS)
	var before_game_s := float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var after_game_s := before_game_s + float(seconds)
	state["game_seconds"] = after_game_s
	clock.camp += seconds
	var periods := clock.take_periods()
	var rewards := {"seconds": seconds, "gold": periods * Data.camp_gold(int(state.camp)),
		"wood": periods * Data.camp_wood(int(state.camp))}
	var mat_steps := clock.take_material_steps(periods, ForgeWorkshop.specialty_material_mult(state))
	var materials := _material_yields(state, mat_steps)
	var receipt := Rewards.credit(state, ledger, {"gold": rewards.gold, "wood": rewards.wood,
		"materials": materials, "metals": _advance_metal_clock(state, seconds)}, "offline",
		{"note": GameText.camp_ui("camp_production.apply_offline.note") % seconds, "record_empty": true, "offline_window": [before_game_s, after_game_s]})
	var gained: Array[String] = []
	for id in receipt.materials:
		gained.append("%s +%d" % [Data.material_name(id), int(receipt.materials[id])])
	rewards["materials"] = gained
	rewards["metals"] = receipt.metals
	state.last_seen = maxi(now, int(state.last_seen))
	Achievements.record_unlocks(state)
	return rewards


static func _material_yields(state: Dictionary, steps: int) -> Dictionary:
	var result := {}
	if steps > 0:
		var lines := Data.material_lines(state.roster, int(state.camp))
		for id in lines:
			if id != "wood":
				result[id] = steps * int(lines[id])
	return result
