extends RefCounted

## PvE v2 整关确定性帧流（worker B）。
##
## 纯逻辑：无线程、无墙钟、不读场景树、不 sleep。每波新建一个 v2_sim 实例，
## 逐 tick 产出 API.md §2 的帧包；C（v2_buffer/v2_session）只消费帧，
## 0.5 秒收尾与 2 秒重整动画全部在 C 的真实时间线上，这里不计任何时间。
##
## 关键边界（与 C 约定）：
##   * 每波的第一帧是 tick==0 的"开波帧"（wave_start=true）：完整满血/原位的
##     新阵容快照，不消耗本波战斗 tick。C 在重整动画中点用它，就不会把 tick1
##     的移动/结果漏进重整阶段。
##   * 该帧的 cumulative_active_ticks 等于此前已完成波的和，因此新开波的
##     total_time 不会重复累加上一波用时。
##   * wave_clear 只发一次；wave_final = 本帧是该波最后一帧（不是"整关最后一波"），
##     整关末波另用 is_last_wave 标记。
##   * 非末波胜利尾段结束后立刻产出下一波开波帧，不睡眠、不计 0.5/2 秒。

const STEP := 1.0 / 60.0
const NavigationCache := preload("res://scripts/battle_core/pve_v2/v2_navigation_cache.gd")
const V2Sim := preload("res://scripts/battle_core/pve_v2/v2_sim.gd")


var _navigation_cache = NavigationCache.new()
var _setup: Dictionary = {}
var _wave_count := 0
var _total_ticks := 0
var _consumed := 0
var _wave_index := 0
var _random_seed_value := 0
var _wave_id := ""
var _wave_name := ""
var _sim = null
var compact_playback := false
var _wave_clear_sent := false
var _wave_scores: Array = []
var _result := ""
var _reason := ""
var _finished := false
var _end_emitted := false
var _errors: Array[String] = []


