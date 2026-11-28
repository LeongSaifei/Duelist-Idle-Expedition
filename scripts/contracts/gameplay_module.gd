extends RefCounted
## Implement this port to replace the prototype without changing the UI.
signal changed
signal message(text: String)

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

func initial_state() -> Dictionary:
	push_error("Gameplay module must implement initial_state().")
	return {}

func apply_offline(_now: int) -> Dictionary:
	return {}
