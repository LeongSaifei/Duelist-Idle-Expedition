extends RefCounted
## Builds and updates the battle HUD, unit card and deployment bench.


const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const DeployBenchCard = preload("res://scripts/views/expedition/expedition_deploy_bench_card.gd")
const Specs = preload("res://scripts/views/expedition/expedition_hud_specs.gd")
const WASHI_TEX = Specs.WASHI_TEX
const BAMBOO_TEX = Specs.BAMBOO_TEX
const HUD_INK = Specs.HUD_INK
const TRACK_INK = Specs.TRACK_INK
static var WAVE_CN := Specs.WAVE_CN
const BATTLE_CONTROL_SIZE := Vector2(60, 42)
const BATTLE_CONTROL_ICON_SIZE := 20
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const FieldStandard = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").FieldStandard
const TugOfWarBar = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").TugOfWarBar
const AllyToken = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").AllyToken
const UnitInspectCard = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").UnitInspectCard
const WaveBanner = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").WaveBanner


static func _build_hud(host: Control) -> void:
	host.hud = PanelContainer.new()
	host.hud.z_index = 2
	host.hud.mouse_filter = Control.MOUSE_FILTER_STOP
	# 轻透暖和纸顶部浮签（彻底替代厚重黑褐矩形顶条）
	var hud_pill := UI.flat_box({
		"bg_color": Color("f5eee0", 0.88),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 6,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.14, 0.10, 0.06, 0.18),
		"content_margin_left": 12,
		"content_margin_right": 12,
		"content_margin_top": 4,
		"content_margin_bottom": 5,
	})
	host.hud.add_theme_stylebox_override("panel", hud_pill)
	host.hud.draw.connect(func():
		var hs  = host.hud.size
		if hs.x < 10.0 or hs.y < 10.0:
			return
		host.hud.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, hs), true, Color(0.96, 0.92, 0.80, 0.42))
		host.hud.draw_rect(Rect2(2.0, 0.0, hs.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.82))
		host.hud.draw_rect(Rect2(2.0, hs.y - 1.5, hs.x - 4.0, 1.5), Color(0.36, 0.27, 0.16, 0.18)))
	host.hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	host.hud.offset_left = -Specs.STATUS_WIDTH * 0.5
	host.hud.offset_right = Specs.STATUS_WIDTH * 0.5
	host.hud.offset_top = Specs.TOP_STRIP_INSET
	host.hud.offset_bottom = Specs.TOP_STRIP_BOTTOM
	host.add_child(host.hud)
	var col  := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 3)
	host.hud.add_child(col)

	var caption_row  := HBoxContainer.new()
	caption_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.alignment = BoxContainer.ALIGNMENT_CENTER
	caption_row.add_theme_constant_override("separation", 10)
	col.add_child(caption_row)

	var standard  := FieldStandard.new()
	standard.custom_minimum_size = Vector2(14, 21)
	standard.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	standard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(standard)

	host.stage_label = host._paper_label(GameText.battle_ui("expedition_provider.stage_name"), 14, UI.INK)
	host.stage_label.add_theme_font_override("font", UI.Typography.HEADING)
	host.stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(host.stage_label)

	host.team_label = host._paper_label("", 11, UI.SEAL)
	host.team_label.mouse_filter = Control.MOUSE_FILTER_PASS
	host.team_label.visible = false
	caption_row.add_child(host.team_label)

	host.wave_label = host._paper_label(GameText.battle_ui("expedition_battle_hud.build_hud.host_wave_label"), 11, UI.MUTED)
	host.wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(host.wave_label)

	host.battle_detail = host._paper_label("00:00", 11, UI.SEAL)
	caption_row.add_child(host.battle_detail)

	host.tug_of_war_bar = TugOfWarBar.new()
	host.tug_of_war_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(host.tug_of_war_bar)

	host.wave_bar = ProgressBar.new()
	host.wave_bar.custom_minimum_size = Vector2(280, 2)
	host.wave_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.wave_bar.show_percentage = false
	host.wave_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._wave_track = StyleBoxFlat.new()
	host._wave_track.bg_color = Color(TRACK_INK.r, TRACK_INK.g, TRACK_INK.b, 0.55)
	host._wave_track.set_corner_radius_all(1)
	host._wave_fill = StyleBoxFlat.new()
	host._wave_fill.bg_color = Color("e0c28a", 0.90)
	host._wave_fill.set_corner_radius_all(1)
	host.wave_bar.add_theme_stylebox_override("background", host._wave_track)
	host.wave_bar.add_theme_stylebox_override("fill", host._wave_fill)
	col.add_child(host.wave_bar)

	host.roster_label = _hud_label(host, "", 10, Color("e6d8bd"))
	host.roster_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.roster_label.mouse_filter = Control.MOUSE_FILTER_PASS
	host.roster_label.visible = false
	col.add_child(host.roster_label)

	host.battle_notice = host._paper_label("", 12, UI.INK)
	host.battle_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.battle_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	host.battle_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.battle_notice.add_theme_stylebox_override("normal", _whisper_pill(host))
	host.battle_notice.hide()
	host.battle_notice.z_index = 4
	host.add_child(host.battle_notice)
	host.battle_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	host.battle_notice.offset_left = 240
	host.battle_notice.offset_right = -240
	host.battle_notice.offset_top = Specs.TOP_STRIP_BOTTOM + 4
	host.battle_notice.offset_bottom = host.battle_notice.offset_top + 26

	var tray_center := CenterContainer.new()
	tray_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tray_center.offset_top = Specs.COMMAND_TRAY_TOP
	tray_center.offset_bottom = Specs.COMMAND_TRAY_TOP + Specs.COMMAND_TRAY_HEIGHT
	host.add_child(tray_center)

	host.controls_bar = PanelContainer.new()
	host.controls_bar.z_index = 2
	host.controls_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	host.controls_bar.custom_minimum_size.x = Specs.COMMAND_TRAY_WIDTH
	_style_walnut_slab(host, host.controls_bar, 10.0, 2.0, 5.0, 3.5, true, 0.90)
	host.controls_bar.modulate.a = 0.92
	host.controls_bar.mouse_entered.connect(func(): host._controls_hovered = true; _sync_controls_alpha(host))
	host.controls_bar.mouse_exited.connect(func(): host._controls_hovered = false; _sync_controls_alpha(host))
	tray_center.add_child(host.controls_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	host.controls_bar.add_child(btn_row)
	host.map_button = _battle_control("舆图", "map", CopyCatalog.EXPEDITION["background_battle_tip"])
	host.map_button.pressed.connect(func(): host.battle_view_requested.emit(-1))
	btn_row.add_child(host.map_button)

	for index in range(2):
		var team_button := _battle_control("", "", "")
		team_button.icon = MapChrome.team_banner_texture(index, true)
		team_button.pressed.connect(func(): host.battle_view_requested.emit(index))
		host.command_team_buttons.append(team_button)
		btn_row.add_child(team_button)

	host.reset_cam_button = _battle_control(GameText.battle_ui("expedition_battle_hud.build_hud.host_reset_cam_button_text"), "reset", GameText.tooltips("expedition_battle_hud.build_hud.host_reset_cam_button"))
	host.reset_cam_button.disabled = true
	host.reset_cam_button.pressed.connect(func(): host.battle_view.reset_camera())
	btn_row.add_child(host.reset_cam_button)

	host.speed_button = _battle_control("1×", "fast_forward", GameText.tooltips("expedition_battle_hud.build_hud.host_speed_button"))
	host.speed_button.pressed.connect(func(): host.speed_requested.emit(1.0 if host._current_speed >= 1.5 else 2.0))
	btn_row.add_child(host.speed_button)

	host.pause_button = _battle_control(GameText.battle_ui("expedition_battle_hud.build_hud.host_pause_button_text"), "pause", GameText.tooltips("expedition_battle_hud.build_hud.host_pause_button"))
	host.pause_button.pressed.connect(func(): host.pause_toggled.emit())
	btn_row.add_child(host.pause_button)

	host.abort_button = _battle_control(GameText.battle_ui("expedition_provider.request_stage_4"), "retreat", GameText.tooltips("expedition_battle_hud.build_hud.host_abort_button"))
	host.abort_button.pressed.connect(host._on_abort_pressed)
	btn_row.add_child(host.abort_button)

	for btn: Button in btn_row.get_children():
		btn.mouse_entered.connect(func(): host._controls_hovered = true; _sync_controls_alpha(host))
		btn.mouse_exited.connect(func(): host._controls_hovered = false; _sync_controls_alpha(host))
		btn.focus_entered.connect(func(): host._controls_focused = true; _sync_controls_alpha(host))
		btn.focus_exited.connect(func(): host._controls_focused = false; _sync_controls_alpha(host))

	# 左下我方队伍命牌条（清爽实战版：64×74 暖和纸浮牌，点击跟镜并定格右下信息卡）
	var ally_dock  := MarginContainer.new()
	ally_dock.name = "AllySquadDock"
	ally_dock.z_index = 2
	ally_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ally_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ally_dock.offset_left = 14
	ally_dock.offset_bottom = -12
	ally_dock.offset_top = -88
	ally_dock.offset_right = 460
	host.add_child(ally_dock)
	host.ally_strip = HBoxContainer.new()
	host.ally_strip.name = "AllySquadStrip"
	host.ally_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.ally_strip.add_theme_constant_override("separation", 8)
	host.ally_strip.visible = false
	ally_dock.add_child(host.ally_strip)

	# 右下角和纸浮笺单位信息卡（悬停即现 · 左键定格实时追踪 · 布阵态自动抬升避让开战按钮）
	host.unit_inspect_card = UnitInspectCard.new(host._library)
	host.unit_inspect_card.z_index = 3
	host.unit_inspect_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	host.unit_inspect_card.offset_left = -282
	host.unit_inspect_card.offset_right = -14
	host.unit_inspect_card.offset_top = -118
	host.unit_inspect_card.offset_bottom = -12
	host.add_child(host.unit_inspect_card)

	# 可观察暂歇态氛围层：仅极淡暖墨压色，绝不拦截鼠标（暂停期间可自由悬停单位、缩放与拖镜观战）
	host.pause_scrim = ColorRect.new()
	host.pause_scrim.z_index = 1
	host.pause_scrim.color = Color("1b140e", 0.10)
	host.pause_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.pause_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.pause_scrim.visible = false
	host.add_child(host.pause_scrim)

	host.wave_banner = WaveBanner.new()
	host.wave_banner.z_index = 3
	host.wave_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	host.wave_banner.offset_left = 180
	host.wave_banner.offset_right = -180
	host.wave_banner.offset_top = Specs.TOP_STRIP_BOTTOM + 12
	host.wave_banner.offset_bottom = host.wave_banner.offset_top + 40
	host.add_child(host.wave_banner)

	host.wave_pause_banner = PanelContainer.new()
	host.wave_pause_banner.z_index = 2
	host.wave_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.wave_pause_banner.add_theme_stylebox_override("panel", _whisper_pill(host))
	host.wave_pause_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	host.wave_pause_banner.offset_left = -74
	host.wave_pause_banner.offset_right = 74
	host.wave_pause_banner.offset_top = Specs.TOP_STRIP_BOTTOM + 6
	host.wave_pause_banner.offset_bottom = host.wave_pause_banner.offset_top + 26
	host.wave_pause_banner.visible = false
	host.add_child(host.wave_pause_banner)
	host.wave_pause_label = host._paper_label(GameText.battle_ui("expedition_battle_hud.build_hud.host_wave_pause_label"), 11, Color("3c6b4a"))
	host.wave_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.wave_pause_banner.add_child(host.wave_pause_label)

	# 可观察暂歇浮条：立体胡桃木双键座「继续 · 调阵」
	host.pause_banner = PanelContainer.new()
	host.pause_banner.z_index = 3
	host.pause_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_walnut_slab(host, host.pause_banner, 12.0, 5.0, 8.0, 4.0, true, 0.95)
	host.pause_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	host.pause_banner.offset_left = -82
	host.pause_banner.offset_right = 82
	host.pause_banner.offset_top = -54
	host.pause_banner.offset_bottom = -16
	host.pause_banner.visible = false
	host.add_child(host.pause_banner)
	var pause_row  := HBoxContainer.new()
	pause_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_row.add_theme_constant_override("separation", 8)
	host.pause_banner.add_child(pause_row)
	host.pause_resume_button = Button.new()
	host.pause_resume_button.text = GameText.battle_ui("expedition_battle_hud.build_hud.host_pause_resume_button_text")
	host.pause_resume_button.tooltip_text = GameText.tooltips("expedition_battle_hud.build_hud.host_pause_resume_button")
	_style_hud_action(host, host.pause_resume_button)
	host.pause_resume_button.add_theme_color_override("font_color", UI.SEAL)
	host.pause_resume_button.pressed.connect(func(): host.pause_toggled.emit())
	pause_row.add_child(host.pause_resume_button)
	var pause_div2  := ColorRect.new()
	pause_div2.color = Color("8b7252", 0.36)
	pause_div2.custom_minimum_size = Vector2(2, 2)
	pause_div2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause_row.add_child(pause_div2)
	host.pause_redeploy_button = Button.new()
	host.pause_redeploy_button.text = GameText.battle_ui("expedition_report_presenter.build_settlement.host_settle_redeploy_button")
	_style_hud_action(host, host.pause_redeploy_button)
	host.pause_redeploy_button.pressed.connect(func(): host.redeploy_requested.emit())
	pause_row.add_child(host.pause_redeploy_button)

	# 战前排兵布阵底部浮控（左：浅桧木简「重置」 | 中：天然浅桧木点将长栏 | 右：手雕朱泥军印「开战」）
	host.deploy_dock = MarginContainer.new()
	host.deploy_dock.name = "DeployBarDock"
	host.deploy_dock.z_index = 3
	host.deploy_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.deploy_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	host.deploy_dock.offset_left = 18
	host.deploy_dock.offset_right = -18
	host.deploy_dock.offset_top = -110
	host.deploy_dock.offset_bottom = -12
	host.deploy_dock.visible = false
	host.add_child(host.deploy_dock)
	var deploy_row  := HBoxContainer.new()
	deploy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_row.add_theme_constant_override("separation", 12)
	host.deploy_dock.add_child(deploy_row)
	var reset_inner  := HBoxContainer.new()
	reset_inner.size_flags_vertical = Control.SIZE_SHRINK_END
	reset_inner.add_theme_constant_override("separation", 8)
	deploy_row.add_child(reset_inner)
	host.deploy_reset_button = Button.new()
	host.deploy_reset_button.text = GameText.battle_ui("expedition_battle_hud.build_hud.host_deploy_reset_button_text")
	host.deploy_reset_button.tooltip_text = GameText.tooltips("expedition_battle_hud.build_hud.host_deploy_reset_button")
	host.deploy_reset_button.custom_minimum_size = Vector2(68, 34)
	host.deploy_reset_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_cedar_slip_button(host.deploy_reset_button, 16.0, 6.0)
	host.deploy_reset_button.pressed.connect(func():
		host.sound_requested.emit("paper", -16.0)
		host.deployment_reset_requested.emit())
	reset_inner.add_child(host.deploy_reset_button)
	host.deploy_hint_label = _hud_label(host, "", 11, Color("f0d79a"))
	host.deploy_hint_label.visible = false
	reset_inner.add_child(host.deploy_hint_label)
	var left_spacer  := Control.new()
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_row.add_child(left_spacer)

	# 居中天然浅桧木点将长栏：上方完全透明让备战英雄直接站在开阔实景空气中，仅底部绘制温润浅桧木台栏与柔和落地影！
	host.deploy_bench_panel = PanelContainer.new()
	host.deploy_bench_panel.name = "DeployBenchTray"
	host.deploy_bench_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	host.deploy_bench_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var rail_margin  := StyleBoxEmpty.new()
	rail_margin.content_margin_left = 18.0
	rail_margin.content_margin_right = 18.0
	rail_margin.content_margin_top = 0.0
	rail_margin.content_margin_bottom = 4.0
	host.deploy_bench_panel.add_theme_stylebox_override("panel", rail_margin)
	host.deploy_bench_panel.draw.connect(func():
		var s  = host.deploy_bench_panel.size
		if s.x < 40.0 or s.y < 28.0:
			return
		var plank_y  = s.y - 26.0
		var plank_h  := 22.0
		# 柔和落地影
		host.deploy_bench_panel.draw_rect(Rect2(6.0, plank_y + plank_h, s.x - 12.0, 4.0), Color(0.10, 0.07, 0.04, 0.24))
		# 浅桧木横板台面与木纹立面（与本阵檐廊同源质感）
		host.deploy_bench_panel.draw_rect(Rect2(4.0, plank_y, s.x - 8.0, 5.0), Color("f2e6cc", 0.94))
		host.deploy_bench_panel.draw_rect(Rect2(2.0, plank_y + 5.0, s.x - 4.0, plank_h - 5.0), Color("e5d4b0", 0.94))
		host.deploy_bench_panel.draw_texture_rect(BAMBOO_TEX, Rect2(4.0, plank_y + 1.0, s.x - 8.0, plank_h - 2.0), true, Color(1.0, 0.96, 0.88, 0.52))
		host.deploy_bench_panel.draw_rect(Rect2(6.0, plank_y, s.x - 12.0, 1.5), Color(1.0, 0.99, 0.95, 0.85))
		host.deploy_bench_panel.draw_rect(Rect2(4.0, plank_y + plank_h - 2.0, s.x - 8.0, 2.0), Color("8d6e47", 0.42))
		# 左右浅雕木榫端头
		host.deploy_bench_panel.draw_rect(Rect2(0.0, plank_y + 2.0, 4.0, plank_h - 3.0), Color("b8986b", 0.92))
		host.deploy_bench_panel.draw_rect(Rect2(s.x - 4.0, plank_y + 2.0, 4.0, plank_h - 3.0), Color("b8986b", 0.92)))
	deploy_row.add_child(host.deploy_bench_panel)
	var bench_shell  := HBoxContainer.new()
	bench_shell.alignment = BoxContainer.ALIGNMENT_CENTER
	bench_shell.add_theme_constant_override("separation", 8)
	host.deploy_bench_panel.add_child(bench_shell)
	host.deploy_budget_label = host._paper_label("", 10, Color("6c573f"))
	host.deploy_budget_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.deploy_budget_label.size_flags_vertical = Control.SIZE_SHRINK_END
	host.deploy_budget_label.custom_minimum_size = Vector2(0, 22)
	host.deploy_budget_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.deploy_budget_label.mouse_filter = Control.MOUSE_FILTER_PASS
	host.deploy_budget_label.visible = false
	bench_shell.add_child(host.deploy_budget_label)
	host.deploy_bench_row = HBoxContainer.new()
	host.deploy_bench_row.name = "DeployBenchRow"
	host.deploy_bench_row.add_theme_constant_override("separation", 8)
	bench_shell.add_child(host.deploy_bench_row)
	host.deploy_bench_empty = host._paper_label(GameText.battle_ui("expedition_battle_hud.build_hud.host_deploy_bench_empty"), 11, UI.MUTED)
	host.deploy_bench_empty.size_flags_vertical = Control.SIZE_SHRINK_END
	host.deploy_bench_empty.custom_minimum_size = Vector2(0, 22)
	host.deploy_bench_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	host.deploy_bench_empty.tooltip_text = GameText.tooltips("expedition_battle_hud.build_hud.host_deploy_bench_empty")
	host.deploy_bench_empty.mouse_filter = Control.MOUSE_FILTER_PASS
	host.deploy_bench_empty.visible = false
	bench_shell.add_child(host.deploy_bench_empty)

	var right_spacer  := Control.new()
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_row.add_child(right_spacer)
	host.deploy_start_button = Button.new()
	host.deploy_start_button.name = "DeployStartButton"
	host.deploy_start_button.text = GameText.battle_ui("expedition_battle_hud.build_hud.host_deploy_start_button_text")
	host.deploy_start_button.tooltip_text = GameText.tooltips("expedition_battle_hud.build_hud.host_deploy_start_button")
	host.deploy_start_button.custom_minimum_size = Vector2(130, 46)
	host.deploy_start_button.size_flags_vertical = Control.SIZE_SHRINK_END
	host.deploy_start_button.add_theme_font_size_override("font_size", 15)
	host.deploy_start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.button_icon(host.deploy_start_button, "start", 18)
	UI.style_war_order_button(host.deploy_start_button, "vermilion", 24.0, 8.0)
	host.deploy_start_button.pressed.connect(func():
		host.sound_requested.emit("wood", -14.0)
		host.deployment_confirm_requested.emit())
	deploy_row.add_child(host.deploy_start_button)

	# 战前非法落格轻提示条（无弹窗打断）
	host.deploy_feedback_pill = PanelContainer.new()
	host.deploy_feedback_pill.z_index = 4
	host.deploy_feedback_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.deploy_feedback_pill.add_theme_stylebox_override("panel", _whisper_pill(host))
	host.deploy_feedback_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	host.deploy_feedback_pill.offset_left = -150
	host.deploy_feedback_pill.offset_right = 150
	host.deploy_feedback_pill.offset_top = -134
	host.deploy_feedback_pill.offset_bottom = -108
	host.deploy_feedback_pill.visible = false
	host.add_child(host.deploy_feedback_pill)
	host.deploy_feedback_label = host._paper_label("", 11, UI.SEAL)
	host.deploy_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host.deploy_feedback_pill.add_child(host.deploy_feedback_label)

	host.hud.visible = false
	host.controls_bar.visible = false
	host.abort_button.visible = false


static func _sync_camera_reset_state(host: Control) -> void:
	if host.reset_cam_button != null:
		host.reset_cam_button.disabled = not host.battle_view.is_camera_offset()


static func _clear_ally_strip(host: Control) -> void:
	host._ally_tokens.clear()
	if host.ally_strip != null:
		for child in host.ally_strip.get_children():
			child.queue_free()
		host.ally_strip.visible = false


static func _sync_ally_strip(host: Control, units: Array, live: bool) -> void:
	if host.ally_strip == null:
		return
	if not live:
		host.ally_strip.visible = false
		return
	var allies: Array[Dictionary] = []
	for u in units:
		if u is Dictionary and String(u.get("team", "")) == "red":
			allies.append(u)
	host.ally_strip.visible = not allies.is_empty()
	if allies.is_empty():
		return
	var seen_ids  := {}
	for u in allies:
		var uid  := str(u.get("id", ""))
		var vis  := str(u.get("visual", ""))
		if uid.is_empty() or vis.is_empty():
			continue
		seen_ids[uid] = true
		var tok: AllyToken = host._ally_tokens.get(uid)
		if tok == null or not is_instance_valid(tok) or tok.visual_id != vis:
			if tok != null and is_instance_valid(tok):
				tok.queue_free()
			tok = AllyToken.new(host._library, uid, vis)
			tok.hovered_changed.connect(func(id: String, entered: bool):
				host._token_hovered_id = id if entered else ("" if host._token_hovered_id == id else host._token_hovered_id)
				if host.battle_view != null and host.battle_view.has_method("set_focused_unit"):
					host.battle_view.set_focused_unit(id if entered else "")
				_refresh_inspect_card(host))
			tok.focus_requested.connect(func(id: String):
				if host.battle_view != null and host.battle_view.has_method("focus_unit"):
					host.battle_view.focus_unit(id))
			host.ally_strip.add_child(tok)
			host._ally_tokens[uid] = tok
		var uname  = _resolve_unit_name(host, u, host._last_snapshot)
		tok.update_unit(float(u.get("hp", 0.0)), float(u.get("max_hp", 1.0)), uname, host._motion_enabled)
	for stale_id in host._ally_tokens.keys():
		if not seen_ids.has(stale_id):
			var stale: Node = host._ally_tokens[stale_id]
			if is_instance_valid(stale):
				stale.queue_free()
			host._ally_tokens.erase(stale_id)


static func _resolve_unit_name(host: Control, unit: Dictionary, snap: Dictionary) -> String:
	var uname  := str(unit.get("name", ""))
	if uname.is_empty():
		var ally_names: Dictionary = snap.get("ally_names", {})
		uname = str(ally_names.get(str(unit.get("id", "")), ""))
	if uname.is_empty() and bool(unit.get("boss", false)):
		uname = str(snap.get("boss_title", ""))
	if uname.is_empty():
		uname = host._library.title(str(unit.get("visual", "")))
	return uname


static func _hide_inspect_card(host: Control, immediate := false) -> void:
	if host.unit_inspect_card == null:
		return
	host._inspect_visible = false
	if host._inspect_tween != null:
		host._inspect_tween.kill()
		host._inspect_tween = null
	if immediate or not host._motion_enabled or not host.is_inside_tree():
		host.unit_inspect_card.visible = false
		host.unit_inspect_card.modulate.a = 0.0
		return
	host._inspect_tween = TweenSlots.restart_tween(host, &"inspect_tween")
	host._inspect_tween.tween_property(host.unit_inspect_card, "modulate:a", 0.0, 0.10)
	host._inspect_tween.tween_callback(func():
		if is_instance_valid(host.unit_inspect_card) and not host._inspect_visible:
			host.unit_inspect_card.visible = false)


static func _refresh_inspect_card(host: Control) -> void:
	if host.unit_inspect_card == null or host._last_snapshot.is_empty() or host._settling:
		_hide_inspect_card(host, true)
		return
	var settlement: Dictionary = host._last_snapshot.get("settlement", {})
	if not settlement.is_empty():
		_hide_inspect_card(host, true)
		return
	var units: Array = host._last_snapshot.get("units", [])
	if units.is_empty():
		_hide_inspect_card(host, true)
		return
	var by_id  := {}
	for u in units:
		if u is Dictionary:
			by_id[str(u.get("id", ""))] = u
	var pinned_id  := String(host.battle_view.get_pinned_unit()) if (host.battle_view != null and host.battle_view.has_method("get_pinned_unit")) else ""
	if not pinned_id.is_empty() and not by_id.has(pinned_id):
		if host.battle_view != null and host.battle_view.has_method("set_pinned_unit"):
			host.battle_view.set_pinned_unit("")
		pinned_id = ""
	var hover_id  = host._token_hovered_id
	if hover_id.is_empty() and host.battle_view != null and host.battle_view.has_method("get_hovered_unit"):
		hover_id = String(host.battle_view.get_hovered_unit())
	var target_id  = hover_id if (not hover_id.is_empty() and by_id.has(hover_id)) else pinned_id
	if target_id.is_empty() or not by_id.has(target_id):
		_hide_inspect_card(host, false)
		return
	var unit: Dictionary = by_id[target_id]
	var uname  = _resolve_unit_name(host, unit, host._last_snapshot)
	var foe_id  := str(unit.get("target_id", ""))
	var foe_name  = _resolve_unit_name(host, by_id[foe_id], host._last_snapshot) if by_id.has(foe_id) else ""
	var is_pinned  = (target_id == pinned_id)
	# 布阵态自动抬升至「开战」按钮上方，战斗态贴合右下角留白区，零遮挡
	if host._is_deploying:
		host.unit_inspect_card.offset_bottom = -70
		host.unit_inspect_card.offset_top = -176
	else:
		host.unit_inspect_card.offset_bottom = -12
		host.unit_inspect_card.offset_top = -118
	(host.unit_inspect_card as UnitInspectCard).update_unit(unit, uname, foe_name, is_pinned, host._is_deploying)
	if not host._inspect_visible:
		host._inspect_visible = true
		if host._inspect_tween != null:
			host._inspect_tween.kill()
			host._inspect_tween = null
		host.unit_inspect_card.visible = true
		if host._motion_enabled and host.is_inside_tree():
			host._inspect_tween = TweenSlots.restart_tween(host, &"inspect_tween")
			host._inspect_tween.tween_property(host.unit_inspect_card, "modulate:a", 1.0, 0.12)
		else:
			host.unit_inspect_card.modulate.a = 1.0


static func _sync_controls_alpha(host: Control) -> void:
	if host.controls_bar == null:
		return
	var active  = host._controls_hovered or host._controls_focused or host._is_paused or host._current_speed >= 1.5 or host._retreat_armed
	var target  := 1.0 if active else 0.82
	if host._controls_tween != null:
		host._controls_tween.kill()
		host._controls_tween = null
	if not host._motion_enabled or not host.controls_bar.is_visible_in_tree():
		host.controls_bar.modulate.a = target
		return
	host._controls_tween = TweenSlots.restart_tween(host, &"controls_tween")
	host._controls_tween.tween_property(host.controls_bar, "modulate:a", target, 0.16)


static func _reset_wave_highlight(host: Control) -> void:
	if host._wave_tween != null:
		host._wave_tween.kill()
		host._wave_tween = null
	host._wave_track.bg_color = Color(TRACK_INK.r, TRACK_INK.g, TRACK_INK.b, 0.55)


static func _highlight_wave(host: Control) -> void:
	_reset_wave_highlight(host)
	host._wave_track.bg_color = Color("d8a95d")
	host._wave_tween = TweenSlots.restart_tween(host, &"wave_tween")
	host._wave_tween.tween_property(host._wave_track, "bg_color", Color(TRACK_INK.r, TRACK_INK.g, TRACK_INK.b, 0.55), 0.48)


static func _on_wave_arrived(host: Control) -> void:
	_highlight_wave(host)


static func _hide_wave_banner(host: Control) -> void:
	if host._wave_banner_tween != null:
		host._wave_banner_tween.kill()
		host._wave_banner_tween = null
	if host.wave_banner != null:
		host.wave_banner.visible = false
		host.wave_banner.modulate.a = 0.0


static func _show_wave_banner(host: Control, caption: String) -> void:
	if host.wave_banner == null or not host._motion_enabled or caption.is_empty():
		return
	_hide_wave_banner(host)
	host.sound_requested.emit("wave_drum", -17.0)
	(host.wave_banner as WaveBanner).text = caption
	host.wave_banner.visible = true
	host.wave_banner.modulate.a = 0.0
	host.wave_banner.queue_redraw()
	host._wave_banner_tween = TweenSlots.restart_tween(host, &"wave_banner_tween")
	host._wave_banner_tween.tween_property(host.wave_banner, "modulate:a", 1.0, 0.14)
	host._wave_banner_tween.tween_interval(0.48)
	host._wave_banner_tween.tween_property(host.wave_banner, "modulate:a", 0.0, 0.25)
	host._wave_banner_tween.tween_callback(func(): host.wave_banner.visible = false)


static func _hud_label(host: Control, text: String, font_size: int, color: Color) -> Label:
	var label  = host._label(text, font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", HUD_INK)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color("1f181295"))
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_constant_override("shadow_offset_x", 0)
	return label


static func _sync_deploy_bench(host: Control, snapshot: Dictionary) -> void:
	if host.deploy_bench_row == null:
		return
	var bench: Array = snapshot.get("bench_members", [])
	var cost  := int(snapshot.get("party_cost", 0))
	var budget  := int(snapshot.get("party_budget", 0))
	if host.deploy_budget_label != null:
		host.deploy_budget_label.visible = budget > 0
		host.deploy_budget_label.text = "%d/%d" % [cost, budget]
		host.deploy_budget_label.tooltip_text = GameText.tooltips("expedition_battle_hud.sync_deploy_bench.host_deploy_budget_label") % [cost, budget]
	var sig  := JSON.stringify([bench, host._motion_enabled])
	if sig == host._bench_sig:
		return
	host._bench_sig = sig
	for child in host.deploy_bench_row.get_children():
		child.queue_free()
	for entry in bench:
		if not entry is Dictionary:
			continue
		var card  := DeployBenchCard.new(host._library, entry, host._motion_enabled)
		card.quick_deploy_requested.connect(func(hid: String):
			host.sound_requested.emit("wood", -15.0)
			host.deployment_bench_quick_requested.emit(hid))
		host.deploy_bench_row.add_child(card)
	var has_bench  := not bench.is_empty()
	host.deploy_bench_row.visible = has_bench
	if host.deploy_bench_empty != null:
		host.deploy_bench_empty.visible = not has_bench


static func _update_hud(host: Control, snapshot: Dictionary) -> void:
	var deploying  := String(snapshot.get("phase", "")) == "deploy"
	host._is_deploying = deploying
	var waves  := maxi(1, int(snapshot.get("waves", 1)))
	var wave  := clampi(int(snapshot.get("wave", 0)) + 1, 1, waves)
	var title  := str(snapshot.get("stage_name", ""))
	if title.is_empty():
		title = str(snapshot.get("settlement", {}).get("stage", "")).split("·")[-1].strip_edges()
	host.stage_label.text = title if not title.is_empty() else str(snapshot.get("map", {}).get("name", GameText.battle_ui("expedition_provider.stage_name")))
	if deploying:
		if host._settling:
			host._reset_ending()
		host._saw_combat = false
		host._disarm_retreat()
		_hide_wave_banner(host)
		_update_roster(host, snapshot)
		var pcount  := int(snapshot.get("party_count", 0))
		var pcap  := int(snapshot.get("party_cap", 0))
		if pcap <= 0:
			var red_n  := 0
			for u in snapshot.get("units", []):
				if u is Dictionary and String(u.get("team", "")) == "red":
					red_n += 1
			pcount = red_n
		host.wave_label.visible = pcap > 0
		host.wave_label.text = "%d/%d" % [pcount, pcap] if pcap > 0 else ""
		host.battle_detail.visible = false
		host.tug_of_war_bar.visible = false
		host.wave_bar.visible = false
		var deploy_half  := 112.0 if (host.team_label != null and host.team_label.visible) else 86.0
		host.hud.offset_left = -deploy_half
		host.hud.offset_right = deploy_half
		host.hud.show()
		host.battle_view.set_camera_enabled(true)
		_sync_ally_strip(host, [], false)
		host.command_menu_available = false
		host._set_command_menu_visible(false)
		host.abort_button.visible = false
		if host.pause_banner != null:
			host.pause_banner.visible = false
		if host.pause_scrim != null:
			host.pause_scrim.visible = false
		if host.wave_pause_banner != null:
			host.wave_pause_banner.visible = false
		if host.deploy_dock != null:
			host.deploy_dock.visible = true
			var fixed_cells: Array = snapshot.get("fixed_cells", [])
			if host.deploy_hint_label != null:
				host.deploy_hint_label.visible = not fixed_cells.is_empty()
				host.deploy_hint_label.text = GameText.battle_ui("expedition_battle_hud.update_hud.host_deploy_hint_label_text")
			if host.deploy_start_button != null:
				host.deploy_start_button.disabled = pcount <= 0
				host.deploy_start_button.tooltip_text = GameText.tooltips("expedition_battle_hud.update_hud.host_deploy_start_button") if pcount <= 0 else GameText.tooltips("expedition_battle_hud.update_hud")
			_sync_deploy_bench(host, snapshot)
		_refresh_inspect_card(host)
		return
	if host.deploy_dock != null:
		host.deploy_dock.visible = false
	if host.deploy_feedback_pill != null:
		host.deploy_feedback_pill.visible = false
	host.hud.offset_left = -Specs.STATUS_WIDTH * 0.5
	host.hud.offset_right = Specs.STATUS_WIDTH * 0.5
	host.battle_detail.visible = true
	host.tug_of_war_bar.visible = true

	var ally_alive  := 0
	var enemy_alive  := 0
	var ally_hp  := 0.0
	var enemy_hp  := 0.0
	var has_boss  := false
	var boss_hp  := 0.0
	var boss_max_hp  := 0.0
	for unit in snapshot.get("units", []):
		if not unit is Dictionary:
			continue
		var hp  := maxf(0.0, float(unit.get("hp", 0.0)))
		var team  := String(unit.get("team", "red"))
		if team == "red":
			ally_hp += hp
			if hp > 0.0:
				ally_alive += 1
		else:
			enemy_hp += hp
			if hp > 0.0:
				enemy_alive += 1
			if bool(unit.get("boss", false)):
				has_boss = true
				boss_hp += hp
				boss_max_hp += maxf(1.0, float(unit.get("max_hp", 1.0)))

	var boss_name  := str(snapshot.get("boss_title", ""))
	var is_duel  := bool(snapshot.get("duel", false)) or has_boss
	if is_duel and not boss_name.is_empty() and waves == 1:
		# Show the boss name cleanly once in the header (wave_banner announces "首 领 决 斗" without repeating the name!).
		host.wave_label.visible = true
		host.wave_label.text = boss_name
	elif waves <= 1:
		host.wave_label.visible = false
		host.wave_label.text = ""
	else:
		host.wave_label.visible = true
		host.wave_label.text = "%d/%d" % [wave, waves]

	if host.tug_of_war_bar is TugOfWarBar:
		var bar  := host.tug_of_war_bar as TugOfWarBar
		bar.set_momentum(ally_hp, enemy_hp, is_duel)
		bar.set_boss_health(has_boss and boss_max_hp > 0.0, boss_hp, boss_max_hp)

	var wave_elapsed  := float(snapshot.get("wave_elapsed", 0.0))
	var wave_seconds  := float(snapshot.get("wave_seconds", 0.0))
	var wave_left  := maxf(0.0, wave_seconds - wave_elapsed)
	var timeout_warn  := wave_seconds > 0.0 and wave_left <= 5.0 and not bool(snapshot.get("wave_pause", false)) and not bool(snapshot.get("finished", false))
	# 平时隐藏跳动秒表减轻视线负担，仅临近单波超时最后 5 秒浮现倒计时预警
	host.battle_detail.visible = timeout_warn
	host.battle_detail.text = "%ds" % ceili(wave_left) if timeout_warn else ""
	host.battle_detail.add_theme_color_override("font_color", Color("f79f7c"))
	if host._wave_fill != null:
		host._wave_fill.bg_color = Color("d8684e") if timeout_warn else Color("e0c28a", 0.90)
	host.battle_detail.tooltip_text = GameText.tooltips("expedition_battle_hud.update_hud.host_battle_detail") % [ally_alive, enemy_alive]
	host.battle_detail.mouse_filter = Control.MOUSE_FILTER_PASS

	var progress  := float(snapshot.get("progress", 0.0))
	if bool(snapshot.get("finished", false)):
		progress = 1.0
	# Hide the thin wave progress bar on single-wave duels so only the boss bar sits cleanly at top!
	host.wave_bar.visible = waves > 1
	host.wave_bar.value = clampf(progress, 0.0, 1.0) * 100.0

	var settlement: Dictionary = snapshot.get("settlement", {})
	var live  := settlement.is_empty()
	_update_roster(host, snapshot)
	host.battle_view.set_camera_enabled(live)
	_sync_ally_strip(host, snapshot.get("units", []), live)
	_sync_camera_reset_state(host)
	if host.speed_button != null and host.pause_button != null:
		host._current_speed = float(snapshot.get("playback_speed", host._current_speed))
		host._is_paused = bool(snapshot.get("paused", false))
		host.speed_button.text = "2×" if host._current_speed >= 1.5 else "1×"
		host.speed_button.add_theme_color_override("font_color", UI.SEAL if host._current_speed >= 1.5 else UI.INK)
		host.pause_button.text = GameText.battle_ui("expedition_battle_hud.build_hud.host_pause_resume_button_text") if host._is_paused else GameText.battle_ui("expedition_battle_hud.build_hud.host_pause_button_text")
		host.pause_button.add_theme_color_override("font_color", UI.SEAL if host._is_paused else UI.INK)
		if host.pause_banner != null:
			host.pause_banner.visible = live and host._is_paused
		if host.pause_scrim != null:
			host.pause_scrim.visible = live and host._is_paused
		_sync_controls_alpha(host)
	# 暂停态由底中「继续 · 调阵」统一接管，收隐战斗控条消除重复的第二个「继续」按钮
	host.command_menu_available = live and not host._is_paused and not bool(snapshot.get("finished", false))
	host.abort_button.visible = host.command_menu_available
	if not host.command_menu_available:
		host._set_command_menu_visible(false)

	if host.wave_pause_banner != null:
		var pausing_wave  := live and bool(snapshot.get("wave_pause", false))
		host.wave_pause_banner.visible = pausing_wave
		if pausing_wave:
			host.wave_pause_label.text = GameText.battle_ui("expedition_battle_hud.update_hud.host_wave_pause_label_text") % maxf(0.0, float(snapshot.get("wave_pause_remaining", 0.0)))

	var banner_key  := "%s:%d" % [str(snapshot.get("stage_id", title)), wave]
	if live and not bool(snapshot.get("finished", false)) and not bool(snapshot.get("wave_pause", false)) and banner_key != host._last_banner_key:
		host._last_banner_key = banner_key
		if is_duel and not boss_name.is_empty():
			_show_wave_banner(host, GameText.battle_ui("expedition_battle_hud.update_hud"))
		else:
			var cn: String = WAVE_CN[wave - 1] if wave - 1 < WAVE_CN.size() else str(wave)
			_show_wave_banner(host, GameText.battle_ui("expedition_battle_hud.update_hud_2") % cn)

	if live:
		if host._settling:
			host._reset_ending()
			host._saw_combat = false
		host.hud.show()
		if not snapshot.get("finished", false) and not snapshot.get("units", []).is_empty():
			host._saw_combat = host.is_visible_in_tree() and host.get_window().visible
		_refresh_inspect_card(host)
		return

	_hide_inspect_card(host, true)
	host._show_settlement(settlement)
	if host._settling:
		return
	host._settling = true
	if host._saw_combat and host.is_visible_in_tree() and host.get_window().visible:
		host.sound_requested.emit("victory_stamp" if host._last_won else "defeat_drum", -14.0 if host._last_won else -16.0)
	if not host._saw_combat or not host._motion_enabled or not host.is_visible_in_tree() or not host.get_window().visible:
		host._finish_ending()
		return

	var fall_time: float = host.battle_view.mark_final_falls()
	var mourn: bool = not settlement.get("won", false) or settlement.get("mutual", false)
	var pause  := maxf(0.22, minf(0.36, fall_time + 0.06))
	if mourn:
		pause = maxf(0.45, fall_time + 0.20)
	if settlement.get("defeat_reason") == "timeout" and fall_time <= 0.0:
		pause = 0.18
	host._set_actions_enabled(false)
	host.settle_panel.modulate.a = 0.0
	host.settle_scrim.modulate.a = 0.0
	host.settle_actions.modulate.a = 0.0
	host._ending_tween = TweenSlots.restart_tween(host, &"ending_tween").set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	host._ending_tween.tween_interval(pause)
	host._ending_tween.tween_callback(host._reveal_report)
	var reveal  := 0.22 if mourn else 0.16
	host._ending_tween.tween_property(host.settle_scrim, "modulate:a", 1.0, reveal)
	host._ending_tween.parallel().tween_property(host.settle_panel, "modulate:a", 1.0, reveal)
	# 操作按钮随和纸战报笺同步轻快浮现，杜绝卷面已现而右下底栏空缺的错觉
	host._ending_tween.parallel().tween_property(host.settle_actions, "modulate:a", 1.0, reveal).set_delay(0.06)
	host._ending_tween.tween_callback(host._finish_ending)


## 战场顶部精简队伍标识：单队作战时隐藏冗余队名，仅双队并行或二队出战时标示。
static func _update_roster(host: Control, snapshot: Dictionary) -> void:
	if host.roster_label != null:
		host.roster_label.visible = false
		host.roster_label.text = ""
	if host.team_label != null:
		var team  := str(snapshot.get("team_label", ""))
		var show_team  := bool(snapshot.get("dual_active", false)) and not team.is_empty()
		host.team_label.text = team if show_team else ""
		host.team_label.visible = show_team


static func _whisper_pill(host: Control) -> StyleBoxFlat:
	var box  := StyleBoxFlat.new()
	box.bg_color = Color("f6efe0", 0.90)
	box.set_border_width_all(0)
	box.set_corner_radius_all(3)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 2)
	box.shadow_color = Color(0.14, 0.10, 0.06, 0.18)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


static func _style_walnut_slab(host: Control, panel: PanelContainer, pad_x := 10.0, pad_top := 4.0, pad_bot := 6.0, _depth := 2.0, with_pins := true, alpha := 0.95) -> void:
	# 复古像素阶梯「锻铁包钉深杉木阵牌」（与本阵木札体系同源，去现代玻璃/塑料光泽）
	var empty  := StyleBoxEmpty.new()
	empty.content_margin_left = pad_x
	empty.content_margin_right = pad_x
	empty.content_margin_top = pad_top
	empty.content_margin_bottom = pad_bot
	panel.add_theme_stylebox_override("panel", empty)
	panel.draw.connect(func():
		var s  := panel.size.floor()
		if s.x < 12.0 or s.y < 12.0:
			return
		var body  := Rect2(Vector2.ZERO, Vector2(s.x, maxf(8.0, s.y - 2.0)))
		var step  := 2.0
		# 与本阵、历书同源的清雅暖和纸浮札（柔和落地影 + 手抄和纸肌理 + 日光顶沿，零暗黑厚盒与铁皮铆钉）
		panel.draw_rect(Rect2(step, 2.0, body.size.x - step * 2.0, body.size.y), Color(0.14, 0.10, 0.06, 0.22))
		panel.draw_rect(Rect2(0.0, step + 2.0, body.size.x, body.size.y - step * 2.0), Color(0.14, 0.10, 0.06, 0.22))
		var top_p  := Color("f6efe0", alpha)
		var bot_p  := Color("ebe0c7", alpha)
		panel.draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, body.size.y), bot_p)
		panel.draw_rect(Rect2(0.0, step, body.size.x, body.size.y - step * 2.0), bot_p)
		panel.draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, floorf(body.size.y * 0.58)), top_p)
		panel.draw_rect(Rect2(0.0, step, body.size.x, maxf(0.0, floorf(body.size.y * 0.58) - step)), top_p)
		panel.draw_texture_rect(WASHI_TEX, body.grow(-2.0), true, Color(0.96, 0.92, 0.80, 0.40))
		panel.draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, 1.5), Color(1.0, 0.99, 0.94, 0.82))
		panel.draw_rect(Rect2(step, body.end.y - 2.0, body.size.x - step * 2.0, 2.0), Color(0.36, 0.27, 0.16, 0.20)))


