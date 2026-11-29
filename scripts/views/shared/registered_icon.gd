@tool
class_name RegisteredIcon
extends AtlasTexture
## Inspector-editable ID for any texture property in a scene.

@export var icon_id := "":
	set(value):
		icon_id = value
		_resolve()

@export var variant: StringName = &"default":
	set(value):
		variant = value
		_resolve()

func _resolve() -> void:
	atlas = UIIcons.texture(icon_id, &"light", variant) if not icon_id.is_empty() else null
	if atlas != null:
		var symbol := UIIcons.symbol_of(atlas)
		if not symbol.is_empty():
			set_meta("samurai_symbol", symbol)
			return
	if has_meta("samurai_symbol"):
		remove_meta("samurai_symbol")

func _validate_property(property: Dictionary) -> void:
	if property.name == "atlas" or property.name == "metadata/samurai_symbol":
		property.usage = PROPERTY_USAGE_NONE
