@tool
extends Button
## Only interaction changes here. All art, captions and positions live in the scene.
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const TextureMotion = preload("res://scripts/views/camp_texture_motion.gd")
var normal_style: StyleBox
const HIGHLIGHT = preload("res://assets/ui/samurai/camp_plaque_highlight.tres")
var caption: String:
	get:
		var label: Label = Bindings.collect(self, "facility_ref").get("caption")
		return label.text if label != null else ""
	set(value):
		var label: Label = Bindings.collect(self, "facility_ref").get("caption")
		if label != null:
			label.text = value
var plaque_icon: Texture2D:
	get:
		var icon_node: TextureRect = Bindings.collect(self, "facility_ref").get("icon")
		return icon_node.texture if icon_node != null else null
	set(value):
		var icon_node: TextureRect = Bindings.collect(self, "facility_ref").get("icon")
		if icon_node != null:
			icon_node.texture = value

func _ready() -> void:
	var plaque: Panel = Bindings.collect(self, "facility_ref").get("plaque")
	if plaque != null:
		normal_style = plaque.get_theme_stylebox("panel")
	for event in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		event.connect(_update_highlight)
	toggled.connect(func(_pressed): _update_highlight())
	_update_highlight()

func _update_highlight() -> void:
	var plaque: Panel = Bindings.collect(self, "facility_ref").get("plaque")
	if plaque != null:
		plaque.add_theme_stylebox_override("panel", HIGHLIGHT if is_hovered() or has_focus() or button_pressed else normal_style)

func art_nodes() -> Array[TextureRect]:
	var result: Array[TextureRect] = []
	for node in find_children("*", "TextureRect", true, false):
		if node.get_meta("camp_artwork", false):
			result.append(node)
	return result

## Read-only geometry for smoke tests; never changes editor-authored transforms.
func piece_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for node in art_nodes():
		result.append(get_global_transform().affine_inverse() * node.get_global_transform() * Rect2(Vector2.ZERO, node.size))
	return result

func set_motion_enabled(enabled: bool) -> void:
	TextureMotion.apply(self, enabled)
