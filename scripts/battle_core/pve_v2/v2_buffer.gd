extends RefCounted
## PvE v2 后台有限缓冲（API.md §3）。
##
## 一个 v2_run 完全归后台生产者线程所有：主线程只通过 poll_state()/try_pop()/
## initial_snapshot()/diagnostics() 与之交互，绝不直接触碰 run 对象。
##
## 与旧 tools/battle_lab/pve/buffered_sim.gd 的线程/预填/环形队列模式一致：
##   * start() 预填到 prefill 帧（或整关提前结束）后才返回；
##   * 队列是固定容量环形队列，写满时生产者阻塞在 Semaphore 上（不忙等）；
##   * 帧按产生顺序恰好发布一次，消费端 try_pop() 一次取一帧；
##   * close() 置取消标志、唤醒生产者、join 线程，幂等；析构兜底同样 join；
##   * close() 之后生产者不会再访问 run。
## 暂停不会通知本文件：生产者始终运行，只受容量限制（暂停只让消费端停手）。

const RUN_SCRIPT := preload("res://scripts/battle_core/pve_v2/v2_run.gd")

const DEFAULT_PREFILL_TICKS := 60
const DEFAULT_CAPACITY_TICKS := 180
const MAX_CAPACITY_TICKS := 3600
const MAX_DIAGNOSTIC_DELAY_USEC := 1000000
const MAX_BATCH_FRAMES := 32

const ALLOWED_BUFFER_KEYS := [
	"prefill_ticks",
	"capacity_ticks",
	"diagnostic_step_delay_usec",
	"diagnostic_delay_every_ticks",
]


## 线程共享状态：所有可变字段只在 mutex 内读写。
class Shared:
	var mutex := Mutex.new()
	## 队列有空位时唤醒生产者；消费端只在生产者确实在等待时 post。
	var space_sem := Semaphore.new()
	## 预填/错误/结束就绪时唤醒 start()。
	var ready_sem := Semaphore.new()
	var compact_playback := false
	var capacity := 1
	var prefill := 1
	var session_id := 0
	var start_us := 0
	var queue: Array = []
	var head := 0
	var count := 0
	var status := "idle"
	var ready := false
	var eof := false
	var produced := 0
	var consumed := 0
	var errors: Array[String] = []
	var stats: Dictionary = {
		"pump_calls": 0,
		"produced_frames": 0,
		"queue_high_water": 0,
		"full_waits": 0,
		"preprocess_us": 0,
		"ready_us": 0,
		"diagnostic_delay_us_total": 0,
	}
	var initial: Dictionary = {}
	var cancel := false
	var waiting := false
	var delay_usec := 0
	var delay_every := 1


