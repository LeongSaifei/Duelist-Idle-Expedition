extends RefCounted

## Buffered producer for PvE: one background Thread owns exactly one PveSim.
## Copied from scripts/battle_core/point_circle/buffered_sim.gd; only the worker
## start call changed to PveSim.start_level(level, ...) - queue/prefill contract
## (60 prefill / 180 ring) is unchanged.
##
## It owns exactly one PveSim plus its terrain/RNG/route cache.
## The main thread owns only this controller object. No scene tree, assets,
## graphics or signals are touched here.
##
## Guarantees (see docs/battle/BATTLE_CORE_BUFFERING.md):
##   * Packets tick 1..N are published exactly once, in order, as detached sim
##     snapshots plus drained events. There is no tick-0 packet; snapshot0 is
##     exposed separately through initial_snapshot().
##   * PveSim.start_level/step/snapshot/drain_events run only on the worker thread and
##     never while the queue mutex is held.
##   * The queue is a fixed-size ring; a full queue parks the worker on a
##     Semaphore instead of busy-waiting, and wakes are posted only when the
##     worker flagged that it is waiting (no token accumulation / lost wakeups).
##   * poll_state() never exposes the future result or the final snapshot.
##   * close() requests cancellation, wakes the worker and joins the thread; it
##     is idempotent and never kills a thread in the middle of a step.
##
## Diagnostics: diagnostic_step_delay_usec / diagnostic_delay_every_ticks add a
## worker-side delay outside the mutex after the step and before publishing.
## Defaults are zero, so production runs have no injected delay.

const DEFAULT_PREFILL_TICKS := 60
const DEFAULT_CAPACITY_TICKS := 180
const MAX_CAPACITY_TICKS := 3600
const MAX_DIAGNOSTIC_DELAY_USEC := 1000000

const ALLOWED_BUFFER_KEYS := [
    "prefill_ticks",
    "capacity_ticks",
    "diagnostic_step_delay_usec",
    "diagnostic_delay_every_ticks",
]


## Shared queue/state fields are protected by mutex; immutable configuration
## is set before Thread.start and never modified while the worker runs.
class Shared:
    var mutex := Mutex.new()
    var sem := Semaphore.new()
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
        "core_step_us_total": 0,
        "core_step_us_max": 0,
        "packet_build_us_total": 0,
        "produced_ticks": 0,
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


