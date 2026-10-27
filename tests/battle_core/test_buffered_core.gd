extends SceneTree

# W6 / W3 independent black-box acceptance tests for buffered_sim.gd and
# buffered_playback.gd. Producer/playback are loaded lazily by path so this
# file parses and runs even before W4/W5 land. No scene nodes, no game code.

const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")

const PRODUCER_PATH := "res://scripts/battle_core/point_circle/buffered_sim.gd"
const PLAYBACK_PATH := "res://scripts/battle_core/point_circle/buffered_playback.gd"
const FIX_NORMAL := "res://tests/fixtures/point_circle/fixture_normal.json"
const FIX_BOSS := "res://tests/fixtures/point_circle/fixture_boss.json"
const FIX_STRESS := "res://tests/fixtures/point_circle/stress_7x10_6v10.json"
const FIX_HARDEST := "res://tests/fixtures/point_circle/hardest_8v12.json"

const PRODUCER_METHODS = ["start", "poll_state", "try_pop", "close", "initial_snapshot"]
const PLAYBACK_METHODS = [
	"start", "advance", "set_paused", "set_speed", "set_max_steps_per_advance",
	"step_once", "snapshot", "get_status", "get_result", "get_errors", "get_stats", "close"
]
const STATS_KEYS = [
	"core_step_us_total", "core_step_us_max", "packet_build_us_total",
	"produced_ticks", "queue_high_water", "full_waits", "preprocess_us",
	"ready_us", "diagnostic_delay_us_total"
]

var _out := "user://w3_buffered_core_tests.json"
var _stress := false
var _started_usec := 0
var _deadline_ms := 0
var _checks := 0
var _failures: Array = []
var _open: Array = []
var _fixture_cache: Dictionary = {}
var _producer_script = null
var _playback_script = null
var _deadline_reported := false

func _initialize() -> void:
	_started_usec = Time.get_ticks_usec()
	var deadline_offset_ms := 52000
	for arg in OS.get_cmdline_user_args():
		var eq := arg.find("=")
		if eq < 0:
			continue
		var key := arg.substr(0, eq)
		var value := arg.substr(eq + 1)
		if key == "--out":
			_out = value
		elif key == "--stress":
			_stress = value == "1" or value == "true"
	_deadline_ms = int(_started_usec / 1000) + deadline_offset_ms

	_producer_script = load(PRODUCER_PATH)
	_playback_script = load(PLAYBACK_PATH)
	_check("api.producer.load", _producer_script != null, PRODUCER_PATH)
	_check("api.playback.load", _playback_script != null, PLAYBACK_PATH)

	if _producer_script != null:
		_case_config_defaults()
		_case_invalid_configs()
		_case_short_and_errors()
		_case_isolation_restart()
		_case_determinism_sweep()
		_case_capacity_full_close()
		_case_close_while_busy()
	if _playback_script != null and _producer_script != null:
		_case_playback_determinism()
		_case_playback_short()
		_case_playback_underflow()
		_case_playback_close_loading()

	_cleanup()
	var elapsed_ms := _now_ms() - int(_started_usec / 1000)
	_check("suite.elapsed_under_60s", elapsed_ms < 60000, str(elapsed_ms) + " ms")
	var payload := {
		"suite": "w3_buffered_core_blackbox",
		"ok": _failures.is_empty(),
		"stress": _stress,
		"checks": _checks,
		"passed": _checks - _failures.size(),
		"failures": _failures,
		"elapsed_ms": elapsed_ms
	}
	var f := FileAccess.open(_out, FileAccess.WRITE)
	if f == null:
		push_error("W3 cannot write out file: " + _out)
		quit(2)
		return
	f.store_string(JSON.stringify(payload))
	f.close()
	if _failures.is_empty():
		print("W3_BUFFERED_TESTS_OK checks=", _checks, " elapsed_ms=", elapsed_ms)
		quit(0)
	else:
		print("W3_BUFFERED_TESTS_FAIL checks=", _checks, " failures=", _failures.size(), " elapsed_ms=", elapsed_ms)
		for i in mini(8, _failures.size()):
			print("  FAIL ", _failures[i])
		quit(1)

# ---------------------------------------------------------------------------
# Infrastructure

func _now_ms() -> int:
	return int(Time.get_ticks_usec() / 1000)

func _time_ok() -> bool:
	if _now_ms() < _deadline_ms:
		return true
	if not _deadline_reported:
		_deadline_reported = true
		_check("suite.deadline", false, "global deadline " + str(_deadline_ms - int(_started_usec / 1000)) + " ms")
	return false

func _check(name: String, ok: bool, detail: String = "") -> bool:
	_checks += 1
	if not ok:
		var msg := name
		if detail != "":
			if detail.length() > 400:
				detail = detail.substr(0, 400)
			msg += " | " + detail
		_failures.append(msg)
	return ok

func _close_now(obj) -> void:
	if obj != null and is_instance_valid(obj) and obj.has_method("close"):
		obj.close()
	_open.erase(obj)

func _cleanup() -> void:
	var list := _open.duplicate()
	_open.clear()
	for obj in list:
		if obj != null and is_instance_valid(obj) and obj.has_method("close"):
			obj.close()

func _spawn(script, label: String, methods: Array):
	if script == null:
		return null
	var obj = script.new()
	if obj == null:
		_check("api." + label + ".new", false, "new() returned null")
		return null
	_open.append(obj)
	var missing := ""
	for m in methods:
		if not obj.has_method(String(m)):
			missing += String(m) + " "
	if missing != "":
		_check("api." + label + ".methods", false, "missing " + missing)
		_close_now(obj)
		return null
	return obj

func _spawn_producer(label: String):
	return _spawn(_producer_script, "producer." + label, PRODUCER_METHODS)

func _spawn_playback(label: String):
	return _spawn(_playback_script, "playback." + label, PLAYBACK_METHODS)

func _fixture(path: String) -> Dictionary:
	if _fixture_cache.has(path):
		return _fixture_cache[path]
	var res = Config.load_file(path)
	if not (res is Dictionary):
		_check("fixture." + path.get_file(), false, "load_file returned non-dictionary")
		_fixture_cache[path] = {}
		return {}
	var errs = res.get("errors", [])
	if errs is Array and not errs.is_empty():
		_check("fixture." + path.get_file(), false, str(errs))
		_fixture_cache[path] = {}
		return {}
	var data = res.get("data", {})
	if not (data is Dictionary) or data.is_empty():
		_check("fixture." + path.get_file(), false, "empty data")
		_fixture_cache[path] = {}
		return {}
	_fixture_cache[path] = data
	return data

func _to_errs(raw) -> Array:
	var out: Array = []
	if raw is Array:
		for e in raw:
			out.append(String(e))
	else:
		out.append("did not return Array: " + str(raw))
	return out

func _dict_copy(value) -> Dictionary:
	if not (value is Dictionary):
		return {}
	var d: Dictionary = value
	return d.duplicate(true)

func _array_copy(value) -> Array:
	if not (value is Array):
		return []
	var a: Array = value
	return a.duplicate(true)

func _arr_empty(value) -> bool:
	return value is Array and value.is_empty()

func _tick_of(value) -> int:
	if value is Dictionary:
		return int(value.get("tick", -1))
	return -1

