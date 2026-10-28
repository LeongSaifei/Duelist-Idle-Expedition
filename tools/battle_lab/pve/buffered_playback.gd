extends RefCounted
## PvE buffered playback adapter — main thread only (copied from
## scripts/battle_core/point_circle/buffered_playback.gd).
##
## 与核心版的区别只有三处：begin_level(level, ...) 而非 start(map, ...)、
## 增加 pause()/resume()/single_step()/reset()/status()/drain_events()/diagnostics()
## 语义别名，以及固定 1x 战斗（不提供倍速接口）。
##
## Owns exactly one BufferedSim producer and adapts its queued packets to a
## render loop. It never creates a Sim, never touches game nodes, and never
## dispatches events: advance()/step_once() return each consumed packet once
## and the caller owns sound/FX.

const BufferedSim := preload("res://tools/battle_lab/pve/buffered_sim.gd")
# Fixed tuning defaults. STEP_SECONDS mirrors the frozen Sim.STEP (1.0 / 60.0);
# the adapter never instantiates or calls Sim itself.
const STEP_SECONDS := 1.0 / 60.0
const DEFAULT_PREFILL_TICKS := 60
const DEFAULT_MAX_STEPS := 8
const MAX_STEPS_LIMIT := 240
const FLOAT_EPS := 1e-9

var _sim: Variant = null

var _status := "idle"
var _paused := false
## 战斗固定 1x（无倍速）；保留字段只为让 advance() 的算法与核心一致。
var _speed := 1.0
var _max_steps_per_advance := DEFAULT_MAX_STEPS
var _accumulator := 0.0

var _displayed: Dictionary = {}
var _displayed_tick := 0
var _consumed_ticks := 0

var _underflow_count := 0
var _budget_limited_calls := 0
var _session := 0
var _prefill := DEFAULT_PREFILL_TICKS
var _initial_installed := false
var _refilling := false
var _errors: Array[String] = []
## 已消费包内的事件：drain_events() 交出一次后清空，绝不含未来 tick。
var _pending_events: Array = []


func _init() -> void:
	_sim = BufferedSim.new()


## 开始一场 PvE：清空本地显示/累计器/统计并解除暂停，然后交给生产者。
## 立即返回配置/线程启动错误；关卡/阵容输入错误通过 advance()/get_errors() 异步暴露。
func begin_level(level: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {}, buffer_options: Dictionary = {}) -> Array[String]:
	_reset_local()
	_status = "loading"
	var immediate: Array[String] = []
	var raw: Variant = _sim.start(level, placements, definitions, options, buffer_options)
	if raw is Array:
		for message in raw:
			immediate.append(String(message))
			_append_error(String(message))
	var ps: Dictionary = _sim.poll_state()
	_session = int(ps.get("session_id", 0))
	_prefill = maxi(1, int(ps.get("prefill_ticks", DEFAULT_PREFILL_TICKS)))
	if not immediate.is_empty() or String(ps.get("status", "")) == "error":
		_status = "error"
		_set_error_from(ps)
	return immediate


