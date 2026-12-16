extends RefCounted

const PROFILE := "warrior_boss"
const CLONE := "warrior_clone"
const SKILLS := ["cone", "rain", "laser"]
const SUMMARY := "中央本体不可选中，四分身共享生命。分身依次近敌扇形斩击，四分身齐射激光，或发动全图弹幕。半血召唤四角图腾，图腾在场时伤害 +50%，击破后瘫痪 15 秒并承受 160% 伤害。\n扇形 60°／90°，每击 4 点；激光每束 2 点。普通前摇／冷却 2／5 秒，狂暴 1／3 秒。"
const Hurt := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const CONE_DAMAGE := 4
const CONE_GAP := 12
const CONE_ANGLE := PI / 3.0
const SECOND_CONE_ANGLE := PI / 2.0
const RAIN_DAMAGE := 3
const LASER_DAMAGE := 2
const RAIN_COUNT := 30
const RAIN_RADIUS := 1.35
const SECOND_RAIN_RADIUS := 1.8
const RAGE_RAIN_RADIUS := 1.7
const TOTEM_HP := 120.0
const TOTEM_HEAL_TICKS := 30
const TOTEM_HEAL_STEP_TICKS := 900
const TOTEM_HEAL_START_AMOUNT := 4
const TOTEM_TEAM_HEAL := 12.0
const BOSS_RADIUS := 0.8
const WINDUP := 120
const COOLDOWN := 300
const RAGE_WINDUP := 60
const RAGE_COOLDOWN := 180
const TOTEM_DELAY := 120
const STUN_DURATION := 900

var unit: Dictionary
var stage := "first"
var phase := "windup"
var phase_start := 0
var phase_end := WINDUP
var cooldown_ticks := COOLDOWN
var skill := ""
var clones: Dictionary = {}
var cone_order: Array[String] = []
var cone_targets: Dictionary = {}
var laser_ids: Array[String] = []
var rain_points: Array[Vector2] = []
var cone_angle := CONE_ANGLE
var cone_aims: Dictionary = {}
var next_shot := 0
var totem_tick := 0
var totems: Array[Dictionary] = []
var handled_totem_deaths := {}
var board_size: Vector2


func _init(boss: Dictionary, map: Dictionary) -> void:
	unit = boss
	board_size = Vector2(float(map["width"]), float(map["height"]))


static func apply_definition(stats: Dictionary) -> void:
	stats["body_size"] = Vector2.ONE * BOSS_RADIUS * 2.0
	stats["hurt_radius"] = BOSS_RADIUS
	stats["hurt_shape"] = "circle"
	stats["damage"] = 0.0
	stats["range"] = 0.0


static func totem_cells(width: int, height: int) -> Array[Vector2i]:
	return [Vector2i(1, 1), Vector2i(width - 2, 1), Vector2i(1, height - 2), Vector2i(width - 2, height - 2)]


static func clone_cells(anchor: Vector2i) -> Array[Vector2i]:
	return [anchor + Vector2i(0,-2), anchor + Vector2i(3,0), anchor + Vector2i(0,2), anchor + Vector2i(-3,0)]


func _players(sim: RefCounted) -> Array[Dictionary]:
	var players: Array[Dictionary] = []
	for actor in sim._units:
		if actor["team"] == "red" and float(actor["hp"]) > 0.0:
			players.append(actor)
	return players


func _track_cone(sim: RefCounted) -> void:
	var players := _players(sim)
	for clone_id in cone_order:
		var actor: Dictionary = clones[clone_id]
		var ids: Array[String] = []
		var distances: Array = []
		var nearest := INF
		for player in players:
			var distance: float = sim._edge_distance(actor, player)
			ids.append(player["id"])
			distances.append(distance)
			nearest = minf(nearest, distance)
		var candidates: Array[String] = sim._epsilon_candidates(ids, distances, nearest)
		if candidates.is_empty():
			cone_targets.erase(clone_id)
		elif not candidates.has(cone_targets.get(clone_id, "")):
			cone_targets[clone_id] = candidates[0] if candidates.size() == 1 else candidates[sim._rng.randi_range(0, candidates.size()-1)]