func _dgeti(value, key: String, fallback: int) -> int:
	if value is Dictionary:
		return int(value.get(key, fallback))
	return fallback

func _start_producer(p, data: Dictionary, buffer_opts: Dictionary, options_override: Dictionary = {}) -> Array:
	var opts: Dictionary = _dict_copy(data.get("options", {}))
	for k in options_override:
		opts[k] = options_override[k]
	return _to_errs(p.start(data["map"], data["placements"], data.get("classes", {}), opts, buffer_opts))

func _start_playback(pl, data: Dictionary, buffer_opts: Dictionary, options_override: Dictionary = {}) -> Array:
	var opts: Dictionary = _dict_copy(data.get("options", {}))
	for k in options_override:
		opts[k] = options_override[k]
	return _to_errs(pl.start(data["map"], data["placements"], data.get("classes", {}), opts, buffer_opts))

func _pstate(p) -> Dictionary:
	if p == null or not is_instance_valid(p) or not p.has_method("poll_state"):
		return {}
	var st = p.poll_state()
	if st is Dictionary:
		return st
	return {}

func _is_error_state(st: Dictionary) -> bool:
	return String(st.get("status", "")) == "error"

func _sync_baseline(data: Dictionary, options_override: Dictionary, cap: int) -> Dictionary:
	var opts: Dictionary = _dict_copy(data.get("options", {}))
	for k in options_override:
		opts[k] = options_override[k]
	var sim = Sim.new()
	var errs = sim.start(data["map"], data["placements"], data.get("classes", {}), opts)
	if not (errs is Array) or not errs.is_empty():
		return {"ok": false, "error": str(errs)}
	var initial: Dictionary = sim.snapshot()
	var packets: Array = []
	while sim.get_status() == "running" and packets.size() < cap:
		sim.step()
		var snap: Dictionary = sim.snapshot()
		var events: Array = sim.drain_events()
		packets.append({
			"tick": int(snap.get("tick", -1)),
			"snapshot": snap,
			"events": events,
			"bytes": var_to_bytes([snap, events])
		})
	return {
		"ok": true,
		"initial": initial,
		"initial_bytes": var_to_bytes(initial),
		"packets": packets,
		"status": sim.get_status(),
		"result": sim.get_result()
	}

func _wait_producer_progress(p, timeout_ms: int) -> Dictionary:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var st := _pstate(p)
		var s := String(st.get("status", ""))
		if bool(st.get("ready", false)) or bool(st.get("eof", false)) or s == "error" or s == "stopped" or s == "finished":
			return st
		OS.delay_usec(1000)
	return _pstate(p)

func _wait_producer_eof(p, timeout_ms: int) -> Dictionary:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var st := _pstate(p)
		if bool(st.get("eof", false)) or String(st.get("status", "")) == "error":
			return st
		OS.delay_usec(1000)
	return _pstate(p)

func _wait_error(p, timeout_ms: int) -> Dictionary:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var st := _pstate(p)
		if String(st.get("status", "")) == "error":
			return st
		OS.delay_usec(1000)
	return _pstate(p)

func _wait_queued(p, want: int, timeout_ms: int) -> Dictionary:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var st := _pstate(p)
		if int(st.get("queued_ticks", 0)) >= want or bool(st.get("eof", false)):
			return st
		if String(st.get("status", "")) == "error":
			return st
		OS.delay_usec(1000)
	return _pstate(p)

func _pop_bounded(p, timeout_ms: int) -> Dictionary:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var pkt = p.try_pop()
		if pkt is Dictionary and not pkt.is_empty():
			return pkt
		var st := _pstate(p)
		if bool(st.get("eof", false)) and int(st.get("queued_ticks", 0)) <= 0:
			return {}
		if String(st.get("status", "")) == "error":
			return {}
		OS.delay_usec(1000)
	return {}

func _pop_is_empty_immediate(p) -> bool:
	var pkt = p.try_pop()
	return pkt is Dictionary and pkt.is_empty()

func _check_stats_keys(stats, label: String) -> void:
	if not (stats is Dictionary):
		_check("stats." + label, false, "not a Dictionary")
		return
	var missing := ""
	for k in STATS_KEYS:
		if not stats.has(k):
			missing += String(k) + " "
	_check("stats." + label + ".keys", missing == "", "missing " + missing)

func _check_no_future_state(p, label: String) -> void:
	var st := _pstate(p)
	var bad := ""
	for k in ["result", "final_result", "snapshot", "final_snapshot", "initial_snapshot"]:
		if st.has(k):
			bad += String(k) + " "
	_check("state.no_future." + label, bad == "", bad)

func _check_poll_schema(p, label: String) -> void:
	var st := _pstate(p)
	var ok_types := true
	ok_types = ok_types and typeof(st.get("session_id")) == TYPE_INT
	ok_types = ok_types and String(st.get("status", "")) != ""
	ok_types = ok_types and typeof(st.get("ready")) == TYPE_BOOL
	ok_types = ok_types and typeof(st.get("queued_ticks")) == TYPE_INT
	ok_types = ok_types and typeof(st.get("capacity_ticks")) == TYPE_INT
	ok_types = ok_types and typeof(st.get("prefill_ticks")) == TYPE_INT
	ok_types = ok_types and typeof(st.get("produced_ticks")) == TYPE_INT
	ok_types = ok_types and typeof(st.get("consumed_ticks")) == TYPE_INT
	ok_types = ok_types and typeof(st.get("eof")) == TYPE_BOOL
	ok_types = ok_types and st.get("errors") is Array
	ok_types = ok_types and st.get("stats") is Dictionary
	_check("schema.poll." + label, ok_types, str(st.keys()))
	_check_no_future_state(p, label)
	_check_stats_keys(st.get("stats", {}), label)

func _snap_tick(pl) -> int:
	var sn = pl.snapshot()
	if sn is Dictionary:
		return int(sn.get("tick", -1))
	return -1

func _snap_bytes(pl) -> PackedByteArray:
	var sn = pl.snapshot()
	return var_to_bytes(sn)

# ---------------------------------------------------------------------------
# Producer: configuration

func _case_config_defaults() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var p = _spawn_producer("defaults")
	if p == null:
		return
	var errs := _start_producer(p, data, {})
	if not errs.is_empty():
		_check("defaults.start", false, str(errs))
		_close_now(p)
		return
	_check("defaults.start", true)
	var st := _wait_producer_progress(p, 15000)
	if _is_error_state(st):
		_check("defaults.ready", false, str(st.get("errors", [])))
		_close_now(p)
		return
	_check("defaults.ready", bool(st.get("ready", false)), str(st))
	_check("defaults.prefill", int(st.get("prefill_ticks", -1)) == 60, str(st.get("prefill_ticks")))
	_check("defaults.capacity", int(st.get("capacity_ticks", -1)) == 180, str(st.get("capacity_ticks")))
	_check("defaults.queued_bound", int(st.get("queued_ticks", -1)) <= int(st.get("capacity_ticks", -1)))
	_check("defaults.status", String(st.get("status", "")) == "running", str(st.get("status")))
	_check_poll_schema(p, "defaults")
	var init = p.initial_snapshot()
	if not (init is Dictionary):
		_check("defaults.initial0", false, "initial_snapshot not Dictionary")
		_close_now(p)
		return
	_check("defaults.initial_tick0", int(init.get("tick", -1)) == 0, str(init.get("tick")))
	var pkt := _pop_bounded(p, 5000)
	_check("defaults.first_tick", int(pkt.get("tick", -1)) == 1, str(pkt.get("tick")))
	_check("defaults.first_session", int(pkt.get("session_id", -1)) == int(st.get("session_id", -2)))
	var sn = pkt.get("snapshot", {})
	_check("defaults.first_snapshot_tick", sn is Dictionary and int(sn.get("tick", -1)) == 1)
	_check("defaults.first_events", pkt.get("events") is Array)
	var t0 := _now_ms()
	p.close()
	_check("defaults.close_ms", _now_ms() - t0 < 3000, str(_now_ms() - t0))
	_check("defaults.close_status", String(_pstate(p).get("status", "")) == "stopped")
	_close_now(p)

