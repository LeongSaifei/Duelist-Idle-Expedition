extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Builds expedition map controls, chapter chrome and the departure overlay.


const Specs = preload("res://scripts/views/expedition/expedition_page_specs.gd")
const UI=preload("res://scripts/views/shared/ui_theme.gd")
const UIIcons = preload("res://scripts/views/shared/ui_icons.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex/codex_habitat.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")
const MAP_OVERLAY_Z = Specs.MAP_OVERLAY_Z
static var CHAPTER_NUMERALS := Specs.CHAPTER_NUMERALS
const REGION_UI_THEMES = Specs.REGION_UI_THEMES
const REGION_CTA_PALETTES = Specs.REGION_CTA_PALETTES


static func _style_cedar_action(host: Control, button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.Typography.apply(button, &"caption")
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("5e4b36"))
	for st in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(st, Color("291d13"))
	button.add_theme_color_override("font_pressed_color", Color("9c3828"))
	var empty  := StyleBoxEmpty.new()
	empty.content_margin_left = 6.0
	empty.content_margin_right = 6.0
	empty.content_margin_top = 2.0
	empty.content_margin_bottom = 2.0
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("disabled", empty)
	var hover := UI.flat_box({
		"bg_color": Color("dccfb4", 0.55),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"content_margin_left": 6.0,
		"content_margin_right": 6.0,
		"content_margin_top": 2.0,
		"content_margin_bottom": 2.0,
	}).duplicate() as StyleBoxFlat
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)


