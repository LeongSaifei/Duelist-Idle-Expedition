class_name ActionRegistry
extends RefCounted
## Domain-segmented gameplay action command dispatcher.
## Decouples domain action handlers (forge, bag/shop, npc, archive, etc.) from monolithic
## GameModel.availability()/execute() branches while preserving 100% backward compatibility.

const Gameplay = preload("res://scripts/contracts/gameplay_module.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
static var UNSUPPORTED_ACTION := {"ok": false, "code": &"action.unsupported", "args": [], "reason": CopyCatalog.ACTION_ERRORS[&"action.unsupported"], "cost": 0, "gold_cost": 0}

var _registration_revision := 0
var _bus: AppEventBus
var _exact: Dictionary = {}    # action: String -> {avail: Callable, exec: Callable, domain: StringName}
var _prefixes: Array[Dictionary] = [] # [{prefix: String, avail: Callable, exec: Callable, domain: StringName}]


func _init(event_bus: AppEventBus = null) -> void:
	_bus = event_bus


func set_event_bus(event_bus: AppEventBus) -> void:
	_bus = event_bus


func register_action(action: String, avail_fn: Callable, exec_fn: Callable, domain: StringName = &"core") -> void:
	_registration_revision += 1
	_exact[action] = {
		"action": action,
		"avail": avail_fn,
		"exec": exec_fn,
		"domain": domain,
	}


func register_actions(actions: Array, avail_fn: Callable, exec_fn: Callable, domain: StringName = &"core") -> void:
	for action in actions:
		register_action(String(action), avail_fn, exec_fn, domain)


func register_prefix(prefix: String, avail_fn: Callable, exec_fn: Callable, domain: StringName = &"core") -> void:
	_registration_revision += 1
	for i in _prefixes.size():
		if _prefixes[i].prefix == prefix:
			_prefixes[i] = {"prefix": prefix, "avail": avail_fn, "exec": exec_fn, "domain": domain}
			return
	_prefixes.append({"prefix": prefix, "avail": avail_fn, "exec": exec_fn, "domain": domain})
	_prefixes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.prefix).length() > String(b.prefix).length()
	)


func registration_revision() -> int:
	return _registration_revision


func has_handler(action: String) -> bool:
	return not _resolve(action).is_empty()


func domain_of(action: String) -> StringName:
	var entry := _resolve(action)
	return StringName(entry.get("domain", &"")) if not entry.is_empty() else &""


func availability(model: RefCounted, action: String, id: String, missing_result: Dictionary = {}) -> Dictionary:
	var entry := _resolve(action)
	if entry.is_empty():
		return _present_result(missing_result.duplicate(true))
	var fn: Callable = entry.avail
	return _present_result(fn.call(model, action, id)) if fn.is_valid() else {}


func execute(model: RefCounted, action: String, id: String, missing_result: Dictionary = {}) -> Dictionary:
	var entry := _resolve(action)
	if entry.is_empty():
		return _present_result(missing_result.duplicate(true))
	var fn: Callable = entry.exec
	if not fn.is_valid():
		return {}
	var gameplay := model as Gameplay
	if gameplay != null:
		gameplay.begin_change_batch()
	var raw: Variant = fn.call(model, action, id)
	var result := _present_result(raw) if raw is Dictionary else {}
	if _bus != null and not result.is_empty():
		var publish := _bus.emit_action.bind(action, id, StringName(entry.domain), result.duplicate(true))
		if gameplay != null:
			gameplay.after_change_batch(publish)
		else:
			publish.call()
	if gameplay != null:
		gameplay.end_change_batch()
	return result


func registered_domains() -> Dictionary:
	var summary: Dictionary = {}
	for action: String in _exact.keys():
		var d := String(_exact[action].domain)
		if not summary.has(d):
			summary[d] = []
		summary[d].append(action)
	for item in _prefixes:
		var d := String(item.domain)
		if not summary.has(d):
			summary[d] = []
		summary[d].append(String(item.prefix) + "*")
	for d in summary.keys():
		(summary[d] as Array).sort()
	return summary


func _resolve(action: String) -> Dictionary:
	var exact: Variant = _exact.get(action)
	if exact != null:
		return exact
	for item in _prefixes:
		if action.begins_with(String(item.prefix)):
			return item
	return {}


## Old view consumers and injected action modules still use the reason field.
static func _present_result(result: Dictionary) -> Dictionary:
	if result.has("code"):
		var reason := CopyCatalog.action_reason(StringName(result.code), result.get("args", []))
		if not result.has("reason") or not reason.is_empty():
			result["reason"] = reason
	return result
