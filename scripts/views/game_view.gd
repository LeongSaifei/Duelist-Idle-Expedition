extends Control
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## View: display snapshots and emit user intentions; no gameplay or disk access.
const UI = preload("res://scripts/views/ui_theme.gd")
const WindowMode = preload("res://scripts/views/window_mode.gd")
const CharacterLibrary = preload("res://scripts/views/character_library.gd")
const CharacterCard = preload("res://scripts/views/character_card.gd")
## 界面只读定义表里的"常量名"（比如刷新天赋的默认价），不自己去算数值。
const Data = preload("res://scripts/models/game_data.gd")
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
## 组员的每个页面都是 .tscn 写死的，我们这条线多出来的面板一律运行时挂上去，
## 免得每次合并都要在场景文件里三方对撞（见 _build_extras）。
var camp_caps: Label
var reset_button: Button
var restore_button: Button
var restore_hint: Label
var achievement_summary: Label
var restore_available := false
## 工坊的"材料栏"：合并到场景化界面时丢掉了，这里用兼容层补回来（见 _build_forge_materials）。
## 秘银也列在里面——它是货币不是材料线，只在顶栏出现的话玩家不知道去哪攒。
var forge_materials: HBoxContainer
var forge_material_signature := ""
## 居所详情里的天赋块（见 _build_talent_block）。
var talent_block: VBoxContainer
var talent_rows: VBoxContainer
var talent_attempt: Label
var talent_refresh: Button
var talent_signature := ""
## 没实装 / 没解锁的角色卡统一压成这个冷灰：饱和度掉下去，亮度也降一档，
## 但不能降到看不清是谁——玩家还是要能认出"这是哪个职业、以后会开"。
## 用 modulate 而不是灰度 shader：卡面是 Button + 子节点，shader 只作用于自身绘制，
## 盖不住里面的角色立绘；modulate 会连带子节点一起乘，才是整张卡变灰。
const LOCKED_TINT := Color(0.60, 0.65, 0.72)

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
	_build_extras()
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
	# 筛选/搜索是"名录自己的"动作，只有它们才该改写选中项（见 _keep_selection_visible）。
	refs.filter.item_selected.connect(func(index): roster_filter = index; _refresh_roster(); _keep_selection_visible())
	refs.search.text_changed.connect(func(_text): _refresh_roster(); _keep_selection_visible())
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


## ── 兼容层：把我们这条线新加的面板挂到组员的场景上 ───────────────────────────
## 场景版界面的代价是"多一个面板就要动 .tscn"，而那是最容易三方冲突的文件。
## 所以这里只在运行时往页面现有的滚动容器里追加，场景文件一行不改：
## 组员照旧编辑他们的 .tscn，我们的面板照样存在，合并时不会再打架。
func _build_extras() -> void:
	_build_camp_caps()
	_build_forge_materials()
	_build_talent_block()
	_build_dev_panel()
	_build_achievement_panel()


## 找页面里的滚动内容容器（ScrollContainer 下的第一个 VBoxContainer）。
func _page_content(page: Node) -> Node:
	if page == null:
		return null
	for child in page.get_children():
		if child is ScrollContainer:
			for inner in child.get_children():
				if inner is VBoxContainer:
					return inner
	return page


## 挂上来的面板一律走深色：组员把整个界面换成了深色皮肤，
## 这里如果还用米色底 + UI.INK（浅米白正文），文字会直接糊在底色里——
## 「营火容量」那一块就是这么变成一片白噪点的。
const EXTRA_PANEL_BG := "1a2024"
const EXTRA_PANEL_BORDER := "2b3236"


func _extra_panel(host: Node, title: String, background := EXTRA_PANEL_BG) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.box(background, EXTRA_PANEL_BORDER, 2, 10))
	host.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("c5ab78"))
	column.add_child(heading)
	return column


func _extra_paragraph(text: String, color: Color = UI.MUTED) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	return label


func _extra_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button


