extends SceneTree

## test_v2_sim —— v2_sim.gd（单波确定性模拟）+ v2_run.gd（整关帧流）回归。
## 用手写 setup 字典，不依赖 v2_level.gd（A 并行实现）；结构照 API.md §1/§2。
## 失败只 print，不用 push_error：运行器的 ERROR 白名单只放过证书错误。

const V2Sim := preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
const V2Run := preload("res://tools/battle_lab/pve_v2/v2_run.gd")
const Core := preload("res://scripts/battle_core/point_circle/config.gd")

const OPEN_ROWS := [".....", ".....", "....."]
const OPEN_DEPLOY := ["10000", "00000", "00000"]
const BIG_ROWS := [".......", ".......", ".......", ".......", ".......", ".......", "......."]
const BIG_DEPLOY := ["1000000", "0000000", "0000000", "0000000", "0000000", "0000000", "0000000"]

var checks := 0
var failures: Array[String] = []


func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS SIM: ", label)
	else:
		failures.append(label)
		print("FAIL SIM: ", label)


# ---------------------------------------------------------------------------
# setup 构造（手写，结构与 API.md §1 engine_setup 一致）
# ---------------------------------------------------------------------------

func point_class(class_id: String, overrides: Dictionary = {}) -> Dictionary:
	var merged: Dictionary = Core.classes()[class_id].duplicate(true)
	merged.merge(overrides, true)
	return merged


func classes_with(class_id: String, overrides: Dictionary) -> Dictionary:
	var classes: Dictionary = Core.classes().duplicate(true)
	classes[class_id] = point_class(class_id, overrides)
	return classes


func make_setup(
	map_rows: Array,
	deployment: Array,
	placements: Array,
	templates: Dictionary,
	waves: Array,
	classes: Dictionary,
	rules: Dictionary = {}
) -> Dictionary:
	var width := String(map_rows[0]).length()
	var height := map_rows.size()
	var rules_out := {"max_units": 6, "timeout": 120.0, "default_seed": 0, "total_ticks": 7200}
	rules_out.merge(rules, true)
	return {
		"errors": [],
		"map": {"width": width, "height": height, "deployment": deployment, "terrain": map_rows},
		"classes": classes,
		"templates": templates,
		"placements": placements,
		"waves": waves,
		"rules": rules_out,
		"wave_count": waves.size(),
	}


func player(unit_id: String, class_id: String, cell: Vector2i) -> Dictionary:
	return {
		"id": unit_id,
		"team": "red",
		"class_id": class_id,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
	}


func enemy(unit_id: String, template_id: String, class_id: String, cell: Vector2i, stats: Dictionary) -> Dictionary:
	return {
		"unit_id": unit_id,
		"template_id": template_id,
		"class_id": class_id,
		"cell": cell,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
		"stats": stats,
	}


func wave(wave_id: String, wave_name: String, enemies: Array) -> Dictionary:
	return {"index": 0, "id": wave_id, "name": wave_name, "enemies": enemies}


func start(setup: Dictionary, wave_index: int, options: Dictionary = {}) -> Dictionary:
	var sim = V2Sim.new()
	var errors: Array[String] = sim.start_wave(setup, wave_index, options)
	check(errors.is_empty(), "start_wave 无错误 (wave %d): %s" % [wave_index, str(errors)])
	return {"sim": sim, "errors": errors}


func step_sim(sim, count: int) -> void:
	for _index in count:
		if String(sim.get_status()) != "running":
			return
		sim.step()


func finish_sim(sim, max_steps: int) -> int:
	var steps := 0
	while String(sim.get_status()) == "running" and steps < max_steps:
		sim.step()
		steps += 1
	return steps


func unit_of(sim, unit_id: String) -> Dictionary:
	return sim._units_by_id[unit_id]


func approx(a: float, b: float, tolerance: float = 0.001) -> bool:
	return absf(a - b) <= tolerance


func digest_frames(frames: Array) -> String:
	var parts: Array[String] = []
	for raw_frame in frames:
		var frame: Dictionary = raw_frame
		var line := "%s|w%d|t%d|c%d|%d|%d|%s|%s" % [
			String(frame.get("kind", "")),
			int(frame.get("wave_index", -1)),
			int(frame.get("tick", -1)),
			int(frame.get("cumulative_active_ticks", -1)),
			1 if bool(frame.get("wave_clear", false)) else 0,
			1 if bool(frame.get("wave_final", false)) else 0,
			String(frame.get("wave_outcome", "")),
			String(frame.get("result", "")),
		]
		var snapshot: Dictionary = frame.get("snapshot", {})
		for raw_unit in snapshot.get("units", []):
			var unit: Dictionary = raw_unit
			var position: Vector2 = unit.get("position", Vector2.ZERO)
			line += "|u:%s,%s,%.6f,%.6f,%.6f,%s,%s" % [
				String(unit.get("id", "")),
				String(unit.get("team", "")),
				float(unit.get("hp", 0.0)),
				position.x,
				position.y,
				String(unit.get("target_id", "")),
				String(unit.get("phase", "")),
			]
		for raw_projectile in snapshot.get("projectiles", []):
			var projectile: Dictionary = raw_projectile
			var projectile_position: Vector2 = projectile.get("position", Vector2.ZERO)
			line += "|p:%s,%s,%.6f,%.6f" % [
				String(projectile.get("id", "")),
				String(projectile.get("team", "")),
				projectile_position.x,
				projectile_position.y,
			]
		for raw_event in frame.get("events", []):
			line += "|e:" + str(raw_event)
		parts.append(line)
	return "\n".join(parts)


# ---------------------------------------------------------------------------
# 用例
# ---------------------------------------------------------------------------

