extends SceneTree
## Archives are intentionally not imported; verify current runtime contracts instead.
const Checks = preload("res://tests/sprites/test_active_sprite_style.gd")
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	Checks.new().run(self, func(ok: bool, message: String):
		if not ok:
			failures += 1
			push_error(message))
	print("CANONICAL_ANIMATION_CHECK failures=", failures)
	quit(failures)
