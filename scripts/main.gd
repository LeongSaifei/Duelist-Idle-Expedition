extends Control
## Presentation shell. Gameplay commands pass through GameActions.
const Data = preload("res://scripts/game_data.gd")
const Model = preload("res://scripts/game_model.gd")
const SaveStore = preload("res://scripts/save_store.gd")
const ExpeditionPage = preload("res://scripts/ui/expedition_page.gd")
const UI = preload("res://scripts/ui/ui_theme.gd")
const Actions = preload("res://scripts/ui/game_actions.gd")
const WindowMode = preload("res://scripts/ui/window_mode.gd")
const InputSurface = preload("res://scripts/ui/input_surface.gd")
const FloatingStatus = preload("res://scripts/ui/floating_status.gd")
const SmokeTest = preload("res://tests/ui_smoke.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "旅团", "forge": "工坊", "camp": "营地", "pvp": "对战", "settings": "设置"}
const SCALE_OPTIONS := [0.0, 1.0, 1.25, 1.5, 2.0]

var model := Model.new()
var saves := SaveStore.new()
var actions := Actions.new(model)
var window_mode := WindowMode.new()
var floating_status := FloatingStatus.new()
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
var selected_hero := "knight"
var roster_filter := 0
var save_clock := 0.0
var smoke := false
var modal: Control
var modal_action: Callable
var settings_path := "user://interface_settings.cfg"
var offline_reward := {}
var save_status := "每 10 秒自动保存"
var version_label := "v" + str(ProjectSettings.get_setting("application/config/version", "0.1"))

func _ready() -> void:
	Engine.max_fps = 60
	smoke = OS.get_cmdline_user_args().has("--smoke-test")
	if smoke:
		saves = SaveStore.new("user://ui_smoke_%d.json" % Time.get_ticks_usec())
		settings_path = "user://ui_smoke_settings.cfg"
	else:
		var restored := saves.read()
		if not restored.is_empty():
			model.state = restored
			offline_reward = model.apply_offline(int(Time.get_unix_time_from_system()))
	theme = UI.create()
	_build_ui()
	window_mode.layout_changed.connect(_adapt_layout)
	window_mode.configure(get_window(), management_window, dialog_window)
	model.changed.connect(_refresh)
	model.message.connect(_message)
	_load_settings()
	_sync_dock_mode()
	window_mode.preferences_changed.connect(_save_settings)
	_refresh()
	_return_to_camp()
	get_tree().auto_accept_quit = false
	_message("点击营地设施进行管理；从远征入口准备出发。")
	if not saves.warning.is_empty():
		_message(saves.warning)
	elif int(offline_reward.get("seconds", 0)) >= 60:
		_show_offline()
	if smoke:
		call_deferred("_run_smoke")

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
	var background := ColorRect.new()
	background.color = UI.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_build_camp_dock()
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
	refs.resize_window = _button("↘", func(): pass)
	refs.resize_window.tooltip_text = "调整大小"
	refs.resize_window.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	refs.resize_window.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			window_mode.resize(management_window))
	titlebar.add_child(refs.resize_window)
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
	var dock := VBoxContainer.new()
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.offset_top = 8
	dock.offset_bottom = -8
	dock.offset_left = 16
	dock.offset_right = -16
	dock.add_theme_constant_override("separation", 4)
	add_child(dock)
	refs.dock = dock
	# Three equal regions keep the mode switch at the true screen centre.
	var strip := HBoxContainer.new()
	dock.add_child(strip)
	var status := HBoxContainer.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(status)
	refs.camp_badge = _label("营地休整", 13, UI.GREEN)
	refs.camp_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(refs.camp_badge)
	var modes := HBoxContainer.new()
	modes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(modes)
	refs.home = _button("营 地  /  CAMP", _return_to_camp)
	refs.home.toggle_mode = true
	modes.add_child(refs.home)
	nav.expedition = _button("远 征  /  EXPEDITION", _navigate.bind("expedition"))
	nav.expedition.toggle_mode = true
	modes.add_child(nav.expedition)
	var resources := HBoxContainer.new()
	resources.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resources.alignment = BoxContainer.ALIGNMENT_END
	strip.add_child(resources)
	for currency in ["gold", "wood"]:
		refs[currency] = _label("", 14, UI.ORANGE if currency == "gold" else UI.GREEN)
		resources.add_child(refs[currency])
	var ground := _panel(dock, "d5e1c8", 10)
	ground.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var facilities := HBoxContainer.new()
	refs.facilities = facilities
	facilities.add_theme_constant_override("separation", 14)
	ground.add_child(facilities)
	var home_status := VBoxContainer.new()
	refs.home_status = home_status
	home_status.custom_minimum_size.x = 100
	facilities.add_child(home_status)
	home_status.add_child(_label("旅团营地", 15, UI.GREEN))
	refs.dock_party = _label("", 12, UI.MUTED)
	home_status.add_child(refs.dock_party)
	var entries := {"roster": ["居 所", "成员 · 招募 · 编队"], "forge": ["工 坊", "装备 · 强化"], "camp": ["营 火", "产出 · 营地扩建"], "pvp": ["竞 技 场", "双人对战 · 未开放"]}
	for key in entries:
		var button := _button("%s\n%s" % entries[key], _navigate.bind(key))
		button.custom_minimum_size = Vector2(150, 92)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.set_meta("full_text", button.text)
		button.set_meta("short_text", entries[key][0])
		button.tooltip_text = "打开%s · 快捷键 %d" % [entries[key][0], PAGE_NAMES.keys().find(key) + 1]
		nav[key] = button
		facilities.add_child(button)
	var utilities := VBoxContainer.new()
	utilities.add_theme_constant_override("separation", 4)
	facilities.add_child(utilities)
	var window_tools := HBoxContainer.new()
	window_tools.add_theme_constant_override("separation", 4)
	utilities.add_child(window_tools)
	refs.dock_drag = UI.utility_button("move")
	_make_dock_drag_handle(refs.dock_drag)
	window_tools.add_child(refs.dock_drag)
	refs.compact_dock = UI.utility_button("compact")
	refs.compact_dock.tooltip_text = "悬浮窗"
	refs.compact_dock.pressed.connect(_set_compact.bind(true))
	window_tools.add_child(refs.compact_dock)
	nav.settings = UI.utility_button("settings")
	nav.settings.tooltip_text = "设置"
	nav.settings.pressed.connect(_navigate.bind("settings"))
	nav.settings.toggle_mode = true
	window_tools.add_child(nav.settings)
	var session_tools := HBoxContainer.new()
	session_tools.add_theme_constant_override("separation", 4)
	utilities.add_child(session_tools)
	refs.save = UI.utility_button("save")
	refs.save.tooltip_text = "保存"
	refs.save.pressed.connect(func(): _save(true))
	session_tools.add_child(refs.save)
	refs.quit = UI.utility_button("exit", "退出")
	refs.quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refs.quit.pressed.connect(_request_quit)
	session_tools.add_child(refs.quit)
	var footer := HBoxContainer.new()
	refs.footer = footer
	dock.add_child(footer)
	refs.toast = _label("", 12, UI.MUTED)
	refs.toast.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refs.toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(refs.toast)
	refs.save_status = _label(save_status + "  ·  " + version_label, 11, UI.MUTED)
	footer.add_child(refs.save_status)

