class_name WorkerService
extends RefCounted
## Managed wrapper over Godot 4's native WorkerThreadPool.
## Supports priority submission, deferred main-thread result delivery, cancellation,
## and guaranteed drain on AppServices.dispose() so zero tasks leak at exit.

const SLOW_TASK_WARN_MS := 250

var _logger: GameLogger
var _pending: Dictionary[int, Dictionary] = {}
var _completed_count := 0
var _submitted_count := 0
var _disposed := false


func _init(logger: GameLogger = null) -> void:
	_logger = logger


func submit(work: Callable, on_done: Callable = Callable(), description := "", high_priority := false) -> int:
	if _disposed or not work.is_valid():
		return -1
	var token := {"cancelled": false, "result": null}
	var task_id := -1
	var logger_ref := _logger
	task_id = WorkerThreadPool.add_task(func() -> void:
		if bool(token["cancelled"]) or _disposed:
			return
		var t0 := Time.get_ticks_msec()
		var value: Variant = work.call()
		var elapsed_ms := Time.get_ticks_msec() - t0
		if logger_ref != null and elapsed_ms >= SLOW_TASK_WARN_MS:
			logger_ref.warn(&"worker", "Slow background task", {
				"description": description if not description.is_empty() else "anonymous",
				"elapsed_ms": elapsed_ms,
			})
		token["result"] = value
		if on_done.is_valid() and not bool(token["cancelled"]) and not _disposed:
			on_done.call_deferred(value)
	, high_priority, description)
	_submitted_count += 1
	_pending[task_id] = {"token": token, "description": description}
	_prune_completed()
	return task_id


func cancel(task_id: int) -> void:
	if _pending.has(task_id):
		var entry: Dictionary = _pending[task_id]
		var token: Dictionary = entry["token"]
		token["cancelled"] = true


## Completed tasks may already have been collected by stats() or submit().
func is_running(task_id: int) -> bool:
	return _pending.has(task_id) and not WorkerThreadPool.is_task_completed(task_id)


func wait(task_id: int) -> Variant:
	if task_id < 0:
		return null
	if _pending.has(task_id):
		WorkerThreadPool.wait_for_task_completion(task_id)
		var entry: Dictionary = _pending[task_id]
		_pending.erase(task_id)
		_completed_count += 1
		var token: Dictionary = entry["token"]
		return token.get("result")
	return null


func _prune_completed() -> void:
	var done_ids: Array[int] = []
	for tid: int in _pending:
		if WorkerThreadPool.is_task_completed(tid):
			done_ids.append(tid)
	for tid: int in done_ids:
		WorkerThreadPool.wait_for_task_completion(tid)
		_pending.erase(tid)
		_completed_count += 1


func pending_count() -> int:
	_prune_completed()
	return _pending.size()


func stats() -> Dictionary:
	_prune_completed()
	return {
		"submitted": _submitted_count,
		"completed": _completed_count,
		"pending": _pending.size(),
		"disposed": _disposed,
	}


func dispose() -> void:
	_disposed = true
	var ids := _pending.keys()
	for tid in ids:
		var entry: Dictionary = _pending[tid]
		var token: Dictionary = entry["token"]
		token["cancelled"] = true
		WorkerThreadPool.wait_for_task_completion(int(tid))
		_completed_count += 1
	_pending.clear()
