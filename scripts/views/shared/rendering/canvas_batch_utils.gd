class_name CanvasBatchUtils
extends RefCounted
## Reusable Godot 4.7 2D rendering primitives:
## - CanvasGroup wrapper for single-pass translucent fades without internal overlap seams.
## - SubViewport UPDATE_ONCE helper for baking complex procedural Control layers into GPU textures.


static func wrap_canvas_group(child: CanvasItem, fit_margin: float = 10.0) -> CanvasGroup:
	var group := CanvasGroup.new()
	group.fit_margin = maxf(0.0, fit_margin)
	group.clear_margin = maxf(0.0, fit_margin)
	group.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if child != null:
		group.add_child(child)
	return group


static func create_static_viewport(size_px: Vector2i, transparent := true) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(maxi(1, size_px.x), maxi(1, size_px.y))
	vp.transparent_bg = transparent
	vp.disable_3d = true
	vp.handle_input_locally = false
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return vp


static func request_viewport_rebake(vp: SubViewport) -> void:
	if is_instance_valid(vp):
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
