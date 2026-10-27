extends SceneTree

## 战斗核心对称性 / 随机索敌回归（random_seed + target_epsilon 增量契约）。
##
## 运行：
##   Godot_v4.7.2-stable_win64_console.exe --headless --path <REPO> \
##       --script res://tests/battle_core/test_battle_core_symmetry.gd
##
## 只通过公开 API 驱动：start() / step() / snapshot() / drain_events()。
## 不写文件、不读时钟、不使用随机数；断言失败不中断，末尾汇总。
##
## 覆盖增量契约：
##   options.random_seed:int 默认 0（核心不得读时钟）；options.target_epsilon:float 默认 1e-5，
##   必须正有限；snapshot() 回显两键。索敌：先求存活敌人最小身体边缘距离 min_distance，
##   候选集 = {d | d - min_distance < target_epsilon}，候选内均匀随机；仅在重新索敌时抽样，
##   射程内锁定不重抽。移动：一个 tick 内先算全部意图再统一提交（不得边算边改）。

const Sim = preload("res://scripts/battle_core/battle_sim.gd")
const Config = preload("res://scripts/battle_core/battle_config.gd")

const STEP := 1.0 / 60.0
const POS_TOL := 1e-5      # Vector2 是单精度，几何比较用 1e-5 量级
const HP_TOL := 1e-4       # hp 量级 ~1e2，单精度相对误差 ~1e-5 量级
const EPS_DEFAULT := 1e-5
const EPS_TOL := 1e-12

var _passed := 0
var _failed := 0
var _fail_lines: Array = []
var _map_serial := 0


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("== battle core symmetry / random targeting tests ==")
	_case_01_mirror_symmetry()
	_case_02_initial_frame_mirror()
	_case_03_id_and_order_independence()
	_case_04_seed_reproducible()
	_case_05_seed_drives_choice()
	_case_06_epsilon_window()
	_case_07_lock_no_resample()
	_case_08_invalid_options_keep_state()
	_case_08b_rejected_start_does_not_touch_rng()
	_case_09_default_options()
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
			"期望 %.9f ±%.9f 实际 %.9f" % [expected, tolerance, actual])


func _int_eq(label: String, actual: int, expected: int) -> void:
	_check(label, actual == expected, "期望 %d 实际 %d" % [expected, actual])


func _str_eq(label: String, actual: String, expected: String) -> void:
	_check(label, actual == expected, "期望 %s 实际 %s" % [expected, actual])


