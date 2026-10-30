extends "res://scripts/battle_core/point_circle/sim.gd"

## PvE v2 单波确定性模拟（worker B）。
##
## 只负责一波：v2_run 每波新建一个实例，"每波满血 / 原位 / 冷却全新 / 无残留"由实例
## 生命周期天然成立，不需要也不允许跨波复用状态。
##
## 父类 scripts/battle_core/point_circle/sim.gd（只读）提供相位推进、索敌骨架
## （attackable 带 + bounded 路线带）、移动、前摇承诺、释放、弹体与同刻伤害结算。
## 本文件只覆盖四件事：
##   * start_wave()          —— 从 v2_level.engine_setup() 的结构直接构造单位；
##   * _simulate_tick()      —— 单波胜负 / 截止 / 胜利尾段规则；
##   * _select_enemy_id()    —— 零随机索敌（等距用几何 + 稳定 id 兜底，不用 RNG/atan2）；
##   * _reset_terrain()      —— 换成 v2 稳定排序地形子类（V2StableTerrain）。
##
## 不使用父类 start()：PvE 地图没有 id/name，也不接受 schema1 的职业/部署校验，
## 更不要求蓝方部署格；单位构造逐字段对齐 tools/battle_lab/pve/pve_sim.gd::_make_unit。
##
## 确定性：相同 setup + wave_index + options 逐 tick 完全一致；索敌/路线零随机。

const CORE_CONFIG := preload("res://scripts/battle_core/point_circle/config.gd")
const DEFAULT_RETARGET_INTERVAL := 0.2
## 静态辅助函数里不要依赖继承来的 STEP（静态上下文可移植性更稳），单独存一份同值常量。
const V2_STEP := 1.0 / 60.0


## 地形子类：只覆盖"候选择序的相等键兜底"，其余行为完全继承父类。
##
## 父类 terrain.gd:1265/1317 的注释明确保留 sort_custom 在完全相等键上的不稳定顺序，
## 而 _sort_candidate_indices() 只比较 lower（不比较候选编号）。v2 契约要求
## "相等键用稳定编号兜底"，所以这里在 lower 完全相等（以及 NaN 不可比）时再按候选
## 原始下标（即导航图顶点编号，构造顺序确定）升序，得到一个全序、可重复的顺序。
##
## 影响面：父类只在"存在非有限或重复 lower"时才走这条排序（heap_eligible=false）；
## 唯一有限 lower 走 min-heap，弹出顺序本身就是严格升序，与本覆盖无关。
class V2StableTerrain extends "res://scripts/battle_core/point_circle/terrain.gd":
	func _sort_candidate_indices(indices: Array[int], lower_by_vertex: PackedFloat64Array) -> void:
		indices.sort_custom(
			func(a: int, b: int) -> bool:
				var lower_a := float(lower_by_vertex[a])
				var lower_b := float(lower_by_vertex[b])
				if lower_a < lower_b:
					return true
				if lower_b < lower_a:
					return false
				# 完全相等的 lower，或 NaN/INF 等不可比键：稳定编号兜底。
				return a < b
		)

	## 诊断标记：sim 的 _terrain 真的是本子类（测试/调试用，不影响模拟）。
	func v2_stable_sort() -> bool:
		return true


var _navigation_cache: RefCounted = null

## 仅在 start_wave 前注入，缓存归调用方线程所有。
func set_navigation_cache(cache: RefCounted) -> void:
	_navigation_cache = cache


var _wave_index := 0
var _wave_count := 0
var _wave_id := ""
var _wave_name := ""
var _wave_outcome := ""
var _reason := ""
var _phase := "combat"
var _active_ticks := 0
var _budget_ticks := 0
var _enemy_count := 0


