class_name GameLogger
extends RefCounted
## Structured leveled diagnostic logger with ring buffer, automatic AppEventBus tracing,
## and JSON diagnostic bundle export for QA / crash investigation.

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

var min_level: int = Level.INFO
var echo_to_engine := false

var _bus: AppEventBus
var _entries: Array[Dictionary] = []
var _counts: Dictionary = {Level.DEBUG: 0, Level.INFO: 0, Level.WARN: 0, Level.ERROR: 0}


func _init(event_bus: AppEventBus = null) -> void:
	_bus = event_bus
	if _bus != null:
		_bus.action_executed.connect(_on_action_executed)
		_bus.page_navigated.connect(_on_page_navigated)
		_bus.message_posted.connect(_on_message_posted)


func log_event(level: int, domain: StringName, message: String, context: Dictionary = {}) -> void:
	var clamped := clampi(level, Level.DEBUG, Level.ERROR)
	if clamped < min_level:
		return
	_counts[clamped] = int(_counts.get(clamped, 0)) + 1
	var entry := {
		"tick_ms": Time.get_ticks_msec(),
		"level": String(LEVEL_NAMES.get(clamped, "INFO")),
		"level_num": clamped,
		"domain": String(domain),
		"message": message,
	}
	if not context.is_empty():
		entry["context"] = context.duplicate(true)
	_entries.append(entry)
	if _entries.size() > MAX_ENTRIES:
		_entries.pop_front()
	if echo_to_engine:
		var line := "[%s][%s] %s" % [entry.level, entry.domain, message]
		if clamped >= Level.ERROR:
			push_error(line)
		elif clamped == Level.WARN:
			push_warning(line)
		else:
			print(line)


func debug(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.DEBUG, domain, message, context)


func info(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.INFO, domain, message, context)


func warn(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.WARN, domain, message, context)


func error(domain: StringName, message: String, context: Dictionary = {}) -> void:
	log_event(Level.ERROR, domain, message, context)


func entries(filter_min_level: int = Level.DEBUG, domain: StringName = &"", limit := MAX_ENTRIES) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var domain_str := String(domain)
	for entry in _entries:
		if int(entry.get("level_num", 0)) < filter_min_level:
			continue
		if not domain_str.is_empty() and String(entry.get("domain", "")) != domain_str:
			continue
		out.append(entry.duplicate(true))
	if limit > 0 and out.size() > limit:
		out = out.slice(out.size() - limit)
	return out


func counts() -> Dictionary:
	return {
		"debug": int(_counts.get(Level.DEBUG, 0)),
		"info": int(_counts.get(Level.INFO, 0)),
		"warn": int(_counts.get(Level.WARN, 0)),
		"error": int(_counts.get(Level.ERROR, 0)),
		"buffered": _entries.size(),
	}


func build_diagnostic_report(extra: Dictionary = {}) -> Dictionary:
	var report := {
		"app_name": String(ProjectSettings.get_setting("application/config/name", "Expedition Guild")),
		"app_version": String(ProjectSettings.get_setting("application/config/version", "0.1")),
		"os": OS.get_name(),
		"headless": DisplayServer.get_name() == "headless",
		"generated_unix": int(Time.get_unix_time_from_system()),
		"counts": counts(),
		"recent_logs": entries(Level.DEBUG, &"", 120),
	}
	if not extra.is_empty():
		report["context"] = extra.duplicate(true)
	return report


func export_diagnostic_json(path: String, extra: Dictionary = {}) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(build_diagnostic_report(extra), "\t") + "\n")
	file.close()
	return OK


func clear() -> void:
	_entries.clear()
	_counts = {Level.DEBUG: 0, Level.INFO: 0, Level.WARN: 0, Level.ERROR: 0}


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
