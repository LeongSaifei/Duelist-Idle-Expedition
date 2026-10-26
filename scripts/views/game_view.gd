extends Control
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## View: display snapshots and emit user intentions; no gameplay or disk access.
const UI = preload("res://scripts/views/ui_theme.gd")
const WindowMode = preload("res://scripts/views/window_mode.gd")
const CharacterLibrary = preload("res://scripts/views/character_library.gd")
const CharacterCard = preload("res://scripts/views/character_card.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "旅团", "forge": "工坊", "camp": "营地", "pvp": "对战", "settings": "设置"}
const SCALE_OPTIONS := WindowMode.SCALE_OPTIONS
signal action_requested(action: String, id: String)
signal save_requested
signal new_game_requested
signal quit_requested
signal preferences_changed(values: Dictionary)
var presentation: Dictionary = {}
var camp_progress := {"fraction": 0.0, "remaining": 0.0}
var window_mode := WindowMode.new()
var floating_status: PanelContainer
var camp_dock: Control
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
var save_status := "每 10 秒自动保存"
var version_label := "v" + str(ProjectSettings.get_setting("application/config/version", "0.1"))

func render(snapshot: Dictionary) -> void:
	presentation = snapshot.duplicate(true)
	visual_members.clear()
	for hero in presentation.catalog:
		var visual_id := str(hero.get("visual_id", ""))
		if visual_id.begins_with("Humans/") and character_library.entries.has(visual_id):
			visual_members[visual_id] = str(hero.id)
	if selected_visual.is_empty():
		selected_visual = str(character_library.roles("Humans")[0].id)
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
	_bind_scene()
	window_mode.layout_changed.connect(_adapt_layout)
	window_mode.configure(get_window(), management_window, dialog_window)
	window_mode.preferences_changed.connect(_save_settings)
	_refresh()
	_return_to_camp()

func _bind_scene() -> void:
	refs = Bindings.collect(self, "game_ref")
	pages = Bindings.collect(self, "game_page")
	camp_dock = $CampDock
	floating_status = $FloatingStatus
	management_window = $ManagementWindow
	dialog_window = $ConfirmationWindow
	modal = $ConfirmationWindow/ConfirmationDialog
	expedition = pages.expedition.get_node("ExpeditionPreparation")
	nav = camp_dock.nav
	refs.restore_dock.pressed.connect(_set_concealed.bind(false))
	floating_status.drag_requested.connect(func(): window_mode.drag(get_window()))
	floating_status.expand_requested.connect(_set_compact.bind(false))
	floating_status.expedition_requested.connect(_navigate.bind("expedition"))
	floating_status.settings_requested.connect(_navigate.bind("settings"))
	floating_status.quit_requested.connect(_request_quit)
	management_window.visibility_changed.connect(_sync_portrait_playback)
	management_window.close_requested.connect(_return_to_camp)
	refs.management_surface.input_received.connect(_handle_input)
	refs.window_title.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			window_mode.drag(management_window))
	refs.close_window.pressed.connect(_return_to_camp)
	refs.home.pressed.connect(_return_to_camp)
	for key in nav:
		nav[key].pressed.connect(_navigate.bind(key))
	_make_dock_drag_handle(refs.dock_drag)
	refs.compact_dock.pressed.connect(_set_compact.bind(true))
	refs.hide_dock.pressed.connect(_set_concealed.bind(true))
	refs.save.pressed.connect(_emit_save)
	refs.quit.pressed.connect(_request_quit)
	for entry in [["members_tab", 0], ["owned_tab", 1], ["party_tab", 2], ["recruit_tab", 3]]:
		refs[entry[0]].pressed.connect(_roster_tab.bind(entry[1]))
	refs.forge_tab.pressed.connect(_navigate.bind("forge"))
	expedition.codex_requested.connect(_show_codex.bind(true))
	refs.codex_back.pressed.connect(_show_codex.bind(false))
	refs.filter.item_selected.connect(func(index): roster_filter = index; _refresh_roster())
	refs.search.text_changed.connect(func(_text): _refresh_roster())
	refs.equipment.pressed.connect(_navigate.bind("forge"))
	refs.party.pressed.connect(_request_party)
	refs.upgrade.pressed.connect(_upgrade_selected)
	refs.forge_back.pressed.connect(_navigate.bind("roster"))
	refs.forge.pressed.connect(_forge_selected)
	refs.portrait_action.item_selected.connect(_play_portrait_action.bind(refs.hero_portrait, refs.portrait_action))
	refs.forge_action.item_selected.connect(_play_portrait_action.bind(refs.forge_portrait, refs.forge_action))
	refs.portrait_replay.pressed.connect(_replay_portrait.bind(refs.hero_portrait, refs.portrait_action))
	refs.forge_replay.pressed.connect(_replay_portrait.bind(refs.forge_portrait, refs.forge_action))
	refs.camp_upgrade.pressed.connect(_perform.bind("camp"))
	refs.ui_scale.item_selected.connect(func(index): window_mode.set_scale(SCALE_OPTIONS[index]); _save_settings())
	refs.reset_windows.pressed.connect(window_mode.reset_layout)
	refs.pinned.toggled.connect(func(enabled): window_mode.set_pinned(management_window, enabled); _save_settings())
	refs.motion.toggled.connect(func(_enabled): _sync_portrait_playback(); _save_settings())
	dialog_window.close_requested.connect(_close_modal)
	modal.input_received.connect(_handle_input)
	refs.modal_cancel.pressed.connect(_close_modal)
	refs.modal_ok.pressed.connect(_accept_modal)
	for blocker in [refs.dock_blocker, refs.management_blocker]:
		blocker.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed:
				dialog_window.call_deferred("grab_focus"))
	_connect_scene_actions(self)
	for entry in [[refs.roster_grid, roster_cards], [refs.forge_grid, forge_cards]]:
		for role in character_library.roles("Humans"):
			var id := str(role.id)
			var card := CharacterCard.new()
			card.custom_minimum_size = Vector2(76, 104)
			card.preview.set_visual(character_library, id)
			card.pressed.connect(_select_visual.bind(id))
			entry[1][id] = card
			entry[0].add_child(card)

