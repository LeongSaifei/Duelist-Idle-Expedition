extends Control
## View: display snapshots and emit user intentions; no gameplay or disk access.
const ExpeditionPage = preload("res://scripts/views/expedition_page.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const WindowMode = preload("res://scripts/views/window_mode.gd")
const InputSurface = preload("res://scripts/views/input_surface.gd")
const FloatingStatus = preload("res://scripts/views/floating_status.gd")
const CampDock = preload("res://scripts/views/camp_dock.gd")
const CharacterLibrary = preload("res://scripts/views/character_library.gd")
const CharacterCard = preload("res://scripts/views/character_card.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const EnemyGallery = preload("res://scripts/views/enemy_gallery.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "旅团", "forge": "工坊", "camp": "营地", "pvp": "对战", "settings": "设置"}
const SCALE_OPTIONS := WindowMode.SCALE_OPTIONS
signal action_requested(action: String, id: String)
signal save_requested
signal new_game_requested
signal restore_requested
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
var character_library := CharacterLibrary.new()
var visual_members: Dictionary = {}
var selected_visual := ""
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
## 由 controller 在挂载视图 / 重置 / 恢复之后写入：磁盘上到底有没有"重置前备份"。
## 视图不碰磁盘，所以这个状态只能由外面推进来。
var restore_available := false
var save_status := "每 10 秒自动保存"
var version_label := "v" + str(ProjectSettings.get_setting("application/config/version", "0.1"))

func render(snapshot: Dictionary) -> void:
	presentation = snapshot.duplicate(true)
	visual_members.clear()
	for hero in presentation.catalog:
		var visual_id := str(hero.get("visual_id", ""))
		if visual_id.begins_with("Humans/") and character_library.entries.has(visual_id):
			visual_members[visual_id] = str(hero.id)
	if selected_visual.is_empty() or not character_library.entries.has(selected_visual):
		selected_visual = _default_visual()
	if not presentation.members.has(selected_hero):
		selected_hero = str(presentation.catalog[0].id) if not presentation.catalog.is_empty() else ""
	_refresh()

## 默认选中的卡面：优先「已编队 → 已拥有 → 任何有绑定 → 第一张美术卡」。
## 之前直接取 Humans 目录第一张（刺客），而刺客在队伍里没有对应成员，
## 于是管理面板一打开就是全「—」的预览态——看着像功能坏了。
func _default_visual() -> String:
	var humans: Array = character_library.roles("Humans")
	var fallback := str(humans[0].id) if not humans.is_empty() else ""
	var best := ""
	for visual_id in visual_members:
		var member_id := str(visual_members[visual_id])
		var data: Dictionary = presentation.members.get(member_id, {})
		if not data.get("owned", false):
			continue
		if presentation.party.has(member_id):
			return str(visual_id)
		if best.is_empty():
			best = str(visual_id)
	if not best.is_empty():
		return best
	for visual_id in visual_members:
		return str(visual_id)
	return fallback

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
	panel.add_theme_stylebox_override("panel", UI.pixel_box(color, "9a8b76", padding))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func _title(parent: Node, _heading: String, subtitle: String) -> void:
	parent.add_child(_label(subtitle, 13, UI.MUTED))

func _section(parent: Node, caption: String) -> void:
	var heading := _label(caption, 13)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_stylebox_override("normal", UI.pixel_box("d7ccb2", "958370", 6))
	parent.add_child(heading)

func _icon(symbol: String, extent := 24) -> TextureRect:
	var node := TextureRect.new()
	node.texture = UI.icon(symbol)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = Vector2(extent, extent)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func _equipment_slots(parent: Node) -> void:
	var slots := VBoxContainer.new()
	slots.custom_minimum_size.x = 90
	parent.add_child(slots)
	for item in [["weapon", "武器"], ["armor", "护甲"], ["accessory", "饰品"]]:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", UI.pixel_box("e3dac5", "9a8b76", 6))
		slots.add_child(panel)
		var row := HBoxContainer.new()
		panel.add_child(row)
		row.add_child(_icon(item[0], 28))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		row.add_child(text)
		text.add_child(_label(item[1], 11, UI.MUTED))
		text.add_child(_label("—", 13, UI.MUTED))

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
	management_window.visibility_changed.connect(_sync_portrait_playback)
	management_window.close_requested.connect(_return_to_camp)
	add_child(management_window)
	var surface := InputSurface.new()
	surface.theme = theme
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	surface.focus_mode = Control.FOCUS_ALL
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.input_received.connect(_handle_input)
	management_window.add_child(surface)
	refs.management_surface = surface
	var window := PanelContainer.new()
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.pixel_box("e9dfc8", "75665c", 12)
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
	refs.window_title.add_theme_stylebox_override("normal", UI.pixel_box("d8c9a9", "96806a", 4))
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
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	interior.add_child(body)
	var tabs := VBoxContainer.new()
	refs.local_tabs = tabs
	tabs.position = Vector2(0, 60)
	tabs.size = Vector2(64, 280)
	surface.add_child(tabs)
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
	refs.forge_tab = _button("装 备", _navigate.bind("forge"))
	refs.forge_tab.toggle_mode = true
	tabs.add_child(refs.forge_tab)
	var symbols := ["member", "party", "recruit", "bag"]
	var icon_index := 0
	for child in tabs.get_children():
		if child is Button:
			child.custom_minimum_size = Vector2(64, 64)
			child.icon = UI.icon(symbols[icon_index])
			child.expand_icon = true
			child.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			child.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			child.add_theme_constant_override("icon_max_width", 28)
			child.add_theme_font_size_override("font_size", 12)
			icon_index += 1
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
	if active_page != "roster":
		_navigate("roster")
	_refresh_roster()

func _build_expedition(page: VBoxContainer) -> void:
	expedition = ExpeditionPage.new()
	page.add_child(expedition)
	expedition.codex_requested.connect(_show_codex.bind(true))
	expedition.set_maintenance(not bool(presentation.get("expedition_enabled", true)))
	refs.codex_page = VBoxContainer.new()
	refs.codex_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	refs.codex_page.visible = false
	page.add_child(refs.codex_page)
	var toolbar := HBoxContainer.new()
	refs.codex_page.add_child(toolbar)
	refs.codex_back = _button("返回地图", _show_codex.bind(false))
	toolbar.add_child(refs.codex_back)
	refs.enemy_gallery = EnemyGallery.new()
	refs.enemy_gallery.library = character_library
	refs.codex_page.add_child(refs.enemy_gallery)

func _show_codex(enabled: bool) -> void:
	expedition.visible = not enabled
	refs.codex_page.visible = enabled
	refs.window_title.text = "敌 人 图 鉴" if enabled else "远 征 地 图"
	window_mode.set_management_layout("panel" if enabled else "map")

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
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var body := HBoxContainer.new()
	refs.roster_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var listing := _panel(body, "e8e1cc", 8)
	refs.roster_listing = listing.get_parent()
	refs.roster_listing.size_flags_horizontal = Control.SIZE_FILL
	refs.roster_listing.custom_minimum_size.x = 308
	var toolbar := HBoxContainer.new()
	listing.add_child(toolbar)
	toolbar.add_child(_icon("recruit", 24))
	refs.filter = OptionButton.new()
	refs.filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in ["全部成员", "已招募", "已编队", "待招募"]:
		refs.filter.add_item(item)
	refs.filter.item_selected.connect(func(index): roster_filter = index; _refresh_roster())
	toolbar.add_child(refs.filter)
	refs.roster_count = _label("", 11, UI.MUTED)
	toolbar.add_child(refs.roster_count)
	refs.search = LineEdit.new()
	refs.search.placeholder_text = "搜索名称 / 类别"
	refs.search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refs.search.text_changed.connect(func(_text): _refresh_roster())
	listing.add_child(refs.search)
	var selection := _scroll(listing)
	refs.roster_empty = _paragraph("没有符合条件的成员。")
	selection.add_child(refs.roster_empty)
	var grid := GridContainer.new()
	refs.roster_grid = grid
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	selection.add_child(grid)
	for role in character_library.roles("Humans"):
		var visual_id := str(role.id)
		var button := CharacterCard.new()
		button.preview.set_visual(character_library, visual_id)
		button.pressed.connect(_select_visual.bind(visual_id))
		roster_cards[visual_id] = button
		grid.add_child(button)
	var details := BoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var details_scroll := ScrollContainer.new()
	details_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(details_scroll)
	details_scroll.add_child(details)
	refs.roster_details = details
	var detail := _panel(details, "f1ead7", 9)
	detail.get_parent().custom_minimum_size.x = 268
	detail.get_parent().size_flags_stretch_ratio = 1.2
	var identity := HBoxContainer.new()
	detail.add_child(identity)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 2)
	identity.add_child(names)
	refs.hero_name = _label("", 18)
	refs.hero_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(refs.hero_name)
	refs.hero_role = _label("", 12, UI.GREEN)
	refs.hero_role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(refs.hero_role)
	refs.member_status = _label("", 11, UI.MUTED)
	refs.member_status.add_theme_stylebox_override("normal", UI.pixel_box("e3dac5", "a3947d", 5))
	identity.add_child(refs.member_status)
	var display := HBoxContainer.new()
	detail.add_child(display)
	var portrait := _panel(display, "dce3cf", 6)
	refs.portrait_panel = portrait.get_parent()
	refs.portrait_panel.custom_minimum_size.y = 184
	refs.hero_portrait = PixelActor.new()
	refs.hero_portrait.custom_minimum_size.y = 128
	refs.hero_portrait.max_display_size = Vector2(160, 168)
	refs.hero_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.add_child(refs.hero_portrait)
	var equipment := VBoxContainer.new()
	display.add_child(equipment)
	_equipment_slots(equipment)
	refs.equipment = _button("装备", _navigate.bind("forge"))
	refs.equipment.icon = UI.icon("bag")
	equipment.add_child(refs.equipment)
	_section(detail, "固有技能")
	var skill := HBoxContainer.new()
	detail.add_child(skill)
	skill.add_child(_icon("skill", 32))
	refs.hero_skill = _paragraph("", UI.INK)
	refs.hero_skill.add_theme_font_size_override("font_size", 13)
	skill.add_child(refs.hero_skill)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	refs.hero_reason = _paragraph("", UI.ORANGE)
	refs.hero_reason.add_theme_font_size_override("font_size", 12)
	detail.add_child(refs.hero_reason)
	var actions := HBoxContainer.new()
	detail.add_child(actions)
	refs.party = _button("", _request_party)
	refs.party.icon = UI.icon("party")
	actions.add_child(refs.party)
	refs.upgrade = _button("", _upgrade_selected, true)
	refs.upgrade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(refs.upgrade)
	refs.advance = _button("", _advance_selected, true)
	refs.advance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(refs.advance)
	refs.advance2 = _button("", _advance_selected_alt)
	refs.advance2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(refs.advance2)
	var stats := _panel(details, "e8e1cc", 8)
	stats.get_parent().custom_minimum_size.x = 184
	_section(stats, "属性数值")
	refs.stat_values = {}
	for attribute in {"hp": "生命", "atk": "攻击", "def": "护甲", "interval": "攻击间隔", "range": "射程"}:
		var stat_row := HBoxContainer.new()
		stat_row.custom_minimum_size.y = 28
		stats.add_child(stat_row)
		stat_row.add_child(_label({"hp": "生命", "atk": "攻击", "def": "护甲", "interval": "攻击间隔", "range": "射程"}[attribute], 13, UI.MUTED))
		stat_row.add_child(_space())
		var value := _label("", 15)
		refs.stat_values[attribute] = value
		stat_row.add_child(value)
	_section(stats, "成长")
	refs.upgrade_preview = _paragraph("")
	refs.upgrade_preview.add_theme_font_size_override("font_size", 12)
	stats.add_child(refs.upgrade_preview)

func _build_forge(page: VBoxContainer) -> void:
	var content := _scroll(page)
	refs.forge_scroll = content.get_parent()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	refs.forge_body = row
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var members := _panel(row, "e8e1cc", 8)
	refs.forge_listing = members.get_parent()
	refs.forge_listing.custom_minimum_size.x = 308
	refs.forge_listing.size_flags_horizontal = Control.SIZE_FILL
	_section(members, "选择成员")
	var selection := _scroll(members)
	refs.forge_grid = GridContainer.new()
	refs.forge_grid.columns = 4
	refs.forge_grid.add_theme_constant_override("h_separation", 6)
	refs.forge_grid.add_theme_constant_override("v_separation", 6)
	selection.add_child(refs.forge_grid)
	for role in character_library.roles("Humans"):
		var visual_id := str(role.id)
		var button := CharacterCard.new()
		button.preview.set_visual(character_library, visual_id)
		button.pressed.connect(_select_visual.bind(visual_id))
		forge_cards[visual_id] = button
		refs.forge_grid.add_child(button)
	var details := BoxContainer.new()
	refs.forge_details = details
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var details_scroll := ScrollContainer.new()
	details_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(details_scroll)
	details_scroll.add_child(details)
	var detail := _panel(details, "f1ead7", 9)
	detail.get_parent().custom_minimum_size.x = 268
	detail.get_parent().size_flags_stretch_ratio = 1.2
	refs.forge_title = _label("", 18)
	refs.forge_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_child(refs.forge_title)
	refs.forge_role = _label("", 12, UI.GREEN)
	refs.forge_role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail.add_child(refs.forge_role)
	var display := HBoxContainer.new()
	detail.add_child(display)
	var portrait := _panel(display, "dce3cf", 6)
	portrait.get_parent().custom_minimum_size = Vector2(124, 184)
	refs.forge_portrait = PixelActor.new()
	refs.forge_portrait.max_display_size = Vector2(160, 168)
	refs.forge_portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.add_child(refs.forge_portrait)
	_equipment_slots(display)
	_section(detail, "装备属性")
	refs.forge_stats = _paragraph("")
	detail.add_child(refs.forge_stats)
	refs.forge_preview = _paragraph("")
	refs.forge_preview.add_theme_font_size_override("font_size", 12)
	detail.add_child(refs.forge_preview)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(spacer)
	refs.forge_reason = _paragraph("", UI.ORANGE)
	refs.forge_reason.add_theme_font_size_override("font_size", 12)
	detail.add_child(refs.forge_reason)
	var actions := HBoxContainer.new()
	detail.add_child(actions)
	refs.forge_back = _button("返回", func(): _navigate("roster"))
	actions.add_child(refs.forge_back)
	refs.forge = _button("", _forge_selected, true)
	refs.forge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(refs.forge)
	var inventory := _panel(details, "e8e1cc", 8)
	inventory.get_parent().custom_minimum_size.x = 184
	_section(inventory, "材料")
	# 强化吃的是"该角色自己那条材料线"，所以这里必须把每条线的持有量都摆出来，
	# 不然玩家点强化只会看到"还差 30 铁锭"，却不知道铁锭从哪来。
	refs.forge_materials = VBoxContainer.new()
	refs.forge_materials.add_theme_constant_override("separation", 2)
	inventory.add_child(refs.forge_materials)

func _build_camp(page: VBoxContainer) -> void:
	var content := _scroll(page)
	var row := HBoxContainer.new()
	content.add_child(row)
	var camp := _panel(row, "edf5e9")
	refs.camp_title = _label("", 25, UI.GREEN)
	camp.add_child(refs.camp_title)
	refs.camp_income = _paragraph("")
	camp.add_child(refs.camp_income)
	refs.camp_caps = _paragraph("")
	camp.add_child(refs.camp_caps)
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
	scale_row.add_child(_label("营地大小"))
	refs.ui_scale = OptionButton.new()
	for option in ["100%（铺满屏幕）", "85%", "70%", "50%"]:
		refs.ui_scale.add_item(option)
	refs.ui_scale.item_selected.connect(func(index): window_mode.set_scale(SCALE_OPTIONS[index]); _save_settings())
	scale_row.add_child(refs.ui_scale)
	refs.reset_windows = _button("恢复窗口布局", func(): window_mode.reset_layout())
	scale_row.add_child(refs.reset_windows)
	refs.pinned = CheckButton.new()
	refs.pinned.text = "管理窗口保持置顶（营地条／悬浮窗始终置顶）"
	refs.pinned.toggled.connect(func(enabled): window_mode.set_pinned(management_window, enabled); _save_settings())
	display.add_child(refs.pinned)
	refs.motion = CheckButton.new()
	refs.motion.text = "减少动态效果"
	refs.motion.toggled.connect(func(_reduced): _sync_portrait_playback(); _save_settings())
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
	row.add_child(_button("开始新旅团…", _confirm_reset))
	row.add_child(_button("保存并退出游戏", _request_quit))
	var dev := _panel(content, "fbeeee")
	dev.add_child(_label("开发测试", 18))
	dev.add_child(_paragraph("重置进度 = 把当前旅团连同存档一起换回开局状态。\n重置前会先写一份独立备份（不会被自动存档覆盖），随时可以用下面的按钮取回——测试阶段可以放心点。"))
	refs.reset_progress = _button("重置进度（测试）…", _confirm_reset)
	dev.add_child(refs.reset_progress)
	refs.restore_progress = _button("恢复重置前的进度…", _confirm_restore)
	dev.add_child(refs.restore_progress)
	refs.restore_progress = _button("恢复重置前的进度…", _confirm_restore)
	dev.add_child(refs.restore_progress)
	refs.restore_hint = _paragraph("", UI.ORANGE)
	dev.add_child(refs.restore_hint)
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
	refs.local_tabs.visible = key in ["roster", "forge"]
	refs.forge_tab.set_pressed_no_signal(key == "forge")
	refs.window_title.text = {"roster": "居 所", "forge": "装 备 工 坊", "camp": "营 地 管 理", "expedition": "远 征 地 图", "pvp": "竞 技 场", "settings": "设 置"}[key]
	if key == "expedition":
		_show_codex(false)
	window_mode.set_management_layout("map" if key == "expedition" else "panel")
	management_window.title = "远征旅团 · " + PAGE_NAMES[key]
	refs.home.set_pressed_no_signal(key != "expedition")
	for id in pages:
		pages[id].visible = id == key
		nav[id].set_pressed_no_signal(id == key)
	_refresh()
	_adapt_layout()
	window_mode.open_management(get_window(), management_window)
	Engine.max_fps = 60
	refs.management_surface.grab_focus()

func _select_hero(id: String) -> void:
	selected_hero = id
	for visual_id in visual_members:
		if visual_members[visual_id] == id:
			selected_visual = visual_id
	_refresh()

func _select_visual(id: String) -> void:
	selected_visual = id
	if visual_members.has(id):
		selected_hero = str(visual_members[id])
	_refresh()

func _refresh() -> void:
	if presentation.is_empty() or not refs.has("gold"):
		return
	camp_dock.queue_redraw()
	refs.gold.text = _number(presentation.gold)
	refs.wood.text = _number(presentation.wood)
	refs.iron.text = _number(int(presentation.get("iron", 0)))
	refs.metals.text = _number(int(presentation.get("metals", 0)))
	refs.iron_icon.tooltip_text = "铁锭 %s · 守卫强化与营火扩建（每 15 秒 +%d）" % [
		_number(int(presentation.get("iron", 0))), _iron_income()]
	refs.metal_icon.tooltip_text = "秘银 %d/%d · 突破与觉醒，12 小时凝出 1 枚" % [
		int(presentation.get("metals", 0)), int(presentation.get("metal_cap", 3))]
	refs.window_level.text = "营地 Lv.%d" % presentation.camp.level
	refs.dock_party.text = "成员 %d · 编队 %d/%d" % [presentation.roster_count, presentation.party.size(), presentation.party_limit]
	refs.camp_badge.text = "营地 Lv.%d · 休整中" % presentation.camp.level
	_update_floating()
	expedition.set_maintenance(not bool(presentation.get("expedition_enabled", true)))
	_refresh_roster()
	_refresh_details()
	_refresh_forge()
	var camp: Dictionary = presentation.camp
	refs.camp_title.text = "旅团营地  Lv.%d" % camp.level
	var lines: Array[String] = []
	for row in presentation.get("material_rows", []):
		lines.append("%s %s（每 15 秒 +%d）" % [row.name, _number(int(row.amount)), int(row.income)])
	refs.camp_income.text = "每 %s 秒自动到账\n金币 +%d    木材 +%d\n\n材料线：%s\n\n扩建后每 5 秒 +%d 金币 / +%d 木材。\n星台每 12 小时凝出 1 枚秘银（现有 %d/%d）。" % [
		str(camp.period), camp.gold_per_tick, camp.wood_per_tick,
		"，".join(lines) if not lines.is_empty() else "暂无",
		int(camp.get("next_gold_per_tick", camp.gold_per_tick)),
		int(camp.get("next_wood_per_tick", camp.wood_per_tick)),
		int(presentation.get("metals", 0)), int(presentation.get("metal_cap", 3))]
	refs.camp_caps.text = "容量随营火提升（没有上限，只有越来越贵的成本）\n等级上限 Lv.%d（扩建后 Lv.%d）\n派遣 %d/%d 人%s\n招募 %d/%d 人%s\n职业 %d/%d 种%s" % [
		int(presentation.level_cap), int(camp.get("next_level_cap", presentation.level_cap)),
		presentation.party.size(), int(presentation.party_limit), _next_hint(presentation.party_next_camp, "可多派 1 人"),
		int(presentation.roster_count), int(presentation.roster_limit), _next_hint(presentation.roster_next_camp, "可多招 1 人"),
		int(presentation.get("job_count", 0)), int(presentation.job_limit), _next_hint(presentation.job_next_camp, "可多 1 种职业")]
	refs.camp_upgrade.text = "扩建 · %d 金币 + %d 木材 + %d 铁锭" % [
		camp.upgrade.gold, camp.upgrade.wood, int(camp.upgrade.get("iron", 0))]
	_bind_availability(refs.camp_upgrade, refs.camp_reason, presentation.camp.action)
	var achieved: Dictionary = presentation.get("achievements", {})
	if refs.has("achievement_summary"):
		refs.achievement_summary.text = "已达成 %d / %d。\n成就只记录旅程，不改动任何属性。" % [
			int(achieved.get("unlocked", 0)), int(achieved.get("total", 0))]
	if refs.has("restore_progress"):
		refs.restore_progress.disabled = not restore_available
		refs.restore_hint.text = "最近一次重置前的备份：可恢复。" if restore_available else "还没有重置备份——先重置一次，这里才会亮。"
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
	for visual_id in roster_cards:
		var bound := visual_members.has(visual_id)
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var deployed: bool = owned and presentation.party.has(member_id)
		var button: Button = roster_cards[visual_id]
		var title: String = character_library.title(visual_id)
		var group: String = character_library.group_title(visual_id)
		button.caption.text = title
		# 已拥有的显示等级；绑定了但还没招募的留空；只挂了美术、还没接养成的标「预览」，
		# 免得玩家在「待招募」里以为自己能招到一个不存在的角色。
		if owned:
			button.status.text = "Lv.%d" % int(data.member.level)
		elif bound and not bool(data.get("unlocked", true)):
			button.status.text = "未解锁"
		elif bound:
			button.status.text = ""
		else:
			button.status.text = "预览"
		button.tooltip_text = title + " · " + group + "\n" + str(character_library.entries[visual_id].name)
		if not bound:
			button.tooltip_text += "\n（美术素材，尚未接入养成）"
		button.set_pressed_no_signal(selected_visual == visual_id)
		var matches: bool = query.is_empty() or (title + group + visual_id).to_lower().contains(query)
		button.visible = matches and _roster_visible(roster_filter, owned, deployed)
		if button.visible:
			count += 1
	refs.roster_empty.visible = count == 0
	refs.roster_empty.text = "暂无已编队成员。" if roster_filter == 2 else "没有符合条件的成员。"
	refs.roster_count.text = "%d / %d" % [count, roster_cards.size()]
	refs.members_tab.set_pressed_no_signal(active_page == "roster" and roster_filter in [0, 1])
	refs.party_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 2)
	refs.recruit_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 3)