func _case_invalid_configs() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var p = _spawn_producer("invalid_configs")
	if p == null:
		return
	var cases := [
		{"name": "unknown_key", "opts": {"nope": 1}},
		{"name": "prefill_zero", "opts": {"prefill_ticks": 0}},
		{"name": "prefill_negative", "opts": {"prefill_ticks": -3}},
		{"name": "prefill_float", "opts": {"prefill_ticks": 1.5}},
		{"name": "prefill_string", "opts": {"prefill_ticks": "8"}},
		{"name": "capacity_lt_prefill", "opts": {"prefill_ticks": 30, "capacity_ticks": 20}},
		{"name": "capacity_high", "opts": {"capacity_ticks": 3601}},
		{"name": "delay_high", "opts": {"diagnostic_step_delay_usec": 1000001}},
		{"name": "delay_every_zero", "opts": {"diagnostic_delay_every_ticks": 0}}
	]
	for c in cases:
		if not _time_ok():
			break
		var name := String(c["name"])
		var sid_before := int(_pstate(p).get("session_id", 0))
		var errs := _start_producer(p, data, c["opts"], {})
		_check("cfg." + name + ".rejected", not errs.is_empty(), str(errs))
		var sid_after := int(_pstate(p).get("session_id", 0))
		_check("cfg." + name + ".session_id", sid_after > sid_before, str(sid_before) + "->" + str(sid_after))
		_check("cfg." + name + ".no_frames", _pop_is_empty_immediate(p))
	# Invalid config after a live queue must discard the queue immediately.
	var valid_errs := _start_producer(p, data, {})
	_check("cfg.valid_after_invalid", valid_errs.is_empty(), str(valid_errs))
	if valid_errs.is_empty():
		_wait_producer_progress(p, 15000)
		var pkt := _pop_bounded(p, 5000)
		_check("cfg.valid_first_tick", int(pkt.get("tick", -1)) == 1)
		var sid_live := int(_pstate(p).get("session_id", 0))
		var bad := _start_producer(p, data, {"bogus": true}, {})
		_check("cfg.live_then_bad.rejected", not bad.is_empty())
		_check("cfg.live_then_bad.new_session", int(_pstate(p).get("session_id", 0)) > sid_live)
		_check("cfg.live_then_bad.queue_discarded", _pop_is_empty_immediate(p))
	_close_now(p)

# ---------------------------------------------------------------------------
# Producer: short battle, EOF, async errors

func _case_short_and_errors() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var short_opts := {"timeout": 0.15}
	var baseline := _sync_baseline(data, short_opts, 200)
	if not bool(baseline.get("ok", false)):
		_check("short.baseline", false, str(baseline.get("error", "")))
		return
	var expected: Array = baseline["packets"]
	_check("short.baseline_finished", String(baseline["status"]) == "finished", String(baseline["status"]))
	_check("short.baseline_under_prefill", expected.size() < 60, str(expected.size()))

	var p = _spawn_producer("short")
	if p != null:
		var errs := _start_producer(p, data, {"prefill_ticks": 60, "capacity_ticks": 180}, short_opts)
		if not errs.is_empty():
			_check("short.start", false, str(errs))
		else:
			var st := _wait_producer_eof(p, 15000)
			_check("short.eof", bool(st.get("eof", false)), str(st))
			_check("short.ready", bool(st.get("ready", false)), str(st))
			_check("short.queued_under_prefill", int(st.get("queued_ticks", -1)) < 60, str(st.get("queued_ticks")))
			_check("short.finished", String(st.get("status", "")) == "finished", str(st.get("status")))
			_check("short.produced", int(st.get("produced_ticks", -1)) == expected.size(), str(st.get("produced_ticks")))
			_check_no_future_state(p, "short")
			var init = p.initial_snapshot()
			_check("short.initial0", init is Dictionary and var_to_bytes(init) == baseline["initial_bytes"])
			var consumed := 0
			var mismatch := ""
			var last_snapshot: Dictionary = {}
			while consumed < expected.size() and _time_ok():
				var pkt := _pop_bounded(p, 5000)
				if pkt.is_empty():
					break
				consumed += 1
				var exp: Dictionary = expected[consumed - 1]
				if int(pkt.get("tick", -1)) != int(exp["tick"]):
					mismatch = "tick " + str(pkt.get("tick")) + " expected " + str(exp["tick"])
				else:
					var got := var_to_bytes([pkt.get("snapshot", {}), pkt.get("events", [])])
					if got != exp["bytes"]:
						mismatch = "bytes differ at tick " + str(exp["tick"])
				var sn = pkt.get("snapshot", {})
				if sn is Dictionary:
					last_snapshot = sn
				if mismatch != "":
					break
			_check("short.packets", consumed == expected.size() and mismatch == "", mismatch if mismatch != "" else str(consumed))
			_check("short.final_status", String(last_snapshot.get("status", "")) == "finished", str(last_snapshot.get("status")))
			_check("short.final_result", String(last_snapshot.get("result", "")) == String(baseline["result"]), str(last_snapshot.get("result")))
			var st2 := _wait_producer_eof(p, 5000)
			_check("short.eof_after_consume", bool(st2.get("eof", false)))
			_check("short.queued_empty", int(st2.get("queued_ticks", -1)) == 0, str(st2.get("queued_ticks")))
			_check("short.no_extra", _pop_is_empty_immediate(p))
		_close_now(p)

	# Async invalid battle input must not expose stale frames from a live session.
	var p2 = _spawn_producer("async_error")
	if p2 == null:
		return
	var ok_errs := _start_producer(p2, data, {}, {})
	if not ok_errs.is_empty():
		_check("err.valid_start", false, str(ok_errs))
		_close_now(p2)
		return
	_wait_producer_progress(p2, 15000)
	var first := _pop_bounded(p2, 5000)
	_check("err.stale_before", int(first.get("tick", -1)) == 1, str(first.get("tick")))
	var sid_before := int(_pstate(p2).get("session_id", 0))
	var bad_errs := _start_producer(p2, data, {}, {"timeout": 0.0})
	_check("err.async_start_immediate_ok", bad_errs.is_empty(), str(bad_errs))
	var bad_state := _wait_error(p2, 15000)
	_check("err.invalid_battle_status", String(bad_state.get("status", "")) == "error", str(bad_state.get("status")))
	var err_list = bad_state.get("errors", [])
	_check("err.invalid_battle_errors", err_list is Array and not err_list.is_empty(), str(err_list))
	_check("err.invalid_battle_ready", not bool(bad_state.get("ready", false)))
	_check("err.invalid_battle_queued", int(bad_state.get("queued_ticks", -1)) == 0, str(bad_state.get("queued_ticks")))
	_check("err.invalid_battle_no_stale", _pop_is_empty_immediate(p2))
	_check("err.invalid_battle_session_id", int(bad_state.get("session_id", 0)) > sid_before)
	var restart_errs := _start_producer(p2, data, {"prefill_ticks": 10, "capacity_ticks": 30}, {})
	_check("err.restart_after_error", restart_errs.is_empty(), str(restart_errs))
	if restart_errs.is_empty():
		var rst := _wait_producer_progress(p2, 15000)
		_check("err.restart_ready", bool(rst.get("ready", false)), str(rst))
		var pkt2 := _pop_bounded(p2, 5000)
		_check("err.restart_first_tick", int(pkt2.get("tick", -1)) == 1, str(pkt2.get("tick")))
		_check("err.restart_new_session", int(rst.get("session_id", 0)) > int(bad_state.get("session_id", 0)))
	_close_now(p2)

