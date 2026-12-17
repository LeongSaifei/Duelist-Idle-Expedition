extends RefCounted
## PvE v2 消费端会话（API.md §3）。
##
## 真实时间、暂停感知、严格串行的整关时间线：
##   combat -> (wave_clear 帧) -> victory_tail -> tail_wait 0.5s
##          -> 非末波 reorganize 2.0s -> 下一波 combat
##          -> 末波 0.5s 后 finished / victory
##   失败或超时 -> 冻结 -> tail_wait 0.5s -> finished。
## 0.5/2 期间绝不消费新帧、绝不推进模拟；两段都受暂停。
##
## 计分只用 tick（active_ticks），绝不用墙钟：
##   total_time = Σ 已完成波用时 + 当前波 active_time；波清冻结该波用时。
## 本文件不实现寻路/模拟，全部帧内容来自 v2_buffer / v2_run。

const BufferScript := preload("res://scripts/battle_core/pve_v2/v2_buffer.gd")

const STEP := 1.0 / 60.0
const TAIL_WAIT_SECONDS := 0.5
const REORGANIZE_SECONDS := 2.0
const MAX_STEPS_PER_ADVANCE := 8
const FLOAT_EPS := 1e-9
const FIXED_CLASSES := ["mage", "archer"]

var _buffer = null
var _setup: Dictionary = {}
var _status := "idle"
var _paused := false
var _closed := false

var _accumulator := 0.0
var _displayed: Dictionary = {}
var _displayed_tick := 0
var _last_cumulative := 0
var _completed_wave_ticks := 0
var _wave_scores: Array = []
var _wave_index := 0
var _wave_count := 0
var _wave_final := false
var _wave_clear_seen := false
var _score_frozen := false

var _timeout := 0.0
var _total_ticks := 0

var _result := ""
var _reason := ""
var _wait_remaining := 0.0
var _wait_total := 0.0
var _reorg_after := false
var _reorg_midpoint_done := false
var _fade := 0.0

var _underflow_count := 0
var _consumed_frames := 0
var _visual_publications := 0
var _errors: Array[String] = []
var _end_frame: Dictionary = {}


func _init() -> void:
	_buffer = BufferScript.new()
	_buffer.compact_playback = true


## 开始整关：透传 setup 和 options，buffer.begin() + start()（预填完成后返回）。
## 立即返回配置/启动错误；运行期错误通过 get_errors()/diagnostics() 暴露。
func begin(setup: Dictionary, options: Dictionary = {}, buffer_options: Dictionary = {}) -> Array[String]:
	_reset_local()
	_setup = setup.duplicate(true)
	var rules: Dictionary = _setup.get("rules", {})
	_timeout = float(rules.get("timeout", 0.0))
	_total_ticks = int(rules.get("total_ticks", 0))
	var waves: Array = _setup.get("waves", [])
	_wave_count = waves.size()

	var immediate: Array[String] = []
	var raw: Array = _buffer.begin(setup, options, buffer_options)
	for message in raw:
		immediate.append(String(message))
		_append_error(String(message))
	if not immediate.is_empty():
		_status = "error"
		return immediate

	_buffer.start()
	var state: Dictionary = _buffer.poll_state()
	var async_error := String(state.get("error", ""))
	if async_error != "":
		_append_error(async_error)
		_status = "error"
		return _copy_errors(_errors)

	var initial: Dictionary = _buffer.initial_snapshot()
	if not initial.is_empty():
		_displayed = initial
		_displayed_tick = int(initial.get("tick", 0))
	if _wave_count <= 0:
		_status = "finished"
		return immediate
	_status = "combat"
	return immediate


## Extra simulation steps must wait for the worker instead of discarding time on underflow.
func has_playback_time(seconds: float) -> bool:
	if _closed or _paused or _status not in ["combat", "victory_tail"]: return true
	var state: Dictionary = _buffer.poll_state()
	return state.producer_done or state.buffered >= ceili((_accumulator + seconds) / STEP)


