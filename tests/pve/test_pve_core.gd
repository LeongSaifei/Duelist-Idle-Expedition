extends SceneTree

## #PT「PvE 独立测试」：契约关键时序（刷怪/复活/归位/胜利冻结/last_stand/超时/快照/确定性/失败 start）
## 与数据 IO（validate/normalize/save/load/roster/真实关卡）。
## 形态：SceneTree 脚本，_initialize() 跑全部用例，逐条 PASS/FAIL，末尾 SUMMARY。
## 只读实现与 data/pve/**；本文件是唯一可写产品文件。

const Level = preload("res://tools/pve/scripts/pve_level.gd")
const Sim = preload("res://tools/pve/scripts/pve_sim.gd")
const Config = preload("res://scripts/battle_core/battle_config.gd")

const STEP := 1.0 / 60.0

var _pass := 0
var _fail := 0
var _failed: Array = []
var _finished := false
var _frames := 0


# ==========================================================================
# 断言与工具
# ==========================================================================

func check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS " + label)
	else:
		_fail += 1
		_failed.append(label)
		print("FAIL " + label)


func _stats(class_id: String, overrides: Dictionary) -> Dictionary:
	var stats: Dictionary = Config.classes()[class_id].duplicate(true)
	stats.merge(overrides, true)
	return stats


func _template(class_id: String, stats: Dictionary) -> Dictionary:
	return {"class_id": class_id, "stats": stats.duplicate(true)}


func _defs(class_id: String, overrides: Dictionary) -> Dictionary:
	var definitions: Dictionary = Config.classes()
	definitions[class_id].merge(overrides, true)
	return definitions


func _defs2(a: String, oa: Dictionary, b: String, ob: Dictionary) -> Dictionary:
	var definitions: Dictionary = Config.classes()
	definitions[a].merge(oa, true)
	definitions[b].merge(ob, true)
	return definitions


func _row(width: int, ones: Array) -> String:
	var line := ""
	for x in range(width):
		line += "1" if ones.has(x) else "0"
	return line


func _deploy_cols(width: int, height: int, cols: Array) -> Array:
	var rows: Array = []
	for y in range(height):
		rows.append(_row(width, cols))
	return rows


func _deploy_cells(width: int, height: int, cells: Array) -> Array:
	var rows: Array = []
	for y in range(height):
		var ones: Array = []
		for cell in cells:
			if cell.y == y:
				ones.append(cell.x)
		rows.append(_row(width, ones))
	return rows


func _level(width: int, height: int, deployment: Array, rules: Dictionary, templates: Dictionary, spawns: Array) -> Dictionary:
	var merged := {
		"max_units": 4,
		"timeout": 30.0,
		"revives": 0,
		"revive_delay": 0.0,
		"default_seed": 7
	}
	merged.merge(rules, true)
	return {
		"schema_version": 1,
		"id": "pt_case",
		"name": "PT case",
		"map": {"width": width, "height": height, "deployment": deployment},
		"rules": merged,
		"enemy_templates": templates,
		"spawns": spawns
	}


func _spawn(id: String, time_value: float, template_id: String, cell: Vector2i, count: int = 1, interval: float = 0.0) -> Dictionary:
	return {
		"id": id,
		"time": time_value,
		"template_id": template_id,
		"cell": [cell.x, cell.y],
		"count": count,
		"interval": interval
	}


func _unit(id: String, class_id: String, cell: Vector2i) -> Dictionary:
	return {
		"id": id,
		"team": "red",
		"class_id": class_id,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	}


func _step1(sim) -> Array:
	sim.step()
	return sim.drain_events()


func _run_to_end(sim, guard: int = 60000) -> Array:
	var events: Array = []
	var index := 0
	while sim.get_status() == "running" and index < guard:
		sim.step()
		events.append_array(sim.drain_events())
		index += 1
	return events


func _filter(events: Array, type_name: String) -> Array:
	var out: Array = []
	for event in events:
		if String(event.get("type", "")) == type_name:
			out.append(event)
	return out


func _ticks_of(events: Array, type_name: String) -> Array:
	var out: Array = []
	for event in _filter(events, type_name):
		out.append(int(event.get("tick", -1)))
	return out


func _first_tick(events: Array, type_name: String) -> int:
	for event in _filter(events, type_name):
		return int(event.get("tick", -1))
	return -1


func _unit_entry(snapshot: Dictionary, unit_id: String) -> Dictionary:
	for unit in snapshot.get("units", []):
		if String(unit.get("id", "")) == unit_id:
			return unit
	return {}


func _player_entry(snapshot: Dictionary, unit_id: String) -> Dictionary:
	for player in snapshot.get("players", []):
		if String(player.get("id", "")) == unit_id:
			return player
	return {}


func _live_enemies(snapshot: Dictionary) -> int:
	var count := 0
	for unit in snapshot.get("units", []):
		if String(unit.get("team", "")) == "blue" and float(unit.get("hp", 0.0)) > 0.0:
			count += 1
	return count


func _err_contains(errors: Array, needle: String) -> bool:
	for message in errors:
		if String(message).findn(needle) >= 0:
			return true
	return false


func _errors_text(errors: Array) -> String:
	var parts: Array = []
	for message in errors:
		parts.append(String(message))
	return " | ".join(parts)


# ==========================================================================
# 入口
# ==========================================================================

func _initialize() -> void:
	_case01_spawn_ticks()
	_case02_spawn_order()
	_case03_count_interval()
	_case04_revives()
	_case05_return_to_origin()
	_case06_victory_freeze()
	_case07_last_stand()
	_case08_timeout()
	_case09_snapshot_fields()
	_case10_determinism()
	_case11_failed_start_preserves()
	_case12_validate_normalize()
	_case13_save_load()
	_case14_roster()
	_case15_real_levels()
	print("SUMMARY pass=%d fail=%d" % [_pass, _fail])
	for label in _failed:
		print("FAILED " + String(label))
	_finished = true
	quit(1 if _fail > 0 else 0)


## 兜底：若 _initialize() 因脚本运行时错误中断，避免 headless 进程永久挂住。
func _process(_delta: float) -> bool:
	if _finished:
		return false
	_frames += 1
	if _frames > 2:
		print("ABORT: _initialize() did not finish (runtime error?)")
		print("SUMMARY pass=%d fail=%d" % [_pass, _fail])
		return true
	return false


# ==========================================================================
# 1. 刷新时机：time -> tick 用 ceil + epsilon
# ==========================================================================

func _spawn_tick_for(time_value: float) -> int:
	var level := _level(
		12, 5, _deploy_cols(12, 5, [0]),
		{"timeout": 30.0, "max_units": 1},
		{"grunt": _template("warrior", _stats("warrior", {"hp": 100000.0, "damage": 0.0, "move_speed": 1.5}))},
		[_spawn("only", time_value, "grunt", Vector2i(10, 2))]
	)
	var sim = Sim.new()
	var errors: Array = sim.start_level(level, [_unit("p1", "warrior", Vector2i(0, 2))])
	if not errors.is_empty():
		print("  detail: fixture rejected -> " + _errors_text(errors))
		return -1
	for index in range(2000):
		var events := _step1(sim)
		for event in events:
			if String(event.get("type", "")) == "spawn":
				return int(event.get("tick", -1))
		if sim.get_status() != "running":
			return -2
	return -3


func _case01_spawn_ticks() -> void:
	check(_spawn_tick_for(0.0) == 0, "T01 time=0.0 spawns on tick 0")
	check(_spawn_tick_for(0.1) == 6, "T01 time=0.1 spawns on tick 6 (ceil of exactly 6 tick)")
	check(_spawn_tick_for(0.02) == 2, "T01 time=0.02 (1.2 ticks) spawns on tick 2, not floor 1")
	check(_spawn_tick_for(2.5 * STEP) == 3, "T01 time=2.5*STEP spawns on tick 3 (mid-tick rounds up)")
	check(_spawn_tick_for(3.0 * STEP) == 3, "T01 time=3*STEP spawns on tick 3 (exact boundary stays)")
	# 4.15/STEP == 249.00000000000003：没有 1e-6 的 epsilon 会被 ceil 到 250。
	check(_spawn_tick_for(4.15) == 249, "T01 time=4.15 spawns on tick 249 (epsilon absorbs float noise)")


# ==========================================================================
# 2. 生成顺序：time -> id -> 生成索引，与输入数组顺序无关
# ==========================================================================

func _ordered_positions(spawns: Array) -> Array:
	var level := _level(
		12, 5, _deploy_cols(12, 5, [0]),
		{"timeout": 30.0, "max_units": 1},
		{"grunt": _template("warrior", _stats("warrior", {"hp": 100000.0, "damage": 0.0, "move_speed": 1.5}))},
		spawns
	)
	var sim = Sim.new()
	var errors: Array = sim.start_level(level, [_unit("p1", "warrior", Vector2i(0, 2))])
	if not errors.is_empty():
		print("  detail: fixture rejected -> " + _errors_text(errors))
		return []
	var events := _run_to_end(sim, 400)
	var out: Array = []
	for event in _filter(events, "spawn"):
		out.append(event.get("position"))
	return out


func _case02_spawn_order() -> void:
	var base := Vector2(8.5, 1.5)
	var beta := Vector2(8.5, 3.5)
	var alpha_count_two := [
		_spawn("beta", 1.0, "grunt", Vector2i(8, 3)),
		_spawn("alpha", 1.0, "grunt", Vector2i(8, 1), 2, 0.0)
	]
	var reversed := [
		_spawn("alpha", 1.0, "grunt", Vector2i(8, 1), 2, 0.0),
		_spawn("beta", 1.0, "grunt", Vector2i(8, 3))
	]
	var first := _ordered_positions(alpha_count_two)
	var second := _ordered_positions(reversed)
	check(first.size() == 3, "T02 three enemies generated for count=2 + count=1 (got %d)" % first.size())
	check(first == second, "T02 spawn sequence independent of input array order")
	check(first.size() == 3 and first[0] == base and first[1] == base, "T02 same-time record alpha emits both indices before beta")
	check(first.size() == 3 and first[2] == beta, "T02 record id decides order before generated index")
	var time_dominates := _ordered_positions([
		_spawn("alpha", 2.0, "grunt", Vector2i(8, 1)),
		_spawn("beta", 0.0, "grunt", Vector2i(8, 3))
	])
	check(time_dominates.size() == 2 and time_dominates[0] == beta and time_dominates[1] == base,
		"T02 earlier time beats smaller id (input order reversed)")


# ==========================================================================
# 3. count / interval
# ==========================================================================