# ---------------------------------------------------------------------------
# Producer: input isolation, initial copy, packet retention, restart

func _case_isolation_restart() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var target := 60
	var baseline := _sync_baseline(data, {}, target)
	if not bool(baseline.get("ok", false)):
		_check("iso.baseline", false, str(baseline.get("error", "")))
		return
	var expected: Array = baseline["packets"]
	if expected.size() < 30:
		_check("iso.baseline_ticks", false, str(expected.size()))
		return
	target = mini(target, expected.size())
	var p = _spawn_producer("isolation")
	if p == null:
		return
	var map_c: Dictionary = _dict_copy(data["map"])
	var placements_c: Array = _array_copy(data["placements"])
	var classes_c: Dictionary = _dict_copy(data.get("classes", {}))
	var options_c: Dictionary = _dict_copy(data.get("options", {}))
	var raw = p.start(map_c, placements_c, classes_c, options_c, {"prefill_ticks": 30, "capacity_ticks": 60})
	var errs := _to_errs(raw)
	if not errs.is_empty():
		_check("iso.start", false, str(errs))
		_close_now(p)
		return
	_check("iso.start", true)
	# Caller-owned inputs are mutated right after start; producer must have duplicated them.
	map_c.clear()
	placements_c.clear()
	classes_c.clear()
	options_c.clear()
	var st := _wait_producer_progress(p, 15000)
	if _is_error_state(st):
		_check("iso.ready", false, str(st.get("errors", [])))
		_close_now(p)
		return
	_check("iso.ready", bool(st.get("ready", false)))
	var init_a = p.initial_snapshot()
	var init_copy_ok := init_a is Dictionary
	if init_copy_ok:
		init_a["tick"] = -99
		init_a["units"] = []
		var init_b = p.initial_snapshot()
		init_copy_ok = init_b is Dictionary and var_to_bytes(init_b) == baseline["initial_bytes"]
	_check("iso.initial_deep_copy", init_copy_ok)
	var consumed := 0
	var mismatch := ""
	var held_bytes := PackedByteArray()
	var held_snap = null
	var held_events = null
	while consumed < target and _time_ok():
		var pkt := _pop_bounded(p, 5000)
		if pkt.is_empty():
			break
		consumed += 1
		if consumed == 1:
			held_snap = pkt.get("snapshot", {})
			held_events = pkt.get("events", [])
			held_bytes = var_to_bytes([held_snap, held_events])
		var exp: Dictionary = expected[consumed - 1]
		if int(pkt.get("tick", -1)) != int(exp["tick"]):
			mismatch = "tick " + str(pkt.get("tick")) + " expected " + str(exp["tick"])
		elif var_to_bytes([pkt.get("snapshot", {}), pkt.get("events", [])]) != exp["bytes"]:
			mismatch = "bytes differ at tick " + str(exp["tick"])
		if mismatch != "":
			break
	_check("iso.packets_after_input_mutation", consumed == target and mismatch == "", mismatch if mismatch != "" else str(consumed))
	_check("iso.packet_retention", held_snap != null and var_to_bytes([held_snap, held_events]) == held_bytes)
	_check("iso.consumed_stat", int(_pstate(p).get("consumed_ticks", -1)) == consumed, str(_pstate(p).get("consumed_ticks")))
	var t0 := _now_ms()
	p.close()
	_check("iso.close_ms", _now_ms() - t0 < 3000, str(_now_ms() - t0))
	# Restart: fresh worker, incremented session, same seed produces same packets.
	var sid_old := int(_pstate(p).get("session_id", 0))
	var restart_errs := _start_producer(p, data, {"prefill_ticks": 20, "capacity_ticks": 120}, {})
	_check("iso.restart_errors", restart_errs.is_empty(), str(restart_errs))
	var st2 := _pstate(p)
	_check("iso.restart_session_id", int(st2.get("session_id", 0)) > sid_old, str(sid_old) + "->" + str(st2.get("session_id", 0)))
	if restart_errs.is_empty():
		_wait_producer_progress(p, 15000)
		var again := 0
		var mismatch2 := ""
		while again < mini(30, expected.size()) and _time_ok():
			var pkt2 := _pop_bounded(p, 5000)
			if pkt2.is_empty():
				break
			again += 1
			var exp2: Dictionary = expected[again - 1]
			if int(pkt2.get("tick", -1)) != int(exp2["tick"]):
				mismatch2 = "tick " + str(pkt2.get("tick"))
			elif var_to_bytes([pkt2.get("snapshot", {}), pkt2.get("events", [])]) != exp2["bytes"]:
				mismatch2 = "bytes differ at tick " + str(exp2["tick"])
			if mismatch2 != "":
				break
		_check("iso.restart_same_seed", again == mini(30, expected.size()) and mismatch2 == "", mismatch2 if mismatch2 != "" else str(again))
	_close_now(p)

	# Diagnostic delay must not change packet bytes.
	var diag_opts := {"diagnostic_step_delay_usec": 2000, "diagnostic_delay_every_ticks": 3}
	var dp = _spawn_producer("diag")
	if dp == null:
		return
	var diag_errs := _start_producer(dp, data, diag_opts, {})
	_check("diag.start", diag_errs.is_empty(), str(diag_errs))
	if diag_errs.is_empty():
		_wait_producer_progress(dp, 15000)
		var diag_count := 0
		var diag_mismatch := ""
		while diag_count < target and _time_ok():
			var pkt3 := _pop_bounded(dp, 15000)
			if pkt3.is_empty():
				break
			diag_count += 1
			var exp3: Dictionary = expected[diag_count - 1]
			if int(pkt3.get("tick", -1)) != int(exp3["tick"]):
				diag_mismatch = "tick " + str(pkt3.get("tick"))
			elif var_to_bytes([pkt3.get("snapshot", {}), pkt3.get("events", [])]) != exp3["bytes"]:
				diag_mismatch = "bytes differ at tick " + str(exp3["tick"])
			if diag_mismatch != "":
				break
		_check("diag.packets_equal", diag_count == target and diag_mismatch == "", diag_mismatch if diag_mismatch != "" else str(diag_count))
		var dst := _pstate(dp)
		var dstats = dst.get("stats", {})
		_check("diag.usec_total", dstats is Dictionary and _dgeti(dstats, "diagnostic_delay_us_total", 0) > 0, str(_dgeti(dstats, "diagnostic_delay_us_total", 0)))
	_close_now(dp)

