extends RefCounted
## Builds and draws the folio, card frames and book chrome.


const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const Specs = preload("res://scripts/views/codex/codex_page_specs.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const OverlayScroll = preload("res://scripts/views/shared/overlay_scroll_container.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const Habitat = preload("res://scripts/views/codex/codex_habitat.gd")
const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const FIGURE_DEPTH_SHADER = preload("res://assets/ui/shaders/codex_figure_depth.gdshader")
static var STAT_LABELS := Specs.STAT_LABELS
static var VOLUME_TABS := Specs.VOLUME_TABS
const BOOK_LEFT = Specs.BOOK_LEFT
const BOOK_TOP = Specs.BOOK_TOP
const BOOK_RIGHT_MARGIN = Specs.BOOK_RIGHT_MARGIN
const BOOK_BOTTOM_MARGIN = Specs.BOOK_BOTTOM_MARGIN
const SPINE_RATIO = Specs.SPINE_RATIO
const PAGE_PAD_OUTER = Specs.PAGE_PAD_OUTER
const PAGE_PAD_GUTTER = Specs.PAGE_PAD_GUTTER
const PAGE_PAD_TOP = Specs.PAGE_PAD_TOP
const PAGE_PAD_BOTTOM = Specs.PAGE_PAD_BOTTOM
const CARD_GAP_H = Specs.CARD_GAP_H
const CARD_GAP_V = Specs.CARD_GAP_V


static func _book_rect(host: Control) -> Rect2:
	var w  := maxf(640.0, host.size.x)
	var h  := maxf(440.0, host.size.y)
	return Rect2(BOOK_LEFT, BOOK_TOP, w - BOOK_LEFT - BOOK_RIGHT_MARGIN, h - BOOK_TOP - BOOK_BOTTOM_MARGIN)


static func _spine_x(host: Control) -> float:
	var b  = _book_rect(host)
	return floorf(b.position.x + b.size.x * SPINE_RATIO)


static func _left_page_rect(host: Control) -> Rect2:
	var b  = _book_rect(host)
	var sx  = _spine_x(host)
	return Rect2(
		b.position.x + PAGE_PAD_OUTER,
		b.position.y + PAGE_PAD_TOP,
		sx - b.position.x - PAGE_PAD_OUTER - PAGE_PAD_GUTTER,
		b.size.y - PAGE_PAD_TOP - PAGE_PAD_BOTTOM
	)


static func _right_page_rect(host: Control) -> Rect2:
	var b  = _book_rect(host)
	var sx  = _spine_x(host)
	return Rect2(
		sx + PAGE_PAD_GUTTER,
		b.position.y + PAGE_PAD_TOP,
		b.end.x - sx - PAGE_PAD_GUTTER - PAGE_PAD_OUTER,
		b.size.y - PAGE_PAD_TOP - PAGE_PAD_BOTTOM
	)


static func _draw_book_overlay(host: Control) -> void:
	if host.book_overlay == null or host.size.x < 120.0:
		return
	var show_chop  = host.active_volume != CodexContract.VOLUME_ALMANAC
	var show_curls  = (host.active_volume == CodexContract.VOLUME_ALMANAC) or (host.active_volume == CodexContract.VOLUME_REGIONS) or (host.active_volume == CodexContract.VOLUME_ITEMS) or (show_chop and host._current_order().size() > 1)
	BookChrome.draw_book_overlay(
		host.book_overlay, _book_rect(host), _spine_x(host),
		show_chop, show_curls, host._turn_progress, host._turn_dir, host._curl_prev_t, host._curl_next_t)


static func _focus_ring(host: Control, radius := 2) -> StyleBoxFlat:
	var f  := StyleBoxFlat.new()
	f.bg_color = Color.TRANSPARENT
	f.border_color = UI.SEAL
	f.set_border_width_all(2)
	f.set_corner_radius_all(radius)
	return f


static func _hairline(host: Control, color := Color(0.42, 0.34, 0.24, 0.16)) -> ColorRect:
	var line  := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _apply_ink_tab_skin(host: Control, btn: Button, compact := false, brush_mark := false) -> void:
	var pad_x  := 6.0 if compact else 8.0
	var pad_y  := 3.0 if compact else 4.0
	var normal := UI.flat_box({
		"bg_color": Color(0.0, 0.0, 0.0, 0.0),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"content_margin_left": pad_x,
		"content_margin_right": pad_x,
		"content_margin_top": pad_y,
		"content_margin_bottom": pad_y + (3.0 if brush_mark else 1.0),
	})

	var hover  := normal.duplicate()
	hover.bg_color = Color(0.46, 0.36, 0.24, 0.13)
	hover.border_width_bottom = 1
	hover.border_color = Color(0.56, 0.40, 0.24, 0.36)

	var pressed  := normal.duplicate()
	pressed.bg_color = Color(0.0, 0.0, 0.0, 0.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover_pressed", pressed)
	btn.add_theme_stylebox_override("disabled", normal)
	btn.add_theme_stylebox_override("focus", _focus_ring(host, 2))
	btn.add_theme_color_override("font_color", UI.MUTED)
	btn.add_theme_color_override("font_disabled_color", UI.FAINT)
	btn.add_theme_color_override("font_hover_color", UI.INK)
	btn.add_theme_color_override("font_pressed_color", UI.SEAL)
	btn.add_theme_color_override("font_hover_pressed_color", UI.SEAL)
	if brush_mark:
		btn.draw.connect(host._draw_brush_mark.bind(btn))


static func _draw_brush_mark(host: Control, btn: Button) -> void:
	if not btn.button_pressed:
		return
	var s  := btn.size
	if s.x < 12.0 or s.y < 10.0:
		return
	# 手绘朱笔晕染与自左向右「一笔撇出」起收锋细笔
	var p  := clampf(host._brush_progress, 0.15, 1.0)
	var cx  := s.x * 0.5
	var y_base  := s.y - 2.5
	var hw  := minf(15.0, s.x * 0.32)
	var x0  := cx - hw
	var x1  := lerpf(x0 + 4.0, cx + hw, p)
	var span  := x1 - x0
	btn.draw_circle(Vector2(cx, s.y * 0.46), minf(s.x, s.y) * 0.42, Color("9e4232", 0.055 * p))
	var brush  := PackedVector2Array([
		Vector2(x0, y_base + 0.3),
		Vector2(x0 + span * 0.32, y_base - 1.1),
		Vector2(x0 + span * 0.72, y_base - 0.9),
		Vector2(x1, y_base - 0.1),
		Vector2(x0 + span * 0.70, y_base + 1.1),
		Vector2(x0 + span * 0.30, y_base + 1.0),
	])
	btn.draw_colored_polygon(brush, Color("9e4232", 0.82))


static func _apply_return_ribbon_skin(host: Control, btn: Button) -> void:
	# 拟物「朱丝和纸回程折签」：左缘朱砂丝带折边 + 宣纸细光影，零现代圆角胶囊按钮感
	var normal := UI.flat_box({
		"bg_color": Color("efe3cc"),
		"corner_radius_top_left": 1, "corner_radius_top_right": 1,
		"corner_radius_bottom_left": 1, "corner_radius_bottom_right": 1,
		"shadow_color": Color(0.18, 0.13, 0.08, 0.12),
		"shadow_size": 3,
		"shadow_offset": Vector2(0, 1),
		"content_margin_left": 11.0,
		"content_margin_right": 9.0,
		"content_margin_top": 3.0,
		"content_margin_bottom": 3.0,
	})

	var hover  := normal.duplicate()
	hover.bg_color = Color("f6ebd6")

	var pressed  := normal.duplicate()
	pressed.bg_color = Color("e5d5b9")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", _focus_ring(host, 2))
	btn.add_theme_color_override("font_color", Color("6d2c20"))
	btn.add_theme_color_override("font_hover_color", UI.SEAL)
	btn.add_theme_color_override("font_pressed_color", Color("6d2c20"))
	btn.draw.connect(func():
		var s  := btn.size
		if s.x < 12.0 or s.y < 10.0:
			return
		btn.draw_rect(Rect2(0.0, 0.0, 3.5, s.y), UI.SEAL)
		btn.draw_rect(Rect2(3.5, 0.0, 1.0, s.y), Color(0.20, 0.12, 0.08, 0.14))
		btn.draw_rect(Rect2(4.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.94, 0.72)))


static func _apply_bookmark_tab_skin(host: Control, btn: Button, base_bg: Color) -> void:
	# 右缘织锦露耳书签：常态为织锦色阶，选中态为连体和纸白签（四边均零外描边，通过绘制呈现右沿朱丝织边）
	var normal := UI.flat_box({
		"bg_color": base_bg,
		"corner_radius_top_right": 5,
		"corner_radius_bottom_right": 5,
		"shadow_color": Color(0.05, 0.03, 0.01, 0.28),
		"shadow_size": 4,
		"shadow_offset": Vector2(2, 2),
		"content_margin_left": 8.0,
		"content_margin_right": 10.0,
		"content_margin_top": 10.0,
		"content_margin_bottom": 10.0,
	})

	var hover  := normal.duplicate()
	hover.bg_color = base_bg.lightened(0.10)

	var active := UI.flat_box({
		"bg_color": Color("f4eddc"),
		"corner_radius_top_right": 5,
		"corner_radius_bottom_right": 5,
		"shadow_color": Color(0.05, 0.03, 0.01, 0.22),
		"shadow_size": 3,
		"shadow_offset": Vector2(3, 2),
		"content_margin_left": 10.0,
		"content_margin_right": 12.0,
		"content_margin_top": 10.0,
		"content_margin_bottom": 10.0,
	})

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", active)
	btn.add_theme_stylebox_override("hover_pressed", active)
	btn.add_theme_stylebox_override("focus", _focus_ring(host, 3))
	btn.add_theme_color_override("font_color", Color("e7dac3"))
	btn.add_theme_color_override("font_hover_color", Color("fbf3df"))
	btn.add_theme_color_override("font_pressed_color", UI.INK)
	btn.add_theme_color_override("font_hover_pressed_color", UI.INK)


static func _build_ui(host: Control) -> void:
	# ── 1. 右缘织锦露耳书签栏（彻底替代顶栏浏览器标签！） ──
	host.tabs_rail = Control.new()
	host.tabs_rail.name = "BookmarkTabsRail"
	host.tabs_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(host.tabs_rail)

	for spec in VOLUME_TABS:
		var vid  := String(spec.id)
		var btn  := Button.new()
		btn.name = "VolumeTab_" + vid
		btn.text = String(spec.label)
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.tooltip_text = String(spec.tip)
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(btn, &"section")
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_constant_override("line_spacing", 2)
		_apply_bookmark_tab_skin(host, btn, spec.bg)
		btn.draw.connect(host._draw_bookmark_craft.bind(btn, vid))
		btn.mouse_entered.connect(host._animate_bookmark_hover.bind(vid, true))
		btn.mouse_exited.connect(host._animate_bookmark_hover.bind(vid, false))
		btn.pressed.connect(func():
			if vid != host.active_volume:
				host.sound_requested.emit("volume_turn")
				host._select_volume(vid, true, true))
		host.tabs_rail.add_child(btn)
		host.volume_buttons[vid] = btn

		var dot  := Panel.new()
		dot.name = "UnreadDot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot_style := UI.make_box(UI.SEAL, Color.TRANSPARENT, 4)
		dot.add_theme_stylebox_override("panel", dot_style)
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -12
		dot.offset_top = 7
		dot.offset_right = -6
		dot.offset_bottom = 13
		dot.hide()
		btn.add_child(dot)
		host.volume_dots[vid] = dot

	# ── 2. 摊开书页内容承载层（左页 + 右页） ──
	host.spread_host = Control.new()
	host.spread_host.name = "CodexSpreadHost"
	host.spread_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.spread_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(host.spread_host)

	host.left_page_host = Control.new()
	host.left_page_host.name = "LeftDirectoryPage"
	host.left_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.spread_host.add_child(host.left_page_host)

	host.right_page_host = Control.new()
	host.right_page_host.name = "RightMonographPage"
	host.right_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.spread_host.add_child(host.right_page_host)

	_build_left_directory(host)
	_build_right_monograph(host)
	host._build_almanac_goshuincho()
	host._build_regions_spread()
	host._build_items_spread()

	# ── 3. 顶层物理光影叠加层（中缝书脊折影、线装丝痕、博物小印、页角折痕） ──
	host.book_overlay = Control.new()
	host.book_overlay.name = "BookPhysicalOverlay"
	host.book_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.book_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.book_overlay.draw.connect(host._draw_book_overlay)
	host.add_child(host.book_overlay)

	# ── 4. 左右页底翻页折角隐形点击热区 ──
	host.curl_prev_btn = Button.new()
	host.curl_prev_btn.name = "PrevPageCurl"
	host.curl_prev_btn.flat = true
	host.curl_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.curl_prev_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_ui.host_curl_prev_btn")
	for st in ["normal", "hover", "pressed", "focus"]:
		host.curl_prev_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	host.curl_prev_btn.mouse_entered.connect(func():
		host._curl_prev_hover = true
		host._animate_curl(false, 1.0))
	host.curl_prev_btn.mouse_exited.connect(func():
		host._curl_prev_hover = false
		host._animate_curl(false, 0.0))
	host.curl_prev_btn.pressed.connect(func():
		host._kick_curl(false)
		host._step_detail(-1))
	host.add_child(host.curl_prev_btn)

	host.curl_next_btn = Button.new()
	host.curl_next_btn.name = "NextPageCurl"
	host.curl_next_btn.flat = true
	host.curl_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.curl_next_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_ui.host_curl_next_btn")
	for st in ["normal", "hover", "pressed", "focus"]:
		host.curl_next_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	host.curl_next_btn.mouse_entered.connect(func():
		host._curl_next_hover = true
		host._animate_curl(true, 1.0))
	host.curl_next_btn.mouse_exited.connect(func():
		host._curl_next_hover = false
		host._animate_curl(true, 0.0))
	host.curl_next_btn.pressed.connect(func():
		host._kick_curl(true)
		host._step_detail(1))
	host.add_child(host.curl_next_btn)


static func _draw_bookmark_craft(host: Control, btn: Button, vid: String) -> void:
	var s  := btn.size
	if s.x < 10.0 or s.y < 10.0:
		return
	var is_active  = (vid == host.active_volume)
	if is_active:
		# 激活态：与右页无缝连体 + 右沿 3px 雅致朱砂织带边 + 顶部受光
		btn.draw_rect(Rect2(0.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.85))
		btn.draw_rect(Rect2(s.x - 4.0, 4.0, 3.0, s.y - 8.0), UI.SEAL)
		btn.draw_rect(Rect2(0.0, s.y - 1.5, s.x - 4.0, 1.5), Color(0.24, 0.18, 0.12, 0.12))
	else:
		# 非激活态：左缘书页切口暗影 + 极轻金线织边
		btn.draw_rect(Rect2(0.0, 0.0, 5.0, s.y), Color(0.08, 0.05, 0.02, 0.26))
		btn.draw_rect(Rect2(s.x - 5.0, 8.0, 1.0, s.y - 16.0), Color("e2c996", 0.28))


static func _build_left_directory(host: Control) -> void:
	var root  := VBoxContainer.new()
	root.name = "LeftDirectoryRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	host.left_page_host.add_child(root)

	# 眉行：古籍朱砂竖引 + 卷名 + 轻墨计数 + 回程朱丝折签（按需）；彻底移除啰嗦的放大镜与「未录」开关
	var top_row  := HBoxContainer.new()
	top_row.name = "DirectoryHeader"
	top_row.add_theme_constant_override("separation", 8)
	root.add_child(top_row)

	var title_bar  := ColorRect.new()
	title_bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.78)
	title_bar.custom_minimum_size = Vector2(2.5, 16)
	title_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(title_bar)

	host.volume_title_label = Label.new()
	host.volume_title_label.name = "VolumeTitle"
	host.volume_title_label.text = GameText.codex_ui("codex_page_canvas.build_left_directory.host_volume_title_label_text")
	Typography.apply(host.volume_title_label, &"heading")
	host.volume_title_label.add_theme_font_size_override("font_size", 18)
	host.volume_title_label.add_theme_color_override("font_color", UI.INK)
	top_row.add_child(host.volume_title_label)

	var sp  := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(sp)

	host.tally_label = Label.new()
	host.tally_label.name = "CollectionCount"
	host.tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(host.tally_label, &"caption")
	host.tally_label.add_theme_font_size_override("font_size", 12)
	host.tally_label.add_theme_color_override("font_color", Color("8a7c68"))
	top_row.add_child(host.tally_label)

	# 仅在存在未读条目时静默浮现的「未读 →」朱墨速跳签
	host.unread_jump_btn = Button.new()
	host.unread_jump_btn.name = "JumpUnread"
	host.unread_jump_btn.text = GameText.codex_ui("codex_page_canvas.build_left_directory.host_unread_jump_btn_text")
	host.unread_jump_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.unread_jump_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.unread_jump_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_left_directory.host_unread_jump_btn")
	Typography.apply(host.unread_jump_btn, &"section")
	host.unread_jump_btn.add_theme_font_size_override("font_size", 11)
	_apply_ink_tab_skin(host, host.unread_jump_btn, true)
	host.unread_jump_btn.add_theme_color_override("font_color", UI.SEAL)
	host.unread_jump_btn.add_theme_color_override("font_hover_color", Color("7d2d20"))
	host.unread_jump_btn.pressed.connect(host._jump_to_next_unread)
	host.unread_jump_btn.hide()
	top_row.add_child(host.unread_jump_btn)

	host.origin_back_btn = Button.new()
	host.origin_back_btn.name = "ReturnToOrigin"
	host.origin_back_btn.text = GameText.codex_ui("codex_page_canvas.build_left_directory.host_origin_back_btn_text")
	host.origin_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.origin_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(host.origin_back_btn, &"section")
	host.origin_back_btn.add_theme_font_size_override("font_size", 11)
	_apply_return_ribbon_skin(host, host.origin_back_btn)
	host.origin_back_btn.pressed.connect(host._return_to_origin)
	host.origin_back_btn.hide()
	top_row.add_child(host.origin_back_btn)

	# 系谱筛行（纯古籍墨字 + 朱笔收锋短横，无网页方框）
	host.lineage_bar = HFlowContainer.new()
	host.lineage_bar.name = "LineageBar"
	host.lineage_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.lineage_bar.add_theme_constant_override("h_separation", 6)
	host.lineage_bar.add_theme_constant_override("v_separation", 2)
	root.add_child(host.lineage_bar)

	root.add_child(_hairline(host))

	# 左页 3 列标本贴画墙
	host.gallery_scroll = OverlayScroll.new()
	host.gallery_scroll.name = "GalleryScroll"
	host.gallery_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.gallery_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.gallery_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.gallery_scroll.follow_focus = true
	root.add_child(host.gallery_scroll)

	var margin  := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_theme_constant_override("margin_left", 2)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 12)
	host.gallery_scroll.add_child(margin)

	var scroll_body  := VBoxContainer.new()
	scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_body.add_theme_constant_override("separation", 14)
	margin.add_child(scroll_body)

	host.gallery_grid = GridContainer.new()
	host.gallery_grid.name = "GalleryGrid"
	host.gallery_grid.columns = 3
	host.gallery_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.gallery_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	host.gallery_grid.add_theme_constant_override("h_separation", CARD_GAP_H)
	host.gallery_grid.add_theme_constant_override("v_separation", CARD_GAP_V)
	scroll_body.add_child(host.gallery_grid)

	host.upcoming_section = VBoxContainer.new()
	host.upcoming_section.name = "UpcomingSection"
	host.upcoming_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.upcoming_section.mouse_filter = Control.MOUSE_FILTER_PASS
	host.upcoming_section.add_theme_constant_override("separation", 10)
	scroll_body.add_child(host.upcoming_section)

	var seal_row  := HBoxContainer.new()
	seal_row.add_theme_constant_override("separation", 10)
	host.upcoming_section.add_child(seal_row)
	seal_row.add_child(_hairline(host))

	host.upcoming_toggle_btn = Button.new()
	host.upcoming_toggle_btn.name = "UpcomingToggle"
	host.upcoming_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.upcoming_toggle_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_left_directory.host_upcoming_toggle_btn")
	Typography.apply(host.upcoming_toggle_btn, &"caption")
	_apply_ink_tab_skin(host, host.upcoming_toggle_btn, true)
	host.upcoming_toggle_btn.pressed.connect(func():
		host.sound_requested.emit("paper")
		host.rumors_expanded = not host.rumors_expanded
		host._rebuild_lineage_bar()
		host._apply_filters(false))
	seal_row.add_child(host.upcoming_toggle_btn)
	seal_row.add_child(_hairline(host))

	host.upcoming_grid = GridContainer.new()
	host.upcoming_grid.name = "UpcomingGrid"
	host.upcoming_grid.columns = 3
	host.upcoming_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.upcoming_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	host.upcoming_grid.add_theme_constant_override("h_separation", CARD_GAP_H)
	host.upcoming_grid.add_theme_constant_override("v_separation", CARD_GAP_V)
	host.upcoming_grid.hide()
	host.upcoming_section.add_child(host.upcoming_grid)

	host.empty_box = VBoxContainer.new()
	host.empty_box.name = "EmptyState"
	host.empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	host.empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.empty_box.add_theme_constant_override("separation", 8)
	var empty_label  := Label.new()
	empty_label.text = GameText.codex_ui("codex_page_canvas.build_left_directory.empty_label_text")
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(empty_label, &"body")
	empty_label.add_theme_color_override("font_color", UI.MUTED)
	host.empty_box.add_child(empty_label)
	host.empty_reset = Button.new()
	host.empty_reset.name = "ResetFilters"
	host.empty_reset.text = GameText.codex_ui("codex_page_canvas.build_left_directory.host_empty_reset_text")
	host.empty_reset.theme_type_variation = "QuietButton"
	host.empty_reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.empty_reset.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.empty_reset.pressed.connect(host._reset_filters)
	host.empty_box.add_child(host.empty_reset)
	host.empty_box.hide()
	scroll_body.add_child(host.empty_box)


