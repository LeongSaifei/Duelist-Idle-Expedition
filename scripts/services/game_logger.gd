class_name GameLogger
extends RefCounted
## Structured leveled diagnostic logger (Logging 2.0):
## - Session ID + ISO-8601 wall-clock timestamps + monotonic tick_ms
## - 512-entry ring buffer with 5s rate-limit deduplication (prevents frame-loop flooding)
## - Automatic PII / home-directory path & raw-save redaction
## - Optional rotating JSONL session file persistence (max 5 files x 256 KB; off by default in headless tests)
## - Automatic AppEventBus tracing, Godot 4.7 EngineLoggerBridge sink, and diagnostic bundle export

enum Level {
	DEBUG = 0,
	INFO = 1,
	WARN = 2,
	ERROR = 3,
}

const LEVEL_NAMES := {
	Level.DEBUG: "DEBUG",
	Level.INFO: "INFO",
	Level.WARN: "WARN",
	Level.ERROR: "ERROR",
}

const MAX_ENTRIES := 512
const DEDUPE_WINDOW_MS := 5000
const MAX_LOG_FILES := 5
const MAX_LOG_FILE_BYTES := 262144
const MAX_CONTEXT_STRING_LEN := 400
const AUTO_ERROR_COOLDOWN_MS := 60000
const REDACTED_KEYS := {
	"raw_save": true,
	"save_payload": true,
	"save_text": true,
	"save_json": true,
	"raw_state": true,
}

var min_level: int = Level.INFO
var echo_to_engine := false
var session_id: String = ""
var auto_error_callback: Callable = Callable()

var _bus: AppEventBus
var _entries: Array[Dictionary] = []
var _counts: Dictionary = {Level.DEBUG: 0, Level.INFO: 0, Level.WARN: 0, Level.ERROR: 0}
var _dedupe_state: Dictionary = {}
var _suppressed_total := 0
var _mutex := Mutex.new()
var _file: FileAccess
var _file_path: String = ""
var _file_bytes := 0
var _file_truncated := false
var _last_auto_error_ms := -AUTO_ERROR_COOLDOWN_MS
var _in_auto_error := false

static var _path_re: RegEx


static func _ensure_regex() -> RegEx:
	if _path_re == null:
		_path_re = RegEx.new()
		_path_re.compile(r"(?:/Users/[^/\s\"']+|/home/[^/\s\"']+|[A-Za-z]:\\Users\\[^\\\s\"']+)")
	return _path_re


static func sanitize_text(text: String) -> String:
	if text.is_empty():
		return text
	var cleaned := _ensure_regex().sub(text, "<USER_HOME>", true)
	if cleaned.length() > MAX_CONTEXT_STRING_LEN:
		cleaned = cleaned.left(MAX_CONTEXT_STRING_LEN) + "..."
	return cleaned


static func sanitize_value(value: Variant, depth := 0) -> Variant:
	if depth >= 4:
		return "<max_depth>"
	if value is String:
		return sanitize_text(value)
	if value is StringName:
		return sanitize_text(String(value))
	if value is Dictionary:
		var out := {}
		for k in value:
			var ks := String(k)
			if REDACTED_KEYS.has(ks):
				out[ks] = "<redacted>"
			else:
				out[ks] = sanitize_value(value[k], depth + 1)
		return out
	if value is Array:
		var out_arr: Array = []
		var cap := mini(value.size(), 24)
		for i in cap:
			out_arr.append(sanitize_value(value[i], depth + 1))
		if value.size() > cap:
			out_arr.append("<+%d more>" % (value.size() - cap))
		return out_arr
	return value


