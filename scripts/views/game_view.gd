extends Control
const Motion = preload("res://scripts/views/ui_motion.gd")
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## View: display snapshots and emit user intentions; no gameplay or disk access.
const UI = preload("res://scripts/views/ui_theme.gd")
const ResourceText = preload("res://scripts/views/resource_text.gd")
const WindowMode = preload("res://scripts/views/window_mode.gd")
const CharacterLibrary = preload("res://scripts/views/character_library.gd")
## 界面只读定义表里的"常量名"（比如刷新天赋的默认价），不自己去算数值。
const Data = preload("res://scripts/models/game_data.gd")
const CharacterBrowser = preload("res://scripts/views/character_browser.gd")
const AchievementPage = preload("res://scripts/views/achievement_page.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "居所", "camp": "营地", "pvp": "对战", "settings": "设置", "achievements": "成就"}
const SCALE_OPTIONS := WindowMode.SCALE_OPTIONS
signal action_requested(action: String, id: String)
signal save_requested
signal new_game_requested
signal restore_requested
signal quit_requested
signal preferences_changed(values: Dictionary)
## 经济测试开关（测试阶段专用）：开 = 资源补满 + 收支记账。
signal economy_test_requested(enabled: bool)
## 清理"测试补给被写进存档"留下的库存（旧版本会写盘，那些档需要洗一次）。
signal economy_repair_requested
var surface_effects: Node
var motion_feedback: Node
var _resource_values := {}
var presentation: Dictionary = {}
var camp_progress := {"fraction": 0.0, "remaining": 0.0}
var window_mode := WindowMode.new()
var floating_status: PanelContainer
var dragging_camp_time := false
var camp_dock: Control
var expedition: VBoxContainer
var pages := {}
var nav := {}
var refs := {}
var roster_cards := {}
var character_library := CharacterLibrary.new(true)
var visual_members: Dictionary = {}
var selected_visual := ""
var events: Array[String] = []
var active_page := "expedition"
var management_window: Window
var dialog_window: Window
var selected_hero := ""
var roster_filter := 1
var roster_team := 0
var modal: Control
var modal_action: Callable
var modal_previous_focus: WeakRef
var offline_reward := {}
var save_status := "每 10 秒自动保存"
var save_failed := false
## 组员的每个页面都是 .tscn 写死的，我们这条线多出来的面板一律运行时挂上去，
## 免得每次合并都要在场景文件里三方对撞（见 _build_extras）。
var reset_button: Button
var restore_button: Button
var restore_hint: Label
## 经济测试的三个控件：开关、账单摘要、打开日志目录。
var economy_button: Button
var economy_open_button: Button
var economy_repair_button: Button
var economy_summary: Label
var achievement_page: VBoxContainer
var achievement_dot: Panel
var achievement_entry: Button
var restore_available := false
## 工坊的"材料栏"：合并到场景化界面时丢掉了，这里用兼容层补回来（见 _build_forge_materials）。
## 秘银也列在里面——它是货币不是材料线，只在顶栏出现的话玩家不知道去哪攒。
var forge_materials: Container
## 大厅面板：还没入队的那批人（名字/职业/天赋都是本局掷的）。
var lobby_rows: VBoxContainer
var lobby_header: Button
var lobby_signature := ""
## 居所详情里的天赋块（见 _build_talent_block）。只读：天赋随人固定，没有刷新入口。
var talent_block: VBoxContainer
var talent_rows: VBoxContainer
var talent_attempt: Label
var talent_signature := ""
## 没实装 / 没解锁的角色卡统一压成这个冷灰：饱和度掉下去，亮度也降一档，
## 但不能降到看不清是谁——玩家还是要能认出"这是哪个职业、以后会开"。
## 用 modulate 而不是灰度 shader：卡面是 Button + 子节点，shader 只作用于自身绘制，
## 盖不住里面的角色立绘；modulate 会连带子节点一起乘，才是整张卡变灰。
## 未实装 / 未解锁仅灰化角色立绘，保留纸色卡面与状态文字的对比度。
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
		pages.camp.update_progress(camp_progress)


func _ready() -> void:
	_bind_scene()
	_build_extras()
	surface_effects = preload("res://scripts/views/ui_surface_effects.gd").new()
	add_child(surface_effects)
	surface_effects.configure(self)
	motion_feedback = Motion.new()
	motion_feedback.name = "InterfaceMotion"
	add_child(motion_feedback)
	motion_feedback.configure(self, func(): return management_window.visible or dialog_window.visible)
	for browser in [refs.roster_browser, refs.enemy_gallery]:
		browser.character_presented.connect(func(): motion_feedback.reveal(browser.portrait_view))
	window_mode.layout_changed.connect(_adapt_layout)
	window_mode.configure(get_window(), management_window, dialog_window)
	window_mode.menu_action_requested.connect(handle_desktop_action)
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
	management_window.close_requested.connect(_close_management)
	refs.management_surface.input_received.connect(_handle_input)
	refs.window_title.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			window_mode.drag(management_window))
	refs.close_window.pressed.connect(_close_management)
	refs.home.pressed.connect(_return_to_camp)
	for key in nav:
		if key != "forge":nav[key].pressed.connect(_navigate.bind(key))
	_make_dock_drag_handle(refs.dock_drag)
	refs.compact_dock.pressed.connect(_set_compact.bind(true))
	refs.hide_dock.pressed.connect(_set_concealed.bind(true))
	# 真隐藏之后窗口不在了，恢复入口只剩系统托盘 —— 托盘点一下就回到营地。
	window_mode.restore_requested.connect(_set_concealed.bind(false))
	refs.save.pressed.connect(_emit_save)
	refs.quit.pressed.connect(_request_quit)
	expedition.battle_layer.visibility_changed.connect(_update_expedition_title)
	expedition.team_selection_requested.connect(func(): _open_party_management(expedition.selected_team))
	expedition.party_member_requested.connect(func(id): _open_party_management(expedition.selected_team, id))
	refs.roster_browser.lineup.team_requested.connect(_select_roster_team)
	refs.roster_browser.lineup.member_action_requested.connect(_request_party)
	refs.roster_browser.lineup.slot_requested.connect(func(id, slot):
		action_requested.emit("party_slot", "%s@%d@%d" % [id, slot, roster_team]))
	refs.roster_browser.lineup.reserve_filter_requested.connect(func(active): _filter_roster(2 if active else 1))
	refs.filter.item_selected.connect(_filter_roster)
	refs.search.text_changed.connect(func(_text): _refresh_roster(); _keep_selection_visible())
	refs.roster_browser.deployment_requested.connect(_request_party_drop)
	refs.upgrade.pressed.connect(_upgrade_selected)
	refs.forge.pressed.connect(_forge_selected)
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
	refs.roster_browser.character_selected.connect(_select_visual)
	refs.roster_browser.selection_requested.connect(_select_visual)
	refs.roster_browser.reset_requested.connect(func():
		refs.search.text = ""
		_refresh_roster()
		_keep_selection_visible())
	refs.roster_browser.material_source_requested.connect(func():
		_navigate("camp")
		pages.camp.get_node("Scroll").ensure_control_visible.call_deferred(pages.camp.materials))
	refs.roster_browser.deployed_selected.connect(_select_deployed)
	roster_cards = refs.roster_browser.cards
	for role in character_library.roles("Humans"):
		var id := str(role.id)
		refs.roster_browser.add_character(character_library, id, true)

func _connect_scene_actions(node: Node) -> void:
	if node.has_meta("game_action"):
		var action: Dictionary = node.get_meta("game_action")
		node.pressed.connect(Callable(self, action.method).bindv(action.get("arguments", [])))
	for child in node.get_children():
		_connect_scene_actions(child)