static func present_team_navigation(host: Control, current_team: int, snapshots: Dictionary) -> void:
	for index in range(host.command_team_buttons.size()):
		var button: Button = host.command_team_buttons[index]
		var current := index == current_team
		var snapshot: Dictionary = snapshots.get(index, {})
		var idle := snapshot.is_empty() and not current
		var copy := CopyCatalog.EXPEDITION
		if current:
			button.text = copy["team_current"]
		elif idle:
			button.text = copy["team_idle"]
		else:
			button.text = String(snapshot.get("stage_name", copy["team_active"]))
		button.accessibility_name = "%s，%s" % [Glossary.team_name(index), button.text]
		button.disabled = current or idle
		button.add_theme_color_override("font_disabled_color", UI.SEAL if current else UI.MUTED)
		button.add_theme_color_override("icon_disabled_color", Color.WHITE if current else Color(1, 1, 1, 0.48))


static func _battle_control(title: String, icon: String, tip: String) -> Button:
	var button := Button.new()
	button.text = title
	button.clip_text = true
	button.tooltip_text = tip
	button.custom_minimum_size = BATTLE_CONTROL_SIZE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_font_override("font", UI.Typography.ACTION)
	button.add_theme_font_size_override("font_size", 12)
	if icon.is_empty():
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", BATTLE_CONTROL_ICON_SIZE)
	else:
		UI.button_icon(button, icon, BATTLE_CONTROL_ICON_SIZE)
	button.add_theme_constant_override("v_separation", 1)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 4
	empty.content_margin_right = 4
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	button.set_meta("ui_custom_feedback", true)
	button.add_theme_stylebox_override("focus", UI.focus_ring())
	button.add_theme_color_override("font_disabled_color", UI.MUTED)
	button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.48))
	_set_battle_control_ink(button)
	return button


