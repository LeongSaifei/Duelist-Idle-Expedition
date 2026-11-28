class_name InputRouter
extends RefCounted
## Priority-ordered back/escape dispatch stack & text-input-safe semantic action matcher.
## Replaces hardcoded cascading `if active_page == ...` escape chains with declarative layer registration.

const PRIORITY_MODAL := 1000
const PRIORITY_OVERLAY := 700
const PRIORITY_PAGE := 500
const PRIORITY_PAGE_FALLBACK := 200
const PRIORITY_WINDOW := 100
const PRIORITY_DOCK := 10

var _back_handlers: Dictionary = {}


func _init() -> void:
	InputActions.ensure_registered()


func register_back_handler(id: StringName, priority: int, handler: Callable, requires_close_allowed := false, keyboard_only := false) -> void:
	_back_handlers[id] = {
		"id": id,
		"priority": priority,
		"handler": handler,
		"requires_close_allowed": requires_close_allowed,
		"keyboard_only": keyboard_only,
	}


func unregister_back_handler(id: StringName) -> void:
	_back_handlers.erase(id)


func has_back_handler(id: StringName) -> bool:
	return _back_handlers.has(id)


func back_handler_order() -> Array[StringName]:
	var entries := _back_handlers.values()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.priority) != int(b.priority):
			return int(a.priority) > int(b.priority)
		return String(a.id) < String(b.id)
	)
	var out: Array[StringName] = []
	for e in entries:
		out.append(e.id)
	return out


func dispatch_back(allow_close_window := true, from_keyboard := false) -> bool:
	for id in back_handler_order():
		var entry: Dictionary = _back_handlers.get(id, {})
		if entry.is_empty():
			continue
		if bool(entry.requires_close_allowed) and not allow_close_window:
			continue
		if bool(entry.keyboard_only) and not from_keyboard:
			continue
		var cb: Callable = entry.handler
		if cb.is_valid() and bool(cb.call()):
			return true
	return false


func is_text_input_focused(viewport: Viewport) -> bool:
	if viewport == null:
		return false
	var owner := viewport.gui_get_focus_owner()
	return owner is LineEdit or owner is TextEdit


func match_action(event: InputEvent, action_name: StringName) -> bool:
	return InputActions.matches(event, action_name)


func clear() -> void:
	_back_handlers.clear()
