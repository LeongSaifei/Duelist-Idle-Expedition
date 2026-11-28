extends RefCounted

## 与界面无关的二维自动战斗核心。
## 固定步长（STEP 秒）推进，不读取场景树、OS 时钟或全局随机数；
## 相同地图、布阵、参数、随机种子与规则版本应产生相同事件序列。
##
## 单位相位 phase 取值：
##   "idle"      没有目标，原地待机
##   "moving"    追向当前目标（可移动）
##   "windup"    已承诺前摇（不可移动、锁定目标）
##   "backswing" 后摇（不可移动）
##   "cooldown"  射程内等待释放窗口（可移动，但此刻已就位）
##
## 坐标系：1 格 = 1 世界单位，x 向右，y 向下，左上原点。

const BATTLE_CONFIG := preload("res://scripts/battle_core/battle_config.gd")

const STEP := 1.0 / 60.0

const TEAM_RED := "red"
const TEAM_BLUE := "blue"

const EPSILON := 1e-9

## 位置/距离专用容差：Godot 4 的 Vector2 是单精度 float32，坐标量级 ~1 处分辨率约 1.19e-7。
## 射程进出与“已到位”判定必须用它，否则贴着射程边界的单位会被舍入残差（~1e-7）
## 永久判在射程外，而每 tick 的移动量又小于坐标分辨率，形成不动点、不再攻击。
## 纯数值守卫（除零等）继续用 EPSILON；索敌等距使用独立的可配置容差。
const EPSILON_POS := 1e-5
const DEFAULT_TARGET_EPSILON := 1e-5


var _status := "idle"
var _result := ""
var _tick := 0
var _time := 0.0

var _map: Dictionary = {}
var _classes: Dictionary = {}
var _deadline_tick := 7200
var _retarget_ticks := 12
var _random_seed := 0
var _target_epsilon := DEFAULT_TARGET_EPSILON
var _rng := RandomNumberGenerator.new()

var _units: Array = []
var _units_by_id: Dictionary = {}
var _projectiles: Array = []
var _events: Array = []
var _next_projectile_number := 1


