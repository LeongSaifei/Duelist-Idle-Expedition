extends RefCounted
## 营地在线产出与离线补发。所有状态均由调用方提供。
const Modifiers = preload("res://scripts/models/modifier_pipeline.gd")
const Rewards = preload("res://scripts/models/reward_pipeline.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const Achievements = preload("res://scripts/models/achievements.gd")

class Clock:
	var camp := 0.0
	var material_cycles := 0
	var gold_bonus := 0.0
	var wood_bonus := 0.0
	var material_bonus := 0.0


## Returns elapsed mithril time, including the modifiers at the start of this tick.
static func advance_camp(state: Dictionary, clock: Clock, climate_blessing: Dictionary,
		ledger: EconomyLedger, changed: Signal, delta: float) -> float:
	var previous_seconds := float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var current_seconds := previous_seconds + delta
	state["game_seconds"] = current_seconds
	var day := Data.Calendar.game_day(current_seconds)
	# Camp production follows real elapsed time, independent of battle speed.
	clock.camp += delta
	var factions := CampNpcs.faction_blessings(state)
	var charm := CampNpcs.active_charm(state, day)
	var keepsakes := CampNpcs.Keepsakes.total_bonuses(state)
	var metal_mult := 1.0
	if int(state.metals) < Data.METAL_CAP:
		var metal_factors := Modifiers.evaluate({"metal": 1.0, "warmth": 1.0}, [
			Modifiers.entry(&"climate", &"metal", &"mul", maxf(1.0, float(climate_blessing.get("metal_mult", 1.0)))),
			Modifiers.entry(&"elder_bonds", &"warmth", &"add", float(factions.get("metal_bonus", 0.0))),
			Modifiers.entry(&"sendoff_charm", &"warmth", &"add", float(charm.get("metal_speed_bonus", 0.0))),
			Modifiers.entry(&"keepsakes", &"warmth", &"add", float(keepsakes.get("metal_speed", 0.0))),
		])
		metal_mult = float(metal_factors.metal) * float(metal_factors.warmth)
	var periods := int(clock.camp / Data.CAMP_PERIOD) if clock.camp >= Data.CAMP_PERIOD else 0
	if periods > 0:
		var factors := production_factors(state, climate_blessing, factions, charm, keepsakes)
		clock.camp -= periods * Data.CAMP_PERIOD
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
		clock.material_bonus += float(periods) * float(factors.material)
		var eff_periods := floori(clock.material_bonus)
		clock.material_bonus -= float(eff_periods)
		clock.material_cycles += eff_periods
		var mat_steps := int(clock.material_cycles / Data.MATERIAL_EVERY_N_CAMP_TICKS)
		clock.material_cycles -= mat_steps * Data.MATERIAL_EVERY_N_CAMP_TICKS
		Rewards.credit(state, ledger, {"gold": tick_gold, "wood": tick_wood, "materials": _material_yields(state, mat_steps)},
			"camp", {"note": GameText.camp_ui("camp_production.advance_camp.note") % periods, "record_empty": true, "day": day})
	if periods > 0 or day != Data.Calendar.game_day(previous_seconds):
		Achievements.record_unlocks(state)
		changed.emit()
	return delta * metal_mult


static func production_factors(state: Dictionary, climate: Dictionary, factions: Dictionary, charm: Dictionary,
		keepsakes: Dictionary) -> Dictionary:
	var curios: Dictionary = BagShop.curio_display_bonuses(state).bonuses
	var factors := Modifiers.evaluate({"coins": 1.0, "specialty": 1.0, "material": 1.0}, [
		Modifiers.entry(&"neighbor_bonds", &"coins", &"add", CampNpcs.bond_blessing_bonus(state, factions)),
		Modifiers.entry(&"sendoff_charm", &"coins", &"add", float(charm.get("camp_prod_bonus", 0.0))),
		Modifiers.entry(&"keepsakes", &"coins", &"add", float(keepsakes.get("camp_prod", 0.0))),
		Modifiers.entry(&"displayed_curios", &"coins", &"add", float(curios.get("camp_prod", 0.0))),
		Modifiers.entry(&"climate", &"material", &"mul", maxf(1.0, float(climate.get("material_mult", 1.0)))),
		ForgeWorkshop.specialty_material_modifier(state),
		Modifiers.entry(&"craft_bonds", &"specialty", &"add", float(factions.get("mat_bonus", 0.0))),
		Modifiers.entry(&"keepsakes", &"specialty", &"add", float(keepsakes.get("mat_prod", 0.0))),
		Modifiers.entry(&"displayed_curios", &"specialty", &"add", float(curios.get("mat_prod", 0.0))),
	])
	return {
		"gold": maxf(1.0, float(climate.get("gold_mult", 1.0))) * float(factors.coins),
		"wood": maxf(1.0, float(climate.get("wood_mult", 1.0))) * float(factors.coins),
		"material": float(factors.material) * float(factors.specialty),
	}


## 秘银推进：12 小时 1 枚，存满 3 枚后停表，避免离线回来一次补发一堆。
static func advance_metals(state: Dictionary, ledger: EconomyLedger, message: Signal, changed: Signal, delta: float) -> void:
	if delta <= 0.0:
		return
	if int(state.metals) >= Data.METAL_CAP:
		state.metal_clock = 0.0
		return
	state.metal_clock = float(state.metal_clock) + delta
	while float(state.metal_clock) >= float(Data.METAL_PERIOD) and int(state.metals) < Data.METAL_CAP:
		state.metal_clock = float(state.metal_clock) - float(Data.METAL_PERIOD)
		Rewards.credit(state, ledger, {"metals": 1}, "metal_clock",
			{"day": Data.Calendar.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))})
		message.emit(GameText.camp_ui("camp_production.advance_metals") % [int(state.metals), Data.METAL_CAP])
		Achievements.record_unlocks(state)
		changed.emit()


static func apply_offline(state: Dictionary, ledger: EconomyLedger, now: int) -> Dictionary:
	var previous_seen := int(state.last_seen)
	# 挂机有收益时长上限 8 小时（28,800 秒 = 营历 24 日），游戏时刻仅随有收益时长推进。
	var seconds := clampi(now - previous_seen, 0, Data.OFFLINE_CAP_SECONDS)
	var before_game_s := float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var after_game_s := before_game_s + float(seconds)
	state["game_seconds"] = after_game_s
	var periods := int(seconds / Data.CAMP_PERIOD)
	var rewards := {"seconds": seconds, "gold": periods * Data.camp_gold(int(state.camp)),
		"wood": periods * Data.camp_wood(int(state.camp))}
	var eff_mat_periods := int(floor(float(periods) * ForgeWorkshop.specialty_material_mult(state)))
	var mat_steps := int(eff_mat_periods / Data.MATERIAL_EVERY_N_CAMP_TICKS)
	var materials := _material_yields(state, mat_steps)
	var receipt := Rewards.credit(state, ledger, {"gold": rewards.gold, "wood": rewards.wood,
		"materials": materials, "metals": int(seconds / Data.METAL_PERIOD)}, "offline",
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
