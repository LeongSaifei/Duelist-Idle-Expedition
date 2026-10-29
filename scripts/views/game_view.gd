extends Control
const Motion = preload("res://scripts/views/ui_motion.gd")
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## View: display snapshots and emit user intentions; no gameplay or disk access.
const UI = preload("res://scripts/views/ui_theme.gd")
const WindowMode = preload("res://scripts/views/window_mode.gd")
const CharacterLibrary = preload("res://scripts/views/character_library.gd")
## 界面只读定义表里的"常量名"（比如刷新天赋的默认价），不自己去算数值。
const Data = preload("res://scripts/models/game_data.gd")
const CharacterBrowser = preload("res://scripts/views/character_browser.gd")
const AchievementPage = preload("res://scripts/views/achievement_page.gd")
const AchievementNotice = preload("res://scripts/views/achievement_notice.gd")
## 数值编辑器（仅测试期）。删掉这一行 + `_build_tuning_panel` + 那个 preload 就是正式版。
const Tuning = preload("res://scripts/models/tuning.gd")
const TuningPanel = preload("res://scripts/views/tuning_panel.gd")
const PAGE_NAMES := {"expedition": "远征", "roster": "旅团", "camp": "营地", "pvp": "对战", "settings": "设置", "achievements": "成就"}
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
## 数值编辑器改动了任意一项。视图只发意图，重算与刷新由控制器做。
signal tuning_changed
var motion_feedback: Node
var _resource_values := {}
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
var character_library := CharacterLibrary.new(true)
var visual_members: Dictionary = {}
var selected_visual := ""
var events: Array[String] = []
var active_page := "expedition"
var management_window: Window
var dialog_window: Window
var selected_hero := ""
var roster_filter := 0
var modal: Control
var modal_action: Callable
var modal_previous_focus: WeakRef
var offline_reward := {}
var save_status := "每 10 秒自动保存"
var version_label := "v" + str(ProjectSettings.get_setting("application/config/version", "0.1"))
## 组员的每个页面都是 .tscn 写死的，我们这条线多出来的面板一律运行时挂上去，
## 免得每次合并都要在场景文件里三方对撞（见 _build_extras）。
var camp_caps: Label
var reset_button: Button
var restore_button: Button
var restore_hint: Label
## 经济测试的三个控件：开关、账单摘要、打开日志目录。
var economy_button: Button
var economy_open_button: Button
var economy_repair_button: Button
var economy_summary: Label
## 数值编辑器面板（仅测试期）。界面用例靠它确认 77 项都挂上去了。
var tuning_panel: VBoxContainer
var achievement_page: VBoxContainer
var achievement_notice: PanelContainer
var achievement_seen := {}
var achievement_baseline := false
var achievement_entry: Button
var restore_available := false
## 工坊的"材料栏"：合并到场景化界面时丢掉了，这里用兼容层补回来（见 _build_forge_materials）。
## 秘银也列在里面——它是货币不是材料线，只在顶栏出现的话玩家不知道去哪攒。
var forge_materials: HBoxContainer
## 大厅面板：还没入队的那批人（名字/职业/天赋都是本局掷的）。
var lobby_rows: VBoxContainer
var lobby_header: Button
var lobby_signature := ""
var forge_material_signature := ""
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
		refs.camp_progress.value = camp_progress.fraction * 100.0
		refs.camp_timer.text = "下一轮产出  %.1f 秒" % camp_progress.remaining


func _ready() -> void:
	_bind_scene()
	_build_extras()
	motion_feedback = Motion.new()
	motion_feedback.name = "InterfaceMotion"
	add_child(motion_feedback)
	motion_feedback.configure(self, func(): return management_window.visible or dialog_window.visible)
	for browser in [refs.roster_browser, refs.enemy_gallery]:
		browser.character_presented.connect(func(): motion_feedback.reveal(browser.portrait_view))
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
	# 真隐藏之后窗口不在了，恢复入口只剩系统托盘 —— 托盘点一下就回到营地。
	window_mode.restore_requested.connect(_set_concealed.bind(false))
	refs.save.pressed.connect(_emit_save)
	refs.quit.pressed.connect(_request_quit)
	expedition.codex_requested.connect(_show_codex.bind(true))
	refs.codex_back.pressed.connect(_show_codex.bind(false))
	# 「选择队伍」以前只让远征模块吐一句"到居所里调整"，页面原地不动 ——
	# 玩家点了没反应，这就是个假按钮。远征确实沿用旅团的出阵名单，
	# 所以这个按钮的真身就是"跳到旅团页"，让它真的跳。
	expedition.team_selection_requested.connect(func(): _navigate("roster"))
	refs.filter.item_selected.connect(_filter_roster)
	refs.search.text_changed.connect(func(_text): _refresh_roster())
	refs.party.pressed.connect(_request_party)
	refs.upgrade.pressed.connect(_upgrade_selected)
	refs.forge.pressed.connect(_forge_selected)
	refs.armor_forge.pressed.connect(_forge_armor)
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
	refs.roster_browser.reset_requested.connect(_filter_roster.bind(0))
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


