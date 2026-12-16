extends RefCounted

const Hurt := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")

const PROFILE := "priest_boss"
const BASIC := "priest_boss_basic"
const MARK := "priest_boss_mark"
const CROSS := "priest_boss_cross"
const REFLECT := "priest_boss_reflect"
const SIDE := 3
const BODY_SIZE := Vector2(SIDE, SIDE)
const HP_FACTOR := 0.08
const BASIC_PERIOD := 2.0
const BASIC_WINDUP := 0.5
const BASIC_RADIUS := 0.75
const BASIC_DAMAGE := 16
const MARK_PERIOD := 15.0
const MARK_WINDUP := 1.5
const MARK_RADIUS := 0.9
const MARK_DAMAGE := 7
const CROSS_PERIOD := 12.0
const CROSS_WINDUP := 1.0
const CROSS_HALF_WIDTH := 0.4
const CROSS_DAMAGE := 9
const ARMOR_PERIOD := 10.0
const ARMOR_DURATION := 5.0
const DAMAGE_TAKEN := 0.5
const REFLECT_FACTOR := 0.5
const COLOR_BODY := Color("334c72")
const COLOR_EDGE := Color("9ed5fa")
const COLOR_ARMOR := Color("e9d68e")
const COLOR_BASIC := Color("4a7dc0")
const COLOR_MARK := Color("4f78be")
const COLOR_CROSS := Color("3f6cba")

var unit: Dictionary
var anchor: Vector2i
var _basic_target := ""
var _marks: Array[String] = []
var _cross_aim: Variant = null
var _cross_angle := 0.0


static func summary() -> String:
	return "3×3 静止首领 普攻每 %.0f 秒，对最近目标周围 %.2f 格造成 %d 点伤害 每 %.0f 秒引爆所有我方单位脚下 %.1f 格标记，每圈 %d 点，可重叠 每 %.0f 秒施放十字，随机旋转并贯穿全场、宽 %.1f 格，%d 点伤害，交点命中两次 上述每次命中额外扣当前生命 %.0f%%，向上取整 每 %.0f 秒后半段减伤 %.0f%%，按实际扣血反弹 %.0f%%，反伤向上取整" % [
		BASIC_PERIOD, BASIC_RADIUS, BASIC_DAMAGE, MARK_PERIOD, MARK_RADIUS, MARK_DAMAGE,
		CROSS_PERIOD, CROSS_HALF_WIDTH * 2.0, CROSS_DAMAGE, HP_FACTOR * 100.0,
		ARMOR_PERIOD, (1.0 - DAMAGE_TAKEN) * 100.0, REFLECT_FACTOR * 100.0,
	]


static func apply_definition(stats: Dictionary) -> void:
	stats["body_size"] = BODY_SIZE
	stats["hurt_shape"] = "rect"
	stats.erase("hurt_radius")
	stats["move_speed"] = 0.0


static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + BODY_SIZE * 0.5


func _init(boss: Dictionary, cell: Vector2i) -> void:
	unit = boss
	anchor = cell


static func is_hardened(sim: RefCounted, tick: int) -> bool:
	return posmod(tick, sim._ticks_for_seconds(ARMOR_PERIOD)) >= sim._ticks_for_seconds(ARMOR_PERIOD - ARMOR_DURATION)


static func is_attack(kind: String) -> bool:
	return kind in [BASIC, MARK, CROSS]


func _nearest(sim: RefCounted) -> String:
	var ids: Array[String] = []
	var distances: Array = []
	var nearest := INF
	for player in sim._units:
		if player["team"] != "red" or float(player["hp"]) <= 0.0:
			continue
		var distance: float = unit["position"].distance_to(player["position"])
		nearest = minf(nearest, distance)
		ids.append(player["id"])
		distances.append(distance)
	return sim._deterministic_pick(unit, sim._epsilon_candidates(ids, distances, nearest))


func _target_position(sim: RefCounted, id: String) -> Variant:
	var target: Dictionary = sim._units_by_id.get(id, {})
	if target.is_empty() or float(target["hp"]) <= 0.0:
		return null
	return target["position"]


