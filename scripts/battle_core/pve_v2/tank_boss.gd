extends RefCounted

const Hurt := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const MageBoss := preload("res://scripts/battle_core/pve_v2/mage_boss.gd")

const PROFILE := "tank_boss"
const NUKE := "tank_boss_nuke"
const POISON := "tank_boss_poison"
const RECOVERY := "tank_boss_recovery"
const SIDE := 3
const BODY_SIZE := Vector2(SIDE, SIDE)
const RADII := [1.1, 2.1, 3.4, 5.0]
const DAMAGES := [96, 48, 24, 12, 6]
const FIRST_LAUNCH := 4.0
const WINDUP := 3.0
const CYCLE := 15.0
const POISON_OFFSET := 5.0
const SUMMON_OFFSET := 10.0
const POISON_INTERVAL := 3.0
const POISON_DAMAGE := 12
const POISON_RADIUS := 1.4
const RECOVERY_RADIUS := 1.4
const POISON_REFUND := 0.5
const SUMMON_COUNT := 4
const ADD_HP := 30
const ADD_DAMAGE := 4
const SHELL_SPEED := 8.0
const COLOR_BODY := Color("183d2d")
const COLOR_EDGE := Color("6aca96")
const COLOR_BLAST := Color("b4f77b")
const COLOR_POISON := Color("8fe164")

var unit: Dictionary
var anchor: Vector2i
var _spawn_cells: Array[Vector2i] = []
var _poison: Dictionary = {}
var _guards: Dictionary = {}
var _summoned := 0


static func summary() -> String:
	return "%d×%d 静止首领 最近目标核弹（从内到外：%s 伤害，内四档半径 %s 格，最外档覆盖其余全场） 以最近目标为中心对半径 %.1f 格施加毒素，每 %.0f 秒失去 %d 生命，不叠加、不刷新 空隙召唤最多 %d 名护卫（生命 %d，伤害 %d） 护卫阵亡时在半径 %.1f 格内解毒并返还本次实际毒伤的 %.0f%% 每 %.0f 秒循环" % [
		SIDE, SIDE, "/".join(DAMAGES.map(func(value): return str(value))),
		"/".join(RADII.map(func(value): return str(value))),
		POISON_RADIUS, POISON_INTERVAL, POISON_DAMAGE, SUMMON_COUNT, ADD_HP, ADD_DAMAGE,
		RECOVERY_RADIUS, POISON_REFUND * 100.0, CYCLE,
	]


static func apply_definition(stats: Dictionary) -> void:
	stats["body_size"] = BODY_SIZE
	stats["hurt_shape"] = "rect"
	stats.erase("hurt_radius")
	stats["move_speed"] = 0.0


static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + BODY_SIZE * 0.5


static func spawn_ring(cell: Vector2i) -> Array[Vector2i]:
	var ring: Array[Vector2i] = []
	for y in range(-1, SIDE + 1):
		for x in range(-1, SIDE + 1):
			if x == -1 or y == -1 or x == SIDE or y == SIDE:
				ring.append(cell + Vector2i(x, y))
	return ring


func _init(boss: Dictionary, cell: Vector2i, map: Dictionary) -> void:
	unit = boss
	anchor = cell
	var rows: Array = map.get("terrain", [])
	for candidate in spawn_ring(anchor):
		if candidate.x < 0 or candidate.y < 0 or candidate.x >= int(map["width"]) or candidate.y >= int(map["height"]):
			continue
		if rows.is_empty() or String(rows[candidate.y])[candidate.x] != "#":
			_spawn_cells.append(candidate)


func _nearest(sim: RefCounted) -> String:
	var ids: Array[String] = []
	var distances: Array = []
	var nearest := INF
	for target in sim._units:
		if target["team"] != "red" or float(target["hp"]) <= 0.0:
			continue
		var id: String = target["id"]
		var distance: float = target["position"].distance_to(unit["position"])
		ids.append(id)
		distances.append(distance)
		nearest = minf(nearest, distance)
	return sim._deterministic_pick(unit, sim._epsilon_candidates(ids, distances, nearest))


func _phase_tick(sim: RefCounted, tick: int) -> int:
	return posmod(tick - sim._ticks_for_seconds(FIRST_LAUNCH), sim._ticks_for_seconds(CYCLE))


func step(sim: RefCounted, tick: int, pending: Array) -> void:
	var interval: int = sim._ticks_for_seconds(POISON_INTERVAL)
	for id in _poison.keys():
		var target: Dictionary = sim._units_by_id[id]
		if float(target["hp"]) <= 0.0:
			_poison.erase(id)
			continue
		var poison: Dictionary = _poison[id]
		if tick == poison["due"]:
			pending.append(_damage(id, target["position"], POISON_DAMAGE, POISON))
			poison["due"] = tick + interval
	if float(unit["hp"]) <= 0.0:
		return
	var elapsed := _phase_tick(sim, tick)
	var first_launch: int = sim._ticks_for_seconds(FIRST_LAUNCH)
	if elapsed == sim._ticks_for_seconds(CYCLE - WINDUP):
		sim._emit(tick, "tank_boss_windup", {"source_id": unit["id"]})
	if tick < first_launch:
		return
	if elapsed == 0:
		_launch(sim, tick)
	elif elapsed == sim._ticks_for_seconds(POISON_OFFSET):
		_cast_poison(sim, tick, interval)
	elif elapsed == sim._ticks_for_seconds(SUMMON_OFFSET):
		_summon(sim, tick)