static func _set_battle_control_ink(button: Button, armed := false) -> void:
	button.add_theme_color_override("font_color", UI.SEAL if armed else UI.INK)
	button.add_theme_color_override("font_hover_color", UI.SEAL)
	button.add_theme_color_override("font_hover_pressed_color", UI.SEAL)
	button.add_theme_color_override("font_pressed_color", UI.SEAL)
	button.add_theme_color_override("font_focus_color", UI.SEAL if armed else UI.INK)


static func _style_hud_action(host: Control, button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 24
	button.add_theme_font_override("font", UI.Typography.HEADING)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_constant_override("outline_size", 0)
	button.add_theme_color_override("font_color", UI.INK)
	button.add_theme_constant_override("shadow_offset_x", 0)
	button.add_theme_constant_override("shadow_offset_y", 0)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("1f1710"))
	button.add_theme_color_override("font_pressed_color", UI.SEAL)
	var empty  := StyleBoxEmpty.new()
	empty.content_margin_left = 7
	empty.content_margin_right = 7
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	button.add_theme_stylebox_override("normal", empty)
	var hover := UI.flat_box({
		"bg_color": Color("dfd0b0", 0.62),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"content_margin_left": 7,
		"content_margin_right": 7,
		"content_margin_top": 2,
		"content_margin_bottom": 2,
	})
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	var pressed  := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("d5c199", 0.82)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	UI.set_icon_surface(button, &"light")
