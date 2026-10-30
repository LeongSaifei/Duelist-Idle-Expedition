extends SceneTree

## PvE v2 worker C 测试：后台有限缓冲 + 暂停感知整关会话。
##
## 运行：
##   powershell -NoProfile -ExecutionPolicy Bypass -File tools/battle_lab/pve_v2/tests/run_v2_tests.ps1 -Case test_v2_session
## 约定（API.md §7）：--out=<path> 写 {"checks":n,"failures":[],"passed":bool}；失败 quit(1)。

const Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const BufferScript := preload("res://tools/battle_lab/pve_v2/v2_buffer.gd")
const SessionScript := preload("res://tools/battle_lab/pve_v2/v2_session.gd")
const RunScript := preload("res://tools/battle_lab/pve_v2/v2_run.gd")

const STEP := 1.0 / 60.0
const EPS := 1e-6

var _checks := 0
var _failures: Array[String] = []
var _case := ""


func _initialize() -> void:
	_run_case("buffer_prefill_capacity", _test_buffer_defaults)
	_run_case("buffer_option_validation", _test_buffer_option_errors)
	_run_case("pause_no_consume", _test_pause_no_consume)
	_run_case("wave_timeline_serial", _test_wave_timeline)
	_run_case("final_wave_no_reorganize", _test_final_wave)
	_run_case("timeout_finish", _test_timeout)
	_run_case("defeat_finish", _test_defeat)
	_run_case("single_step", _test_single_step)
	_run_case("close_idempotent", _test_close)
	_run_case("buffer_matches_direct_pump", _test_frames_match_direct)
	_run_case("diagnostics_fields", _test_diagnostics_fields)
	_report()


# --------------------------------------------------------------------------
# 用例
# --------------------------------------------------------------------------

func _test_buffer_defaults() -> void:
	var setup := _setup_for(_level_with_long_fight(), _placements())
	var buffer = BufferScript.new()
	var errors: Array = buffer.begin(setup, {}, {})
	_check(errors.is_empty(), "buffer.begin 默认参数应成功：%s" % str(errors))
	buffer.start()
	var state: Dictionary = buffer.poll_state()
	_check(int(state["prefill"]) == 60, "默认预填应为 60（实际 %d）" % int(state["prefill"]))
	_check(int(state["capacity"]) == 180, "默认容量应为 180（实际 %d）" % int(state["capacity"]))
	_check(int(state["produced"]) >= 60, "start() 返回时已预填至少 60 帧（实际 %d）" % int(state["produced"]))
	_check(int(state["buffered"]) == int(state["produced"]) - int(state["consumed"]), "buffered = produced - consumed")
	_check(int(state["produced"]) - int(state["consumed"]) <= int(state["capacity"]), "缓冲不得超过容量")
	_check(String(state["error"]) == "", "默认缓冲不应有错误")
	var initial: Dictionary = buffer.initial_snapshot()
	_check(not initial.is_empty(), "initial_snapshot 应提供开波 tick0 画面")
	if not initial.is_empty():
		_check(int(initial.get("tick", -1)) == 0, "initial_snapshot.tick = 0")
		_check((initial.get("units", []) as Array).size() == 2, "initial_snapshot 含 1 名玩家 + 1 名敌人")
	OS.delay_usec(60000)
	var later: Dictionary = buffer.poll_state()
	_check(int(later["produced"]) - int(later["consumed"]) <= 180, "不消费时生产者被容量 180 卡住")
	_check(bool(later["producer_done"]) == false, "长关卡 60ms 内不应整关结束")
	buffer.close()


func _test_buffer_option_errors() -> void:
	var setup := _setup_for(_level_with_long_fight(), _placements())
	var buffer = BufferScript.new()
	var errors: Array = buffer.begin(setup, {}, {"unknown_option": 1})
	_check(not errors.is_empty(), "未知 buffer 选项应报错")
	_check(String(buffer.poll_state()["status"]) == "error", "配置错误后状态应为 error")
	buffer.close()

	var second = BufferScript.new()
	var errors2: Array = second.begin(setup, {}, {"prefill_ticks": 30, "capacity_ticks": 10})
	_check(not errors2.is_empty(), "capacity < prefill 应报错")
	second.close()

	var third = BufferScript.new()
	var errors3: Array = third.begin(setup, {}, {"prefill_ticks": 0})
	_check(not errors3.is_empty(), "prefill_ticks = 0 应报错")
	third.close()


