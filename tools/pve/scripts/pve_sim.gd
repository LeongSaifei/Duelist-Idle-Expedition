extends "res://scripts/battle_core/battle_sim.gd"
## PvE orchestration reuses the verified battle engine. No wall clock or file IO.
const Level = preload("res://tools/pve/scripts/pve_level.gd")

var _level: Dictionary = {}
var _schedule: Array = []
var _schedule_index := 0
var _player_lives: Dictionary = {}
var _spawned_count := 0
var _killed_count := 0
var _clear_time := -1.0
var _pve_phase := "combat"
var _reason := ""


func start_level(level: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = Level.validate(level)
	var defs: Dictionary = BATTLE_CONFIG.classes() if definitions.is_empty() else definitions
	errors.append_array(BATTLE_CONFIG.validate_classes(defs))
	if not errors.is_empty(): return errors
	var resolved: Dictionary = Level.normalize(level)
	errors.append_array(Level.validate_roster(resolved, placements, defs))
	var rules: Dictionary = resolved.rules
	var opts := {"timeout": rules.timeout, "max_units": rules.max_units,
		"random_seed": options.get("random_seed", rules.default_seed),
		"target_epsilon": options.get("target_epsilon", DEFAULT_TARGET_EPSILON)}
	var parsed: Dictionary = _parse_options(opts, errors)
	if not errors.is_empty(): return errors
	var new_units: Array = []
	var new_lives: Dictionary = {}
	var reserved: Dictionary = {}
	for placement in placements:
		var unit: Dictionary = _make_unit(String(placement.id), "red", String(placement.class_id), placement.position, defs[placement.class_id])
		new_units.append(unit)
		reserved[unit.id] = true
		new_lives[unit.id] = {"id": unit.id, "class_id": unit.class_id, "origin": unit.position,
			"deaths": 0, "revives_left": int(rules.revives), "revive_at": -1}
	var new_schedule: Array = []
	for record in resolved.spawns:
		for index in range(int(record.count)):
			var enemy_id := "__enemy/%s/%d" % [record.id, index]
			while reserved.has(enemy_id): enemy_id = "_" + enemy_id
			reserved[enemy_id] = true
			new_schedule.append({"tick": _ticks_for_seconds(float(record.time) + index * float(record.interval)),
				"id": enemy_id, "record_id": String(record.id), "index": index,
				"template_id": String(record.template_id), "cell": record.cell.duplicate(), "wave": record.get("wave", "")})
	new_schedule.sort_custom(func(a, b):
		if a.tick != b.tick: return a.tick < b.tick
		if a.record_id != b.record_id: return a.record_id < b.record_id
		return a.index < b.index)
	# Commit only after complete validation/construction: failed start preserves RNG and old match.
	_level = resolved.duplicate(true)
	_map = Level.map_for(resolved)
	_classes = defs.duplicate(true)
	_units = new_units
	_units_by_id = {}
	for unit in _units: _units_by_id[unit.id] = unit
	_units.sort_custom(func(a, b): return String(a.id) < String(b.id))
	_schedule = new_schedule
	_schedule_index = 0
	_player_lives = new_lives
	_spawned_count = 0
	_killed_count = 0
	_clear_time = -1.0
	_pve_phase = "combat"
	_reason = ""
	_deadline_tick = _ticks_for_seconds(float(rules.timeout))
	_retarget_ticks = int(parsed.retarget_ticks)
	_random_seed = int(parsed.random_seed)
	_target_epsilon = float(parsed.target_epsilon)
	_rng.seed = _random_seed
	_projectiles = []
	_events = []
	_next_projectile_number = 1
	_tick = 0
	_time = 0.0
	_result = ""
	_status = "running"
	return errors


func _make_unit(unit_id: String, team: String, class_id: String, position: Vector2, stats: Dictionary) -> Dictionary:
	var unit := stats.duplicate(true)
	unit.merge({"id": unit_id, "team": team, "class_id": class_id, "position": position,
		"hp": float(stats.hp), "max_hp": float(stats.hp),
		"windup_ticks": _ticks_for_seconds(float(stats.windup)),
		"backswing_ticks": _ticks_for_seconds(float(stats.backswing)),
		"interval_ticks": maxi(1, _ticks_for_seconds(float(stats.attack_interval))),
		"target_id": "", "phase": "idle", "next_release_tick": 0,
		"backswing_end_tick": 0, "release_tick": 0, "retarget_tick": 0, "dead": false}, true)
	return unit


func snapshot() -> Dictionary:
	var data: Dictionary = super.snapshot()
	var players: Array = []
	var ids: Array = _player_lives.keys()
	ids.sort()
	for unit_id in ids:
		var life: Dictionary = _player_lives[unit_id]
		players.append({"id": unit_id, "class_id": life.class_id, "deaths": life.deaths,
			"revives_left": life.revives_left, "alive": float(_units_by_id[unit_id].hp) > 0.0,
			"revive_in": maxf(0.0, float(int(life.revive_at) - _tick) * STEP) if int(life.revive_at) >= 0 and _clear_time < 0 else -1.0})
	data.merge({"time": _clear_time if _clear_time >= 0 else _time, "elapsed_time": _time,
		"phase": _pve_phase, "reason": _reason, "timeout": _level.get("rules", {}).get("timeout", 120.0),
		"spawned_enemies": _spawned_count, "total_enemies": _schedule.size(), "killed_enemies": _killed_count,
		"next_spawn_time": float(_schedule[_schedule_index].tick) * STEP if _schedule_index < _schedule.size() else -1.0,
		"players": players, "time_frozen": _clear_time >= 0 or _status == "finished"}, true)
	return data


func _simulate_tick(tick: int) -> void:
	if _clear_time >= 0:
		# Victory is irreversible. Only hostile lingering effects determine the tail duration.
		var tail_damage: Array = []
		_advance_projectiles(tick, tail_damage)
		_apply_damage(tail_damage, tick)
		if not has_pending_damage("blue"): _finish_pve(tick, "victory", "all_enemies_defeated")
		return
	_spawn_due(tick)
	_revive_due(tick)
	_advance_phases(tick)
	_update_targets_and_movement(tick)
	_begin_windups(tick)
	var damage: Array = []
	_resolve_releases(tick, damage)
	_advance_projectiles(tick, damage)
	_apply_damage(damage, tick)
	# Inclusive deadline: effects due in the cutoff step can still clear the level.
	if _killed_count == _schedule.size() and _schedule_index == _schedule.size():
		_clear_time = float(tick + 1) * STEP
		_pve_phase = "victory_tail"
		_emit(tick, "clear", {"clear_time": _clear_time})
		if not has_pending_damage("blue"): _finish_pve(tick, "victory", "all_enemies_defeated")
		return
	if tick + 1 >= _deadline_tick:
		_finish_pve(tick, "defeat", "timeout")
		return
	var alive := false
	var returning := false
	for unit_id in _player_lives:
		if float(_units_by_id[unit_id].hp) > 0: alive = true
		if int(_player_lives[unit_id].revive_at) >= 0: returning = true
	if not alive and not returning:
		_pve_phase = "last_stand"
		if not has_pending_damage("red"): _finish_pve(tick, "defeat", "party_wiped")
	else:
		_pve_phase = "combat"


func _spawn_due(tick: int) -> void:
	var added := false
	while _schedule_index < _schedule.size() and int(_schedule[_schedule_index].tick) <= tick:
		var item: Dictionary = _schedule[_schedule_index]
		var template: Dictionary = _level.enemy_templates[item.template_id]
		var position := Vector2(float(item.cell[0]) + 0.5, float(item.cell[1]) + 0.5)
		var unit: Dictionary = _make_unit(item.id, "blue", template.class_id, position, template.stats)
		_units.append(unit)
		_units_by_id[unit.id] = unit
		_schedule_index += 1
		_spawned_count += 1
		added = true
		_emit(tick, "spawn", {"unit_id": unit.id, "template_id": item.template_id, "wave": item.wave, "position": position, "team": "blue"})
	if added: _units.sort_custom(func(a, b): return String(a.id) < String(b.id))


func _revive_due(tick: int) -> void:
	for unit_id in _player_lives:
		var life: Dictionary = _player_lives[unit_id]
		if int(life.revive_at) < 0 or tick < int(life.revive_at): continue
		var unit: Dictionary = _units_by_id[unit_id]
		var fresh: Dictionary = _make_unit(unit_id, "red", life.class_id, life.origin, _classes[life.class_id])
		unit.clear()
		unit.merge(fresh, true)
		life.revive_at = -1
		_emit(tick, "revive", {"unit_id": unit_id, "position": life.origin, "team": "red"})


func _update_targets_and_movement(tick: int) -> void:
	var enemies_alive := false
	for unit in _units:
		if unit.team == "blue" and float(unit.hp) > 0: enemies_alive = true; break
	if enemies_alive:
		super._update_targets_and_movement(tick)
		return
	# No enemy: return only living players to anchors; enemy-free intervals are not victory.
	var next_positions: Dictionary = {}
	for unit in _units:
		if unit.team != "red" or float(unit.hp) <= 0: continue
		if unit.phase == "windup" or unit.phase == "backswing": continue
		unit.target_id = ""
		var origin: Vector2 = _player_lives[unit.id].origin
		var position: Vector2 = unit.position
		var delta := origin - position
		if delta.length() <= EPSILON_POS:
			unit.phase = "idle"
			next_positions[unit.id] = origin
		else:
			unit.phase = "returning"
			next_positions[unit.id] = position + delta.normalized() * minf(delta.length(), float(unit.move_speed) * STEP)
	for unit_id in next_positions: _units_by_id[unit_id].position = next_positions[unit_id]


func _emit(tick: int, event_type: String, data: Dictionary) -> void:
	super._emit(tick, event_type, data)
	if event_type != "death": return
	var unit_id := String(data.unit_id)
	# Cancel arrows for this life now: a later revival of the same roster ID is a new life.
	var remaining: Array = []
	for projectile in _projectiles:
		if projectile.kind == "arrow" and projectile.target_id == unit_id: continue
		remaining.append(projectile)
	_projectiles = remaining
	if data.team == "blue":
		_killed_count += 1
	elif _player_lives.has(unit_id):
		var life: Dictionary = _player_lives[unit_id]
		life.deaths = int(life.deaths) + 1
		if _clear_time < 0 and int(life.revives_left) > 0:
			life.revives_left = int(life.revives_left) - 1
			life.revive_at = tick + 1 + _ticks_for_seconds(float(_level.rules.revive_delay))


## Extension point for future damage-over-time, currently projectiles only.
func has_pending_damage(team: String) -> bool:
	for projectile in _projectiles:
		if String(projectile.team) != team: continue
		if projectile.kind == "arrow" and _live_target_in_dict(projectile) == null: continue
		# Zero-damage projectiles still play in a victory tail but cannot rescue a wiped party.
		if team == "red" and float(projectile.damage) <= 0: continue
		return true
	return false


func _finish_pve(tick: int, outcome: String, reason: String) -> void:
	if _status == "finished": return
	_result = outcome
	_reason = reason
	_pve_phase = "finished"
	_status = "finished"
	_emit(tick, "result", {"result": outcome, "reason": reason, "clear_time": _clear_time})