static func _build_right_monograph(host: Control) -> void:
	# 右页：直接印于和纸页上的博物单页考据（零侧栏白盒子，零关闭叉，常驻对开）
	host.detail_drawer = VBoxContainer.new()
	host.detail_drawer.name = "DetailDrawer"
	host.detail_drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.detail_drawer.add_theme_constant_override("separation", 8)
	host.detail_drawer.gui_input.connect(host._on_right_page_wheel)
	host.right_page_host.add_child(host.detail_drawer)

	# 1. 页眉极简：去除重复卷名与页码文字，仅留一对清雅左右翻页箭头
	var head_bar  := HBoxContainer.new()
	head_bar.add_theme_constant_override("separation", 4)
	host.detail_drawer.add_child(head_bar)

	# 保留节点供内部兼容，常态隐藏消除与左页/书签的文字重复
	host.detail_serial = Label.new()
	host.detail_serial.name = "DetailSerial"
	host.detail_serial.hide()
	head_bar.add_child(host.detail_serial)

	var head_sp  := Control.new()
	head_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_bar.add_child(head_sp)

	host.detail_prev_btn = Button.new()
	host.detail_prev_btn.name = "PrevEntry"
	host.detail_prev_btn.text = "‹"
	host.detail_prev_btn.custom_minimum_size = Vector2(24, 20)
	host.detail_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.detail_prev_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_right_monograph.host_detail_prev_btn")
	Typography.apply(host.detail_prev_btn, &"heading")
	host.detail_prev_btn.add_theme_font_size_override("font_size", 16)
	_apply_ink_tab_skin(host, host.detail_prev_btn, true)
	host.detail_prev_btn.pressed.connect(func(): host._step_detail(-1))
	head_bar.add_child(host.detail_prev_btn)

	host.detail_page_label = Label.new()
	host.detail_page_label.name = "DetailPageCounter"
	host.detail_page_label.hide()
	head_bar.add_child(host.detail_page_label)

	host.detail_next_btn = Button.new()
	host.detail_next_btn.name = "NextEntry"
	host.detail_next_btn.text = "›"
	host.detail_next_btn.custom_minimum_size = Vector2(24, 20)
	host.detail_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.detail_next_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_right_monograph.host_detail_next_btn")
	Typography.apply(host.detail_next_btn, &"heading")
	host.detail_next_btn.add_theme_font_size_override("font_size", 16)
	_apply_ink_tab_skin(host, host.detail_next_btn, true)
	host.detail_next_btn.pressed.connect(func(): host._step_detail(1))
	head_bar.add_child(host.detail_next_btn)

	# 2. 右页滚动内容主体（正常单页高度一屏完整呈现，超长文自动顺滑容错）
	host.detail_scroll = OverlayScroll.new()
	host.detail_scroll.name = "MonographScroll"
	host.detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.detail_scroll.gui_input.connect(host._on_right_page_wheel)
	host.detail_drawer.add_child(host.detail_scroll)

	var body  := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	host.detail_scroll.add_child(body)

	# 2a. 全幅木版画活态生态画窗（四隅手工宣纸裱角，点击直接演武或邻里互动）
	host.stage_frame = Control.new()
	host.stage_frame.name = "StageFrame"
	host.stage_frame.custom_minimum_size = Vector2(0, 214)
	host.stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.stage_frame.clip_contents = true
	host.stage_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	host.stage_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.stage_frame.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			var mb  := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				host._trigger_stage_demo()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				host._flip_stage_facing()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				host._on_right_page_wheel(event))
	host.stage_frame.mouse_entered.connect(func():
		host._stage_hovered = true
		if host.stage_mount_overlay != null:
			host.stage_mount_overlay.queue_redraw())
	host.stage_frame.mouse_exited.connect(func():
		host._stage_hovered = false
		if host.stage_mount_overlay != null:
			host.stage_mount_overlay.queue_redraw())
	body.add_child(host.stage_frame)

	host.habitat_stage = Habitat.new()
	host.habitat_stage.name = "HabitatStage"
	host.habitat_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stage_frame.add_child(host.habitat_stage)

	# 动态贴合足宽的双层接地影 + 斜投射影（位于背景之上、前景角色之下）
	host.stage_shadow_layer = Control.new()
	host.stage_shadow_layer.name = "StageGroundShadow"
	host.stage_shadow_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stage_shadow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.stage_shadow_layer.draw.connect(host._draw_stage_ground_shadow)
	host.stage_frame.add_child(host.stage_shadow_layer)

	host._stage_depth_mat = ShaderMaterial.new()
	host._stage_depth_mat.shader = FIGURE_DEPTH_SHADER
	host._stage_depth_mat.set_shader_parameter("strength", 1.0)
	host._stage_depth_mat.set_shader_parameter("relief_alpha", 0.22)

	host.stage_actor = PixelActor.new()
	host.stage_actor.name = "StageActor"
	host.stage_actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stage_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.stage_actor.preserve_relative_size = true
	host.stage_actor.keep_idle_scale = true
	host.stage_actor.focus_idle_camera = false
	host.stage_actor.scale_step = 0.5
	host.stage_actor.ground_ratio = 0.88
	host.stage_actor.actor.material = host._stage_depth_mat
	host.stage_actor.actor.animation_finished.connect(host._on_stage_demo_cycle_done)
	host.stage_actor.actor.animation_looped.connect(host._on_stage_demo_cycle_done)
	host.stage_frame.add_child(host.stage_actor)

	host.stage_npc_portrait = NpcPortrait.new()
	host.stage_npc_portrait.name = "StageNpcPortrait"
	host.stage_npc_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stage_npc_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.stage_npc_portrait.pixel_scale = 2.0
	host.stage_npc_portrait.material = host._stage_depth_mat
	host.stage_npc_portrait.hide()
	host.stage_frame.add_child(host.stage_npc_portrait)
	host.stage_frame.resized.connect(func():
		if host.stage_shadow_layer != null:
			host.stage_shadow_layer.queue_redraw())

	# 宣纸手工裱角（画窗四隅极克制的三角形和纸裱贴，真实古籍插画册触感）
	host.stage_mount_overlay = Control.new()
	host.stage_mount_overlay.name = "StageMountCorners"
	host.stage_mount_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stage_mount_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.stage_mount_overlay.draw.connect(host._draw_stage_mount_corners)
	host.stage_frame.add_child(host.stage_mount_overlay)

	# 2b. 紧贴画幅底沿的极轻「朱墨手书演武条」（隐藏冗余暂停/倍速播放器按钮，仅保留克制演武动作）
	host.action_bar = HBoxContainer.new()
	host.action_bar.name = "ActionBar"
	host.action_bar.add_theme_constant_override("separation", 6)
	body.add_child(host.action_bar)

	host.action_chips_box = HBoxContainer.new()
	host.action_chips_box.name = "ActionChips"
	host.action_chips_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.action_chips_box.add_theme_constant_override("separation", 6)
	host.action_bar.add_child(host.action_chips_box)

	# 2c. 题铭区：严格双色三层京都画册排版（深墨正名 + 手刻方印 + 静默副题，取消右侧红字乒乓冲突）
	var title_block  := VBoxContainer.new()
	title_block.add_theme_constant_override("separation", 4)
	body.add_child(title_block)

	var head_row  := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	title_block.add_child(head_row)

	host.detail_name = Label.new()
	host.detail_name.name = "DetailName"
	Typography.apply(host.detail_name, &"display")
	host.detail_name.add_theme_font_size_override("font_size", 24)
	host.detail_name.add_theme_color_override("font_color", Color("2c231b"))
	head_row.add_child(host.detail_name)

	host.detail_seal_badge = Control.new()
	host.detail_seal_badge.name = "DetailSealBadge"
	host.detail_seal_badge.custom_minimum_size = Vector2(26, 26)
	host.detail_seal_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.detail_seal_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.detail_seal_badge.draw.connect(host._draw_detail_seal)
	head_row.add_child(host.detail_seal_badge)

	var name_sp  := Control.new()
	name_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(name_sp)

	host.detail_roster_btn = Button.new()
	host.detail_roster_btn.name = "InspectInRoster"
	host.detail_roster_btn.text = GameText.codex_ui("codex_page_canvas.build_right_monograph.host_detail_roster_btn_text")
	host.detail_roster_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.detail_roster_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.detail_roster_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_right_monograph.host_detail_roster_btn")
	Typography.apply(host.detail_roster_btn, &"caption")
	_apply_ink_tab_skin(host, host.detail_roster_btn, true)
	host.detail_roster_btn.add_theme_color_override("font_color", Color("736350"))
	host.detail_roster_btn.add_theme_color_override("font_hover_color", UI.SEAL)
	host.detail_roster_btn.pressed.connect(func():
		var member_id  := String(host.visual_members.get(host.active_detail_id, ""))
		if not member_id.is_empty():
			host.return_origin = ""
			host.sound_requested.emit("wood")
			host.roster_inspect_requested.emit(member_id))
	host.detail_roster_btn.hide()
	head_row.add_child(host.detail_roster_btn)

	host.detail_visit_btn = Button.new()
	host.detail_visit_btn.name = "VisitNeighborButton"
	host.detail_visit_btn.text = GameText.codex_ui("codex_page_canvas.build_right_monograph.host_detail_visit_btn_text")
	host.detail_visit_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.detail_visit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	host.detail_visit_btn.tooltip_text = GameText.tooltips("codex_page_canvas.build_right_monograph.host_detail_visit_btn")
	Typography.apply(host.detail_visit_btn, &"caption")
	_apply_ink_tab_skin(host, host.detail_visit_btn, true)
	host.detail_visit_btn.add_theme_color_override("font_color", Color("736350"))
	host.detail_visit_btn.add_theme_color_override("font_hover_color", UI.SEAL)
	host.detail_visit_btn.pressed.connect(func():
		if host.active_volume == "neighbors" and not host.active_detail_id.is_empty():
			host.return_origin = ""
			host.sound_requested.emit("wood")
			host.neighbor_visit_requested.emit(host.active_detail_id))
	host.detail_visit_btn.hide()
	head_row.add_child(host.detail_visit_btn)

	host.detail_sub = Label.new()
	host.detail_sub.name = "DetailSubtitle"
	host.detail_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(host.detail_sub, &"caption")
	host.detail_sub.add_theme_font_size_override("font_size", 12)
	host.detail_sub.add_theme_color_override("font_color", Color("7b6e5c"))
	title_block.add_child(host.detail_sub)

	# 保留 detail_record 属性供外部兼容，常态静默隐藏避免右侧色彩乒乓冲突
	host.detail_record = Label.new()
	host.detail_record.name = "DetailRecord"
	host.detail_record.hide()
	title_block.add_child(host.detail_record)

	# 2d. 统一无框通透「事实横栏」（魔物/武者为 4 列数值，邻里为 3 列常驻/偏好/情谊；上下细墨线收束）
	host.detail_stats_block = VBoxContainer.new()
	host.detail_stats_block.name = "StatsBlock"
	host.detail_stats_block.mouse_filter = Control.MOUSE_FILTER_PASS
	host.detail_stats_block.add_theme_constant_override("separation", 9)
	body.add_child(host.detail_stats_block)

	host.detail_stats_block.add_child(_hairline(host, Color(0.42, 0.34, 0.24, 0.15)))

	host.detail_stats_grid = GridContainer.new()
	host.detail_stats_grid.columns = 4
	host.detail_stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_stats_grid.add_theme_constant_override("h_separation", 12)
	host.detail_stats_block.add_child(host.detail_stats_grid)

	for key in ["hp", "damage", "attack_interval", "range"]:
		var col  := VBoxContainer.new()
		col.name = "StatCol_" + key
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		var k_label  := Label.new()
		k_label.name = "Key"
		k_label.text = String(STAT_LABELS[key])
		Typography.apply(k_label, &"caption")
		k_label.add_theme_font_size_override("font_size", 10)
		k_label.add_theme_color_override("font_color", Color("9a8d79"))
		col.add_child(k_label)
		var v_label  := Label.new()
		v_label.name = "Val"
		v_label.text = "—"
		Typography.apply(v_label, &"section")
		v_label.add_theme_font_size_override("font_size", 14)
		v_label.add_theme_color_override("font_color", Color("2e251d"))
		col.add_child(v_label)
		host.detail_stat_values[key] = v_label
		host.detail_stats_grid.add_child(col)

	host.detail_mid_divider = _hairline(host, Color(0.42, 0.34, 0.24, 0.15))
	body.add_child(host.detail_mid_divider)

	# 2e. 手抄博物考据正文（宽行距、克制深墨与淡褐双阶，去除杂乱红字与多余符号）
	var prose_pad  := MarginContainer.new()
	prose_pad.add_theme_constant_override("margin_top", 4)
	body.add_child(prose_pad)

	var prose_col  := VBoxContainer.new()
	prose_col.add_theme_constant_override("separation", 12)
	prose_pad.add_child(prose_col)

	host.detail_skill_box = VBoxContainer.new()
	host.detail_skill_box.name = "SkillBox"
	host.detail_skill_box.add_theme_constant_override("separation", 7)
	prose_col.add_child(host.detail_skill_box)

	host.detail_skill_name = Label.new()
	host.detail_skill_name.name = "SkillName"
	Typography.apply(host.detail_skill_name, &"section")
	host.detail_skill_name.add_theme_font_size_override("font_size", 14)
	host.detail_skill_name.add_theme_color_override("font_color", Color("2e251d"))
	host.detail_skill_box.add_child(host.detail_skill_name)

	host.detail_skill_desc = Label.new()
	host.detail_skill_desc.name = "SkillDesc"
	host.detail_skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(host.detail_skill_desc, &"body")
	host.detail_skill_desc.add_theme_font_size_override("font_size", 13)
	host.detail_skill_desc.add_theme_constant_override("line_spacing", 6)
	host.detail_skill_desc.add_theme_color_override("font_color", Color("3a3026"))
	host.detail_skill_box.add_child(host.detail_skill_desc)

	host.detail_advice = Label.new()
	host.detail_advice.name = "SkillAdvice"
	host.detail_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(host.detail_advice, &"body")
	host.detail_advice.add_theme_font_size_override("font_size", 12)
	host.detail_advice.add_theme_constant_override("line_spacing", 5)
	host.detail_advice.add_theme_color_override("font_color", Color("766856"))
	host.detail_skill_box.add_child(host.detail_advice)

	host.detail_story_box = HBoxContainer.new()
	host.detail_story_box.name = "StoryQuote"
	host.detail_story_box.add_theme_constant_override("separation", 10)
	prose_col.add_child(host.detail_story_box)

	var quote_bar  := ColorRect.new()
	quote_bar.name = "QuoteBar"
	quote_bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.36)
	quote_bar.custom_minimum_size = Vector2(2, 0)
	quote_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quote_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.detail_story_box.add_child(quote_bar)

	host.detail_story = Label.new()
	host.detail_story.name = "StoryText"
	host.detail_story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(host.detail_story, &"section")
	host.detail_story.add_theme_font_size_override("font_size", 12)
	host.detail_story.add_theme_constant_override("line_spacing", 5)
	host.detail_story.add_theme_color_override("font_color", Color("645544"))
	host.detail_story_box.add_child(host.detail_story)

	host.detail_sealed_label = Label.new()
	host.detail_sealed_label.name = "SealedClue"
	host.detail_sealed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(host.detail_sealed_label, &"body")
	host.detail_sealed_label.add_theme_font_size_override("font_size", 13)
	host.detail_sealed_label.add_theme_constant_override("line_spacing", 6)
	host.detail_sealed_label.add_theme_color_override("font_color", Color("7b6d5b"))
	host.detail_sealed_label.hide()
	prose_col.add_child(host.detail_sealed_label)

	# 3. 页底克制「考据落款栏」（锚定于右页底端：魔物出没关直达签 / 人物双队与专精印 / 邻里五阶情谊珠）
	host.detail_colophon_box = VBoxContainer.new()
	host.detail_colophon_box.name = "MonographColophon"
	host.detail_colophon_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_colophon_box.add_theme_constant_override("separation", 6)
	host.detail_colophon_box.hide()
	host.detail_drawer.add_child(host.detail_colophon_box)

	host.detail_colophon_box.add_child(_hairline(host, Color(0.42, 0.34, 0.24, 0.16)))

	var colophon_pad  := MarginContainer.new()
	colophon_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colophon_pad.add_theme_constant_override("margin_right", 34)
	host.detail_colophon_box.add_child(colophon_pad)

	host.detail_colophon_row = HFlowContainer.new()
	host.detail_colophon_row.name = "ColophonRow"
	host.detail_colophon_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_colophon_row.add_theme_constant_override("h_separation", 12)
	host.detail_colophon_row.add_theme_constant_override("v_separation", 4)
	colophon_pad.add_child(host.detail_colophon_row)

	host.detail_bond_beads = Control.new()
	host.detail_bond_beads.name = "BondBeadsTrack"
	host.detail_bond_beads.custom_minimum_size = Vector2(0, 24)
	host.detail_bond_beads.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.detail_bond_beads.mouse_filter = Control.MOUSE_FILTER_STOP
	host.detail_bond_beads.draw.connect(host._draw_neighbor_bond_beads)
	host.detail_bond_beads.gui_input.connect(host._on_bond_beads_input)
	host.detail_bond_beads.mouse_exited.connect(func():
		if host._hover_bond_idx != -1:
			host._hover_bond_idx = -1
			host.detail_bond_beads.queue_redraw())
	host.detail_bond_beads.hide()
	host.detail_colophon_box.add_child(host.detail_bond_beads)