func _connect_scene_actions(node: Node) -> void:
	if node.has_meta("game_action"):
		var action: Dictionary = node.get_meta("game_action")
		node.pressed.connect(Callable(self, action.method).bindv(action.get("arguments", [])))
	for child in node.get_children():
		_connect_scene_actions(child)

func _emit_save() -> void:
	save_requested.emit()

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
	var polygon: PackedVector2Array = camp_dock.window_polygon()
	var viewport_size := Vector2(get_window().size)
	var canvas_size := Vector2(get_window().content_scale_size)
	var scale := minf(viewport_size.x / canvas_size.x, viewport_size.y / canvas_size.y)
	var origin := (viewport_size - canvas_size * scale) / 2.0
	for index in range(polygon.size()):
		polygon[index] = origin + polygon[index] * scale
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

func _set_codex_chrome(enabled: bool) -> void:
	refs.management.theme = preload("res://assets/ui/codex/theme.tres") if enabled else null
	refs.management.add_theme_stylebox_override("panel", preload("res://assets/ui/codex/frame.tres") if enabled else preload("res://assets/ui/dark/frame.tres"))

func _show_codex(enabled: bool) -> void:
	_set_codex_chrome(enabled)
	expedition.visible = not enabled
	refs.codex_page.visible = enabled
	refs.window_title.text = "角色图鉴" if enabled else "远征地图"
	window_mode.set_management_layout("panel" if enabled else "map")