## 推进表现层时间并返回本次消费的包（每个包只返回一次）。
## delta 非法时不做任何改变并返回空数组。初始就绪后第一次调用只安装
## snapshot0 并返回空数组，不补帧。
func advance(delta: float) -> Array[Dictionary]:
	var packets: Array[Dictionary] = []
	if not is_finite(delta) or delta < 0.0:
		return packets
	if _sim == null:
		return packets
	if _status == "idle" or _status == "stopped":
		return packets

	var ps: Dictionary = _sim.poll_state()
	if String(ps.get("status", "")) == "error":
		_set_error_from(ps)
		return packets
	if _status == "error" or _status == "finished":
		return packets

	if not _initial_installed:
		if not bool(ps.get("ready", false)):
			# 加载期间不积累墙钟时间，避免就绪后追赶。
			_accumulator = 0.0
			_status = "loading"
			return packets
		_install_initial()
		return packets

	if _refilling:
		_accumulator = 0.0
		if _paused:
			_status = "paused"
			return packets
		if _producer_done(ps):
			_finish()
			return packets
		if bool(ps.get("eof", false)) or int(ps.get("queued_ticks", 0)) >= _prefill:
			# 补充就绪后的第一次调用不补帧。
			_refilling = false
			_status = "playing"
			return packets
		_status = "buffering"
		return packets

	if _producer_done(ps):
		_finish()
		return packets

	if _paused:
		_accumulator = 0.0
		_status = "paused"
		return packets

	_accumulator += delta * _speed
	var steps_taken := 0
	while _accumulator + FLOAT_EPS >= STEP_SECONDS and steps_taken < _max_steps_per_advance:
		var packet: Dictionary = _sim.try_pop()
		if packet.is_empty():
			var current: Dictionary = _sim.poll_state()
			if _producer_done(current):
				_finish()
			else:
				_enter_refill()
			return packets
		_accumulator -= STEP_SECONDS
		if _accumulator < 0.0 and _accumulator > -FLOAT_EPS:
			_accumulator = 0.0
		_accept(packet)
		packets.append(packet)
		steps_taken += 1
		if String(_displayed.get("status", "")) == "finished":
			_finish()
			break

	if steps_taken >= _max_steps_per_advance and _accumulator + FLOAT_EPS >= STEP_SECONDS:
		# 预算用尽：丢弃超出本次预算的墙钟债务，绝不跳过模拟包。
		_accumulator = 0.0
		_budget_limited_calls += 1
	_maybe_finish()
	return packets


## 暂停/恢复。恢复不会自动补帧，且必须由调用方手动触发。
func set_paused(value: bool) -> void:
	_paused = value
	_accumulator = 0.0
	if _status == "finished" or _status == "error" or _status == "stopped" or _status == "idle":
		return
	if not _initial_installed:
		_status = "loading"
		return
	if value:
		_status = "paused"
		return
	if _refilling:
		_status = "buffering"
		return
	_status = "playing"


## 设置单次 advance 最多消费的步数；接受 1..240。
func set_max_steps_per_advance(value: int) -> bool:
	if value < 1 or value > MAX_STEPS_LIMIT:
		return false
	_max_steps_per_advance = value
	return true


## 暂停状态下手动消费至多一个包；就绪但未安装时先安装 snapshot0 再尝试弹 1 包。
func step_once() -> Dictionary:
	if not _paused:
		return {}
	if _sim == null or _status == "idle" or _status == "stopped" or _status == "error":
		return {}
	var ps: Dictionary = _sim.poll_state()
	if String(ps.get("status", "")) == "error":
		_set_error_from(ps)
		return {}
	if _status == "finished":
		return {}

	if not _initial_installed:
		if not bool(ps.get("ready", false)):
			_accumulator = 0.0
			return {}
		_install_initial()

	if _refilling:
		if _producer_done(ps):
			_finish()
			return {}
		if bool(ps.get("eof", false)) or int(ps.get("queued_ticks", 0)) >= _prefill:
			_refilling = false
		else:
			_accumulator = 0.0
			_status = "paused"
			return {}

	var packet: Dictionary = _sim.try_pop()
	if packet.is_empty():
		var current: Dictionary = _sim.poll_state()
		if _producer_done(current):
			_finish()
		else:
			_enter_refill()
		return {}
	_accept(packet)
	_accumulator = 0.0
	if String(_displayed.get("status", "")) == "finished":
		_finish()
	else:
		_status = "paused"
	return packet


## 当前显示快照的深拷贝。
func snapshot() -> Dictionary:
	return _displayed.duplicate(true)


func get_status() -> String:
	if _sim != null:
		if _status != "idle" and _status != "stopped" and _status != "error" and _status != "finished":
			var ps: Dictionary = _sim.poll_state()
			if String(ps.get("status", "")) == "error":
				_set_error_from(ps)
	return _status


## 只有消费完最后一包（显示完成）后才暴露结果，绝不提前泄漏生产者未来结果。
func get_result() -> String:
	if _status != "finished":
		return ""
	return String(_displayed.get("result", ""))


func get_errors() -> Array[String]:
	if _sim != null:
		var ps: Dictionary = _sim.poll_state()
		for message in ps.get("errors", []):
			_append_error(String(message))
	var out: Array[String] = []
	for message in _errors:
		out.append(message)
	return out