func _return_to_camp() -> void:
	if modal != null and modal.visible:
		dialog_window.grab_focus()
		return
	management_window.hide()
	Engine.max_fps = 30
	refs.home.set_pressed_no_signal(true)
	for button in nav.values():
		button.set_pressed_no_signal(false)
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
	if enabled:
		_return_to_camp()
	refs.dock.visible = not enabled
	floating_status.visible = enabled
	window_mode.set_compact(enabled)
	_update_floating()
	_focus_dock()

func _sync_dock_mode() -> void:
	refs.dock.visible = not window_mode.compact
	floating_status.visible = window_mode.compact

func _focus_dock() -> void:
	if window_mode.compact:
		floating_status.expand_button.grab_focus()
	else:
		refs.home.grab_focus()

func _update_floating() -> void:
	var level := int(model.state.camp)
	floating_status.set_camp_status(
		"编队 %d/4 · 每轮产出 %d 金币 / %d 木材" % [model.state.party.size(), level * 3, level],
		"金币 %s · 木材 %s" % [_number(int(model.state.gold)), _number(int(model.state.wood))],
		model.camp_clock / 5.0, "下次产出 %.1f 秒" % maxf(0.0, 5.0 - model.camp_clock))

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
	for hero in Data.HEROES:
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
	var stats := _panel(details, "e8eadc", 12)
	stats.get_parent().custom_minimum_size.x = 220
	stats.add_child(_label("属 性 数 值", 15))
	stats.add_child(HSeparator.new())
	refs.stat_values = {}
	for attribute in {"hp": "生命", "atk": "攻击", "def": "防御", "interval": "行动间隔"}:
		var stat_row := HBoxContainer.new()
		stat_row.custom_minimum_size.y = 34
		stats.add_child(stat_row)
		stat_row.add_child(_label({"hp": "生命", "atk": "攻击", "def": "防御", "interval": "行动间隔"}[attribute], 14, UI.MUTED))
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
	for hero in Data.HEROES:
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
	offline.add_child(_button("查看本次离线收益", _show_offline))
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
	display.add_child(_paragraph("自动适配屏幕与系统缩放。空间不足时改用紧凑排版；拖动标题栏 ↘ 可调整面板大小。"))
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
	row.add_child(_button("立即保存", func(): _save(true), true))
	row.add_child(_button("开始新旅团…", _confirm_new_game))
	row.add_child(_button("保存并退出游戏", _request_quit))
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
	if not refs.has("gold"):
		return
	refs.gold.text = "金币  %s" % _number(int(model.state.gold))
	refs.wood.text = "木材  %s" % _number(int(model.state.wood))
	refs.window_level.text = "营地 Lv.%d" % int(model.state.camp)
	refs.dock_party.text = "成员 %d · 编队 %d/4" % [model.state.roster.size(), model.state.party.size()]
	refs.camp_badge.text = "营地 Lv.%d · 休整中" % int(model.state.camp)
	_update_floating()
	_refresh_roster()
	_refresh_details()
	var camp_level := int(model.state.camp)
	refs.camp_title.text = "旅团营地  Lv.%d" % camp_level
	refs.camp_income.text = "每 5 秒自动到账\n金币 +%d    木材 +%d\n\n扩建后每轮增加 3 金币和 1 木材。" % [camp_level * 3, camp_level]
	refs.camp_upgrade.text = "扩建 · %d 金币 + %d 木材" % [camp_level * 120, camp_level * 20] if camp_level < Data.MAX_CAMP else "营地已满级"
	_bind_availability(refs.camp_upgrade, refs.camp_reason, "camp")
	var names: Array[String] = []
	for id in model.state.party:
		names.append(str(Data.hero(id).name) + " · " + str(Data.hero(id).job))
	refs.pvp_party.text = "出战 %d / 4 人\n%s" % [model.state.party.size(), "  /  ".join(names)]
	refs.settings_save.text = save_status + "。游戏每 10 秒及正常关闭时保存。\n新旅团会替换当前进度，开始前会保留一份独立备份。"