static func _skin(host: Control) -> void:
	for label in [host.stage_seal, host.wave_count, host.status]:
		label.add_theme_color_override("font_color", Color("66533e"))
	host.party_count.add_theme_color_override("font_color", Color("6e5a42"))
	host.party_empty.add_theme_color_override("font_color", Color("7a654b"))
	host.reward_label.add_theme_color_override("default_color", Color("4c3b29"))
	UI.Typography.apply(host.stage_name, &"heading")
	host.stage_name.add_theme_font_size_override("font_size", 17)
	host.stage_name.add_theme_color_override("font_color", Color("332418"))
	# Engraved plain ink terrain label inside wooden tally (zero HTML pill box!).
	host.stage_seal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	host.stage_seal.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	host.stage_seal.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	host.stage_seal.add_theme_color_override("font_color", Color("7a5f42"))

	# Full-bleed floating-island bottom overlay: zero heavy full-width dark slab!
	# Left floating light-hinoki party tray + open transparent middle river + right floating war-order tally.
	var footer: PanelContainer = host.preparation_row.get_parent()
	footer.reparent(host.map_view)
	footer.z_index = MAP_OVERLAY_Z
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 18.0
	footer.offset_right = -18.0
	footer.offset_bottom = -14.0
	footer.offset_top = -102.0
	footer.custom_minimum_size = Vector2.ZERO
	footer.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	host.preparation_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.preparation_row.size_flags_vertical = Control.SIZE_SHRINK_END

	var action_div  := host.preparation_row.find_child("ActionDivider", false, false) as Control
	if action_div != null:
		action_div.visible = false

	# 编队调整已整体移入关卡内战前布阵态：舆图页隐藏底部大编队托盘，彻底释放浮世绘河岸画幅。
	var party_island  := PanelContainer.new()
	party_island.name = "PartyIsland"
	party_island.visible = false
	party_island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_island.size_flags_vertical = Control.SIZE_SHRINK_END
	var party_idx  = host.party_panel.get_index()
	host.preparation_row.add_child(party_island)
	host.preparation_row.move_child(party_island, party_idx)
	host.party_panel.reparent(party_island)
	host.party_panel.visible = false
	host.party_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 复古锻铁护角朱漆军令木牌（与本阵木札体系同源）
	UI.button_icon(host.start_button, "start", 18)
	host.start_button.custom_minimum_size = Vector2(130, 46)
	host.start_button.size_flags_vertical = Control.SIZE_SHRINK_END
	host.start_button.add_theme_font_size_override("font_size", 15)
	host.start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_war_order_button(host.start_button, "vermilion", 22.0, 8.0)

	# Light antique-hinoki & brass pull-ring chest clasp (浅桧黄铜拉环匣扣).
	host.team_button.theme_type_variation = "UtilityButton"
	host.team_button.toggle_mode = true
	host.team_button.custom_minimum_size = Vector2(64, 46)
	host.team_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.team_button.add_theme_font_size_override("font_size", 13)
	host.team_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_chest_clasp_button(host.team_button, 12.0, 9.0)
	host.party_count.tooltip_text = GameText.tooltips("expedition_page_canvas.skin.host_party_count")
	# Hide redundant "3 / 5" counter — the 5 visible deployment slots communicate count directly!
	host.party_count.visible = false
	host.preparation_row.get_parent().z_index = MAP_OVERLAY_Z
	var team_col  := host.team_button.get_parent() as VBoxContainer
	if team_col != null:
		team_col.alignment = BoxContainer.ALIGNMENT_CENTER

	# Open transparent spacer between left party island and right war-order button (lets the river breathe!).
	var stage_details: VBoxContainer = host.stage_name.get_parent().get_parent()
	var spacer  := Control.new()
	spacer.name = "RailSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.preparation_row.add_child(spacer)
	host.preparation_row.move_child(spacer, party_island.get_index() + 1)

	host.war_letter = PanelContainer.new()
	host.war_letter.name = "WarLetter"
	host.war_letter.z_index = MAP_OVERLAY_Z
	host.war_letter.mouse_filter = Control.MOUSE_FILTER_STOP
	host.war_letter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	host.war_letter.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	host.war_letter.grow_vertical = Control.GROW_DIRECTION_END
	host.war_letter.offset_right = -18.0
	host.war_letter.offset_top = 16.0
	host.war_letter.offset_left = -196.0
	var letter_box := UI.flat_box({
		"bg_color": Color("f6efe0", 0.93),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 6,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.12, 0.08, 0.05, 0.16),
		"content_margin_left": 12.0,
		"content_margin_right": 12.0,
		"content_margin_top": 9.0,
		"content_margin_bottom": 9.0,
	}).duplicate() as StyleBoxFlat
	host.war_letter.add_theme_stylebox_override("panel", letter_box)
	host.war_letter.draw.connect(func():
		var s  = host.war_letter.size
		if s.x < 40.0 or s.y < 30.0:
			return
		var t  = host._active_ui_theme()
		host.war_letter.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(t.washi_tint))
		host.war_letter.draw_rect(Rect2(3.0, 0.0, s.x - 6.0, 1.0), Color(t.top_hi))
		host.war_letter.draw_rect(Rect2(3.0, s.y - 2.0, s.x - 6.0, 2.0), Color(t.bottom_shade)))
	host.war_letter.visible = false
	host.map_view.add_child(host.war_letter)
	host.war_letter.minimum_size_changed.connect(host._pin_war_letter_top_right)
	host.map_view.resized.connect(host._pin_war_letter_top_right)

	var letter_col  := VBoxContainer.new()
	letter_col.add_theme_constant_override("separation", 6)
	host.war_letter.add_child(letter_col)
	host.war_letter_badge = Label.new()
	host.war_letter_badge.text = ""
	host.war_letter_badge.visible = false
	UI.Typography.apply(host.war_letter_badge, &"heading")
	host.war_letter_badge.add_theme_font_size_override("font_size", 11)
	host.war_letter_badge.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	host.war_letter_badge.add_theme_color_override("font_color", UI.SEAL)
	host.war_letter_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Clean typographic hierarchy inside WarLetter:
	# Row 1: Stage Name (left) + compact wave/duel count (right)
	# Row 2: Codex-unified enemy specimen portraits (clean frameless recessed pockets)
	# Row 3: Pure icon+number rewards
	stage_details.reparent(letter_col)
	stage_details.add_theme_constant_override("separation", 7)
	var title_row  := host.stage_name.get_parent() as HBoxContainer
	if title_row != null:
		title_row.add_theme_constant_override("separation", 8)
		host.stage_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host.stage_seal.visible = false
		host.stage_seal.reparent(letter_col)
		host.wave_count.reparent(title_row)
		host.wave_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		host.wave_count.add_theme_font_size_override("font_size", 11)
		host.wave_count.add_theme_color_override("font_color", Color("7a654b"))
		title_row.add_child(host.war_letter_badge)
	else:
		letter_col.add_child(host.war_letter_badge)
	host.status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.status.add_theme_constant_override("line_spacing", 4)
	host.status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	host.enemy_strip = HBoxContainer.new()
	host.enemy_strip.name = "EnemyPreviewStrip"
	host.enemy_strip.add_theme_constant_override("separation", 6)
	host.enemy_strip.visible = false
	host.enemy_preview_row = host.enemy_strip
	stage_details.add_child(host.enemy_strip)
	stage_details.move_child(host.enemy_strip, 1)

	# Full-bleed ukiyo-e landscape scroll — zero heavy dark outer frame!
	_build_chapter_plaque(host)


