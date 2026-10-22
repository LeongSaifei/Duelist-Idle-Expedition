extends Control
## View: display snapshots and emit user intentions; no gameplay or disk access.
const ExpeditionPage = preload("res://scripts/views/expedition_page.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const WindowMode = preload("res://scripts/views/window_mode.gd")
const InputSurface = preload("res://scripts/views/input_surface.gd")
const FloatingStatus = preload("res://scripts/views/floating_status.gd")
const CampDock = preload("res://scripts/views/camp_dock.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "旅团", "forge": "工坊", "camp": "营地", "pvp": "对战", "settings": "设置"}
const SCALE_OPTIONS := [0.0, 1.0, 1.25, 1.5, 2.0]
signal action_requested(action: String, id: String)
signal save_requested
signal new_game_requested
signal quit_requested
signal preferences_changed(values: Dictionary)
var presentation: Dictionary = {}
var camp_progress := {"fraction": 0.0, "remaining": 0.0}
var window_mode := WindowMode.new()
var floating_status := FloatingStatus.new()
var camp_dock := CampDock.new()
var expedition: VBoxContainer
var pages := {}
var nav := {}
var refs := {}
var roster_cards := {}
var forge_cards := {}
var events: Array[String] = []
var active_page := "expedition"
var management_window: Window
var dialog_window: Window
var selected_hero := ""
var roster_filter := 0
var modal: Control
var modal_action: Callable
var offline_reward := {}
var save_status := "每 10 秒自动保存"
var version_label := "v" + str(ProjectSettings.get_setting("application/config/version", "0.1"))

func render(snapshot: Dictionary) -> void:
	presentation = snapshot.duplicate(true)
	if not presentation.members.has(selected_hero):
		selected_hero = str(presentation.catalog[0].id) if not presentation.catalog.is_empty() else ""
	_refresh()

func update_progress(progress: Dictionary) -> void:
	camp_progress = progress.duplicate(true)
	if window_mode.compact:
		_update_floating()
	if refs.has("camp_progress") and active_page == "camp":
		refs.camp_progress.value = camp_progress.fraction * 100.0
		refs.camp_timer.text = "下一轮产出  %.1f 秒" % camp_progress.remaining


func _ready() -> void:
	theme = UI.create()
	_build_ui()
	window_mode.layout_changed.connect(_adapt_layout)
	window_mode.configure(get_window(), management_window, dialog_window)
	window_mode.preferences_changed.connect(_save_settings)
	_refresh()
	_return_to_camp()

func _label(value: String, font_size := 14, color := UI.INK) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

func _paragraph(value: String, color := UI.MUTED) -> Label:
	var node := _label(value, 14, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node

func _button(value: String, callback: Callable, primary := false) -> Button:
	var node := Button.new()
	node.text = value
	node.custom_minimum_size.y = 32
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.pressed.connect(callback)
	if primary:
		UI.primary(node)
	return node

func _space() -> Control:
	var node := Control.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node

func _panel(parent: Node, color := "f6f2e3", padding := 12) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UI.box(color, "c2c3ac", 3, padding))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func _title(parent: Node, _heading: String, subtitle: String) -> void:
	parent.add_child(_label(subtitle, 13, UI.MUTED))

func _build_ui() -> void:
	_build_camp_dock()
	refs.restore_dock = UI.utility_button("eye", "", 40)
	refs.restore_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refs.restore_dock.visible = false
	refs.restore_dock.pressed.connect(_set_concealed.bind(false))
	add_child(refs.restore_dock)
	floating_status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	floating_status.visible = false
	floating_status.drag_requested.connect(func(): window_mode.drag(get_window()))
	floating_status.expand_requested.connect(_set_compact.bind(false))
	floating_status.expedition_requested.connect(_navigate.bind("expedition"))
	floating_status.settings_requested.connect(_navigate.bind("settings"))
	floating_status.quit_requested.connect(_request_quit)
	add_child(floating_status)
	management_window = Window.new()
	management_window.name = "ManagementWindow"
	management_window.visible = false
	management_window.close_requested.connect(_return_to_camp)
	add_child(management_window)
	var surface := InputSurface.new()
	surface.theme = theme
	surface.focus_mode = Control.FOCUS_ALL
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.input_received.connect(_handle_input)
	management_window.add_child(surface)
	refs.management_surface = surface
	var window := PanelContainer.new()
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.box("ede8d6", "7c8a75", 4, 10)
	frame.set_border_width_all(3)
	window.add_theme_stylebox_override("panel", frame)
	surface.add_child(window)
	refs.management = window
	var interior := VBoxContainer.new()
	window.add_child(interior)
	var titlebar := HBoxContainer.new()
	interior.add_child(titlebar)
	refs.window_level = _label("", 14, UI.GREEN)
	refs.window_level.custom_minimum_size.x = 135
	titlebar.add_child(refs.window_level)
	refs.window_title = _label("", 22)
	refs.window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refs.window_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refs.window_title.mouse_filter = Control.MOUSE_FILTER_STOP
	refs.window_title.mouse_default_cursor_shape = Control.CURSOR_MOVE
	refs.window_title.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			window_mode.drag(management_window))
	titlebar.add_child(refs.window_title)
	titlebar.add_child(_button("?", _show_help))
	refs.close_window = _button("×", _return_to_camp)
	refs.close_window.custom_minimum_size.x = 36
	refs.close_window.tooltip_text = "关闭窗口，返回营地 · Esc"
	titlebar.add_child(refs.close_window)
	interior.add_child(HSeparator.new())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	interior.add_child(body)
	var tabs := VBoxContainer.new()
	refs.local_tabs = tabs
	tabs.custom_minimum_size.x = 72
	body.add_child(tabs)
	refs.members_tab = _button("成 员", _roster_tab.bind(0))
	refs.members_tab.toggle_mode = true
	tabs.add_child(refs.members_tab)
	refs.party_tab = _button("已编队", _roster_tab.bind(2))
	refs.party_tab.toggle_mode = true
	tabs.add_child(refs.party_tab)
	refs.recruit_tab = _button("招 募", _roster_tab.bind(3))
	refs.recruit_tab.toggle_mode = true
	tabs.add_child(refs.recruit_tab)
	tabs.add_child(HSeparator.new())
	tabs.add_child(_button("装 备", _navigate.bind("forge")))
	for child in tabs.get_children():
		if child is Button:
			child.custom_minimum_size.y = 52
	var page_host := MarginContainer.new()
	page_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(page_host)
	for key in PAGE_NAMES:
		var page := VBoxContainer.new()
		page.name = key.capitalize() + "Page"
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.visible = false
		pages[key] = page
		page_host.add_child(page)
	_build_expedition(pages.expedition)
	_build_roster(pages.roster)
	_build_forge(pages.forge)
	_build_camp(pages.camp)
	_build_pvp(pages.pvp)
	_build_settings(pages.settings)
	_build_modal()

func _build_camp_dock() -> void:
	camp_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(camp_dock)
	refs.merge(camp_dock.refs)
	nav.merge(camp_dock.nav)
	refs.home.pressed.connect(_return_to_camp)
	for key in nav:
		nav[key].pressed.connect(_navigate.bind(key))
	_make_dock_drag_handle(refs.dock_drag)
	refs.compact_dock.pressed.connect(_set_compact.bind(true))
	refs.hide_dock.pressed.connect(_set_concealed.bind(true))
	refs.save.pressed.connect(func(): save_requested.emit())
	refs.quit.pressed.connect(_request_quit)

func _return_to_camp() -> void:
	if modal != null and modal.visible:
		dialog_window.grab_focus()
		return
	management_window.hide()
	Engine.max_fps = 30
	refs.home.set_pressed_no_signal(true)
	for button in nav.values():
		button.set_pressed_no_signal(false)
	camp_dock.queue_redraw()
	_focus_dock()

func _make_dock_drag_handle(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_STOP
	control.mouse_default_cursor_shape = Control.CURSOR_MOVE
	control.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			window_mode.drag(get_window()))

func _set_compact(enabled: bool) -> void:
	if modal != null and modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
	if enabled:
		_return_to_camp()
	refs.dock.visible = not enabled
	floating_status.visible = enabled
	window_mode.set_compact(enabled)
	_sync_dock_mode()
	_update_floating()
	_focus_dock()

func _sync_dock_mode() -> void:
	refs.dock.visible = not window_mode.compact and not window_mode.concealed
	floating_status.visible = window_mode.compact and not window_mode.concealed
	refs.restore_dock.visible = window_mode.concealed
	call_deferred("_sync_window_shape")

func _set_concealed(enabled: bool) -> void:
	if modal != null and modal.visible:
		return
	if enabled:
		_return_to_camp()
	window_mode.set_concealed(enabled)
	_sync_dock_mode()
	_focus_dock()

func _sync_window_shape() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if window_mode.compact or window_mode.concealed:
		get_window().mouse_passthrough_polygon = PackedVector2Array()
		return
	camp_dock.arrange()
	var polygon := camp_dock.window_polygon()
	var scale := Vector2(get_window().size) / Vector2(get_window().content_scale_size)
	for index in range(polygon.size()):
		polygon[index] *= scale
	get_window().mouse_passthrough_polygon = polygon

func _focus_dock() -> void:
	if window_mode.concealed:
		refs.restore_dock.grab_focus()
	elif window_mode.compact:
		floating_status.expand_button.grab_focus()
	else:
		refs.home.grab_focus()

func _update_floating() -> void:
	var camp: Dictionary = presentation.camp
	floating_status.set_camp_status(
		"编队 %d/%d · 每轮产出 %d 金币 / %d 木材" % [presentation.party.size(), presentation.party_limit, camp.gold_per_tick, camp.wood_per_tick],
		"金币 %s · 木材 %s" % [_number(presentation.gold), _number(presentation.wood)],
		camp_progress.fraction, "下次产出 %.1f 秒" % camp_progress.remaining)

func _roster_tab(filter_index: int) -> void:
	roster_filter = filter_index
	refs.filter.select(filter_index)
	refs.search.text = ""
	_refresh_roster()

func _build_expedition(page: VBoxContainer) -> void:
	var content := _scroll(page)
	expedition = ExpeditionPage.new()
	content.add_child(expedition)

func _scroll(parent: Node) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column

func _build_roster(page: VBoxContainer) -> void:
	var content := _scroll(page)
	refs.roster_scroll = content.get_parent()
	var body := HBoxContainer.new()
	refs.roster_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var listing := _panel(body, "e6e8d9", 10)
	refs.roster_listing = listing.get_parent()
	listing.get_parent().custom_minimum_size.x = 298
	var list_title := HBoxContainer.new()
	listing.add_child(list_title)
	list_title.add_child(_label("旅团名册", 15))
	list_title.add_child(_space())
	refs.roster_count = _label("", 12, UI.MUTED)
	list_title.add_child(refs.roster_count)
	refs.search = LineEdit.new()
	refs.search.placeholder_text = "搜索成员 / 职业"
	refs.search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refs.search.text_changed.connect(func(_text): _refresh_roster())
	listing.add_child(refs.search)
	refs.filter = OptionButton.new()
	for item in ["全部成员", "已招募", "已编队", "待招募"]:
		refs.filter.add_item(item)
	refs.filter.item_selected.connect(func(index): roster_filter = index; _refresh_roster())
	listing.add_child(refs.filter)
	var selection := _scroll(listing)
	refs.roster_empty = _paragraph("没有符合条件的成员，试试其他名字或筛选。")
	selection.add_child(refs.roster_empty)
	var grid := GridContainer.new()
	refs.roster_grid = grid
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	selection.add_child(grid)
	for hero in presentation.catalog:
		var button := _button("", _select_hero.bind(str(hero.id)))
		button.custom_minimum_size = Vector2(64, 76)
		button.add_theme_font_size_override("font_size", 12)
		button.toggle_mode = true
		roster_cards[hero.id] = button
		grid.add_child(button)
	listing.add_child(_label("点击成员查看详情", 12, UI.MUTED))
	var details := BoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_stretch_ratio = 2.0
	body.add_child(details)
	refs.roster_details = details
	var detail := _panel(details, "f7f2e2", 10)
	detail.get_parent().custom_minimum_size.x = 280
	refs.hero_name = _label("", 19)
	detail.add_child(refs.hero_name)
	refs.hero_role = _label("", 13, UI.GREEN)
	detail.add_child(refs.hero_role)
	var display := HBoxContainer.new()
	detail.add_child(display)
	var portrait := _panel(display, "e2e9d9", 8)
	refs.portrait_panel = portrait.get_parent()
	portrait.get_parent().custom_minimum_size.y = 148
	# Stable art slot: the text placeholder can be replaced with a TextureRect.
	refs.hero_portrait = _label("", 36, UI.GREEN)
	refs.hero_portrait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refs.hero_portrait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	refs.hero_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.add_child(refs.hero_portrait)
	var art_caption := _label("角色展示位", 11, UI.MUTED)
	art_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait.add_child(art_caption)
	refs.equipment = _button("", _navigate.bind("forge"))
	refs.equipment.custom_minimum_size.x = 88
	refs.equipment.tooltip_text = "查看该成员装备与强化"
	display.add_child(refs.equipment)
	var skill := _panel(detail, "ece9d9", 8)
	skill.add_child(_label("固有技能", 12, UI.MUTED))
	refs.hero_skill = _paragraph("", UI.INK)
	refs.hero_skill.add_theme_font_size_override("font_size", 13)
	skill.add_child(refs.hero_skill)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	refs.upgrade = _button("", _upgrade_selected, true)
	detail.add_child(refs.upgrade)
	refs.party = _button("", _request_party)
	detail.add_child(refs.party)
	refs.advance = _button("", _advance_selected, true)
	detail.add_child(refs.advance)
	refs.advance2 = _button("", _advance_selected_alt)
	detail.add_child(refs.advance2)
	var stats := _panel(details, "e8eadc", 12)
	stats.get_parent().custom_minimum_size.x = 220
	stats.add_child(_label("属 性 数 值", 15))
	stats.add_child(HSeparator.new())
	refs.stat_values = {}
	for attribute in {"hp": "生命", "atk": "攻击", "def": "护甲", "interval": "攻击间隔", "range": "射程"}:
		var stat_row := HBoxContainer.new()
		stat_row.custom_minimum_size.y = 30
		stats.add_child(stat_row)
		stat_row.add_child(_label({"hp": "生命", "atk": "攻击", "def": "护甲", "interval": "攻击间隔", "range": "射程"}[attribute], 14, UI.MUTED))
		stat_row.add_child(_space())
		var value := _label("", 16)
		refs.stat_values[attribute] = value
		stat_row.add_child(value)
	stats.add_child(HSeparator.new())
	refs.upgrade_preview = _paragraph("")
	stats.add_child(refs.upgrade_preview)
	refs.hero_reason = _paragraph("", UI.ORANGE)
	stats.add_child(refs.hero_reason)
	var stats_space := Control.new()
	stats_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats.add_child(stats_space)
	refs.member_status = _paragraph("")
	stats.add_child(refs.member_status)

func _build_forge(page: VBoxContainer) -> void:
	_title(page, "装备工坊", "选择成员，查看强化消耗与属性变化。")
	var content := _scroll(page)
	var row := HBoxContainer.new()
	content.add_child(row)
	var members := _panel(row)
	members.add_child(_label("选择成员", 17))
	for hero in presentation.catalog:
		var button := _button("", _select_hero.bind(str(hero.id)))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		forge_cards[hero.id] = button
		members.add_child(button)
	var detail := _panel(row, "fffbf0")
	detail.get_parent().size_flags_stretch_ratio = 1.4
	refs.forge_title = _label("", 23)
	detail.add_child(refs.forge_title)
	detail.add_child(_label("装 备 强 化", 12, UI.ORANGE))
	refs.forge_stats = _paragraph("")
	detail.add_child(refs.forge_stats)
	detail.add_child(HSeparator.new())
	refs.forge_preview = _paragraph("")
	detail.add_child(refs.forge_preview)
	refs.forge = _button("", func(): _perform("forge"), true)
	detail.add_child(refs.forge)
	refs.forge_reason = _paragraph("", UI.ORANGE)
	detail.add_child(refs.forge_reason)
	detail.add_child(_button("返回角色详情", func(): _navigate("roster")))
	var inventory := _panel(content, "edf4ea")
	inventory.add_child(_label("背包", 17))
	inventory.add_child(_paragraph("暂未开放独立装备背包。当前可强化每位成员的装备；获得、穿戴与出售功能开放后将在这里显示。"))

func _build_camp(page: VBoxContainer) -> void:
	_title(page, "营地", "资源产出、营地升级与离线收益。")
	var content := _scroll(page)
	var row := HBoxContainer.new()
	content.add_child(row)
	var camp := _panel(row, "edf5e9")
	refs.camp_title = _label("", 25, UI.GREEN)
	camp.add_child(refs.camp_title)
	refs.camp_income = _paragraph("")
	camp.add_child(refs.camp_income)
	refs.camp_timer = _label("", 13, UI.GREEN)
	camp.add_child(refs.camp_timer)
	refs.camp_progress = ProgressBar.new()
	refs.camp_progress.show_percentage = false
	refs.camp_progress.custom_minimum_size.y = 10
	refs.camp_progress.add_theme_stylebox_override("background", UI.box("d7e5d4", "d7e5d4", 5, 0))
	refs.camp_progress.add_theme_stylebox_override("fill", UI.box("57a78b", "57a78b", 5, 0))
	camp.add_child(refs.camp_progress)
	refs.camp_upgrade = _button("", func(): _perform("camp"), true)
	camp.add_child(refs.camp_upgrade)
	refs.camp_reason = _paragraph("", UI.ORANGE)
	camp.add_child(refs.camp_reason)
	var offline := _panel(row, "fffbf0")
	offline.add_child(_label("离线也有收获", 21))
	offline.add_child(_paragraph("下次回来时，自动结算离线期间的营地产出，最多累计 8 小时。\n\n暂停与战斗倍速不改变营地产量。"))
	offline.add_child(_button("查看本次离线收益", show_offline))
	var log_panel := _panel(content)
	log_panel.add_child(_label("旅途手记", 17))
	refs.history = RichTextLabel.new()
	refs.history.custom_minimum_size.y = 155
	refs.history.scroll_following = true
	refs.history.add_theme_font_size_override("normal_font_size", 13)
	log_panel.add_child(refs.history)

func _build_pvp(page: VBoxContainer) -> void:
	_title(page, "双人对战", "房间入口与出战阵容。")
	var content := _scroll(page)
	var notice := _panel(content, "fff1dc")
	notice.add_child(_label("对战暂未开放", 18, UI.ORANGE))
	notice.add_child(_paragraph("双人对战正在准备中。现在可以先管理你的出战成员，房间开放后再邀请朋友来切磋。"))
	var row := HBoxContainer.new()
	content.add_child(row)
	var host := _panel(row)
	host.add_child(_label("创建房间", 21))
	host.add_child(_paragraph("邀请一位朋友加入，双方准备后开始对战。"))
	refs.create_room = _button("创建房间", func(): pass)
	refs.create_room.disabled = true
	refs.create_room.tooltip_text = "此版本暂不支持联网对战"
	host.add_child(refs.create_room)
	var join := _panel(row)
	join.add_child(_label("加入房间", 21))
	refs.room_address = LineEdit.new()
	refs.room_address.placeholder_text = "房主地址或房间码"
	refs.room_address.max_length = 128
	join.add_child(refs.room_address)
	refs.join_room = _button("加入房间", func(): pass)
	refs.join_room.disabled = true
	refs.join_room.tooltip_text = "此版本暂不支持联网对战"
	join.add_child(refs.join_room)
	var team := _panel(content, "edf5e9")
	team.add_child(_label("我的出战成员", 18))
	refs.pvp_party = _paragraph("")
	team.add_child(refs.pvp_party)
	team.add_child(_button("管理阵容 →", func(): _navigate("roster")))
	team.add_child(_paragraph("对战中的等级、装备与胜负规则将在模式开放时说明。"))

func _build_settings(page: VBoxContainer) -> void:
	_title(page, "设置", "窗口、显示与进度管理。")
	var content := _scroll(page)
	var display := _panel(content)
	display.add_child(_label("窗口与显示", 18))
	var scale_row := HBoxContainer.new()
	display.add_child(scale_row)
	scale_row.add_child(_label("界面大小"))
	refs.ui_scale = OptionButton.new()
	for option in ["跟随系统", "100%", "125%", "150%", "200%"]:
		refs.ui_scale.add_item(option)
	refs.ui_scale.item_selected.connect(func(index): window_mode.set_scale(SCALE_OPTIONS[index]); _save_settings())
	scale_row.add_child(refs.ui_scale)
	refs.reset_windows = _button("恢复窗口布局", func(): window_mode.reset_layout())
	scale_row.add_child(refs.reset_windows)
	display.add_child(_paragraph("自动适配屏幕与系统缩放。空间不足时改用紧凑排版。"))
	refs.pinned = CheckButton.new()
	refs.pinned.text = "管理窗口保持置顶（营地条／悬浮窗始终置顶）"
	refs.pinned.toggled.connect(func(enabled): window_mode.set_pinned(management_window, enabled); _save_settings())
	display.add_child(refs.pinned)
	refs.motion = CheckButton.new()
	refs.motion.text = "减少动态效果（战斗显示开放后可用）"
	refs.motion.disabled = true
	refs.motion.tooltip_text = "当前框架未接入战斗画面"
	display.add_child(refs.motion)
	display.add_child(_button("收为小悬浮窗", _set_compact.bind(true)))
	display.add_child(_button("关闭管理面板", _return_to_camp))
	var progress := _panel(content)
	progress.add_child(_label("旅团进度", 18))
	refs.settings_save = _paragraph("")
	progress.add_child(refs.settings_save)
	var row := HBoxContainer.new()
	progress.add_child(row)
	row.add_child(_button("立即保存", func(): save_requested.emit(), true))
	row.add_child(_button("开始新旅团…", _confirm_new_game))
	row.add_child(_button("保存并退出游戏", _request_quit))
	var achieve := _panel(content, "eef0ea")
	achieve.add_child(_label("成就", 18))
	refs.achievement_summary = _paragraph("")
	achieve.add_child(refs.achievement_summary)
	achieve.add_child(_button("查看成就列表", _show_achievements))
	var help := _panel(content, "edf4ea")
	help.add_child(_label("快捷操作", 18))
	help.add_child(_paragraph("1—6：打开管理窗口\nEsc：关闭确认弹窗或管理窗口\n右侧四向箭头：移动窗口；小窗图标：切换悬浮窗；电源图标：保存并退出。"))
	help.add_child(_button("查看完整操作说明", _show_help))

func _build_modal() -> void:
	dialog_window = Window.new()
	dialog_window.name = "ConfirmationWindow"
	dialog_window.visible = false
	dialog_window.close_requested.connect(_close_modal)
	add_child(dialog_window)
	modal = InputSurface.new()
	modal.theme = theme
	modal.input_received.connect(_handle_input)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.visible = false
	dialog_window.add_child(modal)
	var paper := ColorRect.new()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.color = Color("f6f2e3")
	modal.add_child(paper)
	var center := MarginContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		center.add_theme_constant_override("margin_" + edge, 16)
	modal.add_child(center)
	var column := _panel(center, "ffffff", 18)
	refs.modal_title = _label("", 24)
	refs.modal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(refs.modal_title)
	var body := _scroll(column)
	refs.modal_scroll = body.get_parent()
	refs.modal_body = _paragraph("")
	body.add_child(refs.modal_body)
	var row := HBoxContainer.new()
	column.add_child(row)
	row.add_child(_space())
	refs.modal_cancel = _button("取消", _close_modal)
	row.add_child(refs.modal_cancel)
	refs.modal_ok = _button("确定", _accept_modal, true)
	row.add_child(refs.modal_ok)
	# Confirmation blocks both game windows, without covering the user's desktop.
	for item in [[self, "dock_blocker"], [refs.management_surface, "management_blocker"]]:
		var blocker := ColorRect.new()
		blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		blocker.color = Color(0.16, 0.22, 0.18, 0.18)
		blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		blocker.visible = false
		blocker.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed:
				dialog_window.call_deferred("grab_focus"))
		item[0].add_child(blocker)
		refs[item[1]] = blocker