## 后台生产者：自己 new 一个 v2_run 并只调用 pump()。
## Thread 的 Callable 绑定到 Worker 而不是控制器，避免引用环。
class Worker:
	var _shared
	var _setup: Dictionary
	var _options: Dictionary

	func _init(shared: Shared, setup: Dictionary, options: Dictionary) -> void:
		_shared = shared
		_setup = setup
		_options = options

	func run() -> void:
		var shared = _shared
		shared.mutex.lock()
		var cancelled: bool = bool(shared.cancel)
		shared.mutex.unlock()
		if cancelled:
			return

		var preprocess_start := Time.get_ticks_usec()
		var run_object = RUN_SCRIPT.new()
		run_object.compact_playback = shared.compact_playback
		var begin_errors: Array = run_object.begin(_setup, _options)
		var preprocess_us := Time.get_ticks_usec() - preprocess_start

		shared.mutex.lock()
		shared.stats["preprocess_us"] = preprocess_us
		if not begin_errors.is_empty():
			if bool(shared.cancel):
				shared.status = "stopped"
			else:
				shared.status = "error"
				shared.eof = true
				shared.ready = true
				shared.errors = _copy_errors(begin_errors)
			shared.mutex.unlock()
			if bool(shared.ready):
				shared.ready_sem.post()
			return
		var initial: Dictionary = {}
		if run_object.has_method("initial_snapshot"):
			var raw_initial = run_object.call("initial_snapshot")
			if raw_initial is Dictionary:
				initial = (raw_initial as Dictionary).duplicate(true)
		shared.initial = initial
		shared.mutex.unlock()

		var pump_calls := 0
		while true:
			shared.mutex.lock()
			while shared.count >= shared.capacity and not bool(shared.cancel):
				shared.waiting = true
				shared.stats["full_waits"] = int(shared.stats["full_waits"]) + 1
				shared.mutex.unlock()
				shared.space_sem.wait()
				shared.mutex.lock()
				shared.waiting = false
			cancelled = bool(shared.cancel)
			var free_slots: int = shared.capacity - shared.count
			shared.mutex.unlock()
			if cancelled:
				break

			var batch: int = mini(maxi(1, free_slots), MAX_BATCH_FRAMES)
			var frames: Array = []
			var finished: bool = run_object.pump(batch, frames)
			pump_calls += 1
			shared.mutex.lock()
			shared.stats["pump_calls"] = pump_calls
			shared.mutex.unlock()

			if frames.is_empty() and not finished:
				# v2_run 既没产出帧也没结束：按实现违约处理，绝不忙等空转。
				shared.mutex.lock()
				shared.status = "error"
				shared.eof = true
				shared.ready = true
				shared.errors = ["v2_run.pump() 未产生帧且未结束（实现违约）"]
				shared.mutex.unlock()
				shared.ready_sem.post()
				return

			var delay_usec := int(shared.delay_usec)
			var delay_every := int(shared.delay_every)
			if delay_usec > 0 and delay_every > 0 and pump_calls % delay_every == 0:
				var delay_start := Time.get_ticks_usec()
				var delay_completed := _diagnostic_delay(delay_usec)
				shared.mutex.lock()
				shared.stats["diagnostic_delay_us_total"] = int(shared.stats["diagnostic_delay_us_total"]) + (Time.get_ticks_usec() - delay_start)
				shared.mutex.unlock()
				if not delay_completed:
					break

			shared.mutex.lock()
			if bool(shared.cancel):
				shared.mutex.unlock()
				break
			var published := 0
			for frame in frames:
				if shared.count >= shared.capacity:
					break
				var slot: int = (shared.head + shared.count) % shared.capacity
				# 独立快照和 drain_events 已隔离的事件随帧移交，解锁后生产者不再访问。
				shared.queue[slot] = frame
				shared.count += 1
				published += 1
			if shared.initial.is_empty() and shared.produced == 0 and published > 0 and not frames.is_empty():
				# v2_run 每波第一帧是不消耗战斗 tick 的 tick0 开波帧；用它作为
				# tick0 初始画面（v2_run 本身不提供 initial_snapshot() 访问器）。
				var first_frame = frames[0]
				if first_frame is Dictionary:
					var first_snapshot = (first_frame as Dictionary).get("snapshot", null)
					if first_snapshot is Dictionary:
						shared.initial = (first_snapshot as Dictionary).duplicate(true)
			shared.produced += published
			shared.stats["produced_frames"] = shared.produced
			if shared.count > int(shared.stats["queue_high_water"]):
				shared.stats["queue_high_water"] = shared.count
			var latched := false
			if not bool(shared.ready) and (shared.count >= shared.prefill or finished):
				shared.ready = true
				latched = true
			if finished:
				shared.eof = true
				if not bool(shared.ready):
					shared.ready = true
					latched = true
				shared.status = "finished"
			elif bool(shared.ready):
				shared.status = "running"
			if latched and int(shared.stats["ready_us"]) == 0:
				shared.stats["ready_us"] = Time.get_ticks_usec() - int(shared.start_us)
			shared.mutex.unlock()
			if latched:
				shared.ready_sem.post()
			if finished:
				break

		shared.mutex.lock()
		shared.stats["produced_frames"] = shared.produced
		if not bool(shared.cancel) and bool(shared.eof):
			shared.status = "finished"
		shared.mutex.unlock()

	## 延时在 mutex 之外分段执行，close() 能及时取消。返回 false 表示已取消。
	func _diagnostic_delay(delay_usec: int) -> bool:
		var remaining := delay_usec
		while remaining > 0:
			_shared.mutex.lock()
			var cancelled: bool = bool(_shared.cancel)
			_shared.mutex.unlock()
			if cancelled:
				return false
			var chunk: int = mini(remaining, 2000)
			OS.delay_usec(chunk)
			remaining -= chunk
		_shared.mutex.lock()
		var cancelled_end: bool = bool(_shared.cancel)
		_shared.mutex.unlock()
		return not cancelled_end

	func _copy_errors(source: Array) -> Array[String]:
		var copy: Array[String] = []
		for message in source:
			copy.append(String(message))
		return copy


var compact_playback := false
var _session_id := 0
var _idle_status := "idle"
var _shared = null
var _worker = null
var _thread: Thread = null
var _closed := false