static func _draw_stage_beads(host: Control, canvas: Control, cleared: int, total: int, unlocked: bool, bead_px := 5.0, gap := 4.0) -> void:
	var t  = host._active_ui_theme()
	var count  := maxi(1, total)
	var cy  := roundf(canvas.size.y * 0.5)
	var x  := 1.0
	var acc: Color = t.accent
	var boss_c: Color = t.boss
	var empty_c: Color = t.bead_empty
	var core_c: Color = t.bead_core
	var hi_c  := acc.lightened(0.28)
	for i in count:
		var is_boss  := (i == count - 1 and count >= 5)
		var filled  := unlocked and i < cleared
		var fill_col  := acc if filled else (empty_c if unlocked else empty_c * Color(1, 1, 1, 0.62))
		if is_boss:
			var r  := bead_px * 0.5 + 1.0
			var cx  := roundf(x + r)
			var pts  := PackedVector2Array([
				Vector2(cx, cy - r), Vector2(cx + r, cy), Vector2(cx, cy + r), Vector2(cx - r, cy)
			])
			canvas.draw_colored_polygon(pts, boss_c if filled else fill_col)
			if filled:
				canvas.draw_rect(Rect2(cx - 1.0, cy - 1.0, 2.0, 2.0), Color("fff3d4"))
			x += r * 2.0 + gap
		else:
			var d  := bead_px
			var ry  := roundf(cy - d * 0.5)
			canvas.draw_rect(Rect2(x, ry, d, d), fill_col)
			if filled:
				canvas.draw_rect(Rect2(x + 1.0, ry + 1.0, 1.0, 1.0), hi_c)
			else:
				canvas.draw_rect(Rect2(x + 1.0, ry + 1.0, maxf(1.0, d - 2.0), maxf(1.0, d - 2.0)), core_c)
			x += d + gap