func _navigate(key: String) -> void:
	if not pages.has(key) or modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
	active_page = key
	refs.local_tabs.visible = key == "roster"
	refs.window_title.text = {"roster": "居 所", "forge": "装 备 工 坊", "camp": "营 地 管 理", "expedition": "远 征 准 备", "pvp": "竞 技 场", "settings": "设 置"}[key]
	management_window.title = "远征旅团 · " + PAGE_NAMES[key]
	refs.home.set_pressed_no_signal(key != "expedition")
	for id in pages:
		pages[id].visible = id == key
		nav[id].set_pressed_no_signal(id == key)
	_refresh()
	window_mode.open_management(get_window(), management_window)
	Engine.max_fps = 60
	refs.management_surface.grab_focus()

func _select_hero(id: String) -> void:
	selected_hero = id
	_refresh()

func _refresh() -> void:
	if presentation.is_empty() or not refs.has("gold"):
		return
	camp_dock.queue_redraw()
	refs.gold.text = "金币  %s" % _number(presentation.gold)
	refs.wood.text = "木材  %s" % _number(presentation.wood)
	if refs.has("metals"):
		refs.metals.text = "秘银  %d/%d" % [int(presentation.get("metals", 0)), int(presentation.get("metal_cap", 3))]
	refs.window_level.text = "营地 Lv.%d" % presentation.camp.level
	refs.dock_party.text = "成员 %d · 编队 %d/%d" % [presentation.roster_count, presentation.party.size(), presentation.party_limit]
	refs.camp_badge.text = "营地 Lv.%d · 休整中" % presentation.camp.level
	_update_floating()
	_refresh_roster()
	_refresh_details()
	var camp: Dictionary = presentation.camp
	refs.camp_title.text = "旅团营地  Lv.%d" % camp.level
	refs.camp_income.text = "每 %s 秒自动到账\n金币 +%d    木材 +%d\n\n扩建后每轮增加 %d 金币和 %d 木材。\n星台每 12 小时凝出 1 枚秘银（现有 %d/%d）。" % [
		str(camp.period), camp.gold_per_tick, camp.wood_per_tick, camp.gold_growth, camp.wood_growth,
		int(presentation.get("metals", 0)), int(presentation.get("metal_cap", 3))]
	refs.camp_upgrade.text = "营地已满级" if camp.at_limit else "扩建 · %d 金币 + %d 木材" % [camp.upgrade.gold, camp.upgrade.wood]
	_bind_availability(refs.camp_upgrade, refs.camp_reason, presentation.camp.action)
	var achieved: Dictionary = presentation.get("achievements", {})
	if refs.has("achievement_summary"):
		refs.achievement_summary.text = "已达成 %d / %d。\n成就只记录旅程，不改动任何属性。" % [
			int(achieved.get("unlocked", 0)), int(achieved.get("total", 0))]
	var names: Array[String] = []
	for id in presentation.party:
		var hero: Dictionary = presentation.members[id].hero
		names.append(str(hero.name) + " · " + str(hero.job))
	refs.pvp_party.text = "出战 %d / %d 人\n%s" % [presentation.party.size(), presentation.party_limit, "  /  ".join(names)]
	_refresh_save_status()