static func _iso_timestamp() -> String:
	var dt := Time.get_datetime_dict_from_system(true)
	return "%04d-%02d-%02dT%02d:%02d:%02dZ" % [
		int(dt.get("year", 1970)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
		int(dt.get("hour", 0)),
		int(dt.get("minute", 0)),
		int(dt.get("second", 0)),
	]


func _init(event_bus: AppEventBus = null) -> void:
	session_id = "%d-%04x" % [int(Time.get_unix_time_from_system()), int(Time.get_ticks_usec() & 0xFFFF)]
	_bus = event_bus
	if _bus != null:
		_bus.action_executed.connect(_on_action_executed)
		_bus.page_navigated.connect(_on_page_navigated)
		_bus.message_posted.connect(_on_message_posted)


func enable_file_logging(dir_path := "user://logs") -> Error:
	disable_file_logging()
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	var mk_err := DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return mk_err
	_prune_old_sessions(dir_path, MAX_LOG_FILES - 1)
	var dt := Time.get_datetime_dict_from_system(true)
	var stamp := "%04d%02d%02d-%02d%02d%02d" % [
		int(dt.get("year", 1970)), int(dt.get("month", 1)), int(dt.get("day", 1)),
		int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0)),
	]
	var target := dir_path.path_join("session-%s-%s.jsonl" % [stamp, session_id])
	var handle := FileAccess.open(target, FileAccess.WRITE)
	if handle == null:
		return FileAccess.get_open_error()
	_mutex.lock()
	_file = handle
	_file_path = target
	_file_bytes = 0
	_file_truncated = false
	_mutex.unlock()
	return OK


func disable_file_logging() -> void:
	_mutex.lock()
	if _file != null:
		_file.flush()
		_file.close()
		_file = null
	_file_path = ""
	_file_bytes = 0
	_file_truncated = false
	_mutex.unlock()


func active_log_path() -> String:
	return _file_path


func _prune_old_sessions(dir_path: String, keep_existing: int) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var names: Array[String] = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if not dir.current_is_dir() and name.begins_with("session-") and name.ends_with(".jsonl"):
			names.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	names.sort()
	while names.size() > maxi(0, keep_existing):
		var oldest: String = names.pop_front()
		dir.remove(oldest)


func log_event(level: int, domain: StringName, message: String, context: Dictionary = {}) -> void:
	_record_internal(level, domain, message, context, true)


func record_from_engine(level: int, domain: StringName, message: String, context: Dictionary = {}) -> void:
	# Never echo engine-originated logs back into push_error/push_warning.
	_record_internal(level, domain, message, context, false)


func _record_internal(level: int, domain: StringName, message: String, context: Dictionary, allow_echo: bool) -> void:
	var clamped := clampi(level, Level.DEBUG, Level.ERROR)
	if clamped < min_level:
		return
	var now_ms := Time.get_ticks_msec()
	var clean_msg := sanitize_text(message)
	var domain_str := String(domain)
	var dedupe_key := "%d|%s|%s" % [clamped, domain_str, clean_msg]

	var should_trigger_auto_dump := false
	var entry: Dictionary = {}

	_mutex.lock()
	var prev: Variant = _dedupe_state.get(dedupe_key)
	if prev is Dictionary and now_ms - int(prev.get("first_ms", -DEDUPE_WINDOW_MS)) < DEDUPE_WINDOW_MS:
		prev["suppressed"] = int(prev.get("suppressed", 0)) + 1
		prev["last_ms"] = now_ms
		_suppressed_total += 1
		var entry_ref: Variant = prev.get("entry")
		if entry_ref is Dictionary:
			entry_ref["suppressed"] = int(prev["suppressed"])
		_mutex.unlock()
		return

	_counts[clamped] = int(_counts.get(clamped, 0)) + 1
	entry = {
		"ts": _iso_timestamp(),
		"tick_ms": now_ms,
		"session": session_id,
		"level": String(LEVEL_NAMES.get(clamped, "INFO")),
		"level_num": clamped,
		"domain": domain_str,
		"message": clean_msg,
	}
	if not context.is_empty():
		entry["context"] = sanitize_value(context)
	_entries.append(entry)
	if _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	_dedupe_state[dedupe_key] = {"first_ms": now_ms, "last_ms": now_ms, "suppressed": 0, "entry": entry}
	if _dedupe_state.size() > 128:
		_dedupe_state.clear()
	_write_jsonl_locked(entry)
	if clamped >= Level.ERROR and auto_error_callback.is_valid() and not _in_auto_error and now_ms - _last_auto_error_ms >= AUTO_ERROR_COOLDOWN_MS:
		_last_auto_error_ms = now_ms
		_in_auto_error = true
		should_trigger_auto_dump = true
	_mutex.unlock()

	if allow_echo and echo_to_engine:
		var line := "[%s][%s] %s" % [entry.level, entry.domain, clean_msg]
		if clamped >= Level.ERROR:
			push_error(line)
		elif clamped == Level.WARN:
			push_warning(line)
		else:
			print(line)

	if should_trigger_auto_dump:
		auto_error_callback.call(entry.duplicate(true))
		_mutex.lock()
		_in_auto_error = false
		_mutex.unlock()


