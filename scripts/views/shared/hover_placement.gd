extends RefCounted
## Common placement for canvas slips and Godot's native tooltips.

const SURFACE := &"hover_placement_surface"
const MARGIN := 12.0
const GAP := 8.0
const MAX_TEXT_WIDTH := 380.0


static func place(anchor: Rect2, extent: Vector2, bounds: Rect2, gap := GAP) -> Vector2:
	var last := (bounds.end - extent).max(bounds.position)
	var x := clampf(floorf(anchor.get_center().x - extent.x * 0.5), bounds.position.x, last.x)
	var above := floorf(anchor.position.y - gap - extent.y)
	var below := ceilf(anchor.end.y + gap)
	if above >= bounds.position.y and above <= last.y:
		return Vector2(x, above)
	return Vector2(x, clampf(below, bounds.position.y, last.y))


static func rect_in(canvas: CanvasItem, target: Control) -> Rect2:
	var to_canvas := canvas.get_global_transform_with_canvas().affine_inverse()
	return to_canvas * target.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, target.size)


static func for_canvas(canvas: CanvasItem, anchor: Rect2, extent: Vector2, gap := GAP) -> Vector2:
	var viewport_to_canvas := canvas.get_global_transform_with_canvas().affine_inverse()
	var bounds := viewport_to_canvas * _viewport_bounds(canvas)
	var ancestor: Node = canvas
	while ancestor != null and not ancestor is Viewport:
		var control := ancestor as Control
		if control != null and control.clip_contents:
			bounds = bounds.intersection(rect_in(canvas, control))
		ancestor = ancestor.get_parent()
	return place(anchor, extent, bounds.grow(-MARGIN), gap)


static func _viewport_bounds(canvas: CanvasItem) -> Rect2:
	var viewport := canvas.get_viewport()
	var bounds := viewport.get_visible_rect()
	if viewport.has_meta(SURFACE):
		var surface := viewport.get_meta(SURFACE) as Control
		if is_instance_valid(surface):
			bounds = bounds.intersection(surface.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, surface.size))
	return bounds


## Keep Godot's tooltip hit testing, delay, themes and dismissal. Only place its measured popup.
static func on_node_added(node: Node, view: Control) -> void:
	if not node is PopupPanel or node.theme_type_variation != &"TooltipPanel":
		return
	var popup := node as PopupPanel
	var owner := popup.get_parent() as Control
	if owner == null or not view.is_ancestor_of(owner):
		return
	if popup.get_child_count() > 0:
		var label := popup.get_child(0) as Label
		if label != null and label.get_combined_minimum_size().x > MAX_TEXT_WIDTH:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = MAX_TEXT_WIDTH
	var update := _place_native.bind(popup, owner, owner.get_viewport().get_mouse_position())
	update.call_deferred()
	popup.size_changed.connect(update)


static func _place_native(popup: PopupPanel, owner: Control, pointer: Vector2) -> void:
	if not is_instance_valid(popup) or not is_instance_valid(owner) or not popup.visible:
		return
	var bounds := _viewport_bounds(owner)
	var anchor := (owner.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, owner.size)).intersection(bounds)
	# Scene-wide hit areas provide different descriptions under the cursor.
	if not anchor.has_area() or anchor.size.x > bounds.size.x * 0.5 or anchor.size.y > bounds.size.y * 0.5:
		anchor = Rect2(pointer, Vector2.ZERO)
	if not popup.is_embedded():
		var viewport_to_screen := owner.get_screen_transform() * owner.get_global_transform_with_canvas().affine_inverse()
		anchor = viewport_to_screen * anchor
		bounds = DisplayServer.screen_get_usable_rect(owner.get_window().current_screen)
	popup.position = Vector2i(place(anchor, Vector2(popup.size), bounds.grow(-MARGIN)))