func _refresh_roster() -> void:
	if not refs.has("search"):
		return
	var count := 0
	var query: String = refs.search.text.strip_edges().to_lower()
	for hero in presentation.catalog:
		var data: Dictionary = presentation.members[hero.id]
		var member: Dictionary = data.member
		var owned: bool = data.owned
		var deployed: bool = presentation.party.has(hero.id)
		var button: Button = roster_cards[hero.id]
		var status := "已编队 · %d 号位" % (presentation.party.find(hero.id) + 1) if deployed else ("已招募 · 待命" if owned else "待招募")
		button.text = "%s\n%s\n%s" % [hero.job, "Lv.%d" % member.level if owned else "待招募", "◆ 编队" if deployed else ("待命" if owned else "＋")]
		button.tooltip_text = "%s · %s\n%s\n%s：%s" % [hero.name, hero.role, status, hero.skill, hero.detail]
		button.set_pressed_no_signal(selected_hero == hero.id)
		var matches: bool = query.is_empty() or (str(hero.name) + str(hero.job) + str(hero.role)).to_lower().contains(query)
		button.visible = matches and (roster_filter == 0 or (roster_filter == 1 and owned) or (roster_filter == 2 and deployed) or (roster_filter == 3 and not owned))
		if button.visible:
			count += 1
		forge_cards[hero.id].text = "%s · %s  /  %s" % [hero.name, hero.job, "装备 +%d" % member.gear if owned else "待招募"]
		forge_cards[hero.id].set_pressed_no_signal(selected_hero == hero.id)
	refs.roster_empty.visible = count == 0
	refs.roster_count.text = "%d / %d" % [count, presentation.catalog.size()]
	refs.members_tab.set_pressed_no_signal(roster_filter == 0 or roster_filter == 1)
	refs.party_tab.set_pressed_no_signal(roster_filter == 2)
	refs.recruit_tab.set_pressed_no_signal(roster_filter == 3)