func _spawn_ticks_of(spawns: Array, guard: int = 400) -> Array:
	var level := _level(
		12, 5, _deploy_cols(12, 5, [0]),
		{"timeout": 30.0, "max_units": 1},
		{"grunt": _template("warrior", _stats("warrior", {"hp": 100000.0, "damage": 0.0, "move_speed": 1.5}))},
		spawns
	)
	var sim = Sim.new()
	var errors: Array = sim.start_level(level, [_unit("p1", "warrior", Vector2i(0, 2))])
	if not errors.is_empty():
		print("  detail: fixture rejected -> " + _errors_text(errors))
		return []
	var events := _run_to_end(sim, guard)
	return _ticks_of(events, "spawn")


func _case03_count_interval() -> void:
	var ticks := _spawn_ticks_of([_spawn("trio", 0.25, "grunt", Vector2i(10, 2), 3, 0.5)])
	check(ticks == [15, 45, 75], "T03 count=3 interval=0.5 absolute times 0.25/0.75/1.25 -> ticks 15/45/75 (got %s)" % str(ticks))
	var same_tick := _spawn_ticks_of([_spawn("burst", 0.5, "grunt", Vector2i(10, 2), 3, 0.0)])
	check(same_tick == [30, 30, 30], "T03 count=3 interval=0 emits three spawns on the same tick (got %s)" % str(same_tick))

	var valid := _level(
		12, 5, _deploy_cols(12, 5, [0]),
		{"timeout": 5.0, "max_units": 1},
		{"grunt": _template("warrior", _stats("warrior", {}))},
		[_spawn("tail", 1.0, "grunt", Vector2i(10, 2), 2, 4.0)]
	)
	var errs_at_timeout: Array = Level.validate(valid)
	check(not errs_at_timeout.is_empty(), "T03 last spawn time == timeout is rejected")
	check(_err_contains(errs_at_timeout, "timeout"), "T03 rejection names rules.timeout (got: %s)" % _errors_text(errs_at_timeout))
	var just_inside := valid.duplicate(true)
	just_inside["spawns"] = [_spawn("tail", 1.0, "grunt", Vector2i(10, 2), 2, 3.9)]
	check(Level.validate(just_inside).is_empty(), "T03 last spawn time 4.9 < timeout 5 is accepted")
	var too_many := valid.duplicate(true)
	too_many["rules"]["timeout"] = 4000.0
	too_many["spawns"] = [_spawn("tail", 1.0, "grunt", Vector2i(10, 2), 513, 0.0)]
	check(_err_contains(Level.validate(too_many), "512"), "T03 more than 512 planned enemies is rejected")


# ==========================================================================
# 4. 复活
# ==========================================================================

func _case04_revives() -> void:
	# 4a: revives=2 => 三条命；revive_delay=0 仍必须等到后续 tick，不在同一伤害批复活。
	var brutal := _template("warrior", _stats("warrior", {
		"hp": 1000000.0, "damage": 10000.0, "range": 20.0, "windup": 0.0,
		"backswing": 0.0, "attack_interval": STEP
	}))
	var level_a := _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": 30.0, "max_units": 1, "revives": 2, "revive_delay": 0.0},
		{"brute": brutal},
		[_spawn("brute", 0.0, "brute", Vector2i(10, 1))]
	)
	var sim = Sim.new()
	check(sim.start_level(level_a, [_unit("p1", "warrior", Vector2i(0, 1))]).is_empty(), "T04 zero-delay revival fixture starts")
	var first_tick_events := _step1(sim)
	var after_first := sim.snapshot()
	var player := _player_entry(after_first, "p1")
	check(not bool(player.get("alive", true)), "T04 death at tick 0 is not revived inside the same damage batch")
	check(int(player.get("deaths", -1)) == 1, "T04 deaths==1 after first death")
	check(int(player.get("revives_left", -1)) == 1, "T04 revives_left decremented to 1 on death")
	check(_filter(first_tick_events, "revive").is_empty(), "T04 no revive event inside the death tick")
	var rest := _run_to_end(sim)
	var all_events: Array = first_tick_events.duplicate()
	all_events.append_array(rest)
	var death_ticks := _ticks_of(all_events, "death")
	var revive_ticks := _ticks_of(all_events, "revive")
	check(death_ticks == [0, 1, 2], "T04 three deaths on consecutive ticks (got %s)" % str(death_ticks))
	check(revive_ticks == [1, 2], "T04 exactly two revivals, each on a later tick (got %s)" % str(revive_ticks))
	var final_snapshot := sim.snapshot()
	check(sim.get_result() == "defeat" and String(final_snapshot.get("reason", "")) == "party_wiped",
		"T04 three lives exhausted -> defeat/party_wiped (result=%s reason=%s)" % [sim.get_result(), str(final_snapshot.get("reason", ""))])
	check(int(_player_entry(final_snapshot, "p1").get("deaths", -1)) == 3, "T04 deaths==3 at the end")
	check(int(_player_entry(final_snapshot, "p1").get("revives_left", -1)) == 0, "T04 revives_left==0 at the end")
	check(String(final_snapshot.get("phase", "")) == "finished", "T04 phase finished after last life")

	# 4b: 满血 + 原始部署中心复活；逐单位 deaths/revives_left 正确。
	var sniper := _template("mage", _stats("mage", {
		"hp": 1000000.0, "damage": 10000.0, "range": 20.0, "windup": 0.0,
		"backswing": 0.0, "attack_interval": 100.0, "projectile_speed": 30.0
	}))
	var level_b := _level(
		20, 3, _deploy_cols(20, 3, [0]),
		{"timeout": 30.0, "max_units": 2, "revives": 1, "revive_delay": 1.0},
		{"sniper": sniper},
		[_spawn("sniper", 0.0, "sniper", Vector2i(12, 1))]
	)
	var sim_b = Sim.new()
	var errors_b: Array = sim_b.start_level(level_b, [
		_unit("p1", "warrior", Vector2i(0, 1)),
		_unit("p2", "warrior", Vector2i(0, 2))
	])
	check(errors_b.is_empty(), "T04 revival-position fixture starts")
	# 逐 tick 观察：死亡当刻与复活当刻各取一次快照。
	var death_tick := -1
	var death_position := Vector2.ZERO
	var deaths_seen := 0
	var revive_tick := -1
	var revive_event: Dictionary = {}
	var snapshot_at_death: Dictionary = {}
	var snapshot_at_revive: Dictionary = {}
	for index in range(400):
		var events := _step1(sim_b)
		for event in _filter(events, "death"):
			deaths_seen += 1
			if death_tick < 0:
				death_tick = int(event.get("tick", -1))
				death_position = event.get("position", Vector2.ZERO)
				snapshot_at_death = sim_b.snapshot()
		for event in _filter(events, "revive"):
			if revive_tick < 0:
				revive_tick = int(event.get("tick", -1))
				revive_event = event
				snapshot_at_revive = sim_b.snapshot()
		if revive_tick >= 0:
			break
	check(deaths_seen == 1, "T04 only the nearest player dies to the single shot (got %d deaths)" % deaths_seen)
	check(death_tick >= 1, "T04 the sniper kills the nearest player (death tick=%d)" % death_tick)
	check(death_position.x > 0.55, "T04 player had moved away from origin before dying (x=%.4f)" % death_position.x)
	var dying_entry := _player_entry(snapshot_at_death, "p1")
	check(not bool(dying_entry.get("alive", true)), "T04 player is not alive right after its death tick")
	check(int(dying_entry.get("deaths", -1)) == 1, "T04 p1 deaths==1 at the death tick")
	check(int(dying_entry.get("revives_left", -1)) == 0, "T04 revives=1 means revives_left 0 at the death tick")
	check(float(dying_entry.get("revive_in", 0.0)) > 0.5,
		"T04 revive_in counts down during the delay (%.4f)" % float(dying_entry.get("revive_in", 0.0)))
	var survivor := _player_entry(snapshot_at_death, "p2")
	check(int(survivor.get("deaths", -1)) == 0 and int(survivor.get("revives_left", -1)) == 1 and bool(survivor.get("alive", false)),
		"T04 per-unit p2 deaths=0 revives_left=1 stays alive (no shared counter)")
	check(revive_tick == death_tick + 61,
		"T04 revive_delay=1.0 revives 61 ticks after death (death=%d revive=%d)" % [death_tick, revive_tick])
	check(revive_event.get("position", Vector2.ZERO) == Vector2(0.5, 1.5), "T04 revive event reports original deployment center")
	check(String(revive_event.get("team", "")) == "red", "T04 revive event team is red")
	var alive_entry := _player_entry(snapshot_at_revive, "p1")
	var revived_unit := _unit_entry(snapshot_at_revive, "p1")
	check(bool(alive_entry.get("alive", false)), "T04 revived life is alive")
	check(absf(float(revived_unit.get("hp", 0.0)) - float(revived_unit.get("max_hp", -1.0))) < 1e-6,
		"T04 revived life starts at full HP (%.3f / %.3f)" % [float(revived_unit.get("hp", 0.0)), float(revived_unit.get("max_hp", -1.0))])
	check(float(alive_entry.get("revive_in", -2.0)) == -1.0, "T04 revive_in is -1 once revived")
	var revived_position: Vector2 = revived_unit.get("position", Vector2.ZERO)
	check(revived_position.distance_to(Vector2(0.5, 1.5)) <= 0.03,
		"T04 revived at the original deployment center (%s)" % str(revived_position))
	check(int(alive_entry.get("deaths", -1)) == 1 and int(alive_entry.get("revives_left", -1)) == 0,
		"T04 per-unit p1 deaths=1 revives_left=0 after one revival")
	var p2_entry := _player_entry(snapshot_at_revive, "p2")
	check(int(p2_entry.get("deaths", -1)) == 0 and int(p2_entry.get("revives_left", -1)) == 1 and bool(p2_entry.get("alive", false)),
		"T04 per-unit p2 deaths=0 revives_left=1 stays alive (no shared counter)")

	# 4c: 死亡当刻移除瞄准该条命的箭（否则会命中下一条命）。
	var killer := _template("warrior", _stats("warrior", {
		"hp": 1000000.0, "damage": 10000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0, "attack_interval": 100.0
	}))
	var slow_archer := _template("archer", _stats("archer", {
		"hp": 1000000.0, "damage": 7.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 100.0, "projectile_speed": 0.5
	}))
	var level_c := _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": 30.0, "max_units": 1, "revives": 1, "revive_delay": 0.0},
		{"killer": killer, "slow": slow_archer},
		[_spawn("killer", 0.0, "killer", Vector2i(10, 1)), _spawn("slow", 0.0, "slow", Vector2i(9, 2))]
	)
	var sim_c = Sim.new()
	check(sim_c.start_level(level_c, [_unit("p1", "warrior", Vector2i(0, 1))]).is_empty(), "T04 arrow-cancel fixture starts")
	var events_c := _step1(sim_c)
	var arrow_spawns: Array = []
	for event in _filter(events_c, "projectile_spawn"):
		if String(event.get("kind", "")) == "arrow":
			arrow_spawns.append(event)
	check(arrow_spawns.size() == 1, "T04 a slow arrow was in flight at the death tick")
	check(arrow_spawns.size() == 1 and String(arrow_spawns[0].get("target_id", "")) == "p1", "T04 that arrow targeted the dying life")
	var snapshot_c := sim_c.snapshot()
	var stale_arrows := 0
	for projectile in snapshot_c.get("projectiles", []):
		if String(projectile.get("kind", "")) == "arrow" and String(projectile.get("target_id", "")) == "p1":
			stale_arrows += 1
	check(stale_arrows == 0, "T04 arrows aimed at the dead life are removed on the death tick")
	var later_hits := 0
	for index in range(40):
		for event in _step1(sim_c):
			if String(event.get("type", "")) == "hit" and String(event.get("source_id", "")).begins_with("__enemy/slow/"):
				later_hits += 1
	check(later_hits == 0, "T04 the cancelled arrow never hits the revived life")


