extends RefCounted
## Give each scene element its own clock so reduced motion never changes a shared asset.
static func apply(root: Node, enabled: bool) -> void:
	for node in root.find_children("*", "TextureRect", true, false):
		if node.texture is AnimatedTexture and node.get_meta("facility_ref", "") != "icon":
			if not node.has_meta("camp_animation"):
				node.texture = node.texture.duplicate()
				node.set_meta("camp_animation", true)
			node.texture.pause = not enabled
			if not enabled:
				node.texture.current_frame = 0

	for node in root.find_children("*", "CanvasItem", true, false):
		if node.get_meta("camp_shader_motion", false) and node.material is ShaderMaterial:
			if not node.has_meta("camp_private_material"):
				node.material = node.material.duplicate()
				node.set_meta("camp_private_material", true)
			node.material.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