func _write_jsonl_locked(entry: Dictionary) -> void:
	if _file == null or _file_truncated:
		return
	var line := JSON.stringify(entry) + "\n"
	var byte_len := line.to_utf8_buffer().size()
	if _file_bytes + byte_len > MAX_LOG_FILE_BYTES:
		_file_truncated = true
		_file.store_string(JSON.stringify({
			"ts": _iso_timestamp(),
			"level": "WARN",
			"domain": "logger",
			"message": "session_log_cap_reached",
			"max_bytes": MAX_LOG_FILE_BYTES,
		}) + "\n")
		_file.flush()
		return
	_file.store_string(line)
	_file_bytes += byte_len
	if int(entry.get("level_num", 0)) >= Level.WARN:
		_file.flush()


func debug(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.DEBUG, domain, message, context)


func info(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.INFO, domain, message, context)


func warn(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.WARN, domain, message, context)


func error(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.ERROR, domain, message, context)


func entries(filter_min_level: int = Level.DEBUG, domain: StringName = &"", limit := MAX_ENTRIES) -> Array[Dictionary]:
	_mutex.lock()
	var out: Array[Dictionary] = []
	var domain_str := String(domain)
	for entry in _entries:
		if int(entry.get("level_num", 0)) < filter_min_level:
			continue
		if not domain_str.is_empty() and String(entry.get("domain", "")) != domain_str:
			continue
		out.append(entry.duplicate(true))
	_mutex.unlock()
	if limit > 0 and out.size() > limit:
		out = out.slice(out.size() - limit)
	return out


func counts() -> Dictionary:
	_mutex.lock()
	var res := {
		"debug": int(_counts.get(Level.DEBUG, 0)),
		"info": int(_counts.get(Level.INFO, 0)),
		"warn": int(_counts.get(Level.WARN, 0)),
		"error": int(_counts.get(Level.ERROR, 0)),
		"buffered": _entries.size(),
		"suppressed_duplicates": _suppressed_total,
	}
	_mutex.unlock()
	return res


func build_diagnostic_report(extra: Dictionary = {}) -> Dictionary:
	var report := {
		"app_name": String(ProjectSettings.get_setting("application/config/name", "Expedition Guild")),
		"app_version": String(ProjectSettings.get_setting("application/config/version", "0.1")),
		"session_id": session_id,
		"os": OS.get_name(),
		"headless": DisplayServer.get_name() == "headless",
		"generated_utc": _iso_timestamp(),
		"generated_unix": int(Time.get_unix_time_from_system()),
		"counts": counts(),
		"recent_errors": entries(Level.WARN, &"", 20),
		"recent_logs": entries(Level.DEBUG, &"", 120),
	}
	if not extra.is_empty():
		report["context"] = sanitize_value(extra)
	return report


func export_diagnostic_json(path: String, extra: Dictionary = {}) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(build_diagnostic_report(extra), "\t") + "\n")
	file.close()
	return OK


func clear() -> void:
	_mutex.lock()
	_entries.clear()
	_dedupe_state.clear()
	_suppressed_total = 0
	_counts = {Level.DEBUG: 0, Level.INFO: 0, Level.WARN: 0, Level.ERROR: 0}
	_mutex.unlock()


func dispose() -> void:
	auto_error_callback = Callable()
	disable_file_logging()
	clear()


func _on_action_executed(action: String, id: String, domain: StringName, result: Dictionary) -> void:
	var ok := bool(result.get("ok", false))
	var lvl := Level.INFO if ok else Level.WARN
	var ctx := {"action": action, "id": id, "ok": ok}
	if result.has("code"):
		ctx["code"] = String(result.code)
	if not ok and not String(result.get("reason", "")).is_empty():
		ctx["reason"] = String(result.get("reason", ""))
	log_event(lvl, domain if domain != &"" else &"action", "execute %s" % action, ctx)


func _on_page_navigated(from_page: String, to_page: String) -> void:
	info(&"navigation", "%s -> %s" % [from_page, to_page], {"from": from_page, "to": to_page})


func _on_message_posted(text: String, level: StringName) -> void:
	var lvl := Level.ERROR if level == NotificationService.LEVEL_CRITICAL else (Level.WARN if level == NotificationService.LEVEL_WARNING else Level.INFO)
	log_event(lvl, &"notice", text, {"level": String(level)})
