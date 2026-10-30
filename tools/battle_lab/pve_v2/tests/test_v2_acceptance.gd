extends SceneTree

## PvE v2 最终验收（worker G）：集成级缺口，不重复 A-F 单测已覆盖的点。
## 运行：
##   powershell -NoProfile -ExecutionPolicy Bypass -File tools/battle_lab/pve_v2/tests/run_v2_tests.ps1 -Case test_v2_acceptance
## 约定（API.md §7）：--out=<path> 写 {"checks":n,"failures":[],"passed":bool}；失败 quit(1)。

const Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const V2Sim := preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
const V2Run := preload("res://tools/battle_lab/pve_v2/v2_run.gd")
const V2Buffer := preload("res://tools/battle_lab/pve_v2/v2_buffer.gd")
const V2Session := preload("res://tools/battle_lab/pve_v2/v2_session.gd")
const PreviewModel := preload("res://tools/battle_lab/pve_v2/v2_preview_model.gd")
const PreviewScript := preload("res://tools/battle_lab/pve_v2/pve_v2_preview.gd")

const SAMPLE_LEVEL := "res://tools/battle_lab/pve_v2/data/levels/sample_v2_01.json"
const SAMPLE_ROSTER := "res://tools/battle_lab/pve_v2/data/rosters/roster_sample_v2_01.json"
const OLD_LEVEL := "res://tools/battle_lab/pve/data/levels/level_01_patrol.json"
const MAIN_SCENE := "res://tools/battle_lab/pve_v2/main.tscn"
const EDITOR_SCENE := "res://tools/battle_lab/pve_v2/editor.tscn"
const STEP := 1.0 / 60.0
const EPS := 1e-6

var _checks := 0
var _failures: Array[String] = []
var _out_path := ""
var _back_fired := false


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var text := String(argument)
		if text.begins_with("--out="):
			_out_path = text.substr(6).strip_edges()
	create_timer(180.0).timeout.connect(
		func():
			print("ACCEPTANCE WATCHDOG: timeout")
			quit(2)
	)
	call_deferred("_run")


