extends SceneTree

## 战斗核心黑盒契约测试（P4 验收）。
##
## 运行：
##   Godot_v4.7.2-stable_win64_console.exe --headless --path <REPO> \
##       --script res://tests/battle_core/test_battle_core.gd
##
## 约束：
## - 只通过公开 API 驱动：start() / step() / snapshot() / drain_events()，
##   以及 battle_config.gd 的静态方法。不读写任何下划线私有状态。
## - 不写文件、不读时钟、不使用随机数；断言失败不中断，末尾汇总。
## - 每个用例先自检几何前提（例如“目标确实在射程外”）。几何前提的断言同样
##   计入 PASS/FAIL，失败信息会说明是前提不成立还是契约不成立。

const Sim = preload("res://scripts/battle_core/battle_sim.gd")
const Config = preload("res://scripts/battle_core/battle_config.gd")

const STEP := 1.0 / 60.0
const TOL := 1e-6

## 排查开关：置 true 时打印逐 tick 追踪表（不影响任何断言）。
const DEBUG_TRACE := false

var _passed := 0
var _failed := 0
var _fail_lines: Array = []
var _map_serial := 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("== battle core contract tests ==")
	_case_01_invalid_config()
	_case_02_failed_start_keeps_state()
	_case_03_duplicate_class_instances()
	_case_04_nearest_target()
	_case_05_equal_distance_tiebreak()
	_case_06_lock_and_retarget()
	_case_07_edge_distance_and_overlap()
	_case_08_windup_target_leaves_range()
	_case_09_windup_cancel_on_target_death()
	_case_10_melee_zero_windup()
	_case_11_backswing_immobile()
	_case_12_attack_interval_not_stacking()
	_case_13_fireball_destination_fixed()
	_case_14_fireball_aoe()
	_case_15_arrow_vanishes_with_dead_target()
	_case_16_projectile_after_owner_death()
	_case_17_simultaneous_mutual_kill()
	_case_18_projectile_posthumous_kill()
	_case_19_timeout_draw()
	_case_20_single_result_event()
	_case_21_reset_and_determinism()
	_case_22_attack_kind_by_class_id()
	_case_23_range_boundary_stall()
	print("")
	for line in _fail_lines:
		print("FAILED " + line)
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


# ---------------------------------------------------------------- 断言与工具