static func _draw_stage_mount_corners(host: Control) -> void:
	BookChrome.draw_stage_mount_corners(host.stage_mount_overlay)
	if host._stage_hovered and host._stage_shadow_tier != "unseen" and host.stage_mount_overlay != null:
		var s  = host.stage_mount_overlay.size
		if s.x > 40.0 and s.y > 40.0:
			# 悬停画幅时极轻盈的顶沿受光微晕，无多余文字、自然暗示可点击演武/右键转身
			host.stage_mount_overlay.draw_rect(Rect2(14.0, 0.0, s.x - 28.0, 1.5), Color(1.0, 0.97, 0.88, 0.42))


static func _draw_detail_seal(host: Control) -> void:
	if host.detail_seal_badge == null or host._detail_seal_text.is_empty():
		return
	if host._seal_ripple > 0.01:
		var center  = host.detail_seal_badge.size * 0.5
		var rad  := lerpf(12.0, 28.0, 1.0 - host._seal_ripple)
		host.detail_seal_badge.draw_circle(center, rad, Color(host._detail_seal_bg.r, host._detail_seal_bg.g, host._detail_seal_bg.b, host._seal_ripple * 0.16))
		host.detail_seal_badge.draw_arc(center, rad, 0.0, TAU, 24, Color(host._detail_seal_bg.r, host._detail_seal_bg.g, host._detail_seal_bg.b, host._seal_ripple * 0.34), 1.2, true)
	var f  := Typography.SECTION
	var ch_len  = host._detail_seal_text.length()
	if ch_len == 4:
		# 四字传统 2×2 正方朱泥篆印（如「萍水 / 相逢」），告别拉长网页胶囊标！
		var side  := 24.0
		var r  := Rect2(0.0, (host.detail_seal_badge.size.y - side) * 0.5, side, side)
		host.detail_seal_badge.draw_rect(r, host._detail_seal_bg)
		var border_col  := Color("f5d68a", 0.48) if host._detail_seal_gold else Color(1.0, 0.96, 0.88, 0.28)
		host.detail_seal_badge.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3.0, 3.0)), border_col, false, 1.0)
		var fsize  := 9
		var top_row  = host._detail_seal_text.substr(0, 2)
		var bot_row  = host._detail_seal_text.substr(2, 2)
		var tw1  := f.get_string_size(top_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var tw2  := f.get_string_size(bot_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		host.detail_seal_badge.draw_string(f, Vector2(r.position.x + (side - tw1) * 0.5, r.position.y + 10.5), top_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, host._detail_seal_fg)
		host.detail_seal_badge.draw_string(f, Vector2(r.position.x + (side - tw2) * 0.5, r.position.y + 20.5), bot_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, host._detail_seal_fg)
		return
	var fsize  := 10
	var tw  := f.get_string_size(host._detail_seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var bw  := maxf(26.0, tw + 10.0)
	var bh  := 19.0
	var r  := Rect2(0.0, (host.detail_seal_badge.size.y - bh) * 0.5, bw, bh)
	host.detail_seal_badge.draw_rect(r, host._detail_seal_bg)
	var inner_col  := Color("f5d68a", 0.48) if host._detail_seal_gold else Color(1.0, 0.96, 0.88, 0.24)
	host.detail_seal_badge.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3.0, 3.0)), inner_col, false, 1.0)
	var baseline  := r.position.y + bh * 0.5 + (f.get_ascent(fsize) - f.get_descent(fsize)) * 0.5 - 0.5
	host.detail_seal_badge.draw_string(f, Vector2(r.position.x + (bw - tw) * 0.5, baseline), host._detail_seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, host._detail_seal_fg)