func _refresh_roster() -> void:
	if not refs.has("search"):
		return
	var count := 0
	var query: String = refs.search.text.strip_edges().to_lower()
	for hero in Data.HEROES:
		var member: Dictionary = model.member_by_id(hero.id)
		var owned := not member.is_empty()
		var deployed: bool = model.state.party.has(hero.id)
		var button: Button = roster_cards[hero.id]
		var status := "已编队 · %d 号位" % (model.state.party.find(hero.id) + 1) if deployed else ("已招募 · 待命" if owned else "待招募")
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
	refs.roster_count.text = "%d / %d" % [count, Data.HEROES.size()]
	refs.members_tab.set_pressed_no_signal(roster_filter == 0 or roster_filter == 1)
	refs.party_tab.set_pressed_no_signal(roster_filter == 2)
	refs.recruit_tab.set_pressed_no_signal(roster_filter == 3)

func _refresh_details() -> void:
	var hero := Data.hero(selected_hero)
	var member: Dictionary = model.member_by_id(selected_hero)
	var owned := not member.is_empty()
	var display_member: Dictionary = member if owned else {"id": selected_hero, "level": 1, "gear": 0}
	var stats := Data.stats(display_member)
	refs.hero_name.text = "%s · %s" % [hero.name, hero.job]
	refs.hero_role.text = "%s   /   %s" % [hero.role, "Lv.%d" % member.level if owned else "尚未加入旅团"]
	refs.hero_portrait.text = hero.job
	refs.equipment.text = "装 备\n\n+%d\n\n查看 / 强化" % int(display_member.gear)
	for attribute in refs.stat_values:
		refs.stat_values[attribute].text = "%.2f 秒" % stats[attribute] if attribute == "interval" else str(int(stats[attribute]))
	refs.member_status.text = "已编队 · %d 号位" % (model.state.party.find(selected_hero) + 1) if model.state.party.has(selected_hero) else ("已招募 · 待命" if owned else "尚未招募")
	refs.hero_skill.text = "%s\n%s" % [hero.skill, hero.detail]
	var action := "upgrade" if owned else "recruit"
	var available := actions.availability(action, selected_hero)
	refs.upgrade.text = "升级 · %d 金币" % available.cost if owned else "招募 · %d 金币" % available.cost
	if owned and int(member.level) >= Data.MAX_LEVEL:
		refs.upgrade.text = "已达最高等级"
	refs.upgrade_preview.text = _growth_preview(display_member, "level") if owned and int(member.level) < Data.MAX_LEVEL else ("角色已满级。" if owned else "招募后可上阵。新成员初始为 Lv.1。")
	_bind_availability(refs.upgrade, refs.hero_reason, action, selected_hero)
	refs.party.text = "撤下成员" if model.state.party.has(selected_hero) else "安排上阵"
	var party_state := actions.availability("party", selected_hero)
	refs.party.disabled = not party_state.ok
	refs.party.tooltip_text = party_state.reason if not party_state.ok else "修改成员配置，不会启动远征。"
	if not party_state.ok and owned:
		refs.hero_reason.text += ("\n" if not refs.hero_reason.text.is_empty() else "") + str(party_state.reason)
	refs.forge_title.text = "%s的装备  +%d" % [hero.name, display_member.gear]
	refs.forge_stats.text = "当前总属性\n生命 %d   攻击 %d   防御 %d" % [stats.hp, stats.atk, stats.def]
	refs.forge_preview.text = _growth_preview(display_member, "gear") if int(display_member.gear) < Data.MAX_GEAR else "已达到最高强化等级。"
	refs.forge.text = "强化 · %d 木材" % Data.forge_cost(display_member) if int(display_member.gear) < Data.MAX_GEAR else "已达最高强化等级"
	_bind_availability(refs.forge, refs.forge_reason, "forge", selected_hero)

