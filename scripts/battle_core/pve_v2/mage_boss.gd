extends RefCounted

const PROFILE := "mage_boss"
const DEATH_DAMAGE_FIELD := "minion_death_boss_damage"
const SECONDARY_BLAST_FIELD := "secondary_blast"
const PRIMARY_HEAL_FIELD := "primary_blast_heal"
const DEATH_HEAL_SATURATION_FIELD := "death_heal_saturation"
const SECONDARY_DAMAGE := 6
const MINION_SECONDARY_DAMAGE_FIELD := "minion_secondary_blast_damage"
const MINION_PRIMARY_HEAL := 1
const MINION_SECONDARY_DAMAGE := 2
const SECONDARY_RADIUS_REDUCTION := 0.3
const SIDE := 3
const BODY_SIZE := Vector2(SIDE, SIDE)
const DAMAGE_DELAY := 1.0
const DEATH_BLAST_DAMAGE := 3
const HEAL_RADIUS := 1.35
const HEAL_AMOUNT := 10.0
const SATURATION_FACTOR := 0.1
const SATURATION_DECAY_PER_SECOND := 4.0
const SUMMON_STATS := {"hp": 45.0, "damage": 2.0, "attack_interval": 1.6, "move_speed": 1.1}
const SUMMON_INTERVAL := 1.0
const SUMMON_HEALTH_PERCENT := 1
const ENRAGE_START := 150.0
const ENRAGE_INTERVAL := 3.0
const ENRAGE_DAMAGE := 20
const SUMMARY := "3×3 静止首领 普攻为全图紫色炮弹 受伤在 1 秒内扣除 每 1 秒召唤一只，每实际损失 1% 最大生命再召唤一只 击杀魔灵会治疗附近我方单位 第 150 秒释放首次全图震荡，之后每 3 秒一次，伤害从 20 点起逐次 +1"
const Hurt := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")

var unit: Dictionary
var anchor: Vector2i
var _minion_death_damage: int
var _queued_damage: Array[Dictionary] = []
var _pending_hp := 0
var _summoned := 0
var _health_summoned := 0
var _adds: Dictionary = {}
var _spawn_cells: Array[Vector2i] = []


static func summary(template: Dictionary) -> String:
	var text := SUMMARY
	var primary_heal := int(template.get(PRIMARY_HEAL_FIELD, 0))
	if primary_heal > 0:
		text += " 主爆炸为命中单位回复 %d 生命" % primary_heal
	if bool(template.get(SECONDARY_BLAST_FIELD, false)):
		text += " 主爆炸命中的每个单位都会引发粉色溅射，伤害 %d，半径比主爆炸小 %.1f 格" % [
			SECONDARY_DAMAGE, SECONDARY_RADIUS_REDUCTION,
		]
		text += " 魔灵近身炮弹回复 %d 生命、二次溅射伤害 %d，阵亡时治疗附近我方单位 %d" % [
			MINION_PRIMARY_HEAL, MINION_SECONDARY_DAMAGE, int(HEAL_AMOUNT),
		]
	if int(template.get(DEATH_DAMAGE_FIELD, 0)) > 0:
		text += " 魔灵亡语先在半径 %.2f 格内造成 %d 点伤害，再治疗" % [
			HEAL_RADIUS, DEATH_BLAST_DAMAGE,
		]
	if bool(template.get(DEATH_HEAL_SATURATION_FIELD, false)):
		text += " 魔灵阵亡治疗按受疗单位累积饱和，实际回血越多，后续回复越少，饱和每秒减 4"
	return text


static func apply_definition(stats: Dictionary) -> void:
	stats["body_size"] = BODY_SIZE
	stats["hurt_shape"] = "rect"
	stats.erase("hurt_radius")
	stats["move_speed"] = 0.0
	stats["range"] = 64.0


static func center(anchor: Vector2i) -> Vector2:
	return Vector2(anchor) + BODY_SIZE * 0.5