static func _build_chapter_plaque(host: Control) -> void:
	# 左上极简单签：仅保留「30×30 地域像素章印 + 2字简洁地名 + 5颗进度珠」，点击展开十章印谱。
	host.chapter_bar = PanelContainer.new()
	host.chapter_bar.name = "ChapterPlaque"
	host.chapter_bar.z_index = MAP_OVERLAY_Z
	host.chapter_bar.position = Vector2(18, 16)
	var box := UI.flat_box({
		"bg_color": Color("f6efe0", 0.94),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 7,
		"shadow_offset": Vector2(0, 2),
		"shadow_color": Color(0.12, 0.08, 0.05, 0.18),
		"content_margin_left": 6.0,
		"content_margin_right": 8.0,
		"content_margin_top": 5.0,
		"content_margin_bottom": 5.0,
	}).duplicate() as StyleBoxFlat
	host.chapter_bar.add_theme_stylebox_override("panel", box)
	host.chapter_bar.draw.connect(func():
		var ps  = host.chapter_bar.size
		if ps.x < 24.0 or ps.y < 20.0:
			return
		var t  = host._active_ui_theme()
		host.chapter_bar.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(t.washi_tint))
		host.chapter_bar.draw_rect(Rect2(3.0, 0.0, ps.x - 6.0, 1.0), Color(t.top_hi))
		host.chapter_bar.draw_rect(Rect2(3.0, ps.y - 2.0, ps.x - 6.0, 2.0), Color(t.bottom_shade)))
	host.chapter_bar.visible = false
	host.map_view.add_child(host.chapter_bar)

	# 唯一主触发按钮（点整枚签即可展开/收起十章印谱）
	host.chapter_button = Button.new()
	host.chapter_button.name = "ChapterTrigger"
	host.chapter_button.text = ""
	host.chapter_button.focus_mode = Control.FOCUS_ALL
	_style_cedar_action(host, host.chapter_button)
	host.chapter_button.pressed.connect(host._toggle_chapter_popup)
	host.chapter_bar.add_child(host.chapter_button)

	var trigger_row  := HBoxContainer.new()
	trigger_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trigger_row.add_theme_constant_override("separation", 8)
	host.chapter_button.add_child(trigger_row)

	# 左侧 32×32 像素风貌章印（无角标，纯粹清透）
	host._chapter_crest_frame = Control.new()
	host._chapter_crest_frame.custom_minimum_size = Vector2(32, 32)
	host._chapter_crest_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host._chapter_crest_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host._chapter_crest_frame.draw.connect(func():
		var t  = host._active_ui_theme()
		host._chapter_crest_frame.draw_rect(Rect2(Vector2.ZERO, host._chapter_crest_frame.size), Color(t.crest_bg))
		host._chapter_crest_frame.draw_rect(Rect2(0.0, host._chapter_crest_frame.size.y - 1.0, host._chapter_crest_frame.size.x, 1.0), Color(t.top_hi)))
	trigger_row.add_child(host._chapter_crest_frame)

	host.chapter_crest = UI.texture_rect(null, 30)
	host.chapter_crest.position = Vector2(1, 1)
	host.chapter_crest.size = Vector2(30, 30)
	host._chapter_crest_frame.add_child(host.chapter_crest)

	# 右侧两行：2字简洁地名 + 5颗极微进度珠
	var text_col  := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 4)
	trigger_row.add_child(text_col)

	host.chapter_label = Label.new()
	host.chapter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(host.chapter_label, &"heading")
	host.chapter_label.add_theme_font_size_override("font_size", 15)
	host.chapter_label.add_theme_color_override("font_color", Color("2b1e14"))
	text_col.add_child(host.chapter_label)

	host.chapter_beads = Control.new()
	host.chapter_beads.custom_minimum_size = Vector2(46, 8)
	host.chapter_beads.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.chapter_beads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.chapter_beads.draw.connect(func():
		_draw_stage_beads(host, host.chapter_beads, host._chapter_cleared, host._chapter_total, true, 4.5, 3.5))
	text_col.add_child(host.chapter_beads)

	# 十章山川画卷印谱（双卷轴 + 顶部内置「前沿」直达钮 + 2×5 简洁地域卡）
	host.chapter_popup = PanelContainer.new()
	host.chapter_popup.name = "ChapterPopup"
	host.chapter_popup.z_index = MAP_OVERLAY_Z + 1
	host.chapter_popup.position = Vector2(18, 66)
	var popup_box := UI.flat_box({
		"bg_color": Color("f7f0e2", 0.97),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"shadow_size": 12,
		"shadow_offset": Vector2(0, 4),
		"shadow_color": Color(0.10, 0.07, 0.04, 0.26),
		"content_margin_left": 14.0,
		"content_margin_right": 14.0,
		"content_margin_top": 10.0,
		"content_margin_bottom": 11.0,
	}).duplicate() as StyleBoxFlat
	host.chapter_popup.add_theme_stylebox_override("panel", popup_box)
	host.chapter_popup.draw.connect(func():
		var ps  = host.chapter_popup.size
		if ps.x < 24.0 or ps.y < 24.0:
			return
		var t  = host._active_ui_theme()
		host.chapter_popup.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(t.washi_tint))
		host.chapter_popup.draw_rect(Rect2(6.0, 0.0, ps.x - 12.0, 1.0), Color(t.top_hi))
		host.chapter_popup.draw_rect(Rect2(6.0, ps.y - 2.0, ps.x - 12.0, 2.0), Color(t.bottom_shade))
		for rx in [0.0, ps.x - 5.0]:
			host.chapter_popup.draw_rect(Rect2(rx, 0.0, 5.0, ps.y), Color(t.scroll_rod))
			host.chapter_popup.draw_rect(Rect2(rx + 1.0, 0.0, 1.0, ps.y), Color(t.scroll_hi))
			host.chapter_popup.draw_rect(Rect2(rx, 0.0, 5.0, 3.0), Color(t.rod_cap))
			host.chapter_popup.draw_rect(Rect2(rx, ps.y - 3.0, 5.0, 3.0), Color(t.rod_cap)))
	host.chapter_popup.visible = false
	host.map_view.add_child(host.chapter_popup)

	var popup_col  := VBoxContainer.new()
	popup_col.add_theme_constant_override("separation", 8)
	host.chapter_popup.add_child(popup_col)

	var popup_head  := HBoxContainer.new()
	popup_head.add_theme_constant_override("separation", 8)
	popup_col.add_child(popup_head)

	host._popup_head_title = Label.new()
	host._popup_head_title.text = GameText.battle_ui("expedition_page_canvas.build_chapter_plaque.host__popup_head_title_text")
	UI.Typography.apply(host._popup_head_title, &"heading")
	host._popup_head_title.add_theme_font_size_override("font_size", 13)
	host._popup_head_title.add_theme_color_override("font_color", Color("3a2b1d"))
	popup_head.add_child(host._popup_head_title)

	host._popup_total_label = Label.new()
	host._popup_total_label.name = "AtlasTotalProgress"
	host._popup_total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host._popup_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.Typography.apply(host._popup_total_label, &"caption")
	host._popup_total_label.add_theme_font_size_override("font_size", 11)
	host._popup_total_label.add_theme_color_override("font_color", Color("826c51"))
	popup_head.add_child(host._popup_total_label)

	# 「回前沿」快捷钮收进印谱顶部，平时完全不打扰主画幅（仍保留快捷键 H）
	host.frontier_button = Button.new()
	host.frontier_button.name = "FrontierJumpButton"
	host.frontier_button.text = GameText.battle_ui("expedition_page_canvas.build_chapter_plaque.host_frontier_button_text")
	host.frontier_button.focus_mode = Control.FOCUS_ALL
	host.frontier_button.custom_minimum_size = Vector2(62, 22)
	host.frontier_button.tooltip_text = GameText.tooltips("expedition_page_canvas.build_chapter_plaque.host_frontier_button")
	_style_cedar_action(host, host.frontier_button)
	host.frontier_button.icon = MapChrome.frontier_flag_texture(true)
	host.frontier_button.expand_icon = false
	host.frontier_button.pressed.connect(host._jump_to_frontier)
	popup_head.add_child(host.frontier_button)

	host.chapter_list = GridContainer.new()
	host.chapter_list.columns = 2
	host.chapter_list.add_theme_constant_override("h_separation", 7)
	host.chapter_list.add_theme_constant_override("v_separation", 6)
	popup_col.add_child(host.chapter_list)


static func _sync_chapter_trigger_size(host: Control) -> void:
	if host.chapter_button == null or host.chapter_button.get_child_count() == 0:
		return
	var row  := host.chapter_button.get_child(0) as HBoxContainer
	if row == null:
		return
	var min_s  := row.get_combined_minimum_size()
	host.chapter_button.custom_minimum_size = Vector2(min_s.x + 8.0, maxf(36.0, min_s.y + 4.0))
	row.position = Vector2(4.0, roundf((host.chapter_button.custom_minimum_size.y - min_s.y) * 0.5))