func _check(label: String, condition: bool, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("PASS " + label)
	else:
		_failed += 1
		var line := label
		if detail != "":
			line += " : " + detail
		_fail_lines.append(line)
		print("FAIL " + line)


func _near(label: String, actual: float, expected: float, tolerance: float) -> void:
	_check(label, absf(actual - expected) <= tolerance,
			"期望 %.6f ±%.6f 实际 %.6f" % [expected, tolerance, actual])


func _int_eq(label: String, actual: int, expected: int) -> void:
	_check(label, actual == expected, "期望 %d 实际 %d" % [expected, actual])


func _str_eq(label: String, actual: String, expected: String) -> void:
	_check(label, actual == expected, "期望 %s 实际 %s" % [expected, actual])


func _repeat_rows(line: String, count: int) -> Array:
	var rows: Array = []
	for _index in count:
		rows.append(line)
	return rows


func _make_map(width: int, height: int, rows: Array) -> Dictionary:
	_map_serial += 1
	return {
		"id": "case_map_%d" % _map_serial,
		"name": "测试场地 %d" % _map_serial,
		"width": width,
		"height": height,
		"deployment": rows
	}


func _place(unit_id: String, team: String, class_id: String, column: int, row: int) -> Dictionary:
	return {
		"id": unit_id,
		"team": team,
		"class_id": class_id,
		"position": Vector2(float(column) + 0.5, float(row) + 0.5)
	}


func _defs() -> Dictionary:
	return Config.classes()


func _set_class(definitions: Dictionary, class_id: String, overrides: Dictionary) -> void:
	var definition: Dictionary = definitions[class_id]
	for key in overrides.keys():
		definition[String(key)] = overrides[key]


func _defs_with(class_id: String, overrides: Dictionary) -> Dictionary:
	var definitions := _defs()
	_set_class(definitions, class_id, overrides)
	return definitions


func _defs_without(class_id: String, field: String) -> Dictionary:
	var definitions := _defs()
	var definition: Dictionary = definitions[class_id]
	definition.erase(field)
	return definitions


## 推进 ticks 个固定步，逐步收集事件与快照。snaps[i] = 第 i 个 tick 结束时的状态。
func _advance_rec(sim, ticks: int) -> Dictionary:
	var events: Array = []
	var snaps: Array = []
	for _index in ticks:
		sim.step()
		events.append_array(sim.drain_events())
		snaps.append(sim.snapshot())
	return {"events": events, "snaps": snaps}


## 推进到比赛结束（或达到步数上限），保留逐 tick 快照。
func _advance_record_until_finished(sim, cap: int) -> Dictionary:
	var events: Array = []
	var snaps: Array = []
	var steps := 0
	var snap: Dictionary = sim.snapshot()
	while steps < cap and String(snap["status"]) == "running":
		sim.step()
		steps += 1
		events.append_array(sim.drain_events())
		snap = sim.snapshot()
		snaps.append(snap)
	return {"events": events, "snaps": snaps, "snap": snap, "steps": steps}


## 推进到比赛结束（或达到步数上限），不保留逐 tick 快照。
func _advance_until_finished(sim, cap: int) -> Dictionary:
	var events: Array = []
	var steps := 0
	var snap: Dictionary = sim.snapshot()
	while steps < cap and String(snap["status"]) == "running":
		sim.step()
		steps += 1
		events.append_array(sim.drain_events())
		snap = sim.snapshot()
	return {"events": events, "steps": steps, "snap": snap}


func _snap_at(record: Dictionary, tick: int) -> Dictionary:
	var snaps: Array = record["snaps"]
	if tick < 0 or tick >= snaps.size():
		return {}
	return snaps[tick]


func _last_snap(record: Dictionary) -> Dictionary:
	var snaps: Array = record["snaps"]
	if snaps.is_empty():
		return {}
	return snaps[snaps.size() - 1]


func _unit(snapshot: Dictionary, unit_id: String) -> Dictionary:
	for unit in snapshot.get("units", []):
		if String(unit["id"]) == unit_id:
			return unit
	return {}


func _pos(snapshot: Dictionary, unit_id: String) -> Vector2:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return Vector2(-9999.0, -9999.0)
	return unit["position"]


func _hp(snapshot: Dictionary, unit_id: String) -> float:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return -1.0
	return float(unit["hp"])


func _max_hp(snapshot: Dictionary, unit_id: String) -> float:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return -1.0
	return float(unit["max_hp"])


func _phase(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return "<missing>"
	return String(unit["phase"])


func _target(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return "<missing>"
	return String(unit["target_id"])


func _range_of(snapshot: Dictionary, unit_id: String) -> float:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return -1.0
	return float(unit["range"])


func _team_of(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return ""
	return String(unit["team"])


## 排查用：逐 tick 打印若干单位的 phase/target/position/边缘距离。
func _debug_trace(record: Dictionary, unit_ids: Array, upto: int) -> void:
	var snaps: Array = record["snaps"]
	print("---- TRACE (%d ticks) ----" % mini(upto, snaps.size()))
	for index in range(0, mini(upto, snaps.size())):
		var parts: Array = []
		for unit_id in unit_ids:
			var unit_label := String(unit_id)
			var edge_label := ""
			if unit_ids.size() > 1 and unit_label == String(unit_ids[0]):
				for other_id in unit_ids:
					if String(other_id) == unit_label:
						continue
					edge_label += "->%s:edge=%.6f " % [String(other_id), _edge_units(snaps[index], unit_label, String(other_id))]
			parts.append("%s{ph=%s tgt=%s p=%s %s}" % [
				unit_label, _phase(snaps[index], unit_label), _target(snaps[index], unit_label),
				str(_pos(snaps[index], unit_label)), edge_label
			])
		print("t=%d %s" % [index, " | ".join(parts)])


## 排查用：打印两个单位的圆心距/边缘距离（15 位小数）与射程比较。
func _debug_edge_precise(record: Dictionary, first_id: String, second_id: String, upto: int) -> void:
	var snaps: Array = record["snaps"]
	var first_unit := _unit(snaps[0], first_id)
	if first_unit.is_empty():
		return
	var range_value := float(first_unit["range"])
	print("---- EDGE %.15f range ----" % range_value)
	for index in range(0, mini(upto, snaps.size())):
		var first := _unit(snaps[index], first_id)
		var second := _unit(snaps[index], second_id)
		if first.is_empty() or second.is_empty():
			continue
		var pa: Vector2 = first["position"]
		var pb: Vector2 = second["position"]
		var _center := pa.distance_to(pb)
		var edge := _edge_between(pa, float(first["radius"]), pb, float(second["radius"]))
		print("t=%d edge=%.15f over=%.15f ph=%s a=(%.15f,%.15f) b=(%.15f,%.15f)" % [
			index, edge, edge - range_value - 1e-9, _phase(snaps[index], first_id),
			pa.x, pa.y, pb.x, pb.y
		])


## 排查用：打印全部事件（tick + type + 关键载荷）。
func _debug_events(events: Array) -> void:
	print("---- EVENTS (%d) ----" % events.size())
	for event in events:
		print("  t=%d %s src=%s tgt=%s unit=%s kind=%s amt=%.3f" % [
			int(event.get("tick", -1)), String(event.get("type", "")),
			String(event.get("source_id", "")), String(event.get("target_id", "")),
			String(event.get("unit_id", "")), String(event.get("kind", "")),
			float(event.get("amount", 0.0))
		])


## 契约定义：身体边缘距离 = max(0, 圆心距 - r1 - r2)。
func _edge_between(position_a: Vector2, radius_a: float, position_b: Vector2, radius_b: float) -> float:
	return maxf(0.0, position_a.distance_to(position_b) - radius_a - radius_b)


func _edge_units(snapshot: Dictionary, first_id: String, second_id: String) -> float:
	var first := _unit(snapshot, first_id)
	var second := _unit(snapshot, second_id)
	if first.is_empty() or second.is_empty():
		return -1.0
	return _edge_between(first["position"], float(first["radius"]), second["position"], float(second["radius"]))


func _events_of(events: Array, event_type: String) -> Array:
	var out: Array = []
	for event in events:
		if String(event.get("type", "")) == event_type:
			out.append(event)
	return out


func _events_from(events: Array, event_type: String, source_id: String) -> Array:
	var out: Array = []
	for event in events:
		if String(event.get("type", "")) != event_type:
			continue
		if String(event.get("source_id", "")) != source_id:
			continue
		out.append(event)
	return out


func _event_ticks(events: Array, event_type: String, source_id: String = "") -> Array:
	var ticks: Array = []
	for event in events:
		if String(event.get("type", "")) != event_type:
			continue
		if source_id != "" and String(event.get("source_id", "")) != source_id:
			continue
		ticks.append(int(event["tick"]))
	return ticks


func _damage_targets(events: Array, source_id: String) -> Array:
	var out: Array = []
	for event in events:
		if String(event.get("type", "")) != "damage":
			continue
		if String(event.get("source_id", "")) != source_id:
			continue
		out.append(String(event["target_id"]))
	return out


func _projectiles_of(snapshot: Dictionary, kind: String = "") -> Array:
	var out: Array = []
	for projectile in snapshot.get("projectiles", []):
		if kind != "" and String(projectile["kind"]) != kind:
			continue
		out.append(projectile)
	return out


func _projectile_by_id(snapshot: Dictionary, projectile_id: String) -> Dictionary:
	for projectile in snapshot.get("projectiles", []):
		if String(projectile["id"]) == projectile_id:
			return projectile
	return {}


func _unique_count(values: Array) -> int:
	var seen := {}
	for value in values:
		seen[String(value)] = true
	return seen.size()


func _alive_count(snapshot: Dictionary, team: String) -> int:
	var count := 0
	for unit in snapshot.get("units", []):
		if String(unit["team"]) == team and float(unit["hp"]) > 0.0:
			count += 1
	return count


## AOE：圆与身体圆相交（含边界），只看圆心距 <= aoe + 单位半径。
func _inside_aoe(center: Vector2, aoe_radius: float, snapshot: Dictionary, unit_id: String) -> bool:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return false
	return center.distance_to(unit["position"]) <= aoe_radius + float(unit["radius"]) + TOL


# ---------------------------------------------------------------- 用例 1

## 非法配置必须被 start() 拒绝（返回非空错误数组；不断言文案）。
func _case_01_invalid_config() -> void:
	var map := _make_map(12, 3, ["000000000000", "111222211111", "000000000000"])
	var placements := [
		_place("r1", "red", "warrior", 1, 1),
		_place("b1", "blue", "warrior", 4, 1),
	]
	var base_sim = Sim.new()
	var base_errors: Array = base_sim.start(map, placements, _defs(), {})
	_check("1 基准配置可开战", base_errors.is_empty(), "start 返回错误 %s" % str(base_errors))

	var rogue_placement := [
		_place("r1", "red", "rogue", 1, 1),
		_place("b1", "blue", "warrior", 4, 1),
	]
	var definitions_with_unknown_class := _defs()
	definitions_with_unknown_class["rogue"] = definitions_with_unknown_class["warrior"].duplicate(true)

	var cases: Array = [
		{"label": "attack_interval 为 0", "defs": _defs_with("warrior", {"attack_interval": 0.0}), "place": placements},
		{"label": "attack_interval 为负", "defs": _defs_with("warrior", {"attack_interval": -1.0}), "place": placements},
		{"label": "attack_interval 小于 windup+backswing", "defs": _defs_with("archer", {"windup": 0.2, "backswing": 0.5, "attack_interval": 0.5}), "place": placements},
		{"label": "damage 为负", "defs": _defs_with("warrior", {"damage": -5.0}), "place": placements},
		{"label": "range 为负", "defs": _defs_with("warrior", {"range": -0.5}), "place": placements},
		{"label": "radius 为 0", "defs": _defs_with("warrior", {"radius": 0.0}), "place": placements},
		{"label": "radius 大于 0.5", "defs": _defs_with("warrior", {"radius": 0.6}), "place": placements},
		{"label": "hp 为 0", "defs": _defs_with("warrior", {"hp": 0.0}), "place": placements},
		{"label": "hp 为负", "defs": _defs_with("warrior", {"hp": -10.0}), "place": placements},
		{"label": "字段缺失", "defs": _defs_without("warrior", "damage"), "place": placements},
		{"label": "参数为非数值字符串", "defs": _defs_with("warrior", {"damage": "30"}), "place": placements},
		{"label": "参数为非有限数值", "defs": _defs_with("warrior", {"hp": INF}), "place": placements},
		{"label": "部署使用未知 class_id", "defs": _defs(), "place": rogue_placement},
		{"label": "职业表含未知职业键", "defs": definitions_with_unknown_class, "place": placements},
	]
	for entry in cases:
		var label := String(entry["label"])
		var sim = Sim.new()
		var errors: Array = sim.start(map, entry["place"], entry["defs"], {})
		_check("1 %s 被拒" % label, errors.size() > 0, "期望非空错误数组，实际为空")
		_str_eq("1 %s 失败后状态仍为 idle" % label, String(sim.snapshot()["status"]), "idle")


# ---------------------------------------------------------------- 用例 2

## 失败的 start() 必须完全保留原有对局状态（不半初始化、不重置）。
func _case_02_failed_start_keeps_state() -> void:
	var map := _make_map(12, 3, ["000000000000", "111222211111", "000000000000"])
	var placements := [
		_place("r1", "red", "warrior", 1, 1),
		_place("b1", "blue", "archer", 5, 1),
	]
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, _defs(), {})
	_check("2 首次开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	for _index in 40:
		sim.step()
	sim.drain_events()
	var before: Dictionary = sim.snapshot()
	_int_eq("2 推进后 tick 已达到 40", int(before["tick"]), 40)

	var bad_errors: Array = sim.start(map, placements, _defs_with("warrior", {"radius": 0.8}), {})
	_check("2 非法重开被拒", bad_errors.size() > 0, "期望非空错误数组，实际为空")
	var after: Dictionary = sim.snapshot()
	_int_eq("2 失败后 tick 不变", int(after["tick"]), int(before["tick"]))
	_near("2 失败后 time 不变", float(after["time"]), float(before["time"]), 0.0)
	_str_eq("2 失败后 status 不变", String(after["status"]), String(before["status"]))
	_str_eq("2 失败后 result 不变", String(after["result"]), String(before["result"]))
	_check("2 失败后完整快照（含 units）完全一致", str(before) == str(after),
			"before=%s after=%s" % [str(before), str(after)])
	_check("2 失败没有产生事件", sim.drain_events().is_empty(), "期望空事件队列")

	sim.step()
	var resumed: Dictionary = sim.snapshot()
	_int_eq("2 失败后仍可继续推进", int(resumed["tick"]), int(before["tick"]) + 1)
	_str_eq("2 继续推进后仍在 running", String(resumed["status"]), "running")


# ---------------------------------------------------------------- 用例 3

## 两队各 2 个同职业单位：ID 互不同、class_id 相同、hp/max_hp 相互独立。
func _case_03_duplicate_class_instances() -> void:
	var map := _make_map(12, 3, ["000000000000", "111222211111", "000000000000"])
	var placements := [
		_place("blue_b", "blue", "warrior", 6, 1),
		_place("red_a", "red", "warrior", 1, 1),
		_place("blue_a", "blue", "warrior", 3, 1),
		_place("red_b", "red", "warrior", 2, 1),
	]
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, _defs(), {})
	_check("3 四个同职业单位可开局", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var snapshot: Dictionary = _last_snap(_advance_rec(sim, 100))

	var ids: Array = []
	var all_warrior := true
	for unit in snapshot.get("units", []):
		ids.append(String(unit["id"]))
		if String(unit["class_id"]) != "warrior":
			all_warrior = false
	_int_eq("3 快照里 4 个同职业实例都在", ids.size(), 4)
	_int_eq("3 4 个 ID 互不相同", _unique_count(ids), 4)
	_check("3 4 个实例 class_id 都是 warrior", all_warrior, "实际 %s" % str(ids))
	_check("3 快照 ID 与部署 ID 一致", ids.has("red_a") and ids.has("red_b") and ids.has("blue_a") and ids.has("blue_b"),
			"实际 %s" % str(ids))
	_int_eq("3 红方两个同职业单位都存活", _alive_count(snapshot, "red"), 2)
	_int_eq("3 蓝方两个同职业单位都仍存在", _alive_count(snapshot, "blue"), 2)

	var damaged := _hp(snapshot, "blue_a")
	var damaged_max := _max_hp(snapshot, "blue_a")
	var untouched := _hp(snapshot, "blue_b")
	var untouched_max := _max_hp(snapshot, "blue_b")
	_check("3 blue_a 确实受到伤害", damaged < damaged_max - 1.0 and damaged > 0.0,
			"hp=%.3f max=%.3f" % [damaged, damaged_max])
	_near("3 blue_b 未受牵连（一次伤害不影响另一个实例）", untouched, 180.0, TOL)
	_near("3 两个实例的 max_hp 相同", damaged_max, untouched_max, TOL)


# ---------------------------------------------------------------- 用例 4

## 移动阶段按身体边缘距离选最近敌人。
func _case_04_nearest_target() -> void:
	var map := _make_map(8, 3, ["00000000", "11122222", "00000000"])
	var placements := [
		_place("seeker", "red", "warrior", 0, 1),
		_place("enemy_near", "blue", "warrior", 3, 1),
		_place("enemy_mid", "blue", "warrior", 5, 1),
		_place("enemy_far", "blue", "warrior", 7, 1),
	]
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, _defs(), {})
	_check("4 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var snapshot: Dictionary = _snap_at(_advance_rec(sim, 1), 0)

	var distance_near := _edge_units(snapshot, "seeker", "enemy_near")
	var distance_mid := _edge_units(snapshot, "seeker", "enemy_mid")
	var distance_far := _edge_units(snapshot, "seeker", "enemy_far")
	_check("4 三个敌人边缘距离依次递增（几何前提）", distance_near < distance_mid and distance_mid < distance_far,
			"near=%.4f mid=%.4f far=%.4f" % [distance_near, distance_mid, distance_far])

	var nearest_id := "enemy_near"
	var best := distance_near
	if distance_mid < best - TOL:
		best = distance_mid
		nearest_id = "enemy_mid"
	if distance_far < best - TOL:
		nearest_id = "enemy_far"
	_str_eq("4 target_id 指向最小边缘距离者", _target(snapshot, "seeker"), nearest_id)
	_str_eq("4 移动阶段 phase 为 moving", _phase(snapshot, "seeker"), "moving")


# ---------------------------------------------------------------- 用例 5

## 等距时只从等距候选抽样；同种子重开得到完全相同的重选序列。
func _case_05_equal_distance_tiebreak() -> void:
	var map := _make_map(5, 5, ["00200", "00000", "00100", "00000", "00200"])
	var placements := [
		_place("a_tie_blue", "blue", "warrior", 2, 0),
		_place("b_tie_blue", "blue", "warrior", 2, 4),
		_place("m_tie_red", "red", "archer", 2, 2),
	]
	var definitions := _defs()
	# 红方几乎不移动（1e-9 格/秒）：保证两个敌人的边缘距离在整个观察窗口内都算相等。
	_set_class(definitions, "archer", {
		"range": 0.15, "move_speed": 1e-9, "damage": 0.0,
		"windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"projectile_speed": 7.0, "aoe_radius": 0.0
	})
	# 蓝方射程足够大，开局即在射程内 -> 不移动，只做 0 伤害攻击。
	_set_class(definitions, "warrior", {"range": 2.5, "move_speed": 1.5, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {"retarget_interval": 0.05, "timeout": 30.0})
	_check("5 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 30)
	var snaps: Array = record["snaps"]

	var first: Dictionary = _snap_at(record, 0)
	var distance_a := _edge_units(first, "m_tie_red", "a_tie_blue")
	var distance_b := _edge_units(first, "m_tie_red", "b_tie_blue")
	_check("5 两个敌人到红方的边缘距离相等（几何前提）", absf(distance_a - distance_b) <= 1e-6,
			"a=%.9f b=%.9f" % [distance_a, distance_b])

	var stable := true
	var detail := ""
	var out_of_range := true
	for index in snaps.size():
		var target_id := _target(snaps[index], "m_tie_red")
		if target_id not in ["a_tie_blue", "b_tie_blue"]:
			stable = false
			detail = "tick %d 选中 %s" % [index, target_id]
		if _edge_units(snaps[index], "m_tie_red", "a_tie_blue") <= _range_of(snaps[index], "m_tie_red"):
			out_of_range = false
	_check("5 等距时每次重选只选等距候选（30 个观察点）", stable, detail)
	_check("5 观察窗口内目标始终在射程外（因此每 retarget_interval 都走重选分支）", out_of_range,
			"存在目标已在射程内的 tick，重选前提不成立")
	var replay = Sim.new()
	replay.start(map, placements, definitions, {"retarget_interval": 0.05, "timeout": 30.0})
	var replay_record := _advance_rec(replay, 30)
	_check("5 同种子随机重选序列完全复现", replay_record == record, "快照或事件序列不一致")


# ---------------------------------------------------------------- 用例 6

## 射程内锁定：不因更近的新敌人立刻换目标；目标离开射程且无已承诺前摇后才重选。
func _case_06_lock_and_retarget() -> void:
	_case_06_lock_not_switched()
	_case_06_retarget_after_leaving()


## 6a：锁定 + 前摇期间，另一个敌人靠近并变成更近者，也不换目标。
func _case_06_lock_not_switched() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("p_hold", "red", "mage", 1, 2),
		_place("a_hold", "blue", "warrior", 3, 2),
		_place("b_close", "blue", "archer", 3, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "mage", {
		"range": 2.5, "windup": 0.5, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {"range": 2.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "archer", {
		"range": 0.5, "move_speed": 6.0, "damage": 0.0, "windup": 0.0,
		"projectile_speed": 7.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("6a 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 34)
	var snaps: Array = record["snaps"]

	_str_eq("6a 开局即锁定最初最近的目标", _target(_snap_at(record, 0), "p_hold"), "a_hold")
	_str_eq("6a 开局进入前摇", _phase(_snap_at(record, 0), "p_hold"), "windup")

	var lock_kept := true
	var lock_detail := ""
	for index in range(1, 30):
		var target_id := _target(snaps[index], "p_hold")
		if target_id != "a_hold":
			lock_kept = false
			lock_detail = "tick %d 目标变成 %s" % [index, target_id]
	_check("6a 射程内锁定后不换目标", lock_kept, lock_detail)

	var probe: Dictionary = _snap_at(record, 20)
	var distance_hold := _edge_units(probe, "p_hold", "a_hold")
	var distance_close := _edge_units(probe, "p_hold", "b_close")
	_check("6a 新的敌人确实更近（几何前提）", distance_close < distance_hold - 0.2,
			"b_close=%.4f a_hold=%.4f" % [distance_close, distance_hold])
	_str_eq("6a 更近的敌人没有抢走目标", _target(probe, "p_hold"), "a_hold")
	_str_eq("6a 仍处于已承诺的前摇", _phase(probe, "p_hold"), "windup")

	var attacks := _events_from(record["events"], "attack", "p_hold")
	_int_eq("6a 前摇结束只释放一次", attacks.size(), 1)
	if attacks.size() == 1:
		_str_eq("6a 释放目标仍是锁定目标", String(attacks[0]["target_id"]), "a_hold")
		_near("6a 释放 tick 落在 windup 之后", float(int(attacks[0]["tick"])), 30.0, 1.0)


## 6b：目标在承诺窗口（前摇+后摇）里离开射程 -> 不换目标；承诺结束后才重选到当时最近者。
##
## 时序（真实运行核对过）：tick0 锁 a_runner 并起前摇（12 tick）→ tick12 释放 → 后摇到 tick21。
## 注意：movement 先于 _begin_windups，所以"目标在 tick0 就逃出射程"会让前摇根本起不来；
## 这里用 1.5087 vs 射程 1.7 的余量保证 tick0 确实在射程内。
func _case_06_retarget_after_leaving() -> void:
	var map := _make_map(6, 5, ["000000", "000200", "010200", "000010", "000000"])
	var placements := [
		_place("a_decoy", "red", "tank", 4, 3),
		_place("a_runner", "blue", "warrior", 3, 2),
		_place("b_flank", "blue", "mage", 3, 1),
		_place("p_atk", "red", "archer", 1, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 1.7, "windup": 0.2, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 7.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 9.0, "damage": 0.0})
	_set_class(definitions, "tank", {"range": 3.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "mage", {
		"range": 2.0, "windup": 0.2, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 1.5, "damage": 0.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {"retarget_interval": 0.05})
	_check("6b 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 30)
	var snaps: Array = record["snaps"]
	if DEBUG_TRACE:
		_debug_trace(record, ["p_atk", "a_runner", "b_flank"], 30)

	_str_eq("6b 开局锁定最初最近的目标", _target(_snap_at(record, 0), "p_atk"), "a_runner")
	_str_eq("6b 开局进入前摇（射程内，余量充分）", _phase(_snap_at(record, 0), "p_atk"), "windup")

	var target_kept := true
	var lock_detail := ""
	var left_range_while_committed := false
	var committed_ticks := 0
	for index in range(1, 21):
		if _target(snaps[index], "p_atk") != "a_runner":
			target_kept = false
			lock_detail = "tick %d 目标变成 %s" % [index, _target(snaps[index], "p_atk")]
		var phase := _phase(snaps[index], "p_atk")
		if phase == "windup" or phase == "backswing":
			committed_ticks += 1
			if _edge_units(snaps[index], "p_atk", "a_runner") > 1.7 + 0.1:
				left_range_while_committed = true
	_check("6b 承诺窗口内目标不变", target_kept, lock_detail)
	_check("6b 观测到足够长的承诺窗口（时序前提）", committed_ticks >= 15, "承诺 tick 数 %d" % committed_ticks)
	_check("6b 目标确实在承诺窗口内离开射程（几何前提）", left_range_while_committed,
			"未观测到“承诺中目标边缘距离 > 射程+0.1”的 tick")

	var after: Dictionary = _snap_at(record, 21)
	var distance_runner := _edge_units(after, "p_atk", "a_runner")
	var distance_flank := _edge_units(after, "p_atk", "b_flank")
	_check("6b 承诺结束后另一个敌人更近（几何前提）", distance_flank < distance_runner - 0.05,
			"flank=%.4f runner=%.4f" % [distance_flank, distance_runner])
	_str_eq("6b 离开射程且无已承诺前摇后才重选", _target(after, "p_atk"), "b_flank")
	var phase_after := _phase(after, "p_atk")
	_check("6b 重选时已离开承诺态", phase_after != "backswing" and phase_after != "windup",
			"实际 phase=%s" % phase_after)

	var attacks := _events_from(record["events"], "attack", "p_atk")
	_int_eq("6b 已承诺的前摇仍照常释放一次", attacks.size(), 1)
	if attacks.size() == 1:
		_str_eq("6b 释放目标仍是当时的锁定目标", String(attacks[0]["target_id"]), "a_runner")
		_near("6b 释放 tick 落在前摇结束处", float(int(attacks[0]["tick"])), 12.0, 1.0)


# ---------------------------------------------------------------- 用例 7

## 身体边缘距离边界 + 重叠零距离 + 无推挤 + 坐标有限。
func _case_07_edge_distance_and_overlap() -> void:
	_case_07_boundary()
	_case_07_overlap()


## 7a：r=0.5 相邻格 -> 圆心距 1.0，边缘距离恰好 0，射程 0 也应当场开火且不移动。
func _case_07_boundary() -> void:
	var map := _make_map(4, 1, ["1122"])
	var placements := [
		_place("r_touch", "red", "warrior", 1, 0),
		_place("b_touch", "blue", "warrior", 2, 0),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"radius": 0.5, "range": 0.0, "move_speed": 1.5, "damage": 0.0,
		"windup": 0.0, "backswing": 0.15, "attack_interval": 1.2
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("7a r=0.5 相邻格可开局", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 1)
	var snapshot: Dictionary = _snap_at(record, 0)

	var center_distance := _pos(snapshot, "r_touch").distance_to(_pos(snapshot, "b_touch"))
	_near("7a 圆心距为 1.0（几何前提）", center_distance, 1.0, TOL)
	_near("7a 边缘距离按 max(0, 圆心距-r1-r2) 视为 0", _edge_units(snapshot, "r_touch", "b_touch"), 0.0, TOL)
	_int_eq("7a 边缘距离 0 且射程 0 时红方立即命中", _events_from(record["events"], "hit", "r_touch").size(), 1)
	_int_eq("7a 边缘距离 0 且射程 0 时蓝方立即命中", _events_from(record["events"], "hit", "b_touch").size(), 1)
	var red_hits := _events_from(record["events"], "hit", "r_touch")
	if red_hits.size() == 1:
		_str_eq("7a 零距离命中的 kind 为 melee", String(red_hits[0]["kind"]), "melee")
	_near("7a 红方没有推挤位移", _pos(snapshot, "r_touch").distance_to(Vector2(1.5, 0.5)), 0.0, TOL)
	_near("7a 蓝方没有推挤位移", _pos(snapshot, "b_touch").distance_to(Vector2(2.5, 0.5)), 0.0, TOL)
	var red_position := _pos(snapshot, "r_touch")
	var blue_position := _pos(snapshot, "b_touch")
	_check("7a 坐标仍是有限数（非 NaN/INF）",
			is_finite(red_position.x) and is_finite(red_position.y) and is_finite(blue_position.x) and is_finite(blue_position.y),
			"实际 %s / %s" % [str(red_position), str(blue_position)])


## 7b：两个友军追同一个敌人会收敛到同一点（真实重叠）；断言重叠、零距离、无推挤、坐标有限。
func _case_07_overlap() -> void:
	var map := _make_map(6, 3, ["000000", "112200", "000000"])
	var placements := [
		_place("r_pin", "red", "warrior", 0, 1),
		_place("b_one", "blue", "warrior", 2, 1),
		_place("b_two", "blue", "warrior", 3, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"radius": 0.3, "range": 0.0, "move_speed": 1.5, "damage": 0.0,
		"windup": 0.0, "backswing": 0.15, "attack_interval": 1.2
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("7b 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 150)
	var snapshot: Dictionary = _snap_at(record, 149)
	var snaps: Array = record["snaps"]

	var overlap_distance := _pos(snapshot, "b_one").distance_to(_pos(snapshot, "b_two"))
	_check("7b 两个友军位置重叠（距离 < 1e-3）", overlap_distance < 1e-3, "实际距离 %.9f" % overlap_distance)
	_near("7b 敌人与重叠单位的边缘距离视为 0", _edge_units(snapshot, "r_pin", "b_one"), 0.0, 1e-5)
	_near("7b 敌人与另一个重叠单位的边缘距离也视为 0", _edge_units(snapshot, "r_pin", "b_two"), 0.0, 1e-5)

	var all_finite := true
	for unit in snapshot.get("units", []):
		var position: Vector2 = unit["position"]
		if not is_finite(position.x) or not is_finite(position.y):
			all_finite = false
	_check("7b 所有坐标仍是有限数（非 NaN/INF）", all_finite, "快照含非有限坐标")

	var frozen := true
	var frozen_detail := ""
	for index in range(100, snaps.size()):
		for unit_id in ["r_pin", "b_one", "b_two"]:
			if _pos(snaps[index], unit_id) != _pos(snaps[index - 1], unit_id):
				frozen = false
				frozen_detail = "tick %d 的 %s 仍在移动" % [index, unit_id]
	_check("7b 重叠不产生推挤位移（稳定后位置完全不变）", frozen, frozen_detail)


# ---------------------------------------------------------------- 用例 8

## 前摇中目标走远仍发射：远程单位照常产生 attack + projectile_spawn。
func _case_08_windup_target_leaves_range() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("a_decoy", "red", "tank", 4, 3),
		_place("p_archer", "red", "archer", 1, 2),
		_place("t_runner", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 1.6, "windup": 0.5, "backswing": 0.15, "attack_interval": 1.0,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 20.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "tank", {"range": 3.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 9.0, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("8 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 40)
	var snaps: Array = record["snaps"]

	var spawns := _events_from(record["events"], "projectile_spawn", "p_archer")
	var attacks := _events_from(record["events"], "attack", "p_archer")
	_int_eq("8 目标走远仍产生一次 projectile_spawn", spawns.size(), 1)
	_int_eq("8 同时产生 attack 事件", attacks.size(), 1)
	if spawns.size() != 1:
		return
	var spawn_tick := int(spawns[0]["tick"])
	_str_eq("8 弹体形态为 arrow", String(spawns[0]["kind"]), "arrow")
	_str_eq("8 弹体仍指向原锁定目标", String(spawns[0]["target_id"]), "t_runner")
	_near("8 发射 tick 落在 windup 结束处", float(spawn_tick), 30.0, 1.0)

	var windup_ticks := 0
	for index in spawn_tick:
		if _phase(snaps[index], "p_archer") == "windup":
			windup_ticks += 1
	_check("8 发射前确实走完前摇（时序前提）", windup_ticks >= 25, "前摇 tick 数 %d" % windup_ticks)
	var at_release: Dictionary = _snap_at(record, spawn_tick)
	var release_distance := _edge_units(at_release, "p_archer", "t_runner")
	_check("8 发射瞬间目标确实在射程外（几何前提）",
			release_distance > _range_of(at_release, "p_archer") + 0.1,
			"边缘距离 %.4f 射程 %.4f" % [release_distance, _range_of(at_release, "p_archer")])
	_check("8 没有提前发射", spawn_tick >= 27, "实际 tick %d" % spawn_tick)


# ---------------------------------------------------------------- 用例 9

## 前摇中目标死亡 -> 取消该次攻击：无 projectile_spawn、无 hit、不进入后摇。
func _case_09_windup_cancel_on_target_death() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("b_spotter", "blue", "mage", 7, 4),
		_place("p_archer", "red", "archer", 1, 2),
		_place("r_killer", "red", "tank", 4, 1),
		_place("t_victim", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 1.6, "windup": 0.5, "backswing": 0.15, "attack_interval": 1.0,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 20.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "tank", {
		"range": 0.5, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 500.0
	})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "mage", {
		"range": 10.0, "windup": 0.2, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 1.5, "damage": 0.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("9 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 40)
	var snaps: Array = record["snaps"]

	var victim_death_tick := -1
	for event in _events_of(record["events"], "death"):
		if String(event.get("unit_id", "")) == "t_victim":
			victim_death_tick = int(event["tick"])
	_check("9 目标在前摇期间被打死（几何前提）", victim_death_tick >= 1 and victim_death_tick <= 10,
			"死亡 tick %d" % victim_death_tick)
	_str_eq("9 开局已进入前摇", _phase(_snap_at(record, 0), "p_archer"), "windup")
	_int_eq("9 没有产生 projectile_spawn", _events_from(record["events"], "projectile_spawn", "p_archer").size(), 0)
	_int_eq("9 没有产生 attack 事件", _events_from(record["events"], "attack", "p_archer").size(), 0)
	_int_eq("9 没有产生 hit 事件", _events_from(record["events"], "hit", "p_archer").size(), 0)
	_int_eq("9 没有对该目标造成伤害", _damage_targets(record["events"], "p_archer").size(), 0)

	var backswing_seen := false
	for index in snaps.size():
		if _phase(snaps[index], "p_archer") == "backswing":
			backswing_seen = true
	_check("9 取消后没有进入后摇", not backswing_seen, "观测到 backswing（取消不应产生后摇）")
	var after: Dictionary = _last_snap(record)
	_check("9 取消后目标已清除", _target(after, "p_archer") != "t_victim",
			"实际 %s" % _target(after, "p_archer"))
	_check("9 取消后不再停留前摇", _phase(after, "p_archer") != "windup",
			"实际 %s" % _phase(after, "p_archer"))
	# 严格解释说明：契约要求“取消保留原有释放截止时刻（不重置冷却）”，
	# 该截止时刻不在 snapshot 公开字段里，无法用公开 API 观测，故不在此断言。


# ---------------------------------------------------------------- 用例 10

## 近战零前摇：进入射程的那一 tick 就命中，快照里不出现 windup 停留。
func _case_10_melee_zero_windup() -> void:
	var map := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements := [
		_place("p_melee", "red", "warrior", 1, 1),
		_place("t_melee", "blue", "warrior", 2, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"range": 0.15, "move_speed": 1.5, "damage": 10.0,
		"windup": 0.0, "backswing": 0.15, "attack_interval": 1.2
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("10 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 40)
	var snaps: Array = record["snaps"]
	if DEBUG_TRACE:
		_debug_trace(record, ["p_melee", "t_melee"], 8)
		_debug_edge_precise(record, "p_melee", "t_melee", 7)

	var hits := _events_from(record["events"], "hit", "p_melee")
	_check("10 近战产生 hit", hits.size() >= 1, "实际 %d 条" % hits.size())
	if hits.is_empty():
		return
	var hit_tick := int(hits[0]["tick"])
	_str_eq("10 命中 kind 为 melee", String(hits[0]["kind"]), "melee")

	var first_in_range := -1
	for index in snaps.size():
		if _edge_units(snaps[index], "p_melee", "t_melee") <= 0.15 + TOL:
			first_in_range = index
			break
	# 边界语义：严格 > 射程算射程外。双方互相逼近时，clamp 会正好停在射程边界上，
	# 此时 Vector2 是单精度（~1e-7），实现用 EPSILON=1e-9 判定，边界 tick 可能被判在
	# 射程外多 1 tick —— 这属于 tick 量化/单精度边界的可接受误差（契约允许 ±1 tick）。
	_check("10 命中不早于几何入界 tick",
			first_in_range >= 0 and hit_tick >= first_in_range,
			"first_in_range=%d hit_tick=%d" % [first_in_range, hit_tick])
	_check("10 零前摇：命中在几何入界 tick 或紧随其后 1 tick 内（单精度边界量化）",
			first_in_range >= 0 and hit_tick - first_in_range >= 0 and hit_tick - first_in_range <= 1,
			"first_in_range=%d hit_tick=%d 入界 tick 边缘距离=%.9f（射程 0.15）" % [
				first_in_range, hit_tick,
				_edge_units(snaps[maxi(first_in_range, 0)], "p_melee", "t_melee")
			])
	_check("10 入界前一 tick 明确在射程外（边缘距离 ≥ 0.17，即射程+0.02）",
			first_in_range >= 1 and _edge_units(snaps[first_in_range - 1], "p_melee", "t_melee") >= 0.17,
			"前一 tick 边缘距离 %.6f" % _edge_units(snaps[maxi(first_in_range - 1, 0)], "p_melee", "t_melee"))
	var windup_seen := false
	for index in snaps.size():
		if _phase(snaps[index], "p_melee") == "windup":
			windup_seen = true
	_check("10 快照里不出现 windup 停留", not windup_seen, "观测到 windup")
	# 严格解释说明：windup=0 时“开始前摇”与“释放”在同一 tick 内完成，中间没有任何
	# 可观测窗口，因此“释放不复查距离”只能用上面的“进入射程当 tick 即命中”间接验证。


# ---------------------------------------------------------------- 用例 11

## 后摇期间位置完全不变；非前摇/后摇阶段可以移动。
func _case_11_backswing_immobile() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("a_decoy", "red", "tank", 4, 3),
		_place("p_cd", "red", "archer", 1, 2),
		_place("t_flee", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 1.5, "windup": 0.2, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 7.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "tank", {"range": 3.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 9.0, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("11 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 60)
	var snaps: Array = record["snaps"]
	if DEBUG_TRACE:
		_debug_trace(record, ["p_cd", "t_flee"], 26)

	var backswing_ticks := 0
	var backswing_frozen := true
	var backswing_detail := ""
	var windup_ticks := 0
	var windup_frozen := true
	var windup_detail := ""
	var moving_moved := false
	for index in range(1, snaps.size()):
		var phase := _phase(snaps[index], "p_cd")
		var previous_phase := _phase(snaps[index - 1], "p_cd")
		var previous := _pos(snaps[index - 1], "p_cd")
		var current := _pos(snaps[index], "p_cd")
		if phase == "backswing":
			backswing_ticks += 1
			if current != previous:
				backswing_frozen = false
				backswing_detail = "tick %d 后摇移动 %s -> %s" % [index, str(previous), str(current)]
		elif phase == "windup":
			windup_ticks += 1
			# 进入前摇的那一 tick：单位先在 moving 相位合法移动，再由 _begin_windups
			# 在同一 tick 末尾切到 windup；因此只比较"前后两个快照都在 windup"的样本。
			if previous_phase == "windup" and current != previous:
				windup_frozen = false
				windup_detail = "tick %d 前摇移动 %s -> %s（前一 tick 已是 windup）" % [index, str(previous), str(current)]
		elif phase == "moving" and current != previous:
			moving_moved = true
	_check("11 观测到足够的后摇 tick（时序前提）", backswing_ticks >= 5, "后摇 tick 数 %d" % backswing_ticks)
	_check("11 后摇期间 position 完全不变", backswing_frozen, backswing_detail)
	_check("11 观测到足够的前摇 tick（时序前提）", windup_ticks >= 5, "前摇 tick 数 %d" % windup_ticks)
	_check("11 前摇期间 position 完全不变（不含进入前摇的那一 tick）", windup_frozen, windup_detail)
	_check("11 非前摇/后摇阶段（追敌）位置可以变化", moving_moved, "未观测到可移动阶段发生位移")
	var attacks := _events_from(record["events"], "attack", "p_cd")
	_check("11 后摇确实开始于一次真实释放（时序前提）", attacks.size() >= 1, "attack 事件数 %d" % attacks.size())


# ---------------------------------------------------------------- 用例 12

## 攻击间隔不叠加：相邻 attack 的 tick 差 ≈ interval/STEP；换目标也不缩短。
##
## 时序（真实运行核对过）：tick0 打 a_runner（windup=0，射程内）→ 后摇到 tick9 →
## tick9 目标逃出射程后重选 b_flank → tick72 / tick144 都打 b_flank，间隔仍是 72 tick。
func _case_12_attack_interval_not_stacking() -> void:
	var map := _make_map(6, 5, ["000000", "000200", "010200", "000010", "000000"])
	var placements := [
		_place("a_decoy", "red", "tank", 4, 3),
		_place("a_runner", "blue", "warrior", 3, 2),
		_place("b_flank", "blue", "mage", 3, 1),
		_place("p_atk", "red", "archer", 1, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 1.7, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 7.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 9.0, "damage": 0.0})
	_set_class(definitions, "tank", {"range": 3.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "mage", {
		"range": 2.0, "windup": 0.2, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 1.5, "damage": 0.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {"retarget_interval": 0.05})
	_check("12 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 200)
	if DEBUG_TRACE:
		_debug_trace(record, ["p_atk", "a_runner", "b_flank"], 12)
	var attacks := _events_from(record["events"], "attack", "p_atk")
	_int_eq("12 观测到三次释放（时序前提）", attacks.size(), 3)
	if attacks.size() < 2:
		return
	var expected_delta := 1.2 / STEP
	var targets: Array = []
	for event in attacks:
		targets.append(String(event["target_id"]))
	for index in range(1, attacks.size()):
		var delta := float(int(attacks[index]["tick"]) - int(attacks[index - 1]["tick"]))
		_near("12 相邻释放间隔 ≈ interval/STEP（不叠加前摇+后摇）", delta, expected_delta, 1.0)
	if targets.size() == 3:
		_check("12 换目标后释放间隔不变（首次打最初目标，随后打新目标）",
				String(targets[0]) == "a_runner" and String(targets[1]) == "b_flank",
				"实际目标 %s" % str(targets))
		_check("12 同一目标连续释放间隔同样不缩短",
				String(targets[1]) == String(targets[2]), "实际目标 %s" % str(targets))


# ---------------------------------------------------------------- 用例 13

## 法师落点在发射瞬间固定，弹体非追踪；目标移动后落点不变且能躲开 AOE。
func _case_13_fireball_destination_fixed() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("a_decoy", "red", "tank", 4, 3),
		_place("p_mage", "red", "mage", 1, 2),
		_place("t_escape", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "mage", {
		"range": 3.0, "windup": 0.3, "backswing": 0.2, "attack_interval": 1.8,
		"projectile_speed": 4.0, "aoe_radius": 0.0, "damage": 5.0, "move_speed": 6.0
	})
	_set_class(definitions, "tank", {"range": 3.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 1.2, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("13 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 80)
	var snaps: Array = record["snaps"]

	var spawns := _events_from(record["events"], "projectile_spawn", "p_mage")
	_int_eq("13 产生一次 fireball 发射", spawns.size(), 1)
	if spawns.is_empty():
		return
	_str_eq("13 弹体形态为 fireball", String(spawns[0]["kind"]), "fireball")
	var spawn_tick := int(spawns[0]["tick"])
	var projectile_id := String(spawns[0]["projectile_id"])
	var destination: Vector2 = spawns[0]["destination"]
	var origin: Vector2 = spawns[0]["position"]
	var target_position: Vector2 = _pos(_snap_at(record, spawn_tick), "t_escape")
	_near("13 落点等于发射瞬间的目标位置", destination.distance_to(target_position), 0.0, TOL)

	var destination_stable := true
	var non_homing := true
	var flight_ticks := 0
	for index in range(spawn_tick + 1, snaps.size()):
		var projectile := _projectile_by_id(snaps[index], projectile_id)
		if projectile.is_empty():
			continue
		flight_ticks += 1
		if Vector2(projectile["destination"]).distance_to(destination) > TOL:
			destination_stable = false
		var offset: Vector2 = Vector2(projectile["position"]) - origin
		if absf(offset.cross(destination - origin)) > 1e-3:
			non_homing = false
	_check("13 飞行期间落点保持不变", destination_stable, "落点被追踪改写")
	_check("13 弹体沿固定方向飞行（非追踪）", non_homing, "弹体位置偏离 发射点->落点 直线")
	_check("13 观测到足够飞行 tick（几何前提）", flight_ticks >= 5, "飞行 tick 数 %d" % flight_ticks)

	var fireball_hit_tick := -1
	for event in _events_of(record["events"], "hit"):
		if String(event.get("kind", "")) != "fireball":
			continue
		fireball_hit_tick = int(event["tick"])
		_near("13 落地爆炸位置等于固定落点", Vector2(event["position"]).distance_to(destination), 0.0, TOL)
	_check("13 观测到落地爆炸（几何前提）", fireball_hit_tick > spawn_tick, "爆炸 tick %d" % fireball_hit_tick)
	if fireball_hit_tick > spawn_tick:
		var landing_position: Vector2 = _pos(_snap_at(record, fireball_hit_tick), "t_escape")
		_check("13 目标已离开固定落点（几何前提）", landing_position.distance_to(destination) > 0.3,
				"目标距落点 %.4f" % landing_position.distance_to(destination))
		_int_eq("13 非追踪弹体没有追伤已离开的目标", _damage_targets(record["events"], "p_mage").size(), 0)
	_str_eq("13 目标存活、对局继续", String(_last_snap(record)["status"]), "running")


# ---------------------------------------------------------------- 用例 14

## 法师 AOE：圆与身体圆相交含边界、刚好不相交、等额伤害、无友伤、无人数上限。
func _case_14_fireball_aoe() -> void:
	var baseline := _case14_play(0.0)
	_check("14 基准局开局成功", bool(baseline["ok"]), "start 返回错误 %s" % str(baseline["errors"]))
	var baseline_info := _case14_landing(baseline)
	_check("14 基准局观测到落地爆炸（几何前提）", bool(baseline_info["found"]), "未找到 fireball 命中事件")
	if not bool(baseline_info["found"]):
		return
	var baseline_hits: Array = baseline_info["damaged"]
	_check("14 零半径落点落在敌人身体圆内即命中", baseline_hits.has("t_runner"),
			"实际受伤 %s" % str(baseline_hits))

	var west_distance := float(baseline_info["distance_west"])
	_check("14 其余敌人明显在零半径范围外（几何前提）", west_distance > 1.0, "距落点 %.4f" % west_distance)
	var boundary_radius := west_distance - 0.3
	_check("14 边界半径为正（几何前提）", boundary_radius > 0.05, "边界半径 %.4f" % boundary_radius)
	if boundary_radius <= 0.05:
		return

	# 边界: 圆心距正好等于 aoe + 半径 -> 必须命中（<= 含边界）。
	var boundary := _case14_play(boundary_radius)
	_check("14 边界局开局成功", bool(boundary["ok"]), "start 返回错误 %s" % str(boundary["errors"]))
	var boundary_hits: Array = _case14_landing(boundary)["damaged"]
	_check("14 圆刚好与身体圆相交（边界 <=）仍命中", boundary_hits.has("b_west"),
			"实际受伤 %s" % str(boundary_hits))
	_check("14 边界局里更远的敌人不受伤", not boundary_hits.has("b_south") and not boundary_hits.has("b_east"),
			"实际受伤 %s" % str(boundary_hits))
	_case14_generic_check("14 边界局伤害集合与几何一致", boundary, boundary_radius)

	# 刚好不相交: 圆心距比 aoe + 半径 大 0.01 -> 不命中（> 不含）。
	var outside := _case14_play(boundary_radius - 0.01)
	_check("14 刚好不相交局开局成功", bool(outside["ok"]), "start 返回错误 %s" % str(outside["errors"]))
	var outside_hits: Array = _case14_landing(outside)["damaged"]
	_check("14 刚好不相交（>）不受伤", not outside_hits.has("b_west"), "实际受伤 %s" % str(outside_hits))
	_case14_generic_check("14 刚好不相交局伤害集合与几何一致", outside, boundary_radius - 0.01)

	# 大范围: 多人等额受伤、友军 0 伤害、无人数上限。
	var wide := _case14_play(5.0)
	_check("14 大范围局开局成功", bool(wide["ok"]), "start 返回错误 %s" % str(wide["errors"]))
	var wide_info := _case14_landing(wide)
	var wide_hits: Array = wide_info["damaged"]
	_int_eq("14 范围内多个敌人等额受伤，无人数上限（4 人）", wide_hits.size(), 4)
	var amounts: Array = wide_info["amounts"]
	var equal_amount := amounts.size() > 0
	for amount in amounts:
		if absf(float(amount) - 2.0) > TOL:
			equal_amount = false
	_check("14 每个受伤敌人的伤害额相同且等于法师伤害", equal_amount, "实际 %s" % str(amounts))
	var friendly_hit := false
	for unit_id in wide_hits:
		if _team_of(wide_info["snapshot"], String(unit_id)) == "red":
			friendly_hit = true
	_check("14 友军在范围内受伤为 0", not friendly_hit, "受伤名单 %s" % str(wide_hits))
	var friendly_inside := _inside_aoe(wide_info["center"], 5.0, wide_info["snapshot"], "a_decoy")
	friendly_inside = friendly_inside and _inside_aoe(wide_info["center"], 5.0, wide_info["snapshot"], "p_mage")
	_check("14 友军确实处于 AOE 范围内（几何前提）", friendly_inside, "友军不在范围内，该断言无意义")
	_case14_generic_check("14 大范围局伤害集合与几何一致", wide, 5.0)


func _case14_play(aoe_radius: float) -> Dictionary:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("a_decoy", "red", "tank", 4, 3),
		_place("p_mage", "red", "mage", 1, 2),
		_place("t_runner", "blue", "warrior", 3, 2),
		_place("b_east", "blue", "tank", 7, 2),
		_place("b_south", "blue", "tank", 6, 4),
		_place("b_west", "blue", "tank", 2, 0),
	]
	var definitions := _defs()
	_set_class(definitions, "mage", {
		"range": 3.0, "windup": 0.3, "backswing": 0.2, "attack_interval": 1.8,
		"projectile_speed": 4.0, "aoe_radius": aoe_radius, "damage": 2.0, "move_speed": 6.0
	})
	_set_class(definitions, "tank", {"range": 3.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "warrior", {"range": 0.0, "move_speed": 1.8, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {"timeout": 60.0})
	var record := _advance_rec(sim, 80)
	return {"ok": errors.is_empty(), "errors": errors, "rec": record}


## 从一个 AOE 局里取出落点、落地当 tick 的快照、受伤者名单与到 b_west 的圆心距。
func _case14_landing(play: Dictionary) -> Dictionary:
	var record: Dictionary = play["rec"]
	var events: Array = record["events"]
	var center := Vector2.ZERO
	var landing_tick := -1
	for event in events:
		if String(event.get("type", "")) != "hit":
			continue
		if String(event.get("kind", "")) != "fireball":
			continue
		center = event["position"]
		landing_tick = int(event["tick"])
		break
	if landing_tick < 0:
		return {
			"found": false, "damaged": [], "amounts": [], "center": Vector2.ZERO,
			"snapshot": {}, "distance_west": 0.0, "tick": -1
		}
	var snapshot := _snap_at(record, landing_tick)
	var damaged: Array = []
	var amounts: Array = []
	for event in events:
		if String(event.get("type", "")) != "damage":
			continue
		if String(event.get("source_id", "")) != "p_mage":
			continue
		if int(event["tick"]) != landing_tick:
			continue
		damaged.append(String(event["target_id"]))
		amounts.append(float(event["amount"]))
	var distance_west := 0.0
	var west := _unit(snapshot, "b_west")
	if not west.is_empty():
		distance_west = center.distance_to(west["position"])
	return {
		"found": true, "damaged": damaged, "amounts": amounts, "center": center,
		"snapshot": snapshot, "distance_west": distance_west, "tick": landing_tick
	}


## 通用谓词：受 AOE 伤害的蓝方集合 == 圆心距 <= aoe + 半径 的蓝方集合。
func _case14_generic_check(label: String, play: Dictionary, aoe_radius: float) -> void:
	var info := _case14_landing(play)
	if not bool(info["found"]):
		_check(label, false, "未找到落地爆炸")
		return
	var snapshot: Dictionary = info["snapshot"]
	var center: Vector2 = info["center"]
	var damaged: Array = info["damaged"]
	var expected: Array = []
	for unit in snapshot.get("units", []):
		if String(unit["team"]) != "blue":
			continue
		if float(unit["hp"]) <= 0.0:
			continue
		if _inside_aoe(center, aoe_radius, snapshot, String(unit["id"])):
			expected.append(String(unit["id"]))
	var same := damaged.size() == expected.size()
	for unit_id in expected:
		if not damaged.has(unit_id):
			same = false
	_check(label, same, "期望受伤 %s 实际 %s" % [str(expected), str(damaged)])


# ---------------------------------------------------------------- 用例 15

## 箭追踪目标；目标在飞行中被第三方击杀则箭消失，不转移目标。
##
## 构造要点：第三方 k_killer 是**远程**且开局即在射程内（不开位移、不会停在射程边界），
## 用火球在 tick4 打死目标；p_archer 的箭（速度 3，需 40 tick）此时仍在飞行。
func _case_15_arrow_vanishes_with_dead_target() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("b_wide", "blue", "tank", 7, 4),
		_place("k_killer", "red", "mage", 4, 2),
		_place("p_archer", "red", "archer", 1, 2),
		_place("t_victim", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 3.0, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 5.0, "projectile_speed": 3.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "mage", {
		"range": 5.0, "windup": 0.0, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 1.5, "damage": 500.0, "projectile_speed": 15.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {"range": 5.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "tank", {"range": 10.0, "move_speed": 1.5, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("15 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 12)
	var snaps: Array = record["snaps"]
	if DEBUG_TRACE:
		_debug_trace(record, ["p_archer", "k_killer", "t_victim"], 10)
		_debug_events(record["events"])

	var spawns := _events_from(record["events"], "projectile_spawn", "p_archer")
	_int_eq("15 箭已发射（时序前提）", spawns.size(), 1)
	if spawns.is_empty():
		return
	var arrow_id := String(spawns[0]["projectile_id"])
	var victim_death_tick := -1
	for event in _events_of(record["events"], "death"):
		if String(event.get("unit_id", "")) == "t_victim":
			victim_death_tick = int(event["tick"])
	_check("15 目标在箭飞行中被第三方击杀（几何前提）", victim_death_tick >= 1 and victim_death_tick <= 8,
			"死亡 tick %d" % victim_death_tick)
	if victim_death_tick < 1:
		return
	var arrow_flew := false
	for index in range(1, victim_death_tick):
		if not _projectile_by_id(snaps[index], arrow_id).is_empty():
			arrow_flew = true
	_check("15 击杀前箭仍在飞行（时序前提）", arrow_flew, "未观测到箭在飞行")
	# 死亡发生在 tick 末尾（伤害统一结算），箭头在下一个 tick 的弹体推进里才清理。
	var vanish_tick := mini(victim_death_tick + 1, snaps.size() - 1)
	_check("15 目标死亡后箭消失", _projectile_by_id(snaps[vanish_tick], arrow_id).is_empty(),
			"tick %d 时箭仍存在于快照中（未清理）" % vanish_tick)
	_int_eq("15 箭没有产生 hit", _events_from(record["events"], "hit", "p_archer").size(), 0)
	_int_eq("15 箭没有造成任何伤害（不转移目标）", _damage_targets(record["events"], "p_archer").size(), 0)


# ---------------------------------------------------------------- 用例 16

## 施法者死后弹体继续飞行并正常结算（含法师死后落地爆炸）。
func _case_16_projectile_after_owner_death() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("p_mage", "red", "mage", 1, 2),
		_place("k_archer", "blue", "archer", 6, 1),
		_place("t_blue", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "mage", {
		"range": 3.0, "windup": 0.0, "backswing": 0.2, "attack_interval": 1.8,
		"projectile_speed": 3.0, "aoe_radius": 1.0, "damage": 7.0, "move_speed": 6.0
	})
	_set_class(definitions, "archer", {
		"range": 5.0, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 500.0, "projectile_speed": 30.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {"range": 5.0, "move_speed": 1.5, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("16 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_record_until_finished(sim, 400)
	var events: Array = record["events"]

	var death_tick := -1
	for event in _events_of(events, "death"):
		if String(event.get("unit_id", "")) == "p_mage":
			death_tick = int(event["tick"])
	_check("16 施法者在弹体飞行中死亡（几何前提）", death_tick >= 1 and death_tick <= 20,
			"死亡 tick %d" % death_tick)
	var spawns := _events_from(events, "projectile_spawn", "p_mage")
	_check("16 死亡前已发射弹体", spawns.size() >= 1, "实际 %d 条发射事件" % spawns.size())
	if spawns.is_empty():
		return
	var projectile_id := String(spawns[0]["projectile_id"])
	_check("16 施法者死后弹体仍在飞行",
			death_tick >= 0 and not _projectile_by_id(_snap_at(record, death_tick), projectile_id).is_empty(),
			"死亡 tick %d 时弹体已消失" % death_tick)
	_str_eq("16 施法者死亡当 tick 对局未立即结束",
			String(_snap_at(record, death_tick)["status"]) if death_tick >= 0 else "<none>", "running")

	var fireball_hits := 0
	var fireball_hit_tick := -1
	for event in _events_of(events, "hit"):
		if String(event.get("kind", "")) != "fireball":
			continue
		fireball_hits += 1
		fireball_hit_tick = int(event["tick"])
	_int_eq("16 死后弹体仍落地爆炸", fireball_hits, 1)
	var damage_targets := _damage_targets(events, "p_mage")
	_check("16 死后弹体仍结算伤害（唯一受害者是被锁定的蓝方目标）",
			damage_targets.size() == 1 and String(damage_targets[0]) == "t_blue",
			"实际受伤 %s" % str(damage_targets))
	var damage_ticks := _event_ticks(events, "damage", "p_mage")
	_check("16 伤害发生在施法者死亡之后", damage_ticks.size() >= 1 and int(damage_ticks[0]) > death_tick,
			"伤害 tick %s 死亡 tick %d" % [str(damage_ticks), death_tick])
	_check("16 爆炸发生在死亡之后", fireball_hit_tick > death_tick,
			"爆炸 tick %d 死亡 tick %d" % [fireball_hit_tick, death_tick])
	_near("16 目标掉到 hp = max_hp - 法师伤害", _hp(record["snap"], "t_blue"), 180.0 - 7.0, TOL)
	_str_eq("16 红方全灭后结果正确", String(record["snap"]["result"]), "blue")
	_int_eq("16 只发布一条 result 事件", _events_of(events, "result").size(), 1)


# ---------------------------------------------------------------- 用例 17

## 同刻互杀判平局：双方都收到死亡，result == "draw"。
func _case_17_simultaneous_mutual_kill() -> void:
	var map := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements := [
		_place("r_duel", "red", "warrior", 1, 1),
		_place("b_duel", "blue", "warrior", 2, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 100.0, "damage": 500.0, "range": 0.5, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("17 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 3)
	var events: Array = record["events"]
	var deaths := _events_of(events, "death")
	_int_eq("17 双方都收到死亡事件", deaths.size(), 2)
	var same_tick := deaths.size() == 2 and int(deaths[0]["tick"]) == int(deaths[1]["tick"])
	_check("17 双方在同一 tick 死亡", same_tick, "死亡 tick %s" % str(_event_ticks(events, "death")))
	var snapshot: Dictionary = _last_snap(record)
	_str_eq("17 同刻互杀判平局", String(snapshot["result"]), "draw")
	_str_eq("17 状态 finished", String(snapshot["status"]), "finished")
	_int_eq("17 只发布一条 result 事件", _events_of(events, "result").size(), 1)


# ---------------------------------------------------------------- 用例 18

## 在途弹体：一方最后单位死亡不立即结束；弹体结算后结果正确。
func _case_18_projectile_posthumous_kill() -> void:
	# 18a：1v1，蓝方最后单位死后火球反杀红方 -> 双方全灭，结果 draw。
	var map := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements := [
		_place("r_killer", "red", "warrior", 1, 1),
		_place("t_mage", "blue", "mage", 2, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 100.0, "damage": 500.0, "range": 0.5, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	_set_class(definitions, "mage", {
		"hp": 100.0, "damage": 500.0, "range": 5.0, "windup": 0.0,
		"backswing": 0.2, "attack_interval": 1.8, "move_speed": 1.5,
		"projectile_speed": 2.0, "aoe_radius": 1.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("18a 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var first: Dictionary = _snap_at(_advance_rec(sim, 1), 0)
	_int_eq("18a 蓝方最后单位已死亡", _alive_count(first, "blue"), 0)
	_int_eq("18a 红方仍存活", _alive_count(first, "red"), 1)
	_int_eq("18a 在途弹体存在", _projectiles_of(first).size(), 1)
	_str_eq("18a 不立即结束", String(first["status"]), "running")
	var finish := _advance_until_finished(sim, 400)
	_str_eq("18a 弹体结算后结果正确", String(finish["snap"]["result"]), "draw")
	_str_eq("18a 状态 finished", String(finish["snap"]["status"]), "finished")
	_int_eq("18a 只发布一条 result 事件", _events_of(finish["events"], "result").size(), 1)
	_check("18a 弹体确实造成了反杀伤害", _damage_targets(finish["events"], "t_mage").has("r_killer"),
			"实际 %s" % str(_damage_targets(finish["events"], "t_mage")))

	# 18b：蓝方仍有存活单位 -> 死后弹体反杀后蓝方获胜（覆盖“允许死后反杀”）。
	var map_b := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements_b := [
		_place("b_survivor", "blue", "tank", 3, 1),
		_place("r_killer", "red", "warrior", 1, 1),
		_place("t_mage", "blue", "mage", 2, 1),
	]
	var definitions_b := _defs()
	_set_class(definitions_b, "warrior", {
		"hp": 100.0, "damage": 500.0, "range": 0.5, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	_set_class(definitions_b, "mage", {
		"hp": 100.0, "damage": 500.0, "range": 5.0, "windup": 0.0,
		"backswing": 0.2, "attack_interval": 1.8, "move_speed": 1.5,
		"projectile_speed": 2.0, "aoe_radius": 1.0
	})
	_set_class(definitions_b, "tank", {"hp": 300.0, "damage": 0.0, "range": 5.0, "move_speed": 1.5})
	var sim_b = Sim.new()
	var errors_b: Array = sim_b.start(map_b, placements_b, definitions_b, {})
	_check("18b 开局成功", errors_b.is_empty(), "start 返回错误 %s" % str(errors_b))
	var finish_b := _advance_until_finished(sim_b, 400)
	_str_eq("18b 在途弹体反杀后蓝方获胜", String(finish_b["snap"]["result"]), "blue")
	_check("18b 红方确实被死后弹体击杀", _damage_targets(finish_b["events"], "t_mage").has("r_killer"),
			"实际 %s" % str(_damage_targets(finish_b["events"], "t_mage")))


# ---------------------------------------------------------------- 用例 19

## 超时判平局：固定截止 tick 后 finished + draw，且覆盖未结算弹体。
func _case_19_timeout_draw() -> void:
	var map := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements := [
		_place("p_wait", "red", "mage", 1, 1),
		_place("t_wait", "blue", "warrior", 2, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "mage", {
		"range": 5.0, "windup": 0.0, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 1.5, "damage": 0.0, "projectile_speed": 1.0, "aoe_radius": 1.0
	})
	_set_class(definitions, "warrior", {
		"range": 5.0, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 1.5, "damage": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {"timeout": 0.05})
	_check("19 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 5)
	var result_ticks := _event_ticks(record["events"], "result")
	_check("19 超时只发布一条 result 事件", result_ticks.size() == 1, "实际 %s" % str(result_ticks))
	if result_ticks.size() != 1:
		return
	var result_tick := int(result_ticks[0])
	# 0.05s = 3 tick；允许 ±1 tick 量化误差。
	_check("19 结算发生在固定截止 tick", result_tick >= 2 and result_tick <= 3, "实际 tick %d" % result_tick)
	var at_finish: Dictionary = _snap_at(record, result_tick)
	_str_eq("19 截止后状态 finished", String(at_finish["status"]), "finished")
	_str_eq("19 双方无法互相击杀时判平局", String(at_finish["result"]), "draw")
	_check("19 超时覆盖未结算弹体（弹体仍留在快照中）", _projectiles_of(at_finish).size() >= 1,
			"实际弹体数 %d" % _projectiles_of(at_finish).size())
	_int_eq("19 超时前弹体没有结算伤害", _damage_targets(record["events"], "p_wait").size(), 0)
	var extra := _advance_rec(sim, 5)
	_int_eq("19 finished 后 step 不改变 tick", int(_last_snap(extra)["tick"]), int(at_finish["tick"]))
	_int_eq("19 finished 后不再产生事件", extra["events"].size(), 0)


# ---------------------------------------------------------------- 用例 20

## 只结算一次：result 恰好 1 条；finished 之后 step() 不再改变状态。
func _case_20_single_result_event() -> void:
	var map := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements := [
		_place("r_duel", "red", "warrior", 1, 1),
		_place("b_duel", "blue", "warrior", 2, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 100.0, "damage": 500.0, "range": 0.5, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("20 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_until_finished(sim, 100)
	_int_eq("20 result 事件恰好 1 条", _events_of(record["events"], "result").size(), 1)
	_check("20 对局确实已结束（前提）", String(record["snap"]["status"]) == "finished",
			"实际 %s" % String(record["snap"]["status"]))

	var extra_events: Array = []
	var frozen := true
	var frozen_detail := ""
	for _index in 8:
		sim.step()
		extra_events.append_array(sim.drain_events())
		var current: Dictionary = sim.snapshot()
		if str(current) != str(record["snap"]):
			frozen = false
			frozen_detail = "step 后快照发生变化：%s" % str(current)
	_int_eq("20 finished 后不再产生任何事件", extra_events.size(), 0)
	_check("20 finished 后 tick/units 全部冻结", frozen, frozen_detail)
	var all_events: Array = record["events"] + extra_events
	_int_eq("20 result 事件仍然只有 1 条", _events_of(all_events, "result").size(), 1)


# ---------------------------------------------------------------- 用例 21

## 重置后重跑与独立实例重跑的事件序列完全一致（确定性）。
func _case_21_reset_and_determinism() -> void:
	var reused = Sim.new()
	var first := _play_determinism(reused)
	_check("21 第一局开局成功", bool(first["ok"]), "start 返回错误 %s" % str(first["errors"]))
	var second := _play_determinism(reused)
	_check("21 同实例重置后开局成功", bool(second["ok"]), "start 返回错误 %s" % str(second["errors"]))
	_check("21 同一实例重置后事件序列完全相同", str(first["signature"]) == str(second["signature"]),
			"第一局 %d 事件 / 第二局 %d 事件" % [first["events"].size(), second["events"].size()])
	_str_eq("21 重置后最终结果一致", String(first["snap"]["result"]), String(second["snap"]["result"]))

	var third := _play_determinism(Sim.new())
	_check("21 独立实例事件序列与重置后完全一致", str(first["signature"]) == str(third["signature"]),
			"第一局 %d 事件 / 独立实例 %d 事件" % [first["events"].size(), third["events"].size()])
	_check("21 事件序列足够有信息量（前提）", first["events"].size() >= 20
			and not _events_of(first["events"], "attack").is_empty()
			and not _events_of(first["events"], "death").is_empty()
			and not _events_of(first["events"], "result").is_empty(),
			"事件数 %d" % first["events"].size())


func _play_determinism(sim) -> Dictionary:
	var map: Dictionary = Config.map_by_id("normal")
	var placements := [
		_place("r_mage", "red", "mage", 1, 1),
		_place("r_war", "red", "warrior", 2, 1),
		_place("b_arch", "blue", "archer", 8, 1),
		_place("b_tank", "blue", "tank", 7, 1),
	]
	var errors: Array = sim.start(map, placements, _defs(), {"timeout": 60.0})
	var result := _advance_until_finished(sim, 4000)
	return {
		"ok": errors.is_empty(), "errors": errors, "events": result["events"],
		"snap": result["snap"], "signature": _signature(result["events"])
	}


func _signature(events: Array) -> Array:
	var lines: Array = []
	for event in events:
		lines.append("%d|%s|%s|%s|%s|%s|%.3f" % [
			int(event.get("tick", -1)),
			String(event.get("type", "")),
			String(event.get("source_id", "")),
			String(event.get("target_id", "")),
			String(event.get("unit_id", "")),
			String(event.get("projectile_id", "")),
			float(event.get("amount", 0.0))
		])
	return lines


# ---------------------------------------------------------------- 用例 22

## class_id 决定攻击形态：mage=fireball、archer=arrow、tank/warrior=melee。
func _case_22_attack_kind_by_class_id() -> void:
	_case_22_mage_zero_aoe()
	_case_22_archer_positive_aoe()
	_case_22_melee_with_projectile_speed()


## 22a：mage 的 aoe_radius=0 仍能开局，形态仍是 fireball，零半径落点仍命中身体圆内的敌人。
func _case_22_mage_zero_aoe() -> void:
	var map := _make_map(4, 3, ["0000", "1122", "0000"])
	var placements := [
		_place("p_mage", "red", "mage", 1, 1),
		_place("t_blue", "blue", "warrior", 2, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "mage", {
		"range": 3.0, "windup": 0.0, "backswing": 0.2, "attack_interval": 1.8,
		"projectile_speed": 4.0, "aoe_radius": 0.0, "damage": 7.0, "move_speed": 6.0
	})
	_set_class(definitions, "warrior", {"range": 5.0, "move_speed": 1.5, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("22a mage 的 aoe_radius=0 仍可开局", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 60)
	var spawns := _events_from(record["events"], "projectile_spawn", "p_mage")
	_int_eq("22a 释放出弹体（时序前提）", spawns.size(), 1)
	if spawns.is_empty():
		return
	_str_eq("22a aoe_radius=0 的 mage 形态仍是 fireball", String(spawns[0]["kind"]), "fireball")
	_int_eq("22a 快照里的弹体 kind 为 fireball",
			_projectiles_of(_snap_at(record, int(spawns[0]["tick"])), "fireball").size(), 1)
	var hit_kinds: Array = []
	for event in _events_of(record["events"], "hit"):
		hit_kinds.append(String(event.get("kind", "")))
	_check("22a 命中事件的 kind 为 fireball", hit_kinds.has("fireball"), "实际 %s" % str(hit_kinds))
	_near("22a 零半径落点落在敌人身体圆内仍命中", _hp(_last_snap(record), "t_blue"), 180.0 - 7.0, TOL)


## 22b：archer 的 aoe_radius>0 形态仍是 arrow，且不做溅射。
func _case_22_archer_positive_aoe() -> void:
	var map := _make_map(4, 3, ["1122", "1122", "1122"])
	var placements := [
		_place("p_arch", "red", "archer", 1, 1),
		_place("t_blue", "blue", "warrior", 2, 1),
		_place("b_bystander", "blue", "warrior", 2, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 3.0, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 7.0, "projectile_speed": 7.0, "aoe_radius": 1.0
	})
	_set_class(definitions, "warrior", {"range": 5.0, "move_speed": 1.5, "damage": 0.0})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("22b archer 的 aoe_radius>0 可开局", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 30)
	var spawns := _events_from(record["events"], "projectile_spawn", "p_arch")
	_check("22b 释放出弹体（时序前提）", spawns.size() >= 1, "实际 %d 条" % spawns.size())
	if spawns.is_empty():
		return
	_str_eq("22b aoe_radius>0 的 archer 形态仍是 arrow", String(spawns[0]["kind"]), "arrow")
	var arrow_kinds: Array = []
	for projectile in _snap_at(record, int(spawns[0]["tick"])).get("projectiles", []):
		arrow_kinds.append(String(projectile["kind"]))
	_check("22b 快照里的弹体 kind 为 arrow", arrow_kinds.has("arrow"), "实际 %s" % str(arrow_kinds))
	var damaged := _damage_targets(record["events"], "p_arch")
	_check("22b arrow 只命中锁定目标（无视 aoe_radius 溅射）",
			damaged.size() == 1 and String(damaged[0]) == "t_blue", "实际受伤 %s" % str(damaged))
	_near("22b 旁边的敌人没有受到溅射伤害", _hp(_last_snap(record), "b_bystander"), 180.0, TOL)


## 22c：tank/warrior 的 projectile_speed>0 仍是 melee，不产生弹体。
func _case_22_melee_with_projectile_speed() -> void:
	var map := _make_map(4, 3, ["1122", "1122", "1122"])
	var placements := [
		_place("tank_red", "red", "tank", 1, 1),
		_place("war_red", "red", "warrior", 1, 2),
		_place("tank_blue", "blue", "tank", 2, 1),
		_place("war_blue", "blue", "warrior", 2, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "tank", {
		"range": 0.5, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 1.5, "damage": 1.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {
		"range": 0.5, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 1.5, "damage": 1.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("22c tank/warrior 配置 projectile_speed>0 可开局", errors.is_empty(),
			"start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 5)
	_int_eq("22c 近战职业不产生任何弹体", _events_of(record["events"], "projectile_spawn").size(), 0)
	var melee_sources: Array = []
	for event in _events_of(record["events"], "hit"):
		if String(event.get("kind", "")) == "melee":
			melee_sources.append(String(event.get("source_id", "")))
	_check("22c tank 的形态仍为 melee", melee_sources.has("tank_red"), "melee 来源 %s" % str(melee_sources))
	_check("22c warrior 的形态仍为 melee", melee_sources.has("war_red"), "melee 来源 %s" % str(melee_sources))
	_int_eq("22c 弹体列表始终为空", _projectiles_of(_last_snap(record)).size(), 0)


# ---------------------------------------------------------------- 用例 23

## 23（严格解释）：追到射程边界的近战单位不应永久停滞。
##
## 契约没有规定“射程边界”的浮点容差，但“单位贴到射程后永远不再攻击”是可观测的功能缺陷。
## 实测 battle_sim 用 EPSILON=1e-9 判射程，而 Vector2 是单精度（~1e-7）：移动 clamp 正好停在
## 射程上时，若舍入让它落在射程外 ~2.4e-8，之后每 tick 的移动量（=gap）小于坐标分辨率
## （~4.8e-7），位置逐 tick 完全不变 -> 永远不满足射程条件 -> 永远不攻击。
## 真实运行证据：r_killer phase 恒为 moving，边缘距离冻结在 0.500000023841858（射程 0.5），
## 120 tick 内 0 次 attack，t_victim hp 未变。
func _case_23_range_boundary_stall() -> void:
	var map := _make_map(8, 5, _repeat_rows("11221122", 5))
	var placements := [
		_place("b_wide", "blue", "mage", 7, 4),
		_place("p_archer", "red", "archer", 1, 2),
		_place("r_killer", "red", "tank", 4, 1),
		_place("t_victim", "blue", "warrior", 3, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": 3.0, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 0.0, "projectile_speed": 3.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "tank", {
		"range": 0.5, "windup": 0.0, "backswing": 0.15, "attack_interval": 1.2,
		"move_speed": 6.0, "damage": 500.0
	})
	_set_class(definitions, "warrior", {"range": 5.0, "move_speed": 1.5, "damage": 0.0})
	_set_class(definitions, "mage", {
		"range": 10.0, "windup": 0.2, "backswing": 0.2, "attack_interval": 1.8,
		"move_speed": 1.5, "damage": 0.0, "projectile_speed": 5.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {})
	_check("23 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	var record := _advance_rec(sim, 120)
	var snaps: Array = record["snaps"]
	if DEBUG_TRACE:
		_debug_trace(record, ["r_killer", "t_victim"], 12)
		_debug_edge_precise(record, "r_killer", "t_victim", 12)

	var early_attacks: Array = []
	for event in _events_from(record["events"], "attack", "r_killer"):
		if int(event["tick"]) <= 60:
			early_attacks.append(event)
	var frozen_tail := true
	for index in range(60, snaps.size()):
		if _pos(snaps[index], "r_killer") != _pos(snaps[index - 1], "r_killer"):
			frozen_tail = false
	var last: Dictionary = _last_snap(record)
	_check("23 贴近射程的近战单位应能攻击（60 tick 内至少一次）", early_attacks.size() >= 1,
			"0 次 attack；phase=%s 边缘距离=%.9f 射程=%.9f hp(t_victim)=%.1f 位置自 tick60 起冻结=%s" % [
				_phase(last, "r_killer"), _edge_units(last, "r_killer", "t_victim"),
				_range_of(last, "r_killer"), _hp(last, "t_victim"), str(frozen_tail)
			])