func _test_pause_no_consume() -> void:
	var setup := _setup_for(_level_with_long_fight(), _placements())
	var session = SessionScript.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_check(errors.is_empty(), "session.begin 应成功：%s" % str(errors))
	_check(session.get_status() == "combat", "开始后状态应为 combat（实际 %s）" % session.get_status())
	_check(not (session.snapshot()["units"] as Array).is_empty(), "begin 后 snapshot 已有开波画面（供 E 的棋盘直接可用）")
	for _i in 3:
		session.advance(STEP)
	var consumed_before := int(session.diagnostics()["buffer"]["consumed"])
	_check(consumed_before > 0, "战斗应已消费帧（实际 %d）" % consumed_before)

	session.set_paused(true)
	_check(session.is_paused(), "set_paused(true) 后 is_paused 应为 true")
	for _i in 10:
		session.advance(0.1)
	_check(session.get_status() == "combat", "暂停时状态仍为 combat")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_before, "暂停时 advance 不消费帧")
	OS.delay_usec(60000)
	var paused_state: Dictionary = session.diagnostics()["buffer"]
	_check(int(paused_state["produced"]) - int(paused_state["consumed"]) <= 24, "暂停不阻塞生产者，但受容量 24 限制")

	session.set_paused(false)
	session.advance(STEP)
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_before + 1, "恢复后每次 advance 消费一帧")
	session.close()