# ==========================================================================
# 5. 无敌人时玩家归位
# ==========================================================================

func _case5_level(later_time: float) -> Dictionary:
	var early := _template("warrior", _stats("warrior", {
		"hp": 1.0, "damage": 20.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 100.0, "move_speed": 0.1
	}))
	var late := _template("warrior", _stats("warrior", {
		"hp": 1.0, "damage": 0.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 100.0, "move_speed": 0.1
	}))
	return _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": 30.0, "max_units": 1, "revives": 0, "default_seed": 11},
		{"early": early, "late": late},
		[_spawn("early", 0.0, "early", Vector2i(3, 1)), _spawn("later", later_time, "late", Vector2i(3, 0))]
	)


func _case5_defs() -> Dictionary:
	return _defs("warrior", {
		"hp": 180.0, "damage": 1000.0, "range": 0.15, "windup": 0.0,
		"backswing": 0.5, "attack_interval": 1.2, "move_speed": 1.5
	})


func _case05_return_to_origin() -> void:
	# 5a: 打光当前敌人（后面还有未登场波次）-> 不是胜利，玩家走回初始中心，不回血。
	var sim = Sim.new()
	var errors: Array = sim.start_level(_case5_level(10.0), [_unit("p1", "warrior", Vector2i(0, 1))], _case5_defs())
	check(errors.is_empty(), "T05 return fixture starts")
	var kill_tick := -1
	var all_events: Array = []
	for index in range(400):
		var events := _step1(sim)
		all_events.append_array(events)
		for event in _filter(events, "death"):
			if kill_tick < 0:
				kill_tick = int(event.get("tick", -1))
		if kill_tick >= 0:
			break
	check(kill_tick > 0, "T05 first wave enemy died at tick %d" % kill_tick)
	var at_kill := sim.snapshot()
	check(String(at_kill.get("status", "")) == "running", "T05 no victory while future spawns are still pending")
	check(String(at_kill.get("phase", "")) == "combat", "T05 phase stays combat in the enemy-free gap")
	check(int(at_kill.get("killed_enemies", -1)) == 1 and int(at_kill.get("total_enemies", -1)) == 2,
		"T05 killed=1/2 planned, spawned=1 -> not all enemies resolved")
	var kill_position: Vector2 = _unit_entry(at_kill, "p1").get("position", Vector2.ZERO)
	check(kill_position.distance_to(Vector2(0.5, 1.5)) > 1.5, "T05 player is away from its origin at the kill (%s)" % str(kill_position))
	check(absf(float(_unit_entry(at_kill, "p1").get("hp", 0.0)) - 160.0) < 1e-6,
		"T05 player already lost 20 HP before the gap (hp=%.3f)" % float(_unit_entry(at_kill, "p1").get("hp", 0.0)))
	# 后摇不可移动：位置只在 backswing_end_tick 那一 tick 才开始变化。
	var first_move_tick := -1
	for index in range(60):
		_step1(sim)
		var scan := _unit_entry(sim.snapshot(), "p1")
		if (scan.get("position", Vector2.ZERO) as Vector2).distance_to(kill_position) > 1e-6:
			first_move_tick = int(sim.snapshot().get("tick", 0)) - 1
			break
	check(first_move_tick == kill_tick + 30,
		"T05 backswing immobility: player first moves on kill_tick+30, not before (got %d)" % first_move_tick)
	# 正常速度归位 + 不回血。
	var start_return: Vector2 = _unit_entry(sim.snapshot(), "p1").get("position", Vector2.ZERO)
	_step1(sim)
	var mid_snapshot := sim.snapshot()
	var moved: Vector2 = _unit_entry(mid_snapshot, "p1").get("position", Vector2.ZERO)
	var step_distance := start_return.distance_to(moved)
	check(absf(step_distance - 1.5 * STEP) < 1e-4, "T05 return speed equals move_speed*STEP (%.5f vs %.5f)" % [step_distance, 1.5 * STEP])
	check(start_return.distance_to(Vector2(0.5, 1.5)) - moved.distance_to(Vector2(0.5, 1.5)) > 0.0,
		"T05 distance to deployment center shrinks while returning")
	check(absf(float(_unit_entry(mid_snapshot, "p1").get("hp", 0.0)) - 160.0) < 1e-6, "T05 returning does not heal")
	var arrived := false
	var returned_events: Array = []
	for index in range(400):
		returned_events.append_array(_step1(sim))
		var current := _unit_entry(sim.snapshot(), "p1")
		if (current.get("position", Vector2.ZERO) as Vector2).distance_to(Vector2(0.5, 1.5)) <= 1e-6:
			arrived = true
			break
	check(arrived, "T05 player reaches its initial deployment center exactly")
	_step1(sim)
	var home := sim.snapshot()
	check((_unit_entry(home, "p1").get("position", Vector2.ZERO) as Vector2).distance_to(Vector2(0.5, 1.5)) <= 1e-6,
		"T05 player stays exactly on its deployment center afterwards")
	check(String(_unit_entry(home, "p1").get("phase", "")) == "idle", "T05 player idles at the deployment center")
	check(absf(float(_unit_entry(home, "p1").get("hp", 0.0)) - 160.0) < 1e-6, "T05 no healing during the whole return")
	check(_filter(returned_events, "attack").is_empty(), "T05 no attack while returning to the center (no enemy)")

	# 5b: 未归位时新一波刷怪打断归位。
	var sim_b = Sim.new()
	check(sim_b.start_level(_case5_level(2.5), [_unit("p1", "warrior", Vector2i(0, 1))], _case5_defs()).is_empty(),
		"T05 interruption fixture starts")
	var kill_tick_b := -1
	for index in range(400):
		var events := _step1(sim_b)
		if kill_tick_b < 0 and not _filter(events, "death").is_empty():
			kill_tick_b = int(_filter(events, "death")[0].get("tick", -1))
			break
	check(kill_tick_b > 0, "T05 (b) first enemy died at tick %d" % kill_tick_b)
	var returning_seen := false
	var return_distance := 0.0
	while int(sim_b.snapshot().get("tick", 0)) < 150 and sim_b.get_status() == "running":
		_step1(sim_b)
		var current := _unit_entry(sim_b.snapshot(), "p1")
		if String(current.get("phase", "")) == "returning":
			returning_seen = true
			return_distance = (current.get("position", Vector2.ZERO) as Vector2).distance_to(Vector2(0.5, 1.5))
	check(returning_seen, "T05 (b) phase returning observed mid-way back")
	check(return_distance > 0.1, "T05 (b) player was still away from its center when the new wave arrived (%.3f)" % return_distance)
	var before_spawn := sim_b.snapshot()
	check(int(before_spawn.get("tick", -1)) == 150, "T05 (b) next simulated tick is the scheduled spawn tick (got %d)" % int(before_spawn.get("tick", -1)))
	check(int(before_spawn.get("spawned_enemies", -1)) == 1, "T05 (b) second wave not spawned yet at tick 150")
	var interrupt_events := _step1(sim_b)
	check(not _filter(interrupt_events, "spawn").is_empty(), "T05 (b) second wave spawned at its scheduled tick")
	check(_first_tick(interrupt_events, "spawn") == 150, "T05 (b) spawn event lands on tick 150 (time=2.5)")
	var after_spawn := sim_b.snapshot()
	var interrupted := _unit_entry(after_spawn, "p1")
	check(int(after_spawn.get("spawned_enemies", -1)) == 2, "T05 (b) spawned_enemies==2 after the new wave")
	check(not String(interrupted.get("target_id", "")).is_empty(), "T05 (b) new spawn re-targets the player out of the return")
	var distance_at_spawn := (interrupted.get("position", Vector2.ZERO) as Vector2).distance_to(Vector2(0.5, 1.5))
	for index in range(10):
		_step1(sim_b)
	var distance_later := (_unit_entry(sim_b.snapshot(), "p1").get("position", Vector2.ZERO) as Vector2).distance_to(Vector2(0.5, 1.5))
	check(distance_later > distance_at_spawn, "T05 (b) player now moves away from the center toward the new enemy")


# ==========================================================================
# 6. 胜利冻结
# ==========================================================================

