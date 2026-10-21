extends RefCounted
## Deterministic simulation with no scene-tree or rendering dependencies.
const Data = preload("res://scripts/game_data.gd")
signal changed
signal message(text: String)
signal hit(side: String, index: int, amount: int, skill: bool)

var state: Dictionary = Data.starting_state()
var allies: Array = []
var enemies: Array = []
var running := false
var battle_started := false
var speed := 1
var rest := 0.0
var camp_clock := 0.0
var combat_clock := 0.0
var status := "等待远征准备"
var recent_loot := "整装出发，旅途总有新的发现。"

func _init(start_immediately := false) -> void:
	# The interface shell stays idle. Legacy simulation tests can explicitly opt in.
	if start_immediately:
		begin_battle()

func stop_battle() -> void:
	running = false
	battle_started = false
	allies.clear()
	enemies.clear()
	rest = 0.0
	combat_clock = 0.0
	status = "等待远征准备"
	changed.emit()

func member_by_id(id: String) -> Dictionary:
	for member in state.roster:
		if member.id == id:
			return member
	return {}

func begin_battle() -> void:
	if not battle_started:
		running = true
	battle_started = true
	allies.clear()
	enemies.clear()
	combat_clock = 0.0
	for id in state.party:
		var member := member_by_id(id)
		var unit := Data.stats(member)
		unit.merge({"id": id, "health": unit.hp, "timer": 0.3 + allies.size() * 0.15, "turns": 0})
		allies.append(unit)
	var region: Dictionary = Data.REGIONS[int(state.region)]
	var boss: bool = int(state.stage) == 5
	var scale_factor: float = 1.0 + (int(state.stage) - 1) * 0.25
	for i in range(1 if boss else 3):
		var hp := int(float(region.hp) * scale_factor * (3.5 if boss else 1.0))
		enemies.append({"id": "boss" if boss else "slime", "hp": hp, "health": hp,
			"atk": int(float(region.atk) * scale_factor * (1.6 if boss else 1.0)),
			"def": int(state.region) * 3 + int(state.stage), "timer": 1.0 + i * 0.35,
			"interval": 1.7, "turns": 0})
	status = "首领挑战" if boss else "远征进行中"
	rest = 0.0
	changed.emit()

func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	# Camp production follows real elapsed time, not the battle speed setting.
	camp_clock += delta
	if camp_clock >= 5.0:
		var periods := int(camp_clock / 5.0)
		camp_clock -= periods * 5.0
		state.gold += periods * int(state.camp) * 3
		state.wood += periods * int(state.camp)
		changed.emit()
	if not running or not battle_started:
		return
	var remaining := minf(delta, 60.0) * speed
	while remaining > 0.0:
		var step := minf(remaining, 0.05)
		remaining -= step
		_step_battle(step)

func _step_battle(delta: float) -> void:
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			begin_battle()
		return
	combat_clock += delta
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
		var special: bool = int(unit.turns) % (3 if unit.id in ["cleric", "mage", "warden"] else 4) == 0
		if special and unit.id == "cleric":
			var weakest := i
			for j in range(allies.size()):
				if allies[j].health > 0 and float(allies[j].health) / allies[j].hp < float(allies[weakest].health) / allies[weakest].hp:
					weakest = j
			var amount := mini(int(unit.atk) * 3, int(allies[weakest].hp - allies[weakest].health))
			allies[weakest].health += amount
			hit.emit("allies", weakest, -amount, true)
		elif special and unit.id == "mage":
			for j in range(enemies.size()):
				if enemies[j].health > 0:
					_damage(enemies, j, int(unit.atk) * 2, "enemies", true)
		else:
			var multiplier := (3 if unit.id == "rogue" else 2) if special else 1
			_damage(enemies, target, int(unit.atk) * multiplier, "enemies", special)
			if special and unit.id == "warden":
				var healing := mini(45, int(unit.hp - unit.health))
				unit.health += healing
				hit.emit("allies", i, -healing, true)
	if _first_alive(enemies) < 0:
		_win()
		return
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
				_damage(allies, target, int(unit.atk), "allies", false)
	if _first_alive(allies) < 0 or combat_clock >= 120.0:
		status = "休整中 · 8 秒后再出发"
		rest = 8.0
		message.emit("小队暂时撤退，资源不会丢失。升级成员或强化装备后再试。")
		changed.emit()