# ---------------------------------------------------------------------------
# Producer: determinism sweep against sequential Sim

func _case_determinism_sweep() -> void:
	if not _time_ok():
		return
	var hardest_cap := 600 if _stress else 120
	var specs := [
		{"label": "normal", "path": FIX_NORMAL, "cap": 180},
		{"label": "boss", "path": FIX_BOSS, "cap": 180},
		{"label": "stress7x10", "path": FIX_STRESS, "cap": 180},
		{"label": "hardest", "path": FIX_HARDEST, "cap": hardest_cap}
	]
	for spec in specs:
		if not _time_ok():
			return
		_case_producer_determinism(String(spec["label"]), String(spec["path"]), int(spec["cap"]), {})

func _case_producer_determinism(label: String, path: String, cap: int, buffer_opts: Dictionary) -> void:
	var data := _fixture(path)
	if data.is_empty():
		return
	var baseline := _sync_baseline(data, {}, cap)
	if not bool(baseline.get("ok", false)):
		_check("det.baseline." + label, false, str(baseline.get("error", "")))
		return
	var expected: Array = baseline["packets"]
	_check("det.baseline." + label, not expected.is_empty(), str(expected.size()))
	var p = _spawn_producer(label)
	if p == null:
		return
	var errs := _start_producer(p, data, buffer_opts, {})
	if not errs.is_empty():
		_check("det.start." + label, false, str(errs))
		_close_now(p)
		return
	_check("det.start." + label, true)
	var st := _wait_producer_progress(p, 20000)
	if _is_error_state(st):
		_check("det.ready." + label, false, str(st.get("errors", [])))
		_close_now(p)
		return
	_check("det.ready." + label, bool(st.get("ready", false)) or bool(st.get("eof", false)), str(st.get("status")))
	var init = p.initial_snapshot()
	_check("det.initial0." + label, init is Dictionary and var_to_bytes(init) == baseline["initial_bytes"], "tick=" + str(_tick_of(init)))
	var session_id := int(st.get("session_id", 0))
	var consumed := 0
	var mismatch := ""
	var schema_ok := true
	while consumed < expected.size() and _time_ok():
		var pkt := _pop_bounded(p, 15000)
		if pkt.is_empty():
			break
		consumed += 1
		if consumed == 1:
			schema_ok = pkt.has("session_id") and pkt.has("tick") and pkt.has("snapshot") and pkt.has("events")
			schema_ok = schema_ok and int(pkt.get("session_id", -1)) == session_id and int(pkt.get("tick", -1)) == 1
		var exp: Dictionary = expected[consumed - 1]
		if int(pkt.get("tick", -1)) != int(exp["tick"]):
			mismatch = "tick " + str(pkt.get("tick")) + " expected " + str(exp["tick"])
		else:
			var got := var_to_bytes([pkt.get("snapshot", {}), pkt.get("events", [])])
			if got != exp["bytes"]:
				mismatch = "bytes differ at tick " + str(exp["tick"])
		if mismatch != "":
			break
	_check("det.packets." + label, mismatch == "" and consumed == expected.size(), mismatch if mismatch != "" else "consumed " + str(consumed) + "/" + str(expected.size()))
	_check("det.packet_schema." + label, schema_ok)
	var st2 := _pstate(p)
	_check("det.consumed_ticks." + label, int(st2.get("consumed_ticks", -1)) == consumed, str(st2.get("consumed_ticks")))
	_check_no_future_state(p, label)
	if String(baseline["status"]) == "finished" and consumed == expected.size():
		var eof_st := _wait_producer_eof(p, 10000)
		_check("det.eof." + label, bool(eof_st.get("eof", false)))
		_check("det.produced." + label, int(eof_st.get("produced_ticks", -1)) == expected.size(), str(eof_st.get("produced_ticks")))
		_check("det.finished." + label, String(eof_st.get("status", "")) == "finished", str(eof_st.get("status")))
		_check("det.no_extra." + label, _pop_is_empty_immediate(p))
	else:
		_check("det.producer_ahead." + label, int(st2.get("produced_ticks", 0)) >= consumed, str(st2.get("produced_ticks")))
	_close_now(p)

# ---------------------------------------------------------------------------
# Producer: bounded full queue, hot pause/resume, close while full

func _case_capacity_full_close() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var p = _spawn_producer("capacity")
	if p == null:
		return
	var buf := {
		"prefill_ticks": 8,
		"capacity_ticks": 16,
		"diagnostic_step_delay_usec": 3000,
		"diagnostic_delay_every_ticks": 1
	}
	var errs := _start_producer(p, data, buf, {"timeout": 30.0})
	if not errs.is_empty():
		_check("cap.start", false, str(errs))
		_close_now(p)
		return
	var st := _wait_queued(p, 16, 15000)
	_check("cap.full_queued", int(st.get("queued_ticks", -1)) == 16, str(st.get("queued_ticks")))
	_check("cap.queued_bound", int(st.get("queued_ticks", -1)) <= 16)
	var wait_end := _now_ms() + 3000
	while _now_ms() < wait_end and _time_ok():
		st = _pstate(p)
		var stats0 = st.get("stats", {})
		if stats0 is Dictionary and int(stats0.get("full_waits", 0)) >= 1:
			break
		OS.delay_usec(1000)
	var stats = st.get("stats", {})
	_check("cap.full_waits", stats is Dictionary and _dgeti(stats, "full_waits", -1) >= 1, str(_dgeti(stats, "full_waits", -1)))
	_check("cap.high_water", stats is Dictionary and _dgeti(stats, "queue_high_water", -1) <= 16 and _dgeti(stats, "queue_high_water", -1) >= 8, str(_dgeti(stats, "queue_high_water", -1)))
	var q1 := int(st.get("queued_ticks", -1))
	OS.delay_usec(10000)
	var q2 := int(_pstate(p).get("queued_ticks", -1))
	_check("cap.sleeps_when_full", q2 == q1, str(q1) + "->" + str(q2))
	var pop_ok := true
	for i in 4:
		var pkt := _pop_bounded(p, 5000)
		if int(pkt.get("tick", -1)) != i + 1:
			pop_ok = false
	_check("cap.pop_order", pop_ok)
	var resumed := _wait_queued(p, maxi(1, q1 - 4 + 1), 5000)
	_check("cap.resumes_after_consume", int(resumed.get("queued_ticks", 0)) > q1 - 4, str(q1) + "->" + str(resumed.get("queued_ticks")))
	_wait_queued(p, 16, 5000)
	var t0 := _now_ms()
	p.close()
	var close_ms := _now_ms() - t0
	_check("cap.close_while_full_ms", close_ms < 3000, str(close_ms) + " ms")
	_check("cap.close_status", String(_pstate(p).get("status", "")) == "stopped")
	_check("cap.close_no_frames", _pop_is_empty_immediate(p))
	p.close()
	_close_now(p)

# ---------------------------------------------------------------------------
# Producer: close while loading/computing, repeat close, restart ids

