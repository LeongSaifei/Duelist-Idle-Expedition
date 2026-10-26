extends RefCounted
## Semantic bindings survive renaming or moving nodes in the editor.
static func collect(root: Node, key: String) -> Dictionary:
	var values := {}
	_visit(root, key, values)
	return values

static func _visit(node: Node, key: String, values: Dictionary) -> void:
	if node.has_meta(key):
		var parts := str(node.get_meta(key)).split(".")
		if parts.size() == 2:
			if not values.has(parts[0]):
				values[parts[0]] = {}
			values[parts[0]][parts[1]] = node
		else:
			values[parts[0]] = node
	for child in node.get_children():
		_visit(child, key, values)
