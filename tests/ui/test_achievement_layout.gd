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
	check.call(dedicated.size()==Data.ACHIEVEMENT_STAGES.size()+1 and dedicated.keys().all(func(path):return str(path).get_base_dir()=="res://assets/ui/icons/frames/achievement_categories" and str(path).get_file().begins_with("achievement_")),"achievements: all dedicated category artworks replace borrowed utility icons")
	book.select_stage(5)
	var almanac_vis := 0
	for card in book.cards.values():
		if card.panel.visible:
			almanac_vis += 1
	check.call(book.stage_boxes.has(5) and almanac_vis == 10 and book.stage_label.text == "岁时风物", "achievements: dedicated 岁时风物 category filters all 10 calendar, weather, solar-term, and festival achievements")
	book.select_stage(2)
	var matching := true
	for card in book.cards.values():
		matching = matching and (card.panel.visible == (card.stage==2))
	check.call(matching, "achievements: stage tabs filter the shared grid without duplicate cards")
	book.select_stage(4)
	var protected := true
	for entry in Data.ACHIEVEMENTS:
		if not bool(entry.get("hidden",false)):
			continue
		var secret_card: Dictionary = book.cards[str(entry.id)]
		if not secret_card.badge.unlocked:
			protected = protected and not secret_card.column.visible and not secret_card.title.visible and not secret_card.description.visible and not secret_card.status.visible and secret_card.status.text == "尚未发现" and not secret_card.reward.visible and not secret_card.bar.visible and not secret_card.panel.tooltip_text.contains(str(entry.name))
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
	book.size = Vector2(1320, 660)
	await tree.process_frame
	await tree.process_frame
	book.select_stage(0)
	await tree.process_frame
	await tree.process_frame
	var base_row0: Array = []
	for child in book.sections.get_children():
		if child.visible and not child.has_meta("grid_spacer") and child.position.y < 10.0:
			base_row0.append(Rect2(child.position, child.size))
	book.select_stage(1)
	await tree.process_frame
	await tree.process_frame
	var stage1_row0: Array = []
	for child in book.sections.get_children():
		if child.visible and not child.has_meta("grid_spacer") and child.position.y < 10.0:
			stage1_row0.append(Rect2(child.position, child.size))
	var stage1_total := 0
	for stage_card in book.cards.values():
		if int(stage_card.stage) == 1:
			stage1_total += 1
	var uniform_spacing := base_row0.size() == 5 and stage1_row0.size() == mini(5, stage1_total)
	for idx in mini(stage1_row0.size(), base_row0.size()):
		uniform_spacing = uniform_spacing and stage1_row0[idx].is_equal_approx(base_row0[idx])
	check.call(uniform_spacing, "achievements: stage 1 (%d items) preserves identical card widths and horizontal spacing as 5-column categories" % stage1_total)
	book.size = Vector2(1100, 660)
	await tree.process_frame
	await tree.process_frame

	# Verify interactive claim animation, floating VFX, sound signals, card-click ergonomics, and reduce-motion cleanup.
	book.set_motion_enabled(true)
	var claimed_ids: Array = []
	var sounds: Array = []
	book.claim_requested.connect(func(id: String): claimed_ids.append(id))
	book.sound_requested.connect(func(kind: String): sounds.append(kind))
	model.member_by_id("knight").level = 5
	model._check_achievements()
	book.render(model.achievement_snapshot())
	await tree.process_frame
	check.call(book.cards.level_5.footer.visible and book.cards.level_5.claim.visible and book.cards.level_5.reward.visible and not book.cards.level_5.bar.visible, "achievements: pending plaques foreground reward and claim button while omitting the redundant full progress bar")
	check.call(book.cards.first_party.bar.visible and book.cards.first_party.status.visible and book.cards.first_party.status.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT, "achievements: in-progress plaques right-align progress counters flush with the card edge above the progress bar")
	book.select_stage(1, true)
	check.call(sounds.has("ema_tap") and book.stage_label.text == "扎下营盘", "achievements: selecting category tab interactively emits wood tap sound and updates stage caption")
	book.cards.level_5.panel.card_clicked.emit()
	check.call(claimed_ids == ["level_5"] and sounds.has("claim_celebrate"), "achievements: clicking a claimable ema plaque requests claim and plays ceremonial chime")
	model.execute("claim_achievement", "level_5")
	book.render(model.achievement_snapshot())
	check.call(not book.cards.level_5.bar.visible and not book.cards.level_5.footer.visible and not book.cards.level_5.reward.visible and not book.cards.level_5.status.visible and book.cards.level_5.column.alignment == BoxContainer.ALIGNMENT_CENTER and book.cards.level_5.bar.value == book.cards.level_5.bar.max_value and book.cards.level_5.status.text == "已领取" and book.cards.level_5.panel.tooltip_text.contains("已领取"), "achievements: claimed keepsake plaques center title and description while keeping reward and progress data in tooltips")
	check.call(book.cards.level_5.panel._get_tooltip(Vector2.ZERO) == "" and book.cards.level_5.panel.tooltip_text.contains("已领取"), "achievements: newly claimed plaque briefly mutes live hover tooltip without clearing tooltip data")
	check.call(book.cards.level_5.badge.burst > 0.0 and book.cards.level_5.panel._claim_flash > 0.0 and not book._popups.is_empty() and not book._particles.is_empty(), "achievements: claiming triggers seal flash, badge burst, floating reward popup and particles")
	book.set_motion_enabled(false)
	check.call(book.cards.level_5.badge.burst == 0.0 and book.cards.level_5.panel._claim_flash == 0.0 and book._popups.is_empty() and book._particles.is_empty() and not book.is_processing(), "achievements: reduced motion immediately clears active claim VFX and stops processing")

	model.state.metals = Data.METAL_CAP
	for member in model.state.roster:
		member.level = 10
	model._check_achievements()
	book.render(model.achievement_snapshot())
	sounds.clear()
	claimed_ids.clear()
	book.cards.all_level_10.panel.card_clicked.emit()
	check.call(claimed_ids.is_empty() and sounds == ["locked_thud"] and book.cards.all_level_10.claim.mouse_filter == Control.MOUSE_FILTER_IGNORE and book.cards.all_level_10.panel.tooltip_text.contains("秘银"), "achievements: full-mithril blocked plaques pass clicks through disabled buttons for locked thud and mute reward emphasis")

	# Verify 2D grid keyboard navigation, focus auto-advance, wake sway, and 15/15 public completion ritual.
	book.select_stage(0)
	await tree.process_frame
	var ordered: Array[Dictionary] = book._visible_cards_in_order()
	ordered[0].panel.grab_focus()
	sounds.clear()
	var ev_right := InputEventKey.new()
	ev_right.pressed = true
	ev_right.keycode = KEY_RIGHT
	ordered[0].panel._gui_input(ev_right)
	var after_right: Control = book.get_window().gui_get_focus_owner()
	var ev_down := InputEventKey.new()
	ev_down.pressed = true
	ev_down.keycode = KEY_DOWN
	after_right._gui_input(ev_down)
	var after_down: Control = book.get_window().gui_get_focus_owner()
	check.call(after_right == ordered[1].panel and after_down == ordered[1 + book.sections.columns].panel and sounds.count("focus_tick") == 2, "achievements: 2D arrow navigation moves focus across grid columns and rows with wood tick sound")

	model.state.metals = 0
	var public_ids: Array[String] = []
	for entry in Data.ACHIEVEMENTS:
		if not bool(entry.get("hidden", false)):
			public_ids.append(str(entry.id))
	model.state.achievements = public_ids
	model.state.pending_achievement_rewards = ["camp_5", "all_level_10"]
	book.render(model.achievement_snapshot())
	book.show_pending_reward()
	await tree.process_frame
	check.call(book._public_complete and book.summary.text == "%d/%d" % [public_ids.size(), public_ids.size()] and book.selected_stage == 0, "achievements: full public completion displays 15/15 status and show_pending_reward targets the all-items rack")
	book.select_stage(4)
	sounds.clear()
	var ev_jump := InputEventMouseButton.new()
	ev_jump.pressed = true
	ev_jump.button_index = MOUSE_BUTTON_LEFT
	book.progress_box.gui_input.emit(ev_jump)
	await tree.process_frame
	var first_cursor: int = book._pending_jump_cursor
	book.progress_box.gui_input.emit(ev_jump)
	await tree.process_frame
	check.call(book.selected_stage == 0 and first_cursor == 1 and book._pending_jump_cursor == 0 and sounds.count("ema_tap") == 2 and book.progress_box.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "achievements: clicking PublicProgress repeatedly cycles cleanly across multiple pending rewards")
	book.cards.camp_5.panel.grab_focus()
	sounds.clear()
	claimed_ids.clear()
	var ev_enter := InputEventKey.new()
	ev_enter.pressed = true
	ev_enter.keycode = KEY_ENTER
	book.cards.camp_5.panel._gui_input(ev_enter)
	check.call(claimed_ids == ["camp_5"], "achievements: pressing Enter on a focused claimable plaque triggers claim")
	model.execute("claim_achievement", "camp_5")
	book.render(model.achievement_snapshot())
	check.call(book.get_window().gui_get_focus_owner() == book.cards.all_level_10.panel and not sounds.has("milestone_chime"), "achievements: claiming advances focus to the next pending plaque without firing completion chime early")
	sounds.clear()
	model.execute("claim_achievement", "all_level_10")
	book.render(model.achievement_snapshot())
	check.call(sounds.has("milestone_chime"), "achievements: claiming the final pending plaque at 15/15 completion emits milestone_chime")

	# Verify unlocked secret styling, 2-line wrapped descriptions, secret discovered counter (without "/"), keyboard-only focus ring, and Q/E tab cycling.
	book.set_motion_enabled(true)
	var all_with_secrets: Array = public_ids.duplicate()
	all_with_secrets.append_array(["lone_wolf", "even_keel"])
	model.state.achievements = all_with_secrets
	model.state.pending_achievement_rewards = []
	book.render(model.achievement_snapshot())
	book.select_stage(4)
	await tree.process_frame
	await tree.process_frame
	check.call(book.stage_label.text == "秘闻 · 已识 2 桩" and not book.stage_label.text.contains("/"), "achievements: secret stage caption displays discovered count without leaking total")
	check.call(book.cards.even_keel.panel.secret_state and book.cards.even_keel.description.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and book.cards.even_keel.description.max_lines_visible == 2 and book.cards.even_keel.description.get_line_count() <= 2, "achievements: unlocked secret plaque enables secret styling and wraps long descriptions cleanly within two lines")
	check.call(not book.cards.camp_5.badge.is_processing(), "achievements: resting unlocked badges stay calm without continuous idle processing")
	var ev_mouse := InputEventMouseButton.new()
	ev_mouse.pressed = true
	ev_mouse.button_index = MOUSE_BUTTON_LEFT
	book._input(ev_mouse)
	check.call(not book.cards.even_keel.panel.keyboard_focus_visible, "achievements: mouse interaction hides keyboard focus ring so clicks leave no stray outline")
	sounds.clear()
	var ev_e := InputEventKey.new()
	ev_e.pressed = true
	ev_e.keycode = KEY_E
	book._input(ev_e)
	var after_e: int = book.selected_stage
	var ev_q := InputEventKey.new()
	ev_q.pressed = true
	ev_q.keycode = KEY_Q
	book._input(ev_q)
	check.call(after_e == 0 and book.selected_stage == 4 and sounds.count("ema_tap") == 2, "achievements: Q and E keys cycle category wooden tags with tap audio")
	sounds.clear()
	book.cards.bare_hands.panel.card_clicked.emit()
	book.cards.even_keel.panel.card_clicked.emit()
	check.call(sounds == ["ema_blind_tap", "ema_tap"] and book.progress_box.mouse_default_cursor_shape == Control.CURSOR_ARROW and float(book.cards.even_keel.panel.shade.get_shader_parameter("shadow_strength")) > 1.5, "achievements: blind secrets emit hollow cedar tap distinct from regular plaques and plaques use cedar AO shadows")

	book.size = Vector2(720,300)
	await tree.process_frame
	await tree.process_frame
	check.call(book.sections.columns==3 and book.scroll.get_h_scroll_bar().max_value <= book.scroll.get_h_scroll_bar().page, "achievements: a narrow page keeps three readable columns without horizontal overflow")
	book.free()
	await tree.process_frame