func _case_close_while_busy() -> void:
	if not _time_ok():
		return
	var normal := _fixture(FIX_NORMAL)
	var hardest := _fixture(FIX_HARDEST)
	if normal.is_empty() or hardest.is_empty():
		return
	var p = _spawn_producer("busy")
	if p == null:
		return
	var t0 := _now_ms()
	p.close()
	_check("busy.fresh_close_ms", _now_ms() - t0 < 3000, str(_now_ms() - t0))
	_check("busy.fresh_close_status", String(_pstate(p).get("status", "")) == "stopped")
	p.close()
	for i in 2:
		if not _time_ok():
			break
		var sid_before := int(_pstate(p).get("session_id", 0))
		var errs := _start_producer(p, hardest, {"prefill_ticks": 30, "capacity_ticks": 60}, {})
		if not errs.is_empty():
			_check("busy.loading_start_" + str(i), false, str(errs))
			break
		var sid_after := int(_pstate(p).get("session_id", 0))
		_check("busy.session_id_" + str(i), sid_after > sid_before, str(sid_before) + "->" + str(sid_after))
		t0 = _now_ms()
		p.close()
		var ms := _now_ms() - t0
		_check("busy.close_loading_" + str(i) + "_ms", ms < 3000, str(ms) + " ms")
		_check("busy.close_loading_" + str(i) + "_status", String(_pstate(p).get("status", "")) == "stopped")
		_check("busy.close_loading_" + str(i) + "_frames", _pop_is_empty_immediate(p))
	var errs2 := _start_producer(p, normal, {"prefill_ticks": 30, "capacity_ticks": 60, "diagnostic_step_delay_usec": 10000, "diagnostic_delay_every_ticks": 1}, {})
	if errs2.is_empty():
		_wait_queued(p, 1, 15000)
		t0 = _now_ms()
		p.close()
		var ms2 := _now_ms() - t0
		_check("busy.close_compute_ms", ms2 < 3000, str(ms2) + " ms")
		_check("busy.close_compute_status", String(_pstate(p).get("status", "")) == "stopped")
		_check("busy.close_compute_frames", _pop_is_empty_immediate(p))
	else:
		_check("busy.compute_start", false, str(errs2))
	_close_now(p)

# ---------------------------------------------------------------------------
# Playback helpers

func _pb_first_ready(pl, timeout_ms: int) -> bool:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var s := String(pl.get_status())
		if s == "error" or s == "stopped":
			return false
		if s != "loading" and s != "idle":
			return true
		pl.advance(0.0)
		OS.delay_usec(1000)
	return false

func _pb_wait_playing(pl, timeout_ms: int) -> bool:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		var s := String(pl.get_status())
		if s == "playing" or s == "finished":
			return true
		if s == "error" or s == "stopped":
			return false
		pl.advance(0.0)
		OS.delay_usec(1000)
	return false

func _pb_queued(pl) -> int:
	var st = pl.get_stats()
	if st is Dictionary:
		var prod = st.get("producer", {})
		if prod is Dictionary:
			return int(prod.get("queued_ticks", -1))
	return -1

func _pb_wait_queued(pl, want: int, timeout_ms: int) -> bool:
	var end := _now_ms() + timeout_ms
	while _now_ms() < end and _time_ok():
		if _pb_queued(pl) >= want:
			return true
		OS.delay_usec(1000)
	return _pb_queued(pl) >= want

func _pb_collect_compare(pl, baseline: Dictionary, target: int) -> Dictionary:
	var expected: Array = baseline["packets"]
	var count := 0
	var detail := ""
	var leak := ""
	var end := _now_ms() + 25000
	while count < target and _now_ms() < end and _time_ok():
		if String(pl.get_status()) != "finished" and String(pl.get_result()) != "":
			leak = "result visible before finished at tick " + str(_snap_tick(pl))
		var batch = pl.advance(Sim.STEP)
		if batch is Array and not batch.is_empty():
			for pkt in batch:
				if count >= target:
					break
				var exp: Dictionary = expected[count]
				count += 1
				if int(pkt.get("tick", -1)) != int(exp["tick"]):
					detail = "tick " + str(pkt.get("tick")) + " expected " + str(exp["tick"])
				elif var_to_bytes([pkt.get("snapshot", {}), pkt.get("events", [])]) != exp["bytes"]:
					detail = "bytes differ at tick " + str(exp["tick"])
				if detail != "":
					break
		else:
			var s := String(pl.get_status())
			if s == "finished":
				break
			if s == "error" or s == "stopped":
				detail = "playback status " + s
				break
			if s == "buffering" or s == "loading":
				pl.advance(0.0)
			OS.delay_usec(1000)
		if detail != "":
			break
	return {"count": count, "detail": detail, "leak": leak}

func _check_playback_stats(pl, label: String) -> void:
	var st = pl.get_stats()
	if not (st is Dictionary):
		_check("pb.stats." + label, false, "get_stats not Dictionary")
		return
	var missing := ""
	for k in ["producer", "displayed_tick", "underflow_count", "budget_limited_calls", "consumed_ticks"]:
		if not st.has(k):
			missing += String(k) + " "
	_check("pb.stats." + label + ".keys", missing == "", "missing " + missing)
	var prod = st.get("producer", {})
	if prod is Dictionary:
		var bad := ""
		for k in ["result", "snapshot", "final_snapshot"]:
			if prod.has(k):
				bad += String(k) + " "
		_check("pb.stats." + label + ".no_future", bad == "", bad)

# ---------------------------------------------------------------------------
# Playback: determinism, speed, invalid input, budget, pause, close