func _navigate(key: String) -> void:
	if not pages.has(key) or modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
	if key != "expedition":
		_set_codex_chrome(false)
	active_page = key
	refs.local_tabs.visible = key in ["roster", "forge"]
	refs.forge_tab.set_pressed_no_signal(key == "forge")
	refs.window_title.text = {"roster": "旅团 · 武者名录", "forge": "锻造 · 兵装整备", "camp": "营地管理", "expedition": "远征地图", "pvp": "竞技场", "settings": "设置"}[key]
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
	refs.window_level.text = "营地 Lv.%d" % presentation.camp.level
	refs.dock_party.text = "成员 %d · 编队 %d/%d" % [presentation.roster_count, presentation.party.size(), presentation.party_limit]
	refs.camp_badge.text = "营地 Lv.%d · 休整中" % presentation.camp.level
	_update_floating()
	_refresh_roster()
	_refresh_details()
	_refresh_forge()
	var camp: Dictionary = presentation.camp
	refs.camp_title.text = "旅团营地  Lv.%d" % camp.level
	refs.camp_income.text = "每 %s 秒自动到账\n金币 +%d    木材 +%d\n\n扩建后每轮增加 %d 金币和 %d 木材。" % [str(camp.period), camp.gold_per_tick, camp.wood_per_tick, camp.gold_growth, camp.wood_growth]
	refs.camp_upgrade.text = "营地已满级" if camp.at_limit else "扩建 · %d 金币 + %d 木材" % [camp.upgrade.gold, camp.upgrade.wood]
	_bind_availability(refs.camp_upgrade, refs.camp_reason, presentation.camp.action)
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
	var first_visible := ""
	var query: String = refs.search.text.strip_edges().to_lower()
	for visual_id in roster_cards:
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var deployed: bool = owned and presentation.party.has(member_id)
		var button: Button = roster_cards[visual_id]
		var title: String = character_library.title(visual_id)
		var group: String = character_library.group_title(visual_id)
		button.caption.text = title
		button.status.text = "Lv.%d" % int(data.member.level) if owned else ""
		button.tooltip_text = title + " · " + group + "\n" + str(character_library.entries[visual_id].name)
		button.set_pressed_no_signal(selected_visual == visual_id)
		var matches: bool = query.is_empty() or (title + group + visual_id).to_lower().contains(query)
		button.visible = matches and (roster_filter == 0 or (roster_filter == 1 and owned) or (roster_filter == 2 and deployed) or (roster_filter == 3 and not owned))
		if button.visible:
			count += 1
			if first_visible.is_empty():
				first_visible = visual_id
	refs.roster_details.get_parent().visible = count > 0
	refs.selection_empty.visible = count == 0
	if count > 0 and not roster_cards[selected_visual].visible:
		selected_visual = first_visible
		for id in roster_cards:
			roster_cards[id].set_pressed_no_signal(id == selected_visual)
		_refresh_details()
		_refresh_forge()
	refs.roster_empty.visible = count == 0
	refs.roster_empty.text = "暂无已编队成员。" if roster_filter == 2 else "没有符合条件的成员。"
	refs.roster_count.text = "%d / %d" % [count, roster_cards.size()]
	refs.members_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 0)
	refs.owned_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 1)
	refs.party_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 2)
	refs.recruit_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 3)

func _refresh_details() -> void:
	if not character_library.entries.has(selected_visual):
		return
	refs.hero_portrait.set_visual(character_library, selected_visual)
	_sync_portrait_actions(refs.portrait_action)
	if not visual_members.has(selected_visual):
		refs.hero_name.text = character_library.title(selected_visual)
		refs.hero_role.text = character_library.group_title(selected_visual) + " · " + str(character_library.entries[selected_visual].name)
		refs.equipment.text = "装备"
		refs.equipment.disabled = false
		refs.equipment.tooltip_text = "查看装备"
		for value in refs.stat_values.values():
			value.text = "—"
		refs.hero_skill.text = "—"
		refs.member_status.text = "预览"
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = "此武者暂未开放招募。\n可先查看外观与兵装。"
		refs.upgrade.text = "招募暂未开放"
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = "招募暂未开放"
		refs.party.visible = false
		refs.party.text = "编队"
		refs.party.disabled = true
		refs.party.tooltip_text = "编队暂未开放"
		return
	selected_hero = str(visual_members[selected_visual])
	var data: Dictionary = presentation.members[selected_hero]
	var hero: Dictionary = data.hero
	var member: Dictionary = data.member
	var owned: bool = data.owned
	refs.party.visible = owned
	var display_member: Dictionary = data.display_member
	var stats: Dictionary = data.stats
	refs.hero_name.text = "%s · %s" % [hero.name, hero.job]
	refs.hero_role.text = "%s   /   %s" % [hero.role, "Lv.%d" % member.level if owned else "尚未加入旅团"]
	refs.equipment.disabled = not owned
	refs.equipment.text = "装备 +%d" % int(display_member.gear)
	for attribute in refs.stat_values:
		refs.stat_values[attribute].text = "%.2f 秒" % stats[attribute] if attribute == "interval" else str(int(stats[attribute]))
	refs.member_status.text = "已编队" if presentation.party.has(selected_hero) else ("待命" if owned else "未招募")
	refs.hero_skill.text = "%s\n%s" % [hero.skill, hero.detail]
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = "升级 · %d 金币" % available.cost if owned else "招募 · %d 金币" % available.cost
	if owned and data.level_at_limit:
		refs.upgrade.text = "已达最高等级"
	refs.upgrade_preview.text = _growth_preview(data.level_growth) if owned and not data.level_at_limit else ("角色已满级。" if owned else "招募后可上阵。新成员初始为 Lv.1。")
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
	_sync_portrait_actions(refs.forge_action)
	refs.forge_role.text = character_library.group_title(selected_visual) + " · " + str(character_library.entries[selected_visual].name)
	if not visual_members.has(selected_visual):
		refs.forge_title.text = character_library.title(selected_visual)
		refs.forge_stats.text = "属性\n—"
		refs.forge_preview.text = ""
		refs.forge.text = "强化"
		refs.forge.disabled = true
		refs.forge.tooltip_text = "强化暂未开放"
		refs.forge_reason.text = "此武者暂未开放兵装强化。"
		return
	var data: Dictionary = presentation.members[visual_members[selected_visual]]
	var hero: Dictionary = data.hero
	var display_member: Dictionary = data.display_member
	var stats: Dictionary = data.stats
	refs.forge_title.text = "%s的装备  +%d" % [hero.name, display_member.gear]
	refs.forge_stats.text = "当前总属性\n生命 %d   攻击 %d   防御 %d" % [stats.hp, stats.atk, stats.def]
	refs.forge_preview.text = _growth_preview(data.gear_growth) if not data.gear_at_limit else "已达到最高强化等级。"
	refs.forge.text = "强化 · %d 木材" % data.actions.forge.cost if not data.gear_at_limit else "已达最高强化等级"
	_bind_availability(refs.forge, refs.forge_reason, data.actions.forge)