## 开波同刻全部存在、格互异、零 RNG 消耗。
func case_wave_spawn() -> void:
	var classes := classes_with(
		"warrior", {"hp": 1000.0, "damage": 1.0, "range": 10.0, "attack_interval": 1.2}
	)
	var foe := point_class("warrior", {"hp": 100.0, "damage": 20.0, "range": 10.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_warrior": foe},
		[wave("w1", "第一波", [enemy("e1", "tpl_warrior", "warrior", Vector2i(4, 0), foe), enemy("e2", "tpl_warrior", "warrior", Vector2i(3, 2), foe)])],
		classes
	)
	var boot := start(setup, 0)
	var sim = boot["sim"]
	check((boot["errors"] as Array).is_empty(), "S1 单波 setup 可开波")
	var snapshot: Dictionary = sim.snapshot()
	check(int(snapshot["tick"]) == 0 and String(snapshot["phase"]) == "combat", "S1 开波 tick0/combat")
	check(int(snapshot["wave_index"]) == 1 and int(snapshot["wave_count"]) == 1, "S1 快照 wave_index 1基")
	check(String(snapshot["wave_id"]) == "w1" and String(snapshot["wave_name"]) == "第一波", "S1 快照波名")
	check(int(snapshot["active_ticks"]) == 0 and approx(float(snapshot["active_time"]), 0.0), "S1 开波 active 为 0")
	check(not bool(snapshot["tail_pending"]), "S1 开波无尾段")
	check((snapshot["units"] as Array).size() == 3, "S1 玩家+2 敌人同刻全部存在")
	var cells: Dictionary = {}
	for raw_unit in snapshot["units"]:
		var unit: Dictionary = raw_unit
		var position: Vector2 = unit["position"]
		cells["%d,%d" % [int(floor(position.x)), int(floor(position.y))]] = true
		check(unit.has("radius") and float(unit["radius"]) > 0.0, "S1 快照单位带 radius")
	check(cells.size() == 3, "S1 三个单位占不同格")
	check(int(snapshot["dead_count"]) == 0 and int(snapshot["enemy_count"]) == 2, "S1 敌人计数")
	var terrain_marker = sim._terrain.call("v2_stable_sort")
	check(terrain_marker == true, "S1 使用 V2StableTerrain 稳定排序地形")
	# 索敌零随机：10 步内 RNG 状态不变（父类平局抽样会消耗 RNG）。
	var rng_before: int = int(sim._rng.state)
	step_sim(sim, 10)
	check(int(sim._rng.state) == rng_before, "S1 索敌/移动不消耗 RNG")
	var p1_hp := float(unit_of(sim, "p1")["hp"])
	check(approx(p1_hp, 960.0), "S1 第一个 tick 两名敌人同刻命中 p1.hp=%.1f" % p1_hp)
	check(int(sim.snapshot()["active_ticks"]) == 10, "S1 战斗 active_ticks 随 tick 增长")


## 跨波完全重置：满血 / 原位 / 冷却全新 / 目标与死亡清空。
func case_wave_reset() -> void:
	var classes := classes_with(
		"warrior", {"hp": 1000.0, "damage": 1.0, "range": 10.0, "attack_interval": 1.2}
	)
	var foe := point_class("warrior", {"hp": 100.0, "damage": 20.0, "range": 10.0, "attack_interval": 1.2})
	var templates := {"tpl_warrior": foe}
	var waves := [
		wave("w1", "第一波", [enemy("e1", "tpl_warrior", "warrior", Vector2i(4, 0), foe), enemy("e2", "tpl_warrior", "warrior", Vector2i(3, 2), foe)]),
		wave("w2", "第二波", [enemy("e3", "tpl_warrior", "warrior", Vector2i(2, 2), foe), enemy("e4", "tpl_warrior", "warrior", Vector2i(1, 2), foe), enemy("e5", "tpl_warrior", "warrior", Vector2i(0, 2), foe)]),
	]
	var setup := make_setup(OPEN_ROWS, OPEN_DEPLOY, [player("p1", "warrior", Vector2i(0, 0))], templates, waves, classes)
	var first := start(setup, 0)
	var sim0 = first["sim"]
	step_sim(sim0, 5)
	var damaged_hp := float(unit_of(sim0, "p1")["hp"])
	check(damaged_hp < 1000.0, "S2 第一波中玩家确实掉血 p1.hp=%.1f" % damaged_hp)
	check(String(unit_of(sim0, "p1")["target_id"]) != "", "S2 第一波中玩家已有目标")
	var second := start(setup, 1)
	var sim1 = second["sim"]
	var p1: Dictionary = unit_of(sim1, "p1")
	check(approx(float(p1["hp"]), float(p1["max_hp"])) and approx(float(p1["hp"]), 1000.0), "S2 下一波满血")
	check((p1["position"] as Vector2).is_equal_approx(Vector2(0.5, 0.5)), "S2 下一波原位")
	check(String(p1["target_id"]) == "" and not bool(p1["attack_target_locked"]), "S2 下一波目标清空")
	check(String(p1["phase"]) == "idle" and not bool(p1["dead"]), "S2 下一波相位/死亡清空")
	check(int(p1["next_release_tick"]) == 0 and int(p1["release_tick"]) == 0 and int(p1["backswing_end_tick"]) == 0, "S2 下一波攻击计时全新")
	check(int(p1["retarget_tick"]) == 0, "S2 下一波重选计时全新")
	var snapshot: Dictionary = sim1.snapshot()
	check((snapshot["units"] as Array).size() == 4, "S2 下一波只有新阵容")
	var ids: Array[String] = []
	for raw_unit in snapshot["units"]:
		ids.append(String((raw_unit as Dictionary)["id"]))
	check(not ids.has("e1") and ids.has("e5"), "S2 敌人 id 不跨波复用")
	check(int(sim1.snapshot()["tick"]) == 0 and int(sim1.snapshot()["active_ticks"]) == 0, "S2 新实例从 tick0 开始")


## 同归于尽 => clear（敌人全灭即锁定，即使己方也全灭）。
func case_mutual_clear() -> void:
	var classes := classes_with(
		"warrior", {"hp": 10.0, "damage": 100.0, "range": 10.0, "attack_interval": 1.2}
	)
	var foe := point_class("warrior", {"hp": 10.0, "damage": 100.0, "range": 10.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_warrior": foe},
		[wave("w1", "同归", [enemy("e1", "tpl_warrior", "warrior", Vector2i(1, 0), foe)])],
		classes
	)
	var boot := start(setup, 0)
	var sim = boot["sim"]
	sim.step()
	var snapshot: Dictionary = sim.snapshot()
	check(String(sim.wave_outcome()) == "clear", "S3 同时全灭算 clear")
	check(String(sim.get_status()) == "finished" and String(snapshot["phase"]) == "finished", "S3 无尾段立即 finished")
	check(int(sim.active_ticks()) == 1, "S3 active_ticks 冻结在 1")
	check(int(snapshot["dead_count"]) == 2 and int(snapshot["dead_players"]) == 1 and int(snapshot["dead_enemies"]) == 1, "S3 双方都死")
	check(not bool(sim.tail_pending()), "S3 无尾段")


## 己方先灭但有己方有效伤害 => 继续跑，最后反杀 clear。
func case_party_dead_then_kill() -> void:
	var classes := classes_with(
		"archer",
		{
			"hp": 10.0,
			"damage": 100.0,
			"range": 3.0,
			"windup": 0.0,
			"attack_interval": 1.0,
			"projectile_speed": 1.0,
		}
	)
	var foe := point_class("warrior", {"hp": 100.0, "damage": 100.0, "range": 3.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "archer", Vector2i(0, 0))],
		{"tpl_warrior": foe},
		[wave("w1", "反杀", [enemy("e1", "tpl_warrior", "warrior", Vector2i(2, 0), foe)])],
		classes
	)
	var boot := start(setup, 0)
	var sim = boot["sim"]
	step_sim(sim, 5)
	check(String(sim.get_status()) == "running", "S4 己方全灭后仍在跑")
	check(String(sim.wave_outcome()) == "", "S4 己方全灭不算失败（有己方余弹）")
	check(int(sim.snapshot()["dead_players"]) == 1, "S4 玩家已阵亡")
	check(int(sim.snapshot()["dead_enemies"]) == 0, "S4 敌人尚未死亡")
	finish_sim(sim, 600)
	check(String(sim.wave_outcome()) == "clear", "S4 己方余弹反杀判 clear")
	check(String(sim.get_status()) == "finished", "S4 反杀后 finished")
	check(int(sim.active_ticks()) > 60, "S4 等箭飞行期间计分时间继续（active_ticks > 60）")
	check(int(sim.snapshot()["dead_enemies"]) == 1, "S4 敌人确实被反杀")


## 己方先灭且没有任何己方余伤 => party_dead（立即失败）。
func case_party_dead_no_damage() -> void:
	var classes := classes_with(
		"warrior", {"hp": 10.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2}
	)
	var foe := point_class("warrior", {"hp": 100.0, "damage": 100.0, "range": 10.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_warrior": foe},
		[wave("w1", "团灭", [enemy("e1", "tpl_warrior", "warrior", Vector2i(1, 0), foe)])],
		classes
	)
	var boot := start(setup, 0)
	var sim = boot["sim"]
	sim.step()
	check(String(sim.wave_outcome()) == "party_dead", "S5 己方先灭无余伤判 party_dead")
	check(String(sim.reason()) == "party_wiped", "S5 原因是 party_wiped")
	check(String(sim.snapshot()["phase"]) == "party_dead", "S5 相位 party_dead")
	check(String(sim.get_status()) == "finished" and int(sim.active_ticks()) == 1, "S5 立即结束且 active_ticks=1")


## 胜利尾段：冻结 active_ticks，只播敌方余弹，玩家可能掉血但不改变胜利。
func case_victory_tail() -> void:
	var classes := classes_with(
		"archer",
		{
			"hp": 100.0,
			"damage": 100.0,
			"range": 5.0,
			"windup": 0.0,
			"attack_interval": 2.0,
			"projectile_speed": 4.0,
		}
	)
	var foe := point_class(
		"archer",
		{
			"hp": 10.0,
			"damage": 10.0,
			"range": 5.0,
			"windup": 0.0,
			"attack_interval": 2.0,
			"projectile_speed": 1.0,
		}
	)
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "archer", Vector2i(0, 0))],
		{"tpl_archer": foe},
		[wave("w1", "尾段", [enemy("e1", "tpl_archer", "archer", Vector2i(3, 0), foe)])],
		classes
	)
	var boot := start(setup, 0)
	var sim = boot["sim"]
	var clear_tick := -1
	var clear_snapshot: Dictionary = {}
	var tail_attacks := 0
	var tail_events_seen := 0
	var steps := 0
	while String(sim.get_status()) == "running" and steps < 600:
		sim.step()
		steps += 1
		var events: Array = sim.drain_events()
		var locked := clear_tick >= 0
		if String(sim.wave_outcome()) == "clear" and clear_tick < 0:
			clear_tick = int(sim.snapshot()["tick"])
			clear_snapshot = sim.snapshot()
			check(String(clear_snapshot["phase"]) == "victory_tail", "S6 清光当帧进入 victory_tail")
			check(bool(clear_snapshot["tail_pending"]), "S6 清光当帧仍有敌方余弹")
		elif locked:
			tail_events_seen += events.size()
			for raw_event in events:
				if String((raw_event as Dictionary).get("type", "")) == "attack":
					tail_attacks += 1
	var expected_tick := 1 + int(ceil((3.0 - 0.3) / (4.0 / 60.0)))
	check(clear_tick == expected_tick, "S6 清光发生在解析求得的命中帧 actual=%d expected=%d" % [clear_tick, expected_tick])
	var frozen_active := int(sim.active_ticks())
	check(frozen_active == clear_tick, "S6 active_ticks 冻结在清光 tick=%d active=%d" % [clear_tick, frozen_active])
	var snapshot: Dictionary = sim.snapshot()
	check(int(snapshot["tick"]) > frozen_active, "S6 尾段继续推进 tick")
	check(approx(float(snapshot["active_time"]), float(frozen_active) / 60.0), "S6 尾段 active_time 不增长")
	check(String(snapshot["phase"]) == "finished" and String(snapshot["wave_outcome"]) == "clear", "S6 尾段结束仍 clear/finished")
	check(approx(float(unit_of(sim, "p1")["hp"]), 90.0), "S6 尾段敌方余弹仍能伤害玩家")
	check(tail_attacks == 0, "S6 尾段不再产生任何攻击动作")
	var all_blue := true
	for raw_projectile in clear_snapshot["projectiles"]:
		if String((raw_projectile as Dictionary)["team"]) != "blue":
			all_blue = false
	check(all_blue, "S6 胜利锁定后只保留敌方弹体（己方余弹忽略）")
	check(tail_events_seen > 0, "S6 尾段确实消费伤害/结束事件")


