extends RefCounted

## Every-tick targeting experiment v1; frozen distance-v4 geometry unchanged.
##
## This file is an isolated copy of scripts/battle_core/battle_sim.gd adapted to the
## point-circle contract. Timing, phases, projectile behaviour, seeded ties, events and
## finish rules are intentionally unchanged. body_size is DISPLAY-only; every unit
## moves and is targeted as a mathematical center point plus a hurt shape:
##
##   * movement collision/clearance: the center point only; the single ZERO body
##     navigation profile is prewarmed at start and display extents never block
##   * attack range: center of attacker -> target hurt shape (shared helper):
##     circle = range + target hurt_radius, rect = rounded-rect goal / range
##     (the attacker's own body is never added and stored ranges are unchanged)
##   * AOE: blast circle intersects each enemy target hurt circle or rect
##   * arrows home to the locked living target, pass other units and hit at the
##     earliest swept contact with that target's hurt shape
##   * melee and ranged attacks ignore terrain LOS; terrain only blocks movement
##   * fixed units come from map 'F' cells and must be mage/archer (validated at start)
##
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

const BATTLE_CONFIG := preload("res://scripts/battle_core/point_circle/config.gd")
const Terrain := preload("res://scripts/battle_core/point_circle/terrain.gd")
## Root-owned shared hurt geometry: shape/radius/edge/attack/AOE/swept contact.
## Nothing here may inflate movement clearance with a hurt shape.
const Hurt := preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")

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

## 方案2：帧内索敌阶段中“选中目标是否可攻击”的显式传递值。
## 只有明确已知（0/1）才会跳过重复判定；默认 -1 未知，一律回退原 _unit_can_attack。
## 本轮 _update_targets_and_movement 实际只传 KNOWN_ATTACK_FALSE。
const KNOWN_ATTACK_UNKNOWN := -1
const KNOWN_ATTACK_FALSE := 0
const KNOWN_ATTACK_TRUE := 1


var _status := "idle"
var _result := ""
## `draw` 有两种，必须分开：
## - "timeout"：时间到了还没分出胜负（输出不够）；
## - "wipe"：双方在同一刻全灭（同归于尽）。
## 远征把后者当成"用命换下来的胜利"，所以内核必须把原因带出去，
## 否则外层只能把两种和局一起判负。
var _draw_reason := ""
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

## 地形/寻路查询器（S2 接口）。_map 提交后由 _reset_terrain() 重建。
var _source_cells_enabled := true
var _source_blocker_enabled := true
var _source_cell_divisions := 1

# Expedition requests projectile origins, impact directions, and per-blast damage
# recipients. Deterministic replays keep the standard snapshot and event format.
var include_impact_directions := false
## Official expedition exposes the committed windup so sprites can reach their contact pose on release.
var sync_attack_poses := false
const CONTACT_WINDUP := 8.0 / 60.0
var impact_bosses: Dictionary = {}
var include_audio_release_ticks := false

func configure_source_visibility(cells: bool, blocker: bool, divisions: int = 1) -> void:
	_source_cells_enabled = cells
	_source_blocker_enabled = blocker
	_source_cell_divisions = clampi(divisions, 1, 4)
	_terrain.configure_source_visibility(cells, blocker, _source_cell_divisions)

var _terrain = Terrain.new()
var _terrain_map: Dictionary = {}
var _terrain_ready := false

## 行走路径缓存：墙图下避免每个移动帧重建全图路径。
## 失效条件：换敌、目标换格/位移超过容差、目标不可再攻击且已到旧路径终点、
## 单位已不在缓存折线上（复活/传送）、或经过固定短周期。
const ROUTE_TARGET_MOVE := 0.25
const ROUTE_PATH_EPS := 1e-4
var _target_bound_stats: Dictionary = {"selections": 0, "prefetches": 0, "enemy_lower_prunes": 0, "bounded_queries": 0}
var _route_cache: Dictionary = {}
var _point_route_cache: Dictionary = {}

## 可选的整波红方救援。未显式开启时，既有战斗事件与数值逐帧不变。
var _rescue_red := false
var _rescue_fraction := 0.30
var _rescue_used := false