## 筛选语义：0 全部 / 1 已招募 / 2 已编队 / 3 待招募。
## 「待招募」列出所有还没拥有的**美术卡面**（17 个人类造型），而不是只列有养成数据的角色——
## 这是 main 那边的既定交互（招募页同时也是美术图库），改它会打断队友的验收。
## 所以这里保留 `not owned`，靠卡片上的「预览」角标和详情页提示把「美术素材」与
## 「可招募角色」区分开，不动筛选规则。
func _roster_visible(filter_index: int, owned: bool, deployed: bool) -> bool:
	match filter_index:
		1:
			return owned
		2:
			return deployed
		3:
			return not owned
		_:
			return true

func _refresh_details() -> void:
	if not character_library.entries.has(selected_visual):
		return
	refs.hero_portrait.set_visual(character_library, selected_visual)
	if not visual_members.has(selected_visual):
		refs.hero_name.text = character_library.title(selected_visual)
		refs.hero_role.text = character_library.group_title(selected_visual) + " · " + str(character_library.entries[selected_visual].name)
		refs.equipment.text = "装 备"
		refs.equipment.disabled = false
		refs.equipment.tooltip_text = "查看装备"
		for value in refs.stat_values.values():
			value.text = "—"
		refs.hero_skill.text = "—"
		refs.member_status.text = "美术预览"
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = "这张卡只有美术资源，还没有对应的养成数值。"
		refs.upgrade.text = "尚未接入养成"
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = "美术素材，尚未接入养成数值"
		refs.party.text = "编队"
		refs.party.disabled = true
		refs.party.tooltip_text = "编队暂未开放"
		return
	selected_hero = str(visual_members[selected_visual])
	var data: Dictionary = presentation.members[selected_hero]
	var hero: Dictionary = data.hero
	var member: Dictionary = data.member
	var owned: bool = data.owned
	var display_member: Dictionary = data.display_member
	var stats: Dictionary = data.stats
	refs.hero_name.text = "%s · %s" % [hero.name, hero.job]
	refs.hero_role.text = "%s   /   %s" % [hero.role, "Lv.%d" % member.level if owned else "尚未加入旅团"]
	refs.equipment.disabled = not owned
	refs.equipment.text = "装备 +%d" % int(display_member.gear)
	for attribute in refs.stat_values:
		match attribute:
			"interval":
				refs.stat_values[attribute].text = "%.2f 秒" % stats[attribute]
			"range":
				var reach := float(stats[attribute])
				refs.stat_values[attribute].text = "近战" if reach < 0.3 else "%.1f 格" % reach
			_:
				refs.stat_values[attribute].text = str(int(stats[attribute]))
	refs.member_status.text = "已编队" if presentation.party.has(selected_hero) else ("待命" if owned else "未招募")
	refs.hero_skill.text = "%s\n%s" % [hero.skill, hero.detail]
	# 职业锁：解锁条件是派生量，界面每次刷新都从快照里读"怎么解锁 / 现在到哪了"。
	if not owned and not bool(data.get("unlocked", true)):
		refs.member_status.text = "未解锁"
		refs.upgrade.text = "未解锁"
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = String(data.unlock_text)
		refs.upgrade_preview.text = "条件满足后即可招募。"
		refs.hero_reason.text = "%s\n%s\n加入后营地开始产出%s。" % [
			String(data.unlock_text), String(data.unlock_hint), String(data.material_name)]
		refs.party.text = "编队"
		refs.party.disabled = true
		refs.party.tooltip_text = "尚未解锁"
		return
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = "升级 · %d 金币" % available.cost if owned else "招募 · %d 金币" % available.cost
	if owned and data.level_at_limit:
		# 撞的是营火硬墙还是绝对上限，按钮上就要说清楚——不然玩家会以为角色练到头了。
		var wall := int(data.get("level_cap", 40))
		var ceiling := int(presentation.get("level_cap_max", 40))
		refs.upgrade.text = ("已达绝对上限 Lv.%d" % wall) if wall >= ceiling else ("营火 Lv.%d 上限 · 扩建营火" % presentation.camp.level)
	refs.upgrade_preview.text = _growth_preview(data.level_growth) if owned and not data.level_at_limit else ("已练到当前营火允许的上限。" if owned else "招募后可上阵。新成员初始为 Lv.1。")
	_refresh_advance(data, owned)
	_bind_availability(refs.upgrade, refs.hero_reason, available)
	refs.party.text = "撤下成员" if presentation.party.has(selected_hero) else "安排上阵"
	var party_state: Dictionary = data.actions.party
	refs.party.disabled = not party_state.ok
	refs.party.tooltip_text = party_state.reason if not party_state.ok else "修改成员配置，不会启动远征。"
	if not party_state.ok and owned:
		refs.hero_reason.text += ("\n" if not refs.hero_reason.text.is_empty() else "") + str(party_state.reason)