## Connect authored camp sections and compose the remaining optional panels.
func _build_extras() -> void:
	_build_lobby()
	_build_forge_materials()
	_build_talent_block()
	_bind_settings_controls()
	_build_achievement_panel()


## 居所详情里的「天赋」块：三项倍率，**只读**。
## 挂在兵装档案（Dossier）里、属性行之后——天赋本来就是"属性的来源"。
##
## 这里曾经挂过一个「刷新天赋」按钮。它是个死按钮：居所里显示的每一个人
## 都已经在旅团名册上，而 `GameModel.talent_locked()` 对已招募的人恒为真，
## 所以那个按钮永远是灰的、点了也不会有事发生。天赋在招募那一刻就定下了
## （见 game_model.gd::refresh_talent 的注释），大厅里「换一批」重掷的是
## **还没入队的那批人**的天赋，那才是唯一能改天赋的地方。
## 结论：养成界面不该展示一个不能按的按钮，按钮已删，只留读数。
func _build_talent_block() -> void:
	# 组员把旅团档案重排成 Details/Journal/Body/Scroll/Content，节点名不再是 Dossier。
	# 所以按"属性值所在的父节点"定位，不按固定名字找 —— 以后再改名也不会挂错地方。
	var stats: Dictionary = refs.get("stat_values", {})
	var anchor: Node = stats.get("interval")
	var host: Node = refs.roster_browser.journal_view.content
	if host == null:
		return
	var block := VBoxContainer.new()
	block.name = "TalentBlock"
	block.add_theme_constant_override("separation", 2)
	block.add_child(HSeparator.new())
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "天赋"
	title.theme_type_variation = "SectionLabel"
	title.add_theme_color_override("font_color", UI.ORANGE)
	heading.add_child(title)
	talent_attempt = Label.new()
	talent_attempt.mouse_filter = Control.MOUSE_FILTER_PASS
	talent_attempt.theme_type_variation = "CaptionLabel"
	talent_attempt.add_theme_color_override("font_color", UI.MUTED)
	talent_attempt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talent_attempt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	heading.add_child(talent_attempt)
	block.add_child(heading)
	talent_rows = VBoxContainer.new()
	talent_rows.add_theme_constant_override("separation", 1)
	block.add_child(talent_rows)
	host.add_child(block)
	# 放在属性行（Hp/Atk/Def/Interval）之后、技能标题之前。
	var target := host.get_child_count() - 1
	if anchor != null:
		target = host.get_node("Attributes").get_index() + 1 if host.has_node("Attributes") else mini(target, anchor.get_parent().get_index() + 1)
	host.move_child(block, maxi(0, target))
	talent_block = block


## 天赋面板刷新。三项互相独立，各自标倍率 + 档位。
## 只画读数，不做任何"重掷"——天赋在招募那一刻就固定了。
func _refresh_talent() -> void:
	if talent_block == null or presentation.is_empty():
		return
	var talent_id := str(visual_members.get(selected_visual, ""))
	var data: Dictionary = presentation.members.get(talent_id, {})
	talent_block.visible = bool(data.get("owned", false))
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
		amount.text = "%+.0f%%" % ((value-1.0)*100.0) if not is_equal_approx(value,1.0) else "标准"
		amount.tooltip_text = "成长倍率 ×%.2f · %s" % [value,String(tiers.get(key,""))]
		amount.mouse_filter = Control.MOUSE_FILTER_PASS
		amount.theme_type_variation = "CaptionLabel"
		amount.add_theme_color_override("font_color", _talent_color(value))
		row.add_child(amount)
		talent_rows.add_child(row)
	talent_attempt.text = "固定"
	talent_attempt.tooltip_text = "天赋随人：招募那一刻定下，之后终身不变；高等级也只乘在成长之上。"


## 档位配色按组员的米色纸面重挑：原来的浅金/浅绿是给深色皮肤用的，
## 压在 ded0af 上几乎看不见。现在只用"深一档的同色系"表达强弱，靠明度差辨高低。
func _talent_color(value: float) -> Color:
	if value >= 1.15:
		return Color("526448")
	if value >= 1.10:
		return Color("9a5f27")
	if value >= 1.03:
		return Color("526448")
	if value >= 1.0:
		return UI.INK
	return UI.MUTED if value>=0.95 else Color("8c5a54")


## 营地顶上的「材料栏」。工坊页并进旅团的兵装栏之后，这里是唯一能一眼看全
## 四条材料线 + 秘银的地方 —— 顶栏只有几个数字，不显示每条线的产出速度。
## 材料本来就是营地产出，挂在营地页最前面顺理成章，也不挤占旅团的立绘列。
func _build_forge_materials() -> void:
	forge_materials = pages.camp.materials


func _build_lobby() -> void:
	lobby_rows = pages.camp.visitors
	lobby_header = pages.camp.swap
	lobby_header.pressed.connect(func(): action_requested.emit("lobby", ""))
	lobby_signature = ""


func _refresh_lobby() -> void:
	if lobby_rows == null or presentation.is_empty():
		return
	var rows: Array = presentation.get("lobby", [])
	var cost := int(presentation.get("lobby_cost", Data.LOBBY_REFRESH_COST))
	var free := bool(presentation.get("lobby_free", false))
	var swap_state: Dictionary = presentation.get("lobby_refresh", {})
	if lobby_header != null:
		lobby_header.text = "刷新天赋 · 免费" if free else "刷新天赋 · %s 金币" % _number(cost)
		UI.button_icon(lobby_header,"refresh",18)
		lobby_header.disabled = rows.is_empty() or not bool(swap_state.get("ok", false))
		lobby_header.tooltip_text = str(swap_state.get("reason", "")) if not bool(swap_state.get("ok", false)) \
			else "刷新未招募来访者的天赋；正式名称与类别保持不变。已招募成员不受影响。每日首次免费，之后每次 %s 金币。" % _number(cost)
		if int(presentation.roster_count)>=int(presentation.roster_limit):
			lobby_header.tooltip_text += "\n旅团名额已满，刷新天赋不增加招募名额。"
	var signature := JSON.stringify(rows)
	if signature == lobby_signature:
		# Candidate identity can stay unchanged while money or capacity changes.
		for index in rows.size():
			var action: Button = lobby_rows.get_child(index).get_child(-1)
			_update_lobby_action(action, rows[index], int(presentation.get("recruit_cost", 0)))
		return
	var previous_rows: Array = []
	if not lobby_signature.is_empty():previous_rows = JSON.parse_string(lobby_signature)
	var changed_talents := {}
	for entry in rows:
		for previous in previous_rows:
			if str(entry.id)==str(previous.id) and entry.get("talent_tiers",{})!=previous.get("talent_tiers",{}):
				changed_talents[str(entry.id)] = true
	lobby_signature = signature
	for child in lobby_rows.get_children():
		lobby_rows.remove_child(child)
		child.queue_free()
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "旅伴已齐 · 暂无来访者"
		empty.theme_type_variation = "CaptionLabel"
		empty.add_theme_color_override("font_color", UI.MUTED)
		lobby_rows.add_child(empty)
		return
	var recruit_cost := int(presentation.get("recruit_cost", 0))
	for entry in rows:
		var card := _lobby_card(entry, recruit_cost)
		lobby_rows.add_child(card)
		if changed_talents.has(str(entry.id)):
			var talent: Label = card.get_node("Identity/Talents")
			var original_text := talent.text
			talent.add_theme_color_override("font_color",UI.GREEN)
			talent.text += " · 已更新"
			if motion_feedback != null:motion_feedback.pulse(talent)
			var clear_highlight := Timer.new()
			clear_highlight.one_shot = true
			clear_highlight.wait_time = 2.5
			talent.add_child(clear_highlight)
			clear_highlight.timeout.connect(func():
				talent.text=original_text
				talent.add_theme_color_override("font_color",UI.MUTED)
				clear_highlight.queue_free())
			clear_highlight.start()


