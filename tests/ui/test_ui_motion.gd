extends RefCounted
const Motion = preload("res://scripts/views/shared/ui_motion.gd")

func run(tree: SceneTree, check: Callable) -> void:
	var previous_fps := Engine.max_fps
	var host := Control.new()
	tree.root.add_child(host)
	host.size = Vector2(400, 180)
	var bar := preload("res://scripts/views/expedition/expedition_hud_widgets.gd").TugOfWarBar.new()
	var celebration := preload("res://scripts/views/expedition/expedition_report_canvas.gd").TriumphBackdrop.new()
	host.add_child(bar)
	host.add_child(celebration)
	check.call(not bar.is_processing() and not celebration.is_processing(), "idle expedition overlays start asleep")
	bar.set_boss_health(true, 20.0, 100.0)
	celebration.set_active(true)
	check.call(bar.is_processing() and celebration.is_processing(), "visible low-health pulse and victory backdrop animate")
	host.hide()
	check.call(not bar.is_processing() and not celebration.is_processing(), "hiding the page stops both expedition overlays")
	host.show()
	check.call(bar.is_processing() and celebration.is_processing(), "returning to the page resumes active expedition overlays")
	bar.set_motion_enabled(false)
	celebration.set_active(false)
	check.call(not bar.is_processing() and not celebration.is_processing(), "disabled expedition effects stop frame callbacks")
	bar.free()
	celebration.free()
	var button := Button.new()
	button.text = "Action"
	button.size = Vector2(120, 36)
	host.add_child(button)
	var label := Label.new()
	label.text = "12 / 24"
	label.position = Vector2(0, 50)
	label.modulate = Color(0.7, 0.7, 0.7, 1)
	label.self_modulate = Color(0.9, 0.85, 0.8, 1)
	host.add_child(label)
	var motion := Motion.new()
	host.add_child(motion)
	var open := [false]
	motion.configure(host, func(): return open[0])
	motion._bind(button)
	check.call(button.get_signal_connection_list("button_down").size() == 1, "feedback registration cannot duplicate button hooks")
	var original_scale := button.scale
	var original_position := button.position
	var actions := [0]
	button.pressed.connect(func(): actions[0] += 1)
	button.button_down.emit()
	button.pressed.emit()
	check.call(actions[0] == 1 and Engine.max_fps == 60, "click is immediate and wakes responsive rendering without delaying the action")
	var effect: Node2D = button.get_meta("ui_motion_effect")
	check.call(effect.click_amount == 1.0 and host.find_children("*", "Control", true, false).size() == 2, "feedback is visible immediately and adds no mouse-blocking controls")
	for index in 5:
		effect.hover_to(index % 2 == 0)
	var original_color := label.self_modulate
	motion.reveal(label)
	motion.pulse(label)
	motion.reveal(label)
	motion.set_enabled(false)
	check.call(label.self_modulate == original_color and effect.hover_amount == 0 and effect.click_amount == 0, "reduce motion cancels transitions and restores their exact original colors immediately")
	await tree.create_timer(0.3).timeout
	check.call(label.self_modulate == original_color and label.modulate == Color(0.7, 0.7, 0.7, 1), "cancelled tweens cannot later change restored opacity or locked-character tints")
	check.call(button.scale == original_scale and button.position == original_position, "feedback preserves pixel typography, hit areas and container layout")
	motion.set_enabled(true)
	button.disabled = true
	button.button_down.emit()
	check.call(effect.click_amount == 0, "disabled actions cannot play a successful press response")
	var dynamic := Button.new()
	host.add_child(dynamic)
	await tree.process_frame
	check.call(dynamic.has_meta("ui_motion_bound"), "dynamically created actions receive the same feedback")
	motion.reveal(dynamic)
	dynamic.free()
	check.call(motion.fades.is_empty(), "removing a control during a transition releases its tween and fade state")
	motion.reveal(label)
	motion.reveal(label)
	await tree.create_timer(0.25).timeout
	check.call(label.self_modulate == original_color and motion.fades.is_empty(), "rapid repeated transitions settle cleanly without stacking or leaving transparent content")
	host.hide()
	motion.reveal(label)
	check.call(motion.fades.is_empty() and label.self_modulate == original_color, "hidden UI cannot start pointless transitions")
	host.show()
	motion._settle_framerate()
	check.call(Engine.max_fps == 30, "idle camp returns to its low-power frame limit")
	open[0] = true
	motion._settle_framerate()
	check.call(Engine.max_fps == 60, "open management and dialog windows keep the responsive frame limit")
	host.free()
	# Surface shaders belong to paper draw commands, never inherited text/sprites.
	var panel := PanelContainer.new()
	panel.size = Vector2(500, 300)
	tree.root.add_child(panel)
	var caption := Label.new()
	caption.text = "清晰的文字"
	panel.add_child(caption)
	var surfaces := preload("res://scripts/views/shared/ui_surface_effects.gd").new()
	panel.add_child(surfaces)
	surfaces.configure(panel)
	check.call(panel.material is ShaderMaterial and caption.material == null and not caption.use_parent_material, "paper shading leaves child typography on its original material")
	panel.size = Vector2(620, 360)
	check.call(panel.material.get_shader_parameter("surface_size") == panel.size, "paper grain follows resized panel dimensions")
	surfaces.set_enabled(false)
	check.call(panel.material.get_shader_parameter("motion_enabled") == 0.0, "reduce motion stops shader light and dust while retaining static paper grain")
	var extra := PanelContainer.new()
	panel.add_child(extra)
	await tree.process_frame
	check.call(extra.material is ShaderMaterial and extra.material.get_shader_parameter("motion_enabled") == 0.0, "new panels inherit the current reduced-motion preference")
	surfaces.set_enabled(true)
	check.call(panel.material.get_shader_parameter("motion_enabled") == 1.0 and extra.material.get_shader_parameter("motion_enabled") == 1.0, "reenabling motion updates all existing surface materials")
	panel.free()
	var card_host := Control.new()
	tree.root.add_child(card_host)
	var card := preload("res://scripts/views/shared/character_card.gd").new()
	var neighbor := preload("res://scripts/views/shared/character_card.gd").new()
	card_host.add_child(card)
	card_host.add_child(neighbor)
	card.size = Vector2(100,150)
	neighbor.position.x = 120
	neighbor.size = card.size
	var hit_rect := card.get_global_rect()
	card.set_pressed_no_signal(true)
	card._sync_state()
	await tree.create_timer(0.22).timeout
	check.call(card.elevation > 0.59 and card.surface.position.y < 0 and card.get_global_rect() == hit_rect and card.scale == Vector2.ONE, "floating card: visual lift preserves the original hit and drag rectangle")
	var empty_chrome := true
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		empty_chrome = empty_chrome and card.get_theme_stylebox(state) is StyleBoxEmpty
	check.call(empty_chrome and card.paper.material is ShaderMaterial and card.shadow.material is ShaderMaterial, "floating card: shaders preserve the independent paper surface")
	check.call(neighbor.elevation == 0.0 and neighbor.stock_material != card.stock_material, "floating card: selected lighting does not leak into neighboring cards")
	var own_motion := Motion.new()
	card_host.add_child(own_motion)
	own_motion.configure(card_host,func(): return true)
	own_motion._press(card)
	check.call(not card.has_meta("ui_motion_effect"), "floating card: generic border glow cannot cover its independent surface")
	card.pointer = Vector2(0.7,0.3)
	card.set_motion_enabled(false)
	check.call(card.surface.rotation == 0.0 and card.pointer == Vector2.ZERO and not card.is_processing() and card.art_material.get_shader_parameter("motion_enabled") == 0.0, "floating card: reduced motion immediately stops pointer tilt and shader motion")
	check.call(is_equal_approx(card.elevation,0.6) and card.selection_mark.visible and card.surface.mouse_filter == Control.MOUSE_FILTER_IGNORE and card.shadow.mouse_filter == Control.MOUSE_FILTER_IGNORE, "floating card: quiet depth and a stable selection marker pass input through")
	card.disabled = true
	card._sync_state()
	check.call(card.elevation == 0.0 and card._get_drag_data(Vector2.ZERO) == null and not card.is_processing(), "floating card: a disabled card cannot retain lift, tilt or start a drag")
	card_host.free()
	Engine.max_fps = previous_fps