## ── 兼容层：把我们这条线新加的面板挂到组员的场景上 ───────────────────────────
## 场景版界面的代价是"多一个面板就要动 .tscn"，而那是最容易三方冲突的文件。
## 所以这里只在运行时往页面现有的滚动容器里追加，场景文件一行不改：
## 组员照旧编辑他们的 .tscn，我们的面板照样存在，合并时不会再打架。
func _build_extras() -> void:
	_build_camp_caps()
	_build_lobby()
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


func _extra_panel(host: Node, title: String, background := "eee4cc") -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.ornament(background, "b6a17c", 10))
	host.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", UI.ORANGE)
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
	var host: Node = anchor.get_parent().get_parent() if anchor != null else refs.get("roster_details")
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
		target = mini(target, anchor.get_parent().get_index() + 1)
	host.move_child(block, maxi(0, target))
	talent_block = block


## 天赋面板刷新。三项互相独立，各自标倍率 + 档位。
## 只画读数，不做任何"重掷"——天赋在招募那一刻就固定了。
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
	talent_attempt.text = "入队后固定"
	talent_attempt.tooltip_text = "天赋随人：招募那一刻定下，之后终身不变；高等级也只乘在成长之上。"


## 档位配色按组员的米色纸面重挑：原来的浅金/浅绿是给深色皮肤用的，
## 压在 ded0af 上几乎看不见。现在只用"深一档的同色系"表达强弱，靠明度差辨高低。
func _talent_color(value: float) -> Color:
	if value >= 1.15:
		return Color("8f2f1e")
	if value >= 1.10:
		return Color("9a5f27")
	if value >= 1.03:
		return Color("526448")
	if value >= 1.0:
		return UI.INK
	return Color("8c5a54")


## 营地顶上的「材料栏」。工坊页并进旅团的兵装栏之后，这里是唯一能一眼看全
## 四条材料线 + 秘银的地方 —— 顶栏只有几个数字，不显示每条线的产出速度。
## 材料本来就是营地产出，挂在营地页最前面顺理成章，也不挤占旅团的立绘列。
func _build_forge_materials() -> void:
	var page: Node = pages.get("camp")
	var host: Node = _page_content(page)
	if host == null or host == page:
		return
	var strip := PanelContainer.new()
	strip.name = "ForgeMaterials"
	strip.add_theme_stylebox_override("panel", UI.ornament("efe6cf"))
	var row := HBoxContainer.new()
	row.name = "Rows"
	row.add_theme_constant_override("separation", 14)
	strip.add_child(row)
	host.add_child(strip)
	host.move_child(strip, 0)
	forge_materials = row
	forge_material_signature = ""


## ── 大厅：还没入队的人 ──────────────────────────────────────────────────────
## 这批人是**本局掷出来的**：名字从名字池抽、职业是六个模板的一个排列。
## 所以面板上写的是"陶恩 · 圣骑士"，而不是"这里应该有个游侠"。
## 换一批 = refresh_lobby，会连名字、职业、天赋一起重掷；
## 已经入队的人不受影响（天赋跟随角色，不跟随大厅）。
func _build_lobby() -> void:
	var page: Node = pages.get("camp")
	var host: Node = _page_content(page)
	if host == null or host == page:
		return
	var panel := PanelContainer.new()
	panel.name = "Lobby"
	panel.add_theme_stylebox_override("panel", UI.ornament("efe6cf"))
	var column := VBoxContainer.new()
	column.name = "Rows"
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	var heading := Label.new()
	heading.text = "大厅 · 新人在等"
	heading.theme_type_variation = "SectionLabel"
	heading.add_theme_color_override("font_color", UI.ORANGE)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var swap := Button.new()
	swap.name = "Swap"
	swap.theme_type_variation = &"CaptionQuietButton"
	swap.pressed.connect(func(): action_requested.emit("lobby", ""))
	header.add_child(swap)
	lobby_header = swap
	lobby_rows = VBoxContainer.new()
	lobby_rows.add_theme_constant_override("separation", 4)
	column.add_child(lobby_rows)
	host.add_child(panel)
	# 材料栏挂在营地页最前面，大厅紧跟其后：先看"家里有什么"，再看"能招谁"。
	host.move_child(panel, mini(1, host.get_child_count() - 1))
	lobby_signature = ""


func _refresh_lobby() -> void:
	if lobby_rows == null or presentation.is_empty():
		return
	var rows: Array = presentation.get("lobby", [])
	var cost := int(presentation.get("lobby_cost", Data.LOBBY_REFRESH_COST))
	var free := bool(presentation.get("lobby_free", false))
	var swap_state: Dictionary = presentation.get("lobby_refresh", {})
	if lobby_header != null:
		lobby_header.text = "换一批 · 免费" if free else "换一批 · %s 金币" % _number(cost)
		lobby_header.disabled = rows.is_empty() or not bool(swap_state.get("ok", false))
		lobby_header.tooltip_text = str(swap_state.get("reason", "")) if not bool(swap_state.get("ok", false)) \
			else "换掉大厅里还没入队的这几位：名字与天赋重新掷。职业由旅团缺哪几行决定，不会变。（已入队的人不受影响）"
	var signature := JSON.stringify(rows)
	if signature == lobby_signature:
		return
	lobby_signature = signature
	for child in lobby_rows.get_children():
		lobby_rows.remove_child(child)
		child.queue_free()
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "大厅空了：能招的人都已经入队。扩建营火可以放开更多名额。"
		empty.theme_type_variation = "CaptionLabel"
		empty.add_theme_color_override("font_color", UI.MUTED)
		lobby_rows.add_child(empty)
		return
	var recruit_cost := int(presentation.get("recruit_cost", 0))
	for entry in rows:
		lobby_rows.add_child(_lobby_card(entry, recruit_cost))


## 一张新人卡：左边是"这个人是谁 + 天赋三档"，右边是招募按钮。
## 天赋写成三档的名字（普通/良好/出众），不写小数点 —— 档位是离散的，
## 玩家要能一眼看出"这个人体质出众"，而不是去比 1.05 和 1.12。
func _lobby_card(entry: Dictionary, cost: int) -> Control:
	var hero: Dictionary = entry.get("hero", {})
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 10)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 1)
	card.add_child(text)
	var title := Label.new()
	title.text = "%s · %s" % [String(hero.get("name", "?")), String(hero.get("job", ""))]
	title.theme_type_variation = "BodyLabel"
	title.add_theme_color_override("font_color", UI.INK)
	text.add_child(title)
	var tiers: Dictionary = entry.get("talent_tiers", {})
	var talent := Label.new()
	talent.text = "体质 %s · 力量 %s · 敏捷 %s" % [
		String(tiers.get("hp", "")), String(tiers.get("atk", "")), String(tiers.get("spd", ""))]
	talent.theme_type_variation = "CaptionLabel"
	talent.add_theme_color_override("font_color", UI.MUTED)
	text.add_child(talent)
	var action := Button.new()
	action.theme_type_variation = &"CaptionQuietButton"
	action.text = "招募 · %s" % _number(cost)
	var unlocked := bool(entry.get("unlocked", true))
	action.disabled = not unlocked
	if not unlocked:
		action.text = "未解锁"
		action.tooltip_text = String(entry.get("unlock_text", ""))
	else:
		action.tooltip_text = "%s 加入旅团，营地随后开始产出他那一行材料。" % String(hero.get("name", ""))
	# 招募就是普通的 recruit 动作，走的是同一条 _perform 通路，不另开一套规则。
	action.pressed.connect(func(): action_requested.emit("recruit", String(entry.get("id", ""))))
	card.add_child(action)
	return card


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
	heading.add_theme_color_override("font_color", UI.ORANGE)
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
	var column := _extra_panel(host, "开发测试", "ead8bd")
	column.add_child(_extra_paragraph(
		"重置进度 = 把当前旅团连同存档一起换回开局状态。\n"
		+ "重置前会先写一份独立备份（不会被自动存档覆盖），随时可以用下面的按钮取回——测试阶段可以放心点。"))
	reset_button = _extra_button("重置进度（测试）…", _confirm_reset)
	UI.button_icon(reset_button, "reset")
	var actions := HFlowContainer.new()
	column.add_child(actions)
	actions.add_child(reset_button)
	restore_button = _extra_button("恢复重置前的进度…", _confirm_restore)
	UI.button_icon(restore_button, "restore")
	actions.add_child(restore_button)
	restore_hint = _extra_paragraph("", UI.ORANGE)
	column.add_child(restore_hint)
	_build_economy_panel(column)
	_build_tuning_panel(column)


## 数值编辑器：把养成数值从"改代码重开"变成"改输入框"。
##
## 它属于开发测试的一部分，和"重置进度 / 经济测试"同一个定位 ——
## **正式版要整段删掉**：删掉这个函数、上面那个 preload、以及 tuning.gd / tuning_panel.gd。
## 删的时候各模块里那些 `static var` 改回 `const` 即可，调用点一律写 `Data.XXX`，不用动。
func _build_tuning_panel(host: VBoxContainer) -> void:
	var column := _extra_panel(host, "数值编辑器（仅测试期）", "f0e2c8")
	column.add_child(_extra_paragraph(
		"共 %d 项。改完回车（或点别处）立刻生效，不用重启 —— 价格、上限、产出都是「读的时候现算」的。\n"
		% Tuning.rows().size()
		+ "改动单独存到 user://tuning.json，和进度存档完全分离：删掉那个文件就是默认值，玩家进度不会被动到。\n"
		+ "带 * 的行表示这一项已经偏离默认；「恢复默认」只清覆盖表，不会回滚已经花掉的钱。"))
	tuning_panel = TuningPanel.new()
	tuning_panel.name = "TuningPanel"
	column.add_child(tuning_panel)
	tuning_panel.changed.connect(func(): tuning_changed.emit())


## 经济测试：资源补满 + 收支记账。
##
## 放在"开发测试"里的理由和重置按钮一样 —— 它是一条**评测用的旁路**，
## 不是玩法。打开后模型会把每一笔收入/支出写进 user:// 下的 CSV，
## 这里只负责把开关、账面和日志位置摊在台面上。
func _build_economy_panel(column: VBoxContainer) -> void:
	column.add_child(_extra_paragraph(
		"打开后资源补满（金币/木材 各 10 亿、材料 9999），之后照常扣费，"
		+ "每一笔收支写进 user:// 的 CSV。用来核对营地/关卡/升级/强化/招募/营火六条线的真实比例。"
		+ "测试期间不写存档；关掉即把资源恢复到开启前 —— 期间买的、升的、解锁的都保留。"))
	economy_button = _extra_button("经济测试：关闭", _toggle_economy_test)
	UI.button_icon(economy_button, "reward")
	var row := HFlowContainer.new()
	column.add_child(row)
	row.add_child(economy_button)
	economy_open_button = _extra_button("打开账单目录", _open_economy_log)
	UI.button_icon(economy_open_button, "room")
	row.add_child(economy_open_button)
	# 旧版本在测试期间照常写盘，会留下"金币 9.99 亿"的脏档。
	# 读档时已经自动洗过一次，这个按钮留给洗不掉的情况和手动兜底。
	economy_repair_button = _extra_button("清理测试补给", _repair_economy)
	economy_repair_button.tooltip_text = "把被测试补给顶起来的资源扣回，并按真实数值重算成就"
	UI.button_icon(economy_repair_button, "forge")
	row.add_child(economy_repair_button)
	economy_summary = _extra_paragraph("经济测试未开启。", UI.INK)
	column.add_child(economy_summary)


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
	# The same entrance is available while any management page is open.
	var shortcut := _extra_button("成就", _show_achievements)
	UI.button_icon(shortcut, "reward")
	var header: Node = refs.window_title.get_parent()
	header.add_child(shortcut)
	header.move_child(shortcut, header.get_child_count() - 3)
	achievement_notice = AchievementNotice.new()
	achievement_notice.name = "AchievementNotice"
	achievement_notice.theme = refs.management.theme
	camp_dock.add_child(achievement_notice)
	achievement_notice.opened.connect(_show_achievements)

func reset_achievement_notifications() -> void:
	achievement_seen.clear()
	achievement_baseline = false
	achievement_notice.clear()

func _refresh_achievements() -> void:
	var data: Dictionary = presentation.get("achievements", {})
	achievement_page.render(data)
	achievement_entry.tooltip_text = "功绩阁 · 已解锁 %d / %d · 快捷键 6" % [int(data.get("unlocked", 0)), int(data.get("total", 0))]
	for row in data.get("rows", []):
		if not bool(row.done):
			continue
		var id := str(row.id)
		if achievement_baseline and not achievement_seen.has(id):
			achievement_notice.enqueue(row)
		achievement_seen[id] = true
	achievement_baseline = true

func _place_achievement_notice() -> void:
	if achievement_notice == null:
		return
	var host: Control = refs.management_surface if management_window.visible else floating_status if window_mode.compact else camp_dock
	if achievement_notice.get_parent() != host:
		achievement_notice.reparent(host, false)
	achievement_notice.position = Vector2(maxf(0, (host.size.x - 350) / 2), 50 if management_window.visible else 36 if host == camp_dock else 4)
	achievement_notice.size = Vector2(350, AchievementNotice.HEIGHT)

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

func _filter_roster(index: int) -> void:
	roster_filter = index
	refs.filter.select(index)
	refs.search.text = ""
	_refresh_roster()
	_keep_selection_visible()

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

func _open_equipment() -> void:
	if modal.visible:
		return
	_filter_roster(1)
	_navigate("roster")
	if refs.gear_panel.visible:
		call_deferred("_focus_equipment", selected_visual)

func _focus_equipment(id: String) -> void:
	# Let container layout settle after opening/resizing the management window.
	await get_tree().process_frame
	await get_tree().process_frame
	if active_page == "roster" and selected_visual == id and refs.gear_panel.is_visible_in_tree():
		refs.roster_browser.journal_scroll.ensure_control_visible(refs.forge)

