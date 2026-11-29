extends RefCounted
## Implement this port to replace the prototype without changing the UI.
signal changed
signal message(text: String)

var _change_batch_depth := 0
var _change_pending := false
var _pending_messages: Array[String] = []
var _commit_callbacks: Array[Callable] = []


## Synchronous domain operations use these notifications to publish committed state.
func begin_change_batch() -> void:
	_change_batch_depth += 1


func end_change_batch() -> void:
	assert(_change_batch_depth > 0)
	_change_batch_depth -= 1
	if _change_batch_depth > 0:
		return
	var callbacks := _commit_callbacks
	_commit_callbacks = []
	var messages := _pending_messages
	var pending := _change_pending
	_pending_messages = []
	_change_pending = false
	for text in messages:
		message.emit(text)
	if pending:
		changed.emit()
	for callback in callbacks:
		callback.call()


func after_change_batch(callback: Callable) -> void:
	if _change_batch_depth > 0:
		_commit_callbacks.append(callback)
	else:
		callback.call()


func notify_changed() -> void:
	if _change_batch_depth > 0:
		_change_pending = true
	else:
		changed.emit()


func notify_message(text: String) -> void:
	if _change_batch_depth > 0:
		_pending_messages.append(text)
	else:
		message.emit(text)


func snapshot() -> Dictionary:
	push_error("Gameplay module must implement snapshot().")
	return {}

func progress() -> Dictionary:
	return {"fraction": 0.0, "remaining": 0.0}

func availability(_action: String, _id := "") -> Dictionary:
	return {"ok": false, "reason": GameText.interface("gameplay_module.availability.reason"), "cost": 0}

func execute(_action: String, _id := "") -> Dictionary:
	return {"ok": false, "reason": GameText.interface("gameplay_module.availability.reason"), "cost": 0}

func tick(_delta: float) -> void:
	pass

func export_state() -> Dictionary:
	push_error("Gameplay module must implement export_state().")
	return {}

func restore_state(_state: Dictionary) -> void:
	push_error("Gameplay module must implement restore_state().")

func replace_session(state: Dictionary) -> void:
	restore_state(state)

func initial_state() -> Dictionary:
	push_error("Gameplay module must implement initial_state().")
	return {}

func apply_offline(_now: int) -> Dictionary:
	return {}