## 用 setup(v2_level.engine_setup 成功返回值) 开一波。失败时不改变任何状态。
func start_wave(setup: Dictionary, wave_index: int, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = validate_wave(setup, wave_index, options)
	if not errors.is_empty():
		return errors

	var new_map: Dictionary = (setup["map"] as Dictionary).duplicate(true)
	var new_classes: Dictionary = (setup["classes"] as Dictionary).duplicate(true)
	var templates: Dictionary = setup.get("templates", {}) as Dictionary
	var waves: Array = setup["waves"] as Array
	var wave: Dictionary = waves[wave_index] as Dictionary
	var budget := _default_budget(setup)
	if options.has("budget_ticks"):
		budget = int(options["budget_ticks"])
	var seed_value := int((setup.get("rules", {}) as Dictionary).get("default_seed", 0))
	if options.has("random_seed"):
		seed_value = int(options["random_seed"])

	# 提交前只用临时地形探针判断出生格 F，绝不提前改写正在运行的 _terrain/_map。
	var probe = Terrain.new()
	probe.configure(new_map)

	var new_units: Array = []
	for raw_placement in (setup["placements"] as Array):
		var placement: Dictionary = raw_placement
		new_units.append(
			_make_unit(
				String(placement["id"]),
				TEAM_RED,
				String(placement["class_id"]),
				placement["position"] as Vector2,
				{},
				new_classes,
				probe
			)
		)
	var enemies: Array = wave.get("enemies", []) as Array
	for raw_enemy in enemies:
		var enemy: Dictionary = raw_enemy
		var unit_id := _enemy_unit_id(enemy)
		var template: Dictionary = _template_entry(String(enemy.get("template_id", "")), templates)
		var class_id := _enemy_class_id(enemy, template)
		var stats := _unit_stats(enemy, template)
		new_units.append(
			_make_unit(unit_id, TEAM_BLUE, class_id, _enemy_position(enemy), stats, new_classes, probe)
		)
	# 稳定自然键顺序：p2 在 p10 前。索敌候选遍历顺序、probe_all 顺序都依赖它。
	new_units.sort_custom(func(a, b): return _natural_less(String(a["id"]), String(b["id"])))

	# ---- 提交（此后不再返回错误） ----
	_map = new_map
	_classes = new_classes
	_close_stage()
	_reset_terrain()
	_units = new_units
	_units_by_id = {}
	for unit in _units:
		_units_by_id[String(unit["id"])] = unit
	_projectiles = []
	_events = []
	_next_projectile_number = 1
	_tick = 0
	_time = 0.0
	_status = "running"
	_result = ""
	_random_seed = seed_value
	_rng.seed = seed_value
	_target_epsilon = DEFAULT_TARGET_EPSILON
	if options.has("target_epsilon"):
		_target_epsilon = float(options["target_epsilon"])
	_retarget_ticks = maxi(1, _ticks_for_seconds(DEFAULT_RETARGET_INTERVAL))
	_budget_ticks = maxi(1, budget)
	_deadline_tick = _budget_ticks
	_wave_index = wave_index
	_wave_count = waves.size()
	_wave_id = String(wave.get("id", ""))
	_wave_name = String(wave.get("name", _wave_id))
	_wave_outcome = ""
	_reason = ""
	_phase = "combat"
	_active_ticks = 0
	_enemy_count = enemies.size()
	var no_errors: Array[String] = []
	return no_errors


## 静态结构校验：只读 setup，不建地形、不改任何状态。
## v2_run.begin() 用它一次性校验整关每一波（避免跑到中途才发现下一波结构非法）。
static func validate_wave(setup: Dictionary, wave_index: int, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if not (setup is Dictionary) or setup.is_empty():
		errors.append("setup 为空：需要 v2_level.engine_setup() 的成功返回值")
		return errors
	var map_value = setup.get("map", null)
	if not (map_value is Dictionary):
		errors.append("setup.map 必须是字典")
		return errors
	errors.append_array(_validate_map(map_value as Dictionary))
	var classes_value = setup.get("classes", null)
	var classes: Dictionary = classes_value if classes_value is Dictionary else {}
	if classes.is_empty():
		errors.append("setup.classes 必须是非空字典")
	var templates_value = setup.get("templates", null)
	var templates: Dictionary = templates_value if templates_value is Dictionary else {}
	var placements_value = setup.get("placements", null)
	if not (placements_value is Array):
		errors.append("setup.placements 必须是数组")
	var waves_value = setup.get("waves", null)
	if not (waves_value is Array):
		errors.append("setup.waves 必须是数组")
	if not errors.is_empty():
		return errors
	var waves: Array = waves_value as Array
	if waves.is_empty():
		errors.append("setup.waves 不能为空")
		return errors
	if typeof(wave_index) != TYPE_INT:
		errors.append("wave_index 必须是整数")
		return errors
	if wave_index < 0 or wave_index >= waves.size():
		errors.append("wave_index %d 越界（共 %d 波，下标 0 基）" % [wave_index, waves.size()])
		return errors
	if options.has("budget_ticks"):
		var budget_raw = options["budget_ticks"]
		if typeof(budget_raw) != TYPE_INT or int(budget_raw) <= 0:
			errors.append("options.budget_ticks 必须是正整数")
	if options.has("random_seed") and typeof(options["random_seed"]) != TYPE_INT:
		errors.append("options.random_seed 必须是整数")
	if options.has("target_epsilon"):
		var epsilon_raw = options["target_epsilon"]
		if typeof(epsilon_raw) != TYPE_INT and typeof(epsilon_raw) != TYPE_FLOAT:
			errors.append("options.target_epsilon 必须是正有限数")
		elif not is_finite(float(epsilon_raw)) or float(epsilon_raw) <= 0.0:
			errors.append("options.target_epsilon 必须是正有限数")
	if not errors.is_empty():
		return errors

	var map_dict: Dictionary = map_value as Dictionary
	var width := int(map_dict.get("width", 0))
	var height := int(map_dict.get("height", 0))
	var seen_ids: Dictionary = {}
	var placements: Array = placements_value as Array
	if placements.is_empty():
		errors.append("setup.placements 至少需要一个玩家单位")
	for index in placements.size():
		var label := "第 %d 个玩家" % (index + 1)
		var raw_placement = placements[index]
		if not (raw_placement is Dictionary):
			errors.append("%s 必须是字典" % label)
			continue
		var placement: Dictionary = raw_placement as Dictionary
		var unit_id := ""
		if typeof(placement.get("id", null)) != TYPE_STRING or String(placement["id"]).is_empty():
			errors.append("%s 的 id 必须是非空字符串" % label)
		else:
			unit_id = String(placement["id"])
			if seen_ids.has(unit_id):
				errors.append("单位 id 重复：%s" % unit_id)
			seen_ids[unit_id] = true
		var class_id := ""
		if typeof(placement.get("class_id", null)) != TYPE_STRING:
			errors.append("%s 的 class_id 必须是字符串" % label)
		else:
			class_id = String(placement["class_id"])
			if not classes.has(class_id):
				errors.append("%s 的职业 %s 不在 setup.classes 中" % [label, class_id])
		var raw_position = placement.get("position", null)
		if not (raw_position is Vector2):
			errors.append("%s 的 position 必须是 Vector2" % label)
		else:
			var position: Vector2 = raw_position as Vector2
			if not is_finite(position.x) or not is_finite(position.y):
				errors.append("%s 的 position 必须是有限坐标" % label)
			elif (
				position.x < -1e-6
				or position.y < -1e-6
				or position.x > float(width) + 1e-6
				or position.y > float(height) + 1e-6
			):
				errors.append("%s 的中心 (%.3f, %.3f) 超出地图范围" % [label, position.x, position.y])
		if classes.has(class_id):
			errors.append_array(_validate_unit_stats(class_id, {}, classes, label))

	var wave = waves[wave_index]
	if not (wave is Dictionary):
		errors.append("第 %d 波必须是字典" % (wave_index + 1))
		return errors
	var wave_dict: Dictionary = wave as Dictionary
	var enemies_value = wave_dict.get("enemies", null)
	if not (enemies_value is Array):
		errors.append("第 %d 波的 enemies 必须是数组" % (wave_index + 1))
		return errors
	var enemies: Array = enemies_value as Array
	if enemies.is_empty():
		errors.append("第 %d 波没有敌人" % (wave_index + 1))
	var seen_cells: Dictionary = {}
	for index in enemies.size():
		var label := "第 %d 波第 %d 个敌人" % [wave_index + 1, index + 1]
		var raw_enemy = enemies[index]
		if not (raw_enemy is Dictionary):
			errors.append("%s 必须是字典" % label)
			continue
		var enemy: Dictionary = raw_enemy as Dictionary
		var unit_id := _enemy_unit_id(enemy)
		if unit_id.is_empty():
			errors.append("%s 的 unit_id 必须是非空字符串" % label)
		elif seen_ids.has(unit_id):
			errors.append("单位 id 重复：%s" % unit_id)
		else:
			seen_ids[unit_id] = true
		var template_id := ""
		if typeof(enemy.get("template_id", null)) != TYPE_STRING or String(enemy["template_id"]).is_empty():
			errors.append("%s 的 template_id 必须是非空字符串" % label)
		else:
			template_id = String(enemy["template_id"])
			if not templates.has(template_id):
				errors.append("%s 的模板 %s 不在 setup.templates 中" % [label, template_id])
		var template: Dictionary = _template_entry(template_id, templates)
		var class_id := _enemy_class_id(enemy, template)
		if not CORE_CONFIG.class_ids().has(class_id):
			errors.append("%s 的职业 %s 非法（只能是 tank/warrior/mage/archer）" % [label, class_id])
		elif classes.has(class_id):
			errors.append_array(_validate_unit_stats(class_id, _unit_stats(enemy, template), classes, label))
		var cell := _enemy_cell(enemy)
		var cell_key := "%d,%d" % [cell.x, cell.y]
		if seen_cells.has(cell_key):
			errors.append("%s 的格子 (%d, %d) 与同波其它敌人重复" % [label, cell.x + 1, cell.y + 1])
		else:
			seen_cells[cell_key] = true
		if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
			errors.append(
				"%s 的格子超出地图范围（从1开始：(%d, %d)）" % [label, cell.x + 1, cell.y + 1]
			)
		var raw_position = enemy.get("position", null)
		if raw_position is Vector2:
			var position: Vector2 = raw_position as Vector2
			if not is_finite(position.x) or not is_finite(position.y):
				errors.append("%s 的 position 必须是有限坐标" % label)
			elif Vector2i(int(floor(position.x)), int(floor(position.y))) != cell:
				errors.append(
					"%s 的 position 与 cell (%d, %d) 不一致" % [label, cell.x + 1, cell.y + 1]
				)
		elif not (enemy.get("cell", null) is Vector2i) and not _is_cell_pair(enemy.get("cell", null)):
			errors.append("%s 缺少可解析的 position 或 cell" % label)
	return errors


## 当前波快照：父类字段 + API.md §2 的 v2 字段。
func snapshot() -> Dictionary:
	var data: Dictionary = super.snapshot()
	var units_out: Array = data.get("units", [])
	for raw_unit in units_out:
		if not (raw_unit is Dictionary):
			continue
		var unit_out: Dictionary = raw_unit as Dictionary
		var draw_radius := float(unit_out.get("hurt_radius", 0.0))
		if String(unit_out.get("hurt_shape", "circle")) == "rect":
			var draw_body: Vector2 = unit_out.get("body_size", Vector2.ZERO) as Vector2
			draw_radius = minf(draw_body.x, draw_body.y) * 0.5
		unit_out["radius"] = draw_radius
	var dead_players := 0
	var dead_enemies := 0
	for unit in _units:
		if float(unit["hp"]) > 0.0:
			continue
		if String(unit["team"]) == TEAM_BLUE:
			dead_enemies += 1
		else:
			dead_players += 1
	data.merge(
		{
			"wave_outcome": _wave_outcome,
			"wave_index": _wave_index + 1,
			"wave_count": _wave_count,
			"wave_id": _wave_id,
			"wave_name": _wave_name,
			"phase": _phase,
			"reason": _reason,
			"active_ticks": _active_ticks,
			"active_time": float(_active_ticks) * STEP,
			"budget_ticks": _budget_ticks,
			"tail_pending": tail_pending(),
			"enemy_count": _enemy_count,
			"dead_count": dead_players + dead_enemies,
			"dead_players": dead_players,
			"dead_enemies": dead_enemies,
		},
		true
	)
	return data


## "" 进行中 | "clear" | "timeout" | "party_dead"
func wave_outcome() -> String:
	return _wave_outcome


## 终止原因（"party_wiped" / "stalemate" / "timeout"），进行中为空串。
func reason() -> String:
	return _reason


## 胜利锁定时冻结；超时等于预算；其余等于已经执行完的战斗 tick 数。
func active_ticks() -> int:
	return _active_ticks


## 是否仍挂在胜利尾段等敌方有效余弹（会造成伤害的弹体）。
## 一旦冻结（status=="finished"）恒为 false：中间波在截止步清除的整关超时不再有尾段。
func tail_pending() -> bool:
	if _wave_outcome != "clear" or _status == "finished":
		return false
	return _has_pending_team_damage(TEAM_BLUE)


## 不推进 tick：用与首次索敌完全相同的实现（同一 stage 协议）计算一次预览结果。
## 预览与战斗共用 _select_enemy_id/_movement_route，不允许另写一份索敌。
func probe_unit(unit_id: String) -> Dictionary:
	var result := _empty_probe(unit_id)
	var unit_value = _units_by_id.get(unit_id, null)
	if not (unit_value is Dictionary):
		return result
	var unit: Dictionary = unit_value as Dictionary
	var position: Vector2 = unit.get("position", Vector2.ZERO) as Vector2
	result["team"] = String(unit.get("team", ""))
	result["range"] = float(unit.get("range", 0.0))
	result["hurt_radius"] = float(unit.get("hurt_radius", 0.0))
	result["position"] = position
	result["target_position"] = position
	if float(unit.get("hp", 0.0)) <= 0.0:
		# 已阵亡单位不参与索敌；预览只关心活人。
		return result
	_ensure_terrain()
	_terrain.begin_query_batch()
	var unit_index := _unit_index(unit_id)
	if unit_index < 0:
		return result
	# _movement_route 会写 _route_cache（纯缓存）。probe 不得留下任何副作用。
	var cache_backup: Dictionary = _route_cache.duplicate(true)
	_begin_stage()
	var target_id: String = _select_enemy_id(unit, unit_index)
	var attackable := _stage_selected_attackable
	var in_range := false
	var edge := INF
	var route: Dictionary = {"reachable": false, "distance": INF, "path": []}
	var target_value = _units_by_id.get(target_id, null) if not target_id.is_empty() else null
	if target_value is Dictionary:
		var target: Dictionary = target_value as Dictionary
		in_range = _unit_can_attack(unit, target)
		edge = _edge_distance(unit, target)
		result["target_position"] = target.get("position", Vector2.ZERO) as Vector2
		if not in_range:
			var raw_route: Dictionary = _movement_route(unit, target)
			route = {
				"reachable": bool(raw_route.get("reachable", false)),
				"distance": float(raw_route.get("distance", INF)),
				"path": (raw_route.get("path", []) as Array).duplicate(true),
			}
	_close_stage()
	_route_cache = cache_backup
	var reason := "no_target"
	if target_value is Dictionary:
		reason = "in_range" if in_range else "route"
	elif _unit_is_fixed(unit) or float(unit.get("move_speed", 0.0)) <= 0.0:
		reason = "fixed_wait"
	result["target_id"] = target_id
	result["attackable"] = attackable
	result["in_range"] = in_range
	result["edge_distance"] = edge
	result["route"] = route
	result["reason"] = reason
	result["path"] = route["path"]
	return result


## 全体单位各做一次 probe（顺序 = _units 稳定自然键顺序）。
func probe_all() -> Array:
	var out: Array = []
	for unit in _units:
		out.append(probe_unit(String(unit["id"])))
	return out


## 单波 tick 推进：战斗 / 胜利尾段 / 截止 / 团灭。
func _simulate_tick(tick: int) -> void:
	if _wave_outcome == "clear":
		_simulate_victory_tail(tick)
		return

	_advance_phases(tick)
	_update_targets_and_movement(tick)
	_begin_windups(tick)
	var pending_damage: Array = []
	_resolve_releases(tick, pending_damage)
	_advance_projectiles(tick, pending_damage)
	_apply_damage(pending_damage, tick)
	# 截止步（含）内的伤害已经生效，之后再判胜负/超时。
	_active_ticks = tick + 1

	# 1) 敌人全灭 => 立刻锁定胜利（同归于尽也算），冻结计分时间。
	if _live_enemy_count() <= 0:
		_wave_outcome = "clear"
		# 己方余弹在胜利后无用：直接丢弃，尾段只播敌方有效弹体/伤害。
		var survivors: Array = []
		for projectile in _projectiles:
			if String(projectile["team"]) == TEAM_BLUE:
				survivors.append(projectile)
		_projectiles = survivors
		_emit(
			tick,
			"clear",
			{
				"wave_index": _wave_index + 1,
				"wave_count": _wave_count,
				"clear_time": float(_active_ticks) * STEP,
			}
		)
		# 尾段资格：末波永远允许（末波在截止步清除仍算 victory，可播有效尾段）；
		# 中间波必须还剩至少 1 个战斗 tick 预算才允许播尾段 —— 中间波在"刚好截止步"
		# 清除时整关已经超时，必须立刻冻结，绝不再发 victory_tail/后续帧。
		var tail_allowed := _wave_index >= _wave_count - 1 or _active_ticks < _budget_ticks
		if not tail_allowed:
			_reason = "deadline"
			_phase = "finished"
			_finish_wave(tick, "clear")
			return
		_phase = "victory_tail"
		if not _has_pending_team_damage(TEAM_BLUE):
			_finish_wave(tick, "clear")
		return

	# 2) 未 clear 且已到本波最后一步 => 超时。
	if tick + 1 >= _budget_ticks:
		_wave_outcome = "timeout"
		_phase = "finished"
		_reason = "timeout"
		_finish_wave(tick, "timeout")
		return

	# 3) 己方全灭：还有己方有效伤害就继续等反杀；否则立即失败。
	# 己方活着却再也打不到敌人这类"僵局"不单独判定：它必然走到本波截止步，
	# 由超时收尾（契约允许 timeout），这样每 tick 不必做昂贵的可达性搜索。
	if _live_count(TEAM_RED) <= 0:
		if not _has_pending_team_damage(TEAM_RED):
			_wave_outcome = "party_dead"
			_phase = "party_dead"
			_reason = "party_wiped"
			_finish_wave(tick, "party_dead")


## 胜利尾段：只推进敌方弹体与伤害；冻结 active_ticks，不判超时/团灭。
func _simulate_victory_tail(tick: int) -> void:
	var tail_damage: Array = []
	_advance_projectiles(tick, tail_damage)
	_apply_damage(tail_damage, tick)
	if not _has_pending_team_damage(TEAM_BLUE):
		_finish_wave(tick, "clear")


func _finish_wave(tick: int, outcome: String) -> void:
	if _status == "finished":
		return
	_status = "finished"
	_result = outcome
	if outcome == "clear" and _phase == "victory_tail":
		_phase = "finished"
	_emit(
		tick,
		"result",
		{"result": outcome, "reason": _reason, "wave_index": _wave_index + 1}
	)


func _live_count(team: String) -> int:
	var count := 0
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		if String(unit["team"]) == team:
			count += 1
	return count


func _live_enemy_count() -> int:
	return _live_count(TEAM_BLUE)


## 该队是否还有"会造成伤害"的弹体（箭需要活靶，0 伤害不算有效伤害）。
func _has_pending_team_damage(team: String) -> bool:
	for projectile in _projectiles:
		if String(projectile.get("team", "")) != team:
			continue
		if float(projectile.get("damage", 0.0)) <= 0.0:
			continue
		if String(projectile.get("kind", "")) == "arrow" and _live_target_in_dict(projectile) == null:
			continue
		return true
	return false


## 索敌：与父类同一骨架（attackable 带 -> bounded 路线带 -> stage 协议），
## 只把末尾的 RNG 抽样换成 _deterministic_pick()。
func _select_enemy_id(unit: Dictionary, unit_index: int = -1) -> String:
	_ensure_terrain()
	_target_bound_stats["selections"] += 1
	var attackable_ids: Array[String] = []
	var attackable_edges: Array = []
	var best_edge := INF
	for other_index in _units.size():
		var other: Dictionary = _units[other_index]
		if float(other["hp"]) <= 0.0 or String(other["team"]) == String(unit["team"]):
			continue
		if not _stage_or_unit_can_attack(unit, unit_index, other, other_index):
			continue
		attackable_ids.append(String(other["id"]))
		var edge := _stage_or_edge_distance(unit, unit_index, other, other_index)
		attackable_edges.append(edge)
		best_edge = minf(best_edge, edge)
	if not attackable_ids.is_empty():
		_stage_selected_attackable = true
		return _deterministic_pick(unit, _epsilon_candidates(attackable_ids, attackable_edges, best_edge))
	_stage_selected_attackable = false
	if _unit_is_fixed(unit) or float(unit["move_speed"]) <= 0.0:
		return ""
	var route_ids: Array[String] = []
	var route_distances: Array = []
	var route_edges: Array = []
	var prefetched_id := ""
	var prefetched_distance := INF
	var previous = _live_target(unit)
	if previous != null:
		prefetched_id = String(previous["id"])
		prefetched_distance = _distance_to_attack(unit, previous)
		_target_bound_stats["prefetches"] += 1
	var best_route := prefetched_distance if is_finite(prefetched_distance) else INF
	for other_index in _units.size():
		var other: Dictionary = _units[other_index]
		if float(other["hp"]) <= 0.0 or String(other["team"]) == String(unit["team"]):
			continue
		var edge := _stage_or_edge_distance(unit, unit_index, other, other_index)
		var lower := maxf(0.0, edge - float(unit["range"]))
		var cutoff := best_route + _target_epsilon + 1.0e-4
		if is_finite(best_route) and lower > cutoff:
			_target_bound_stats["enemy_lower_prunes"] += 1
			continue
		var distance := INF
		if String(other["id"]) == prefetched_id:
			distance = prefetched_distance
		else:
			distance = _terrain.distance_to_attack_bounded(unit, other, cutoff)
			_target_bound_stats["bounded_queries"] += 1
		if not is_finite(distance) or distance < 0.0:
			continue
		route_ids.append(String(other["id"]))
		route_distances.append(distance)
		route_edges.append(edge)
		best_route = minf(best_route, distance)
	if best_route == INF:
		return ""
	var nearest_routes := _epsilon_candidates(route_ids, route_distances, best_route)
	if nearest_routes.size() <= 1:
		return _deterministic_pick(unit, nearest_routes)
	var best_route_edge := INF
	for index in route_ids.size():
		if nearest_routes.has(route_ids[index]):
			best_route_edge = minf(best_route_edge, float(route_edges[index]))
	var final_ids: Array[String] = []
	for index in route_ids.size():
		if nearest_routes.has(route_ids[index]) and float(route_edges[index]) - best_route_edge < _target_epsilon:
			final_ids.append(route_ids[index])
	return _deterministic_pick(unit, final_ids)


## 零随机平局决策（契约 CONTRACT.md 第 19 条 / API.md §2）：
## 1) 单候选直接返回；2) forward = red?(1,0):(-1,0)；
## 3) cos = dot/len（len==0 => 1）、sin_abs = |cross|/len、cross = fx*dy - fy*dx；
## 4) 升序键：-cos、sin_abs、cross<=0（true 劣：cross>0 = 顺时针侧，红向下/蓝向上）、
##    稳定自然 id 键。禁止 atan2、禁止 RNG。
func _deterministic_pick(unit: Dictionary, ids: Array) -> String:
	if ids.is_empty():
		return ""
	if ids.size() == 1:
		return String(ids[0])
	var forward := Vector2(1.0, 0.0)
	if String(unit.get("team", "")) == TEAM_BLUE:
		forward = Vector2(-1.0, 0.0)
	var origin: Vector2 = unit.get("position", Vector2.ZERO) as Vector2
	var best_id := ""
	var best_key: Array = []
	for raw_id in ids:
		var other_id := String(raw_id)
		var other_value = _units_by_id.get(other_id, null)
		if not (other_value is Dictionary):
			continue
		var other: Dictionary = other_value as Dictionary
		var other_position: Vector2 = other.get("position", Vector2.ZERO) as Vector2
		var delta := other_position - origin
		var length := delta.length()
		var cos_value := 1.0
		var sin_abs := 0.0
		var cross := 0.0
		if length > EPSILON:
			cos_value = forward.dot(delta) / length
			cross = forward.x * delta.y - forward.y * delta.x
			sin_abs = absf(cross) / length
		var parts := _natural_parts(other_id)
		var key: Array = [
			-cos_value,
			sin_abs,
			0 if cross > 0.0 else 1,
			int(parts[0]),
			String(parts[1]),
			String(parts[2]),
			other_id,
		]
		if best_id.is_empty() or _key_less(key, best_key):
			best_id = other_id
			best_key = key
	return best_id


## 兜底：v2 索敌零随机。父类此处用 RNG 抽样；正常路径不会走到（已换 _deterministic_pick）。
func _pick_candidate(ids: Array) -> String:
	var best := ""
	for raw_id in ids:
		var unit_id := String(raw_id)
		if best.is_empty() or _natural_less(unit_id, best):
			best = unit_id
	return best


## 用 v2 稳定排序地形重建查询器（复制父类 _reset_terrain 的提交顺序，只换类型）。
func _reset_terrain() -> void:
	_terrain = V2StableTerrain.new()
	_terrain.configure_source_visibility(_source_cells_enabled, _source_blocker_enabled, _source_cell_divisions)
	_terrain.configure(_map)
	_terrain_map = _map
	_terrain_ready = true
	_route_cache.clear()
	_point_route_cache.clear()
	_close_stage()
	_target_bound_stats = {"selections": 0, "prefetches": 0, "enemy_lower_prunes": 0, "bounded_queries": 0}
	_stage_builds = 0
	_stage_attack_pairs = 0
	_stage_edge_pairs = 0
	_stage_selected_results = 0
	_stage_known_skips = 0
	_stage_fallbacks = 0
	var options := [_source_cells_enabled, _source_blocker_enabled, _source_cell_divisions, true]
	if _navigation_cache != null and _navigation_cache.restore(_terrain, _map, options):
		return
	_prepare_navigation()
	if _navigation_cache != null:
		_navigation_cache.capture(_terrain, _map, options)


# ---------------------------------------------------------------------------
# 单位构造 / setup 结构辅助
# ---------------------------------------------------------------------------

## 字段与父类 start() 构造的单位完全一致；stats 缺省值由职业 point 数值补齐。
func _make_unit(
	unit_id: String,
	team: String,
	class_id: String,
	position: Vector2,
	stats: Dictionary,
	classes: Dictionary,
	probe
) -> Dictionary:
	var merged := _merged_stats(class_id, stats, classes)
	var body_size: Vector2 = _resolve_body_size({}, merged)
	var hurt: Dictionary = _resolve_hurt_fields({}, merged, body_size)
	var windup_ticks: int = _ticks_for_seconds(float(merged.get("windup", 0.0)))
	var backswing_ticks: int = _ticks_for_seconds(float(merged.get("backswing", 0.0)))
	var interval_ticks: int = _ticks_for_seconds(float(merged.get("attack_interval", 0.0)))
	if interval_ticks < windup_ticks + backswing_ticks:
		interval_ticks = windup_ticks + backswing_ticks
	if interval_ticks < 1:
		interval_ticks = 1
	var fixed_at := _terrain.is_fixed(position) if probe == null else bool(probe.is_fixed(position))
	var unit: Dictionary = merged.duplicate(true)
	unit.merge(
		{
			"id": unit_id,
			"team": team,
			"class_id": class_id,
			"position": position,
			"body_size": body_size,
			"hurt_shape": String(hurt["hurt_shape"]),
			"hurt_radius": float(hurt["hurt_radius"]),
			"hp": float(merged.get("hp", 0.0)),
			"max_hp": float(merged.get("hp", 0.0)),
			"range": float(merged.get("range", 0.0)),
			"damage": float(merged.get("damage", 0.0)),
			"attack_interval": float(merged.get("attack_interval", 0.0)),
			"windup": float(merged.get("windup", 0.0)),
			"backswing": float(merged.get("backswing", 0.0)),
			"move_speed": float(merged.get("move_speed", 0.0)),
			"projectile_speed": float(merged.get("projectile_speed", 0.0)),
			"aoe_radius": float(merged.get("aoe_radius", 0.0)),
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
			"fixed": fixed_at,
		},
		true
	)
	return unit


static func _merged_stats(class_id: String, stats: Dictionary, classes: Dictionary) -> Dictionary:
	var merged: Dictionary = {}
	var class_value = classes.get(class_id, null)
	if class_value is Dictionary:
		merged = (class_value as Dictionary).duplicate(true)
	for key in stats.keys():
		merged[key] = stats[key]
	return merged


## 敌人模板既接受 {class_id, stats:{...}} 形态，也接受"直接 point 数值"形态。
static func _template_entry(template_id: String, templates: Dictionary) -> Dictionary:
	var raw = templates.get(template_id, null)
	if raw is Dictionary:
		return raw as Dictionary
	return {}


static func _unit_stats(enemy: Dictionary, template: Dictionary) -> Dictionary:
	var raw_stats = enemy.get("stats", null)
	if raw_stats is Dictionary:
		return raw_stats as Dictionary
	var template_stats = template.get("stats", null)
	if template_stats is Dictionary:
		return template_stats as Dictionary
	var direct := template.duplicate(true)
	direct.erase("class_id")
	direct.erase("name")
	direct.erase("description")
	return direct


static func _enemy_class_id(enemy: Dictionary, template: Dictionary) -> String:
	if typeof(enemy.get("class_id", null)) == TYPE_STRING:
		return String(enemy["class_id"])
	if typeof(template.get("class_id", null)) == TYPE_STRING:
		return String(template["class_id"])
	return ""


static func _enemy_unit_id(enemy: Dictionary) -> String:
	if typeof(enemy.get("unit_id", null)) == TYPE_STRING and not String(enemy["unit_id"]).is_empty():
		return String(enemy["unit_id"])
	if typeof(enemy.get("id", null)) == TYPE_STRING and not String(enemy["id"]).is_empty():
		return String(enemy["id"])
	return ""


static func _enemy_cell(enemy: Dictionary) -> Vector2i:
	var raw_cell = enemy.get("cell", null)
	if raw_cell is Vector2i:
		return raw_cell as Vector2i
	if _is_cell_pair(raw_cell):
		var pair: Array = raw_cell as Array
		return Vector2i(int(pair[0]), int(pair[1]))
	var raw_position = enemy.get("position", null)
	if raw_position is Vector2:
		var position: Vector2 = raw_position as Vector2
		return Vector2i(int(floor(position.x)), int(floor(position.y)))
	return Vector2i(-1, -1)


static func _enemy_position(enemy: Dictionary) -> Vector2:
	var raw_position = enemy.get("position", null)
	if raw_position is Vector2:
		return raw_position as Vector2
	var cell := _enemy_cell(enemy)
	return Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)


static func _is_cell_pair(raw) -> bool:
	if not (raw is Array):
		return false
	var pair: Array = raw as Array
	if pair.size() != 2:
		return false
	return (
		(typeof(pair[0]) == TYPE_INT or typeof(pair[0]) == TYPE_FLOAT)
		and (typeof(pair[1]) == TYPE_INT or typeof(pair[1]) == TYPE_FLOAT)
	)


static func _default_budget(setup: Dictionary) -> int:
	var rules_value = setup.get("rules", null)
	if not (rules_value is Dictionary):
		return 7200
	var rules: Dictionary = rules_value as Dictionary
	if rules.has("total_ticks"):
		var raw = rules["total_ticks"]
		if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
			return maxi(1, int(raw))
	if rules.has("timeout"):
		var timeout_raw = rules["timeout"]
		if typeof(timeout_raw) == TYPE_INT or typeof(timeout_raw) == TYPE_FLOAT:
			return maxi(1, int(round(float(timeout_raw) / V2_STEP)))
	return 7200


static func _validate_map(map_data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var width_raw = map_data.get("width", null)
	var height_raw = map_data.get("height", null)
	if typeof(width_raw) != TYPE_INT or typeof(height_raw) != TYPE_INT:
		errors.append("setup.map 的 width/height 必须是整数")
		return errors
	var width := int(width_raw)
	var height := int(height_raw)
	if width <= 0 or height <= 0:
		errors.append("setup.map 的 width/height 必须为正整数")
		return errors
	var deployment_value = map_data.get("deployment", null)
	if not (deployment_value is Array):
		errors.append("setup.map.deployment 必须是字符串数组")
	else:
		var rows: Array = deployment_value as Array
		if rows.size() != height:
			errors.append("setup.map.deployment 行数与 height 不一致")
		for row_index in rows.size():
			if typeof(rows[row_index]) != TYPE_STRING:
				errors.append("setup.map.deployment 第 %d 行必须是字符串" % (row_index + 1))
				continue
			if String(rows[row_index]).length() != width:
				errors.append("setup.map.deployment 第 %d 行长度与 width 不一致" % (row_index + 1))
	if map_data.has("terrain"):
		var terrain_value = map_data["terrain"]
		if not (terrain_value is Array):
			errors.append("setup.map.terrain 必须是字符串数组")
		else:
			var terrain_rows: Array = terrain_value as Array
			if terrain_rows.size() != height:
				errors.append("setup.map.terrain 行数与 height 不一致")
			for row_index in terrain_rows.size():
				if typeof(terrain_rows[row_index]) != TYPE_STRING:
					errors.append("setup.map.terrain 第 %d 行必须是字符串" % (row_index + 1))
					continue
				if String(terrain_rows[row_index]).length() != width:
					errors.append("setup.map.terrain 第 %d 行长度与 width 不一致" % (row_index + 1))
	return errors


## 复用最新核心的职业校验（含 body_size 与近战/远程形态规则），只加标签。
static func _validate_unit_stats(
	class_id: String, stats: Dictionary, classes: Dictionary, label: String
) -> Array[String]:
	var errors: Array[String] = []
	var merged := _merged_stats(class_id, stats, classes)
	var body_value = merged.get("body_size", null)
	if not (body_value is Vector2):
		errors.append("%s 的属性缺少 body_size（Vector2）" % label)
		return errors
	var body: Vector2 = body_value as Vector2
	if not is_finite(body.x) or not is_finite(body.y) or body.x <= 0.0 or body.y <= 0.0:
		errors.append("%s 的 body_size 必须是正有限向量" % label)
		return errors
	var core_errors: Array[String] = CORE_CONFIG.validate_class_definition(class_id, merged)
	for raw_error in core_errors:
		errors.append("%s：%s" % [label, String(raw_error)])
	return errors


static func _empty_probe(unit_id: String) -> Dictionary:
	return {
		"unit_id": unit_id,
		"team": "",
		"target_id": "",
		"attackable": false,
		"in_range": false,
		"edge_distance": INF,
		"route": {"reachable": false, "distance": INF, "path": []},
		"reason": "no_target",
		"range": 0.0,
		"hurt_radius": 0.0,
		"position": Vector2.ZERO,
		"target_position": Vector2.ZERO,
		"path": [],
	}


func _unit_index(unit_id: String) -> int:
	for index in _units.size():
		if String(_units[index]["id"]) == unit_id:
			return index
	return -1


# ---------------------------------------------------------------------------
# 稳定自然键（"先数字后字符串"）：p2 在 p10 前；任何遍历/平局都不依赖字典顺序。
# ---------------------------------------------------------------------------

static func _natural_less(a: String, b: String) -> bool:
	if a == b:
		return false
	var parts_a := _natural_parts(a)
	var parts_b := _natural_parts(b)
	if int(parts_a[0]) != int(parts_b[0]):
		return int(parts_a[0]) < int(parts_b[0])
	if String(parts_a[1]) != String(parts_b[1]):
		return String(parts_a[1]) < String(parts_b[1])
	if String(parts_a[2]) != String(parts_b[2]):
		return String(parts_a[2]) < String(parts_b[2])
	return a < b


## [number:int, prefix:String, rest:String]；无数字段时 number = -1。
static func _natural_parts(unit_id: String) -> Array:
	var start := -1
	var length := unit_id.length()
	for index in length:
		var code := unit_id.unicode_at(index)
		if code >= 48 and code <= 57:
			start = index
			break
	if start < 0:
		return [-1, unit_id, ""]
	var end := start
	while end < length:
		var code := unit_id.unicode_at(end)
		if code < 48 or code > 57:
			break
		end += 1
	return [
		int(unit_id.substr(start, end - start)),
		unit_id.substr(0, start),
		unit_id.substr(end),
	]


## 逐元素比较复合键（数值按数值、字符串按字符串）；完全相等才看下一个元素。
static func _key_less(a: Array, b: Array) -> bool:
	for index in mini(a.size(), b.size()):
		var left = a[index]
		var right = b[index]
		if typeof(left) == TYPE_INT and typeof(right) == TYPE_INT:
			if int(left) != int(right):
				return int(left) < int(right)
		elif _is_number(left) and _is_number(right):
			if float(left) != float(right):
				return float(left) < float(right)
		else:
			var left_text := String(left)
			var right_text := String(right)
			if left_text != right_text:
				return left_text < right_text
	return a.size() < b.size()


static func _is_number(raw) -> bool:
	return typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT
