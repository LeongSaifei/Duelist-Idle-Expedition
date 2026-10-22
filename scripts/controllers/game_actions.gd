extends RefCounted
## Stable command facade; the injected gameplay module owns all rules.
var model: RefCounted

func _init(value: RefCounted) -> void:
	model = value

func availability(action: String, id := "") -> Dictionary:
	return model.availability(action, id)

func perform(action: String, id := "") -> Dictionary:
	return model.execute(action, id)