func _case06_victory_freeze() -> void:
	# 6a: 同 tick 全歼且玩家同时阵亡 -> 锁定胜利、取消复活、显示时间冻结。
	var glass := _template("warrior", _stats("warrior", {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0, "attack_interval": 5.0
	}))
	var level_a := _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": 30.0, "max_units": 1, "revives": 2, "revive_delay": 0.0},
		{"glass": glass},
		[_spawn("glass", 0.0, "glass", Vector2i(6, 1))]
	)
	var sim = Sim.new()
	var errors: Array = sim.start_level(level_a, [_unit("p1", "warrior", Vector2i(0, 1))], _defs("warrior", {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0, "attack_interval": 5.0
	}))
	check(errors.is_empty(), "T06 mutual-annihilation fixture starts")
	var events := _step1(sim)
	var snapshot := sim.snapshot()
	check(sim.get_result() == "victory", "T06 mutual annihilation at the last kill still wins (result=%s)" % sim.get_result())
	check(String(snapshot.get("reason", "")) == "all_enemies_defeated", "T06 victory reason is all_enemies_defeated")
	check(int(_player_entry(snapshot, "p1").get("deaths", -1)) == 1, "T06 player death at the winning tick is recorded")
	check(_filter(events, "revive").is_empty(), "T06 further revivals are cancelled after success")
	check(String(snapshot.get("phase", "")) == "finished", "T06 phase finished immediately when no hostile tail is pending")
	check(bool(snapshot.get("time_frozen", false)), "T06 time_frozen is true after success")
	check(absf(float(snapshot.get("time", -1.0)) - STEP) < 1e-9, "T06 displayed time frozen at the end of the winning tick")
	check(absf(float(snapshot.get("time", -1.0)) - float(snapshot.get("elapsed_time", -2.0))) < 1e-9,
		"T06 without a tail time and elapsed_time agree")
	var frozen := sim.snapshot()
	for index in range(30):
		sim.step()
	check(frozen == sim.snapshot(), "T06 finished scene never resumes")
	check(_filter(sim.drain_events(), "revive").is_empty(), "T06 no revival is emitted after the scene froze")

	# 6b: 玩家专属弹体不延后成功；敌方残留弹体可造成伤害但不得翻盘。
	var hexer := _template("mage", _stats("mage", {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 5.0, "projectile_speed": 4.0, "aoe_radius": 0.8
	}))
	var level_b := _level(
		12, 5, _deploy_cols(12, 5, [1, 0]),
		{"timeout": 1.0, "max_units": 2, "revives": 0},
		{"hexer": hexer},
		[_spawn("hexer", 0.0, "hexer", Vector2i(8, 2))]
	)
	var definitions := _defs2(
		"mage", {"hp": 100.0, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
			"attack_interval": 5.0, "projectile_speed": 1.0, "aoe_radius": 0.8},
		"warrior", {"hp": 180.0, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0, "attack_interval": 5.0}
	)
	var sim_b = Sim.new()
	var errors_b: Array = sim_b.start_level(level_b, [
		_unit("p1", "mage", Vector2i(0, 2)),
		_unit("p2", "warrior", Vector2i(0, 1))
	], definitions)
	check(errors_b.is_empty(), "T06 tail fixture starts")
	var tick0 := _step1(sim_b)
	var snapshot_b := sim_b.snapshot()
	check(String(snapshot_b.get("status", "")) == "running", "T06 hostile projectile keeps the model running in the victory tail")
	check(String(snapshot_b.get("phase", "")) == "victory_tail", "T06 phase victory_tail during the hostile tail")
	check(bool(snapshot_b.get("time_frozen", false)), "T06 displayed time is already frozen in the tail")
	check(absf(float(snapshot_b.get("time", -1.0)) - STEP) < 1e-9, "T06 displayed time frozen at the clear instant")
	var red_projectiles := 0
	var _blue_projectiles := 0
	for projectile in snapshot_b.get("projectiles", []):
		if String(projectile.get("team", "")) == "red":
			red_projectiles += 1
		if String(projectile.get("team", "")) == "blue":
			_blue_projectiles += 1
	check(red_projectiles == 1, "T06 a player-only projectile is in flight at the clear tick")
	check(_filter(tick0, "result").is_empty(), "T06 clear does not finish while a hostile effect is pending")
	var tail_events := _run_to_end(sim_b)
	var final_b := sim_b.snapshot()
	check(sim_b.get_result() == "victory", "T06 hostile tail never reverses victory (result=%s)" % sim_b.get_result())
	check(String(final_b.get("reason", "")) == "all_enemies_defeated", "T06 victory reason survives the tail")
	check(float(final_b.get("elapsed_time", 0.0)) > 1.0, "T06 hostile tail may exceed the level timeout (elapsed=%.3f)" % float(final_b.get("elapsed_time", 0.0)))
	check(absf(float(final_b.get("time", -1.0)) - STEP) < 1e-9, "T06 displayed time stays at the clear instant while elapsed grows")
	check(float(final_b.get("elapsed_time", 0.0)) - float(final_b.get("time", 0.0)) > 0.5, "T06 time and elapsed_time separate inside the tail")
	var tail_damage := 0
	for event in _filter(tail_events, "damage"):
		if String(event.get("team", "")) != "red" and String(event.get("target_id", "")).begins_with("p"):
			tail_damage += 1
	check(tail_damage >= 1, "T06 hostile lingering fireball still deals damage in the tail")
	check(int(_player_entry(final_b, "p1").get("deaths", -1)) == 1 and int(_player_entry(final_b, "p2").get("deaths", -1)) == 1,
		"T06 tail damage can kill players without reversing the result")
	var red_after := 0
	for projectile in final_b.get("projectiles", []):
		if String(projectile.get("team", "")) == "red":
			red_after += 1
	check(red_after == 1, "T06 pending player projectile did not delay success and stays frozen")
	check(String(final_b.get("phase", "")) == "finished" and String(final_b.get("status", "")) == "finished", "T06 tail ends as finished")


# ==========================================================================
# 7. last_stand 与 has_pending_damage
# ==========================================================================

func _last_stand_level(player_damage: float, foe_hp: float, timeout: float, extra_spawns: Array = []) -> Dictionary:
	var foe := _template("warrior", _stats("warrior", {
		"hp": foe_hp, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0, "attack_interval": 100.0
	}))
	var spawns: Array = [_spawn("foe", 0.0, "foe", Vector2i(5, 1))]
	spawns.append_array(extra_spawns)
	return _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": timeout, "max_units": 1, "revives": 0},
		{"foe": foe},
		spawns
	)


func _case07_last_stand() -> void:
	var mage_defs := _defs("mage", {
		"hp": 1.0, "damage": 1000.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 5.0, "projectile_speed": 1.0, "aoe_radius": 1.5
	})
	# 7a: 阵亡但友方伤害弹体在飞 -> last_stand，随后清光计划敌人转成功。
	var sim = Sim.new()
	check(sim.start_level(_last_stand_level(1000.0, 10.0, 30.0), [_unit("p1", "mage", Vector2i(0, 1))], mage_defs).is_empty(),
		"T07 last_stand fixture starts")
	var tick0 := _step1(sim)
	var snapshot := sim.snapshot()
	check(String(snapshot.get("phase", "")) == "last_stand", "T07 no living/pending player with enemies alive -> last_stand")
	check(String(snapshot.get("status", "")) == "running", "T07 friendly damaging projectile keeps the model running")
	check(not bool(_player_entry(snapshot, "p1").get("alive", true)), "T07 no living player in last_stand")
	check(sim.has_pending_damage("red"), "T07 has_pending_damage(red) true while a damaging friendly projectile flies")
	check(not sim.has_pending_damage("blue"), "T07 has_pending_damage(blue) false with no hostile projectile")
	check(_filter(tick0, "result").is_empty(), "T07 last_stand does not finish while friendly damage is pending")
	var events := _run_to_end(sim)
	check(sim.get_result() == "victory", "T07 posthumous friendly damage clears the plan and wins (result=%s)" % sim.get_result())
	check(String(sim.snapshot().get("reason", "")) == "all_enemies_defeated", "T07 last_stand victory reason is all_enemies_defeated")
	check(int(sim.snapshot().get("killed_enemies", -1)) == 1, "T07 killed_enemies==1 after the posthumous hit")
	var damage_ticks := _ticks_of(events, "damage")
	check(not damage_ticks.is_empty() and int(damage_ticks[damage_ticks.size() - 1]) > 0,
		"T07 the killing friendly damage happened after the death tick")

	# 7b: 友方伤害耗尽（0 伤害弹体不算）-> 立即冻结战败，不伪造燃烧。
	var zero_defs := _defs("mage", {
		"hp": 1.0, "damage": 0.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 5.0, "projectile_speed": 1.0, "aoe_radius": 1.5
	})
	var sim_b = Sim.new()
	check(sim_b.start_level(_last_stand_level(0.0, 10.0, 30.0), [_unit("p1", "mage", Vector2i(0, 1))], zero_defs).is_empty(),
		"T07 zero-damage projectile fixture starts")
	var events_b := _step1(sim_b)
	var snapshot_b := sim_b.snapshot()
	check(String(snapshot_b.get("status", "")) == "finished", "T07 wiped party with no friendly damage finishes immediately")
	check(sim_b.get_result() == "defeat" and String(snapshot_b.get("reason", "")) == "party_wiped",
		"T07 exhausted friendly damage -> defeat/party_wiped (result=%s reason=%s)" % [sim_b.get_result(), str(snapshot_b.get("reason", ""))])
	check(absf(float(snapshot_b.get("elapsed_time", -1.0)) - STEP) < 1e-9, "T07 defeat frozen at the batch tick, no extra ticks burned")
	check(not sim_b.has_pending_damage("red"), "T07 a zero-damage friendly projectile is not pending damage")
	check(not (snapshot_b.get("projectiles", []) as Array).is_empty(), "T07 the zero-damage projectile really is in flight (no rescue)")
	check(_filter(events_b, "result").size() == 1, "T07 exactly one result event")

	# 7c: last_stand 继续走普通超时。
	var sim_c = Sim.new()
	check(sim_c.start_level(_last_stand_level(1000.0, 10.0, 1.0), [_unit("p1", "mage", Vector2i(0, 1))], mage_defs).is_empty(),
		"T07 last_stand timeout fixture starts")
	var last_phase := ""
	for index in range(200):
		if sim_c.get_status() != "running":
			break
		last_phase = String(sim_c.snapshot().get("phase", ""))
		_step1(sim_c)
	var snapshot_c := sim_c.snapshot()
	check(last_phase == "last_stand", "T07 last_stand keeps running until the ordinary deadline")
	check(sim_c.get_result() == "defeat" and String(snapshot_c.get("reason", "")) == "timeout",
		"T07 deadline still applies during last_stand (reason=%s)" % str(snapshot_c.get("reason", "")))
	check(absf(float(snapshot_c.get("elapsed_time", -1.0)) - 1.0) < 1e-9, "T07 last_stand timeout at exactly elapsed 1.0")
	check(not (snapshot_c.get("projectiles", []) as Array).is_empty(), "T07 timeout freezes the friendly projectile in the scene")

	# 7d: last_stand 期间后续刷怪照常登场，友方伤害耗尽后战败。
	var sim_d = Sim.new()
	var extra: Array = [_spawn("second", 2.0, "foe", Vector2i(6, 2))]
	check(sim_d.start_level(_last_stand_level(1.0, 1000.0, 30.0, extra), [_unit("p1", "mage", Vector2i(0, 1))], _defs("mage", {
		"hp": 1.0, "damage": 1.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 5.0, "projectile_speed": 1.0, "aoe_radius": 1.5
	})).is_empty(), "T07 last_stand scheduling fixture starts")
	var phase_at_130 := ""
	for index in range(140):
		_step1(sim_d)
		if int(sim_d.snapshot().get("tick", 0)) == 130:
			phase_at_130 = String(sim_d.snapshot().get("phase", ""))
	var mid := sim_d.snapshot()
	check(int(mid.get("spawned_enemies", -1)) == 2, "T07 scheduled enemy still spawns during last_stand (spawned=%d)" % int(mid.get("spawned_enemies", -1)))
	check(phase_at_130 == "last_stand", "T07 phase stays last_stand while friendly damage is pending")
	var _end_d := _run_to_end(sim_d)
	var final_d := sim_d.snapshot()
	check(sim_d.get_result() == "defeat" and String(final_d.get("reason", "")) == "party_wiped",
		"T07 defeat when friendly damage is exhausted (reason=%s)" % str(final_d.get("reason", "")))
	check(int(final_d.get("elapsed_time", 0.0) / STEP) > 121, "T07 last_stand defeat came after the scheduled spawn")
	check(int(final_d.get("killed_enemies", -1)) == 0, "T07 the 1-damage fireball did not kill the 1000 HP enemy")