func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	action_requested.emit("forge", str(visual_members[selected_visual]))

func _sync_portrait_actions(picker: OptionButton) -> void:
	if picker.get_meta("visual_id", "") == selected_visual:
		return
	picker.set_meta("visual_id", selected_visual)
	picker.clear()
	for entry in character_library.entries[selected_visual].animations:
		var index := picker.item_count
		picker.add_item(str(CharacterLibrary.ACTIONS.get(entry.name, entry.name)))
		picker.set_item_metadata(index, str(entry.name))
		if entry.name == "idle":
			picker.select(index)

func _play_portrait_action(index: int, portrait: Control, picker: OptionButton) -> void:
	portrait.play_action(picker.get_item_metadata(index))

func _replay_portrait(portrait: Control, picker: OptionButton) -> void:
	if picker.selected >= 0:
		portrait.play_action(picker.get_selected_metadata())

func _growth_preview(growth: Dictionary) -> String:
	return "下一级提升\n生命 +%d   攻击 +%d   防御 +%d" % [growth.hp, growth.atk, growth.def]

func _bind_availability(button: Button, reason: Label, result: Dictionary) -> void:
	button.disabled = not result.ok
	button.tooltip_text = str(result.reason)
	reason.text = str(result.reason)

func _upgrade_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	_perform("upgrade" if presentation.members[selected_hero].owned else "recruit")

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
	show_modal("旅团操作指南", "远征：选择关卡、选择队伍，再主动开始。\n当前仅提供准备框架，远征功能暂未开放。\n旅团：查看技能、升级、招募与成员配置。\n工坊：选择成员，预览并强化装备。\n营地：查看产出、扩建与离线收益记录。\n\n金币用于升级和招募，木材用于装备强化。\n打开游戏、调整成员或切页都不会开始战斗。\n\n1—6 切换页面；Esc 关闭／返回。")

func show_offline() -> void:
	if int(offline_reward.get("seconds", 0)) < 5:
		show_modal("本次离线收益", "本次启动没有可结算的离线营地产出。\n正常关闭后再回来，即可查看新的收益记录。")
	else:
		show_modal("欢迎回来，收益已到账", "有效离线时长：%d 分 %d 秒\n金币 +%d    木材 +%d\n\n最多结算 8 小时，仅包括营地产出。\n这些资源已加入余额，查看记录不会重复领取。" % [int(offline_reward.seconds) / 60, int(offline_reward.seconds) % 60, offline_reward.gold, offline_reward.wood])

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
	refs.management.offset_left = 0
	for tab in refs.local_tabs.get_children():
		if tab is Button:
			tab.custom_minimum_size.y = 32 if manager_size.y < 400 else 36
	var narrow := manager_size.x < 1000
	refs.roster_details.vertical = manager_size.x < 740
	refs.forge_details.vertical = manager_size.x < 740
	refs.roster_grid.columns = 2 if narrow else 3
	refs.roster_listing.custom_minimum_size.x = 164 if narrow else 260
	refs.forge_grid.columns = 2 if narrow else 3
	refs.forge_listing.custom_minimum_size.x = 164 if narrow else 260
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
