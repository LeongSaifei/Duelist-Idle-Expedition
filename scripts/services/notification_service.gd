class_name NotificationService
extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Unified notification dispatcher with deduplication cooldown, priority tagging,
## capped history ring, and pluggable UI presenter callbacks (toasts & seasonal slips).

const LEVEL_INFO := &"info"
const LEVEL_SUCCESS := &"success"
const LEVEL_WARNING := &"warning"
const LEVEL_CRITICAL := &"critical"
const LEVEL_SEASONAL := &"seasonal"

const PRIORITY_INFO := 100
const PRIORITY_SEASONAL := 200
const PRIORITY_CRITICAL := 300

const MAX_HISTORY := 64
const DEFAULT_DEDUPE_MS := 1500

signal notification_recorded(entry: Dictionary)

var _bus: AppEventBus
var _toast_presenter: Callable
var _slip_presenter: Callable
var _history: Array[Dictionary] = []
var _last_seen_ms: Dictionary = {} # dedupe_key: String -> int
var _dispatching_from_bus := false


func _init(event_bus: AppEventBus = null) -> void:
	_bus = event_bus
	if _bus != null:
		_bus.message_posted.connect(_on_bus_message)


func bind_presenters(toast_presenter: Callable, slip_presenter: Callable = Callable()) -> void:
	_toast_presenter = toast_presenter
	_slip_presenter = slip_presenter


func clear_presenters() -> void:
	_toast_presenter = Callable()
	_slip_presenter = Callable()


static func classify_level(text: String, explicit_level: StringName = &"") -> StringName:
	if explicit_level != &"":
		return explicit_level
	if text.contains("保存失败") or text.contains("损坏") or text.contains("失败"):
		return LEVEL_CRITICAL
	if text.contains("上限") or text.contains("不足") or text.contains("提示"):
		return LEVEL_WARNING
	if text.contains("成功") or text.contains("已保存") or text.contains("已导出") or text.contains("已导入") or text.contains("达成"):
		return LEVEL_SUCCESS
	return LEVEL_INFO


static func priority_for(level: StringName) -> int:
	match level:
		LEVEL_CRITICAL:
			return PRIORITY_CRITICAL
		LEVEL_SEASONAL:
			return PRIORITY_SEASONAL
		_:
			return PRIORITY_INFO


func notify(text: String, level: StringName = &"", dedupe_key := "", dedupe_ms := DEFAULT_DEDUPE_MS) -> bool:
	if text.is_empty():
		return false
	var resolved_level := classify_level(text, level)
	var key := dedupe_key if not dedupe_key.is_empty() else ("%s:%s" % [String(resolved_level), text])
	var now := Time.get_ticks_msec()
	if dedupe_ms > 0 and _last_seen_ms.has(key) and (now - int(_last_seen_ms[key])) < dedupe_ms:
		return false
	_last_seen_ms[key] = now
	var entry := {
		"kind": &"toast",
		"text": text,
		"level": resolved_level,
		"priority": priority_for(resolved_level),
		"timestamp_ms": now,
	}
	_record(entry)
	if _toast_presenter.is_valid():
		_toast_presenter.call(text, resolved_level)
	if _bus != null and not _dispatching_from_bus:
		_dispatching_from_bus = true
		_bus.emit_message(text, resolved_level)
		_dispatching_from_bus = false
	return true


func post_slip(title: String, subtitle: String, stamp_tex: Texture2D = null, accent := Color("9c3e2e"), duration := 5.5, dedupe_key := "", dedupe_ms := 4000, context: Dictionary = {}) -> bool:
	if title.is_empty():
		return false
	var key := dedupe_key if not dedupe_key.is_empty() else ("slip:%s|%s" % [title, subtitle])
	var now := Time.get_ticks_msec()
	if dedupe_ms > 0 and _last_seen_ms.has(key) and (now - int(_last_seen_ms[key])) < dedupe_ms:
		return false
	_last_seen_ms[key] = now
	var entry := {
		"kind": &"slip",
		"title": title,
		"subtitle": subtitle,
		"text": CopyFormat.meta(title, subtitle) if not subtitle.is_empty() else title,
		"level": LEVEL_SEASONAL,
		"priority": PRIORITY_SEASONAL,
		"timestamp_ms": now,
		"context": context,
	}
	_record(entry)
	if _slip_presenter.is_valid():
		if not context.is_empty():
			_slip_presenter.call(title, subtitle, stamp_tex, accent, duration, context)
		else:
			_slip_presenter.call(title, subtitle, stamp_tex, accent, duration)
	return true


func history(limit := MAX_HISTORY) -> Array[Dictionary]:
	if limit <= 0 or _history.is_empty():
		return []
	var start := maxi(0, _history.size() - limit)
	var out: Array[Dictionary] = []
	for i in range(start, _history.size()):
		out.append(_history[i].duplicate(true))
	return out


func last_notice() -> Dictionary:
	return _history[_history.size() - 1].duplicate(true) if not _history.is_empty() else {}


func clear_history() -> void:
	_history.clear()
	_last_seen_ms.clear()


func _record(entry: Dictionary) -> void:
	_history.append(entry)
	if _history.size() > MAX_HISTORY:
		_history.pop_front()
	notification_recorded.emit(entry)


func _on_bus_message(text: String, level: StringName) -> void:
	if _dispatching_from_bus:
		return
	_dispatching_from_bus = true
	notify(text, level, "", 0)
	_dispatching_from_bus = false