func _growth_preview(member: Dictionary, field: String) -> String:
	var upgraded := member.duplicate(true)
	upgraded[field] += 1
	var before := Data.stats(member)
	var after := Data.stats(upgraded)
	return "下一级提升\n生命 +%d   攻击 +%d   防御 +%d" % [after.hp - before.hp, after.atk - before.atk, after.def - before.def]

func _bind_availability(button: Button, reason: Label, action: String, id := "") -> void:
	var result := actions.availability(action, id)
	button.disabled = not result.ok
	button.tooltip_text = str(result.reason)
	reason.text = str(result.reason)

func _upgrade_selected() -> void:
	_perform("recruit" if model.member_by_id(selected_hero).is_empty() else "upgrade")

func _perform(action: String) -> void:
	var result := actions.perform(action, selected_hero)
	if not result.ok:
		_message(result.reason)
	else:
		_save(false)
	_refresh()

func _request_party() -> void:
	var result := actions.availability("party", selected_hero)
	if not result.ok:
		_message(result.reason)
		return
	var id := selected_hero
	var confirm := func():
		var outcome := actions.perform("party", id)
		if not outcome.ok:
			_message(outcome.reason)
		else:
			_save(false)
	_show_modal("调整队伍配置？", "保存成员配置，不会开始远征。远征队伍需在准备流程中另行选择。", "确认调整", confirm, true)

