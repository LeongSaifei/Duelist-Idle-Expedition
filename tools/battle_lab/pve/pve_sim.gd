extends "res://scripts/battle_core/point_circle/sim.gd"
## PvE orchestration on top of the verified point-circle engine.
## No wall clock and no file IO: everything here is a pure function of the level,
## the roster, the seed and the fixed-step simulation.
##
## 迁移要点（相对旧 battle_sim.gd 版）：
##   * 旧圆形避障 / NavigationAtlas / 多半径预热全部删除：point 核心只有 ZERO 点图，
##     _reset_terrain() 已经预处理唯一一张 point 导航图，这里不再传任何半径。
##   * 单位字典由父类同一套 _resolve_body_size/_resolve_hurt_fields 构造，具备
##     body_size / hurt_shape / hurt_radius / range（range 是攻击者中心到目标受击边缘，
##     不自动加减半径）等 point 字段；固定点 fixed 由地形 F 决定。
##   * 关卡数值仍是旧 PvE schema（radius 标量）。compat_config.classes() 提供最新核心
##     默认数值，compat_config.to_point_classes/to_point_templates 只做机械转换，
##     不硬编码任何职业数值、不改 range。
const Level = preload("res://tools/battle_lab/pve/pve_level.gd")
const CompatConfig = preload("res://tools/battle_lab/pve/compat_config.gd")

var _level: Dictionary = {}
## template_id -> point 单位定义（已由 compat_config 转换，只建一次）。
var _template_stats: Dictionary = {}
var _schedule: Array = []
var _schedule_index := 0
var _player_lives: Dictionary = {}
var _spawned_count := 0
var _killed_count := 0
var _clear_time := -1.0
var _pve_phase := "combat"
var _reason := ""
var _wave_mode := false
var _waves: Array = []
var _wave_ends: Array = []
var _active_wave := 0
var _wave_start_tick := 0
var _next_wave_tick := -1
var _wave_announced := false
var _wave_results: Array = []