static func footprint(anchor: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in SIDE:
		for x in SIDE:
			cells.append(anchor + Vector2i(x, y))
	return cells


static func spawn_ring(anchor: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i in SIDE:
		cells.append(anchor + Vector2i(i, -1))
		cells.append(anchor + Vector2i(SIDE, i))
		cells.append(anchor + Vector2i(i, SIDE))
		cells.append(anchor + Vector2i(-1, i))
	return cells


func _init(boss: Dictionary, start_cell: Vector2i, map: Dictionary, minion_death_damage: int = 0) -> void:
	unit = boss
	anchor = start_cell
	_minion_death_damage = minion_death_damage
	for cell in spawn_ring(anchor):
		if cell.x >= 0 and cell.y >= 0 and cell.x < int(map["width"]) and cell.y < int(map["height"]):
			var rows: Array = map.get("terrain", [])
			if rows.is_empty() or String(rows[cell.y])[cell.x] == ".":
				_spawn_cells.append(cell)


func queue_damage(amount: float, tick: int) -> void:
	var damage := ceili(amount)
	if damage > 0 and float(unit["hp"]) > 0.0:
		_queued_damage.append({"tick": tick, "amount": damage})
		_pending_hp += damage


func collect_damage(sim: RefCounted, tick: int, pending: Array) -> void:
	if float(unit["hp"]) <= 0.0:
		return
	var delay: int = sim._ticks_for_seconds(DAMAGE_DELAY)
	var due := 0
	var remaining: Array[Dictionary] = []
	for entry in _queued_damage:
		var elapsed := mini(tick - int(entry["tick"]), delay)
		var amount := int(entry["amount"])
		if elapsed > 0:
			due += ceili(float(amount) * elapsed / delay) - ceili(float(amount) * (elapsed - 1) / delay)
		if elapsed < delay:
			remaining.append(entry)
	_queued_damage = remaining
	_pending_hp -= due
	var actual := minf(float(due), float(unit["hp"]))
	if actual > 0.0:
		pending.append(_damage_entry(unit, actual, "mage_boss_delayed"))

	var enrage_at: int = sim._ticks_for_seconds(ENRAGE_START)
	var gap: int = sim._ticks_for_seconds(ENRAGE_INTERVAL)
	if tick >= enrage_at and (tick - enrage_at) % gap == 0:
		@warning_ignore("integer_division")
		var amount := ENRAGE_DAMAGE + (tick - enrage_at) / gap
		for target in sim._units:
			if target["team"] == "red" and float(target["hp"]) > 0.0:
				pending.append(_damage_entry(target, amount, "mage_boss_enrage"))
		sim._emit(tick, "mage_boss_enrage", {"source_id": unit["id"], "position": unit["position"], "amount": amount})


func _damage_entry(target: Dictionary, amount: float, kind: String) -> Dictionary:
	return {"source_id": unit["id"], "target_id": target["id"], "position": target["position"], "amount": amount, "kind": kind}


func settle(sim: RefCounted, tick: int) -> void:
	var dead_adds: Array[Dictionary] = []
	var death_damage: Array = []
	for add in _adds.values():
		if float(add["hp"]) > 0.0:
			continue
		dead_adds.append(add)
		if _minion_death_damage > 0:
			var position: Vector2 = add["position"]
			sim._emit(tick, "hit", {"source_id": add["id"], "position": position, "kind": "mage_boss_minion_death_blast", "aoe_radius": HEAL_RADIUS})
			for target in sim._units:
				if target["team"] == "red" and float(target["hp"]) > 0.0 and Hurt.area_hits(position, HEAL_RADIUS, target):
					death_damage.append({
						"source_id": add["id"], "target_id": target["id"], "position": target["position"],
						"amount": DEATH_BLAST_DAMAGE, "kind": "mage_boss_minion_death_blast",
					})
	if not death_damage.is_empty():
		sim._apply_minion_death_blasts(death_damage, tick)

	for add in dead_adds:
		var id: String = add["id"]
		var position: Vector2 = add["position"]
		if _minion_death_damage > 0 and float(unit["hp"]) > 0.0:
			queue_damage(_minion_death_damage, tick)
			sim._emit(tick, "mage_boss_minion_death_damage", {
				"source_id": id, "target_id": unit["id"], "from": position,
				"position": unit["position"], "amount": _minion_death_damage,
			})
		for ally in sim._units:
			if ally["team"] == "red" and float(ally["hp"]) > 0.0 and Hurt.area_hits(position, HEAL_RADIUS, ally):
				_heal_from_minion_death(sim, id, ally, tick)
		sim._emit(tick, "hit", {"position": position, "kind": "mage_boss_heal", "aoe_radius": HEAL_RADIUS})
		_adds.erase(id)

	if float(unit["hp"]) <= 0.0:
		_queued_damage.clear()
		_pending_hp = 0
		return
	var interval_ticks: int = sim._ticks_for_seconds(SUMMON_INTERVAL)
	var timed_spawn := tick > 0 and tick % interval_ticks == 0
	var lost_fraction := 1.0 - float(unit["hp"]) / float(unit["max_hp"])
	var crossed := floori(lost_fraction * 100.0 / SUMMON_HEALTH_PERCENT + 0.000001)
	var count := int(timed_spawn) + maxi(0, crossed - _health_summoned)
	if count == 0 or _spawn_cells.is_empty():
		return
	_health_summoned = maxi(_health_summoned, crossed)
	var available := _spawn_cells.duplicate()
	var stats := SUMMON_STATS.duplicate()
	if bool(unit.get(SECONDARY_BLAST_FIELD, false)):
		stats.merge({
			"damage": 0.0,
			"projectile_speed": unit["projectile_speed"],
			"aoe_radius": unit["aoe_radius"],
			PRIMARY_HEAL_FIELD: MINION_PRIMARY_HEAL,
			SECONDARY_BLAST_FIELD: true,
			MINION_SECONDARY_DAMAGE_FIELD: MINION_SECONDARY_DAMAGE,
		}, true)
	for _index in count:
		if available.is_empty():
			available = _spawn_cells.duplicate()
		var index: int = sim._rng.randi_range(0, available.size() - 1)
		var position := Vector2(available[index]) + Vector2(0.5, 0.5)
		available.remove_at(index)
		_summoned += 1
		var id := "%s_add_%d" % [unit["id"], _summoned]
		var add: Dictionary = sim._make_unit(id, "blue", "warrior", position, stats, sim._classes)
		_adds[id] = add
		sim._units.append(add)
		sim._units_by_id[id] = add
		sim._enemy_count += 1
		sim._emit(tick, "mage_boss_summon", {"source_id": unit["id"], "unit_id": id, "position": position})


func _heal_from_minion_death(sim: RefCounted, source_id: String, target: Dictionary, tick: int) -> void:
	if not bool(unit.get(DEATH_HEAL_SATURATION_FIELD, false)):
		heal(sim, source_id, target, HEAL_AMOUNT, tick)
		return
	# Evaluate decay only when another death heal arrives.
	var elapsed := float(tick - int(target.get("death_heal_saturation_tick", tick))) / float(sim._ticks_for_seconds(1.0))
	var saturation := maxf(0.0, float(target.get(DEATH_HEAL_SATURATION_FIELD, 0.0)) - elapsed * SATURATION_DECAY_PER_SECOND)
	var healed := heal(sim, source_id, target, ceilf(HEAL_AMOUNT / (1.0 + SATURATION_FACTOR * saturation)), tick)
	if healed > 0.0:
		target[DEATH_HEAL_SATURATION_FIELD] = saturation + healed
		target["death_heal_saturation_tick"] = tick


static func heal(sim: RefCounted, source_id: String, target: Dictionary, amount: float, tick: int) -> float:
	var hp := float(target.get("hp", 0.0))
	if hp <= 0.0:
		return 0.0
	var healed := minf(amount, float(target["max_hp"]) - hp)
	if healed <= 0.0:
		return 0.0
	target["hp"] = hp + healed
	sim._emit(tick, "heal", {
		"source_id": source_id, "target_id": target["id"], "position": target["position"], "amount": healed,
	})
	return healed


func has_pending_damage() -> bool:
	return _pending_hp > 0 and float(unit["hp"]) > 0.0


func snapshot(tick: int, start_tick: int, interval_ticks: int, budget_ticks: int) -> Dictionary:
	var alive := float(unit["hp"]) > 0.0
	var elapsed_after_start := maxi(0, tick - start_tick)
	var next_pulse := start_tick if tick <= start_tick else start_tick + ceili(float(elapsed_after_start) / interval_ticks) * interval_ticks
	return {
		"id": unit["id"], "position": unit["position"],
		"queued_damage": mini(ceili(float(unit["hp"])), _pending_hp) if alive else 0,
		"show_enrage": start_tick < budget_ticks,
		"enraged": tick >= start_tick,
		"remaining_ticks": next_pulse - tick,
		"duration_ticks": interval_ticks if tick >= start_tick else start_tick,
	}
