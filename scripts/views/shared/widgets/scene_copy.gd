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
				if property == "text" and not Engine.is_editor_hint() and (target is RichTextLabel or target is Label or target is Button) and raw is String:
					preload("res://scripts/views/shared/widgets/ui_theme.gd").set_copy(target, raw)
					continue
				target.set(property, Glossary.resolve_copy_data(raw))