func _ck(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(label)
	print("%s ACC: %s" % ["PASS" if ok else "FAIL", label])


func _near(a: float, b: float, tolerance: float = 1e-6) -> bool:
	return absf(a - b) <= tolerance


func _join(values: Array) -> String:
	var parts: Array[String] = []
	for value in values:
		parts.append(str(value))
	return " | ".join(parts)


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_json(path: String, data: Variant) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t", false, true))
	file.close()
	return true


# ---------------------------------------------------------------------------
# 主流程
# ---------------------------------------------------------------------------

func _run() -> void:
	await _acceptance()
	_report()


func _acceptance() -> void:
	var sample := Level.load_level(SAMPLE_LEVEL)
	var load_errors: Array = sample.get("errors", [])
	_ck(load_errors.is_empty(), "样例关卡可加载：%s" % _join(load_errors))
	if not load_errors.is_empty():
		return
	var level: Dictionary = sample["level"]
	var roster_result := Level.load_roster(SAMPLE_ROSTER, level)
	var roster_errors: Array = roster_result.get("errors", [])
	_ck(roster_errors.is_empty(), "样例阵容可加载：%s" % _join(roster_errors))
	if not roster_errors.is_empty():
		return
	var placements: Array = roster_result["placements"]
	var runtime := Level.runtime_placements(level, placements)
	var setup := Level.engine_setup(level, runtime)
	var setup_errors: Array = setup.get("errors", [])
	_ck(setup_errors.is_empty(), "样例 engine_setup 成功：%s" % _join(setup_errors))
	if not setup_errors.is_empty():
		return

	# ---- 1) 样例整关：v2_run 跑到 end ----
	var run = V2Run.new()
	var begin_errors: Array = run.begin(setup, {})
	_ck(begin_errors.is_empty(), "样例 v2_run.begin 无错误：%s" % _join(begin_errors))
	var frames: Array = []
	var done := false
	var guard := 0
	while not done and guard < 400:
		done = run.pump(256, frames)
		guard += 1
	_ck(done, "样例整关在 400*256 帧内结束")
	var summary: Dictionary = run.summary()
	_ck(String(summary.get("result", "")) == "victory", "样例红方实际获胜（实际 '%s'；若失败说明样例需削弱敌人）" % String(summary.get("result", "")))
	_ck((summary.get("wave_scores", []) as Array).size() == 2, "样例 summary 有 2 个 wave_scores")
	_ck(int(summary.get("total_active_ticks", 0)) > 0, "样例 total_active_ticks > 0（实际 %d）" % int(summary.get("total_active_ticks", 0)))
	var end_frame: Dictionary = frames[frames.size() - 1] if not frames.is_empty() else {}
	_ck(String(end_frame.get("kind", "")) == "end" and String(end_frame.get("result", "")) == "victory", "样例末帧是 end/victory")
	_ck(String(end_frame.get("reason", "")) == "wave_cleared", "样例结束原因 wave_cleared")
	var end_summary: Dictionary = end_frame.get("summary", {}) if end_frame.has("summary") else {}
	_ck(int(end_summary.get("total_active_ticks", -1)) == int(summary.get("total_active_ticks", -2)), "end 帧 summary 与 run.summary 一致")

	# ---- 5) 跨波完全重置（复用同一帧流） ----
	_check_wave_reset(setup, frames, summary)

	# ---- 2) v2_session 完整关时间线 ----
	await _check_session_timeline(setup, summary)

	# ---- 3) 预览/首次索敌一致 ----
	_check_preview_matches_first_target(setup)

	# ---- 4) 部署互斥 / 波内重复格 / schema1 拒绝（真实文件 + engine_setup） ----
	_check_validation_paths(level, runtime)

	# ---- 6) 缓冲 vs 直接 + 线程清理 ----
	_check_buffer_matches_direct(setup, frames)

	# ---- 附加：single_step 仅在暂停有效（C 合同） ----
	_check_single_step_contract(setup)

	# ---- 合成夹具：强制胜利尾段 -> tail_wait -> reorganize 顺序 ----
	_check_tail_timeline_forced()

	# ---- 7) 界面链路最小闭环 ----
	await _check_ui_links(level)


# ---------------------------------------------------------------------------
# 5) 跨波完全重置
# ---------------------------------------------------------------------------

func _expected_start_positions(setup: Dictionary, wave_index: int) -> Dictionary:
	var expected: Dictionary = {}
	for placement in setup.get("placements", []):
		expected[String(placement["id"])] = placement["position"]
	var waves: Array = setup.get("waves", [])
	if wave_index >= 0 and wave_index < waves.size():
		for enemy in (waves[wave_index] as Dictionary).get("enemies", []):
			expected[String(enemy["unit_id"])] = enemy["position"]
	return expected


func _check_wave_reset(setup: Dictionary, frames: Array, summary: Dictionary) -> void:
	var starts := 0
	var scores: Array = summary.get("wave_scores", [])
	var cumulative_ok := true
	for raw_frame in frames:
		var frame: Dictionary = raw_frame
		if String(frame.get("kind", "")) != "sim":
			continue
		if not bool(frame.get("wave_start", false)):
			continue
		starts += 1
		var wave_index := int(frame.get("wave_index", -1))
		var snapshot: Dictionary = frame.get("snapshot", {})
		_ck(int(frame.get("tick", -1)) == 0, "第%d波开波帧 tick==0" % (wave_index + 1))
		_ck(int(snapshot.get("active_ticks", -1)) == 0, "第%d波开波帧 active_ticks==0" % (wave_index + 1))
		var expected := _expected_start_positions(setup, wave_index)
		var all_full := true
		var all_position := true
		var all_idle := true
		for raw_unit in snapshot.get("units", []):
			var unit: Dictionary = raw_unit
			var unit_id := String(unit.get("id", ""))
			all_full = all_full and _near(float(unit.get("hp", -1.0)), float(unit.get("max_hp", -2.0)))
			if expected.has(unit_id):
				all_position = all_position and (unit.get("position", Vector2.ZERO) as Vector2).is_equal_approx(expected[unit_id] as Vector2)
			else:
				all_position = false
			all_idle = all_idle and String(unit.get("target_id", "")) == "" and String(unit.get("phase", "")) == "idle"
		_ck(all_full, "第%d波开波帧全队 hp==max_hp" % (wave_index + 1))
		_ck(all_position, "第%d波开波帧全队回到部署格/敌格中心" % (wave_index + 1))
		_ck(all_idle, "第%d波开波帧目标/相位清空" % (wave_index + 1))
		var expected_cum := 0
		for score_index in mini(wave_index, scores.size()):
			expected_cum += int(round(float((scores[score_index] as Dictionary).get("duration", 0.0)) * 60.0))
		if int(frame.get("cumulative_active_ticks", -1)) != expected_cum:
			cumulative_ok = false
		_ck(int(frame.get("cumulative_active_ticks", -1)) == expected_cum, "第%d波开波帧累计 active ticks 只含已完成波（%d）" % [wave_index + 1, expected_cum])
	_ck(starts == int(setup.get("wave_count", -1)), "每波恰好一个开波帧（%d/%d）" % [starts, int(setup.get("wave_count", -1))])
	_ck(cumulative_ok, "所有开波帧累计 ticks 正确")


# ---------------------------------------------------------------------------
# 2) v2_session 时间线 / 计分 / 暂停
# ---------------------------------------------------------------------------

func _check_session_timeline(setup: Dictionary, run_summary: Dictionary) -> void:
	var session = V2Session.new()
	var errors: Array = session.begin(setup, {})
	_ck(errors.is_empty(), "样例 v2_session.begin 无错误：%s" % _join(errors))
	if not errors.is_empty():
		session.close()
		return
	var transitions: Array[String] = []
	var last_status := ""
	var wait_tested := false
	var consumed_at_wait := -1
	var steps := 0
	var last_consumed := -1
	while String(session.get_status()) != "finished" and steps < 60000:
		var status_before := String(session.get_status())
		session.advance(STEP)
		var consumed_now := int(session.diagnostics()["buffer"]["consumed"])
		if consumed_now == last_consumed and (status_before == "combat" or status_before == "victory_tail"):
			# 生产者是后台线程：本机模拟很慢，主线程空转会让它更饿；让出 CPU。
			OS.delay_usec(1000)
		last_consumed = consumed_now
		var status := String(session.get_status())
		if status != last_status:
			transitions.append(status)
			last_status = status
		if status == "tail_wait" and not wait_tested:
			wait_tested = true
			var snap: Dictionary = session.snapshot()
			consumed_at_wait = int(session.diagnostics()["buffer"]["consumed"])
			_ck(int(snap.get("wave_index", 0)) == 1, "首次 0.5 秒收尾发生在第 1 波清波后")
			_ck(_near(float(snap.get("wait_remaining", 0.0)), 0.5, 1e-5), "tail_wait 从 0.5 秒开始（实际 %.4f）" % float(snap.get("wait_remaining", 0.0)))
			session.set_paused(true)
			session.advance(0.4)
			_ck(_near(float(session.snapshot().get("wait_remaining", 0.0)), 0.5, 1e-5), "暂停时 0.5 秒倒计时不推进（advance 0.4 后仍 0.5）")
			_ck(int(session.diagnostics()["buffer"]["consumed"]) == consumed_at_wait, "暂停 0.5 期间不消费新帧")
			session.advance(0.4)
			_ck(_near(float(session.snapshot().get("wait_remaining", 0.0)), 0.5, 1e-5), "暂停再 advance 0.4 仍不推进 0.5")
			session.set_paused(false)
			session.advance(0.5)
			_ck(String(session.get_status()) == "reorganize", "0.5 秒结束后进入 2 秒重整（实际 %s）" % session.get_status())
			_ck(_near(float(session.snapshot().get("wait_remaining", 0.0)), 2.0, 1e-5), "重整从整 2.0 秒开始（零重叠，实际 %.4f）" % float(session.snapshot().get("wait_remaining", 0.0)))
			var consumed_at_reorg := int(session.diagnostics()["buffer"]["consumed"])
			session.set_paused(true)
			session.advance(1.0)
			_ck(_near(float(session.snapshot().get("wait_remaining", 0.0)), 2.0, 1e-5), "暂停时 2 秒倒计时不推进（advance 1.0 后仍 2.0）")
			_ck(int(session.diagnostics()["buffer"]["consumed"]) == consumed_at_reorg, "暂停重整期间不消费新帧")
			session.set_paused(false)
			steps += 1
			continue
		steps += 1
	var diag: Dictionary = session.diagnostics()
	_ck(String(session.get_status()) == "finished", "样例 v2_session 最终 finished（实际 %s；paused=%s consumed=%d underflow=%d buffer=%s result='%s' errors=%s）" % [
		session.get_status(), str(diag.get("paused", "?")), int(diag.get("consumed_frames", -1)), int(diag.get("underflow_count", -1)), str(diag.get("buffer", {})), session.get_result(), _join(diag.get("errors", []))
	])
	_ck(String(session.get_result()) == "victory", "样例 v2_session 结果 victory（实际 '%s'）" % session.get_result())
	_ck(transitions.has("combat") and transitions.has("tail_wait") and transitions.has("reorganize") and transitions.has("finished"), "会话经历 combat/tail_wait/reorganize/finished（实际 %s）" % _join(transitions))
	var first_combat := transitions.find("combat")
	var first_tail_wait := transitions.find("tail_wait")
	var first_reorg := transitions.find("reorganize")
	var last_combat := transitions.rfind("combat")
	_ck(first_combat >= 0 and first_combat < first_tail_wait and first_tail_wait < first_reorg, "顺序：combat -> tail_wait -> reorganize")
	_ck(last_combat > first_reorg and last_combat < transitions.size() - 1, "重整后回到 combat 再结束")
	_ck(transitions[transitions.size() - 1] == "finished" and transitions[transitions.size() - 2] == "tail_wait", "末波最后是 0.5 秒收尾后 finished（不进入 2 秒）")
	var reorg_count := 0
	for value in transitions:
		if value == "reorganize":
			reorg_count += 1
	_ck(reorg_count == 1, "仅非末波有 1 次 2 秒重整（实际 %d）" % reorg_count)

	var final_snapshot: Dictionary = session.snapshot()
	var session_scores: Array = final_snapshot.get("wave_scores", [])
	var run_scores: Array = run_summary.get("wave_scores", [])
	_ck(session_scores.size() == 2, "会话 wave_scores 为 2（实际 %d）" % session_scores.size())
	var score_sum := 0.0
	if session_scores.size() == run_scores.size():
		for index in session_scores.size():
			var session_duration := float((session_scores[index] as Dictionary).get("duration", -1.0))
			var run_duration := float((run_scores[index] as Dictionary).get("duration", -2.0))
			_ck(_near(session_duration, run_duration, 1e-6), "第%d波会话用时应等于 v2_run 该波 active 时间（%.6f vs %.6f）" % [index + 1, session_duration, run_duration])
			score_sum += session_duration
	else:
		_ck(false, "会话 wave_scores 数量与 v2_run 不一致")
	_ck(_near(float(final_snapshot.get("total_time", -1.0)), score_sum, 1e-6), "总分 == 各波 active 时间之和（%.6f vs %.6f）" % [float(final_snapshot.get("total_time", -1.0)), score_sum])
	_ck(_near(float(final_snapshot.get("total_time", -1.0)), float(run_summary.get("total_time", -2.0)), 1e-6), "会话 total_time == v2_run total_time")
	session.close()


# ---------------------------------------------------------------------------
# 3) 预览与首次索敌
# ---------------------------------------------------------------------------

func _unit_fingerprint(snapshot: Dictionary) -> String:
	var parts: Array[String] = []
	for raw_unit in snapshot.get("units", []):
		var unit: Dictionary = raw_unit
		var position: Vector2 = unit.get("position", Vector2.ZERO)
		parts.append("%s|%.6f,%.6f|%s|%s|%s" % [
			String(unit.get("id", "")),
			position.x,
			position.y,
			str(float(unit.get("hp", 0.0))),
			String(unit.get("target_id", "")),
			String(unit.get("phase", "")),
		])
	parts.sort()
	return "\n".join(parts)


func _check_preview_matches_first_target(setup: Dictionary) -> void:
	var waves: Array = setup.get("waves", [])
	for wave_index in waves.size():
		var sim = V2Sim.new()
		var errors: Array = sim.start_wave(setup, wave_index)
		_ck(errors.is_empty(), "第%d波预览用 sim 可开波：%s" % [wave_index + 1, _join(errors)])
		if not errors.is_empty():
			continue
		var unit_ids: Array[String] = []
		for placement in setup.get("placements", []):
			unit_ids.append(String(placement["id"]))
		for enemy in (waves[wave_index] as Dictionary).get("enemies", []):
			unit_ids.append(String(enemy["unit_id"]))
		var before: Dictionary = sim.snapshot()
		var fingerprint_before := _unit_fingerprint(before)
		for unit_id in unit_ids:
			var probe: Dictionary = sim.probe_unit(unit_id)
			var reference = V2Sim.new()
			var reference_errors: Array = reference.start_wave(setup, wave_index)
			if not reference_errors.is_empty():
				_ck(false, "第%d波参照 sim 开波失败" % (wave_index + 1))
				continue
			var unit_index: int = reference._unit_index(unit_id)
			reference._begin_stage()
			var first_target: String = reference._select_enemy_id(reference._units_by_id[unit_id], unit_index)
			var first_attackable := bool(reference._stage_selected_attackable)
			reference._close_stage()
			_ck(String(probe.get("target_id", "")) == first_target, "第%d波 %s 预览 target_id 与首次索敌一致（%s/%s）" % [wave_index + 1, unit_id, String(probe.get("target_id", "")), first_target])
			_ck(bool(probe.get("attackable", false)) == first_attackable, "第%d波 %s 预览 attackable 与首次索敌一致" % [wave_index + 1, unit_id])
			_ck(int(sim.snapshot().get("tick", -1)) == int(before.get("tick", -2)), "第%d波 %s probe 不推进 tick" % [wave_index + 1, unit_id])
			_ck(_unit_fingerprint(sim.snapshot()) == fingerprint_before, "第%d波 %s probe 不改变单位状态" % [wave_index + 1, unit_id])
			_ck(sim.drain_events().is_empty(), "第%d波 %s probe 不产生事件" % [wave_index + 1, unit_id])


# ---------------------------------------------------------------------------
# 4) 校验路径（真实文件 + engine_setup）
# ---------------------------------------------------------------------------

func _check_validation_paths(level: Dictionary, runtime: Array) -> void:
	# 样例自身：全部部署格与所有波次敌人格互斥。
	var deployment_cells: Array = Level.deployment_cells(level)
	var disjoint := true
	for wave_index in int(level.get("waves", []).size()):
		for cell in Level.wave_cells(level, wave_index):
			if deployment_cells.has(cell):
				disjoint = false
	_ck(disjoint, "样例所有波次敌人格与整片部署区互斥")
	_ck((Level.validate(level) as Array).is_empty(), "样例关卡 validate 无错误")

	# 第 2 波敌人放进部署格 (0,0)（展示坐标 (1,1)）。
	var conflict := level.duplicate(true)
	(conflict["waves"][1]["enemies"][0] as Dictionary)["cell"] = [0, 0]
	var conflict_errors: Array = Level.validate(conflict)
	_ck(not conflict_errors.is_empty(), "第2波敌人落入部署格被拒绝")
	var conflict_text := _join(conflict_errors)
	_ck(conflict_text.contains("第2波") and conflict_text.contains("(1,1)"), "部署冲突错误文本含第2波与坐标 (1,1)：%s" % conflict_text)
	var conflict_path := "user://test_v2_acceptance_conflict.json"
	_ck(_write_json(conflict_path, conflict), "写出部署冲突夹具文件")
	var conflict_loaded := Level.load_level(conflict_path)
	_ck(not (conflict_loaded.get("errors", []) as Array).is_empty(), "load_level 拒绝部署冲突文件")
	var conflict_setup := Level.engine_setup(conflict, runtime)
	_ck(not (conflict_setup.get("errors", []) as Array).is_empty(), "engine_setup 拒绝部署冲突")
	_remove_file(conflict_path)

	# 第 2 波波内重复格 (8,3)（展示坐标 (9,4)）。
	var duplicate := level.duplicate(true)
	(duplicate["waves"][1]["enemies"][1] as Dictionary)["cell"] = [8, 3]
	var duplicate_errors: Array = Level.validate(duplicate)
	_ck(not duplicate_errors.is_empty(), "第2波波内重复格被拒绝")
	var duplicate_text := _join(duplicate_errors)
	_ck(duplicate_text.contains("第2波") and duplicate_text.contains("(9,4)"), "波内重复格错误文本含第2波与坐标 (9,4)：%s" % duplicate_text)
	var duplicate_path := "user://test_v2_acceptance_duplicate.json"
	_ck(_write_json(duplicate_path, duplicate), "写出波内重复格夹具文件")
	var duplicate_loaded := Level.load_level(duplicate_path)
	_ck(not (duplicate_loaded.get("errors", []) as Array).is_empty(), "load_level 拒绝波内重复格文件")
	var duplicate_setup := Level.engine_setup(duplicate, runtime)
	_ck(not (duplicate_setup.get("errors", []) as Array).is_empty(), "engine_setup 拒绝波内重复格")
	_remove_file(duplicate_path)

	# schema 1：真实旧关卡文件 + engine_setup。
	var old_loaded := Level.load_level(OLD_LEVEL)
	var old_errors: Array = old_loaded.get("errors", [])
	_ck(not old_errors.is_empty(), "load_level 拒绝真实 schema1 旧关卡文件")
	_ck(_join(old_errors).contains("旧格式") or _join(old_errors).contains("schema_version"), "schema1 拒绝文本含旧格式说明：%s" % _join(old_errors))
	var old_text := FileAccess.get_file_as_string(OLD_LEVEL)
	var old_parsed = JSON.parse_string(old_text)
	if old_parsed is Dictionary:
		var old_setup := Level.engine_setup(old_parsed, [])
		var old_setup_errors: Array = old_setup.get("errors", [])
		_ck(not old_setup_errors.is_empty(), "engine_setup 拒绝 schema1 字典")
		_ck(_join(old_setup_errors).contains("旧格式") or _join(old_setup_errors).contains("schema_version"), "engine_setup schema1 错误含旧格式说明")
	else:
		_ck(false, "真实 schema1 旧关卡 JSON 可解析")


# ---------------------------------------------------------------------------
# 6) 缓冲 vs 直接 + close 清理
# ---------------------------------------------------------------------------

func _compare_key(frame: Dictionary) -> String:
	var kind := String(frame.get("kind", ""))
	if kind == "end":
		var summary: Dictionary = frame.get("summary", {})
		return "end|%s|%s|%d" % [String(frame.get("result", "")), String(frame.get("reason", "")), int(summary.get("total_active_ticks", -1))]
	var snapshot: Dictionary = frame.get("snapshot", {})
	var parts: Array[String] = []
	for raw_unit in snapshot.get("units", []):
		var unit: Dictionary = raw_unit
		var position: Vector2 = unit.get("position", Vector2.ZERO)
		parts.append("%s:%.6f:%.6f:%.6f" % [String(unit.get("id", "")), float(unit.get("hp", 0.0)), position.x, position.y])
	parts.sort()
	return "%s|w%d|t%d|c%d|%s" % [
		kind,
		int(frame.get("wave_index", -1)),
		int(frame.get("tick", -1)),
		int(frame.get("cumulative_active_ticks", -1)),
		" ".join(parts),
	]


func _check_buffer_matches_direct(setup: Dictionary, direct_frames: Array) -> void:
	var buffer = V2Buffer.new()
	var begin_errors: Array = buffer.begin(setup, {}, {"prefill_ticks": 20, "capacity_ticks": 60})
	_ck(begin_errors.is_empty(), "v2_buffer.begin 无错误：%s" % _join(begin_errors))
	if not begin_errors.is_empty():
		buffer.close()
		return
	buffer.start()
	var buffered: Array = []
	var guard := 0
	while guard < 400000:
		var state: Dictionary = buffer.poll_state()
		if String(state.get("error", "")) != "":
			_ck(false, "缓冲生产者报错：%s" % String(state.get("error", "")))
			break
		var frame: Dictionary = buffer.try_pop()
		if frame.is_empty():
			if bool(state.get("producer_done", false)) and int(state.get("buffered", 0)) == 0:
				break
			OS.delay_usec(100)
			guard += 1
			continue
		buffered.append(frame)
		guard += 1
	_ck(buffered.size() == direct_frames.size(), "缓冲帧数 %d == 直接 pump 帧数 %d" % [buffered.size(), direct_frames.size()])
	var compare_count: int = mini(buffered.size(), direct_frames.size())
	var mismatch := ""
	for index in compare_count:
		if _compare_key(buffered[index] as Dictionary) != _compare_key(direct_frames[index] as Dictionary):
			mismatch = "frame[%d]" % index
			break
	_ck(mismatch == "", "缓冲帧关键字段与直接 pump 一致（首个差异 %s）" % mismatch)
	if not buffered.is_empty():
		_ck(String((buffered[buffered.size() - 1] as Dictionary).get("kind", "")) == "end", "缓冲最后一帧是 end")
	var pre_initial: Dictionary = buffer.initial_snapshot()
	_ck(not pre_initial.is_empty() and int(pre_initial.get("tick", -1)) == 0, "缓冲 initial_snapshot 是 tick0 开波画面")
	buffer.close()
	var diagnostics: Dictionary = buffer.diagnostics()
	_ck(bool(diagnostics.get("has_thread", true)) == false, "close 后无残留生产者线程")
	buffer.close()
	var state_after: Dictionary = buffer.poll_state()
	_ck(String(state_after.get("status", "")) == "stopped", "重复 close 幂等，poll_state 不崩（status=%s）" % String(state_after.get("status", "")))
	_ck(buffer.try_pop().is_empty(), "close 后 try_pop 返回空")


# ---------------------------------------------------------------------------
# 附加：single_step 仅在暂停有效（C 正在补实现）
# ---------------------------------------------------------------------------

func _check_single_step_contract(setup: Dictionary) -> void:
	var session = V2Session.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_ck(errors.is_empty(), "single_step 夹具 session.begin 无错误：%s" % _join(errors))
	if not errors.is_empty():
		session.close()
		return
	var consumed_before := int(session.diagnostics()["buffer"]["consumed"])
	var tick_before := int(session.snapshot().get("tick", -1))
	var result: Dictionary = session.single_step()
	var consumed_after := int(session.diagnostics()["buffer"]["consumed"])
	var tick_after := int(session.snapshot().get("tick", -1))
	_ck(consumed_after == consumed_before, "运行中 single_step 不消费帧（运行中合同：单步仅在暂停有效；实际 %d -> %d）" % [consumed_before, consumed_after])
	_ck(tick_after == tick_before, "运行中 single_step 不推进 tick（实际 %d -> %d）" % [tick_before, tick_after])
	var no_step := result.is_empty() or not bool(result.get("step", false))
	_ck(no_step, "运行中 single_step 返回空/step=false（实际键 %s）" % _join(result.keys()))

	session.set_paused(true)
	var paused_before := int(session.diagnostics()["buffer"]["consumed"])
	var paused_tick := int(session.snapshot().get("tick", -1))
	var first: Dictionary = session.single_step()
	_ck(int(session.diagnostics()["buffer"]["consumed"]) == paused_before + 1, "暂停下 single_step 恰好消费一帧")
	_ck(not first.is_empty() and first.has("snapshot") and first.has("events"), "暂停下 single_step 返回 {snapshot, events}")
	var after_first := int(session.snapshot().get("tick", -1))
	var second: Dictionary = session.single_step()
	_ck(int(session.diagnostics()["buffer"]["consumed"]) == paused_before + 2, "暂停下第二次 single_step 再消费一帧")
	_ck(not second.is_empty(), "暂停下 single_step 可重复")
	_ck(int(session.snapshot().get("tick", -1)) == after_first + 1, "暂停下第二次单步后 tick +1（实际 %d -> %d）" % [after_first, int(session.snapshot().get("tick", -1))])
	_ck(paused_tick == 0 or after_first >= paused_tick, "暂停单步 tick 单调前进")
	session.close()


# ---------------------------------------------------------------------------
# 合成夹具：强制 victory_tail 顺序
# ---------------------------------------------------------------------------

func _check_tail_timeline_forced() -> void:
	var deployment: Array[String] = []
	var terrain: Array[String] = []
	for _row in 3:
		deployment.append("10000000")
		terrain.append("........")
	var flyer_stats: Dictionary = Level.default_definitions()["archer"].duplicate(true)
	flyer_stats.merge({"hp": 10.0, "damage": 5.0, "range": 10.0, "windup": 0.0, "attack_interval": 5.0, "projectile_speed": 0.5}, true)
	var dummy_stats: Dictionary = Level.default_definitions()["warrior"].duplicate(true)
	dummy_stats.merge({"hp": 10.0, "damage": 0.0, "range": 0.3, "attack_interval": 1.2}, true)
	var level := {
		"schema_version": 2,
		"id": "acc_tail",
		"name": "验收尾段夹具",
		"description": "强制第一波有敌方余弹",
		"map": {"width": 8, "height": 3, "deployment": deployment, "terrain": terrain},
		"rules": {"max_units": 2, "timeout": 120.0, "default_seed": 3},
		"enemy_templates": {
			"flyer": {"class_id": "archer", "name": "飞弹", "stats": flyer_stats},
			"dummy": {"class_id": "warrior", "name": "木桩", "stats": dummy_stats},
		},
		"waves": [
			{"id": "w1", "name": "尾段波", "enemies": [{"id": "e1", "template_id": "flyer", "cell": [1, 0]}]},
			{"id": "w2", "name": "末波", "enemies": [{"id": "e2", "template_id": "dummy", "cell": [1, 0]}]},
		],
	}
	_ck((Level.validate(level) as Array).is_empty(), "合成尾段夹具 validate 无错误：%s" % _join(Level.validate(level)))
	var runtime := Level.runtime_placements(level, [{"id": "p1", "class_id": "warrior", "cell": [0, 0]}])
	var setup := Level.engine_setup(level, runtime, {})
	_ck((setup.get("errors", []) as Array).is_empty(), "合成尾段夹具 engine_setup 成功：%s" % _join(setup.get("errors", [])))
	if not (setup.get("errors", []) as Array).is_empty():
		return
	# 玩家高伤大射程，保证第一 tick 清波；敌方同样开火，留下飞行中的箭。
	(setup["classes"]["warrior"] as Dictionary)["range"] = 10.0
	(setup["classes"]["warrior"] as Dictionary)["damage"] = 100.0
	var session = V2Session.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 32})
	_ck(errors.is_empty(), "合成尾段 session.begin 无错误：%s" % _join(errors))
	if not errors.is_empty():
		session.close()
		return
	var transitions: Array[String] = []
	var last := ""
	var steps := 0
	var synthetic_consumed := -1
	while String(session.get_status()) != "finished" and steps < 60000:
		session.advance(STEP)
		var consumed_now := int(session.diagnostics()["buffer"]["consumed"])
		if consumed_now == synthetic_consumed and String(session.get_status()) == "combat":
			OS.delay_usec(1000)
		synthetic_consumed = consumed_now
		var status := String(session.get_status())
		if status != last:
			transitions.append(status)
			last = status
		steps += 1
	_ck(String(session.get_result()) == "victory", "合成尾段整关 victory（实际 '%s'）" % session.get_result())
	_ck(transitions.has("victory_tail"), "合成夹具确实进入 victory_tail（实际 %s）" % _join(transitions))
	var tail_index := transitions.find("victory_tail")
	var wait_index := transitions.find("tail_wait")
	var reorg_index := transitions.find("reorganize")
	_ck(tail_index >= 0 and wait_index > tail_index and reorg_index > wait_index, "顺序：victory_tail -> tail_wait -> reorganize")
	_ck(transitions[transitions.size() - 1] == "finished" and transitions[transitions.size() - 2] == "tail_wait", "合成末波也是 0.5 秒后 finished（无 2 秒）")
	var reorg_count := 0
	for value in transitions:
		if value == "reorganize":
			reorg_count += 1
	_ck(reorg_count == 1, "合成两波只重整一次")
	session.close()