## 截止步（含）伤害先生效：该步击杀敌人 => clear 而不是 timeout。
func case_deadline_damage_first() -> void:
	var classes := classes_with(
		"warrior", {"hp": 10.0, "damage": 100.0, "range": 10.0, "attack_interval": 10.0}
	)
	var foe := point_class("warrior", {"hp": 10.0, "damage": 1.0, "range": 10.0, "attack_interval": 10.0})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_warrior": foe},
		[wave("w1", "截止", [enemy("e1", "tpl_warrior", "warrior", Vector2i(1, 0), foe)])],
		classes
	)
	var boot := start(setup, 0, {"budget_ticks": 1})
	var sim = boot["sim"]
	sim.step()
	check(String(sim.wave_outcome()) == "clear", "S7 截止步伤害先生效：击杀算 clear")
	check(int(sim.active_ticks()) == 1, "S7 截止步 clear 时 active_ticks=budget")
	check(String(sim.get_status()) == "finished", "S7 截止步 clear 后 finished")

	var tank_classes := classes_with("warrior", {"hp": 10.0, "damage": 0.0, "range": 10.0, "attack_interval": 10.0})
	var timeout_foe := point_class("warrior", {"hp": 100.0, "damage": 1.0, "range": 10.0, "attack_interval": 10.0})
	var timeout_setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_warrior": timeout_foe},
		[wave("w1", "超时", [enemy("e1", "tpl_warrior", "warrior", Vector2i(1, 0), timeout_foe)])],
		tank_classes
	)
	var timeout_boot := start(timeout_setup, 0, {"budget_ticks": 1})
	var timeout_sim = timeout_boot["sim"]
	timeout_sim.step()
	check(String(timeout_sim.wave_outcome()) == "timeout", "S7 未 clear 的截止步判 timeout")
	check(String(timeout_sim.snapshot()["phase"]) == "finished" and String(timeout_sim.reason()) == "timeout", "S7 超时相位/原因")
	check(int(timeout_sim.active_ticks()) == 1, "S7 超时 active_ticks=budget")


