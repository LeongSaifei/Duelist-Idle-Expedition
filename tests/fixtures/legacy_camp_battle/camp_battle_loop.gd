extends RefCounted
## 营地战斗的开战、固定步长模拟、休整与再出发。
const Turns = preload("res://tests/fixtures/legacy_camp_battle/camp_battle_turns.gd")
const Data = preload("res://scripts/models/game_data.gd")
const RegionProgression = preload("res://scripts/models/expedition/region_progression.gd")
const ExpeditionRewards = preload("res://scripts/models/expedition/expedition_rewards.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")


static func stop(model: RefCounted) -> void:
	model.running = false
	model.battle_started = false
	model.allies.clear()
	model.enemies.clear()
	model.rest = 0.0
	model.combat_clock = 0.0
	model.status = GameText.battle_ui("camp_battle_loop.stop.model_status")
	model.changed.emit()


static func begin(model: RefCounted) -> void:
	if not model.battle_started:
		model.running = true
	model.battle_started = true
	RegionProgression.normalize_stage(model.state)
	model.combat_clock = 0.0
	var boss := int(model.state.stage) == Data.DUEL_STAGE
	Turns.prepare_units(model, boss)
	model.status = GameText.battle_ui("camp_battle_loop.begin.model_status") if boss else GameText.battle_ui("camp_battle_loop.begin.model_status_2")
	model.rest = 0.0
	model.changed.emit()


static func advance(model: RefCounted, delta: float) -> void:
	if not model.running or not model.battle_started:
		return
	var remaining := minf(delta, 60.0) * int(model.speed)
	while remaining > 0.0:
		var step := minf(remaining, 0.05)
		remaining -= step
		_step(model, step)


static func _step(model: RefCounted, delta: float) -> void:
	if model.rest > 0.0:
		model.rest -= delta
		if model.rest <= 0.0:
			begin(model)
		return
	model.combat_clock += delta
	var outcome := Turns.advance(model.allies, model.enemies, model.hit, delta)
	if outcome == Turns.Outcome.WON:
		_win(model)
		return
	if outcome == Turns.Outcome.LOST or model.combat_clock >= 120.0:
		model.status = GameText.battle_ui("camp_battle_loop.step.model_status")
		model.rest = 8.0
		model.message.emit(CopyCatalog.FEEDBACK["retreat_safe"])
		model.changed.emit()


static func _win(model: RefCounted) -> void:
	var region := int(model.state.region)
	var stage := int(model.state.stage)
	model.recent_loot = ExpeditionRewards.grant_stage(model.state, model.ledger, model.journey_day(), region, stage)
	model.message.emit(model.recent_loot)
	model.status = GameText.battle_ui("camp_battle_loop.win.model_status")
	model.rest = 3.0
	RegionProgression.advance_after_camp_win(model.state, region, stage)
	model._check_achievements()
	model.changed.emit()