func _cast_poison(sim: RefCounted, tick: int, interval: int) -> void:
	var center_id := _nearest(sim)
	if center_id.is_empty():
		return
	var aim: Vector2 = sim._units_by_id[center_id]["position"]
	sim._emit(tick, "tank_boss_poison_area", {
		"source_id": unit["id"], "target_id": center_id, "position": aim, "radius": POISON_RADIUS,
	})
	for target in sim._units:
		var id: String = target["id"]
		if target["team"] != "red" or float(target["hp"]) <= 0.0 or _poison.has(id):
			continue
		if Hurt.edge_distance(aim, target) > POISON_RADIUS + 0.000001:
			continue
		_poison[id] = {"due": tick + interval, "damage": 0.0}
		sim._emit(tick, "tank_boss_poisoned", {
			"source_id": unit["id"], "target_id": id, "position": target["position"],
		})


func _launch(sim: RefCounted, tick: int) -> void:
	var id := _nearest(sim)
	if id.is_empty():
		return
	var destination: Vector2 = sim._units_by_id[id]["position"]
	var shell_id := "pr%d" % sim._next_projectile_number
	sim._next_projectile_number += 1
	sim._projectiles.append({
		"id": shell_id, "team": "blue", "kind": NUKE, "position": unit["position"],
		"destination": destination, "target_id": id, "source_id": unit["id"],
		"speed": SHELL_SPEED, "damage": DAMAGES[0], "aoe_radius": Vector2(sim._map["width"], sim._map["height"]).length(), "spawn_tick": tick,
	})
	sim._emit(tick, "tank_boss_launched", {"source_id": unit["id"], "target_id": id, "position": destination})


func impact(sim: RefCounted, position: Vector2, tick: int, pending: Array) -> void:
	sim._emit(tick, "tank_boss_impact", {"source_id": unit["id"], "position": position})
	for target in sim._units:
		if target["team"] != "red" or float(target["hp"]) <= 0.0:
			continue
		var edge := Hurt.edge_distance(position, target)
		var amount := int(DAMAGES.back())
		for index in RADII.size():
			if edge <= RADII[index] + 0.000001:
				amount = DAMAGES[index]
				break
		pending.append(_damage(target["id"], target["position"], amount, NUKE))


func _damage(target_id: String, position: Vector2, amount: int, kind: String) -> Dictionary:
	return {
		"source_id": unit["id"], "target_id": target_id, "position": position,
		"amount": float(amount), "kind": kind,
	}


func _summon(sim: RefCounted, tick: int) -> void:
	var occupied := {}
	for other in sim._units:
		if float(other["hp"]) > 0.0:
			var position: Vector2 = other["position"]
			occupied[Vector2i(position.floor())] = true
	var available: Array[Vector2i] = []
	for cell in _spawn_cells:
		if not occupied.has(cell) and sim._terrain.position_clear(Vector2(cell) + Vector2(0.5, 0.5)):
			available.append(cell)
	var count := mini(SUMMON_COUNT, available.size())
	for _i in count:
		var index: int = sim._rng.randi_range(0, available.size() - 1)
		var position := Vector2(available[index]) + Vector2(0.5, 0.5)
		available.remove_at(index)
		_summoned += 1
		var id := "%s_guard_%d" % [unit["id"], _summoned]
		var guard: Dictionary = sim._make_unit(id, "blue", "warrior", position, {
			"hp": ADD_HP, "damage": ADD_DAMAGE,
		}, sim._classes)
		_guards[id] = guard
		sim._units.append(guard)
		sim._units_by_id[id] = guard
		sim._enemy_count += 1
		sim._emit(tick, "tank_boss_summon", {"source_id": unit["id"], "unit_id": id, "position": position})


func record_poison_damage(target_id: String, amount: float) -> void:
	if _poison.has(target_id):
		_poison[target_id]["damage"] += amount


func settle(sim: RefCounted, tick: int) -> void:
	for id in _guards.keys():
		var guard: Dictionary = _guards[id]
		if float(guard["hp"]) > 0.0:
			continue
		_guards.erase(id)
		var position: Vector2 = guard["position"]
		sim._emit(tick, "hit", {
			"source_id": id, "position": position, "kind": RECOVERY, "aoe_radius": RECOVERY_RADIUS,
		})
		for target in sim._units:
			var target_id: String = target["id"]
			if not _poison.has(target_id) or float(target["hp"]) <= 0.0:
				continue
			if not Hurt.area_hits(position, RECOVERY_RADIUS, target):
				continue
			var refund := float(_poison[target_id]["damage"]) * POISON_REFUND
			_poison.erase(target_id)
			sim._emit(tick, "tank_boss_cleansed", {"source_id": id, "target_id": target_id, "position": target["position"]})
			MageBoss.heal(sim, id, target, refund, tick)


func snapshot(sim: RefCounted) -> Dictionary:
	var tick: int = maxi(0, sim._tick - 1)
	var windup_ticks: int = sim._ticks_for_seconds(WINDUP)
	var remaining: int = sim._ticks_for_seconds(CYCLE) - _phase_tick(sim, tick)
	var alive := float(unit["hp"]) > 0.0
	var aiming := alive and remaining <= windup_ticks
	return {
		"position": unit["position"], "active": alive, "target_id": _nearest(sim) if aiming else "",
		"windup_progress": 1.0 - float(remaining) / windup_ticks if aiming else 0.0,
		"poisoned": _poison.keys(),
	}