static func _rebuild_chapter_popup_items(host: Control) -> void:
	if host.chapter_list == null or host.map_view == null:
		return
	var t  = host._active_ui_theme()
	for child in host.chapter_list.get_children():
		child.free()
	var summary: Array[Dictionary] = host.map_view.regions_summary()
	var current_name  := str(host.map_view.chapter_name)
	var total_cleared  := 0
	var total_stages  := 0
	for info in summary:
		total_cleared += int(info.get("cleared", 0))
		total_stages += int(info.get("total", 0))
	if host._popup_total_label != null:
		host._popup_total_label.text = "%d/%d" % [total_cleared, total_stages]

	for info in summary:
		var r  := int(info.get("region_index", 0))
		var name  := str(info.get("region_name", ""))
		var cleared  := int(info.get("cleared", 0))
		var total  := int(info.get("total", 0))
		var unlocked  := bool(info.get("unlocked", false))
		var is_current  := (name == current_name)
		var is_done  := (total > 0 and cleared >= total)

		var btn  := Button.new()
		btn.text = ""
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(142.0, 40.0)
		var num: String = CHAPTER_NUMERALS[r] if r < CHAPTER_NUMERALS.size() else str(r + 1)
		btn.tooltip_text = GameText.tooltips("expedition_page_canvas.btn.format") % [num, name, GameText.tooltips("expedition_page_canvas.rebuild_chapter_popup_items.btn") if is_done else ((GameText.tooltips("expedition_page_canvas.btn.format_alt") % [cleared, total]) if unlocked else GameText.tooltips("expedition_page_canvas.rebuild_chapter_popup_items.btn_2"))]

		var normal := UI.make_box(Color(t.chip_active) if is_current else (Color(t.pocket) if unlocked else Color(t.pocket) * Color(1, 1, 1, 0.56)), Color.TRANSPARENT, 3)
		var hover  := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(t.pocket_hover) if unlocked else Color(t.hover)
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", hover)

		var inner  := HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 7)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 7.0
		inner.offset_right = -16.0 if is_done else -7.0
		inner.offset_top = 5.0
		inner.offset_bottom = -5.0
		btn.add_child(inner)

		inner.add_child(UI.texture_rect(MapChrome.region_crest_texture(r, unlocked), 28))

		var col  := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		inner.add_child(col)

		var title_lbl  := Label.new()
		title_lbl.text = CopyFormat.meta(num, name)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(title_lbl, &"heading" if is_current else &"body")
		title_lbl.add_theme_font_size_override("font_size", 12)
		title_lbl.add_theme_color_override("font_color", Color(t.ink) if unlocked else Color(t.muted) * Color(1, 1, 1, 0.72))
		col.add_child(title_lbl)

		var mini_beads  := Control.new()
		mini_beads.custom_minimum_size = Vector2(44, 7)
		mini_beads.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_beads.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c_cleared  := cleared
		var c_total  := total
		var c_unlocked  := unlocked
		mini_beads.draw.connect(func():
			_draw_stage_beads(host, mini_beads, c_cleared, c_total, c_unlocked, 4.0, 3.0))
		col.add_child(mini_beads)

		if is_current or is_done:
			var acc_col  := Color(t.accent)
			var core_col  := Color(t.bg)
			btn.draw.connect(func():
				if is_current:
					btn.draw_rect(Rect2(0.0, 5.0, 3.0, btn.size.y - 10.0), acc_col)
				if is_done:
					var cx  := roundf(btn.size.x - 11.0)
					var cy  := roundf(btn.size.y * 0.5)
					btn.draw_rect(Rect2(cx - 4.0, cy - 1.0, 9.0, 3.0), acc_col)
					btn.draw_rect(Rect2(cx - 1.0, cy - 4.0, 3.0, 9.0), acc_col)
					btn.draw_rect(Rect2(cx - 3.0, cy - 3.0, 7.0, 7.0), acc_col)
					btn.draw_rect(Rect2(cx - 1.0, cy - 1.0, 3.0, 3.0), core_col)
					btn.draw_rect(Rect2(cx, cy, 1.0, 1.0), acc_col))

		var target_region  := r
		btn.pressed.connect(func():
			host.chapter_popup.hide()
			host.map_view.scroll_to_region(target_region, true))
		host.chapter_list.add_child(btn)