## The worker keeps its own Sim. The Thread callable binds to this object and
## never to the controller, so no reference cycle can keep the controller alive.
class Worker:
    const SIM_SCRIPT := preload("res://tools/battle_lab/pve/pve_sim.gd")

    var _shared
    var _level: Dictionary
    var _placements: Array
    var _definitions: Dictionary
    var _options: Dictionary

    func _init(shared, level: Dictionary, placements: Array, definitions: Dictionary, options: Dictionary) -> void:
        _shared = shared
        _level = level
        _placements = placements
        _definitions = definitions
        _options = options

    func run() -> void:
        var shared = _shared
        shared.mutex.lock()
        var cancelled: bool = bool(shared.cancel)
        shared.mutex.unlock()
        if cancelled:
            return

        var preprocess_start := Time.get_ticks_usec()
        var sim = SIM_SCRIPT.new()
        var start_errors: Array = sim.start_level(_level, _placements, _definitions, _options)
        var preprocess_us := Time.get_ticks_usec() - preprocess_start

        var snapshot0: Dictionary = {}
        if start_errors.is_empty():
            snapshot0 = sim.snapshot()
        shared.mutex.lock()
        shared.stats["preprocess_us"] = preprocess_us
        if not start_errors.is_empty():
            if bool(shared.cancel):
                shared.status = "stopped"
            else:
                shared.status = "error"
                shared.eof = true
                shared.errors = _copy_errors(start_errors)
            shared.mutex.unlock()
            return
        shared.initial = snapshot0
        if bool(shared.cancel):
            shared.status = "stopped"
            shared.mutex.unlock()
            return
        shared.mutex.unlock()

        var produced := 0
        var core_step_us_total := 0
        var core_step_us_max := 0
        var packet_build_us_total := 0
        var diagnostic_delay_us_total := 0
        var finished := false

        while true:
            shared.mutex.lock()
            while shared.count >= shared.capacity and not bool(shared.cancel):
                shared.waiting = true
                shared.stats["full_waits"] = int(shared.stats["full_waits"]) + 1
                shared.mutex.unlock()
                shared.sem.wait()
                shared.mutex.lock()
                shared.waiting = false
            cancelled = bool(shared.cancel)
            shared.mutex.unlock()
            if cancelled:
                break

            var step_start := Time.get_ticks_usec()
            sim.step()
            var step_us := Time.get_ticks_usec() - step_start
            core_step_us_total += step_us
            if step_us > core_step_us_max:
                core_step_us_max = step_us

            var build_start := Time.get_ticks_usec()
            var snapshot: Dictionary = sim.snapshot()
            var events: Array = sim.drain_events()
            packet_build_us_total += Time.get_ticks_usec() - build_start

            var packet_tick := int(snapshot.get("tick", 0))
            finished = sim.get_status() != "running"
            produced += 1

            var delay_usec := int(shared.delay_usec)
            var delay_every := int(shared.delay_every)
            if delay_usec > 0 and delay_every > 0 and produced % delay_every == 0:
                var delay_start := Time.get_ticks_usec()
                var delay_completed := _diagnostic_delay(delay_usec)
                diagnostic_delay_us_total += Time.get_ticks_usec() - delay_start
                if not delay_completed:
                    break

            shared.mutex.lock()
            if bool(shared.cancel):
                shared.mutex.unlock()
                break

            var slot: int = (shared.head + shared.count) % shared.capacity
            shared.queue[slot] = {
                "session_id": int(shared.session_id),
                "tick": packet_tick,
                "snapshot": snapshot,
                "events": events,
            }
            shared.count += 1
            shared.produced += 1
            if shared.count > int(shared.stats["queue_high_water"]):
                shared.stats["queue_high_water"] = shared.count
            if not bool(shared.ready) and shared.count >= shared.prefill:
                shared.ready = true
            if finished:
                # EOF latches readiness even when the battle is shorter than
                # the prefill, so a short battle can always be consumed.
                shared.eof = true
                shared.ready = true
            if bool(shared.ready) and int(shared.stats["ready_us"]) == 0:
                shared.stats["ready_us"] = Time.get_ticks_usec() - int(shared.start_us)
            if finished:
                shared.status = "finished"
            elif bool(shared.ready):
                shared.status = "running"
            else:
                shared.status = "loading"
            shared.stats["produced_ticks"] = shared.produced
            shared.stats["core_step_us_total"] = core_step_us_total
            shared.stats["core_step_us_max"] = core_step_us_max
            shared.stats["packet_build_us_total"] = packet_build_us_total
            shared.stats["diagnostic_delay_us_total"] = diagnostic_delay_us_total
            shared.mutex.unlock()

            if finished:
                break

        shared.mutex.lock()
        shared.stats["produced_ticks"] = shared.produced
        shared.stats["core_step_us_total"] = core_step_us_total
        shared.stats["core_step_us_max"] = core_step_us_max
        shared.stats["packet_build_us_total"] = packet_build_us_total
        shared.stats["diagnostic_delay_us_total"] = diagnostic_delay_us_total
        if not bool(shared.cancel) and bool(shared.eof):
            shared.status = "finished"
        shared.mutex.unlock()

    ## Delay outside the mutex, in short chunks so close() stays responsive.
    ## Returns false when cancellation was observed during the delay.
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
        var cancelled: bool = bool(_shared.cancel)
        _shared.mutex.unlock()
        return not cancelled

    func _copy_errors(source: Array) -> Array[String]:
        var copy: Array[String] = []
        for message in source:
            copy.append(String(message))
        return copy