## 中间波在"刚好截止步"清除 => 整关 timeout，不发下一波。
func case_run_intermediate_deadline() -> void:
	var classes := classes_with(
		"warrior", {"hp": 10.0, "damage": 100.0, "range": 10.0, "attack_interval": 1.2}
	)
	var weak := point_class("warrior", {"hp": 10.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2})
	var strong := point_class("warrior", {"hp": 1000.0, "damage": 1000.0, "range": 10.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_weak": weak, "tpl_strong": strong},
		[
			wave("w1", "第一波", [enemy("e1", "tpl_weak", "warrior", Vector2i(4, 0), weak)]),
			wave("w2", "第二波", [enemy("e2", "tpl_strong", "warrior", Vector2i(4, 2), strong)]),
		],
		classes,
		{"total_ticks": 1}
	)
	var run = V2Run.new()
	var errors: Array[String] = run.begin(setup, {})
	check(errors.is_empty(), "S8 整关 begin 无错误: " + str(errors))
	var frames: Array = []
	var done: bool = run.pump(4000, frames)
	check(done, "S8 整关在 4000 帧内结束")
	check(String(run.result()) == "timeout", "S8 中间波截止步清除 => 整关 timeout")
	var last: Dictionary = frames[frames.size() - 1]
	check(String(last["kind"]) == "end" and String(last["result"]) == "timeout", "S8 末帧是 end/timeout")
	var saw_next_wave := false
	for raw_frame in frames:
		if String((raw_frame as Dictionary).get("kind", "")) == "sim" and int((raw_frame as Dictionary)["wave_index"]) == 1:
			saw_next_wave = true
	check(not saw_next_wave, "S8 没有发出第二波任何帧")
	var summary: Dictionary = run.summary()
	check(int(summary["total_active_ticks"]) == 1 and int(summary["remaining_ticks"]) == 0, "S8 只用掉 1 个 tick")
	check((summary["wave_scores"] as Array).size() == 1, "S8 只有第一波计分")
	check(String(summary["reason"]) == "deadline", "S8 原因 deadline")


## 末波在截止步清除 => 整关 victory。
func case_run_final_deadline() -> void:
	var classes := classes_with(
		"warrior", {"hp": 10.0, "damage": 100.0, "range": 10.0, "attack_interval": 1.2}
	)
	var weak := point_class("warrior", {"hp": 10.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_weak": weak},
		[wave("w1", "末波", [enemy("e1", "tpl_weak", "warrior", Vector2i(4, 0), weak)])],
		classes,
		{"total_ticks": 1}
	)
	var run = V2Run.new()
	check((run.begin(setup, {}) as Array).is_empty(), "S9 单波整关 begin 无错误")
	var frames: Array = []
	check(run.pump(4000, frames), "S9 整关结束")
	check(String(run.result()) == "victory", "S9 末波截止步清除 => victory")
	var summary: Dictionary = run.summary()
	check(int(summary["total_active_ticks"]) == 1 and int(summary["remaining_ticks"]) == 0, "S9 用满 1 tick")
	check(approx(float(summary["total_time"]), 1.0 / 60.0), "S9 total_time 由 tick 换算")
	var end_frame: Dictionary = frames[frames.size() - 1]
	check(String(end_frame["kind"]) == "end" and String(end_frame["result"]) == "victory", "S9 末帧 end/victory")
	check(String(end_frame["reason"]) == "wave_cleared", "S9 结束原因 wave_cleared")


## 等角平局：红方取向下（顺时针）、蓝方取向上；同角用稳定自然 id。
func case_angle_ties() -> void:
	var classes := classes_with(
		"warrior", {"hp": 1000.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2}
	)
	var foe := point_class("warrior", {"hp": 100.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2})
	var red_setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "warrior", Vector2i(3, 3))],
		{"tpl_warrior": foe},
		[
			wave("w1", "红方平局", [
				enemy("e1", "tpl_warrior", "warrior", Vector2i(4, 2), foe),
				enemy("e2", "tpl_warrior", "warrior", Vector2i(4, 4), foe),
			])
		],
		classes
	)
	var red_boot := start(red_setup, 0)
	var red_sim = red_boot["sim"]
	red_sim.step()
	check(String(unit_of(red_sim, "p1")["target_id"]) == "e2", "S10 红方等角取向下行（cross>0 优先）")

	var blue_setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "warrior", Vector2i(2, 4)), player("p2", "warrior", Vector2i(2, 6))],
		{"tpl_archer": point_class("archer", {"hp": 100.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2})},
		[
			wave("w1", "蓝方平局", [
				enemy("e1", "tpl_archer", "archer", Vector2i(3, 5), point_class("archer", {"hp": 100.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2}))
			])
		],
		classes
	)
	var blue_boot := start(blue_setup, 0)
	var blue_sim = blue_boot["sim"]
	blue_sim.step()
	check(String(unit_of(blue_sim, "e1")["target_id"]) == "p1", "S10 蓝方等角取向上行（cross>0 优先）")

	var same_angle_setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_warrior": foe},
		[
			wave("w1", "同角", [
				enemy("e10", "tpl_warrior", "warrior", Vector2i(3, 0), foe),
				enemy("e2", "tpl_warrior", "warrior", Vector2i(2, 0), foe),
				enemy("e1", "tpl_warrior", "warrior", Vector2i(1, 0), foe),
			])
		],
		classes
	)
	var same_boot := start(same_angle_setup, 0)
	var same_sim = same_boot["sim"]
	var picker: Dictionary = unit_of(same_sim, "p1")
	var candidates: Array = ["e10", "e2", "e1"]
	check(String(same_sim._deterministic_pick(picker, candidates)) == "e1", "S10 同角同向取稳定自然 id（e1）")
	check(String(same_sim._deterministic_pick(picker, ["e10", "e2"])) == "e2", "S10 自然键 e2 在 e10 前")
	check(String(same_sim._deterministic_pick(picker, ["e2"])) == "e2", "S10 单候选不消耗决策")


