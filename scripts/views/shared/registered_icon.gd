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

@export_range(1, 512) var size_px := 20:
	set(value):
		size_px = value
		_resolve()

@export_range(0, 512) var height_px := 0:
	set(value):
		height_px = value
		_resolve()

func logical_size() -> Variant:
	return size_px if height_px == 0 else Vector2i(size_px, height_px)


func _resolve() -> void:
	var extent: Variant = logical_size()
	# Scene fields and Inspector edits can arrive in any order.
	atlas = UIIcons.texture_at(icon_id, extent, &"light", variant) if UIIcons.supports_size(icon_id, extent, variant) else null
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