func _show_modal(title: String, body: String, accept := "知道了", callback := Callable(), cancel := false) -> void:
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
	_show_modal("旅团菜单", "管理窗口和进度请前往设置。\n\n返回界面不会开始远征。", "前往设置", open_settings, true)
	refs.modal_cancel.text = "继续游戏"

func _show_help() -> void:
	_show_modal("旅团操作指南", "远征：选择关卡、选择队伍，再主动开始。\n当前仅提供准备框架，远征功能暂未开放。\n旅团：查看技能、升级、招募与成员配置。\n工坊：选择成员，预览并强化装备。\n营地：查看产出、扩建与离线收益记录。\n\n金币用于升级和招募，木材用于装备强化。\n打开游戏、调整成员或切页都不会开始战斗。\n\n1—6 切换页面；Esc 关闭／返回。")

func _show_offline() -> void:
	if int(offline_reward.get("seconds", 0)) < 5:
		_show_modal("本次离线收益", "本次启动没有可结算的离线营地产出。\n正常关闭后再回来，即可查看新的收益记录。")
	else:
		_show_modal("欢迎回来，收益已到账", "有效离线时长：%d 分 %d 秒\n金币 +%d    木材 +%d\n\n最多结算 8 小时，仅包括营地产出。\n这些资源已加入余额，查看记录不会重复领取。" % [int(offline_reward.seconds) / 60, int(offline_reward.seconds) % 60, offline_reward.gold, offline_reward.wood])

func _confirm_new_game() -> void:
	_show_modal("开始新的旅团？", "当前角色、资源和地区进度将被替换。\n开始前会保留一份不会被自动存档覆盖的备份。\n\n此操作不会重置窗口与显示设置。", "备份并重新开始", _new_game, true)

func _new_game() -> void:
	if not saves.writable:
		_message("当前存档受到版本保护，无法覆盖。")
		return
	var backup := SaveStore.new(saves.path + ".before-reset-%d-%d.json" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()])
	if backup.write(model.state) != OK:
		_message("备份失败，已取消重新开始。")
		return
	var initial := Data.starting_state()
	if saves.write(initial) != OK:
		_message("新存档写入失败，当前旅团保持不变。")
		return
	model.state = initial
	model.stop_battle()
	model.speed = 1
	model.camp_clock = 0.0
	expedition.reset_preparation()
	floating_status.clear_activity()
	offline_reward = {}
	selected_hero = "knight"
	events.clear()
	refs.search.text = ""
	roster_filter = 0
	refs.filter.select(0)
	_navigate("expedition")
	_message("新旅团已建立，等待远征准备。旧进度已独立备份。")

func _process(delta: float) -> void:
	window_mode.tick(delta)
	model.tick(delta)
	if window_mode.compact:
		_update_floating()
	save_clock += delta
	if save_clock >= 10.0:
		save_clock = 0.0
		_save(false)
	if refs.has("camp_progress") and active_page == "camp":
		refs.camp_progress.value = model.camp_clock / 5.0 * 100.0
		refs.camp_timer.text = "下一轮产出  %.1f 秒" % maxf(0, 5.0 - model.camp_clock)