## 一张新人卡：左边是"这个人是谁 + 天赋三档"，右边是招募按钮。
## 天赋写成三档的名字（普通/良好/出众），不写小数点 —— 档位是离散的，
## 玩家要能一眼看出"这个人体质出众"，而不是去比 1.05 和 1.12。
func _lobby_card(entry: Dictionary, cost: int) -> Control:
	var hero: Dictionary = entry.get("hero", {})
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 10)
	var portrait := preload("res://scripts/views/character_card_cover.gd").new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var visual := str(hero.get("visual_id",""))
	var cover_path := "res://assets/ui/cards/humans/"+visual.trim_prefix("Humans/").replace("/","_").to_lower()+".png"
	if visual.begins_with("Humans/") and ResourceLoader.exists(cover_path):
		portrait.texture = load(cover_path)
		var inspect := Button.new()
		inspect.name = "Inspect"
		inspect.theme_type_variation = "QuietButton"
		inspect.custom_minimum_size = Vector2(36,48)
		inspect.tooltip_text = "查看%s档案 · %s" % [hero.get("name",""),hero.get("job","")]
		inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		inspect.pressed.connect(_inspect_lobby_candidate.bind(str(entry.id)))
		card.add_child(inspect)
		inspect.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		portrait.offset_left=2;portrait.offset_right=-2
		portrait.offset_top=2;portrait.offset_bottom=-2
	var text := VBoxContainer.new()
	text.name = "Identity"
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 1)
	card.add_child(text)
	var title := Label.new()
	title.text = String(hero.get("name", "?"))
	title.tooltip_text = "%s · %s" % [hero.get("job",""),hero.get("role","")]
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.theme_type_variation = "BodyLabel"
	title.add_theme_color_override("font_color", UI.INK)
	text.add_child(title)
	var tiers: Dictionary = entry.get("talent_tiers", {})
	var talent := Label.new()
	talent.name = "Talents"
	talent.text = "体质 %s · 力量 %s · 敏捷 %s" % [
		String(tiers.get("hp", "")), String(tiers.get("atk", "")), String(tiers.get("spd", ""))]
	talent.theme_type_variation = "CaptionLabel"
	talent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	talent.add_theme_color_override("font_color", UI.MUTED)
	var highlights: Array[String] = []
	for key in ["hp","atk","spd"]:
		if str(tiers.get(key,"普通")) != "普通":
			highlights.append({"hp":"体质","atk":"力量","spd":"敏捷"}[key]+str(tiers[key]))
	talent.tooltip_text = talent.text
	talent.mouse_filter = Control.MOUSE_FILTER_PASS
	talent.text = " · ".join(highlights) if not highlights.is_empty() else "天赋均衡"
	text.add_child(talent)
	var availability := Label.new()
	availability.theme_type_variation = "CaptionLabel"
	availability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	availability.add_theme_color_override("font_color",UI.ORANGE)
	text.add_child(availability)
	var action := Button.new()
	action.name = "Recruit"
	action.set_meta("availability_label",availability)
	action.theme_type_variation = &"CaptionQuietButton"
	UI.button_icon(action,"coin",18)
	_update_lobby_action(action, entry, cost)
	# 招募就是普通的 recruit 动作，走的是同一条 _perform 通路，不另开一套规则。
	action.pressed.connect(func(): action_requested.emit("recruit", String(entry.get("id", ""))))
	card.add_child(action)
	return card


func _inspect_lobby_candidate(id: String) -> void:
	# Inspect the exact slot offered here, including its current talents.
	refs.search.text = ""
	pages.roster.show_monsters(false)
	_filter_roster(0)
	_select_hero(id)
	_navigate("roster")
	refs.roster_browser.journal_tabs.current_tab = 0


func _update_lobby_action(action: Button, entry: Dictionary, cost: int) -> void:
	var id := str(entry.get("id", ""))
	var offer: Dictionary = presentation.get("members", {}).get(id, {}).get("actions", {}).get("recruit", {})
	var unlocked := bool(entry.get("unlocked", false))
	action.text = "招募 · %s" % _number(int(offer.get("cost", cost))) if unlocked else "未解锁"
	action.disabled = not bool(offer.get("ok", false))
	if action.disabled:
		action.tooltip_text = str(offer.get("reason", entry.get("unlock_text", "当前无法招募")))
	else:
		action.tooltip_text = "%s 加入旅团后，营地开始产出对应的职业材料。" % str(entry.get("hero", {}).get("name", ""))
	if action.has_meta("availability_label"):
		var explanation: Label = action.get_meta("availability_label")
		var shared_capacity := int(presentation.roster_count)>=int(presentation.roster_limit)
		var shared_gold := int(presentation.get("gold",0))<int(presentation.get("recruit_cost",0))
		explanation.text = action.tooltip_text.replace("营火","本阵")
		explanation.visible = action.disabled and (not unlocked or (not shared_capacity and not shared_gold))


## 材料栏只在内容真的变了才重建：_refresh 会被每次数值推送触发，
## 逐帧 new/queue_free 一批节点既浪费也会让布局抖。
func _refresh_forge_materials() -> void:
	if forge_materials != null and not presentation.is_empty():
		pages.camp.present_materials(presentation)


func _bind_settings_controls() -> void:
	# Scene-authored controls keep one source of truth and one command binding.
	var slider: HSlider = refs.camp_time
	slider.drag_started.connect(func():
		dragging_camp_time = true
		camp_dock.preview_clock(int(slider.value)))
	slider.value_changed.connect(_preview_camp_time)
	slider.drag_ended.connect(func(_changed): _finish_camp_time_drag())
	slider.visibility_changed.connect(func():
		if not slider.is_visible_in_tree(): _finish_camp_time_drag())
	management_window.focus_exited.connect(_finish_camp_time_drag)
	camp_dock.clock_updated.connect(_display_camp_time)
	camp_dock.environment_changed.connect(_display_conditions)
	pages.settings.date_chosen.connect(func(date):
		camp_dock.set_calendar_date(date)
		_save_settings())
	pages.settings.climate_chosen.connect(_set_climate)
	refs.thunder.toggled.connect(func(enabled: bool):
		camp_dock.set_thunder_enabled(enabled)
		_save_settings())
	pages.settings.temperature_previewed.connect(func(degrees: int):
		camp_dock.calendar.overrides.temperature = degrees
		camp_dock.refresh_environment())
	pages.settings.atmosphere_chosen.connect(func(channel: String, value: Variant):
		if value == null:
			camp_dock.calendar.overrides.erase(channel)
		else:
			camp_dock.calendar.overrides[channel] = value
		camp_dock.refresh_environment()
		_save_settings())
	pages.settings.developer_changed.connect(func(enabled):
		if not enabled:
			camp_dock.calendar.overrides.clear()
			_set_climate(-1, -1)
		else:
			_save_settings())
	camp_dock.refresh_environment()
	reset_button=refs.reset_progress
	restore_button=refs.restore_progress
	restore_hint=refs.restore_hint
	economy_button=refs.economy_toggle
	economy_open_button=refs.economy_log
	economy_repair_button=refs.economy_repair
	economy_summary=refs.economy_summary
	economy_repair_button.tooltip_text="移除残留测试补给，并按真实数值重算成就。"


