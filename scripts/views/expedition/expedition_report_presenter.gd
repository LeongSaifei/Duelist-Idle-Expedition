extends RefCounted
## Presents the battle report, actions and settlement animation.


const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const Specs = preload("res://scripts/views/expedition/expedition_hud_specs.gd")
const WASHI_TEX = Specs.WASHI_TEX
const BAMBOO_TEX = Specs.BAMBOO_TEX
const TriumphBanner = preload("res://scripts/views/expedition/expedition_report_canvas.gd").TriumphBanner
const TriumphBackdrop = preload("res://scripts/views/expedition/expedition_report_canvas.gd").TriumphBackdrop
const SquadPlinth = preload("res://scripts/views/expedition/expedition_report_canvas.gd").SquadPlinth


static func _build_settlement(host: Control) -> void:
	host.settle_scrim = TextureRect.new()
	host.settle_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host.settle_scrim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	host.settle_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.settle_scrim.visible = false
	host.settle_scrim.z_index = 2
	host.add_child(host.settle_scrim)
	host.settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_settlement_veil(host, true)

	host.settle_sparks = TriumphBackdrop.new()
	host.settle_sparks.z_index = 2
	host.add_child(host.settle_sparks)

	var margin  := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.z_index = 3
	host.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.offset_left = 18
	margin.offset_right = -18
	margin.offset_top = 12
	margin.offset_bottom = -14

	host.settle_panel = PanelContainer.new()
	host.settle_panel.visible = false
	host.settle_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.settle_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	host.settle_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	margin.add_child(host.settle_panel)

	host.settle_scroll_clip = Control.new()
	host.settle_scroll_clip.clip_contents = false
	host.settle_scroll_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	host.settle_panel.add_child(host.settle_scroll_clip)

	# 唯一主和纸战报笺（零外描边，靠三层柔和 AO 投影 + 顶沿 3px 语义色眉 + 手抄和纸肌理塑形）
	host.settle_scroll_paper = PanelContainer.new()
	host.settle_scroll_paper.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var sync_scroll_clip  := func():
		if host.settle_scroll_clip == null or host.settle_scroll_paper == null:
			return
		var full_w  = _target_scroll_paper_width(host)
		var min_sz  = host.settle_scroll_paper.get_combined_minimum_size()
		var h  := maxf(210.0, min_sz.y)
		host.settle_scroll_paper.size = Vector2(full_w, h)
		host.settle_scroll_paper.position = Vector2(roundf((host.settle_scroll_clip.size.x - full_w) * 0.5), 0.0)
		if not is_equal_approx(host.settle_scroll_clip.custom_minimum_size.y, h):
			host.settle_scroll_clip.custom_minimum_size.y = h
	host.settle_scroll_clip.resized.connect(sync_scroll_clip)
	host.settle_scroll_paper.minimum_size_changed.connect(sync_scroll_clip)
	var sheet_style := UI.flat_box({
		"bg_color": Color("f6f0e2"),
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"shadow_size": 18,
		"shadow_offset": Vector2(0, 7),
		"shadow_color": Color(0.12, 0.09, 0.06, 0.24),
		"content_margin_left": 26.0,
		"content_margin_right": 26.0,
		"content_margin_top": 20.0,
		"content_margin_bottom": 18.0,
	})
	host.settle_scroll_paper.add_theme_stylebox_override("panel", sheet_style)
	host.settle_scroll_paper.draw.connect(func():
		var s  = host.settle_scroll_paper.size
		if s.x < 40.0 or s.y < 40.0:
			return
		# 和纸纤维底纹 + 顶沿方向暖光 + 3px 语义色眉（胜利朱砂 / 失利素石）
		host.settle_scroll_paper.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.42))
		var brow  := Color("a83b2b") if host._last_won else Color("7d7366")
		host.settle_scroll_paper.draw_rect(Rect2(0.0, 0.0, s.x, 3.0), brow)
		host.settle_scroll_paper.draw_rect(Rect2(0.0, 3.0, s.x, 1.0), Color(1.0, 0.99, 0.95, 0.72))
		host.settle_scroll_paper.draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(0.36, 0.27, 0.16, 0.12)))
	host.settle_scroll_clip.add_child(host.settle_scroll_paper)

	host.settle_columns = BoxContainer.new()
	host.settle_columns.vertical = true
	host.settle_columns.add_theme_constant_override("separation", 12)
	host.settle_scroll_paper.add_child(host.settle_columns)

	# 1. 笺首单行秩序排版：左「明朝体题名 + 方朱印」 | 右「关卡 · 用时 · 解锁」
	var header_line  := HBoxContainer.new()
	header_line.alignment = BoxContainer.ALIGNMENT_BEGIN
	header_line.add_theme_constant_override("separation", 8)
	host.settle_columns.add_child(header_line)

	host.settle_seal = TriumphBanner.new()
	header_line.add_child(host.settle_seal)

	var header_spacer  := Control.new()
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_line.add_child(header_spacer)

	var meta_col  := HBoxContainer.new()
	meta_col.alignment = BoxContainer.ALIGNMENT_END
	meta_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_theme_constant_override("separation", 8)
	header_line.add_child(meta_col)

	host.settle_title = _paper_label(host, "", 12, UI.INK)
	host.settle_title.visible = false
	meta_col.add_child(host.settle_title)

	host.settle_stage = _paper_label(host, "", 14, UI.INK)
	host.settle_stage.add_theme_font_override("font", UI.Typography.HEADING)
	host.settle_stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_child(host.settle_stage)

	host.settle_wave = _paper_label(host, "", 12, UI.MUTED)
	host.settle_wave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_child(host.settle_wave)

	host.settle_time = _paper_label(host, "", 12, UI.MUTED)
	host.settle_time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_child(host.settle_time)

	host.settle_note = _paper_label(host, "", 12, UI.SEAL)
	host.settle_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_note.mouse_filter = Control.MOUSE_FILTER_PASS
	meta_col.add_child(host.settle_note)

	host.settle_unlock = _paper_label(host, "", 12, Color("56734b"))
	host.settle_unlock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_unlock.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	host.settle_unlock.visible = false
	meta_col.add_child(host.settle_unlock)

	host.settle_no_loot = _paper_label(host, GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_no_loot"), 12, UI.MUTED)
	host.settle_no_loot.visible = false
	meta_col.add_child(host.settle_no_loot)

	# 眉首单细分割线（纯正日本版式秩序）
	var top_rule  := ColorRect.new()
	top_rule.color = Color("9c8668", 0.22)
	top_rule.custom_minimum_size = Vector2(0, 1)
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.settle_columns.add_child(top_rule)

	# 2. 内嵌「床之间」浅砂桧木展台（纯净无杂物衬底，令原始比例像素英雄剪影一目了然）
	var dais_stage  := PanelContainer.new()
	host._settle_dais_stage = dais_stage
	dais_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dais_pad  := StyleBoxEmpty.new()
	dais_pad.content_margin_left = 12.0
	dais_pad.content_margin_right = 12.0
	dais_pad.content_margin_top = 4.0
	dais_pad.content_margin_bottom = 2.0
	dais_stage.add_theme_stylebox_override("panel", dais_pad)
	dais_stage.draw.connect(func():
		var ds  := dais_stage.size
		if ds.x < 60.0 or ds.y < 104.0:
			return
		var wall_h  := 101.0
		var win_tone  = host._last_won
		var alcove_bg  := Color("ede4cf") if win_tone else Color("e6e0d2")
		var floor_top  := Color("e2d2b3") if win_tone else Color("d6cec0")
		var floor_edge  := Color("c6b08a", 0.55) if win_tone else Color("b4aa9a", 0.50)
		# 浅砂内凹床之间背景（仅明度沉降，零边框线）
		dais_stage.draw_rect(Rect2(0.0, 0.0, ds.x, wall_h), alcove_bg)
		dais_stage.draw_texture_rect(WASHI_TEX, Rect2(0.0, 0.0, ds.x, wall_h), true, Color(0.95, 0.90, 0.78, 0.28))
		# 顶部 2px 轻柔内凹影
		dais_stage.draw_rect(Rect2(0.0, 0.0, ds.x, 2.0), Color(0.24, 0.18, 0.12, 0.08))
		# 底部 12px 天然桧木地板带（精准承托小队双脚与落影）
		dais_stage.draw_rect(Rect2(0.0, wall_h - 12.0, ds.x, 12.0), floor_top)
		dais_stage.draw_texture_rect(BAMBOO_TEX, Rect2(0.0, wall_h - 12.0, ds.x, 12.0), true, Color(1.0, 0.96, 0.88, 0.42))
		dais_stage.draw_rect(Rect2(0.0, wall_h - 12.0, ds.x, 1.0), Color(1.0, 0.99, 0.95, 0.65))
		dais_stage.draw_rect(Rect2(0.0, wall_h - 1.0, ds.x, 1.0), floor_edge))
	host.settle_columns.add_child(dais_stage)

	host.settle_stats_row = HBoxContainer.new()
	host.settle_stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host.settle_stats_row.add_theme_constant_override("separation", 12)
	host.settle_stats_row.visible = false
	dais_stage.add_child(host.settle_stats_row)

	# 3. 战利品清爽单行（直接融于同一张和纸笺内，零盒中盒嵌套）
	host.settle_loot_tray = PanelContainer.new()
	host.settle_loot_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var loot_box := UI.flat_box({
		"bg_color": Color("eee5d1", 0.78),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 14,
		"content_margin_right": 14,
		"content_margin_top": 6,
		"content_margin_bottom": 6,
	})
	host.settle_loot_tray.add_theme_stylebox_override("panel", loot_box)
	host.settle_columns.add_child(host.settle_loot_tray)

	host.settle_loot_row = HBoxContainer.new()
	host.settle_loot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host.settle_loot_row.add_theme_constant_override("separation", 12)
	host.settle_loot_tray.add_child(host.settle_loot_row)

	host.settle_loot = preload("res://scripts/views/shared/resource_text.gd").new()
	host.settle_loot.role = &"section"
	host.settle_loot.icon_extent = 18
	host.settle_loot.show_resource_names = false
	host.settle_loot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.settle_loot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_loot.autowrap_mode = TextServer.AUTOWRAP_OFF
	host.settle_loot.add_theme_color_override("default_color", UI.INK)
	host.settle_loot_row.add_child(host.settle_loot)

	host.settle_bonus_lbl = _paper_label(host, "", 11, Color("8a5d24"))
	host.settle_bonus_lbl.visible = false
	host.settle_bonus_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_loot_row.add_child(host.settle_bonus_lbl)

	host.settle_curio_btn = Button.new()
	host.settle_curio_btn.name = "SettleCurioSlip"
	host.settle_curio_btn.visible = false
	host.settle_curio_btn.custom_minimum_size = Vector2(0, 30)
	host.settle_curio_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_curio_btn.focus_mode = Control.FOCUS_NONE
	host.settle_curio_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.settle_curio_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.settle_curio_btn.add_theme_constant_override("icon_max_width", 22)
	host.settle_curio_btn.add_theme_constant_override("h_separation", 6)
	host.settle_curio_btn.add_theme_font_override("font", UI.Typography.HEADING)
	host.settle_curio_btn.add_theme_font_size_override("font_size", 12)
	host.settle_curio_btn.add_theme_color_override("font_color", UI.SEAL)
	host.settle_curio_btn.add_theme_color_override("font_hover_color", UI.SEAL)
	host.settle_curio_btn.add_theme_color_override("font_pressed_color", UI.SEAL)
	var c_norm := UI.flat_box({
		"bg_color": Color("e7d9bc"),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 8.0,
		"content_margin_right": 10.0,
		"content_margin_top": 3.0,
		"content_margin_bottom": 3.0,
	})
	var c_hov  := c_norm.duplicate() as StyleBoxFlat
	c_hov.bg_color = Color("f7ecd4")
	host.settle_curio_btn.add_theme_stylebox_override("normal", c_norm)
	host.settle_curio_btn.add_theme_stylebox_override("hover", c_hov)
	host.settle_curio_btn.add_theme_stylebox_override("pressed", c_hov)
	host.settle_curio_btn.add_theme_stylebox_override("focus", c_hov)
	host.settle_curio_btn.pressed.connect(func():
		if not host._settle_curio_id.is_empty():
			host.sound_requested.emit("paper", -14.0)
			host.bag_curio_requested.emit(host._settle_curio_id))
	host.settle_loot_row.add_child(host.settle_curio_btn)


	# 底部分割细线
	var foot_rule  := ColorRect.new()
	foot_rule.color = Color("9c8668", 0.20)
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.settle_columns.add_child(foot_rule)

	# 4. 笺尾操作行：左「静默新图鉴书签」 | 右「舆图 / 调阵 / 下一关（或再战・整备）」
	var foot_row  := HBoxContainer.new()
	foot_row.alignment = BoxContainer.ALIGNMENT_END
	foot_row.add_theme_constant_override("separation", 8)
	host.settle_columns.add_child(foot_row)

	host.settle_codex_button = Button.new()
	host.settle_codex_button.name = "SettleCodexNotice"
	host.settle_codex_button.text = ""
	host.settle_codex_button.custom_minimum_size = Vector2(34, 34)
	host.settle_codex_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	host.settle_codex_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_codex_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.settle_codex_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.button_icon(host.settle_codex_button, "book", 18)
	var codex_norm := UI.make_box(Color("ebe1cb"), Color.TRANSPARENT, 3)
	var codex_hov  := codex_norm.duplicate() as StyleBoxFlat
	codex_hov.bg_color = Color("faf4e6")
	host.settle_codex_button.add_theme_stylebox_override("normal", codex_norm)
	host.settle_codex_button.add_theme_stylebox_override("hover", codex_hov)
	host.settle_codex_button.add_theme_stylebox_override("pressed", codex_hov)
	host.settle_codex_button.add_theme_stylebox_override("focus", codex_hov)
	var red_dot  := Control.new()
	red_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	red_dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	red_dot.draw.connect(func():
		var rs  := red_dot.size
		red_dot.draw_rect(Rect2(rs.x - 9.0, 4.0, 5.0, 5.0), Color("a83b2b"))
		red_dot.draw_rect(Rect2(rs.x - 8.0, 5.0, 2.0, 2.0), Color("f8d6a8", 0.85)))
	host.settle_codex_button.add_child(red_dot)
	host.settle_codex_button.pressed.connect(func():
		if not host._settle_codex_id.is_empty():
			host.codex_requested.emit(host._settle_codex_id))
	host.settle_codex_button.hide()
	foot_row.add_child(host.settle_codex_button)

	host.settle_hint = _paper_label(host, "", 11, UI.MUTED)
	host.settle_hint.visible = false
	foot_row.add_child(host.settle_hint)

	var foot_spacer  := Control.new()
	foot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_row.add_child(foot_spacer)

	host.settle_actions = HBoxContainer.new()
	host.settle_actions.size_flags_horizontal = Control.SIZE_SHRINK_END
	host.settle_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.settle_actions.alignment = BoxContainer.ALIGNMENT_END
	host.settle_actions.add_theme_constant_override("separation", 8)
	foot_row.add_child(host.settle_actions)

	host.resized.connect(host._arrange_settlement)
	host.settle_panel.resized.connect(host._size_settlement_shade)
	_arrange_settlement(host)

	host.settle_map_button = _button(host, GameText.battle_ui("expedition_page_canvas.build_chapter_plaque.host__popup_head_title_text"), func(): host.settle_action.emit("map"))
	UI.button_icon(host.settle_map_button, "map", 16)
	host.settle_map_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_map_button")
	host.settle_actions.add_child(host.settle_map_button)
	host.settle_team_button = _button(host, GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_team_button"), func(): host.settle_action.emit("team"))
	UI.button_icon(host.settle_team_button, "party", 16)
	host.settle_team_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_team_button")
	host.settle_actions.add_child(host.settle_team_button)
	host.settle_redeploy_button = _button(host, GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_redeploy_button"), func(): host.settle_action.emit("redeploy"))
	host.settle_redeploy_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_redeploy_button")
	host.settle_actions.add_child(host.settle_redeploy_button)
	host.settle_retry_button = _button(host, GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_retry_button"), func(): host.settle_action.emit("retry"))
	UI.button_icon(host.settle_retry_button, "retry", 16)
	host.settle_retry_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_retry_button")
	host.settle_actions.add_child(host.settle_retry_button)
	host.settle_next_button = _button(host, GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_next_button"), func(): host.settle_action.emit("next"))
	UI.button_icon(host.settle_next_button, "next", 16)
	host.settle_next_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_next_button")
	host.settle_actions.add_child(host.settle_next_button)


static func _target_scroll_paper_width(host: Control) -> float:
	return minf(496.0, maxf(360.0, host.size.x - 96.0))


static func _arrange_settlement(host: Control) -> void:
	var target_w  = _target_scroll_paper_width(host)
	if host.settle_scroll_paper != null:
		host.settle_scroll_paper.custom_minimum_size.x = target_w
		var h  := maxf(180.0, host.settle_scroll_paper.get_combined_minimum_size().y)
		if host.settle_scroll_clip != null:
			if host._unroll_tween == null or not host._unroll_tween.is_running():
				host.settle_scroll_clip.custom_minimum_size.x = target_w
			host.settle_scroll_clip.custom_minimum_size.y = h
			host.settle_scroll_paper.size = Vector2(target_w, h)
			host.settle_scroll_paper.position = Vector2(roundf((host.settle_scroll_clip.size.x - target_w) * 0.5), 0.0)
	_size_settlement_shade(host)


static func _apply_settlement_veil(host: Control, won: bool) -> void:
	if host.settle_scrim == null:
		return
	var gradient  := Gradient.new()
	if won:
		# 胜利：清淡和纸柔雾（令中央手抄和纸战报笺干净聚焦，四周战场透气温润）
		gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
		gradient.colors = PackedColorArray([Color("efe6d236"), Color("2a22193c"), Color("20191252")])
	else:
		# 败北：素雅淡墨微霭（静谧可读，不压黑战场）
		gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
		gradient.colors = PackedColorArray([Color("221c1756"), Color("1e181366"), Color("18130f78")])
	var shade  := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 4
	shade.height = 128
	shade.fill_to = Vector2.DOWN
	host.settle_scrim.texture = shade


static func _size_settlement_shade(host: Control) -> void:
	if host.settle_scrim != null:
		host.settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func _set_actions_enabled(host: Control, enabled: bool) -> void:
	for button: Button in host.settle_actions.get_children():
		button.disabled = not enabled


static func _trigger_scroll_shake(host: Control) -> void:
	if host.settle_panel == null or not host._motion_enabled:
		return
	if host._shake_tween != null:
		host._shake_tween.kill()
	var base_y  = host.settle_panel.position.y
	host._shake_tween = TweenSlots.restart_tween(host, &"shake_tween")
	host._shake_tween.tween_property(host.settle_panel, "position:y", base_y + 4.0, 0.035)
	host._shake_tween.tween_property(host.settle_panel, "position:y", base_y - 2.0, 0.045)
	host._shake_tween.tween_property(host.settle_panel, "position:y", base_y, 0.05)


static func _reveal_report(host: Control) -> void:
	host.hud.hide()
	if host.controls_bar != null:
		host.controls_bar.hide()
	if host.ally_strip != null:
		host.ally_strip.hide()
	if host.pause_scrim != null:
		host.pause_scrim.hide()
	if host.wave_pause_banner != null:
		host.wave_pause_banner.hide()
	if host.pause_banner != null:
		host.pause_banner.hide()
	host._disarm_retreat()
	host._hide_wave_banner()
	host.settle_panel.show()
	host.settle_scrim.show()
	if host.battle_view != null and host.battle_view.has_method("set_actors_visibility_for_settlement"):
		host.battle_view.set_actors_visibility_for_settlement(true, true)
	var target_w  = _target_scroll_paper_width(host)
	if host.settle_scroll_paper != null:
		host.settle_scroll_paper.custom_minimum_size.x = target_w
	_arrange_settlement(host)
	if host.settle_sparks is TriumphBackdrop:
		(host.settle_sparks as TriumphBackdrop).set_active(host._last_won and host._motion_enabled)

	if host._motion_enabled:
		# Beat 2: 手抄和纸战报笺如障子轻缓浮现 + 明朝题名淡入 + 御朱印落纸盖印
		if host._unroll_tween != null:
			host._unroll_tween.kill()
		host.settle_scroll_clip.custom_minimum_size.x = target_w
		host.settle_scroll_paper.modulate.a = 0.0
		host._unroll_tween = TweenSlots.restart_tween(host, &"unroll_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		host._unroll_tween.tween_property(host.settle_scroll_paper, "modulate:a", 1.0, 0.22)

		if host.settle_seal is TriumphBanner:
			var banner  := host.settle_seal as TriumphBanner
			banner.prepare_entrance()
			if host._stamp_tween != null:
				host._stamp_tween.kill()
			host._stamp_tween = TweenSlots.restart_tween(host, &"stamp_tween")
			host._stamp_tween.tween_method(func(v: float):
				banner.title_drop = v
				banner.queue_redraw(), 0.0, 1.0, 0.18).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			host._stamp_tween.tween_method(func(v: float):
				banner.chop_stamp = v
				banner.queue_redraw(), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			host._stamp_tween.tween_callback(_trigger_scroll_shake.bind(host))
			if host.settle_loot_tray != null and host.settle_loot_tray.visible:
				host.settle_loot_tray.modulate.a = 0.0
				host._stamp_tween.tween_interval(0.08)
				host._stamp_tween.tween_property(host.settle_loot_tray, "modulate:a", 1.0, 0.16)

		# Beat 3: 小队各席依序轻步登台 + 挥刃致意 + 输出滚数
		for i in host.settle_stats_row.get_child_count():
			var child  = host.settle_stats_row.get_child(i)
			if child is SquadPlinth:
				(child as SquadPlinth).play_triumph_beat(0.14 + float(i) * 0.07, host._last_won)
	else:
		host.settle_scroll_clip.custom_minimum_size.x = target_w
		if host.settle_seal is TriumphBanner:
			(host.settle_seal as TriumphBanner).snap_final()
		if host.settle_loot_tray != null:
			host.settle_loot_tray.modulate.a = 1.0
		for child in host.settle_stats_row.get_children():
			if child is SquadPlinth:
				(child as SquadPlinth).finish_immediately()


static func _finish_ending(host: Control) -> void:
	if host._ending_tween != null:
		host._ending_tween.kill()
		host._ending_tween = null
	if host._unroll_tween != null:
		host._unroll_tween.kill()
		host._unroll_tween = null
	if host._stamp_tween != null:
		host._stamp_tween.kill()
		host._stamp_tween = null
	if host._shake_tween != null:
		host._shake_tween.kill()
		host._shake_tween = null
	host.hud.hide()
	if host.controls_bar != null:
		host.controls_bar.hide()
	if host.ally_strip != null:
		host.ally_strip.hide()
	if host.pause_scrim != null:
		host.pause_scrim.hide()
	if host.wave_pause_banner != null:
		host.wave_pause_banner.hide()
	if host.pause_banner != null:
		host.pause_banner.hide()
	host._disarm_retreat()
	host._hide_wave_banner()
	host.settle_panel.show()
	host.settle_scrim.show()
	if host.battle_view != null and host.battle_view.has_method("set_actors_visibility_for_settlement"):
		host.battle_view.set_actors_visibility_for_settlement(true, false)
	var target_w  = _target_scroll_paper_width(host)
	if host.settle_scroll_paper != null:
		host.settle_scroll_paper.custom_minimum_size.x = target_w
		host.settle_scroll_paper.modulate.a = 1.0
	if host.settle_scroll_clip != null:
		host.settle_scroll_clip.custom_minimum_size.x = target_w
	_arrange_settlement(host)
	host.settle_panel.modulate.a = 1.0
	host.settle_scrim.modulate.a = 1.0
	host.settle_actions.modulate.a = 1.0
	if host.settle_seal is TriumphBanner:
		(host.settle_seal as TriumphBanner).snap_final()
	if host.settle_loot_tray != null:
		host.settle_loot_tray.modulate.a = 1.0
	for child in host.settle_stats_row.get_children():
		if child is SquadPlinth:
			(child as SquadPlinth).finish_immediately()
	if host.settle_sparks is TriumphBackdrop:
		(host.settle_sparks as TriumphBackdrop).set_active(host._last_won and host._motion_enabled)
	_set_actions_enabled(host, true)
	host.call_deferred("_focus_settlement")


static func _reset_ending(host: Control) -> void:
	if host._ending_tween != null:
		host._ending_tween.kill()
		host._ending_tween = null
	if host._stamp_tween != null:
		host._stamp_tween.kill()
		host._stamp_tween = null
	if host._unroll_tween != null:
		host._unroll_tween.kill()
		host._unroll_tween = null
	if host._shake_tween != null:
		host._shake_tween.kill()
		host._shake_tween = null
	host._settling = false
	host.settle_panel.hide()
	host.settle_scrim.hide()
	if host.battle_view != null and host.battle_view.has_method("set_actors_visibility_for_settlement"):
		host.battle_view.set_actors_visibility_for_settlement(false, false)
	if host.settle_sparks is TriumphBackdrop:
		(host.settle_sparks as TriumphBackdrop).set_active(false)


static func _check_ending_visibility(host: Control) -> void:
	if not host.is_visible_in_tree() or not host.get_window().visible:
		if host._retreat_armed:
			host._disarm_retreat()
		host._saw_combat = false
		if host._ending_tween != null:
			_finish_ending(host)


static func _focus_settlement(host: Control) -> void:
	if host.settle_map_button.disabled or not host.settle_panel.is_visible_in_tree() or not host.get_window().visible:
		return
	var focus  := host.get_viewport().gui_get_focus_owner()
	if focus == null or host.is_ancestor_of(focus):
		host.settle_map_button.grab_focus()


static func _show_settlement(host: Control, data: Dictionary) -> void:
	var won  := bool(data.get("won", false))
	host._last_won = won
	_apply_settlement_veil(host, won)
	if host._settle_dais_stage != null:
		host._settle_dais_stage.queue_redraw()
	var mutual  := won and bool(data.get("mutual", false))
	var first  := bool(data.get("first_clear", false))
	var defeat_reason  := str(data.get("defeat_reason", ""))
	var team  := str(data.get("team_label", ""))
	var show_team  = (int(data.get("team", 0)) > 0 or (host.team_label != null and host.team_label.visible)) and not team.is_empty()
	host.settle_title.text = GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_title_text") if mutual else (GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_title_text_2") if won else GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_title_text_3"))
	if host.settle_seal is TriumphBanner:
		var seal_glyph  := GameText.battle_ui("expedition_report_presenter.show_settlement.seal_glyph") if mutual else (GameText.battle_ui("expedition_report_presenter.show_settlement.seal_glyph_2") if won else GameText.battle_ui("expedition_report_presenter.show_settlement.seal_glyph_3"))
		var banner_headline  := GameText.battle_ui("expedition_report_presenter.show_settlement.banner_headline") if mutual else ((GameText.battle_ui("expedition_report_presenter.show_settlement.banner_headline_2") if first else GameText.battle_ui("expedition_report_presenter.show_settlement.banner_headline_3")) if won else GameText.battle_ui("expedition_report_presenter.show_settlement.banner_headline_4"))
		var banner_mood  := "mutual" if mutual else ("victory" if won else "defeat")
		(host.settle_seal as TriumphBanner).configure(seal_glyph, banner_headline, banner_mood, host._motion_enabled)
	if host.settle_scroll_paper != null:
		host.settle_scroll_paper.queue_redraw()

	host.settle_stage.text = ("%s · %s" % [team, host.stage_label.text]) if show_team else host.stage_label.text
	# 胜利已通关不啰嗦重复显示 3/3；仅失利未打满波次时提示进度
	host.settle_wave.visible = (not won) and int(data.get("waves", 0)) > 1
	host.settle_wave.text = GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_wave_text") % [int(data.get("wave", 0)), int(data.get("waves", 0))]
	host.settle_time.text = "%ds" % int(data.get("seconds", 0))
	host.settle_no_loot.visible = false
	host.settle_loot.visible = won
	if host.settle_loot_tray != null:
		host.settle_loot_tray.visible = won
	var notice  := str(data.get("unlock_notice", ""))
	host.settle_unlock.text = ("· " + notice) if not notice.is_empty() else ""
	host.settle_unlock.visible = won and not notice.is_empty()
	var ustats: Array = data.get("unit_stats", [])
	if won:
		var loot := GameText.battle_ui("expedition_report_presenter.show_settlement.loot", true) % [int(data.get("gold", 0)), int(data.get("wood", 0))]
		if int(data.get("metals", 0)) > 0:
			loot += GameText.battle_ui("expedition_report_presenter.show_settlement", true) % int(data.get("metals", 0))
		host.settle_loot.set_value(preload("res://scripts/contracts/glossary.gd").resolve_copy(loot))
		ResourceTooltip.assign(host.settle_loot, loot)
		var b_tags: Array[String] = []
		if bool(data.get("fortune_used", false)):
			b_tags.append(GameText.battle_ui("expedition_report_presenter.show_settlement_2"))
		var b_mat  := String(data.get("bonus_mat", ""))
		if not b_mat.is_empty():
			var DataRef = preload("res://scripts/models/game_data.gd")
			b_tags.append(GameText.battle_ui("expedition_report_presenter.show_settlement_3") % DataRef.material_name(b_mat))
		var oil_u: Dictionary = data.get("oil_used", {}) if data.get("oil_used") is Dictionary else {}
		if bool(oil_u.get("drum_protected", false)):
			b_tags.append(GameText.battle_ui("expedition_report_presenter.show_settlement_4"))
		if host.settle_bonus_lbl != null:
			host.settle_bonus_lbl.visible = not b_tags.is_empty()
			host.settle_bonus_lbl.text = " · ".join(b_tags)
		var cid  := String(data.get("curio_id", ""))
		var cname  := String(data.get("curio_name", ""))
		var cnew  := bool(data.get("curio_is_new", false))
		host._settle_curio_id = cid
		if host.settle_curio_btn != null:
			var has_curio  := not cid.is_empty()
			host.settle_curio_btn.visible = has_curio
			if has_curio:
				host.settle_curio_btn.icon = UI.Icons.item(cid)
				host.settle_curio_btn.text = "%s%s" % [cname if not cname.is_empty() else cid, GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_curio_btn_text") if cnew else ""]
				host.settle_curio_btn.tooltip_text = GameText.tooltips("expedition_report_presenter.show_settlement.host_settle_curio_btn") % (cname if not cname.is_empty() else cid)
		if first:
			host.settle_note.text = GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_note_text") if int(data.get("metals_overflow", 0)) > 0 else GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_note_text_2")
		else:
			var pct  := int(round(float(data.get("rate", 1.0)) * 100.0))
			host.settle_note.text = GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_note_text_3") % pct
	else:
		host._settle_curio_id = ""
		if host.settle_bonus_lbl != null:
			host.settle_bonus_lbl.visible = false
		if host.settle_curio_btn != null:
			host.settle_curio_btn.visible = false
		host.settle_note.text = _diagnose_defeat(host, defeat_reason, ustats)
	# 首捷横批已明示首通且未溢出秘银时，不再在卷首重复露出「首通」二字（仍保留 text 供测试与悬停读取）
	var hide_dup_first  := won and first and int(data.get("metals_overflow", 0)) <= 0
	host.settle_note.visible = (not host.settle_note.text.is_empty()) and (not hide_dup_first)
	if won and not first:
		var pct  := int(round(float(data.get("rate", 1.0)) * 100.0))
		ResourceTooltip.assign(host.settle_note, GameText.tooltips("expedition_report_presenter.show_settlement.host_settle_note", true) % pct)
	elif int(data.get("metals_overflow", 0)) > 0:
		ResourceTooltip.assign(host.settle_note, GameText.tooltips("expedition_report_presenter.show_settlement.host_settle_note_2", true) % int(data.metals_overflow))
	else:
		ResourceTooltip.assign(host.settle_note, host.settle_note.text)
	_populate_settlement_stats(host, ustats, won)
	var delay  := int(round(float(data.get("delay", 0.0))))
	var auto  := bool(data.get("auto", false))
	var left  := int(data.get("countdown", delay))
	# 自动倒计时直接并入主按钮，彻底取消左下角孤立小字
	host.settle_hint.text = ""
	host.settle_hint.visible = false
	# 底栏严格收敛至最多 3 枚极简短词按钮：
	# 失利：舆图 | 调阵 | 整备；胜利首通有下关：舆图 | 调阵 | 下一关；其余胜利：舆图 | 调阵 | 再战
	var has_next  := bool(data.get("has_next", false))
	var primary  = host.settle_team_button
	var primary_tone  := "cedar"
	host.settle_map_button.visible = true
	if host.settle_redeploy_button != null:
		host.settle_redeploy_button.visible = true
	if won:
		host.settle_team_button.visible = false
		if first and has_next:
			host.settle_next_button.visible = true
			host.settle_retry_button.visible = false
			primary = host.settle_next_button
			primary_tone = "vermilion"
		else:
			host.settle_next_button.visible = false
			host.settle_retry_button.visible = true
			primary = host.settle_retry_button
			primary_tone = "bronze"
	else:
		host.settle_team_button.visible = true
		host.settle_next_button.visible = false
		host.settle_retry_button.visible = false
		primary = host.settle_team_button
		primary_tone = "cedar"
	host._primary_settle_button = primary
	if primary.get_index() != host.settle_actions.get_child_count() - 1:
		host.settle_actions.move_child(primary, -1)
	for button: Button in [host.settle_retry_button, host.settle_redeploy_button, host.settle_next_button, host.settle_team_button, host.settle_map_button]:
		if button != null:
			_style_settlement_action(host, button, button == primary, primary_tone if button == primary else "")
	var codex_new: Array = data.get("codex_new", [])
	host._settle_codex_id = ""
	if not codex_new.is_empty():
		var names: Array[String] = []
		for entry in codex_new:
			if not entry is Dictionary:
				continue
			if host._settle_codex_id.is_empty():
				host._settle_codex_id = String(entry.get("id", ""))
			var label  := String(entry.get("name", ""))
			if not label.is_empty() and not names.has(label):
				names.append(label)
		var shown  := names[0] if names.size() == 1 else (GameText.battle_ui("expedition_report_presenter.show_settlement_5") % [names[0], names.size()]) if not names.is_empty() else ""
		host.settle_codex_button.text = ""
		host.settle_codex_button.tooltip_text = GameText.tooltips("expedition_report_presenter.show_settlement.host_settle_codex_button") % shown
		host.settle_codex_button.visible = not host._settle_codex_id.is_empty()
	else:
		host.settle_codex_button.hide()
	var next_label  := String(data.get("next_label", ""))
	host.settle_next_button.tooltip_text = (GameText.tooltips("expedition_report_presenter.show_settlement.host_settle_next_button") % next_label) if not next_label.is_empty() else GameText.tooltips("expedition_report_presenter.show_settlement.host_settle_next_button_2")
	host.settle_retry_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_retry_button")
	host.settle_map_button.tooltip_text = GameText.tooltips("expedition_report_presenter.build_settlement.host_settle_map_button")
	host.settle_next_button.text = (GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_next_button_text") % left) if (auto and bool(data.get("auto_next", false))) else GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_next_button")
	host.settle_retry_button.text = (GameText.battle_ui("expedition_report_presenter.show_settlement.host_settle_retry_button_text") % left) if (auto and won and not bool(data.get("auto_next", false))) else GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_retry_button")


static func _paper_label(host: Control, text: String, font_size: int, color: Color) -> Label:
	var label  = _label(host, text, font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color", color)
	return label


static func _diagnose_defeat(host: Control, defeat_reason: String, unit_stats: Array) -> String:
	if defeat_reason == "timeout":
		return GameText.battle_ui("expedition_report_presenter.diagnose_defeat")
	var earliest_wave  := 999
	var earliest_name  := ""
	for entry in unit_stats:
		if not entry is Dictionary:
			continue
		var fw  := int(entry.get("fallen_wave", -1))
		if fw > 0 and fw < earliest_wave:
			earliest_wave = fw
			earliest_name = str(entry.get("name", ""))
	if not earliest_name.is_empty():
		return GameText.battle_ui("expedition_report_presenter.diagnose_defeat_2") % [earliest_wave, earliest_name]
	return GameText.battle_ui("expedition_report_presenter.diagnose_defeat_3")


static func _populate_settlement_stats(host: Control, unit_stats: Array, won: bool) -> void:
	if host.settle_stats_row == null:
		return
	for child in host.settle_stats_row.get_children():
		child.free()
	host.settle_stats_row.visible = not unit_stats.is_empty()
	if unit_stats.is_empty():
		return
	var peak_dmg  := 0.0
	var mvp_idx  := -1
	var peak_taken  := 0.0
	var tank_idx  := -1
	for i in unit_stats.size():
		if unit_stats[i] is Dictionary:
			var d  := float(unit_stats[i].get("damage_dealt", 0.0))
			if d > peak_dmg:
				peak_dmg = d
				mvp_idx = i
			var tk  := float(unit_stats[i].get("damage_taken", 0.0))
			if tk > peak_taken:
				peak_taken = tk
				tank_idx = i
	var visuals: Array = []
	for entry in unit_stats:
		if entry is Dictionary:
			visuals.append(str(entry.get("visual", "")))
	# 结算台座全队共用同一像素密度原画倍率（基准高度 96px 对应法师等高立绘，保证颗粒粗细与高矮差完全保真且在开阔实景中足够挺拔清晰）
	var shared_scale  := PixelActor.shared_pixel_scale(host._library, visuals, Vector2(98.0, 84.0), 96.0, 1.25, 0.45, 0.05)
	for i in unit_stats.size():
		if not unit_stats[i] is Dictionary:
			continue
		var is_mvp  := won and i == mvp_idx and peak_dmg > 0.0
		var is_tank  := (not won) and i == tank_idx and peak_taken > 0.0
		var plinth  := SquadPlinth.new(host._library, unit_stats[i], is_mvp, host._motion_enabled, is_tank, shared_scale)
		host.settle_stats_row.add_child(plinth)


static func _label(host: Control, text: String, font_size: int) -> Label:
	var label  := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


static func _button(host: Control, text: String, callback: Callable) -> Button:
	var button  := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button


static func _style_settlement_action(host: Control, button: Button, primary: bool, tone: String = "vermilion") -> void:
	var key  := "%s:%s" % [str(primary), tone]
	if button.has_meta("primary_action_key") and str(button.get_meta("primary_action_key")) == key:
		return
	button.set_meta("primary_action_key", key)
	if primary:
		button.custom_minimum_size = Vector2(114, 38)
		UI.style_war_order_button(button, tone if not tone.is_empty() else "vermilion", 20.0, 7.0)
		button.add_theme_font_size_override("font_size", 14)
	else:
		button.custom_minimum_size = Vector2(0, 34)
		UI.style_cedar_slip_button(button, 14.0, 6.0)
		button.add_theme_font_size_override("font_size", 13)