func _show_codex(enabled: bool) -> void:
	expedition.visible = not enabled
	refs.codex_page.visible = enabled
	refs.codex_back.visible = enabled
	refs.window_title.text = "角色图鉴" if enabled else "远征地图"
	window_mode.set_management_layout("panel" if enabled else "map")
	if management_window.visible:
		(refs.codex_back if enabled else expedition.codex_button).grab_focus()
	if motion_feedback != null:
		motion_feedback.reveal(refs.codex_page if enabled else expedition)

func _navigate(key: String) -> void:
	# Existing camp-building links resolve to the integrated character equipment.
	if key == "forge":
		_open_equipment()
		return
	if not pages.has(key) or modal.visible:
		return
	if window_mode.concealed:
		_set_concealed(false)
	var page_changed := active_page != key or not management_window.visible
	active_page = key
	refs.codex_back.hide()
	nav.forge.set_pressed_no_signal(false)
	refs.window_title.text = {"roster": "旅团整备", "camp": "营地管理", "expedition": "远征地图", "pvp": "竞技场", "settings": "设置", "achievements": "旅途成就"}[key]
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
	if motion_feedback != null and page_changed:
		motion_feedback.reveal(pages[key])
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
	camp_dock.residents.present(presentation, character_library)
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
	_refresh_lobby()
	_refresh_forge_materials()
	_refresh_equipment()
	_refresh_economy_panel()
	var camp: Dictionary = presentation.camp
	refs.camp_title.text = "旅团营地  Lv.%d" % camp.level
	# 涨幅是分段的（前 10 级 1.7、之后 1.35），所以不能直接报 CAMP_UPGRADE_RATE。
	var step_rate := Data.CAMP_UPGRADE_RATE_LATE if int(camp.level) >= Data.CAMP_UPGRADE_KNEE \
		else Data.CAMP_UPGRADE_RATE
	refs.camp_income.text = "每 %d 秒自动到账\n金币 +%d    木材 +%d\n\n扩建后每 %d 秒 +%d 金币 / +%d 木材（成本每级贵 %d%%）。" % [
		int(camp.period), camp.gold_per_tick, camp.wood_per_tick, int(camp.period),
		int(camp.get("next_gold_per_tick", camp.gold_per_tick)),
		int(camp.get("next_wood_per_tick", camp.wood_per_tick)),
		int(round((step_rate - 1.0) * 100.0))]
	# 营火有天花板了：撞到区域进度的上限时，按钮上就该写"去通关"，而不是继续报价。
	var camp_ceiling := int(presentation.get("camp_cap", 0))
	if bool(presentation.get("camp_at_cap", false)):
		refs.camp_upgrade.text = "已达本区域上限 Lv.%d · 通关后开放" % camp_ceiling
	else:
		refs.camp_upgrade.text = "扩建 · %s 金币 + %s 木材 + %s 铁锭（可至 Lv.%d）" % [
			_number(int(camp.upgrade.gold)), _number(int(camp.upgrade.wood)),
			_number(int(camp.upgrade.get("iron", 0))), camp_ceiling]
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
	# 成就改成主分支独立的一页（功绩阁），这里只负责把页面数据刷新一遍。
	_refresh_achievements()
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
	_animate_resource_changes()