var _session_id := 0
var _idle_status := "idle"
var _shared = null
var _worker = null
var _thread: Thread = null


## Start a PvE level. Always closes the previous job, discards the old queue and
## increments session_id - even when the new start is rejected. Returns immediate
## configuration/thread-start errors; battle-input (level/roster) errors arrive
## asynchronously through poll_state(). The worker calls PveSim.start_level().
func start(level: Dictionary, placements: Array, definitions: Dictionary = {}, options: Dictionary = {}, buffer_options: Dictionary = {}) -> Array[String]:
    var request_us := Time.get_ticks_usec()
    _session_id += 1
    _shutdown(false)

    var errors: Array[String] = []
    var config := _parse_buffer_options(buffer_options, errors)

    var shared := Shared.new()
    shared.session_id = _session_id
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
        shared.errors = _copy_errors(errors)
        return errors

    var worker := Worker.new(shared, level.duplicate(true), placements.duplicate(true), definitions.duplicate(true), options.duplicate(true))
    var thread := Thread.new()
    var start_code := thread.start(Callable(worker, "run"))
    if start_code != OK:
        var message := "failed to start producer thread (error %d)" % int(start_code)
        var failure: Array[String] = [message]
        shared.status = "error"
        shared.eof = true
        shared.errors = _copy_errors(failure)
        _worker = null
        _thread = null
        return failure

    _worker = worker
    _thread = thread
    return []


## Detached scalar snapshot of producer state. Never contains the result or the
## final snapshot. Main thread only.
func poll_state() -> Dictionary:
    if _shared == null:
        return {
            "session_id": _session_id,
            "status": _idle_status,
            "ready": false,
            "queued_ticks": 0,
            "capacity_ticks": 0,
            "prefill_ticks": 0,
            "produced_ticks": 0,
            "consumed_ticks": 0,
            "eof": false,
            "errors": _copy_errors([]),
            "stats": _empty_stats(),
        }
    var shared = _shared
    shared.mutex.lock()
    var state := {
        "session_id": int(shared.session_id),
        "status": String(shared.status),
        "ready": bool(shared.ready),
        "queued_ticks": int(shared.count),
        "capacity_ticks": int(shared.capacity),
        "prefill_ticks": int(shared.prefill),
        "produced_ticks": int(shared.produced),
        "consumed_ticks": int(shared.consumed),
        "eof": bool(shared.eof),
        "errors": _copy_errors(shared.errors),
        "stats": shared.stats.duplicate(true),
    }
    shared.mutex.unlock()
    return state


## Non-blocking pop of the next packet (small mutex only). Returns {} until the
## prefill is latched (or EOF) and whenever the ring is empty. The caller owns
## the returned packet.
func try_pop() -> Dictionary:
    if _shared == null:
        return {}
    var shared = _shared
    shared.mutex.lock()
    if not bool(shared.ready) or shared.count <= 0:
        shared.mutex.unlock()
        return {}
    var packet: Dictionary = shared.queue[shared.head]
    shared.queue[shared.head] = null
    shared.head = (shared.head + 1) % shared.capacity
    shared.count -= 1
    shared.consumed += 1
    if bool(shared.waiting):
        shared.waiting = false
        shared.sem.post()
    shared.mutex.unlock()
    return packet


## Detached deep copy of the initial (tick 0) snapshot. {} before the worker has
## started the sim and after close().
func initial_snapshot() -> Dictionary:
    if _shared == null:
        return {}
    var shared = _shared
    shared.mutex.lock()
    var snapshot0: Dictionary = shared.initial.duplicate(true)
    shared.mutex.unlock()
    return snapshot0