# ==========================================================================
# 8. 超时
# ==========================================================================

func _case8_level(timeout: float) -> Dictionary:
	var dummy := _template("warrior", _stats("warrior", {
		"hp": 40.0, "damage": 0.0, "range": 0.15, "windup": 0.0, "backswing": 0.2,
		"attack_interval": 1.0, "move_speed": 0.1
	}))
	return _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": timeout, "max_units": 1, "revives": 0},
		{"dummy": dummy},
		[_spawn("dummy", 0.0, "dummy", Vector2i(3, 1))]
	)


func _case8_roster() -> Array:
	return [_unit("p1", "warrior", Vector2i(0, 1))]


func _case8_defs() -> Dictionary:
	return _defs("warrior", {"hp": 1000.0, "damage": 40.0, "range": 0.15, "windup": 0.0, "backswing": 0.15, "move_speed": 1.5})


func _case08_timeout() -> void:
	# 基准：把击杀 tick 测出来，再用它构造"截止步内清光"和"截止前一步"两次对照。
	var sim_a = Sim.new()
	check(sim_a.start_level(_case8_level(100.0), _case8_roster(), _case8_defs()).is_empty(), "T08 baseline starts")
	var events_a := _run_to_end(sim_a)
	check(sim_a.get_result() == "victory", "T08 baseline wins (result=%s)" % sim_a.get_result())
	var kill_tick := _first_tick(events_a, "death")
	check(kill_tick > 5, "T08 baseline kill tick is a multi-tick fight (T=%d)" % kill_tick)

	var sim_b = Sim.new()
	var timeout_b := float(kill_tick + 1) * STEP
	check(sim_b.start_level(_case8_level(timeout_b), _case8_roster(), _case8_defs()).is_empty(),
		"T08 cutoff-step fixture starts (timeout=%.6f)" % timeout_b)
	var events_b := _run_to_end(sim_b)
	var snapshot_b := sim_b.snapshot()
	check(sim_b.get_result() == "victory", "T08 kill inside the cutoff step wins over the inclusive deadline (result=%s)" % sim_b.get_result())
	check(String(snapshot_b.get("reason", "")) == "all_enemies_defeated", "T08 cutoff victory reason all_enemies_defeated")
	check(absf(float(snapshot_b.get("elapsed_time", -1.0)) - timeout_b) < 1e-9,
		"T08 cutoff victory happened exactly at the deadline instant")
	check(_filter(events_b, "result").size() == 1, "T08 exactly one result event in the cutoff victory")

	var sim_c = Sim.new()
	var timeout_c := float(kill_tick) * STEP
	check(sim_c.start_level(_case8_level(timeout_c), _case8_roster(), _case8_defs()).is_empty(),
		"T08 pre-deadline fixture starts (timeout=%.6f)" % timeout_c)
	_run_to_end(sim_c, 400)
	var snapshot_c := sim_c.snapshot()
	check(sim_c.get_result() == "defeat" and String(snapshot_c.get("reason", "")) == "timeout",
		"T08 elapsed reaching timeout freezes defeat/timeout (result=%s reason=%s)" % [sim_c.get_result(), str(snapshot_c.get("reason", ""))])
	check(absf(float(snapshot_c.get("elapsed_time", -1.0)) - timeout_c) < 1e-9,
		"T08 timeout frozen exactly at the timeout instant (elapsed=%.6f)" % float(snapshot_c.get("elapsed_time", -1.0)))
	check(int(snapshot_c.get("killed_enemies", -1)) == 0, "T08 the enemy was not killed before the timeout")
	check(_live_enemies(snapshot_c) == 1, "T08 enemy still alive when the timeout froze the scene")
	check(String(snapshot_c.get("phase", "")) == "finished", "T08 phase finished after the timeout")
	var frozen := sim_c.snapshot()
	for index in range(30):
		sim_c.step()
	check(frozen == sim_c.snapshot(), "T08 timeout scene never resumes")

	# 8b: 友方弹体稍后能命中也不改判。
	var archer := _template("archer", _stats("archer", {
		"hp": 1000000.0, "damage": 0.0, "range": 0.15, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 100.0, "move_speed": 0.1
	}))
	var level_d := _level(
		12, 3, _deploy_cols(12, 3, [0]),
		{"timeout": 1.0, "max_units": 1, "revives": 0},
		{"target": archer},
		[_spawn("target", 0.0, "target", Vector2i(6, 1))]
	)
	var sim_d = Sim.new()
	var errors_d: Array = sim_d.start_level(level_d, [_unit("p1", "archer", Vector2i(0, 1))], _defs("archer", {
		"hp": 100.0, "damage": 100.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 100.0, "projectile_speed": 0.5
	}))
	check(errors_d.is_empty(), "T08 late-projectile fixture starts")
	var events_d := _run_to_end(sim_d, 400)
	var snapshot_d := sim_d.snapshot()
	check(sim_d.get_result() == "defeat" and String(snapshot_d.get("reason", "")) == "timeout",
		"T08 a friendly projectile that would land later never saves a timeout")
	check((snapshot_d.get("projectiles", []) as Array).size() == 1, "T08 the friendly projectile is frozen in the timeout scene")
	check(_filter(events_d, "hit").is_empty(), "T08 the frozen projectile never resolves into a hit")
	for index in range(60):
		sim_d.step()
	var snapshot_after := sim_d.snapshot()
	check(snapshot_after == snapshot_d, "T08 frozen projectile and result never move after the timeout")


# ==========================================================================
# 9. snapshot 字段
# ==========================================================================

func _case09_snapshot_fields() -> void:
	var dummy := _template("warrior", _stats("warrior", {
		"hp": 100000.0, "damage": 0.0, "range": 20.0, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 100.0, "move_speed": 0.1
	}))
	var level := _level(
		12, 5, _deploy_cols(12, 5, [0]),
		{"timeout": 12.5, "max_units": 2, "revives": 2, "default_seed": 99},
		{"dummy": dummy},
		[_spawn("pack", 0.0, "dummy", Vector2i(10, 2), 2, 1.0)]
	)
	var sim = Sim.new()
	var errors: Array = sim.start_level(level, [_unit("p1", "warrior", Vector2i(0, 2))])
	check(errors.is_empty(), "T09 snapshot fixture starts")
	var empty_snapshot := sim.snapshot()
	check(String(empty_snapshot.get("status", "")) == "running", "T09 status is running right after start")
	check(String(empty_snapshot.get("result", "x")) == "", "T09 result is empty while running")
	check(String(empty_snapshot.get("phase", "")) == "combat", "T09 phase starts as combat")
	check(String(empty_snapshot.get("reason", "x")) == "", "T09 reason is empty while running")
	check(int(empty_snapshot.get("total_enemies", -1)) == 2, "T09 total_enemies counts count=2")
	check(absf(float(empty_snapshot.get("next_spawn_time", -9.0)) - 0.0) < 1e-9, "T09 next_spawn_time is the first scheduled spawn")
	check(absf(float(empty_snapshot.get("timeout", -1.0)) - 12.5) < 1e-9, "T09 snapshot echoes the level timeout")
	check(int(empty_snapshot.get("random_seed", 0)) == 99, "T09 random_seed defaults to level.rules.default_seed")
	check(absf(float(empty_snapshot.get("target_epsilon", -1.0)) - 1e-5) < 1e-12, "T09 target_epsilon defaults to 1e-5")
	check(bool(empty_snapshot.get("time_frozen", true)) == false, "T09 time_frozen false before any clear")

	var required := [
		"status", "result", "phase", "reason", "time", "elapsed_time", "time_frozen", "timeout",
		"random_seed", "target_epsilon", "spawned_enemies", "total_enemies", "killed_enemies",
		"next_spawn_time", "players"
	]
	for key in required:
		check(empty_snapshot.has(key), "T09 snapshot has key %s" % key)
	for key in ["units", "projectiles", "tick"]:
		check(empty_snapshot.has(key), "T09 snapshot keeps baseline key %s" % key)
	var player_keys := ["id", "class_id", "deaths", "revives_left", "revive_in", "alive"]
	var first_player: Dictionary = (empty_snapshot.get("players", []) as Array)[0]
	for key in player_keys:
		check(first_player.has(key), "T09 players[] has key %s" % key)

	var _events := _step1(sim)
	var after_spawn := sim.snapshot()
	check(int(after_spawn.get("spawned_enemies", -1)) == 1, "T09 spawned_enemies incremented on the first spawn")
	check(int(after_spawn.get("killed_enemies", -1)) == 0, "T09 killed_enemies still 0")
	check(absf(float(after_spawn.get("next_spawn_time", -9.0)) - 1.0) < 1e-6, "T09 next_spawn_time advances to the next scheduled spawn")
	check(absf(float(after_spawn.get("time", -1.0)) - float(after_spawn.get("elapsed_time", -2.0))) < 1e-9,
		"T09 time equals elapsed_time while the battle is not cleared")
	# 分离的深拷贝：改动快照不影响模拟。
	var mutated := sim.snapshot()
	(mutated["units"] as Array)[0]["position"] = Vector2(99.0, 99.0)
	(mutated["players"] as Array)[0]["deaths"] = 12345
	var pristine := sim.snapshot()
	check((pristine["players"] as Array)[0]["deaths"] == 0, "T09 players snapshot is an isolated copy")
	check((pristine["units"] as Array)[0]["position"] != Vector2(99.0, 99.0), "T09 units snapshot is an isolated copy")
	# phase / reason / result 取值集合。
	var phase_ok := ["combat", "last_stand", "victory_tail", "finished"].has(String(after_spawn.get("phase", "")))
	check(phase_ok, "T09 phase value belongs to the contract enum")
	var reason_ok := ["", "all_enemies_defeated", "party_wiped", "timeout"].has(String(after_spawn.get("reason", "")))
	check(reason_ok, "T09 reason value belongs to the contract enum")
	var result_ok := ["", "victory", "defeat"].has(String(after_spawn.get("result", "")))
	check(result_ok, "T09 result value belongs to the contract enum")
	var status_ok := ["idle", "running", "finished"].has(String(after_spawn.get("status", "")))
	check(status_ok, "T09 status value belongs to the contract enum")