## 方案2 帧内索敌阶段（stage）：只读几何快照，数组下标与 _units 一一对应。
## 生命周期严格限制在 _update_targets_and_movement：_begin_stage() 之后、提交任何
## position 之前必须 _close_stage()；start() 与地形 reset 也会清理。
## 这些字段不进入 snapshot、不发布事件，也不改变任何 public Terrain 接口。
var _stage_active := false
var _stage_position: Array[Vector2] = []
var _stage_is_circle: Array[bool] = []
var _stage_radius: Array[float] = []
var _stage_half: Array[Vector2] = []
var _stage_reach: Array[float] = []
var _stage_has_position: Array[bool] = []
var _stage_finite: Array[bool] = []
var _stage_selected_attackable := false
## 独立 stage 诊断计数：不修改 _target_bound_stats，不进入 snapshot/事件。
var _stage_builds := 0
var _stage_attack_pairs := 0
var _stage_edge_pairs := 0
var _stage_selected_results := 0
var _stage_known_skips := 0
var _stage_fallbacks := 0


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
		errors.append_array(
			BATTLE_CONFIG.validate_deployment(map, placements, int(parsed["max_units"]), resolved_classes)
		)
	errors.append_array(_validate_placements(map, placements, resolved_classes))

	if not errors.is_empty():
		return errors

	# 校验全部通过后才构建并替换状态，保证要么全成功要么保持原状态。
	# 出生地形查询用临时实例，避免在提交前改写正在运行的 _terrain。
	var start_terrain = Terrain.new()
	start_terrain.configure(map)
	var built_units: Array = []
	for raw in placements:
		var placement: Dictionary = raw
		var class_id := String(placement["class_id"])
		var definition: Dictionary = resolved_classes[class_id]
		# [PvE 扩展] 单单位数值覆盖：definitions 以职业为键，同职业的敌我单位会共用一套
		# 数值，PvE 关卡就没法让"同一职业的敌人"比玩家强或弱。这里允许 placement 自带的
		# definition 覆盖职业数值——只覆盖数值字段，攻击形态仍然由 class_id 决定。
		# 缺省不传时行为与改动前一模一样（纯加法，不影响任何既有调用与 PvP 用例）。
		# 与旧核心 battle_sim.gd 的同名扩展逐字一致；待上游内核接收后即可删除。
		if placement.get("definition") is Dictionary:
			definition = definition.duplicate(true).merged(placement["definition"], true)
		var windup_ticks := _ticks_for_seconds(float(definition["windup"]))
		if sync_attack_poses and windup_ticks == 0 and class_id in ["tank", "warrior"]:
			windup_ticks = _ticks_for_seconds(CONTACT_WINDUP)
		var backswing_ticks := _ticks_for_seconds(float(definition["backswing"]))
		var interval_ticks := _ticks_for_seconds(float(definition["attack_interval"]))
		if interval_ticks < windup_ticks + backswing_ticks:
			interval_ticks = windup_ticks + backswing_ticks
		if interval_ticks < 1:
			interval_ticks = 1
		var start_position: Vector2 = placement["position"]
		var body_size: Vector2 = _resolve_body_size(placement, definition)
		var hurt_fields := _resolve_hurt_fields(placement, definition, body_size)
		# [PvE 扩展] 开局带伤：波次之间不回血时，远征要把上一波剩下的血量带进来。
		# 只影响开局 hp，max_hp 仍是满血值 —— 血条才会显示"半血开局"而不是"满血"。
		# 缺省不传时 start_hp == max_hp，行为与改动前一模一样（纯加法）。
		var max_hp := float(definition["hp"])
		var start_hp := clampf(float(definition.get("start_hp", max_hp)), 0.0, max_hp)
		built_units.append({
			"id": String(placement["id"]),
			"team": String(placement["team"]),
			"class_id": class_id,
			"position": start_position,
			"body_size": body_size,
			"hurt_shape": String(hurt_fields["hurt_shape"]),
			"hurt_radius": float(hurt_fields["hurt_radius"]),
			"fixed": start_terrain.is_fixed(start_position),
			"hp": start_hp,
			"max_hp": max_hp,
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
	# 新对局不继承上一局残留的帧内 stage；reset 内部也会再清理一次。
	_close_stage()
	# _reset_terrain() prewarms the single point navigation profile, so the first
	# simulated step never builds a graph lazily.
	_reset_terrain()
	_classes = resolved_classes.duplicate(true)
	_deadline_tick = int(parsed["deadline_tick"])
	_retarget_ticks = int(parsed["retarget_ticks"])
	_random_seed = int(parsed["random_seed"])
	_target_epsilon = float(parsed["target_epsilon"])
	_rescue_red = bool(parsed["rescue_red"])
	_rescue_fraction = float(parsed["rescue_fraction"])
	_rescue_used = false
	_route_cache.clear()
	_point_route_cache.clear()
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
	_draw_reason = ""
	var no_errors: Array[String] = []
	return no_errors


## 精确推进一个固定模拟步；未开始或已结束时不改变任何状态。
func step() -> void:
	if _status != "running":
		return
	_ensure_terrain()
	var tick := _tick
	_simulate_tick(tick)
	_tick = tick + 1
	_time = float(_tick) * STEP


## _map 更新后重建地形查询器。
func _reset_terrain() -> void:
	_terrain = Terrain.new()
	_terrain.configure_source_visibility(_source_cells_enabled, _source_blocker_enabled, _source_cell_divisions)
	_terrain.configure(_map)
	_terrain_map = _map
	_terrain_ready = true
	# 地图重建后旧路径一定失效。
	_route_cache.clear()
	_point_route_cache.clear()
	# 地形/地图 reset 时任何 stage 都已不可信，必须关闭。
	_close_stage()
	_target_bound_stats = {"selections": 0, "prefetches": 0, "enemy_lower_prunes": 0, "bounded_queries": 0}
	_stage_builds = 0
	_stage_attack_pairs = 0
	_stage_edge_pairs = 0
	_stage_selected_results = 0
	_stage_known_skips = 0
	_stage_fallbacks = 0
	# Point navigation has exactly one body profile. Display extents never enter
	# movement clearance, so warm ZERO here and keep lazy graph builds at zero.
	_prepare_navigation()


## Terrain 同步预处理：移动一律是数学中心点，只预热 ZERO 点图。
func _prepare_navigation() -> void:
	if _terrain != null and _terrain.has_method("prepare_navigation"):
		_terrain.prepare_navigation([Vector2.ZERO])


func _ensure_terrain() -> void:
	if _terrain_ready and is_same(_terrain_map, _map):
		return
	_reset_terrain()


func windup_ids() -> Array[String]:
	var ids: Array[String] = []
	if sync_attack_poses:
		for unit in _units:
			if unit.phase == "windup":
				ids.append(String(unit.id))
	return ids


## 分离的深拷贝快照；调用方可随意修改返回值。
func snapshot() -> Dictionary:
	var units_out: Array = []
	for unit in _units:
		var unit_position: Vector2 = unit["position"]
		var unit_body_size: Vector2 = unit["body_size"]
		units_out.append({
			"id": String(unit["id"]),
			"team": String(unit["team"]),
			"class_id": String(unit["class_id"]),
			"position": unit_position,
			"body_size": unit_body_size,
			"hurt_shape": String(unit.get("hurt_shape", "circle")),
			"hurt_radius": float(unit.get("hurt_radius", 0.0)),
			"hp": float(unit["hp"]),
			"max_hp": float(unit["max_hp"]),
			"range": float(unit["range"]),
			"fixed": bool(unit.get("fixed", false)),
			"target_id": String(unit["target_id"]),
			"phase": String(unit["phase"])
		})
		if unit.has("release_index"):
			units_out.back()["release_index"] = unit.release_index
		if sync_attack_poses and unit.phase == "windup":
			var remaining := int(unit.release_tick) - maxi(0, _tick - 1)
			units_out.back()["windup_progress"] = clampf(1.0 - float(remaining) / maxi(1, int(unit.windup_ticks)), 0.0, 1.0)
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
		if projectile.has("launch_position"):
			projectiles_out.back()["launch_position"]=projectile.launch_position
			projectiles_out.back()["source_id"]=projectile.source_id
			projectiles_out.back()["release_index"] = projectile.release_index
	return {
		"random_seed": _random_seed,
		"target_epsilon": _target_epsilon,
		"tick": _tick,
		"time": _time,
		"status": _status,
		"result": _result,
		"draw_reason": _draw_reason,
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


## "" / "timeout" / "wipe"。只有 `result` 是 "draw" 时有意义。
func get_draw_reason() -> String:
	return _draw_reason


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
		_finish(tick, "draw", "timeout")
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
## 索敌 B：先取当前可攻击者（到目标受击形状边缘最近），否则取“到任一合法攻击位
## 最短路程”的敌人；不可达剔除。固定单位只取当前射程内者，否则原地等待。
func _update_targets_and_movement(tick: int) -> void:
	_ensure_terrain()
	_terrain.begin_query_batch()
	# 方案2：本阶段所有决策读同一帧初几何。stage 只读，且只在本函数内有效。
	_begin_stage()
	var next_positions: Dictionary = {}
	var _signatures: Dictionary = {}
	for unit_index in _units.size():
		var unit: Dictionary = _units[unit_index]
		if float(unit["hp"]) <= 0.0:
			continue
		var phase := String(unit["phase"])
		if phase == "windup" or phase == "backswing":
			continue
		# Experiment: every simulation tick reselects for all living units that
		# are not in windup/backswing. The phase gate above preserves attacks.
		# Keep _retarget_ticks unchanged: movement route cache TTL is independent.
		unit["target_id"] = _select_enemy_id(unit, unit_index)
		unit["retarget_tick"] = tick + 1
		var target = _live_target(unit)
		if target == null:
			unit["phase"] = "idle"
			continue
		# 方案2：选择结果同步给出“选中目标当前是否可攻击”，不再重算 _unit_can_attack。
		var selected_attackable := _stage_selected_attackable
		_stage_selected_results += 1
		if selected_attackable:
			unit["phase"] = "cooldown"
			continue
		if _unit_is_fixed(unit) or float(unit["move_speed"]) <= 0.0:
			# 固定驻点/不可移动单位不会挪位；等到目标进入当前攻击范围再开火。
			unit["phase"] = "idle"
			continue
		unit["phase"] = "moving"
		# 选中结果已知为 false；同一帧初几何下 stuck/route-end 分支可跳过重复判定。
		next_positions[String(unit["id"])] = _position_toward(unit, target, KNOWN_ATTACK_FALSE)
	# 任何 position 提交前关闭 stage：之后的 _begin_windups 等必须读新位置。
	_close_stage()
	for unit_id in next_positions:
		_units_by_id[unit_id]["position"] = next_positions[unit_id]


## 建立本帧只读几何 stage：每个单位只解析一次 shape/radius/half/range。
## INVARIANT：stage 生命周期内 _units 的 position/hurt_shape/hurt_radius/body_size/range
## 均不变（本阶段只改 target_id/phase，位置统一在 _close_stage() 之后提交）。
## 若该不变式被破坏，stage 会读到旧几何；因此 close 必须发生在任何 position 提交之前。
func _begin_stage() -> void:
	_close_stage()
	var count := _units.size()
	_stage_position.resize(count)
	_stage_is_circle.resize(count)
	_stage_radius.resize(count)
	_stage_half.resize(count)
	_stage_reach.resize(count)
	_stage_has_position.resize(count)
	_stage_finite.resize(count)
	for index in count:
		var unit: Dictionary = _units[index]
		var raw_position = unit.get("position", null)
		var position := Vector2.ZERO
		var has_position := typeof(raw_position) == TYPE_VECTOR2
		var finite := false
		if has_position:
			position = raw_position
			finite = Hurt._finite(position)
		_stage_position[index] = position
		_stage_has_position[index] = has_position
		_stage_finite[index] = finite
		_stage_is_circle[index] = Hurt.shape_of(unit) == "circle"
		_stage_radius[index] = Hurt.radius_of(unit)
		_stage_half[index] = Hurt.half_of(unit)
		_stage_reach[index] = maxf(float(unit.get("range", 0.0)), 0.0)
	_stage_active = true
	_stage_builds += 1


## 关闭并清空 stage。每帧位置提交前调用；start()/地形 reset 也会调用。
func _close_stage() -> void:
	_stage_active = false
	_stage_selected_attackable = false
	_stage_position.clear()
	_stage_is_circle.clear()
	_stage_radius.clear()
	_stage_half.clear()
	_stage_reach.clear()
	_stage_has_position.clear()
	_stage_finite.clear()


## stage 内 pair 攻击判定：严格复刻 Hurt.can_attack 的 float 运算顺序，
## 但 shape/radius/half/range 用帧初快照；HP 仍读原字典，保持原校验。
## 矩形距离直接复用 Hurt._box_distance_sq，避免复制/漂移原数学式。
## stage 不可用时逐 pair 回退原 _unit_can_attack（独立调用语义不变）。
func _stage_or_unit_can_attack(unit: Dictionary, unit_index: int, other: Dictionary, other_index: int) -> bool:
	if _stage_active and unit_index >= 0 and other_index >= 0:
		_stage_attack_pairs += 1
		if float(unit.get("hp", 0.0)) <= 0.0 or float(other.get("hp", 0.0)) <= 0.0:
			return false
		if not _stage_finite[unit_index] or not _stage_finite[other_index]:
			return false
		var first: Vector2 = _stage_position[unit_index]
		var second: Vector2 = _stage_position[other_index]
		var is_circle: bool = _stage_is_circle[other_index]
		var reach := _stage_reach[unit_index]
		if is_circle:
			reach += _stage_radius[other_index]
		reach += Hurt.EPS
		if is_circle:
			return first.distance_squared_to(second) <= reach * reach
		return Hurt._box_distance_sq(first, second, _stage_half[other_index]) <= reach * reach
	_stage_fallbacks += 1
	return _unit_can_attack(unit, other)


## stage 内 edge 距离：与 Hurt.edge_distance 同序（圆用 distance_to/减法/maxf，
## 矩形用 _box_distance_sq + sqrt）。位置 typeof 校验与原 _edge_distance 一致，
## 但不额外做 is_finite 过滤，避免改变原 NaN/INF 行为。
func _stage_or_edge_distance(unit: Dictionary, unit_index: int, other: Dictionary, other_index: int) -> float:
	if _stage_active and unit_index >= 0 and other_index >= 0:
		_stage_edge_pairs += 1
		if not _stage_has_position[unit_index] or not _stage_has_position[other_index]:
			return INF
		var point: Vector2 = _stage_position[unit_index]
		var center: Vector2 = _stage_position[other_index]
		if _stage_is_circle[other_index]:
			return maxf(0.0, point.distance_to(center) - _stage_radius[other_index])
		return sqrt(Hurt._box_distance_sq(point, center, _stage_half[other_index]))
	_stage_fallbacks += 1
	return _edge_distance(unit, other)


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
		if not _unit_can_attack(unit, target):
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
		if _attack_kind(unit) == "melee" and not _melee_line_clear(unit, target):
			# point-circle-battle-v1: terrain only blocks movement, so this branch is never
			# taken; the explicit hook keeps the old promise/cancel structure intact.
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
	if sync_attack_poses or (include_impact_directions and kind != "melee"):
		unit["release_index"] = int(unit.get("release_index", 0)) + 1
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
			"kind": kind,
			"release_tick": tick
		})
		var impact := _emit_contact(tick, {
			"source_id": source_id,
			"target_id": target_id,
			"position": target_position,
			"kind": kind,
			"aoe_radius": 0.0
		}, target_position-origin, int(unit.get("release_index", 0)), tick)
		if include_impact_directions:
			pending_damage.back()["impact"] = impact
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
		if include_impact_directions:
			_projectiles.back()["launch_position"]=origin
			_projectiles.back()["release_index"] = unit.release_index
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
				# Homing to the locked living target only; other units are passed.
				# Test the swept segment against that target's hurt shape and apply
				# the hit at the earliest contact, so a fast arrow cannot tunnel.
				var target_position: Vector2 = target["position"]
				var delta := target_position - from
				var distance := delta.length()
				var step_target := target_position
				if distance > travel:
					step_target = from + (delta / distance) * travel
				var fraction := Hurt.swept_hit_fraction(from, step_target, target)
				if not is_finite(fraction) and distance > travel + EPSILON:
					if distance > EPSILON:
						projectile["position"] = step_target
				else:
					var contact := target_position
					if is_finite(fraction):
						contact = from.lerp(step_target, fraction)
					projectile["position"] = contact
					pending_damage.append({
						"source_id": String(projectile["source_id"]),
						"target_id": String(target["id"]),
						"amount": float(projectile["damage"]),
						"position": contact,
						"kind": kind,
						"release_tick": int(projectile.get("spawn_tick", -1))
					})
					var impact := _emit_contact(tick, {
						"source_id": String(projectile["source_id"]),
						"target_id": String(target["id"]),
						"position": contact,
						"kind": kind,
						"aoe_radius": 0.0
					}, delta, int(projectile.get("release_index", 0)), int(projectile.get("spawn_tick", -1)))
					if include_impact_directions:
						impact["projectile_id"] = projectile.id
						pending_damage.back()["impact"] = impact
					settled = true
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


## 法师火球：落点固定（不因途经受击圆提前爆炸），圆形 AOE 只伤害敌方；
## 范围圆与目标受击圆/矩形相交即命中，边界含相切。
func _explode(projectile: Dictionary, center: Vector2, tick: int, pending_damage: Array) -> void:
	var aoe_radius := float(projectile["aoe_radius"])
	var impact := {
		"source_id": String(projectile["source_id"]),
		"target_id": "",
		"position": center,
		"kind": "fireball",
		"aoe_radius": aoe_radius
	}
	# The event and its pending damage entries share this list until the tick ends.
	# Only applied damage can add a recipient, including when two blasts land together.
	if include_audio_release_ticks and projectile.has("spawn_tick"):
		impact["release_tick"] = projectile.spawn_tick
	if include_impact_directions:
		impact["recipients"] = []
		impact["heavy_recipients"] = []
		impact["projectile_id"] = projectile.id
		if projectile.has("release_index"):
			impact["release_index"] = projectile.release_index
	var impact_event := _emit(tick, "hit", impact)
	for unit in _units:
		if float(unit["hp"]) <= 0.0:
			continue
		if String(unit["team"]) == String(projectile["team"]):
			continue
		var unit_position: Vector2 = unit["position"]
		if Hurt.area_hits(center, aoe_radius, unit):
			var damage := {
				"source_id": String(projectile["source_id"]),
				"target_id": String(unit["id"]),
				"amount": float(projectile["damage"]),
				"position": unit_position,
				"kind": "fireball"
			}
			if include_impact_directions:
				damage["recipients"] = impact.recipients
				damage["impact"] = impact_event
			pending_damage.append(damage)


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
		if entry.has("impact") and amount > 0.0:
			var impact: Dictionary = entry.impact
			var threshold := 0.055 if impact_bosses.has(entry.target_id) else 0.24
			var weight := amount / (maxf(1.0, float(target.max_hp)) * threshold)
			impact["weight"] = maxf(float(impact.get("weight", 0.0)), weight)
			if float(target.hp) <= 0.0 or weight >= 1.0:
				impact["heavy"] = true
				if impact.has("heavy_recipients"):
					impact.heavy_recipients.append(String(entry.target_id))
		if entry.has("recipients") and amount > 0.0:
			entry.recipients.append(String(entry.target_id))
		var damage_event := {
			"source_id": String(entry["source_id"]),
			"target_id": String(entry["target_id"]),
			"amount": amount,
			"position": entry["position"],
			"kind": String(entry["kind"])
		}
		if include_audio_release_ticks and entry.has("release_tick"):
			damage_event["release_tick"] = entry.release_tick
		_emit(tick, "damage", damage_event)
	for unit in _units:
		if float(unit["hp"]) > 0.0:
			continue
		if bool(unit["dead"]):
			continue
		if _rescue_red and not _rescue_used and String(unit["team"]) == TEAM_RED:
			_rescue_used = true
			unit["hp"] = maxf(1.0, float(unit["max_hp"]) * _rescue_fraction)
			unit["dead"] = false
			unit["phase"] = "idle"
			unit["target_id"] = ""
			_route_cache.erase(String(unit["id"]))
			_point_route_cache.erase(String(unit["id"]))
			_emit(tick, "revive", {
				"unit_id": String(unit["id"]), "team": TEAM_RED,
				"class_id": String(unit["class_id"]), "position": unit["position"],
				"hp": float(unit["hp"]), "fraction": _rescue_fraction,
			})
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
		# 双方都没活人了：同归于尽。和"时间到了还没打完"是两件事，
		# 外层要区别对待（远征把这一种判成惨胜），所以原因得带出去。
		_finish(tick, "draw", "wipe")


func _finish(tick: int, outcome: String, draw_reason := "") -> void:
	if _status == "finished":
		return
	_status = "finished"
	_result = outcome
	if outcome == "draw":
		_draw_reason = draw_reason if not draw_reason.is_empty() else "timeout"
	_emit(tick, "result", {"result": outcome, "draw_reason": _draw_reason})


## 纯移动意图：只返回下一位置，不修改任何单位。
## 实际推进交给 Terrain.advance：中心点墙碰撞、不可斜切与地图边界。
## known_attackable：-1 未知（默认，独立调用走原判定）/ 0 已知不可攻击 / 1 已知可攻击。
## 只有同帧、位置尚未提交时调用方才可传已知值；调用方本轮只传 KNOWN_ATTACK_FALSE。
func _position_toward(unit: Dictionary, target: Dictionary, known_attackable: int = KNOWN_ATTACK_UNKNOWN) -> Vector2:
	var position: Vector2 = unit["position"]
	var move_speed := float(unit["move_speed"])
	if move_speed <= 0.0:
		return position
	var route := _movement_route(unit, target, known_attackable)
	if not bool(route.get("reachable", false)):
		return position
	var path: Array = route.get("path", [])
	if path.is_empty():
		return position
	var travel := move_speed * STEP
	var next_position := _advance_along_path(position, path, travel)
	if _route_end_reached(position, path) and not _known_can_attack(unit, target, known_attackable):
		# 旧路径终点已到但目标已离开可攻击范围：立即作废缓存并重算一次
		# （本帧最多两次寻路，不是每帧全图搜）。
		_route_cache.erase(String(unit["id"]))
		var fresh := _movement_route(unit, target, known_attackable)
		if bool(fresh.get("reachable", false)):
			var fresh_path: Array = fresh.get("path", [])
			if not fresh_path.is_empty():
				next_position = _advance_along_path(position, fresh_path, travel)
	return next_position


## 取本次移动要沿用的路径：命中缓存则复用，否则查询 Terrain 并写入缓存。
## known_attackable：同 _position_toward；默认未知，独立调用仍走原 _unit_can_attack。
func _movement_route(unit: Dictionary, target: Dictionary, known_attackable: int = KNOWN_ATTACK_UNKNOWN) -> Dictionary:
	var unit_id := String(unit["id"])
	var position: Vector2 = unit["position"]
	var target_position: Vector2 = target["position"]
	var target_cell := _cell_of_position(target_position)
	var cached = _route_cache.get(unit_id, null)
	if cached != null:
		var same_target := String(cached.get("target_id", "")) == String(target["id"])
		var same_cell := Vector2i(cached.get("target_cell", Vector2i(-1, -1))) == target_cell
		var fresh_enough := _tick - int(cached.get("tick", -1000000)) < _route_refresh_ticks()
		var cached_target_position: Vector2 = cached.get("target_position", Vector2.ZERO)
		var target_still := cached_target_position.distance_to(target_position) <= ROUTE_TARGET_MOVE
		var on_route := _point_on_route(position, cached.get("source", position), cached.get("path", []))
		var stuck := false
		if bool(cached.get("reachable", false)):
			var cached_path: Array = cached.get("path", [])
			if not cached_path.is_empty() and _route_end_reached(position, cached_path) and not _known_can_attack(unit, target, known_attackable):
				stuck = true
		if same_target and same_cell and fresh_enough and target_still and on_route and not stuck:
			return cached
	var route := _route_to_attack(unit, target)
	var path: Array = route.get("path", [])
	var entry := {
		"reachable": bool(route.get("reachable", false)),
		"distance": float(route.get("distance", INF)),
		"path": path,
		"target_id": String(target["id"]),
		"target_position": target_position,
		"target_cell": target_cell,
		"source": position,
		"tick": _tick
	}
	# 单点路径＝直线可达（无绕墙），每帧重算最便宜且无滞后；只有需要绕行的折线
	# 才值得缓存，那里才是每帧重建全图路径的成本所在。
	if path.size() >= 2:
		_route_cache[unit_id] = entry
	else:
		_route_cache.erase(unit_id)
	return entry


## 固定短周期（复用换敌节奏）后强制刷新，避免目标在格内缓慢移动造成长期滞后。
func _route_refresh_ticks() -> int:
	return maxi(2, _retarget_ticks)


func _route_end_reached(position: Vector2, path: Array) -> bool:
	if path.is_empty():
		return false
	var last = path[path.size() - 1]
	if typeof(last) != TYPE_VECTOR2:
		return false
	var end_point: Vector2 = last
	return position.distance_to(end_point) <= EPSILON_POS


## 位置是否仍在缓存折线上（复活/传送后缓存必须失效）。
func _point_on_route(position: Vector2, source: Vector2, path: Array) -> bool:
	if path.is_empty():
		return position.distance_to(source) <= ROUTE_PATH_EPS
	var anchor := source
	for point in path:
		if typeof(point) != TYPE_VECTOR2:
			return false
		var segment_end: Vector2 = point
		if _distance_to_segment(position, anchor, segment_end) <= ROUTE_PATH_EPS:
			return true
		anchor = segment_end
	return false


func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var delta := b - a
	var length_sq := delta.length_squared()
	if length_sq <= EPSILON * EPSILON:
		return point.distance_to(a)
	var t := clampf((point - a).dot(delta) / length_sq, 0.0, 1.0)
	return point.distance_to(a + delta * t)


func _cell_of_position(position: Vector2) -> Vector2i:
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


## 沿寻路结果推进一帧（距离为世界单位）；返回新位置，不修改单位。
## 路径数组保持只读：Terrain.advance 会自行跳过已经走过的折点，可安全复用缓存折线。
func _advance_along_path(position: Vector2, path: Array, distance: float) -> Vector2:
	if path.is_empty() or distance <= 0.0:
		return position
	var next_position: Vector2 = _terrain.advance(position, path, distance)
	if not is_finite(next_position.x) or not is_finite(next_position.y):
		return position
	return _clamp_position(next_position)


## 朝固定点走一帧（沿合法路径），返回新位置，不修改 unit。
func _position_toward_point(unit: Dictionary, destination: Vector2) -> Vector2:
	var position: Vector2 = unit["position"]
	if _unit_is_fixed(unit) or float(unit.get("move_speed", 0.0)) <= 0.0:
		return position
	if not is_finite(destination.x) or not is_finite(destination.y):
		return position
	_ensure_terrain()
	if position.distance_to(destination) <= EPSILON_POS:
		return destination
	var route := _point_route(unit, destination)
	if not bool(route.get("reachable", false)):
		return position
	var path: Array = route.get("path", [])
	if path.is_empty():
		return position
	return _advance_along_path(position, path, float(unit["move_speed"]) * STEP)


## 固定终点的返位路径缓存。
func _point_route(unit: Dictionary, destination: Vector2) -> Dictionary:
	var unit_id := String(unit["id"])
	var position: Vector2 = unit["position"]
	var cached = _point_route_cache.get(unit_id, null)
	if cached != null:
		var cached_destination: Vector2 = cached.get("destination", Vector2.ZERO)
		var same_destination := cached_destination.distance_to(destination) <= EPSILON_POS
		var fresh_enough := _tick - int(cached.get("tick", -1000000)) < _route_refresh_ticks()
		var on_route := _point_on_route(position, cached.get("source", position), cached.get("path", []))
		if same_destination and fresh_enough and on_route:
			return cached
	var route = _terrain.route_to_point(unit, destination)
	var reachable := typeof(route) == TYPE_DICTIONARY and bool(route.get("reachable", false))
	var distance := INF
	var path: Array = []
	if typeof(route) == TYPE_DICTIONARY:
		distance = float(route.get("distance", INF))
		path = route.get("path", [])
	var entry := {
		"reachable": reachable,
		"distance": distance,
		"path": path,
		"destination": destination,
		"source": position,
		"tick": _tick
	}
	_point_route_cache[unit_id] = entry
	return entry


## 数学中心点在地图 [0,width]x[0,height] 内夹紧；贴边合法，显示尺寸不参与。
func _clamp_position(position: Vector2) -> Vector2:
	var width := float(_map.get("width", 0))
	var height := float(_map.get("height", 0))
	if width <= 0.0 or height <= 0.0:
		return position
	return Vector2(clampf(position.x, 0.0, width), clampf(position.y, 0.0, height))


## 索敌等距比较用的“边缘距离”：攻击者中心到目标受击形状（圆/矩形）边缘。
## 与共享 hurt_geometry.attack_reach 同一几何，自身身体不加入；重叠时为 0。
func _edge_distance(first: Dictionary, second: Dictionary) -> float:
	var first_position = first.get("position", null)
	var second_position = second.get("position", null)
	if typeof(first_position) != TYPE_VECTOR2 or typeof(second_position) != TYPE_VECTOR2:
		return INF
	return Hurt.edge_distance(first_position, second)


## 攻击许可：与 Terrain 求解共用 hurt_geometry 的有效射程——圆目标为
## range + 目标受击半径，矩形目标为 range 对圆角矩形（攻击者身体不加入）。
func _unit_can_attack(unit: Dictionary, target: Dictionary) -> bool:
	if float(unit.get("hp", 0.0)) <= 0.0 or float(target.get("hp", 0.0)) <= 0.0:
		return false
	return Hurt.can_attack(unit, target)


## 同帧选择结果：0 已知不可攻击，1 已知可攻击，其它（默认 -1）未知。
## 未知一律回退原 _unit_can_attack，保证阶段外/独立调用语义不变。
## 已知值只允许在“同一帧初位置、位置尚未提交”的窗口内传入。
func _known_can_attack(unit: Dictionary, target: Dictionary, known_attackable: int) -> bool:
	if known_attackable == KNOWN_ATTACK_FALSE:
		_stage_known_skips += 1
		return false
	if known_attackable == KNOWN_ATTACK_TRUE:
		_stage_known_skips += 1
		return true
	return _unit_can_attack(unit, target)


## point-circle-battle-v1: terrain only blocks movement. Both melee and ranged attacks
## ignore terrain LOS, so this hook always permits the release. It is kept explicit
## so the old circle-era wall check is not accidentally reintroduced.
func _melee_line_clear(_unit: Dictionary, _target: Dictionary) -> bool:
	return true


func _unit_is_fixed(unit: Dictionary) -> bool:
	return bool(unit.get("fixed", false))


## 存活敌人 ID 集合签名（排序后拼接）：数量相同但换 ID（同波重新生成）也能触发重选。
func _live_enemy_signature(team: String) -> String:
	var ids: Array[String] = []
	for other in _units:
		if float(other["hp"]) <= 0.0 or String(other["team"]) == team:
			continue
		ids.append(String(other["id"]))
	ids.sort()
	return "|".join(ids)


## 僵局 hook：任一存活敌人现在可攻击，或本单位可移动到合法攻击位。
func _unit_has_future_action(unit: Dictionary) -> bool:
	if float(unit.get("hp", 0.0)) <= 0.0:
		return false
	_ensure_terrain()
	var can_move := not _unit_is_fixed(unit) and float(unit.get("move_speed", 0.0)) > 0.0
	for other in _units:
		if float(other["hp"]) <= 0.0 or String(other["team"]) == String(unit["team"]):
			continue
		if _unit_can_attack(unit, other):
			return true
		if can_move:
			var route := _route_to_attack(unit, other)
			if bool(route.get("reachable", false)):
				return true
	return false


func _route_to_attack(unit: Dictionary, target: Dictionary) -> Dictionary:
	_ensure_terrain()
	var route = _terrain.route_to_attack(unit, target)
	if typeof(route) != TYPE_DICTIONARY:
		return {"reachable": false, "distance": INF, "path": []}
	return route


## 索敌比较只求距离，不为未选中的敌人构造移动路径。
## 不可达返回 INF；实际移动仍通过 _movement_route -> _route_to_attack。
func _distance_to_attack(unit: Dictionary, target: Dictionary) -> float:
	_ensure_terrain()
	return _terrain.distance_to_attack(unit, target)


func get_targeting_stats() -> Dictionary:
	return _target_bound_stats.duplicate(true)


## 独立的阶段2诊断（不修改 targeting/navigation 计数，不进入 snapshot/事件）。
## fallbacks：stage 不可用而逐 pair 回退原 Hurt 路径的次数；
## known_skips：因同帧选择结果已知而省掉的原 can_attack 判定次数。
func get_stage_stats() -> Dictionary:
	return {
		"stages": _stage_builds,
		"attack_pairs": _stage_attack_pairs,
		"edge_pairs": _stage_edge_pairs,
		"selected_results": _stage_selected_results,
		"known_skips": _stage_known_skips,
		"fallbacks": _stage_fallbacks
	}


## 索敌 B：先取当前可攻击者（按中心到目标受击形状边缘最近）；否则取“到任一合法攻击位
## 所需最短路程”的敌人，不可达剔除；固定单位只取当前可攻击者。
## 同距/同路程再比上述距离；epsilon 内才用既有 seed RNG 抽样，保持复现与换敌节奏。
## 方案2：unit_index 为 _units 下标；阶段内攻击扫描与 edge 复用帧初几何，阶段外/-1
## 逐 pair 回退原 Hurt 路径。返回值仍是目标 id；同时把“选中目标当前是否可攻击”写入
## _stage_selected_attackable（攻击者列表=true，路线分支=false，无目标=false）。
## 敌人遍历顺序、数组筛选与 RNG 调用点均与旧实现一致。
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
		return _pick_candidate(_epsilon_candidates(attackable_ids, attackable_edges, best_edge))
	_stage_selected_attackable = false
	if _unit_is_fixed(unit) or float(unit["move_speed"]) <= 0.0:
		return ""
	var route_ids: Array[String] = []
	var route_distances: Array = []
	var route_edges: Array = []
	# Prefetch previous live target once for an EXACT current incumbent.
	# No RNG is consumed; final candidate arrays keep original enemy order.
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
		# Keep epsilon competitors and a conservative finite-precision margin.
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
		return _pick_candidate(nearest_routes)
	var best_route_edge := INF
	for index in route_ids.size():
		if nearest_routes.has(route_ids[index]):
			best_route_edge = minf(best_route_edge, float(route_edges[index]))
	var final_ids: Array[String] = []
	for index in route_ids.size():
		if nearest_routes.has(route_ids[index]) and float(route_edges[index]) - best_route_edge < _target_epsilon:
			final_ids.append(route_ids[index])
	return _pick_candidate(final_ids)


## 与最小值相差小于 target_epsilon 的候选（保持 _units 的确定性顺序）。
func _epsilon_candidates(ids: Array[String], values: Array, best: float) -> Array[String]:
	var candidates: Array[String] = []
	for index in ids.size():
		if float(values[index]) - best < _target_epsilon:
			candidates.append(ids[index])
	return candidates


## 单候选不消耗随机数；多候选仅在索敌/重选时均匀抽样。
func _pick_candidate(ids: Array[String]) -> String:
	if ids.is_empty():
		return ""
	if ids.size() == 1:
		return ids[0]
	return ids[_rng.randi_range(0, ids.size() - 1)]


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
	var defaults := BATTLE_CONFIG.default_options()
	var max_units := int(defaults["max_units"])
	var timeout := float(defaults["timeout"])
	var retarget_interval := float(defaults["retarget_interval"])
	var random_seed := int(defaults["random_seed"])
	var target_epsilon := float(defaults["target_epsilon"])
	var rescue_red := false
	var rescue_fraction := 0.30
	if options.has("rescue_red"):
		if typeof(options["rescue_red"]) != TYPE_BOOL:
			errors.append(GameText.battle_ui("battle_sim.parse_options_9"))
		else:
			rescue_red = bool(options["rescue_red"])
	if options.has("rescue_fraction"):
		var raw = options["rescue_fraction"]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			errors.append(GameText.battle_ui("battle_sim.parse_options_10"))
		elif not is_finite(float(raw)) or float(raw) <= 0.0 or float(raw) > 1.0:
			errors.append(GameText.battle_ui("battle_sim.parse_options_10"))
		else:
			rescue_fraction = float(raw)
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
		"rescue_red": rescue_red,
		"rescue_fraction": rescue_fraction,
		"deadline_tick": maxi(1, int(roundf(timeout / STEP))),
		"retarget_ticks": maxi(1, _ticks_for_seconds(retarget_interval))
	}