## 追击每 tick 重选；前摇开始后锁定目标且原地不动。
func case_chase_and_windup_lock() -> void:
	var classes: Dictionary = Core.classes().duplicate(true)
	# 玩家数值只来自 setup.classes：p1 = 需要移动的追击者（射手，射程极小），
	# p2 = 一击必杀的近战杀手（战士，大射程）。
	classes["archer"] = point_class(
		"archer",
		{
			"hp": 1000.0,
			"damage": 1.0,
			"range": 0.3,
			"windup": 0.0,
			"move_speed": 1.5,
			"attack_interval": 1.2,
			"projectile_speed": 7.0,
		}
	)
	classes["warrior"] = point_class(
		"warrior",
		{"hp": 1000.0, "damage": 50.0, "range": 10.0, "move_speed": 1.5, "attack_interval": 1.2}
	)
	var first_runner := point_class(
		"warrior",
		{"hp": 50.0, "damage": 0.0, "range": 0.3, "move_speed": 1.5, "attack_interval": 1.2}
	)
	var second_runner := point_class(
		"warrior",
		{"hp": 1000.0, "damage": 0.0, "range": 0.3, "move_speed": 1.5, "attack_interval": 1.2}
	)
	var chase_setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "archer", Vector2i(0, 3)), player("p2", "warrior", Vector2i(0, 0))],
		{"tpl_first": first_runner, "tpl_second": second_runner},
		[
			wave("w1", "追击", [
				enemy("e1", "tpl_first", "warrior", Vector2i(2, 3), first_runner),
				enemy("e2", "tpl_second", "warrior", Vector2i(4, 3), second_runner),
			])
		],
		classes
	)
	# p2 先杀 e1：p1 的最近目标从 e1 切到 e2；p1 自己每 tick 重选。
	var chase_boot := start(chase_setup, 0)
	var chase_sim = chase_boot["sim"]
	chase_sim.step()
	check(String(unit_of(chase_sim, "p1")["target_id"]) == "e1", "S11 追击首帧选最近敌人")
	var moved_to: Vector2 = unit_of(chase_sim, "p1")["position"]
	check(moved_to.x > 0.5, "S11 追击帧已经移动")
	chase_sim.step()
	check(String(unit_of(chase_sim, "p1")["target_id"]) == "e2", "S11 旧目标死亡后下一 tick 重选")
	check(int(unit_of(chase_sim, "p1")["retarget_tick"]) == 2, "S11 每 tick 都重选（retarget_tick=tick+1）")
	var windup_classes := classes_with(
		"archer",
		{
			"hp": 1000.0,
			"damage": 5.0,
			"range": 10.0,
			"windup": 0.2,
			"attack_interval": 1.0,
			"projectile_speed": 7.0,
		}
	)
	var idle_foe := point_class("warrior", {"hp": 100.0, "damage": 0.0, "range": 0.3, "attack_interval": 1.2})
	var windup_setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "archer", Vector2i(3, 3))],
		{"tpl_idle": idle_foe},
		[
			wave("w1", "前摇", [
				enemy("e1", "tpl_idle", "warrior", Vector2i(4, 2), idle_foe),
				enemy("e2", "tpl_idle", "warrior", Vector2i(4, 4), idle_foe),
			])
		],
		windup_classes
	)
	var windup_boot = start(windup_setup, 0)
	var windup_sim = windup_boot["sim"]
	windup_sim.drain_events()
	windup_sim.step()
	var locked_target := String(unit_of(windup_sim, "p1")["target_id"])
	check(locked_target == "e2", "S11 前摇目标 = 等角平局结果")
	check(String(unit_of(windup_sim, "p1")["phase"]) == "windup", "S11 首帧进入前摇")
	check(bool(unit_of(windup_sim, "p1")["attack_target_locked"]), "S11 前摇锁定标记")
	check(int(unit_of(windup_sim, "p1")["release_tick"]) == 12, "S11 前摇 0.2s = 12 tick 释放")
	var locked_position: Vector2 = unit_of(windup_sim, "p1")["position"]
	var stable := true
	for _index in 11:
		windup_sim.step()
		if String(unit_of(windup_sim, "p1")["phase"]) != "windup":
			stable = false
		if String(unit_of(windup_sim, "p1")["target_id"]) != locked_target:
			stable = false
		if not (unit_of(windup_sim, "p1")["position"] as Vector2).is_equal_approx(locked_position):
			stable = false
	check(stable, "S11 前摇期间目标/位置不变")
	var spawn_events: Array = []
	windup_sim.step()
	spawn_events = windup_sim.drain_events()
	var spawned := false
	var spawn_tick := -1
	var spawn_target := ""
	for raw_event in spawn_events:
		var event: Dictionary = raw_event
		if String(event.get("type", "")) == "projectile_spawn":
			spawned = true
			spawn_tick = int(event.get("tick", -1))
			spawn_target = String(event.get("target_id", ""))
	check(spawned and spawn_tick == 12, "S11 前摇结束在 release_tick 释放")
	check(spawn_target == locked_target, "S11 释放仍打锁定目标")


## Test strict windup replacement and clipping when a reused route ends inside range.
func case_windup_retarget_and_attack_stop() -> void:
	var classes := classes_with("archer", {"range": 2.0, "windup": 0.2, "move_speed": 6.0})
	var foe := point_class("warrior", {})
	var setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "archer", Vector2i(3, 3))],
		{"foe": foe},
		[wave("w1", "retarget", [
			enemy("e1", "foe", "warrior", Vector2i(4, 2), foe),
			enemy("e2", "foe", "warrior", Vector2i(4, 4), foe),
		])],
		classes
	)
	var sim = start(setup, 0)["sim"]
	var archer := unit_of(sim, "p1")
	var original := unit_of(sim, "e1")
	var nearer := unit_of(sim, "e2")
	archer["target_id"] = "e1"
	archer["attack_target_locked"] = true
	archer["phase"] = "cooldown"
	archer["next_release_tick"] = 20
	sim._target_epsilon = 0.125
	archer["position"] = Vector2(3.5, 3.5)
	original["position"] = Vector2(5, 3.5)
	nearer["position"] = Vector2(4.875, 3.5)
	nearer["hurt_radius"] = 0.25
	original["hurt_radius"] = 0.25
	sim._begin_windups(8)
	check(archer.target_id == "e1" and archer.phase == "windup", "exact epsilon keeps current target")
	archer["phase"] = "cooldown"
	nearer["position"] = Vector2(4.75, 3.5)
	sim._begin_windups(7)
	check(archer.target_id == "e1" and archer.phase == "cooldown", "no replacement before the attack is ready")
	sim._begin_windups(8)
	check(archer.target_id == "e2" and archer.phase == "windup", "strictly closer target replaces at windup")
	original["position"] = Vector2(4, 3.5)
	sim._begin_windups(9)
	check(archer.target_id == "e2", "an active windup retains its target")

	# An old path can go past the new attack boundary after the target moves.
	# Two archers at different offsets on opposite sides still stop equally far away.
	archer["position"] = Vector2(2.73, 5)
	original["position"] = Vector2(5, 5)
	sim._route_cache["p1"] = {
		"reachable": true, "tick": sim._tick, "target_id": "e1",
		"target_cell": Vector2i(5, 5), "target_position": Vector2(5.08, 5),
		"source": archer["position"], "path": [Vector2(2.77, 5), Vector2(2.83, 5)],
	}
	var capped: Vector2 = sim._position_toward(archer, original)
	check(capped.is_equal_approx(Vector2(2.75, 5)), "battle movement clips before the cached waypoint")
	var target := {"position": Vector2(5, 5), "hurt_radius": 0.25}
	var terrain = sim._terrain
	var left: Vector2 = terrain.advance(Vector2(2.73, 5), [Vector2(4, 5)], 0.1, target, 2.25)
	var right: Vector2 = terrain.advance(Vector2(7.33, 5), [Vector2(6, 5)], 0.1, target, 2.25)
	check(left.is_equal_approx(Vector2(2.75, 5)), "left archer stops at nominal reach")
	check(right.is_equal_approx(Vector2(7.25, 5)), "right archer stops at nominal reach")
	check(is_equal_approx(left.distance_to(target.position), right.distance_to(target.position)), "different substeps do not break distance ties")
	var before_range: Vector2 = terrain.advance(Vector2(2.5, 5), [Vector2(4, 5)], 0.1, target, 2.25)
	check(before_range.is_equal_approx(Vector2(2.6, 5)), "out-of-range movement still uses the normal budget")
	var rect := {"position": Vector2(5, 5), "hurt_shape": "rect", "body_size": Vector2(2, 2)}
	var corner: Vector2 = terrain.advance(Vector2(3, 3), [Vector2(3.1, 3.1), Vector2(5, 5)], 2.0, rect, 1.0)
	var expected := Vector2.ONE * (4.0 - sqrt(0.5))
	check(corner.is_equal_approx(expected), "rounded rectangle clips along the actual route, including its corner")