func _refresh_forge() -> void:
	if not character_library.entries.has(selected_visual):
		return
	for visual_id in forge_cards:
		var member_id := str(visual_members.get(visual_id, ""))
		var card_data: Dictionary = presentation.members.get(member_id, {})
		var card = forge_cards[visual_id]
		card.caption.text = character_library.title(visual_id)
		card.status.text = "+%d" % card_data.member.gear if card_data.get("owned", false) else ""
		card.tooltip_text = character_library.title(visual_id) + " · " + character_library.group_title(visual_id)
		card.set_pressed_no_signal(visual_id == selected_visual)
	refs.forge_portrait.set_visual(character_library, selected_visual)
	refs.forge_role.text = character_library.group_title(selected_visual) + " · " + str(character_library.entries[selected_visual].name)
	if not visual_members.has(selected_visual):
		refs.forge_title.text = character_library.title(selected_visual)
		refs.forge_stats.text = "属性\n—"
		refs.forge_preview.text = ""
		refs.forge.text = "强化"
		refs.forge.disabled = true
		refs.forge.tooltip_text = "强化暂未开放"
		refs.forge_reason.text = ""
		_refresh_forge_materials("")
		return
	var data: Dictionary = presentation.members[visual_members[selected_visual]]
	var hero: Dictionary = data.hero
	var display_member: Dictionary = data.display_member
	var stats: Dictionary = data.stats
	refs.forge_title.text = "%s的装备  +%d" % [hero.name, display_member.gear]
	refs.forge_stats.text = "当前总属性\n生命 %d   攻击 %d   防御 %d" % [stats.hp, stats.atk, stats.def]
	refs.forge_preview.text = _gear_preview(data) if not data.gear_at_limit else "已达到最高强化等级。"
	# 没招募 / 未解锁的人不该显示"强化 · 0 铁锭"这种假价格。
	if not bool(data.get("owned", false)):
		refs.forge_preview.text = ""
		refs.forge.text = "尚未招募" if bool(data.get("unlocked", true)) else "未解锁"
	elif data.gear_at_limit:
		refs.forge.text = "已达最高强化等级"
	else:
		refs.forge.text = "强化 · %d 金币 + %d %s" % [
			int(data.actions.forge.get("gold_cost", 0)), data.actions.forge.cost,
			String(data.material_name)]
	_refresh_forge_materials(String(data.material))
	_bind_availability(refs.forge, refs.forge_reason, data.actions.forge)


