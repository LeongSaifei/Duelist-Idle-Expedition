@tool
extends Node
## This last child binds serialized defaults while the PackedScene is instantiated.
const Glossary = preload("res://scripts/contracts/glossary.gd")
@export var labels: JSON

func _notification(what: int) -> void:
	if what != NOTIFICATION_PARENTED or labels == null:
		return
	var root := get_parent()
	for path: String in labels.data:
		var target := root.get_node(NodePath(path))
		for property: String in labels.data[path]:
			if target.get(property) == "@copy":
				var raw: Variant = labels.data[path][property]
				if property == "text" and not Engine.is_editor_hint() and target is RichTextLabel and raw is String and raw.contains("[[icon:"):
					preload("res://scripts/views/shared/ui_theme.gd").set_copy(target, raw)
					continue
				var value: Variant = Glossary.resolve_copy_data(raw)
				if property == "text" and not Engine.is_editor_hint() and (target is Label or target is Button) and value is String:
					preload("res://scripts/views/shared/level_copy.gd").set_text(target, value)
				else:
					target.set(property, value)