## probe_unit：与首次索敌同一实现，且不推进 tick、不留副作用。
func case_probe() -> void:
	var classes: Dictionary = Core.classes().duplicate(true)
	classes["warrior"] = point_class(
		"warrior", {"hp": 1000.0, "damage": 1.0, "range": 0.3, "move_speed": 1.5, "attack_interval": 1.2}
	)
	var runner := point_class("warrior", {"hp": 1000.0, "damage": 0.0, "range": 0.3, "move_speed": 1.5, "attack_interval": 1.2})
	var probe_setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 3))],
		{"tpl_runner": runner},
		[
			wave("w1", "probe", [
				enemy("e1", "tpl_runner", "warrior", Vector2i(3, 3), runner),
				enemy("e2", "tpl_runner", "warrior", Vector2i(0, 6), runner),
			])
		],
		classes
	)
	var boot := start(probe_setup, 0)
	var sim = boot["sim"]
	var before: Dictionary = sim.snapshot()
	var probe: Dictionary = sim.probe_unit("p1")
	var after: Dictionary = sim.snapshot()
	check(int(after["tick"]) == 0 and int(before["tick"]) == 0, "S12 probe 不推进 tick")
	check(str(after["units"]) == str(before["units"]), "S12 probe 不改变单位状态")
	check(sim.drain_events().is_empty(), "S12 probe 不产生事件")
	check(sim._route_cache.is_empty(), "S12 probe 不留下路线缓存")
	check(String(probe["unit_id"]) == "p1" and String(probe["team"]) == "red", "S12 probe 身份字段")
	check(String(probe["target_id"]) == "e1", "S12 probe 选中最近敌人")
	check(String(probe["reason"]) == "route", "S12 射程外 reason=route")
	check(not bool(probe["in_range"]) and not bool(probe["attackable"]), "S12 射程外 attackable=false")
	var route: Dictionary = probe["route"]
	check(bool(route["reachable"]) and (route["path"] as Array).size() >= 1, "S12 给出可达初始路线")
	check(str(probe["path"]) == str(route["path"]), "S12 path 与 route.path 一致")
	check(approx(float(probe["range"]), 0.3) and approx(float(probe["hurt_radius"]), 0.3), "S12 射程/受击半径")
	check((probe["position"] as Vector2).is_equal_approx(Vector2(0.5, 3.5)), "S12 单位位置")
	check((probe["target_position"] as Vector2).is_equal_approx(Vector2(3.5, 3.5)), "S12 目标位置")
	var again: Dictionary = sim.probe_unit("p1")
	check(str(again) == str(probe), "S12 重复 probe 结果完全一致")
	sim.step()
	check(String(unit_of(sim, "p1")["target_id"]) == String(probe["target_id"]), "S12 probe 目标 = 首次索敌目标")

	var in_range_classes := classes_with(
		"warrior", {"hp": 1000.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2}
	)
	var foe := point_class("warrior", {"hp": 100.0, "damage": 0.0, "range": 10.0, "attack_interval": 1.2})
	var in_range_setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "warrior", Vector2i(3, 3))],
		{"tpl_warrior": foe},
		[
			wave("w1", "射程内", [
				enemy("e1", "tpl_warrior", "warrior", Vector2i(4, 2), foe),
				enemy("e2", "tpl_warrior", "warrior", Vector2i(4, 4), foe),
			])
		],
		in_range_classes
	)
	var in_range_boot := start(in_range_setup, 0)
	var in_range_sim = in_range_boot["sim"]
	var in_range_probe: Dictionary = in_range_sim.probe_unit("p1")
	check(String(in_range_probe["reason"]) == "in_range", "S12 射程内 reason=in_range")
	check(bool(in_range_probe["in_range"]) and bool(in_range_probe["attackable"]), "S12 射程内 attackable=true")
	check((in_range_probe["route"]["path"] as Array).is_empty(), "S12 射程内不给路线")
	check(approx(float(in_range_probe["edge_distance"]), sqrt(2.0) - 0.3, 0.01), "S12 边缘距离 = 距离 - 受击半径")
	check(String(in_range_probe["target_id"]) == "e2", "S12 射程内目标也是等角平局结果")
	in_range_sim.step()
	check(String(unit_of(in_range_sim, "p1")["target_id"]) == "e2", "S12 射程内 probe 目标 = 首次索敌")


## 整关帧流：帧结构 / 开波边界帧 / 计分 / 可复现（含 pump 分片不变性）。
func case_run_frames_and_repro() -> void:
	var classes := classes_with(
		"archer",
		{
			"hp": 100.0,
			"damage": 100.0,
			"range": 5.0,
			"windup": 0.0,
			"attack_interval": 2.0,
			"projectile_speed": 4.0,
		}
	)
	var foe := point_class(
		"archer",
		{
			"hp": 10.0,
			"damage": 10.0,
			"range": 5.0,
			"windup": 0.0,
			"attack_interval": 2.0,
			"projectile_speed": 1.0,
		}
	)
	var runner := point_class("warrior", {"hp": 200.0, "damage": 5.0, "range": 0.3, "attack_interval": 1.2})
	var setup := make_setup(
		BIG_ROWS,
		BIG_DEPLOY,
		[player("p1", "archer", Vector2i(0, 0))],
		{"tpl_archer": foe, "tpl_runner": runner},
		[
			wave("w1", "第一波", [enemy("e1", "tpl_archer", "archer", Vector2i(3, 0), foe)]),
			wave("w2", "第二波", [enemy("e2", "tpl_runner", "warrior", Vector2i(6, 6), runner)]),
		],
		classes,
		{"total_ticks": 6000}
	)
	var run_a = V2Run.new()
	check((run_a.begin(setup, {}) as Array).is_empty(), "S13 两波整关 begin 无错误")
	var frames_a: Array = []
	check(run_a.pump(20000, frames_a), "S13 整关结束（一次 pump）")
	check(String(run_a.result()) == "victory", "S13 两波全清 = victory")
	# 帧结构
	var clear_frames := 0
	var start_frames := 0
	var last_wave_index := -1
	var start_cumulative: Dictionary = {}
	var start_player_hp: Dictionary = {}
	var final_counts: Dictionary = {}
	for raw_frame in frames_a:
		var frame: Dictionary = raw_frame
		if String(frame["kind"]) == "sim":
			for key in ["wave_index", "tick", "snapshot", "events", "wave_outcome", "wave_clear", "wave_final", "cumulative_active_ticks"]:
				if not frame.has(key):
					check(false, "S13 帧缺字段: " + String(key))
			if bool(frame["wave_clear"]):
				clear_frames += 1
			if bool(frame["wave_final"]):
				final_counts[int(frame["wave_index"])] = int(final_counts.get(int(frame["wave_index"]), 0)) + 1
			if int(frame["tick"]) == 0:
				start_frames += 1
				check(bool(frame["wave_start"]), "S13 开波帧带 wave_start")
				var start_snapshot: Dictionary = frame["snapshot"]
				start_cumulative[int(frame["wave_index"])] = int(frame["cumulative_active_ticks"])
				check(int(start_snapshot["active_ticks"]) == 0, "S13 开波帧自身 active_ticks=0")
				for raw_unit in start_snapshot["units"]:
					var unit: Dictionary = raw_unit
					if String(unit["id"]) == "p1":
						start_player_hp[int(frame["wave_index"])] = float(unit["hp"])
			last_wave_index = maxi(last_wave_index, int(frame["wave_index"]))
		else:
			check(String(frame["kind"]) == "end", "S13 末帧 kind=end")
			for key in ["result", "reason", "summary"]:
				check(frame.has(key), "S13 end 帧字段存在: " + String(key))
	check(clear_frames == 2, "S13 每波只发一次 wave_clear")
	check(start_frames == 2, "S13 每波都有一个 tick0 开波帧")
	check(last_wave_index == 1, "S13 帧的 wave_index 是 0 基")
	check(int(final_counts.get(0, 0)) == 1 and int(final_counts.get(1, 0)) == 1, "S13 每波恰好一帧 wave_final")
	check(int(start_cumulative.get(0, -1)) == 0, "S13 首波开波帧 cumulative=0")
	check(approx(float(start_player_hp.get(0, 0.0)), 100.0), "S13 首波开波帧满血")
	check(approx(float(start_player_hp.get(1, -1.0)), 100.0), "S13 重组用 tick0 满血快照（不是上波残血）")
	var summary: Dictionary = run_a.summary()
	check((summary["wave_scores"] as Array).size() == 2, "S13 两波计分")
	check(int(summary["total_active_ticks"]) > 0 and int(summary["remaining_ticks"]) > 0, "S13 剩余预算")
	var scores: Array = summary["wave_scores"]
	var cumulative_ok := approx(float((scores[0] as Dictionary)["clear_time"]), float((scores[0] as Dictionary)["duration"]))
	check(cumulative_ok, "S13 第一波 clear_time = 自身用时")
	check(approx(float((scores[1] as Dictionary)["clear_time"]), float(summary["total_time"])), "S13 第二波 clear_time = 累计用时")

	check(int(start_cumulative.get(1, -1)) == int(round(float((scores[0] as Dictionary)["duration"]) * 60.0)), "S13 新一波开波帧 cumulative 只含已完成波用时")

	# 可复现：同 setup 再来一次（逐帧 pump），摘要完全一致。
	var run_b = V2Run.new()
	check((run_b.begin(setup, {}) as Array).is_empty(), "S13 第二次 begin 无错误")
	var frames_b: Array = []
	var guard := 0
	while not run_b.pump(1, frames_b) and guard < 20000:
		guard += 1
	var digest_a := digest_frames(frames_a)
	var digest_b := digest_frames(frames_b)
	check(digest_a == digest_b, "S13 两次运行逐帧完全一致（含分片 pump）")
	check(int(frames_a.size()) == int(frames_b.size()), "S13 两次运行帧数一致")

	# 失败也要有 end 帧：第二波敌人不可达 => 超时/僵局都能收尾。
	var boss := point_class("warrior", {"hp": 100000.0, "damage": 100000.0, "range": 0.3, "attack_interval": 1.2})
	var fail_setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_boss": boss},
		[wave("w1", "必败", [enemy("e9", "tpl_boss", "warrior", Vector2i(4, 2), boss)])],
		classes_with("warrior", {"hp": 10.0, "damage": 1.0, "range": 0.3, "move_speed": 1.5, "attack_interval": 1.2}),
		{"total_ticks": 24}
	)
	var run_c = V2Run.new()
	check((run_c.begin(fail_setup, {}) as Array).is_empty(), "S13 失败用例 begin 无错误")
	var frames_c: Array = []
	check(run_c.pump(4000, frames_c), "S13 失败用例也正常收尾")
	check(String(run_c.result()) == "defeat" or String(run_c.result()) == "timeout", "S13 打不过 => defeat/timeout")
	check(String((frames_c[frames_c.size() - 1] as Dictionary)["kind"]) == "end", "S13 失败也有 end 帧")