func _case_playback_determinism() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var baseline := _sync_baseline(data, {}, 200)
	if not bool(baseline.get("ok", false)):
		_check("pbdet.baseline", false, str(baseline.get("error", "")))
		return
	var expected: Array = baseline["packets"]
	if expected.size() < 80:
		_check("pbdet.baseline_ticks", false, str(expected.size()))
		return
	var pl = _spawn_playback("determinism")
	if pl == null:
		return
	var errs := _start_playback(pl, data, {"prefill_ticks": 20, "capacity_ticks": 120}, {})
	if not errs.is_empty():
		_check("pbdet.start", false, str(errs))
		_close_now(pl)
		return
	_check("pbdet.start", true)
	_check("pbdet.first_ready", _pb_first_ready(pl, 15000), String(pl.get_status()))
	_check("pbdet.playing", String(pl.get_status()) == "playing", String(pl.get_status()))
	var init = pl.snapshot()
	_check("pbdet.initial0", init is Dictionary and var_to_bytes(init) == baseline["initial_bytes"], str(_snap_tick(pl)))
	_check("pbdet.result_hidden_initially", String(pl.get_result()) == "")
	var err_list = pl.get_errors()
	_check("pbdet.errors_empty", err_list is Array and err_list.is_empty(), str(err_list))
	_check_playback_stats(pl, "determinism")

	var target := mini(60, expected.size())
	var res := _pb_collect_compare(pl, baseline, target)
	_check("pbdet.packets", int(res["count"]) == target and String(res["detail"]) == "", str(res["count"]) + " " + String(res["detail"]))
	_check("pbdet.result_hidden", String(res["leak"]) == "", String(res["leak"]))

	# speed 2 consumes exactly two packets for one Sim.STEP of wall debt.
	_pb_wait_queued(pl, 4, 5000)
	var tick_before := _snap_tick(pl)
	_check("pb.speed.set2", pl.set_speed(2.0) == true)
	var batch = pl.advance(Sim.STEP)
	_check("pb.speed2.count", batch is Array and batch.size() == 2, str(batch.size()) if batch is Array else "not Array")
	if batch is Array and batch.size() == 2:
		for j in 2:
			var pkt = batch[j]
			var exp_index := tick_before + j
			if exp_index < 0 or exp_index >= expected.size():
				_check("pb.speed2.index_" + str(j), false, str(exp_index))
				continue
			var exp: Dictionary = expected[exp_index]
			_check("pb.speed2.tick_" + str(j), int(pkt.get("tick", -1)) == int(exp["tick"]), str(pkt.get("tick")))
			_check("pb.speed2.bytes_" + str(j), var_to_bytes([pkt.get("snapshot", {}), pkt.get("events", [])]) == exp["bytes"])
	_check("pb.speed.zero", pl.set_speed(0.0) == false)
	_check("pb.speed.negative", pl.set_speed(-1.0) == false)
	_check("pb.speed.inf", pl.set_speed(INF) == false)
	_check("pb.speed.set1", pl.set_speed(1.0) == true)
	var one = pl.advance(Sim.STEP)
	_check("pb.speed1.count", one is Array and one.size() == 1, str(one.size()) if one is Array else "not Array")
	_check("pb.speed1.tick", one is Array and one.size() == 1 and int(one[0].get("tick", -1)) == tick_before + 3)

	# invalid deltas must not display or consume anything.
	var snap_before := _snap_bytes(pl)
	_check("pb.delta.negative_empty", _arr_empty(pl.advance(-Sim.STEP)))
	_check("pb.delta.inf_empty", _arr_empty(pl.advance(INF)))
	_check("pb.delta.nan_empty", _arr_empty(pl.advance(NAN)))
	_check("pb.delta.no_change", _snap_bytes(pl) == snap_before)

	# max_steps_per_advance bounds a huge debt and discards the excess.
	_pb_wait_queued(pl, 16, 5000)
	_check("pb.budget.set2", pl.set_max_steps_per_advance(2) == true)
	var budget_before := _dgeti(pl.get_stats(), "budget_limited_calls", -1)
	var limited = pl.advance(10.0)
	_check("pb.budget.two", limited is Array and limited.size() == 2, str(limited.size()) if limited is Array else "not Array")
	var budget_after := _dgeti(pl.get_stats(), "budget_limited_calls", -1)
	_check("pb.budget.counted", budget_after > budget_before, str(budget_before) + "->" + str(budget_after))
	var after_limit = pl.advance(Sim.STEP)
	_check("pb.budget.no_catchup", after_limit is Array and after_limit.size() == 1, str(after_limit.size()) if after_limit is Array else "not Array")
	_check("pb.maxsteps.zero", pl.set_max_steps_per_advance(0) == false)
	_check("pb.maxsteps.high", pl.set_max_steps_per_advance(241) == false)
	_check("pb.maxsteps.one", pl.set_max_steps_per_advance(1) == true)
	_check("pb.maxsteps.max", pl.set_max_steps_per_advance(240) == true)
	_check("pb.maxsteps.default", pl.set_max_steps_per_advance(8) == true)

	# pause freezes advance, step_once is the only paused consumer.
	_pb_wait_queued(pl, 20, 5000)
	var t_pause := _snap_tick(pl)
	pl.set_paused(true)
	_check("pb.pause.status", String(pl.get_status()) == "paused", String(pl.get_status()))
	_check("pb.pause.advance_empty", _arr_empty(pl.advance(1.0)))
	_check("pb.pause.tick_frozen", _snap_tick(pl) == t_pause)
	var s1 = pl.step_once()
	_check("pb.pause.step1", s1 is Dictionary and not s1.is_empty() and int(s1.get("tick", -1)) == t_pause + 1, str(s1.get("tick", -1)))
	var s2 = pl.step_once()
	_check("pb.pause.step2", s2 is Dictionary and not s2.is_empty() and int(s2.get("tick", -1)) == t_pause + 2, str(s2.get("tick", -1)))
	pl.set_paused(false)
	_check("pb.unpause.status", String(pl.get_status()) == "playing", String(pl.get_status()))
	var s3 = pl.step_once()
	_check("pb.playing.step_once_empty", s3 is Dictionary and s3.is_empty(), str(s3))
	var after_unpause = pl.advance(Sim.STEP)
	_check("pb.unpause.advance", after_unpause is Array and after_unpause.size() == 1, str(after_unpause.size()) if after_unpause is Array else "not Array")
	_check("pb.unpause.tick", after_unpause is Array and after_unpause.size() == 1 and int(after_unpause[0].get("tick", -1)) == t_pause + 3)

	var t0 := _now_ms()
	_start_playback(pl, data, {"bogus": true}, {})
	_check("pb.close.had_error", not pl.get_errors().is_empty())
	pl.close()
	_check("pb.close.errors_empty", pl.get_errors().is_empty())
	var close_ms := _now_ms() - t0
	_check("pb.close_ms", close_ms < 3000, str(close_ms) + " ms")
	_check("pb.close.status", String(pl.get_status()) == "stopped", String(pl.get_status()))
	_check("pb.close.advance_empty", _arr_empty(pl.advance(Sim.STEP)))
	_check("pb.close.result_empty", String(pl.get_result()) == "")
	pl.close()
	_close_now(pl)

# ---------------------------------------------------------------------------
# Playback: short battle (<prefill), EOF result hiding