## 开始一场 PvE。全部校验通过后才提交新状态：失败时保留旧对局、旧 RNG 与旧地形。
func start_level(level: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = Level.validate(level)
	var compat_defs: Dictionary = definitions if not definitions.is_empty() else CompatConfig.classes()
	errors.append_array(CompatConfig.validate_classes(compat_defs))
	if not errors.is_empty():
		return errors
	var resolved: Dictionary = Level.normalize(level)
	errors.append_array(Level.validate_roster(resolved, placements, compat_defs))
	if not errors.is_empty():
		return errors
	var rules: Dictionary = resolved.rules
	# 调用方给的 random_seed/target_epsilon 保持原始 Variant 交给 _parse_options 校验：
	# 绝不先强转（否则 "abc" 会被吞成 0 并误开新局）。缺省才用关卡默认种子。
	var seed_value: Variant = rules.get("default_seed", Level.DEFAULT_SEED)
	if options.has("random_seed"):
		seed_value = options["random_seed"]
	var epsilon_value: Variant = DEFAULT_TARGET_EPSILON
	if options.has("target_epsilon"):
		epsilon_value = options["target_epsilon"]
	var opts: Dictionary = {
		"timeout": float(rules.get("timeout", Level.DEFAULT_TIMEOUT)),
		"max_units": int(rules.get("max_units", Level.DEFAULT_MAX_UNITS)),
		"random_seed": seed_value,
		"target_epsilon": epsilon_value
	}
	var parsed: Dictionary = _parse_options(opts, errors)
	if not errors.is_empty():
		return errors

	# 旧 schema -> point：只做 radius/body_size/hurt_radius 的机械换算，range 原值；
	# 职业与敌人模板走同一套转换（compat_config 内部按最新核心默认值补齐）。
	var point_defs: Dictionary = CompatConfig.to_point_classes(compat_defs)
	var template_map: Dictionary = {}
	var raw_templates = resolved.get("enemy_templates", null)
	if typeof(raw_templates) == TYPE_DICTIONARY:
		template_map = raw_templates
	var point_templates: Dictionary = CompatConfig.to_point_templates(template_map)

	# 提交前只用临时地形探针判断出生格 F，绝不提前改写正在运行的 _terrain/_map。
	var level_map: Dictionary = Level.map_for(resolved)
	var probe = Terrain.new()
	probe.configure(level_map)

	var new_units: Array = []
	var new_lives: Dictionary = {}
	for raw_placement in placements:
		var placement: Dictionary = raw_placement
		var unit: Dictionary = _make_unit(
			String(placement["id"]),
			"red",
			String(placement["class_id"]),
			placement["position"],
			point_defs[String(placement["class_id"])],
			probe
		)
		new_units.append(unit)
		new_lives[unit.id] = {
			"id": unit.id,
			"class_id": unit.class_id,
			"origin": unit.position,
			"deaths": 0,
			"revives_left": int(rules.get("revives", Level.DEFAULT_REVIVES)),
			"revive_at": -1
		}

	var new_waves: Array = resolved.get("waves", [{"id": "", "wait_after_clear": 0.0}]).duplicate(true)
	var wave_indices: Dictionary = {}
	for index in range(new_waves.size()):
		wave_indices[new_waves[index].id] = index
	var reserved: Dictionary = {}
	for unit in new_units:
		reserved[unit.id] = true
	var new_schedule: Array = []
	for record in resolved.spawns:
		for index in range(int(record.count)):
			var enemy_id := "__enemy/%s/%d" % [record.id, index]
			while reserved.has(enemy_id):
				enemy_id = "_" + enemy_id
			reserved[enemy_id] = true
			new_schedule.append({
				"tick": _ticks_for_seconds(float(record.time) + index * float(record.interval)),
				"id": enemy_id,
				"record_id": String(record.id),
				"index": index,
				"template_id": String(record.template_id),
				"cell": record.cell.duplicate(),
				"wave": record.get("wave", ""),
				"wave_index": int(wave_indices.get(record.get("wave", ""), 0))
			})
	new_schedule.sort_custom(func(a, b):
		if int(a.wave_index) != int(b.wave_index):
			return int(a.wave_index) < int(b.wave_index)
		if int(a.tick) != int(b.tick):
			return int(a.tick) < int(b.tick)
		if String(a.record_id) != String(b.record_id):
			return String(a.record_id) < String(b.record_id)
		return int(a.index) < int(b.index))

	# ---- 提交（此后不再返回错误） ----
	# 地形必须在任何 tick 之前就绪；start_level 不走父类 start()，这里显式复用同一个
	# 初始化 hook（_reset_terrain 内部只预处理唯一一张 point 导航图）。
	_map = level_map
	_reset_terrain()
	_level = resolved.duplicate(true)
	_template_stats = point_templates
	_classes = point_defs
	_units = new_units
	_units_by_id = {}
	for unit in _units:
		_units_by_id[unit.id] = unit
	_units.sort_custom(func(a, b): return String(a.id) < String(b.id))
	_wave_mode = resolved.has("waves")
	_waves = new_waves
	_wave_ends = []
	var cumulative := 0
	for index in range(_waves.size()):
		for entry in new_schedule:
			if int(entry.wave_index) == index:
				cumulative += 1
		_wave_ends.append(cumulative)
	_active_wave = 0
	_wave_start_tick = 0
	_next_wave_tick = -1
	_wave_announced = false
	_wave_results = []
	_schedule = new_schedule
	_schedule_index = 0
	_player_lives = new_lives
	_spawned_count = 0
	_killed_count = 0
	_clear_time = -1.0
	_pve_phase = "combat"
	_reason = ""
	_deadline_tick = int(parsed["deadline_tick"])
	_retarget_ticks = int(parsed["retarget_ticks"])
	_random_seed = int(parsed["random_seed"])
	_target_epsilon = float(parsed["target_epsilon"])
	_rng.seed = _random_seed
	_projectiles = []
	_events = []
	_next_projectile_number = 1
	_tick = 0
	_time = 0.0
	_result = ""
	_status = "running"
	var no_errors: Array[String] = []
	return no_errors


## PveSim 只接受 start_level；误用父类 start() 立即报错且不改变任何状态。
func start(_map_data: Dictionary, _placements: Array, _definitions: Dictionary = {}, _options: Dictionary = {}) -> Array[String]:
	var misuse: Array[String] = ["PveSim 必须使用 start_level(level, placements, definitions, options)"]
	return misuse


## 玩家/复活/敌兵共用的单位构造：字段与父类 start() 构造的完全一致。
## probe：提交前的临时地形探针（start_level 用），缺省则读已提交的 _terrain。
func _make_unit(unit_id: String, team: String, class_id: String, position: Vector2, stats: Dictionary, probe = null) -> Dictionary:
	var body_size: Vector2 = _resolve_body_size({}, stats)
	var hurt: Dictionary = _resolve_hurt_fields({}, stats, body_size)
	var windup_ticks: int = _ticks_for_seconds(float(stats.get("windup", 0.0)))
	var backswing_ticks: int = _ticks_for_seconds(float(stats.get("backswing", 0.0)))
	var interval_ticks: int = _ticks_for_seconds(float(stats.get("attack_interval", 0.0)))
	if interval_ticks < windup_ticks + backswing_ticks:
		interval_ticks = windup_ticks + backswing_ticks
	if interval_ticks < 1:
		interval_ticks = 1
	var fixed_at := _terrain.is_fixed(position)
	if probe != null:
		fixed_at = probe.is_fixed(position)
	var unit: Dictionary = stats.duplicate(true)
	unit.merge({
		"id": unit_id,
		"team": team,
		"class_id": class_id,
		"position": position,
		"body_size": body_size,
		"hurt_shape": String(hurt["hurt_shape"]),
		"hurt_radius": float(hurt["hurt_radius"]),
		"hp": float(stats.get("hp", 0.0)),
		"max_hp": float(stats.get("hp", 0.0)),
		"windup_ticks": windup_ticks,
		"backswing_ticks": backswing_ticks,
		"interval_ticks": interval_ticks,
		"target_id": "",
		"attack_target_locked": false,
		"phase": "idle",
		"next_release_tick": 0,
		"backswing_end_tick": 0,
		"release_tick": 0,
		"retarget_tick": 0,
		"dead": false,
		# 出生/复活都由这里创建：固定点出生者 frozen 在该格，过路单位不会因路过 F 被固定。
		"fixed": fixed_at
	}, true)
	return unit


## 父类快照 + 旧 UI 兼容字段（phase/reason/波次/复活/进度），普通单位补 radius 供绘制。
func snapshot() -> Dictionary:
	var data: Dictionary = super.snapshot()
	var units_out: Array = data.get("units", [])
	for raw_unit in units_out:
		if typeof(raw_unit) != TYPE_DICTIONARY:
			continue
		var unit_out: Dictionary = raw_unit
		var draw_radius := float(unit_out.get("hurt_radius", 0.0))
		if String(unit_out.get("hurt_shape", "circle")) == "rect":
			var draw_body: Vector2 = unit_out.get("body_size", Vector2.ZERO)
			draw_radius = minf(draw_body.x, draw_body.y) * 0.5
		unit_out["radius"] = draw_radius
	var players: Array = []
	var ids: Array = _player_lives.keys()
	ids.sort()
	for unit_id in ids:
		var life: Dictionary = _player_lives[unit_id]
		var live_unit: Dictionary = _units_by_id[unit_id]
		var revive_in := -1.0
		if int(life.revive_at) >= 0 and _clear_time < 0:
			revive_in = maxf(0.0, float(int(life.revive_at) - _tick) * STEP)
		players.append({
			"id": unit_id,
			"class_id": life.class_id,
			"deaths": int(life.deaths),
			"revives_left": int(life.revives_left),
			"alive": float(live_unit.hp) > 0.0,
			"revive_in": revive_in
		})
	data.merge({
		"time": _clear_time if _clear_time >= 0.0 else _time,
		"elapsed_time": _time,
		"phase": _pve_phase,
		"reason": _reason,
		"timeout": float(_level.get("rules", {}).get("timeout", 120.0)),
		"spawned_enemies": _spawned_count,
		"total_enemies": _schedule.size(),
		"killed_enemies": _killed_count,
		"next_spawn_time": _next_spawn_time(),
		"players": players,
		"time_frozen": _clear_time >= 0.0 or _status == "finished"
	}, true)
	if _wave_mode:
		data.merge(_wave_snapshot(), true)
	else:
		data["wave_mode"] = false
	return data


func _simulate_tick(tick: int) -> void:
	if _clear_time >= 0.0:
		# 胜利已锁定，不能逆转；只有敌方残余效果决定收尾时长。
		var tail_damage: Array = []
		_advance_projectiles(tick, tail_damage)
		_apply_damage(tail_damage, tick)
		if not has_pending_damage("blue"):
			_finish_pve(tick, "victory", "all_enemies_defeated")
		return
	_activate_wave_due(tick)
	_spawn_due(tick)
	_revive_due(tick)
	_advance_phases(tick)
	_update_targets_and_movement(tick)
	_begin_windups(tick)
	var damage: Array = []
	_resolve_releases(tick, damage)
	_advance_projectiles(tick, damage)
	_apply_damage(damage, tick)
	_resolve_wave_clear(tick)
	# 截止步（含）内生效的伤害仍可通关；通关先于超时判定。
	if _killed_count == _schedule.size() and _schedule_index == _schedule.size():
		_clear_time = float(tick + 1) * STEP
		_pve_phase = "victory_tail"
		_emit(tick, "clear", {"clear_time": _clear_time})
		if not has_pending_damage("blue"):
			_finish_pve(tick, "victory", "all_enemies_defeated")
		return
	if tick + 1 >= _deadline_tick:
		_finish_pve(tick, "defeat", "timeout")
		return
	var alive := false
	var returning := false
	for unit_id in _player_lives:
		if float(_units_by_id[unit_id].hp) > 0.0:
			alive = true
		if int(_player_lives[unit_id].revive_at) >= 0:
			returning = true
	if not alive and not returning:
		_pve_phase = "last_stand"
		if not has_pending_damage("red"):
			_finish_pve(tick, "defeat", "party_wiped")
	else:
		_pve_phase = "wave_wait" if _next_wave_tick >= 0 else "combat"
	# 通关/团灭/超时均已优先返回或结算；僵局只收尾真正无法推进的当前波。
	if _status == "running":
		_resolve_stalemate(tick)


func _spawn_due(tick: int) -> void:
	var added := false
	while _spawn_due_pending(tick):
		var item: Dictionary = _schedule[_schedule_index]
		if not _template_stats.has(String(item.template_id)):
			# 校验阶段已保证模板存在；这里保守跳过错过的生成，避免卡死整场。
			_schedule_index += 1
			continue
		var template: Dictionary = _level.enemy_templates[item.template_id]
		var position := Vector2(float(item.cell[0]) + 0.5, float(item.cell[1]) + 0.5)
		var unit: Dictionary = _make_unit(
			String(item.id),
			"blue",
			String(template.class_id),
			position,
			_template_stats[String(item.template_id)]
		)
		_units.append(unit)
		_units_by_id[unit.id] = unit
		_schedule_index += 1
		_spawned_count += 1
		added = true
		_emit(tick, "spawn", {
			"unit_id": unit.id,
			"template_id": item.template_id,
			"wave": item.wave,
			"position": position,
			"team": "blue"
		})
	if added:
		_units.sort_custom(func(a, b): return String(a.id) < String(b.id))
		# 敌集合变化后旧“到攻击位”路径不再可信（可能已越过新敌人）；
		# 本 tick 的 frame 内 stage 若存在也不再与 _units 下标对齐。
		_close_stage()
		_route_cache.clear()
		_point_route_cache.clear()


## 同波内相对时刻到达且当前不在波间等待时，才轮到下一条排程出生。
func _spawn_due_pending(tick: int) -> bool:
	if _schedule_index >= _schedule.size():
		return false
	if int(_schedule[_schedule_index].wave_index) != _active_wave:
		return false
	if _next_wave_tick >= 0:
		return false
	return int(_schedule[_schedule_index].tick) + _wave_start_tick <= tick


func _activate_wave_due(tick: int) -> void:
	if not _wave_mode:
		return
	if _next_wave_tick >= 0:
		if tick < _next_wave_tick:
			return
		_active_wave += 1
		_wave_start_tick = _next_wave_tick
		_next_wave_tick = -1
		_wave_announced = false
	if not _wave_announced:
		_wave_announced = true
		_emit(tick, "wave_start", {
			"wave_id": _waves[_active_wave].id,
			"wave_index": _active_wave + 1,
			"wave_count": _waves.size()
		})


func _resolve_wave_clear(tick: int) -> void:
	if not _wave_mode or _next_wave_tick >= 0 or _wave_results.size() > _active_wave:
		return
	if _active_wave >= _wave_ends.size():
		return
	var end: int = _wave_ends[_active_wave]
	if _schedule_index < end or _killed_count < end:
		return
	var wave: Dictionary = _waves[_active_wave]
	var cleared_at := float(tick + 1) * STEP
	var started_at := float(_wave_start_tick) * STEP
	var wait := float(wave.get("wait_after_clear", 0.0)) if _active_wave + 1 < _waves.size() else 0.0
	_wave_results.append({
		"id": wave.id,
		"name": wave.get("name", wave.id),
		"started_at": started_at,
		"cleared_at": cleared_at,
		"duration": cleared_at - started_at,
		"wait_after_clear": wait
	})
	_emit(tick, "wave_clear", {
		"wave_id": wave.id,
		"wave_index": _active_wave + 1,
		"wave_count": _waves.size(),
		"clear_time": cleared_at,
		"duration": cleared_at - started_at,
		"wait_after_clear": wait
	})
	if _active_wave + 1 < _waves.size():
		# 下一波在“清波时刻 + 该波 wait_after_clear”开始，再叠加同波相对时刻。
		_next_wave_tick = tick + 1 + _ticks_for_seconds(wait)


func _next_spawn_time() -> float:
	if _schedule_index >= _schedule.size():
		return -1.0
	var entry: Dictionary = _schedule[_schedule_index]
	if int(entry.wave_index) == _active_wave:
		return float(_wave_start_tick + int(entry.tick)) * STEP
	if int(entry.wave_index) == _active_wave + 1 and _next_wave_tick >= 0:
		return float(_next_wave_tick + int(entry.tick)) * STEP
	return -1.0


func _wave_snapshot() -> Dictionary:
	if _waves.is_empty():
		return {}
	return {
		"wave_mode": true,
		"wave_index": _active_wave + 1,
		"wave_count": _waves.size(),
		"current_wave_id": _waves[_active_wave].id,
		"wave_started_at": float(_wave_start_tick) * STEP,
		"wave_wait_remaining": maxf(0.0, float(_next_wave_tick - _tick) * STEP) if _next_wave_tick >= 0 else -1.0,
		"wave_results": _wave_results.duplicate(true)
	}


func _revive_due(tick: int) -> void:
	for unit_id in _player_lives:
		var life: Dictionary = _player_lives[unit_id]
		if int(life.revive_at) < 0 or tick < int(life.revive_at):
			continue
		var unit: Dictionary = _units_by_id[unit_id]
		# 新生命：原点满血、冷却/相位全新，旧生命遗留的路径缓存必须失效。
		var fresh: Dictionary = _make_unit(unit_id, "red", life.class_id, life.origin, _classes[life.class_id])
		unit.clear()
		unit.merge(fresh, true)
		life.revive_at = -1
		_close_stage()
		_route_cache.erase(unit_id)
		_point_route_cache.erase(unit_id)
		_emit(tick, "revive", {"unit_id": unit_id, "position": life.origin, "team": "red"})


## 无敌时（波间/清场）玩家沿合法路径回部署点：不回血、不刷新冷却，固定驻点不动。
func _update_targets_and_movement(tick: int) -> void:
	_ensure_terrain()
	var enemies_alive := false
	for unit in _units:
		if String(unit.team) == "blue" and float(unit.hp) > 0.0:
			enemies_alive = true
			break
	if enemies_alive:
		super._update_targets_and_movement(tick)
		return
	# 无敌人不等于通关：这里只做归位，胜负由 _simulate_tick 判定。
	var next_positions: Dictionary = {}
	for unit in _units:
		if String(unit.team) != "red" or float(unit.hp) <= 0.0:
			continue
		if String(unit.phase) == "windup" or String(unit.phase) == "backswing":
			continue
		unit.target_id = ""
		if bool(unit.get("fixed", false)):
			# 固定驻点者终身不移动，波间也不归位。
			unit.phase = "idle"
			continue
		var origin: Vector2 = _player_lives[unit.id].origin
		var position: Vector2 = unit.position
		if position.distance_to(origin) <= EPSILON_POS:
			unit.phase = "idle"
			next_positions[unit.id] = origin
		else:
			unit.phase = "returning"
			# 归位同样走合法路径（绕墙/贴边），空地图由 hook 保留直线连续终点。
			next_positions[unit.id] = _position_toward_point(unit, origin)
	for unit_id in next_positions:
		_units_by_id[unit_id].position = next_positions[unit_id]


## 当前波是否还有已排程但尚未出生的敌人（旧格式整关即一波，以 _wave_ends[0] 为界）。
func _current_wave_pending_spawn() -> bool:
	var end := _schedule.size()
	if _active_wave < _wave_ends.size():
		end = int(_wave_ends[_active_wave])
	return _schedule_index < end


func _has_pending_revive() -> bool:
	for unit_id in _player_lives:
		if int(_player_lives[unit_id].revive_at) >= 0:
			return true
	return false


func _has_unfinished_swing() -> bool:
	for unit in _units:
		if float(unit.hp) <= 0.0:
			continue
		var phase := String(unit.phase)
		if phase == "windup" or phase == "backswing":
			return true
	return false


## 合同僵局：无待复活、当前波无待生成、无波间等待、无弹体/未来伤害、无未结束前后摇，
## 且任一活人现在或冷却后都既不能攻击、也走不到任一合法攻击位置。
## 未来波尚未触发不阻止“当前波不可清”的僵局；通关/团灭/超时已先结算。
## 只判断行动可能性，不预测伤害：零伤害但能行动者仍交给超时。
func _resolve_stalemate(tick: int) -> void:
	if _next_wave_tick >= 0:
		return
	if _current_wave_pending_spawn():
		return
	if _has_pending_revive():
		return
	if not _projectiles.is_empty():
		return
	# 未来伤害扩展钩子：即使当前没有飞行弹体也不能判僵局。
	if has_pending_damage("red") or has_pending_damage("blue"):
		return
	if _has_unfinished_swing():
		return
	for unit in _units:
		if float(unit.hp) <= 0.0:
			continue
		if _unit_has_future_action(unit):
			return
	_finish_pve(tick, "defeat", "stalemate")


## 死亡事件是 PvE 的唯一生命/计数汇点：清理“旧生命”的箭、统计击杀、安排复活。
func _emit(tick: int, event_type: String, data: Dictionary) -> void:
	super._emit(tick, event_type, data)
	if event_type != "death":
		return
	var unit_id := String(data.unit_id)
	# 该生命的箭当场作废：同一 roster id 复活后是新生命。
	var remaining: Array = []
	for projectile in _projectiles:
		if String(projectile.kind) == "arrow" and String(projectile.target_id) == unit_id:
			continue
		remaining.append(projectile)
	_projectiles = remaining
	if String(data.team) == "blue":
		_killed_count += 1
	elif _player_lives.has(unit_id):
		var life: Dictionary = _player_lives[unit_id]
		life.deaths = int(life.deaths) + 1
		if _clear_time < 0.0 and int(life.revives_left) > 0:
			life.revives_left = int(life.revives_left) - 1
			life.revive_at = tick + 1 + _ticks_for_seconds(float(_level.rules.revive_delay))


## 未来伤害扩展点（当前只有弹体）。
func has_pending_damage(team: String) -> bool:
	for projectile in _projectiles:
		if String(projectile.team) != team:
			continue
		if String(projectile.kind) == "arrow" and _live_target_in_dict(projectile) == null:
			continue
		# 零伤害弹体可以在胜利收尾里播完，但救不了团灭。
		if team == "red" and float(projectile.damage) <= 0.0:
			continue
		return true
	return false


func _finish_pve(tick: int, outcome: String, reason: String) -> void:
	if _status == "finished":
		return
	_result = outcome
	_reason = reason
	_pve_phase = "finished"
	_status = "finished"
	_emit(tick, "result", {"result": outcome, "reason": reason, "clear_time": _clear_time})