## 材料面板：只列在产出的线（没招的职业不产），并把当前角色那条标出来。
## 这里每 15 秒会重建一次（营地每 3 个周期结算一次材料），所以用裸 Label 直接挂到列表上，
## 不走 _label（那个会先挂到 view 上再被搬走）。
func _refresh_forge_materials(active_id: String) -> void:
	for child in refs.forge_materials.get_children():
		refs.forge_materials.remove_child(child)
		child.queue_free()
	for row in presentation.get("material_rows", []):
		var mat_id := str(row.id)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		var name_label := Label.new()
		name_label.text = String(row.name)
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.add_theme_color_override("font_color", UI.INK if mat_id == active_id else UI.MUTED)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.tooltip_text = String(row.note)
		line.add_child(name_label)
		var amount := Label.new()
		amount.text = _number(int(row.amount))
		amount.add_theme_font_size_override("font_size", 13)
		line.add_child(amount)
		refs.forge_materials.add_child(line)
		var rate := Label.new()
		rate.text = "每 15 秒 +%d" % int(row.income)
		rate.add_theme_font_size_override("font_size", 10)
		rate.add_theme_color_override("font_color", UI.MUTED)
		rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		refs.forge_materials.add_child(rate)

func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	action_requested.emit("forge", str(visual_members[selected_visual]))