func _animate_resource_changes() -> void:
	for key in ["gold", "wood", "iron", "metals"]:
		var amount := int(presentation.get(key, 0))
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
	var first_visible := ""
	var query: String = refs.search.text.strip_edges().to_lower()
	for visual_id in roster_cards:
		var member_id := str(visual_members.get(visual_id, ""))
		var data: Dictionary = presentation.members.get(member_id, {})
		var owned := bool(data.get("owned", false))
		var button: Button = roster_cards[visual_id]
		var title: String = character_library.title(visual_id)
		var group: String = character_library.group_title(visual_id)
		var state := _card_state(member_id, data, owned)
		# 卡片写"这个人是谁"，不写"这套素材叫什么"。
		# 素材名（圣骑 / 统帅）和职业名（圣骑士 / 统领）现在是**一回事的两种叫法**：
		# 立绘是圣骑士，职业就老老实实叫圣骑士（见 game_data.gd 顶部的说明）。
		# 卡面仍然只写"名字 · 职业"，因为素材名是给美术图鉴看的，
		# 玩家需要的是"这人叫什么、干什么的"。
		if not member_id.is_empty():
			# 职业和名字都在快照里：Data.hero(member_id) 拿到的是"同名职业模板"，
			# 随机化之后那就不是这个人了。
			var hero_row: Dictionary = data.get("hero", {})
			var hero_name := String(hero_row.get("name", title))
			var hero_job := String(hero_row.get("job", ""))
			# 卡面分成两行各管一件事：下面一行写"这个人是谁"（名字 · 职业），
			# 上面那行小字留给等级与出阵状态。
			# 之前这里把职业塞进状态行，等级就没地方写了 —— 养成游戏里卡面看不到
			# 等级是要命的信息，所以两样都得留。
			button.caption.text = hero_name if hero_job.is_empty() else "%s · %s" % [hero_name, hero_job]
			button.status.text = _card_status(state, data)
		else:
			button.caption.text = title
			button.status.text = _card_status(state, data)
		# 只压低立绘饱和度，保留纸色卡面与可读的状态文字。
		button.preview.modulate = LOCKED_TINT if not state.is_empty() else Color.WHITE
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
		# 搜索要按"卡面上看到的字"匹配：卡面写的是名字 · 职业，这里就得能搜到它们。
		# 只匹配素材名的话，搜"露米"或"牧师"会把这张卡筛掉，玩家会以为搜索坏了。
		# 注意必须显式标 String —— 拼接里有 Variant，`:=` 会推不出类型、整个脚本编译失败。
		var haystack: String = title + group + str(visual_id)
		if not member_id.is_empty():
			var hero_search: Dictionary = data.get("hero", {})
			haystack += String(hero_search.get("name", "")) + String(hero_search.get("job", ""))
		var matches: bool = query.is_empty() or haystack.to_lower().contains(query)
		button.visible = matches and (roster_filter == 0 or (roster_filter == 1 and owned) or (roster_filter == 2 and not owned))
		if button.visible:
			count += 1
			if first_visible.is_empty():
				first_visible = visual_id
	refs.roster_browser.set_has_results(count > 0)
	refs.selection_empty.visible = count == 0
	if count > 0 and not roster_cards[selected_visual].visible:
		selected_visual = first_visible
		for id in roster_cards:
			roster_cards[id].set_pressed_no_signal(id == selected_visual)
		_refresh_details()
		_refresh_equipment()
		_refresh_talent()
	refs.roster_empty.visible = count == 0
	refs.roster_empty.text = "没有符合条件的成员。"
	refs.roster_count.text = "%d / %d" % [count, roster_cards.size()]
	refs.roster_browser.update_page_number(selected_visual)
	var deployed_entries: Array = []
	for member_id in presentation.party:
		var visual := ""
		for id in visual_members:
			if visual_members[id] == member_id:
				visual = str(id)
				break
		# 出阵条上要写的是"这个人是谁"，不是"他借用了哪张立绘"。
		# 原来这里取的是 character_library.title(visual)，于是同一张卡上
		# 左边写"牧师 · 露米"、上面写"圣骑"，玩家当然会问到底哪个才算数。
		#
		# id 用**槽位号**：立绘号可能为空（没接素材 / 职业重复被顶掉），
		# 一为空按钮就灰掉，出现"出阵 2/2 但只有一个人能点"的逻辑错误。
		var hero_row: Dictionary = presentation.members.get(member_id, {}).get("hero", {})
		deployed_entries.append({"id": member_id, "visual": visual,
			"name": str(hero_row.get("name", member_id))})
	refs.roster_browser.lineup.present(deployed_entries, int(presentation.party_limit), selected_visual)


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
				return "Lv.%d%s" % [int(data.member.level), " · 阵" if presentation.party.has(str(data.hero.id)) else ""]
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
		refs.hero_role.text = character_library.group_title(selected_visual) + " · " + str(character_library.entries[selected_visual].name)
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
	UI.button_icon(refs.upgrade, "upgrade" if owned else ("recruit" if bool(data.get("unlocked", true)) else "lock"))
	refs.party.visible = owned
	refs.training_title.text = "修习 · Lv.%d" % int(member.level) if owned else "邀请入团"
	var stats: Dictionary = data.stats
	refs.hero_name.text = "%s · %s" % [hero.name, hero.job]
	refs.hero_role.text = "%s   /   %s" % [hero.role, "Lv.%d" % member.level if owned else "尚未加入旅团"]
	for attribute in refs.stat_values:
		refs.stat_values[attribute].text = "%.2f 秒" % stats[attribute] if attribute == "interval" else str(int(stats[attribute]))
	refs.member_status.text = "已编队" if presentation.party.has(selected_hero) else ("待命" if owned else "未招募")
	refs.hero_skill.text = "%s\n%s" % [hero.skill, hero.detail]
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
		refs.party.text = "编队"
		refs.party.disabled = true
		refs.party.tooltip_text = "尚未解锁"
		return
	var action := "upgrade" if owned else "recruit"
	var available: Dictionary = data.actions[action]
	refs.upgrade.text = "升级 · %s 金币" % _number(int(available.cost)) if owned \
		else "招募 · %s 金币" % _number(int(available.cost))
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