func _case_playback_short() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var short_opts := {"timeout": 0.15}
	var baseline := _sync_baseline(data, short_opts, 200)
	if not bool(baseline.get("ok", false)):
		_check("pbshort.baseline", false, str(baseline.get("error", "")))
		return
	var expected: Array = baseline["packets"]
	_check("pbshort.baseline_finished", String(baseline["status"]) == "finished", String(baseline["status"]))
	if expected.is_empty():
		_check("pbshort.baseline_ticks", false, "no baseline packets")
		return
	var pl = _spawn_playback("short")
	if pl == null:
		return
	var errs := _start_playback(pl, data, {"prefill_ticks": 60, "capacity_ticks": 180}, short_opts)
	if not errs.is_empty():
		_check("pbshort.start", false, str(errs))
		_close_now(pl)
		return
	_check("pbshort.start", true)
	_check("pbshort.ready", _pb_first_ready(pl, 15000), String(pl.get_status()))
	_check("pbshort.playing", String(pl.get_status()) == "playing", String(pl.get_status()))
	var init = pl.snapshot()
	_check("pbshort.initial0", init is Dictionary and var_to_bytes(init) == baseline["initial_bytes"], str(_snap_tick(pl)))
	_check("pbshort.result_hidden_before", String(pl.get_result()) == "")
	var stats0 = pl.get_stats()
	var stats_ok := stats0 is Dictionary
	var prod0 = {}
	if stats_ok:
		prod0 = stats0.get("producer", {})
	_check("pbshort.eof_under_prefill", prod0 is Dictionary and bool(prod0.get("eof", false)) and int(prod0.get("queued_ticks", 999)) < 60, str(prod0.get("queued_ticks")))
	_check("pbshort.underflow_zero", stats_ok and _dgeti(stats0, "underflow_count", -1) == 0, str(_dgeti(stats0, "underflow_count", -1)))

	var collected := 0
	var mismatch := ""
	var leak := ""
	var last_snapshot: Dictionary = {}
	var end := _now_ms() + 15000
	while _now_ms() < end and _time_ok():
		var status := String(pl.get_status())
		if status == "finished":
			break
		if status == "error" or status == "stopped":
			mismatch = "status " + status
			break
		if String(pl.get_result()) != "":
			leak = "result visible at tick " + str(_snap_tick(pl))
		var batch = pl.advance(Sim.STEP)
		if batch is Array and not batch.is_empty():
			for pkt in batch:
				if collected >= expected.size():
					break
				var exp: Dictionary = expected[collected]
				collected += 1
				if int(pkt.get("tick", -1)) != int(exp["tick"]):
					mismatch = "tick " + str(pkt.get("tick")) + " expected " + str(exp["tick"])
				elif var_to_bytes([pkt.get("snapshot", {}), pkt.get("events", [])]) != exp["bytes"]:
					mismatch = "bytes differ at tick " + str(exp["tick"])
				var sn = pkt.get("snapshot", {})
				if sn is Dictionary:
					last_snapshot = sn
				if mismatch != "":
					break
		else:
			if status == "buffering" or status == "loading":
				pl.advance(0.0)
			OS.delay_usec(1000)
		if mismatch != "":
			break
	_check("pbshort.packets", collected == expected.size() and mismatch == "", mismatch if mismatch != "" else str(collected))
	_check("pbshort.result_hidden", leak == "", leak)
	_check("pbshort.finished", String(pl.get_status()) == "finished", String(pl.get_status()))
	_check("pbshort.result_after_finished", String(pl.get_result()) == String(baseline["result"]), String(pl.get_result()))
	_check("pbshort.snapshot_finished", String(last_snapshot.get("status", "")) == "finished")
	_check("pbshort.snapshot_tick", _snap_tick(pl) == expected.size(), str(_snap_tick(pl)))
	_check("pbshort.no_extra", _arr_empty(pl.advance(Sim.STEP)))
	_check("pbshort.result_stable", String(pl.get_result()) == String(baseline["result"]))
	_close_now(pl)

# ---------------------------------------------------------------------------
# Playback: underflow / refill / no catchup, one count per episode

func _case_playback_underflow() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_NORMAL)
	if data.is_empty():
		return
	var pl = _spawn_playback("underflow")
	if pl == null:
		return
	var buf := {
		"prefill_ticks": 20,
		"capacity_ticks": 60,
		"diagnostic_step_delay_usec": 4000,
		"diagnostic_delay_every_ticks": 1
	}
	var errs := _start_playback(pl, data, buf, {"timeout": 30.0})
	if not errs.is_empty():
		_check("pbu.start", false, str(errs))
		_close_now(pl)
		return
	_check("pbu.start", true)
	_check("pbu.ready", _pb_first_ready(pl, 15000), String(pl.get_status()))
	var stats0 = pl.get_stats()
	_check("pbu.initial_not_underflow", stats0 is Dictionary and _dgeti(stats0, "underflow_count", -1) == 0, str(_dgeti(stats0, "underflow_count", -1)))
	var before := 0
	var status := ""
	var end := _now_ms() + 15000
	while _now_ms() < end and _time_ok():
		var batch = pl.advance(Sim.STEP)
		if batch is Array and not batch.is_empty():
			before += batch.size()
			continue
		status = String(pl.get_status())
		if status == "buffering" or status == "finished" or status == "error" or status == "stopped":
			break
		pl.advance(0.0)
		OS.delay_usec(1000)
	_check("pbu.entered_buffering", status == "buffering", status + " after " + str(before))
	if status != "buffering":
		_close_now(pl)
		return
	var under0 := _dgeti(pl.get_stats(), "underflow_count", -1)
	_check("pbu.one_count", under0 == 1, str(under0))
	var frozen_tick := _snap_tick(pl)
	var frozen_bytes := _snap_bytes(pl)
	var big = pl.advance(1.0)
	_check("pbu.buffering_empty", big is Array and big.is_empty(), str(big.size()) if big is Array else "not Array")
	_check("pbu.frozen_tick", _snap_tick(pl) == frozen_tick, str(frozen_tick) + "->" + str(_snap_tick(pl)))
	_check("pbu.frozen_snapshot", _snap_bytes(pl) == frozen_bytes)
	_check("pbu.one_count_after_empty", _dgeti(pl.get_stats(), "underflow_count", -1) == 1, str(_dgeti(pl.get_stats(), "underflow_count", -1)))
	_check("pbu.refill_ready", _pb_wait_playing(pl, 15000), String(pl.get_status()))
	_check("pbu.refill_status", String(pl.get_status()) == "playing", String(pl.get_status()))
	_check("pbu.refill_tick_still_frozen", _snap_tick(pl) == frozen_tick)
	var resumed = pl.advance(Sim.STEP)
	_check("pbu.resume_one", resumed is Array and resumed.size() == 1, str(resumed.size()) if resumed is Array else "not Array")
	_check("pbu.resume_tick", resumed is Array and resumed.size() == 1 and int(resumed[0].get("tick", -1)) == frozen_tick + 1, str(resumed[0].get("tick", -1)) if resumed is Array and not resumed.is_empty() else "empty")
	var tail := 0
	var tail_end := _now_ms() + 10000
	while tail < 10 and _now_ms() < tail_end and _time_ok():
		var batch2 = pl.advance(Sim.STEP)
		if batch2 is Array and not batch2.is_empty():
			for pkt in batch2:
				tail += 1
				_check("pbu.tail_tick_" + str(tail), int(pkt.get("tick", -1)) == frozen_tick + 1 + tail, str(pkt.get("tick")))
		else:
			var tail_status := String(pl.get_status())
			if tail_status == "finished" or tail_status == "error" or tail_status == "stopped":
				break
			pl.advance(0.0)
			OS.delay_usec(1000)
	_check("pbu.underflow_stays_one", _dgeti(pl.get_stats(), "underflow_count", -1) == 1, str(_dgeti(pl.get_stats(), "underflow_count", -1)))
	_close_now(pl)

# ---------------------------------------------------------------------------
# Playback: close while loading

func _case_playback_close_loading() -> void:
	if not _time_ok():
		return
	var data := _fixture(FIX_BOSS)
	if data.is_empty():
		return
	var pl = _spawn_playback("close_loading")
	if pl == null:
		return
	var errs := _start_playback(pl, data, {}, {})
	if not errs.is_empty():
		_check("pbclose.start", false, str(errs))
		_close_now(pl)
		return
	var t0 := _now_ms()
	pl.close()
	var ms := _now_ms() - t0
	_check("pbclose.ms", ms < 3000, str(ms) + " ms")
	_check("pbclose.status", String(pl.get_status()) == "stopped", String(pl.get_status()))
	_check("pbclose.advance_empty", _arr_empty(pl.advance(Sim.STEP)))
	_check("pbclose.result_empty", String(pl.get_result()) == "")
	pl.close()
	_close_now(pl)