## 涨幅可能小于 1（低级时攻击只涨 0.7），整数格式会显示成「+0」，
## 所以绝对值小于 1 的差值保留一位小数。
func _delta(value: float) -> String:
	if value > 0.0 and value < 1.0:
		return "%.1f" % value
	if value < 0.0 and value > -1.0:
		return "-%.1f" % absf(value)
	return str(int(round(value)))


func _growth_preview(growth: Dictionary) -> String:
	return "下一级提升\n生命 +%s   攻击 +%s\n护甲 +%s" % [
		_delta(growth.hp), _delta(growth.atk), _delta(growth.def)]


func _gear_preview(data: Dictionary) -> String:
	var growth: Dictionary = data.gear_growth
	var speed := float(data.get("gear_interval_growth", 0.0))
	# 装备是"全身强化"：武器给攻击、护符给生命、配重给攻速，所以生命会涨。
	# 防御（护甲）只随等级增长，强化不动它——原来这里写「护甲 +0」是假信息。
	if speed > 0.001:
		return "下一级强化（全身）\n攻击 +%s   生命 +%s\n攻击间隔 -%.2f 秒" % [
			_delta(growth.atk), _delta(growth.hp), speed]
	return "下一级强化（全身）\n攻击 +%s   生命 +%s" % [_delta(growth.atk), _delta(growth.hp)]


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