## Stop the producer: request cancellation, wake a sleeping worker, join the
## started thread, clear the queue/initial state and latch status "stopped".
## Idempotent; works while loading, computing, blocked or finished.
func close() -> void:
    _shutdown(true)
    _idle_status = "stopped"


func _notification(what: int) -> void:
    if what != NOTIFICATION_PREDELETE:
        return
    # At refcount zero Godot cannot dispatch another instance GDScript method
    # on this controller. Keep the fallback inline; the thread owns Worker,
    # never this object. Explicit close() is still the normal lifecycle.
    var thread: Thread = _thread
    var shared = _shared
    if thread != null:
        if shared != null:
            shared.mutex.lock()
            shared.cancel = true
            if bool(shared.waiting):
                shared.waiting = false
                shared.sem.post()
            shared.mutex.unlock()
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
                shared.sem.post()
            shared.mutex.unlock()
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
            errors.append("unknown buffer option: %s" % String(key))

    if raw.has("prefill_ticks"):
        var prefill = raw["prefill_ticks"]
        if typeof(prefill) != TYPE_INT:
            errors.append("prefill_ticks must be an int in 1..%d" % MAX_CAPACITY_TICKS)
        elif int(prefill) < 1 or int(prefill) > MAX_CAPACITY_TICKS:
            errors.append("prefill_ticks must be an int in 1..%d" % MAX_CAPACITY_TICKS)
        else:
            config["prefill_ticks"] = int(prefill)

    if raw.has("capacity_ticks"):
        var capacity = raw["capacity_ticks"]
        if typeof(capacity) != TYPE_INT:
            errors.append("capacity_ticks must be an int in prefill..%d" % MAX_CAPACITY_TICKS)
        elif int(capacity) < int(config["prefill_ticks"]):
            errors.append("capacity_ticks must be >= prefill_ticks")
        elif int(capacity) > MAX_CAPACITY_TICKS:
            errors.append("capacity_ticks must be an int in prefill..%d" % MAX_CAPACITY_TICKS)
        else:
            config["capacity_ticks"] = int(capacity)
    if int(config["capacity_ticks"]) < int(config["prefill_ticks"]):
        if not raw.has("capacity_ticks"):
            errors.append("default capacity_ticks must be >= prefill_ticks; set a larger capacity explicitly")
        config["capacity_ticks"] = int(config["prefill_ticks"])

    if raw.has("diagnostic_step_delay_usec"):
        var delay = raw["diagnostic_step_delay_usec"]
        if typeof(delay) != TYPE_INT:
            errors.append("diagnostic_step_delay_usec must be an int in 0..%d" % MAX_DIAGNOSTIC_DELAY_USEC)
        elif int(delay) < 0 or int(delay) > MAX_DIAGNOSTIC_DELAY_USEC:
            errors.append("diagnostic_step_delay_usec must be an int in 0..%d" % MAX_DIAGNOSTIC_DELAY_USEC)
        else:
            config["diagnostic_step_delay_usec"] = int(delay)

    if raw.has("diagnostic_delay_every_ticks"):
        var every = raw["diagnostic_delay_every_ticks"]
        if typeof(every) != TYPE_INT:
            errors.append("diagnostic_delay_every_ticks must be an int >= 1")
        elif int(every) < 1:
            errors.append("diagnostic_delay_every_ticks must be an int >= 1")
        else:
            config["diagnostic_delay_every_ticks"] = int(every)

    return config


func _empty_stats() -> Dictionary:
    return {
        "core_step_us_total": 0,
        "core_step_us_max": 0,
        "packet_build_us_total": 0,
        "produced_ticks": 0,
        "queue_high_water": 0,
        "full_waits": 0,
        "preprocess_us": 0,
        "ready_us": 0,
        "diagnostic_delay_us_total": 0,
    }


func _copy_errors(source: Array) -> Array[String]:
    var copy: Array[String] = []
    for message in source:
        copy.append(String(message))
    return copy