static func _apply_region_ui_theme(host: Control, region_idx: int, force := false) -> void:
	var idx  := clampi(region_idx, 0, REGION_UI_THEMES.size() - 1)
	if not force and idx == host._ui_theme_region and not host._ui_theme.is_empty():
		return
	host._ui_theme_region = idx
	var t: Dictionary = REGION_UI_THEMES[idx]
	host._ui_theme = t

	# 1) 左上极简单签
	if host.chapter_bar != null:
		var cbox  := host.chapter_bar.get_theme_stylebox("panel") as StyleBoxFlat
		if cbox != null:
			cbox.bg_color = t.bg
			cbox.shadow_color = t.shadow
		host.chapter_bar.queue_redraw()
	if host._chapter_crest_frame != null:
		host._chapter_crest_frame.queue_redraw()
	if host.chapter_label != null:
		host.chapter_label.add_theme_color_override("font_color", t.ink)
	if host.chapter_button != null:
		var chov  := host.chapter_button.get_theme_stylebox("hover") as StyleBoxFlat
		if chov != null:
			chov.bg_color = t.hover
	if host.chapter_beads != null:
		host.chapter_beads.queue_redraw()

	# 2) 十章印谱浮卷
	if host.chapter_popup != null:
		var pbox  := host.chapter_popup.get_theme_stylebox("panel") as StyleBoxFlat
		if pbox != null:
			pbox.bg_color = t.popup_bg
			pbox.shadow_color = t.shadow
		host.chapter_popup.queue_redraw()
		if host._popup_head_title != null:
			host._popup_head_title.add_theme_color_override("font_color", t.ink)
		if host._popup_total_label != null:
			host._popup_total_label.add_theme_color_override("font_color", t.muted)
		if host.frontier_button != null:
			host.frontier_button.add_theme_color_override("font_color", t.accent)
			for st in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
				host.frontier_button.add_theme_color_override(st, t.ink)
			var fhov  := host.frontier_button.get_theme_stylebox("hover") as StyleBoxFlat
			if fhov != null:
				fhov.bg_color = t.hover
		if host.chapter_popup.visible:
			_rebuild_chapter_popup_items(host)

	# 3) 右上战报关札
	if host.war_letter != null:
		var wbox  := host.war_letter.get_theme_stylebox("panel") as StyleBoxFlat
		if wbox != null:
			wbox.bg_color = t.bg
			wbox.shadow_color = t.shadow
		host.war_letter.queue_redraw()
	if host.stage_name != null:
		host.stage_name.add_theme_color_override("font_color", t.ink)
	if host.wave_count != null:
		host.wave_count.add_theme_color_override("font_color", t.muted)
	if host.war_letter_badge != null:
		host.war_letter_badge.add_theme_color_override("font_color", t.accent)
	if host.status != null:
		host.status.add_theme_color_override("font_color", t.muted)
	if host.reward_label != null:
		host.reward_label.add_theme_color_override("default_color", t.ink if bool(t.dark) else Color("4c3b29"))
	if host.enemy_strip != null:
		var hab_tint: Color = Color(t.habitat_tint) if t.has("habitat_tint") else Color.WHITE
		for slot in host.enemy_strip.get_children():
			if slot is Button:
				var nb  := slot.get_theme_stylebox("normal") as StyleBoxFlat
				if nb != null:
					nb.bg_color = t.pocket
					nb.shadow_color = t.shadow
				var hb  := slot.get_theme_stylebox("hover") as StyleBoxFlat
				if hb != null:
					hb.bg_color = t.pocket_hover
				var pb  := slot.get_theme_stylebox("pressed") as StyleBoxFlat
				if pb != null:
					pb.bg_color = t.chip_active
				var hab  := slot.find_child("HabitatBackdrop", false, false) as TextureRect
				if hab != null:
					hab.modulate = hab_tint

	# 4) 右下双队军旗与油膏托盘
	if host.team_picker_pill != null:
		var tbox  := host.team_picker_pill.get_theme_stylebox("panel") as StyleBoxFlat
		if tbox != null:
			tbox.bg_color = t.bg
			tbox.shadow_color = t.shadow
		host.team_picker_pill.queue_redraw()
	if host._team_sep != null:
		host._team_sep.color = t.divider
	for i in host.team_cards.size():
		var btn  = host.team_cards[i]
		var th  := btn.get_theme_stylebox("hover") as StyleBoxFlat
		if th != null:
			th.bg_color = t.hover
		var ta  := btn.get_theme_stylebox("pressed") as StyleBoxFlat
		if ta != null:
			ta.bg_color = t.chip_active if i == 0 else t.chip_alt
	for ov in host._team_overlay_nodes:
		ov.queue_redraw()
	var dark_ui  := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark_ui else &"light"
	if host._roster_sep != null:
		host._roster_sep.color = t.divider
	if host.roster_pill_button != null:
		var rh  := host.roster_pill_button.get_theme_stylebox("hover") as StyleBoxFlat
		if rh != null:
			rh.bg_color = t.hover
		if host._roster_pill_icon != null:
			host._roster_pill_icon.texture = UIIcons.get_texture("party", surf)
		if host._roster_pill_label != null:
			host._roster_pill_label.add_theme_color_override("font_color", Color(t.ink))
	if host.oil_button != null:
		var oh  := host.oil_button.get_theme_stylebox("hover") as StyleBoxFlat
		if oh != null:
			oh.bg_color = t.hover
		host._refresh_team_oil_button()
	if host._charm_sep != null:
		host._charm_sep.color = t.divider
	if host.charm_prep_button != null:
		var ch  := host.charm_prep_button.get_theme_stylebox("hover") as StyleBoxFlat
		if ch != null:
			ch.bg_color = t.hover
		host._refresh_team_charm_button()
	_refresh_start_button_theme(host)