func _bind_availability(button: Button, reason: Label, result: Dictionary) -> void:
	button.disabled = not result.ok
	button.tooltip_text = str(result.reason)
	reason.text = str(result.reason)

func _upgrade_selected() -> void:
	if not visual_members.has(selected_visual):
		return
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
			button.text = "专精 · %s" % choice.name
			button.tooltip_text = String(choice.desc)
			button.disabled = not bool(choice.ready)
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
	if not visual_members.has(selected_visual):
		return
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
	show_modal("旅团操作指南", "远征：选择关卡、选择队伍，再主动开始。\n当前仅提供准备框架，远征功能暂未开放。\n旅团：查看技能、升级、招募与成员配置。\n工坊：选择成员，预览并强化装备。\n营地：查看产出、扩建与容量上限。\n\n金币用于升级、招募、营火扩建与装备强化。\n强化还要吃成员自己的材料线：木材（游侠）／铁锭（守卫）／兽皮（刺客）／晶尘（法师）／圣灰（牧师）／琥珀脂（森卫）。\n铁锭同时是营火扩建的料，秘银只用于突破与觉醒。\n\n营火没有满级，但每升一级都贵 22%——推得动就继续推，推不动就是该练角色了。\n角色等级的总上限由营火决定（营火 Lv.+10，封顶 Lv.40），等级成本本身又是每级贵近一倍，所以真正卡你的是钱，不是天花板。\n派遣人数、招募人数、职业种类都随营火提升：开局只能派 2 人、招 4 人、3 种职业。\n\n打开游戏、调整成员或切页都不会开始战斗。\n1—6 切换页面；Esc 关闭／返回。")