# ---------------------------------------------------------------------------
# 7) 界面链路最小闭环
# ---------------------------------------------------------------------------

func _find_with(parent: Node, methods: Array) -> Node:
	for child in parent.get_children():
		var matches := true
		for method in methods:
			if not child.has_method(String(method)):
				matches = false
				break
		if matches:
			return child
		var nested := _find_with(child, methods)
		if nested != null:
			return nested
	return null


func _free_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await process_frame
	await process_frame


func _check_ui_links(level: Dictionary) -> void:
	# main.tscn -> tester.set_level(sample)
	var main_packed = load(MAIN_SCENE)
	_ck(main_packed is PackedScene, "main.tscn 可加载")
	if main_packed is PackedScene:
		var main = (main_packed as PackedScene).instantiate()
		root.add_child(main)
		await process_frame
		await process_frame
		var tester := _find_with(main, ["set_level", "current_placements"])
		_ck(tester != null, "main.tscn 嵌入 tester")
		if tester != null:
			var errors: Array = tester.set_level(level)
			_ck(errors.is_empty(), "tester.set_level(样例) 无错误：%s" % _join(errors))
			_ck(String(tester.current_phase()) == "prep", "tester 载入样例后处于 prep")
			if tester.has_method("open_intel_preview"):
				var preview_errors: Array = tester.open_intel_preview()
				_ck(preview_errors.is_empty(), "tester 空阵容预览可打开：%s" % _join(preview_errors))
				var layer = tester.find_child("IntelPreviewLayer", true, false)
				_ck(layer != null and layer.visible, "tester 预览覆盖层可见")
				tester.call("_close_intel_preview")
				await process_frame
			if tester.has_method("close"):
				tester.close()
		await _free_node(main)

	# 直接 pve_v2_preview.set_context(level, [])：空阵容显示 + 非空 catalog。
	var preview = PreviewScript.new()
	root.add_child(preview)
	await process_frame
	await process_frame
	var preview_errors: Array = preview.set_context(level, [])
	_ck(preview_errors.is_empty(), "pve_v2_preview.set_context(样例, []) 无错误：%s" % _join(preview_errors))
	var state: Dictionary = preview.get_state()
	_ck(int(state.get("wave_count", 0)) == 2, "预览 wave_count == 2")
	_ck((state.get("roster_ids", []) as Array).is_empty(), "预览使用空阵容")
	_ck((state.get("enemy_ids", []) as Array).size() == 2, "预览首波敌阵完整（2 敌）")
	_ck((preview._catalog as Array).size() == 3, "预览 catalog 非空（3 个模板）")
	preview.select_unit("e1")
	_ck((preview.get_state().get("roster_ids", []) as Array).is_empty(), "空阵容点击敌兵不伪造红方单位")
	await _free_node(preview)

	# editor.tscn -> load_document(sample) -> can_preview_intel 语义 -> 关闭。
	var editor_packed = load(EDITOR_SCENE)
	_ck(editor_packed is PackedScene, "editor.tscn 可加载")
	if editor_packed is PackedScene:
		var editor_scene = (editor_packed as PackedScene).instantiate()
		root.add_child(editor_scene)
		await process_frame
		await process_frame
		var editor := _find_with(editor_scene, ["get_document", "load_document"])
		_ck(editor != null, "editor.tscn 嵌入编辑器")
		if editor != null:
			var document_errors: Array = editor.load_document(level)
			_ck(document_errors.is_empty(), "editor.load_document(样例) 无错误：%s" % _join(document_errors))
			_ck(not bool(editor.can_preview_intel()), "load_document 后（未保存）can_preview_intel == false")
			var temp_path := "user://test_v2_acceptance_editor.json"
			_remove_file(temp_path)
			var save_errors: Array = editor.try_save(temp_path)
			_ck(save_errors.is_empty(), "editor.try_save 临时文件成功：%s" % _join(save_errors))
			_ck(bool(editor.can_preview_intel()), "保存且未修改时 can_preview_intel == true")
			var rename_errors: Array = editor.set_wave_name(0, "验收改名")
			_ck(rename_errors.is_empty() and bool(editor.is_dirty()), "编辑后 dirty == true")
			_ck(not bool(editor.can_preview_intel()), "编辑后 can_preview_intel == false")
			editor.request_back()
			_ck(bool(editor.has_pending_discard_confirmation()), "脏草稿返回弹出丢弃确认（不崩）")
			var dialog = editor._discard_dialog
			if dialog != null and dialog.visible:
				dialog.hide()
			_remove_file(temp_path)
		await _free_node(editor_scene)


# ---------------------------------------------------------------------------
# 报告
# ---------------------------------------------------------------------------

func _report() -> void:
	var payload := {"checks": _checks, "failures": _failures, "passed": _failures.is_empty()}
	if not _out_path.is_empty():
		var file := FileAccess.open(_out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(payload, "\t", false))
			file.close()
	print("V2 ACCEPTANCE RESULT: %d checks, %d failures" % [_checks, _failures.size()])
	for failure in _failures:
		print("V2 ACCEPTANCE FAILED: ", failure)
	quit(0 if _failures.is_empty() else 1)