## 兵装面板拆成两段：**武器**（这个人手上那把，吃他自己的材料线）
## 和**盔甲**（全旅团共用的一件，吃通用木材）。
##
## 两段必须分开画，因为它们回答的是两个问题：
## "这个人还能变强多少"（武器）和"全队还能扛多少"（盔甲）。
## 混在一段里会出现"选了个后排，却在给全队升级盔甲"的错位感。
func _refresh_equipment() -> void:
	var id := str(visual_members.get(selected_visual, ""))
	var data: Dictionary = presentation.members.get(id, {})
	refs.gear_panel.visible = bool(data.get("owned", false))
	_refresh_armor_panel()
	if not refs.gear_panel.visible:
		refs.forge.disabled = true
		return
	refs.gear_title.text = "%s · +%d" % [String(data.get("weapon_name", "兵装")), int(data.member.gear)]
	var offer: Dictionary = data.actions.forge
	if data.gear_at_limit:
		refs.forge_preview.text = "这把武器已经强化到顶了。"
		refs.forge.text = "武器已满级"
	else:
		# 武器只动攻击与出手节奏，所以预览也只说这两项 ——
		# 拿"生命 +0 · 防御 +0"去凑三行，等于告诉玩家强化没效果。
		# 攻击涨幅带一位小数：1 级角色 +1 级强化只有 +0.75 点，取整就变成"+0"了。
		refs.forge_preview.text = "下级：攻击 +%.1f · 出手间隔 −%.2f 秒\n消耗 %s 金币 · %s %s（现有 %s）" % [
			float(data.gear_growth.atk),
			maxf(0.0, float(data.get("gear_interval_growth", 0.0))),
			_number(int(offer.gold_cost)), _number(int(offer.cost)), str(data.material_name),
			_number(int(data.get("material_have", 0)))]
		refs.forge.text = "强化武器"
	_bind_availability(refs.forge, refs.forge_reason, offer)

## 共用盔甲那一段。它和选中的是谁无关（一件甲六个人穿），所以它在没选人时也照常显示。
func _refresh_armor_panel() -> void:
	var armor: Dictionary = presentation.get("armor", {})
	if armor.is_empty():
		refs.armor_panel.visible = false
		return
	refs.armor_panel.visible = true
	refs.armor_title.text = "%s · +%d" % [String(armor.name), int(armor.gear)]
	var offer: Dictionary = armor.action
	if bool(armor.at_limit):
		refs.armor_preview.text = "全队每一下少挨 %.1f 点伤害。已经强化到顶了。" % float(armor.toughness)
		refs.armor_forge.text = "盔甲已满级"
	else:
		refs.armor_preview.text = "全队每一下少挨 %.1f 点伤害 → %.1f 点\n消耗 %s 金币 · %s %s（现有 %s）" % [
			float(armor.toughness), float(armor.next_toughness),
			_number(int(offer.gold_cost)), _number(int(offer.cost)), str(armor.material_name),
			_number(int(armor.material_have))]
		refs.armor_forge.text = "强化盔甲"
	_bind_availability(refs.armor_forge, refs.armor_reason, offer)

func _forge_selected() -> void:
	if not visual_members.has(selected_visual):
		return
	action_requested.emit("forge", str(visual_members[selected_visual]))

## 盔甲不认成员，所以第二个参数是空串（availability/execute 都按"没有 id"处理）。
func _forge_armor() -> void:
	action_requested.emit("forge_armor", "")

func _growth_preview(growth: Dictionary) -> String:
	return "下级：生命 +%s · 攻击 +%s · 防御 +%s" % [
		_number(int(growth.hp)), _number(int(growth.atk)), _number(int(growth.def))]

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
	refs.modal_body.visible = true
	if not modal.visible:
		var source_window := management_window if management_window.visible else get_window()
		var focused := source_window.gui_get_focus_owner()
		modal_previous_focus = weakref(focused) if focused != null else null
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
		"远征：在地图上点一处关卡（或点「前往下一关」直接跳到下一个还没通关的点），再点「出发」。打完会按波数自动重复，想换关随时点别的钉子。\n"
		+ "「选择队伍」不是摆设 —— 它会把你切到旅团整备，远征沿用那边的出阵名单。\n"
		+ "旅团整备：招募、升级、强化兵装与安排出阵。\n"
		+ "大厅：营地页上那一栏是还没入队的新人，全部可招 —— 点「招募」入队，点「换一批」换掉名字与天赋（职业由旅团缺哪几行决定，不会变）。天赋在入队那一刻定型，之后换大厅也不会变。\n"
		+ "兵装建筑：直接定位到旅团整备中的兵装强化。\n"
		+ "营地：查看产出、扩建与离线收益记录。\n"
		+ "竞技场：房间对战还没接入，这一页只放着你的出战名单，不放按不动的假按钮。\n\n"
		+ "四种资源：金币（升级 · 招募 · 扩建）、木材（扩建 · 游侠强化）、铁锭（扩建 · 守卫强化）、秘银（突破 · 觉醒，星台每 12 小时凝 1 枚，上限 3 枚）。\n\n"
		+ "营火没有满级，但有两道闸：一是**每级贵 70%**（Lv.11 之后放缓到 35%，否则后段根本爬不上去）；二是**天花板**，由已通关区域数决定（12 / 21 / 30），想继续扩建就得先打赢该区域的第 5 关。等级上限、派遣人数、招募名额、职业种类都跟着营火等级放开。\n"
		+ "开局只能派 2 人、招 4 人、用 3 种职业；营火 Lv.4 起多 1 个派遣位和 1 种职业，Lv.8 派满 4 人，Lv.12 招满 6 人 / 6 种职业。\n"
		+ "成员等级上限 = 营火等级 + 10（营火 Lv.1 时最多练到 Lv.11），升级成本每级贵 92%。\n"
		+ "Lv.5 突破、Lv.10 觉醒后可以选专精。\n\n"
		+ "1—5 切换页面；Esc 关闭／返回。")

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
		"重置会把一切换回开局状态：金币、木材、材料、秘银、角色等级与强化、营火等级、招募记录、成就与远征进度。\n\n连大厅里的人都换一批 —— 名字、职业、天赋全部重新掷。天赋跟着角色走，角色随重置消失，所以上一局刷到的天赋不会留下。\n\n重置前会自动写一份独立备份（不会被自动存档覆盖），可以随时用「恢复重置前的进度」取回。\n\n窗口与显示设置不受影响。",
		"确定", func(): new_game_requested.emit(), true)