## 居所详情里的「天赋」块：三项倍率 + 刷新按钮。
## 挂在兵装档案（Dossier）里、属性行之后——天赋本来就是"属性的来源"。
func _build_talent_block() -> void:
	var host: Node = refs.get("roster_details")
	if host == null:
		return
	for child in host.get_children():
		if child.name == "Dossier":
			host = child
			break
	var block := VBoxContainer.new()
	block.name = "TalentBlock"
	block.add_theme_constant_override("separation", 2)
	block.add_child(HSeparator.new())
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "天赋"
	title.theme_type_variation = "SectionLabel"
	title.add_theme_color_override("font_color", Color("c5ab78"))
	heading.add_child(title)
	talent_attempt = Label.new()
	talent_attempt.theme_type_variation = "CaptionLabel"
	talent_attempt.add_theme_color_override("font_color", UI.MUTED)
	talent_attempt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talent_attempt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(talent_attempt)
	block.add_child(heading)
	talent_rows = VBoxContainer.new()
	talent_rows.add_theme_constant_override("separation", 1)
	block.add_child(talent_rows)
	talent_refresh = Button.new()
	talent_refresh.text = "刷新天赋"
	talent_refresh.custom_minimum_size.y = 32
	talent_refresh.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	talent_refresh.pressed.connect(func(): action_requested.emit("talent", selected_hero))
	block.add_child(talent_refresh)
	host.add_child(block)
	# 放在属性行（Hp/Atk/Def/Interval）之后、技能标题之前。
	host.move_child(block, mini(host.get_child_count() - 1, 6))
	talent_block = block