func step(sim: RefCounted, tick: int, pending: Array) -> void:
	if float(unit["hp"]) <= 0.0:
		return
	var basic := posmod(tick, sim._ticks_for_seconds(BASIC_PERIOD))
	var mark := posmod(tick, sim._ticks_for_seconds(MARK_PERIOD))
	var cross := posmod(tick, sim._ticks_for_seconds(CROSS_PERIOD))
	if tick > 0 and is_hardened(sim, tick) != is_hardened(sim, tick - 1):
		sim._emit(tick, "priest_boss_armor", {"source_id": unit["id"], "active": is_hardened(sim, tick)})
	if basic == sim._ticks_for_seconds(BASIC_PERIOD - BASIC_WINDUP):
		_basic_target = _nearest(sim)
	elif basic == 0:
		var aim = _target_position(sim, _basic_target)
		if aim != null:
			_circle(sim, aim, BASIC_RADIUS, BASIC_DAMAGE, BASIC, tick, pending)
		_basic_target = ""
	if mark == sim._ticks_for_seconds(MARK_PERIOD - MARK_WINDUP):
		_marks.clear()
		for player in sim._units:
			if player["team"] == "red" and float(player["hp"]) > 0.0:
				_marks.append(player["id"])
		if not _marks.is_empty():
			sim._emit(tick, "priest_boss_marked", {"source_id": unit["id"], "count": _marks.size()})
	elif mark == 0:
		for id in _marks:
			var aim = _target_position(sim, id)
			if aim != null:
				_circle(sim, aim, MARK_RADIUS, MARK_DAMAGE, MARK, tick, pending)
		_marks.clear()
	if cross == sim._ticks_for_seconds(CROSS_PERIOD - CROSS_WINDUP):
		var id := _nearest(sim)
		_cross_aim = _target_position(sim, id)
		if _cross_aim != null:
			# A quarter turn covers all distinct orientations of the cross.
			_cross_angle = sim._rng.randf_range(0.0, PI * 0.5)
			sim._emit(tick, "priest_boss_cross_warning", {
				"source_id": unit["id"], "target_id": id, "position": _cross_aim, "angle": _cross_angle,
			})
	elif cross == 0 and _cross_aim != null:
		_strike_cross(sim, _cross_aim, _cross_angle, tick, pending)
		_cross_aim = null


func _circle(sim: RefCounted, aim: Vector2, radius: float, base: int, kind: String, tick: int, pending: Array) -> void:
	sim._emit(tick, "hit", {"source_id": unit["id"], "position": aim, "kind": kind, "aoe_radius": radius})
	for player in sim._units:
		if player["team"] == "red" and float(player["hp"]) > 0.0 and Hurt.area_hits(aim, radius, player):
			pending.append(_hit(player, base, kind))


static func _arm_hits(aim: Vector2, normal: Vector2, target: Dictionary) -> bool:
	var position: Vector2 = target["position"]
	var extent := Hurt.half_of(target).dot(normal.abs()) if Hurt.shape_of(target) == "rect" else Hurt.radius_of(target)
	return absf((position - aim).dot(normal)) <= CROSS_HALF_WIDTH + extent + Hurt.EPS


func _strike_cross(sim: RefCounted, aim: Vector2, angle: float, tick: int, pending: Array) -> void:
	sim._emit(tick, "priest_boss_cross_impact", {"source_id": unit["id"], "position": aim, "angle": angle})
	var first_normal := Vector2.from_angle(angle)
	var second_normal := first_normal.orthogonal()
	for player in sim._units:
		if player["team"] != "red" or float(player["hp"]) <= 0.0:
			continue
		if _arm_hits(aim, first_normal, player):
			pending.append(_hit(player, CROSS_DAMAGE, CROSS))
		if _arm_hits(aim, second_normal, player):
			pending.append(_hit(player, CROSS_DAMAGE, CROSS))


func _hit(target: Dictionary, amount: int, kind: String) -> Dictionary:
	return {"source_id": unit["id"], "target_id": target["id"], "position": target["position"],
		"amount": float(amount), "kind": kind}


func snapshot(sim: RefCounted) -> Dictionary:
	var tick: int = maxi(0, sim._tick - 1)
	var alive := float(unit["hp"]) > 0.0
	return {"hardened": alive and is_hardened(sim, tick),
		"basic": _target_position(sim, _basic_target) if alive else null,
		"marks": _marks.duplicate() if alive else [],
		"cross": _cross_aim if alive else null, "cross_angle": _cross_angle}


## Resolve the batch in hit order so overlapping areas use each victim's updated HP.
## Reflections are queued after the incoming hits and cannot trigger new reflections.
static func resolve_damage(sim: RefCounted, pending: Array, bosses: Dictionary, tick: int) -> Array:
	var result: Array = []
	var reflection: Array = []
	var remaining: Dictionary = {}
	var armor := is_hardened(sim, tick)
	for entry in pending:
		var target_id: String = entry["target_id"]
		var target: Dictionary = sim._units_by_id.get(target_id, {})
		var hp := float(remaining.get(target_id, target.get("hp", 0.0)))
		if hp <= 0.0:
			continue
		var kind: String = entry["kind"]
		var amount := float(entry["amount"])
		if is_attack(kind):
			amount = ceilf(amount + hp * HP_FACTOR)
		var armored_target := armor and bosses.has(target_id) and kind != REFLECT
		if armored_target:
			amount *= DAMAGE_TAKEN
			var attacker: Dictionary = sim._units_by_id.get(entry["source_id"], {})
			if not attacker.is_empty() and attacker["team"] != target["team"] and amount > 0.0:
				reflection.append({
					"source_id": target_id, "target_id": attacker["id"], "position": attacker["position"],
					"amount": ceilf(minf(amount, hp) * REFLECT_FACTOR), "kind": REFLECT,
				})
		remaining[target_id] = maxf(0.0, hp - amount)
		var damage: Dictionary = entry.duplicate()
		damage["amount"] = amount
		result.append(damage)
	result.append_array(reflection)
	return result