## 推进表现层时间并返回本次消费的事件（事件来自被消费帧，按顺序）。
## 暂停/等待期间不消费；每个 1/60 秒消费一帧（1x，无倍速）。
func advance(delta: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if _closed:
		return events
	if not is_finite(delta) or delta < 0.0:
		return events
	_sync_buffer_error()
	if _status == "error" or _status == "idle":
		return events
	if _status == "tail_wait" or _status == "reorganize":
		if not _paused:
			_advance_wait(delta)
		return events
	if _status == "finished":
		return events
	if _paused:
		_accumulator = 0.0
		return events

	_accumulator += delta
	var steps := 0
	var latest: Dictionary = {}
	while _accumulator + FLOAT_EPS >= STEP and steps < MAX_STEPS_PER_ADVANCE:
		if _status != "combat" and _status != "victory_tail":
			break
		var frame: Dictionary = _buffer.try_pop()
		if frame.is_empty():
			_underflow_count += 1
			_accumulator = minf(_accumulator, STEP)
			break
		_accumulator -= STEP
		if _accumulator < 0.0 and _accumulator > -FLOAT_EPS:
			_accumulator = 0.0
		_consumed_frames += 1
		var visual := _consume_frame(frame, events)
		if not visual.is_empty():
			latest = visual
		steps += 1
	_publish_visual(latest)
	if steps >= MAX_STEPS_PER_ADVANCE and _accumulator + FLOAT_EPS >= STEP:
		# 本次预算用尽：丢弃超出的墙钟债务，绝不跳帧。
		_accumulator = 0.0
	return events


func set_paused(value: bool) -> void:
	if _paused == value:
		return
	_paused = value
	_accumulator = 0.0


func is_paused() -> bool:
	return _paused


## 暂停下推进一步；只在 combat/victory_tail 且已暂停时有效。返回 {snapshot, events}。
## 未暂停时绝不静默推进模拟：不消费帧、不前进 tick，直接返回 {}。
func single_step() -> Dictionary:
	if _closed:
		return {}
	if not _paused:
		return {}
	_sync_buffer_error()
	if _status != "combat" and _status != "victory_tail":
		return {}
	var frame: Dictionary = _buffer.try_pop()
	if frame.is_empty():
		_underflow_count += 1
		return {}
	_consumed_frames += 1
	_accumulator = 0.0
	var outcome := {"snapshot": {}, "events": []}
	var events: Array[Dictionary] = []
	_publish_visual(_consume_frame(frame, events))
	outcome["events"] = events
	outcome["snapshot"] = snapshot()
	return outcome


## 当前播放帧快照 + 会话层字段（API.md §3）。
func snapshot() -> Dictionary:
	return _session_snapshot(true)


## UI 借用只读画面，禁止修改嵌套数据。需要可写副本时调用 snapshot()。
func playback_snapshot(compact := false) -> Dictionary:
	return _session_snapshot(false, compact)


func _session_snapshot(copy_visual: bool, compact := false) -> Dictionary:
	var out: Dictionary
	if _displayed.is_empty():
		out = {
			"tick": 0,
			"time": 0.0,
			"status": "running",
			"result": "",
			"units": [],
			"projectiles": [],
		}
	else:
		out = _displayed.duplicate(copy_visual)
	if typeof(out.get("units", null)) != TYPE_ARRAY:
		out["units"] = []
	if typeof(out.get("projectiles", null)) != TYPE_ARRAY:
		out["projectiles"] = []
	out["phase"] = _status
	out["session_status"] = _status
	out["sim_phase"] = String(_displayed.get("phase", "")) if not _displayed.is_empty() else ""
	out["result"] = _result
	out["reason"] = _reason
	out["wave_index"] = _wave_index + 1
	out["wave_count"] = _wave_count
	if not compact:
		out["wave_id"] = _wave_id(_wave_index)
		out["wave_name"] = _wave_name(_wave_index)
		out["wave_scores"] = _wave_scores.duplicate(true)
	out["wave_active_time"] = _current_wave_seconds()
	out["total_time"] = _total_seconds()
	out["remaining_time"] = maxf(0.0, _timeout - _total_seconds())
	out["tail_pending"] = bool(_displayed.get("tail_pending", false)) if not _displayed.is_empty() else false
	out["wait_remaining"] = _wait_remaining
	out["fade"] = _fade
	out["score_frozen"] = _score_frozen
	return out


func consumed_frames() -> int:
	return _consumed_frames


func underflows() -> int:
	return _underflow_count


func get_status() -> String:
	return _status


func get_result() -> String:
	return _result


func initial_snapshot() -> Dictionary:
	return _buffer.initial_snapshot()


func get_errors() -> Array[String]:
	var merged: Array[String] = []
	for message in _errors:
		merged.append(String(message))
	for message in _buffer.get_errors():
		var text := String(message)
		if not merged.has(text):
			merged.append(text)
	return merged


func diagnostics() -> Dictionary:
	return {
		"buffer": _buffer.poll_state(),
		"errors": get_errors(),
		"status": _status,
		"paused": _paused,
		"wave_index": _wave_index + 1,
		"wave_count": _wave_count,
		"wave_id": _wave_id(_wave_index),
		"wave_name": _wave_name(_wave_index),
		"displayed_tick": _displayed_tick,
		"consumed_frames": _consumed_frames,
		"visual_publications": _visual_publications,
		"underflow_count": _underflow_count,
		"total_time": _total_seconds(),
		"wave_active_time": _current_wave_seconds(),
		"remaining_time": maxf(0.0, _timeout - _total_seconds()),
		"wait_remaining": _wait_remaining,
		"fade": _fade,
		"score_frozen": _score_frozen,
		"result": _result,
		"reason": _reason,
		"wave_scores": _wave_scores.duplicate(true),
		"end": _end_frame.duplicate(true),
	}


## 幂等关闭：join 后台线程，之后不再访问 v2_run。
func close() -> void:
	if _closed:
		return
	_closed = true
	_buffer.close()
	_accumulator = 0.0


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if _buffer != null:
		_buffer.close()


# --------------------------------------------------------------------------
# 帧消费 / 时间线
# --------------------------------------------------------------------------

func _publish_visual(visual: Dictionary) -> void:
	if visual.is_empty():
		return
	# try_pop 已移交所有权，直接保留本次最后一张有效画面。
	_displayed = visual
	_displayed_tick = int(visual.get("tick", _displayed_tick))
	_visual_publications += 1


func _consume_frame(frame: Dictionary, events: Array[Dictionary]) -> Dictionary:
	var snapshot: Dictionary = {}
	var kind := String(frame.get("kind", ""))
	if kind == "end":
		_end_frame = frame
		var final_result := String(frame.get("result", ""))
		if final_result != "":
			_result = final_result
		var final_reason := String(frame.get("reason", ""))
		if final_reason != "":
			_reason = final_reason
		if _status != "tail_wait" and _status != "reorganize" and _status != "finished":
			# 未预期的提前 end：冻结当前画面并走 0.5 秒收尾。
			_score_frozen = true
			_enter_tail_wait(false)
		return snapshot
	if kind != "sim":
		return snapshot

	var frame_wave := int(frame.get("wave_index", _wave_index))
	if frame_wave < _wave_index:
		# 上一波残留帧（严格串行下不应出现）：丢弃，不显示、不发事件。
		return snapshot

	var raw_snapshot = frame.get("snapshot", {})
	if raw_snapshot is Dictionary and not (raw_snapshot as Dictionary).is_empty():
		snapshot = raw_snapshot
	var raw_events = frame.get("events", [])
	if raw_events is Array:
		for event in raw_events:
			if event is Dictionary:
				events.append(event)

	var cumulative := int(frame.get("cumulative_active_ticks", _last_cumulative))
	if cumulative > _last_cumulative:
		_last_cumulative = cumulative

	var outcome := String(frame.get("wave_outcome", ""))
	var tail_pending := bool(snapshot.get("tail_pending", false))
	var sim_status := String(snapshot.get("status", ""))

	if _status == "combat" and (outcome == "timeout" or outcome == "party_dead"):
		_result = "timeout" if outcome == "timeout" else "defeat"
		var failure_reason := String(snapshot.get("reason", ""))
		if failure_reason != "":
			_reason = failure_reason
		_score_frozen = true
		_enter_tail_wait(false)
		return snapshot

	if bool(frame.get("wave_clear", false)) and not _wave_clear_seen:
		_wave_clear_seen = true
		# v2_run 的 wave_final = "本帧是该波最后一帧"；整关末波由 is_last_wave 给出。
		_wave_final = bool(frame.get("is_last_wave", false)) or (_wave_index + 1 >= _wave_count)
		_record_wave_score()
		_completed_wave_ticks = _last_cumulative
		_status = "victory_tail"
		_score_frozen = true
		if not tail_pending or sim_status == "finished":
			_after_tail()
		return snapshot

	if _status == "victory_tail":
		if not tail_pending or sim_status == "finished":
			_after_tail()
	return snapshot


## 胜利尾巴播完：末波/失败/超时走 0.5 秒收尾，否则 0.5 秒后 2.0 秒重整。
func _after_tail() -> void:
	var is_final := _wave_final or (_wave_index + 1 >= _wave_count)
	if _result != "":
		_enter_tail_wait(false)
	elif is_final:
		_result = "victory"
		_score_frozen = true
		_enter_tail_wait(false)
	elif _total_ticks > 0 and _completed_wave_ticks >= _total_ticks:
		# 中间波在总预算耗尽的那一步清除：整关超时，不进入下一波。
		_result = "timeout"
		_enter_tail_wait(false)
	else:
		_enter_tail_wait(true)


func _enter_tail_wait(reorganize_after: bool) -> void:
	_status = "tail_wait"
	_wait_total = TAIL_WAIT_SECONDS
	_wait_remaining = TAIL_WAIT_SECONDS
	_reorg_after = reorganize_after
	_reorg_midpoint_done = false
	_fade = 0.0


func _advance_wait(delta: float) -> void:
	if _status == "tail_wait":
		_wait_remaining = maxf(0.0, _wait_remaining - delta)
		_fade = 0.0
		if _wait_remaining > FLOAT_EPS:
			return
		_wait_remaining = 0.0
		if _result == "" and _reorg_after:
			_status = "reorganize"
			_wait_total = REORGANIZE_SECONDS
			_wait_remaining = REORGANIZE_SECONDS
			_reorg_midpoint_done = false
			_fade = 0.0
			return
		_finish()
		return

	if _status == "reorganize":
		_wait_remaining = maxf(0.0, _wait_remaining - delta)
		var progress := 1.0 - _wait_remaining / REORGANIZE_SECONDS
		if progress < 0.5:
			# 前半：旧场景淡出。
			_fade = progress * 2.0
		else:
			# 中点：恢复阵容与新敌阵；后半淡入。
			if not _reorg_midpoint_done:
				_install_next_wave_scene()
			_fade = 2.0 * (1.0 - progress)
		if _wait_remaining <= FLOAT_EPS:
			_finish_reorganize()


func _finish_reorganize() -> void:
	_status = "combat"
	_fade = 0.0
	_wait_remaining = 0.0
	_wait_total = 0.0
	_reorg_after = false
	_reorg_midpoint_done = false
	_accumulator = 0.0


func _finish() -> void:
	if _status == "finished":
		return
	_status = "finished"
	_wait_remaining = 0.0
	_fade = 0.0
	_accumulator = 0.0
	if _result == "":
		_result = "defeat"
	if _closed:
		return
	# 0.5 秒已结束：允许取有限的后续帧补齐 end 帧的 reason/summary。
	var budget := 4
	var frame: Dictionary = _buffer.try_pop()
	while budget > 0 and not frame.is_empty():
		budget -= 1
		if String(frame.get("kind", "")) == "end":
			_end_frame = frame
			var final_result := String(frame.get("result", ""))
			if final_result != "":
				_result = final_result
			var final_reason := String(frame.get("reason", ""))
			if final_reason != "":
				_reason = final_reason
			break
		frame = _buffer.try_pop()


## 重整中点：用 setup 里的原始阵容与下一波敌阵重建静态画面（不消费任何帧、不推进模拟）。
func _install_next_wave_scene() -> void:
	# 中点即切到下一波：画面、wave_index、计分状态一起切换，后半段只做淡入。
	_wave_index += 1
	_wave_clear_seen = false
	_wave_final = false
	_score_frozen = false
	_displayed = _build_reset_snapshot(_wave_index)
	_displayed_tick = 0
	_reorg_midpoint_done = true


func _build_reset_snapshot(wave_index: int) -> Dictionary:
	var units: Array = []
	var classes: Dictionary = _setup.get("classes", {})
	for raw_placement in _setup.get("placements", []):
		if raw_placement is not Dictionary:
			continue
		var placement: Dictionary = raw_placement
		var class_id := String(placement.get("class_id", ""))
		var class_stats: Dictionary = {}
		if classes.has(class_id) and classes[class_id] is Dictionary:
			class_stats = classes[class_id]
		units.append(_unit_snapshot(
			String(placement.get("id", "")),
			String(placement.get("team", "red")),
			class_id,
			placement.get("position", Vector2.ZERO),
			placement.get("stats", class_stats),
			bool(placement.get("fixed", false))
		))
	var waves: Array = _setup.get("waves", [])
	if wave_index >= 0 and wave_index < waves.size() and waves[wave_index] is Dictionary:
		var wave: Dictionary = waves[wave_index]
		for raw_enemy in wave.get("enemies", []):
			if raw_enemy is not Dictionary:
				continue
			var enemy: Dictionary = raw_enemy
			var enemy_class := String(enemy.get("class_id", ""))
			var enemy_stats: Dictionary = {}
			if enemy.get("stats", null) is Dictionary:
				enemy_stats = enemy["stats"]
			units.append(_unit_snapshot(
				String(enemy.get("unit_id", "")),
				"blue",
				enemy_class,
				enemy.get("position", Vector2.ZERO),
				enemy_stats,
				bool(enemy.get("fixed", false)) or _is_fixed_enemy(enemy)
			))
	return {
		"tick": 0,
		"time": 0.0,
		"status": "running",
		"result": "",
		"units": units,
		"projectiles": [],
	}


func _unit_snapshot(unit_id: String, team: String, class_id: String, position: Vector2, stats: Dictionary, fixed: bool) -> Dictionary:
	var hp := float(stats.get("hp", 0.0))
	var radius := float(stats.get("hurt_radius", 0.3))
	var body: Vector2 = stats.get("body_size", Vector2(radius * 2.0, radius * 2.0))
	return {
		"energy": float(stats.get("initial_energy", 0)),
		"id": unit_id,
		"team": team,
		"class_id": class_id,
		"position": position,
		"body_size": body,
		"hurt_shape": String(stats.get("hurt_shape", "circle")),
		"hurt_radius": radius,
		"hp": hp,
		"max_hp": hp,
		"range": float(stats.get("range", 0.0)),
		"fixed": fixed,
		"target_id": "",
		"phase": "idle",
	}


## 出生在 F 格的远程（mage/archer）固定；只用于重整中点静态画面。
func _is_fixed_enemy(enemy: Dictionary) -> bool:
	var class_id := String(enemy.get("class_id", ""))
	if not FIXED_CLASSES.has(class_id):
		return false
	var cell = enemy.get("cell", null)
	if typeof(cell) != TYPE_VECTOR2I:
		return false
	var map_data: Dictionary = _setup.get("map", {})
	var terrain: Array = map_data.get("terrain", [])
	var cell_value: Vector2i = cell
	if cell_value.y < 0 or cell_value.y >= terrain.size():
		return false
	var line := String(terrain[cell_value.y])
	if cell_value.x < 0 or cell_value.x >= line.length():
		return false
	return line[cell_value.x] == "F"


# --------------------------------------------------------------------------
# 计分
# --------------------------------------------------------------------------

func _record_wave_score() -> void:
	var duration_ticks := maxi(0, _last_cumulative - _completed_wave_ticks)
	_wave_scores.append({
		"id": _wave_id(_wave_index),
		"name": _wave_name(_wave_index),
		"duration": float(duration_ticks) * STEP,
		"clear_time": float(_last_cumulative) * STEP,
	})


func _current_wave_seconds() -> float:
	if _wave_clear_seen:
		if not _wave_scores.is_empty():
			return float(_wave_scores[_wave_scores.size() - 1].get("duration", 0.0))
		return 0.0
	return float(maxi(0, _last_cumulative - _completed_wave_ticks)) * STEP


func _total_seconds() -> float:
	return float(maxi(_completed_wave_ticks, _last_cumulative)) * STEP


# --------------------------------------------------------------------------
# 内部工具
# --------------------------------------------------------------------------

func _sync_buffer_error() -> void:
	if _buffer == null:
		return
	var state: Dictionary = _buffer.poll_state()
	var error := String(state.get("error", ""))
	if error == "":
		return
	_append_error(error)
	if _status != "finished" and _status != "error":
		_status = "error"


func _wave_id(index: int) -> String:
	var waves: Array = _setup.get("waves", [])
	if index < 0 or index >= waves.size():
		return ""
	if waves[index] is Dictionary:
		return String(waves[index].get("id", ""))
	return ""


func _wave_name(index: int) -> String:
	var waves: Array = _setup.get("waves", [])
	if index < 0 or index >= waves.size():
		return ""
	if waves[index] is Dictionary:
		return String(waves[index].get("name", ""))
	return ""


func _append_error(message: String) -> void:
	if message.is_empty():
		return
	if not _errors.has(message):
		_errors.append(message)


func _copy_errors(source: Array) -> Array[String]:
	var copy: Array[String] = []
	for message in source:
		copy.append(String(message))
	return copy


func _reset_local() -> void:
	_status = "idle"
	_paused = false
	_closed = false
	_accumulator = 0.0
	_displayed = {}
	_displayed_tick = 0
	_last_cumulative = 0
	_completed_wave_ticks = 0
	_wave_scores.clear()
	_wave_index = 0
	_wave_count = 0
	_wave_final = false
	_wave_clear_seen = false
	_score_frozen = false
	_timeout = 0.0
	_total_ticks = 0
	_result = ""
	_reason = ""
	_wait_remaining = 0.0
	_wait_total = 0.0
	_reorg_after = false
	_reorg_midpoint_done = false
	_fade = 0.0
	_underflow_count = 0
	_consumed_frames = 0
	_visual_publications = 0
	_errors.clear()
	_end_frame = {}