## 天赋面板刷新。三项互相独立，各自标倍率 + 档位；
## 已入队的人不能刷新（天赋随人固定），按钮直接禁用并说明原因。
func _refresh_talent() -> void:
	if talent_block == null or presentation.is_empty():
		return
	var data: Dictionary = presentation.members.get(selected_hero, {})
	var talent: Dictionary = data.get("talent", {})
	var tiers: Dictionary = data.get("talent_tiers", {})
	var owned := bool(data.get("owned", false))
	var attempt := int(data.get("talent_attempt", 0))
	# 数值只在真的变了才重建节点，避免每次数值推送都重排一次详情列。
	var signature := JSON.stringify(talent) + str(attempt) + str(owned) + str(selected_hero)
	if signature == talent_signature:
		return
	talent_signature = signature
	for child in talent_rows.get_children():
		talent_rows.remove_child(child)
		child.queue_free()
	for key in ["hp", "atk", "spd"]:
		var value := float(talent.get(key, 1.0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var caption := Label.new()
		caption.text = {"hp": "体质", "atk": "力量", "spd": "敏捷"}[key]
		caption.theme_type_variation = "CaptionLabel"
		caption.add_theme_color_override("font_color", UI.MUTED)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var amount := Label.new()
		amount.text = "×%.2f" % value
		amount.theme_type_variation = "CaptionLabel"
		amount.add_theme_color_override("font_color", _talent_color(value))
		row.add_child(amount)
		var tier := Label.new()
		tier.text = String(tiers.get(key, ""))
		tier.theme_type_variation = "CaptionLabel"
		tier.custom_minimum_size.x = 34
		tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tier.add_theme_color_override("font_color", UI.MUTED)
		row.add_child(tier)
		talent_rows.add_child(row)
	talent_attempt.text = "已入队 · 固定" if owned else ("第 %d 次测定" % (attempt + 1))
	talent_attempt.tooltip_text = "天赋随人：招募前可以刷新，入队后终身固定，高等级也只乘在成长之上。"
	var refresh: Dictionary = data.get("talent_refresh", {})
	# 档位是离散的，所以按钮只报"这一档叫什么"，不报小数点；每天第一次免费要写出来。
	var cost := int(data.get("talent_cost", Data.TALENT_REFRESH_COST))
	talent_refresh.text = "刷新天赋 · 今日免费" if cost <= 0 else "刷新天赋 · %d 金币" % cost
	talent_refresh.disabled = owned or not bool(refresh.get("ok", false))
	var next_gate: Dictionary = presentation.get("talent_gate", {})
	talent_refresh.tooltip_text = str(refresh.get("reason", "")) if not String(refresh.get("reason", "")).is_empty() \
		else ("营火 Lv.%d 之后才会抽到「%s」" % [int(next_gate.get("camp", 0)), str(next_gate.get("name", ""))] if not next_gate.is_empty() else "")


func _talent_color(value: float) -> Color:
	if value >= 1.15:
		return Color("f2c46b")
	if value >= 1.10:
		return Color("d9b06a")
	if value >= 1.03:
		return Color("b7d3a8")
	if value >= 1.0:
		return UI.INK
	return Color("b08a86")


## 工坊顶上的「材料栏」。合并到场景化界面时这块丢了 —— 工坊是消耗材料的地方，
## 材料状态不在这里看，玩家就只剩顶栏几个数字。做成整页宽的一条横栏：
## 挂在页面内容最前面，一行放得下全部材料线和秘银，也不会挤到下面的立绘列。
func _build_forge_materials() -> void:
	var page: Node = pages.get("forge")
	var host: Node = _page_content(page)
	if host == null or host == page:
		return
	var strip := PanelContainer.new()
	strip.name = "ForgeMaterials"
	strip.add_theme_stylebox_override("panel", UI.box("161b1f", "2b3236", 2, 8))
	var row := HBoxContainer.new()
	row.name = "Rows"
	row.add_theme_constant_override("separation", 14)
	strip.add_child(row)
	host.add_child(strip)
	host.move_child(strip, 0)
	forge_materials = row
	forge_material_signature = ""


## 材料栏只在内容真的变了才重建：_refresh 会被每次数值推送触发，
## 逐帧 new/queue_free 一批节点既浪费也会让布局抖。
func _refresh_forge_materials() -> void:
	if forge_materials == null or presentation.is_empty():
		return
	var active := ""
	var member_id := str(visual_members.get(selected_visual, ""))
	if not member_id.is_empty():
		active = String(presentation.members.get(member_id, {}).get("material", ""))
	var entries: Array = []
	for row in presentation.get("material_rows", []):
		entries.append({"name": String(row.name), "value": _number(int(row.amount)),
			"rate": "+%d" % int(row.income), "tooltip": "%s · 每 %d 秒 +%d（营地每 %d 轮结算一次）" % [
				String(row.note), int(row.period), int(row.income), int(row.cycles)],
			"tone": "active" if String(row.id) == active else "normal"})
	# 秘银不吃营地周期（星台每 12 小时凝 1 枚），所以单独一条、单独标色。
	var metals := int(presentation.get("metals", 0))
	var cap := int(presentation.get("metal_cap", 0))
	entries.append({"name": "秘银", "value": "%d/%d" % [metals, cap],
		"rate": "满" if metals >= cap else _wait_text(float(presentation.get("metal_remaining", 0.0))),
		"tooltip": "突破与觉醒用 · 星台每 12 小时凝 1 枚，上限 %d 枚" % cap, "tone": "metal"})
	var signature := JSON.stringify(entries)
	if signature == forge_material_signature:
		return
	forge_material_signature = signature
	for child in forge_materials.get_children():
		forge_materials.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = "材料"
	heading.theme_type_variation = "SectionLabel"
	heading.add_theme_color_override("font_color", Color("c5ab78"))
	forge_materials.add_child(heading)
	for entry in entries:
		var tone := String(entry.tone)
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.tooltip_text = String(entry.tooltip)
		var name_label := Label.new()
		name_label.text = String(entry.name)
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", _material_tone(tone, false))
		item.add_child(name_label)
		var amount := Label.new()
		amount.text = String(entry.value)
		amount.add_theme_font_size_override("font_size", 13)
		amount.add_theme_color_override("font_color", _material_tone(tone, true))
		item.add_child(amount)
		var rate := Label.new()
		rate.text = String(entry.rate)
		rate.add_theme_font_size_override("font_size", 10)
		rate.add_theme_color_override("font_color", UI.MUTED)
		item.add_child(rate)
		forge_materials.add_child(item)


## 工坊页是深色皮肤，所以这里用亮色：当前角色的料最亮，秘银用钢蓝区分。
func _material_tone(tone: String, strong: bool) -> Color:
	match tone:
		"active":
			return Color("f0d29a") if strong else Color("d9bf8d")
		"metal":
			return Color("9fc2dd") if strong else Color("7fa6c9")
		_:
			return UI.INK if strong else UI.MUTED


func _wait_text(seconds: float) -> String:
	if seconds <= 0.0:
		return "即将凝结"
	if seconds < 3600.0:
		return "还差 %d 分" % maxi(1, int(round(seconds / 60.0)))
	return "还差 %.1f 小时" % (seconds / 3600.0)


## 营地面板：等级上限 / 派遣 / 招募 / 职业四条容量，以及"再升几级能放开"。
func _build_camp_caps() -> void:
	var host := _page_content(pages.get("camp"))
	if host == null:
		return
	var column := _extra_panel(host, "营火容量")
	# 贴着营地本体放在第二格：容量是"扩建之后能放开什么"的直接答案，
	# 落到页面最底部玩家要滚下去才看得到。
	host.move_child(column.get_parent(), 1)
	camp_caps = _extra_paragraph("")
	camp_caps.add_theme_color_override("font_color", UI.INK)
	column.add_child(camp_caps)


## 设置页的「开发测试」：重置 → 确定 → 备份可恢复。
func _build_dev_panel() -> void:
	var host := _page_content(pages.get("settings"))
	if host == null:
		return
	var column := _extra_panel(host, "开发测试")
	column.add_child(_extra_paragraph(
		"重置进度 = 把当前旅团连同存档一起换回开局状态。\n"
		+ "重置前会先写一份独立备份（不会被自动存档覆盖），随时可以用下面的按钮取回——测试阶段可以放心点。"))
	reset_button = _extra_button("重置进度（测试）…", _confirm_reset)
	column.add_child(reset_button)
	restore_button = _extra_button("恢复重置前的进度…", _confirm_restore)
	column.add_child(restore_button)
	restore_hint = _extra_paragraph("", UI.ORANGE)
	column.add_child(restore_hint)


func _build_achievement_panel() -> void:
	var host := _page_content(pages.get("settings"))
	if host == null:
		return
	var column := _extra_panel(host, "成就")
	achievement_summary = _extra_paragraph("")
	column.add_child(achievement_summary)
	column.add_child(_extra_button("查看成就列表", _show_achievements))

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
		"编队 %d/%d · 费用 %d/%d · 每轮产出 %d 金币 / %d 木材" % [presentation.party.size(),
			presentation.party_limit, int(presentation.get("party_cost", 0)),
			int(presentation.get("party_budget", 0)), camp.gold_per_tick, camp.wood_per_tick],
		"金币 %s · 木材 %s" % [_number(presentation.gold), _number(presentation.wood)],
		camp_progress.fraction, "下次产出 %.1f 秒" % camp_progress.remaining)

func _roster_tab(filter_index: int) -> void:
	roster_filter = filter_index
	refs.filter.select(filter_index)
	refs.search.text = ""
	if active_page != "roster":
		_navigate("roster")
	_refresh_roster()
	_keep_selection_visible()

func _show_codex(enabled: bool) -> void:
	expedition.visible = not enabled
	refs.codex_page.visible = enabled
	refs.window_title.text = "敌人图鉴" if enabled else "远征地图"
	window_mode.set_management_layout("panel" if enabled else "map")

func _navigate(key: String) -> void:
	if not pages.has(key) or modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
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
	# 铁锭与秘银是我们这条线加的资源（组员的顶栏只有两格），camp_dock 会在运行时补节点。
	if refs.has("iron"):
		refs.iron.text = _number(presentation.get("iron", 0))
	if refs.has("metals"):
		refs.metals.text = "%d/%d" % [int(presentation.get("metals", 0)), int(presentation.get("metal_cap", 0))]
	refs.window_level.text = "营地 Lv.%d" % presentation.camp.level
	# 编队带费用：只显示人数会让"为什么第 5 个人放不进去"变成一个谜。
	refs.dock_party.text = "成员 %d · 编队 %d/%d · 费用 %d/%d" % [presentation.roster_count,
		presentation.party.size(), presentation.party_limit,
		int(presentation.get("party_cost", 0)), int(presentation.get("party_budget", 0))]
	refs.camp_badge.text = "营地 Lv.%d · 休整中" % presentation.camp.level
	_update_floating()
	_refresh_roster()
	_refresh_details()
	_refresh_talent()
	_refresh_forge()
	_refresh_forge_materials()
	var camp: Dictionary = presentation.camp
	refs.camp_title.text = "旅团营地  Lv.%d" % camp.level
	refs.camp_income.text = "每 %d 秒自动到账\n金币 +%d    木材 +%d\n\n扩建后每 %d 秒 +%d 金币 / +%d 木材（成本每级贵 %d%%）。" % [
		int(camp.period), camp.gold_per_tick, camp.wood_per_tick, int(camp.period),
		int(camp.get("next_gold_per_tick", camp.gold_per_tick)),
		int(camp.get("next_wood_per_tick", camp.wood_per_tick)),
		int(round((float(camp.get("upgrade_rate", 1.0)) - 1.0) * 100.0))]
	# 营火有天花板了：撞到区域进度的上限时，按钮上就该写"去通关"，而不是继续报价。
	var camp_ceiling := int(presentation.get("camp_cap", 0))
	if bool(presentation.get("camp_at_cap", false)):
		refs.camp_upgrade.text = "已达本区域上限 Lv.%d · 通关后开放" % camp_ceiling
	else:
		refs.camp_upgrade.text = "扩建 · %d 金币 + %d 木材 + %d 铁锭（可至 Lv.%d）" % [
			camp.upgrade.gold, camp.upgrade.wood, int(camp.upgrade.get("iron", 0)), camp_ceiling]
	if camp_caps != null:
		camp_caps.text = "营火天花板 Lv.%d（由已通关区域决定）\n等级上限 Lv.%d（扩建后 Lv.%d）\n派遣 %d/%d 人 · 费用 %d/%d%s\n招募 %d/%d 人%s\n职业 %d/%d 种%s\n区域进度 %d/%d · 追随者 %d/%d" % [
			camp_ceiling,
			int(presentation.level_cap), int(camp.get("next_level_cap", presentation.level_cap)),
			presentation.party.size(), int(presentation.party_limit),
			int(presentation.get("party_cost", 0)), int(presentation.get("party_budget", 0)),
			_next_hint(presentation.party_next_camp, "可多派 1 人"),
			int(presentation.roster_count), int(presentation.roster_limit), _next_hint(presentation.roster_next_camp, "可多招 1 人"),
			int(presentation.get("job_count", 0)), int(presentation.job_limit), _next_hint(presentation.job_next_camp, "可多 1 种职业"),
			int(presentation.get("progress", 0)), int(presentation.get("progress_full", 0)),
			int(presentation.get("followers", 0)), int(presentation.get("duel_followers", 0))]
	if achievement_summary != null:
		var achieved: Dictionary = presentation.get("achievements", {})
		achievement_summary.text = "已达成 %d / %d。成就只记录旅程，不改动任何属性。" % [
			int(achieved.get("unlocked", 0)), int(achieved.get("total", 0))]
	if restore_button != null:
		restore_button.disabled = not restore_available
		restore_hint.text = "最近一次重置前的备份：可恢复。" if restore_available else "还没有重置备份 —— 先重置一次，这里才会亮。"
	_bind_availability(refs.camp_upgrade, refs.camp_reason, presentation.camp.action)
	expedition.set_maintenance(not bool(presentation.get("expedition_enabled", true)))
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
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var deployed: bool = owned and presentation.party.has(member_id)
		var button: Button = roster_cards[visual_id]
		var title: String = character_library.title(visual_id)
		var group: String = character_library.group_title(visual_id)
		var state := _card_state(member_id, data, owned)
		button.caption.text = title
		button.status.text = _card_status(state, data)
		# 低饱和度：没实装 / 没解锁的卡整块压成冷灰，一眼就能和"能用的"分开。
		button.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
		button.tooltip_text = title + " · " + group + "\n" + str(character_library.entries[visual_id].name) + ("" if state.is_empty() else "\n" + _card_hint(state, data))
		button.set_pressed_no_signal(selected_visual == visual_id)
		var matches: bool = query.is_empty() or (title + group + visual_id).to_lower().contains(query)
		button.visible = matches and (roster_filter == 0 or (roster_filter == 1 and owned) or (roster_filter == 2 and deployed) or (roster_filter == 3 and not owned))
		if button.visible:
			count += 1
	refs.roster_details.get_parent().visible = count > 0
	refs.selection_empty.visible = count == 0
	refs.roster_empty.visible = count == 0
	refs.roster_empty.text = "暂无已编队成员。" if roster_filter == 2 else "没有符合条件的成员。"
	refs.roster_count.text = "%d / %d" % [count, roster_cards.size()]
	refs.members_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 0)
	refs.owned_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 1)
	refs.party_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 2)
	refs.recruit_tab.set_pressed_no_signal(active_page == "roster" and roster_filter == 3)