static func _refresh_start_button_theme(host: Control) -> void:
	if host.start_button == null:
		return
	var idx  := clampi(maxi(0, host._ui_theme_region), 0, REGION_CTA_PALETTES.size() - 1)
	var pal: Dictionary = REGION_CTA_PALETTES[idx]
	var t  = host._active_ui_theme()
	var dark_ui  := bool(t.get("dark", false))
	var dis_font: Color = Color(t.muted) if dark_ui else Color("7b7060")
	var colors: Array = pal.start if host._start_button_mode == "start" else pal.retry
	UI.style_war_order_button_custom(host.start_button, colors, String(pal.dis_bg), String(pal.dis_trim), dis_font, 22.0, 8.0)


static func _refresh_enemy_strip(host: Control, entry: Dictionary) -> void:
	if host.enemy_strip == null:
		return
	for child in host.enemy_strip.get_children():
		host.enemy_strip.remove_child(child)
		child.queue_free()
	var visuals: Array = entry.get("enemy_visuals", [])
	host.enemy_strip.visible = not visuals.is_empty()
	if visuals.is_empty():
		return
	var limit  := mini(4, visuals.size())
	var shown_visuals  := visuals.slice(0, limit)
	# 同关敌阵预览共用同一像素密度倍率，保留魔物原画真实体型高矮差（如巨像与沼鼠同颗粒粗细）
	var shared_enemy_scale  := PixelActor.shared_pixel_scale(host._library, shown_visuals, Vector2(38.0, 34.0), 54.0, 0.85, 0.30, 0.05)
	var is_duel  := bool(entry.get("duel", false))
	var names_by_visual  := {}
	for meta in entry.get("enemy_entries", []):
		if meta is Dictionary:
			names_by_visual[String(meta.get("visual", ""))] = String(meta.get("name", ""))
	for i in limit:
		var visual  := str(visuals[i])
		var slot  := Button.new()
		slot.name = "EnemyPreview_" + visual.replace("/", "_")
		var is_boss  := is_duel and i == 0
		var m_info: Dictionary = host._codex_monsters.get(visual, {})
		var seen  := bool(m_info.get("seen", false)) or bool(m_info.get("defeated", false))
		var masked  := not seen
		var group  := visual.get_slice("/", 1)
		var is_human  := visual.begins_with("Humans/")

		# Clean frameless recessed specimen pocket adapting to current region theme.
		var t  = host._active_ui_theme()
		var box := UI.flat_box({
			"bg_color": Color(t.pocket),
			"corner_radius_top_left": 3, "corner_radius_top_right": 3,
			"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
			"shadow_size": 1,
			"shadow_offset": Vector2(0, 1),
			"shadow_color": Color(t.shadow),
			"content_margin_left": 0,
			"content_margin_top": 0,
			"content_margin_right": 0,
			"content_margin_bottom": 0,
		}).duplicate() as StyleBoxFlat
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var s  := box.duplicate()
			if st == "hover":
				s.bg_color = Color(t.pocket_hover)
				s.shadow_size = 3
				s.shadow_offset = Vector2(0, 2)
			elif st == "pressed" or st == "hover_pressed":
				s.bg_color = Color(t.chip_active)
			slot.add_theme_stylebox_override(st, s)
		slot.custom_minimum_size = Vector2(48, 44)
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var monster_name  := String(names_by_visual.get(visual, host._library.title(visual)))
		slot.tooltip_text = (GameText.tooltips("expedition_page_canvas.refresh_enemy_strip.slot") % [monster_name, GameText.tooltips("expedition_page_canvas.refresh_enemy_strip.slot_2") if is_boss else ""]) if seen else (GameText.tooltips("expedition_page_canvas.refresh_enemy_strip.slot_3") % (GameText.tooltips("expedition_page_canvas.refresh_enemy_strip.slot_4") if is_boss else GameText.tooltips("expedition_page_canvas.refresh_enemy_strip.slot_5")))

		# Exact CodexHabitat pixel lineage background (100% unified with CodexCard!).
		var habitat_rect  := TextureRect.new()
		habitat_rect.name = "HabitatBackdrop"
		habitat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		habitat_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		habitat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		habitat_rect.stretch_mode = TextureRect.STRETCH_SCALE
		habitat_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		habitat_rect.offset_left = 1.0
		habitat_rect.offset_right = -1.0
		habitat_rect.offset_top = 1.0
		habitat_rect.offset_bottom = -1.0
		habitat_rect.texture = Habitat.card_texture(group, is_human, masked, false)
		habitat_rect.modulate = Color(t.habitat_tint) if t.has("habitat_tint") else Color.WHITE
		slot.add_child(habitat_rect)

		# Exact CodexCard PixelActor framing (ground_ratio = 0.84, calm at rest, wakes softly on hover!).
		var actor  := PixelActor.new()
		actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		actor.offset_left = 1.0
		actor.offset_right = -1.0
		actor.offset_top = 1.0
		actor.offset_bottom = -1.0
		actor.focus_idle_camera = true
		actor.preserve_relative_size = false
		actor.uniform_pixel_scale = shared_enemy_scale
		actor.ground_ratio = 0.88
		actor.set_visual(host._library, visual)
		actor.set_motion_enabled(false)
		actor.modulate = Color.WHITE if seen else CodexCard.SILHOUETTE_TINT
		slot.add_child(actor)
		slot.mouse_entered.connect(func(): actor.set_motion_enabled(host._motion_enabled and seen))
		slot.mouse_exited.connect(func(): actor.set_motion_enabled(false))

		if is_boss:
			# Subtle gilded bottom line marking the regional boss (matches CodexCard selected bar language).
			var boss_bar  := ColorRect.new()
			boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			boss_bar.color = Color("cfa14b")
			boss_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			boss_bar.offset_left = 6.0
			boss_bar.offset_right = -6.0
			boss_bar.offset_top = -2.0
			boss_bar.offset_bottom = 0.0
			slot.add_child(boss_bar)

		if masked:
			var q  := Label.new()
			q.text = "?"
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			UI.Typography.apply(q, &"display")
			q.add_theme_font_size_override("font_size", 14)
			q.add_theme_color_override("font_color", Color("f7eed7"))
			q.add_theme_color_override("font_shadow_color", Color(0.08, 0.06, 0.04, 0.78))
			q.add_theme_constant_override("shadow_offset_x", 0)
			q.add_theme_constant_override("shadow_offset_y", 1)
			q.add_theme_constant_override("shadow_outline_size", 3)
			slot.add_child(q)
		slot.pressed.connect(func(): host.codex_monster_requested.emit(visual))
		host.enemy_strip.add_child(slot)


