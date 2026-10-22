extends "res://scripts/contracts/gameplay_module.gd"
## Deterministic simulation with no scene-tree or rendering dependencies.
const Data = preload("res://scripts/models/game_data.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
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
		state.gold += periods * Data.camp_gold(int(state.camp))
		state.wood += periods * Data.camp_wood(int(state.camp))
		_check_achievements()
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
	if member.is_empty() or int(member.level) >= Data.level_cap(int(state.camp)):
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
	var gold_cost := Data.camp_upgrade_gold(int(state.camp))
	var wood_cost := Data.camp_upgrade_wood(int(state.camp))
	if int(state.camp) >= Data.MAX_CAMP or int(state.gold) < gold_cost or int(state.wood) < wood_cost:
		return false
	state.gold -= gold_cost
	state.wood -= wood_cost
	state.camp += 1
	changed.emit()
	message.emit("营地升级！每 5 秒产出 %d 金币和 %d 木材，队伍上限提升到 Lv.%d。" % [
		Data.camp_gold(int(state.camp)), Data.camp_wood(int(state.camp)), Data.level_cap(int(state.camp))])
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
	var rewards := {"seconds": seconds, "gold": periods * Data.camp_gold(int(state.camp)),
		"wood": periods * Data.camp_wood(int(state.camp))}
	state.gold += rewards.gold
	state.wood += rewards.wood
	state.last_seen = maxi(now, int(state.last_seen))
	_check_achievements()
	return rewards

func availability(action: String, id := "") -> Dictionary:
	var member: Dictionary = member_by_id(id)
	var reason := ""
	var cost := 0
	match action:
		"upgrade", "forge":
			if member.is_empty():
				reason = "请先招募这位成员"
			else:
				var level := int(member.level) if action == "upgrade" else int(member.gear)
				var limit := Data.level_cap(int(state.camp)) if action == "upgrade" else Data.MAX_GEAR
				cost = Data.level_cost(member) if action == "upgrade" else Data.forge_cost(member)
				var balance := int(state.gold) if action == "upgrade" else int(state.wood)
				if level >= limit:
					if action == "upgrade":
						reason = "营地需达到 Lv.%d 才能继续升级" % Data.camp_for_level(level + 1)
					else:
						reason = "装备已达到最高强化等级"
				elif balance < cost:
					reason = "还差 %d %s" % [cost - balance, "金币" if action == "upgrade" else "木材"]
		"recruit":
			cost = Data.recruit_cost(state.roster.size())
			if Data.hero(id).is_empty():
				reason = "找不到这位成员"
			elif not member.is_empty():
				reason = "这位成员已经加入旅团"
			elif int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"party":
			if member.is_empty():
				reason = "请先招募这位成员"
			elif state.party.has(id) and state.party.size() == 1:
				reason = "至少保留 1 名出战成员"
			elif not state.party.has(id) and state.party.size() >= 4:
				reason = "队伍已满，请先撤下一名成员"
		"camp":
			cost = Data.camp_upgrade_gold(int(state.camp))
			if int(state.camp) >= Data.MAX_CAMP:
				reason = "营地已达到最高等级"
			elif int(state.gold) < cost or int(state.wood) < Data.camp_upgrade_wood(int(state.camp)):
				reason = "需要 %d 金币与 %d 木材" % [cost, Data.camp_upgrade_wood(int(state.camp))]
		_:
			reason = "暂不支持此操作"
	return {"ok": reason.is_empty(), "reason": reason, "cost": cost}

func execute(action: String, id := "") -> Dictionary:
	var result := availability(action, id)
	if not result.ok:
		return result
	match action:
		"upgrade": result.ok = upgrade(id)
		"forge": result.ok = forge(id)
		"recruit": result.ok = recruit(id)
		"party": result.ok = toggle_party(id)
		"camp": result.ok = upgrade_camp()
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		_check_achievements()
	return result


## 全量重算成就（成就数量在两位数，成本可忽略）。
## 只写 state.achievements，不动任何数值，所以不需要重新平衡。
func _check_achievements() -> void:
	var unlocked: Array = state.get("achievements", [])
	var fresh := Achievements.newly_unlocked(state, unlocked)
	if fresh.is_empty():
		return
	for id in fresh:
		unlocked.append(id)
		message.emit("成就达成：%s" % Achievements.name_of(id))
	state.achievements = unlocked


func achievement_snapshot() -> Dictionary:
	var rows := Achievements.evaluate(state)
	var unlocked_count := 0
	for row in rows:
		if bool(row.done):
			unlocked_count += 1
	return {"rows": rows, "unlocked": unlocked_count, "total": rows.size()}

func export_state() -> Dictionary:
	return state.duplicate(true)

func initial_state() -> Dictionary:
	return Data.starting_state()

func restore_state(value: Dictionary) -> void:
	state = value.duplicate(true)
	speed = 1
	camp_clock = 0.0
	stop_battle()

func progress() -> Dictionary:
	return {"fraction": clampf(camp_clock / 5.0, 0.0, 1.0), "remaining": maxf(0.0, 5.0 - camp_clock)}

func _growth(member: Dictionary, field: String) -> Dictionary:
	var upgraded := member.duplicate(true)
	upgraded[field] += 1
	var before := Data.stats_precise(member)
	var after := Data.stats_precise(upgraded)
	return {"hp": snappedf(float(after.hp) - float(before.hp), 0.1),
		"atk": snappedf(float(after.atk) - float(before.atk), 0.1),
		"def": snappedf(float(after.def) - float(before.def), 0.1)}

func snapshot() -> Dictionary:
	# Detached projection: views cannot mutate the saved state or definitions.
	var members := {}
	var cap := Data.level_cap(int(state.camp))
	for hero in Data.HEROES:
		var member := member_by_id(hero.id)
		var display: Dictionary = member if not member.is_empty() else {"id": hero.id, "level": 1, "gear": 0}
		var commands := {}
		for action in ["upgrade", "recruit", "party", "forge"]:
			commands[action] = availability(action, hero.id)
		members[hero.id] = {"hero": hero, "member": member, "display_member": display,
			"owned": not member.is_empty(), "stats": Data.stats(display), "actions": commands,
			"level_cap": cap, "battle_class": StatMapper.battle_class(hero.id),
			"power": StatMapper.power(hero.id, display),
			"level_at_limit": int(display.level) >= cap, "gear_at_limit": int(display.gear) >= Data.MAX_GEAR,
			"level_growth": _growth(display, "level"), "gear_growth": _growth(display, "gear"),
			"gear_interval_growth": _gear_interval_growth(display)}
	var camp := int(state.camp)
	return {"gold": int(state.gold), "wood": int(state.wood), "party": state.party,
		"party_limit": Data.PARTY_LIMIT, "roster_count": state.roster.size(), "catalog": Data.HEROES,
		"members": members, "level_cap": cap, "achievements": achievement_snapshot(),
		"camp": {"level": camp, "period": 5.0, "gold_per_tick": Data.camp_gold(camp),
			"wood_per_tick": Data.camp_wood(camp),
			"gold_growth": Data.CAMP_GOLD_PER_LEVEL, "wood_growth": Data.CAMP_WOOD_PER_LEVEL,
			"at_limit": camp >= Data.MAX_CAMP, "level_cap": cap,
			"next_level_cap": Data.level_cap(mini(Data.MAX_CAMP, camp + 1)),
			"upgrade": {"gold": Data.camp_upgrade_gold(camp), "wood": Data.camp_upgrade_wood(camp)},
			"action": availability("camp")}}.duplicate(true)


func _gear_interval_growth(member: Dictionary) -> float:
	var upgraded := member.duplicate(true)
	upgraded.gear += 1
	return snappedf(float(Data.stats(member).interval) - float(Data.stats(upgraded).interval), 0.01)