func _set_climate(season: int, weather: int) -> void:
	camp_dock.calendar.season_override = season
	camp_dock.calendar.weather_override = weather
	camp_dock.refresh_environment()
	_save_settings()

func _display_conditions(state: Dictionary) -> void:
	pages.settings.show_conditions(state, camp_dock.calendar.season_override, camp_dock.calendar.weather_override)

func _display_camp_time(minute: int) -> void:
	refs.camp_time.set_value_no_signal(minute)
	refs.camp_time_label.text = "%02d:%02d" % [minute / 60, minute % 60]
	pages.settings.show_time(refs.camp_time_label.text, camp_dock.temperature)
	pages.settings.show_atmosphere(camp_dock.calendar.overrides, camp_dock.wind, camp_dock.weather.target_rates, camp_dock.temperature)

func _preview_camp_time(value: float) -> void:
	if not pages.settings.advanced_open:
		return
	camp_dock.preview_clock(int(value))
	# A track click can emit value_changed before drag_started. Keyboard edits
	# have no drag signals, so commit after the input event has finished.
	_commit_camp_time.call_deferred()

func _finish_camp_time_drag() -> void:
	dragging_camp_time = false
	_commit_camp_time()

func _commit_camp_time() -> void:
	if dragging_camp_time or camp_dock.preview_minute < 0:
		return
	camp_dock.resume_clock()
	_save_settings()

func _repair_economy() -> void:
	economy_repair_requested.emit()


func _toggle_economy_test() -> void:
	# 视图不持有模型：只发意图，改状态由控制器做，回读走快照。
	var current: Dictionary = presentation.get("economy", {})
	economy_test_requested.emit(not bool(current.get("test_mode", false)))


func _open_economy_log() -> void:
	if DisplayServer.get_name() == "headless":
		return
	OS.shell_open(ProjectSettings.globalize_path("user://"))


func _refresh_economy_panel() -> void:
	if economy_button == null or economy_summary == null:
		return
	var data: Dictionary = presentation.get("economy", {})
	var enabled := bool(data.get("test_mode", false))
	economy_button.text = "经济测试：%s" % ("开启" if enabled else "关闭")
	economy_button.theme_type_variation="PrimaryButton" if enabled else "QuietButton"
	if economy_repair_button != null:
		# 没有脏痕迹时按钮就是灰的：让"要不要点"变成看得见的事实，而不是点了才知道。
		economy_repair_button.disabled = enabled or not bool(data.get("pollution", false))
	var body := String(data.get("summary", "经济测试未开启。"))
	var path := String(data.get("path", ""))
	if not path.is_empty():
		body += "\n" + path
	economy_summary.text = body


func _build_achievement_panel() -> void:
	achievement_page = AchievementPage.new()
	achievement_page.name = "AchievementPage"
	achievement_page.theme = refs.management.theme
	achievement_page.visible = false
	pages.settings.get_parent().add_child(achievement_page)
	pages["achievements"] = achievement_page
	achievement_entry = nav.achievements
	achievement_dot = achievement_entry.get_node("Plaque/Content/Caption/PendingReward")
	achievement_page.claim_requested.connect(func(id: String): action_requested.emit("claim_achievement", id))

func _refresh_achievements() -> void:
	var data: Dictionary = presentation.get("achievements", {})
	achievement_page.render(data)
	var pending := int(data.get("pending_count", 0))
	achievement_dot.visible = pending > 0
	var hint := " · %d 项奖励待领取" % pending if pending > 0 else ""
	achievement_entry.tooltip_text = "功绩阁 · 已解锁 %d / %d%s · 快捷键 6" % [int(data.get("unlocked", 0)), int(data.get("total", 0)), hint]

func _emit_save() -> void:
	save_requested.emit()

func _close_management() -> void:
	if not modal.visible and active_page == "expedition":
		expedition.close_requested.emit()
	_return_to_camp()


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
	if window_mode.is_hidden_to_tray():
		return
	if window_mode.concealed:
		refs.restore_dock.grab_focus()
	elif window_mode.compact:
		floating_status.expand_button.grab_focus()
	else:
		refs.home.grab_focus()

func _update_floating() -> void:
	var camp: Dictionary = presentation.camp
	# 浮窗只有一行：两队各占一格"人数/上限"，费用放 tooltip，免得挤成天书。
	var teams: Array = presentation.get("teams", [])
	var first: Dictionary = teams[0] if teams.size() > 0 else {}
	var second: Dictionary = teams[1] if teams.size() > 1 else {}
	var party_label := "一队 %d/%d" % [int(first.get("count", presentation.party.size())),
		int(first.get("cap", presentation.party_limit))]
	if not second.is_empty():
		party_label += " · 二队 %d/%d" % [int(second.get("count", 0)), int(second.get("cap", 0))]
	floating_status.set_camp_status(
		party_label,
		"金币 %s · 木材 %s" % [ResourceText.compact_amount(int(presentation.gold)), ResourceText.compact_amount(int(presentation.wood))],
		camp_progress.fraction, "下次产出 %d 秒" % ceili(maxf(0.0, float(camp_progress.remaining))),
		"金币 %s · 木材 %s" % [ResourceText._exact_amount(int(presentation.gold)), ResourceText._exact_amount(int(presentation.wood))],
		"金币 +%d    木材 +%d" % [camp.gold_per_tick, camp.wood_per_tick])
	# 费用是"编队预算"，不是资源，放不进资源行的 tooltip。浮窗只有标题能挂说明，
	# 而 _render() 会在 set_camp_status 里把 heading.tooltip_text 重置成标题本身，
	# 所以必须放在调用之后。两队的费用都列出来 —— 浮窗是唯一能同时看到两队的窗口。
	floating_status.heading.tooltip_text = "一队费用 %d/%d · 二队费用 %d/%d\n点击标题展开完整面板。" % [
		int(first.get("cost", 0)), int(first.get("budget", 0)),
		int(second.get("cost", 0)), int(second.get("budget", 0))]

func _filter_roster(index: int) -> void:
	roster_filter = clampi(index, 0, 2)
	refs.filter.select(mini(roster_filter, 1))
	refs.search.text = ""
	_refresh_roster()
	_keep_selection_visible()

func _select_roster_team(team: int) -> void:
	roster_team = clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	_refresh_roster()


func _open_party_management(team: int, member_id: String = "") -> void:
	if modal.visible:return
	roster_team = team
	pages.roster.show_monsters(false)
	_filter_roster(1)
	_navigate("roster")
	if not member_id.is_empty():_select_deployed(member_id)

## 编队条传下来的是**槽位号**（knight / cleric…），而旅团网格是"一个立绘一张卡"。
## 所以先翻译成立绘再选卡：直接拿槽位号去查 roster_cards 会拿到空值，
## 表现就是"点了没反应"（虚假按钮）。翻不到（这个人没接素材）就按槽位选，
## 至少右侧详情会切到他自己。
func _select_deployed(id: String) -> void:
	var visual := ""
	if roster_cards.has(id):
		visual = id
	else:
		for key in visual_members:
			if str(visual_members[key]) == id:
				visual = str(key)
				break
	if visual.is_empty() or not roster_cards.has(visual):
		_filter_roster(1)
		_select_hero(id)
		return
	_filter_roster(1)
	_select_visual(visual)
	refs.roster_scroll.ensure_control_visible(roster_cards[visual])

func _update_expedition_title() -> void:
	if active_page == "expedition":
		refs.window_title.text = "远征战场" if expedition.battle_running else "远征地图"
		_compact_roster_header(true, expedition.battle_running)

