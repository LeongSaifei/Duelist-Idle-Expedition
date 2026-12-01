extends RefCounted
## Node-owned tween slots shared with their input and icon components.

static func kill_tween(owner: Node, slot: StringName = &"default") -> void:
	if not is_instance_valid(owner):
		return
	var meta_key := StringName("_ui_tween_" + String(slot))
	if owner.has_meta(meta_key):
		var prev: Variant = owner.get_meta(meta_key)
		if prev is Tween and (prev as Tween).is_valid():
			(prev as Tween).kill()
		owner.remove_meta(meta_key)


static func restart_tween(owner: Node, slot: StringName = &"default") -> Tween:
	kill_tween(owner, slot)
	if not is_instance_valid(owner):
		return null
	var tween := owner.create_tween()
	var meta_key := StringName("_ui_tween_" + String(slot))
	owner.set_meta(meta_key, tween)
	tween.finished.connect(_release.bind(weakref(owner), meta_key, tween.get_instance_id()), CONNECT_ONE_SHOT)
	return tween



static func _release(node_ref: WeakRef, key: StringName, tween_id: int) -> void:
	var owner := node_ref.get_ref() as Node
	if owner != null and owner.has_meta(key):
		var current := owner.get_meta(key) as Tween
		if current != null and current.get_instance_id() == tween_id:
			owner.remove_meta(key)