func _test_wave_timeline() -> void:
	var setup := _setup_for(_level_two_waves(), _placements())
	var session = SessionScript.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_check(errors.is_empty(), "session.begin 应成功：%s" % str(errors))
	_check(_drive_until_status(session, ["tail_wait"], 400), "第一波清完后应进入 tail_wait（实际 %s）" % session.get_status())

	var frozen: Dictionary = session.snapshot()
	var frozen_total := float(frozen["total_time"])
	var consumed_clear := int(session.diagnostics()["buffer"]["consumed"])
	_check(int(frozen["wave_index"]) == 1, "清波时 wave_index 应为 1（实际 %d）" % int(frozen["wave_index"]))
	_check((frozen["wave_scores"] as Array).size() == 1, "第一波应已计入 wave_scores")
	_check(bool(frozen["score_frozen"]), "清波后 score_frozen 应为 true")
	_check_near(float(frozen["wait_remaining"]), 0.5, 1e-5, "tail_wait 从 0.5 秒开始")
	_check(frozen_total > 0.0, "清波前应有战斗用时")

	# 暂停下 0.5 秒不走、不消费帧。
	session.set_paused(true)
	for _i in 5:
		session.advance(0.1)
	_check(session.get_status() == "tail_wait", "暂停时仍停在 tail_wait")
	_check_near(float(session.snapshot()["wait_remaining"]), 0.5, 1e-5, "暂停时 0.5 秒倒计时不动")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear, "0.5 秒期间不消费新帧")
	_check(session.single_step().is_empty(), "tail_wait 下单步应无效")
	session.set_paused(false)

	# 0.4 秒时仍未结束；再 0.1 秒刚好进入 2 秒重整（零重叠）。
	for _i in 4:
		session.advance(0.1)
	_check(session.get_status() == "tail_wait", "0.4 秒时仍在 tail_wait（不得提前进入重整）")
	_check_near(float(session.snapshot()["wait_remaining"]), 0.1, 1e-5, "0.4 秒后剩余 0.1 秒")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear, "tail_wait 全程不消费帧")
	session.advance(0.1)
	_check(session.get_status() == "reorganize", "0.5 秒结束后才进入 reorganize（实际 %s）" % session.get_status())
	_check_near(float(session.snapshot()["wait_remaining"]), 2.0, 1e-5, "重整从整 2.0 秒开始（与 0.5 零重叠）")
	_check_near(float(session.snapshot()["fade"]), 0.0, 1e-5, "重整起点 fade = 0")

	# 前半淡出。
	for _i in 9:
		session.advance(0.1)
	_check(session.get_status() == "reorganize", "1.0 秒内仍在重整")
	_check_near(float(session.snapshot()["fade"]), 0.9, 1e-4, "重整 45% 时 fade ≈ 0.9")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear, "重整期间不消费新帧")

	# 暂停下 2 秒也不走。
	session.set_paused(true)
	var reorg_remaining := float(session.snapshot()["wait_remaining"])
	for _i in 10:
		session.advance(0.1)
	_check(session.get_status() == "reorganize", "暂停时仍停在 reorganize")
	_check_near(float(session.snapshot()["wait_remaining"]), reorg_remaining, 1e-5, "暂停时 2 秒倒计时不动")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear, "重整暂停期间不消费帧")
	session.set_paused(false)

	# 中点：恢复阵容与新敌阵（旧场景淡出到 1，再淡入）。
	session.advance(0.1)
	var mid: Dictionary = session.snapshot()
	_check(session.get_status() == "reorganize", "中点仍在 reorganize")
	_check_near(float(mid["fade"]), 1.0, 1e-4, "中点 fade = 1（旧场景已淡出）")
	_check(int(mid["wave_index"]) == 2, "中点已切到第 2 波（实际 %d）" % int(mid["wave_index"]))
	_check((mid["units"] as Array).size() == 2, "中点画面 = 己方阵容(1) + 下一波敌阵(1)，实际 %d" % (mid["units"] as Array).size())
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear, "中点不消费帧")

	# 后半淡入 + 结束。
	for _i in 10:
		session.advance(0.1)
	_check(session.get_status() == "combat", "2.0 秒结束后进入下一波 combat（实际 %s）" % session.get_status())
	_check_near(float(session.snapshot()["fade"]), 0.0, 1e-5, "重整结束 fade = 0")
	_check(int(session.snapshot()["wave_index"]) == 2, "重整结束后在第 2 波")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear, "重整结束那一帧仍不消费新帧")
	_check_near(float(session.snapshot()["total_time"]), frozen_total, 1e-5, "0.5/2 秒不计入总分")
	_check_near(float(session.snapshot()["wave_active_time"]), 0.0, 1e-6, "新波尚未开打，本波用时 = 0")

	session.advance(STEP)
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear + 1, "进入 combat 后恢复每帧消费")
	_check(int(session.snapshot()["wave_index"]) == 2, "继续在第 2 波")
	session.close()


func _test_final_wave() -> void:
	var setup := _setup_for(_level_single_wave(120.0), _placements())
	var session = SessionScript.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_check(errors.is_empty(), "session.begin 应成功：%s" % str(errors))
	_check(_drive_until_status(session, ["tail_wait"], 400), "末波清完应进入 tail_wait（实际 %s）" % session.get_status())
	var consumed_clear := int(session.diagnostics()["buffer"]["consumed"])
	var frozen_total := float(session.snapshot()["total_time"])
	_check(float(session.snapshot()["wave_active_time"]) > 0.0, "末波用时已冻结计入")
	for _i in 4:
		session.advance(0.1)
	_check(session.get_status() == "tail_wait", "0.4 秒时末波仍在收尾")
	session.advance(0.1)
	_check(session.get_status() == "finished", "末波 0.5 秒后应直接 finished（不进入 2 秒重整，实际 %s）" % session.get_status())
	_check(session.get_result() == "victory", "末波清完结果应为 victory（实际 '%s'）" % session.get_result())
	_check_near(float(session.snapshot()["total_time"]), frozen_total, 1e-5, "0.5 秒不计入总分")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_clear + 1, "收尾 0.5 秒内不消费帧，结束后补取 end 帧")
	var end_frame: Dictionary = session.diagnostics()["end"]
	_check(String(end_frame.get("result", "")) == "victory", "应补取到 end 帧")
	session.close()