## 校验职业存在性、显示 body_size、中心点边界/障碍与固定平台限制。
## 只校验数学中心：显示范围允许伸入墙体或越出地图边界。
func _validate_placements(map: Dictionary, placements: Array, classes: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var width := float(map.get("width", 0))
	var height := float(map.get("height", 0))
	if width <= 0.0 or height <= 0.0:
		return errors
	var probe = Terrain.new()
	probe.configure(map)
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
		if typeof(definition) != TYPE_DICTIONARY:
			continue
		var body_size: Vector2 = _resolve_body_size(placement, definition)
		if not is_finite(body_size.x) or not is_finite(body_size.y) or body_size.x <= 0.0 or body_size.y <= 0.0:
			errors.append(GameText.battle_ui("config.validate_deployment_4") % label)
			continue
		if typeof(placement.get("position", null)) != TYPE_VECTOR2:
			continue
		var position: Vector2 = placement["position"]
		if not is_finite(position.x) or not is_finite(position.y):
			continue
		# Only the mathematical center is validated. Display extents may overhang
		# walls or the map border; movement clearance is always the point profile.
		if (
			position.x < -BATTLE_CONFIG.EPS
			or position.y < -BATTLE_CONFIG.EPS
			or position.x > width + BATTLE_CONFIG.EPS
			or position.y > height + BATTLE_CONFIG.EPS
		):
			errors.append(GameText.battle_ui("sim.validate_placements") % label)
		elif not probe.position_clear(position, Vector2.ZERO):
			errors.append(GameText.battle_ui("sim.validate_placements_2") % label)
		if probe.is_fixed(position) and class_id != "mage" and class_id != "archer":
			errors.append(GameText.battle_ui("sim.validate_placements_3") % label)
	return errors


## placement.body_size 覆盖 class body_size；返回 Vector2.ZERO 表示非法，由校验层报错。
func _resolve_body_size(placement: Dictionary, definition: Dictionary) -> Vector2:
	if placement.has("body_size"):
		var override = placement["body_size"]
		if typeof(override) == TYPE_VECTOR2:
			return override
		return Vector2.ZERO
	var raw = definition.get("body_size", null)
	if typeof(raw) == TYPE_VECTOR2:
		return raw
	return Vector2.ZERO


## Resolve hurt metadata for a direct start() call. Normalized config data already
## carries the effective values; raw placements inherit the class values, and a
## circle with neither falls back to min(display body_size)/2. A rect always uses
## body_size/2 for geometry, so an inherited explicit radius is ignored there.
func _resolve_hurt_fields(placement: Dictionary, definition: Dictionary, body_size: Vector2) -> Dictionary:
	var shape := "circle"
	var class_shape = definition.get("hurt_shape", "circle")
	if typeof(class_shape) == TYPE_STRING and (String(class_shape) == "circle" or String(class_shape) == "rect"):
		shape = String(class_shape)
	if placement.has("hurt_shape"):
		var placement_shape = placement["hurt_shape"]
		if typeof(placement_shape) == TYPE_STRING and (String(placement_shape) == "circle" or String(placement_shape) == "rect"):
			shape = String(placement_shape)
	var radius := 0.0
	var radius_defined := false
	var class_radius = definition.get("hurt_radius", null)
	if typeof(class_radius) == TYPE_INT or typeof(class_radius) == TYPE_FLOAT:
		var class_value := float(class_radius)
		if is_finite(class_value) and class_value > 0.0:
			radius = class_value
			radius_defined = true
	if placement.has("hurt_radius"):
		var placement_radius = placement["hurt_radius"]
		if typeof(placement_radius) == TYPE_INT or typeof(placement_radius) == TYPE_FLOAT:
			var placement_value := float(placement_radius)
			if is_finite(placement_value) and placement_value > 0.0:
				radius = placement_value
				radius_defined = true
	if shape == "rect" and radius_defined:
		# Strict config rejects this pair; keep positive display metadata anyway.
		radius_defined = false
	if not radius_defined:
		radius = maxf(0.0, minf(body_size.x, body_size.y) * 0.5)
	return {"hurt_shape": shape, "hurt_radius": radius}


## 秒 -> tick；正数至少 1 个 tick，用相对容差消除 1/60 的浮点误差。
static func _ticks_for_seconds(seconds: float) -> int:
	if seconds <= 0.0:
		return 0
	return int(ceil(seconds / STEP - 1e-6))


func _emit_contact(tick: int, hit: Dictionary, approach: Vector2, release_index := 0, release_tick := -1) -> Dictionary:
	if include_audio_release_ticks and release_tick >= 0:
		hit["release_tick"] = release_tick
	if include_impact_directions:
		hit["incoming"] = approach.normalized()
		if release_index > 0:
			hit["release_index"] = release_index
	return _emit(tick,"hit",hit)

func _emit(tick: int, event_type: String, data: Dictionary) -> Dictionary:
	var event := {
		"tick": tick,
		"time": float(tick) * STEP,
		"type": event_type
	}
	for key in data.keys():
		event[key] = data[key]
	_events.append(event)
	return event