func _navigate(key: String) -> void:
	# Equipment belongs to the residence; the smith building is reserved.
	if key == "forge":
		return
	if not pages.has(key) or modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
	var page_changed := active_page != key or not management_window.visible
	active_page = key
	nav.forge.set_pressed_no_signal(false)
	management_window.title = "远征旅团 · " + PAGE_NAMES.get(key, "管理")
	refs.window_title.text = {"roster": "居所", "camp": "本阵", "expedition": "远征地图", "pvp": "竞技场", "settings": "设置", "achievements": "功绩"}[key]
	_compact_roster_header(key in ["roster","camp","achievements","expedition","settings","pvp"])
	if key == "expedition":
		_update_expedition_title()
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
	if motion_feedback != null and page_changed:
		motion_feedback.reveal(pages[key])
	refs.management_surface.grab_focus()
	if key == "achievements" and page_changed:
		achievement_page.show_pending_reward()
	if key == "expedition" and expedition.battle_layer.settle_panel.is_visible_in_tree():
		expedition.battle_layer.settle_map_button.grab_focus()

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
	camp_dock.present_resources(presentation)
	_update_floating()
	_refresh_roster()
	_refresh_details()
	_refresh_talent()
	_refresh_lobby()
	_refresh_forge_materials()
	_refresh_equipment()
	_refresh_economy_panel()
	_bind_availability(refs.camp_upgrade, refs.camp_reason, presentation.camp.action)
	pages.camp.present(presentation)
	pages.camp.update_progress(camp_progress)
	camp_dock.set_headquarters_level(int(presentation.camp.level))
	# 成就改成主分支独立的一页（功绩阁），这里只负责把页面数据刷新一遍。
	_refresh_achievements()
	if restore_button != null:
		restore_button.disabled = not restore_available
		restore_hint.text = "已找到上次旅团的备份，可恢复至重新启程前的状态。" if restore_available else "尚无可恢复的备份。开始新旅团时会自动创建。"
	expedition.set_maintenance(not bool(presentation.get("expedition_enabled", true)))
	expedition.present_party(presentation)
	var names: Array[String] = []
	for id in presentation.party:
		var hero: Dictionary = presentation.members[id].hero
		names.append(str(hero.name) + " · " + str(hero.job))
	var party_description := "  /  ".join(names) if not names.is_empty() else "尚未安排出战成员。前往居所，将成员加入编队。"
	refs.pvp_party.text = "出战 %d / %d 人\n%s" % [presentation.party.size(), presentation.party_limit, party_description]
	_refresh_save_status()
	_animate_resource_changes()

func _animate_resource_changes() -> void:
	var amounts: Dictionary = camp_dock.resource_amounts(presentation)
	for key in amounts:
		var amount := int(amounts[key])
		if motion_feedback != null and _resource_values.has(key) and _resource_values[key] != amount:
			if refs.has(key):
				motion_feedback.pulse(refs[key])
			if refs.has(key + "_icon"):
				motion_feedback.pulse(refs[key + "_icon"])
		_resource_values[key] = amount

func _refresh_roster() -> void:
	if not refs.has("search"):
		return
	var count := 0
	# 筛选把当前选中的人筛掉时，要把选中项挪到第一个看得见的人身上。
	var query: String = refs.search.text.strip_edges().to_lower()
	for visual_id in roster_cards:
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var button: Button = roster_cards[visual_id]
		var title: String = character_library.title(visual_id)
		var group: String = character_library.group_title(visual_id)
		var state := _card_state(member_id, data, owned)
		# 所有名录卡片只显示 sprite_list 中的正式名称。
		button.caption.text = title
		button.set_status(_card_status(state, data))
		# 只压低立绘饱和度，保留纸色卡面与可读的状态文字。
		button.member_id = member_id
		button.owned = owned
		button.preview.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
		button.cover.modulate = button.preview.modulate
		# tooltip 也不许出现第二套职业名：已实装的成员只写"名字 · 职业"，
		# 素材名（圣骑 / 统帅）只留给还没有养成数值的占位卡。
		if not member_id.is_empty():
			var row: Dictionary = data.get("hero", {})
			button.tooltip_text = "%s · %s \n%s%s" % [String(row.get("name", title)),
				String(row.get("job", "")), String(row.get("detail", "")),
				"" if state.is_empty() else "\n" + _card_hint(state, data)]
		else:
			button.tooltip_text = title + " · " + group + "\n" + str(character_library.entries[visual_id].name)
		button.set_pressed_no_signal(selected_visual == visual_id)
		# 名录只显示正式名，搜索仍支持名称、类别和英文 ID。
		# 注意必须显式标 String —— 拼接里有 Variant，`:=` 会推不出类型、整个脚本编译失败。
		var haystack: String = title + group + str(visual_id)
		if not member_id.is_empty():
			var hero_search: Dictionary = data.get("hero", {})
			haystack += String(hero_search.get("name", "")) + String(hero_search.get("job", ""))
		var matches: bool = query.is_empty() or haystack.to_lower().contains(query)
		button.visible = matches and (roster_filter == 0 or (owned and (
			roster_filter == 1 or _member_team(member_id) < 0)))
		if button.visible:
			count += 1
	refs.roster_browser.set_has_results(count > 0)
	refs.selection_empty.visible = count == 0
	refs.roster_empty.visible = false
	refs.roster_empty.text = "没有符合条件的成员。"
	refs.roster_count.text = "%d 人" % count
	refs.roster_count.tooltip_text = "当前筛选显示 %d 人 · 图录共 %d 种外观" % [count,roster_cards.size()]
	refs.roster_count.mouse_filter = Control.MOUSE_FILTER_PASS
	refs.roster_browser.update_page_number(selected_visual)
	var teams: Array = presentation.get("teams", [])
	var team_row: Dictionary = teams[roster_team] if roster_team < teams.size() else {}
	var fallback: Array = presentation.party if roster_team == 0 else []
	var deployed_entries: Array = []
	for member_id in team_row.get("ids", fallback):
		var visual := ""
		for id in visual_members:
			if visual_members[id] == member_id:
				visual = str(id)
				break
		# 编队与居所使用同一套正式名和类别；交互仍由存档槽位 id 标识。
		var hero_row: Dictionary = presentation.members.get(member_id, {}).get("hero", {})
		deployed_entries.append({"id": member_id, "visual": visual,
			"name": str(hero_row.get("name", member_id)), "job": str(hero_row.get("job", "")), "level": int(presentation.members.get(member_id,{}).get("member",{}).get("level",1))})
	var offers := {}
	for id in presentation.members:
		if presentation.members[id].get("owned", false):
			offers[str(id)] = _party_offer(str(id), roster_team)
	refs.roster_browser.lineup.offers = offers
	var deployed_ids: Array = []
	for row in teams:
		deployed_ids.append_array(row.get("ids", []))
	if teams.is_empty():
		deployed_ids = presentation.party.duplicate()
	refs.roster_browser.index_view.deployed_ids = deployed_ids
	var recall_offers := {}
	for id in deployed_ids:
		recall_offers[id] = _party_offer(str(id), _member_team(str(id)))
	refs.roster_browser.index_view.party_offers = recall_offers
	var lineup = refs.roster_browser.lineup
	lineup.present(deployed_entries, int(team_row.get("cap", presentation.party_limit)), selected_visual)
	var lineup_member := str(visual_members.get(selected_visual, ""))
	lineup.present_teams(teams, roster_team, lineup_member, offers.has(lineup_member))
	lineup.reserve_filter.set_pressed_no_signal(roster_filter == 2)
	lineup.reserve_filter.text = "退出待命" if roster_filter == 2 else "待命"
	refs.roster_browser.adapt_layout()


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
	_refresh_equipment()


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


