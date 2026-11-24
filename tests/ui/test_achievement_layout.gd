extends RefCounted
const Book = preload("res://scripts/views/achievement_page.gd")
const Model = preload("res://scripts/models/game_model.gd")
const Data = preload("res://scripts/models/game_data.gd")
func run(tree: SceneTree, check: Callable) -> void:
	var book = Book.new()
	book.size = Vector2(1080,440)
	tree.root.add_child(book)
	var model := Model.new()
	model.state.achievements=["camp_5"]
	book.render(model.achievement_snapshot())
	check.call(book.find_children("*","OptionButton",true,false).is_empty(),"achievements: redundant state dropdown is absent")
	check.call(book.summary.text=="%d/%d"%[model.achievement_snapshot().unlocked,model.achievement_snapshot().total] and book.overall.value==model.achievement_snapshot().unlocked and book.overall.get_parent()==book.summary.get_parent(),"achievements: left progress bar and compact counter share actual public completion data")
	check.call(book.cards.camp_5.badge.burst==0.0,"achievements: existing unlocks do not replay celebration specks on first display")
	model.state.achievements.append("camp_10")
	book.render(model.achievement_snapshot())
	check.call(book.cards.camp_10.badge.burst>0.0,"achievements: a newly earned unlock still receives its short celebration")
	await tree.process_frame
	await tree.process_frame
	check.call(book.sections.columns >= 4, "achievements: desktop width uses at least four compact columns")
	var visible_count := 0
	for card in book.cards.values():
		if book.scroll.get_global_rect().encloses(card.panel.get_global_rect()):
			visible_count += 1
	check.call(visible_count >= 12, "achievements: a 1080x440 page fits at least twelve complete cards")
	book.select_stage(2)
	var selected: Button=book.stage_boxes[2].button
	var active: StyleBoxFlat=selected.get_theme_stylebox("pressed")
	var resting: StyleBoxFlat=selected.get_theme_stylebox("normal")
	var contrast: float=(resting.bg_color.srgb_to_linear().get_luminance()+.05)/(active.bg_color.srgb_to_linear().get_luminance()+.05)
	check.call(selected.button_pressed and contrast>=3.0 and active.border_width_bottom>resting.border_width_bottom,"achievements: selected category has a distinct contrasting fill and physical underline")
	var dedicated: Dictionary={}
	for box in book.stage_boxes.values():dedicated[box.button.icon.resource_path]=true
	check.call(dedicated.size()==5 and dedicated.keys().all(func(path):return str(path).get_base_dir()=="res://assets/ui/icons/frames/achievement_categories" and str(path).get_file().begins_with("achievement_")),"achievements: five dedicated category artworks replace borrowed utility icons")
	var matching := true
	for card in book.cards.values():
		matching = matching and (card.panel.visible == (card.stage==2))
	check.call(matching, "achievements: stage tabs filter the shared grid without duplicate cards")
	book.select_stage(4)
	var protected := true
	for entry in Data.ACHIEVEMENTS:
		if not bool(entry.get("hidden",false)):
			continue
		var card: Dictionary = book.cards[str(entry.id)]
		if not card.badge.unlocked:
			protected = protected and not card.reward.visible and not card.bar.visible and not card.panel.tooltip_text.contains(str(entry.name))
	check.call(protected and not book.stage_boxes[4].button.tooltip_text.contains("/"), "achievements: undiscovered secrets hide identities, rewards and totals in every presentation")
	book.select_stage(0)
	var card: Dictionary = book.cards.first_party
	var hit_rect: Rect2 = card.panel.get_global_rect()
	card.panel.mouse_entered.emit()
	card.panel.grab_focus()
	await tree.create_timer(0.22).timeout
	check.call(card.panel.elevation > 0.99 and card.panel.surface.position.y < 0 and card.panel.get_global_rect()==hit_rect and card.panel.body.scale==Vector2.ONE, "achievements: floating paper lifts without changing typography scale or the focus/hit rectangle")
	card.panel.mouse_exited.emit()
	await tree.create_timer(0.22).timeout
	check.call(card.panel.has_focus() and card.panel.elevation == 0 and not card.panel.is_processing(), "achievements: leaving a focused card lowers the paper and stops hover processing")
	book.set_motion_enabled(false)
	check.call(not card.panel.is_processing() and card.panel.pointer==Vector2.ZERO and card.panel.stock.get_shader_parameter("motion_enabled")==0.0 and not card.badge.is_processing(), "achievements: reduced motion stops pointer light and badges together")
	book.size = Vector2(720,300)
	await tree.process_frame
	await tree.process_frame
	check.call(book.sections.columns==3 and book.scroll.get_h_scroll_bar().max_value <= book.scroll.get_h_scroll_bar().page, "achievements: a narrow page keeps three readable columns without horizontal overflow")
	book.free()
	await tree.process_frame