static func _layout_book(host: Control, animated := false) -> void:
	if host.left_page_host == null or host.right_page_host == null:
		return
	var b  = _book_rect(host)
	var lp  = _left_page_rect(host)
	var rp  = _right_page_rect(host)

	host.left_page_host.position = lp.position
	host.left_page_host.size = lp.size
	host.right_page_host.position = rp.position
	host.right_page_host.size = rp.size

	if host.almanac_spread != null:
		host.almanac_spread.layout_pages(lp, rp)
	if host.regions_spread != null:
		host.regions_spread.layout_pages(lp, rp)
	if host.items_spread != null:
		host.items_spread.layout_pages(lp, rp)

	# 右缘六枚竖排织锦露耳书签（支持切卷时 0.18s 顺滑弹性伸缩）
	var tab_y  = b.position.y + 28.0
	var tab_h  := 66.0
	var tab_gap  := 7.0
	var do_anim  = animated and host.motion_enabled and host.is_visible_in_tree()
	for i in VOLUME_TABS.size():
		var vid  := String(VOLUME_TABS[i].id)
		if not host.volume_buttons.has(vid):
			continue
		var btn: Button = host.volume_buttons[vid]
		var is_active  = (vid == host.active_volume)
		var x_pos  = b.end.x - 6.0 if is_active else b.end.x + 6.0
		var y_pos  = tab_y + float(i) * (tab_h + tab_gap)
		var w_val  := 60.0 if is_active else 46.0
		btn.z_index = 2 if is_active else 0
		if host._tab_tweens.has(vid) and host._tab_tweens[vid] != null:
			(host._tab_tweens[vid] as Tween).kill()
		if do_anim and btn.size.x > 1.0:
			btn.position.y = y_pos
			btn.size.y = tab_h
			var tw  := TweenSlots.restart_tween(btn, &"tab_layout").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "position:x", x_pos, 0.18)
			tw.parallel().tween_property(btn, "size:x", w_val, 0.18)
			host._tab_tweens[vid] = tw
		else:
			btn.position = Vector2(x_pos, y_pos)
			btn.size = Vector2(w_val, tab_h)

	# 左右底角翻页折角点击热区
	if host.curl_prev_btn != null:
		host.curl_prev_btn.position = Vector2(b.position.x, b.end.y - 30.0)
		host.curl_prev_btn.size = Vector2(30.0, 30.0)
	if host.curl_next_btn != null:
		host.curl_next_btn.position = Vector2(b.end.x - 30.0, b.end.y - 30.0)
		host.curl_next_btn.size = Vector2(30.0, 30.0)

	host._update_grid_columns()
	if host.book_overlay != null:
		host.book_overlay.queue_redraw()
	host.queue_redraw()