## 这个人在哪一队（"" = 没出战）。两队并行之后"是否出战"不再是一个布尔量：
## 只说"出战"会让玩家以为居所里那条出阵位就是他唯一的编制。
func _team_label_of(id: String) -> String:
	for row in presentation.get("teams", []):
		if Array(row.get("ids", [])).has(id):
			return str(row.get("label", ""))
	if presentation.party.has(id):
		return "一队"
	return ""


func _card_status(state: String, data: Dictionary) -> String:
	match state:
		"unimplemented":
			return "未实装"
		"locked":
			return "未解锁"
		_:
			if bool(data.get("owned", false)):
				var team_label := _team_label_of(str(data.hero.id))
				return "Lv.%d%s" % [int(data.member.level),
					(" · " + team_label) if not team_label.is_empty() else ""]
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
	refs.roster_browser.show_character(character_library, selected_visual)
	refs.training_title.text = "修习"
	# 立绘跟着卡片一起变灰：卡是灰的、点开却是彩色，会让人以为解锁了。
	refs.hero_portrait.modulate = Color.WHITE
	if not visual_members.has(selected_visual):
		UI.button_icon(refs.upgrade, "lock")
		refs.hero_name.text = character_library.title(selected_visual)
		refs.hero_role.text = character_library.group_title(selected_visual) + "\n外观预览"
		refs.roster_browser.level_badge.hide()
		for value in refs.stat_values.values():
			value.text = "—"
		refs.hero_skill.set_description("—")
		refs.member_status.text = "未实装"
		refs.hero_portrait.modulate = LOCKED_TINT
		refs.upgrade_preview.text = ""
		refs.hero_reason.text = "仅供外观预览，养成尚未开放。"
		refs.upgrade.text = "尚未实装"
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = "美术素材，尚未接入养成数值"
		return
	selected_hero = str(visual_members[selected_visual])
	var data: Dictionary = presentation.members[selected_hero]
	var hero: Dictionary = data.hero
	var member: Dictionary = data.member
	var owned: bool = data.owned
	UI.button_icon(refs.upgrade, "upgrade" if owned else ("recruit" if bool(data.get("unlocked", true)) else "lock"))
	refs.training_title.text = "修习 · Lv.%d" % int(member.level) if owned else "邀请入团"
	var stats: Dictionary = data.stats
	refs.hero_name.text = str(hero.name)
	refs.hero_role.text = "%s · %s" % [hero.job,str(hero.role).replace(" · ","")] if str(hero.job)!=str(hero.name) else str(hero.role).replace(" · ","")
	refs.roster_browser.level_badge.visible = owned
	refs.roster_browser.level_badge.set_level(int(member.get("level", 1)))
	for attribute in refs.stat_values:
		refs.stat_values[attribute].text = "%.2f 秒" % stats[attribute] if attribute == "interval" else str(int(stats[attribute]))
	var team_label := _team_label_of(selected_hero)
	refs.member_status.text = ("已编队 · " + team_label) if not team_label.is_empty() else ("待命" if owned else "未招募")
	refs.hero_skill.set_description("%s\n%s" % [hero.skill, hero.detail])
	# 职业锁：解锁条件是派生量，界面每次刷新都从快照里读"怎么解锁 / 现在到哪了"。
	if not owned and not bool(data.get("unlocked", true)):
		refs.member_status.text = "未解锁"
		refs.hero_portrait.modulate = LOCKED_TINT
		refs.upgrade.text = "未解锁"
		UI.button_icon(refs.upgrade, "lock")
		refs.upgrade.disabled = true
		refs.upgrade.tooltip_text = String(data.unlock_text)
		refs.upgrade_preview.text = "条件满足后即可招募。"
		refs.hero_reason.text = "%s\n%s\n加入后营地开始产出%s。" % [
			String(data.unlock_text), String(data.unlock_hint), String(data.material_name)]
		return
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = "升至 %d 级" % (int(member.level)+1) if owned else "招募武者"
	if owned and data.level_at_limit:
		# 撞的是营火硬墙还是绝对上限，按钮上就要说清楚——不然玩家会以为角色练到头了。
		var wall := int(data.get("level_cap", 40))
		var ceiling := int(presentation.get("level_cap_max", 40))
		refs.upgrade.text = "已满级" if wall >= ceiling else "当前修习已满" if bool(presentation.get("camp_at_maximum",false)) else "扩建营火以继续修习"
	refs.upgrade_preview.text = "费用  金币 %s" % _number(int(available.cost)) if not (owned and data.level_at_limit) else ""
	_bind_availability(refs.upgrade, refs.hero_reason, available)

func _refresh_equipment() -> void:
	# Hidden subtitle labels may keep the same minimum size after a new selection.
	refs.roster_browser._sync_identity()
	refs.upgrade_preview.set_value(refs.upgrade_preview.text)
	refs.hero_reason.set_value(refs.hero_reason.text)
	refs.upgrade.tooltip_text=refs.hero_reason.source_text+"\n"+refs.upgrade_preview.source_text
	var id := str(visual_members.get(selected_visual, ""))
	var data: Dictionary = presentation.members.get(id, {})
	refs.gear_panel.visible = bool(data.get("owned", false))
	if not refs.gear_panel.visible:
		refs.forge.disabled = true
		refs.roster_browser.present_growth(data,int(presentation.get("gold",0)))
		return
	refs.gear_title.text = "兵装 · +%d" % int(data.member.gear)
	var offer: Dictionary = data.actions.forge
	if not data.gear_at_limit:
		refs.forge_preview.text = "费用  金币 %s · %s %s" % [
			_number(int(offer.gold_cost)), str(data.material_name), _number(int(offer.cost))]
	else:
		refs.forge_preview.text = ""
	refs.forge.text = "强化至 +%d" % (int(data.member.gear)+1) if not data.gear_at_limit else "兵装已满级"
	_bind_availability(refs.forge, refs.forge_reason, offer)
	refs.forge_reason.visible = not data.gear_at_limit and not refs.forge_reason.text.is_empty()
	refs.forge_preview.set_value(refs.forge_preview.text)
	refs.forge_reason.set_value(refs.forge_reason.text)
	refs.roster_browser.present_growth(data,int(presentation.get("gold",0)))

func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	action_requested.emit("forge", str(visual_members[selected_visual]))

func _growth_preview(growth: Dictionary) -> String:
	return "下级：生命 +%s · 攻击 +%s · 防御 +%s" % [
		_number(int(growth.hp)), _number(int(growth.atk)), _number(int(growth.def))]

func _bind_availability(button: Button, reason: Control, result: Dictionary) -> void:
	button.disabled = not result.ok
	button.tooltip_text = str(result.reason)
	reason.text = str(result.reason)

func _upgrade_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	_perform("upgrade" if presentation.members[selected_hero].owned else "recruit")

func _perform(action: String) -> void:
	action_requested.emit(action, selected_hero)

func _member_team(id: String) -> int:
	var teams: Array = presentation.get("teams", [])
	for index in teams.size():
		if Array(teams[index].get("ids", [])).has(id):
			return index
	return 0 if presentation.party.has(id) else -1


func _party_offer(id: String, team: int) -> Dictionary:
	var member: Dictionary = presentation.members.get(id, {})
	var offers: Array = member.get("party_offers", [])
	if team >= 0 and team < offers.size():
		return offers[team]
	return member.get("actions", {}).get("party", {}) if team == 0 else {}