func _test_timeout() -> void:
	var setup := _setup_for(_level_timeout(0.3), _placements())
	var session = SessionScript.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_check(errors.is_empty(), "session.begin 应成功：%s" % str(errors))
	_check(_drive_until_status(session, ["tail_wait"], 200), "超时应进入 tail_wait（实际 %s）" % session.get_status())
	_check(session.get_result() == "timeout", "超时结果应为 timeout（实际 '%s'）" % session.get_result())
	_check(bool(session.snapshot()["score_frozen"]), "超时后计分冻结")
	_check_near(float(session.snapshot()["total_time"]), 0.3, 1e-5, "超时用时 = 0.3 秒")
	for _i in 4:
		session.advance(0.1)
	_check(session.get_status() == "tail_wait", "超时 0.4 秒时仍在收尾")
	session.advance(0.1)
	_check(session.get_status() == "finished", "超时 0.5 秒后 finished（实际 %s）" % session.get_status())
	_check(session.get_result() == "timeout", "超时最终结果仍为 timeout")
	session.close()


func _test_defeat() -> void:
	var setup := _setup_for(_level_party_wipe(), _placements())
	var session = SessionScript.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_check(errors.is_empty(), "session.begin 应成功：%s" % str(errors))
	_check(_drive_until_status(session, ["tail_wait"], 300), "团灭应进入 tail_wait（实际 %s）" % session.get_status())
	_check(session.get_result() == "defeat", "团灭结果应为 defeat（实际 '%s'）" % session.get_result())
	for _i in 4:
		session.advance(0.1)
	_check(session.get_status() == "tail_wait", "团灭 0.4 秒时仍在收尾")
	session.advance(0.1)
	_check(session.get_status() == "finished", "团灭 0.5 秒后 finished（实际 %s）" % session.get_status())
	_check(session.get_result() == "defeat", "团灭最终结果仍为 defeat")
	session.close()


func _test_single_step() -> void:
	var setup := _setup_for(_level_with_long_fight(), _placements())
	var session = SessionScript.new()
	var errors: Array = session.begin(setup, {}, {"prefill_ticks": 8, "capacity_ticks": 24})
	_check(errors.is_empty(), "session.begin 应成功：%s" % str(errors))
	_check(not session.is_paused(), "begin 后应处于运行态（未暂停）")
	var running_consumed := int(session.diagnostics()["buffer"]["consumed"])
	var running_tick := int(session.snapshot()["tick"])
	var running_step: Dictionary = session.single_step()
	_check(running_step.is_empty(), "运行中 single_step 应无效（返回空字典）")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == running_consumed, "运行中 single_step 不消费帧")
	_check(int(session.snapshot()["tick"]) == running_tick, "运行中 single_step 不推进 tick")
	_check(session.get_status() == "combat", "运行中 single_step 后仍在 combat")

	session.set_paused(true)
	var consumed_before := int(session.diagnostics()["buffer"]["consumed"])
	var first: Dictionary = session.single_step()
	_check(not first.is_empty(), "single_step 应返回 {snapshot, events}")
	_check(first.has("snapshot") and first.has("events"), "single_step 返回快照与事件")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_before + 1, "single_step 只消费一帧")
	var tick_after_first := int(session.snapshot()["tick"])
	var second: Dictionary = session.single_step()
	_check(not second.is_empty(), "single_step 可重复")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed_before + 2, "每次 single_step 只推进一步")
	_check(int(session.snapshot()["tick"]) == tick_after_first + 1, "single_step 后 tick 前进 1")
	_check(session.get_status() == "combat", "单步后仍在 combat")
	session.close()


func _test_close() -> void:
	var setup := _setup_for(_level_with_long_fight(), _placements())
	var buffer = BufferScript.new()
	buffer.begin(setup, {}, {"prefill_ticks": 4, "capacity_ticks": 8})
	buffer.start()
	buffer.close()
	buffer.close()
	_check(bool(buffer.diagnostics()["has_thread"]) == false, "close 后不应残留线程")
	_check(String(buffer.poll_state()["status"]) == "stopped", "close 后状态为 stopped")
	_check(buffer.try_pop().is_empty(), "close 后不能再取帧")

	var session = SessionScript.new()
	session.begin(setup, {}, {"prefill_ticks": 4, "capacity_ticks": 8})
	session.advance(STEP)
	var consumed := int(session.diagnostics()["buffer"]["consumed"])
	session.close()
	session.close()
	_check(session.advance(1.0).is_empty(), "close 后 advance 返回空事件")
	_check(int(session.diagnostics()["buffer"]["consumed"]) == consumed, "close 后不再消费")
	_check(String(session.diagnostics()["buffer"]["status"]) == "stopped", "会话 close 后底层缓冲为 stopped")