static func _draw_neighbor_bond_beads(host: Control) -> void:
	if host.detail_bond_beads == null:
		return
	var s  = host.detail_bond_beads.size
	if s.x < 120.0:
		return
	host._bond_bead_rects.clear()
	var font  := Typography.CAPTION
	var fsize  := 11
	var y_mid  = s.y * 0.5
	var baseline  = y_mid + (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	var titles  := [GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_2"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_3"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_4"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_5")]
	var step  := minf(76.0, maxf(54.0, (s.x - 42.0) / 5.0))
	for i in 5:
		var lv  := i + 1
		var cx  := 6.0 + float(i) * step
		var reached  = host._bond_beads_level >= lv
		var hovered  = (host._hover_bond_idx == i)
		host._bond_bead_rects.append(Rect2(cx - 8.0, 0.0, step - 2.0, s.y))
		var dot_col  := (Color("c4923e") if lv >= 4 else UI.SEAL) if reached else Color(0.58, 0.51, 0.42, 0.34)
		if hovered:
			host.detail_bond_beads.draw_arc(Vector2(cx, y_mid), 5.8, 0.0, TAU, 18, Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.48), 1.1, true)
		host.detail_bond_beads.draw_circle(Vector2(cx, y_mid), 3.4 if (reached or hovered) else 2.2, dot_col, true, -1, true)
		if reached:
			host.detail_bond_beads.draw_circle(Vector2(cx - 0.9, y_mid - 0.9), 1.0, Color(1.0, 0.96, 0.88, 0.55), true, -1, true)
		var t_col  := UI.INK if hovered else (Color("4b3c2d") if reached else Color("9e907b"))
		var label_x  := cx + 8.0
		host.detail_bond_beads.draw_string(font, Vector2(label_x, baseline), titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, t_col)
		if i < 4:
			var tw  := font.get_string_size(titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var lx0  := label_x + tw + 6.0
			var lx1  := 6.0 + float(i + 1) * step - 6.0
			if lx1 > lx0 + 2.0:
				var line_col  := Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.36) if host._bond_beads_level >= lv + 1 else Color(0.55, 0.48, 0.38, 0.24)
				host.detail_bond_beads.draw_line(Vector2(lx0, y_mid), Vector2(lx1, y_mid), line_col, 1.0)


