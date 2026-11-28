extends RefCounted
## Compatibility entry point for presentation and test fixtures.


static func clear_all() -> void:
	preload("res://scripts/services/cache_registry.gd").clear_all()
