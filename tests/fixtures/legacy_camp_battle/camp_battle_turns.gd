extends RefCounted
## 营地战斗单位与行动顺序。每步先结算友方行动，再由存活的敌人还击。
const Data = preload("res://scripts/models/game_data.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")

enum Outcome { ONGOING, WON, LOST }


static func prepare_units(model: RefCounted, boss: bool) -> void:
	var state: Dictionary = model.state
	var allies: Array = model.allies
	var enemies: Array = model.enemies
	allies.clear()
	enemies.clear()
	var charm := CampNpcs.active_charm(state, model.journey_day())
	var atk_bonus := float(charm.get("combat_atk_bonus", 0.0))
	for id in state.party:
		var unit := _ally_stats(model, String(id))
		if atk_bonus > 0.0:
			unit.atk = maxi(int(unit.atk) + 1, int(round(float(unit.atk) * (1.0 + atk_bonus))))
		unit.merge({"id": id, "health": unit.hp, "timer": 0.3 + allies.size() * 0.15, "turns": 0})
		allies.append(unit)
	var region_index := int(state.region)
	var stage := int(state.stage)
	var region: Dictionary = Data.REGIONS[region_index]
	var scale_factor := 1.0 + (stage - 1) * 0.25
	var hp := int(float(region.hp) * scale_factor * (3.5 if boss else 1.0))
	var atk := int(float(region.atk) * scale_factor * (1.6 if boss else 1.0))
	for i in range(1 if boss else 3):
		enemies.append({"id": "boss" if boss else "slime", "hp": hp, "health": hp,
			"atk": atk, "def": region_index * 3 + stage, "timer": 1.0 + i * 0.35,
			"interval": 1.7, "turns": 0})


static func refresh_ally_stats(model: RefCounted, id: String) -> void:
	for unit in model.allies:
		if unit.id == id:
			var updated := _ally_stats(model, id)
			var alive: bool = unit.health > 0
			unit.health = mini(int(updated.hp), int(unit.health) + int(updated.hp - unit.hp)) if alive else 0
			unit.merge(updated, true)


static func _ally_stats(model: RefCounted, id: String) -> Dictionary:
	return Data.stats(model.member_by_id(id), model.combat_mods_for(id, 0))


static func advance(allies: Array, enemies: Array, hit: Signal, delta: float) -> Outcome:
	_act_allies(allies, enemies, hit, delta)
	if _first_alive(enemies) < 0:
		return Outcome.WON
	_act_enemies(allies, enemies, hit, delta)
	return Outcome.LOST if _first_alive(allies) < 0 else Outcome.ONGOING


static func _act_allies(allies: Array, enemies: Array, hit: Signal, delta: float) -> void:
	for i in range(allies.size()):
		var unit: Dictionary = allies[i]
		if unit.health <= 0:
			continue
		unit.timer -= delta
		if unit.timer > 0:
			continue
		unit.timer += float(unit.interval)
		unit.turns += 1
		var target := _first_alive(enemies)
		if target < 0:
			break
		_use_attack(allies, enemies, hit, i, target)


static func _use_attack(allies: Array, enemies: Array, hit: Signal, attacker: int, target: int) -> void:
	var unit: Dictionary = allies[attacker]
	var period := 3 if unit.id in ["cleric", "mage", "warden"] else 4
	var special := int(unit.turns) % period == 0
	if special and unit.id == "cleric":
		var weakest := attacker
		for j in range(allies.size()):
			if allies[j].health > 0 and float(allies[j].health) / allies[j].hp < float(allies[weakest].health) / allies[weakest].hp:
				weakest = j
		var amount := mini(int(unit.atk) * 3, int(allies[weakest].hp - allies[weakest].health))
		allies[weakest].health += amount
		hit.emit("allies", weakest, -amount, true)
	elif special and unit.id == "mage":
		for j in range(enemies.size()):
			if enemies[j].health > 0:
				_damage(hit, enemies, j, int(unit.atk) * 2, "enemies", true)
	else:
		var multiplier := (3 if unit.id == "rogue" else 2) if special else 1
		_damage(hit, enemies, target, int(unit.atk) * multiplier, "enemies", special)
		if special and unit.id == "warden":
			var healing := mini(45, int(unit.hp - unit.health))
			unit.health += healing
			hit.emit("allies", attacker, -healing, true)


static func _act_enemies(allies: Array, enemies: Array, hit: Signal, delta: float) -> void:
	for i in range(enemies.size()):
		var unit: Dictionary = enemies[i]
		if unit.health <= 0:
			continue
		unit.timer -= delta
		if unit.timer <= 0:
			unit.timer += float(unit.interval)
			unit.turns += 1
			var target := _first_alive(allies)
			if target >= 0:
				_damage(hit, allies, target, int(unit.atk), "allies", false)


static func _damage(hit: Signal, team: Array, index: int, attack: int, side: String, special: bool) -> void:
	var amount := maxi(1, attack - int(team[index].def))
	team[index].health = maxi(0, int(team[index].health) - amount)
	hit.emit(side, index, amount, special)


static func _first_alive(team: Array) -> int:
	for i in range(team.size()):
		if team[i].health > 0:
			return i
	return -1