# ==========================================================================
# 10. 确定性
# ==========================================================================

func _determinism_level() -> Dictionary:
	var grunt := _template("warrior", _stats("warrior", {
		"hp": 100000.0, "damage": 0.0, "range": 0.15, "windup": 0.0, "backswing": 0.0,
		"attack_interval": 2.0, "move_speed": 0.4
	}))
	var cells := [Vector2i(5, 0), Vector2i(5, 4), Vector2i(3, 2), Vector2i(7, 2)]
	var spawns: Array = []
	for index in range(cells.size()):
		spawns.append(_spawn("tie_%d" % index, 0.0, "grunt", cells[index]))
	return _level(
		12, 5, _deploy_cells(12, 5, [Vector2i(5, 2)]),
		{"timeout": 60.0, "max_units": 1, "revives": 2, "default_seed": 424242},
		{"grunt": grunt},
		spawns
	)


func _case10_determinism() -> void:
	var level := _determinism_level()
	var definitions := _defs("warrior", {"hp": 5000.0, "damage": 1.0, "move_speed": 1.0})
	var sim_a = Sim.new()
	var sim_b = Sim.new()
	check(sim_a.start_level(level, [_unit("p1", "warrior", Vector2i(5, 2))], definitions).is_empty(), "T10 run A starts")
	check(sim_b.start_level(level, [_unit("p1", "warrior", Vector2i(5, 2))], definitions).is_empty(), "T10 run B starts")
	check(int(sim_a.snapshot().get("random_seed", 0)) == 424242, "T10 random_seed taken from level.rules.default_seed")
	check(absf(float(sim_a.snapshot().get("target_epsilon", -1.0)) - 1e-5) < 1e-12, "T10 target_epsilon default 1e-5")
	var mismatch := -1
	for index in range(300):
		var events_a := _step1(sim_a)
		var events_b := _step1(sim_b)
		if mismatch < 0 and (events_a != events_b or sim_a.snapshot() != sim_b.snapshot()):
			mismatch = index
		if sim_a.get_status() != "running" or sim_b.get_status() != "running":
			break
	check(mismatch < 0, "T10 identical seed reproduces identical events and snapshots per tick (first mismatch tick=%d)" % mismatch)
	check(sim_a.snapshot() == sim_b.snapshot(), "T10 final snapshots identical")
	var override := Sim.new()
	check(override.start_level(level, [_unit("p1", "warrior", Vector2i(5, 2))], definitions, {"random_seed": 7, "target_epsilon": 0.25}).is_empty(),
		"T10 explicit options accepted")
	check(int(override.snapshot().get("random_seed", 0)) == 7, "T10 explicit random_seed overrides the level default")
	check(absf(float(override.snapshot().get("target_epsilon", -1.0)) - 0.25) < 1e-12, "T10 explicit target_epsilon is honoured")
	var bad_epsilon := Sim.new()
	check(not bad_epsilon.start_level(level, [_unit("p1", "warrior", Vector2i(5, 2))], definitions, {"target_epsilon": 0.0}).is_empty(),
		"T10 non-positive target_epsilon is rejected")


# ==========================================================================
# 11. 失败的 start 不改动既有对局
# ==========================================================================

func _case11_failed_start_preserves() -> void:
	var level := _determinism_level()
	var definitions := _defs("warrior", {"hp": 5000.0, "damage": 1.0, "move_speed": 1.0})
	var roster: Array = [_unit("p1", "warrior", Vector2i(5, 2))]
	var sim_a = Sim.new()
	var sim_b = Sim.new()
	check(sim_a.start_level(level, roster, definitions).is_empty(), "T11 reference run starts")
	check(sim_b.start_level(level, roster, definitions).is_empty(), "T11 control run starts")
	for index in range(5):
		sim_a.step()
		sim_b.step()
	var queued_events := sim_b.drain_events()
	check(queued_events.size() > 0, "T11 first 5 ticks produced events")
	var before_failure := sim_a.snapshot()

	var broken_level := level.duplicate(true)
	broken_level["unexpected_field"] = true
	var errors_level: Array = sim_a.start_level(broken_level, roster, definitions)
	check(not errors_level.is_empty(), "T11 invalid level rejected by start_level")
	var moved_roster: Array = [_unit("p1", "warrior", Vector2i(5, 2))]
	moved_roster[0]["position"] = Vector2(5.5, 2.6)
	var errors_roster: Array = sim_a.start_level(level, moved_roster, definitions)
	check(not errors_roster.is_empty(), "T11 off-center roster rejected by start_level")
	var errors_seed: Array = sim_a.start_level(level, roster, definitions, {"random_seed": "bad"})
	check(not errors_seed.is_empty(), "T11 malformed random_seed rejected by start_level")
	var errors_empty: Array = sim_a.start_level(level, [], definitions)
	check(not errors_empty.is_empty(), "T11 empty roster rejected by start_level")
	check(sim_a.snapshot() == before_failure, "T11 failed starts leave tick/units/phase untouched")
	var preserved := sim_a.drain_events()
	check(preserved == queued_events, "T11 failed starts preserve the pending event queue")
	var mismatch := -1
	for index in range(120):
		var events_a := _step1(sim_a)
		var events_b := _step1(sim_b)
		if mismatch < 0 and (events_a != events_b or sim_a.snapshot() != sim_b.snapshot()):
			mismatch = index
		if sim_a.get_status() != "running" or sim_b.get_status() != "running":
			break
	check(mismatch < 0, "T11 RNG stream continues identically after failed starts (first mismatch tick=%d)" % mismatch)
	check(sim_a.snapshot() == sim_b.snapshot(), "T11 the old match is identical to the untouched control")


# ==========================================================================
# 12. validate / normalize
# ==========================================================================

func _valid_level() -> Dictionary:
	return _level(
		8, 6, _deploy_cols(8, 6, [0, 1]),
		{"timeout": 20.0, "max_units": 2, "revives": 1, "revive_delay": 1.0, "default_seed": 5},
		{"grunt": _template("warrior", _stats("warrior", {}))},
		[_spawn("s1", 1.0, "grunt", Vector2i(6, 2), 2, 1.0)]
	)