## 筛选或搜索变了之后，如果选中的卡已经被筛掉，就跳到第一张还看得见的卡。
## 这段原来写在 _refresh_roster 里，而 _refresh_roster 每次数值刷新都会跑（工坊点卡
## 也会触发），于是"在名录里选了个已编队成员、再进工坊点别的卡"就会被悄悄打回
## 名录第一张——表现就是工坊里点角色没反应。所以它只能挂在筛选条件变更上。
func _keep_selection_visible() -> void:
	var first_visible := ""
	for visual_id in roster_cards:
		if roster_cards[visual_id].visible:
			first_visible = visual_id
			break
	if first_visible.is_empty():
		return
	if roster_cards.has(selected_visual) and roster_cards[selected_visual].visible:
		return
	selected_visual = first_visible
	if visual_members.has(first_visible):
		selected_hero = str(visual_members[first_visible])
	for id in roster_cards:
		roster_cards[id].set_pressed_no_signal(id == selected_visual)
	_refresh_details()
	_refresh_talent()
	_refresh_forge()


## 角色卡的三种状态：
##   ""              正常（已招募 / 已解锁可招募）
##   "unimplemented" 只有美术资源，还没接养成数值（卡是死的）
##   "locked"        有数值但职业锁没开
## 两种"不能用"在卡面上都画成低饱和度，区别只在状态文字上。
func _card_state(member_id: String, data: Dictionary, owned: bool) -> String:
	if owned:
		return ""
	if member_id.is_empty() or data.is_empty():
		return "unimplemented"
	if not bool(data.get("unlocked", true)):
		return "locked"
	return ""