func show_offline() -> void:
	if int(offline_reward.get("seconds", 0)) < 5:
		show_modal("本次离线收益", "本次启动没有可结算的离线营地产出。\n正常关闭后再回来，即可查看新的收益记录。")
	else:
		show_modal("欢迎回来，收益已到账", "有效离线时长：%d 分 %d 秒\n金币 +%d    木材 +%d\n\n最多结算 8 小时，仅包括营地产出。\n这些资源已加入余额，查看记录不会重复领取。" % [int(offline_reward.seconds) / 60, int(offline_reward.seconds) % 60, offline_reward.gold, offline_reward.wood])

func _confirm_new_game() -> void:
	_confirm_reset()

## 测试期的「重置进度」：两步确认（点按钮 → 确定重置），重置前的进度会被单独备份。
## 备份文件名带时间戳，不会被每 10 秒的自动存档覆盖，所以「恢复」永远找得回来。
func _confirm_reset() -> void:
	show_modal("确定重置吗？",
		"当前旅团的金币、木材、材料、秘银、角色等级与强化、营火等级、招募记录、成就与远征进度都会被换回开局状态。\n\n重置前会自动写一份独立备份（不会被自动存档覆盖），可以随时用「恢复重置前的进度」取回。\n\n窗口与显示设置不受影响。",
		"确定", func(): new_game_requested.emit(), true)