func _request_party_drop(id: String, deployed: bool) -> void:
	if modal.visible or not bool(presentation.members.get(id, {}).get("owned", false)):
		return
	var current := _member_team(id)
	if (deployed and current == roster_team) or (not deployed and current < 0):
		return
	var team := roster_team if deployed else current
	var offer := _party_offer(id, team)
	if not bool(offer.get("ok", false)):
		show_message(str(offer.get("reason", "无法调整队伍")))
		return
	action_requested.emit("party", id if team == 0 else "%s@%d" % [id, team])


func _request_party(id: String) -> void:
	_request_party_drop(id, _member_team(id) != roster_team)


func show_modal(title: String, body: String, accept := "知道了", callback := Callable(), cancel := false, receipt := false) -> void:
	refs.offline_receipt.visible = receipt
	refs.modal_body.visible = not receipt
	UI.Typography.apply(refs.modal_title, &"heading" if receipt else &"display")
	if receipt:
		refs.offline_receipt.present(offline_reward)
	if not modal.visible:
		var source_window := management_window if management_window.visible else get_window()
		var focused := source_window.gui_get_focus_owner()
		modal_previous_focus = weakref(focused) if focused != null else null
	refs.modal_scroll.scroll_vertical = 0
	refs.modal_title.text = title
	refs.modal_body.set_description(body)
	refs.modal_ok.text = accept
	refs.modal_cancel.text = "取消"
	refs.modal_cancel.visible = cancel
	modal_action = callback
	modal.visible = true
	dialog_window.title = title
	refs.dock_blocker.show()
	refs.management_blocker.show()
	window_mode.open_dialog(get_window(), management_window, dialog_window, refs.offline_receipt.preferred_canvas_size() if receipt else window_mode.Layout.DIALOG_SIZE)
	if receipt:refs.offline_receipt.play_intro.call_deferred()
	if motion_feedback != null:
		motion_feedback.reveal(modal.get_node("MarginContainer"), 0.14)
	for control in find_children("*", "Control", true, false):
		if not modal.is_ancestor_of(control) and control.focus_mode != Control.FOCUS_NONE and not control.has_meta("previous_focus_mode"):
			control.set_meta("previous_focus_mode", control.focus_mode)
			control.focus_mode = Control.FOCUS_NONE
	if cancel:
		refs.modal_cancel.grab_focus()
	else:
		refs.modal_ok.grab_focus()

func _close_modal() -> void:
	refs.offline_receipt.finish_animation()
	modal.visible = false
	dialog_window.hide()
	refs.dock_blocker.hide()
	refs.management_blocker.hide()
	modal_action = Callable()
	for control in find_children("*", "Control", true, false):
		if control.has_meta("previous_focus_mode"):
			control.focus_mode = control.get_meta("previous_focus_mode")
			control.remove_meta("previous_focus_mode")
	if management_window.visible:
		management_window.call_deferred("grab_focus")
		refs.management_surface.grab_focus()
	else:
		get_window().call_deferred("grab_focus")
		_focus_dock()
	var previous: Control = modal_previous_focus.get_ref() if modal_previous_focus != null else null
	modal_previous_focus = null
	if is_instance_valid(previous) and previous.is_visible_in_tree() and previous.focus_mode != Control.FOCUS_NONE:
		if not previous is BaseButton or not previous.disabled:
			previous.grab_focus()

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
		"远征：在地图上点一处关卡，点「编队」将角色拖入出征位，再点出征按钮。打完会按波数自动重复，想换关随时点别的钉子。\n"
		+ "旅团可以同时派两支队伍出征：底部先选一队/二队，再点关卡、出征。两队成员不能重复，也不能打同一关；出征后你仍然站在地图上，顶部会多出那一队的战斗标签，点标签才切进战场。\n"
		+ "「选择队伍」不是摆设 —— 它会把你切到旅团整备，远征沿用那边的出阵名单。\n"
		+ "居所左上角可切换人物和怪物。点人物卡查看档案、修习或调整兵装，点怪物卡查看战斗属性和招式。\n拖动已加入旅团的角色卡到出阵槽上阵；将槽位成员拖回左侧名录即可撤下。拖放后立即生效，不会启动战斗。\n"
		+ "大厅：营地页上那一栏是还没入队的新人，全部可招 —— 点「招募」入队，点「换一批」换掉名字与天赋（职业由旅团缺哪几行决定，不会变）。天赋在入队那一刻定型，之后换大厅也不会变。\n"
		+ "兵装建筑暂未开放，装备操作统一从居所进入。\n"
		+ "营地：查看产出、扩建与离线收益记录。\n"
		+ "竞技场：房间对战还没接入，这一页只放着你的出战名单，不放按不动的假按钮。\n\n"
		+ "四种资源：金币（升级 · 招募 · 扩建）、木材（扩建 · 神射手强化）、铁锭（扩建 · 铁卫强化）、秘银（突破 · 觉醒，星台每 12 小时凝 1 枚，上限 3 枚）。\n\n"
		+ "营火没有满级，但有两道闸：一是**每级贵 70%**（Lv.11 之后放缓到 35%，否则后段根本爬不上去）；二是**天花板**，由已通关区域数决定（12 / 21 / 30），想继续扩建就得先打赢该区域的第 5 关。等级上限、派遣人数、招募名额、职业种类都跟着营火等级放开。\n"
		+ "开局只能派 2 人、招 4 人、用 4 种职业；营火每 4 级多开 1 个派遣位和 1 种职业（Lv.12 派满 5 人、Lv.8 满 6 种职业），每 5 级多 1 个招募名额（Lv.30 招满 10 人，12 人是留给以后扩区域的天花板）。\n"
		+ "成员等级上限 = 营火等级 + 10（营火 Lv.1 时最多练到 Lv.11），升级成本每级贵 92%。\n"
		+ "Lv.5 突破、Lv.10 觉醒后可以选专精。\n\n"
		+ "1—6 切换页面；Esc 关闭／返回。")

func show_offline() -> void:
	show_modal("离线收益", "", "继续旅程", Callable(), false, true)

func _confirm_new_game() -> void:
	_confirm_reset()