func _card_status(state: String, data: Dictionary) -> String:
	match state:
		"unimplemented":
			return "未实装"
		"locked":
			return "未解锁"
		_:
			if bool(data.get("owned", false)):
				return "Lv.%d" % int(data.member.level)
			return "未招募" if not data.is_empty() else ""


func _card_hint(state: String, data: Dictionary) -> String:
	match state:
		"unimplemented":
			return "只有美术资源，还没有对应的养成数值。"
		"locked":
			return String(data.get("unlock_text", "尚未解锁"))
		_:
			return ""

func _refresh_details() -> void:
	if not character_library.entries.has(selected_visual):
		return
	refs.hero_portrait.set_visual(character_library, selected_visual)
	_sync_portrait_actions(refs.portrait_action)
	# 立绘跟着卡片一起变灰：卡是灰的、点开却是彩色，会让人以为解锁了。
	refs.hero_portrait.modulate = Color.WHITE
	if not visual_members.has(selected_visual):
		refs.hero_name.text = character_library.title(selected_visual)
		refs.hero_role.text = character_library.group_title(selected_visual) + " · " + str(character_library.entries[selected_visual].name)
		refs.equipment.text = "装备"
		refs.equipment.disabled = false
		refs.equipment.tooltip_text = "查看装备"
		for value in refs.stat_values.values():
			value.text = "—"
		refs.hero_skill.text = "—"
		refs.member_status.text = "未实装"
		refs.hero_portrait.modulate = LOCKED_TINT
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = "这张卡只有美术资源，还没有对应的养成数值。\n可以先看外观与兵装，属于后续要补的角色。"
		refs.upgrade.text = "尚未实装"
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = "美术素材，尚未接入养成数值"
		refs.party.visible = false
		refs.party.text = "编队"
		refs.party.disabled = true
		refs.party.tooltip_text = "尚未实装"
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
	# 职业锁：解锁条件是派生量，界面每次刷新都从快照里读"怎么解锁 / 现在到哪了"。
	if not owned and not bool(data.get("unlocked", true)):
		refs.member_status.text = "未解锁"
		refs.hero_portrait.modulate = LOCKED_TINT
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
		var owned: bool = bool(card_data.get("owned", false))
		var state := _card_state(member_id, card_data, owned)
		card.caption.text = character_library.title(visual_id)
		# 已招募的显示强化等级（工坊的主信息），其余显示为什么不能用。
		card.status.text = ("+%d" % int(card_data.member.gear)) if owned else _card_status(state, card_data)
		# 工坊与居所用同一套灰卡规则，否则同一张卡在两个页面颜色不一样。
		card.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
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
	show_modal("旅团操作指南",
		"远征：选择关卡、选择队伍，再主动开始。（战斗内核正在与组员的 PvE 分支合并，入口暂时关闭）\n"
		+ "旅团：查看技能、升级、招募与成员配置。\n"
		+ "工坊：选择成员，预览并强化装备。\n"
		+ "营地：查看产出、扩建与离线收益记录。\n\n"
		+ "四种资源：金币（升级 · 招募 · 扩建）、木材（扩建 · 游侠强化）、铁锭（扩建 · 守卫强化）、秘银（突破 · 觉醒，星台每 12 小时凝 1 枚，上限 3 枚）。\n\n"
		+ "营火没有满级：每扩建一级贵 22%，等级上限、派遣人数、招募名额、职业种类都跟着放开。\n"
		+ "开局只能派 2 人、招 4 人、用 3 种职业；营火 Lv.4 起多 1 个派遣位和 1 种职业，Lv.8 派满 4 人，Lv.12 招满 6 人 / 6 种职业。\n"
		+ "成员等级上限 = 营火等级 + 10（营火 Lv.1 时最多练到 Lv.11），升级成本每级贵 92%。\n"
		+ "Lv.5 突破、Lv.10 觉醒后可以选专精。\n\n"
		+ "1—6 切换页面；Esc 关闭／返回。")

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


func _show_achievements() -> void:
	var data: Dictionary = presentation.get("achievements", {})
	var rows: Array = data.get("rows", [])
	var lines: Array[String] = []
	for row in rows:
		var mark := "v" if bool(row.done) else "·"
		lines.append("%s  %s  —  %s（%d/%d）" % [mark, row.name, row.desc, int(row.progress), int(row.goal)])
	show_modal("成就  %d / %d" % [int(data.get("unlocked", 0)), int(data.get("total", rows.size()))],
		"成就只记录旅程，不影响战力或数值。\n\n" + "\n".join(lines))


## 容量面板上那句"（营火 Lv.8 后可多派 1 人）"；next_camp 为 -1 表示这条线已经到顶。
func _next_hint(next_camp: Variant, text: String) -> String:
	var value := int(next_camp)
	if value <= 0:
		return "（已到顶）"
	return "（营火 Lv.%d 后%s）" % [value, text]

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
