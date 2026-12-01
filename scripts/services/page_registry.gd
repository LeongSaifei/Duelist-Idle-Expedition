class_name PageRegistry
extends RefCounted
## Centralized registry for pages and persistent HUD/overlay components.
## Unifies sound_requested -> AppEventBus routing, single-call motion/environment fan-out,
## session reset broadcasting, and active-page escape/shortcut lookup.

var _bus: AppEventBus
var _entries: Dictionary = {}
var _factories := {}
var _motion_enabled := true
var _environment := {}
var _order: Array[String] = []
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
	_disconnect_audio(key)
	var entry := {
		"key": key,
		"node": node,
		"audio_domain": StringName(config.get("audio_domain", &"")),
		"domains": node.snapshot_domains() if node.has_method("snapshot_domains") else [],
		"context_keys": node.snapshot_context_keys() if node.has_method("snapshot_context_keys") else [],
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
		node.sound_requested.connect(cb, Object.CONNECT_REFERENCE_COUNTED)
		entry.sound_callback = cb


func register_factory(key: String, factory: Callable, config: Dictionary = {}) -> void:
	_factories[key] = {"factory": factory, "config": config.duplicate(true)}


func mount_page(key: String) -> Node:
	var node := get_node_by_key(key)
	if node != null or not _factories.has(key):
		return node
	var spec: Dictionary = _factories[key]
	node = spec.factory.call()
	if not is_instance_valid(node):
		return null
	register(key, node, spec.config)
	_apply_motion(_entries[key], _motion_enabled)
	if not _environment.is_empty():
		apply_environment(key, _environment)
	return node


func open_page(key: String, changed: bool) -> void:
	var node := get_node_by_key(key)
	if node != null and node.has_method("on_page_opened"):
		node.on_page_opened(changed)


func play_page_open_sound(key: String) -> bool:
	var node := get_node_by_key(key)
	if node == null or not node.has_method("play_book_open"):
		return false
	node.play_book_open()
	return true


func focus_page(key: String, changed: bool) -> void:
	var node := get_node_by_key(key)
	if node != null and node.has_method("on_page_focused"):
		node.on_page_focused(changed)


func active_music_context(active_key: String) -> Dictionary:
	var node := get_node_by_key(active_key)
	if node != null and node.has_method("battle_music_context"):
		return node.battle_music_context()
	return {}


func has_audible_battle(active_key: String) -> bool:
	var node := get_node_by_key(active_key)
	return node != null and node.has_method("has_audible_battle") and bool(node.has_audible_battle())


func dispatch_active_back(active_key: String, from_keyboard := false) -> bool:
	var node := get_node_by_key(active_key)
	if node == null:
		return false
	if from_keyboard and node.has_method("handle_keyboard_back") and bool(node.handle_keyboard_back()):
		return true
	return node.has_method("handle_back") and bool(node.handle_back())


func _disconnect_audio(key: String) -> void:
	var entry: Dictionary = _entries.get(key, {})
	if entry.has("sound_callback") and is_instance_valid(entry.node):
		var sound: Signal = entry.node.sound_requested
		if sound.is_connected(entry.sound_callback):
			sound.disconnect(entry.sound_callback)


func unregister(key: String) -> void:
	_disconnect_audio(key)
	_entries.erase(key)
	_factories.erase(key)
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


func snapshot_domains(key: String) -> Array:
	return _entries.get(key, {}).get("domains", [])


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
	var context_inputs := {}
	for field in _entries[key].context_keys:
		if context.has(field):
			context_inputs[field] = context[field]
	version.append(context_inputs.duplicate(true))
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


func _apply_motion(entry: Dictionary, enabled: bool) -> int:
	var node: Node = entry.node
	var delivered := 0
	for field in ["motion_method", "extra_motion_method"]:
		var method: StringName = entry[field]
		if method != &"" and node.has_method(method):
			node.call(method, enabled)
			if field == "motion_method":
				delivered = 1
	return delivered


func broadcast_motion(enabled: bool) -> int:
	_motion_enabled = enabled
	var delivered := 0
	for key in _order:
		if has(key):
			delivered += _apply_motion(_entries[key], enabled)
	if _bus != null:
		_bus.emit_motion(enabled)
	return delivered


func broadcast_environment(env: Dictionary, page_context: Dictionary = {}) -> int:
	var delivered := 0
	var page_env := env.merged(page_context) if not page_context.is_empty() else env
	_environment = page_env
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


func dispatch_shortcut(active_key: String, event: InputEventKey, viewport: Viewport) -> bool:
	var page := get_node_by_key(active_key)
	return page != null and page.has_method("handle_shortcut") and page.handle_shortcut(event, viewport)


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
	for key in _entries:
		_disconnect_audio(key)
	_entries.clear()
	_factories.clear()
	_order.clear()
	_presented.clear()


func _on_page_sound(kind: String, domain: StringName) -> void:
	if _bus != null:
		_bus.emit_audio(domain, kind)
