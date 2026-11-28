class_name AppEventBus
extends RefCounted
## Typed cross-system event bus for decoupled UI, audio, environment, and domain notifications.
## Owned by AppServices (never an Autoload), keeping headless unit tests 100% isolated.

signal environment_changed(env: Dictionary)
signal motion_changed(enabled: bool)
signal audio_requested(domain: StringName, kind: String)
signal page_navigated(from_page: String, to_page: String)
signal message_posted(text: String, level: StringName)
signal action_executed(action: String, id: String, domain: StringName, result: Dictionary)
signal npc_feedback_emitted(result: Dictionary)

var last_environment: Dictionary = {}
var last_motion_enabled := true
var last_page := ""


func emit_environment(env: Dictionary) -> void:
	last_environment = env.duplicate(true)
	environment_changed.emit(last_environment)


func emit_motion(enabled: bool) -> void:
	last_motion_enabled = enabled
	motion_changed.emit(enabled)


func emit_audio(domain: StringName, kind: String) -> void:
	if kind.is_empty():
		return
	audio_requested.emit(domain, kind)


func emit_page_navigated(from_page: String, to_page: String) -> void:
	last_page = to_page
	page_navigated.emit(from_page, to_page)


func emit_message(text: String, level: StringName = &"info") -> void:
	if text.is_empty():
		return
	message_posted.emit(text, level)


func emit_action(action: String, id: String, domain: StringName, result: Dictionary) -> void:
	action_executed.emit(action, id, domain, result)


func emit_npc_feedback(result: Dictionary) -> void:
	npc_feedback_emitted.emit(result)


func clear_all() -> void:
	for sig in [
		environment_changed,
		motion_changed,
		audio_requested,
		page_navigated,
		message_posted,
		action_executed,
		npc_feedback_emitted,
	]:
		for conn in sig.get_connections():
			var cb: Callable = conn.get("callable", Callable())
			if cb.is_valid():
				sig.disconnect(cb)
	last_environment.clear()
	last_page = ""
