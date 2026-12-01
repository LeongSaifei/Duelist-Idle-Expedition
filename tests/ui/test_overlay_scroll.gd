extends RefCounted
const Overlay = preload("res://scripts/views/shared/widgets/overlay_scroll_container.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var view := Overlay.new()
	view.size = Vector2(200, 100)
	var content := Button.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(100, 400)
	view.add_child(content)
	tree.root.add_child(view)
	await tree.process_frame
	await tree.process_frame
	var vertical: VScrollBar = view.get_node("ScrollOverlay/VerticalOverlay")
	var horizontal: HScrollBar = view.get_node("ScrollOverlay/HorizontalOverlay")
	check.call(not vertical.visible and content.size.x == view.size.x, "overlay: idle content uses the full viewport width")

	var wheel := InputEventMouseButton.new()
	wheel.position = Vector2(60, 50)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	tree.root.push_input(wheel, true)
	wheel.pressed = false
	tree.root.push_input(wheel, true)
	check.call(view.scroll_vertical > 0 and vertical.visible and not horizontal.visible, "overlay: wheel scroll reveals only overflowing axes")
	check.call(content.size.x == view.size.x and vertical.get_rect().end.x == view.size.x, "overlay: the visible handle sits over the content edge")

	var pan := InputEventPanGesture.new()
	pan.position = vertical.get_global_rect().get_center()
	pan.delta = Vector2(0, 1)
	var before_pan := view.scroll_vertical
	tree.root.push_input(pan, true)
	check.call(view.scroll_vertical > before_pan, "overlay: trackpad gestures keep scrolling over the visible handle")

	view.scroll_vertical = 1
	var thumb_point := Vector2(vertical.position.x + vertical.size.x / 2, vertical.position.y + 8)
	var hover := InputEventMouseMotion.new()
	hover.position = thumb_point
	tree.root.push_input(hover, true)
	var click := InputEventMouseButton.new()
	click.position = thumb_point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	tree.root.push_input(click, true)
	var motion := InputEventMouseMotion.new()
	motion.position = thumb_point + Vector2(0, 24)
	motion.relative = Vector2(0, 24)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	tree.root.push_input(motion, true)
	await tree.create_timer(1.15).timeout
	check.call(view.scroll_vertical > 1 and vertical.visible and vertical.self_modulate.a == 1.0, "overlay: dragging moves the content and a held handle stays visible")
	click.pressed = false
	click.position = motion.position
	tree.root.push_input(click, true)
	await tree.create_timer(0.85).timeout
	check.call(vertical.visible and vertical.self_modulate.a < 1.0, "overlay: the released handle fades after inactivity")
	await tree.create_timer(0.3).timeout
	check.call(not vertical.visible and content.size.x == view.size.x, "overlay: the hidden handle releases the hit area without reflow")

	hover.position = view.get_global_rect().get_center()
	if DisplayServer.get_name() != "headless":
		tree.root.warp_mouse(hover.position)
		await tree.process_frame
		await tree.process_frame
	tree.root.push_input(hover, true)
	hover.position = thumb_point
	tree.root.push_input(hover, true)
	check.call(vertical.visible, "overlay: moving back to the edge reveals the handle for dragging")

	content.custom_minimum_size = Vector2(400, 300)
	await tree.process_frame
	await tree.process_frame
	view.scroll_horizontal = 200
	view.scroll_vertical = 200
	check.call(horizontal.visible and vertical.visible and horizontal.page == view.size.x and vertical.page == view.size.y, "overlay: both axes can reach their ends with full-size pages")
	content.custom_minimum_size = Vector2(40, 40)
	await tree.process_frame
	await tree.process_frame
	check.call(not horizontal.visible and not vertical.visible, "overlay: handles disappear immediately when content fits")
	view.free()