## 配置一次后台生产（不启动线程）。配置错误立即返回并锁存；线程错误走
## poll_state()/get_errors()。setup 直接透传给 v2_run.begin()。
func begin(setup: Dictionary, options: Dictionary = {}, buffer_options: Dictionary = {}) -> Array[String]:
	var request_us := Time.get_ticks_usec()
	_session_id += 1
	_shutdown(false)
	_closed = false

	var errors: Array[String] = []
	var config := _parse_buffer_options(buffer_options, errors)

	var shared := Shared.new()
	shared.session_id = _session_id
	shared.compact_playback = compact_playback
	shared.capacity = maxi(1, int(config["capacity_ticks"]))
	shared.prefill = maxi(1, int(config["prefill_ticks"]))
	shared.delay_usec = int(config["diagnostic_step_delay_usec"])
	shared.delay_every = int(config["diagnostic_delay_every_ticks"])
	shared.start_us = request_us
	shared.status = "loading"
	shared.queue.resize(shared.capacity)
	_shared = shared

	if not errors.is_empty():
		shared.status = "error"
		shared.eof = true
		shared.ready = true
		shared.errors = _copy_errors(errors)
		return errors

	_worker = Worker.new(shared, setup.duplicate(true), options.duplicate(true))
	return []


## 启动生产者线程并等待预填完成（prefill 帧或整关提前结束/错误）。幂等。
func start() -> void:
	if _thread != null:
		return
	var shared = _shared
	if shared == null:
		return
	var worker = _worker
	if worker == null:
		return
	shared.mutex.lock()
	var blocked: bool = String(shared.status) == "error" or bool(shared.cancel)
	shared.mutex.unlock()
	if blocked:
		return

	var thread := preload("res://scripts/battle_core/point_circle/buffered_sim.gd").new_producer_thread()
	var start_code := thread.start(Callable(worker, "run"))
	if start_code != OK:
		var message := "无法启动后台生产线程（错误码 %d）" % int(start_code)
		shared.mutex.lock()
		shared.status = "error"
		shared.eof = true
		shared.ready = true
		shared.errors = [message]
		shared.mutex.unlock()
		_worker = null
		return
	_thread = thread

	while true:
		shared.mutex.lock()
		var is_ready: bool = bool(shared.ready)
		var is_failed: bool = String(shared.status) == "error"
		var is_cancelled: bool = bool(shared.cancel)
		shared.mutex.unlock()
		if is_ready or is_failed or is_cancelled:
			break
		shared.ready_sem.wait()


## 生产者状态标量快照（不含下一帧内容）。
func poll_state() -> Dictionary:
	if _shared == null:
		return {
			"session_id": _session_id,
			"status": _idle_status,
			"produced": 0,
			"consumed": 0,
			"buffered": 0,
			"capacity": 0,
			"prefill": 0,
			"producer_done": false,
			"error": "",
			"errors": _copy_errors([]),
		}
	var shared = _shared
	shared.mutex.lock()
	var state := {
		"session_id": int(shared.session_id),
		"status": String(shared.status),
		"produced": int(shared.produced),
		"consumed": int(shared.consumed),
		"buffered": int(shared.count),
		"capacity": int(shared.capacity),
		"prefill": int(shared.prefill),
		"producer_done": bool(shared.eof),
		"error": String(shared.errors[0]) if not shared.errors.is_empty() else "",
		"errors": _copy_errors(shared.errors),
	}
	shared.mutex.unlock()
	return state


## 非阻塞取下一帧；未就绪或队列为空返回 {}。返回的帧归调用方所有。
func try_pop() -> Dictionary:
	if _shared == null:
		return {}
	var shared = _shared
	shared.mutex.lock()
	if not bool(shared.ready) or shared.count <= 0:
		shared.mutex.unlock()
		return {}
	var frame: Dictionary = shared.queue[shared.head]
	shared.queue[shared.head] = null
	shared.head = (shared.head + 1) % shared.capacity
	shared.count -= 1
	shared.consumed += 1
	if bool(shared.waiting):
		shared.waiting = false
		shared.space_sem.post()
	shared.mutex.unlock()
	return frame


## 已锁存的开波 tick 0 快照深拷贝；由初始接口或生产者首个 wave_start 帧提供。
func initial_snapshot() -> Dictionary:
	if _shared == null:
		return {}
	var shared = _shared
	shared.mutex.lock()
	var snapshot0: Dictionary = shared.initial.duplicate(true)
	shared.mutex.unlock()
	return snapshot0


func get_errors() -> Array[String]:
	if _shared == null:
		return _copy_errors([])
	var shared = _shared
	shared.mutex.lock()
	var copied := _copy_errors(shared.errors)
	shared.mutex.unlock()
	return copied


func diagnostics() -> Dictionary:
	var state := poll_state()
	var shared = _shared
	var stats: Dictionary = {}
	if shared != null:
		shared.mutex.lock()
		stats = shared.stats.duplicate(true)
		shared.mutex.unlock()
	return {
		"state": state,
		"errors": get_errors(),
		"stats": stats,
		"closed": _closed,
		"has_thread": _thread != null,
	}