func get_stats() -> Dictionary:
	var producer_state: Dictionary = {}
	if _sim != null:
		var ps: Dictionary = _sim.poll_state()
		producer_state = ps.duplicate(true)
	return {
		"producer": producer_state,
		"displayed_tick": _displayed_tick,
		"underflow_count": _underflow_count,
		"budget_limited_calls": _budget_limited_calls,
		"consumed_ticks": _consumed_ticks
	}


## 清空本地显示并关闭生产者；可重复调用。关闭后仍可再次 begin_level()。
func close() -> void:
	if _sim != null:
		_sim.close()
	_displayed = {}
	_displayed_tick = 0
	_accumulator = 0.0
	_consumed_ticks = 0
	_underflow_count = 0
	_budget_limited_calls = 0
	_initial_installed = false
	_refilling = false
	_paused = false
	_session = 0
	_errors.clear()
	_pending_events.clear()
	_status = "stopped"


## 暂停/恢复（set_paused 的语义入口）；恢复不会自动补帧，也不清空队列。
func pause() -> void:
	set_paused(true)


func resume() -> void:
	set_paused(false)


## 暂停状态下手动消费至多一个包；step_once() 的别名，语义完全相同。
func single_step() -> Dictionary:
	return step_once()


## 清空本地显示/队列/统计并关闭生产者；可再次 begin_level()。close() 的别名。
func reset() -> void:
	close()


## status() 的语义入口；取值 idle/loading/buffering/playing/paused/finished/error/stopped。
func status() -> String:
	return get_status()


## 返回并清空“已消费包”内的事件（tick/time/type/...）；绝不含尚未消费的包。
func drain_events() -> Array:
	var events: Array = _pending_events.duplicate(true)
	_pending_events.clear()
	return events


## 诊断：生产者 poll_state + 本地消费统计 + 已收集错误；不暴露未来结果。
func diagnostics() -> Dictionary:
	var data: Dictionary = get_stats()
	data["errors"] = get_errors()
	return data


func _reset_local() -> void:
	_status = "idle"
	_pending_events.clear()
	_paused = false
	_accumulator = 0.0
	_displayed = {}
	_displayed_tick = 0
	_consumed_ticks = 0
	_underflow_count = 0
	_budget_limited_calls = 0
	_session = 0
	_prefill = DEFAULT_PREFILL_TICKS
	_initial_installed = false
	_refilling = false
	_errors.clear()


func _install_initial() -> void:
	var initial: Dictionary = _sim.initial_snapshot()
	_displayed = initial.duplicate(true)
	_displayed_tick = int(_displayed.get("tick", 0))
	_initial_installed = true
	_accumulator = 0.0
	_status = "paused" if _paused else "playing"


func _accept(packet: Dictionary) -> void:
	var snap: Dictionary = packet.get("snapshot", {})
	_displayed = snap.duplicate(true)
	_displayed_tick = int(packet.get("tick", _displayed_tick))
	_consumed_ticks += 1
	var events: Array = packet.get("events", [])
	for event in events:
		_pending_events.append(event)


func _enter_refill() -> void:
	_accumulator = 0.0
	if not _refilling:
		# 每个欠载过程只计一次，避免每次渲染轮询都累加。
		_refilling = true
		_underflow_count += 1
	_status = "paused" if _paused else "buffering"


func _producer_done(state: Dictionary) -> bool:
	# eof 表示生产者已发布完全部包；队列空即最后一包已被消费。
	return bool(state.get("eof", false)) and int(state.get("queued_ticks", 0)) == 0 and String(_displayed.get("status", "")) == "finished"


func _maybe_finish() -> void:
	if _status != "playing":
		return
	if _sim == null:
		return
	var ps: Dictionary = _sim.poll_state()
	if _producer_done(ps):
		_finish()


func _finish() -> void:
	_accumulator = 0.0
	_refilling = false
	_status = "finished"


func _set_error_from(state: Dictionary) -> void:
	for message in state.get("errors", []):
		_append_error(String(message))
	_accumulator = 0.0
	_refilling = false
	_status = "error"


func _append_error(message: String) -> void:
	if message.is_empty():
		return
	if not _errors.has(message):
		_errors.append(message)