func _refresh_details() -> void:
	if not presentation.members.has(selected_hero):
		return
	var data: Dictionary = presentation.members[selected_hero]
	var hero: Dictionary = data.hero
	var member: Dictionary = data.member
	var owned: bool = data.owned
	var display_member: Dictionary = data.display_member
	var stats: Dictionary = data.stats
	var level_cap := int(data.get("level_cap", 20))
	refs.hero_name.text = "%s · %s" % [hero.name, hero.job]
	var spec_label := String(data.get("spec_name", ""))
	refs.hero_role.text = "%s   /   %s" % [hero.role,
		"%s · Lv.%d/%d" % [spec_label if not spec_label.is_empty() else "未专精", member.level, level_cap] if owned else "尚未加入旅团"]
	refs.hero_portrait.text = hero.job
	refs.equipment.text = "装 备\n\n+%d\n\n查看 / 强化" % int(display_member.gear)
	for attribute in refs.stat_values:
		match attribute:
			"interval":
				refs.stat_values[attribute].text = "%.2f 秒" % stats[attribute]
			"range":
				# 近战射程只有 0.15 格，直接显示一位小数会变成"0.1 格"，读起来像没有射程。
				var reach := float(stats[attribute])
				refs.stat_values[attribute].text = "近战" if reach < 0.3 else "%.1f 格" % reach
			_:
				refs.stat_values[attribute].text = str(int(stats[attribute]))
	refs.member_status.text = "已编队 · %d 号位" % (presentation.party.find(selected_hero) + 1) if presentation.party.has(selected_hero) else ("已招募 · 待命" if owned else "尚未招募")
	refs.hero_skill.text = "%s\n%s" % [hero.skill, hero.detail]
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = "升级 · %d 金币" % available.cost if owned else "招募 · %d 金币" % available.cost
	if owned and data.level_at_limit:
		refs.upgrade.text = "已达上限 Lv.%d" % level_cap
	refs.upgrade_preview.text = _growth_preview(data.level_growth) if owned and not data.level_at_limit else (
		"已练到当前等级上限。" if owned else "招募后可上阵。新成员初始为 Lv.1。")
	_bind_availability(refs.upgrade, refs.hero_reason, available)
	_refresh_advance(data, owned)
	refs.party.text = "撤下成员" if presentation.party.has(selected_hero) else "安排上阵"
	var party_state: Dictionary = data.actions.party
	refs.party.disabled = not party_state.ok
	refs.party.tooltip_text = party_state.reason if not party_state.ok else "修改成员配置，不会启动远征。"
	if not party_state.ok and owned:
		refs.hero_reason.text += ("\n" if not refs.hero_reason.text.is_empty() else "") + str(party_state.reason)
	refs.forge_title.text = "%s的装备  +%d" % [hero.name, display_member.gear]
	refs.forge_stats.text = "当前总属性\n生命 %d   攻击 %d   护甲 %d" % [stats.hp, stats.atk, stats.def]
	refs.forge_preview.text = _gear_preview(data) if not data.gear_at_limit else "已达到最高强化等级。"
	refs.forge.text = "强化 · %d 木材" % data.actions.forge.cost if not data.gear_at_limit else "已达最高强化等级"
	_bind_availability(refs.forge, refs.forge_reason, data.actions.forge)

