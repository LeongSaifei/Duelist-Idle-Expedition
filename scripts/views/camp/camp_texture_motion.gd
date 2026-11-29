extends RefCounted
## Give each scene element its own clock so reduced motion never changes a shared asset.
static func configure_texture(node: TextureRect, enabled: bool) -> void:
	if not node.has_meta("camp_animation"):
		node.texture = node.texture.duplicate()
		node.set_meta("camp_animation", true)
	var animation: AnimatedTexture = node.texture
	var hidden_decoration := node.has_meta("decoration") and not node.is_visible_in_tree()
	animation.pause = not enabled or hidden_decoration or node.get_meta("camp_wind_speed", 1.0) == 0.0
	if animation.pause:
		animation.current_frame = 0

static func apply(root: Node, enabled: bool) -> void:
	for node in root.find_children("*", "TextureRect", true, false):
		if node.texture is AnimatedTexture and node.get_meta("facility_ref", "") != "icon":
			node.set_meta("camp_motion_enabled", enabled)
			configure_texture(node, enabled)

	for node in root.find_children("*", "CanvasItem", true, false):
		if node.get_meta("camp_fx_motion", false) and node.has_method("set_motion_enabled"):
			node.set_motion_enabled(enabled)
		if node.get_meta("camp_shader_motion", false) and node.material is ShaderMaterial:
			if not node.has_meta("camp_private_material"):
				node.material = node.material.duplicate()
				node.set_meta("camp_private_material", true)
			node.material.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