func _damage(team: Array, index: int, attack: int, side: String, special: bool) -> void:
	var amount := maxi(1, attack - int(team[index].def))
	team[index].health = maxi(0, int(team[index].health) - amount)
	hit.emit(side, index, amount, special)

func _first_alive(team: Array) -> int:
	for i in range(team.size()):
		if team[i].health > 0:
			return i
	return -1

func _win() -> void:
	var region: Dictionary = Data.REGIONS[int(state.region)]
	var boss: bool = int(state.stage) == 5
	var gold := int(region.gold) + int(state.stage) * 6
	var wood := int(region.wood) + int(state.stage)
	if boss:
		gold *= 3
		wood *= 3
	state.gold += gold
	state.wood += wood
	state.wins += 1
	recent_loot = "战斗胜利！  +%d 金币  +%d 木材" % [gold, wood]
	message.emit(recent_loot)
	status = "胜利 · 整理战利品"
	rest = 3.0
	if boss and int(state.region) < Data.REGIONS.size() - 1:
		state.unlocked = maxi(int(state.unlocked), int(state.region) + 1)
	if state.auto_advance:
		if int(state.stage) < 5:
			state.stage += 1
		elif int(state.region) < Data.REGIONS.size() - 1:
			state.region += 1
			state.stage = 1
	changed.emit()

func upgrade(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or int(member.level) >= Data.MAX_LEVEL:
		return false
	var cost := Data.level_cost(member)
	if int(state.gold) < cost:
		return false
	state.gold -= cost
	member.level += 1
	_refresh_stats(id)
	message.emit("%s 升至 Lv.%d" % [Data.hero(id).name, member.level])
	changed.emit()
	return true

func forge(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or int(member.gear) >= Data.MAX_GEAR:
		return false
	var cost := Data.forge_cost(member)
	if int(state.wood) < cost:
		return false
	state.wood -= cost
	member.gear += 1
	_refresh_stats(id)
	message.emit("%s 的装备强化至 +%d" % [Data.hero(id).name, member.gear])
	changed.emit()
	return true

func _refresh_stats(id: String) -> void:
	for unit in allies:
		if unit.id == id:
			var updated := Data.stats(member_by_id(id))
			var alive: bool = unit.health > 0
			unit.health = mini(int(updated.hp), int(unit.health) + int(updated.hp - unit.hp)) if alive else 0
			unit.merge(updated, true)

func recruit(id: String) -> bool:
	if Data.hero(id).is_empty() or not member_by_id(id).is_empty():
		return false
	var cost := Data.recruit_cost(state.roster.size())
	if int(state.gold) < cost:
		return false
	state.gold -= cost
	state.roster.append({"id": id, "level": 1, "gear": 0})
	message.emit("%s 加入旅团！在成员面板安排出战。" % Data.hero(id).name)
	changed.emit()
	return true

func toggle_party(id: String) -> bool:
	if member_by_id(id).is_empty():
		return false
	if state.party.has(id):
		if state.party.size() <= 1:
			return false
		state.party.erase(id)
	else:
		if state.party.size() >= 4:
			return false
		state.party.append(id)
	if battle_started:
		begin_battle()
		message.emit("阵容已调整，当前战斗重新开始。出战顺序决定前后排。")
	else:
		changed.emit()
		message.emit("队伍配置已更新，远征尚未开始。")
	return true

func upgrade_camp() -> bool:
	var gold_cost := int(state.camp) * 120
	var wood_cost := int(state.camp) * 20
	if int(state.camp) >= Data.MAX_CAMP or int(state.gold) < gold_cost or int(state.wood) < wood_cost:
		return false
	state.gold -= gold_cost
	state.wood -= wood_cost
	state.camp += 1
	changed.emit()
	message.emit("营地升级！每 5 秒产出 %d 金币和 %d 木材。" % [int(state.camp) * 3, state.camp])
	return true

func select_region(index: int) -> bool:
	if index < 0 or index > int(state.unlocked) or index >= Data.REGIONS.size():
		return false
	state.region = index
	state.stage = 1
	if battle_started:
		begin_battle()
	else:
		changed.emit()
	return true

func apply_offline(now: int) -> Dictionary:
	var seconds := clampi(now - int(state.last_seen), 0, 8 * 3600)
	var periods := int(seconds / 5.0)
	var rewards := {"seconds": seconds, "gold": periods * int(state.camp) * 3, "wood": periods * int(state.camp)}
	state.gold += rewards.gold
	state.wood += rewards.wood
	state.last_seen = maxi(now, int(state.last_seen))
	return rewards