## 测试期的「重置进度」：两步确认（点按钮 → 确定重置），重置前的进度会被单独备份。
## 备份文件名带时间戳，不会被每 10 秒的自动存档覆盖，所以「恢复」永远找得回来。
func _confirm_reset() -> void:
	show_modal("确定重置吗？",
		"重置会把一切换回开局状态：金币、木材、材料、秘银、角色等级与强化、营火等级、招募记录、成就与远征进度。\n\n连大厅里的人都换一批 —— 名字、职业、天赋全部重新掷。天赋跟着角色走，角色随重置消失，所以上一局刷到的天赋不会留下。\n\n重置前会自动写一份独立备份（不会被自动存档覆盖），可以随时用「恢复重置前的进度」取回。\n\n窗口与显示设置不受影响。",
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
	refs.offline_receipt.present({})
	selected_hero = str(presentation.catalog[0].id) if not presentation.catalog.is_empty() else ""
	events.clear()
	refs.search.text = ""
	roster_filter = 1
	roster_team = 0
	refs.filter.select(roster_filter)
	_navigate("expedition")

func tick_display(delta: float) -> void:
	window_mode.tick(delta)

func show_message(value: String) -> void:
	events.append(value)
	if events.size() > 40:
		events.pop_front()
	if not management_window.visible:
		return
	var visible_text := "来访者天赋已刷新，已招募成员不受影响。" if value.begins_with("大厅换了一批新人") else value
	refs.toast.text = visible_text
	refs.toast.tooltip_text = visible_text
	refs.toast.show()
	refs.toast.get_node("MessageTimer").start()
	if motion_feedback != null:
		motion_feedback.reveal(refs.toast, 0.12)

func set_save_status(text: String, failed: bool) -> void:
	save_status = text
	save_failed = failed
	refs.save.tooltip_text = "保存 · " + text
	_refresh_save_status()

func _refresh_save_status() -> void:
	var testing:=bool(presentation.get("economy",{}).get("test_mode",false))
	var status := "自动保存已开启 · 每 10 秒一次" if save_status == "每 10 秒自动保存" else save_status
	if testing:status="经济测试中 · 暂停保存旅团进度"
	refs.settings_save.text = status + ("\n关闭经济测试后恢复正常保存。" if testing else "\n正常退出时也会保存。开始新旅团前会自动备份。")
	refs.settings_save.add_theme_color_override("font_color", UI.ORANGE if save_failed or testing else UI.MUTED)

func apply_preferences(values: Dictionary) -> void:
	var environment: Variant = values.get("camp_environment", {})
	pages.settings.set_developer_mode(environment is Dictionary and environment.get("developer", false) == true)
	var thunder: Variant = values.get("thunder_enabled", true)
	refs.thunder.set_pressed_no_signal(thunder if thunder is bool else true)
	camp_dock.set_thunder_enabled(refs.thunder.button_pressed)
	camp_dock.restore_environment(values)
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
	window_mode.start_at_bottom()
	_sync_dock_mode()

func _save_settings() -> void:
	preferences_changed.emit(get_preferences())

func _sync_portrait_playback() -> void:
	var enabled: bool = not refs.has("motion") or not refs.motion.button_pressed
	camp_dock.set_motion_enabled(enabled)
	for key in ["roster", "forge", "camp", "achievements", "pvp"]:
		nav[key].set_motion_enabled(enabled)
	if achievement_page != null:
		achievement_page.set_motion_enabled(enabled)
	if surface_effects != null:
		surface_effects.set_enabled(enabled)
	if motion_feedback != null:
		motion_feedback.set_enabled(enabled)
	pages.camp.set_motion_enabled(enabled)
	refs.offline_receipt.set_motion_enabled(enabled)
	if is_instance_valid(expedition):expedition.set_motion_enabled(enabled)
	if refs.has("roster_browser"):
		refs.roster_browser.set_motion_enabled(enabled)
	if refs.has("enemy_gallery"):
		refs.enemy_gallery.set_motion_enabled(enabled)

func get_preferences() -> Dictionary:
	return {"pinned": refs.pinned.button_pressed, "thunder_enabled": refs.thunder.button_pressed, "reduce_motion": refs.motion.button_pressed,
		"dock_scale": window_mode.ui_scale, "camp_clock_offset": camp_dock.clock_offset_seconds,
		"camp_environment": {"origin": camp_dock.calendar.origin, "developer": pages.settings.advanced_open,
			"season": camp_dock.calendar.season_override, "weather": camp_dock.calendar.weather_override,
			"overrides": camp_dock.calendar.overrides.duplicate(),
			"leaf_piles": camp_dock.scenery.get_node("FallingLeaves").snapshot(camp_dock.conditions.day),
			"transition": camp_dock.weather.snapshot(camp_dock.conditions.day)}}

func _compact_roster_header(compact: bool, in_battle := false) -> void:
	var header: HBoxContainer = refs.window_title.get_parent()
	var layout: VBoxContainer = header.get_parent()
	refs.window_title.theme_type_variation = "CaptionLabel" if compact else "DisplayLabel"
	layout.add_theme_constant_override("separation", 2 if in_battle else 6 if compact else 12)
	layout.get_node("HeaderDivider").visible = not compact
	var close: Button = header.get_node("CloseWindow")
	close.custom_minimum_size = Vector2(32, 28 if in_battle else 32)
	close.add_theme_constant_override("icon_max_width",16)
	var frame: StyleBox = preload("res://assets/ui/samurai/frame.tres").duplicate()
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		frame.set_content_margin(side,12 if compact else 20)
	if in_battle:
		frame.content_margin_top = 3
		frame.content_margin_bottom = 3
	refs.management.add_theme_stylebox_override("panel",frame)

func _adapt_layout() -> void:
	if not refs.has("roster_details"):
		return
	camp_dock.arrange()
	call_deferred("_sync_window_shape")
	# A page can briefly raise the panel's minimum during a layout switch.
	# Restore every edge after the visible page changes, including vertical bounds.
	refs.management.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refs.roster_browser.adapt_layout()

func _input(event: InputEvent) -> void:
	_handle_input(event, get_viewport())

func _handle_input(event: InputEvent, viewport: Viewport) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if modal.visible:
			_close_modal()
		elif management_window.visible and active_page == "roster" and refs.enemy_gallery.visible:
			pages.roster.show_monsters(false, true)
		elif management_window.visible:
			_close_management()
		else:
			_show_menu()
		viewport.set_input_as_handled()
		return
	if modal.visible or viewport.gui_get_focus_owner() is LineEdit:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if event.keycode >= KEY_1 and event.keycode < KEY_1 + PAGE_NAMES.size():
		_navigate(PAGE_NAMES.keys()[event.keycode - KEY_1])
		viewport.set_input_as_handled()

func _request_quit() -> void:
	if modal != null and modal.visible:
		dialog_window.grab_focus()
		return
	quit_requested.emit()

## 数字缩写：只换单位，不编造精度。
## 价格都已经过 `Data.price()` 取整，所以这里写出来的必须就是那个整数本身。
## 以前写死 "%.1fk / %.1fM"，于是营火 Lv.21 的 82,000 显示成 "82.0k"（多一个没用的 .0），
## 3,447,055 显示成 "3.4M"——把 47,055 藏起来了，玩家看到的价和实际扣的钱对不上。
func _number(value: int) -> String:
	var magnitude := absi(value)
	var sign_text := "-" if value < 0 else ""
	for tier in [[1000000000, 1000000000, "B"], [1000000, 1000000, "M"], [10000, 1000, "k"]]:
		var floor_value: int = tier[0]
		var unit: int = tier[1]
		var suffix: String = tier[2]
		if magnitude < floor_value:
			continue
		var whole := magnitude / unit
		var rest := magnitude % unit
		if rest == 0:
			return "%s%d%s" % [sign_text, whole, suffix]
		# 只有一位小数足以精确表示时才写小数；否则宁可写完整整数，不做四舍五入。
		var tenth := rest * 10 / unit
		if tenth * unit == rest * 10:
			return "%s%d.%d%s" % [sign_text, whole, tenth, suffix]
		break
	return sign_text + str(magnitude)

func has_active_dialog() -> bool:
	return modal != null and modal.visible

func focus_dialog() -> void:
	dialog_window.grab_focus()


## Shared by native menus and the status indicator; use the normal save/dialog flow.
func handle_desktop_action(action: String) -> void:
	if has_active_dialog():
		focus_dialog()
		return
	match action:
		"show":
			_set_concealed(false)
			_set_compact(false)
			_return_to_camp()
			get_window().mode = Window.MODE_WINDOWED
			get_window().grab_focus()
		"roster", "expedition", "settings", "achievements":
			_navigate(action)
		"save":
			save_requested.emit()
		"quit":
			_request_quit()
		"compact":
			_set_compact(not window_mode.compact)
		"hide":
			_set_concealed(true)
		"reset_windows":
			window_mode.reset_layout()
		"about":
			_set_concealed(false)
			show_modal("关于远征旅团", "远征旅团 · Expedition Guild\n版本 %s\n桌面放置远征游戏" % ProjectSettings.get_setting("application/config/version", "0.1"))