static func _draw_stage_ground_shadow(host: Control) -> void:
	if host.stage_shadow_layer == null:
		return
	var s  = host.stage_shadow_layer.size
	if s.x < 32.0 or s.y < 32.0 or host.active_detail_id.is_empty():
		return
	var cx  := roundf(s.x * 0.5)
	var foot_y  := roundf(s.y * 0.88)
	var foot_w  := 44.0
	if host.active_volume == CodexContract.VOLUME_NEIGHBORS:
		var is_pet  = host.active_detail_id.begins_with("pet_")
		foot_w = (36.0 if is_pet else 34.0) * (host.stage_npc_portrait.pixel_scale / 2.0)
	elif host.stage_actor != null and host.library != null and host.library.entries.has(host.active_detail_id):
		var def_act  = host.library.default_action(host.active_detail_id)
		var ib  = host.library.bounds(host.active_detail_id, def_act)
		if ib.has_area():
			foot_w = clampf(ib.size.x * host.stage_actor.actor.scale.x * 0.68, 30.0, s.x * 0.52)
	var rx  := roundf(foot_w * 0.5)
	var ry  := clampf(roundf(foot_w * 0.085), 3.0, 6.0)
	var unseen_mul  := 0.42 if host._stage_shadow_tier == "unseen" else 1.0
	# 1. 右下斜向轻投影（与左上日光一致，塑造真实地面纵深）
	CodexCard._draw_pixel_oval(host.stage_shadow_layer, cx + 8.0, foot_y + 2.0, rx * 1.18, ry * 1.12, Color(0.11, 0.08, 0.06, 0.14 * unseen_mul))
	# 2. 紧贴角色双足的核心接触 AO 影（稳稳锚定在地面，彻底消除漂浮纸片感）
	CodexCard._draw_pixel_oval(host.stage_shadow_layer, cx, foot_y, rx * 0.88, ry * 0.84, Color(0.08, 0.06, 0.05, 0.34 * unseen_mul))