func _begin(sim: RefCounted, tick: int) -> void:
	var enraged := stage == "totems" and not totems.is_empty()
	phase = "windup"
	phase_start = tick
	phase_end = tick + (RAGE_WINDUP if enraged else WINDUP)
	cooldown_ticks = RAGE_COOLDOWN if enraged else COOLDOWN
	skill = SKILLS[sim._rng.randi_range(0, SKILLS.size() - 1)]
	cone_angle = SECOND_CONE_ANGLE if stage == "second" else CONE_ANGLE
	laser_ids.clear()
	cone_order.clear()
	cone_targets.clear()
	cone_aims.clear()
	next_shot = 0
	if skill == "cone":
		var slots := clones.keys()
		while not slots.is_empty():
			var index: int = sim._rng.randi_range(0, slots.size() - 1)
			cone_order.append(slots[index])
			slots.remove_at(index)
	elif skill == "laser":
		var candidates := _players(sim)
		while not candidates.is_empty() and laser_ids.size() < (5 if stage == "second" else 3):
			var index: int = sim._rng.randi_range(0, candidates.size() - 1)
			laser_ids.append(candidates[index]["id"])
			candidates.remove_at(index)
	sim._emit(tick, "warrior_skill", {"source_id": unit["id"], "skill": skill})


func step(sim: RefCounted, tick: int, pending: Array) -> void:
	if float(unit["hp"]) <= 0.0:
		return
	if stage == "totems":
		if totems.is_empty() and tick >= totem_tick:
			_spawn_totems(sim, tick)
		_heal_totems(tick)
	if phase == "stunned":
		if tick < phase_end:
			return
		stage = "second"
		phase = "cooldown"
		phase_start = tick
		phase_end = tick + COOLDOWN
	if phase == "cooldown":
		if tick < phase_end:
			return
		_begin(sim, tick)
	elif skill.is_empty():
		_begin(sim, tick)
	if phase == "windup":
		if skill == "cone":
			_track_cone(sim)
		if tick < phase_end:
			return
		_commit(sim, tick)
	if phase == "firing" and tick < phase_end:
		_fire_slot(sim, tick, pending)
	elif phase == "firing":
		# The firing end is exclusive, so cooldown starts at the last shot.
		phase = "cooldown"
		phase_start = phase_end - 1
		phase_end = phase_start + cooldown_ticks


func _commit(sim: RefCounted, tick: int) -> void:
	phase = "firing"
	phase_start = tick
	if skill == "cone":
		phase_end = tick + (cone_order.size() - 1) * CONE_GAP + 1
		for clone_id in cone_targets:
			var target: Dictionary = sim._units_by_id[cone_targets[clone_id]]
			cone_aims[clone_id] = target["position"]
	elif skill == "rain":
		phase_end = tick + (RAIN_COUNT - 1) * 6 + 1
		rain_points.clear()
		for i in RAIN_COUNT:
			rain_points.append(Vector2(sim._rng.randf() * board_size.x, sim._rng.randf() * board_size.y))
	else:
		phase_end = tick + maxi(0, laser_ids.size() - 1) * 30 + 1


func _fire_slot(sim: RefCounted, tick: int, pending: Array) -> void:
	if skill == "cone" and next_shot < cone_order.size() and tick == phase_start + next_shot * CONE_GAP:
		var clone_id := cone_order[next_shot]
		if cone_aims.has(clone_id):
			_fire_cone(sim, tick, clones[clone_id], cone_aims[clone_id], pending)
		next_shot += 1
	elif skill == "rain" and next_shot < rain_points.size() and tick == phase_start + next_shot * 6:
		var radius := SECOND_RAIN_RADIUS if stage == "second" else (RAGE_RAIN_RADIUS if _enraged() else RAIN_RADIUS)
		sim._fire_warrior_rain(unit["id"], rain_points[next_shot], radius, _damage(RAIN_DAMAGE), tick)
		next_shot += 1
	elif skill == "laser" and next_shot < laser_ids.size() and tick == phase_start + next_shot * 30:
		var target: Dictionary = sim._units_by_id.get(laser_ids[next_shot], {})
		next_shot += 1
		if float(target.get("hp", 0.0)) > 0.0:
			for actor in clones.values():
				_fire_laser(sim, tick, actor, target["position"], pending)


