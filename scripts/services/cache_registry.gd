extends RefCounted
## Tracks loaded cache owners without extending their script lifetime.
static var _owners: Dictionary[int, StringName] = {}


static func register(cleanup: Callable) -> void:
	_owners[cleanup.get_object_id()] = cleanup.get_method()


static func registered_count() -> int:
	return _owners.size()


static func clear_all() -> void:
	for id in _owners.keys():
		var owner := instance_from_id(id)
		if is_instance_valid(owner):
			owner.call(_owners[id])
		else:
			_owners.erase(id)
