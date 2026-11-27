class_name ActionRegistry
extends RefCounted
## Domain-segmented gameplay action command dispatcher.
## Decouples domain action handlers (forge, bag/shop, npc, archive, etc.) from monolithic
## GameModel.availability()/execute() branches while preserving 100% backward compatibility.

var _bus: AppEventBus
var _exact: Dictionary = {}    # action: String -> {avail: Callable, exec: Callable, domain: StringName}
var _prefixes: Array[Dictionary] = [] # [{prefix: String, avail: Callable, exec: Callable, domain: StringName}]


func _init(event_bus: AppEventBus = null) -> void:
	_bus = event_bus


func set_event_bus(event_bus: AppEventBus) -> void:
	_bus = event_bus


func register_action(action: String, avail_fn: Callable, exec_fn: Callable, domain: StringName = &"core") -> void:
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
	for i in _prefixes.size():
		if _prefixes[i].prefix == prefix:
			_prefixes[i] = {"prefix": prefix, "avail": avail_fn, "exec": exec_fn, "domain": domain}
			return
	_prefixes.append({"prefix": prefix, "avail": avail_fn, "exec": exec_fn, "domain": domain})
	_prefixes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.prefix).length() > String(b.prefix).length()
	)


func has_handler(action: String) -> bool:
	return not _resolve(action).is_empty()


func domain_of(action: String) -> StringName:
	var entry := _resolve(action)
	return StringName(entry.get("domain", &"")) if not entry.is_empty() else &""


func availability(model: RefCounted, action: String, id: String) -> Dictionary:
	var entry := _resolve(action)
	if entry.is_empty():
		return {}
	var fn: Callable = entry.avail
	return fn.call(model, action, id) if fn.is_valid() else {}


func execute(model: RefCounted, action: String, id: String) -> Dictionary:
	var entry := _resolve(action)
	if entry.is_empty():
		return {}
	var fn: Callable = entry.exec
	var result: Dictionary = fn.call(model, action, id) if fn.is_valid() else {}
	if _bus != null and not result.is_empty():
		_bus.emit_action(action, id, StringName(entry.domain), result)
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
	if _exact.has(action):
		return _exact[action]
	for item in _prefixes:
		if action.begins_with(String(item.prefix)):
			return item
	return {}