func _test_frames_match_direct() -> void:
	var setup := _setup_for(_level_single_wave(3.0), _placements())
	var buffer = BufferScript.new()
	var errors: Array = buffer.begin(setup, {}, {"prefill_ticks": 4, "capacity_ticks": 8})
	_check(errors.is_empty(), "buffer.begin 应成功：%s" % str(errors))
	buffer.start()
	var buffered_frames: Array = []
	var spin := 0
	while spin < 400000:
		var state: Dictionary = buffer.poll_state()
		if String(state["error"]) != "":
			_check(false, "缓冲生产者错误：%s" % String(state["error"]))
			break
		var frame: Dictionary = buffer.try_pop()
		if frame.is_empty():
			if bool(state["producer_done"]) and int(state["buffered"]) == 0:
				break
			OS.delay_usec(200)
			spin += 1
			continue
		buffered_frames.append(frame)
	spin += 1
	buffer.close()
	_check(not buffered_frames.is_empty(), "缓冲应至少产出一帧")

	var run = RunScript.new()
	var begin_errors: Array = run.begin(setup, {})
	_check(begin_errors.is_empty(), "v2_run.begin 应成功：%s" % str(begin_errors))
	var direct_frames: Array = []
	var done := false
	var guard := 0
	while not done and guard < 400000:
		done = run.pump(64, direct_frames)
		guard += 1
	_check(done, "直接 pump 应整关结束")
	_check(buffered_frames.size() == direct_frames.size(), "缓冲帧数 %d 应等于直接 pump 帧数 %d" % [buffered_frames.size(), direct_frames.size()])
	var compare_count: int = mini(buffered_frames.size(), direct_frames.size())
	var mismatch := ""
	for index in compare_count:
		mismatch = _first_diff(buffered_frames[index], direct_frames[index], "frame[%d]" % index)
		if mismatch != "":
			break
	_check(mismatch == "", "缓冲帧内容应与直接 pump 完全一致：%s" % mismatch)
	if not buffered_frames.is_empty():
		_check(String(buffered_frames[buffered_frames.size() - 1]["kind"]) == "end", "最后一帧应为 end")


func _test_diagnostics_fields() -> void:
	var setup := _setup_for(_level_two_waves(), _placements())
	var session = SessionScript.new()
	session.begin(setup, {}, {"prefill_ticks": 4, "capacity_ticks": 12})
	var data: Dictionary = session.diagnostics()
	var required := [
		"buffer", "errors", "status", "paused", "wave_index", "wave_count", "wave_id",
		"wave_name", "displayed_tick", "consumed_frames", "underflow_count", "total_time",
		"wave_active_time", "remaining_time", "wait_remaining", "fade", "score_frozen",
		"result", "reason", "wave_scores", "end",
	]
	for key in required:
		_check(data.has(key), "diagnostics 缺少字段 %s" % String(key))
	var buffer_state: Dictionary = data["buffer"]
	for key in ["status", "produced", "consumed", "buffered", "capacity", "prefill", "producer_done", "error"]:
		_check(buffer_state.has(key), "buffer.poll_state 缺少字段 %s" % String(key))
	var snap: Dictionary = session.snapshot()
	for key in [
		"phase", "result", "reason", "wave_index", "wave_count", "wave_id", "wave_name",
		"wave_active_time", "total_time", "remaining_time", "wave_scores", "tail_pending",
		"wait_remaining", "fade", "score_frozen", "units", "projectiles",
	]:
		_check(snap.has(key), "snapshot 缺少字段 %s" % String(key))
	_check(int(snap["wave_index"]) == 1, "snapshot.wave_index 从 1 开始")
	_check(int(snap["wave_count"]) == 2, "snapshot.wave_count = 2")
	session.close()