func _growth_preview(growth: Dictionary) -> String:
	return "下一级提升\n生命 +%s   攻击 +%s   护甲 +%s" % [
		_delta(growth.hp), _delta(growth.atk), _delta(growth.def)]


## 增量不足 1 点时显示一位小数，避免低攻击角色出现"攻击 +0"。
func _delta(value: float) -> String:
	if value > 0.0 and value < 1.0:
		return "%.1f" % value
	if value < 0.0 and value > -1.0:
		return "-%.1f" % absf(value)
	return str(int(round(value)))


func _gear_preview(data: Dictionary) -> String:
	var growth: Dictionary = data.gear_growth
	var speed := float(data.get("gear_interval_growth", 0.0))
	if speed > 0.001:
		return "下一级强化\n生命 +%s   攻击 +%s\n护甲 +%s   间隔 -%.2f 秒" % [
			_delta(growth.hp), _delta(growth.atk), _delta(growth.def), speed]
	return "下一级强化\n生命 +%s   攻击 +%s\n护甲 +%s" % [
		_delta(growth.hp), _delta(growth.atk), _delta(growth.def)]


func _bind_availability(button: Button, reason: Label, result: Dictionary) -> void:
	button.disabled = not result.ok
	button.tooltip_text = str(result.reason)
	reason.text = str(result.reason)