func _message(value: String) -> void:
	events.append(value)
	if events.size() > 40:
		events.pop_front()
	refs.history.text = "\n".join(events)
	refs.toast.text = value

func _save(explicit: bool) -> bool:
	var result := saves.write(model.state)
	if result != OK:
		save_status = "保存失败 · 请检查磁盘或存档版本"
		if explicit:
			_message(saves.warning if not saves.writable else "保存失败，当前进度仍在内存中。错误码：%d" % result)
	else:
		save_status = "已保存 " + Time.get_time_string_from_system()
		if explicit:
			_message("旅团进度已保存。")
	refs.save_status.text = save_status + "  ·  " + version_label
	refs.save_status.add_theme_color_override("font_color", UI.MUTED if result == OK else UI.ORANGE)
	refs.settings_save.text = save_status + "。游戏每 10 秒及正常关闭时保存。\n新旅团会替换当前进度，开始前会保留一份独立备份。"
	return result == OK

func _load_settings() -> void:
	var config := ConfigFile.new()
	if smoke or config.load(settings_path) != OK:
		return
	var pinned: Variant = config.get_value("display", "pinned", false)
	var motion: Variant = config.get_value("display", "reduce_motion", false)
	refs.pinned.set_pressed_no_signal(pinned if pinned is bool else false)
	refs.motion.set_pressed_no_signal(motion if motion is bool else false)
	window_mode.set_pinned(management_window, refs.pinned.button_pressed)
	var scale: Variant = config.get_value("display", "ui_scale", 0.0)
	var index := SCALE_OPTIONS.find(float(scale)) if scale is float or scale is int else 0
	refs.ui_scale.select(maxi(index, 0))
	window_mode.set_scale(SCALE_OPTIONS[maxi(index, 0)])
	var dock_preferences: Variant = config.get_value("display", "dock", {})
	if dock_preferences is Dictionary:
		window_mode.restore_dock_preferences(dock_preferences)

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "pinned", refs.pinned.button_pressed)
	config.set_value("display", "reduce_motion", refs.motion.button_pressed)
	config.set_value("display", "ui_scale", window_mode.ui_scale)
	config.set_value("display", "dock", window_mode.export_dock_preferences())
	if config.save(settings_path) != OK:
		_message("显示设置保存失败，本次运行仍然有效。")

func _adapt_layout() -> void:
	if not refs.has("roster_details"):
		return
	var dock_size := get_window().content_scale_size
	var compact := dock_size.y < 200
	var narrow_dock := dock_size.x < 1000
	refs.facilities.add_theme_constant_override("separation", 8 if narrow_dock else 14)
	refs.home.text = "营 地" if narrow_dock else "营 地  /  CAMP"
	nav.expedition.text = "远 征" if narrow_dock else "远 征  /  EXPEDITION"
	for id in ["roster", "forge", "camp", "pvp"]:
		nav[id].custom_minimum_size = Vector2(88 if narrow_dock else 150, 64 if compact else 92)
		nav[id].text = nav[id].get_meta("short_text" if narrow_dock else "full_text")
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

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()

func _request_quit() -> void:
	if modal != null and modal.visible:
		dialog_window.grab_focus()
		return
	_save_settings()
	if _save(false):
		get_tree().quit()
	else:
		_show_modal("保存失败，仍要退出？", "最新进度尚未写入磁盘。取消后可以重试保存。", "仍然退出", func(): get_tree().quit(), true)

func _number(value: int) -> String:
	if value >= 1000000:
		return "%.1fM" % (value / 1000000.0)
	if value >= 10000:
		return "%.1fk" % (value / 1000.0)
	return str(value)

func _run_smoke() -> void:
	await SmokeTest.new().run(self)