# --------------------------------------------------------------------------
# 夹具
# --------------------------------------------------------------------------

func _placements() -> Array:
	return [{"id": "p1", "class_id": "warrior", "cell": [0, 2]}]


func _template(class_id: String, overrides: Dictionary) -> Dictionary:
	var stats: Dictionary = Level.default_definitions().get(class_id, {})
	var merged := {}
	for key in stats.keys():
		merged[key] = stats[key]
	for key in overrides.keys():
		merged[key] = overrides[key]
	return {"class_id": class_id, "name": "模板", "stats": merged}


func _enemy(enemy_id: String, template_id: String, cell: Vector2i) -> Dictionary:
	# 关卡 JSON 的 cell 只接受 [x, y] 整数数组（Vector2i 会被拒绝）。
	return {"id": enemy_id, "template_id": template_id, "cell": [cell.x, cell.y]}


func _wave(wave_id: String, wave_name: String, enemies: Array) -> Dictionary:
	return {"id": wave_id, "name": wave_name, "enemies": enemies}


func _level(waves: Array, timeout: float, templates: Dictionary) -> Dictionary:
	var width := 8
	var height := 5
	var deployment: Array = []
	var terrain: Array = []
	for _y in height:
		deployment.append("1" + "0".repeat(width - 1))
		terrain.append(".".repeat(width))
	return {
		"schema_version": 2,
		"id": "c_test_level",
		"name": "C 会话测试关卡",
		"description": "worker C 测试夹具",
		"map": {"width": width, "height": height, "deployment": deployment, "terrain": terrain},
		"rules": {"max_units": 2, "timeout": timeout, "default_seed": 5},
		"enemy_templates": templates,
		"waves": waves,
	}


## 单波、贴身软目标：约 20 tick 清波。
func _level_single_wave(timeout: float) -> Dictionary:
	var templates := {
		"soft": _template("warrior", {
			"hp": 10.0, "damage": 1.0, "range": 1.2, "windup": 0.0,
			"backswing": 0.15, "attack_interval": 0.5, "move_speed": 2.0,
		}),
	}
	var waves := [_wave("w1", "第一波", [_enemy("e1", "soft", Vector2i(1, 2))])]
	return _level(waves, timeout, templates)


## 两波：第一波清得快，第二波是远处铁桩（战斗持续）。
func _level_two_waves() -> Dictionary:
	var templates := {
		"soft": _template("warrior", {
			"hp": 10.0, "damage": 1.0, "range": 1.2, "windup": 0.0,
			"backswing": 0.15, "attack_interval": 0.5, "move_speed": 2.0,
		}),
		"iron": _template("warrior", {
			"hp": 100000.0, "damage": 1.0, "range": 0.9, "windup": 0.0,
			"backswing": 0.15, "attack_interval": 1.0, "move_speed": 1.5,
		}),
	}
	var waves := [
		_wave("w1", "第一波", [_enemy("e1", "soft", Vector2i(1, 2))]),
		_wave("w2", "第二波", [_enemy("e2", "iron", Vector2i(6, 2))]),
	]
	return _level(waves, 120.0, templates)


## 单波、远处铁桩：长时间不接触（用于预填/容量/暂停测试）。
func _level_with_long_fight() -> Dictionary:
	var templates := {
		"iron": _template("warrior", {
			"hp": 100000.0, "damage": 1.0, "range": 0.9, "windup": 0.0,
			"backswing": 0.15, "attack_interval": 1.0, "move_speed": 0.5,
		}),
	}
	var waves := [_wave("w1", "第一波", [_enemy("e1", "iron", Vector2i(7, 2))])]
	return _level(waves, 120.0, templates)


## 单波、极短截止：0.3 秒内不可能接触。
func _level_timeout(seconds: float) -> Dictionary:
	var templates := {
		"iron": _template("warrior", {
			"hp": 100000.0, "damage": 1.0, "range": 0.9, "windup": 0.0,
			"backswing": 0.15, "attack_interval": 1.0, "move_speed": 0.5,
		}),
	}
	var waves := [_wave("w1", "第一波", [_enemy("e1", "iron", Vector2i(7, 2))])]
	return _level(waves, seconds, templates)