func _enraged() -> bool:
	return stage == "totems" and not totems.is_empty()


func _damage(base: int) -> float:
	return ceilf(base * 1.5) if _enraged() else float(base)


func _fire_cone(sim: RefCounted, tick: int, actor: Dictionary, aim: Vector2, pending: Array) -> void:
	var origin: Vector2 = actor["position"]
	var direction := (aim - origin).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.LEFT
	var facing := direction.angle()
	sim._emit(tick, "warrior_cone", {"source_id": actor["id"], "position": origin, "angle": facing, "width": cone_angle})
	for player in _players(sim):
		var delta: Vector2 = player["position"] - origin
		if delta == Vector2.ZERO or absf(angle_difference(facing, delta.angle())) <= cone_angle * 0.5:
			_add_damage(actor["id"], player, _damage(CONE_DAMAGE), "warrior_cone", pending)


func _fire_laser(sim: RefCounted, tick: int, actor: Dictionary, aim: Vector2, pending: Array) -> void:
	var origin: Vector2 = actor["position"]
	var direction := (aim - origin).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.LEFT
	var border := INF
	for axis in range(2):
		if absf(direction[axis]) > 0.00001:
			var edge := board_size[axis] if direction[axis] > 0.0 else 0.0
			border = minf(border, (edge - origin[axis]) / direction[axis])
	var endpoint := origin + direction * border
	sim._emit(tick, "warrior_laser", {"source_id": actor["id"], "position": origin, "destination": endpoint})
	for player in _players(sim):
		if is_finite(Hurt.swept_hit_fraction(origin, endpoint, player)):
			_add_damage(actor["id"], player, _damage(LASER_DAMAGE), "warrior_laser", pending)


func _add_damage(source_id: String, target: Dictionary, damage: float, kind: String, pending: Array) -> void:
	pending.append({
		"source_id": source_id, "target_id": target["id"], "position": target["position"],
		"amount": damage, "kind": kind,
	})


## Damage can cross half HP only if the complete first-phase tick is lethal.
func filter_damage(pending: Array) -> void:
	var hp := float(unit["hp"])
	var entries: Array[Dictionary] = []
	var total := 0.0
	for entry in pending:
		var id: String = entry["target_id"]
		if clones.has(id):
			entry["target_id"] = unit["id"]
			entries.append(entry)
			total += float(entry["amount"])
		elif id == unit["id"]:
			entry["amount"] = 0.0
	if stage == "second" or (stage == "first" and total >= hp):
		return
	var room := maxf(0.0, hp - float(unit["max_hp"]) * 0.5) if stage == "first" else 0.0
	for entry in entries:
		var amount := float(entry["amount"])
		if stage == "vulnerable":
			entry["amount"] = ceilf(amount * 1.6)
		else:
			entry["amount"] = minf(amount, room)
			room -= float(entry["amount"])