## 校验并开始一整关。失败时不留下半初始化状态（所有波都先静态校验）。
func begin(setup: Dictionary, options: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	_reset_state()
	if not (setup is Dictionary) or setup.is_empty():
		errors.append("整关 setup 为空：需要 v2_level.engine_setup() 的成功返回值")
		return errors
	var waves_value = setup.get("waves", null)
	if not (waves_value is Array) or (waves_value as Array).is_empty():
		errors.append("整关 setup 缺少非空 waves")
		return errors
	var rules_value = setup.get("rules", null)
	var rules: Dictionary = rules_value if rules_value is Dictionary else {}
	var total := 0
	if rules.has("total_ticks"):
		var total_raw = rules["total_ticks"]
		if typeof(total_raw) != TYPE_INT and typeof(total_raw) != TYPE_FLOAT:
			errors.append("整关 rules.total_ticks 必须是整数")
		else:
			total = int(total_raw)
	elif rules.has("timeout"):
		var timeout_raw = rules["timeout"]
		if typeof(timeout_raw) != TYPE_INT and typeof(timeout_raw) != TYPE_FLOAT:
			errors.append("整关 rules.timeout 必须是数值")
		else:
			total = maxi(1, int(round(float(timeout_raw) / STEP)))
	else:
		errors.append("整关 rules 缺少 total_ticks")
	if total <= 0:
		errors.append("整关 rules.total_ticks 必须为正整数")
	if options.has("random_seed") and typeof(options["random_seed"]) != TYPE_INT:
		errors.append("options.random_seed 必须是整数")
	if not errors.is_empty():
		return errors
	var seed_value := int(rules.get("default_seed", 0))
	if options.has("random_seed"):
		seed_value = int(options["random_seed"])
	var waves: Array = waves_value as Array
	for index in waves.size():
		errors.append_array(V2Sim.validate_wave(setup, index, {}))
	if not errors.is_empty():
		return errors

	# ---- 提交（此后不再返回错误） ----
	_setup = setup.duplicate(true)
	_wave_count = waves.size()
	_total_ticks = total
	_consumed = 0
	_wave_index = 0
	_sim = null
	_wave_clear_sent = false
	_wave_scores = []
	_result = ""
	_reason = ""
	_finished = false
	_end_emitted = false
	_errors = []
	_wave_id = ""
	_wave_name = ""
	_random_seed_value = seed_value
	var no_errors: Array[String] = []
	return no_errors


## 逐帧产出；返回 true 表示整关结束（end 帧已产出）。
func pump(max_frames: int, out_frames: Array) -> bool:
	var produced := 0
	var limit := maxi(0, max_frames)
	while produced < limit:
		if _finished:
			if _end_emitted:
				return true
			out_frames.append(_end_frame())
			_end_emitted = true
			return true
		if _sim == null:
			var errors := _open_wave(_wave_index)
			if not errors.is_empty():
				_errors = errors
				_finish_level("defeat", "wave_setup_failed")
				continue
			# 开波帧：不消耗战斗 tick 的 tick0 快照。
			out_frames.append(_build_frame())
			produced += 1
			continue
		_sim.step()
		out_frames.append(_build_frame())
		produced += 1
		_after_step()
	return _finished and _end_emitted


func summary() -> Dictionary:
	return {
		"result": _result,
		"reason": _reason,
		"total_active_ticks": _consumed,
		"total_time": float(_consumed) * STEP,
		"wave_scores": _wave_scores.duplicate(true),
		"remaining_ticks": maxi(0, _total_ticks - _consumed),
		"wave_count": _wave_count,
		"total_ticks": _total_ticks,
	}


func current_wave_index() -> int:
	return _wave_index


func result() -> String:
	return _result


func errors() -> Array[String]:
	return _errors.duplicate()


func _reset_state() -> void:
	_navigation_cache = NavigationCache.new()
	_setup = {}
	_wave_count = 0
	_total_ticks = 0
	_consumed = 0
	_wave_index = 0
	_wave_id = ""
	_wave_name = ""
	_sim = null
	_wave_clear_sent = false
	_wave_scores = []
	_result = ""
	_reason = ""
	_finished = false
	_end_emitted = false
	_errors = []
	_random_seed_value = 0


## 仅独立性能剖析时由子类替换为计时版模拟器。
func _create_sim() -> RefCounted:
	return V2Sim.new()


## 新开一波：budget_ticks = 整关总预算 - 已消耗。
func _open_wave(index: int) -> Array[String]:
	var budget := _total_ticks - _consumed
	if budget <= 0:
		var exhausted: Array[String] = ["第 %d 波开始前整关截止预算已耗尽" % (index + 1)]
		return exhausted
	var sim = _create_sim()
	sim.set_navigation_cache(_navigation_cache)
	var errors: Array[String] = sim.start_wave(
		_setup, index, {"budget_ticks": budget, "random_seed": _random_seed_value}
	)
	if not errors.is_empty():
		return errors
	_sim = sim
	_wave_clear_sent = false
	var snapshot: Dictionary = sim.snapshot()
	_wave_id = String(snapshot.get("wave_id", ""))
	_wave_name = String(snapshot.get("wave_name", _wave_id))
	var no_errors: Array[String] = []
	return no_errors


func _build_frame() -> Dictionary:
	var sim = _sim
	var snapshot: Dictionary = sim.playback_snapshot() if compact_playback else sim.snapshot()
	var events: Array = sim.drain_events()
	var outcome := String(sim.wave_outcome())
	var clear_now := outcome == "clear" and not _wave_clear_sent
	if clear_now:
		_wave_clear_sent = true
	var tick := int(snapshot.get("tick", 0))
	return {
		"kind": "sim",
		"wave_index": _wave_index,
		"tick": tick,
		"snapshot": snapshot,
		"events": events,
		"wave_outcome": outcome,
		"wave_clear": clear_now,
		"wave_final": String(sim.get_status()) == "finished",
		"cumulative_active_ticks": _consumed + int(sim.active_ticks()),
		# 显式边界标记：本帧是不消耗战斗 tick 的开波快照（tick==0）。
		"wave_start": tick == 0,
		"is_last_wave": _wave_index == _wave_count - 1,
	}


## 一步之后的关卡级结算：波清 / 整关超时 / 团灭 / 进入下一波。
func _after_step() -> void:
	if _sim == null:
		return
	if String(_sim.get_status()) != "finished":
		return
	var outcome := String(_sim.wave_outcome())
	if outcome == "clear":
		_consumed += int(_sim.active_ticks())
		_wave_scores.append(
			{
				"index": _wave_index,
				"id": _wave_id,
				"name": _wave_name,
				"duration": float(_sim.active_ticks()) * STEP,
				"clear_time": float(_consumed) * STEP,
			}
		)
		if _wave_index >= _wave_count - 1:
			_finish_level("victory", "wave_cleared")
		elif _consumed >= _total_ticks:
			# 中间波在"刚好截止步"清除：整关超时，不再发下一波。
			_finish_level("timeout", "deadline")
		else:
			_wave_index += 1
			_sim = null
			_wave_clear_sent = false
		return
	_consumed += int(_sim.active_ticks())
	if outcome == "timeout":
		_finish_level("timeout", "deadline")
	else:
		var reason := String(_sim.reason())
		if reason.is_empty():
			reason = "party_dead"
		_finish_level("defeat", reason)


func _finish_level(level_result: String, level_reason: String) -> void:
	_result = level_result
	_reason = level_reason
	_finished = true
	_sim = null


func _end_frame() -> Dictionary:
	return {"kind": "end", "result": _result, "reason": _reason, "summary": summary()}