## 单波、贴身一击必杀：己方立刻团灭。
func _level_party_wipe() -> Dictionary:
	var templates := {
		"killer": _template("warrior", {
			"hp": 100000.0, "damage": 1000.0, "range": 1.5, "windup": 0.0,
			"backswing": 0.15, "attack_interval": 1.0, "move_speed": 1.5,
		}),
	}
	var waves := [_wave("w1", "第一波", [_enemy("e1", "killer", Vector2i(1, 2))])]
	return _level(waves, 120.0, templates)


func _setup_for(level: Dictionary, placements: Array) -> Dictionary:
	var level_errors: Array = Level.validate(level)
	for message in level_errors:
		_check(false, "测试夹具关卡非法：%s" % String(message))
	var setup: Dictionary = Level.engine_setup(level, placements)
	var setup_errors: Array = setup.get("errors", [])
	for message in setup_errors:
		_check(false, "engine_setup 失败：%s" % String(message))
	return setup


# --------------------------------------------------------------------------
# 驱动 / 断言
# --------------------------------------------------------------------------

func _drive_until_status(session, targets: Array, max_steps: int) -> bool:
	var steps := 0
	while steps < max_steps:
		if targets.has(session.get_status()):
			return true
		session.advance(STEP)
		steps += 1
	return targets.has(session.get_status())


func _run_case(case_name: String, callable: Callable) -> void:
	_case = case_name
	callable.call()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append("[%s] %s" % [_case, message])


func _check_near(actual: float, expected: float, epsilon: float, message: String) -> void:
	_checks += 1
	if absf(actual - expected) > epsilon:
		_failures.append("[%s] %s（实际 %.6f，期望 %.6f±%.6f）" % [_case, message, actual, expected, epsilon])


func _first_diff(a, b, path: String) -> String:
	if typeof(a) != typeof(b):
		return "%s 类型 %s != %s" % [path, type_string(typeof(a)), type_string(typeof(b))]
	match typeof(a):
		TYPE_DICTIONARY:
			var dict_a: Dictionary = a
			var dict_b: Dictionary = b
			if dict_a.size() != dict_b.size():
				return "%s 键数 %d != %d" % [path, dict_a.size(), dict_b.size()]
			for key in dict_a.keys():
				if not dict_b.has(key):
					return "%s 缺少键 %s" % [path, str(key)]
				var diff_key := _first_diff(dict_a[key], dict_b[key], path + "." + str(key))
				if diff_key != "":
					return diff_key
			return ""
		TYPE_ARRAY:
			var array_a: Array = a
			var array_b: Array = b
			if array_a.size() != array_b.size():
				return "%s 长度 %d != %d" % [path, array_a.size(), array_b.size()]
			for index in array_a.size():
				var diff_item := _first_diff(array_a[index], array_b[index], path + "[%d]" % index)
				if diff_item != "":
					return diff_item
			return ""
		TYPE_FLOAT:
			if not is_equal_approx(float(a), float(b)):
				return "%s 浮点 %.9f != %.9f" % [path, float(a), float(b)]
			return ""
		TYPE_VECTOR2:
			if not (a as Vector2).is_equal_approx(b as Vector2):
				return "%s 向量 %s != %s" % [path, str(a), str(b)]
			return ""
		_:
			if a != b:
				return "%s %s != %s" % [path, str(a), str(b)]
			return ""


func _report() -> void:
	var out_path := ""
	for argument in OS.get_cmdline_user_args():
		var text := String(argument)
		if text.begins_with("--out="):
			out_path = text.substr(6)
	if out_path != "":
		var payload := {
			"checks": _checks,
			"failures": _failures,
			"passed": _failures.is_empty(),
		}
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(payload, "  "))
			file.close()
	if _failures.is_empty():
		print("test_v2_session: %d checks passed" % _checks)
		quit(0)
		return
	for failure in _failures:
		printerr("FAILED " + failure)
	print("test_v2_session: %d checks, %d failures" % [_checks, _failures.size()])
	quit(1)