func _make_map(width: int, height: int, rows: Array) -> Dictionary:
	_map_serial += 1
	return {
		"id": "sym_map_%d" % _map_serial,
		"name": "对称性测试场地 %d" % _map_serial,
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


func _advance_rec(sim, ticks: int) -> Dictionary:
	var events: Array = []
	var snaps: Array = []
	for _index in ticks:
		sim.step()
		events.append_array(sim.drain_events())
		snaps.append(sim.snapshot())
	return {"events": events, "snaps": snaps}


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


func _target(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return "<missing>"
	return String(unit["target_id"])


func _phase(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return "<missing>"
	return String(unit["phase"])


func _class_of(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return "<missing>"
	return String(unit["class_id"])


func _team_of(snapshot: Dictionary, unit_id: String) -> String:
	var unit := _unit(snapshot, unit_id)
	if unit.is_empty():
		return "<missing>"
	return String(unit["team"])


func _alive_count(snapshot: Dictionary, team: String) -> int:
	var count := 0
	for unit in snapshot.get("units", []):
		if String(unit["team"]) == team and float(unit["hp"]) > 0.0:
			count += 1
	return count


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


func _unique_count(values: Array) -> int:
	var seen := {}
	for value in values:
		seen[String(value)] = true
	return seen.size()


## 读取 snapshot 的增量字段；缺失返回 null（便于断言“键必须存在”）。
func _field(snapshot: Dictionary, key: String) -> Variant:
	return snapshot.get(key, null)


func _has_field(snapshot: Dictionary, key: String) -> bool:
	return snapshot.has(key)


## 部署格 -> 角色标签（不含 id，用于“ID 无关”比较）。
func _role_map(placements: Array) -> Dictionary:
	var roles := {}
	for placement in placements:
		var position: Vector2 = placement["position"]
		roles[String(placement["id"])] = "%s@%d,%d" % [
			String(placement["team"]), int(floor(position.x)), int(floor(position.y))
		]
	return roles


## float32 位置的镜像判据：绝对 1e-5 + 相对 1e-5（乘以坐标量级）。
## 说明：镜像两侧坐标量级不同（一侧 ~2-4，另一侧 ~9-11），单精度逐步累加会带来
## ~steps*float32_eps 的差异（实测 600 tick 内 ~3e-5）；而真正的“顺序依赖/不对称”
## 至少是 1 个移动步长（0.025），两者相差 2~3 个数量级，判据不会掩盖真实缺陷。
func _mirror_ok(actual: Vector2, expected_mirror: Vector2) -> bool:
	return actual.distance_to(expected_mirror) <= POS_TOL * (1.0 + maxf(absf(expected_mirror.x), maxf(absf(actual.x), absf(expected_mirror.y))))


## 上述判据的归一化偏差（<=1 视为通过），便于在失败信息里给出可读数值。
func _mirror_ratio(actual: Vector2, expected_mirror: Vector2) -> float:
	var magnitude := 1.0 + maxf(absf(expected_mirror.x), maxf(absf(actual.x), absf(expected_mirror.y)))
	return actual.distance_to(expected_mirror) / (POS_TOL * magnitude)


## “无等距歧义”前提：每个存活单位到存活敌人的最近与次近边缘距离至少相差 margin。
## 返回空串表示通过，否则返回可读的违例描述（带上出错 tick）。
func _ambiguity_violation(snapshot: Dictionary, tick: int, margin: float) -> String:
	for unit in snapshot.get("units", []):
		if float(unit["hp"]) <= 0.0:
			continue
		var unit_team := String(unit["team"])
		var unit_position: Vector2 = unit["position"]
		var unit_radius := float(unit["radius"])
		var edges: Array = []
		for other in snapshot.get("units", []):
			if String(other["team"]) == unit_team:
				continue
			if float(other["hp"]) <= 0.0:
				continue
			edges.append(_edge_between(unit_position, unit_radius, other["position"], float(other["radius"])))
		if edges.size() < 2:
			continue
		edges.sort()
		var gap := float(edges[1]) - float(edges[0])
		if gap < margin:
			return "tick %d 单位 %s 最近 %.9f 次近 %.9f 差 %.9f < %.9f（存在等距/近距歧义）" % [
				tick, String(unit["id"]), float(edges[0]), float(edges[1]), gap, margin
			]
	return ""


# ---------------------------------------------------------------- 用例 1

## 左右镜像阵型（**专门构造的无等距歧义阵型**）：逐帧 position/hp 镜像一致，最终 result 对称。
##
## 地图关于 x = 6 镜像；红 (1,1)(2,2) 与蓝 (10,1)(9,2) 互为镜像。
## 对角布阵：r(1,1) 追 b(9,2)，b(9,2) 去追 r(2,2)（方向不是同一条直线），
## 所以这套阵型同时能暴露“边算边改”（遍历顺序影响）——同排共线的阵型暴露不了。
## 另外全程断言“最近与次近敌人边缘距离差 >= 1e-3”，保证没有等距歧义污染镜像结论。
func _case_01_mirror_symmetry() -> void:
	var map := _make_map(12, 5, ["000000000000", "010000000020", "001000000200", "000000000000", "000000000000"])
	var placements := [
		_place("b_near", "blue", "warrior", 10, 1),
		_place("r_near", "red", "warrior", 1, 1),
		_place("b_diag", "blue", "warrior", 9, 2),
		_place("r_diag", "red", "warrior", 2, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 180.0, "damage": 90.0, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {
		"random_seed": 1, "target_epsilon": EPS_DEFAULT, "retarget_interval": 0.5
	})
	_check("1 镜像阵型开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	if not errors.is_empty():
		return
	var record := _advance_rec(sim, 600)
	var snaps: Array = record["snaps"]
	var pairs := [["r_near", "b_near"], ["r_diag", "b_diag"]]

	var worst_ratio := 0.0
	var worst_absolute := 0.0
	var worst_position_detail := ""
	var worst_hp := 0.0
	var phase_mismatch := ""
	var ambiguity := ""
	for index in snaps.size():
		var frame: Dictionary = snaps[index]
		var violation := _ambiguity_violation(frame, index, 1e-3)
		if violation != "" and ambiguity == "":
			ambiguity = violation
		for pair in pairs:
			var red_id := String(pair[0])
			var blue_id := String(pair[1])
			var red_position := _pos(frame, red_id)
			var blue_position := _pos(frame, blue_id)
			var mirrored := Vector2(12.0 - red_position.x, red_position.y)
			var ratio := _mirror_ratio(blue_position, mirrored)
			if ratio > worst_ratio:
				worst_ratio = ratio
				worst_absolute = blue_position.distance_to(mirrored)
				worst_position_detail = "最差在 tick %d：%s=%s 期望镜像 %s，实际 %s=%s（绝对 %.9f）" % [
					index, red_id, str(red_position), str(mirrored), blue_id, str(blue_position),
					blue_position.distance_to(mirrored)
				]
			var hp_deviation := absf(_hp(frame, blue_id) - _hp(frame, red_id))
			if hp_deviation > worst_hp:
				worst_hp = hp_deviation
			if _phase(frame, red_id) != _phase(frame, blue_id) and phase_mismatch == "":
				phase_mismatch = "tick %d：%s phase=%s 而 %s phase=%s" % [
					index, red_id, _phase(frame, red_id), blue_id, _phase(frame, blue_id)
				]
	_check("1 整局逐帧 position 镜像一致（float32 判据：绝对 1e-5 + 相对 1e-5）",
			worst_ratio <= 1.0, "归一化偏差 %.4f（绝对最大 %.9f）；%s" % [worst_ratio, worst_absolute, worst_position_detail])
	_check("1 整局逐帧 hp 镜像一致（严格，伤害为精确值）", worst_hp <= 1e-6, "最大 hp 偏差 %.9f" % worst_hp)
	_check("1 整局逐帧 phase 镜像一致（严格）", phase_mismatch == "", phase_mismatch)
	_check("1 阵型全程无等距歧义（镜像结论的前提）", ambiguity == "", ambiguity)

	var last: Dictionary = _last_snap(record)
	var hit_count := _events_of(record["events"], "hit").size()
	_check("1 确实发生了战斗（前提）", hit_count >= 4, "hit 事件数 %d" % hit_count)
	_str_eq("1 镜像对局已结束", String(last["status"]), "finished")
	_int_eq("1 双方存活数镜像相等", _alive_count(last, "blue"), _alive_count(last, "red"))
	_str_eq("1 镜像对局结果为平局（对称性推论）", String(last["result"]), "draw")
	_check("1 双方全员阵亡（对角阵型的对称结局）",
			_alive_count(last, "red") == 0 and _alive_count(last, "blue") == 0,
			"red=%d blue=%d" % [_alive_count(last, "red"), _alive_count(last, "blue")])


# ---------------------------------------------------------------- 用例 2

## 初始帧镜像：新对局的 tick0 与第一个 tick 之后，数量/阵营/职业/位置都镜像对应。
## 两对镜像配对用**不同职业**（warrior / archer），这样“职业镜像对应”不是恒真检查。
func _case_02_initial_frame_mirror() -> void:
	var map := _make_map(12, 5, ["000000000000", "010000000020", "001000000200", "000000000000", "000000000000"])
	var placements := [
		_place("b_near", "blue", "warrior", 10, 1),
		_place("r_near", "red", "warrior", 1, 1),
		_place("b_diag", "blue", "archer", 9, 2),
		_place("r_diag", "red", "archer", 2, 2),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 180.0, "damage": 90.0, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	_set_class(definitions, "archer", {
		"hp": 180.0, "damage": 90.0, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5,
		"projectile_speed": 7.0, "aoe_radius": 0.0
	})
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, {
		"random_seed": 3, "target_epsilon": EPS_DEFAULT, "retarget_interval": 0.5
	})
	_check("2 开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	if not errors.is_empty():
		return
	var pairs := [["r_near", "b_near", "warrior"], ["r_diag", "b_diag", "archer"]]
	var initial: Dictionary = sim.snapshot()
	_int_eq("2 初始快照单位数为 4", initial.get("units", []).size(), 4)
	_int_eq("2 初始红方数量", _alive_count(initial, "red"), 2)
	_int_eq("2 初始蓝方数量", _alive_count(initial, "blue"), 2)
	var ids: Array = []
	for unit in initial.get("units", []):
		ids.append(String(unit["id"]))
	_int_eq("2 初始 4 个 ID 互不相同", _unique_count(ids), 4)
	var initial_ratio := 0.0
	for pair in pairs:
		var red_pos := _pos(initial, String(pair[0]))
		initial_ratio = maxf(initial_ratio, _mirror_ratio(_pos(initial, String(pair[1])),
				Vector2(12.0 - red_pos.x, red_pos.y)))
	_check("2 tick0 部署位置镜像对应", initial_ratio <= 1.0, "归一化偏差 %.4f" % initial_ratio)

	var record := _advance_rec(sim, 1)
	var frame: Dictionary = _snap_at(record, 0)
	var worst := 0.0
	var detail := ""
	var class_ok := true
	var class_detail := ""
	var team_ok := true
	var team_detail := ""
	for pair in pairs:
		var red_id := String(pair[0])
		var blue_id := String(pair[1])
		var expected_class := String(pair[2])
		var red_pos := _pos(frame, red_id)
		var ratio := _mirror_ratio(_pos(frame, blue_id), Vector2(12.0 - red_pos.x, red_pos.y))
		if ratio > worst:
			worst = ratio
			detail = "%s vs %s 归一化偏差 %.4f" % [red_id, blue_id, ratio]
		if _class_of(frame, red_id) != expected_class or _class_of(frame, blue_id) != expected_class:
			class_ok = false
			class_detail = "%s=%s %s=%s 期望都是 %s" % [
				red_id, _class_of(frame, red_id), blue_id, _class_of(frame, blue_id), expected_class
			]
		if _team_of(frame, red_id) != "red" or _team_of(frame, blue_id) != "blue":
			team_ok = false
			team_detail = "阵营回显错误：%s=%s %s=%s" % [
				red_id, _team_of(frame, red_id), blue_id, _team_of(frame, blue_id)
			]
	_check("2 第一个 tick 后位置仍严格镜像对应", worst <= 1.0, detail)
	_check("2 快照里的职业镜像对应（两对用不同职业，非恒真）", class_ok, class_detail)
	_check("2 快照里的阵营与配对一致", team_ok, team_detail)
	_check("2 第一个 tick 后确实发生了移动（前提）",
			_pos(frame, "r_near").distance_to(Vector2(1.5, 1.5)) > 0.01,
			"r_near 位移 %.7f" % _pos(frame, "r_near").distance_to(Vector2(1.5, 1.5)))


# ---------------------------------------------------------------- 用例 3

## ID 命名与 placements 数组顺序无关（唯一最近敌人场景）。
##
## 三维几何：R(1,1) 追 B(7,1)，B 的最近敌人是 R2(7,4)（3.0 < 6.0），所以 B 向**下**跑，
## 与 R→B 的连线不共线 —— 只要实现"边算边改"，改 id 顺序就会改变 R 瞄准的是 B 的旧位置
## 还是新位置，从而轨迹分叉。共线阵型（同排对轰）无法暴露这一点。
func _case_03_id_and_order_independence() -> void:
	var map := _make_map(12, 5, ["000000000000", "010000020000", "000000000000", "000000000000", "000000010000"])
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 180.0, "damage": 45.0, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	# 同一组部署格：R 红 (1,1)、R2 红 (7,4)、B 蓝 (7,1)。只有 1 个敌人时最近必然唯一。
	var config_a := [
		_place("r_main", "red", "warrior", 1, 1),
		_place("r_helper", "red", "warrior", 7, 4),
		_place("b_solo", "blue", "warrior", 7, 1),
	]
	# id 排序变为 aa_r_main < mm_b_solo < zz_r_helper：R 的处理顺序相对 B 从"之后"变"之前"。
	var config_b := [
		_place("mm_b_solo", "blue", "warrior", 7, 1),
		_place("zz_r_helper", "red", "warrior", 7, 4),
		_place("aa_r_main", "red", "warrior", 1, 1),
	]
	var options := {"random_seed": 5, "target_epsilon": EPS_DEFAULT}
	var run_a := _run_roles(map, config_a, definitions, 1200, options)
	var run_b := _run_roles(map, config_b, definitions, 1200, options)
	_check("3 配置 A 开局成功", bool(run_a["ok"]), "start 返回错误 %s" % str(run_a["errors"]))
	_check("3 配置 B 开局成功", bool(run_b["ok"]), "start 返回错误 %s" % str(run_b["errors"]))
	_check("3 两次运行都产生了战斗（前提）",
			int(run_a["hit_count"]) > 0 and int(run_b["hit_count"]) > 0,
			"A hits=%d B hits=%d" % [int(run_a["hit_count"]), int(run_b["hit_count"])])
	var ambiguity := ""
	var snaps_a: Array = run_a["snaps"]
	for index in snaps_a.size():
		var violation := _ambiguity_violation(snaps_a[index], index, 1e-3)
		if violation != "":
			ambiguity = violation
	_check("3 场景全程无等距歧义（ID 无关结论的前提）", ambiguity == "", ambiguity)

	var frames_a: Array = run_a["frames"]
	var frames_b: Array = run_b["frames"]
	_int_eq("3 两次运行帧数相同", frames_a.size(), frames_b.size())
	var worst_position := 0.0
	var worst_hp := 0.0
	var mismatch := ""
	var roles: Array = run_a["roles"]
	for index in mini(frames_a.size(), frames_b.size()):
		var frame_a: Dictionary = frames_a[index]
		var frame_b: Dictionary = frames_b[index]
		for role in roles:
			var role_key := String(role)
			if not frame_a.has(role_key) or not frame_b.has(role_key):
				mismatch = "tick %d 缺少角色 %s" % [index, role_key]
				continue
			var entry_a: Dictionary = frame_a[role_key]
			var entry_b: Dictionary = frame_b[role_key]
			var deviation: float = Vector2(entry_a["pos"]).distance_to(Vector2(entry_b["pos"]))
			if deviation > worst_position:
				worst_position = deviation
			var hp_deviation := absf(float(entry_a["hp"]) - float(entry_b["hp"]))
			if hp_deviation > worst_hp:
				worst_hp = hp_deviation
			if String(entry_a["target"]) != String(entry_b["target"]):
				mismatch = "tick %d 角色 %s 目标 A=%s B=%s" % [
					index, role_key, String(entry_a["target"]), String(entry_b["target"])
				]
			elif String(entry_a["phase"]) != String(entry_b["phase"]):
				mismatch = "tick %d 角色 %s 相位 A=%s B=%s" % [
					index, role_key, String(entry_a["phase"]), String(entry_b["phase"])
				]
	_check("3 改 ID 与数组顺序后逐帧位置轨迹不变", worst_position <= POS_TOL,
			"最大位置偏差 %.7f；%s" % [worst_position, mismatch])
	_check("3 改 ID 与数组顺序后逐帧 hp/目标/相位不变", worst_hp <= HP_TOL and mismatch == "",
			"最大 hp 偏差 %.7f；%s" % [worst_hp, mismatch])
	_str_eq("3 最终结果一致", String(run_a["result"]), String(run_b["result"]))
	_check("3 对局分出胜负（前提）",
			String(run_a["result"]) == "red" or String(run_a["result"]) == "blue",
			"实际 result=%s status=%s" % [String(run_a["result"]), String(run_a["status"])])


## 按“部署格角色”而不是 id 采集逐帧状态，用于 ID 无关比较；跑满整局。
func _run_roles(map: Dictionary, placements: Array, definitions: Dictionary, cap: int, options: Dictionary) -> Dictionary:
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, definitions, options)
	var roles_map := _role_map(placements)
	var roles: Array = []
	for role in roles_map.values():
		roles.append(String(role))
	roles.sort()
	var snaps: Array = []
	var events: Array = []
	var steps := 0
	var snap: Dictionary = sim.snapshot()
	while steps < cap and String(snap["status"]) == "running":
		sim.step()
		steps += 1
		events.append_array(sim.drain_events())
		snap = sim.snapshot()
		snaps.append(snap)
	var frames: Array = []
	for snapshot in snaps:
		var frame := {}
		for unit in snapshot.get("units", []):
			var role_key := String(roles_map.get(String(unit["id"]), "?"))
			frame[role_key] = {
				"pos": unit["position"],
				"hp": float(unit["hp"]),
				"class": String(unit["class_id"]),
				"team": String(unit["team"]),
				"target": String(roles_map.get(String(unit["target_id"]), "")),
				"phase": String(unit["phase"])
			}
		frames.append(frame)
	var last: Dictionary = {}
	if not snaps.is_empty():
		last = snaps[snaps.size() - 1]
	return {
		"ok": errors.is_empty(), "errors": errors, "frames": frames, "roles": roles,
		"snaps": snaps, "events": events, "steps": steps,
		"result": String(last.get("result", "")), "status": String(last.get("status", "idle")),
		"hit_count": _events_of(events, "hit").size()
	}


# ---------------------------------------------------------------- 用例 4

## 固定种子可复现：两次新实例、以及同实例 start() 重开（必须重置 RNG）序列完全一致。
func _case_04_seed_reproducible() -> void:
	var first := _scenario_targeting(7, EPS_DEFAULT, 0.3, 0.3, 0.3, 4, 2, 0.15, 40)
	_check("4 首次开局成功", bool(first["ok"]), "start 返回错误 %s" % str(first["errors"]))
	if not bool(first["ok"]):
		return
	var second := _scenario_targeting(7, EPS_DEFAULT, 0.3, 0.3, 0.3, 4, 2, 0.15, 40)
	_check("4 第二个实例开局成功", bool(second["ok"]), "start 返回错误 %s" % str(second["errors"]))

	_str_eq("4 同 seed 两实例事件序列逐条相等",
			str(first["events"]), str(second["events"]))
	_check("4 同 seed 两实例快照序列逐条相等",
			str(first["snaps"]) == str(second["snaps"]),
			"首个差异帧 %s" % _first_frame_diff(first["snaps"], second["snaps"]))
	_check("4 采样确实发生（前提：目标有变化）", _distinct_targets(first["targets"]) >= 2,
			"观察到的目标集合 %s" % str(_distinct_targets(first["targets"])))

	# 同一实例 start() 重开：RNG 必须重置，序列与首次完全一致。
	var errors_again: Array = first["sim"].start(first["map"], first["placements"], first["definitions"], first["options"])
	_check("4 同实例重开成功", errors_again.is_empty(), "start 返回错误 %s" % str(errors_again))
	var replay := _advance_rec(first["sim"], 40)
	_str_eq("4 同实例重开后事件序列与首次完全一致",
			str(first["events"]), str(replay["events"]))
	_check("4 同实例重开后快照序列与首次完全一致",
			str(first["snaps"]) == str(replay["snaps"]),
			"首个差异帧 %s" % _first_frame_diff(first["snaps"], replay["snaps"]))


func _distinct_targets(targets: Array) -> int:
	var seen := {}
	for target_id in targets:
		seen[String(target_id)] = true
	return seen.size()


func _first_frame_diff(first: Array, second: Array) -> String:
	var limit := mini(first.size(), second.size())
	for index in limit:
		if str(first[index]) != str(second[index]):
			return "tick %d: %s vs %s" % [index, str(first[index]), str(second[index])]
	if first.size() != second.size():
		return "帧数不同 %d vs %d" % [first.size(), second.size()]
	return "无差异"


# ---------------------------------------------------------------- 用例 5

## 种子确实驱动选择：三个完全等距候选，遍历若干 seed 后每个候选都至少被选中一次。
func _case_05_seed_drives_choice() -> void:
	var chosen := {}
	var missing := ""
	var seeds := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
	for seed in seeds:
		var scene := _scenario_targeting(int(seed), EPS_DEFAULT, 0.3, 0.3, 0.3, 4, 2, 0.15, 24)
		_check("5 三候选等距场景开局成功（seed=%d）" % int(seed), bool(scene["ok"]),
				"start 返回错误 %s" % str(scene["errors"]))
		if not bool(scene["ok"]):
			continue
		for target_id in scene["targets"]:
			chosen[String(target_id)] = true
	for unit_id in ["cand_north", "cand_west", "cand_east"]:
		if not chosen.has(unit_id):
			missing += unit_id + " "
	_check("5 每个候选都至少被选中一次（种子确实驱动选择）", missing == "",
			"从未被选中：%s；实际选中集合 %s" % [missing, str(chosen.keys())])

	# 几何前提：三个候选到施法者的边缘距离确实相同。
	var probe := _scenario_targeting(1, EPS_DEFAULT, 0.3, 0.3, 0.3, 4, 2, 0.15, 1)
	var frame: Dictionary = _snap_at({"snaps": probe["snaps"]}, 0)
	var north_edge := _edge_units(frame, "caster", "cand_north")
	var west_edge := _edge_units(frame, "caster", "cand_west")
	var east_edge := _edge_units(frame, "caster", "cand_east")
	_check("5 三个候选边缘距离相同（几何前提）",
			absf(north_edge - west_edge) <= 1e-6 and absf(north_edge - east_edge) <= 1e-6,
			"north=%.9f west=%.9f east=%.9f" % [north_edge, west_edge, east_edge])


# ---------------------------------------------------------------- 用例 6

## epsilon 窗口：窗口内都可选、窗口外绝不可选、唯一最近 100% 命中。
func _case_06_epsilon_window() -> void:
	_case_06_inside_window()
	_case_06_outside_window_never_chosen()
	_case_06_unique_nearest()


## 6a：两个候选距离差 3e-6 明确小于 target_epsilon=1e-5 -> 两者都能被选中。
func _case_06_inside_window() -> void:
	# north 半径 0.3 -> 边缘 1.4；west 半径 0.299997 -> 边缘 1.400003；east 放到远处（1,0）边缘 1.9360。
	var chosen := {}
	var scene_ok := true
	for seed in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]:
		var scene := _scenario_targeting(int(seed), EPS_DEFAULT, 0.3, 0.299997, 0.3, 1, 0, 0.15, 24)
		if not bool(scene["ok"]):
			_check("6a 场景开局成功（seed=%d）" % int(seed), false, "start 返回错误 %s" % str(scene["errors"]))
			scene_ok = false
			continue
		for target_id in scene["targets"]:
			chosen[String(target_id)] = true
	_check("6a 所有 seed 场景均开局成功", scene_ok, "存在开局失败的 seed")
	var probe := _scenario_targeting(1, EPS_DEFAULT, 0.3, 0.299997, 0.3, 1, 0, 0.15, 1)
	var frame: Dictionary = _snap_at({"snaps": probe["snaps"]}, 0)
	var north_edge := _edge_units(frame, "caster", "cand_north")
	var west_edge := _edge_units(frame, "caster", "cand_west")
	var east_edge := _edge_units(frame, "caster", "cand_east")
	_check("6a 两候选差值 < epsilon 且在窗口内（几何前提）",
			absf(west_edge - north_edge) < EPS_DEFAULT and absf(west_edge - north_edge) > 1e-7
			and east_edge - north_edge > EPS_DEFAULT,
			"north=%.9f west=%.9f east=%.9f" % [north_edge, west_edge, east_edge])
	_check("6a 窗口内的两个候选都能被选中", chosen.has("cand_north") and chosen.has("cand_west"),
			"实际选中集合 %s" % str(chosen.keys()))
	_check("6a 窗口外的候选从未被选中", not chosen.has("cand_east"),
			"实际选中集合 %s" % str(chosen.keys()))


## 6b：链式容差检测。min=1.400000，次近=1.400007（窗口内），第三=1.400014（窗口外）。
## 若实现按“与上一个候选依次比较”，第三会被错误纳入。
func _case_06_outside_window_never_chosen() -> void:
	var chosen := {}
	var scene_ok := true
	for seed in range(1, 31):
		var scene := _scenario_targeting(seed, EPS_DEFAULT, 0.3, 0.299993, 0.299986, 4, 2, 0.15, 24)
		if not bool(scene["ok"]):
			_check("6b 场景开局成功（seed=%d）" % seed, false, "start 返回错误 %s" % str(scene["errors"]))
			scene_ok = false
			continue
		for target_id in scene["targets"]:
			chosen[String(target_id)] = true
	_check("6b 所有 seed 场景均开局成功", scene_ok, "存在开局失败的 seed")
	var probe := _scenario_targeting(1, EPS_DEFAULT, 0.3, 0.299993, 0.299986, 4, 2, 0.15, 1)
	var frame: Dictionary = _snap_at({"snaps": probe["snaps"]}, 0)
	var north_edge := _edge_units(frame, "caster", "cand_north")
	var west_edge := _edge_units(frame, "caster", "cand_west")
	var east_edge := _edge_units(frame, "caster", "cand_east")
	_check("6b 三候选构成“窗口内/窗口外”阶梯（几何前提）",
			west_edge - north_edge < EPS_DEFAULT and east_edge - north_edge > EPS_DEFAULT
			and east_edge - west_edge < EPS_DEFAULT,
			"north=%.9f west=%.9f east=%.9f（epsilon=%.9f）" % [north_edge, west_edge, east_edge, EPS_DEFAULT])
	_check("6b 窗口内的次近候选能被选中", chosen.has("cand_west"),
			"实际选中集合 %s" % str(chosen.keys()))
	_check("6b 窗口外的候选永远不被选中（必须对 min_distance 比较，不能链式）",
			not chosen.has("cand_east"), "实际选中集合 %s" % str(chosen.keys()))


## 6c：唯一最近（其余都远）时必须 100% 选它。
func _case_06_unique_nearest() -> void:
	var only_nearest := true
	var detail := ""
	var scene_ok := true
	for seed in range(1, 21):
		var scene := _scenario_targeting(seed, 1e-6, 0.3, 0.299993, 0.299986, 4, 2, 0.15, 18)
		if not bool(scene["ok"]):
			scene_ok = false
			detail = "seed %d 开局失败 %s" % [seed, str(scene["errors"])]
			continue
		for target_id in scene["targets"]:
			if String(target_id) != "cand_north":
				only_nearest = false
				detail = "seed %d 选中了 %s" % [seed, String(target_id)]
	_check("6c 所有 seed 场景均开局成功", scene_ok, detail)
	_check("6c 唯一最近候选被 100% 选中（epsilon=1e-6 时其余都在窗口外）", only_nearest, detail)


# ---------------------------------------------------------------- 用例 7

## 射程内锁定不重抽：即使另有 epsilon 内候选，锁定后 target 不得改变。
func _case_07_lock_no_resample() -> void:
	var stable := true
	var detail := ""
	var varied := {}
	var scene_ok := true
	for seed in range(1, 13):
		# caster 射程 1.5 > 三候选边缘距离(~1.4) -> 开局即锁定，不再重选。
		var scene := _scenario_targeting(seed, EPS_DEFAULT, 0.3, 0.299993, 0.299986, 4, 2, 1.5, 40)
		if not bool(scene["ok"]):
			scene_ok = false
			detail = "seed %d 开局失败 %s" % [seed, str(scene["errors"])]
			continue
		var first_target := String(scene["targets"][0])
		varied[first_target] = true
		for index in scene["targets"].size():
			var target_id := String(scene["targets"][index])
			if target_id != first_target:
				stable = false
				detail = "seed %d 在 tick %d 从 %s 换成了 %s" % [seed, index, first_target, target_id]
				break
		if not stable:
			break
	_check("7 所有 seed 场景均开局成功", scene_ok, detail)
	_check("7 射程内锁定后多 tick 不重抽（target 恒定）", stable, detail)
	var probe := _scenario_targeting(1, EPS_DEFAULT, 0.3, 0.299993, 0.299986, 4, 2, 1.5, 1)
	var frame: Dictionary = _snap_at({"snaps": probe["snaps"]}, 0)
	var north_edge := _edge_units(frame, "caster", "cand_north")
	var west_edge := _edge_units(frame, "caster", "cand_west")
	_check("7 另有候选落在 epsilon 窗口内（几何前提）",
			absf(west_edge - north_edge) < EPS_DEFAULT and absf(west_edge - north_edge) > 1e-7,
			"north=%.9f west=%.9f" % [north_edge, west_edge])
	_check("7 三个候选都在施法者射程内（几何前提）",
			north_edge <= 1.5 and west_edge <= 1.5 and _edge_units(frame, "caster", "cand_east") <= 1.5,
			"north=%.6f west=%.6f east=%.6f" % [north_edge, west_edge, _edge_units(frame, "caster", "cand_east")])
	_check("7 不同 seed 的初始锁定目标不是永远同一个（前提：初抽是随机的）",
			varied.size() >= 2, "实际初始目标集合 %s" % str(varied.keys()))


# ---------------------------------------------------------------- 用例 8

## 非法参数拒绝，且已开始的对局状态完全不变；快照回显实际生效值。
func _case_08_invalid_options_keep_state() -> void:
	var map := _make_map(12, 3, ["000000000000", "111111222222", "000000000000"])
	var placements := [
		_place("r1", "red", "warrior", 1, 1),
		_place("b1", "blue", "warrior", 10, 1),
	]
	var definitions := _defs()
	_set_class(definitions, "warrior", {
		"hp": 180.0, "damage": 20.0, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "move_speed": 1.5
	})
	var sim = Sim.new()
	var valid_options := {"random_seed": 999, "target_epsilon": 0.02}
	var errors: Array = sim.start(map, placements, definitions, valid_options)
	_check("8 合法对局开局成功", errors.is_empty(), "start 返回错误 %s" % str(errors))
	if not errors.is_empty():
		return
	for _index in 30:
		sim.step()
	sim.drain_events()
	var before: Dictionary = sim.snapshot()
	_check("8 快照包含 random_seed 键", _has_field(before, "random_seed"), "缺 random_seed 键")
	_check("8 快照包含 target_epsilon 键", _has_field(before, "target_epsilon"), "缺 target_epsilon 键")
	_int_eq("8 快照回显实际 random_seed", int(_field(before, "random_seed")), 999)
	_near("8 快照回显实际 target_epsilon", float(_field(before, "target_epsilon")), 0.02, EPS_TOL)

	var bad_cases: Array = [
		{"label": "random_seed 为非整数 1.5", "options": {"random_seed": 1.5}},
		{"label": "random_seed 为非数值字符串", "options": {"random_seed": "7"}},
		{"label": "target_epsilon 为 0", "options": {"target_epsilon": 0.0}},
		{"label": "target_epsilon 为负数", "options": {"target_epsilon": -1e-5}},
		{"label": "target_epsilon 为 NaN", "options": {"target_epsilon": NAN}},
		{"label": "target_epsilon 为 INF", "options": {"target_epsilon": INF}},
	]
	for entry in bad_cases:
		var label := String(entry["label"])
		var bad_errors: Array = sim.start(map, placements, definitions, entry["options"])
		_check("8 %s 被拒" % label, bad_errors.size() > 0, "期望非空错误数组，实际为空")
		var after: Dictionary = sim.snapshot()
		_int_eq("8 %s 失败后 tick 不变" % label, int(after["tick"]), int(before["tick"]))
		_check("8 %s 失败后完整快照逐字符相等" % label, str(before) == str(after),
				"before=%s after=%s" % [str(before), str(after)])
		_int_eq("8 %s 失败后仍回显旧 random_seed" % label, int(_field(after, "random_seed")), 999)
		_near("8 %s 失败后仍回显旧 target_epsilon" % label, float(_field(after, "target_epsilon")), 0.02, EPS_TOL)

	# 失败之后对局仍可推进（没有被半初始化）。
	sim.step()
	var resumed: Dictionary = sim.snapshot()
	_int_eq("8 失败后仍可继续推进", int(resumed["tick"]), int(before["tick"]) + 1)
	_str_eq("8 失败后对局仍在 running", String(resumed["status"]), "running")


## 8b：被拒绝的 start() 不得消耗/推进 RNG。
## 做法：同一 seed 建两个实例，一个（control）从不受非法调用污染，另一个（tested）在对局
## 进行中插入多次非法 start()；两者逐 tick 并行推进，快照序列与事件序列必须逐条完全一致。
## 场景用“三候选等距”的随机索敌局，所以只要 RNG 被推进就会立刻分叉。
func _case_08b_rejected_start_does_not_touch_rng() -> void:
	var setup := _targeting_setup(11, EPS_DEFAULT, 0.3, 0.3, 0.3, 4, 2, 0.15)
	var control = Sim.new()
	var tested = Sim.new()
	var control_errors: Array = control.start(setup["map"], setup["placements"], setup["definitions"], setup["options"])
	var tested_errors: Array = tested.start(setup["map"], setup["placements"], setup["definitions"], setup["options"])
	_check("8b 控制实例开局成功", control_errors.is_empty(), "start 返回错误 %s" % str(control_errors))
	_check("8b 待测实例开局成功", tested_errors.is_empty(), "start 返回错误 %s" % str(tested_errors))
	if not control_errors.is_empty() or not tested_errors.is_empty():
		return

	var bad_calls: Array = [
		{"random_seed": 2.5},
		{"target_epsilon": 0.0},
		{"target_epsilon": -1.0},
		{"target_epsilon": INF},
	]
	var bad_index := 0
	var rejections := 0
	var divergence := ""
	var control_events: Array = []
	var tested_events: Array = []
	var targets: Array = []
	for step in 90:
		if step == 7 or step == 23 or step == 41 or step == 67:
			var bad_options: Dictionary = bad_calls[bad_index % bad_calls.size()]
			bad_index += 1
			var bad_errors: Array = tested.start(setup["map"], setup["placements"],
					setup["definitions"], bad_options)
			if bad_errors.size() > 0:
				rejections += 1
			if str(tested.snapshot()) != str(control.snapshot()) and divergence == "":
				divergence = "第 %d 步：非法 start() 当刻就改动了状态" % step
		control.step()
		tested.step()
		control_events.append_array(control.drain_events())
		tested_events.append_array(tested.drain_events())
		var control_snap: Dictionary = control.snapshot()
		var tested_snap: Dictionary = tested.snapshot()
		targets.append(_target(tested_snap, "caster"))
		if str(control_snap) != str(tested_snap) and divergence == "":
			divergence = "第 %d 步后两实例分叉：control=%s tested=%s" % [
				step, str(control_snap), str(tested_snap)
			]
	_int_eq("8b 中途插入的非法 start() 全部被拒绝", rejections, 4)
	_check("8b 被拒绝的 start() 未推进 RNG（逐帧快照与对照实例一致）", divergence == "", divergence)
	_str_eq("8b 事件序列与对照实例逐条一致", str(control_events), str(tested_events))
	_check("8b 该场景确实依赖随机抽样（前提：目标发生过变化）",
			_distinct_targets(targets) >= 2,
			"观察到的目标种类数 %d，前 8 个 tick 目标 %s" % [_distinct_targets(targets), str(targets.slice(0, 8))])


# ---------------------------------------------------------------- 用例 9

## 默认值：不传 options 时 random_seed == 0、target_epsilon == 1e-5。
func _case_09_default_options() -> void:
	var map := _make_map(12, 3, ["000000000000", "111111222222", "000000000000"])
	var placements := [
		_place("r1", "red", "warrior", 1, 1),
		_place("b1", "blue", "warrior", 10, 1),
	]
	var sim = Sim.new()
	var errors: Array = sim.start(map, placements, _defs(), {})
	_check("9 不传 options 可开局", errors.is_empty(), "start 返回错误 %s" % str(errors))
	if not errors.is_empty():
		return
	var snapshot: Dictionary = sim.snapshot()
	_check("9 快照包含 random_seed 键", _has_field(snapshot, "random_seed"), "缺 random_seed 键")
	_check("9 快照包含 target_epsilon 键", _has_field(snapshot, "target_epsilon"), "缺 target_epsilon 键")
	_int_eq("9 默认 random_seed == 0", int(_field(snapshot, "random_seed")), 0)
	_near("9 默认 target_epsilon == 1e-5", float(_field(snapshot, "target_epsilon")), EPS_DEFAULT, EPS_TOL)


# ---------------------------------------------------------------- 共用场景

## 随机索敌场景：红方 caster 在 (2,2)，射程由参数给定（0.15 => 每 retarget_interval 重选；
## 1.5 => 开局即锁定）。蓝方三个候选 immobile、0 伤害，用 micro 级半径差精确控制
## 身体边缘距离：north @ (2,0)、west @ (0,2)、east @ (east_column, east_row)。
func _scenario_targeting(seed: int, epsilon: float, warrior_radius: float, tank_radius: float,
		mage_radius: float, east_column: int, east_row: int, caster_range: float, ticks: int) -> Dictionary:
	var setup := _targeting_setup(seed, epsilon, warrior_radius, tank_radius, mage_radius,
			east_column, east_row, caster_range)
	var sim = Sim.new()
	var errors: Array = sim.start(setup["map"], setup["placements"], setup["definitions"], setup["options"])
	var record := _advance_rec(sim, ticks)
	var targets: Array = []
	for snapshot in record["snaps"]:
		targets.append(_target(snapshot, "caster"))
	return {
		"ok": errors.is_empty(), "errors": errors, "sim": sim,
		"map": setup["map"], "placements": setup["placements"],
		"definitions": setup["definitions"], "options": setup["options"],
		"snaps": record["snaps"], "events": record["events"], "targets": targets
	}


## 随机索敌场景的“纯输入”（地图/布阵/职业定义/options），供需要多实例对照的用例复用。
func _targeting_setup(seed: int, epsilon: float, warrior_radius: float, tank_radius: float,
		mage_radius: float, east_column: int, east_row: int, caster_range: float) -> Dictionary:
	var map := _make_map(5, 5, ["02200", "00000", "20102", "00000", "00000"])
	var placements := [
		_place("cand_north", "blue", "warrior", 2, 0),
		_place("cand_west", "blue", "tank", 0, 2),
		_place("caster", "red", "archer", 2, 2),
		_place("cand_east", "blue", "mage", east_column, east_row),
	]
	var definitions := _defs()
	_set_class(definitions, "archer", {
		"range": caster_range, "move_speed": 1e-9, "damage": 0.0, "windup": 0.0,
		"backswing": 0.15, "attack_interval": 1.2, "projectile_speed": 7.0, "aoe_radius": 0.0
	})
	_set_class(definitions, "warrior", {"range": 5.0, "move_speed": 1.5, "damage": 0.0, "radius": warrior_radius})
	_set_class(definitions, "tank", {"range": 5.0, "move_speed": 1.5, "damage": 0.0, "radius": tank_radius})
	_set_class(definitions, "mage", {
		"range": 5.0, "move_speed": 1.5, "damage": 0.0, "radius": mage_radius,
		"projectile_speed": 5.0, "aoe_radius": 0.0
	})
	return {
		"map": map, "placements": placements, "definitions": definitions,
		"options": {
			"random_seed": seed, "target_epsilon": epsilon,
			"retarget_interval": 0.05, "timeout": 30.0
		}
	}