## v2 地形子类：相等 lower 键按候选编号稳定排序（重复、乱序输入都得到同一顺序）。
func case_stable_candidate_sort() -> void:
	var terrain = V2Sim.V2StableTerrain.new()
	check(terrain.call("v2_stable_sort") == true, "S14 V2StableTerrain 标记可识别")
	var keys := PackedFloat64Array()
	keys.resize(6)
	keys[0] = 2.0
	keys[1] = 1.0
	keys[2] = 1.0
	keys[3] = 1.0
	keys[4] = 0.5
	keys[5] = 2.0
	var expected: Array[int] = [4, 1, 2, 3, 0, 5]
	var permutations := [[5, 3, 1, 4, 2, 0], [0, 1, 2, 3, 4, 5], [4, 2, 0, 5, 3, 1], [5, 4, 3, 2, 1, 0]]
	var stable_all := true
	for _round in 10:
		for raw_perm in permutations:
			var indices: Array[int] = []
			for value in (raw_perm as Array):
				indices.append(int(value))
			terrain._sort_candidate_indices(indices, keys)
			if str(indices) != str(expected):
				stable_all = false
	check(stable_all, "S14 相等 lower 键 => 按候选编号升序（10 轮 4 种输入顺序一致）")
	var tie_keys := PackedFloat64Array()
	tie_keys.resize(4)
	tie_keys[0] = 3.0
	tie_keys[1] = 3.0
	tie_keys[2] = 3.0
	tie_keys[3] = 3.0
	var all_tied: Array[int] = [3, 2, 1, 0]
	terrain._sort_candidate_indices(all_tied, tie_keys)
	check(str(all_tied) == str([0, 1, 2, 3]), "S14 全相等键 => 升序编号")
	terrain._sort_candidate_indices(all_tied, tie_keys)
	check(str(all_tied) == str([0, 1, 2, 3]), "S14 已排序输入重复调用结果不变")