static func _pin_war_letter_top_right(host: Control) -> void:
	if host.war_letter == null or host.map_view == null:
		return
	var min_sz  = host.war_letter.get_combined_minimum_size()
	var w  := maxf(184.0, ceilf(min_sz.x))
	var h  := maxf(64.0, ceilf(min_sz.y))
	host.war_letter.anchor_left = 1.0
	host.war_letter.anchor_right = 1.0
	host.war_letter.anchor_top = 0.0
	host.war_letter.anchor_bottom = 0.0
	host.war_letter.offset_right = -18.0
	host.war_letter.offset_left = -18.0 - w
	host.war_letter.offset_top = 16.0
	host.war_letter.offset_bottom = 16.0 + h


static func _build_loading(host: Control) -> void:
	host.loading_overlay=ColorRect.new();host.loading_overlay.color=Color(0.93, 0.89, 0.79, 0.94);host.loading_overlay.z_index=MAP_OVERLAY_Z+2
	host.arena_host.add_child(host.loading_overlay);host.loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center :=CenterContainer.new();host.loading_overlay.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var panel :=PanelContainer.new();panel.custom_minimum_size=Vector2(300,0);panel.add_theme_stylebox_override("panel",UI.ornament("f2ead7","866d4e",18,"panel","folio"));center.add_child(panel)
	var column :=VBoxContainer.new();column.add_theme_constant_override("separation",10);panel.add_child(column)
	host.loading_title=Label.new();host.loading_title.text=GameText.battle_ui("expedition_page_canvas.build_loading.host_loading_title_text");UI.Typography.apply(host.loading_title, &"heading");host.loading_title.add_theme_color_override("font_color", UI.INK);column.add_child(host.loading_title)
	host.loading_roster_strip=HBoxContainer.new();host.loading_roster_strip.add_theme_constant_override("separation",6);host.loading_roster_strip.alignment=BoxContainer.ALIGNMENT_CENTER;column.add_child(host.loading_roster_strip)
	host.loading_status=Label.new();UI.Typography.apply(host.loading_status, &"caption");host.loading_status.add_theme_color_override("font_color", UI.MUTED);column.add_child(host.loading_status)
	host.loading_progress=ProgressBar.new();host.loading_progress.show_percentage=false;host.loading_progress.custom_minimum_size.y=4
	var pbg := UI.make_box(Color("dcd0b6"), Color.TRANSPARENT, 2)
	var pfill := UI.make_box(UI.GOLD, Color.TRANSPARENT, 2)
	host.loading_progress.add_theme_stylebox_override("background", pbg)
	host.loading_progress.add_theme_stylebox_override("fill", pfill)
	column.add_child(host.loading_progress)
	host.loading_cancel=Button.new();host.loading_cancel.text=GameText.battle_ui("expedition_page_canvas.build_loading.host_loading_cancel_text");UI.style_tablet_button(host.loading_cancel,14.0,5.0);host.loading_cancel.pressed.connect(host._cancel_departure);column.add_child(host.loading_cancel)
	host.loading_overlay.hide()