func _upgrade_selected() -> void:
	_perform("upgrade" if presentation.members[selected_hero].owned else "recruit")


## 突破 / 专精 / 觉醒共用两个按钮位：同一时刻最多显示两个，
## 具体动作与目标写在 meta 里，避免为三种流程各建一套按钮。
func _refresh_advance(data: Dictionary, owned: bool) -> void:
	for button in [refs.advance, refs.advance2]:
		button.visible = false
		button.disabled = false
		button.tooltip_text = ""
		button.set_meta("action", "")
		button.set_meta("target", "")
	if not owned:
		return
	var broken := bool(data.get("broken", false))
	var spec := String(data.get("spec", ""))
	if not broken:
		var act: Dictionary = data.actions.breakthrough
		refs.advance.visible = true
		refs.advance.text = "突破 · %d 秘银" % int(act.cost)
		refs.advance.disabled = not bool(act.ok)
		refs.advance.tooltip_text = String(act.reason)
		refs.advance.set_meta("action", "breakthrough")
		refs.advance.set_meta("target", selected_hero)
		return
	if spec.is_empty():
		var choices: Array = data.spec_choices
		for i in range(mini(2, choices.size())):
			var button: Button = refs.advance if i == 0 else refs.advance2
			var choice: Dictionary = choices[i]
			button.visible = true
			button.text = "专精 · %s\n%s" % [choice.name, choice.desc]
			button.disabled = not bool(choice.ready)
			button.tooltip_text = "" if bool(choice.ready) else "需要先完成突破"
			button.set_meta("action", "spec")
			button.set_meta("target", "%s@%s" % [selected_hero, choice.id])
		return
	if not bool(data.get("awakened", false)):
		var awake: Dictionary = data.actions.awaken
		refs.advance.visible = true
		refs.advance.text = "觉醒 · %d 秘银" % int(awake.cost)
		refs.advance.disabled = not bool(awake.ok)
		refs.advance.tooltip_text = String(awake.reason)
		refs.advance.set_meta("action", "awaken")
		refs.advance.set_meta("target", selected_hero)


