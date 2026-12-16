extends Node
## 预览后台任务。主线程仅交换结果；取消后自留到线程退出，避免关闭预览时阻塞。
const NavigationCache := preload("res://tools/battle_lab/pve_v2/v2_navigation_cache.gd")
const Sim := preload("res://tools/battle_lab/pve_v2/v2_sim.gd")

class Shared extends RefCounted:
	var mutex := Mutex.new()
	var cancelled := false
	var results: Array = []

class Worker extends RefCounted:
	var shared: Shared
	var setup: Dictionary
	func _init(state: Shared, input: Dictionary) -> void:
		shared = state
		setup = input
	func cancelled() -> bool:
		shared.mutex.lock()
		var value := shared.cancelled
		shared.mutex.unlock()
		return value
	func publish(packet: Dictionary) -> void:
		shared.mutex.lock()
		if not shared.cancelled:
			shared.results.append(packet)
		shared.mutex.unlock()
	func run() -> void:
		var navigation := NavigationCache.new()
		for wave_index in setup.get("waves", []).size():
			if cancelled(): return
			var sim = Sim.new()
			sim.set_navigation_cache(navigation)
			var errors: Array = sim.start_wave(setup, wave_index)
			if not errors.is_empty():
				publish({"wave": wave_index, "errors": errors})
				continue
			for unit in sim.snapshot().get("units", []):
				if cancelled(): return
				var id := String(unit.get("id", ""))
				var probe: Dictionary = sim.probe_unit(id)
				publish({"wave": wave_index, "unit": id, "probe": probe})

var _worker: Worker = null
var _shared := Shared.new()
var _thread: Thread = null
var _cancelled := false
var _joined := false

func start(setup: Dictionary) -> Error:
	_worker = Worker.new(_shared, setup.duplicate(true))
	_thread = Thread.new()
	var error := _thread.start(_worker.run)
	if error != OK:
		_thread = null
	return error

func take_results() -> Array:
	_shared.mutex.lock()
	var packets := _shared.results
	_shared.results = []
	_shared.mutex.unlock()
	return packets

func is_done() -> bool:
	return _thread == null or not _thread.is_alive()

func cancel() -> void:
	_shared.mutex.lock()
	_shared.cancelled = true
	_shared.results.clear()
	_shared.mutex.unlock()
	_cancelled = true

func _process(_delta: float) -> void:
	if is_done():
		_join()
		if _cancelled: queue_free()

func _join() -> void:
	if _thread != null and not _joined:
		_thread.wait_to_finish()
		_joined = true

func _exit_tree() -> void:
	cancel()
	_join()