## 关闭生产者：置取消、唤醒、join 线程、清空队列。幂等；可在任意状态调用。
func close() -> void:
	_shutdown(true)
	_idle_status = "stopped"
	_closed = true


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	# refcount 归零时不再派发实例方法：这里内联兜底，线程只持有 Worker。
	var thread: Thread = _thread
	var shared = _shared
	if thread != null:
		if shared != null:
			shared.mutex.lock()
			shared.cancel = true
			if bool(shared.waiting):
				shared.waiting = false
				shared.space_sem.post()
			shared.mutex.unlock()
			shared.ready_sem.post()
		thread.wait_to_finish()
		_thread = null
		_worker = null


func _shutdown(keep_state: bool) -> void:
	var thread: Thread = _thread
	var shared = _shared
	if thread != null:
		if shared != null:
			shared.mutex.lock()
			shared.cancel = true
			if bool(shared.waiting):
				shared.waiting = false
				shared.space_sem.post()
			shared.mutex.unlock()
			shared.ready_sem.post()
		thread.wait_to_finish()
		_thread = null
	if shared != null:
		shared.mutex.lock()
		shared.cancel = true
		shared.waiting = false
		for index in shared.queue.size():
			shared.queue[index] = null
		shared.head = 0
		shared.count = 0
		shared.ready = false
		shared.eof = false
		shared.initial = {}
		shared.errors.clear()
		shared.status = "stopped"
		shared.mutex.unlock()
	_worker = null
	if not keep_state:
		_shared = null


func _parse_buffer_options(raw: Dictionary, errors: Array[String]) -> Dictionary:
	var config := {
		"prefill_ticks": DEFAULT_PREFILL_TICKS,
		"capacity_ticks": DEFAULT_CAPACITY_TICKS,
		"diagnostic_step_delay_usec": 0,
		"diagnostic_delay_every_ticks": 1,
	}
	for key in raw.keys():
		if not ALLOWED_BUFFER_KEYS.has(String(key)):
			errors.append("未知的 buffer 选项：%s" % String(key))

	if raw.has("prefill_ticks"):
		var prefill = raw["prefill_ticks"]
		if typeof(prefill) != TYPE_INT:
			errors.append("prefill_ticks 必须是 1..%d 的整数" % MAX_CAPACITY_TICKS)
		elif int(prefill) < 1 or int(prefill) > MAX_CAPACITY_TICKS:
			errors.append("prefill_ticks 必须是 1..%d 的整数" % MAX_CAPACITY_TICKS)
		else:
			config["prefill_ticks"] = int(prefill)

	if raw.has("capacity_ticks"):
		var capacity = raw["capacity_ticks"]
		if typeof(capacity) != TYPE_INT:
			errors.append("capacity_ticks 必须是 prefill..%d 的整数" % MAX_CAPACITY_TICKS)
		elif int(capacity) < int(config["prefill_ticks"]):
			errors.append("capacity_ticks 必须不小于 prefill_ticks")
		elif int(capacity) > MAX_CAPACITY_TICKS:
			errors.append("capacity_ticks 必须是 prefill..%d 的整数" % MAX_CAPACITY_TICKS)
		else:
			config["capacity_ticks"] = int(capacity)
	if int(config["capacity_ticks"]) < int(config["prefill_ticks"]):
		if not raw.has("capacity_ticks"):
			errors.append("默认 capacity_ticks 小于 prefill_ticks，请显式给出更大的容量")
		config["capacity_ticks"] = int(config["prefill_ticks"])

	if raw.has("diagnostic_step_delay_usec"):
		var delay = raw["diagnostic_step_delay_usec"]
		if typeof(delay) != TYPE_INT:
			errors.append("diagnostic_step_delay_usec 必须是 0..%d 的整数" % MAX_DIAGNOSTIC_DELAY_USEC)
		elif int(delay) < 0 or int(delay) > MAX_DIAGNOSTIC_DELAY_USEC:
			errors.append("diagnostic_step_delay_usec 必须是 0..%d 的整数" % MAX_DIAGNOSTIC_DELAY_USEC)
		else:
			config["diagnostic_step_delay_usec"] = int(delay)

	if raw.has("diagnostic_delay_every_ticks"):
		var every = raw["diagnostic_delay_every_ticks"]
		if typeof(every) != TYPE_INT:
			errors.append("diagnostic_delay_every_ticks 必须是 >= 1 的整数")
		elif int(every) < 1:
			errors.append("diagnostic_delay_every_ticks 必须是 >= 1 的整数")
		else:
			config["diagnostic_delay_every_ticks"] = int(every)

	return config


func _copy_errors(source: Array) -> Array[String]:
	var copy: Array[String] = []
	for message in source:
		copy.append(String(message))
	return copy