func _advance_selected() -> void:
	action_requested.emit(String(refs.advance.get_meta("action", "")), String(refs.advance.get_meta("target", "")))


func _advance_selected_alt() -> void:
	action_requested.emit(String(refs.advance2.get_meta("action", "")), String(refs.advance2.get_meta("target", "")))

func _perform(action: String) -> void:
	action_requested.emit(action, selected_hero)

func _request_party() -> void:
	action_requested.emit("party", selected_hero)

func show_modal(title: String, body: String, accept := "知道了", callback := Callable(), cancel := false) -> void:
	refs.modal_scroll.scroll_vertical = 0
	refs.modal_title.text = title
	refs.modal_body.text = body
	refs.modal_ok.text = accept
	refs.modal_cancel.text = "取消"
	refs.modal_cancel.visible = cancel
	modal_action = callback
	modal.visible = true
	dialog_window.title = title
	refs.dock_blocker.show()
	refs.management_blocker.show()
	window_mode.open_dialog(get_window(), management_window, dialog_window)
	for button in find_children("*", "BaseButton", true, false):
		if not modal.is_ancestor_of(button) and not button.has_meta("previous_focus_mode"):
			button.set_meta("previous_focus_mode", button.focus_mode)
			button.focus_mode = Control.FOCUS_NONE
	for input in [refs.search, refs.room_address]:
		input.focus_mode = Control.FOCUS_NONE
	if cancel:
		refs.modal_cancel.grab_focus()
	else:
		refs.modal_ok.grab_focus()

func _close_modal() -> void:
	modal.visible = false
	dialog_window.hide()
	refs.dock_blocker.hide()
	refs.management_blocker.hide()
	modal_action = Callable()
	for button in find_children("*", "BaseButton", true, false):
		if button.has_meta("previous_focus_mode"):
			button.focus_mode = button.get_meta("previous_focus_mode")
			button.remove_meta("previous_focus_mode")
	refs.search.focus_mode = Control.FOCUS_ALL
	refs.room_address.focus_mode = Control.FOCUS_ALL
	if management_window.visible:
		management_window.call_deferred("grab_focus")
		refs.management_surface.grab_focus()
	else:
		get_window().call_deferred("grab_focus")
		_focus_dock()

func _accept_modal() -> void:
	var callback := modal_action
	_close_modal()
	if callback.is_valid():
		callback.call()

func _show_menu() -> void:
	var open_settings := func():
		_navigate("settings")
	show_modal("旅团菜单", "管理窗口和进度请前往设置。\n\n返回界面不会开始远征。", "前往设置", open_settings, true)
	refs.modal_cancel.text = "继续游戏"

func _show_help() -> void:
	show_modal("旅团操作指南", "远征：选择关卡、选择队伍，再主动开始。\n当前仅提供准备框架，远征功能暂未开放。\n旅团：查看技能、升级、招募与成员配置。\n工坊：选择成员，预览并强化装备。\n营地：查看产出、扩建与离线收益记录。\n\n金币用于升级和招募，木材用于装备强化。\n秘银只来自星台（12 小时 1 枚），用于突破与觉醒。\n护甲每点折算 +1% 有效生命。\n打开游戏、调整成员或切页都不会开始战斗。\n\n1—6 切换页面；Esc 关闭／返回。")