func _confirm_restore() -> void:
	if not restore_available:
		show_modal("没有可恢复的备份", "这个存档还没有被重置过，或者重置时没写出备份。\n先点一次「重置进度」，之后就能从这里取回。")
		return
	show_modal("恢复重置前的进度？",
		"会把最近一次重置前的旅团整个读回来，当前进度会被覆盖。\n\n覆盖前引擎会先把当前进度复制成 .bak，所以这一步也不是不可逆的。",
		"确定恢复", func(): restore_requested.emit(), true)


func _show_achievements() -> void:
	_navigate("achievements")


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
	_place_achievement_notice()

func show_message(value: String) -> void:
	events.append(value)
	if events.size() > 40:
		events.pop_front()
	refs.history.text = "\n".join(events)
	camp_dock.show_message(value)
	if motion_feedback != null:
		motion_feedback.reveal(refs.toast, 0.12)

func set_save_status(text: String, failed: bool) -> void:
	save_status = text
	refs.save_status.text = save_status + "  ·  " + version_label
	refs.save_status.add_theme_color_override("font_color", UI.ORANGE if failed else UI.MUTED)
	camp_dock.set_save_failed(failed)
	_refresh_save_status()

func _refresh_save_status() -> void:
	var status := "" if save_status == "每 10 秒自动保存" else save_status + "\n"
	refs.settings_save.text = status + "每 10 秒及正常退出时自动保存。\n开始新旅团前会备份当前进度。"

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
	window_mode.start_at_bottom()
	_sync_dock_mode()

func _save_settings() -> void:
	preferences_changed.emit(get_preferences())

func _sync_portrait_playback() -> void:
	var enabled: bool = not refs.has("motion") or not refs.motion.button_pressed
	for scenery_node in [camp_dock.scenery, camp_dock.foreground_scenery]:
		scenery_node.set_motion_enabled(enabled)
	for key in ["roster", "forge", "camp", "achievements", "pvp"]:
		nav[key].set_motion_enabled(enabled)
	if achievement_page != null:
		achievement_page.set_motion_enabled(enabled)
	if achievement_notice != null:
		achievement_notice.set_motion_enabled(enabled)
	if is_instance_valid(camp_dock):
		camp_dock.residents.set_motion_enabled(enabled)
	if motion_feedback != null:
		motion_feedback.set_enabled(enabled)
	if refs.has("roster_browser"):
		refs.roster_browser.set_motion_enabled(enabled)
	if refs.has("enemy_gallery"):
		refs.enemy_gallery.set_motion_enabled(enabled)

func get_preferences() -> Dictionary:
	return {"pinned": refs.pinned.button_pressed, "reduce_motion": refs.motion.button_pressed,
		"dock_scale": window_mode.ui_scale}

func _adapt_layout() -> void:
	if not refs.has("roster_details"):
		return
	camp_dock.arrange()
	call_deferred("_sync_window_shape")
	var manager_size := management_window.content_scale_size
	refs.management.offset_left = 0
	refs.roster_browser.adapt_layout()

func _input(event: InputEvent) -> void:
	_handle_input(event, get_viewport())

func _handle_input(event: InputEvent, viewport: Viewport) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if modal.visible:
			_close_modal()
		elif management_window.visible and active_page == "expedition" and refs.codex_page.visible:
			_show_codex(false)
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