## 校验并开始一场新对局。失败时返回错误列表且完全保留原状态。
func start(map: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []

	var resolved_classes: Dictionary = {}
	if definitions.is_empty():
		resolved_classes = BATTLE_CONFIG.classes()
	else:
		resolved_classes = definitions

	errors.append_array(BATTLE_CONFIG.validate_map(map))
	errors.append_array(BATTLE_CONFIG.validate_classes(resolved_classes))

	var parsed := _parse_options(options, errors)
	# Do not pass malformed maps/classes into geometry conversions.
	if not errors.is_empty():
		return errors

	if not map.is_empty() and not resolved_classes.is_empty():
		errors.append_array(BATTLE_CONFIG.validate_deployment(map, placements, int(parsed["max_units"])))
	errors.append_array(_validate_placements(map, placements, resolved_classes))

	if not errors.is_empty():
		return errors

	# 校验全部通过后才构建并替换状态，保证要么全成功要么保持原状态。
	var built_units: Array = []
	for raw in placements:
		var placement: Dictionary = raw
		var class_id := String(placement["class_id"])
		var definition: Dictionary = resolved_classes[class_id]
		var windup_ticks := _ticks_for_seconds(float(definition["windup"]))
		var backswing_ticks := _ticks_for_seconds(float(definition["backswing"]))
		var interval_ticks := _ticks_for_seconds(float(definition["attack_interval"]))
		if interval_ticks < windup_ticks + backswing_ticks:
			interval_ticks = windup_ticks + backswing_ticks
		if interval_ticks < 1:
			interval_ticks = 1
		var start_position: Vector2 = placement["position"]
		built_units.append({
			"id": String(placement["id"]),
			"team": String(placement["team"]),
			"class_id": class_id,
			"position": start_position,
			"hp": float(definition["hp"]),
			"max_hp": float(definition["hp"]),
			"radius": float(definition["radius"]),
			"range": float(definition["range"]),
			"damage": float(definition["damage"]),
			"attack_interval": float(definition["attack_interval"]),
			"windup": float(definition["windup"]),
			"backswing": float(definition["backswing"]),
			"move_speed": float(definition["move_speed"]),
			"projectile_speed": float(definition["projectile_speed"]),
			"aoe_radius": float(definition["aoe_radius"]),
			"windup_ticks": windup_ticks,
			"backswing_ticks": backswing_ticks,
			"interval_ticks": interval_ticks,
			"target_id": "",
			"phase": "idle",
			"next_release_tick": 0,
			"backswing_end_tick": 0,
			"release_tick": 0,
			"retarget_tick": 0,
			"dead": false
		})
	built_units.sort_custom(func(a, b): return String(a["id"]) < String(b["id"]))
	var by_id := {}
	for unit in built_units:
		by_id[String(unit["id"])] = unit

	_map = map.duplicate(true)
	_classes = resolved_classes.duplicate(true)
	_deadline_tick = int(parsed["deadline_tick"])
	_retarget_ticks = int(parsed["retarget_ticks"])
	_random_seed = int(parsed["random_seed"])
	_target_epsilon = float(parsed["target_epsilon"])
	_rng.seed = _random_seed
	_units = built_units
	_units_by_id = by_id
	_projectiles = []
	_events = []
	_next_projectile_number = 1
	_tick = 0
	_time = 0.0
	_status = "running"
	_result = ""
	var no_errors: Array[String] = []
	return no_errors


## 精确推进一个固定模拟步；未开始或已结束时不改变任何状态。
func step() -> void:
	if _status != "running":
		return
	var tick := _tick
	_simulate_tick(tick)
	_tick = tick + 1
	_time = float(_tick) * STEP


## 分离的深拷贝快照；调用方可随意修改返回值。
func snapshot() -> Dictionary:
	var units_out: Array = []
	for unit in _units:
		var unit_position: Vector2 = unit["position"]
		units_out.append({
			"id": String(unit["id"]),
			"team": String(unit["team"]),
			"class_id": String(unit["class_id"]),
			"position": unit_position,
			"hp": float(unit["hp"]),
			"max_hp": float(unit["max_hp"]),
			"radius": float(unit["radius"]),
			"range": float(unit["range"]),
			"target_id": String(unit["target_id"]),
			"phase": String(unit["phase"])
		})
	var projectiles_out: Array = []
	for projectile in _projectiles:
		var projectile_position: Vector2 = projectile["position"]
		var projectile_destination: Vector2 = projectile["destination"]
		projectiles_out.append({
			"id": String(projectile["id"]),
			"team": String(projectile["team"]),
			"kind": String(projectile["kind"]),
			"position": projectile_position,
			"destination": projectile_destination,
			"target_id": String(projectile["target_id"]),
			"aoe_radius": float(projectile["aoe_radius"])
		})
	return {
		"random_seed": _random_seed,
		"target_epsilon": _target_epsilon,
		"tick": _tick,
		"time": _time,
		"status": _status,
		"result": _result,
		"units": units_out,
		"projectiles": projectiles_out
	}


## 返回自上次 drain 之后的新事件，并清空待取队列。
func drain_events() -> Array:
	var drained := _events.duplicate(true)
	_events.clear()
	return drained


func get_status() -> String:
	return _status


func get_result() -> String:
	return _result


## 本场实际使用的职业参数副本（含默认值解析结果）。
func class_definitions() -> Dictionary:
	return _classes.duplicate(true)


func _simulate_tick(tick: int) -> void:
	_advance_phases(tick)
	_update_targets_and_movement(tick)
	_begin_windups(tick)
	var pending_damage: Array = []
	_resolve_releases(tick, pending_damage)
	_advance_projectiles(tick, pending_damage)
	_apply_damage(pending_damage, tick)
	# Deadline is the hard match limit, including lethal effects in its last step.
	if tick + 1 >= _deadline_tick:
		_finish(tick, "draw")
	else:
		_check_finish(tick)


## 后摇结束转冷却；前摇期间目标死亡/失效则取消（不进入后摇，不重置冷却）。
func _advance_phases(tick: int) -> void:
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		var phase := String(unit["phase"])
		if phase == "backswing":
			if tick >= int(unit["backswing_end_tick"]):
				unit["phase"] = "cooldown"
		elif phase == "windup":
			if _live_target(unit) == null:
				unit["phase"] = "cooldown"
				unit["target_id"] = ""
				unit["retarget_tick"] = tick


## 本阶段所有决策读取相同的帧初几何状态；全部意图算完后才提交位置。
## 期间仅改目标/相位，不改位置、生命、阵营或半径，因此无需复制整个单位字典。
func _update_targets_and_movement(tick: int) -> void:
	var next_positions: Dictionary = {}
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		var phase := String(unit["phase"])
		if phase == "windup" or phase == "backswing":
			continue
		var target = _live_target(unit)
		if target == null:
			unit["target_id"] = _nearest_enemy_id(unit)
			unit["retarget_tick"] = tick + _retarget_ticks
			target = _live_target(unit)
		elif _edge_distance(unit, target) > float(unit["range"]) + EPSILON_POS:
			if tick >= int(unit["retarget_tick"]):
				unit["target_id"] = _nearest_enemy_id(unit)
				unit["retarget_tick"] = tick + _retarget_ticks
				target = _live_target(unit)
		if target == null:
			unit["phase"] = "idle"
			continue
		if _edge_distance(unit, target) <= float(unit["range"]) + EPSILON_POS:
			unit["phase"] = "cooldown"
		else:
			unit["phase"] = "moving"
			next_positions[String(unit["id"])] = _position_toward(unit, target)
	for unit_id in next_positions:
		_units_by_id[unit_id]["position"] = next_positions[unit_id]


## 释放窗口到达则起前摇；release_tick 保证不早于 next_release_tick 且完整走完前摇。
func _begin_windups(tick: int) -> void:
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		var phase := String(unit["phase"])
		if phase == "windup" or phase == "backswing":
			continue
		var target = _live_target(unit)
		if target == null:
			continue
		if _edge_distance(unit, target) > float(unit["range"]) + EPSILON_POS:
			continue
		var windup_ticks := int(unit["windup_ticks"])
		var start_at := int(unit["next_release_tick"]) - windup_ticks
		if int(unit["backswing_end_tick"]) > start_at:
			start_at = int(unit["backswing_end_tick"])
		if tick < start_at:
			continue
		unit["phase"] = "windup"
		unit["release_tick"] = tick + windup_ticks


## 到期释放：近战立即收集伤害，远程生成弹体（生成当 tick 不移动）。
func _resolve_releases(tick: int, pending_damage: Array) -> void:
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		if String(unit["phase"]) != "windup":
			continue
		if tick < int(unit["release_tick"]):
			continue
		var target = _live_target(unit)
		if target == null:
			unit["phase"] = "cooldown"
			unit["target_id"] = ""
			unit["retarget_tick"] = tick
			continue
		if _attack_kind(unit).is_empty():
			# 契约外职业：start() 已拒绝，这里保守取消本次释放，不猜任何形态。
			unit["phase"] = "cooldown"
			unit["target_id"] = ""
			unit["retarget_tick"] = tick
			continue
		_release_attack(unit, target, tick, pending_damage)


func _release_attack(unit: Dictionary, target: Dictionary, tick: int, pending_damage: Array) -> void:
	var source_id := String(unit["id"])
	var target_id := String(target["id"])
	var damage := float(unit["damage"])
	var origin: Vector2 = unit["position"]
	var target_position: Vector2 = target["position"]
	var kind := _attack_kind(unit)
	_emit(tick, "attack", {
		"source_id": source_id,
		"target_id": target_id,
		"kind": kind,
		"position": origin
	})
	if kind == "melee":
		pending_damage.append({
			"source_id": source_id,
			"target_id": target_id,
			"amount": damage,
			"position": target_position,
			"kind": kind
		})
		_emit(tick, "hit", {
			"source_id": source_id,
			"target_id": target_id,
			"position": target_position,
			"kind": kind,
			"aoe_radius": 0.0
		})
	else:
		var aoe_radius := float(unit["aoe_radius"]) if kind == "fireball" else 0.0
		var projectile_id := "proj_%d" % _next_projectile_number
		_next_projectile_number += 1
		_projectiles.append({
			"id": projectile_id,
			"team": String(unit["team"]),
			"kind": kind,
			"position": origin,
			"destination": target_position,
			"target_id": target_id,
			"aoe_radius": aoe_radius,
			"speed": float(unit["projectile_speed"]),
			"damage": damage,
			"source_id": source_id,
			"spawn_tick": tick
		})
		_emit(tick, "projectile_spawn", {
			"projectile_id": projectile_id,
			"source_id": source_id,
			"target_id": target_id,
			"team": String(unit["team"]),
			"kind": kind,
			"position": origin,
			"destination": target_position,
			"aoe_radius": aoe_radius
		})
	unit["next_release_tick"] = tick + int(unit["interval_ticks"])
	unit["backswing_end_tick"] = tick + int(unit["backswing_ticks"])
	if int(unit["backswing_ticks"]) > 0:
		unit["phase"] = "backswing"
	else:
		unit["phase"] = "cooldown"


## 弹体推进与命中收集；伤害统一在本 tick 末尾一起施加。
func _advance_projectiles(tick: int, pending_damage: Array) -> void:
	var survivors: Array = []
	for projectile in _projectiles:
		if int(projectile["spawn_tick"]) == tick:
			survivors.append(projectile)
			continue
		var settled := false
		var speed := float(projectile["speed"])
		var travel := speed * STEP
		if travel <= 0.0:
			# 防御：正常参数下远程弹速为正；若被配成 0，仍保持原形态按“无飞行时间”当场结算，
			# 避免弹体永久滞留导致对局无法结束。不改变形态。
			travel = INF
		var kind := String(projectile["kind"])
		var from: Vector2 = projectile["position"]
		if kind == "arrow":
			var target = _live_target_in_dict(projectile)
			if target == null:
				settled = true
			else:
				var target_position: Vector2 = target["position"]
				var delta := target_position - from
				var distance := delta.length()
				if distance <= travel + EPSILON:
					projectile["position"] = target_position
					pending_damage.append({
						"source_id": String(projectile["source_id"]),
						"target_id": String(target["id"]),
						"amount": float(projectile["damage"]),
						"position": target_position,
						"kind": kind
					})
					_emit(tick, "hit", {
						"source_id": String(projectile["source_id"]),
						"target_id": String(target["id"]),
						"position": target_position,
						"kind": kind,
						"aoe_radius": 0.0
					})
					settled = true
				elif distance > EPSILON:
					projectile["position"] = from + (delta / distance) * travel
		else:
			var destination: Vector2 = projectile["destination"]
			var delta := destination - from
			var distance := delta.length()
			if distance <= travel + EPSILON:
				projectile["position"] = destination
				_explode(projectile, destination, tick, pending_damage)
				settled = true
			elif distance > EPSILON:
				projectile["position"] = from + (delta / distance) * travel
		if not settled:
			survivors.append(projectile)
	_projectiles = survivors


## 法师火球：落点固定，圆形 AOE 只伤害敌方，边界含相交。
func _explode(projectile: Dictionary, center: Vector2, tick: int, pending_damage: Array) -> void:
	var aoe_radius := float(projectile["aoe_radius"])
	_emit(tick, "hit", {
		"source_id": String(projectile["source_id"]),
		"target_id": "",
		"position": center,
		"kind": "fireball",
		"aoe_radius": aoe_radius
	})
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		if String(unit["team"]) == String(projectile["team"]):
			continue
		var unit_position: Vector2 = unit["position"]
		var distance := unit_position.distance_to(center)
		if distance <= aoe_radius + float(unit["radius"]) + EPSILON:
			pending_damage.append({
				"source_id": String(projectile["source_id"]),
				"target_id": String(unit["id"]),
				"amount": float(projectile["damage"]),
				"position": unit_position,
				"kind": "fireball"
			})


## 同刻伤害一起施加，之后统一标记死亡并发布死亡事件。
func _apply_damage(pending_damage: Array, tick: int) -> void:
	for entry in pending_damage:
		if not _units_by_id.has(String(entry["target_id"])):
			continue
		var target: Dictionary = _units_by_id[String(entry["target_id"])]
		if float(target["hp"]) <= 0.0:
			continue
		var amount := float(entry["amount"])
		target["hp"] = maxf(0.0, float(target["hp"]) - amount)
		_emit(tick, "damage", {
			"source_id": String(entry["source_id"]),
			"target_id": String(entry["target_id"]),
			"amount": amount,
			"position": entry["position"],
			"kind": String(entry["kind"])
		})
	for unit in _units:
		if float(unit["hp"]) > 0.0:
			continue
		if bool(unit["dead"]):
			continue
		unit["dead"] = true
		unit["phase"] = "dead"
		unit["target_id"] = ""
		var death_position: Vector2 = unit["position"]
		_emit(tick, "death", {
			"unit_id": String(unit["id"]),
			"team": String(unit["team"]),
			"class_id": String(unit["class_id"]),
			"position": death_position
		})


## 某队（或双方）无存活且弹体全部结算后才结束；双方皆灭判平局。
func _check_finish(tick: int) -> void:
	var red_alive := 0
	var blue_alive := 0
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		if String(unit["team"]) == TEAM_RED:
			red_alive += 1
		else:
			blue_alive += 1
	if red_alive > 0 and blue_alive > 0:
		return
	if not _projectiles.is_empty():
		return
	if red_alive > 0:
		_finish(tick, TEAM_RED)
	elif blue_alive > 0:
		_finish(tick, TEAM_BLUE)
	else:
		_finish(tick, "draw")


func _finish(tick: int, outcome: String) -> void:
	if _status == "finished":
		return
	_status = "finished"
	_result = outcome
	_emit(tick, "result", {"result": outcome})


## 纯移动意图：只返回下一位置，不修改任何单位。
func _position_toward(unit: Dictionary, target: Dictionary) -> Vector2:
	var move_speed := float(unit["move_speed"])
	if move_speed <= 0.0:
		return unit["position"]
	var travel := move_speed * STEP
	var gap := _edge_distance(unit, target) - float(unit["range"])
	if gap <= EPSILON_POS:
		# 已到位（残差小于单精度可分辨的移动量）：不再做无意义的微移，
		# 射程判定使用同一容差，下一阶段可直接进入 cooldown / 起前摇。
		return unit["position"]
	if travel > gap:
		travel = gap
	var from: Vector2 = unit["position"]
	var to: Vector2 = target["position"]
	var delta := to - from
	var distance := delta.length()
	if not is_finite(distance) or distance <= EPSILON:
		return unit["position"]
	var new_position := from + (delta / distance) * travel
	if not is_finite(new_position.x) or not is_finite(new_position.y):
		return unit["position"]
	return _clamp_position(new_position, float(unit["radius"]))


func _clamp_position(position: Vector2, radius: float) -> Vector2:
	var width := float(_map.get("width", 0))
	var height := float(_map.get("height", 0))
	var min_x := radius
	var max_x := width - radius
	var min_y := radius
	var max_y := height - radius
	if max_x < min_x:
		min_x = width * 0.5
		max_x = min_x
	if max_y < min_y:
		min_y = height * 0.5
		max_y = min_y
	var x := clampf(position.x, min_x, max_x)
	var y := clampf(position.y, min_y, max_y)
	return Vector2(x, y)


func _edge_distance(first: Dictionary, second: Dictionary) -> float:
	var first_position: Vector2 = first["position"]
	var second_position: Vector2 = second["position"]
	var edge := first_position.distance_to(second_position) - float(first["radius"]) - float(second["radius"])
	if edge < 0.0:
		return 0.0
	return edge


## 先求真正最小距离，再按与最小值的差构建候选，避免链式容差扩大集合。
## 单候选不消耗随机数；多候选仅在索敌/重选时均匀抽样，射程内仍锁定。
func _nearest_enemy_id(unit: Dictionary) -> String:
	var distances: Array = []
	var best_distance := INF
	for other in _units:
		if float(other["hp"]) <= 0.0 or String(other["team"]) == String(unit["team"]):
			continue
		var distance := _edge_distance(unit, other)
		distances.append({"id": String(other["id"]), "distance": distance})
		best_distance = minf(best_distance, distance)
	var candidates: Array[String] = []
	for entry in distances:
		if float(entry["distance"]) - best_distance < _target_epsilon:
			candidates.append(String(entry["id"]))
	if candidates.is_empty():
		return ""
	if candidates.size() == 1:
		return candidates[0]
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


func _live_target(unit: Dictionary) -> Variant:
	var target_id := String(unit["target_id"])
	if target_id.is_empty() or not _units_by_id.has(target_id):
		return null
	var target: Dictionary = _units_by_id[target_id]
	if float(target["hp"]) <= 0.0:
		return null
	return target


func _live_target_in_dict(projectile: Dictionary) -> Variant:
	var target_id := String(projectile["target_id"])
	if target_id.is_empty() or not _units_by_id.has(target_id):
		return null
	var target: Dictionary = _units_by_id[target_id]
	if float(target["hp"]) <= 0.0:
		return null
	return target


## 攻击形态由 class_id 决定（契约内四职业）；数值字段只是参数，不参与形态判定。
## 契约外的 class_id 由 start() 校验拒绝，这里不兜底成任何形态。
func _attack_kind(unit: Dictionary) -> String:
	match String(unit["class_id"]):
		"tank", "warrior":
			return "melee"
		"archer":
			return "arrow"
		"mage":
			return "fireball"
	return ""


func _parse_options(options: Dictionary, errors: Array[String]) -> Dictionary:
	var max_units := 4
	var timeout := 120.0
	var retarget_interval := 0.2
	var random_seed := 0
	var target_epsilon := DEFAULT_TARGET_EPSILON
	if options.has("random_seed"):
		if typeof(options["random_seed"]) != TYPE_INT:
			errors.append(GameText.battle_ui("battle_sim.parse_options"))
		else:
			random_seed = options["random_seed"]
	if options.has("target_epsilon"):
		var raw = options["target_epsilon"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_2"))
		elif not is_finite(float(raw)) or float(raw) <= 0.0:
			errors.append(GameText.battle_ui("battle_sim.parse_options_2"))
		else:
			target_epsilon = float(raw)
	if options.has("max_units"):
		var raw = options["max_units"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_3"))
		else:
			var value := float(raw)
			if not is_finite(value) or value < 1.0 or absf(value - roundf(value)) > 1e-6:
				errors.append(GameText.battle_ui("battle_sim.parse_options_4"))
			else:
				max_units = int(roundf(value))
	if options.has("timeout"):
		var raw = options["timeout"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_5"))
		else:
			var value := float(raw)
			if not is_finite(value) or value <= 0.0:
				errors.append(GameText.battle_ui("battle_sim.parse_options_6"))
			else:
				timeout = value
	if options.has("retarget_interval"):
		var raw = options["retarget_interval"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_7"))
		else:
			var value := float(raw)
			if not is_finite(value) or value <= 0.0:
				errors.append(GameText.battle_ui("battle_sim.parse_options_8"))
			else:
				retarget_interval = value
	return {
		"random_seed": random_seed,
		"target_epsilon": target_epsilon,
		"max_units": max_units,
		"timeout": timeout,
		"retarget_interval": retarget_interval,
		"deadline_tick": maxi(1, int(roundf(timeout / STEP))),
		"retarget_ticks": maxi(1, _ticks_for_seconds(retarget_interval))
	}


## 校验职业存在性与身体是否在棋盘内；部署结构由配置校验负责。
func _validate_placements(map: Dictionary, placements: Array, classes: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var width := float(map.get("width", 0))
	var height := float(map.get("height", 0))
	if width <= 0.0 or height <= 0.0:
		return errors
	for index in placements.size():
		var raw = placements[index]
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var placement: Dictionary = raw
		var label := GameText.battle_ui("battle_config.validate_deployment.label") % (index + 1)
		var class_id := ""
		if typeof(placement.get("class_id", null)) == TYPE_STRING:
			class_id = String(placement["class_id"])
		if not classes.has(class_id):
			errors.append(GameText.battle_ui("battle_sim.validate_placements") % [label, class_id])
			continue
		var definition = classes[class_id]
		if typeof(definition) != TYPE_DICTIONARY or not definition.has("radius"):
			continue
		var radius := float(definition["radius"])
		if not is_finite(radius) or radius <= 0.0:
			continue
		if typeof(placement.get("position", null)) != TYPE_VECTOR2:
			continue
		var position: Vector2 = placement["position"]
		if not is_finite(position.x) or not is_finite(position.y):
			continue
		if position.x < radius - 1e-6 or position.y < radius - 1e-6:
			errors.append(GameText.battle_ui("battle_sim.validate_placements_2") % label)
		elif position.x > width - radius + 1e-6 or position.y > height - radius + 1e-6:
			errors.append(GameText.battle_ui("battle_sim.validate_placements_2") % label)
	return errors


## 秒 -> tick；正数至少 1 个 tick，用相对容差消除 1/60 的浮点误差。
static func _ticks_for_seconds(seconds: float) -> int:
	if seconds <= 0.0:
		return 0
	return int(ceil(seconds / STEP - 1e-6))


func _emit(tick: int, event_type: String, data: Dictionary) -> void:
	var event := {
		"tick": tick,
		"time": float(tick) * STEP,
		"type": event_type
	}
	for key in data.keys():
		event[key] = data[key]
	_events.append(event)