func show_offline() -> void:
	if int(offline_reward.get("seconds", 0)) < 5:
		show_modal("本次离线收益", "本次启动没有可结算的离线营地产出。\n正常关闭后再回来，即可查看新的收益记录。")
	else:
		show_modal("欢迎回来，收益已到账", "有效离线时长：%d 分 %d 秒\n金币 +%d    木材 +%d    秘银 +%d\n\n最多结算 8 小时，仅包括营地产出。\n这些资源已加入余额，查看记录不会重复领取。" % [int(offline_reward.seconds) / 60, int(offline_reward.seconds) % 60, offline_reward.gold, offline_reward.wood, int(offline_reward.get("metals", 0))])

func _confirm_new_game() -> void:
	show_modal("开始新的旅团？", "当前角色、资源和地区进度将被替换。\n开始前会保留一份不会被自动存档覆盖的备份。\n\n此操作不会重置窗口与显示设置。", "备份并重新开始", func(): new_game_requested.emit(), true)

func reset_session() -> void:
	expedition.reset_preparation()
	floating_status.clear_activity()
	offline_reward = {}
	selected_hero = str(presentation.catalog[0].id) if not presentation.catalog.is_empty() else ""
	events.clear()
	refs.search.text = ""
	roster_filter = 0
	refs.filter.select(0)
	_navigate("expedition")

func tick_display(delta: float) -> void:
	window_mode.tick(delta)

func show_message(value: String) -> void:
	events.append(value)
	if events.size() > 40:
		events.pop_front()
	refs.history.text = "\n".join(events)
	camp_dock.show_message(value)

func set_save_status(text: String, failed: bool) -> void:
	save_status = text
	refs.save_status.text = save_status + "  ·  " + version_label
	refs.save_status.add_theme_color_override("font_color", UI.ORANGE if failed else UI.MUTED)
	camp_dock.set_save_failed(failed)
	_refresh_save_status()

func _refresh_save_status() -> void:
	refs.settings_save.text = save_status + "。游戏每 10 秒及正常关闭时保存。\n新旅团会替换当前进度，开始前会保留一份独立备份。"


func _show_achievements() -> void:
	var data: Dictionary = presentation.get("achievements", {})
	var rows: Array = data.get("rows", [])
	var lines: Array[String] = []
	for row in rows:
		var mark := "v" if bool(row.done) else "·"
		lines.append("%s  %s  —  %s（%d/%d）" % [mark, row.name, row.desc, int(row.progress), int(row.goal)])
	var done_count := int(data.get("unlocked", 0))
	var total := int(data.get("total", rows.size()))
	show_modal("成就  %d / %d" % [done_count, total],
		"成就只记录旅程，不影响战力或数值。\n\n" + "\n".join(lines))

func apply_preferences(values: Dictionary) -> void:
	var pinned: Variant = values.get("pinned", false)
	var motion: Variant = values.get("reduce_motion", false)
	refs.pinned.set_pressed_no_signal(pinned if pinned is bool else false)
	refs.motion.set_pressed_no_signal(motion if motion is bool else false)
	window_mode.set_pinned(management_window, refs.pinned.button_pressed)
	var scale: Variant = values.get("ui_scale", 0.0)
	var index := SCALE_OPTIONS.find(float(scale)) if scale is float or scale is int else 0
	refs.ui_scale.select(maxi(index, 0))
	window_mode.set_scale(SCALE_OPTIONS[maxi(index, 0)])
	var dock_preferences: Variant = values.get("dock", {})
	if dock_preferences is Dictionary:
		window_mode.restore_dock_preferences(dock_preferences)
	_sync_dock_mode()

func _save_settings() -> void:
	preferences_changed.emit(get_preferences())

func get_preferences() -> Dictionary:
	return {"pinned": refs.pinned.button_pressed, "reduce_motion": refs.motion.button_pressed,
		"ui_scale": window_mode.ui_scale, "dock": window_mode.export_dock_preferences()}

func _adapt_layout() -> void:
	if not refs.has("roster_details"):
		return
	camp_dock.arrange()
	call_deferred("_sync_window_shape")
	var manager_size := management_window.content_scale_size
	for tab in refs.local_tabs.get_children():
		if tab is Button:
			tab.custom_minimum_size.y = 40 if manager_size.y < 400 else 52
	var narrow := manager_size.x < 1060
	refs.roster_details.vertical = narrow
	refs.roster_grid.columns = 3 if narrow else 4
	refs.roster_listing.custom_minimum_size.x = 228 if narrow else 298
	refs.portrait_panel.custom_minimum_size.y = 100 if manager_size.y < 500 or narrow else 148
	refs.roster_body.custom_minimum_size.y = 350 if manager_size.y < 500 else 430

func _input(event: InputEvent) -> void:
	_handle_input(event, get_viewport())

func _handle_input(event: InputEvent, viewport: Viewport) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if modal.visible:
			_close_modal()
		elif management_window.visible:
			_return_to_camp()
		else:
			_show_menu()
		viewport.set_input_as_handled()
		return
	if modal.visible or viewport.gui_get_focus_owner() is LineEdit:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_navigate(PAGE_NAMES.keys()[event.keycode - KEY_1])
		viewport.set_input_as_handled()

func _request_quit() -> void:
	if modal != null and modal.visible:
		dialog_window.grab_focus()
		return
	quit_requested.emit()

func _number(value: int) -> String:
	if value >= 1000000:
		return "%.1fM" % (value / 1000000.0)
	if value >= 10000:
		return "%.1fk" % (value / 1000.0)
	return str(value)

func has_active_dialog() -> bool:
	return modal != null and modal.visible

func focus_dialog() -> void:
	dialog_window.grab_focus()