func after_damage(sim: RefCounted, tick: int) -> void:
	for actor in clones.values():
		actor["hp"] = unit["hp"]
		if float(unit["hp"]) <= 0.0:
			actor["phase"] = "dead"
			actor["dead"] = true
	if stage == "first" and float(unit["hp"]) > 0.0 and float(unit["hp"]) <= float(unit["max_hp"]) * 0.5:
		stage = "totems"
		for actor in clones.values():
			actor["untargetable"] = true
		totem_tick = tick + TOTEM_DELAY
		sim._emit(tick, "warrior_totems_wait", {"source_id": unit["id"]})
		return
	if stage != "totems" or totems.is_empty():
		return
	var all_dead := true
	for totem in totems:
		if float(totem["hp"]) > 0.0:
			all_dead = false
		elif not handled_totem_deaths.has(totem["id"]):
			handled_totem_deaths[totem["id"]] = true
			for player in _players(sim):
				var healed := minf(TOTEM_TEAM_HEAL, float(player["max_hp"]) - float(player["hp"]))
				if healed > 0.0:
					player["hp"] = float(player["hp"]) + healed
					sim._emit(tick, "heal", {"source_id": totem["id"], "target_id": player["id"], "position": player["position"], "amount": healed})
	if all_dead:
		stage = "vulnerable"
		for actor in clones.values():
			actor["untargetable"] = false
		phase = "stunned"
		phase_start = tick
		phase_end = tick + STUN_DURATION
		skill = ""
		cone_targets.clear()
		cone_aims.clear()
		rain_points.clear()
		laser_ids.clear()
		sim._emit(tick, "warrior_stunned", {"source_id": unit["id"]})


func _spawn_totems(sim: RefCounted, tick: int) -> void:
	for cell in totem_cells(int(board_size.x), int(board_size.y)):
		var id := "%s_totem_%d" % [unit["id"], totems.size() + 1]
		var actor: Dictionary = sim._make_unit(
			id, "blue", "tank", Vector2(cell) + Vector2(0.5,0.5),
			{"hp": TOTEM_HP, "damage": 0.0, "move_speed": 0.0}, sim._classes, true
		)
		actor["boss"] = "warrior_totem"
		totems.append(actor)
		sim._units.append(actor)
		sim._units_by_id[id] = actor
		sim._enemy_count += 1
	sim._emit(tick, "warrior_totems_spawn", {"source_id": unit["id"]})


func _heal_totems(tick: int) -> void:
	var elapsed := tick - totem_tick
	if elapsed <= 0 or elapsed >= TOTEM_HEAL_STEP_TICKS * TOTEM_HEAL_START_AMOUNT or elapsed % TOTEM_HEAL_TICKS != 0:
		return
	@warning_ignore("integer_division")
	var amount := TOTEM_HEAL_START_AMOUNT - elapsed / TOTEM_HEAL_STEP_TICKS
	for totem in totems:
		if float(totem["hp"]) > 0.0:
			totem["hp"] = minf(float(totem["max_hp"]), float(totem["hp"]) + amount)


func snapshot(sim: RefCounted) -> Dictionary:
	var targets: Array[Dictionary] = []
	if phase == "windup" and skill == "laser":
		for index in laser_ids.size():
			var id := laser_ids[index]
			var target: Dictionary = sim._units_by_id.get(id, {})
			if float(target.get("hp", 0.0)) > 0.0:
				targets.append({"id": id, "position": target["position"], "order": index + 1})
	elif phase == "windup" and skill == "cone":
		for index in cone_order.size():
			var clone_id := cone_order[index]
			var id: String = cone_targets.get(clone_id, "")
			var target: Dictionary = sim._units_by_id.get(id, {})
			if float(target.get("hp", 0.0)) > 0.0:
				targets.append({"id": id, "position": target["position"], "source": clones[clone_id]["position"], "order": index + 1})
	var totem_ids: Array[String] = []
	for totem in totems:
		if float(totem["hp"]) > 0.0:
			totem_ids.append(totem["id"])
	return {
		"position": unit["position"], "alive": float(unit["hp"]) > 0.0, "stage": stage,
		"phase": phase, "skill": skill, "targets": targets, "totem_ids": totem_ids,
		"cone_angle": cone_angle, "laser_slots": laser_ids.size(), "clone_ids": clones.keys(),
		"remaining_ticks": maxi(0, phase_end - sim._tick),
		"duration_ticks": maxi(1, phase_end - phase_start),
	}
