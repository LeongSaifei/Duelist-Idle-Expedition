extends RefCounted
const Book = preload("res://scripts/views/codex/achievement_page.gd")
const Contract = preload("res://scripts/contracts/achievement_contract.gd")
const UiAudio = preload("res://scripts/views/shared/audio/ui_audio.gd")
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
	var snapshot := model.achievement_snapshot()
	var total := int(snapshot.total) + int(snapshot.secret_total)
	check.call(book.summary.text == "%d/%d" % [int(snapshot.unlocked), total]
		and book.overall.value == int(snapshot.unlocked) and book.overall.max_value == total
		and book.overall.get_parent() == book.summary.get_parent(),
		"achievements: the tally and bar count the whole catalog")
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
	var long_card: Dictionary = book.cards.npc_meet_all
	var description: Label = long_card.description
	check.call(description.get_line_count() >= 2 and description.get_visible_line_count() == description.get_line_count()
		and _unclaimed_content_is_centered(long_card),
		"achievements: the NPC collection condition wraps in full above its progress footer")
	var original_description := description.text
	description.text = original_description.repeat(4)
	for frame in 4:
		await tree.process_frame
	check.call(description.get_line_count() > 2 and description.get_visible_line_count() == description.get_line_count()
		and long_card.panel.get_global_rect().encloses(long_card.footer.get_global_rect()),
		"achievements: the plaque grows beyond two lines and keeps the progress footer inside")
	description.text = original_description
	book.select_stage(2)
	var selected: Button=book.stage_boxes[2].button
	var active: StyleBoxFlat=selected.get_theme_stylebox("pressed")
	var resting: StyleBoxFlat=selected.get_theme_stylebox("normal")
	var contrast: float=(resting.bg_color.srgb_to_linear().get_luminance()+.05)/(active.bg_color.srgb_to_linear().get_luminance()+.05)
	check.call(selected.button_pressed and contrast>=3.0 and active.border_width_bottom>resting.border_width_bottom,"achievements: selected category has a distinct contrasting fill and physical underline")
	var dedicated := {}
	var uses_registered_art := true
	for stage in book.stage_boxes:
		var icon: Texture2D = book.stage_boxes[stage].button.icon
		var surface := &"dark_color" if stage == 2 else &"light"
		uses_registered_art = uses_registered_art and icon == UIIcons.achievement_category(stage, 24, surface)
		dedicated[icon.get_image().get_data()] = true
	check.call(uses_registered_art and dedicated.size() == Data.ACHIEVEMENT_STAGES.size() + 1
		and selected.icon.get_meta("icon_surface", &"light") == &"dark_color",
		"achievements: categories display distinct registered 24px icons on both surfaces")
	book.select_stage(5)
	var almanac_vis := 0
	for card in book.cards.values():
		if card.panel.visible:
			almanac_vis += 1
	check.call(book.stage_boxes.has(5) and almanac_vis == 13 and book.stage_label.text == "岁时风物", "achievements: dedicated 岁时风物 category filters all 13 calendar, weather, solar-term, synoptic-spell, and seasonal-item achievements")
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
		if secret_card.badge.is_masked():
			protected = protected and secret_card.panel.is_masked() and not secret_card.column.visible and not secret_card.title.visible and not secret_card.description.visible and not secret_card.status.visible and secret_card.status.text == "尚未发现" and not secret_card.reward.visible and not secret_card.bar.visible and not secret_card.panel.tooltip_text.contains(str(entry.name))
	check.call(protected and not book.stage_boxes[4].button.tooltip_text.contains("/"), "achievements: undiscovered secrets hide identities, rewards and totals in every presentation")
	book.select_stage(0)
	for frame in 3:
		await tree.process_frame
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
	check.call(not card.panel.is_processing() and card.panel.pointer==Vector2.ZERO and preload("res://scripts/views/shared/rendering/ui_motion.gd").global_motion_enabled()==0.0 and not card.badge.is_processing(), "achievements: reduced motion stops pointer light and badges together")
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
	await tree.process_frame
	check.call(_unclaimed_content_is_centered(book.cards.first_party), "achievements: progressing plaques center all three sections with equal gaps")
	check.call(_unclaimed_content_is_centered(book.cards.level_5), "achievements: claimable plaques center all three sections with equal gaps")
	book.select_stage(1, true)
	check.call(sounds.has("ema_tap") and book.stage_label.text == "扎下营盘", "achievements: selecting category tab interactively emits wood tap sound and updates stage caption")
	book.cards.level_5.panel.card_clicked.emit()
	check.call(claimed_ids == ["level_5"] and sounds.has("claim_celebrate"), "achievements: clicking a claimable ema plaque requests claim and plays ceremonial chime")
	model.execute("claim_achievement", "level_5")
	book.render(model.achievement_snapshot())
	check.call(not book.cards.level_5.bar.visible and not book.cards.level_5.footer.visible and not book.cards.level_5.reward.visible and not book.cards.level_5.status.visible and book.cards.level_5.column.alignment == BoxContainer.ALIGNMENT_CENTER and book.cards.level_5.bar.value == book.cards.level_5.bar.max_value and book.cards.level_5.status.text == "已领取" and book.cards.level_5.panel.tooltip_text.is_empty(), "achievements: claimed keepsake plaques center title and description without a hover popup")
	check.call(book.cards.level_5.panel.get_tooltip(Vector2.ZERO) == "" and book.cards.level_5.panel.tooltip_text.is_empty(), "achievements: claimed plaques have no tooltip")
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
	check.call(claimed_ids.is_empty() and sounds == ["locked_thud"] and book.cards.all_level_10.claim.mouse_filter == Control.MOUSE_FILTER_IGNORE and book.cards.all_level_10.claim.text == "秘银已满", "achievements: full-mithril blocked plaques pass clicks through disabled buttons for locked thud and mute reward emphasis")

	# Verify 2D grid keyboard navigation, focus auto-advance, wake sway, and 15/15 public completion ritual.
	book.select_stage(0)
	await tree.process_frame
	await tree.process_frame
	check.call(_unclaimed_content_is_centered(book.cards.all_level_10), "achievements: blocked plaques center all three sections with equal gaps")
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
	check.call(book.summary.text == "%d/%d" % [public_ids.size(), total]
		and is_equal_approx(book._bar_target_ratio, float(public_ids.size()) / total)
		and book.get_selected_stage() == Contract.STAGE_ALL and book.has_pending_rewards(),
		"achievements: pending rewards count as completed and the bar stays proportional to the whole catalog")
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
	check.call(sounds.has(Contract.SOUND_MILESTONE) and not book.has_pending_rewards(), "achievements: claiming the final pending plaque at full public completion emits milestone_chime")
	check.call(Contract.VALID_SOUNDS.all(func(kind): return UiAudio.ACHIEVEMENT_VOLUME_DB.has(kind)), "achievements: ui_audio centralizes volume presets for every contracted achievement sound")
	check.call(UiAudio.HOVER_GLIDE_PITCHES.size() >= 4 and int(UiAudio.KIND_COOLDOWN_MS.get("ema_hover", 999)) <= 50 and int(UiAudio.KIND_COOLDOWN_MS.get("focus_tick", 999)) <= 35, "achievements: hover and focus Foley use tight responsive cooldowns with gentle glide pitch progression")

	# Verify unlocked secret styling, 2-line wrapped descriptions, plain secret category caption, keyboard-only focus ring, and Q/E tab cycling.
	book.set_motion_enabled(true)
	var all_with_secrets: Array = public_ids.duplicate()
	all_with_secrets.append_array(["lone_wolf", "even_keel"])
	model.state.achievements = all_with_secrets
	model.state.pending_achievement_rewards = []
	book.render(model.achievement_snapshot())
	book.select_stage(4)
	await tree.process_frame
	await tree.process_frame
	check.call(book.stage_label.text == "秘闻", "achievements: secret stage caption shows only the category name even after discovery")
	check.call(book.cards.even_keel.panel.secret_state and book.cards.even_keel.description.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
		and book.cards.even_keel.description.max_lines_visible == -1,
		"achievements: discovered secrets also support full wrapped descriptions")
	check.call(book.summary.text == "%d/%d" % [all_with_secrets.size(), total] and book.overall.value == all_with_secrets.size()
		and is_equal_approx(book._bar_target_ratio, float(all_with_secrets.size()) / total),
		"achievements: discovering secrets advances the same counter and bar")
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
	book.handle_shortcut(ev_e, book.get_viewport())
	var after_e: int = book.selected_stage
	var ev_q := InputEventKey.new()
	ev_q.pressed = true
	ev_q.keycode = KEY_Q
	book.handle_shortcut(ev_q, book.get_viewport())
	check.call(after_e == 0 and book.selected_stage == 4 and sounds.count("ema_tap") == 2, "achievements: Q and E keys cycle category wooden tags with tap audio")
	sounds.clear()
	book.cards.bare_hands.panel.card_clicked.emit()
	book.cards.even_keel.panel.card_clicked.emit()
	check.call(sounds == ["ema_blind_tap", "ema_tap"] and book.progress_box.mouse_default_cursor_shape == Control.CURSOR_ARROW and float(book.cards.even_keel.panel.shade.get_shader_parameter("shadow_strength")) > 1.5, "achievements: blind secrets emit hollow cedar tap distinct from regular plaques and plaques use cedar AO shadows")

	# Verify natural cedar slat variation across blind plaques + zero-allocation stylebox reuse on no-op apply_state.
	var blind_a = book.cards.bare_hands.panel
	var blind_b = book.cards.carry.panel
	var style_before = blind_a._plaque_style
	blind_a.apply_state(Contract.PlaqueState.MASKED, true)
	check.call(blind_a._plaque_style == style_before and blind_a.grain_variant != blind_b.grain_variant and blind_a._plaque_style.bg_color != blind_b._plaque_style.bg_color, "achievements: blind plaques vary naturally in cedar grain tone while reusing their plaque stylebox")

	# Verify switching category immediately clears active claim VFX popups/particles so they never linger over wrong cards.
	book.select_stage(4)
	await tree.process_frame
	book._spawn_claim_vfx(book.cards.even_keel.panel, "木材 ×300", {"wood": 300}, true)
	var vfx_before_switch: int = book._popups.size() + book._particles.size()
	book.select_stage(0)
	await tree.process_frame
	check.call(vfx_before_switch > 0 and book._popups.is_empty() and book._particles.is_empty(), "achievements: switching category clears active claim popups and particles")

	# Verify focus_default_card silently focuses the first visible plaque when no rewards are pending, and show_pending_reward focuses + scrolls lower pending plaques into view.
	book.select_stage(1)
	await tree.process_frame
	book._set_keyboard_nav_active(false)
	book.focus_default_card(false)
	check.call(book.get_window().gui_get_focus_owner() == book.cards.first_party.panel and not book.cards.first_party.panel.keyboard_focus_visible, "achievements: opening hall with no pending rewards silently focuses first visible plaque without stray focus ring")
	model.state.achievements.append("all_weathers")
	model.state.pending_achievement_rewards = ["all_weathers"]
	book.set_motion_enabled(false)
	book.render(model.achievement_snapshot())
	book.show_pending_reward(false)
	await tree.process_frame
	await tree.process_frame
	check.call(book.get_window().gui_get_focus_owner() == book.cards.all_weathers.panel and book.scroll.scroll_vertical > 0, "achievements: show_pending_reward silently focuses and scrolls lower pending plaques into view")
	book.set_motion_enabled(true)
	# Verify tactile directional hover impulse & reduced-motion immediate reset.
	var tap_panel = book.cards.first_party.panel
	tap_panel._play_hover_impulse(1.0)
	tap_panel._animate_press_dip(2.2)
	check.call(tap_panel._impulse_tween != null and tap_panel._tap_tween != null, "achievements: hover entry impulse and crisp press dip activate under normal motion")
	book.set_motion_enabled(false)
	check.call(tap_panel._impulse_tween == null and tap_panel._tap_tween == null and tap_panel._hover_impulse == 0.0 and tap_panel._press_dip == 0.0, "achievements: reduced motion cancels hover impulse and press dip cleanly")
	book.set_motion_enabled(true)

	book.select_stage(1)
	await tree.process_frame
	book.set_motion_enabled(true)
	sounds.clear()
	book.stage_boxes[2].button.mouse_entered.emit()
	book.stage_boxes[1].button.mouse_entered.emit()
	check.call(sounds == ["ema_hover"], "achievements: hovering an unselected category tag plays soft wood hover while active tag stays quiet")
	book.cards.first_party.claim.button_down.emit()
	await tree.create_timer(0.06).timeout
	var dipped: float = book.cards.first_party.panel._press_dip
	book.cards.first_party.claim.button_up.emit()
	await tree.create_timer(0.14).timeout
	check.call(dipped > 1.5 and absf(book.cards.first_party.panel._press_dip) < 0.05, "achievements: pressing the nested claim button immediately depresses and springs back the entire ema plaque")

	# Regression 1: _vfx_overlay is detached from VBoxContainer layout and veranda neighbors never overlap Ema scroll rect.
	book.size = Vector2(1100, 660)
	book.present_npcs(model.snapshot())
	await tree.process_frame
	await tree.process_frame
	var scroll_rect: Rect2 = book.scroll.get_global_rect()
	var npc_overlaps_scroll := false
	for actor in book.shrine_neighbors.actors:
		var hit_ctrl: Control = actor.get("hit_ctrl")
		if is_instance_valid(hit_ctrl) and scroll_rect.intersects(hit_ctrl.get_global_rect()):
			npc_overlaps_scroll = true
	check.call(book.get_child_count() == 2 and book.veranda_floor.visible and book.shrine_neighbors.visible and not npc_overlaps_scroll, "achievements: veranda deck grounds shrine neighbors strictly below the scroll rect with zero plaque overlap or click hijacking")

	# Regression 2: ClaimReward has FOCUS_NONE and hovering from plaque onto ClaimReward never drops lift or double-fires hover audio.
	book.select_stage(0)
	model.state.achievements = ["camp_5"]
	model.state.pending_achievement_rewards = ["camp_5"]
	book.render(model.achievement_snapshot())
	await tree.process_frame
	var pend_card: Dictionary = book.cards.camp_5
	sounds.clear()
	pend_card.panel.mouse_entered.emit()
	pend_card.claim.mouse_entered.emit()
	pend_card.panel.mouse_exited.emit()
	var stayed_hovered: bool = pend_card.panel.hovered
	pend_card.panel.mouse_entered.emit()
	pend_card.claim.mouse_exited.emit()
	var hover_audio_count: int = sounds.count(Contract.SOUND_HOVER)
	pend_card.panel.mouse_exited.emit()
	check.call(pend_card.claim.focus_mode == Control.FOCUS_NONE and stayed_hovered and hover_audio_count == 1 and not pend_card.panel.hovered, "achievements: moving pointer onto ClaimReward keeps plaque lifted without duplicate hover audio or Tab focus trap")

	# Regression 3: Claiming a secret after all public achievements are already claimed must NOT falsely fire milestone_chime.
	var all_pub_plus_secret: Array = public_ids.duplicate()
	all_pub_plus_secret.append("lone_wolf")
	model.state.achievements = all_pub_plus_secret
	model.state.pending_achievement_rewards = ["lone_wolf"]
	book.render(model.achievement_snapshot())
	sounds.clear()
	model.execute("claim_achievement", "lone_wolf")
	book.render(model.achievement_snapshot())
	check.call(not sounds.has(Contract.SOUND_MILESTONE), "achievements: claiming a secret after public completion never falsely replays milestone_chime")

	# Regression 4: Blocked-only pending rewards remain jumpable from PublicProgress without a tooltip.
	model.state.metals = Data.METAL_CAP
	model.state.achievements = ["all_level_10"]
	model.state.pending_achievement_rewards = ["all_level_10"]
	book.render(model.achievement_snapshot())
	book.select_stage(4)
	await tree.process_frame
	var ev_blocked_jump := InputEventMouseButton.new()
	ev_blocked_jump.pressed = true
	ev_blocked_jump.button_index = MOUSE_BUTTON_LEFT
	book.progress_box.gui_input.emit(ev_blocked_jump)
	await tree.process_frame
	check.call(book.progress_box.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND and book.progress_box.tooltip_text.is_empty() and book.get_window().gui_get_focus_owner() == book.cards.all_level_10.panel, "achievements: PublicProgress locates mithril-full blocked pending rewards on click")

	# Regression 5: Hidden-category or off-screen cards never spawn phantom claim popups over the veranda.
	book.set_motion_enabled(true)
	book.select_stage(4)
	await tree.process_frame
	book._spawn_claim_vfx(book.cards.camp_5.panel, "木材 ×80", {"wood": 80}, false)
	check.call(book._popups.is_empty() and book._particles.is_empty(), "achievements: claiming a plaque filtered out of the active category spawns no phantom VFX")

	# Regression 6: New-game / save-rollback reset cleanly clears VFX, snaps progress bar, and suppresses celebration audio.
	book.select_stage(0)
	await tree.process_frame
	book._spawn_claim_vfx(book.cards.first_party.panel, "秘银 ×1", {"metals": 1}, true)
	sounds.clear()
	var fresh_model := Model.new()
	book.render(fresh_model.achievement_snapshot())
	check.call(book._popups.is_empty() and book._particles.is_empty() and book._pending_jump_cursor == -1 and is_zero_approx(book._bar_visual_ratio) and sounds.is_empty() and book.cards.camp_5.badge.burst == 0.0, "achievements: resetting to a fresh save clears transient VFX, snaps progress bar, and suppresses false celebrations")

	# Regression 7: Explicit reset_session() suppresses false celebrations even when importing a MORE progressed save.
	book.select_stage(4)
	book.reset_session()
	sounds.clear()
	var imported_model := Model.new()
	imported_model.state.achievements = public_ids.duplicate()
	imported_model.state.pending_achievement_rewards = []
	book.render(imported_model.achievement_snapshot())
	check.call(book.selected_stage == Contract.STAGE_ALL and sounds.is_empty() and book.cards.camp_5.badge.burst == 0.0 and book._popups.is_empty(), "achievements: reset_session before importing a full save suppresses fake bursts and milestone chimes")

	# Regression 8: Rapid double-click / double-Enter on a pending plaque never fires duplicate claim requests or audio.
	model.state.metals = 0
	model.state.achievements = ["camp_5"]
	model.state.pending_achievement_rewards = ["camp_5"]
	book.render(model.achievement_snapshot())
	sounds.clear()
	claimed_ids.clear()
	book.cards.camp_5.panel.card_clicked.emit()
	book.cards.camp_5.panel.card_clicked.emit()
	check.call(claimed_ids == ["camp_5"] and sounds.count(Contract.SOUND_CLAIM) == 1, "achievements: rapid double-click on a pending plaque emits claim and audio only once until next render")

	# Regression 9: Open neighbor quick menu blocks Q/E tab switching and closes cleanly on stage change.
	book.select_stage(1)
	if book.shrine_neighbors != null and book.shrine_neighbors.quick_menu != null:
		book.shrine_neighbors.quick_menu.is_open = true
		var ev_blocked_e := InputEventKey.new()
		ev_blocked_e.pressed = true
		ev_blocked_e.keycode = KEY_E
		book.handle_shortcut(ev_blocked_e, book.get_viewport())
		var stage_held: bool = int(book.selected_stage) == 1
		book.select_stage(2)
		check.call(stage_held and not book.shrine_neighbors.quick_menu.is_open, "achievements: open neighbor quick menu blocks Q/E tab shortcuts and closes on stage switch")

	# Regression 10: Switching away from a category automatically moves focus off hidden plaques onto a visible plaque.
	book.select_stage(1)
	await tree.process_frame
	book.cards.first_party.panel.grab_focus()
	book.select_stage(2)
	var next_focus: Control = book.get_window().gui_get_focus_owner()
	check.call(next_focus != null and next_focus.visible and next_focus != book.cards.first_party.panel, "achievements: switching categories moves focus off hidden plaques onto the first visible card")

	# Regression 11: Locked badge stays zero-CPU idle while hovered, and manual mouse wheel cancels active scroll tween.
	book.select_stage(0)
	await tree.process_frame
	book.cards.first_party.badge.set_hovered(true)
	var locked_badge_idle: bool = not book.cards.first_party.badge.is_processing()
	book.cards.first_party.badge.set_hovered(false)
	book._scroll_card_into_view(book.cards.all_weathers.panel, true)
	var ev_wheel := InputEventMouseButton.new()
	ev_wheel.pressed = true
	ev_wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	book._input(ev_wheel)
	check.call(locked_badge_idle and book._scroll_tween == null, "achievements: locked hovered badges stay idle and manual wheel input cancels smooth scroll tweens")

	# Regression 12: Any PlaqueState.CLAIMED plaque always uses clean keepsake layout (never hybrid footer + stamp).
	var unsynced_model := Model.new()
	unsynced_model.state.game_seconds = 14.5 * float(Data.CAMP_DAY_SECONDS) # festival_2 unlocked by evaluate, not in state.achievements yet
	book.render(unsynced_model.achievement_snapshot())
	check.call(book.cards.festival_2.panel.is_claimed() and not book.cards.festival_2.footer.visible and not book.cards.festival_2.reward.visible and not book.cards.festival_2.status.visible, "achievements: PlaqueState.CLAIMED always renders clean keepsake layout without stray footer or reward")

	book.size = Vector2(720,300)
	await tree.process_frame
	await tree.process_frame
	check.call(book.sections.columns==3 and not book.veranda_floor.visible and not book.shrine_neighbors.visible and book.scroll.get_h_scroll_bar().max_value <= book.scroll.get_h_scroll_bar().page, "achievements: a narrow page keeps three readable columns and hides veranda cleanly without horizontal overflow")
	book.free()
	await tree.process_frame


func _unclaimed_content_is_centered(card: Dictionary) -> bool:
	var title: Control = card.title
	var description: Control = card.description
	var footer: Control = card.footer
	var column: Control = card.column
	var title_gap := description.position.y - title.position.y - title.size.y
	var footer_gap := footer.position.y - description.position.y - description.size.y
	var bottom_padding := column.size.y - footer.position.y - footer.size.y
	return footer.is_visible_in_tree() and title_gap > 0.0 and is_equal_approx(title_gap, footer_gap) and absf(title.position.y - bottom_padding) <= 1.0