## 中间波在截止步清除 + 敌方余弹仍在飞 => 立即冻结整关 timeout，不发尾段帧；
## 末波同样场景允许有效尾段并仍然 victory。
func case_intermediate_deadline_freezes() -> void:
	var classes := classes_with(
		"warrior", {"hp": 100.0, "damage": 100.0, "range": 10.0, "attack_interval": 1.2}
	)
	var flyer := point_class(
		"archer",
		{
			"hp": 10.0,
			"damage": 5.0,
			"range": 10.0,
			"windup": 0.0,
			"attack_interval": 5.0,
			"projectile_speed": 0.5,
		}
	)
	var dummy := point_class("warrior", {"hp": 10.0, "damage": 1.0, "range": 1.0, "attack_interval": 1.2})
	var setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_flyer": flyer, "tpl_dummy": dummy},
		[
			wave("w1", "第一波", [enemy("e1", "tpl_flyer", "archer", Vector2i(1, 0), flyer)]),
			wave("w2", "第二波", [enemy("e2", "tpl_dummy", "warrior", Vector2i(4, 2), dummy)]),
		],
		classes,
		{"total_ticks": 1}
	)
	var boot := start(setup, 0, {"budget_ticks": 1})
	var sim = boot["sim"]
	sim.step()
	check(String(sim.wave_outcome()) == "clear", "S15 中间波截止步清除仍算 clear")
	check(String(sim.get_status()) == "finished", "S15 中间波截止步清除立即冻结（不进尾段）")
	check(String(sim.snapshot()["phase"]) == "finished", "S15 相位直接 finished")
	check(String(sim.reason()) == "deadline", "S15 原因是 deadline")
	check(not bool(sim.tail_pending()), "S15 冻结后没有尾段挂起")
	check(int(sim.active_ticks()) == 1, "S15 active_ticks = 截止 tick")

	var run = V2Run.new()
	check((run.begin(setup, {}) as Array).is_empty(), "S15 整关 begin 无错误")
	var frames: Array = []
	check(run.pump(6000, frames), "S15 整关立即结束")
	check(String(run.result()) == "timeout", "S15 中间波截止步清除 => 整关 timeout")
	var saw_tail := false
	var saw_next_wave := false
	var clear_cumulative := -1
	for raw_frame in frames:
		var frame: Dictionary = raw_frame
		if String(frame["kind"]) != "sim":
			continue
		if String((frame["snapshot"] as Dictionary)["phase"]) == "victory_tail":
			saw_tail = true
		if int(frame["wave_index"]) == 1:
			saw_next_wave = true
		if bool(frame["wave_clear"]):
			clear_cumulative = int(frame["cumulative_active_ticks"])
	check(not saw_tail, "S15 没有 victory_tail 帧")
	check(not saw_next_wave, "S15 没有第二波帧")
	check(clear_cumulative == 1, "S15 清波帧累计 active_ticks=1")
	check(frames.size() == 3, "S15 只有开波帧+清波帧+end 帧 frames=%d" % frames.size())

	# 末波同样场景：允许有效尾段，仍然是 victory。
	var final_setup := make_setup(
		OPEN_ROWS,
		OPEN_DEPLOY,
		[player("p1", "warrior", Vector2i(0, 0))],
		{"tpl_flyer": flyer},
		[wave("w1", "末波", [enemy("e1", "tpl_flyer", "archer", Vector2i(1, 0), flyer)])],
		classes,
		{"total_ticks": 1}
	)
	var final_boot := start(final_setup, 0, {"budget_ticks": 1})
	var final_sim = final_boot["sim"]
	final_sim.step()
	check(
		String(final_sim.wave_outcome()) == "clear" and String(final_sim.snapshot()["phase"]) == "victory_tail",
		"S15 末波截止步清除允许尾段"
	)
	check(bool(final_sim.tail_pending()), "S15 末波尾段确实有敌方余弹")
	finish_sim(final_sim, 400)
	check(
		String(final_sim.get_status()) == "finished" and String(final_sim.wave_outcome()) == "clear",
		"S15 末波尾段结束仍 clear"
	)
	var final_run = V2Run.new()
	check((final_run.begin(final_setup, {}) as Array).is_empty(), "S15 末波整关 begin 无错误")
	var final_frames: Array = []
	check(final_run.pump(6000, final_frames), "S15 末波整关结束")
	check(String(final_run.result()) == "victory", "S15 末波截止步清除 = victory")

# ---------------------------------------------------------------------------

func case_expedition() -> void:
	var first := player("p0", "mage", Vector2i.ZERO)
	var second := player("p1", "mage", Vector2i(0, 1))
	var healer := player("p2", "priest", Vector2i(0, 2))
	first.stats = {"hp": 120, "damage": 100, "range": 3, "attack_interval": 0.01, "oil": true}
	second.stats = {"hp": 210, "damage": 20, "range": 4, "attack_interval": 4.0, "armor": 100}
	healer.stats = {"damage": 30, "heal_base": 18, "attack_interval": 0.5}
	var foes := [
		enemy("e00", "a", "tank", Vector2i(2, 0), {"hp": 500, "armor": 0}),
		enemy("e01", "a", "tank", Vector2i(2, 1), {"hp": 500, "armor": 25}),
	]
	var classes: Dictionary = preload("res://tools/battle_lab/pve_v2/v2_level.gd").point_classes()
	var setup := make_setup(OPEN_ROWS, ["10000", "10000", "10000"], [first, second, healer],
		{"a": {"class_id": "tank"}}, [wave("one", "one", foes)], classes)
	setup.expedition = true
	var boot := start(setup, 0)
	if not boot.errors.is_empty():
		return
	var sim = boot.sim
	var a := unit_of(sim, "p0")
	var b := unit_of(sim, "p1")
	check(a.hp == 120 and b.hp == 210 and a.damage == 100 and b.damage == 20 and a.range == 3 and b.range == 4, "S51 individual panels")
	check(a.interval_ticks == a.windup_ticks + a.backswing_ticks and b.interval_ticks == 240, "S51 interval floor")
	sim._apply_damage([{"source_id":"e00", "target_id":"p1", "kind":"melee", "amount":100, "position":b.position}], 0)
	check(b.hp == 160, "S51 player armor")
	sim._healers.heal_after_damage(sim, 0)
	sim._healers.heal_after_damage(sim, 89)
	check(b.hp == 178, "S51 scaled heal and fixed cooldown")
	sim._healers.heal_after_damage(sim, 90)
	check(b.hp == 192, "S51 heal saturation")
	var pending := []
	sim._explode({"source_id":"p0", "team":"red", "aoe_radius":2, "damage":100, "id":"shot", "spawn_tick":0}, Vector2(2.5, 1), 1, pending)
	sim._apply_damage(pending, 1)
	check(approx(unit_of(sim, "e00").hp, 394) and approx(unit_of(sim, "e01").hp, 415.2), "S51 oil once and per-target armor")
	b.hp = 10
	var hit := {"source_id":"e00", "target_id":"p1", "kind":"melee", "amount":100, "position":b.position}
	sim.drain_events()
	sim._apply_damage([hit, hit], 2)
	var events: Array = sim.drain_events()
	check(events.size() == 2 and events[0].lethal and events[0].amount == 10 and events[1].type == "death", "S51 overkill and single death")
	step_sim(sim, 100)
	var found := {}
	for event in sim.drain_events():
		if event.get("source_id") == "p0" and not found.has(event.type):
			found[event.type] = event
	check(found.has("windup") and found.has("attack") and found.windup.attack_seq == found.attack.attack_seq and found.windup.release_tick == found.attack.tick, "S51 attack timing")
	check(found.has("hit") and found.hit.has("release_tick") and found.hit.has("recipients"), "S51 blast audio and recipients")


func _initialize() -> void:
	case_expedition()
	create_timer(90.0).timeout.connect(
		func():
			print("SIM TEST WATCHDOG: timeout")
			quit(2)
	)
	case_wave_spawn()
	case_wave_reset()
	case_mutual_clear()
	case_party_dead_then_kill()
	case_party_dead_no_damage()
	case_victory_tail()
	case_deadline_damage_first()
	case_run_intermediate_deadline()
	case_run_final_deadline()
	case_angle_ties()
	case_chase_and_windup_lock()
	case_windup_retarget_and_attack_stop()
	case_probe()
	case_run_frames_and_repro()
	case_intermediate_deadline_freezes()
	case_stable_candidate_sort()
	print("V2 SIM RESULT: %d checks, %d failures" % [checks, failures.size()])
	if not failures.is_empty():
		for label in failures:
			print("V2 SIM FAILED: ", label)
	_write_out()
	quit(1 if not failures.is_empty() else 0)


func _write_out() -> void:
	var out_path := ""
	for raw_arg in OS.get_cmdline_user_args():
		if String(raw_arg).begins_with("--out="):
			out_path = String(raw_arg).substr(6)
	if out_path.is_empty():
		for raw_arg in OS.get_cmdline_args():
			if String(raw_arg).begins_with("--out="):
				out_path = String(raw_arg).substr(6)
	out_path = out_path.trim_prefix("\"").trim_suffix("\"")
	if out_path.is_empty():
		return
	var payload := {"checks": checks, "failures": failures, "passed": failures.is_empty()}
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		print("V2 SIM: cannot write ", out_path)
		return
	file.store_string(JSON.stringify(payload))
	file.close()