func _case12_validate_normalize() -> void:
	var valid := _valid_level()
	check(Level.validate(valid).is_empty(), "T12 baseline document validates")
	var minimal := {
		"schema_version": 1,
		"id": "minimal",
		"name": "Minimal",
		"map": {"width": 8.0, "height": 6.0, "deployment": _deploy_cols(8, 6, [0])},
		"rules": {},
		"enemy_templates": {"grunt": _template("warrior", _stats("warrior", {}))},
		"spawns": [{"id": "s1", "time": 1.0, "template_id": "grunt", "cell": [6.0, 2.0]}]
	}
	var minimal_before := minimal.duplicate(true)
	var minimal_errors: Array = Level.validate(minimal)
	check(minimal_errors.is_empty(), "T12 document with all optional fields missing validates (got: %s)" % _errors_text(minimal_errors))
	check(minimal == minimal_before, "T12 validate never mutates its input")
	var normalized: Dictionary = Level.normalize(minimal)
	check(minimal == minimal_before, "T12 normalize never mutates its input")
	check(int(normalized["rules"]["max_units"]) == 4, "T12 max_units default 4")
	check(absf(float(normalized["rules"]["timeout"]) - 120.0) < 1e-9, "T12 timeout default 120")
	check(int(normalized["rules"]["revives"]) == 2, "T12 revives default 2")
	check(absf(float(normalized["rules"]["revive_delay"]) - 5.0) < 1e-9, "T12 revive_delay default 5")
	check(int(normalized["rules"]["default_seed"]) == 0, "T12 default_seed default 0")
	check(int(normalized["spawns"][0]["count"]) == 1, "T12 spawn count default 1")
	check(absf(float(normalized["spawns"][0]["interval"]) - 0.0) < 1e-9, "T12 spawn interval default 0")
	check(not (normalized["spawns"][0] as Dictionary).has("wave"), "T12 absent optional wave is not invented")
	check(not normalized.has("description"), "T12 absent optional description is not invented")
	check(typeof(normalized["map"]["width"]) == TYPE_INT, "T12 map.width normalized to TYPE_INT")
	check(typeof(normalized["map"]["height"]) == TYPE_INT, "T12 map.height normalized to TYPE_INT")
	check(typeof(normalized["rules"]["max_units"]) == TYPE_INT, "T12 rules.max_units normalized to TYPE_INT")
	check(typeof(normalized["rules"]["revives"]) == TYPE_INT, "T12 rules.revives normalized to TYPE_INT")
	check(typeof(normalized["rules"]["default_seed"]) == TYPE_INT, "T12 rules.default_seed normalized to TYPE_INT")
	check(typeof(normalized["spawns"][0]["count"]) == TYPE_INT, "T12 spawns[].count normalized to TYPE_INT")
	check(typeof(normalized["spawns"][0]["cell"][0]) == TYPE_INT, "T12 spawns[].cell[] normalized to TYPE_INT")
	check(typeof(normalized["schema_version"]) == TYPE_INT, "T12 schema_version normalized to TYPE_INT")

	# 未知字段被拒且错误含字段路径。
	var bad := valid.duplicate(true)
	bad["bogus_top"] = 1
	var err_top: Array = Level.validate(bad)
	check(_err_contains(err_top, "bogus_top"), "T12 unknown top-level field rejected with its path (got: %s)" % _errors_text(err_top))
	bad = valid.duplicate(true)
	bad["rules"]["bogus_rule"] = 1
	var err_rule: Array = Level.validate(bad)
	check(_err_contains(err_rule, "rules.bogus_rule"), "T12 unknown rules field rejected with path rules.*")
	bad = valid.duplicate(true)
	bad["spawns"][0]["bogus_spawn"] = 1
	var err_spawn: Array = Level.validate(bad)
	check(_err_contains(err_spawn, "spawns[0].bogus_spawn"), "T12 unknown spawn field rejected with path spawns[0].*")
	bad = valid.duplicate(true)
	bad["enemy_templates"]["grunt"]["bogus_tpl"] = 1
	var err_tpl: Array = Level.validate(bad)
	check(_err_contains(err_tpl, "bogus_tpl"), "T12 unknown template field rejected")
	bad = valid.duplicate(true)
	bad["enemy_templates"]["grunt"]["stats"]["bogus_stat"] = 1
	var err_stat: Array = Level.validate(bad)
	check(_err_contains(err_stat, "bogus_stat"), "T12 unknown stat field rejected")

	# 数字字符串 / bool 不得被强转。
	bad = valid.duplicate(true)
	bad["map"]["width"] = "8"
	check(not Level.validate(bad).is_empty(), "T12 numeric string map.width is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["max_units"] = true
	check(not Level.validate(bad).is_empty(), "T12 bool rules.max_units is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["revives"] = "2"
	check(not Level.validate(bad).is_empty(), "T12 string rules.revives is rejected")
	bad = valid.duplicate(true)
	bad["spawns"][0]["count"] = "2"
	check(not Level.validate(bad).is_empty(), "T12 string spawn count is rejected")
	bad = valid.duplicate(true)
	bad["spawns"][0]["count"] = 2.5
	check(not Level.validate(bad).is_empty(), "T12 non-integral count is rejected")
	bad = valid.duplicate(true)
	bad["spawns"][0]["time"] = "1"
	check(not Level.validate(bad).is_empty(), "T12 string spawn time is rejected")

	# 数值范围。
	bad = valid.duplicate(true)
	bad["rules"]["default_seed"] = 9007199254740992.0
	check(not Level.validate(bad).is_empty(), "T12 seed above +9007199254740991 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["default_seed"] = -9007199254740992.0
	check(not Level.validate(bad).is_empty(), "T12 seed below -9007199254740991 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["default_seed"] = 9007199254740991
	var max_seed_errors: Array = Level.validate(bad)
	check(max_seed_errors.is_empty(), "T12 seed exactly 9007199254740991 is accepted (got: %s)" % _errors_text(max_seed_errors))
	bad = valid.duplicate(true)
	bad["rules"]["default_seed"] = -9007199254740991
	var min_seed_errors: Array = Level.validate(bad)
	check(min_seed_errors.is_empty(), "T12 seed exactly -9007199254740991 is accepted (got: %s)" % _errors_text(min_seed_errors))
	# 同一契约边界的用户可见影响：合法关卡文件不得因为最大可移植 seed 而拒绝加载。
	var max_seed_path := "user://pt_max_seed_level.json"
	_write_text(max_seed_path, JSON.stringify(bad, "\t", false))
	var max_seed_loaded: Dictionary = Level.load_level(max_seed_path)
	check((max_seed_loaded.get("errors", []) as Array).is_empty(),
		"T12 a level file with default_seed -9007199254740991 loads (got: %s)" % _errors_text(max_seed_loaded.get("errors", [])))
	bad = valid.duplicate(true)
	bad["rules"]["timeout"] = 0.0
	check(not Level.validate(bad).is_empty(), "T12 timeout 0 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["timeout"] = 3601.0
	check(not Level.validate(bad).is_empty(), "T12 timeout above 3600 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["max_units"] = 0
	check(not Level.validate(bad).is_empty(), "T12 max_units 0 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["max_units"] = 13
	check(not Level.validate(bad).is_empty(), "T12 max_units above 12 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["revives"] = -1
	check(not Level.validate(bad).is_empty(), "T12 revives below 0 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["revives"] = 21
	check(not Level.validate(bad).is_empty(), "T12 revives above 20 is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["revive_delay"] = -0.5
	check(not Level.validate(bad).is_empty(), "T12 negative revive_delay is rejected")
	bad = valid.duplicate(true)
	bad["rules"]["revive_delay"] = 3601.0
	check(not Level.validate(bad).is_empty(), "T12 revive_delay above 3600 is rejected")
	bad = valid.duplicate(true)
	bad["map"]["width"] = 0
	check(not Level.validate(bad).is_empty(), "T12 map width 0 is rejected")
	bad = valid.duplicate(true)
	bad["map"]["height"] = 33
	check(not Level.validate(bad).is_empty(), "T12 map height above 32 is rejected")

	# 引用与结构。
	bad = valid.duplicate(true)
	bad["spawns"][0]["template_id"] = "missing"
	check(_err_contains(Level.validate(bad), "missing"), "T12 spawn referencing a missing template is rejected")
	bad = valid.duplicate(true)
	bad["enemy_templates"]["grunt"]["stats"] = _stats("warrior", {"windup": 0.2})
	var melee_windup_errors: Array = Level.validate(bad)
	check(not melee_windup_errors.is_empty(), "T12 melee template with windup>0 is rejected")
	check(_err_contains(melee_windup_errors, "windup"), "T12 melee windup rejection mentions windup (got: %s)" % _errors_text(melee_windup_errors))
	bad = valid.duplicate(true)
	bad["map"]["deployment"][0] = "22000000"
	check(not Level.validate(bad).is_empty(), "T12 deployment character 2 is rejected")
	bad = valid.duplicate(true)
	bad["map"]["deployment"] = _deploy_cols(8, 6, [])
	check(not Level.validate(bad).is_empty(), "T12 map without any player cell is rejected")
	bad = valid.duplicate(true)
	bad["spawns"] = []
	check(not Level.validate(bad).is_empty(), "T12 empty spawn list is rejected")
	bad = valid.duplicate(true)
	bad["spawns"].append(_spawn("s1", 2.0, "grunt", Vector2i(6, 3)))
	check(not Level.validate(bad).is_empty(), "T12 duplicate spawn ids are rejected")
	bad = valid.duplicate(true)
	bad["spawns"][0]["time"] = -1.0
	check(not Level.validate(bad).is_empty(), "T12 negative spawn time is rejected")
	bad = valid.duplicate(true)
	bad["spawns"][0]["interval"] = -1.0
	check(not Level.validate(bad).is_empty(), "T12 negative spawn interval is rejected")
	bad = valid.duplicate(true)
	bad["spawns"][0]["cell"] = [99, 1]
	check(not Level.validate(bad).is_empty(), "T12 spawn cell outside the board is rejected")
	bad = valid.duplicate(true)
	bad.erase("name")
	check(not Level.validate(bad).is_empty(), "T12 missing required name is rejected")

	# 畸形嵌套类型必须安全。
	var malformed := {"schema_version": "x", "id": 1, "map": 5, "rules": [], "enemy_templates": "t", "spawns": {}}
	var malformed_errors: Array = Level.validate(malformed)
	check(not malformed_errors.is_empty(), "T12 malformed nested types produce errors instead of crashing")
	check(not Level.validate(null).is_empty(), "T12 null level is rejected safely")
	check(not Level.validate("level").is_empty(), "T12 string level is rejected safely")
	check(not Level.validate(5).is_empty(), "T12 number level is rejected safely")

	# map_for 适配旧 BoardView。
	var mapped: Dictionary = Level.map_for(_valid_level())
	check(int(mapped.get("width", -1)) == 8 and int(mapped.get("height", -1)) == 6, "T12 map_for carries width/height")
	check((mapped.get("deployment", []) as Array).size() == 6, "T12 map_for carries the deployment rows")


# ==========================================================================
# 13. save / load
# ==========================================================================

func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func _case13_save_load() -> void:
	var valid := _valid_level()
	valid["spawns"][0]["wave"] = "wave_1"
	var expected: Dictionary = Level.normalize(valid)
	var path := "user://pt_roundtrip_level.json"
	var save_errors: Array = Level.save_level(path, valid)
	check(save_errors.is_empty(), "T13 save_level writes a valid document (got: %s)" % _errors_text(save_errors))
	var loaded: Dictionary = Level.load_level(path)
	check((loaded.get("errors", []) as Array).is_empty(), "T13 load_level reads it back without errors (got: %s)" % _errors_text(loaded.get("errors", [])))
	var loaded_level: Dictionary = loaded.get("level", {})
	var equal := loaded_level == expected
	if not equal:
		print("  detail loaded:   " + JSON.stringify(loaded_level))
		print("  detail expected: " + JSON.stringify(expected))
	check(equal, "T13 round trip equals normalize(original)")

	var absolute := ProjectSettings.globalize_path("res://.local/artifacts") + "/pt_tmp/abs_level.json"
	var save_abs: Array = Level.save_level(absolute, valid)
	check(save_abs.is_empty(), "T13 save_level supports absolute artifact paths (got: %s)" % _errors_text(save_abs))
	var loaded_abs: Dictionary = Level.load_level(absolute)
	check((loaded_abs.get("errors", []) as Array).is_empty() and loaded_abs.get("level", {}) == expected,
		"T13 absolute path round trip equals normalize(original)")

	# 非法文档不得触碰磁盘。
	var ghost := "user://pt_ghost_%d/never.json" % Time.get_ticks_usec()
	var invalid := valid.duplicate(true)
	invalid["spawns"] = []
	var ghost_errors: Array = Level.save_level(ghost, invalid)
	check(not ghost_errors.is_empty(), "T13 save_level rejects an invalid document")
	check(not FileAccess.file_exists(ghost), "T13 rejected save never creates the target file")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(ghost.get_base_dir())),
		"T13 rejected save never touches the filesystem (no directory created)")

	# 非法保存不得破坏既有文件。
	var before := FileAccess.get_file_as_string(path)
	var overwrite_errors: Array = Level.save_level(path, invalid)
	check(not overwrite_errors.is_empty(), "T13 invalid save onto an existing path is rejected")
	var after := FileAccess.get_file_as_string(path)
	check(before == after and not before.is_empty(), "T13 rejected save leaves the existing file byte-identical")
	var reloaded: Dictionary = Level.load_level(path)
	check(reloaded.get("level", {}) == expected, "T13 the existing file still loads as the previous valid document")

	# load_level 失败：空 level + 错误，且不破坏调用方对象。
	var caller_document: Dictionary = Level.default_level()
	var caller_copy := caller_document.duplicate(true)
	var missing: Dictionary = Level.load_level("user://pt_there_is_no_such_file.json")
	check((missing.get("level", {"x": 1}) as Dictionary).is_empty(), "T13 load_level returns an empty level on a missing file")
	check(not (missing.get("errors", []) as Array).is_empty(), "T13 load_level reports an error for a missing file")
	check(caller_document == caller_copy, "T13 failed load does not touch the caller's document")
	var broken_path := "user://pt_broken_level.json"
	_write_text(broken_path, "{ this is not json")
	var broken: Dictionary = Level.load_level(broken_path)
	check((broken.get("level", {"x": 1}) as Dictionary).is_empty(), "T13 load_level returns an empty level on malformed JSON")
	check(not (broken.get("errors", []) as Array).is_empty(), "T13 malformed JSON is reported")
	var invalid_doc_path := "user://pt_invalid_level.json"
	_write_text(invalid_doc_path, JSON.stringify(invalid, "\t", false))
	var invalid_load: Dictionary = Level.load_level(invalid_doc_path)
	check((invalid_load.get("level", {"x": 1}) as Dictionary).is_empty(), "T13 load_level rejects a valid-JSON but invalid level")
	check((invalid_load.get("errors", []) as Array).size() > 0, "T13 invalid level errors are reported by path")


# ==========================================================================
# 14. roster
# ==========================================================================

func _roster_level() -> Dictionary:
	return _level(
		8, 6, _deploy_cols(8, 6, [0, 1, 2]),
		{"timeout": 20.0, "max_units": 2, "revives": 0, "default_seed": 3},
		{"grunt": _template("warrior", _stats("warrior", {}))},
		[_spawn("s1", 1.0, "grunt", Vector2i(6, 2))]
	)


func _case14_roster() -> void:
	var level := _roster_level()
	var placements: Array = [
		_unit("p1", "warrior", Vector2i(0, 2)),
		_unit("p2", "archer", Vector2i(1, 2))
	]
	check(Level.validate_roster(level, placements).is_empty(), "T14 valid runtime roster validates")
	var encoded: Dictionary = Level.encode_roster(level, placements)
	check(not encoded.is_empty(), "T14 encode_roster returns a document")
	check(int(encoded.get("schema_version", -1)) == 1, "T14 encode_roster writes schema_version 1")
	check(String(encoded.get("level_id", "")) == String(level.get("id", "")), "T14 encode_roster writes the level id")
	var encoded_rows: Array = encoded.get("placements", [])
	check(encoded_rows.size() == 2, "T14 encode_roster keeps both units")
	check(encoded_rows.size() == 2 and encoded_rows[0].get("cell", []) == [0, 2], "T14 encode_roster converts centers back to cells")
	check(encoded_rows.size() == 2 and encoded_rows[1].get("class_id", "") == "archer", "T14 encode_roster keeps class ids")
	var decoded: Dictionary = Level.decode_roster(level, encoded)
	check((decoded.get("errors", []) as Array).is_empty(), "T14 decode_roster accepts encode_roster output (got: %s)" % _errors_text(decoded.get("errors", [])))
	check(decoded.get("placements", []) == placements, "T14 encode/decode round trip is lossless")

	# 拒绝项。
	var off_center: Array = [_unit("p1", "warrior", Vector2i(0, 2))]
	off_center[0]["position"] = Vector2(0.5, 2.6)
	check(_err_contains(Level.validate_roster(level, off_center), "格心"), "T14 off-center placement rejected")
	var off_deploy: Array = [_unit("p1", "warrior", Vector2i(4, 2))]
	check(not Level.validate_roster(level, off_deploy).is_empty(), "T14 placement on a non-1 deployment cell rejected")
	var duplicated: Array = [
		_unit("p1", "warrior", Vector2i(0, 2)),
		_unit("p2", "archer", Vector2i(0, 2))
	]
	check(_err_contains(Level.validate_roster(level, duplicated), "同一格"), "T14 duplicate cell rejected")
	var outside: Array = [_unit("p1", "warrior", Vector2i(20, 2))]
	check(not Level.validate_roster(level, outside).is_empty(), "T14 placement outside the board rejected")
	var over_limit: Array = [
		_unit("p1", "warrior", Vector2i(0, 2)),
		_unit("p2", "archer", Vector2i(1, 2)),
		_unit("p3", "mage", Vector2i(2, 2))
	]
	check(_err_contains(Level.validate_roster(level, over_limit), "上限"), "T14 roster above max_units rejected")
	var unknown_class: Array = [_unit("p1", "druid", Vector2i(0, 2))]
	check(not Level.validate_roster(level, unknown_class).is_empty(), "T14 unknown class rejected")
	var wrong_team: Array = [_unit("p1", "warrior", Vector2i(0, 2))]
	wrong_team[0]["team"] = "blue"
	check(not Level.validate_roster(level, wrong_team).is_empty(), "T14 non-red team rejected")
	check(not Level.validate_roster(level, []).is_empty(), "T14 empty roster rejected")

	# 非法时不裁剪不挪位。
	var mixed: Array = [
		_unit("p1", "warrior", Vector2i(0, 2)),
		_unit("p2", "archer", Vector2i(5, 5))
	]
	check((Level.encode_roster(level, mixed) as Dictionary).is_empty(), "T14 encode_roster refuses an illegal roster instead of trimming")
	var mixed_document := {
		"schema_version": 1,
		"level_id": String(level.get("id", "")),
		"placements": [
			{"id": "p1", "class_id": "warrior", "cell": [0, 2]},
			{"id": "p2", "class_id": "archer", "cell": [5, 5]}
		]
	}
	var mixed_decoded: Dictionary = Level.decode_roster(level, mixed_document)
	check((mixed_decoded.get("placements", [{"x": 1}]) as Array).is_empty(), "T14 decode_roster returns no partial roster on error")
	check(not (mixed_decoded.get("errors", []) as Array).is_empty(), "T14 decode_roster reports the offending placement")
	var over_document := {
		"schema_version": 1,
		"level_id": String(level.get("id", "")),
		"placements": [
			{"id": "p1", "class_id": "warrior", "cell": [0, 2]},
			{"id": "p2", "class_id": "archer", "cell": [1, 2]},
			{"id": "p3", "class_id": "mage", "cell": [2, 2]}
		]
	}
	var over_decoded: Dictionary = Level.decode_roster(level, over_document)
	check((over_decoded.get("placements", [{"x": 1}]) as Array).is_empty(), "T14 over-limit roster is not silently trimmed")
	var wrong_level := mixed_document.duplicate(true)
	wrong_level["level_id"] = "another_level"
	wrong_level["placements"] = [{"id": "p1", "class_id": "warrior", "cell": [0, 2]}]
	check(not (Level.decode_roster(level, wrong_level).get("errors", []) as Array).is_empty(), "T14 roster for another level rejected")
	check(not (Level.decode_roster(level, 5).get("errors", []) as Array).is_empty(), "T14 non-dictionary roster rejected safely")

	# roster 文件往返 + 失败不被破坏。
	var roster_path := "user://pt_roundtrip_roster.json"
	var roster_save: Array = Level.save_roster(roster_path, level, placements)
	check(roster_save.is_empty(), "T14 save_roster writes a valid roster (got: %s)" % _errors_text(roster_save))
	var roster_load: Dictionary = Level.load_roster(roster_path, level)
	check((roster_load.get("errors", []) as Array).is_empty(), "T14 load_roster reads it back (got: %s)" % _errors_text(roster_load.get("errors", [])))
	check(roster_load.get("placements", []) == placements, "T14 roster file round trip is lossless")
	var illegal_save: Array = Level.save_roster(roster_path, level, mixed)
	check(not illegal_save.is_empty(), "T14 save_roster rejects an illegal roster")
	check(Level.load_roster(roster_path, level).get("placements", []) == placements, "T14 rejected roster save keeps the previous file")


# ==========================================================================
# 15. 真实关卡
# ==========================================================================

func _case15_real_levels() -> void:
	var pairs := [
		["res://data/pve/levels/level_01_patrol.json", "res://data/pve/rosters/roster_01_patrol.json"],
		["res://data/pve/levels/level_02_breach.json", "res://data/pve/rosters/roster_02_breach.json"],
		["res://data/pve/levels/level_03_siege.json", "res://data/pve/rosters/roster_03_siege.json"]
	]
	for pair in pairs:
		var level_path := String(pair[0])
		var roster_path := String(pair[1])
		var level_name := level_path.get_file().get_basename()
		var loaded: Dictionary = Level.load_level(level_path)
		var level_errors: Array = loaded.get("errors", [])
		check(level_errors.is_empty(), "T15 %s loads and validates (got: %s)" % [level_name, _errors_text(level_errors)])
		if not level_errors.is_empty():
			continue
		var level: Dictionary = loaded["level"]
		var roster_loaded: Dictionary = Level.load_roster(roster_path, level)
		var roster_errors: Array = roster_loaded.get("errors", [])
		check(roster_errors.is_empty(), "T15 %s roster loads (got: %s)" % [level_name, _errors_text(roster_errors)])
		if not roster_errors.is_empty():
			continue
		var placements: Array = roster_loaded["placements"]
		check((placements as Array).size() > 0, "T15 %s roster is non-empty" % level_name)
		var sim = Sim.new()
		var start_errors: Array = sim.start_level(level, placements)
		check(start_errors.is_empty(), "T15 %s start_level accepts the winning lineup (got: %s)" % [level_name, _errors_text(start_errors)])
		if not start_errors.is_empty():
			continue
		var guard := int((float(level["rules"]["timeout"]) / STEP) + 600.0)
		var _events := _run_to_end(sim, guard)
		var snapshot := sim.snapshot()
		check(String(snapshot.get("status", "")) == "finished", "T15 %s reaches a finished model (status=%s)" % [level_name, str(snapshot.get("status", ""))])
		var result := sim.get_result()
		if result != "victory":
			print("  detail %s: result=%s reason=%s elapsed=%.3f killed=%d/%d deaths=%s" % [
				level_name, result, str(snapshot.get("reason", "")),
				float(snapshot.get("elapsed_time", 0.0)),
				int(snapshot.get("killed_enemies", -1)), int(snapshot.get("total_enemies", -1)),
				str(_player_deaths(snapshot))
			])
		check(result == "victory", "T15 %s claimed winning roster actually wins (result=%s reason=%s)" % [level_name, result, str(snapshot.get("reason", ""))])
		check(int(snapshot.get("killed_enemies", -1)) == int(snapshot.get("total_enemies", -2)),
			"T15 %s killed_enemies matches total_enemies (%d/%d)" % [level_name, int(snapshot.get("killed_enemies", -1)), int(snapshot.get("total_enemies", -1))])
		check(bool(snapshot.get("time_frozen", false)), "T15 %s victory freezes the displayed time" % level_name)


func _player_deaths(snapshot: Dictionary) -> Array:
	var out: Array = []
	for player in snapshot.get("players", []):
		out.append("%s=%d/%d" % [String(player.get("id", "?")), int(player.get("deaths", -1)), int(player.get("revives_left", -1))])
	return out