func _confirm_restore() -> void:
	if not restore_available:
		show_modal("没有可恢复的备份", "这个存档还没有被重置过，或者重置时没写出备份。\n先点一次「重置进度」，之后就能从这里取回。")
		return
	show_modal("恢复重置前的进度？",
		"会把最近一次重置前的旅团整个读回来，当前进度会被覆盖。\n\n覆盖前引擎会先把当前进度复制成 .bak，所以这一步也不是不可逆的。",
		"确定恢复", func(): restore_requested.emit(), true)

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

func apply_preferences(values: Dictionary) -> void:
	var pinned: Variant = values.get("pinned", false)
	var motion: Variant = values.get("reduce_motion", false)
	refs.pinned.set_pressed_no_signal(pinned if pinned is bool else false)
	refs.motion.set_pressed_no_signal(motion if motion is bool else false)
	_sync_portrait_playback()
	window_mode.set_pinned(management_window, refs.pinned.button_pressed)
	# Old DPI overrides must not become camp-size preferences.
	var scale: Variant = values.get("dock_scale", 0.0)
	var index := SCALE_OPTIONS.find(float(scale)) if scale is float or scale is int else 0
	refs.ui_scale.select(maxi(index, 0))
	window_mode.set_scale(SCALE_OPTIONS[maxi(index, 0)])
	var dock_preferences: Variant = values.get("dock", {})
	if dock_preferences is Dictionary:
		window_mode.restore_dock_preferences(dock_preferences)
	_sync_dock_mode()

func _save_settings() -> void:
	preferences_changed.emit(get_preferences())

func _sync_portrait_playback() -> void:
	var enabled: bool = not refs.has("motion") or not refs.motion.button_pressed
	for card in roster_cards.values():
		card.preview.set_motion_enabled(enabled)
	for card in forge_cards.values():
		card.preview.set_motion_enabled(enabled)
	if refs.has("hero_portrait"):
		refs.hero_portrait.set_motion_enabled(enabled)
	if refs.has("forge_portrait"):
		refs.forge_portrait.set_motion_enabled(enabled)
	if refs.has("enemy_gallery"):
		refs.enemy_gallery.set_motion_enabled(enabled)

func get_preferences() -> Dictionary:
	return {"pinned": refs.pinned.button_pressed, "reduce_motion": refs.motion.button_pressed,
		"dock_scale": window_mode.ui_scale, "dock": window_mode.export_dock_preferences()}

func _adapt_layout() -> void:
	if not refs.has("roster_details"):
		return
	camp_dock.arrange()
	call_deferred("_sync_window_shape")
	var manager_size := management_window.content_scale_size
	refs.management.offset_left = 56 if refs.local_tabs.visible else 0
	for tab in refs.local_tabs.get_children():
		if tab is Button:
			tab.custom_minimum_size.y = 48 if manager_size.y < 400 else 64
			tab.add_theme_constant_override("icon_max_width", 16 if manager_size.y < 400 else 28)
	var narrow := manager_size.x < 1000
	refs.roster_details.vertical = narrow
	refs.forge_details.vertical = narrow
	refs.roster_grid.columns = 2 if narrow else 4
	refs.roster_listing.custom_minimum_size.x = 168 if narrow else 308
	refs.forge_grid.columns = 2 if narrow else 4
	refs.forge_listing.custom_minimum_size.x = 168 if narrow else 308
	refs.portrait_panel.custom_minimum_size.y = 184
	refs.roster_body.custom_minimum_size.y = 0
	refs.forge_body.custom_minimum_size.y = 0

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

## 铁锭是守卫那条材料线，产量走 material_rows（没招守卫就不产，返回 0）。
func _iron_income() -> int:
	for row in presentation.get("material_rows", []):
		if String(row.get("id", "")) == "iron":
			return int(row.get("income", 0))
	return 0

func _number(value: int) -> String:
	if value >= 1000000:
		return "%.1fM" % (value / 1000000.0)
	if value >= 10000:
		return "%.1fk" % (value / 1000.0)
	return str(value)


## 容量面板上那句"（营火 Lv.8 后可多派 1 人）"；next_camp 为 -1 表示这条线已经到顶。
func _next_hint(next_camp: Variant, text: String) -> String:
	var value := int(next_camp)
	if value <= 0:
		return "（已到顶）"
	return "（营火 Lv.%d 后%s）" % [value, text]

func has_active_dialog() -> bool:
	return modal != null and modal.visible

func focus_dialog() -> void:
	dialog_window.grab_focus()
