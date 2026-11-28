class_name PageRegistry
extends RefCounted
## Centralized registry for pages and persistent HUD/overlay components.
## Unifies sound_requested -> AppEventBus routing, single-call motion/environment fan-out,
## session reset broadcasting, and active-page escape/shortcut lookup.

var _bus: AppEventBus
var _entries: Dictionary = {}
var _order: Array[String] = []
var _sound_connections: Array[Dictionary] = [] # [{node, callable}]
var _presented: Dictionary = {}
var _snapshot_source := 0


func _init(event_bus: AppEventBus = null) -> void:
	_bus = event_bus


## Register a page or persistent view surface.
## Optional config keys:
## - audio_domain: StringName (auto-wires node.sound_requested -> AppEventBus.emit_audio)
## - motion_method: StringName (defaults to &"set_motion_enabled", falls back to &"set_enabled" if configured)
## - is_page: bool (defaults to true)
func register(key: String, node: Node, config: Dictionary = {}) -> void:
	if key.is_empty() or not is_instance_valid(node):
		return
	var entry := {
		"key": key,
		"node": node,
		"audio_domain": StringName(config.get("audio_domain", &"")),
		"domains": node.snapshot_domains() if node.has_method("snapshot_domains") else [],
		"motion_method": StringName(config.get("motion_method", &"set_motion_enabled")),
		"extra_motion_method": StringName(config.get("extra_motion_method", &"")),
		"is_page": bool(config.get("is_page", true)),
	}
	_entries[key] = entry
	_presented.erase(key)
	if not _order.has(key):
		_order.append(key)
	var domain: StringName = entry.audio_domain
	if _bus != null and domain != &"" and node.has_signal("sound_requested"):
		var cb := _on_page_sound.bind(domain)
		if not node.sound_requested.is_connected(cb):
			node.sound_requested.connect(cb)
			_sound_connections.append({"node": node, "callable": cb})


func unregister(key: String) -> void:
	_entries.erase(key)
	_order.erase(key)
	_presented.erase(key)


func has(key: String) -> bool:
	return _entries.has(key) and is_instance_valid(_entries[key].node)


func get_node_by_key(key: String) -> Node:
	if not has(key):
		return null
	return _entries[key].node


func keys() -> Array[String]:
	var out: Array[String] = []
	for key in _order:
		if has(key):
			out.append(key)
	return out


func present_page(key: String, snapshot: Dictionary, revisions: Dictionary, context: Dictionary) -> void:
	var node := get_node_by_key(key)
	if node == null or snapshot.is_empty() or not node.has_method("present_snapshot"):
		return
	var source := int(revisions.get("source", 0))
	if source != _snapshot_source or revisions.is_empty():
		_presented.clear()
		_snapshot_source = source
	var version := []
	for domain in _entries[key].domains:
		version.append(revisions.get(domain, 0))
	if node.has_method("snapshot_environment_stamp"):
		version.append(node.snapshot_environment_stamp())
	if not revisions.is_empty() and _presented.get(key) == version:
		return
	_presented[key] = version
	node.present_snapshot(snapshot, context)


func invalidate_page(key: String) -> void:
	_presented.erase(key)


func present_environment(key: String, snapshot: Dictionary) -> void:
	var node := get_node_by_key(key)
	if node != null and node.has_method("present_environment"):
		node.present_environment(snapshot)


func broadcast_motion(enabled: bool) -> int:
	var delivered := 0
	for key in _order:
		if not has(key):
			continue
		var entry: Dictionary = _entries[key]
		var node: Node = entry.node
		var method: StringName = entry.motion_method
		if method != &"" and node.has_method(method):
			node.call(method, enabled)
			delivered += 1
		var extra: StringName = entry.extra_motion_method
		if extra != &"" and node.has_method(extra):
			node.call(extra, enabled)
	if _bus != null:
		_bus.emit_motion(enabled)
	return delivered


func broadcast_environment(env: Dictionary, page_context: Dictionary = {}) -> int:
	var delivered := 0
	var page_env := env.merged(page_context) if not page_context.is_empty() else env
	for key in _order:
		if apply_environment(key, page_env):
			delivered += 1
	if _bus != null:
		_bus.emit_environment(env)
	return delivered


func apply_environment(key: String, env: Dictionary) -> bool:
	if not has(key):
		return false
	var entry: Dictionary = _entries[key]
	var node: Node = entry.node
	if node.has_method("apply_environment_context"):
		node.apply_environment_context(env)
		return true
	return false


func dispatch_escape(active_key: String) -> bool:
	var node := get_node_by_key(active_key)
	if node == null:
		return false
	if node.has_method("handle_back") and bool(node.handle_back()):
		return true
	if node.has_method("handle_escape") and bool(node.handle_escape()):
		return true
	return false


func reset_all_sessions() -> int:
	_presented.clear()
	var reset_count := 0
	for key in _order:
		if not has(key):
			continue
		var node: Node = _entries[key].node
		if node.has_method("reset_session"):
			node.reset_session()
			reset_count += 1
	return reset_count


func finish_session_reset(snapshot: Dictionary) -> void:
	for key in _order:
		var node := get_node_by_key(key)
		if node != null and node.has_method("finish_session_reset"):
			node.finish_session_reset(snapshot)


func clear() -> void:
	for item in _sound_connections:
		var node: Variant = item.get("node")
		var cb: Callable = item.get("callable", Callable())
		if is_instance_valid(node) and node.has_signal("sound_requested") and cb.is_valid() and node.sound_requested.is_connected(cb):
			node.sound_requested.disconnect(cb)
	_sound_connections.clear()
	_entries.clear()
	_order.clear()
	_presented.clear()


func _on_page_sound(kind: String, domain: StringName) -> void:
	if _bus != null:
		_bus.emit_audio(domain, kind)
